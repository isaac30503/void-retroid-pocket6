#!/bin/bash
# install.sh — staged installer orchestrator for void-retroid-pocket6 (reads install/pieces.tsv).
# Never touches Qualcomm/Android UFS partitions (sda1..sda17, sdb..sdf) and never runs
# migrate-to-ufs.sh automatically.
#
# Usage:
#   bash install/install.sh --list          # show all stages in order
#   bash install/install.sh --stage N       # run or print instructions for stage N
set -euo pipefail
R=$(dirname "$(readlink -f "$0")"); until [ -f "$R/lib/common.sh" ] || [ "$R" = / ]; do R=$(dirname "$R"); done
. "$R/lib/common.sh"

case "${1:-}" in
    --list|"")
        python3 "$REPO_ROOT/install/pieces.py" --list
        exit 0
        ;;
    --stage)
        STAGE="${2:-}"
        [ -n "$STAGE" ] || { t "usage: bash %s --stage N" "$0" >&2; exit 2; }
        ;;
    *)
        t "usage: bash %s [--list | --stage N]" "$0" >&2
        exit 2
        ;;
esac

LINE=$(awk -F'\t' -v s="$STAGE" '!/^#/ && $1!="id" && $3==s {print; exit}' "$REPO_ROOT/install/pieces.tsv")
[ -n "$LINE" ] || { t "!! no piece found for stage %s" "$STAGE" >&2; exit 1; }

IFS="$(printf '\t')" read -r pid _machines _stage how installer doc _rest <<< "$LINE"
t "== Stage %s: %s (%s) ==" "$STAGE" "$pid" "$how"
t "   Doc: %s" "$doc"

case "$how" in
    root)
        t "   Running as root: sudo sh %s" "$REPO_ROOT/$installer"
        exec sudo sh "$REPO_ROOT/$installer"
        ;;
    user)
        t "   Running as user: sh %s" "$REPO_ROOT/$installer"
        exec sh "$REPO_ROOT/$installer"
        ;;
    manual)
        t "   Manual stage — follow %s/%s" "$REPO_ROOT" "$doc"
        ;;
    *)
        t "   Tool/helper stage (not installed directly)"
        ;;
esac
