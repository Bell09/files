extern crate self as files_actor;

files_macro::mod_pub!(app cmp confirm core help input lives mgr notify pick spot tasks which);

files_macro::mod_flat!(actor context);

pub fn init() { lives::init(); }
