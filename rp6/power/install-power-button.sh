#!/bin/sh
# install-power-button.sh — Retroid Pocket 6 power button (pmic_pwrkey):
# short press (<2 s) suspends; hold (>=2 s) opens power menu (Game Mode or Xfce).
# Uses CLOCK_BOOTTIME - CLOCK_MONOTONIC to guard against deep-sleep wake taps.
# Usage: sudo sh rp6/power/install-power-button.sh [--remove]
set -eu
R=$(dirname "$(readlink -f "$0")"); until [ -f "$R/lib/common.sh" ] || [ "$R" = / ]; do R=$(dirname "$R"); done
. "$R/lib/common.sh"
need_root
H=$(dirname "$(readlink -f "$0")")

BIN=/usr/local/bin/power-button
RULE=/etc/udev/rules.d/70-power-button.rules
CONF=/etc/elogind/logind.conf.d/50-power-button.conf
AUTO=/etc/xdg/autostart/power-button.desktop

reload() {
    udevadm control --reload-rules
    udevadm trigger --subsystem-match=input --action=change
    pkill -HUP -x elogind-daemon || true
}

if is_remove "${1:-}"; then
    rm -f "$BIN" "$RULE" "$CONF" "$AUTO"
    pkill -x power-button || true
    reload
    t "removed (elogind default HandlePowerKey restored)"
    exit 0
fi

python3 -c 'import os, time; os.timerfd_create; time.CLOCK_BOOTTIME' 2>/dev/null || {
    t "!! requires Python >= 3.13 with os.timerfd_create and CLOCK_BOOTTIME"
    exit 1
}

install -m 755 "$H/power-button" "$BIN.tmp" && mv "$BIN.tmp" "$BIN"
mkdir -p "${RULE%/*}" && install -m 644 "$H/70-power-button.rules" "$RULE"
mkdir -p "${CONF%/*}" && install -m 644 "$H/50-power-button.conf" "$CONF"
mkdir -p "${AUTO%/*}" && install -m 644 "$H/power-button.desktop" "$AUTO"
reload

busctl get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager HandlePowerKey
t "installed %s" "$BIN"
