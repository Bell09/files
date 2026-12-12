use anyhow::Result;
use files_macro::succ;
use files_parser::VoidForm;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct Suspend;

impl Actor for Suspend {
	type Form = VoidForm;

	const NAME: &str = "suspend";

	fn act(_: &mut Ctx, _: Self::Form) -> Result<Data> {
		#[cfg(unix)]
		if !files_shared::session_leader() {
			unsafe {
				libc::raise(libc::SIGTSTP);
			}
		}
		succ!();
	}
}
