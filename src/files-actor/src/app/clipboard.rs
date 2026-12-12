use anyhow::Result;
use mlua::{ObjectLike, Table};
use files_actor::lives::Lives;
use files_binding::runtime_scope;
use files_macro::{error, succ};
use files_parser::app::ClipboardForm;
use files_plugin::LUA;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct Clipboard;

impl Actor for Clipboard {
	type Form = ClipboardForm;

	const NAME: &str = "clipboard";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		let Some(size) = cx.term.as_ref().and_then(|t| t.size().ok()) else { succ!() };
		let area = files_binding::elements::Rect::from(size);

		let result = Lives::scope(cx.core, move |_| {
			runtime_scope!(LUA, "root", {
				let root = LUA.globals().raw_get::<Table>("Root")?.call_method::<Table>("new", area)?;
				root.call_method::<()>("clipboard", form.event)
			})
		});

		if let Err(ref e) = result {
			error!("{e}");
		}
		succ!(result?);
	}
}
