#!/usr/bin/env bash
# Assemble the "heavy" and "claw" combat-animation flipbook strips from the
# per-frame renders produced by tools/baku/render_combat_anim_beasts.js, and
# build a dark-background preview sheet for QA.
#
# Run (after rendering the frames with Baku; see render_combat_anim_beasts.js):
#   tools/baku/assemble_combat_anim_beasts.sh
#
# Outputs:
#   assets/animations/combat/heavy.png  (2560x320 RGBA strip, 8 x 320x320 cells)
#   assets/animations/combat/claw.png   (2560x320 RGBA strip, 8 x 320x320 cells)
#   /tmp/baku_qa/preview_anim_beasts.png (both strips over a dark slate backdrop)
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SRC_DIR="/tmp/baku_canim_beasts"
OUT_DIR="${REPO_ROOT}/assets/animations/combat"
QA_DIR="/tmp/baku_qa"

mkdir -p "${OUT_DIR}" "${QA_DIR}"

for STYLE in heavy claw; do
  FRAMES=()
  for I in 0 1 2 3 4 5 6 7; do
    F="${SRC_DIR}/${STYLE}_${I}.png"
    if [[ ! -f "${F}" ]]; then
      echo "Missing frame: ${F}" >&2
      echo "Run tools/baku/render_combat_anim_beasts.js first." >&2
      exit 1
    fi
    FRAMES+=("${F}")
  done
  magick "${FRAMES[@]}" +append -define png:color-type=6 "${OUT_DIR}/${STYLE}.png"
done

# Dark-background preview (half-scale strips stacked vertically, 8 cells wide each)
magick -size 1300x404 gradient:'#1b2434'-'#0b0f16' \
  \( "${OUT_DIR}/heavy.png" -resize 50% \) -geometry +10+18 -composite \
  \( "${OUT_DIR}/claw.png" -resize 50% \) -geometry +10+214 -composite \
  -depth 8 -define png:color-type=2 "${QA_DIR}/preview_anim_beasts.png"

identify "${OUT_DIR}/heavy.png" "${OUT_DIR}/claw.png" "${QA_DIR}/preview_anim_beasts.png"
