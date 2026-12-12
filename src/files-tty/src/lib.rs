files_macro::mod_flat!(handle lua reader tty writer);

files_macro::mod_pub!(sequence);

pub static TTY: files_shim::cell::RoCell<Tty> = files_shim::cell::RoCell::new();

pub fn init() { TTY.with(<_>::default); }
