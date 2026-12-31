# Internal UFS Migration (`sda18` + `sda20`) — Design & Safety Guide

Migrates a validated Void Linux `aarch64` installation from the development microSD (`mmcblk0p1`/`mmcblk0p3`) to the
Retroid Pocket 6 internal Kioxia UFS 3.1 storage (`sda18` EFI + `sda20` root), eliminating the microSD `jbd2` write
bottleneck while preserving Android/Qualcomm partitions and keeping the microSD intact as a fallback.

## Hardware & Partition Safety Invariants (Non-Negotiable)

| Partition(s) | Purpose | Policy |
|---|---|---|
| `sda1..sda17` | Android / Qualcomm (`nvdata`, `persist`, `super`, `userdata`, …) | **NEVER TOUCH** |
| `sdb..sdf` (esp. `sde*`) | Qualcomm firmware / XBL / ABL boot LUNs | **NEVER TOUCH (brick risk)** |
| `sda18` (`512 MiB`, `vfat`, `PARTLABEL=ARMADA`) | Internal EFI / OpenABL loader | Mounted read-write; existing `/loader` backed up once to `/loader.armada.bak` |
| `sda19` (`1 GiB`, `ext4`, `PARTLABEL=ARMADA_BOOT`) | Armada `/boot` | Left untouched |
| `sda20` (`91.3 GiB`, `PARTLABEL=ARMADA_ROOT`) | Linux rootfs | Formatted `ext4` (`void-rp6-ufs`) and populated via `rsync -aHAX` |

## Usage (`rp6/ufs/migrate-to-ufs.sh`)

1. **Dry-run first (read-only, default):**
   ```bash
   sudo bash rp6/ufs/migrate-to-ufs.sh --dry-run
   ```
   Verifies:
   - Current `/` is on `mmcblk0*` (not already on `sda*`).
   - Exact `PARTLABEL` match (`sda18` = `ARMADA`, `sda20` = `ARMADA_ROOT`).
   - Battery `>= 30 %` (or USB-C AC connected).
   - Used rootfs size fits inside `sda20` with headroom.
2. **Execute migration (only when ready to replace ArmadaOS on `sda20`):**
   ```bash
   sudo bash rp6/ufs/migrate-to-ufs.sh --apply --confirm-sda18-20
   ```
3. **Power off, remove the development microSD, and boot from internal UFS.**
   - Re-inserting the microSD boots back into the untouched microSD copy at any time.

## Verification (2026-12-30)

- Migrated live `24.1 GB` (`232,901` files) from `/dev/mmcblk0p3` to `/dev/sda20` (`ext4`, `void-rp6-ufs`) in
  `8 min 18 s`, keeping `sda1..sda17` (Android/Qualcomm), `sda19`, `sdb..sdf`, and the Kioxia microSD untouched.
- Rebuilt `/boot/efi/void/initramfs-7.2.6.img` inside the UFS chroot with
  `--no-hostonly-cmdline --no-hostonly-default-device` (removing the old microSD EFI UUID `338B-20D4` that blocked
  the first boot) and verified clean Plymouth boot directly into Game Mode and Desktop Mode on internal UFS 3.1:
  - `/` on `/dev/sda20` (`24G / 90G` used, `62G` available), `/boot/efi` on `/dev/sda18`.
  - Switched PipeWire/WirePlumber from parallel `/etc/xdg/autostart/` entries to Void's official
    `/etc/pipewire/pipewire.conf.d/{10-wireplumber.conf,20-pipewire-pulse.conf}` so fast UFS boot never races
    `wireplumber` ahead of `pipewire-0`.
  - Live `common/agent/audit-void-arm.sh` on internal UFS: **`15/15` pieces (`0` missing), `0 CRITICAL, 0 WARN, 0 INFO`**.
