use files_config::FILES;

pub(super) struct RatermOption {
	pub mouse: bool,
}

impl Default for RatermOption {
	fn default() -> Self { Self { mouse: !FILES.mgr.mouse_events.get().is_empty() } }
}
