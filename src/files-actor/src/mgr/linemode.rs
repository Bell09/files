use anyhow::Result;
use files_macro::{render, succ};
use files_parser::mgr::LinemodeForm;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct Linemode;

impl Actor for Linemode {
	type Form = LinemodeForm;

	const NAME: &str = "linemode";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		let tab = cx.tab_mut();

		if form.new != *tab.pref.linemode {
			tab.pref.linemode = form.new.into();
			render!();
		}

		succ!();
	}
}
