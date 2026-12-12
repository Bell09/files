use mlua::{Lua, Table, UserData};
use files_codegen::FromLuaOwned;
use files_fs::file::File;
use files_macro::impl_data_any;
use files_shared::{path::PathBufDyn, url::UrlBuf};

#[derive(Clone, FromLuaOwned, UserData)]
pub(super) struct FilesOp(files_fs::FilesOp);

impl_data_any!(FilesOp => files_fs::FilesOp; from_into_lua = inherit);

impl From<FilesOp> for files_fs::FilesOp {
	fn from(op: FilesOp) -> Self { op.0 }
}

impl AsRef<files_fs::FilesOp> for FilesOp {
	fn as_ref(&self) -> &files_fs::FilesOp { &self.0 }
}

impl FilesOp {
	pub(super) fn part(_: &Lua, t: Table) -> mlua::Result<Self> {
		let id = t.raw_get("id")?;
		let url = t.raw_get("url")?;
		let files: Table = t.raw_get("files")?;

		Ok(Self(files_fs::FilesOp::Part(
			url,
			files.sequence_values().collect::<mlua::Result<Vec<_>>>()?,
			id,
		)))
	}

	pub(super) fn done(_: &Lua, t: Table) -> mlua::Result<Self> {
		let id = t.raw_get("id")?;
		let file = t.raw_get("file")?;

		Ok(Self(files_fs::FilesOp::Done(file, id)))
	}

	pub(super) fn size(_: &Lua, t: Table) -> mlua::Result<Self> {
		let url: UrlBuf = t.raw_get("url")?;
		let sizes: Table = t.raw_get("sizes")?;

		Ok(Self(files_fs::FilesOp::Size(url, sizes.pairs().collect::<mlua::Result<_>>()?)))
	}

	pub(super) fn upsert(_: &Lua, t: Table) -> mlua::Result<Self> {
		let url: UrlBuf = t.raw_get("url")?;
		let files: Table = t.raw_get("files")?;
		let files = files.pairs::<PathBufDyn, File>().collect::<mlua::Result<_>>()?;

		Ok(Self(files_fs::FilesOp::Upserting(url, files)))
	}
}
