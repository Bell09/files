use files_macro::impl_data_any;
use files_shared::url::UrlBuf;

#[derive(Clone, Debug)]
pub struct DisplaceOpt {
	pub to:   Result<UrlBuf, files_shim::fs::Error>,
	pub from: UrlBuf,
}

impl_data_any!(DisplaceOpt);
