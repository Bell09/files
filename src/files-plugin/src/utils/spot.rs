use mlua::{AnyUserData, Function, Lua, Table};
use files_binding::elements::{Edge, Spatial};
use files_config::THEME;
use files_core::spot::SpotLock;
use files_proxy::MgrProxy;
use files_widgets::Renderable;

use super::Utils;

impl Utils {
	pub(super) fn spot_table(lua: &Lua) -> mlua::Result<Function> {
		lua.create_function(|_, (t, table): (mlua::Table, AnyUserData)| {
			let mut lock = SpotLock::try_from(t)?;
			let mut table = files_binding::elements::Table::try_from(&table)?;

			let area = table.area();
			table.set_area(area.padding(ratatui_widgets::block::Padding::uniform(1)));

			lock.data = vec![
				Renderable::Clear(Default::default()).with_area(area),
				Renderable::Border(files_binding::elements::Border {
					area,
					edge: Edge(ratatui_widgets::borders::Borders::ALL),
					r#type: ratatui_widgets::borders::BorderType::Rounded,
					style: THEME.spot.border.get().into(),
					merge: Default::default(),
					titles: vec![(
						ratatui_widgets::block::TitlePosition::Top,
						ratatui_core::text::Line::raw("Spot").centered().style(THEME.spot.title.get()),
					)],
				}),
				Renderable::Table(Box::new(table)),
			];
			MgrProxy::update_spotted(lock);

			Ok(())
		})
	}

	pub(super) fn spot_widgets(lua: &Lua) -> mlua::Result<Function> {
		lua.create_function(|_, (t, widgets): (Table, Vec<Renderable>)| {
			let mut lock = SpotLock::try_from(t)?;
			lock.data = widgets;

			MgrProxy::update_spotted(lock);
			Ok(())
		})
	}
}
