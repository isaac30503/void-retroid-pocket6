# void-retroid-pocket6

[![ci](https://github.com/isaac30503/void-retroid-pocket6/actions/workflows/ci.yml/badge.svg)](https://github.com/isaac30503/void-retroid-pocket6/actions/workflows/ci.yml)

**Void Linux (`aarch64`, glibc, runit) + Xfce on the Retroid Pocket 6** (Qualcomm SM8550 / Adreno 740), set up
like SteamOS: the reproducible recipe, every script and configuration it uses, and the tools to apply and audit
it — kept strictly separate from the x86_64 sibling repository
[`isaac30503/void-legion-go2`](https://github.com/isaac30503/void-legion-go2).

What the handheld ends up with: Void Linux `aarch64` (brought up microSD-first and migrated cleanly to internal
UFS 3.1 `sda18`/`sda20` without touching Android/Qualcomm partitions `sda1..sda17` or `sdb..sdf`); custom SM8550
kernel from Armada (`update-kernel-armada.sh` with automatic OpenABL fallback); official Void Turnip
(`mesa-vulkan-freedreno`), `gamescope` (DRM over `DSI-1`), and `MangoHud`; **Game Mode like SteamOS** (native
ARM64 Steam via `steamrtarm64`, `FEX-Emu` + HostThunks, `proton-cachyos-arm64`, autologin into the last mode,
passwordless mode switch via `switch-mode-root`, clean Steam shutdown); `InputPlumber` (`retroid_pocket6` +
`rsinput` calibration), native `aarch64` **`steamos-manager`** (patched for Device Tree), **`systemd-compat`**
(`systemctl`/`journalctl`/`systemd-run` answered with runit and elogind), native ARM64 **Decky Loader**
(Panel de Control, Colores) and **`lsfg-vk`**, Steam Deck-style **power button**, low-latency Remote Play
(Qualcomm Iris V4L2 hardware encoder/decoder), Xfce on Wayland (`mangowc`) with **`legion-desktop-controller`**
and native OSK, silent Plymouth boot (`Void B` → `Steam B`), and **`void-update`** tracking Void `aarch64`
packages, Armada kernel updates, FEX, Proton-CachyOS, InputPlumber, Decky, and runtime invariants.

> A personal setup, published as a reference: it reproduces **one** handheld, not a distribution. Private values
> (MACs, UUIDs, Wi-Fi name, Steam account id) are written as `@NAME@`; personal notes and the `mantenedor-void-arm`
> agent sources live in the private companion repository `isaac30503/void-retroid-pocket6-private`.

## Status on the Retroid Pocket 6 (SM8550)

Verified live on hardware (checks via `common/agent/audit-void-arm.sh`; milestones in [CHANGELOG.md](CHANGELOG.md)):

| Subsystem / Feature | Status | Notes |
|---|---|---|
| Base Void `aarch64` (glibc, runit, xbps) on microSD & internal UFS 3.1 (`sda18`/`sda20`) | ✓ | `sda1..sda17` (Android/Qualcomm) and `sdb..sdf` untouched; microSD kept as fallback |
| SM8550 kernel (`linux-sm8550-rp6` / Armada `7.4.0`), DTB (`retroidpocket,rp6`) & OpenABL fallback | ✓ | Updated via `rp6/boot/update-kernel-armada.sh` with automatic `void-rp6-fallback.conf` |
| Display (`DSI-1` 60/120 Hz + USB-C `DP-1`), backlight, Mesa Turnip Vulkan (`mesa-vulkan-freedreno`) | ✓ | Firefox on Wayland runs via Mesa Zink (`rp6/desktop/firefox-zink`) |
| Audio (`AYN-Odin2` ALSA UCM2, speakers, headphones, internal mic, WirePlumber priorities) | ✓ | `rp6-sound-udev-sync` handles stage-1→stage-2 `udevd` handoff on kernel `7.4.0+` |
| Wi-Fi 7 (`ath12k` WCN7850) & Bluetooth (`btqca`) | ✓ | Low-latency band ladder (`6 GHz` → `5 GHz`) and `power_save off` for Remote Play |
| Gamepad (`rsinput`), IMU (`QMI8658`), `InputPlumber` (`retroid_pocket6`) & `legion-desktop-controller` | ✓ | `keyboard` target kept for Volume Up (`gpio-keys`); 10 %–70 % thumbgrip calibration |
| Suspend (`deep`) & Steam Deck-style power button (`pmic_pwrkey`) | ✓ | UFS quirk `uic_cmd_timeout=3000`; `CLOCK_BOOTTIME` wake guard prevents re-suspend |
| Game Mode (`gamescope` DRM on `DSI-1`, `steamrtarm64`, `FEX-Emu` + HostThunks, `proton-cachyos-arm64`) | ✓ | Workaround: `PROTON_NO_NTSYNC=1` for 32-bit Unity deadlocks under FEX |
| Native `aarch64` `steamos-manager` (`v26.4.1`) | ✓ | Patched for Device Tree (`dt_compatible`); `battery_charge_limit` disabled pending ADSP firmware support |
| Native ARM64 Decky Loader (`v3.3.1`), Panel de Control, Colores & `lsfg-vk` | ✓ | Via `systemd-compat` (no `box64` needed; `/run/systemd` never created) |
| Remote Play Host hardware encoding (Qualcomm Iris V4L2) | ✓ | `/dev/video-enc0` and `/dev/video-dec0` symlinks via `99-qcom-iris-video.rules` |
| Desktop Mode (Xfce + `mangowc`, `xfce-quick-settings`, `swaybg` wallpaper watcher, `void-update-tray`) | ✓ | Passwordless switch via `switch-mode-root`; scenefx disabled, `toggleoverview` unbound |
| Game Mode Night Mode (color temperature under direct scanout) | ✗ | SM8550 `msm` direct scanout limitation documented in `docs/6-game-mode/3-game-mode-and-switch.md` |

## Start here

| | |
|---|---|
| **The documentation** | [docs/README.md](docs/README.md) — system layers (`1-platform` → `8-maintenance`), hardware baseline, microSD bring-up, UFS migration, Armada kernel updates, desktop, Game Mode, and maintenance |
| **Hardware & boot** | [docs/1-platform/1-hardware-rp6.md](docs/1-platform/1-hardware-rp6.md) · [2-boot-plymouth.md](docs/1-platform/2-boot-plymouth.md) · [3-ufs-migration.md](docs/1-platform/3-ufs-migration.md) · [4-kernel-armada.md](docs/1-platform/4-kernel-armada.md) |
| **Game Mode & ARM64 stack** | [docs/6-game-mode/1-fex-emu.md](docs/6-game-mode/1-fex-emu.md) · [2-steam-arm64.md](docs/6-game-mode/2-steam-arm64.md) · [3-game-mode-and-switch.md](docs/6-game-mode/3-game-mode-and-switch.md) · [4-power-parity-and-decky.md](docs/6-game-mode/4-power-parity-and-decky.md) |
| **Maintenance & updates** | [docs/8-maintenance/1-void-update.md](docs/8-maintenance/1-void-update.md) · `install/pieces.tsv` · `common/agent/audit-void-arm.sh` |
| **Licenses and credits** | [LICENSE](LICENSE) (MIT, this repository's own work) · [THIRD_PARTY.md](THIRD_PARTY.md) (external code, binaries, patches, licenses, and sources) |
| **Changes** | [CHANGELOG.md](CHANGELOG.md) |

## Layout

```
docs/       documentation by layers (1-platform … 8-maintenance)
rp6/        pieces specific to the Retroid Pocket 6 (boot, kernel updater, UFS migration, controllers,
            desktop, Game Mode, power button, Remote Play, steamos-manager patch & profile, storage, WirePlumber)
common/     pieces shared with the Void handheld setup (audit-void-arm, fish audio helpers, Decky ARM64,
            lsfg-vk ARM64, systemd-compat, void-update)
install/    piece inventory (pieces.tsv, enforced by verify.sh), pieces.py, staged install.sh,
            verify.sh, fetch-assets.sh, assets.tsv
tests/      automated tests (pieces.tsv integrity, void-update helpers, systemd-compat, fetch-assets):
            bash tests/run.sh
.github/    CI: install/verify.sh --ci and tests/run.sh on every push
lib/        common.sh (shared shell helpers)
LICENSES/   SPDX license texts for third-party components
```

Prebuilt redistributable binaries compiled for this setup (such as patched `aarch64` `steamos-manager`) are managed
through GitHub Releases rather than git: `install/fetch-assets.sh` downloads and verifies them against
`install/assets.tsv`. Proprietary Qualcomm/RP6 firmware blobs are **never** redistributed here (see
[THIRD_PARTY.md](THIRD_PARTY.md)).

## Quick start (on a freshly booted Void `aarch64` on RP6, as the user)

```bash
sudo xbps-install -S git
git clone https://github.com/isaac30503/void-retroid-pocket6 ~/src/void-retroid-pocket6
cd ~/src/void-retroid-pocket6
bash install/verify.sh --ci        # syntax, ShellCheck, pieces.tsv inventory, leak scan
bash install/install.sh --list     # list all 18 stages in order
bash install/install.sh --stage 10 # run an individual automated stage (or print manual doc)
```

## Origin and authorship

Started in December 2026 as an ARM64 sibling of
[`isaac30503/void-legion-go2`](https://github.com/isaac30503/void-legion-go2), preserving the same piece-inventory
discipline and strict separation from x86_64 recipes.

Most of the text, scripts, and agent tooling are written with **Antigravity** (`Gemini 4 Neon (Medium)`) working
under the author's direction; commits say so (`Assisted-by: Gemini 4 Neon (Medium)`). The goals, the choices,
hardware testing on the Retroid Pocket 6, and the final word on every change are the author's; the agent diagnoses
with read-only tools, proposes, writes, and documents. Everything not written here is credited in
[THIRD_PARTY.md](THIRD_PARTY.md).

## License

This repository's own work: [MIT](LICENSE). Third-party code, kernels, patches, and binaries keep their own
licenses ([THIRD_PARTY.md](THIRD_PARTY.md), texts in [LICENSES/](LICENSES/)).
