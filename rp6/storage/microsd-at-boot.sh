#!/bin/sh
# microsd-at-boot.sh — automounts the Steam games microSD (ext4) at /mnt/microsd at boot
# (via /etc/fstab with nofail) and on hotplug (via udev), without requiring udisks2.
# Usage: sudo sh rp6/storage/microsd-at-boot.sh [UUID | --remove]
set -eu
R=$(dirname "$(readlink -f "$0")"); until [ -f "$R/lib/common.sh" ] || [ "$R" = / ]; do R=$(dirname "$R"); done
. "$R/lib/common.sh"
need_root

MOUNTPOINT=/mnt/microsd
RULE=/etc/udev/rules.d/99-microsd-automount.rules

if is_remove "${1:-}"; then
    mountpoint -q "$MOUNTPOINT" && umount "$MOUNTPOINT"
    [ -f /etc/fstab.bak ] || cp -a /etc/fstab /etc/fstab.bak
    sed -i "\| $MOUNTPOINT |d; /^# RP6 microSD/d" /etc/fstab
    rm -f "$RULE"
    udevadm control --reload-rules >/dev/null 2>&1 || true
    rmdir "$MOUNTPOINT" 2>/dev/null || true
    t "removed microSD automount"
    exit 0
fi

UUID="${1:-$(blkid -s UUID -o value /dev/mmcblk0p1 2>/dev/null || true)}"
[ -n "$UUID" ] || { t "!! pass the microSD UUID or insert /dev/mmcblk0p1" >&2; exit 1; }
DEV="/dev/disk/by-uuid/$UUID"
[ "$(blkid -s TYPE -o value "$DEV" 2>/dev/null)" = ext4 ] || {
    t "!! %s is not an ext4 volume" "$DEV" >&2
    exit 1
}

mkdir -p "$MOUNTPOINT"
if ! grep -q "^UUID=$UUID " /etc/fstab; then
    [ -f /etc/fstab.bak ] || cp -a /etc/fstab /etc/fstab.bak
    printf '# RP6 microSD (Steam library), mounted at boot; nofail avoids emergency shell if absent\n' >> /etc/fstab
    printf 'UUID=%s  %s  ext4  defaults,noatime,nofail,x-gvfs-show  0 0\n' "$UUID" "$MOUNTPOINT" >> /etc/fstab
fi

cat > "$RULE.tmp" <<EOF
ACTION=="add", SUBSYSTEM=="block", ENV{ID_FS_UUID}=="$UUID", RUN+="/usr/bin/mount $MOUNTPOINT"
EOF
chmod 644 "$RULE.tmp"
mv "$RULE.tmp" "$RULE"
udevadm control --reload-rules

mountpoint -q "$MOUNTPOINT" || mount "$MOUNTPOINT"
findmnt "$MOUNTPOINT"
