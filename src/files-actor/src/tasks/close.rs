use anyhow::Result;
use files_macro::{act, render, succ};
use files_parser::VoidForm;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct Close;

impl Actor for Close {
	type Form = VoidForm;

	const NAME: &str = "close";

	fn act(cx: &mut Ctx, _: Self::Form) -> Result<Data> {
		let tasks = &mut cx.tasks;
		if !tasks.visible {
			succ!();
		}

		tasks.visible = false;
		tasks.snaps = Vec::new();

		act!(tasks:arrow, cx)?;
		succ!(render!());
	}
}
