#!/bin/sh
# Install or remove the latest files release binary and its runtime
# dependencies.
#
#   curl -fsSL https://github.com/Bell09/files/releases/latest/download/install.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/Bell09/files/main/install.sh | sh
#   sh install.sh --system
#   FILES_VERSION=26.9.1 sh install.sh
#   sh install.sh --uninstall
#
# The repository is private, so downloading a release needs GitHub access:
# either `GH_TOKEN` in the environment, or the GitHub CLI (`gh`) signed in.
# The script falls back to `gh release download` automatically.
set -eu

REPO="Bell09/files"
ASSET="files-x86_64-linux.tar.gz"
BIN="files"
DEPS="ffmpeg jq"
INSTALL_DIR="${FILES_INSTALL_DIR:-}"
VERSION="${FILES_VERSION:-}"
SYSTEM=0
UNINSTALL=0

usage() {
    cat <<'EOF'
Usage: install.sh [--system] [--version VERSION] [--uninstall]

  --system            install to /usr/local/bin (uses sudo when needed)
  --version VERSION   install a specific release, for example 26.9.1
  --uninstall         remove the files binary, desktop entry and generated
                      palette; ~/.config/files is left untouched

Environment:
  FILES_INSTALL_DIR   destination directory (default: ~/.local/bin)
  FILES_VERSION       same as --version
  GH_TOKEN            token used when downloading from the private repo
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --system) SYSTEM=1 ;;
        --uninstall) UNINSTALL=1 ;;
        --version)
            shift
            [ $# -gt 0 ] || { echo "install.sh: --version needs a value" >&2; exit 1; }
            VERSION="$1"
            ;;
        -h|--help) usage; exit 0 ;;
        *) echo "install.sh: unknown option $1" >&2; usage >&2; exit 1 ;;
    esac
    shift
done

fail() {
    echo "install.sh: $*" >&2
    exit 1
}

if [ -z "$INSTALL_DIR" ]; then
    if [ "$SYSTEM" -eq 1 ]; then
        INSTALL_DIR="/usr/local/bin"
    else
        INSTALL_DIR="$HOME/.local/bin"
    fi
fi

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/files"
DESKTOP_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/files"

# --- uninstall --------------------------------------------------------------

remove_file() {
    target="$1"
    if [ ! -e "$target" ] && [ ! -L "$target" ]; then
        return 0
    fi
    if [ -w "$(dirname "$target")" ]; then
        rm -f "$target"
    elif command -v sudo >/dev/null 2>&1; then
        sudo rm -f "$target"
    else
        fail "$target is not writable and sudo is missing"
    fi
}

uninstall() {
    bin="$INSTALL_DIR/$BIN"

    if [ -e "$bin" ] || [ -L "$bin" ]; then
        remove_file "$bin"
        echo "Removed $bin."
    else
        echo "install.sh: $bin was not installed; nothing to remove there."
    fi

    remove_file "$DESKTOP_DIR/files.desktop"
    remove_file "$STATE_DIR/palette.toml"

    echo "Configuration was left untouched."
    echo "  Settings: $CONFIG_DIR"
}

if [ "$UNINSTALL" -eq 1 ]; then
    uninstall
    exit 0
fi

# --- platform checks --------------------------------------------------------

[ "$(uname -s)" = "Linux" ] || fail "only Linux is supported"
case "$(uname -m)" in
    x86_64|amd64) ;;
    *) fail "prebuilt binaries are x86_64 only, build from source instead" ;;
esac

command -v sha256sum >/dev/null 2>&1 || fail "sha256sum is required"
command -v tar >/dev/null 2>&1 || fail "tar is required"

if ! command -v curl >/dev/null 2>&1 && ! command -v gh >/dev/null 2>&1; then
    fail "curl or the GitHub CLI (gh) is required to download the release"
fi

if [ -z "$VERSION" ]; then
    base="https://github.com/$REPO/releases/latest/download"
    tag=""
else
    base="https://github.com/$REPO/releases/download/v${VERSION#v}"
    tag="v${VERSION#v}"
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM

# --- dependency detection ---------------------------------------------------

detect_pkg_manager() {
    # Return the package manager name, one per line. Order matters: prefer
    # the most specific match first.
    if command -v pacman >/dev/null 2>&1; then
        echo "pacman"
        return 0
    fi
    if command -v apt-get >/dev/null 2>&1; then
        echo "apt-get"
        return 0
    fi
    if command -v dnf >/dev/null 2>&1; then
        echo "dnf"
        return 0
    fi
    if command -v yum >/dev/null 2>&1; then
        echo "yum"
        return 0
    fi
    if command -v zypper >/dev/null 2>&1; then
        echo "zypper"
        return 0
    fi
    if command -v apk >/dev/null 2>&1; then
        echo "apk"
        return 0
    fi
    return 1
}

have_sudo() {
    command -v sudo >/dev/null 2>&1
}

run_as_root() {
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    elif have_sudo; then
        sudo "$@"
    else
        return 1
    fi
}

# Install missing runtime dependencies. Returns 0 on success, 1 on failure.
install_deps() {
    missing=""
    for dep in $DEPS; do
        command -v "$dep" >/dev/null 2>&1 || missing="$missing $dep"
    done
    [ -n "$missing" ] || return 0

    pkg_manager=$(detect_pkg_manager) || {
        echo "install.sh: missing runtime dependencies:$missing" >&2
        echo "install.sh: no supported package manager found (tried pacman, apt-get, dnf, yum, zypper, apk)" >&2
        echo "install.sh: install them manually, for example: sudo <pkg-manager> install$missing" >&2
        return 1
    }

    case "$pkg_manager" in
        pacman)
            # Full upgrade: a partial 'pacman -Sy' can leave installed
            # packages on older libraries and break the system.
            cmd="pacman -Syu --needed --noconfirm$missing"
            ;;
        apt-get)
            cmd="apt-get update && apt-get install -y$missing"
            ;;
        dnf)
            cmd="dnf install -y$missing"
            ;;
        yum)
            cmd="yum install -y$missing"
            ;;
        zypper)
            cmd="zypper install -y$missing"
            ;;
        apk)
            cmd="apk add$missing"
            ;;
        *)
            echo "install.sh: unsupported package manager: $pkg_manager" >&2
            echo "install.sh: install the dependencies manually:$missing" >&2
            return 1
            ;;
    esac

    echo "Installing runtime dependencies:$missing via $pkg_manager..."
    if ! run_as_root sh -c "$cmd"; then
        echo "install.sh: failed to install dependencies:$missing via $pkg_manager" >&2
        echo "install.sh: try installing them manually, then re-run this script" >&2
        return 1
    fi

    # Re-check after install.
    missing=""
    for dep in $DEPS; do
        command -v "$dep" >/dev/null 2>&1 || missing="$missing $dep"
    done
    [ -z "$missing" ] || {
        echo "install.sh: dependencies still missing after install:$missing" >&2
        return 1
    }
    return 0
}

# Verify each dependency actually runs.
verify_deps() {
    for dep in $DEPS; do
        case "$dep" in
            ffmpeg)
                "$dep" -version >/dev/null 2>&1 || {
                    echo "install.sh: $dep is installed but does not run (ffmpeg -version failed)" >&2
                    return 1
                }
                ;;
            jq)
                "$dep" --version >/dev/null 2>&1 || {
                    echo "install.sh: $dep is installed but does not run (jq --version failed)" >&2
                    return 1
                }
                ;;
        esac
    done
    return 0
}

# --- install files binary ---------------------------------------------------

# Download a release asset with curl, or with the GitHub CLI when the repo is
# private. $1 is the asset name, $2 the destination path.
download() {
    asset="$1"
    out="$2"
    url="$base/$asset"
    err="$tmp/download.err"

    if command -v curl >/dev/null 2>&1; then
        if curl -fL --retry 3 --connect-timeout 20 -o "$out" "$url" 2>"$err"; then
            return 0
        fi
    fi

    # The repository is private, so plain curl gets a 404. Fall back to the
    # GitHub CLI, which is already authenticated when the user has run
    # `gh auth login`.
    if command -v gh >/dev/null 2>&1; then
        if [ -n "$tag" ]; then
            gh release download "$tag" --repo "$REPO" --pattern "$asset" --dir "$tmp" --clobber >/dev/null 2>&1
        else
            gh release download --repo "$REPO" --pattern "$asset" --dir "$tmp" --clobber >/dev/null 2>&1
        fi && {
            if [ "$tmp/$asset" != "$out" ]; then
                cp -f "$tmp/$asset" "$out" || return 1
            fi
            return 0
        }
    fi

    if [ -s "$err" ]; then
        if grep -q "Could not resolve host" "$err" 2>/dev/null; then
            echo "install.sh: DNS could not resolve the download host ($url)" >&2
        elif grep -qi "404" "$err" 2>/dev/null; then
            echo "install.sh: release asset not found: $url" >&2
        else
            sed 's/^/install.sh: /' "$err" >&2 || true
        fi
    else
        echo "install.sh: download failed: $url" >&2
    fi
    echo "install.sh: the repository is private; export GH_TOKEN or sign in with 'gh auth login'" >&2
    return 1
}

echo "Downloading $ASSET..."
download "$ASSET" "$tmp/$ASSET" || fail "could not download $ASSET"
download "$ASSET.sha256" "$tmp/$ASSET.sha256" || fail "could not download $ASSET.sha256"

(cd "$tmp" && sha256sum -c "$ASSET.sha256")

tar -xzf "$tmp/$ASSET" -C "$tmp"
bin=$(find "$tmp" -type f -name "$BIN" | head -n 1)
[ -n "$bin" ] || fail "the archive did not contain a $BIN binary"

mkdir -p "$INSTALL_DIR"
if [ -w "$INSTALL_DIR" ]; then
    install -Dm755 "$bin" "$INSTALL_DIR/$BIN"
else
    command -v sudo >/dev/null 2>&1 || fail "$INSTALL_DIR is not writable and sudo is missing"
    sudo install -Dm755 "$bin" "$INSTALL_DIR/$BIN"
fi

echo "Installed $("$INSTALL_DIR/$BIN" --version 2>/dev/null || echo "$BIN") to $INSTALL_DIR/$BIN"

# --- install default config and vendored plugins ----------------------------

cfg=$(find "$tmp" -type d -name config | head -n 1)
if [ -n "$cfg" ]; then
    mkdir -p "$CONFIG_DIR"
    for f in files.toml keymap.toml theme.toml init.lua; do
        if [ -e "$CONFIG_DIR/$f" ]; then
            continue
        fi
        [ -e "$cfg/$f" ] && install -m644 "$cfg/$f" "$CONFIG_DIR/$f"
    done
    echo "Configuration is in $CONFIG_DIR (existing files are kept)."

    plugins=$(find "$tmp" -type d -name plugins | head -n 1)
    if [ -n "$plugins" ]; then
        mkdir -p "$CONFIG_DIR/plugins"
        for p in "$plugins"/*; do
            [ -d "$p" ] || continue
            name=$(basename "$p")
            [ -e "$CONFIG_DIR/plugins/$name" ] && continue
            cp -R "$p" "$CONFIG_DIR/plugins/$name"
        done
        echo "Plugins are in $CONFIG_DIR/plugins."
    fi
fi

# --- desktop entry ----------------------------------------------------------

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

# --- install and verify runtime dependencies --------------------------------

if ! install_deps; then
    echo "On Arch-based systems: sudo pacman -S --needed $DEPS" >&2
    fail "runtime dependencies could not be installed; see errors above"
fi

if ! verify_deps; then
    fail "runtime dependencies failed verification; see errors above"
fi

echo "Runtime dependencies verified: $DEPS"

for tool in wal wallust matugen; do
    if [ -e "${XDG_CACHE_HOME:-$HOME/.cache}/$tool/colors.json" ]; then
        echo "Wallpaper palette detected: $tool"
    fi
done

case ":$PATH:" in
    *":$INSTALL_DIR:"*) ;;
    *) echo "Add $INSTALL_DIR to PATH to run files from any directory." ;;
esac

echo "files is ready. Run 'files'."
