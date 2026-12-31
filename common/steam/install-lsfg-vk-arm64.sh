#!/bin/sh
# install-lsfg-vk-arm64.sh — installs the native aarch64 lsfg-vk Vulkan implicit layer in $HOME
# for use with Panel de Control (without installing the deprecated Decky LSFG-VK plugin).
# Usage: sh common/steam/install-lsfg-vk-arm64.sh [--remove]
set -eu
R=$(dirname "$(readlink -f "$0")"); until [ -f "$R/lib/common.sh" ] || [ "$R" = / ]; do R=$(dirname "$R"); done
. "$R/lib/common.sh"

VER="v0.12.8"
LIB="$HOME/.local/lib/liblsfg-vk.so"
VERFILE="$HOME/.local/lib/liblsfg-vk.version"
JSON="$HOME/.local/share/vulkan/implicit_layer.d/VkLayer_LS_frame_generation.json"
URL="https://github.com/xXJSONDeruloXx/decky-lsfg-vk/releases/download/${VER}/Decky.LSFG-VK.zip"

if is_remove "${1:-}"; then
    rm -f "$LIB" "$VERFILE" "$JSON"
    t "removed native ARM64 lsfg-vk layer"
    exit 0
fi

mkdir -p "${LIB%/*}" "${JSON%/*}"
TMP=$(mktemp /tmp/decky-lsfg-vk.XXXXXX.zip)
trap 'rm -f "$TMP"' EXIT
curl -fsSL "$URL" -o "$TMP"
python3 - "$TMP" "$LIB" "$JSON" <<'PY'
import io, json, os, sys, zipfile
zip_path, lib_path, json_path = sys.argv[1:4]
with zipfile.ZipFile(zip_path) as z:
    with open(lib_path + ".tmp", "wb") as f:
        f.write(z.read("Decky LSFG-VK/bin/liblsfg-vk-arm64.so"))
    os.chmod(lib_path + ".tmp", 0o755)
    os.replace(lib_path + ".tmp", lib_path)
    with zipfile.ZipFile(io.BytesIO(z.read("Decky LSFG-VK/bin/lsfg-vk_noui.zip"))) as nz:
        j = json.loads(nz.read("share/vulkan/implicit_layer.d/VkLayer_LS_frame_generation.json").decode())
    j["layer"]["library_path"] = "../../../lib/liblsfg-vk.so"
    with open(json_path + ".tmp", "w", encoding="utf-8") as f:
        json.dump(j, f, indent=2)
        f.write("\n")
    os.replace(json_path + ".tmp", json_path)
PY
printf '%s\n' "$VER" > "$VERFILE.tmp" && mv "$VERFILE.tmp" "$VERFILE"
t "installed native ARM64 lsfg-vk layer (%s, %s)" "$LIB" "$VER"
