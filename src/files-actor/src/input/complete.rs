use anyhow::Result;
use files_macro::{act, succ};
use files_shared::data::Data;
use files_widgets::input::parser::CompleteOpt;

use crate::{Actor, Ctx};

pub struct Complete;

impl Actor for Complete {
	type Form = CompleteOpt;

	const NAME: &str = "complete";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		let Some(mut guard) = cx.input.lock_mut() else {
			succ!();
		};

		if guard.ticket.current() != form.ticket {
			succ!();
		}

		act!(complete, guard, form)
	}
}
