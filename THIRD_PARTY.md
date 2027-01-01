# Third-party code, binaries, and credits

This repository's own work (scripts, recipes, documentation, configuration) is under the **MIT License**
([`LICENSE`](LICENSE)). **Everything listed here is not ours**: it keeps its authors, its copyright, and its own
license, with SPDX texts in [`LICENSES/`](LICENSES/). Patches written here for an upstream project are offered
under **that project's license**.

## Our patches to upstream projects

| Patch | Project | License |
|---|---|---|
| `rp6/steamos-manager/0001-rp6-device-tree-and-battery.patch` | `steamos-manager` (Collabora, Valve, Igalia) | `MIT` — [`MIT.txt`](LICENSES/MIT.txt) |

## Binaries of the GitHub Release

`install/fetch-assets.sh` downloads these prebuilt `aarch64` archives from GitHub Releases and verifies their
`sha256` against [`install/assets.tsv`](install/assets.tsv). None of them contain proprietary Qualcomm/RP6 firmware
blobs.

| Binary (Release asset) | What | Authors | License | Source |
|---|---|---|---|---|
| `steamos-manager-v26.4.1-rp6-arm64.tar.gz` | Native `aarch64` `steamos-manager` `v26.4.1` + RP6 Device Tree patch & `retroid-pocket-6.toml` | Collabora Ltd., Valve Software, Igalia S.L. | `MIT` — [`MIT.txt`](LICENSES/MIT.txt) | `gitlab.steamos.cloud/holo/steamos-manager` (`v26.4.1`) + `rp6/steamos-manager/0001-rp6-device-tree-and-battery.patch` + `build-steamos-manager.sh` |
| `fex-emu-2612-rp6-arm64.tar.gz` | Native `aarch64` `FEX-2612` (`FEX*`, `libFEXCore.so`, 64-bit & 32-bit `HostThunks` built against `mesa-vulkan-freedreno-26.2.8_2`, `Config.json`, `ThunksDB.json`) | FEX-Emu contributors | `MIT` — [`MIT.txt`](LICENSES/MIT.txt) | `github.com/FEX-Emu/FEX` (`FEX-2612`) |
| `xfce-quick-settings-rp6-arm64.tar.gz` | Native `aarch64` `libquicksettings.so` + `quick-settings.desktop` Xfce panel plugin | This repository / `void-legion-go2` | `MIT` — [`MIT.txt`](LICENSES/MIT.txt) | `void-legion-go2` (`common/xfce-wayland/quick-settings/`) |

## External components referenced, installed, or built by this recipe

None of the upstream binaries or proprietary blobs below are committed to git. Redistributable binaries compiled
for this setup are tracked via GitHub Releases (`install/assets.tsv` + `install/fetch-assets.sh`); everything else
is installed from Void Linux's official `aarch64` repositories or pulled directly from its upstream release.

| Component | How it is obtained | Authors / Upstream | License |
|---|---|---|---|
| **Armada SM8550 Linux kernel** (`linux-sm8550-rp6`, DTB `qcs8550-retroidpocket-rp6.dtb`) | Pulled directly from Armada OS OCI registry (`ghcr.io/armada-os/armada/pkg/kernel`) by `rp6/boot/update-kernel-armada.sh` | Linux kernel developers & Armada OS contributors (`github.com/armada-os/armada`) | `GPL-2.0-only` — [`GPL-2.0-only.txt`](LICENSES/GPL-2.0-only.txt) |
| **Qualcomm SM8550 / RP6 firmware blobs** (`a740_*`, `adsp.*`, `cdsp.*`, `AYN-Odin2-tplg.bin`, `aw883xx_acf.bin`, `WCN7850`, `btqca`) | **Not redistributed in git or GitHub Releases.** Obtained from the handheld / upstream `linux-firmware` / Armada packages | Qualcomm Technologies, Inc., Retroid / AYN, `linux-firmware` contributors | Proprietary / vendor firmware terms |
| **ALSA UCM2 profiles** (`AYN/Odin2`) | Companion profiles synced by `rp6/boot/update-kernel-armada.sh` / `alsa-ucm-conf` | ALSA & Armada OS / AYN Odin 2 contributors | `BSD-3-Clause` / `GPL-2.0-or-later` (upstream `alsa-ucm-conf` / Armada) |
| **`steamos-manager` (`v26.4.1`, `aarch64`)** | Built from source via `rp6/steamos-manager/build-steamos-manager.sh` (+ our Device Tree patch) or fetched via GitHub Release (`install/fetch-assets.sh`) | Collabora Ltd., Valve Software, Igalia S.L. (`gitlab.steamos.cloud/holo/steamos-manager`) | `MIT` — [`MIT.txt`](LICENSES/MIT.txt) |
| **`InputPlumber`** (`aarch64` + `50-retroid_pocket6.yaml`) | Official upstream `aarch64` release from `github.com/ShadowBlip/InputPlumber` | ShadowBlip contributors | `GPL-3.0-only` — [`GPL-3.0-only.txt`](LICENSES/GPL-3.0-only.txt) |
| **`FEX-Emu`** + HostThunks + `fex-mesa` RootFS | Upstream `github.com/FEX-Emu/FEX` (`aarch64`) & FEX RootFS | FEX-Emu contributors | `MIT` — [`MIT.txt`](LICENSES/MIT.txt) |
| **`Proton-CachyOS` (`arm64` / SLR)** | Official upstream releases (`github.com/CachyOS/proton-cachyos`) | CachyOS, Valve (Proton), Wine contributors | `LGPL-2.1-or-later` / `MIT` / `BSD` (per component) — [`LGPL-2.1-or-later.txt`](LICENSES/LGPL-2.1-or-later.txt) |
| **`Armada Proton` (`arm64`, FEX-patched)** | Official upstream releases (`github.com/armada-os/armada-proton`) via `void-update --install-armada-proton` | Armada OS, Valve (Proton), FEX-Emu, Wine contributors | `LGPL-2.1-or-later` / `MIT` / `BSD` (per component) — [`LGPL-2.1-or-later.txt`](LICENSES/LGPL-2.1-or-later.txt) |
| **Steam (`steamrtarm64`)** | Official Valve ARM64 Steam Runtime / client | Valve Corporation | Proprietary (Valve Steam Subscriber Agreement) |
| **Decky Loader (`PluginLoader-arm64`)** | Downloaded directly from `github.com/SteamDeckHomebrew/decky-loader` by `common/steam/install-decky-arm64.sh` | SteamDeckHomebrew contributors | `GPL-3.0-only` — [`GPL-3.0-only.txt`](LICENSES/GPL-3.0-only.txt) |
| **`lsfg-vk` (`liblsfg-vk-arm64.so`)** | Downloaded directly from `github.com/xXJSONDeruloXx/decky-lsfg-vk` by `common/steam/install-lsfg-vk-arm64.sh` | PancakeTAS / `lsfg-vk` & `decky-lsfg-vk` contributors | `MIT` — [`MIT.txt`](LICENSES/MIT.txt) |
| **Mesa Turnip (`mesa-vulkan-freedreno`), `gamescope`, `MangoHud`, `xfce4`, `mangowc`, `PipeWire`, `WirePlumber`** | Installed from official Void Linux `aarch64` repositories (`xbps`) | Respective upstream projects | `MIT` / `BSD-2-Clause` / `GPL-2.0-or-later` / `LGPL-2.1-or-later` — [`BSD-2-Clause.txt`](LICENSES/BSD-2-Clause.txt), [`GPL-2.0-or-later.txt`](LICENSES/GPL-2.0-or-later.txt) |

## Inspired by (no code taken)

- **`void-legion-go2`** (`isaac30503/void-legion-go2`): sibling x86_64 repository sharing the piece-inventory
  architecture (`pieces.tsv`, `verify.sh`), `systemd-compat`, `void-update`, `power-button`, and
  `legion-desktop-controller`.
- **`cachy-update` / `arch-update`** (CachyOS / Antiz96) and **Omarchy** (David Heinemeier Hansson & contributors):
  design inspiration for `void-update`'s workflow and terminal UX; implemented from scratch for `xbps` and `runit`.
- **SteamOS** (Valve): Game Mode session layout, `steamos-session-select`, and power-button behavior reproduced
  with our own scripts. Steam and its logo are trademarks of Valve Corporation.
