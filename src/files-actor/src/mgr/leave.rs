use anyhow::Result;
use files_core::mgr::CdSource;
use files_macro::{act, succ};
use files_parser::VoidForm;
use files_shared::{data::Data, url::UrlLike};

use crate::{Actor, Ctx};

pub struct Leave;

impl Actor for Leave {
	type Form = VoidForm;

	const NAME: &str = "leave";

	fn act(cx: &mut Ctx, _: Self::Form) -> Result<Data> {
		let url = cx
			.hovered()
			.and_then(|h| h.url.parent())
			.filter(|u| u != cx.cwd())
			.or_else(|| cx.cwd().parent());

		let Some(mut url) = url else { succ!() };
		if url.is_search() {
			url = url.as_regular()?;
		}

		act!(mgr:cd, cx, (url, CdSource::Leave))
	}
}
