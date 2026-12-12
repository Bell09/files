use tokio::task::JoinHandle;
use files_adapter::ADAPTOR;
use files_binding::Scope;
use files_config::FILES;
use files_fs::{FsHash64, file::File};
use files_macro::render;
use files_runner::{RUNNER, previewer::{PeekError, PeekJob}};
use files_shared::{id::Id, pool::Symbol, url::UrlBuf};

use crate::{AppProxy, Highlighter, MgrProxy, tab::{PreviewLock, PreviewSig}};

#[derive(Default)]
pub struct Preview {
	pub lock:        Option<PreviewLock>,
	pub skip:        usize,
	pub folder_lock: Option<UrlBuf>,

	handle: Option<JoinHandle<()>>,
	scope:  Scope,
}

impl Preview {
	pub fn go(&mut self, file: File, mime: Symbol<str>, force: bool) {
		if mime.is_empty() {
			return; // Wait till mimetype is resolved to avoid flickering
		}

		let sig = PreviewSig::new(&file, &mime).hash_id();
		if !force && self.same_lock(sig) {
			return;
		}

		let Some(previewer) = FILES.plugin.previewers.matches(&file, &mime) else {
			return self.reset();
		};

		self.abort();
		self.scope = Scope::new();

		let job = PeekJob { previewer, file, mime, sig, skip: self.skip };
		let scope = self.scope.clone();

		self.handle = Some(tokio::spawn(async move {
			let mut rx = RUNNER.peek(&job).await;
			match rx.recv().await.unwrap_or(Err(PeekError::Cancelled)) {
				Ok(()) | Err(PeekError::Cancelled) => {}
				Err(PeekError::ShouldSync) => AppProxy::plugin_peek(job, scope),
				Err(e) => MgrProxy::update_peeked_error(job, e.to_string(), scope),
			}
		}));
	}

	fn abort(&mut self) {
		self.handle.take().map(|ct| ct.abort());
		self.scope.take().cancel();
		Highlighter::abort();
	}

	pub fn reset(&mut self) {
		self.abort();
		ADAPTOR.image_hide().ok();
		render!(self.lock.take().is_some())
	}

	pub fn reset_image(&mut self) {
		self.abort();
		ADAPTOR.image_hide().ok();
	}

	pub fn same_url(&self, url: &UrlBuf) -> bool { matches!(&self.lock, Some(l) if l.url == *url) }

	pub fn same_folder(&self, url: &UrlBuf) -> bool { self.folder_lock.as_ref() == Some(url) }

	pub fn same_file(&self, file: &File, mime: &str) -> bool {
		self.same_url(&file.url)
			&& matches!(&self.lock, Some(l) if l.sig == PreviewSig::new(file, mime).hash_id())
	}

	fn same_lock(&self, sig: Id) -> bool {
		self.lock.as_ref().is_some_and(|l| l.sig == sig && l.skip == self.skip)
	}
}
