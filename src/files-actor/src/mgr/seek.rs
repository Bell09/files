use anyhow::Result;
use mlua::ObjectLike;
use files_config::FILES;
use files_core::app::PluginOpt;
use files_macro::{act, succ};
use files_parser::mgr::SeekForm;
use files_runner::previewer::SeekJob;
use files_shared::{data::Data, pool::InternStr};

use crate::{Actor, Ctx};

pub struct Seek;

impl Actor for Seek {
	type Form = SeekForm;

	const NAME: &str = "seek";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		let Some(hovered) = cx.hovered() else {
			succ!(cx.tab_mut().preview.reset());
		};

		let Some(mime) = cx.mgr.mimetype.get(&hovered.url) else {
			succ!(cx.tab_mut().preview.reset());
		};

		let Some(previewer) = FILES.plugin.previewers.matches(hovered, mime) else {
			succ!(cx.tab_mut().preview.reset());
		};

		let job = SeekJob { file: hovered.clone(), mime: mime.intern(), units: form.units };
		let opt = PluginOpt::new_callback(previewer.name.clone(), move |_, plugin| {
			plugin.call_method("seek", job)
		});
		act!(app:plugin, cx, opt)
	}
}
