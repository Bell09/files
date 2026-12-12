use anyhow::Result;
use files_actor::Ctx;
use files_config::{THEME, build_flavor};
use files_dds::Pubsub;
use files_emulator::EMULATOR;
use files_macro::{act, log_if_err, render, succ};
use files_parser::VoidForm;
use files_scheduler::NotifyProxy;
use files_shared::data::Data;
use files_shim::serde::Overlay;

use crate::Actor;

pub struct Theme;

impl Actor for Theme {
	type Form = VoidForm;

	const NAME: &str = "theme";

	fn act(cx: &mut Ctx, _: Self::Form) -> Result<Data> {
		match build_flavor(EMULATOR.light().unwrap_or_default()) {
			Ok(theme) => THEME.overlay(theme),
			Err(e) => succ!(NotifyProxy::push_error("Theme load failed", format!("{e:#}"))),
		};

		files_plugin::theme::reset()?;
		log_if_err!(Pubsub::pub_after_theme());

		act!(mgr:peek, cx, true)?;
		if cx.tab().spot.visible() {
			act!(mgr:spot, cx, true)?;
		}

		succ!(render!());
	}
}
