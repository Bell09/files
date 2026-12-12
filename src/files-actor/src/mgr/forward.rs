use anyhow::Result;
use files_core::mgr::CdSource;
use files_macro::{act, succ};
use files_parser::VoidForm;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct Forward;

impl Actor for Forward {
	type Form = VoidForm;

	const NAME: &str = "forward";

	fn act(cx: &mut Ctx, _: Self::Form) -> Result<Data> {
		if let Some(u) = cx.tab_mut().backstack.shift_forward().cloned() {
			act!(mgr:cd, cx, (u, CdSource::Forward))?;
		}
		succ!()
	}
}
