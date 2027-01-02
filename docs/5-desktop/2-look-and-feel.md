# Desktop Look and Feel (`Orchis-WinGreen`, `Bibata`, `quick-settings`, `wallpaper-watcher`)

Verified on `retroid-void` (2026-12-30, Void Linux `aarch64`, Xfce `4.20`, `mangowc` `0.19.22`), matching the desktop
aesthetics of `void-legion-go2` while adapting monitor layout and native `aarch64` plugin builds to the Retroid
Pocket 6.

## Packages (Official Void `aarch64`)

```bash
sudo xbps-install xfce4-whiskermenu-plugin xfce4-docklike-plugin xfce4-pulseaudio-plugin \
  xfce4-clipman-plugin xfce4-screenshooter xfce4-taskmanager \
  papirus-icon-theme papirus-folders void-artwork adwaita-fonts twemoji noto-fonts-ttf python3-Pillow \
  xfce4-panel-devel gtk+3-devel gtk-layer-shell python3-gobject upower pulseaudio-utils \
  NetworkManager bluez firefox fastfetch swaybg
sudo papirus-folders -C green --theme Papirus-Dark
```

### NetworkManager, BlueZ and Spanish Locale (`es_MX.UTF-8`)

`quick-settings` queries `NetworkManager` and `BlueZ` over D-Bus; replacing the initial bring-up `dhcpcd` +
`wpa_supplicant` services matches `void-legion-go2` and makes Wi-Fi/Bluetooth toggles functional:

```bash
sudo rm -f /var/service/dhcpcd /var/service/wpa_supplicant
sudo ln -sfn /etc/sv/NetworkManager /var/service/NetworkManager
sudo ln -sfn /etc/sv/bluetoothd /var/service/bluetoothd
```

System and Xfce locale (`es_MX.UTF-8`, keeping `en_US.UTF-8` enabled and `.bak` backups):

```bash
sudo cp -n /etc/default/libc-locales /etc/default/libc-locales.bak
sudo cp -n /etc/locale.conf /etc/locale.conf.bak
sudo sed -i 's/^#es_MX\.UTF-8 UTF-8/es_MX.UTF-8 UTF-8/' /etc/default/libc-locales
sudo xbps-reconfigure -f glibc-locales
printf 'LANG=es_MX.UTF-8\nLC_COLLATE=C\n' | sudo tee /etc/locale.conf >/dev/null
LC_ALL=es_MX.UTF-8 xdg-user-dirs-update --force   # align ~/Escritorio, ~/Imágenes, etc. if first login ran in en_US
```

## Theme, Fonts, Cursor, Panels and Terminal (`$HOME`, no root)

- **Fonts:** `JetBrainsMono NFM Blocks` + `JetBrainsMono Nerd Font Mono` in `~/.local/share/fonts/` (`fc-cache -f`).
- **Cursor:** `Bibata-Modern-Classic` (24 px) in `~/.local/share/icons/Bibata-Modern-Classic`, symlinked in
  `~/.icons/Bibata-Modern-Classic`, set via `~/.local/share/icons/default/index.theme` and
  `cursor_theme=Bibata-Modern-Classic` in `~/.config/xfce4/mango/config.conf`.
- **GTK3 / GTK4 theme:** `Orchis-WinGreen-Dark-Compact` and `Orchis-PeaGreen-Dark-Compact` in `~/.themes/` (generated
  with `recolor-orchis-wingreen.py`, symlinked into `~/.config/gtk-4.0/`), plus `~/.local/bin/theme-switch`
  (`crt-green` / `pea-green` / `toggle`).
- **Recolored Xfce backgrounds:** generated with `recolor-xfce-backgrounds.py` into
  `~/.local/share/backgrounds/xfce-terminal/` (11 files) and `~/.local/share/backgrounds/xfce-crt/` (11 files).
- **Panels, CSS and terminal:** `~/.config/gtk-3.0/gtk.css`, `~/.config/xfce4/panel/` (Docklike, centered clock,
  Clipman, volume, power, Exit — clear any pre-existing `launcher-{13..16}/*.desktop` before restoring so each dock
  launcher keeps a single `.desktop` without a dropdown menu), `~/.config/xfce4/xfconf/xfce-perchannel-xml/`
  (`xsettings.xml`, `xfce4-panel.xml`, `xfce4-terminal.xml` with CRT green palette `#102010` / `#88A827` / `#F4FFD1`,
  `xfce4-desktop.xml`, `xfce4-notifyd.xml`, `xfce4-appfinder.xml`, `thunar.xml`, `xfwm4.xml` — keeping RP6
  `displays.xml` untouched), `~/.Xresources`, `~/.config/xfce4/helpers.rc`, `~/.xprofile`, and
  `~/.local/bin/xdg-terminal-exec`.
- **Interactive shell (`bash` → `fish`, never `chsh`):** `~/.bashrc.d/99-exec-fish.sh` sourced from `~/.bashrc` (with
  `~/.local/bin` in `PATH`) launches `/usr/bin/fish` only in interactive shells; `~/.config/fish/functions/` holds
  `fish_greeting.fish` (`fastfetch` using `~/.config/fastfetch/config.jsonc`) and `fish_prompt.fish`.

## Native `aarch64` `quick-settings` Panel Plugin

Built natively on `retroid-void` with `clang` against Void `aarch64` `xfce4-panel-devel` and `gtk+3-devel`:

```bash
clang -O2 -Wall -Wextra -fPIC \
  $(pkg-config --cflags libxfce4panel-2.0 gtk+-3.0 gio-2.0) \
  -shared -o /tmp/libquicksettings.so /tmp/quick-settings-plugin.c \
  $(pkg-config --libs libxfce4panel-2.0 gtk+-3.0 gio-2.0) -lm
sudo install -Dm755 /tmp/libquicksettings.so /usr/lib/xfce4/panel/plugins/libquicksettings.so
sudo install -Dm644 /tmp/quick-settings.desktop /usr/share/xfce4/panel/plugins/quick-settings.desktop
```

User-side daemon installed at `~/.local/bin/xfce-quick-settings` (requires `gtk-layer-shell`, `python3-gobject`,
`upower`, `pulseaudio-utils`).

- **SM8550 battery detection fix (`read_battery()`):** on Qualcomm SM8550 (`qcom-battmgr`), the sysfs battery node is
  `/sys/class/power_supply/battery` (`type=Battery`), not x86 ACPI `BAT*`. `read_battery()` in
  `~/.local/bin/xfce-quick-settings` was extended to also match any `/sys/class/power_supply/*` entry with
  `type == "Battery"` (verified returning `(38, 'Discharging')`).

## Multi-Monitor Layout & External-Primary Panels

In `~/.config/xfce4/mango/config.conf` (validated with `mango -c ~/.config/xfce4/mango/config.conf -p`):

```ini
exec_once=GDK_BACKEND=wayland exec "$HOME/.local/bin/wallpaper-watcher"
monitor_rule=name:^(DP|HDMI)-,x:0,y:0,primary:1
monitor_rule=name:DSI-1,width:1080,height:1920,refresh:60,rr:1,scale:1.25
```

- External `DP-1` sits on the left (`0,0`, primary, `scale:1`); internal `DSI-1` is rotated 90° and scaled to `1.25×`
  (`1536×864` logical; `xfce-quick-settings` keeps `ui_scale = 1.0` at `>= 1440×820` so the popup scales at `1.25×`
  too). Also set `xfconf-query -c displays -p /Default/DSI-1/Scale -t double -s 1.25` so `xfsettingsd` does not reset
  `DSI-1` back to `1.0` at login.
- `~/.local/bin/wallpaper-watcher` detects `DSI-` as an internal panel, automatically moves `panel-1`, `panel-2`,
  and `panel-3` onto `DP-1` when docked (and back to `DSI-1` when undocked), and renders wallpapers on all active
  outputs via `swaybg` (`swaybg-1.2.2_1`, official Void `aarch64`):
  - Watches `xfce4-desktop` in `Xfconf` (`/backdrop/`, event-driven) so `xfdesktop-settings` and `theme-switch`
    apply immediately on both `DP-1` and rotated `DSI-1` (`Transform: 90`).
  - Intercepts unpatched Thunar writes to `/backdrop/screen0/monitorUnknown/workspace0/{last-image,image-style}`,
    propagates them to the focused output (from `mmsg get focusing-client`), and resets `monitorUnknown/workspace0/last-image`
    so picking the same image again still emits `property-changed` — zero patched packages to compile or hold.

## Check (Verified 2026-12-30)

- `libquicksettings.so` (`77264` bytes) and `quick-settings.desktop` installed and loaded by `xfce4-panel`.
- `~/.local/state/wallpaper-watcher.log` confirms `watching 2 screens (backend=swaybg)`, `swaybg applied` on `DP-1`
  and `DSI-1`, Thunar propagation (`thunar monitorUnknown -> monitorDSI-1` / `monitorDP-1`), and `panel-1`/`2`/`3`
  on `DP-1`.
- `void-artwork` provides `void-logo.svg` for Whisker Menu; `NetworkManager` (`connected`, `eth0` + `wlp1s0`) and
  `BlueZ 5.88` (`bluetoothd`) power the `quick-settings` toggles; `read_battery()` reads
  `/sys/class/power_supply/battery`.
- Redundant tray icons hidden and prevented from returning: `~/.config/autostart/{blueman,nm-applet}.desktop`
  (`Hidden=true`), `gsettings set org.blueman.general plugin-list "['!StatusIcon']"` (stops D-Bus-activated
  `blueman-applet` from spawning `blueman-tray`), and `xfce4-power-manager` `/xfce4-power-manager/show-tray-icon=false`.
- `/etc/locale.conf` = `LANG=es_MX.UTF-8` (`LC_COLLATE=C`), `es_MX.utf8` active in `locale -a`, and
  `~/.config/user-dirs.locale` = `es_MX` (`~/Escritorio`, `~/Descargas`, `~/Documentos`, `~/Imágenes`, `~/Música`,
  `~/Plantillas`, `~/Proyectos`, `~/Público`, `~/Vídeos`).
- `fastfetch-2.73.1_1` greeting (`Retroid Pocket 6`, `sm8550`, `Turnip Adreno 740`, both displays and battery) +
  `bash` → `fish` via `~/.bashrc.d/99-exec-fish.sh` + CRT green `xfce4-terminal` (`#102010` / `#88A827` / `#F4FFD1`).
- `firefox-162.0.2_1` installed from official Void `aarch64` repositories.
- **Dark mode for Wayland/portal apps (Firefox, GTK4):** `gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'`
  and `gtk-application-prefer-dark-theme=1` + `gtk-theme-name=Orchis-WinGreen-Dark-Compact` in
  `~/.config/gtk-{3.0,4.0}/settings.ini`.
- **Zero-flicker wallpaper on rotated `DSI-1`:** `xfconf-query -c xfce4-session -p /sessions/FailsafeWayland/Count -n -t int -s 3`
  (removes `xfdesktop` from the Wayland session so it does not draw a zoomed backdrop over `swaybg`).

## Known Issues & Troubleshooting

- **Duplicate dropdown entries on dock launchers (`panel-2`):**
  - *Cause:* Copying `panel/launcher-{13..16}/` on top of an already-initialized Xfce profile leaves both the
    first-boot `.desktop` files and the restored ones in each directory, causing `xfce4-panel` to render a dropdown
    arrow on each launcher.
  - *Fix:* Remove duplicate `.desktop` files in `~/.config/xfce4/panel/launcher-{13..16}/` (keep one per launcher) and
    reset `/plugins/plugin-1{3..6}/items` with `xfconf-query`.
- **Wallpaper scaling on rotated `DSI-1` (`xfdesktop 4.20.3`) and Thunar `monitorUnknown` (resolved 2026-12-30):**
  - *Cause:* On `DSI-1` (`Transform: 90`), `xfdesktop 4.20.3` sizes its backdrop from `physical_geometry`
    (`1080x1920`) instead of `logical_geometry` (`1920x1080`), over-zooming/stretching wallpapers; unpatched Thunar on
    Wayland writes "Set as wallpaper" to `/backdrop/screen0/monitorUnknown/workspace0/last-image`.
  - *Fix:* Install `swaybg` (`swaybg-1.2.2_1`) and let `~/.local/bin/wallpaper-watcher` drive `swaybg` per active DRM
    output from `Xfconf` while propagating `monitorUnknown` to the focused monitor via `mmsg get focusing-client`.
    Both `xfdesktop-settings` and Thunar work on `DP-1` and `DSI-1` with no patched packages.
- **Mixed English/Spanish XDG folders after switching to `es_MX.UTF-8`:**
  - *Cause:* First graphical login ran before `/etc/locale.conf` was switched to `es_MX.UTF-8`, leaving
    `~/.config/user-dirs.locale` at `en_US`.
  - *Fix:* Move any existing files (e.g. `~/Pictures/*` → `~/Imágenes/`), `rmdir` the empty English directories, and
    run `LC_ALL=es_MX.UTF-8 xdg-user-dirs-update --force`.
- **Brightness slider in `xfce-quick-settings` did not move the backlight (resolved 2026-12-30):**
  - *Cause:* Without `brightnessctl` installed, `_apply_bl()` fell back to `pkexec xfpm-power-backlight-helper`, which
    fails without an interactive polkit prompt (or targets the dummy platform `backlight` instead of `ae94000.dsi.0`).
  - *Fix:* Update `_apply_bl()` in `~/.local/bin/xfce-quick-settings` to call `busctl` → `org.freedesktop.login1`
    `SetBrightness` directly on the detected backlight device (`ae94000.dsi.0`, matching `~/.local/bin/brightness` and
    Game Mode). Must run inside the `seat0` graphical session cgroup (verified live: `2135 / 4095`).
- **Touchscreen input on virtual keyboard closed `xfce-quick-settings` (resolved 2027-01-02):**
  - *Cause:* `xfce-quick-settings` opened on `GtkLayerShell.Layer.OVERLAY` with a full-screen transparent backdrop
    (`qs-backdrop`) that closes on `button-press-event`, while `legion-desktop-controller` opened `legion-osk` on
    `GtkLayerShell.Layer.TOP` underneath it; touch events over the OSK hit the backdrop first.
  - *Fix:* Move `legion-osk` to `GtkLayerShell.Layer.OVERLAY` and `xfce-quick-settings` to `GtkLayerShell.Layer.TOP`,
    and in `_connect_wifi()` show an inline `Gtk.Spinner` (`Conectando a <ssid>…`) with a re-entrancy guard
    (`_wifi_connecting`), band-ladder profile resolution (`<ssid> (6 GHz)` → `<ssid> (5 GHz)` → `<ssid>` via
    `nmcli --wait 30 con up` when the base profile exists), `timeout_ms=35000`, and full `nmcli` error reporting.
- **`nmcli` failed with `Not authorized` when adding a Wi-Fi network from `xfce-quick-settings` (resolved 2027-01-02):**
  - *Cause:* Void's `NetworkManager` polkit rule (`/usr/share/polkit-1/rules.d/50-org.freedesktop.NetworkManager.rules`)
    grants system Wi-Fi modification permissions to members of the `network` group; the user was not in `network`.
  - *Fix:* `sudo usermod -aG network "$USER"` and log out/in (verify `nmcli general permissions` shows `yes` for
    `enable-disable-wifi`, `network-control`, and `settings.modify.system`).
