use tokio::sync::mpsc;
use files_dds::Pubsub;
use files_macro::{emit, log_if_err, relay};
use files_shim::strum::IntoStr;
use files_widgets::input::{InputEvent, InputOpt};

pub struct InputProxy;

impl InputProxy {
	pub fn show(mut opt: InputOpt) -> mpsc::UnboundedReceiver<InputEvent> {
		let (tx, rx) = mpsc::unbounded_channel();
		opt = opt.with_cb(move |event| {
			log_if_err!(Pubsub::pub_after_input((&event).into_str(), event.value()));
			tx.send(event).ok();
		});

		emit!(Call(relay!(input:show).with_any("opt", opt)));
		rx
	}
}
