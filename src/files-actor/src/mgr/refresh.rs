use anyhow::Result;
use files_fs::CWD;
use files_macro::{act, succ, tab};
use files_parser::VoidForm;
use files_shared::{data::Data, url::UrlLike};
use files_watcher::MgrProxy;

use crate::{Actor, Ctx};

pub struct Refresh;

impl Actor for Refresh {
	type Form = VoidForm;

	const NAME: &str = "refresh";

	fn act(cx: &mut Ctx, _: Self::Form) -> Result<Data> {
		CWD.set(cx.cwd(), Self::cwd_changed);

		let tab = tab!(cx);
		cx.core.mgr.watcher.refresher.refresh(
			[Some(&mut tab.current), tab.parent.as_mut()]
				.into_iter()
				.flatten()
				.filter(|f| f.url.is_absolute() && !f.url.is_search())
				.map(|f| f.take_request()),
		);

		act!(mgr:peek, cx)?;
		act!(mgr:watch, cx).ok();
		act!(mgr:update_paged, cx)?;

		cx.tasks.prework_sorted(&cx.current().entries);
		succ!();
	}
}

impl Refresh {
	fn cwd_changed() {
		if CWD.load().kind().is_virtual() {
			MgrProxy::watch();
		}
	}
}
