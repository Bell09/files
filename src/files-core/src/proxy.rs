use mlua::ObjectLike;
use files_binding::Scope;
use files_config::LAYOUT;
use files_macro::{emit, relay};
use files_runner::previewer::PeekJob;
use files_scheduler::TaskSummary;
use files_shared::url::AsUrl;
use files_shim::fs::Error;
use files_widgets::Renderable;

use crate::{app::PluginOpt, tab::PreviewLock};

pub struct AppProxy;

impl AppProxy {
	pub fn plugin(opt: PluginOpt) {
		emit!(Call(relay!(app:plugin).with_any("opt", opt)));
	}

	pub(crate) fn plugin_peek(job: PeekJob, scope: Scope) {
		let name = job.previewer.name.clone();
		Self::plugin(PluginOpt {
			scope,
			..PluginOpt::new_callback(name, move |_, plugin| plugin.call_method("peek", job))
		});
	}

	pub(crate) fn update_progress(summary: TaskSummary) {
		emit!(Call(relay!(app:update_progress).with_any("summary", summary)));
	}
}

// --- Mgr
pub struct MgrProxy;

impl MgrProxy {
	pub(crate) fn update_paged_by<U>(page: usize, only_if: U)
	where
		U: AsUrl,
	{
		emit!(Call(relay!(mgr:update_paged, [page]).with("only-if", only_if.as_url())));
	}

	pub fn update_peeked(lock: PreviewLock, scope: Scope) {
		emit!(Call(relay!(mgr:update_peeked).with_any("lock", lock).with_any("scope", scope)));
	}

	pub(crate) fn update_peeked_error(job: PeekJob, error: String, scope: Scope) {
		let area = LAYOUT.get().preview;
		Self::update_peeked(
			PreviewLock {
				url: job.file.url,
				sig: job.sig,

				skip: job.skip,
				area: area.into(),
				data: vec![
					Renderable::Clear(Default::default()).with_area(area),
					Renderable::from(Error::other(error)).with_area(area),
				],
			},
			scope,
		);
	}
}
