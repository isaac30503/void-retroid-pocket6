#!/bin/bash
# tests/run.sh — automated tests of the pieces that can run anywhere (no root, no network, no Void):
# install/pieces.py, the parsing and display helpers of void-update, and systemd-compat.
# Run by GitHub Actions (.github/workflows/ci.yml) and by hand: bash tests/run.sh   (exit 1 if a test fails)
# shellcheck disable=SC2034,SC2154  # void-update's configuration and colors: set and read by its libraries (base.sh)
set -uo pipefail
[ "$(id -u)" = 0 ] && { echo "tests/run.sh: run it as your normal user, not as root" >&2; exit 2; }
REPO=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
pass=0; failed=0
check() {   # check NAME EXPECTED ACTUAL
    if [ "$2" = "$3" ]; then pass=$((pass + 1))
    else failed=$((failed + 1)); printf '!! FAIL %s\n   expected: %q\n   got:      %q\n' "$1" "$2" "$3"; fi
}

# ---- install/pieces.py: single-owner coverage and missing docs/installers are caught -----------------------
test_pieces() {
    local W=$TMP/pieces out
    mkdir -p "$W"
    (cd "$REPO" && git ls-files -z --cached --others --exclude-standard | tar --null -T - -cf -) | tar -xf - -C "$W"
    (cd "$W" && git init -q && git add -A) >/dev/null 2>&1
    python3 -I "$W/install/pieces.py" --check >/dev/null; check "pieces: the clone is in order" 0 $?
    echo 'echo hi' > "$W/common/stray.sh"; (cd "$W" && git add common/stray.sh)
    out=$(python3 -I "$W/install/pieces.py" --check 2>&1)
    check "pieces: a file without piece" yes "$(grep -q 'unowned file.*common/stray.sh' <<< "$out" && echo yes)"
    rm "$W/common/stray.sh"; (cd "$W" && git rm -q --cached common/stray.sh)
    printf 'dup\tR\t19\troot\trp6/power/install-power-button.sh\tdocs/README.md\trp6/power/install-power-button.sh\t/x\t--remove\n' >> "$W/install/pieces.tsv"
    out=$(python3 -I "$W/install/pieces.py" --check 2>&1)
    check "pieces: a file with two owners" yes "$(grep -q 'file owned by two pieces: rp6/power/install-power-button.sh' <<< "$out" && echo yes)"
    git -C "$W" checkout -q -- install/pieces.tsv
    printf 'bad-doc\tR\t19\ttool\t-\tdocs/does-not-exist.md\t-\t-\ttool\n' >> "$W/install/pieces.tsv"
    out=$(python3 -I "$W/install/pieces.py" --check 2>&1)
    check "pieces: missing doc caught" yes "$(grep -q 'bad-doc: missing doc docs/does-not-exist.md' <<< "$out" && echo yes)"
}

# ---- void-update -------------------------------------------------------------------------------------------
test_void_update() (
    pass=0; failed=0   # subshell: reports counts through a file
    export XDG_STATE_HOME=$TMP/state XDG_CONFIG_HOME=$TMP/config XDG_RUNTIME_DIR=$TMP
    mkdir -p "$XDG_CONFIG_HOME/void-update"
    cat > "$XDG_CONFIG_HOME/void-update/void-update.conf" <<'CONF'
# comment
check_timeout = 30   # seconds
news="false"
tray_icon_style=purple
notifications=$(touch "$XDG_RUNTIME_DIR/PWNED")
unknown_key=1
check_interval_hours=abc
CONF
    t() { local f=$1; shift; printf "$f\n" "$@"; }
    L=$REPO/common/void-update/lib
    # shellcheck source=/dev/null
    . "$L/base.sh"
    # shellcheck source=/dev/null
    . "$L/check.sh"
    # shellcheck source=/dev/null
    . "$L/list.sh"
    # shellcheck source=/dev/null
    . "$L/proton-cachyos.sh"
    # shellcheck source=/dev/null
    . "$L/armada-proton.sh"
    check "config: number with spaces and comment" 30 "$check_timeout"
    check "config: quoted boolean" false "$news"
    check "config: invalid value ignored" light "$tray_icon_style"
    check "config: invalid number ignored" 6 "$check_interval_hours"
    check "config: never run as code" "true no" "$notifications $([ -e "$TMP/PWNED" ] && echo yes || echo no)"
    check "pkgname" "mesa-vulkan-freedreno" "$(echo mesa-vulkan-freedreno-26.2.8_2 | vu_pkgname)"
    xbps-query() { printf 'ii %s desc\n' foo-1.2.10_1 mesa-vulkan-freedreno-26.2.7_1 gamescope-3.17.3_1; }
    printf '%s\n' 'foo-1.2.11_1 update aarch64 https://repo 100 50' \
        'mesa-vulkan-freedreno-26.2.8_2 update aarch64 https://repo 100 50' 'newpkg-0.1_1 install aarch64 https://repo 1 1' > "$TMP/raw"
    vu_write_pending "$TMP/raw"
    check "pending list" "foo 1.2.10_1 -> 1.2.11_1
mesa-vulkan-freedreno 26.2.7_1 -> 26.2.8_2
newpkg (new) -> 0.1_1" "$(cat "$VU_STATE/packages")"
    check "raw output kept" yes "$([ -s "$VU_STATE/xbps-raw" ] && [ ! -e "$TMP/raw" ] && echo yes)"
    check "count" 3 "$(vu_count "$VU_STATE/packages")"
    check "count of an empty file" 0 "$(: > "$TMP/empty"; vu_count "$TMP/empty")"
    c_bold=''; c_red=''; c_green=''; c_off=''
    check "versions without colors" "foo 1.2.10_1 -> 1.2.11_1" "$(echo 'foo 1.2.10_1 -> 1.2.11_1' | vu_color_versions)"
    c_bold='<b>'; c_red='<r>'; c_green='<g>'; c_off='</>'
    check "versions: whole changed part colored" "<b>foo</> 1.2.<r><b>10_1</> -> 1.2.<g><b>11_1</>" \
        "$(echo 'foo 1.2.10_1 -> 1.2.11_1' | vu_color_versions)"
    check "versions: only the revision" "<b>bar</> 2.0_<r><b>1</> -> 2.0_<g><b>2</>" "$(echo 'bar 2.0_1 -> 2.0_2' | vu_color_versions)"
    check "versions: new package" "newpkg (new) -> 0.1_1" "$(echo 'newpkg (new) -> 0.1_1' | vu_color_versions)"
    uname() { echo aarch64; }
    check "proton-cachyos: aarch64 maps to arm64" "arm64" "$(vu_proton_arch)"
    mkdir -p "$TMP/ap"
    echo "v11.0-20261203-7" > "$TMP/ap/.version"
    VU_ARMADA_PROTON_VER="$TMP/ap/.version"
    vu_armada_proton_latest_tag() { echo "v11.0-20261203-8"; }
    : > "$VU_STATE/proton"
    vu_armada_proton_check
    check "armada-proton: outdated appended to proton state" "armada-proton v11.0-20261203-7 -> v11.0-20261203-8" "$(cat "$VU_STATE/proton")"
    vu_armada_proton_clear_state
    check "armada-proton: clear_state removes entry" "" "$(cat "$VU_STATE/proton")"
    echo "$pass $failed" > "$TMP/vu-result"
)

# ---- systemd-compat: answers and exit codes of systemd, runit through a fake sv, real session units --------
test_systemd_compat() {
    local S=$TMP/sc C=$REPO/common/systemd-compat out t0 tok1 tok2 pid s
    mkdir -p "$S/etc/units.d" "$S/sv" "$S/service" "$S/run" "$S/xdg" "$S/log/decky"; chmod 700 "$S/xdg"
    cat > "$S/etc/units.d/50-test.conf" <<EOF
plugin_loader  system  runit  decky  log=$S/log/decky/current
hhd@*          system  deny
filter-chain   user    exec   sleep 300
EOF
    for s in decky inputplumber steamos-manager; do mkdir -p "$S/sv/$s"; printf '#!/bin/sh\nexec sleep 1\n' > "$S/sv/$s/run"; chmod +x "$S/sv/$s/run"; done
    for s in decky inputplumber; do mkdir -p "$S/service/$s/supervise"; echo run > "$S/service/$s/supervise/stat"; echo 1 > "$S/service/$s/supervise/pid"; done
    printf '#!/bin/sh\necho "sv $*" >> %s/sv-calls\n' "$S" > "$S/sv-fake"; chmod +x "$S/sv-fake"
    printf '2001-01-01_00:00:00.00001 before this boot\n%s Decky Started\n' "$(date -u +%Y-%m-%d_%H:%M:%S.00001)" > "$S/log/decky/current"
    sc() { c=$1; shift; env SYSTEMD_COMPAT_LIB="$C" SYSTEMD_COMPAT_ETC="$S/etc" SYSTEMD_COMPAT_SV_DIR="$S/sv" SYSTEMD_COMPAT_SERVICE_DIR="$S/service" \
              SYSTEMD_COMPAT_RUN="$S/run" SYSTEMD_COMPAT_SYSTEMD_RUN="$S/run-systemd-system" SYSTEMD_COMPAT_SV="$S/sv-fake" XDG_RUNTIME_DIR="$S/xdg" sh "$C/$c" "$@"; }

    out=$(sc systemctl is-active inputplumber.service); check "sc: runit service by name" "active 0" "$out $?"
    out=$(sc systemctl is-active plugin_loader); check "sc: alias of units.d (plugin_loader -> decky)" "active 0" "$out $?"
    out=$(sc systemctl is-active steamos-manager); check "sc: service not linked in /var/service" "inactive 3" "$out $?"
    out=$(sc systemctl is-active hhd@0.service); check "sc: deny" "inactive 3" "$out $?"
    out=$(sc systemctl is-active 'hhd@*.service'); check "sc: pattern of deny" "inactive 3" "$out $?"
    out=$(sc systemctl is-active 'foo@*.service'); check "sc: pattern without matches" "inactive 3" "$out $?"
    out=$(sc systemctl start nope 2>&1); check "sc: start of a unit not found (systemd's text, exit 5)" "Failed to start nope.service: Unit nope.service not found. 5" "$out $?"
    out=$(sc systemctl show nope -p LoadState --value); check "sc: show of a unit not found" "not-found" "$out"
    out=$(sc systemctl restart plugin_loader 2>&1); check "sc: control without root" "Failed to restart plugin_loader.service: Interactive authentication required. 4" "$out $?"
    out=$(sc systemctl list-units --type=service --state=active --no-legend --plain | awk '{print $1}' | sort | paste -sd' ')
    check "sc: list-units with the alias" "inputplumber.service plugin_loader.service" "$out"
    out=$(sc systemctl is-system-running); check "sc: is-system-running (not booted with systemd)" "offline 1" "$out $?"
    sc systemctl --user list-jobs >/dev/null 2>&1; check "sc: --user list-jobs fails (Xfce's xinitrc)" 1 $?
    sc systemctl daemon-reload; check "sc: daemon-reload" 0 $?
    check "sc: requests.log has the unit not found" yes "$(grep -q $'\tnot-found\tstart nope\t' "$S/xdg/systemd-compat/requests.log" && echo yes)"
    check "sc: the session probe is not logged" "" "$(grep 'list-jobs' "$S/xdg/systemd-compat/requests.log")"
    check "sc: a unit of deny is not logged (name and pattern)" "" "$(grep 'hhd' "$S/xdg/systemd-compat/requests.log")"

    if unshare -r true 2>/dev/null; then
        : > "$S/sv-calls"
        unshare -r sh -c "$(declare -f sc); C='$C'; S='$S'; sc systemctl restart plugin_loader" >/dev/null 2>&1
        check "sc: restart as root calls sv" "sv restart $S/service/decky" "$(cat "$S/sv-calls")"
        : > "$S/sv-calls"
        out=$(unshare -r sh -c "echo \$\$ > '$S/service/decky/supervise/pid'; $(declare -f sc); C='$C'; S='$S'; sc systemctl restart plugin_loader; echo \$?; true")
        for _ in 1 2 3 4 5 6 7 8 9 10; do [ -s "$S/sv-calls" ] && break; sleep 0.1; done
        check "sc: restart from inside the service: detached, returns at once" "0|sv restart $S/service/decky" "$out|$(cat "$S/sv-calls")"
    else
        echo "   (skipped: no user namespaces here) systemd-compat as root"
    fi

    tok1=$(sc systemctl --user show filter-chain.service --property=InvocationID --property=MainPID --value | paste -sd' ')
    check "sc: exec unit not started: empty invocation, MainPID 0" " 0" "$tok1"
    sc systemctl --user restart filter-chain.service; check "sc: restart of an exec unit" 0 $?
    out=$(sc systemctl --user is-active filter-chain.service); check "sc: exec unit active" active "$out"
    tok1=$(sc systemctl --user show filter-chain.service --property=InvocationID --property=MainPID --value | paste -sd' ')
    sc systemctl --user restart filter-chain.service
    tok2=$(sc systemctl --user show filter-chain.service --property=InvocationID --property=MainPID --value | paste -sd' ')
    check "sc: the token changes on restart" yes "$([ -n "${tok1% *}" ] && [ "$tok1" != "$tok2" ] && echo yes)"
    pid=${tok2#* }
    sc systemctl --user stop filter-chain.service
    out=$(sc systemctl --user is-active filter-chain.service); check "sc: stopped exec unit" inactive "$out"
    s=$(cat "/proc/$pid/stat" 2>/dev/null); s=${s##*) }; s=${s%% *}
    check "sc: its process is gone" gone "$(case ${s:-Z} in Z|X) echo gone ;; *) echo "alive ($s)" ;; esac)"

    t0=$(date +%s)
    sc systemd-run --user --unit=kiosk --collect --quiet --nice=10 --property=CPUWeight=20 --setenv=URL=secret \
        sh -c 'echo "url=$URL nice=$(cut -d" " -f19 /proc/self/stat)"; exec sleep 300'
    check "sc: systemd-run" 0 $?
    sleep 0.3
    out=$(sc systemctl --user is-active kiosk); check "sc: transient unit active" active "$out"
    out=$(sc journalctl --user _SYSTEMD_USER_UNIT=kiosk.service --since=@"$t0" --lines=2 --output=cat --no-pager)
    check "sc: its output (environment and nice applied)" "url=secret nice=10" "$out"
    check "sc: the value of --setenv is hidden in requests.log" "" "$(grep -F secret "$S/xdg/systemd-compat/requests.log")"
    sc systemctl --user stop --no-block kiosk; sleep 0.3
    out=$(sc systemctl --user is-active kiosk); check "sc: transient unit stopped" inactive "$out"
    out=$(echo hi | sc systemd-run --user --pipe --quiet sh -c 'read x; echo "got $x"'); check "sc: systemd-run --pipe" "got hi" "$out"

    out=$(sc journalctl -b -u plugin_loader -o cat --no-pager); check "sc: journalctl -b -u (svlogd)" "Decky Started" "$out"
    out=$(sc journalctl -u plugin_loader -o cat | head -1); check "sc: journalctl without -b: older lines too" "before this boot" "$out"
    out=$(sc journalctl -u plugin_loader -o cat --grep 'decky'); check "sc: --grep lowercase = case-insensitive" "Decky Started" "$out"
    out=$(sc journalctl -u plugin_loader -o cat --grep 'DECKY'); check "sc: --grep with a capital = case-sensitive" "-- No entries --" "$out"
    out=$(sc journalctl -u plugin_loader --since "-10 days" --grep '^Decky' --no-pager); check "sc: --since '-10 days' and anchored --grep on short output" yes "$(case $out in *' Decky Started') echo yes ;; esac)"
    sc journalctl -b -1 -k >/dev/null 2>&1; check "sc: journalctl -b -1 (previous boots are not kept)" 1 $?

    mkdir -p "$S/run-systemd-system/sleep.target.wants"
    cat > "$S/run-systemd-system/panel-de-control-sleep-cores.service" <<EOF
[Unit]
Before=sleep.target
[Service]
Type=oneshot
ExecStart=/bin/sh -c 'echo 1 > "$S/cpu-online"; [ "\$\$(cat "$S/cpu-online")" = 1 ] && echo ok > "$S/sleep-ran"'
EOF
    ln -s ../panel-de-control-sleep-cores.service "$S/run-systemd-system/sleep.target.wants/panel-de-control-sleep-cores.service"
    sc systemctl daemon-reload; check "sc: daemon-reload collects sleep unit" "0|no|yes" "$?|$([ -e "$S/run-systemd-system" ] && echo yes || echo no)|$([ -x "$S/run/sleep-pre/panel-de-control-sleep-cores" ] && echo yes || echo no)"
    SYSTEMD_COMPAT_RUN="$S/run" SYSTEMD_COMPAT_SYSTEMD_RUN="$S/run-systemd-system" sh "$C/system-sleep" pre suspend
    check "sc: system-sleep pre runs collected unit" "ok" "$(cat "$S/sleep-ran" 2>/dev/null)"
}

# ---- fetch-assets.sh: --check detects present/matching, missing, and mismatched sha256 ---------------------
test_fetch_assets() {
    local W=$TMP/assets sum
    mkdir -p "$W/install" "$W/lib" "$W/rp6"
    cp "$REPO/lib/common.sh" "$W/lib/common.sh"
    cp "$REPO/install/fetch-assets.sh" "$W/install/fetch-assets.sh"
    printf 'dummy binary payload\n' > "$W/rp6/sample.bin"
    sum=$(sha256sum "$W/rp6/sample.bin" | cut -d' ' -f1)
    printf '# release: assets-test\nsample.bin\t%s\trp6/sample.bin\n' "$sum" > "$W/install/assets.tsv"
    bash "$W/install/fetch-assets.sh" --check >/dev/null 2>&1; check "fetch-assets: matching sha256 passes" 0 $?
    printf 'tampered\n' > "$W/rp6/sample.bin"
    bash "$W/install/fetch-assets.sh" --check >/dev/null 2>&1; check "fetch-assets: wrong sha256 fails" 1 $?
    rm -f "$W/rp6/sample.bin"
    bash "$W/install/fetch-assets.sh" --check >/dev/null 2>&1; check "fetch-assets: missing file fails" 1 $?
}

test_pieces
test_void_update
read -r p f < "$TMP/vu-result"; pass=$((pass + p)); failed=$((failed + f))
test_systemd_compat
test_fetch_assets
printf '%s passed, %s failed\n' "$pass" "$failed"
[ "$failed" = 0 ]
