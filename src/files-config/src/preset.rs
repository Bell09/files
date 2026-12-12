use crate::{Files, keymap::Keymap, theme::Theme, vfs::Vfs};

pub(crate) struct Preset;

impl Preset {
	pub(super) fn files() -> Result<Files, toml::de::Error> {
		toml::from_str(&files_macro::config_preset!("files"))
	}

	pub(super) fn keymap() -> Result<Keymap, toml::de::Error> {
		toml::from_str(&files_macro::config_preset!("keymap"))
	}

	pub(super) fn vfs() -> Result<Vfs, toml::de::Error> {
		toml::from_str(&files_macro::config_preset!("vfs"))
	}

	pub(super) fn theme(light: bool) -> Result<Theme, toml::de::Error> {
		toml::from_str(&if light {
			files_macro::theme_preset!("light")
		} else {
			files_macro::theme_preset!("dark")
		})
	}
}
