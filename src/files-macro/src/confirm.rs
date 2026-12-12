#[macro_export]
macro_rules! confirm {
	($cx:ident, $cfg:expr) => {{
		let token = files_shared::CompletionToken::default();
		match $crate::act!(confirm:show, $cx, files_parser::confirm::ShowForm { cfg: $cfg, token: token.clone() }) {
			Ok(_) => Ok(token),
			Err(e) => Err(e)
		}
	}};
}
