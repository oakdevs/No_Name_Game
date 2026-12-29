#!/usr/bin/env bash
# Assemble the CRIT "heavy" combat-animation flipbook strip from the per-frame
# renders produced by tools/baku/render_combat_anim_crit_heavy.js, build a
# dark-background QA preview, and verify the locked strip contract.
#
# Run (after rendering the frames with Baku in session ds-baku-crit-heavy):
#   bash tools/baku/assemble_combat_anim_crit_heavy.sh
#
# Outputs:
#   assets/animations/combat/crit_heavy.png      (2560x320 RGBA strip, 8 x 320x320 cells)
#   /tmp/baku_qa/preview_anim_crit_heavy.png     (4x2 full-res frames over dark slate)
#
# Checks (fails non-zero on violation):
#   - strip is 2560x320, 8-bit sRGBA
#   - every 320x320 cell has opaque content, >= 6 px transparent margin on all
#     four sides, and transparent corners / seams
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SRC_DIR="/tmp/baku_canim_crit_heavy"
OUT_DIR="${REPO_ROOT}/assets/animations/combat"
QA_DIR="/tmp/baku_qa"
TYPE="crit_heavy"
OUT="${OUT_DIR}/${TYPE}.png"
PREVIEW="${QA_DIR}/preview_anim_${TYPE}.png"

mkdir -p "${OUT_DIR}" "${QA_DIR}"

FRAMES=()
for I in 0 1 2 3 4 5 6 7; do
  F="${SRC_DIR}/${TYPE}_${I}.png"
  if [[ ! -f "${F}" ]]; then
    echo "Missing frame: ${F}" >&2
    echo "Run tools/baku/render_combat_anim_crit_heavy.js first." >&2
    exit 1
  fi
  FRAMES+=("${F}")
done

# ---- assemble strip -------------------------------------------------------
magick "${FRAMES[@]}" +append -define png:color-type=6 "${OUT}"

# ---- dark-background QA preview (4 cols x 2 rows, full-res frames) --------
magick -size 1330x670 gradient:'#1b2434'-'#0b0f16' \
  \( "${FRAMES[0]}" \) -geometry +10+10 -composite \
  \( "${FRAMES[1]}" \) -geometry +340+10 -composite \
  \( "${FRAMES[2]}" \) -geometry +670+10 -composite \
  \( "${FRAMES[3]}" \) -geometry +1000+10 -composite \
  \( "${FRAMES[4]}" \) -geometry +10+340 -composite \
  \( "${FRAMES[5]}" \) -geometry +340+340 -composite \
  \( "${FRAMES[6]}" \) -geometry +670+340 -composite \
  \( "${FRAMES[7]}" \) -geometry +1000+340 -composite \
  -depth 8 -define png:color-type=2 "${PREVIEW}"

identify "${OUT}"

# ---- contract verification ------------------------------------------------
IDENT="$(identify -format '%wx%h %[channels] %z-bit' "${OUT}")"
echo "strip: ${IDENT}"
if [[ "${IDENT}" != 2560x320\ *srgba*\ 8-bit* && "${IDENT}" != 2560x320\ *rgba*\ 8-bit* ]]; then
  echo "FAIL: unexpected strip format: ${IDENT}" >&2
  exit 1
fi

FAIL=0
for I in 0 1 2 3 4 5 6 7; do
  CELL="${SRC_DIR}/_cell_check_${I}.png"
  magick "${OUT}" -crop "320x320+$((I * 320))+0" +repage "${CELL}"
  # trim box of alpha > 1%
  BOX="$(magick "${CELL}" -alpha extract -threshold 1% -format '%@' info:)"
  W="${BOX%%x*}"; REST="${BOX#*x}"; H="${REST%%+*}"; REST="${REST#*+}"; X="${REST%%+*}"; Y="${REST#*+}"
  RIGHT=$((320 - X - W)); BOTTOM=$((320 - Y - H))
  # opaque content pixels (alpha > 50%)
  PORC="$(magick "${CELL}" -alpha extract -threshold 50% -format '%[fx:mean*100]' info:)"
  CORNERS="$(magick "${CELL}" -format '%[fx:p{0,0}.a] %[fx:p{319,0}.a] %[fx:p{0,319}.a] %[fx:p{319,319}.a]' info:)"
  STATUS="ok"
  if (( X < 6 || Y < 6 || RIGHT < 6 || BOTTOM < 6 )); then STATUS="MARGIN_FAIL"; FAIL=1; fi
  if [[ "${CORNERS}" != "0 0 0 0" ]]; then STATUS="${STATUS},CORNER_FAIL"; FAIL=1; fi
  echo "cell ${I}: bbox ${W}x${H}+${X}+${Y} margins L${X} T${Y} R${RIGHT} B${BOTTOM} opaque=${PORC}% corners=[${CORNERS}] ${STATUS}"
  rm -f "${CELL}"
done

if (( FAIL != 0 )); then
  echo "FAIL: strip contract violation(s) above" >&2
  exit 1
fi
echo "OK: ${OUT} + ${PREVIEW}"
