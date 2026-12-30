# Documentation layers (`void-retroid-pocket6`)

1. `1-platform/` — Hardware reference (Retroid Pocket 6 / SM8550), UEFI/ABL boot chain, microSD layout.
2. `2-base-system/` — Void `aarch64` glibc base, `runit`, `systemd-compat`, network, SSH.
3. `3-hardware-support/` — `linux-sm8550-rp6` kernel, DTB, Qualcomm firmwares, ALSA UCM2, suspend quirks, `InputPlumber`.
4. `4-sessions/` — Display manager / autologin, `cambiar-modo-root`.
5. `5-desktop/` — Xfce + `mangowc` (without scenefx / `toggleoverview`).
6. `6-game-mode/` — `gamescope` (`DSI-1`), `steam-arm64`, `FEX-Emu`, `proton-cachyos-arm64`, `steamos-manager`, `MangoHud`.
7. `7-apps/` — Native ARM64 emulators, Decky Loader (isolated `box64` if needed).
8. `8-maintenance/` — `pieces.tsv`, `verify.sh`, `void-update`, `audit-void-arm.sh`, `mantenedor-void-arm`.
