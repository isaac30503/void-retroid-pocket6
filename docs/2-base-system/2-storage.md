# Storage — microSD Automount (`/mnt/microsd`)

Automounts the Steam games microSD (`ext4`, `mmcblk0p1`) at `/mnt/microsd` both at boot (available immediately in Game
Mode and Desktop Mode) and on hotplug, without needing `udisks2`.

## Install

```bash
sudo sh rp6/storage/microsd-at-boot.sh      # --remove undoes it
```

- **`/etc/fstab` (keeps `/etc/fstab.bak`):** adds
  `UUID=@MICROSD_UUID@  /mnt/microsd  ext4  defaults,noatime,nofail,x-gvfs-show  0 0`.
  `nofail` is required on Void so booting without the card never drops to the emergency shell; `x-gvfs-show` keeps it
  visible in Thunar.
- **`/etc/udev/rules.d/99-microsd-automount.rules`:** mounts `/mnt/microsd` automatically when the card is inserted
  while the system is running.
- In Steam (**Settings → Storage**), add `/mnt/microsd` once so Steam picks up the existing `steamapps/` library.

## Check

```bash
findmnt /mnt/microsd
```
