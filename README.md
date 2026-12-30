# void-retroid-pocket6

SteamOS-like **Void Linux (`aarch64`, glibc, runit)** setup and reproducible recipe for the
**Retroid Pocket 6** (Qualcomm SM8550 / Adreno 740).

Sibling architecture of [`isaac30503/void-legion-go2`](https://github.com/isaac30503/void-legion-go2), kept strictly
separate from x86_64 recipes:

- **Base:** Void Linux `aarch64` (glibc, `runit`, `xbps`), microSD-first testing without touching internal UFS.
- **Kernel & Hardware (`rp6/`):** SM8550 kernel (`linux-sm8550-rp6`, held in `xbps`), `retroidpocket,rp6` DTB,
  Qualcomm SM8550/RP6 firmware, ALSA UCM2, UFS suspend quirks (`uic_cmd_timeout=3000`).
- **Graphics & Game Mode:** official Void `mesa-vulkan-freedreno` (Turnip) + `gamescope` (DRM over `DSI-1`) +
  `MangoHud`, `InputPlumber` (`retroid_pocket6`), `steamos-manager`, and native ARM64 Steam (`steamrtarm64`) +
  `FEX-Emu` + `proton-cachyos-arm64`.
- **Desktop Mode:** Xfce with `mangowc`, passwordless mode switch (`cambiar-modo-root`).
- **Maintenance:** strict piece inventory (`install/pieces.tsv`), automated integrity checks (`install/verify.sh`),
  and a dedicated ARM maintenance agent (`mantenedor-void-arm`).

Personal values, physical setup notes, and the `mantenedor-void-arm` agent sources live in the private companion
repository `isaac30503/void-retroid-pocket6-private`.
