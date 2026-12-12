use anyhow::Result;
use files_macro::{render, succ};
use files_parser::confirm::CloseForm;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct Close;

impl Actor for Close {
	type Form = CloseForm;

	const NAME: &str = "close";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		cx.confirm.token.complete(form.submit);
		cx.confirm.visible = false;
		succ!(render!());
	}
}
