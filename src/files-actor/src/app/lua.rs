use anyhow::Result;
use files_binding::runtime_scope;
use files_macro::succ;
use files_parser::app::LuaForm;
use files_plugin::LUA;
use files_shared::data::{Data, Sendable};

use crate::{Actor, Ctx, lives::Lives};

pub struct Lua;

impl Actor for Lua {
	type Form = LuaForm;

	const NAME: &str = "lua";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		let chunk = LUA.load(&*form.code).set_name("anonymous");
		let result = Lives::scope(cx.core, |_| {
			runtime_scope!(LUA, "inline", Sendable::value_to_data(&LUA, chunk.eval()?))
		});
		succ!(result?);
	}
}
