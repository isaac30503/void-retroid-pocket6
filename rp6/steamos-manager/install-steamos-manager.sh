#!/bin/sh
# install-steamos-manager.sh — installs native aarch64 steamos-manager v26.4.1 (built with
# rp6/steamos-manager/build-steamos-manager.sh) as a runit service on Void Linux aarch64.
# Usage: sudo sh rp6/steamos-manager/install-steamos-manager.sh [/path/to/tarball | --remove]
set -eu
R=$(dirname "$(readlink -f "$0")"); until [ -f "$R/lib/common.sh" ] || [ "$R" = / ]; do R=$(dirname "$R"); done
. "$R/lib/common.sh"
need_root

MAN=/usr/local/share/steamos-manager-void/manifest
SV=/etc/sv/steamos-manager
DEFAULT_TAR="$R/rp6/steamos-manager/steamos-manager-v26.4.1-rp6-arm64.tar.gz"
[ -f "$DEFAULT_TAR" ] || DEFAULT_TAR="/tmp/steamos-manager-v26.4.1-rp6-arm64.tar.gz"
TAR="${1:-$DEFAULT_TAR}"

reload_dbus() {
    dbus-send --system --type=method_call --dest=org.freedesktop.DBus / org.freedesktop.DBus.ReloadConfig
}

if is_remove "${1:-}"; then
    rm -f /var/service/steamos-manager
    [ -f "$MAN" ] && xargs -d '\n' rm -f < "$MAN"
    rm -rf "${SV:?}" "${MAN%/*}" /usr/share/steamos-manager /etc/steamos-manager
    reload_dbus
    t "removed steamos-manager"
    exit 0
fi

[ -f "$TAR" ] || { t "missing %s (run build-steamos-manager.sh first)" "$TAR"; exit 1; }
for p in speech-dispatcher glib; do
    xbps-query "$p" >/dev/null 2>&1 || xbps-install -S "$p"
done

T=$(mktemp -d); trap 'rm -rf "${T:?}"' EXIT
tar xzf "$TAR" -C "$T"
rm -rf "${T:?}/usr/lib/systemd" "${T:?}/usr/share/dbus-1/services" "${T:?}/usr/share/dbus-1/system-services"
mkdir -p "${MAN%/*}" /etc/steamos-manager/remotes.d
( cd "$T" && find . -type f | sed 's|^\.||' ) > "$MAN"
while read -r f; do
    case "$f" in /usr/bin/*|/usr/lib/steamos-manager) m=755 ;; *) m=644 ;; esac
    install -D -m "$m" "$T$f" "$f"
done < "$MAN"

sha256sum /usr/lib/steamos-manager /usr/bin/steamosctl > "${MAN%/*}/sha256.tmp"
mv "${MAN%/*}/sha256.tmp" "${MAN%/*}/sha256"
basename "$TAR" .tar.gz > "${MAN%/*}/package.tmp"
mv "${MAN%/*}/package.tmp" "${MAN%/*}/package"
xbps-pkgdb -m manual speech-dispatcher >/dev/null 2>&1 || true
reload_dbus

mkdir -p "$SV/log" /var/log/steamos-manager
cat > "$SV/run.tmp" <<'EOS'
#!/bin/sh
exec 2>&1
sv check dbus >/dev/null || exit 1
mountpoint -q /sys/kernel/tracing || mount -t tracefs nodev /sys/kernel/tracing || exit 1
export RUST_LOG=info
exec /usr/lib/steamos-manager -r
EOS
printf '#!/bin/sh\nexec svlogd -tt /var/log/steamos-manager\n' > "$SV/log/run.tmp"
chmod 755 "$SV/run.tmp" "$SV/log/run.tmp"
mv "$SV/run.tmp" "$SV/run"
mv "$SV/log/run.tmp" "$SV/log/run"
if [ -L /var/service/steamos-manager ]; then
    sv restart steamos-manager
else
    ln -s "$SV" /var/service/
fi
t "installed steamos-manager (%s files)" "$(wc -l < "$MAN")"
