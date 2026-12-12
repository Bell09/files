files_macro::mod_flat!(entries entry lua trash_id);

#[cfg(trash_unix)]
files_macro::mod_flat!(common);

#[cfg(target_os = "macos")]
files_macro::mod_flat!(macos);

#[cfg(windows)]
files_macro::mod_flat!(windows);

#[cfg(trash_freedesktop)]
files_macro::mod_flat!(freedesktop);

#[cfg(trash_unsupported)]
files_macro::mod_flat!(unsupported);

#[cfg(not(trash_unsupported))]
files_macro::mod_flat!(traits);
