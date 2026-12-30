# Boot — Silent Boot and Vector Plymouth ("B with B") on OpenABL + `dracut`

Verified live on `retroid-void` (2026-12-30, Void Linux `aarch64`, kernel `7.2.6`, `plymouth-22.02.122_1`,
`dracut-112_1`). Matches `void-legion-go2`'s "B with B" boot experience (**Void B** during boot → **Steam B** in
`steam-loading` during Game Mode startup), adapted for OpenABL + microSD `p1` (`/boot/efi`) without GRUB.

## 1. Packages (Official Void `aarch64`)

```bash
sudo xbps-install xprop plymouth dracut
```

## 2. Silent `runit` & Kernel Command Line

- **`/etc/rc.conf`** (`.bak` kept): appends the `# >>> silent boot` block (from `void-legion-go2/common/boot/silent-boot.sh`)
  silencing `msg()` / `msg_ok()` and redirecting stage 1/3 stdout to `/dev/null` while preserving `stderr`,
  `msg_warn`, `msg_error`, and `emergency_shell`.
- **`/boot/efi/loader/entries/void-rp6.conf`** (microSD `p1`, `.bak` kept; internal Qualcomm UFS untouched):
  - Replaces `loglevel=4` with `quiet loglevel=2 rd.udev.log_level=3 udev.log_level=3 vt.global_cursor_default=0 splash`.
  - Adds `initrd /void/initramfs-7.2.6.img`.
- **Fallback entry:** `/boot/efi/loader/entries/void-rp6-fallback.conf` kept without `initrd` in OpenABL's menu.

## 3. Plymouth "Void B" + `dracut` Initramfs

- **Theme (`/usr/share/plymouth/themes/void-simbolo/`):** vector "Void B" theme (`54` `throbber-*.png` frames) from
  `void-legion-go2`, with each frame rotated 90° (`PIL.Image.rotate(90, expand=True)`) so it renders upright on the
  portrait-native `1080x1920` `DSI-1` panel.
- **`/etc/plymouth/plymouthd.conf`** (`.bak` kept):
  ```ini
  [Daemon]
  Theme=void-simbolo
  ShowDelay=0
  DeviceTimeout=5
  DeviceScale=1
  ```
  *(`DeviceScale=1` is required on `DSI-1`: its `120x68 mm` physical dimensions (~406 DPI) otherwise trigger Plymouth's
  automatic `2x` scaling, making the boot logo twice the size of `steam-loading`.)*
- **`/etc/dracut.conf.d/10-rp6-plymouth.conf`:**
  ```sh
  hostonly="yes"
  add_dracutmodules+=" plymouth "
  compress="zstd"
  install_items+=" /etc/plymouth/plymouthd.conf "
  ```
- Generate the initramfs:
  ```bash
  sudo dracut --force --kver "$(uname -r)" "/boot/efi/void/initramfs-$(uname -r).img"
  ```
- **Console handoff:**
  - Remove `/var/service/agetty-tty1` (`tty2..tty6` stay active) so `vhangup()` does not steal `tty1` from Plymouth.
  - `/etc/runit/shutdown.d/07-plymouth.sh` stops `lightdm` and clears `/dev/tty1` before `10-sv-stop.sh`.
  - `lightdm` closes Plymouth automatically when starting `steam-game-mode-direct` (which immediately shows
    `/usr/local/bin/steam-loading` "Steam B") or `xfce-mango`.

## Check (Verified Live 2026-12-30)

- Reboot from OpenABL → silent **Void B** animation upright at `1x` scale (`DeviceScale=1`) → seamless handoff to
  **Steam B** (`steam-loading`, `124` frames, `1920x1080`) → Steam Game Mode, with no `runit` text interrupting the
  transition.
