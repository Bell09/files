files_macro::mod_flat!(common);

#[cfg(unix)]
files_macro::mod_flat!(unix);

#[cfg(windows)]
files_macro::mod_flat!(windows);

#[cfg(not(any(unix, windows)))]
files_macro::mod_flat!(unsupported);
