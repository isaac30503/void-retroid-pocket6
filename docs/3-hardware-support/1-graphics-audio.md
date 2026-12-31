# Phase 3A — Graphics (Turnip Adreno 740), Audio (PipeWire) and Desktop Stack

All packages below come directly from the official Void Linux `aarch64` repositories (verified 2026-12-30 on
`retroid-void`, kernel `7.2.6`).

## Install

```bash
sudo xbps-install mesa-dri mesa-vulkan-freedreno vulkan-loader Vulkan-Tools \
  gamescope MangoHud dbus elogind pipewire wireplumber alsa-pipewire \
  alsa-utils rtkit polkit xfce4 mangowc xorg-server-xwayland
```

Enable **only** `dbus` in `/var/service` (`rtkit` and `polkitd` are D-Bus-activated on demand and must **never** be
linked in `/var/service`), and link ALSA to PipeWire:

```bash
sudo ln -sfn /etc/sv/dbus /var/service/dbus
sudo mkdir -p /etc/alsa/conf.d
sudo ln -sfn /usr/share/alsa/alsa.conf.d/50-pipewire.conf /etc/alsa/conf.d/
sudo ln -sfn /usr/share/alsa/alsa.conf.d/99-pipewire-default.conf /etc/alsa/conf.d/
```

Reboot once after installing `elogind` and `linux-firmware-qualcomm` so `udevd` applies `audio` / `uaccess`
permissions to `/dev/snd/*` and all firmware blobs load cleanly at boot.

## Check (Verified 2026-12-30)

- **Vulkan (`vulkaninfo --summary`):**
  - `deviceName = Turnip Adreno (TM) 740`
  - `driverName = turnip Mesa driver` (`Mesa 26.2.8`, `apiVersion = 1.4.354`)
- **Packages:** `mesa-vulkan-freedreno-26.2.8_2`, `gamescope-3.17.3_1`, `MangoHud-0.8.4_1`, `xfce4-4.20_2`,
  `mangowc-0.19.22_1`, `pipewire-1.6.12_2`, `wireplumber-0.5.19_1`.
- **Audio (`aplay -l`):** `card 0: AYNOdin2 [AYN-Odin2]` (`MultiMedia1 Playback`, `MultiMedia2 Playback`),
  `/dev/snd/{controlC0,pcmC0*}` owned by `root:audio 0660`.
- **Firmware (`dmesg`):** 0 firmware load errors (`qcom/vpu/vpu30_p4.mbn`, `regulatory.db`, GPU, ADSP, CDSP, WCN7850
  all clean).
- **Idle RAM after reboot:** `436 MiB / 11 GiB`.
- **Live DRM test (`tty1`, 2026-12-30):**
  ```bash
  gamescope --force-orientation left --prefer-output *,DSI-1 -- vkcube
  ```
  Verified live: LunarG `vkcube` renders smoothly via Turnip Adreno 740 inside stock Void `gamescope 3.17.3`
  (automatically selecting external `DP-1` when docked and falling back to internal `DSI-1`).

## Troubleshooting

- **`gamescope: unrecognized option '--custom-refresh-rates'`:**
  - *Cause:* `--custom-refresh-rates` is an Armada-specific patch (`terra-gamescope`), not present in stock Void
    `gamescope 3.17.3`.
  - *Fix:* Omit `--custom-refresh-rates` when launching stock `gamescope`.
- **`aplay -l` reported `no soundcards found` right after install:**
  - *Cause:* `/dev/snd/*` nodes were created on the first boot before `elogind` was installed, leaving `controlC1` /
    `pcmC1*` as `root:root 0600`.
  - *Fix:* Reboot (or `udevadm control --reload && udevadm trigger --subsystem-match=sound`); nodes become
    `root:audio 0660` and `aplay -l` detects `AYN-Odin2`.
- **Package name for `vulkaninfo` / `vkcube`:** capitalized in Void as `Vulkan-Tools` (not `vulkan-tools`).
- **Firefox dropdown/autocomplete selection flickering on Wayland (Adreno 740 `freedreno` GL):**
  - *Cause:* `mesa-dri` (`msm_dri.so`) over Wayland-EGL flickers/jumps when navigating Firefox URL bar or YouTube
    search suggestions with keyboard or D-pad (confirmed eliminated under `LIBGL_ALWAYS_SOFTWARE=1` and XWayland).
  - *Fix:* Run Firefox with `MESA_LOADER_DRIVER_OVERRIDE=zink` (OpenGL over Adreno 740 Vulkan Turnip,
    `/usr/lib/libvulkan_freedreno.so`), keeping native Wayland and full GPU acceleration:
    - Install `rp6/desktop/firefox-zink` as `~/.local/bin/firefox` (covers terminal and `mangowc` keybinds).
    - Override `~/.local/share/applications/firefox.desktop` (`Exec=env MESA_LOADER_DRIVER_OVERRIDE=zink /usr/bin/firefox …`)
      for panel launchers, Whisker menu, and `xdg-open`.

## Audio Priority and Interactive Control (`audio-priority`, `audio-ctrl`)

Inherited from `void-legion-go2` (`common/fish/functions/{audio-ctrl,audio-priority}.fish` +
`rp6/wireplumber/51-audio-priority.conf` installed to `~/.config/wireplumber/wireplumber.conf.d/51-audio-priority.conf`,
with `wpctl settings -s node.restore-default-targets false`):

- **Output priority (lowest → highest):** UGREEN USB monitor (`5000`) < RP6 speakers (`6000`) < DisplayPort external
  monitor (`7000`) < RP6 3.5 mm headphones (`8000`) < Bluetooth `METHOD 360 ANC` (`9000`).
- **Input priority (lowest → highest):** Bluetooth HFP (`5000`) < RP6 internal mic (`6000`) < 3.5 mm headset mic
  (`7000`) < UGREEN USB mic (`8000`).
- Run `audio-ctrl` in `fish` to adjust volume/input interactively, or `audio-priority` to reorder priorities live.
