use anyhow::Result;
use tokio::task;
use files_emulator::EMULATOR;
use files_macro::succ;
use files_parser::app::StopForm;
use files_scheduler::AppProxy;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct Stop;

impl Actor for Stop {
	type Form = StopForm;

	const NAME: &str = "stop";

	fn act(cx: &mut Ctx, Self::Form { replier }: Self::Form) -> Result<Data> {
		if let Some(id) = EMULATOR.probe.pending() {
			task::spawn_local(async move {
				EMULATOR.probe.wait(id).await;
				AppProxy::stop_with(replier);
			});
			succ!();
		}

		cx.active_mut().preview.reset_image();

		*cx.term = None;

		if let Some(replier) = replier {
			replier.send(Ok(Data::Nil)).ok();
		}

		succ!();
	}
}
