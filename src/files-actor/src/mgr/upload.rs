use anyhow::Result;
use files_macro::succ;
use files_parser::mgr::UploadForm;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct Upload;

impl Actor for Upload {
	type Form = UploadForm;

	const NAME: &str = "upload";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		for url in form.urls {
			cx.tasks.scheduler.file_upload(url);
		}
		succ!();
	}
}
