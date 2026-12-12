files_macro::mod_pub!(entry evaluator fetcher loader preloader previewer provider);

files_macro::mod_flat!(runner spot);

pub static RUNNER: files_shim::cell::RoCell<Runner> = files_shim::cell::RoCell::new();

pub fn init(setter: fn(&mlua::Lua) -> mlua::Result<()>) {
	crate::loader::init();
	RUNNER.init(Runner { setter });
}
