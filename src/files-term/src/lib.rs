mod macros;

files_macro::mod_flat!(dimension error semaphore term timeout);

files_macro::mod_pub!(event parser restorer source stream terminal waker);

pub fn setup() -> anyhow::Result<()> {
	TERM.init(terminal::Terminal::new(&files_tty::TTY)?);

	Ok(())
}
