#!/bin/bash
# audit-void-arm.sh — READ-ONLY audit of Void Linux ARM64 (Retroid Pocket 6 / SM8550), without root.
# Used by mantenedor-void-arm and manually over SSH. Changes nothing on the system.
#
# Usage:
#   bash common/agent/audit-void-arm.sh --make-index ~/src/void-retroid-pocket6 > /tmp/rp6-repo-index.txt
#   scp -q /tmp/rp6-repo-index.txt retroid-void:/tmp/ && \
#     ssh -o BatchMode=yes retroid-void bash -s -- --index /tmp/rp6-repo-index.txt < common/agent/audit-void-arm.sh
set -u

INDEX=""
while [ $# -gt 0 ]; do
    case "$1" in
        --index) INDEX="$2"; shift 2 ;;
        --make-index)
            python3 -I - "$2" <<'PY'
import os, sys
base = sys.argv[1]
tsv = os.path.join(base, "install", "pieces.tsv")
if os.path.isfile(tsv):
    with open(tsv, encoding="utf-8") as f:
        for l in f:
            if l.strip() and not l.startswith(("#", "id\t")):
                print("P", l.rstrip("\n"))
PY
            exit 0
            ;;
        *) shift ;;
    esac
done

AUDIT_FINDINGS=$(mktemp /tmp/audit-void-arm.XXXXXX)
trap 'rm -f "$AUDIT_FINDINGS"' EXIT
finding() { printf '%s\t%s\t%s\n' "$1" "$2" "${3:-}" >> "$AUDIT_FINDINGS"; }

echo "=== Audit Void ARM64 ($(hostname), $(date '+%F %T')) ==="
echo "OS: $(sed -n 's/^PRETTY_NAME=//p' /etc/os-release 2>/dev/null | tr -d '"') | Kernel: $(uname -r) | Arch: $(uname -m)"

echo ""
echo "=== 1. Runit services vs D-Bus ==="
ls -1 /var/service 2>/dev/null | tr '\n' ' '; echo ""
for svc in rtkit polkitd; do
    if [ -e "/var/service/$svc" ]; then
        finding "WARN" "runit: $svc is linked in /var/service (D-Bus starts it on demand; causes 1/s relaunch loop)" "sudo rm /var/service/$svc"
    fi
done
if [ -e /run/systemd/system ]; then
    finding "CRITICAL" "init: /run/systemd/system exists on a runit system" "remove /run/systemd/system and find what created it"
fi

echo ""
echo "=== 2. SM8550 / ARM64 hardware & Game Mode runtime ==="
UIC=$(cat /sys/module/ufshcd_core/parameters/uic_cmd_timeout 2>/dev/null || echo "missing")
echo "UFS uic_cmd_timeout: $UIC"
[ "$UIC" = "3000" ] || finding "WARN" "SM8550 UFS quirk: uic_cmd_timeout=$UIC (expected 3000)" "check /etc/rc.local"

if [ ! -e /proc/sys/fs/binfmt_misc/FEX-x86_64 ]; then
    finding "WARN" "binfmt_misc: FEX-x86_64 not registered" "check /etc/rc.local FEX binfmt registration"
fi
if [ -e /proc/sys/fs/binfmt_misc/box64 ]; then
    finding "WARN" "binfmt_misc: box64 registered globally alongside FEX-x86_64" "sudo rm -f /etc/binfmt.d/box64.conf && sudo sh -c 'echo -1 > /proc/sys/fs/binfmt_misc/box64'"
fi

for v in /dev/video-enc0 /dev/video-dec0; do
    [ -L "$v" ] || finding "WARN" "V4L2: $v symlink missing (Remote Play HW encode/decode)" "sudo sh rp6/remoteplay/install-remoteplay.sh"
done

PS_STATE=$(iw dev wlp1s0 get power_save 2>/dev/null | awk '{print $3}' || echo "unknown")
echo "Wi-Fi wlp1s0 power_save: $PS_STATE"
[ "$PS_STATE" = "off" ] || [ "$PS_STATE" = "unknown" ] || finding "WARN" "Wi-Fi: wlp1s0 power_save=$PS_STATE (expected off)" "sudo /etc/NetworkManager/dispatcher.d/99-remoteplay-lowlatency --seed"

if busctl get-property org.shadowblip.InputPlumber /org/shadowblip/InputPlumber/CompositeDevice0 org.shadowblip.Input.CompositeDevice TargetDevices >/dev/null 2>&1; then
    TD=$(busctl get-property org.shadowblip.InputPlumber /org/shadowblip/InputPlumber/CompositeDevice0 org.shadowblip.Input.CompositeDevice TargetDevices 2>/dev/null)
    echo "InputPlumber TargetDevices: $TD"
    echo "$TD" | grep -q 'keyboard' || finding "WARN" "InputPlumber: keyboard target missing (Volume Up on gpio-keys disabled)" "check /usr/share/steamos-manager/devices/retroid-pocket-6.toml and restart steamos-manager + inputplumber"
fi

SM_BUS=$(dbus-send --system --print-reply --dest=org.freedesktop.DBus / org.freedesktop.DBus.NameHasOwner string:com.steampowered.SteamOSManager1 2>/dev/null | awk '/boolean/{print $2}')
echo "steamos-manager D-Bus: ${SM_BUS:-false}"
[ "${SM_BUS:-}" = "true" ] || finding "WARN" "steamos-manager: com.steampowered.SteamOSManager1 not on system bus" "sudo sv status steamos-manager && tail -n 20 /var/log/steamos-manager/current"

if grep -q ':0539 ' /proc/net/tcp 2>/dev/null; then
    echo "Decky Loader TCP 1337: listening"
else
    finding "INFO" "Decky Loader: TCP 127.0.0.1:1337 not listening" "sudo sv status decky"
fi

echo ""
echo "=== 3. Packages & runtime ==="
echo "Held: $(xbps-query -H 2>/dev/null | tr '\n' ' ')"
ORPHANS=$(xbps-query -O 2>/dev/null | tr '\n' ' ')
echo "Orphans: ${ORPHANS:-none}"
[ -n "${ORPHANS:-}" ] && finding "INFO" "orphans present: $ORPHANS (review before removing; never -o)" "sudo xbps-remove <pkg> (by name; never -o)"
echo "RAM: $(free -m | awk '/^Mem:/{printf "%d MiB used / %d MiB avail", $3, $7}')"

echo ""
echo "=== 4. Piece inventory (install/pieces.tsv) ==="
if [ -n "$INDEX" ] && [ -r "$INDEX" ]; then
    python3 -I - "$INDEX" "$AUDIT_FINDINGS" <<'PY'
import glob, os, re, sys
idx, fpath = sys.argv[1:3]
home = os.path.expanduser("~")
checked = 0
missing_total = 0
with open(idx, encoding="utf-8") as f:
    for line in f:
        if not line.startswith("P "):
            continue
        cols = line[2:].rstrip("\n").split("\t")
        if len(cols) < 9:
            continue
        pid, machines, stage, how, installer, doc, sources, installs, undo = cols[:9]
        if "R" not in machines or installs == "-":
            continue
        checked += 1
        miss = []
        for item in installs.split():
            if item.startswith("grep:"):
                _, path, rx = item.split(":", 2)
                path = path.replace("~/", home + "/", 1)
                try:
                    txt = open(path, encoding="utf-8", errors="replace").read()
                    if not re.search(rx, txt):
                        miss.append(item)
                except OSError:
                    miss.append(item)
            elif item.startswith("xbps-local:"):
                continue
            else:
                p = item.replace("~/", home + "/", 1)
                if "*" in p:
                    if not glob.glob(p):
                        miss.append(item)
                elif not (os.path.exists(p) or os.path.islink(p)):
                    miss.append(item)
        if miss:
            missing_total += len(miss)
            print(f"!! piece {pid}: missing {' '.join(miss)}")
            with open(fpath, "a", encoding="utf-8") as fh:
                fh.write(f"WARN\tpiece {pid}: missing {' '.join(miss)}\tsee {doc}\n")
print(f"Checked {checked} pieces ({missing_total} missing items)")
PY
else
    echo "(no --index provided; skipping pieces.tsv check)"
fi

echo ""
echo "=== 5. Findings ==="
if [ -s "$AUDIT_FINDINGS" ]; then
    for sev in CRITICAL WARN INFO; do
        awk -F'\t' -v s="$sev" '$1==s { printf "%-9s %s\n", $1, $2; if ($3!="") printf "          -> %s\n", $3 }' "$AUDIT_FINDINGS"
    done
else
    echo "NONE (0 CRITICAL, 0 WARN, 0 INFO)"
fi
