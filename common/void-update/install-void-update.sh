#!/bin/sh
# install-void-update.sh — installs void-update and its tray autostart entry in $HOME.
# Usage: sh common/void-update/install-void-update.sh [--remove]
set -eu
R=$(dirname "$(readlink -f "$0")"); until [ -f "$R/lib/common.sh" ] || [ "$R" = / ]; do R=$(dirname "$R"); done
. "$R/lib/common.sh"
H=$(dirname "$(readlink -f "$0")")

BIN="$HOME/.local/bin/void-update"
AUTO="$HOME/.config/autostart/void-update-tray.desktop"

if is_remove "${1:-}"; then
    rm -f "$BIN" "$AUTO"
    t "removed void-update"
    exit 0
fi

mkdir -p "${BIN%/*}" "${AUTO%/*}"
install -m 755 "$H/void-update" "$BIN.tmp" && mv "$BIN.tmp" "$BIN"
install -m 644 "$H/void-update-tray.desktop" "$AUTO.tmp" && mv "$AUTO.tmp" "$AUTO"
t "installed void-update (%s)" "$BIN"
