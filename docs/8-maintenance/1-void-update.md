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
   - `armada-proton.sh`: tracks and updates `armada-os/armada-proton` (`armada-proton.tar.gz` + `.sha256`) on
     `aarch64` into `~/.local/share/Steam/compatibilitytools.d/armada-proton` with fixed key `"armada-proton"` and
     `"display_name"` `"Armada Proton"` (`void-update --install-armada-proton`).
   - `summary.sh`:
     - On Device Tree ARM64 without Void's stock `linux` package, tracks Armada's upstream SM8550 kernel version
       (`armada-os/armada` `packages/kernel/BASE.env`, read-only) instead of Void's `6.18` `linux` metapackage:
       reports `NOTE` (`ℹ`) when Armada publishes a newer kernel (always reminding to keep the current kernel as an
       OpenABL fallback), or `OK` when up to date / offline.
     - Skips the Legion patched `xfdesktop` / `Thunar` checks when `wallpaper-watcher` drives `swaybg`.
     - Accepts system `cargo` (`command -v cargo`, Void's `rust`/`cargo` packages) in addition to `~/.cargo/bin/cargo`
       for `steamos-manager` rebuild readiness.
     - Checks all non-xbps ARM64/RP6 components, runtime health, and invariants (read-only, no root):
       - **`rp6-hw`**: SM8550 UFS suspend quirk (`uic_cmd_timeout=3000`) and V4L2 `/dev/video-{enc,dec}0` symlinks.
       - **`FEX-Emu`**: `FEX`, `libFEXCore.so`, `HostThunks/*.so`, `HostThunks_32/*.so`, `/usr/share/guestos/fex-mesa`
         RootFS mount, `FEX-x86_64` in `binfmt_misc` (and absence of global `box64`), plus upstream `FEX-YYMM` tags.
       - **`InputPlumber`**: `ldd`, live `CompositeDevice0` `keyboard` target (Volume Up on `gpio-keys`), and upstream
         `ShadowBlip/InputPlumber` release tags.
       - **`steam-arm64`, `Proton` & `Armada Proton`**: `/usr/bin/steam` wrapper, `~/.steam/{steam,sdkarm64}`
         symlinks, host deps (`gtk+`, `libibus`, `lsof`), `Proton-CachyOS (SLR)`, and `Armada Proton` versions vs
         GitHub `releases/latest`.
       - **`lsfg-vk`**: `ldd` + Vulkan implicit layer JSON + upstream `decky-lsfg-vk` release tags (reads
         `~/.local/lib/liblsfg-vk.version`); stays `OK` (`v1, Panel`) while Panel de Control's `lsfg_shared.py`
         still requires v1 `lib/liblsfg-vk.so` on ARM64, and automatically flips to `NOTE` once Panel de Control
         drops that v1 pin.
       - **`quick-settings`** (`libquicksettings.so`), **`Decky Loader`** (`ldd` + TCP `127.0.0.1:1337`), and
         **`steamos-manager`** (`ldd` + `sha256` + build deps + live `com.steampowered.SteamOSManager1` D-Bus owner).
       - **`runit` invariants** (only shown on violation): warns if `/var/service/{rtkit,polkitd}` or
         `/run/systemd/system` appear.

## Check (Verified Live 2026-12-30)

- `void-update -c` (read-only, no root) runs cleanly against Void `aarch64` repositories (`1 update available`).
- `void-update-tray` runs inside the `xfce-mango` session and displays its status icon in the `systray` alongside
  `quick-settings` (with `nm-applet`, `blueman-tray`, and `xfce4-power-manager` tray icons hidden).
