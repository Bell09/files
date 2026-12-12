use anyhow::Result;
use files_core::tab::{Mode, Visual};
use files_macro::{render, succ};
use files_parser::mgr::VisualModeForm;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct VisualMode;

impl Actor for VisualMode {
	type Form = VisualModeForm;

	const NAME: &str = "visual_mode";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		let tab = cx.tab_mut();

		let idx = tab.current.cursor;
		if form.unset {
			tab.mode = Mode::Unset(Visual::new(idx));
		} else {
			tab.mode = Mode::Select(Visual::new(idx));
		};

		succ!(render!());
	}
}
