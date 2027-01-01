# Layer 6 Completion — Power, SteamOS Parity, `steamos-manager`, and Decky Loader

Verified live on `retroid-void` (Void Linux `aarch64`, kernel `7.2.6`, Retroid Pocket 6 / SM8550, 2026-12-30).

## 1. SteamOS Parity & Low-Latency Remote Play (ARM64)

- **`earlyoom` (`earlyoom-1.9.0_1`):** installed from official Void `aarch64` repos and linked at `/var/service/earlyoom`.
- **`zramen` (`zramen-1.0.1_1`, compressed RAM swap):** installed from official Void `aarch64` repos and linked at
  `/var/service/zramen` with `/etc/sv/zramen/conf`:
  ```sh
  export ZRAM_COMP_ALGORITHM=lz4
  export ZRAM_SIZE=50
  ```
  Provides `5.6 GiB` of low-latency `lz4` zram swap (`PRIO 32767`, zero disk writes, `0 B` used when idle) on the
  12 GB RP6 so `earlyoom` does not prematurely kill games launched with Steam's `--oom-score-adjust 900` during
  high RAM + shared Turnip/Vulkan spikes (verified 2027-01-01 with *Rayman Origins Enhanced Edition* + Ubisoft Connect).
- **Qualcomm Iris V4L2 hardware encoder/decoder aliases (`/etc/udev/rules.d/99-qcom-iris-video.rules`):**
  ```udev
  SUBSYSTEM=="video4linux", ATTR{name}=="qcom-iris-encoder", SYMLINK+="video-enc0"
  SUBSYSTEM=="video4linux", ATTR{name}=="qcom-iris-decoder", SYMLINK+="video-dec0"
  ```
  Maps `/dev/video-enc0 -> video1` and `/dev/video-dec0 -> video0` so `steamui.so` (`CGameStreamVideoStageV4L2`) uses
  Qualcomm Iris hardware encoding for Steam Remote Play Host instead of CPU `libx264`.
- **Low-latency Wi-Fi & `sysctl`:**
  - `/etc/NetworkManager/conf.d/99-zzz-remoteplay-wifi.conf`: `wifi.powersave = 2`.
  - `/etc/NetworkManager/dispatcher.d/99-remoteplay-lowlatency`: event-driven (`up`, `connectivity-change`) script
    enforcing `iw dev <iface> set power_save off` and an automatic per-SSID band ladder (`6 GHz` prio `20` → `5 GHz`
    prio `10` → base profile prio `0`).
  - `/etc/sysctl.d/98-remoteplay.conf`:
    ```ini
    net.core.rmem_max = 16777216
    net.core.wmem_max = 16777216
    net.core.rmem_default = 4194304
    net.core.wmem_default = 4194304
    net.core.netdev_max_backlog = 5000
    net.ipv4.tcp_slow_start_after_idle = 0
    fs.inotify.max_user_watches = 524288
    fs.inotify.max_user_instances = 1024
    ```
    *(No `tcp_bbr` or `fq_codel`: kernel `7.2.6` does not compile `CONFIG_NET_SCH_FQ_CODEL`.)*
- **Desktop Steam launcher (`/usr/share/applications/steam.desktop`, `.bak` kept):**
  `Exec=/usr/bin/steam -steamdeck -pipewire %U` so Desktop Mode shares the `steamdeck_stable` manifest with Game Mode
  and uses PipeWire directly.

## 2. Power Button (`pmic_pwrkey`)

- **`/usr/local/bin/power-button --mode game|desktop`** (Python 3.14 standard library, event-driven `select.poll()` +
  `pidfd_open()` + `timerfd` — zero `sleep`, zero polling):
  - Short press (`< 2 s`) on `pmic_pwrkey` (`/dev/input/event0`) → suspend (`steam://shortpowerpress` in Game Mode,
    `loginctl suspend` on desktop).
  - Hold (`>= 2 s`) → power menu (`steam://longpowerpress` in Game Mode, `xfce4-session-logout` on desktop).
  - Ignores presses for `2 s` after resume by checking `CLOCK_BOOTTIME - CLOCK_MONOTONIC` delta (`> 0.25 s`)
    before reading `/dev/input/event0` (on SM8550 `deep` sleep, `pmic_pwrkey` delivers the wake `KEY_POWER` event
    before `TFD_TIMER_CANCEL_ON_SET` fires; checking `CLOCK_BOOTTIME - CLOCK_MONOTONIC` first prevents the wake tap
    from re-suspending the handheld), with `CLOCK_REALTIME` `TFD_TIMER_CANCEL_ON_SET` kept as secondary guard.
- **`/etc/udev/rules.d/70-power-button.rules`:** tags `pmic_pwrkey` (and generic `Power Button`) with
  `ENV{POWER_BUTTON}="1", TAG+="uaccess"`.
- **`/etc/elogind/logind.conf.d/50-power-button.conf`:** `HandlePowerKey=ignore`, `HandlePowerKeyLongPress=ignore`.
- Started in Desktop Mode via `/etc/xdg/autostart/power-button.desktop` and in Game Mode from
  `/usr/local/bin/steam-game-mode` (`.bak` kept).

## 3. `steamos-manager` (`v26.4.1`, native `aarch64`)

Built natively on `retroid-void` (`CARGO_TARGET_DIR` on `tmpfs`, 248/248 unit tests passed under `dbus-run-session`)
with a minimal 2-file patch for ARM64 Device Tree hardware:

- `steamos-manager/src/hardware.rs`: falls back to `/proc/device-tree/compatible` (`dt_compatible` field in
  `DeviceMatch`) when `/sys/class/dmi/id/sys_vendor` is absent.
- `steamos-manager/src/power.rs`: adds `/sys/class/power_supply` to `SB_PATHS` and follows symlinks via
  `tokio::fs::metadata` so `BatteryChargeLimitMethod::AcpiSb` drives
  `/sys/class/power_supply/battery/charge_control_end_threshold`.
- Device profile `/usr/share/steamos-manager/devices/retroid-pocket-6.toml`:
  - Matches `dt_compatible = "retroidpocket,rp6"`.
  - Enables `[inputplumber]` (`target_devices = ["deck-uhid", "keyboard"]` — `keyboard` is required so `gpio-keys`
    Volume Up keeps working).
  - **Battery charge limit (pending firmware support):** `[battery_charge_limit]` (`method = "acpi_sb"`) is kept
    commented out in `retroid-pocket-6.toml` because the RP6's Qualcomm ADSP `pmic-glink` firmware currently ignores
    writes to `/sys/class/power_supply/battery/charge_control_end_threshold` (readback remains `0`; confirmed by
    Panel de Control's `QcomBattmgrChargeLimit` on 2026-12-30). The `power.rs` patch remains in place so it can be
    re-enabled immediately if a future ADSP firmware supports it.
- Installed without systemd/sddm units; runit service `/var/service/steamos-manager` mounts `tracefs` and runs
  `/usr/lib/steamos-manager -r` (log: `/var/log/steamos-manager/current`), while `/usr/local/bin/steam-game-mode`
  launches the user instance on the session bus. `speech-dispatcher` marked `manual` in `xbps-pkgdb`.
- Binary `sha256` (`/usr/lib/steamos-manager`): `687fdd5b58248c0d91634ee743e0d89607685c8b1231970114f5075fc9fb9b3d`.

## 4. `systemd-compat` & Native ARM64 Decky Loader (`v3.3.1`)

- **`systemd-compat`:** installed in `/usr/local/lib/systemd-compat/` with symlinks in `/usr/bin/{systemctl,journalctl,systemd-run}`
  and `/usr/bin/systemd-inhibit -> elogind-inhibit`, plus `/etc/systemd-compat/units.d/50-void-rp6.conf` and
  `/etc/elogind/system-sleep/systemd-compat`. Never creates `/run/systemd/system` (`systemctl is-system-running` →
  `offline`). Dependencies installed: `python3-yaml`, `caps`, `hidapi`, `psmisc`.
- **Decky Loader (`v3.3.1`, native `PluginLoader-arm64`):**
  - Uses the official upstream `aarch64` ELF binary (`PluginLoader-arm64` from `SteamDeckHomebrew/decky-loader`
    `v3.3.1`, matching Steam `steamdeck_stable`) — **no `box64` needed** and `FEX-x86`/`FEX-x86_64` remain sole
    owners of `binfmt_misc`.
  - Installed at `~/homebrew/services/PluginLoader` with `~/.steam/steam/.cef-enable-remote-debugging` and
    `/home/deck -> /home/isaac`.
  - Managed by runit service `/var/service/decky` (event-driven self-update watcher via `inotifywait`, `svlogd` log
    in `/var/log/decky/current`, mapped to `plugin_loader.service` in `systemd-compat`).
- **Native ARM64 `lsfg-vk` Vulkan implicit layer (for Frame Generation via Panel de Control):**
  - Panel de Control's built-in downloader fetches `x86_64` binaries only; on ARM64, placing the native `aarch64`
    layer from `xXJSONDeruloXx/decky-lsfg-vk` `v0.12.8` in user space (`~/.local/lib/liblsfg-vk.so` +
    `~/.local/share/vulkan/implicit_layer.d/VkLayer_LS_frame_generation.json` with
    `"library_path": "../../../lib/liblsfg-vk.so"`, without installing the deprecated *Decky LSFG-VK* plugin) lets
    Panel de Control manage per-game Frame Generation directly alongside Steam's *Lossless Scaling* (`Lossless.dll`).
  - Verified on `retroid-void`: `ELF 64-bit LSB shared object, ARM aarch64`, `ldd` 0 missing libraries.

## 5. Verification (2026-12-30)

- `earlyoom`: running (`runsv earlyoom`).
- V4L2: `/dev/video-dec0 -> video0`, `/dev/video-enc0 -> video1`.
- Wi-Fi: `Power save: off`, 5 GHz rung created at priority `10`, `rmem_max=16777216`, `max_user_watches=524288`.
- `power-button`: `HandlePowerKey` = `"ignore"`, `POWER_BUTTON=1` on `/dev/input/event0` (`pmic_pwrkey`, `uaccess` rw).
- `steamos-manager`: `com.steampowered.SteamOSManager1` active on system bus (`boolean true`), `ftrace`, `inputplumber`,
  `sysfs-writer`, and `ds-inhibitor` started cleanly.
- Decky Loader: `Decky Loader v3.3.1` listening on `127.0.0.1:1337`, `Hot reload enabled`.
- Hooandee plugins verified live on `retroid-void`:
  - **Panel de Control `v0.121.0`:** `generic_arm` (`qualcomm`), TDP `arm-frequency-levels` (`1..10`), fan
    `generic-pwm`, battery charge limit (`ok=true`), InputPlumber controller (`discover_composite ok=true`, `19`
    capabilities) via `systemd-compat`.
  - **Colores `v0.35.3`:** `MultiSysfsRgbDevice` on `/sys/class/leds/rgb:l1`, `native suspend monitor ready` via
    `systemd-inhibit`, solid `#95FF00` (`[149, 255, 0]`, brightness `30`).
- `systemd-compat`: `systemctl is-system-running` → `offline`, `systemd-inhibit --list` OK, `inputplumber.service` active,
  `0` unhandled calls in `/run/systemd-compat/requests.log`.
- **Volume buttons & audio:** verified live after fixing `method = "acpi_sb"` and
  `target_devices = ["deck-uhid", "keyboard"]` in `retroid-pocket-6.toml` (`InputPlumber` `TargetDevices` keeps both
  `gamepad0` and `keyboard0`, restoring `gpio-keys` Volume Up alongside `pmic_resin` Volume Down). If Steam UI
  navigation sounds stall after hitting `0 %` volume (while PipeWire `Speaker` remains unmuted and functional),
  restarting Steam restores `steamwebhelper` audio cleanly.
