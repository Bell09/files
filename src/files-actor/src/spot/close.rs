use anyhow::Result;
use files_macro::succ;
use files_parser::VoidForm;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct Close;

impl Actor for Close {
	type Form = VoidForm;

	const NAME: &str = "close";

	fn act(cx: &mut Ctx, _: Self::Form) -> Result<Data> {
		succ!(cx.tab_mut().spot.reset());
	}
}
