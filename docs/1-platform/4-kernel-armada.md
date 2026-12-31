# Kernel — Updating the Custom SM8550 Kernel from Armada Upstream

The Retroid Pocket 6 runs a custom Qualcomm SM8550 kernel built from [Armada OS](https://github.com/armada-os/armada/tree/main/packages/kernel)
(not Void's stock `linux` / `linux-mainline`, which lacks the SM8550 patchset and `retroidpocket,rp6` DTB).

`rp6/boot/update-kernel-armada.sh` pulls Armada's official prebuilt `aarch64` kernel package directly from GitHub
Container Registry (`ghcr.io/armada-os/armada/pkg/kernel:<hash>`), verifies both the OCI layer digest and the
tarball's `.sha256`, and installs it alongside the currently running kernel without compiling locally.

## Usage

1. **Dry-run first (read-only, no root):**
   ```bash
   bash rp6/boot/update-kernel-armada.sh --dry-run
   ```
   Reports the running kernel, upstream Armada version, GHCR content hash, `/boot/efi` free space, battery level,
   and any companion RP6 audio firmware / ALSA UCM2 updates.

2. **Apply update (root):**
   ```bash
   sudo bash rp6/boot/update-kernel-armada.sh --apply
   ```
   - Installs `/lib/modules/<ver>/` (leaving the previous `/lib/modules/<old>/` intact).
   - Installs `/boot/efi/void/vmlinuz-<ver>`, `/boot/efi/void/<dtb>-<ver>.dtb`, and generates
     `/boot/efi/void/initramfs-<ver>.img` via `dracut --no-hostonly-cmdline --no-hostonly-default-device`.
   - Saves the currently running kernel entry into `/boot/efi/loader/entries/void-rp6-fallback.conf` so the previous
     kernel remains bootable from OpenABL at any time.
   - Updates `/boot/efi/loader/entries/void-rp6.conf` atomically (`tmp` + `mv`), preserving its exact `options` line
     and hardware DTB variant (`qcs8550-retroidpocket-rp6` or `top-dpad`).
   - Updates companion RP6 audio files (`aw883xx_acf.bin` speaker tuning + ALSA UCM2 microphone profiles) while
     keeping unique `.bak` copies of any replaced file. Pass `--no-audio` to skip this step.

3. **Reboot and verify:**
   ```bash
   uname -r
   void-update --summary
   wpctl status
   ```

## Rollback

- **At boot:** select `Void Linux RP6 (<old> fallback)` in OpenABL.
- **Audio companion files:** restore any `.bak` file in `/usr/lib/firmware/qcom/sm8550/retroidpocket/rp6/` or
  `/usr/share/alsa/ucm2/AYN/`.

## Safety Invariants

- Never touches internal Qualcomm/Android UFS partitions (`sda1..sda17`, `sdb..sdf`).
- Refuses to apply if `/boot/efi` has `< 120 MiB` free or battery is `< 20 %` without USB-C power.
- Never installs Void's stock `linux` package.

## Verification (2026-12-30)

- Updated `retroid` live from `7.2.6` to `7.4.0` (`ghcr.io/armada-os/armada/pkg/kernel:e6fcb7757006a87edac6c48c548b601e`,
  `44.6 MiB`) with `7.2.6` kept in `/boot/efi/loader/entries/void-rp6-fallback.conf` and `85 MiB` free on `/boot/efi`.
- Because `7.4.0` fixes the 5 s ADSP boot timeout, `card0` now registers during Void's stage-1 → stage-2 `udevd`
  handoff (`/etc/sv/udevd/run` calls `udevadm control --exit && exec udevd`), dropping its `add`/`change` uevents
  and leaving `SOUND_INITIALIZED=1` unset. A LightDM `session-setup-script` drop-in
  (`rp6/boot/50-rp6-sound-udev.conf` → `/usr/local/bin/rp6-sound-udev-sync`) replays `add`+`change`+`settle` on
  `sound` only when `SOUND_INITIALIZED=1` is absent, verified live across reboot: `Speaker`, `Headphones`, and
  `Internal microphone` come up automatically in WirePlumber.
