use anyhow::Result;
use files_core::mgr::CdSource;
use files_fs::path::clean_url;
use files_macro::{act, succ};
use files_parser::VoidForm;
use files_shared::{data::Data, url::UrlLike};

use crate::{Actor, Ctx};

pub struct Follow;

impl Actor for Follow {
	type Form = VoidForm;

	const NAME: &str = "follow";

	fn act(cx: &mut Ctx, _: Self::Form) -> Result<Data> {
		let Some(file) = cx.hovered() else { succ!() };
		let Some(link_to) = file.extra.link_to() else { succ!() };
		let Some(parent) = file.url.parent() else { succ!() };
		let Ok(joined) = parent.try_join(link_to) else { succ!() };
		act!(mgr:reveal, cx, (clean_url(joined), CdSource::Follow))
	}
}
