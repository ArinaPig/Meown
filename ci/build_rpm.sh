#!/bin/sh
# Export an Aurora SDK PCK and package it with the matching Godot runtime.
set -eu
cd "$(dirname "$0")/.."
ROOT="$(pwd)"
RELEASE_URL="https://github.com/savegame/godot/releases/download/4.7.2-auroraos1"
GODOT_EDITOR_FILE="Godot_v4.7.2-auroraos1_linux.x86_64"
PATCHELF_ARCHIVE="patchelf-0.18.0-x86_64.tar.gz"
CACHE_DIR="${CACHE_DIR:-$ROOT/build/aurora-sdk-tools}"
mkdir -p "$CACHE_DIR" build out
CACHE_DIR="$(cd "$CACHE_DIR" && pwd)"
SPEC_FILE="rpm/ru.arinapig.meown.spec"
if [ -s .version ]; then
    VERSION="$(cat .version)"
else
    VERSION="$(sed -n 's/^Version: *//p' "$SPEC_FILE")"
fi
VERSION="${1:-$VERSION}"
if [ "$#" -gt 0 ]; then shift; fi
if [ "$#" -eq 0 ]; then set -- aarch64 armv7hl; fi

case "$VERSION" in
    ''|*[!0-9.]*) echo "Invalid RPM version: $VERSION" >&2; exit 1 ;;
esac
X86_64_TEMPLATE="${AURORA_X86_64_TEMPLATE:-$CACHE_DIR/auroraos_release.x86_64}"
for architecture in "$@"; do
    case "$architecture" in
        x86_64)
            if [ ! -x "$X86_64_TEMPLATE" ]; then
                echo "Set AURORA_X86_64_TEMPLATE to an executable Godot 4.7.2 AuroraOS x86_64 template." >&2
                exit 1
            fi
            X86_64_TEMPLATE="$(realpath "$X86_64_TEMPLATE")"
            ;;
        aarch64|armv7hl) ;;
        *) echo "Unsupported architecture: $architecture" >&2; exit 1 ;;
    esac
done
SIGN_KEY="${SIGN_KEY:-$ROOT/certs/regular_key.pem}"
SIGN_CERT="${SIGN_CERT:-$ROOT/certs/regular_cert.pem}"
if [ ! -s "$SIGN_KEY" ] || [ ! -s "$SIGN_CERT" ]; then
    echo "Set SIGN_KEY and SIGN_CERT to the Aurora SDK regular key and certificate." >&2
    exit 1
fi
SIGN_KEY="$(realpath "$SIGN_KEY")"
SIGN_CERT="$(realpath "$SIGN_CERT")"

STAGE="$(mktemp -d "$ROOT/build/aurora-rpm.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/build" "$STAGE/rpm"
cp -R icons "$STAGE/icons"
cp rpm/ru.arinapig.meown.desktop "$STAGE/rpm/"
sed "s/^Version:.*/Version: $VERSION/" "$SPEC_FILE" > "$STAGE/$SPEC_FILE"

download_if_missing() {
    url="$1"
    file="$CACHE_DIR/${url##*/}"
    if [ ! -s "$file" ]; then
        curl -fSL --retry 3 -o "$STAGE/download" "$url"
        mv "$STAGE/download" "$file"
    fi
}

if [ -n "${AURORA_PCK:-}" ]; then
    cp "$AURORA_PCK" "$STAGE/build/game.pck"
else
    download_if_missing "$RELEASE_URL/$GODOT_EDITOR_FILE"
    chmod +x "$CACHE_DIR/$GODOT_EDITOR_FILE"
    "$CACHE_DIR/$GODOT_EDITOR_FILE" --headless --editor --path "$ROOT" --import
    "$CACHE_DIR/$GODOT_EDITOR_FILE" --headless --path "$ROOT" --export-pack "Aurora SDK" "$STAGE/build/game.pck"
fi
test -s "$STAGE/build/game.pck"

if [ ! -x "$CACHE_DIR/patchelf" ]; then
    download_if_missing "https://github.com/NixOS/patchelf/releases/download/0.18.0/$PATCHELF_ARCHIVE"
    tar -xzf "$CACHE_DIR/$PATCHELF_ARCHIVE" -C "$STAGE" ./bin/patchelf
    mv "$STAGE/bin/patchelf" "$CACHE_DIR/patchelf"
fi
cp "$CACHE_DIR/patchelf" "$STAGE/build/patchelf"

cd "$STAGE"
for architecture in "$@"; do
    case "$architecture" in
        x86_64)
            template="$X86_64_TEMPLATE"
            ;;
        aarch64)
            download_if_missing "$RELEASE_URL/auroraos_release.arm64"
            template="$CACHE_DIR/auroraos_release.arm64"
            ;;
        armv7hl)
            download_if_missing "$RELEASE_URL/auroraos_release.arm32"
            template="$CACHE_DIR/auroraos_release.arm32"
            ;;
    esac
    cp "$template" build/godot-template
    apptool build -s "$SPEC_FILE" "--$architecture" --nosign --novalidate
    package="RPMS/ru.arinapig.meown-$VERSION-1.$architecture.rpm"
    test -s "$package"
    apptool sign --key "$SIGN_KEY" --cert "$SIGN_CERT" "$package"
    rpm-validator --profile regular "$package"
    cp "$package" "$ROOT/out/"
done
