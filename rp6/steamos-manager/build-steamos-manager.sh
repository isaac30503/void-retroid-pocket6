#!/bin/bash
# build-steamos-manager.sh — builds native aarch64 steamos-manager v26.4.1 with the RP6
# Device Tree + battery charge limit patch (0001-rp6-device-tree-and-battery.patch) and
# retroid-pocket-6.toml. Runs WITHOUT root; uses tmpfs CARGO_TARGET_DIR when available.
# Usage: bash rp6/steamos-manager/build-steamos-manager.sh [output-dir]
set -euo pipefail
R=$(dirname "$(readlink -f "$0")"); until [ -f "$R/lib/common.sh" ] || [ "$R" = / ]; do R=$(dirname "$R"); done
. "$R/lib/common.sh"

[ "$(id -u)" -ne 0 ] || { t "run without root"; exit 1; }

VER=v26.4.1
COMMIT=a0d399defebd60db30ba38325d9cf47dbda49bee
URL=https://gitlab.steamos.cloud/holo/steamos-manager.git
HERE=$(dirname "$(readlink -f "$0")")
OUTDIR=$(readlink -f "${1:-/tmp}")
TAR="$OUTDIR/steamos-manager-$VER-rp6-arm64.tar.gz"
SRC=$(mktemp -d /tmp/steamos-manager-src.XXXXXX)
ROOTDIR=$(mktemp -d /tmp/steamos-manager-root.XXXXXX)
CARGO_TARGET_DIR=$(mktemp -d /tmp/steamos-manager-target.XXXXXX)
export CARGO_TARGET_DIR
trap 'rm -rf "${SRC:?}" "${ROOTDIR:?}" "${CARGO_TARGET_DIR:?}"' EXIT

for p in rust cargo glib-devel eudev-libudev-devel speech-dispatcher-devel clang pkg-config git make gcc; do
    xbps-query "$p" >/dev/null 2>&1 || { t "missing %s: sudo xbps-install -S %s" "$p" "$p"; exit 1; }
done
command -v dbus-run-session >/dev/null || { t "dbus-run-session is missing"; exit 1; }

t "== cloning %s" "$VER"
git clone -q -c advice.detachedHead=false --depth 1 --branch "$VER" "$URL" "$SRC"
cd "$SRC"
[ "$(git rev-parse HEAD)" = "$COMMIT" ] || { t "!! tag %s does not match %s" "$VER" "$COMMIT"; exit 1; }

t "== applying RP6 patch and device profile"
git apply "$HERE/0001-rp6-device-tree-and-battery.patch"
cp "$HERE/retroid-pocket-6.toml" data/devices/retroid-pocket-6.toml

t "== building release"
make build

t "== running tests"
dbus-run-session -- make test

t "== packaging %s" "$TAR"
( umask 022; make install DESTDIR="$ROOTDIR" )
mkdir -p "$OUTDIR"
tar czf "$TAR" --owner=root:0 --group=root:0 -C "$ROOTDIR" .
ldd "$ROOTDIR/usr/lib/steamos-manager" "$ROOTDIR/usr/bin/steamosctl" | grep "not found" && exit 1 || true
"$ROOTDIR/usr/bin/steamosctl" --version
sha256sum "$TAR" "$ROOTDIR/usr/lib/steamos-manager"
