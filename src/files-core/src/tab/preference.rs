use std::sync::Arc;

use files_config::FILES;
use files_fs::{FilesSorter, SortBy, SortFallback};

#[derive(Clone, PartialEq)]
pub struct Preference {
	// Display
	pub name:        String,
	pub linemode:    Arc<String>,
	pub show_hidden: bool,

	// Sorting
	pub sort_by:        SortBy,
	pub sort_sensitive: bool,
	pub sort_reverse:   bool,
	pub sort_dir_first: bool,
	pub sort_translit:  bool,
	pub sort_fallback:  SortFallback,
}

impl Default for Preference {
	fn default() -> Self {
		Self {
			// Display
			name:        String::new(),
			linemode:    FILES.mgr.linemode.load_full(),
			show_hidden: FILES.mgr.show_hidden.get(),

			// Sorting
			sort_by:        FILES.mgr.sort_by.get(),
			sort_sensitive: FILES.mgr.sort_sensitive.get(),
			sort_reverse:   FILES.mgr.sort_reverse.get(),
			sort_dir_first: FILES.mgr.sort_dir_first.get(),
			sort_translit:  FILES.mgr.sort_translit.get(),
			sort_fallback:  FILES.mgr.sort_fallback.get(),
		}
	}
}

impl From<&Preference> for FilesSorter {
	fn from(value: &Preference) -> Self {
		Self {
			by:        value.sort_by,
			sensitive: value.sort_sensitive,
			reverse:   value.sort_reverse,
			dir_first: value.sort_dir_first,
			translit:  value.sort_translit,
			fallback:  value.sort_fallback,
		}
	}
}
