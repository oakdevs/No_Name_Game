#!/usr/bin/env bash
# Assemble the specialized crit "claw" combat-animation flipbook strip from the
# per-frame renders produced by tools/baku/render_combat_anim_crit_claw.js, and
# build a dark-background preview image for QA.
#
# Run (after rendering the frames with Baku; see render_combat_anim_crit_claw.js):
#   bash tools/baku/assemble_combat_anim_crit_claw.sh
#
# Outputs:
#   assets/animations/combat/crit_claw.png      (2560x320 RGBA strip, 8 x 320x320 cells)
#   /tmp/baku_qa/preview_anim_crit_claw.png     (dark-backdrop preview: half-scale strip +
#                                                zoomed frames 3/4/5)
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SRC_DIR="/tmp/baku_canim_crit_claw"
OUT_DIR="${REPO_ROOT}/assets/animations/combat"
QA_DIR="/tmp/baku_qa"

mkdir -p "${OUT_DIR}" "${QA_DIR}"

FRAMES=()
for I in 0 1 2 3 4 5 6 7; do
  F="${SRC_DIR}/crit_claw_${I}.png"
  if [[ ! -f "${F}" ]]; then
    echo "Missing frame: ${F}" >&2
    echo "Run tools/baku/render_combat_anim_crit_claw.js first." >&2
    exit 1
  fi
  FRAMES+=("${F}")
done

magick "${FRAMES[@]}" +append -define png:color-type=6 "${OUT_DIR}/crit_claw.png"

# Dark-background preview: half-scale 8-frame strip on top, frames 3/4/5 at 4/3 scale below.
magick -size 1320x660 gradient:'#1b2434'-'#0a0e15' \
  \( "${OUT_DIR}/crit_claw.png" -resize 50% \) -geometry +20+18 -composite \
  \( "${SRC_DIR}/crit_claw_3.png" -resize 133.333% \) -geometry +14+198 -composite \
  \( "${SRC_DIR}/crit_claw_4.png" -resize 133.333% \) -geometry +441+198 -composite \
  \( "${SRC_DIR}/crit_claw_5.png" -resize 133.333% \) -geometry +868+198 -composite \
  -depth 8 -define png:color-type=2 "${QA_DIR}/preview_anim_crit_claw.png"

identify "${OUT_DIR}/crit_claw.png" "${QA_DIR}/preview_anim_crit_claw.png"
