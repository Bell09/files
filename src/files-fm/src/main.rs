#[cfg(all(not(target_os = "macos"), not(target_os = "windows")))]
#[global_allocator]
static GLOBAL: tikv_jemallocator::Jemalloc = tikv_jemallocator::Jemalloc;

extern crate self as files_fm;

files_macro::mod_pub!(app cmp confirm help input mgr notify pick spot tasks which);

files_macro::mod_flat!(dispatcher executor logs panic renderer root router signals);

mod palette;

#[tokio::main]
async fn main() -> anyhow::Result<()> {
	files_shim::init()?;

	files_shared::init();

	files_tty::init();

	files_emulator::init();

	files_fs::init();

	files_vfs::init();

	files_runner::init(files_plugin::slim_lua);

	files_adapter::init();

	files_widgets::init();

	files_watcher::init();

	files_actor::init();

	files_fm::init();

	settle(files_fm::serve().await)
}

fn init() {
	if files_version::has_dash_v() {
		println!("Files\n{}", files_version::version_full());
		std::process::exit(0);
	}
}

async fn serve() -> anyhow::Result<()> {
	Logs::start()?;
	Signals::start()?;

	files_term::setup()?;

	let _deinit = files_emulator::setup()?;
	Panic::install();

	palette::apply();
	files_config::setup()?;

	files_boot::setup()?;

	files_dds::serve();

	files_plugin::setup()?;

	files_shared::LOCAL_SET.run_until(app::App::serve()).await
}

fn settle(result: anyhow::Result<()>) -> anyhow::Result<()> {
	match &result {
		Err(e) if let Some(e) = e.downcast_ref::<clap::Error>() => e.exit(),
		_ => result,
	}
}
