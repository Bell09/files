use anyhow::Result;
use files_macro::{render, succ};
use files_parser::ArrowForm;
use files_shared::data::Data;
use files_widgets::Scrollable;

use crate::{Actor, Ctx};

pub struct Arrow;

impl Actor for Arrow {
	type Form = ArrowForm;

	const NAME: &str = "arrow";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		succ!(render!(cx.help.scroll(form.step)));
	}
}
