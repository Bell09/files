use anyhow::Result;
use files_core::mgr::CdSource;
use files_macro::{act, succ};
use files_parser::VoidForm;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct Back;

impl Actor for Back {
	type Form = VoidForm;

	const NAME: &str = "back";

	fn act(cx: &mut Ctx, _: Self::Form) -> Result<Data> {
		if let Some(u) = cx.tab_mut().backstack.shift_backward().cloned() {
			act!(mgr:cd, cx, (u, CdSource::Back))?;
		}
		succ!();
	}
}
