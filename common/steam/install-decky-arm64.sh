#!/bin/sh
# install-decky-arm64.sh — native aarch64 Decky Loader (PluginLoader-arm64, no box64) on Void runit.
# Defaults to v3.3.1 (compatible with Steam steamdeck_stable).
# Usage: sudo sh common/steam/install-decky-arm64.sh [--remove]
set -eu
R=$(dirname "$(readlink -f "$0")"); until [ -f "$R/lib/common.sh" ] || [ "$R" = / ]; do R=$(dirname "$R"); done
. "$R/lib/common.sh"
need_root

U=$TARGET_USER
H=$TARGET_HOME
HB="$H/homebrew"
SV=/etc/sv/decky
CEF="$H/.steam/steam/.cef-enable-remote-debugging"
VER="${DECKY_VERSION:-v3.3.1}"
URL="https://github.com/SteamDeckHomebrew/decky-loader/releases/download/${VER}/PluginLoader-arm64"

if is_remove "${1:-}"; then
    rm -f /var/service/decky
    rm -rf "${SV:?}" "${HB:?}/services"
    rm -f "$CEF"
    [ -L /home/deck ] && rm -f /home/deck
    t "removed Decky Loader (plugins in %s/plugins preserved)" "$HB"
    exit 0
fi

for p in psmisc inotify-tools; do
    xbps-query "$p" >/dev/null 2>&1 || xbps-install -S "$p"
done

sudo -u "$U" mkdir -p "$HB/services" "$HB/plugins" "$H/.steam/steam"
sudo -u "$U" touch "$CEF"
[ -e /home/deck ] || ln -s "$H" /home/deck

if [ "$(cat "$HB/services/.loader.version" 2>/dev/null)" != "$VER" ] || [ ! -x "$HB/services/PluginLoader" ]; then
    [ -e /var/service/decky ] && sv stop decky >/dev/null 2>&1 || true
    curl -fsSL "$URL" -o "$HB/services/PluginLoader.download"
    chmod 755 "$HB/services/PluginLoader.download"
    mv -f "$HB/services/PluginLoader.download" "$HB/services/PluginLoader"
    printf '%s\n' "$VER" > "$HB/services/.loader.version"
fi

mkdir -p "$SV/log" /var/log/decky
cat > "$SV/run.tmp" <<EOF
#!/bin/sh
# Native aarch64 Decky Loader (event-driven self-update watcher via inotifywait).
exec 2>&1
cd "$HB/services" || exit 1
v0=\$(cat .loader.version 2>/dev/null)
FIFO=/run/decky-events; rm -f "\$FIFO"; mkfifo -m 600 "\$FIFO"; exec 3<>"\$FIFO"
( env PLUGIN_PATH="$HB/plugins" UNPRIVILEGED_PATH="$HB" UNPRIVILEGED_USER="$U" \\
      LOG_LEVEL=INFO KEEP_SYSTEMD_SERVICE=1 "$HB/services/PluginLoader"
  echo EXITED >&3 ) &
decky=\$!
inotifywait -q -m -e close_write,moved_to,attrib --format '%e %f' "$HB/services" >&3 &
ino=\$!
finish() { pkill -P \$decky 2>/dev/null; kill \$ino 2>/dev/null; wait; exec 3<&-; rm -f "\$FIFO"; }
trap 'finish; exit 0' TERM INT
while read -r ev f <&3; do
    [ "\$ev" = EXITED ] && break
    v=\$(cat .loader.version 2>/dev/null)
    [ -n "\$v" ] && [ "\$v" != "\$v0" ] || continue
    [ ! -e PluginLoader.new ] && [ -x PluginLoader ] || continue
    echo "Decky: binary \$v ready; restarting"
    break
done
finish
EOF
cat > "$SV/log/run.tmp" <<'EOF'
#!/bin/sh
exec svlogd -tt /var/log/decky
EOF
printf 's1000000\nn2\n' > /var/log/decky/config
chmod 755 "$SV/run.tmp" "$SV/log/run.tmp"
mv "$SV/run.tmp" "$SV/run"
mv "$SV/log/run.tmp" "$SV/log/run"
if [ -L /var/service/decky ]; then
    sv restart decky
else
    ln -s "$SV" /var/service/
fi
t "installed native aarch64 Decky Loader %s" "$VER"
