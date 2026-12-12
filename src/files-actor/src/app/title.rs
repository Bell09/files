use anyhow::Result;
use files_actor::Ctx;
use files_macro::{succ, writef};
use files_parser::{app::TitleForm, spark::SparkKind};
use files_shared::{Source, data::Data};
use files_tty::{TTY, sequence::SetTitle};
use files_tui::RatermState;

use crate::Actor;

pub struct Title;

impl Actor for Title {
	type Form = TitleForm;

	const NAME: &str = "title";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		let s = form.value.unwrap_or_else(|| format!("Files: {}", cx.tab().name()).into());
		writef!(TTY.writer(), "{}", SetTitle(&s))?;

		files_tui::STATE.set(RatermState { title: !s.is_empty(), ..files_tui::STATE.get() });
		succ!()
	}

	fn hook(cx: &Ctx, _form: &Self::Form) -> Option<SparkKind> {
		match cx.source() {
			Source::Ind => Some(SparkKind::IndAppTitle),
			_ => None,
		}
	}
}
