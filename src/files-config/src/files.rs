use anyhow::{Context, Result};
use serde::Deserialize;
use files_codegen::{DeserializeOver, DeserializeOver1};
use files_fs::{Xdg, ok_or_not_found};

use crate::{mgr, open, opener, plugin, popup, preview, tasks, which};

#[derive(Deserialize, DeserializeOver, DeserializeOver1)]
pub struct Files {
	pub mgr:            mgr::Mgr,
	pub preview:        preview::Preview,
	pub opener:         opener::Opener,
	pub open:           open::Open,
	pub tasks:          tasks::Tasks,
	pub plugin:         plugin::Plugin,
	pub input:          popup::Input,
	pub(crate) confirm: popup::Confirm,
	pub pick:           popup::Pick,
	pub which:          which::Which,
}

impl Files {
	pub(super) fn read() -> Result<String> {
		let p = Xdg::config_dir().join("files.toml");
		ok_or_not_found(std::fs::read_to_string(&p))
			.with_context(|| format!("Failed to read config {p:?}"))
	}
}
