#!/usr/bin/env bash
# Remove files and (optionally) its config.
set -euo pipefail

PREFIX=${PREFIX:-$HOME/.local}
BIN_DIR=$PREFIX/bin
CONFIG_HOME=${XDG_CONFIG_HOME:-$HOME/.config}
CONFIG_DIR=$CONFIG_HOME/files
DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}
STATE_HOME=${XDG_STATE_HOME:-$HOME/.local/state}

say() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }

say "Removing $BIN_DIR/files"
rm -f "$BIN_DIR/files"

say "Removing desktop entry"
rm -f "$DATA_HOME/applications/files.desktop"

say "Removing generated palette"
rm -f "$STATE_HOME/files/palette.toml"

if [ -d "$CONFIG_DIR" ]; then
	read -r -p "Remove config directory $CONFIG_DIR? [y/N] " answer
	case $answer in
		y|Y)
			rm -rf "$CONFIG_DIR"
			say "Config removed"
			;;
		*) say "Keeping config in $CONFIG_DIR" ;;
	esac
fi

say "Done."
