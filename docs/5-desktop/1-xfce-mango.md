# Phase 3B — Desktop Mode (`mangowc` + Xfce, `DSI-1` & `DP-1`, `lightdm` Autologin)

Verified live after unattended reboot on `retroid-void` (2026-12-30, Void Linux `aarch64`, kernel `7.2.6`, `mangowc`
`0.19.22`, `xfce4` `4.20`, `lightdm` `1.33.1`).

## Install

1. **Desktop tools, fonts, portals, utilities and display manager (official Void `aarch64` packages):**
   ```bash
   sudo xbps-install dejavu-fonts-ttf noto-fonts-emoji wlr-randr xrdb wl-clipboard \
     xfce4-terminal xdg-desktop-portal xdg-desktop-portal-gtk xdg-desktop-portal-wlr \
     lightdm lightdm-gtk-greeter \
     xterm fzf btop blueman network-manager-applet
   ```
   *(Without TrueType fonts installed, `fc-list` returns `0` and Xfce renders missing glyphs. `xterm` and `fzf` back
   `mango-keys` and `mango-scratchpad`; `btop`, `blueman` and `network-manager-applet` back `Super+Ctrl+T/B/W`.)*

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
   - `~/.config/xfce4/mango/config.conf` follows the same architecture and full keybinding set (126 `bind=`) as
     `void-legion-go2` (`docs/5-desktop/5-mango.md`):
     - `dwindle` + `scroller` per tag (`1..9`, `Super+L`), scenefx effects (blur, shadows, animations) disabled,
       **`toggleoverview` never bound**.
     - `env=XDG_CURRENT_DESKTOP,XFCE`, `xwayland_persistence=1`, `us` + `intl` keyboard layout.
     - Monitor rules (validated with `mango -c ~/.config/xfce4/mango/config.conf -p`):
       ```ini
       monitor_rule=name:DSI-1,width:1080,height:1920,refresh:60,rr:1
       monitor_rule=name:^(DP|HDMI)-,x:0,y:0,primary:1
       ```
       *(Keep `/AutoEnableProfiles=0` and no stale `/Default` profile in Xfce's `displays` Xfconf channel so
       `xfsettingsd` does not override `DSI-1` back to `1920,0` / `120 Hz` 2 s after `mango` starts.)*
     - Window rules: `xfce4-appfinder` (`650x450` floating), `mango-scratchpad`, `mango-keys`, `screen-share`
       (overlay, no border) and Steam's on-screen keyboard (`offset_y:100`, no border).

4. **Helper scripts in `~/.local/bin/` (ported from `void-legion-go2`):**
   - `mango-keys` (`Super+K`), `mango-scratchpad` (`Super+S`), `mango-groupfocus` (`Super+G`, `Super+Alt+Tab`,
     `Super+Ctrl+Arrows`, `Super+Alt+1..5`, `Super+Alt+wheel`), `mango-wake` (`Super+Shift+D` on demand; not in
     `exec_once` since `amdgpu` DP link-training workaround is not needed on SM8550), and `brightness`
     (`XF86MonBrightnessUp/Down`, selects `/sys/class/backlight/ae94000.dsi.0`, max `4095`, via `busctl` / elogind).
   - `~/.local/share/void-legion/lib/void_legion_i18n.py` for localized `mango-keys` / `mango-scratchpad` labels.

5. **Autologin to `xfce-mango` via `lightdm` drop-in:**
   ```bash
   sudo mkdir -p /etc/xdg/lightdm/lightdm.conf.d
   printf '[Seat:*]\nautologin-user=isaac\nautologin-user-timeout=0\nautologin-session=xfce-mango\n' \
     | sudo tee /etc/xdg/lightdm/lightdm.conf.d/60-steam-mode.conf >/dev/null
   sudo ln -sfn /etc/sv/lightdm /var/service/lightdm
   ```
   *(Using `/etc/xdg/lightdm/lightdm.conf.d/60-steam-mode.conf` keeps `/etc/lightdm/lightdm.conf` untouched and matches
   the drop-in layout expected later by `cambiar-modo-root`.)*

## Using it

Parity with `void-legion-go2` (`docs/5-desktop/5-mango.md`). Workspace and resize keys are bound by keycode
(`code:10`..`code:18` = `1`..`9`, `code:20`/`code:21` = `-`/`=` on `us-intl`).

### Windows & groups

| Keys | What it does |
|---|---|
| `Super+W` · `Super+Q` · `Alt+F4` | Close window |
| `Super+←/→/↑/↓` | Focus window in direction |
| `Super+Shift+←/→/↑/↓` | Swap window with neighbour |
| `Alt+Tab` · `Alt+Shift+Tab` | Next / previous window |
| `Super+J` | Toggle dwindle split direction (preserved) |
| `Super+T` | Cycle global window mode (`dwindle` → `scroller` → `floating`) via `xfce-quick-settings` |
| `Super+Alt+T` | Floating ↔ tiled (focused window) |
| `Super+F` · `Alt+F11` | Fullscreen (`Super+Ctrl+F` fake fullscreen) |
| `Super+Alt+F` · `Alt+F10` | Maximize |
| `Super+O` | Pin window to all workspaces (`toggleglobal`) |
| `Super+M` · `Super+Shift+M` | Minimize / restore last minimized |
| `Super+G` · `Super+Alt+G` | Toggle / leave window group (`mango-groupfocus`) |
| `Super+Alt+←/→/↑/↓` | Join window into group on that side |
| `Super+Alt+Tab` · `Super+Ctrl+←/→/↑/↓` · `Super+Alt+1..5` | Navigate group tabs (`mango-groupfocus`) |

### Size, workspaces, scratchpad & mouse

| Keys / Gesture | What it does |
|---|---|
| `Super+-` / `=` (`Shift`: height, `Alt`: ±25 px, `Ctrl`: ±300 px) | Resize window |
| `Super+Shift+R` · `Super+Shift+Space` | Scroller column width `50/80/100 %` / `100 %` |
| `Super+1..9` · `Super+Shift+1..9` · `Super+Shift+Alt+1..9` | View / move+follow / send silently (shared across monitors via `synctag=1`) |
| `Super+Tab` · `Super+Shift+Tab` · `Ctrl+Alt+←/→` · `Super+wheel` | Next / previous workspace |
| `Super+L` · `Super+Alt+L` | Switch workspace layout (`dwindle` ↔ `scroller`) |
| `Ctrl+Alt+Tab` · `Super+Shift+Ctrl+←/→` | Focus other monitor / move window across monitors |
| `Super+Alt+S` · `Super+S` | Send to / pick from scratchpad (`mango-scratchpad`) |
| `XF86Audio*` (volume / mute / mic) | `~/.local/bin/volume` (`wpctl` + in-place `xfce4-notifyd` progress bar via `-p`/`-r`) |
| `Super+left drag` · `Super+right drag` · `Super+Alt+wheel` | Move / resize / cycle group tab |

### Programs & system

| Keys | Opens / runs |
|---|---|
| `Super+Return` · `Ctrl+Alt+T` | Default terminal (`exo-open --launch TerminalEmulator`) |
| `Super+Ctrl+T` | `btop` in `xfce4-terminal` |
| `Super+Shift+Return` · `Super+Shift+B` · `Super+Shift+Alt+B` | Default browser / Firefox private |
| `Super+E` · `Ctrl+Alt+F` · `Super+Shift+F` | Thunar / default file manager |
| `Super+Shift+N` | Mousepad |
| `Super+Space` · `Super+R` · `Alt+F2` · `Alt+F3` | `xfce4-appfinder` |
| `Super+Alt+Space` · `Alt+F1` | Whisker menu (fallback: Applications menu) |
| `Super+Ctrl+A` / `B` / `D` / `P` / `V` / `W` | `pavucontrol` / `blueman-manager` / displays / power / Clipman / `nm-connection-editor` |
| `Super+P` · `Super+Shift+D` | Quick displays / `mango-wake --now` |
| `Ctrl+Shift+Escape` | `xfce4-taskmanager` |
| `Super+K` | Shortcut reference table (`mango-keys`, press again to close) |
| `Super+Escape` · `Ctrl+Alt+Delete` | `xfce4-session-logout` |
| `Print` · `Shift+Print` · `Ctrl+Print` | `xfce4-screenshooter` (`-f` / `-r` / `-w`) |
| Volume / mute / mic keys · Brightness keys | `wpctl` (`±5 %`) · `brightness` (`±10 %`) |

### In the terminal

```bash
mango -c ~/.config/xfce4/mango/config.conf -p   # validate before reloading
mmsg dispatch reload_config                      # reload live config
```

## Check (Verified After Reboot, 2026-12-30)

- **Boot to desktop:** `lightdm` autologins directly into `xfce-mango` (`mango`, `Xwayland`, `xfce4-session`,
  `xfce4-panel`, `xfdesktop`, `xfce4-notifyd`, `xfce4-power-manager`).
- **Keybindings & helpers (2026-12-30):** `mango -c ~/.config/xfce4/mango/config.conf -p` passes with 126 `bind=`
  entries; live reload via `mmsg dispatch reload_config` returned `{"success":true}`; `xterm`, `fzf`, `btop`,
  `blueman-manager`, `nm-connection-editor` and all 5 `~/.local/bin/` scripts verified on `retroid-void`.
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
- **White-noise corruption on `DSI-1` at 120 Hz while docked (`enc35 frame done timeout`):**
  - *Symptom:* `DSI-1` shows static/white noise that stirs when the cursor enters it, while `DP-1` remains normal.
  - *Cause (`dmesg`):* Repeated `[dpu error]enc35 frame done timeout` / `failed wait_for_idle: id:35 ret:-110` on the
    SM8550 DSI command-mode encoder (`dpu_encoder_phys_cmd`) when driving `DSI-1` at `120 Hz` alongside `DP-1`.
  - *Fix:* Cycle `DSI-1` with `wlr-randr --output DSI-1 --off && wlr-randr --output DSI-1 --on --mode 1080x1920@60 --transform 90 --pos 1920,0`,
    and pin `width:1080,height:1920,refresh:60` in `monitor_rule` for desktop mode (`mangowc` requires `width`,
    `height`, and `refresh` together).
- **PipeWire not starting automatically in Xfce:**
  - *Cause:* Void ships `pipewire.desktop`, `pipewire-pulse.desktop`, and `wireplumber.desktop` under
    `/usr/share/applications/` without enabling them in `/etc/xdg/autostart/`.
  - *Fix:* Symlink all three into `/etc/xdg/autostart/`.
