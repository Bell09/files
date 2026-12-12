use anyhow::Result;
use files_core::mgr::DisplaceOpt;
use files_macro::succ;
use files_parser::VoidForm;
use files_proxy::MgrProxy;
use files_shared::{data::Data, url::UrlLike};
use files_vfs::engine;

use crate::{Actor, Ctx};

pub struct Displace;

impl Actor for Displace {
	type Form = VoidForm;

	const NAME: &str = "displace";

	fn act(cx: &mut Ctx, _: Self::Form) -> Result<Data> {
		if cx.cwd().is_absolute() {
			succ!();
		}

		let tab = cx.tab().id;
		let from = cx.cwd().to_owned();
		tokio::spawn(async move {
			MgrProxy::displace_do(tab, DisplaceOpt {
				to: engine::canonicalize(&from).await.map_err(Into::into),
				from,
			});
		});

		succ!();
	}
}
