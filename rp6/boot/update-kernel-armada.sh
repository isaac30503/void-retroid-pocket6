#!/bin/bash
# update-kernel-armada.sh — Update the Retroid Pocket 6 SM8550 kernel from Armada's
# official prebuilt GHCR package (ghcr.io/armada-os/armada/pkg/kernel:<hash>),
# preserving the currently running kernel as an OpenABL fallback entry.
#
# Usage:
#   bash rp6/boot/update-kernel-armada.sh [--dry-run] [--no-audio]
#   sudo bash rp6/boot/update-kernel-armada.sh --apply [--no-audio] [--force]
#
# Safety invariants (non-negotiable):
#   - Never touches internal Qualcomm/Android UFS partitions (sda1..sda17, sdb..sdf).
#   - Never installs Void's stock linux / linux-mainline package.
#   - Always keeps the currently running kernel, modules, DTB and OpenABL fallback entry.
#   - Keeps unique .bak copies before updating companion audio firmware / ALSA UCM2 files.
set -euo pipefail
umask 0022

R=$(dirname "$(readlink -f "$0")")
while [ ! -f "$R/lib/common.sh" ] && [ "$R" != / ]; do R=$(dirname "$R"); done
# shellcheck source=../../lib/common.sh
. "$R/lib/common.sh"

MODE="dry-run"
WITH_AUDIO=1
FORCE=0
MIN_BAT=20
MIN_EFI_MB=120
ARMADA_REPO="https://github.com/armada-os/armada.git"
GHCR_REPO="armada-os/armada/pkg/kernel"

usage() {
    cat <<'EOF'
Usage:
  bash rp6/boot/update-kernel-armada.sh [--dry-run] [--no-audio]
  sudo bash rp6/boot/update-kernel-armada.sh --apply [--no-audio] [--force]

Options:
  --dry-run   Inspect upstream Armada kernel, GHCR artifact, space and audio diffs (default)
  --apply     Download, verify and install the new kernel while keeping current kernel as fallback
  --no-audio  Skip companion RP6 speaker amplifier firmware (aw883xx_acf.bin) and ALSA UCM2 profiles
  --force     Reinstall even if the upstream version matches the running kernel
  -h, --help  Show this help
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run) MODE="dry-run" ;;
        --apply) MODE="apply" ;;
        --no-audio) WITH_AUDIO=0 ;;
        --force) FORCE=1 ;;
        -h|--help) usage; exit 0 ;;
        *) t "Unknown option: %s" "$1" >&2; usage >&2; exit 1 ;;
    esac
    shift
done

# ---------- 1. Hardware & environment preflight ----------
ARCH=$(uname -m)
if [ "$ARCH" != "aarch64" ]; then
    t "ERROR: expected aarch64 (Retroid Pocket 6), got %s" "$ARCH" >&2
    exit 1
fi
if [ ! -r /proc/device-tree/compatible ] || ! grep -qx 'retroidpocket,rp6' < <(tr '\0' '\n' < /proc/device-tree/compatible); then
    t "ERROR: this device is not a Retroid Pocket 6 (retroidpocket,rp6 not in device-tree)" >&2
    exit 1
fi

for cmd in git curl python3 tar sha256sum; do
    command -v "$cmd" >/dev/null 2>&1 || { t "ERROR: missing required command: %s" "$cmd" >&2; exit 1; }
done
if [ "$MODE" = "apply" ]; then
    need_root
    for cmd in dracut depmod; do
        command -v "$cmd" >/dev/null 2>&1 || { t "ERROR: missing required command: %s" "$cmd" >&2; exit 1; }
    done
fi

CUR_KVER=$(uname -r)
EFI_AVAIL_MB=$(df -Pm /boot/efi | awk 'NR==2 {print $4}')
BAT_CAP=$(cat /sys/class/power_supply/battery/capacity 2>/dev/null || echo "")
AC_ONLINE=$(grep -h -m1 '^1$' /sys/class/power_supply/*usb*/online /sys/class/power_supply/*ac*/online 2>/dev/null || echo "0")

t "==> Preflight (mode: %s)" "$MODE"
t "    Running kernel : %s" "$CUR_KVER"
t "    /boot/efi free : %s MiB (minimum %s MiB)" "$EFI_AVAIL_MB" "$MIN_EFI_MB"
if [ -n "$BAT_CAP" ]; then
    t "    Battery        : %s%% (AC online: %s)" "$BAT_CAP" "$AC_ONLINE"
fi

if [ "$MODE" = "apply" ]; then
    if [ "$EFI_AVAIL_MB" -lt "$MIN_EFI_MB" ]; then
        t "ERROR: /boot/efi has only %s MiB free (need at least %s MiB)" "$EFI_AVAIL_MB" "$MIN_EFI_MB" >&2
        exit 1
    fi
    if [ -n "$BAT_CAP" ] && [ "$BAT_CAP" -lt "$MIN_BAT" ] && [ "$AC_ONLINE" != "1" ]; then
        t "ERROR: battery at %s%% (< %s%%) and AC not connected; plug in USB-C first" "$BAT_CAP" "$MIN_BAT" >&2
        exit 1
    fi
fi

# ---------- 2. Resolve upstream Armada kernel & GHCR hash ----------
TMPDIR=$(mktemp -d /tmp/armada-kernel-update.XXXXXX)
cleanup() { rm -rf "$TMPDIR"; }
trap cleanup EXIT

t "==> Fetching Armada kernel metadata (sparse shallow clone)"
git clone --depth 1 --filter=blob:none --no-checkout "$ARMADA_REPO" "$TMPDIR/armada" >/dev/null 2>&1
git -C "$TMPDIR/armada" sparse-checkout set --no-cone \
    '/packages/kernel/**' \
    '/packages/toolchain.env' \
    '/packages/Containerfile' \
    '/packages/scrub-scratch.sh' \
    '/packages/package-hash.sh' \
    '/system_files/usr/lib/firmware/qcom/sm8550/retroidpocket/rp6/aw883xx_acf.bin' \
    '/system_files/usr/share/alsa/ucm2/AYN/HeadsetMic.conf' \
    '/system_files/usr/share/alsa/ucm2/AYN/Odin2/AYN-Odin2.conf' \
    '/system_files/usr/share/alsa/ucm2/AYN/Odin2/HiFi.conf' >/dev/null 2>&1
git -C "$TMPDIR/armada" checkout >/dev/null 2>&1

TARGET_VER=$(sed -nE 's/^VERSION=([0-9]+(\.[0-9]+)*).*$/\1/p' "$TMPDIR/armada/packages/kernel/BASE.env" | head -1)
[ -n "$TARGET_VER" ] || { t "ERROR: could not read VERSION from packages/kernel/BASE.env" >&2; exit 1; }
PKG_HASH=$("$TMPDIR/armada/packages/package-hash.sh" kernel)
t "    Armada version : %s" "$TARGET_VER"
t "    Package hash   : %s" "$PKG_HASH"

t "==> Querying GHCR for ghcr.io/%s:%s" "$GHCR_REPO" "$PKG_HASH"
GHCR_TOKEN=$(curl -fsSL "https://ghcr.io/token?scope=repository:${GHCR_REPO}:pull" \
    | python3 -c "import sys,json; print(json.load(sys.stdin)['token'])")
MANIFEST_JSON=$(curl -fsSL \
    -H "Authorization: Bearer ${GHCR_TOKEN}" \
    -H "Accept: application/vnd.oci.image.manifest.v1+json, application/vnd.docker.distribution.manifest.v2+json" \
    "https://ghcr.io/v2/${GHCR_REPO}/manifests/${PKG_HASH}")

read -r LAYER_DIGEST LAYER_SIZE < <(
    printf '%s' "$MANIFEST_JSON" | python3 -c '
import sys, json
m = json.load(sys.stdin)
layers = m.get("layers", [])
if not layers:
    sys.exit("no layers in OCI manifest")
l = layers[-1]
print(l["digest"], l["size"])
'
)
LAYER_MB=$(python3 -c "print(f'{int(${LAYER_SIZE})/1048576:.1f}')")
t "    Prebuilt layer : %s (%s MiB)" "$LAYER_DIGEST" "$LAYER_MB"

# ---------- 3. Companion audio diff check ----------
AUDIO_PAIRS=(
    "system_files/usr/lib/firmware/qcom/sm8550/retroidpocket/rp6/aw883xx_acf.bin:/usr/lib/firmware/qcom/sm8550/retroidpocket/rp6/aw883xx_acf.bin"
    "system_files/usr/share/alsa/ucm2/AYN/HeadsetMic.conf:/usr/share/alsa/ucm2/AYN/HeadsetMic.conf"
    "system_files/usr/share/alsa/ucm2/AYN/Odin2/AYN-Odin2.conf:/usr/share/alsa/ucm2/AYN/Odin2/AYN-Odin2.conf"
    "system_files/usr/share/alsa/ucm2/AYN/Odin2/HiFi.conf:/usr/share/alsa/ucm2/AYN/Odin2/HiFi.conf"
)

if [ "$WITH_AUDIO" -eq 1 ]; then
    t "==> Companion RP6 audio firmware / ALSA UCM2 status"
    for pair in "${AUDIO_PAIRS[@]}"; do
        src="$TMPDIR/armada/${pair%%:*}"
        dst="${pair#*:}"
        if [ ! -f "$dst" ]; then
            t "    [NEW]    %s" "$dst"
        elif cmp -s "$src" "$dst"; then
            t "    [OK]     %s (unchanged)" "$dst"
        else
            t "    [UPDATE] %s (.bak will be kept)" "$dst"
        fi
    done
fi

CUR_NORM=$(sed -E 's/(\.0)+$//' <<< "$CUR_KVER")
TARGET_NORM=$(sed -E 's/(\.0)+$//' <<< "$TARGET_VER")
if [ "$CUR_NORM" = "$TARGET_NORM" ] && [ "$FORCE" -eq 0 ]; then
    t "==> Running kernel is already %s (matches Armada %s; use --force to reinstall)." "$CUR_KVER" "$TARGET_VER"
    exit 0
fi

if [ "$MODE" = "dry-run" ]; then
    t ""
    t "==> Dry-run complete. No files were modified."
    t "    To install kernel %s (keeping %s as OpenABL fallback), run:" "$TARGET_VER" "$CUR_KVER"
    if [ "$WITH_AUDIO" -eq 1 ]; then
        t "      sudo bash %s --apply" "$0"
    else
        t "      sudo bash %s --apply --no-audio" "$0"
    fi
    exit 0
fi

# ---------- 4. Read current OpenABL entry before modifying anything ----------
ENTRY_MAIN="/boot/efi/loader/entries/void-rp6.conf"
ENTRY_FALLBACK="/boot/efi/loader/entries/void-rp6-fallback.conf"
[ -f "$ENTRY_MAIN" ] || { t "ERROR: %s not found; aborting before changes" "$ENTRY_MAIN" >&2; exit 1; }

CUR_OPTIONS=$(awk '$1=="options" {$1=""; sub(/^ +/,""); print; exit}' "$ENTRY_MAIN")
CUR_DTB_LINE=$(awk '$1=="devicetree" {print $2; exit}' "$ENTRY_MAIN")
[ -n "$CUR_OPTIONS" ] || { t "ERROR: could not read options line from %s" "$ENTRY_MAIN" >&2; exit 1; }

DTB_BASE="qcs8550-retroidpocket-rp6"
case "$CUR_DTB_LINE" in
    *top-dpad*) DTB_BASE="qcs8550-retroidpocket-rp6-top-dpad" ;;
esac
t "==> OpenABL config detected"
t "    DTB variant    : %s.dtb" "$DTB_BASE"

# ---------- 5. Download and verify prebuilt kernel artifact ----------
t "==> Downloading prebuilt kernel layer (%s MiB)" "$LAYER_MB"
curl -fL --progress-bar \
    -H "Authorization: Bearer ${GHCR_TOKEN}" \
    -o "$TMPDIR/layer.tar.gz" \
    "https://ghcr.io/v2/${GHCR_REPO}/blobs/${LAYER_DIGEST}"

EXPECTED_LAYER_SHA="${LAYER_DIGEST#sha256:}"
ACTUAL_LAYER_SHA=$(sha256sum "$TMPDIR/layer.tar.gz" | awk '{print $1}')
if [ "$ACTUAL_LAYER_SHA" != "$EXPECTED_LAYER_SHA" ]; then
    t "ERROR: layer sha256 mismatch (expected %s, got %s)" "$EXPECTED_LAYER_SHA" "$ACTUAL_LAYER_SHA" >&2
    exit 1
fi
t "    Layer sha256   : OK"

mkdir -p "$TMPDIR/oci" "$TMPDIR/stage"
tar -xzf "$TMPDIR/layer.tar.gz" -C "$TMPDIR/oci"

TAR_ZST=$(find "$TMPDIR/oci" -name 'armada-kernel-*.tar.zst' | head -1)
SHA_FILE="${TAR_ZST}.sha256"
[ -f "$TAR_ZST" ] && [ -f "$SHA_FILE" ] || { t "ERROR: kernel tarball or .sha256 missing in OCI layer" >&2; exit 1; }

( cd "$(dirname "$TAR_ZST")" && sha256sum -c "$(basename "$SHA_FILE")" )

t "==> Extracting %s" "$(basename "$TAR_ZST")"
if command -v zstd >/dev/null 2>&1; then
    zstd -dc "$TAR_ZST" | tar -xf - -C "$TMPDIR/stage"
else
    python3 - "$TAR_ZST" "$TMPDIR/stage" <<'PYEOF'
import compression.zstd, io, sys, tarfile
src, dst = sys.argv[1], sys.argv[2]
with open(src, "rb") as f:
    data = compression.zstd.decompress(f.read())
with tarfile.open(fileobj=io.BytesIO(data), mode="r:") as tf:
    tf.extractall(dst, filter="fully_trusted")
PYEOF
fi

NEW_KVER=$(find "$TMPDIR/stage/lib/modules" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | head -1)
[ -n "$NEW_KVER" ] || { t "ERROR: could not detect kernel release inside tarball" >&2; exit 1; }
NEW_VMLINUZ="$TMPDIR/stage/lib/modules/${NEW_KVER}/vmlinuz"
NEW_DTB="$TMPDIR/stage/lib/modules/${NEW_KVER}/dtb/qcom/${DTB_BASE}.dtb"
[ -f "$NEW_VMLINUZ" ] || { t "ERROR: missing vmlinuz in %s" "$NEW_VMLINUZ" >&2; exit 1; }
[ -f "$NEW_DTB" ] || { t "ERROR: missing DTB %s" "$NEW_DTB" >&2; exit 1; }

# ---------- 6. Install modules, kernel image, DTBs and initramfs ----------
t "==> Installing /lib/modules/%s (keeping /lib/modules/%s intact)" "$NEW_KVER" "$CUR_KVER"
rm -rf "/lib/modules/${NEW_KVER}.new"
cp -a "$TMPDIR/stage/lib/modules/${NEW_KVER}" "/lib/modules/${NEW_KVER}.new"
rm -rf "/lib/modules/${NEW_KVER}"
mv "/lib/modules/${NEW_KVER}.new" "/lib/modules/${NEW_KVER}"
depmod -a "$NEW_KVER"

mkdir -p /boot/rp6 /boot/efi/void
cp "$NEW_VMLINUZ" "/boot/rp6/vmlinuz-${NEW_KVER}.tmp"
mv "/boot/rp6/vmlinuz-${NEW_KVER}.tmp" "/boot/rp6/vmlinuz-${NEW_KVER}"
cp "$NEW_DTB" "/boot/rp6/${DTB_BASE}-${NEW_KVER}.dtb.tmp"
mv "/boot/rp6/${DTB_BASE}-${NEW_KVER}.dtb.tmp" "/boot/rp6/${DTB_BASE}-${NEW_KVER}.dtb"

t "==> Installing kernel and versioned DTB into /boot/efi/void/"
cp "$NEW_VMLINUZ" "/boot/efi/void/vmlinuz-${NEW_KVER}.tmp"
mv "/boot/efi/void/vmlinuz-${NEW_KVER}.tmp" "/boot/efi/void/vmlinuz-${NEW_KVER}"
cp "$NEW_DTB" "/boot/efi/void/${DTB_BASE}-${NEW_KVER}.dtb.tmp"
mv "/boot/efi/void/${DTB_BASE}-${NEW_KVER}.dtb.tmp" "/boot/efi/void/${DTB_BASE}-${NEW_KVER}.dtb"

t "==> Generating /boot/efi/void/initramfs-%s.img via dracut" "$NEW_KVER"
dracut --force --no-hostonly-cmdline --no-hostonly-default-device \
    --kver "$NEW_KVER" "/boot/efi/void/initramfs-${NEW_KVER}.img.tmp"
mv "/boot/efi/void/initramfs-${NEW_KVER}.img.tmp" "/boot/efi/void/initramfs-${NEW_KVER}.img"

# ---------- 7. Update OpenABL entries (preserve current kernel as fallback) ----------
if [ "$CUR_KVER" != "$NEW_KVER" ]; then
    t "==> Preserving running kernel %s in %s" "$CUR_KVER" "$ENTRY_FALLBACK"
    sed "s|^title .*|title Void Linux RP6 (${CUR_KVER} fallback)|" "$ENTRY_MAIN" > "${ENTRY_FALLBACK}.tmp"
    mv "${ENTRY_FALLBACK}.tmp" "$ENTRY_FALLBACK"
fi

t "==> Updating %s for kernel %s" "$ENTRY_MAIN" "$NEW_KVER"
cat > "${ENTRY_MAIN}.tmp" <<EOF
title Void Linux RP6 (${NEW_KVER})
linux /void/vmlinuz-${NEW_KVER}
initrd /void/initramfs-${NEW_KVER}.img
devicetree /void/${DTB_BASE}-${NEW_KVER}.dtb
options ${CUR_OPTIONS}
EOF
mv "${ENTRY_MAIN}.tmp" "$ENTRY_MAIN"

# ---------- 8. Update companion RP6 audio firmware & ALSA UCM2 ----------
if [ "$WITH_AUDIO" -eq 1 ]; then
    t "==> Updating companion RP6 audio firmware and ALSA UCM2 (.bak preserved)"
    for pair in "${AUDIO_PAIRS[@]}"; do
        src="$TMPDIR/armada/${pair%%:*}"
        dst="${pair#*:}"
        mkdir -p "$(dirname "$dst")"
        if [ -f "$dst" ] && cmp -s "$src" "$dst"; then
            continue
        fi
        if [ -f "$dst" ] && [ ! -f "${dst}.bak" ]; then
            cp -a "$dst" "${dst}.bak"
        fi
        cp "$src" "${dst}.tmp"
        chmod 644 "${dst}.tmp"
        mv "${dst}.tmp" "$dst"
        t "    updated %s" "$dst"
    done
fi

sync
t ""
t "✓ Kernel %s installed (fallback %s kept in OpenABL)." "$NEW_KVER" "$CUR_KVER"
t "  Next: reboot, then verify:"
t "    uname -r"
t "    void-update --summary"
t "    wpctl status"
