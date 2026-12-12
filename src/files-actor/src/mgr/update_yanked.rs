use anyhow::Result;
use files_core::mgr::Yanked;
use files_macro::{render, succ};
use files_parser::mgr::UpdateYankedForm;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct UpdateYanked;

impl Actor for UpdateYanked {
	type Form = UpdateYankedForm<'static>;

	const NAME: &str = "update_yanked";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		if form.files.is_empty() && cx.mgr.yanked.is_empty() {
			succ!();
		}

		cx.mgr.yanked = Yanked::new(form.cut, form.0.files.into_owned());
		succ!(render!());
	}
}
