files_macro::mod_pub!(shm);

#[cfg(target_os = "macos")]
files_macro::mod_flat!(cf_dict cf_string disk_arbitration io_kit);

#[cfg(windows)]
files_macro::mod_flat!(com);
