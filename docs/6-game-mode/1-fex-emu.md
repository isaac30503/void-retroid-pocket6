# Phase 4A — `FEX-Emu` (`FEX-2612`), Native HostThunks and `/usr/share/guestos/fex-mesa`

Verified live on `retroid-void` (2026-12-30, Void Linux `aarch64`, kernel `7.2.6`, `Mesa 26.2.8`, `glibc 2.41`,
`clang 21.1.8`).

## 1. Build Dependencies (Official Void `aarch64`)

```bash
sudo xbps-install cmake ninja clang lld llvm clang21-devel llvm21-devel python3 pkg-config \
  MesaLib-devel Vulkan-Headers vulkan-loader-devel libdrm-devel alsa-lib-devel wayland-devel \
  libglvnd-devel libepoxy-devel libX11-devel libxcb-devel libXrandr-devel libXrender-devel \
  nasm squashfs-tools squashfuse-devel fuse3 fuse3-devel erofs-utils ccache \
  openssl-devel zlib-devel libzstd-devel libxml2-devel libedit-devel
```

## 2. Native `aarch64` Build (`FEX-2612` + 10 HostThunks)

Clone shallowly into `~/src/FEX` and compile in `/tmp/fex-build` (`tmpfs`, ~2 min 17 s for core + ~30 s for
HostThunks):

```bash
git clone --depth 1 --branch FEX-2612 --recurse-submodules --shallow-submodules -j 4 \
  https://github.com/FEX-Emu/FEX.git ~/src/FEX

mkdir -p /tmp/fex-build && cd /tmp/fex-build
CC=clang CXX=clang++ cmake -G Ninja ~/src/FEX \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DCMAKE_BUILD_TYPE=Release \
  -DUSE_LINKER=lld \
  -DENABLE_LTO=False \
  -DBUILD_TESTING=False \
  -DBUILD_THUNKS=True \
  -DENABLE_CLANG_THUNKS=True \
  -DBUILD_FEXCONFIG=False \
  -DTUNE_CPU=cortex-a78 \
  -DENABLE_ASSERTIONS=False \
  -DClang_DIR=/usr/lib/llvm/21/lib/cmake/clang \
  -DLLVM_DIR=/usr/lib/llvm/21/lib/cmake/llvm

# Core binaries + libFEXCore.so
ninja -j 6 FEX FEXServer FEXBash FEXRootFSFetcher FEXGetConfig FEXOfflineCompiler FEXpidof

# HostThunks (pass Void C++ and clang resource-dir includes for libclang-cpp thunkgen)
CXX_VER=$(ls /usr/include/c++ | sort -V | tail -n 1)
CLANG_RES=$(clang -print-resource-dir)
CPLUS_INCLUDE_PATH="/usr/include/c++/${CXX_VER}:/usr/include/c++/${CXX_VER}/aarch64-linux-gnu:${CLANG_RES}/include" \
C_INCLUDE_PATH="${CLANG_RES}/include" \
ninja -j 6 thunkgen \
  vulkan-host-64 vulkan-host-32 \
  GL-host-64 GL-host-32 \
  EGL-host-64 EGL-host-32 \
  drm-host-64 asound-host-64 \
  cuda-host-64 cuda-host-32
```

Install targets (with `/etc/rc.local.bak` backup and ABI stamp `/usr/lib/fex-emu/HostThunks/.mesa-version`):
- Binaries in `/usr/bin/{FEX,FEXServer,FEXBash,FEXRootFSFetcher,FEXGetConfig,FEXOfflineCompiler,FEXpidof}` plus
  compatibility symlinks `FEXInterpreter` and `FEXLoader` -> `FEX`.
- `/usr/lib/libFEXCore.so`.
- 10 HostThunks in `/usr/lib/fex-emu/HostThunks/` (64-bit: `vulkan`, `GL`, `EGL`, `drm`, `asound`, `cuda`) and
  `/usr/lib/fex-emu/HostThunks_32/` (32-bit: `vulkan`, `GL`, `EGL`, `cuda`).
- `ThunksDB.json` and `AppConfig/*.json` in `/usr/share/fex-emu/`.
- `/etc/binfmt.d/FEX-x86.conf` and `/etc/binfmt.d/FEX-x86_64.conf`, loaded on boot via `/etc/rc.local`
  (`modprobe binfmt_misc`, mount `/proc/sys/fs/binfmt_misc`, register both — **never register `box64` globally**).

## 3. Immutable Read-Only x86 RootFS (`/usr/share/guestos/fex-mesa`)

Download the official FEX SquashFS image (`Fedora_44.sqsh`, `2026-08-11`, `812 MiB`, `zstd`, from
`https://rootfs.fex-emu.gg/RootFS_links.json`), install it at `/usr/share/guestos/fex-rootfs.sqsh`, and mount it
read-only directly via the kernel's built-in `CONFIG_SQUASHFS=y` in `/etc/fstab` (keeping `/etc/fstab.bak`):

```text
/usr/share/guestos/fex-rootfs.sqsh	/usr/share/guestos/fex-mesa	squashfs	ro,loop,nofail	0	0
```

Configure `/usr/share/fex-emu/Config.json`:

```json
{
  "Config": {
    "RootFS": "/usr/share/guestos/fex-mesa"
  }
}
```

## Check (Verified Live 2026-12-30)

- `FEXGetConfig --version`: `FEX-2612`
- `FEXGetConfig --current-rootfs`: `/usr/share/guestos/fex-mesa`
- `findmnt /usr/share/guestos/fex-mesa`: `/dev/loop0 squashfs ro,relatime,errors=continue`
- `/proc/sys/fs/binfmt_misc/FEX-x86` and `FEX-x86_64`: `enabled`, `interpreter /usr/bin/FEX`, `flags: POCF`.
- Direct `x86_64` execution via `binfmt_misc`:
  - `/usr/share/guestos/fex-mesa/usr/bin/uname -a` ->
    `Linux retroid-void 6.11.0 #FEX-2612 SMP Dec 30 2026 01:55:24 x86_64 GNU/Linux`
  - `/usr/share/guestos/fex-mesa/usr/bin/vulkaninfo --summary` ->
    `GPU0: Turnip Adreno (TM) 740` (`turnip Mesa driver`, `Mesa 26.2.0`, `apiVersion = 1.4.354`, plus
    `VK_LAYER_MANGOHUD_overlay_x86` and `VK_LAYER_MANGOHUD_overlay_x86_64`).

## Troubleshooting

- **CMake `ClangConfig.cmake` not found:**
  - *Cause:* Void installs LLVM/Clang 21 CMake configs under `/usr/lib/llvm/21/lib/cmake/{clang,llvm}`.
  - *Fix:* Pass `-DClang_DIR=/usr/lib/llvm/21/lib/cmake/clang -DLLVM_DIR=/usr/lib/llvm/21/lib/cmake/llvm`.
- **`thunkgen` fails with `'type_traits' file not found`:**
  - *Cause:* `libclang-cpp` in Void does not auto-detect GCC's `libstdc++` headers when invoked as a ClangTool.
  - *Fix:* Export `CPLUS_INCLUDE_PATH` with `/usr/include/c++/<ver>`, `/usr/include/c++/<ver>/aarch64-linux-gnu`, and
    `$(clang -print-resource-dir)/include`.
- **`libwayland-client-host` fails in `thunkgen` on `glibc 2.41`:**
  - *Cause:* `<wayland-util.h>` includes `<math.h>` -> `aarch64` `<bits/math-vector.h>` (`__SVFloat32_t` SVE types)
    while `thunkgen` parses for an x86 target.
  - *Impact:* None for Vulkan/GL/EGL/DRM/ALSA/Steam/Proton; build the other 10 HostThunks explicitly.
- **Mesa ABI coupling:** rebuild HostThunks whenever Void updates `mesa-vulkan-freedreno` minor version (tracked via
  `/usr/lib/fex-emu/HostThunks/.mesa-version`).
