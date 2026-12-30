#!/bin/sh
# install-systemd-compat.sh — systemd-compat shims for Void Linux aarch64 (runit + elogind).
# Never creates /run/systemd/system.
# Usage: sudo sh common/systemd-compat/install-systemd-compat.sh [--remove]
set -eu
R=$(dirname "$(readlink -f "$0")"); until [ -f "$R/lib/common.sh" ] || [ "$R" = / ]; do R=$(dirname "$R"); done
. "$R/lib/common.sh"
need_root

HERE=$(dirname "$(readlink -f "$0")")
LIB=/usr/local/lib/systemd-compat
ETC=/etc/systemd-compat
CMDS="systemctl journalctl systemd-run"

ours() {
    [ -L "$1" ] || return 1
    case $(readlink "$1") in "$LIB"/*|elogind-inhibit|/usr/bin/elogind-inhibit) return 0 ;; esac
    return 1
}

if is_remove "${1:-}"; then
    for n in $CMDS systemd-inhibit; do ours "/usr/bin/$n" && rm -f "/usr/bin/$n"; done
    ours /etc/elogind/system-sleep/systemd-compat && rm -f /etc/elogind/system-sleep/systemd-compat
    rm -rf "${LIB:?}" /run/systemd-compat
    rm -f "$ETC/units.d/50-void-rp6.conf"
    rmdir "$ETC/units.d" "$ETC" 2>/dev/null || true
    t "removed systemd-compat"
    exit 0
fi

[ ! -e /run/systemd/system ] || { t "!! /run/systemd/system exists: aborting"; exit 1; }
for n in $CMDS systemd-inhibit; do
    p="/usr/bin/$n"
    if [ -e "$p" ] || [ -L "$p" ]; then
        ours "$p" && continue
        t "!! %s already exists and is not ours: aborting" "$p"
        exit 1
    fi
done

missing=''
while read -r pkg _; do
    case $pkg in ''|\#*) continue ;; esac
    xbps-query "$pkg" >/dev/null 2>&1 || missing="$missing $pkg"
done < "$HERE/requires"
if [ -n "$missing" ]; then
    # shellcheck disable=SC2086
    xbps-install -S $missing
fi

mkdir -p "$LIB" "$ETC/units.d" /etc/elogind/system-sleep
for f in compat.sh systemctl journalctl systemd-run system-sleep requires; do
    case $f in compat.sh|requires) m=644 ;; *) m=755 ;; esac
    install -m "$m" "$HERE/$f" "$LIB/.$f.new" && mv -f "$LIB/.$f.new" "$LIB/$f"
done
install -m 644 "$HERE/units.d/50-void-rp6.conf" "$ETC/units.d/.50-void-rp6.conf.new"
mv -f "$ETC/units.d/.50-void-rp6.conf.new" "$ETC/units.d/50-void-rp6.conf"

for n in $CMDS; do ln -sfn "$LIB/$n" "/usr/bin/$n"; done
ln -sfn elogind-inhibit /usr/bin/systemd-inhibit
ln -sfn "$LIB/system-sleep" /etc/elogind/system-sleep/systemd-compat

[ -e /var/service/decky ] && sv restart decky >/dev/null 2>&1 || true
t "installed systemd-compat (is-system-running=%s)" "$(systemctl is-system-running 2>/dev/null || true)"
