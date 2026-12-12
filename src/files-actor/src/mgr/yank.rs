use anyhow::Result;
use files_core::mgr::Yanked;
use files_macro::{act, render};
use files_parser::mgr::YankForm;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct Yank;

impl Actor for Yank {
	type Form = YankForm;

	const NAME: &str = "yank";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		act!(mgr:escape_visual, cx)?;

		cx.mgr.yanked =
			Yanked::new(form.cut, cx.tab().selected_or_hovered_files().map(Into::into).collect());
		render!(cx.mgr.yanked.catchup_revision(true));

		act!(mgr:escape_select, cx)
	}
}
