use anyhow::Result;
use files_core::app::PluginMode;
use files_macro::{act, succ};
use files_parser::app::PluginForm;
use files_proxy::AppProxy;
use files_runner::loader::LOADER;
use files_scheduler::NotifyProxy;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct Plugin;

impl Actor for Plugin {
	type Form = PluginForm;

	const NAME: &str = "plugin";

	fn act(cx: &mut Ctx, Self::Form { mut opt }: Self::Form) -> Result<Data> {
		let mut hits = false;
		if let Some(chunk) = LOADER.read().get(&*opt.name) {
			hits = true;
			opt.mode = opt.effective_mode(chunk);
		}

		if opt.mode == PluginMode::Async {
			succ!(cx.core.tasks.scheduler.plugin_entry(opt.into()));
		} else if opt.mode == PluginMode::Sync && hits {
			return act!(app:plugin_do, cx, opt);
		}

		tokio::spawn(async move {
			match LOADER.ensure(&opt.name, |_| ()).await {
				Ok(()) => AppProxy::plugin_do(opt),
				Err(e) => NotifyProxy::push_error("Plugin load failed", e.to_string()),
			}
		});
		succ!();
	}
}
