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
- **Lua plugins**, vendored in this repo so a fresh install works offline:
  `gvfs` (mounts), `mount`, `file-actions`, `ucp` (universal copy/paste),
  `ouch` (archives), `thumbnail`, and `no-status` (extra rows for the list).
- **No border chrome** by default — just the panes.

## Install

Requirements: Rust 1.95+ (the installer uses `cargo`), and a Unix-like OS.

```sh
git clone https://github.com/Bell09/files.git
cd files
./install.sh
```

The installer:

1. builds the `files` binary (release) and installs it to `~/.local/bin`,
2. installs the config to `~/.config/files`,
3. installs the vendored plugins to `~/.config/files/plugins`, and
4. adds a `Files` desktop entry.

Useful flags:

| Flag | Meaning |
| --- | --- |
| `--force` | overwrite existing config files (they get a `.bak` copy) |
| `--no-build` | reuse an already-built `src/target/release/files` |
| `PREFIX=/usr/local ./install.sh` | install the binary somewhere else |

Then run:

```sh
files
```

To remove it again: `./uninstall.sh`.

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
| `plugins/*.files` | plugins bundled with `files` |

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

`files` is a fork of an MIT-licensed terminal file manager engine; the original
copyright notice is preserved in [LICENSE](LICENSE). The vendored plugins keep
their own licenses next to their sources.

## License

MIT — see [LICENSE](LICENSE).
