#!/usr/bin/env bash
# Screenshots of the menu screens (tools/screenshot.gd) on Linux without a monitor (Xvfb + software Vulkan).
# Usage: tools/screenshot.sh [output folder] [language pl|en] [fight|loot|gather|dev|enchanter|enchants]   (default: build/screenshots, pl; all shots)
set -euo pipefail
project="$(cd "$(dirname "$0")/.." && pwd)"
out="$(realpath -m "${1:-$project/build/screenshots}")"
mkdir -p "$out"
[[ -f /opt/lavapipe/lvp_icd.json ]] && export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
xvfb-run -a -s "-screen 0 1280x720x24" godot --path "$project" --resolution 1280x720 \
    -s res://tools/screenshot.gd -- "$out" "${2:-pl}" ${3:-} 2>&1 | grep -E "saved|ERROR" || true
