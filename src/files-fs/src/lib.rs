extern crate self as files_fs;

files_macro::mod_pub!(cha file mounts path engine trash);

files_macro::mod_flat!(auth cwd entries filter fns hash normalizer op sorter sorting splatter stage url xdg);

pub fn init() {
	CWD.init(<_>::default());

	mounts::init();

	Xdg::load();
}
