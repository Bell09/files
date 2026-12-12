files_macro::mod_pub!(cache dds env package shared);

files_macro::mod_flat!(args);

use clap::Parser;
use files_macro::{errln, outln};
use files_shared::LOCAL_SET;

#[tokio::main]
async fn main() -> anyhow::Result<()> {
	files_shim::init()?;
	files_shared::init();
	files_fs::init();

	match LOCAL_SET.run_until(run()).await {
		Ok(()) => Ok(()),
		Err(e) => {
			for cause in e.chain() {
				if let Some(ioerr) = cause.downcast_ref::<std::io::Error>()
					&& ioerr.kind() == std::io::ErrorKind::BrokenPipe
				{
					return Ok(());
				}
			}

			errln!("{e:#}").ok();
			Err(e)
		}
	}
}

async fn run() -> anyhow::Result<()> {
	if files_version::has_dash_v() {
		outln!("Ya\n{}", files_version::version_full())?;
		return Ok(());
	}

	match Args::parse().command {
		Command::Emit(cmd) => {
			files_boot::init_default();
			files_dds::init();
			if let Err(e) = dds::Dds::shot("dds-emit", CommandPub::receiver()?, &cmd.body()?).await {
				errln!("Cannot emit command: {e}")?;
				std::process::exit(1);
			}
		}

		Command::EmitTo(cmd) => {
			files_boot::init_default();
			files_dds::init();
			if let Err(e) = dds::Dds::shot("dds-emit", cmd.receiver, &cmd.body()?).await {
				errln!("Cannot emit command: {e}")?;
				std::process::exit(1);
			}
		}

		Command::Exec(cmd) => {
			files_boot::init_default();
			files_dds::init();

			match dds::Dds::exec(cmd).await {
				Ok(data) => outln!("{}", serde_json::to_string(&data)?)?,
				Err(e) => {
					errln!("Cannot execute command: {e}")?;
					std::process::exit(1);
				}
			}
		}

		Command::Pkg(cmd) => {
			package::init()?;

			let mut pkg = package::Package::load().await?;
			match cmd {
				CommandPkg::Add { ids } => pkg.add_many(&ids).await?,
				CommandPkg::Delete { ids, discard } => pkg.delete_many(&ids, discard).await?,
				CommandPkg::Install { discard } => pkg.install(discard).await?,
				CommandPkg::List => pkg.print()?,
				CommandPkg::Upgrade { ids, discard } => pkg.upgrade_many(&ids, discard).await?,
			}
		}

		Command::Pub(cmd) => {
			files_boot::init_default();
			files_dds::init();
			if let Err(e) = dds::Dds::shot(&cmd.kind, CommandPub::receiver()?, &cmd.body()?).await {
				errln!("Cannot send message: {e}")?;
				std::process::exit(1);
			}
		}

		Command::PubTo(cmd) => {
			files_boot::init_default();
			files_dds::init();
			if let Err(e) = dds::Dds::shot(&cmd.kind, cmd.receiver, &cmd.body()?).await {
				errln!("Cannot send message: {e}")?;
				std::process::exit(1);
			}
		}

		Command::Sub(cmd) => {
			files_boot::init_default();
			files_dds::init();
			dds::Dds::draw(cmd.kinds.split(',').collect()).await?;

			tokio::signal::ctrl_c().await?;
		}

		Command::Cache(cmd) => {
			files_tty::init();
			files_config::setup()?;

			match cmd {
				CommandCache::Clear => {
					cache::Cache::clear()?;
				}
			}
		}

		Command::Env => {
			files_tty::init();
			files_term::setup()?;
			files_config::setup()?;
			outln!("{}", env::Env::print().await?)?;
		}
	}

	Ok(())
}
