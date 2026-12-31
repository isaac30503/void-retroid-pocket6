#!/bin/bash
# migrate-to-ufs.sh — migrates validated Void Linux aarch64 from microSD (mmcblk0p3) to
# Retroid Pocket 6 internal UFS (sda18 EFI + sda20 root), modeled after Armada/Pocknix.
#
# HARD SAFETY INVARIANTS:
#   - NEVER touches sda1..sda17 (Android/Qualcomm) or sdb..sdf (especially sde* boot LUNs).
#   - Verifies exact GPT PARTLABELs on sda18 ("ARMADA") and sda20 ("ARMADA_ROOT").
#   - Defaults to --dry-run (read-only). Writes require BOTH --apply AND --confirm-sda18-20.
#
# Usage:
#   sudo bash rp6/ufs/migrate-to-ufs.sh --dry-run
#   sudo bash rp6/ufs/migrate-to-ufs.sh --apply --confirm-sda18-20
set -euo pipefail
R=$(dirname "$(readlink -f "$0")"); until [ -f "$R/lib/common.sh" ] || [ "$R" = / ]; do R=$(dirname "$R"); done
. "$R/lib/common.sh"
need_root

MODE=dry-run
CONFIRMED=0
while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run) MODE=dry-run; shift ;;
        --apply) MODE=apply; shift ;;
        --confirm-sda18-20) CONFIRMED=1; shift ;;
        *) t "usage: sudo bash %s [--dry-run | --apply --confirm-sda18-20]" "$0" >&2; exit 2 ;;
    esac
done

if [ "$MODE" = apply ] && [ "$CONFIRMED" -ne 1 ]; then
    t "!! --apply requires --confirm-sda18-20 (this formats /dev/sda20 and updates /dev/sda18)" >&2
    exit 1
fi

EFI_DEV=/dev/sda18
ROOT_DEV=/dev/sda20

# 1. Verify we are booted from microSD, not already from sda
ROOT_SRC=$(findmnt -n -o SOURCE /)
case "$ROOT_SRC" in
    /dev/mmcblk0p*) ;;
    *) t "!! Current root is %s (expected /dev/mmcblk0p*); aborting" "$ROOT_SRC" >&2; exit 1 ;;
esac

# 2. Verify exact GPT PARTLABELs on sda18 and sda20 (never touch sda1..17 or sdb..sdf)
[ -b "$EFI_DEV" ] && [ -b "$ROOT_DEV" ] || { t "!! %s or %s missing" "$EFI_DEV" "$ROOT_DEV" >&2; exit 1; }
EFI_PL=$(lsblk -n -o PARTLABEL "$EFI_DEV" | tr -d '[:space:]')
ROOT_PL=$(lsblk -n -o PARTLABEL "$ROOT_DEV" | tr -d '[:space:]')
[ "$EFI_PL" = "ARMADA" ] || { t "!! %s PARTLABEL is '%s' (expected 'ARMADA'); aborting" "$EFI_DEV" "$EFI_PL" >&2; exit 1; }
[ "$ROOT_PL" = "ARMADA_ROOT" ] || { t "!! %s PARTLABEL is '%s' (expected 'ARMADA_ROOT'); aborting" "$ROOT_DEV" "$ROOT_PL" >&2; exit 1; }

# 3. Verify battery >= 30% or AC online
BAT_CAP=$(cat /sys/class/power_supply/battery/capacity 2>/dev/null || echo 0)
AC_ONLINE=$(cat /sys/class/power_supply/qcom-battmgr-usb/online 2>/dev/null || echo 0)
if [ "$BAT_CAP" -lt 30 ] && [ "$AC_ONLINE" != "1" ]; then
    t "!! Battery is %s%% and USB-C AC is offline; charge to >=30%% or plug in first" "$BAT_CAP" >&2
    exit 1
fi

# 4. Verify used size on / fits in sda20 with >= 5 GiB margin
ROOT_USED_KB=$(df -k --output=used / | tail -n 1 | tr -d '[:space:]')
SDA20_KB=$(( $(blockdev --getsize64 "$ROOT_DEV") / 1024 ))
MARGIN_KB=$(( 5 * 1024 * 1024 ))
if [ $(( ROOT_USED_KB + MARGIN_KB )) -ge "$SDA20_KB" ]; then
    t "!! Used root (%s KiB) + 5 GiB margin exceeds %s (%s KiB)" "$ROOT_USED_KB" "$ROOT_DEV" "$SDA20_KB" >&2
    exit 1
fi

for cmd in rsync mkfs.ext4 blkid findmnt; do
    command -v "$cmd" >/dev/null 2>&1 || { t "!! missing command: %s" "$cmd" >&2; exit 1; }
done

t "== Preflight OK =="
t "   Source root : %s (%s MiB used)" "$ROOT_SRC" "$(( ROOT_USED_KB / 1024 ))"
t "   Target EFI  : %s (PARTLABEL=%s)" "$EFI_DEV" "$EFI_PL"
t "   Target root : %s (PARTLABEL=%s, %s MiB total)" "$ROOT_DEV" "$ROOT_PL" "$(( SDA20_KB / 1024 ))"
t "   Battery     : %s%% (USB-C AC=%s)" "$BAT_CAP" "$AC_ONLINE"
t "   Protected   : sda1..sda17, sda19, sdb..sdf (untouched)"

if [ "$MODE" = dry-run ]; then
    t "== DRY-RUN complete: nothing was modified. To run for real:"
    t "   sudo bash %s --apply --confirm-sda18-20" "$0"
    exit 0
fi

MNT_ROOT=$(mktemp -d /tmp/ufs-root.XXXXXX)
MNT_EFI=$(mktemp -d /tmp/ufs-efi.XXXXXX)
cleanup() {
    umount "$MNT_EFI" 2>/dev/null || true
    umount "$MNT_ROOT" 2>/dev/null || true
    rmdir "$MNT_EFI" "$MNT_ROOT" 2>/dev/null || true
}
trap cleanup EXIT

t "== 1/4. Formatting %s as ext4 (void-rp6-ufs) ==" "$ROOT_DEV"
umount "$ROOT_DEV" 2>/dev/null || true
mkfs.ext4 -F -L void-rp6-ufs "$ROOT_DEV"
mount "$ROOT_DEV" "$MNT_ROOT"

t "== 2/4. Syncing rootfs from %s to %s ==" "$ROOT_SRC" "$ROOT_DEV"
rsync -aHAX --numeric-ids --info=progress2 \
    --exclude='/dev/*' \
    --exclude='/proc/*' \
    --exclude='/sys/*' \
    --exclude='/tmp/*' \
    --exclude='/run/*' \
    --exclude='/mnt/*' \
    --exclude='/media/*' \
    --exclude='/lost+found' \
    --exclude='/boot/efi/*' \
    --exclude='/usr/share/guestos/fex-mesa/*' \
    / "$MNT_ROOT/"
mkdir -p "$MNT_ROOT"/{dev,proc,sys,tmp,run,mnt,media,boot/efi,usr/share/guestos/fex-mesa}
chmod 1777 "$MNT_ROOT/tmp"

t "== 3/4. Updating /etc/fstab on UFS root =="
NEW_ROOT_UUID=$(blkid -s UUID -o value "$ROOT_DEV")
NEW_EFI_UUID=$(blkid -s UUID -o value "$EFI_DEV")
cat > "$MNT_ROOT/etc/fstab.tmp" <<EOF
UUID=${NEW_ROOT_UUID}  /          ext4  defaults,noatime  0 1
UUID=${NEW_EFI_UUID}   /boot/efi  vfat  defaults,umask=0077  0 2
tmpfs                  /tmp       tmpfs defaults,nosuid,nodev 0 0
/usr/share/guestos/fex-rootfs.sqsh	/usr/share/guestos/fex-mesa	squashfs	ro,loop,nofail	0	0
EOF
mv "$MNT_ROOT/etc/fstab.tmp" "$MNT_ROOT/etc/fstab"

t "== 4/4. Updating OpenABL loader on %s ==" "$EFI_DEV"
mount "$EFI_DEV" "$MNT_EFI"
if [ -d "$MNT_EFI/loader" ] && [ ! -d "$MNT_EFI/loader.armada.bak" ]; then
    cp -a "$MNT_EFI/loader" "$MNT_EFI/loader.armada.bak"
fi
rm -f "$MNT_EFI/loader/entries"/armada-ostree-*.conf
rsync -a --no-perms --no-owner --no-group --exclude='loader/entries/*' /boot/efi/ "$MNT_EFI/"
mkdir -p "$MNT_EFI/loader/entries"
if [ -f /boot/efi/loader/entries/void-rp6.conf ]; then
    sed "s|root=[^ ]*|root=UUID=${NEW_ROOT_UUID}|" /boot/efi/loader/entries/void-rp6.conf > "$MNT_EFI/loader/entries/void-rp6.conf.tmp"
    mv "$MNT_EFI/loader/entries/void-rp6.conf.tmp" "$MNT_EFI/loader/entries/void-rp6.conf"
else
    t "!! /boot/efi/loader/entries/void-rp6.conf not found; write it manually on %s" "$EFI_DEV" >&2
    exit 1
fi
if [ -f /boot/efi/loader/entries/void-rp6-fallback.conf ]; then
    # Fallback entry boots without initrd: kernel needs /dev/sda20 directly (not UUID=).
    sed "s|root=[^ ]*|root=${ROOT_DEV}|" /boot/efi/loader/entries/void-rp6-fallback.conf > "$MNT_EFI/loader/entries/void-rp6-fallback.conf.tmp"
    mv "$MNT_EFI/loader/entries/void-rp6-fallback.conf.tmp" "$MNT_EFI/loader/entries/void-rp6-fallback.conf"
fi
printf 'default void-rp6.conf\ntimeout 0\n' > "$MNT_EFI/loader/loader.conf.tmp"
mv "$MNT_EFI/loader/loader.conf.tmp" "$MNT_EFI/loader/loader.conf"

# Rebuild dracut initramfs inside the UFS chroot so it never carries microSD UUIDs
if [ -x "$MNT_ROOT/usr/bin/dracut" ]; then
    KVER=$(uname -r)
    mount --bind /dev "$MNT_ROOT/dev"
    mount --bind /proc "$MNT_ROOT/proc"
    mount --bind /sys "$MNT_ROOT/sys"
    mount --bind /run "$MNT_ROOT/run"
    mount --bind "$MNT_EFI" "$MNT_ROOT/boot/efi"
    CONF="$MNT_ROOT/etc/dracut.conf.d/10-rp6-plymouth.conf"
    if [ -f "$CONF" ] && ! grep -q '^hostonly_cmdline=' "$CONF"; then
        printf 'hostonly_cmdline="no"\n' >> "$CONF"
    fi
    mkdir -p "$MNT_ROOT/boot/efi/void"
    chroot "$MNT_ROOT" dracut --force --no-hostonly-cmdline --no-hostonly-default-device \
        --kver "$KVER" "/boot/efi/void/initramfs-${KVER}.img"
    umount "$MNT_ROOT/boot/efi" "$MNT_ROOT/run" "$MNT_ROOT/sys" "$MNT_ROOT/proc" "$MNT_ROOT/dev" 2>/dev/null || true
fi

sync
t "== Migration complete! Power off, remove the microSD card, and boot from internal UFS. =="
