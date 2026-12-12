#!/usr/bin/env bash
# Build and install files.
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
PREFIX=${PREFIX:-$HOME/.local}
BIN_DIR=$PREFIX/bin
CONFIG_HOME=${XDG_CONFIG_HOME:-$HOME/.config}
CONFIG_DIR=$CONFIG_HOME/files
DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}
DESKTOP_DIR=$DATA_HOME/applications

FORCE=0
NO_BUILD=0
for arg in "$@"; do
	case $arg in
		--force) FORCE=1 ;;
		--no-build) NO_BUILD=1 ;;
		-h|--help)
			sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'
			exit 0
			;;
		*) echo "unknown option: $arg" >&2; exit 1 ;;
	esac
done

say() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

if [ "$NO_BUILD" = 0 ]; then
	command -v cargo >/dev/null 2>&1 ||
		die "cargo is required to build files (install Rust 1.95+ or pass --no-build)"
	say "Building files (first build can take a few minutes)"
	(
		cd "$ROOT/src"
		CARGO_PROFILE_RELEASE_LTO=false \
		CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16 \
			cargo build --release -p files-fm
	)
fi

BIN=$ROOT/src/target/release/files
[ -x "$BIN" ] || die "binary not found at $BIN"

say "Installing $BIN_DIR/files"
install -Dm755 "$BIN" "$BIN_DIR/files"

say "Installing config to $CONFIG_DIR"
mkdir -p "$CONFIG_DIR"
for f in files.toml keymap.toml theme.toml init.lua; do
	src=$ROOT/config/$f
	dst=$CONFIG_DIR/$f
	if [ -e "$dst" ] && [ "$FORCE" = 0 ]; then
		cmp -s "$src" "$dst" || printf '    keeping %s (use --force to replace)\n' "$f"
		continue
	fi
	if [ -e "$dst" ]; then
		cp -p "$dst" "$dst.bak"
	fi
	install -m644 "$src" "$dst"
done

say "Installing plugins to $CONFIG_DIR/plugins"
mkdir -p "$CONFIG_DIR/plugins"
for p in "$ROOT"/plugins/*.files; do
	name=$(basename "$p")
	rm -rf "${CONFIG_DIR:?}/plugins/$name"
	cp -R "$p" "$CONFIG_DIR/plugins/$name"
done

say "Installing desktop entry"
mkdir -p "$DESKTOP_DIR"
cat >"$DESKTOP_DIR/files.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=Files
GenericName=File Manager
Comment=Terminal file manager
Exec=files %f
Icon=system-file-manager
Terminal=true
Categories=System;FileManager;
MimeType=inode/directory;
Keywords=files;manager;terminal;
DESKTOP
chmod 644 "$DESKTOP_DIR/files.desktop"

case ":$PATH:" in
	*":$BIN_DIR:"*) ;;
	*) say "Note: add $BIN_DIR to your PATH to run 'files' from anywhere" ;;
esac

for tool in wal wallust matugen; do
	if [ -e "${XDG_CACHE_HOME:-$HOME/.cache}/$tool/colors.json" ]; then
		say "Wallpaper palette detected: $tool"
	fi
done

say "Done. Run: files"
