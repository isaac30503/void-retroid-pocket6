# Phase 4B — Native ARM64 Steam (`steamrtarm64`) and `proton-cachyos-arm64`

Verified live on `retroid-void` (2026-12-30, Void Linux `aarch64`, kernel `7.2.6`, `Mesa 26.2.8`, `FEX-2612`).

## 1. Helper Packages (Official Void `aarch64`)

```bash
sudo xbps-install -S curl xz unzip xdg-utils
```

*(Requires `bubblewrap`, `fuse3` with `/usr/bin/fusermount3`, `tar`, `bzip2`, and `desktop-file-utils`, already
installed from earlier phases. `zenity` is omitted so `webkit2gtk` / `libadwaita` are not pulled in.)*

## 2. Bootstrap `steamrtarm64` and `proton-cachyos-arm64` (`$HOME`, no root)

1. **Valve ARM64 publicbeta bootstrap:**
   - Write `publicbeta` into `~/.local/share/Steam/package/beta`.
   - Fetch `https://client-update.steamstatic.com/steam_client_publicbeta_linuxarm64` and extract
     `steam_linuxarm64.zip.*`, `bins_linuxarm64_linuxarm64.zip.*`, `runtime_steamrtarm64_linuxarm64.zip.*`,
     `resource_linuxarm64_linuxarm64.zip.*`, and `sdl3_linuxarm64_linuxarm64.zip.*` into `~/.local/share/Steam/`.
   - Ensure executable permissions on `~/.local/share/Steam/steamrtarm64/{steam,steamwebhelper,steamwebhelper.sh,...}`.
   - Create the standard `~/.steam/` symlinks (`steam`, `root` -> `~/.local/share/Steam`; `bin`, `bin64`, `sdk64` ->
     `~/.local/share/Steam/steamrtarm64`; `~/.steampath` -> `~/.steam/sdk64/steam`).

2. **`proton-cachyos-arm64` (`cachyos-11.0-20261204-slr`):**
   - Download `proton-cachyos-11.0-20261204-slr-arm64.tar.xz` (`355 MiB`) and `.sha512sum` from
     `https://github.com/CachyOS/proton-cachyos/releases`, verify with `sha512sum -c`, and extract into
     `~/.local/share/Steam/compatibilitytools.d/`.

3. **System wrapper (`/usr/bin/steam`) and desktop entry (`/usr/share/applications/steam.desktop`):**
   - `/usr/bin/steam` sets `SYSTEM_PATH`, `SYSTEM_LD_LIBRARY_PATH`, `FUSERMOUNT_PROG=/usr/bin/fusermount3`, and
     `STEAMLINK_V4L2_RESET_AFTER_LAST_BUF=1`, then launches `~/.local/share/Steam/steamrtarm64/steam` inside Valve's
     unpacked `pressure-vessel` `steamrt3c` container
     (`~/.local/share/Steam/steamrtarm64/pv-runtime/steam-runtime-steamrt/_v2-entry-point -- steam "$@"`) in a loop
     that restarts on exit code `42` (self-update).

## Check (Verified Live 2026-12-30)

- **First run updater:** downloaded `355,045 KB` from `steam_client_publicbeta_linuxarm64` (version `1798075442`),
  unpacked `steamrt3c` `pv-runtime` (`steamrt3c_platform_3c.0.20261110.268876`).
- **Container check (`_v2-entry-point`):** `aarch64`, resolves `/lib/aarch64-linux-gnu/libgtk-x11-2.0.so.0`.
- **Live Steam launch (`steam`):**
  - `steamsysinfo` `GpuTopology`: `Turnip Adreno (TM) 740` (`k_EGpuDriverId_MesaTurnip`, `Mesa 26.2.8`,
    `vram_size_bytes: 9024045056`).
  - `Steam Runtime Launch Service`: running (`com.steampowered.PressureVessel.LaunchAlongsideSteam`).
  - Desktop detected: `3840x1080`, primary `1920x1080` (`DP-1`).
- **Compatibility tool:** `~/.local/share/Steam/compatibilitytools.d/proton-cachyos-11.0-20261204-slr-arm64`
  (`sha512sum: OK`).

## Troubleshooting

- **`Assertion Failed: Steam data link does not exist ... /home/isaac/.steam/steam`:**
  - *Cause:* Direct bootstrap without running a distro `.deb` launcher does not create `~/.steam/` symlinks.
  - *Fix:* Create `~/.steam/{steam,root,bin,bin64,sdk64}` and `~/.steampath`.
- **`steam.sh`: `Unpack runtime failed, error code 1`:**
  - *Cause:* `steam.sh` looks for the x86 `ubuntu12_32` runtime archive; `linuxarm64` ships its runtime as
    `steamrtarm64/pv-runtime/steam-runtime-steamrt` (`steamrt3c`).
  - *Fix:* Launch `steamrtarm64/steam` directly through `pv-runtime/steam-runtime-steamrt/_v2-entry-point` (not
    `steam.sh`).
- **`dlmopen steamui.so failed: libgtk-x11-2.0.so.0: cannot open shared object file`:**
  - *Cause:* Running `steamrtarm64/steam` outside `_v2-entry-point` misses the `steamrt3c` container libraries.
  - *Fix:* Invoke via `_v2-entry-point -- steam` as in `/usr/bin/steam`.
