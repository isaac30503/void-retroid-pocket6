# Controllers (`InputPlumber` + `legion-desktop-controller`)

Verified live on `retroid-void` (2026-12-30, Void Linux `aarch64`, kernel `7.2.6`, `InputPlumber` `v0.86.1`, `mangowc`
`0.19.22`).

**InputPlumber** bridges the Retroid Pocket 6 built-in controller (`AYN Odin2 Gamepad` + `gpio-keys`) into a virtual
Valve Steam Deck controller (`deck-uhid`, `28DE:12F0`) while keeping a `keyboard` target so Volume Up continues to
work. On the desktop, **`legion-desktop-controller`** reads that `deck-uhid` `/dev/hidraw*` directly and drives the
pointer, scroll, clicks, `mangowc` window shortcuts (`LB` = `Super`) and a native `GtkLayerShell` Steam-Deck-style
virtual keyboard through `/dev/uinput` — **without running Steam in the background**.

## Install

### 1. Required Void `aarch64` packages

```bash
sudo xbps-install libiio acl-progs steam-udev-rules
```

- `libiio` (`0.26_2`): runtime library required by `inputplumber`.
- `acl-progs` (`2.4.0_1`): `setfacl` used by InputPlumber's device-hiding udev rules.
- `steam-udev-rules` (`1.0.0.61+20260625_1`): grants seat `uaccess` + `input` group permissions on `/dev/uinput` and
  `/dev/hidraw*` (`28DE:*`).

### 2. InputPlumber `v0.86.1` (`aarch64`) as a `runit` service

1. Download `inputplumber-aarch64.tar.gz` (`v0.86.1`, SHA-256
   `cbbb50bd761a44995a61b7979db4616c6c8583f2aa1455ad261a0d120f3e5d67`) from `ShadowBlip/InputPlumber` releases.
2. Extract and install all files **except** `/usr/lib/systemd` and
   `/usr/lib/udev/rules.d/90-inputplumber-autostart.rules`, recording the file list in
   `/usr/local/share/inputplumber-void/manifest` (160 files).
3. Install the `eudev` wrapper `inputplumber-udevadm` at `/usr/local/lib/inputplumber-void/bin/udevadm` (same wrapper
   as `void-legion-go2` so `udevadm info` exposes `M:`/`U:` lines).
4. Create `/etc/inputplumber/devices.d/50-retroid_pocket6.yaml` from
   `/usr/share/inputplumber/devices/50-retroid_pocket6.yaml`, replacing `- xbox-elite` with `- deck-uhid` and keeping
   `- keyboard`:
   ```yaml
   target_devices:
     - deck-uhid
     # gpio-keys node is shared between gamepad and volume up key,
     # we need keyboard target here for volume up to work
     - keyboard
   ```
5. Reload udev (`udevadm hwdb --update`, `udevadm control --reload`,
   `udevadm trigger --action=change --subsystem-match=hidraw --subsystem-match=input --subsystem-match=misc`) and
   D-Bus (`dbus-send --system --type=method_call --dest=org.freedesktop.DBus / org.freedesktop.DBus.ReloadConfig`).
6. Create `/etc/sv/inputplumber/{run,log/run}` (with `PATH="/usr/local/lib/inputplumber-void/bin:$PATH"`, logging via
   `svlogd -tt /var/log/inputplumber`) and enable `/var/service/inputplumber`.

### 3. Desktop controller (`$HOME`, no root)

- Copy `legion-desktop-controller` (from `void-legion-go2/legion/desktop-controller/`) to
  `~/.local/bin/legion-desktop-controller`, with Retroid Pocket 6 adaptations:
  - Extend the `hidraw` match to accept `000028DE:000012F0` (`deck-uhid` PID) alongside `000028DE:000012FB` and
    `000028DE:00001205`.
  - Taller on-screen keyboard keys for the 5.5" `DSI-1` panel (`button.osk-key` `min-height: 72px`, `.osk-main`
    `19px`, `.osk-sub` `13px`).
  - Clear `Gtk.StateFlags.PRELIGHT | Gtk.StateFlags.ACTIVE` across keys in `_on_touch_release()` so tapped keys do
    not remain stuck in `:hover` highlight under Wayland touch.
- Launch directly from `~/.config/xfce4/mango/config.conf` via
  `exec_once=GDK_BACKEND=wayland exec "$HOME/.local/bin/legion-desktop-controller"` (and set `Hidden=true` in
  `~/.config/autostart/legion-desktop-controller.desktop`) so controller input is active immediately at session
  start instead of waiting ~8 s behind `xfce4-session`'s `FailsafeWayland` autostart sequence.

### 4. Physical stick and trigger calibration (`rsinput`, 10%–70% thumbgrips)

Applies the symmetric calibration measured on the 12 GB unit directly to `/sys/module/rsinput/parameters/` (so it takes
effect in both Desktop Mode via `legion-desktop-controller` and Game Mode via `InputPlumber` / Steam):

- **`/usr/local/bin/apply-rsinput-calibration`:** writes stick parameters (`min=-717`, `max=717`, `deadzone=72`,
  `antideadzone=72`; centers `leftx=-36`, `lefty=91`, `rightx=-34`, `righty=14`), trigger parameters (`left_max=1470`,
  `right_max=1468`, `deadzone=45`, `antideadzone=45`), and `1` to `update_params`.
- **`/etc/udev/rules.d/90-rsinput-calibration.rules`:** event-driven rule
  (`ACTION=="add", SUBSYSTEM=="module", KERNEL=="rsinput", RUN+="/usr/local/bin/apply-rsinput-calibration"`) so
  calibration is applied automatically whenever `rsinput.ko` loads at boot, before `inputplumber` opens the device.
- *(In Steam Input, leave deadzone on Default to avoid double-clamping.)*

## Controls (Desktop)

Same mapping as `void-legion-go2` (`docs/6-game-mode/8-controller-on-desktop.md`):

- **Pointer / clicks / scroll:** Right stick (`move`), `RT`/`LT` (left/right click), Left stick (vertical scroll).
- **Keys & OSK:** `A` (`Enter`), `B` (`Esc`), `Y` (`Space`), `X` (open/close Steam-Deck-style virtual keyboard; `B`
  or `Home+X` closes it), `D-pad` (arrows).
- **Window management (`LB` = `Super`):** `LB + D-pad` (focus), `LB + A` (terminal), `LB + B` (close), `LB + Y`
  (appfinder), `LB + RB + Y` (Whisker menu), `LB + RT/LT + Right stick` (move/resize).
- **Mode toggles:** `Home + Start` pauses/resumes desktop control; `Home + Select` switches InputPlumber to `xb360`
  mode (and back).

## Check (Verified 2026-12-30)

- `sudo sv status inputplumber` → `run: inputplumber`.
- `/var/log/inputplumber/current`: matches `evdev://event4` (`AYN Odin2 Gamepad`) and `evdev://event2` (`gpio-keys`)
  via `/etc/inputplumber/devices.d/50-retroid_pocket6.yaml`, creating `CompositeDevice0` with targets `deck-uhid`
  (`28DE:12F0`, `/dev/hidraw8`, `crw-rw----+ root input`, `user:isaac:rw-`) and `keyboard`.
- `~/.local/bin/legion-desktop-controller --check` →
  `OK: hidraw=/dev/hidraw8, uinput=mouse+keyboard, main_rows=5, extra_rows=5`.
- `/proc/bus/input/devices` lists `legion-desktop-mouse` and `legion-desktop-keyboard`; live desktop pointer, clicks,
  virtual keyboard and volume keys verified.
- `/sys/module/rsinput/parameters/` verified live after `apply-rsinput-calibration` + `sv restart inputplumber`:
  `axis_leftx_center=-36`, `axis_leftx_min=-717`, `axis_leftx_max=717`, `axis_leftx_deadzone=72`,
  `axis_rightx_center=-34`, `axis_righty_center=14`, `trigger_left_max=1470`, `trigger_right_max=1468`.
