use anyhow::Result;
use files_core::tasks::TaskOpt;
use files_macro::succ;
use files_parser::tasks::SpawnForm;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct Spawn;

impl Actor for Spawn {
	type Form = SpawnForm;

	const NAME: &str = "spawn";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		succ!(match form.opt {
			TaskOpt::Copy(r#in) => cx.tasks.scheduler.file_copy(r#in),
			TaskOpt::Move(r#in) => cx.tasks.scheduler.file_move(r#in),

			TaskOpt::Plugin(r#in) => cx.tasks.scheduler.plugin_entry(r#in),

			TaskOpt::Custom(r#in) => cx.tasks.scheduler.custom(r#in),
		})
	}
}
