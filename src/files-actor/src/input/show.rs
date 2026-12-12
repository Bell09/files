use std::ops::DerefMut;

use anyhow::Result;
use files_config::{THEME, FILES};
use files_macro::{act, render, succ};
use files_parser::input::ShowForm;
use files_shared::data::Data;
use files_shim::ratatui::Padable;

use crate::{Actor, Ctx};

pub struct Show;

impl Actor for Show {
	type Form = ShowForm;

	const NAME: &str = "show";

	fn act(cx: &mut Ctx, Self::Form { mut opt }: Self::Form) -> Result<Data> {
		act!(input:close, cx)?;

		let area = cx.mgr.area(opt.position).padding(cx.input.padding());
		let input = &mut cx.input;
		input.main.name = opt.name.clone();
		input.main.title = opt.title.clone();
		input.main.position = opt.position;
		input.main.visible = true;

		opt.styles = (&THEME.input).into();
		opt.blinking = FILES.input.cursor_blink;
		*input.main.deref_mut() = files_widgets::input::Input::new(opt)?;
		input.main.repos(area);

		succ!(render!());
	}
}
