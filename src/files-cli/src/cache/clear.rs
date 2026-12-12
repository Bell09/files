use files_config::FILES;
use files_fs::Xdg;
use files_macro::outln;

use crate::cache::Cache;

impl Cache {
	pub(crate) fn clear() -> anyhow::Result<()> {
		if FILES.preview.cache_dir == *Xdg::temp_dir() {
			outln!("Clearing cache directory: \n{:?}", FILES.preview.cache_dir)?;
			std::fs::remove_dir_all(&FILES.preview.cache_dir)?;
		} else {
			outln!(
				"You've changed the default cache directory, for your data's safety, please clear it manually: \n{:?}",
				FILES.preview.cache_dir
			)?;
		}

		Ok(())
	}
}
