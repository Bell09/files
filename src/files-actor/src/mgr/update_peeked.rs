use anyhow::Result;
use files_macro::{render, succ};
use files_parser::mgr::UpdatePeekedForm;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct UpdatePeeked;

impl Actor for UpdatePeeked {
	type Form = UpdatePeekedForm;

	const NAME: &str = "update_peeked";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		let Some(hovered) = cx.hovered_url() else {
			succ!(cx.tab_mut().preview.reset());
		};

		if form.lock.url == *hovered && !form.scope.is_cancelled() {
			cx.tab_mut().preview.lock = Some(form.lock);
			render!();
		}

		succ!();
	}
}
