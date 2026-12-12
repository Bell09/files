use mlua::{IntoLua, Lua, Value};
use files_binding::{Composer, ComposerGet, ComposerSet};
use files_config::FILES;

pub(super) fn plugin() -> Composer<ComposerGet, ComposerSet> {
	fn get(lua: &Lua, key: &[u8]) -> mlua::Result<Value> {
		match key {
			b"fetchers" => FILES.plugin.fetchers.into_lua(lua),
			b"spotters" => FILES.plugin.spotters.into_lua(lua),
			b"preloaders" => FILES.plugin.preloaders.into_lua(lua),
			b"previewers" => FILES.plugin.previewers.into_lua(lua),
			_ => Ok(Value::Nil),
		}
	}

	fn set(_: &Lua, _: &[u8], value: Value) -> mlua::Result<Value> { Ok(value) }

	Composer::new(get, set)
}
