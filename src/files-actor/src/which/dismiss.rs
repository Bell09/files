use anyhow::Result;
use files_macro::succ;
use files_parser::VoidForm;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct Dismiss;

impl Actor for Dismiss {
	type Form = VoidForm;

	const NAME: &str = "dismiss";

	fn act(cx: &mut Ctx, _: Self::Form) -> Result<Data> {
		succ!(cx.which.dismiss(None));
	}
}
