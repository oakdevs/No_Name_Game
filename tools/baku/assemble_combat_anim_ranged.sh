#!/usr/bin/env bash
# Assemble the ranged combat-animation flipbook strips from the 320x320 RGBA
# frames rendered by tools/baku/render_combat_anim_ranged.js.
#
# Usage (from anywhere, after the Baku render script has completed):
#   bash tools/baku/assemble_combat_anim_ranged.sh
#
# Outputs:
#   assets/animations/combat/bow_release.png   2560x320 RGBA (8 x 320x320)
#   assets/animations/combat/cast.png          2560x320 RGBA (8 x 320x320)
#   /tmp/baku_qa/preview_anim_ranged.png       2560x720 dark-background preview
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SRC_DIR="/tmp/baku_canim_ranged"
OUT_DIR="${REPO_ROOT}/assets/animations/combat"
QA_DIR="/tmp/baku_qa"
mkdir -p "${OUT_DIR}" "${QA_DIR}"

for style in bow_release cast; do
  for i in 0 1 2 3 4 5 6 7; do
    if [[ ! -f "${SRC_DIR}/${style}_${i}.png" ]]; then
      echo "missing frame: ${SRC_DIR}/${style}_${i}.png (run tools/baku/render_combat_anim_ranged.js first)" >&2
      exit 1
    fi
  done
  magick \
    "${SRC_DIR}/${style}_0.png" "${SRC_DIR}/${style}_1.png" \
    "${SRC_DIR}/${style}_2.png" "${SRC_DIR}/${style}_3.png" \
    "${SRC_DIR}/${style}_4.png" "${SRC_DIR}/${style}_5.png" \
    "${SRC_DIR}/${style}_6.png" "${SRC_DIR}/${style}_7.png" \
    +append "${OUT_DIR}/${style}.png"
done

# Dark-background preview (8-bit RGB): both strips stacked with padding.
magick -size 2560x720 "xc:#141a28" -depth 8 \
  "${OUT_DIR}/bow_release.png" -geometry +0+28 -composite \
  "${OUT_DIR}/cast.png" -geometry +0+372 -composite \
  "PNG24:${QA_DIR}/preview_anim_ranged.png"

identify "${OUT_DIR}/bow_release.png" "${OUT_DIR}/cast.png" "${QA_DIR}/preview_anim_ranged.png"

# Per-cell sanity: content alpha bbox (format: WxH+X+Y) must stay >= 4px from cell edges.
for style in bow_release cast; do
  for i in 0 1 2 3 4 5 6 7; do
    bbox="$(magick "${SRC_DIR}/${style}_${i}.png" -alpha extract -threshold 2% -format '%@' info:)"
    echo "${style} frame ${i}: content bbox ${bbox}"
  done
done
