# Documentation layers (`void-retroid-pocket6`)

1. **`1-platform/`** — Hardware, boot chain, UFS migration, and kernel updates:
   - [1-hardware-rp6.md](1-platform/1-hardware-rp6.md) — Retroid Pocket 6 (SM8550) hardware reference, OpenABL geometry, firmware inventory, and Steam/FEX path contract.
   - [2-boot-plymouth.md](1-platform/2-boot-plymouth.md) — Silent boot and dracut Plymouth (`Void B` → `Steam B`).
   - [3-ufs-migration.md](1-platform/3-ufs-migration.md) — Safe internal UFS 3.1 migration (`sda18`/`sda20`) preserving Android/Qualcomm partitions.
   - [4-kernel-armada.md](1-platform/4-kernel-armada.md) — Updating the custom SM8550 kernel from Armada upstream (`ghcr.io`) with OpenABL fallback.
2. **`2-base-system/`** — Void `aarch64` glibc bring-up and storage:
   - [1-microsd-bringup.md](2-base-system/1-microsd-bringup.md) — MicroSD Void Linux `aarch64` bring-up, `runit`, UFS suspend quirk (`uic_cmd_timeout=3000`).
   - [2-storage.md](2-base-system/2-storage.md) — Secondary microSD boot and hotplug automount (`/mnt/microsd`).
3. **`3-hardware-support/`** — Graphics, audio, and controllers:
   - [1-graphics-audio.md](3-hardware-support/1-graphics-audio.md) — Turnip Vulkan, `gamescope` over `DSI-1`, ALSA UCM2, PipeWire `conf.d`, WirePlumber priorities, and LightDM sound udev sync.
   - [2-controllers.md](3-hardware-support/2-controllers.md) — `InputPlumber` (`50-retroid_pocket6.yaml`), `rsinput` calibration, and `legion-desktop-controller` + native OSK.
4. **`5-desktop/`** — Desktop Mode:
   - [1-xfce-mango.md](5-desktop/1-xfce-mango.md) — Xfce + `mangowc` (scenefx off, `toggleoverview` unbound), LightDM autologin, `DSI-1`/`DP-1` layout.
   - [2-look-and-feel.md](5-desktop/2-look-and-feel.md) — `fish`, fastfetch, themes, `xfce-quick-settings`, `swaybg` `wallpaper-watcher`, and Firefox Zink.
5. **`6-game-mode/`** — SteamOS-like Game Mode on ARM64:
   - [1-fex-emu.md](6-game-mode/1-fex-emu.md) — `FEX-Emu`, HostThunks, `binfmt_misc`, and `/usr/share/guestos/fex-mesa` RootFS.
   - [2-steam-arm64.md](6-game-mode/2-steam-arm64.md) — Native `steamrtarm64`, `proton-cachyos-arm64`, and `PROTON_NO_NTSYNC=1` workaround.
   - [3-game-mode-and-switch.md](6-game-mode/3-game-mode-and-switch.md) — `steam-game-mode`, `switch-mode-root`, `steam-loading`, clean Steam shutdown, and Night Mode note.
   - [4-power-parity-and-decky.md](6-game-mode/4-power-parity-and-decky.md) — Remote Play Iris V4L2 parity, `power-button`, native `aarch64` `steamos-manager`, `systemd-compat`, Decky Loader, and `lsfg-vk`.
6. **`8-maintenance/`** — Updates, inventory, and audit:
   - [1-void-update.md](8-maintenance/1-void-update.md) — `void-update` and `void-update-tray` ARM64/RP6 checks, alongside `install/pieces.tsv`, `install/verify.sh`, and `common/agent/audit-void-arm.sh`.
