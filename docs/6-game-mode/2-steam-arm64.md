# Phase 4B — Native ARM64 Steam (`steamrtarm64`) and `proton-cachyos-arm64`

Verified live on `retroid-void` (2026-12-30, Void Linux `aarch64`, kernel `7.2.6`, `Mesa 26.2.8`, `FEX-2612`,
`/usr/share/guestos/fex-mesa`).

## 1. Host Dependencies (Official Void `aarch64`)

```bash
sudo xbps-install -S curl xz unzip xdg-utils gtk+ libibus lsof
```

- `gtk+` (`2.24.33_3`): provides `libgtk-x11-2.0.so.0` required by `steamui.so`.
- `libibus` (`1.5.35_1`): provides `libibus-1.0.so.5` required by `steamwebhelper`.
- `lsof` (`4.99.7_1`): required by Steam's `GetIPCConnectionDetails` to authenticate the `steamwebhelper` localhost
  websocket (`lsof -P -F upnR -i TCP@127.0.0.1:<port>`).
- *(Already installed from earlier phases: `bubblewrap`, `fuse3` with `/usr/bin/fusermount3`, `tar`, `bzip2`,
  `desktop-file-utils`. `zenity` is omitted so `webkit2gtk` / `libadwaita` are not pulled in.)*

## 2. Bootstrap `steamrtarm64` and `proton-cachyos-arm64` (`$HOME`, no root)

1. **Valve ARM64 publicbeta bootstrap:**
   - Write `publicbeta` into `~/.local/share/Steam/package/beta`.
   - Fetch `https://client-update.steamstatic.com/steam_client_publicbeta_linuxarm64` and extract
     `steam_linuxarm64.zip.*`, `bins_linuxarm64_linuxarm64.zip.*`, `runtime_steamrtarm64_linuxarm64.zip.*`,
     `resource_linuxarm64_linuxarm64.zip.*`, and `sdl3_linuxarm64_linuxarm64.zip.*` into `~/.local/share/Steam/`.
   - Ensure executable permissions on `~/.local/share/Steam/steamrtarm64/{steam,steamwebhelper,steamwebhelper.sh,...}`.
   - Create standard `~/.steam/` symlinks:
     - `~/.steam/steam` and `~/.steam/root` -> `~/.local/share/Steam`
     - `~/.steam/sdkarm64` -> `~/.local/share/Steam/linuxarm64` (contains `steam-launch-wrapper`)
     - `~/.steampath` -> `~/.steam/sdk64/steam`

2. **`proton-cachyos-arm64` (`cachyos-11.0-20261204-slr`, same fixed layout as `void-legion-go2`):**
   - Download `proton-cachyos-11.0-20261204-slr-arm64.tar.xz` (`355 MiB`) and `.sha512sum` from
     `https://github.com/CachyOS/proton-cachyos/releases`, verify with `sha512sum -c`, and install into the fixed
     directory `~/.local/share/Steam/compatibilitytools.d/proton-cachyos-slr`.
   - Rewrite `compatibilitytool.vdf` with the fixed key `"proton-cachyos-slr"` and short `"display_name"`
     `"Proton-CachyOS (SLR)"`, and record `cachyos-11.0-20261204-slr` in `.version` so `void-update` can track and
     update releases without breaking per-game Proton selections in Steam.

3. **`armada-proton` (`v11.0-20261203-8`, ARM64 FEX-patched):**
   - Install or update with `void-update --install-armada-proton` (downloads `armada-proton.tar.gz` and `.sha256`
     from `https://github.com/armada-os/armada-proton/releases/latest`, verifies `sha256sum -c`, extracts into the
     fixed directory `~/.local/share/Steam/compatibilitytools.d/armada-proton`, rewrites `compatibilitytool.vdf`
     with fixed key `"armada-proton"` and `"display_name"` `"Armada Proton"`, and records the tag in `.version`).
   - Bundles Armada's 26 FEX patches (self-modifying code, write-protected code pages, x64 debug registers,
     `StrictInProcessSplitLocks=1`) for games with heavy anti-tamper / SMC that exit before the title screen under
     stock ARM64EC Proton.

4. **System wrapper (`/usr/bin/steam`) and desktop entry (`/usr/share/applications/steam.desktop`):**
   - Runs `steamrtarm64/steam` **natively on the Void `aarch64` host** (not nested inside `pressure-vessel`, so
     `/usr/bin/python3`, `/usr/bin/FEX`, `xdg-utils`, and per-game `SteamLinuxRuntime` containers work directly).
   - Prepends `~/.local/share/Steam/steamrtarm64/pv-runtime/steam-runtime-steamrt/bin` to `PATH` (for
     `steam-runtime-launcher-service`), adds `~/.local/share/Steam/steamrtarm64` to `LD_LIBRARY_PATH`, exports
     `SYSTEM_PATH`, `SYSTEM_LD_LIBRARY_PATH`, `FUSERMOUNT_PROG=/usr/bin/fusermount3`, and
     `STEAMLINK_V4L2_RESET_AFTER_LAST_BUF=1`, and restarts on exit code `42` (self-update).

## Check (Verified Live 2026-12-30)

- **Steam client (`steam`):**
  - Updater version `1798075442` (`steam_client_publicbeta_linuxarm64`), `steamwebhelper` clean with 0 websocket
    errors, `steam-runtime-launcher-service` running (`com.steampowered.PressureVessel.LaunchAlongsideSteam`).
  - `steamsysinfo` `GpuTopology`: `Turnip Adreno (TM) 740` (`k_EGpuDriverId_MesaTurnip`, `Mesa 26.2.8`,
    `vram_size_bytes: 9024045056`).
  - Desktop detected: `3840x1080`, primary `1920x1080` (`DP-1`).
- **Live game test (*Nuclear Throne*, AppID `242680`, x86_64 via `FEX-2612` + `/usr/share/guestos/fex-mesa`):**
  - `SteamAPI_Init`: loaded `linux64/steamclient.so` OK, stats and achievements received.
  - Rendering: `Direct Rendering`, `OpenGL 4.6 (Compatibility Profile) Mesa 26.2.0`, `vendor: freedreno`.
  - Audio: `Audio_Init()` succeeded.
- **Compatibility tools:**
  - `~/.local/share/Steam/compatibilitytools.d/proton-cachyos-slr` (`"display_name"` `"Proton-CachyOS (SLR)"`,
    `.version`: `cachyos-11.0-20261204-slr`, `sha512sum: OK`).
  - `~/.local/share/Steam/compatibilitytools.d/armada-proton` (`"display_name"` `"Armada Proton"`,
    `.version`: `v11.0-20261203-8`, `sha256sum: OK`, verified 2027-01-01).

## Troubleshooting

- **`Assertion Failed: Steam data link does not exist ... /home/isaac/.steam/steam`:**
  - *Fix:* Create `~/.steam/{steam,root}` pointing to `~/.local/share/Steam`.
- **`/home/isaac/.steam/sdkarm64/steam-launch-wrapper: not found` when launching a game:**
  - *Fix:* `ln -sfn ~/.local/share/Steam/linuxarm64 ~/.steam/sdkarm64`.
- **`steam.sh`: `Unpack runtime failed, error code 1`:**
  - *Cause:* `steam.sh` expects the x86 `ubuntu12_32` runtime archive; `linuxarm64` ships `pv-runtime/steam-runtime-steamrt`.
  - *Fix:* Launch `steamrtarm64/steam` directly from `/usr/bin/steam` on the host.
- **Running `steam` inside `pressure-vessel` (`_v2-entry-point`) breaks Proton/games with `/usr/bin/env: 'python3': No such file or directory`:**
  - *Cause:* The `steamrt3c` container hides host `/usr/bin/python3` and prints `Using --alongside-steam inside pressure-vessel is misleading`.
  - *Fix:* Run `steamrtarm64/steam` natively on the Void host with `gtk+`, `libibus`, `lsof`, and `pv-runtime/steam-runtime-steamrt/bin` in `PATH`.
- **`Failed to connect to websocket` / `lsof: not found`:**
  - *Cause:* Steam requires `lsof` to authenticate `steamwebhelper`'s localhost IPC socket.
  - *Fix:* Install `lsof`.
- **32-bit Unity / Mono games hang on loading under `Proton Experimental (ARM64)` with `ntsync` (verified 2026-12-31 with *Inscryption*, AppID `1092790`, kernel `7.4.0`, `experimental-11.0-20261221-arm64`):**
  - *Symptom:* Process stays alive after DXVK swapchain creation while `PROTON_LOG=1` shows `ntsync: up and running.` followed by a critical-section deadlock after an SEH unwind (`RtlVirtualUnwind2` → `err:sync:RtlpWaitForCriticalSection ... wait timed out ... blocked by ..., retrying (60 sec)` — same ARM64 Wine signature tracked in `armada-os/armada#878`).
  - *Cause:* Kernel `7.4.0` exposes `/dev/ntsync`, which `Proton Experimental (ARM64)` selects automatically; in affected 32-bit WoW64/FEX titles this triggers a deadlock.
  - *Fix:* Add `PROTON_NO_NTSYNC=1 %command%` to the game's Steam Launch Options so Proton falls back to `fsync` per-game without disabling `/dev/ntsync` system-wide.
- **Editing `~/.local/share/Steam/userdata/<id>/config/localconfig.vdf` safely while in Game Mode (e.g. over SSH):**
  - *Cause:* Sending `steam -shutdown` or `SIGTERM` while LightDM is in Game Mode causes `steam-game-mode` to respawn Steam immediately, racing with the edit and overwriting `localconfig.vdf` on shutdown/startup.
  - *Fix:* Switch LightDM out of Game Mode first so Steam is not respawned, wait for `steamrtarm64/steam` to exit (`pidwait`), replace `localconfig.vdf` atomically (`.tmp` + `mv`), and switch back:
    1. `sudo -n /usr/local/bin/switch-mode-root desktop`
    2. Wait until `pgrep -u "$(id -u)" -f 'steamrtarm64/steam '` returns empty (using `pidwait` on the old PID).
    3. Write `localconfig.vdf.tmp` and `mv localconfig.vdf.tmp localconfig.vdf`.
    4. `sudo -n /usr/local/bin/switch-mode-root game`
