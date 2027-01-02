# Changelog

Notable milestones verified on the Retroid Pocket 6 (Qualcomm SM8550, Void Linux `aarch64`, glibc, `runit`).

## 2027-01-02 — Quick Settings touch OSK layering, Wi-Fi band ladder & `network` group

- **Desktop (`xfce-quick-settings` & `legion-desktop-controller`):**
  - Moved `legion-osk` (`rp6/controllers/legion-desktop-controller`) to `GtkLayerShell.Layer.OVERLAY` and
    `xfce-quick-settings` (`rp6/desktop/xfce-quick-settings`) to `GtkLayerShell.Layer.TOP` so touchscreen taps on the
    virtual keyboard no longer hit the Quick Settings backdrop and close the menu.
  - Improved `_connect_wifi()` in `xfce-quick-settings`: inline `Gtk.Spinner` (`Conectando a <ssid>…`) with
    re-entrancy guard (`_wifi_connecting`), band-ladder profile resolution (`<ssid> (6 GHz)` → `<ssid> (5 GHz)` →
    `<ssid>` via `nmcli --wait 30 con up` when the base profile exists), `timeout_ms=35000` with human-readable
    timeout errors, and full unwrapped `nmcli` error messages on failure.
  - Documented adding the user to the `network` group (`sudo usermod -aG network "$USER"`) in
    `docs/5-desktop/2-look-and-feel.md` so `NetworkManager` polkit allows adding new Wi-Fi networks.
  - Added `rp6/desktop/volume` (`~/.local/bin/volume`, bound to `XF86Audio*` in `mango/config.conf` and matched in
    `mango-keys`) for event-driven hardware volume notifications in `xfce4-notifyd` updating a single bubble in-place
    (`notify-send -p`/`-r` + `int:value` bar).
  - Enabled `scale:1.25` on internal `DSI-1` (`monitor_rule=name:DSI-1,width:1080,height:1920,refresh:60,rr:1,scale:1.25`)
    leaving external `DP-*`/`HDMI-*` at `1.0`, updated `get_monitor_metrics()` in `xfce-quick-settings` to keep
    `ui_scale = 1.0` at `>= 1440×820`, and capped `legion-osk` height dynamically in `rp6/controllers/legion-desktop-controller`
    (`update_metrics()`, `<= 45 %` of logical monitor height) so moving the OSK top/bottom leaves zero blind spot.

## 2027-01-01 — Armada Proton tracking in `void-update`

- **`void-update` & Game Mode:**
  - Added `common/void-update/lib/armada-proton.sh` (`void-update --install-armada-proton`, automatic `--check` /
    upgrade / `--summary` tracking, and unit tests in `tests/run.sh`) mirroring `proton-cachyos-slr` with a fixed
    `~/.local/share/Steam/compatibilitytools.d/armada-proton` layout (`"display_name"` `"Armada Proton"`).
  - Updated `install/pieces.tsv`, `docs/6-game-mode/2-steam-arm64.md`, `docs/8-maintenance/1-void-update.md`, and
    `THIRD_PARTY.md`.
- **Memory & SteamOS parity:**
  - Added `zramen` (`lz4`, `50 %` = `5.6 GiB` compressed RAM swap, `/etc/sv/zramen/conf`) to
    `rp6/remoteplay/install-remoteplay.sh` (`remoteplay-parity`) alongside `earlyoom` so heavy games + launchers do
    not get killed prematurely under `Swap: 0 B`.

## 2026-12-31 — Audio parity, Firefox Zink, CI & repository polish

- **CI, automated tests, and documentation parity:**
  - Added GitHub Actions workflow (`.github/workflows/ci.yml`), `tests/run.sh` (57 automated checks covering
    `pieces.tsv`, `void-update`, and `systemd-compat`), and `fish -n` syntax checking in `install/verify.sh`.
  - Updated `README.md` with the hardware status matrix, layout, quick start, and CI badge; synced `docs/README.md`.
  - Added `THIRD_PARTY.md`, SPDX license texts under `LICENSES/`, `CHANGELOG.md`, and Release asset tooling
    (`install/fetch-assets.sh`, `install/assets.tsv`).
- **Game Mode & Proton:** documented `PROTON_NO_NTSYNC=1` workaround for 32-bit Unity deadlocks under FEX.
- **Desktop & audio:**
  - Added `rp6/desktop/firefox-zink` so Firefox runs hardware-accelerated on Wayland via Mesa Zink (Vulkan Turnip).
  - Inherited `audio-ctrl`, `audio-priority` (`common/fish/functions/`), and WirePlumber priority rules
    (`rp6/wireplumber/51-audio-priority.conf`) from `void-legion-go2`.
- **`void-update`:** fixed service restart checks to skip `runsv` itself and services intentionally `down`.

## 2026-12-30 — Full SteamOS parity, UFS 3.1 migration, and Armada kernel updater

- **Base & storage:**
  - Verified microSD Void Linux `aarch64` bring-up (`glibc`, `runit`, `xbps`) with SM8550 UFS suspend quirk
    (`uic_cmd_timeout=3000`).
  - Migrated live rootfs (`24.1 GB`) safely to internal Kioxia UFS 3.1 (`sda18` EFI + `sda20` root) via
    `rp6/ufs/migrate-to-ufs.sh`, preserving `sda1..sda17` (Android/Qualcomm), `sdb..sdf`, and the microSD fallback.
  - Added secondary microSD boot and hotplug automount (`/mnt/microsd`, `rp6/storage/microsd-at-boot.sh`).
- **Kernel & boot:**
  - Added `rp6/boot/update-kernel-armada.sh` to update the SM8550 kernel from Armada upstream (`7.2.6` → `7.4.0`)
    with automatic `void-rp6-fallback.conf` OpenABL entry and companion audio firmware updates.
  - Added LightDM `rp6-sound-udev-sync` drop-in (`rp6/boot/50-rp6-sound-udev.conf`) so ALSA/WirePlumber always
    recovers across Void's stage-1 → stage-2 `udevd` handoff on kernel `7.4.0`.
  - Enabled silent boot with dracut Plymouth (`Void B` at power-on → `Steam B` during Game Mode loading).
- **Graphics, desktop & controllers:**
  - Verified official Void `mesa-vulkan-freedreno` (Turnip) + `gamescope` `3.17.3` over `DSI-1`.
  - Brought up Xfce + `mangowc` (`DSI-1`/`DP-1`, LightDM autologin, `swaybg` `wallpaper-watcher`,
    `xfce-quick-settings`, `theme-switch`, `brightness`).
  - Configured `InputPlumber` (`50-retroid_pocket6.yaml`, `rsinput` 10 %–70 % calibration via udev) and
    `legion-desktop-controller` (launched via `mangowc` `exec_once`) with native 72 px RP6 Wayland OSK.
- **Game Mode & SteamOS parity:**
  - Verified `FEX-2612` + HostThunks + `binfmt_misc` + `/usr/share/guestos/fex-mesa` RootFS, native `steamrtarm64`,
    and normalized `proton-cachyos-arm64` (`proton-cachyos-slr`).
  - Verified passwordless Game Mode ↔ Desktop switching (`switch-mode-root`, `steam-game-mode`, `05-close-steam.sh`).
  - Added Qualcomm Iris V4L2 Remote Play parity (`/dev/video-{enc,dec}0`, `earlyoom`, low-latency Wi-Fi band ladder),
    event-driven `power-button` with `CLOCK_BOOTTIME` deep-sleep wake guard, native `aarch64` `steamos-manager`
    `v26.4.1` (patched for Device Tree), `systemd-compat`, native ARM64 Decky Loader (`v3.3.1`, Panel de Control,
    Colores), and native ARM64 `lsfg-vk`.
- **Maintenance & inventory:**
  - Added `install/pieces.tsv` (22 pieces), `install/pieces.py`, `install/install.sh` (18 stages),
    `install/verify.sh`, `common/agent/audit-void-arm.sh` (0 findings on live UFS), and `common/void-update/` with
    full ARM64/RP6 runtime and upstream version tracking.

## 2026-12-29 — Initial scaffold & hardware baseline

- Created `void-retroid-pocket6` as a dedicated `aarch64` sibling repository of `void-legion-go2`.
- Recorded empirical Retroid Pocket 6 (SM8550) hardware baseline, OpenABL `KERNEL` geometry, and firmware inventory.
