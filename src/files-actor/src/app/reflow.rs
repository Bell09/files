use anyhow::Result;
use mlua::{LuaString, Value};
use ratatui_core::layout::Position;
use files_actor::lives::Lives;
use files_config::LAYOUT;
use files_macro::{error, render, succ};
use files_parser::app::ReflowForm;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct Reflow;

impl Actor for Reflow {
	type Form = ReflowForm;

	const NAME: &str = "reflow";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		let Some(size) = cx.term.as_ref().and_then(|t| t.size().ok()) else { succ!() };
		let mut layout = LAYOUT.get();

		let result = Lives::scope(cx.core, |_| {
			let comps = (form.reflow)((Position::ORIGIN, size).into())?;

			for v in comps.sequence_values::<Value>() {
				let Value::Table(t) = v? else {
					error!("`reflow()` must return a table of components");
					continue;
				};

				let id: LuaString = t.get("_id")?;
				match &*id.as_bytes() {
					b"current" => layout.current = *t.raw_get::<files_binding::elements::Rect>("_area")?,
					b"preview" => layout.preview = *t.raw_get::<files_binding::elements::Rect>("_area")?,
					b"progress" => layout.progress = *t.raw_get::<files_binding::elements::Rect>("_area")?,
					_ => {}
				}
			}
			Ok(())
		});

		if layout != LAYOUT.get() {
			LAYOUT.set(layout);
			render!();
		}

		if let Err(ref e) = result {
			error!("Failed to `reflow()` the `Root` component:\n{e}");
		}
		succ!();
	}
}
