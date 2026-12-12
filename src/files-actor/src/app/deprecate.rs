use anyhow::Result;
use files_core::notify::{MessageLevel, MessageOpt};
use files_macro::act;
use files_parser::app::DeprecateForm;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct Deprecate;

impl Actor for Deprecate {
	type Form = DeprecateForm;

	const NAME: &str = "deprecate";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		act!(notify:push, cx, MessageOpt {
			title:   "Deprecated API".to_owned(),
			content: form.content.into_owned(),
			level:   MessageLevel::Warn,
			timeout: std::time::Duration::from_secs(20),
		})
	}
}
