use anyhow::Result;
use files_macro::act;
use files_parser::ArrowForm;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct Swipe;

impl Actor for Swipe {
	type Form = ArrowForm;

	const NAME: &str = "swipe";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		act!(mgr:arrow, cx, form)?;
		act!(mgr:spot, cx)
	}
}
