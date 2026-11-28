#!/usr/bin/env bash
#
# Renders app-icon.svg into the ten PNG sizes of the app's AppIcon set. Needs rsvg-convert (brew install librsvg).
#
# Usage: scripts/app-icon/render.sh

set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
set_dir="${here}/../../app/SidebarIcons/Assets.xcassets/AppIcon.appiconset"

command -v rsvg-convert >/dev/null || { echo "Error: rsvg-convert not found (brew install librsvg)" >&2; exit 1; }

for base in 16 32 128 256 512; do
    rsvg-convert -w "$base" -h "$base" "${here}/app-icon.svg" -o "${set_dir}/icon_${base}x${base}.png"
    rsvg-convert -w "$((base * 2))" -h "$((base * 2))" "${here}/app-icon.svg" -o "${set_dir}/icon_${base}x${base}@2x.png"
done
echo "Rendered 10 icons into ${set_dir}"
