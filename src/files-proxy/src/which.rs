use tokio::sync::mpsc;
use files_config::keymap::ChordArc;
use files_core::which::WhichOpt;
use files_macro::{emit, relay};
use files_shared::Layer;

pub struct WhichProxy;

impl WhichProxy {
	pub async fn activate(cands: Vec<ChordArc>, silent: bool) -> Option<ChordArc> {
		let (tx, mut rx) = mpsc::unbounded_channel();
		emit!(Call(relay!(which:activate).with_any("opt", WhichOpt {
			tx: Some(tx),
			layer: Layer::Null,
			cands,
			times: 0,
			silent,
		})));
		rx.recv().await?
	}
}
