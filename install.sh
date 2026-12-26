#!/bin/sh
# Install or remove the latest files release binary and its runtime
# dependencies.
#
#   curl -fsSL https://github.com/Bell09/files/releases/latest/download/install.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/Bell09/files/main/install.sh | sh
#   sh install.sh --system
#   FILES_VERSION=26.9.1 sh install.sh
#   sh install.sh --uninstall
set -eu

REPO="Bell09/files"
ASSET="files-x86_64-linux.tar.gz"
BIN="files"
REQUIRED="ffmpeg jq"
OPTIONAL="7z fd rg fzf pdftoppm clipboard"
INSTALL_DIR="${FILES_INSTALL_DIR:-}"
VERSION="${FILES_VERSION:-}"
SYSTEM=0
UNINSTALL=0

usage() {
    cat <<'EOF'
Usage: install.sh [--system] [--version VERSION] [--uninstall]

  -h, --help          show this help
  --system            install to /usr/local/bin (uses sudo when needed)
  --version VERSION   install a specific release, for example 26.9.1
  --uninstall         remove the files binary, desktop entry and generated
                      palette; ~/.config/files is left untouched

Environment:
  FILES_INSTALL_DIR   destination directory (default: ~/.local/bin)
  FILES_VERSION       same as --version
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

# Is this tool available? Some tools ship under more than one command name.
tool_present() {
    case "$1" in
        7z) command -v 7z >/dev/null 2>&1 || command -v 7zz >/dev/null 2>&1 ;;
        fd) command -v fd >/dev/null 2>&1 || command -v fdfind >/dev/null 2>&1 ;;
        clipboard)
            command -v wl-copy >/dev/null 2>&1 ||
                command -v xclip >/dev/null 2>&1 ||
                command -v xsel >/dev/null 2>&1
            ;;
        *) command -v "$1" >/dev/null 2>&1 ;;
    esac
}

# What the tool is used for, shown when it is missing.
tool_desc() {
    case "$1" in
        7z) echo "archive preview and extraction" ;;
        fd) echo "fast file search" ;;
        rg) echo "fast content search" ;;
        fzf) echo "fuzzy path jumping" ;;
        pdftoppm) echo "PDF page previews" ;;
        clipboard) echo "system clipboard copy/paste" ;;
        *) echo "optional" ;;
    esac
}

# Package that provides the tool, for the detected package manager.
tool_pkg() {
    case "$1:$2" in
        7z:apt-get) echo "p7zip-full" ;;
        7z:apk) echo "7zip" ;;
        7z:*) echo "p7zip" ;;
        fd:apt-get) echo "fd-find" ;;
        fd:*) echo "fd" ;;
        pdftoppm:apt-get|pdftoppm:dnf|pdftoppm:yum|pdftoppm:apk) echo "poppler-utils" ;;
        pdftoppm:*) echo "poppler" ;;
        clipboard:*)
            if [ -n "${WAYLAND_DISPLAY:-}" ] || [ "${XDG_SESSION_TYPE:-}" = "wayland" ]; then
                echo "wl-clipboard"
            else
                echo "xclip"
            fi
            ;;
        *) echo "$1" ;;
    esac
}

# Install a list of tools with the system package manager.
install_tools() {
    tools="$1"
    [ -n "$tools" ] || return 0

    pkg_manager=$(detect_pkg_manager) || {
        echo "install.sh: no supported package manager found (tried pacman, apt-get, dnf, yum, zypper, apk)" >&2
        return 1
    }

    packages=""
    for tool in $tools; do
        pkg=$(tool_pkg "$tool" "$pkg_manager")
        case " $packages " in
            *" $pkg "*) ;;
            *) packages="$packages $pkg" ;;
        esac
    done

    case "$pkg_manager" in
        pacman)
            # Install only what is missing; never upgrade the system.
            cmd="pacman -S --needed --noconfirm$packages"
            ;;
        apt-get)
            cmd="apt-get update && apt-get install -y$packages"
            ;;
        dnf)
            cmd="dnf install -y$packages"
            ;;
        yum)
            cmd="yum install -y$packages"
            ;;
        zypper)
            cmd="zypper install -y$packages"
            ;;
        apk)
            cmd="apk add$packages"
            ;;
        *)
            echo "install.sh: unsupported package manager: $pkg_manager" >&2
            return 1
            ;;
    esac

    echo "Installing$packages via $pkg_manager..."
    if ! run_as_root sh -c "$cmd"; then
        echo "install.sh: failed to install$packages via $pkg_manager" >&2
        return 1
    fi
    return 0
}

# Verify the recommended tools are present and actually run.
verify_required() {
    for dep in $REQUIRED; do
        case "$dep" in
            ffmpeg)
                ffmpeg -version >/dev/null 2>&1 || return 1
                ;;
            jq)
                jq --version >/dev/null 2>&1 || return 1
                ;;
            *)
                tool_present "$dep" || return 1
                ;;
        esac
    done
    return 0
}

# Print a scan of every dependency, collecting the ones that are missing.
scan_dependencies() {
    required_missing=""
    optional_missing=""

    echo "Scanning dependencies:"
    for dep in $REQUIRED; do
        if tool_present "$dep"; then
            printf '  %-7s %s\n' "ok" "$dep"
        else
            printf '  %-7s %s  (%s)\n' "missing" "$dep" "$(tool_desc "$dep")"
            required_missing="$required_missing $dep"
        fi
    done
    for dep in $OPTIONAL; do
        if tool_present "$dep"; then
            printf '  %-7s %s\n' "ok" "$dep"
        else
            printf '  %-7s %s  (%s)\n' "missing" "$dep" "$(tool_desc "$dep")"
            optional_missing="$optional_missing $dep"
        fi
    done
}

# --- install files binary ---------------------------------------------------

# Download a release asset with curl, falling back to the GitHub CLI.
# $1 is the asset name, $2 the destination path.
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

    # Fall back to the GitHub CLI when curl cannot reach the release (proxy,
    # DNS, rate limiting). It is also the path used by authenticated clones.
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
    echo "install.sh: check your network, or install the GitHub CLI and sign in with 'gh auth login'" >&2
    return 1
}

echo "Downloading $ASSET..."
download "$ASSET" "$tmp/$ASSET" || fail "could not download $ASSET"
download "$ASSET.sha256" "$tmp/$ASSET.sha256" || fail "could not download $ASSET.sha256"

(cd "$tmp" && sha256sum -c "$ASSET.sha256")

tar -xzf "$tmp/$ASSET" -C "$tmp"
bin=$(find "$tmp" -type f -name "$BIN" | head -n 1)
[ -n "$bin" ] || fail "the archive did not contain a $BIN binary"

if [ ! -d "$INSTALL_DIR" ]; then
    mkdir -p "$INSTALL_DIR" 2>/dev/null || {
        command -v sudo >/dev/null 2>&1 || fail "cannot create $INSTALL_DIR and sudo is missing"
        sudo mkdir -p "$INSTALL_DIR"
    }
fi
if [ -w "$INSTALL_DIR" ]; then
    install -m755 "$bin" "$INSTALL_DIR/$BIN"
else
    command -v sudo >/dev/null 2>&1 || fail "$INSTALL_DIR is not writable and sudo is missing"
    sudo install -m755 "$bin" "$INSTALL_DIR/$BIN"
fi

version=$("$INSTALL_DIR/$BIN" --version 2>/dev/null | sed -n 's/^ *Version: *\([^ ]*\).*/\1/p' | head -n 1)
echo "Installed $BIN${version:+ $version} to $INSTALL_DIR/$BIN"

# --- install default config and vendored plugins ----------------------------

cfg=$(find "$tmp" -type d -name config | head -n 1)
if [ -n "$cfg" ]; then
    if mkdir -p "$CONFIG_DIR" 2>/dev/null && [ -w "$CONFIG_DIR" ]; then
        for f in files.toml keymap.toml theme.toml init.lua; do
            if [ -e "$CONFIG_DIR/$f" ]; then
                continue
            fi
            [ -e "$cfg/$f" ] && install -m644 "$cfg/$f" "$CONFIG_DIR/$f"
        done
        echo "Configuration is in $CONFIG_DIR (existing files are kept)."

        plugins=$(find "$tmp" -type d -name plugins | head -n 1)
        if [ -n "$plugins" ]; then
            if mkdir -p "$CONFIG_DIR/plugins" 2>/dev/null && [ -w "$CONFIG_DIR/plugins" ]; then
                for p in "$plugins"/*; do
                    [ -d "$p" ] || continue
                    name=$(basename "$p")
                    [ -e "$CONFIG_DIR/plugins/$name" ] && continue
                    cp -R "$p" "$CONFIG_DIR/plugins/$name" ||
                        echo "install.sh: warning: could not install plugin $name" >&2
                done
                echo "Plugins are in $CONFIG_DIR/plugins."
            else
                echo "install.sh: warning: cannot write to $CONFIG_DIR/plugins; plugins were not installed" >&2
            fi
        fi
    else
        echo "install.sh: warning: cannot write to $CONFIG_DIR; configuration was not installed" >&2
    fi
fi

# --- migrate suffixes -------------------------------------------------------

# Packages used to live in `<name>.files`; the loader now only looks for
# `<name>.features`. Rename existing directories so installed plugins and
# flavors keep working.
migrate_suffix() {
    dir="$1"
    [ -d "$dir" ] || return 0
    for old in "$dir"/*.files; do
        [ -d "$old" ] || continue
        new="${old%.files}.features"
        if [ -e "$new" ]; then
            echo "install.sh: skipping $(basename "$old"): $(basename "$new") already exists" >&2
        else
            mv "$old" "$new"
            echo "Migrated $(basename "$old") to $(basename "$new")."
        fi
    done
}

migrate_suffix "$CONFIG_DIR/plugins"
migrate_suffix "$CONFIG_DIR/flavors"

# --- desktop entry ----------------------------------------------------------

if mkdir -p "$DESKTOP_DIR" 2>/dev/null && [ -w "$DESKTOP_DIR" ]; then
    desktop="$DESKTOP_DIR/files.desktop"
    # Write an absolute Exec path so the launcher works even when ~/.local/bin
    # is not on the graphical session's PATH. Replace an earlier entry that
    # used the bare `files` command; leave custom entries alone.
    if [ ! -e "$desktop" ] || grep -qx 'Exec=files %f' "$desktop" 2>/dev/null; then
        exec_path=$(printf '%s' "$INSTALL_DIR/$BIN" | sed 's/[\\"`$]/\\&/g; s/%/%%/g')
        case "$exec_path" in
            *[[:space:]]*) exec_path="\"$exec_path\"" ;;
        esac
        if rm -f "$desktop" 2>/dev/null && cat >"$desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Files
GenericName=File Manager
Comment=Terminal file manager
Exec=$exec_path %f
Icon=system-file-manager
Terminal=true
Categories=System;FileManager;
MimeType=inode/directory;
Keywords=files;manager;terminal;
DESKTOP
        then
            chmod 644 "$desktop" 2>/dev/null || true
        else
            echo "install.sh: warning: could not write $desktop" >&2
        fi
    fi
else
    echo "install.sh: warning: cannot write to $DESKTOP_DIR; desktop entry was not installed" >&2
fi

# --- install and verify runtime dependencies --------------------------------

scan_dependencies

if [ -n "$required_missing" ]; then
    if install_tools "$required_missing"; then
        required_missing=""
        for dep in $REQUIRED; do
            tool_present "$dep" || required_missing="$required_missing $dep"
        done
    fi
fi

if verify_required; then
    echo "Recommended tools verified: $REQUIRED"
else
    echo "install.sh: warning: missing recommended tools:$required_missing" >&2
    echo "  files still runs; video previews and the gvfs plugin are disabled without them." >&2
fi

if [ -n "$optional_missing" ]; then
    if install_tools "$optional_missing"; then
        optional_missing=""
        for dep in $OPTIONAL; do
            tool_present "$dep" || optional_missing="$optional_missing $dep"
        done
    else
        echo "install.sh: optional tools could not be installed automatically" >&2
    fi
fi

if [ -n "$optional_missing" ]; then
    echo "Optional tools still missing:$optional_missing"
    if pkg_manager=$(detect_pkg_manager); then
        packages=""
        for dep in $optional_missing; do
            packages="$packages $(tool_pkg "$dep" "$pkg_manager")"
        done
        echo "  install them manually, for example:"
        case "$pkg_manager" in
            pacman) echo "    sudo pacman -S --needed$packages" ;;
            apk) echo "    sudo apk add$packages" ;;
            *) echo "    sudo $pkg_manager install$packages" ;;
        esac
    fi
    echo "  files works without them; only the matching previews/shortcuts are disabled."
else
    echo "All optional tools present."
fi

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
