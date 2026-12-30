# Phase 2 — Void Linux `aarch64` Bring-up on microSD (Retroid Pocket 6)

Reproducible steps and verified troubleshooting from the first live boot of Void Linux `aarch64` (`glibc`, `runit`)
on the Retroid Pocket 6 using a dedicated Kioxia microSD card (2026-12-29), without touching Armada or Android on
internal UFS (`sda1..sda20`, `sde*`).

## Partition Layout (microSD)

Reusing the 3-partition GPT layout expected by OpenABL:

| Partition | Size | Filesystem | Label | Mountpoint | Role |
|---|---|---|---|---|---|
| `p1` | 501 MiB | `vfat` | `ARMADA` | `/boot/efi` | OpenABL boot partition (`/loader/entries/`, `/KERNEL`, `/dtbs/qcom/`, `/openabl/`) |
| `p2` | 1 GiB | `ext4` | `boot` | *(unused)* | Legacy Armada `/boot` |
| `p3` | 115 GiB | `ext4` | `void-rp6` | `/` | Void Linux `aarch64` rootfs |

### Why `ext4` on `p3` (and no initramfs needed on first boot)

Verified in the reference `7.2.6` kernel config (`rp6-armada-7.2.6.config.gz`):
- `CONFIG_MMC_BLOCK=y`, `CONFIG_MMC_SDHCI_MSM=y`, `CONFIG_EXT4_FS=y`, `CONFIG_DEVTMPFS_MOUNT=y` are **built-in**.
- `CONFIG_BTRFS_FS=m` is a **module** (requires an `aarch64` initramfs).

Formatting `p3` as `ext4` allows booting directly with `root=/dev/mmcblk0p3 rw rootwait` without building an
`aarch64` initramfs on an `x86_64` host.

## Install Steps

1. **Download and verify official Void `aarch64` glibc ROOTFS:**
   - `void-aarch64-ROOTFS-20250202.tar.xz` (`sha256sum` verified against `repo-default.voidlinux.org/live/current/sha256sum.txt`).
2. **Stage RP6 kernel, DTB, modules, firmwares and ALSA UCM2:**
   - `vmlinuz-7.2.6` and `qcs8550-retroidpocket-rp6.dtb` (plus `top-dpad` variant) into `/boot/rp6/`.
   - `/usr/lib/modules/7.2.6/` (excluding Armada's `initramfs.img`).
   - Verified RP6 firmwares into `/usr/lib/firmware/`:
     `qcom/{a740_sqe.fw*,gmu_gen70200.bin*}`, `qcom/sm8550/{a740_zap.mbn*,AYN-Odin2-tplg.bin*}`,
     `qcom/sm8550/retroidpocket/rp6/*`, `qcom/sm8550/ayn/{cdsp.mbn*,cdsp_dtb.mbn*}`,
     `ath12k/WCN7850/*`, `qca/{hmtbtfw20*,hmtnv20*}`.
   - ALSA UCM2 `AYN/Odin2` + `conf.d/sm8550/AYN-Odin2.conf` into `/usr/share/alsa/ucm2/`.
   - `mkbootimg.py` + its sibling `gki/` directory into `/usr/local/bin/`.
3. **Configure base Void system on `p3`:**
   - `/etc/hostname` = `retroid-void`, `/etc/rc.conf` timezone.
   - `/etc/fstab` mounting `p3` (`/`, `ext4`, `noatime`) and `p1` (`/boot/efi`, `vfat`).
   - `/etc/rc.local` setting `/sys/module/ufshcd_core/parameters/uic_cmd_timeout` to `3000`.
   - Enable `sshd` and `dhcpcd` in `/etc/runit/runsvdir/default/`.
   - Copy SSH public key to `/root/.ssh/authorized_keys` (`chmod 600`) and ensure
     `PermitRootLogin prohibit-password` in `/etc/ssh/sshd_config`.
4. **Configure OpenABL boot on `p1`:**
   - Back up existing `/KERNEL` to `/KERNEL.armada.bak` and move stale `/loader/entries/armada-*.conf` to
     `/loader/armada-bak/`.
   - Copy `vmlinuz-7.2.6` to `/void/vmlinuz-7.2.6` and write `/loader/entries/void-rp6.conf`:
     ```text
     title Void Linux aarch64 (Retroid Pocket 6)
     version 1
     options root=/dev/mmcblk0p3 rw rootwait console=tty0 loglevel=4 allow_mismatched_32bit_el0 fw_devlink.strict=1 pcie_ports=compat psi=1 cpufreq.default_governor=schedutil swiotlb=8192
     linux /void/vmlinuz-7.2.6
     fdtdir /dtbs
     ```
   - Also build `/KERNEL` atomically (`gzip -c vmlinuz` + `cat dtb`, `mkbootimg.py` header v0 geometry) as fallback.
5. **First boot (dock Ethernet `r8152`) and native `aarch64` setup:**
   ```bash
   xbps-install -u xbps
   xbps-install -Su
   xbps-install wpa_supplicant wireless-regdb linux-firmware-network linux-firmware-qualcomm git fish-shell
   echo 'CONF_FILE=/etc/wpa_supplicant/wpa_supplicant.conf' > /etc/sv/wpa_supplicant/conf
   ln -sfn /etc/sv/wpa_supplicant /var/service/wpa_supplicant
   useradd -m -G wheel,audio,video,input,plugdev -s /bin/bash isaac
   passwd isaac
   echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/wheel && chmod 440 /etc/sudoers.d/wheel
   install -d -m 700 -o isaac -g isaac /home/isaac/.ssh
   install -m 600 -o isaac -g isaac /root/.ssh/authorized_keys /home/isaac/.ssh/authorized_keys
   ```

## Check (Verified 2026-12-30)

- `uname -a`: `Linux retroid-void 7.2.6 #1 SMP PREEMPT ... aarch64 GNU/Linux`
- `cat /proc/1/comm`: `runit`
- Idle RAM: `422 MiB / 11 GiB`; root usage: `601 MB` (1 %).
- DRM: `card1-DSI-1` (`connected`), `card1-DP-1` (`connected`), `renderD128` present.
- Audio: `AYN-Odin2` ALSA card detected; Input: `AYN Odin2 Gamepad`, `generic ft5x06 (8d)`, `qcom-hv-haptics`, `gpio-keys`.
- Quirk: `/sys/module/ufshcd_core/parameters/uic_cmd_timeout` = `3000`.
- Wi-Fi 7 (`wlp1s0`, `WCN7850`): connected at `2401.9 MBit/s` (160 MHz), direct SSH verified as `isaac@<wifi-ip>`.

## Troubleshooting (Real Issues Hit and Solved)

1. **Armada `sdb3` uses `composefs` / ostree backing:**
   - *Symptom:* `usr/lib/modules/7.2.6` was not found as plain files under `ostree/deploy/` on the unbooted microSD.
   - *Fix:* Extracted `/usr/lib/modules/7.2.6`, `/usr/lib/firmware` (RP6 subset) and `/usr/share/alsa/ucm2/AYN/Odin2`
     read-only from the live running `retroid` over SSH.
2. **`mkbootimg.py` failed with `ModuleNotFoundError: No module named 'gki'`:**
   - *Fix:* `mkbootimg.py` imports its sibling `gki/` directory; copy `gki/` next to `mkbootimg.py` (both in the host
     staging dir and in `/usr/local/bin/gki/` on the RP6).
3. **OpenABL prefers `/loader/entries/*.conf` (BLS) over `/KERNEL`:**
   - *Risk:* Leaving stale `armada-ostree-1.conf` on `p1` causes OpenABL to ignore `/KERNEL` and attempt booting the
     wiped Armada ostree.
   - *Fix:* Move old `armada-*.conf` out of `/loader/entries/` and write a clean `/loader/entries/void-rp6.conf`
     alongside `/KERNEL`.
4. **Minimal `void-aarch64-ROOTFS` does not include `wpa_supplicant`:**
   - *Symptom:* `eth0` and `sshd` worked, but `/etc/sv/wpa_supplicant` did not exist.
   - *Why cross-installing failed on `x86_64`:* Updating `xbps` (`0.59.2` -> `0.60.7`) via `xbps-install -r` tried to
     execute the `aarch64` `pre-remove` script on `x86_64` without QEMU (`Exec format error`).
   - *Clean fix:* Booted once via the dock's Gigabit Ethernet (`r8152`, built into the kernel, DHCP via `dhcpcd`),
     updated `xbps` and installed `wpa_supplicant` natively on `aarch64`.
5. **Void's `wpa_supplicant` service ignored `/etc/wpa_supplicant/wpa_supplicant.conf`:**
   - *Cause:* Without `/etc/sv/wpa_supplicant/conf`, Void's `run` script falls back to `. ./auto` looking for
     `wpa_supplicant-<iface>.conf`.
   - *Fix:* Write `CONF_FILE=/etc/wpa_supplicant/wpa_supplicant.conf` in `/etc/sv/wpa_supplicant/conf`.
6. **SSH rejected public-key login for newly created `isaac`:**
   - *Cause:* Before `passwd isaac`, the account is locked (`!` in `/etc/shadow`) and PAM blocks SSH even with a valid
     key.
   - *Fix:* Run `passwd isaac` to unlock the account.
7. **Three remaining firmware warnings in `dmesg` (`regulatory.db`, `rtl8153b-2.fw`, `qcom/vpu/vpu30_p4.mbn`):**
   - *Fix:* Installed official Void `aarch64` packages `wireless-regdb`, `linux-firmware-network`, and
     `linux-firmware-qualcomm` (kernel `7.2.6` has `CONFIG_FW_LOADER_COMPRESS_ZSTD=y`, so `.zst` blobs load cleanly
     without clashing with `retroidpocket/rp6/*` or `ayn/cdsp.mbn`).
8. **Void package name for Fish:**
   - *Fix:* Package is `fish-shell` (not `fish`).
