# Maintenance — `void-update` and `void-update-tray`

Ported from `void-legion-go2` (`common/void-update/`) for Void Linux `aarch64` (2026-12-30, user-level in `$HOME`, no
root required).

## Install (`$HOME`, no root)

1. **Host dependencies (official Void `aarch64`, already installed):** `libayatana-appindicator`, `python3-gobject`,
   `libnotify`, `curl`, `glib` (`gio`), `xbps`.
2. **Files installed:**
   - `~/.local/bin/void-update`
   - `~/.local/lib/void-update/{lib/*.sh,icons/*.svg,void-update-tray,void-update.conf.example}`
   - `~/.local/share/icons/hicolor/scalable/apps/void-update.svg`
   - `~/.local/share/applications/void-update.desktop`
   - `~/.config/fish/completions/void-update.fish`
   - `~/.config/autostart/void-update-tray.desktop` (enabled via `void-update --tray --enable`)
3. **ARM64 / RP6 adaptations (`common/void-update/lib/`):**
   - `proton-cachyos.sh`: `vu_proton_arch()` returns `arm64` when `uname -m` is `aarch64` so Proton-CachyOS tracking
     never pulls an `x86_64` archive.
   - `summary.sh`:
     - On Device Tree ARM64 without Void's stock `linux` package, tracks Armada's upstream SM8550 kernel version
       (`armada-os/armada` `packages/kernel/BASE.env`, read-only) instead of Void's `6.18` `linux` metapackage:
       reports `NOTE` (`ℹ`) when Armada publishes a newer kernel (always reminding to keep the current kernel as an
       OpenABL fallback), or `OK` when up to date / offline.
     - Skips the Legion patched `xfdesktop` / `Thunar` checks when `wallpaper-watcher` drives `swaybg`.
     - Accepts system `cargo` (`command -v cargo`, Void's `rust`/`cargo` packages) in addition to `~/.cargo/bin/cargo`
       for `steamos-manager` rebuild readiness.
     - Checks all non-xbps ARM64/RP6 components for missing shared libraries (`ldd`) and upstream releases:
       - **`FEX-Emu`**: `FEX`, `libFEXCore.so`, `HostThunks/*.so`, `HostThunks_32/*.so`, `/usr/share/guestos/fex-mesa`
         RootFS mount, `FEX-x86_64` in `binfmt_misc` (and absence of global `box64`), plus upstream `FEX-YYMM` tags.
       - **`InputPlumber`**: `ldd` + upstream `ShadowBlip/InputPlumber` release tags.
       - **`lsfg-vk`**: `ldd` + Vulkan implicit layer JSON + upstream `decky-lsfg-vk` release tags (reads
         `~/.local/lib/liblsfg-vk.version`); stays `OK` (`v1, Panel`) while Panel de Control's `lsfg_shared.py`
         still requires v1 `lib/liblsfg-vk.so` on ARM64, and automatically flips to `NOTE` once Panel de Control
         drops that v1 pin.
       - **`quick-settings`** (`libquicksettings.so`) and **`Decky Loader`** (`PluginLoader`): `ldd` library checks.

## Check (Verified Live 2026-12-30)

- `void-update -c` (read-only, no root) runs cleanly against Void `aarch64` repositories (`1 update available`).
- `void-update-tray` runs inside the `xfce-mango` session and displays its status icon in the `systray` alongside
  `quick-settings` (with `nm-applet`, `blueman-tray`, and `xfce4-power-manager` tray icons hidden).
