use anyhow::Result;
use files_actor::Ctx;
use files_macro::act;
use files_parser::VoidForm;
use files_shared::data::Data;

use crate::Actor;

pub struct Focus;

impl Actor for Focus {
	type Form = VoidForm;

	const NAME: &str = "focus";

	fn act(cx: &mut Ctx, _: Self::Form) -> Result<Data> { act!(mgr:refresh, cx) }
}
