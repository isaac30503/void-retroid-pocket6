# Phase 4C — Game Mode (`gamescope` DRM) and Passwordless Mode Switching

Same architecture as `void-legion-go2` (`docs/6-game-mode/2-game-mode.md` and `docs/4-sessions/1-login-and-modes.md`),
adapted for Qualcomm SM8550 (`DSI-1` + `DP-1`) and Void Linux `aarch64` (2026-12-30).

## 1. Additional Official Void `aarch64` Packages

```bash
sudo xbps-install inotify-tools MangoHud-mangoapp
```

- `inotify-tools` (`4.25.9.0_1`): provides `inotifywait` for event-driven `elogind` session cleanup in
  `restart-lightdm`.
- `MangoHud-mangoapp` (`0.8.4_1`): provides `mangoapp` for Steam's Quick Access performance overlay.
- `xprop` (`1.2.8_1`): used by `/usr/local/bin/steam-loading` (`xprop -root -spy GAMESCOPE_FOCUSABLE_WINDOWS`) to
  close the loading screen event-driven as soon as Steam opens its first window.
- *(Already installed: `gamescope-3.17.3_1`, `MangoHud-0.8.4_1`, `procps-ng-4.0.6_1` with `pidwait`,
  `libcap-progs-2.78_1` with `setcap`, `lightdm-1.33.1_1`, `rtkit-0.14_1` not linked in `/var/service`.)*

## 2. Installed Components

- **`/usr/local/bin/steam-game-mode`** + Wayland session
  `/usr/share/wayland-sessions/steam-game-mode-direct.desktop` (and X11 fallback
  `/usr/share/xsessions/steam-game-mode.desktop`):
  - Launches `gamescope -e --adaptive-sync --force-orientation left --generate-drm-mode fixed --xwayland-count 2
    --default-touch-mode 4 --hide-cursor-delay 3000 --fade-out-duration 200 -O "*,DSI-1"` (external `DP-1` when
    docked, internal `DSI-1` rotated horizontally when handheld; `--custom-refresh-rates` omitted because stock Void
    `gamescope 3.17.3` does not have that Armada patch).
  - Starts the main `pipewire` daemon if not already running (matching `^(/usr/bin/)?pipewire$` and cleaning any
    orphaned `pipewire -c pipewire-pulse.conf` left over from a previous session; `wireplumber` and `pipewire-pulse`
    are spawned cleanly by `pipewire` itself via `/etc/pipewire/pipewire.conf.d/{10-wireplumber,20-pipewire-pulse}.conf`),
    and stops it on exit.
  - Starts `mangoapp` with `MANGOHUD_CONFIGFILE` initialized to `no_display`.
  - Runs `/usr/local/bin/steam-loading` (124 vector frames of the "Steam B" theme in `/usr/local/share/steam-loading/`,
    matching `void-legion-go2`) before `mangoapp`, closing event-driven when `steamwebhelper` maps its first window.
  - Runs `steam -steamos3 -steampal -steamdeck -gamepadui -pipewire`.
  - **Clean DRM release on SM8550:** waits event-driven (`timeout 30 pidwait`) for `gamescope-wl` to exit cleanly when
    Steam finishes (sending `SIGTERM` only after 30 s — never immediate `SIGKILL` over the Qualcomm `msm` DPU).
  - `setcap cap_sys_nice=eip /usr/bin/gamescope`.
- **Brightness & SteamOS stubs:**
  - `/usr/local/lib/steam-game-mode/bin/sudo` intercepts `sudo -n tee /sys/class/backlight/*/brightness` and calls
    `elogind`'s `SetBrightness` via `busctl` (verified live on `ae94000.dsi.0`).
  - `/usr/local/bin/steamos-update` (`exit 7`) and `/usr/local/bin/jupiter-biosupdate` (`exit 0`), symlinked into
    `/usr/bin/steamos-polkit-helpers/`.
- **Passwordless mode switching (`xfce-mango` ↔ `steam-game-mode-direct`):**
  - `/usr/local/bin/steamos-session-select` and desktop menu launcher `/usr/share/applications/game-mode.desktop`
    ("Modo Juego").
  - `/usr/local/bin/switch-mode-root` (`game|desktop|desktop-mango|desktop-x11`, permitted via
    `/etc/sudoers.d/zz-switch-mode`, validated with `visudo -cf`): updates
    `/etc/xdg/lightdm/lightdm.conf.d/60-steam-mode.conf`, calls `sync` on it, closes any running desktop Steam cleanly
    with `steam -shutdown` + `pidwait`, and triggers `sv once mode-switch`.
  - One-shot runit service `/etc/sv/mode-switch` (`/var/service/mode-switch`, with `down` file) calling
    `/usr/local/lib/switch-mode/restart-lightdm <uid>`: stops `lightdm`, waits event-driven (`timeout 5 pidwait`) for
    any outgoing `mango` or `gamescope-wl` process to exit completely, waits on `elogind` via `inotifywait`, and starts
    `lightdm`.
  - Clean Steam shutdown hooks: `/etc/runit/shutdown.d/05-close-steam.sh` (leaves `/run/system-shutting-down`) and
    `/usr/local/bin/xfce4-session` wrapper.
  - `/etc/polkit-1/rules.d/50-login1-power.rules`: allows the active local `wheel` user on `seat0` to trigger
    `org.freedesktop.login1.reboot-multiple-sessions` and `power-off-multiple-sessions` without a ~35 s D-Bus/polkit
    delay when an SSH session is open.
  - `/usr/local/bin/lightdm-greeter-wrapper` (`NO_AT_BRIDGE=1`) wired into `/etc/lightdm/lightdm.conf` (`.bak` kept).

## 3. Check (Verified Live on `retroid-void`, 2026-12-30)

- **Desktop → Game Mode (`xfce-mango` → `steam-game-mode-direct`):** `switch-mode-root game` switched in `0.4 s`;
  `gamescope-wl` opened `/dev/dri/card1` on `Turnip Adreno (TM) 740`, selected `DP-1` (`1920x1080@60Hz`), hot-switched
  to `DSI-1` (`1080x1920@120Hz`, Xwayland `1920x1080@120`) on undock, and paired `generic ft5x06` touch with `DSI-1`.
- **In-game verification (*Nuclear Throne*, AppID `242680`):** ran via `Gamescope WSI` at `120 Hz` (`8.33 ms`),
  `InputPlumber` (`28de:12f0`) + QAM + `mangohudctl` overlay + `elogind` backlight (`ae94000.dsi.0`) verified live.
- **Desktop session restart (`switch-mode-root desktop`):** `restart-lightdm` waited for the outgoing `mango`
  (`waiting for old mango to exit`, total `0.9 s`), preserving `/run/user/1000/wayland-0` and `wayland-0.lock` and
  loading `swaybg` + `xfce-quick-settings` inside `seat0`.
- **Game Mode → Desktop (`Switch to Desktop` from Steam):** verified live (`15:10:08` `steamos-session-select plasma`
  → `15:10:12` Steam clean `Shutdown` → `15:10:13` `gamescope` clean DRM release → `15:10:14` `lightdm` `0.5 s`,
  `wayland-0` intact, zero crashes).
- **Game Mode loading screen (`steam-loading`, "Steam B"):** verified live (`15:34:44` on screen `1920x1080`, `124`
  frames → `15:34:56` closed event-driven on `steamwebhelper` window).

## 4. Troubleshooting

- **Old `mango` deleting the new session's `/run/user/1000/wayland-0` on mode switch (resolved 2026-12-30):**
  - *Symptom:* After `switch-mode-root desktop` (especially with an SSH session open, where `elogind` keeps
    `/run/user/1000`), `xfce4-panel` and `xfdesktop` fell back to `Xwayland` (flickering middle panel, wallpaper as a
    tiled window); `wallpaper-watcher` logged `no Wayland display: exiting` and `/proc/<mango>/fd` showed
    `/run/user/1000/wayland-0.lock (deleted)`.
  - *Cause:* `restart-lightdm` started the new `lightdm`/`mango` while the previous `mango` was still finishing
    `wl_display_destroy()`, which unlinked the newly created `wayland-0`.
  - *Fix:* Wait event-driven with `timeout 5 pidwait -u "$U" -x mango` (and `gamescope-wl`) in `restart-lightdm`
    between `sv stop lightdm` and `sv start lightdm`.
- **Hard kernel crash when killing `gamescope-wl` with `SIGKILL` on `DSI-1` (resolved 2026-12-30):**
  - *Symptom:* Selecting "Switch to Desktop" caused a hard SoC reboot (`last -x`: `tty/7 - crash`; `135` null bytes in
    `steamos-session-select.log`; `60-steam-mode.conf` unchanged).
  - *Fix:* Remove `pkill -KILL` on `gamescope-wl` in `/usr/local/bin/steam-game-mode` (let `gamescope-wl` release
    Qualcomm `msm` DRM cleanly, `SIGTERM` only after 30 s) and `sync` `60-steam-mode.conf` in `switch-mode-root`.
    Verified live returning cleanly to `xfce-mango` in ~6 s.
- **Oversized GamepadUI (`300 %`) on `DSI-1`:**
  - *Cause:* `DSI-1` reports its physical size `120x68 mm` at `1920x1080`, so Steam's automatic UI scaling selects
    `--force-device-scale-factor=2.99`.
  - *Fix:* In Steam → Settings → Display, disable automatic UI scaling and set a comfortable scale (e.g. `1.5x`–`1.85x`).
- **First Game Mode launch downloads `steam_client_steamdeck_stable_linuxarm64` (`649 MiB`):**
  - *Cause:* Desktop Steam ran `steam_client_publicbeta_linuxarm64` without `-steamdeck`; launching with `-steamdeck`
    switches to the Steam Deck ARM64 manifest (extraction takes several minutes on microSD).
  - *Tip:* Add `-steamdeck` to the desktop `steam.desktop` launcher so both modes share the same manifest.
- **Steam Night Mode only appears while the Steam menu overlay is open:**
  - *Cause:* Qualcomm SM8550's `msm` KMS driver does not expose a Fixed Matrix color pipeline for hardware scanout
    (`gamescope` logs `Scanout color management: none`). When a single layer is on screen, `gamescope` uses direct
    scanout (bypassing Vulkan color shaders), so Night Mode only renders when an overlay forces Vulkan compositing.
  - *Workaround:* Keep direct scanout enabled for lowest latency/power and disable **Steam → Settings → Display →
    Night Mode → Schedule** (or add `--force-composition` to `steam-game-mode` if global Night Mode / color LUTs are
    preferred over direct scanout).
