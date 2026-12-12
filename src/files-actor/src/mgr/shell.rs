use std::borrow::Cow;

use anyhow::Result;
use files_config::FILES;
use files_core::mgr::MgrSnap;
use files_fs::Splatter;
use files_macro::{act, input, succ};
use files_parser::mgr::ShellForm;
use files_proxy::TasksProxy;
use files_scheduler::process::ShellOpt;
use files_shared::data::Data;
use files_widgets::input::InputEvent;

use crate::{Actor, Ctx};

pub struct Shell;

impl Actor for Shell {
	type Form = ShellForm;

	const NAME: &str = "shell";

	fn act(cx: &mut Ctx, mut form: Self::Form) -> Result<Data> {
		act!(mgr:escape_visual, cx)?;

		let cwd = form.cwd.take().unwrap_or_else(|| cx.cwd().clone());
		let snap = MgrSnap::from(&cx.mgr);

		let input = if form.interactive {
			Some(input!(
				cx,
				FILES.input.shell(form.block).with_value(&*form.run).with_cursor(form.cursor)
			)?)
		} else {
			None
		};

		tokio::spawn(async move {
			if let Some(mut rx) = input {
				match rx.recv().await {
					Some(InputEvent::Submit(e)) => form.run = Cow::Owned(e),
					_ => return,
				}
			}
			if form.run.is_empty() {
				return;
			}

			TasksProxy::process_open(ShellOpt {
				cwd,
				cmd: Splatter::new(snap).splat(&*form.run),
				block: form.block,
				orphan: form.orphan,
			});
		});

		succ!();
	}
}
