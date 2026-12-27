# files

A fast, keyboard-driven file manager for the terminal, with automatic
wallpaper-palette theming from **pywal**, **wallust** and **matugen**.

![status](https://img.shields.io/badge/rust-1.95%2B-orange)

`files` is a Rust TUI: three panes (parent / current / preview), async I/O,
image previews, a Lua plugin system, and a config that stays out of your way.
The UI recolours itself from your desktop's wallpaper palette automatically, so
a rice stays consistent without pointing every app at the same theme by hand.

## Features

- **Wallpaper-aware theming** — detects pywal, wallust and matugen palettes
  (including template outputs declared in their configs) and maps the newest
  valid 16-colour palette onto the UI at startup.
- **Three-pane miller layout** with preview, tabs, and per-pane ratios.
- **Async everything** — directory loading, previews, file operations and
  search never block the UI.
- **Image, video, PDF, archive and code previews** out of the box.
- **Phone and camera auto-mount** — Android phones (MTP), cameras
  (PTP/gphoto2) and iOS devices (AFC) are detected when connected, mounted
  through gvfs and opened in a new tab automatically.
- **Lua plugins**, vendored in this repo so a fresh install works offline.
  They ship as one merged module, `plugins/features.features/main.lua`,
  with `gvfs` (mounts), `mount`, `file-actions`, `ucp` (universal
  copy/paste), `ouch` (archives), `thumbnail`, and `no-status` inside it;
  select a feature with `plugin features -- <name> ...`.
- **No border chrome** by default — just the panes.

## Install

Linux x86_64, no Rust toolchain needed — the installer downloads the latest
release binary:

```sh
curl -fsSL https://github.com/Bell09/files/releases/latest/download/install.sh | sh
```

You can also clone and run the installer from the checkout:

```sh
git clone https://github.com/Bell09/files.git
cd files
./install.sh
```

The installer falls back to `gh release download` if `curl` cannot reach
GitHub.

The installer:

1. installs the `files` binary to `~/.local/bin`,
2. installs the config to `~/.config/files` (existing files are kept),
3. installs the vendored plugins to `~/.config/files/plugins`,
4. adds a `Files` desktop entry, and
5. scans for required and optional tools (`ffmpeg`, `jq`, `7z`, `fd`, `rg`,
   `fzf`, `pdftoppm`, clipboard) and installs what is missing.

Useful flags:

| Flag | Meaning |
| --- | --- |
| `--system` | install to `/usr/local/bin` instead |
| `--version 26.9.1` | install a specific release |
| `--uninstall` | remove the binary, desktop entry and generated palette |
| `FILES_INSTALL_DIR=... ./install.sh` | install the binary somewhere else |

Then run:

```sh
files
```

To remove it again: `sh install.sh --uninstall`.

## Dependencies

The installer scans for these and installs whatever is missing through the
system package manager (`pacman`, `apt-get`, `dnf`, `yum`, `zypper`, `apk`).

Recommended — installed when missing, but `files` runs without them:

| Tool | Package(s) | Used for |
| --- | --- | --- |
| `ffmpeg` / `ffprobe` | `ffmpeg` | video and audio previews, thumbnails |
| `jq` | `jq` | `gvfs` plugin (mount handling) |
| `7z` | `p7zip`, `p7zip-full`, `7zip` | archive preview and extraction |
| `fd` | `fd`, `fd-find` | fast file search |
| `rg` | `ripgrep` | fast content search |
| `fzf` | `fzf` | fuzzy path jumping |
| `pdftoppm` | `poppler`, `poppler-utils` | PDF page previews |
| `wl-copy` / `xclip` / `xsel` | `wl-clipboard`, `xclip` | system clipboard copy/paste |

Only missing tools are installed (`--needed`, never a system upgrade). If a
package cannot be installed, the installer reports what is missing and what it
would have enabled, then keeps going.

Phone and camera detection uses `gio` (part of GLib) together with the GVFS MTP
backend and `libmtp`: install `gvfs-mtp` on Arch/Fedora or `gvfs-backends` on
Debian/Ubuntu (plus the `glib2` / `libglib2.0-bin` and `libmtp` packages if
`gio` or MTP support is missing). The `gvfs` plugin mounts the device and opens
it in a new tab; to turn this automatic behaviour off, replace
`require("features"):setup()` in `init.lua` with
`require("features"):setup({ auto_mount_mtp = false })`.

## Build from source

```sh
cd src
cargo build --release -p files-fm
./target/release/files
```

`./release.sh` packages a new release tarball and prints the checksum to
publish with it.

## Wallpaper palettes

No configuration needed. On every start `files` looks for the newest valid
palette and writes a theme overlay to
`$XDG_STATE_HOME/files/palette.toml` (usually `~/.local/state/files/palette.toml`).
That overlay is merged *on top of* your `theme.toml`, so colours follow the
wallpaper while symbols, icons and layout remain yours.

| Tool | Palette sources |
| --- | --- |
| **pywal** | `$XDG_CACHE_HOME/wal/colors.json`, `wal/colors` |
| **wallust** | `$XDG_CACHE_HOME/wallust/colors.json`, `wallust/colors`, plus any JSON `target`/`dst` declared in `~/.config/wallust/wallust.toml` |
| **matugen** | `colors.json` in its cache/config/data dirs, plus any JSON `output_path` declared in `~/.config/matugen/config.toml` |

Accepted formats: pywal/wallust `colors.color0..color15` JSON, plain 16-line
`colors` files, matugen base16 (`base00..base0F`) JSON, and matugen Material
role JSON (flat or under `colors` / `schemes.dark` / `schemes.light`).

Restart `files` after changing the wallpaper to pick up the new palette.
Removing the palette tool (or its cache) removes the overlay on the next start.

## Configuration

Everything lives in `~/.config/files`:

| File | Purpose |
| --- | --- |
| `files.toml` | behaviour: previews, openers, layout, sorting |
| `keymap.toml` | key bindings |
| `theme.toml` | colours, icons, borders (your choices win over the palette overlay) |
| `init.lua` | Lua setup and plugin configuration |
| `plugins/features.features` | the bundled plugins (`gvfs`, `mount`, `file-actions`, `ucp`, `ouch`, `thumbnail`, `no-status`) in one `main.lua` |

Plugins and flavors are directories named `<name>.features`; the `.features`
suffix is what the loader looks for. The installer renames any old `.files`
directories it finds, so upgrades need no manual steps.

The config directory can be moved with `FILES_CONFIG_HOME`.

Default keys worth knowing:

| Key | Action |
| --- | --- |
| `hjkl` / arrows | move |
| `Enter` / `l` | open |
| `Space` | select |
| `y` / `p` | copy / paste through the system clipboard (`ucp`) |
| `x` | cut |
| `C` | compress with `ouch` |
| `~` / `F1` | help |

## Development

```sh
cd src
cargo build --release -p files-fm
cargo run --release -p files-fm -- /some/dir
```

Third-party components and their licenses are listed in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## License

MIT — see [LICENSE](LICENSE).
