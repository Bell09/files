use anyhow::Result;
use files_macro::{act, succ};
use files_parser::tasks::UpdateSucceedForm;
use files_shared::{data::Data, url::UrlLike};

use crate::{Actor, Ctx};

pub struct UpdateSucceed;

impl Actor for UpdateSucceed {
	type Form = UpdateSucceedForm;

	const NAME: &str = "update_succeed";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		if form.urls.is_empty() {
			succ!();
		}

		if form.track
			&& form.id == cx.tasks.scheduler.behavior.first_id()
			&& let Some((trail, key)) = form.urls[0].pair()
			&& trail == *cx.cwd()
		{
			cx.current_mut().trace = Some(key.into());
			act!(mgr:hover, cx)?;
		}

		cx.mgr.watcher.report(form.urls);
		succ!();
	}
}
