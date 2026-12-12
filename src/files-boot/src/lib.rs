files_macro::mod_flat!(args boot);

use clap::Parser;
use files_shared::id::Id;
use files_shim::cell::RoCell;

pub static ID: RoCell<Id> = RoCell::new();
pub static ARGS: RoCell<Args> = RoCell::new();
pub static BOOT: RoCell<Boot> = RoCell::new();

pub fn setup() -> Result<(), clap::Error> {
	ARGS.init(<_>::try_parse()?);
	ID.init(ARGS.client_id.unwrap_or_else(Id::unique));

	BOOT.init(<_>::from(&*ARGS)); // Initialize after ID
	Ok(())
}

pub fn init_default() {
	ARGS.with(<_>::default);
	ID.init(ARGS.client_id.unwrap_or_else(Id::unique));

	BOOT.with(<_>::default); // Initialize after ID
}
