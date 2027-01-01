#!/bin/sh
# install-remoteplay.sh — SteamOS parity & low-latency Remote Play for Retroid Pocket 6 (SM8550):
#   - earlyoom + zramen (official Void aarch64 packages + runit services; lz4 50% compressed RAM swap)
#   - /etc/udev/rules.d/99-qcom-iris-video.rules (/dev/video-enc0, /dev/video-dec0)
#   - /etc/NetworkManager/conf.d/99-zzz-remoteplay-wifi.conf (wifi.powersave = 2)
#   - /etc/NetworkManager/dispatcher.d/99-remoteplay-lowlatency (power_save off + 6/5 GHz band ladder)
#   - /etc/sysctl.d/98-remoteplay.conf (UDP 4/16 MiB, tcp_slow_start_after_idle=0, inotify limits)
#   - /usr/share/applications/steam.desktop (-steamdeck -pipewire, .bak kept)
# Usage: sudo sh rp6/remoteplay/install-remoteplay.sh [--remove]
set -eu
R=$(dirname "$(readlink -f "$0")"); until [ -f "$R/lib/common.sh" ] || [ "$R" = / ]; do R=$(dirname "$R"); done
. "$R/lib/common.sh"
need_root

NM_CONF=/etc/NetworkManager/conf.d/99-zzz-remoteplay-wifi.conf
DISP=/etc/NetworkManager/dispatcher.d/99-remoteplay-lowlatency
SYSCTL=/etc/sysctl.d/98-remoteplay.conf
UDEV_VIDEO=/etc/udev/rules.d/99-qcom-iris-video.rules
LADDER_TSV=/etc/NetworkManager/remoteplay-ladder.tsv
STEAM_DESK=/usr/share/applications/steam.desktop

if is_remove "${1:-}"; then
    if [ -f "$LADDER_TSV" ]; then
        while IFS="$(printf '\t')" read -r child_uuid _rest; do
            [ -n "${child_uuid:-}" ] || continue
            nmcli connection delete uuid "$child_uuid" >/dev/null 2>&1 || true
        done < "$LADDER_TSV"
    fi
    rm -f "$NM_CONF" "$DISP" "$SYSCTL" "$UDEV_VIDEO" "$LADDER_TSV" /dev/video-enc0 /dev/video-dec0
    rm -rf /run/remoteplay-ladder
    [ -f "$STEAM_DESK.bak" ] && mv "$STEAM_DESK.bak" "$STEAM_DESK"
    udevadm control --reload-rules >/dev/null 2>&1 || true
    nmcli general reload >/dev/null 2>&1 || true
    sysctl --system >/dev/null 2>&1 || true
    t "removed Remote Play & parity configs (earlyoom/zramen services left untouched; remove with rm /var/service/earlyoom /var/service/zramen)"
    exit 0
fi

if ! xbps-query earlyoom >/dev/null 2>&1; then
    xbps-install -S earlyoom
fi
ln -sfn /etc/sv/earlyoom /var/service/earlyoom

if ! xbps-query zramen >/dev/null 2>&1; then
    xbps-install -S zramen
fi
cat > /etc/sv/zramen/conf.tmp <<'EOF'
export ZRAM_COMP_ALGORITHM=lz4
export ZRAM_SIZE=50
EOF
mv /etc/sv/zramen/conf.tmp /etc/sv/zramen/conf
ln -sfn /etc/sv/zramen /var/service/zramen

mkdir -p "${NM_CONF%/*}" "${DISP%/*}" "${SYSCTL%/*}" "${UDEV_VIDEO%/*}"

cat > "$UDEV_VIDEO.tmp" <<'EOF'
SUBSYSTEM=="video4linux", ATTR{name}=="qcom-iris-encoder", SYMLINK+="video-enc0"
SUBSYSTEM=="video4linux", ATTR{name}=="qcom-iris-decoder", SYMLINK+="video-dec0"
EOF
mv "$UDEV_VIDEO.tmp" "$UDEV_VIDEO"
udevadm control --reload-rules
udevadm trigger --subsystem-match=video4linux

cat > "$NM_CONF.tmp" <<'EOF'
[connection]
wifi.powersave = 2
EOF
mv "$NM_CONF.tmp" "$NM_CONF"

cat > "$SYSCTL.tmp" <<'EOF'
# Low-latency Remote Play + SteamOS parity (SM8550 kernel 7.2.6 without BBR/fq_codel)
net.core.rmem_max = 16777216
net.core.wmem_max = 16777216
net.core.rmem_default = 4194304
net.core.wmem_default = 4194304
net.core.netdev_max_backlog = 5000
net.ipv4.tcp_slow_start_after_idle = 0
fs.inotify.max_user_watches = 524288
fs.inotify.max_user_instances = 1024
EOF
mv "$SYSCTL.tmp" "$SYSCTL"
sysctl -p "$SYSCTL" >/dev/null

install -m 755 "$(dirname "$(readlink -f "$0")")/99-remoteplay-lowlatency" "$DISP.tmp"
mv "$DISP.tmp" "$DISP"
nmcli general reload >/dev/null 2>&1 || true
"$DISP" --seed

if [ -f "$STEAM_DESK" ]; then
    [ -f "$STEAM_DESK.bak" ] || cp -a "$STEAM_DESK" "$STEAM_DESK.bak"
    sed 's|^Exec=/usr/bin/steam %U$|Exec=/usr/bin/steam -steamdeck -pipewire %U|' "$STEAM_DESK" > "$STEAM_DESK.tmp"
    chmod 644 "$STEAM_DESK.tmp"
    mv "$STEAM_DESK.tmp" "$STEAM_DESK"
fi

t "installed Remote Play & SteamOS parity (V4L2, Wi-Fi powersave=2, sysctl, earlyoom, zramen, steam.desktop)"
