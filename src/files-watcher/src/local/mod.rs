files_macro::mod_flat!(linked local);

pub static LINKED: files_shim::cell::RoCell<parking_lot::RwLock<Linked>> =
	files_shim::cell::RoCell::new();

pub(super) fn init() { LINKED.with(<_>::default); }
