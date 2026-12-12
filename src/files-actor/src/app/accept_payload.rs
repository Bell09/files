use anyhow::Result;
use mlua::IntoLua;
use files_actor::lives::Lives;
use files_binding::runtime_scope;
use files_dds::{LOCAL, Payload, REMOTE};
use files_macro::{error, succ};
use files_plugin::LUA;
use files_shared::data::Data;

use crate::{Actor, Ctx};

pub struct AcceptPayload;

impl Actor for AcceptPayload {
	type Form = Payload<'static>;

	const NAME: &str = "accept_payload";

	fn act(cx: &mut Ctx, payload: Payload) -> Result<Data> {
		let kind = payload.body.kind();
		let lock = if payload.receiver == 0 || payload.receiver != payload.sender {
			REMOTE.read()
		} else {
			LOCAL.read()
		};

		let Some(handlers) = lock.get(kind).filter(|&m| !m.is_empty()).cloned() else { succ!() };
		drop(lock);

		let kind = kind.to_owned();
		succ!(Lives::scope(cx.core, |_| {
			let body = payload.body.into_lua(&LUA)?;
			for (name, cb) in handlers {
				if let Err(e) = runtime_scope!(LUA, &name, cb.call::<()>(body.clone())) {
					error!("Failed to run `{kind}` event handler in your `{name}` plugin: {e}");
				}
			}
			Ok(())
		})?);
	}
}
