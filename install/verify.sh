#!/bin/bash
# verify.sh — integrity checks for void-retroid-pocket6 (read-only, no root).
# Checks: script syntax (sh/bash/python3), ShellCheck (when installed), install/pieces.tsv
# single-owner coverage, and generic MAC/UUID leak scan.
# Usage: bash install/verify.sh [--ci]
set -uo pipefail
R=$(dirname "$(readlink -f "$0")"); until [ -f "$R/lib/common.sh" ] || [ "$R" = / ]; do R=$(dirname "$R"); done
. "$R/lib/common.sh"
cd "$REPO_ROOT" || exit 1

bad=0
ok()   { t "   ok    %s" "$1"; }
fail() { t "!! FAIL  %s" "$1"; bad=1; }

t "== syntax"
while IFS= read -r f; do
    [ -f "$f" ] || continue
    case "$f" in
        *.py) python3 -m py_compile "$f" 2>/dev/null || fail "$f" ;;
        *.fish)
            if command -v fish >/dev/null 2>&1; then
                fish -n "$f" 2>/dev/null || fail "$f"
            fi
            ;;
        *)
            head1=$(head -c 64 "$f" | tr -d '\0')
            case "$head1" in
                '#!/bin/bash'*|'#!/usr/bin/env bash'*) bash -n "$f" 2>/dev/null || fail "$f" ;;
                '#!/bin/sh'*) sh -n "$f" 2>/dev/null || fail "$f" ;;
                '#!/usr/bin/python3'*|'#!/usr/bin/env python3'*) python3 -m py_compile "$f" 2>/dev/null || fail "$f" ;;
            esac
            ;;
    esac
done < <(git ls-files --cached --others --exclude-standard 2>/dev/null | grep . || find common rp6 lib install -type f)
find . -name __pycache__ -prune -exec rm -rf {} + 2>/dev/null || true
ok "scripts"

if command -v shellcheck >/dev/null 2>&1; then
    t "== shellcheck"
    sc_bad=0
    while IFS= read -r f; do
        [ -f "$f" ] || continue
        head1=$(head -c 64 "$f" | tr -d '\0')
        case "$head1" in
            '#!/bin/bash'*|'#!/usr/bin/env bash'*|'#!/bin/sh'*)
                shellcheck -S warning "$f" || sc_bad=1 ;;
        esac
    done < <(git ls-files --cached --others --exclude-standard 2>/dev/null | grep . || find common rp6 lib install -type f)
    [ "$sc_bad" -eq 0 ] && ok "shellcheck" || fail "shellcheck warnings/errors"
fi

t "== inventory (install/pieces.tsv)"
python3 install/pieces.py --check || bad=1

t "== MACs and UUIDs in tracked/untracked files"
hits=$(git ls-files --cached --others --exclude-standard -z 2>/dev/null \
    | xargs -0 grep -IHnoE '\b([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}\b|\b[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}\b' 2>/dev/null \
    | grep -vE ':(02:00:00:[0-9:]+|0{8}-0{4}-0{4}-0{4}-0{11}[0-9])$' || true)
if [ -n "$hits" ]; then
    printf '%s\n' "$hits" | sed 's/^/!! /'
    fail "MACs or UUIDs found (sanitize with @PLACEHOLDERS@)"
else
    ok "none"
fi

exit "$bad"
