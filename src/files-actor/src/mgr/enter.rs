use anyhow::Result;
use files_core::mgr::CdSource;
use files_macro::{act, succ};
use files_parser::VoidForm;
use files_shared::{data::Data, url::UrlLike};

use crate::{Actor, Ctx};

pub struct Enter;

impl Actor for Enter {
	type Form = VoidForm;

	const NAME: &str = "enter";

	fn act(cx: &mut Ctx, _: Self::Form) -> Result<Data> {
		let Some(h) = cx.hovered().filter(|h| h.is_dir()) else { succ!() };

		let url = if h.url.is_search() { h.url.to_regular()? } else { h.url.clone() };

		act!(mgr:cd, cx, (url, CdSource::Enter))
	}
}
