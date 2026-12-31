if pgrep -x steam >/dev/null 2>&1; then
    : > /run/system-shutting-down
    for _u in $(ps -o user= -C steam | sort -u); do
        _p=$(pgrep -u "$_u" -x steam | head -1)
        _e=$(tr '\0' '\n' < /proc/$_p/environ 2>/dev/null | grep -E '^(HOME|USER|LOGNAME|DISPLAY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=' | tr '\n' ' ')
        chpst -u "$_u" env -i PATH=/usr/bin:/bin $_e /usr/bin/steam -shutdown </dev/null >/dev/null 2>&1 &
    done
    timeout 20 pidwait -x steam 2>/dev/null || true
    unset _u _p _e
fi
