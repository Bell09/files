files_macro::mod_flat!(conn demand metadata read_dir sftp);

static CONN: files_shim::cell::RoCell<
	parking_lot::Mutex<
		hashbrown::HashMap<
			&'static files_config::vfs::ServiceSftp,
			&'static deadpool::managed::Pool<Conn>,
		>,
	>,
> = files_shim::cell::RoCell::new();

pub(super) fn init() { CONN.init(Default::default()); }
