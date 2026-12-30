# Retroid Pocket 6 — Hardware Reference (Qualcomm SM8550)

Empirical hardware baseline captured read-only from the Retroid Pocket 6 (`retroid`, running Armada Fedora 44 with
kernel `7.2.6` `aarch64`, 2026-12-29) before bringing up Void Linux `aarch64` on microSD.

## SoC, Memory and Device Tree

- **Device Tree model:** `Retroid Pocket 6`
- **Compatible:** `retroidpocket,rp6`, `qcom,qcs8550`, `qcom,sm8550`
- **DTB file:** `qcom/qcs8550-retroidpocket-rp6.dtb` (a separate `qcs8550-retroidpocket-rp6-top-dpad.dtb` exists for
  the top-dpad hardware revision)
- **CPU:** 8 cores (`Cortex-A510` ×3, `Cortex-A710` ×2, `Cortex-A715` ×2, `Cortex-X3` ×1)
- **GPU:** Qualcomm Adreno 740 (`3d00000.gpu`, DRM driver `msm 1.13.0`, Vulkan via Mesa Turnip `mesa-vulkan-freedreno`)
- **RAM:** 12 GB (~11 GiB usable)

## Boot Chain and Required Kernel Cmdline

- **Boot mode:** **ROCKNIX / OpenABL** (`abl_signed-SM8550.elf`) reads an Android `boot.img` named `/KERNEL` from
  the FAT32 boot partition (`p1`).
- **Exact `KERNEL` image format (verified from `bootimg-args` + `armada-bootimg-update`, 2026-12-29):**
  1. Payload: `gzip -c vmlinuz` with `qcs8550-retroidpocket-rp6.dtb` appended (`cat dtb >> kernel.gz`).
  2. `mkbootimg` geometry (header v0):
     ```text
     --base 0x10000000 --pagesize 2048 --kernel_offset 0x00008000 --ramdisk_offset 0x06000000 --tags_offset 0x00000100 --header_version 0 --os_version 12.0.0
     ```
  3. `--cmdline` must stay **<= 512 bytes** (header-v0 field limit).
  4. Write atomically to FAT32 (`cp` -> `sync` -> `mv` onto `/boot/efi/KERNEL`).
- **Required SM8550 cmdline parameters:**
  ```text
  rootwait allow_mismatched_32bit_el0 fw_devlink.strict=1 pcie_ports=compat psi=1 cpufreq.default_governor=schedutil swiotlb=8192
  ```
- **OpenABL update policy (planned piece, `how: manual`):**
  - Read-only version tracking integrated into `void-update --check` (reports installed OpenABL version vs upstream release without writing anything).
  - Explicit manual update tool (never triggered by `xbps-install -Su`): verifies battery level, backs up current `abl` (`backup_abl.sh`), verifies `sha256sum` of `abl_signed-SM8550.elf`, and flashes only on explicit user invocation.
- **Suspend quirk (SM8550 UFS):** set `/sys/module/ufshcd_core/parameters/uic_cmd_timeout` to `3000` at boot so UIC
  completion survives suspend/resume.

## Required Firmware Blobs (`linux-firmware-rp6`)

Every blob below was confirmed loaded in live `dmesg` on the Retroid Pocket 6:

| Subsystem | Firmware path (under `/lib/firmware/`) | Notes |
|---|---|---|
| GPU (Adreno 740) | `qcom/a740_sqe.fw`, `qcom/gmu_gen70200.bin`, `qcom/sm8550/a740_zap.mbn.xz` | GMU v4.1.9 |
| ADSP (`remoteproc0`) | `qcom/sm8550/retroidpocket/rp6/{adsp.mbn,adsp_dtb.mbn,adspr.jsn,adsps.jsn,adspua.jsn,aw883xx_acf.bin,battmgr.jsn}` | Boots `audio_pd` and `charger_pd` |
| CDSP (`remoteproc1`) | `qcom/sm8550/ayn/{cdsp.mbn,cdsp_dtb.mbn}` | Shared with AYN Odin 2 |
| Audio topology | `qcom/sm8550/AYN-Odin2-tplg.bin` | Used with ALSA UCM2 below |
| Wi-Fi 7 (`ath12k_wifi7_pci`) | `ath12k/WCN7850/hw2.0/*` | Chip `wcn7850 hw2.0` |
| Bluetooth (`hci_uart` / `btqca`) | `qca/hmtbtfw20.tlv`, `qca/hmtnv20.*` | QCA Product ID `0x00000019` |

## Display, Audio, Input and Thermal

- **Display:**
  - Internal panel: `card1-DSI-1` (`ae94000.dsi`), external USB-C DP: `card1-DP-1` (`ae90000.displayport-controller`).
  - Backlight: `/sys/class/backlight/ae94000.dsi.0`.
  - `gamescope` flags for Game Mode:
    `--force-orientation left --custom-refresh-rates 60,120 --prefer-output *,DSI-1 --hdr-itm-target-nits 750`
- **Audio:**
  - ALSA card `0 [AYNOdin2]: sm8550 - AYN-Odin2` (`snd_soc_aw88166`, `snd_soc_wcd938x`, `snd_q6apm`).
  - ALSA UCM2: `/usr/share/alsa/ucm2/AYN/Odin2/AYN-Odin2.conf` linked at
    `/usr/share/alsa/ucm2/conf.d/sm8550/AYN-Odin2.conf`.
  - Exposes Speaker Playback and Headphones Playback sinks in PipeWire/WirePlumber.
- **Gamepad, IMU, Haptics and LEDs:**
  - Kernel modules: `rsinput`, `retroid`, `qcom_hv_haptics`, `pwm_fan`.
  - `InputPlumber` composite device (`50-retroid_pocket6.yaml`, `capability_map_id: rsinput1`):
    - `AYN Odin2 Gamepad` (`rsinput-gamepad/input0`, `2020:3001`)
    - `gpio-keys` (`gpio-keys/input0`, shared with volume-up -> requires `keyboard` target alongside `xbox-elite`)
    - `fastrpc-adsp` IMU (`QMI8658`, mount matrix `x:[0,-1,0]`, `y:[0,0,1]`, `z:[-1,0,0]`)
  - RGB LEDs exposed under `/sys/class/leds/rgb:{l,r}{1..4}` and `l/r:{r,g,b}{1..4}`.

## Steam ARM64 and FEX-Emu Path Contract

- **Native ARM64 Steam:** `~/.local/share/Steam/steamrtarm64/steam` + `steamwebhelper`, running Windows games via
  `SteamLinuxRuntime_4-arm64` + `proton-cachyos-arm64`.
- **Hardcoded FEX RootFS path:** Steam's FEX compat chain expects the read-only x86 rootfs overlay at
  **`/usr/share/guestos/fex-mesa`** (lowerdir: `mesa.sqsh` over `rootfs.sqsh`), referenced in
  `/usr/share/fex-emu/Config.json`.
- **FEX HostThunks:** `libEGL-host.so`, `libGL-host.so`, `libasound-host.so`, `libcuda-host.so`, `libdrm-host.so`,
  `libvulkan-host.so`, `libwayland-client-host.so` (`ThunksDB`: `Vulkan=1`, `GL=1`, `drm=1`).

## Void `aarch64` Package Baseline (checked 2026-12-29)

- **Official Void `aarch64` packages ready to use directly:** `gamescope-3.17.3_1`, `mesa-dri-26.2.8_2`,
  `mesa-vulkan-freedreno-26.2.8_2`, `MangoHud-0.8.4_1`, `xfce4-4.20_2`, `mangowc-0.19.22_1`.
- **Must be packaged locally (`xbps-src` / pieces):** `linux-sm8550-rp6`, `linux-firmware-rp6`, `fex-emu`
  (with HostThunks), `steam-arm64` (wrapper + bootstrap), `inputplumber`, `steamos-manager`.
