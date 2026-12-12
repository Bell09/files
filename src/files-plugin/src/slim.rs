use mlua::{IntoLua, Lua};
use files_macro::plugin_preset as preset;

pub fn slim_lua(lua: &Lua) -> mlua::Result<()> {
	// Base
	let globals = lua.globals();
	globals.raw_set("ui", crate::ui::compose())?;
	globals.raw_set("ya", crate::utils::compose(true))?;
	globals.raw_set("fs", crate::fs::compose())?;
	globals.raw_set("rt", crate::runtime::compose())?;
	globals.raw_set("km", crate::keymap::compose())?;
	globals.raw_set("th", crate::theme::compose().into_lua(lua)?)?;

	files_fs::cha::Cha::install(lua)?;
	files_fs::file::File::install(lua)?;
	files_shared::url::UrlBuf::install(lua)?;
	files_shared::path::PathBufDyn::install(lua)?;

	files_shim::fs::Error::install(lua)?;
	files_binding::process::install(lua)?;
	files_runner::loader::install(lua)?;

	// Addons
	lua.load(preset!("ya")).set_name("ya.lua").exec()?;

	Ok(())
}
