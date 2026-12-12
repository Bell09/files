files_macro::mod_pub!(ember);

files_macro::mod_flat!(client payload pubsub pump server state stream);

pub fn init() {
	let (tx, rx) = tokio::sync::mpsc::unbounded_channel();

	// Client
	PEERS.with(<_>::default);
	QUEUE_TX.init(tx);
	QUEUE_RX.init(rx);

	// Server
	CLIENTS.with(<_>::default);
	STATE.with(<_>::default);

	// Pubsub
	LOCAL.with(<_>::default);
	REMOTE.with(<_>::default);

	// Env
	unsafe {
		if let Some(s) = std::env::var("FILES_ID").ok().filter(|s| !s.is_empty()) {
			std::env::set_var("FILES_PID", s);
		}
		std::env::set_var("FILES_ID", files_boot::ID.to_string());
		std::env::set_var(
			"FILES_LEVEL",
			(std::env::var("FILES_LEVEL").unwrap_or_default().parse().unwrap_or(0u16) + 1).to_string(),
		);
	}
}

pub fn serve() {
	init();
	Pump::serve();
	Client::serve();
}

pub async fn shutdown() { Pump::shutdown().await; }
