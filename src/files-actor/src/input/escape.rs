use anyhow::Result;
use files_macro::{act, render, succ};
use files_parser::VoidForm;
use files_shared::data::Data;
use files_widgets::input::InputOp;

use crate::{Actor, Ctx};

pub struct Escape;

impl Actor for Escape {
	type Form = VoidForm;

	const NAME: &str = "escape";

	fn act(cx: &mut Ctx, _: Self::Form) -> Result<Data> {
		use files_widgets::input::InputMode as M;
		let Some(mut guard) = cx.input.lock_mut() else {
			succ!();
		};

		let (mode, op) = (guard.snap().mode, guard.snap().op);
		act!(escape, guard)?;

		drop(guard);
		match mode {
			M::Normal if op == InputOp::None => act!(input:close, cx),
			M::Insert => act!(cmp:close, cx),
			M::Normal | M::Replace => Ok(().into()),
		}?;

		succ!(render!());
	}
}
