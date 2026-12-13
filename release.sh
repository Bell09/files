#!/bin/sh
# Build the release tarball and its checksum.
#
#   ./release.sh              build and package
#   ./release.sh --no-build   package an already-built binary
#   FILES_BIN=/path/to/files ./release.sh --no-build
set -eu

VERSION=$(sed -n 's/^version *= *"\(.*\)"/\1/p' src/Cargo.toml | head -n 1)
NAME="files-x86_64-linux"
DIST="dist"
BIN="${FILES_BIN:-}"
NO_BUILD=0

for arg in "$@"; do
    case "$arg" in
        --no-build) NO_BUILD=1 ;;
        -h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "release.sh: unknown option $arg" >&2; exit 1 ;;
    esac
done

if [ "$NO_BUILD" -eq 0 ]; then
    echo "Building files $VERSION..."
    (
        cd src
        CARGO_PROFILE_RELEASE_LTO=false \
        CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16 \
            cargo build --release -p files-fm
    )
    BIN="src/target/release/files"
fi

[ -n "$BIN" ] || BIN="${CARGO_TARGET_DIR:-src/target}/release/files"
[ -x "$BIN" ] || { echo "release.sh: binary not found: $BIN" >&2; exit 1; }

stage="$DIST/$NAME"
rm -rf "$stage"
mkdir -p "$stage"

install -Dm755 "$BIN" "$stage/files"
cp -R config "$stage/config"
cp -R plugins "$stage/plugins"
cp LICENSE THIRD_PARTY_NOTICES.md README.md "$stage/"

tar -C "$DIST" -czf "$DIST/$NAME.tar.gz" "$NAME"
(cd "$DIST" && sha256sum "$NAME.tar.gz" > "$NAME.tar.gz.sha256")

echo
echo "Packaged $DIST/$NAME.tar.gz"
cat "$DIST/$NAME.tar.gz.sha256"
echo
echo "Publish with:"
echo "  gh release create v$VERSION $DIST/$NAME.tar.gz $DIST/$NAME.tar.gz.sha256 install.sh \\"
echo "      --title \"files $VERSION\" --notes '...'"
