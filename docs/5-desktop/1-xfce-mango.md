# Phase 3B — Desktop Mode (`mangowc` + Xfce, `DSI-1` & `DP-1`, `lightdm` Autologin)

Verified live after unattended reboot on `retroid-void` (2026-12-30, Void Linux `aarch64`, kernel `7.2.6`, `mangowc`
`0.19.22`, `xfce4` `4.20`, `lightdm` `1.33.1`).

## Install

1. **Desktop tools, fonts, portals and display manager (official Void `aarch64` packages):**
   ```bash
   sudo xbps-install dejavu-fonts-ttf noto-fonts-emoji wlr-randr xrdb wl-clipboard \
     xfce4-terminal xdg-desktop-portal xdg-desktop-portal-gtk xdg-desktop-portal-wlr \
     lightdm lightdm-gtk-greeter
   ```
   *(Without TrueType fonts installed, `fc-list` returns `0` and Xfce renders missing glyphs.)*

2. **PipeWire + WirePlumber XDG autostart:**
   ```bash
   sudo ln -sfn /usr/share/applications/pipewire.desktop /etc/xdg/autostart/
   sudo ln -sfn /usr/share/applications/pipewire-pulse.desktop /etc/xdg/autostart/
   sudo ln -sfn /usr/share/applications/wireplumber.desktop /etc/xdg/autostart/
   ```

3. **Session launcher (`/usr/local/bin/startxfce4-mango`) and Wayland session (`/usr/share/wayland-sessions/xfce-mango.desktop`):**
   - `startxfce4-mango` starts `startxfce4 --wayland mango -c "$CFG" -s "$0"`; when invoked inside `mango`
     (`MANGO_INSTANCE_SIGNATURE` set), it exports `WAYLAND_DISPLAY`, `DISPLAY` and `XDG_CURRENT_DESKTOP=XFCE` to
     D-Bus activation, runs `xfce4-session`, and exits `mango` cleanly via `mmsg dispatch quit`.
   - `~/.config/xfce4/mango/config.conf` follows the same architecture as `void-legion-go2`:
     - `dwindle` + `scroller` per tag (`1..9`, `Super+L`), scenefx effects (blur, shadows, animations) disabled,
       **`toggleoverview` never bound**.
     - `env=XDG_CURRENT_DESKTOP,XFCE`, `xwayland_persistence=1`, `us` + `intl` keyboard layout.
     - Monitor rules (validated with `mango -c ~/.config/xfce4/mango/config.conf -p`):
       ```ini
       monitor_rule=name:DSI-1,rr:1
       monitor_rule=name:^(DP|HDMI)-,primary:1
       ```

4. **Autologin to `xfce-mango` via `lightdm` drop-in:**
   ```bash
   sudo mkdir -p /etc/xdg/lightdm/lightdm.conf.d
   printf '[Seat:*]\nautologin-user=isaac\nautologin-user-timeout=0\nautologin-session=xfce-mango\n' \
     | sudo tee /etc/xdg/lightdm/lightdm.conf.d/60-steam-mode.conf >/dev/null
   sudo ln -sfn /etc/sv/lightdm /var/service/lightdm
   ```
   *(Using `/etc/xdg/lightdm/lightdm.conf.d/60-steam-mode.conf` keeps `/etc/lightdm/lightdm.conf` untouched and matches
   the drop-in layout expected later by `cambiar-modo-root`.)*

## Check (Verified After Reboot, 2026-12-30)

- **Boot to desktop:** `lightdm` autologins directly into `xfce-mango` (`mango`, `Xwayland`, `xfce4-session`,
  `xfce4-panel`, `xfdesktop`, `xfce4-notifyd`, `xfce4-power-manager`).
- **Displays (`wlr-randr`):**
  - `DSI-1`: `1080x1920 @ 120.000 Hz`, `Transform: 90` (`rr:1`), `Position: 0,0`, `Scale: 1.0`.
  - `DP-1`: `1920x1080 @ 60.000 Hz` (modes up to 200 Hz detected), `Transform: normal`, `Position: 1920,0`, `Scale: 1.0`.
- **Audio (`wpctl status`):** `pipewire` (`1.6.12`), `pipewire-pulse`, and `wireplumber` start automatically;
  `Built-in Audio Speaker playback`, `Built-in Audio DisplayPort playback`, and USB dock audio are active.
- **Idle RAM in desktop:** `845 MiB / 11 GiB`.
- **UFS quirk:** `/sys/module/ufshcd_core/parameters/uic_cmd_timeout` = `3000`.

## Troubleshooting

- **`DSI-1` rendered upside down (180 degrees) with `rr:3`:**
  - *Cause:* `mango 0.19.22` uses `monitor_rule` (not `monitorrule`) and `rr:` (not `transform:`). On the Retroid
    Pocket 6 internal panel (`1080x1920` native portrait), `rr:3` (270°) is inverted; the upright landscape
    orientation is **`rr:1` (90°)**.
- **Empty glyphs in Xfce before installing fonts:**
  - *Cause:* `void-aarch64-ROOTFS` + `xfce4` installs `fontconfig` without TrueType font packages (`fc-list` = `0`).
  - *Fix:* Install `dejavu-fonts-ttf` and `noto-fonts-emoji`.
- **PipeWire not starting automatically in Xfce:**
  - *Cause:* Void ships `pipewire.desktop`, `pipewire-pulse.desktop`, and `wireplumber.desktop` under
    `/usr/share/applications/` without enabling them in `/etc/xdg/autostart/`.
  - *Fix:* Symlink all three into `/etc/xdg/autostart/`.
