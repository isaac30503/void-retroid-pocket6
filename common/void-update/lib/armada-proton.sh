# shellcheck shell=bash
# shellcheck disable=SC2154  # configuration and colors: defined in base.sh (void-update sources them together)
# armada-proton.sh — optional Armada Proton (ARM64 FEX-patched) tracking and updates inside void-update.
# Installed into a fixed Steam compatibility tool folder (armada-proton, key "armada-proton") so games
# never need manual re-selection after an update. Only active on aarch64 once installed (.version present),
# so machines without it make zero network requests.

VU_ARMADA_PROTON_DIR="$HOME/.local/share/Steam/compatibilitytools.d/armada-proton"
VU_ARMADA_PROTON_VER="$VU_ARMADA_PROTON_DIR/.version"
VU_ARMADA_PROTON_API="https://api.github.com/repos/armada-os/armada-proton/releases/latest"

# vu_armada_proton_latest_tag: prints latest stable tag_name from GitHub releases/latest (non-prerelease)
vu_armada_proton_latest_tag() {
    command -v curl >/dev/null || return 1
    local json
    json=$(timeout "$check_timeout" curl -fsSL -H 'Accept: application/vnd.github+json' "$VU_ARMADA_PROTON_API" 2>/dev/null) || return 1
    printf '%s' "$json" | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1
}

# vu_armada_proton_check: appends "armada-proton old -> new" to $VU_STATE/proton if installed and outdated
vu_armada_proton_check() {
    [ "$(uname -m)" = aarch64 ] || return 0
    if [ -r "$VU_ARMADA_PROTON_VER" ]; then
        local cur latest
        cur=$(tr -d '[:space:]' < "$VU_ARMADA_PROTON_VER")
        latest=$(vu_armada_proton_latest_tag) || latest=
        if [ -n "$latest" ] && [ "$latest" != "$cur" ]; then
            printf 'armada-proton %s -> %s\n' "${cur:-(unknown)}" "$latest" >> "$VU_STATE/proton"
        fi
    fi
}

# vu_armada_proton_clear_state: drops armada-proton line from $VU_STATE/proton while preserving other entries
vu_armada_proton_clear_state() {
    if [ -r "$VU_STATE/proton" ]; then
        grep -v '^armada-proton ' "$VU_STATE/proton" > "$VU_STATE/proton.new" || true
        mv -f "$VU_STATE/proton.new" "$VU_STATE/proton"
    fi
}

# vu_armada_proton_update [--install]: updates Armada Proton (or installs it with --install).
# Downloads armada-proton.tar.gz + .sha256, verifies checksum, rewrites compatibilitytool.vdf with a fixed key,
# and swaps the directory atomically with mv.
vu_armada_proton_update() {
    local install_mode='' cur='' latest asset base_url tmp stage top
    [ "${1:-}" = --install ] && install_mode=1
    if [ "$(uname -m)" != aarch64 ]; then
        if [ -n "$install_mode" ]; then
            err "Armada Proton is ARM64-only (current arch: %s)" "$(uname -m)"
            return 5
        fi
        return 0
    fi
    if [ -r "$VU_ARMADA_PROTON_VER" ]; then
        cur=$(tr -d '[:space:]' < "$VU_ARMADA_PROTON_VER")
    elif [ -z "$install_mode" ]; then
        return 0
    fi

    latest=$(vu_armada_proton_latest_tag) || latest=
    if [ -z "$latest" ]; then
        warn "Armada Proton: could not query latest release"
        [ -n "$install_mode" ] && return 5 || return 0
    fi
    if [ -n "$cur" ] && [ "$latest" = "$cur" ]; then
        vu_armada_proton_clear_state
        [ -n "$install_mode" ] && ok "Armada Proton is already up to date (%s)" "$cur"
        return 0
    fi

    asset="armada-proton.tar.gz"
    base_url="https://github.com/armada-os/armada-proton/releases/download/${latest}"
    echo
    if [ -n "$cur" ]; then
        step "Armada Proton: updating %s -> %s" "$cur" "$latest"
    else
        step "Armada Proton: installing %s" "$latest"
    fi

    tmp=$(mktemp -d) || return 5
    if ! curl -fL --progress-bar -o "$tmp/$asset" "$base_url/$asset" \
        || ! curl -fsSL -o "$tmp/${asset}.sha256" "$base_url/${asset}.sha256"; then
        err "Armada Proton: download failed (%s)" "$asset"
        rm -rf "$tmp"
        return 5
    fi

    if ! (cd "$tmp" && sha256sum -c "${asset}.sha256" >/dev/null); then
        err "Armada Proton: checksum verification failed"
        rm -rf "$tmp"
        return 5
    fi

    mkdir -p "$(dirname "$VU_ARMADA_PROTON_DIR")"
    stage="$VU_ARMADA_PROTON_DIR.new"
    rm -rf "$stage"
    mkdir -p "$stage"
    if ! tar -xzf "$tmp/$asset" -C "$stage"; then
        err "Armada Proton: extraction failed"
        rm -rf "$tmp" "$stage"
        return 5
    fi
    rm -rf "$tmp"

    # Unwrap single top-level directory from the tarball into $stage
    top=$(find "$stage" -mindepth 1 -maxdepth 1 -type d | head -1)
    if [ -n "$top" ] && [ -f "$top/proton" ]; then
        mv "$top" "$VU_ARMADA_PROTON_DIR.stage"
        rm -rf "$stage"
        stage="$VU_ARMADA_PROTON_DIR.stage"
    fi

    cat > "$stage/compatibilitytool.vdf" <<'EOF'
"compatibilitytools"
{
  "compat_tools"
  {
    "armada-proton"
    {
      "install_path" "."
      "display_name" "Armada Proton"
      "from_oslist"  "windows"
      "to_oslist"    "linux"
    }
  }
}
EOF
    printf '%s\n' "$latest" > "$stage/.version"

    if [ -d "$VU_ARMADA_PROTON_DIR" ]; then
        if pgrep -u "$(id -u)" -f "$VU_ARMADA_PROTON_DIR" >/dev/null 2>&1; then
            warn "Armada Proton: a game is currently running with it; the new version will apply on next launch"
        fi
        rm -rf "$VU_ARMADA_PROTON_DIR.old"
        mv "$VU_ARMADA_PROTON_DIR" "$VU_ARMADA_PROTON_DIR.old"
        mv "$stage" "$VU_ARMADA_PROTON_DIR"
        rm -rf "$VU_ARMADA_PROTON_DIR.old"
    else
        mv "$stage" "$VU_ARMADA_PROTON_DIR"
    fi

    vu_armada_proton_clear_state
    if [ -n "$cur" ]; then
        ok "Armada Proton updated to %s" "$latest"
    else
        ok "Armada Proton installed (%s): restart Steam to select \"Armada Proton\"" "$latest"
    fi
    return 0
}
