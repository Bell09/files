use anyhow::Result;
use files_actor::Ctx;
use files_boot::BOOT;
use files_core::mgr::CdSource;
use files_macro::{act, succ};
use files_parser::VoidForm;
use files_shared::{data::Data, strand::StrandLike, url::UrlLike};

use crate::Actor;

pub struct Bootstrap;

impl Actor for Bootstrap {
	type Form = VoidForm;

	const NAME: &str = "bootstrap";

	fn act(cx: &mut Ctx, _: Self::Form) -> Result<Data> {
		cx.mgr.tabs.resize_with(BOOT.files.len(), Default::default);

		for (i, file) in BOOT.files.iter().enumerate().rev() {
			cx.tab = i;
			if file.is_empty() {
				act!(mgr:cd, cx, (BOOT.cwds[i].clone(), CdSource::Tab))?;
			} else if let Ok(u) = BOOT.cwds[i].try_join(file) {
				act!(mgr:reveal, cx, (u, CdSource::Tab))?;
			}
		}

		succ!();
	}
}
