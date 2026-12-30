# shellcheck shell=sh
# common.sh — shared helpers for void-retroid-pocket6 installers.
# Sourced by scripts under common/, rp6/, and install/.

if [ -z "${REPO_ROOT:-}" ]; then
    _r=$(dirname "$(readlink -f "$0")")
    while [ ! -f "$_r/lib/common.sh" ] && [ "$_r" != / ]; do
        _r=$(dirname "$_r")
    done
    REPO_ROOT=$_r
fi

TARGET_USER=${TARGET_USER:-${SUDO_USER:-$(id -un)}}
TARGET_HOME=${TARGET_HOME:-$(getent passwd "$TARGET_USER" 2>/dev/null | cut -d: -f6)}
[ -n "$TARGET_HOME" ] || TARGET_HOME=$HOME

t() {
    _fmt=$1; shift
    # shellcheck disable=SC2059
    printf -- "$_fmt\n" "$@"
}

need_root() {
    if [ "$(id -u)" -ne 0 ]; then
        t "Run as root: sudo sh %s" "$0" >&2
        exit 1
    fi
}

is_remove() {
    case "${1:-}" in
        --remove|--desinstalar) return 0 ;;
        *) return 1 ;;
    esac
}
