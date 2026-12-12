use anyhow::Result;
use files_macro::{render, succ};
use files_parser::ArrowForm;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct Arrow;

impl Actor for Arrow {
	type Form = ArrowForm;

	const NAME: &str = "arrow";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		let confirm = &mut cx.core.confirm;

		let area = cx.core.mgr.area(confirm.position);
		let len = confirm.list.line_count(area.width);

		let old = confirm.offset;
		confirm.offset = form.step.add(confirm.offset, len, area.height as _, 0, 0);

		succ!(render!(old != confirm.offset));
	}
}
