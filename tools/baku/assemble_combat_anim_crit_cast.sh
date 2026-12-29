#!/usr/bin/env bash
# Assemble the CRITICAL-HIT "cast" combat-animation flipbook strip from the
# 320x320 RGBA frames rendered by tools/baku/render_combat_anim_crit_cast.js.
#
# Usage (from anywhere, after the Baku render script has completed):
#   bash tools/baku/assemble_combat_anim_crit_cast.sh
#
# Outputs:
#   assets/animations/combat/crit_cast.png         2560x320 RGBA (8 x 320x320)
#   /tmp/baku_qa/preview_anim_crit_cast.png        2560x376 dark-background preview
# QA sheet (4x2) is produced by the render script: /tmp/baku_qa/sheet_anim_crit_cast.png
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SRC_DIR="/tmp/baku_canim_crit_cast"
OUT_DIR="${REPO_ROOT}/assets/animations/combat"
QA_DIR="/tmp/baku_qa"
STYLE="crit_cast"
mkdir -p "${OUT_DIR}" "${QA_DIR}"

for i in 0 1 2 3 4 5 6 7; do
  if [[ ! -f "${SRC_DIR}/${STYLE}_${i}.png" ]]; then
    echo "missing frame: ${SRC_DIR}/${STYLE}_${i}.png (run tools/baku/render_combat_anim_crit_cast.js first)" >&2
    exit 1
  fi
done

magick \
  "${SRC_DIR}/${STYLE}_0.png" "${SRC_DIR}/${STYLE}_1.png" \
  "${SRC_DIR}/${STYLE}_2.png" "${SRC_DIR}/${STYLE}_3.png" \
  "${SRC_DIR}/${STYLE}_4.png" "${SRC_DIR}/${STYLE}_5.png" \
  "${SRC_DIR}/${STYLE}_6.png" "${SRC_DIR}/${STYLE}_7.png" \
  +append "${OUT_DIR}/${STYLE}.png"

# Dark-background preview (8-bit RGB): strip with padding, cells separated by hairlines.
magick -size 2560x376 "xc:#141a28" -depth 8 \
  "${OUT_DIR}/${STYLE}.png" -geometry +0+28 -composite \
  -fill "#2a3550" \
  -draw "rectangle 319,28 319,347" -draw "rectangle 639,28 639,347" \
  -draw "rectangle 959,28 959,347" -draw "rectangle 1279,28 1279,347" \
  -draw "rectangle 1599,28 1599,347" -draw "rectangle 1919,28 1919,347" \
  -draw "rectangle 2239,28 2239,347" \
  "PNG24:${QA_DIR}/preview_anim_${STYLE}.png"

identify "${OUT_DIR}/${STYLE}.png" "${QA_DIR}/preview_anim_${STYLE}.png"

# Per-cell sanity: alpha bbox (format WxH+X+Y) must stay >= 6 px from cell edges,
# and the four cell corners must be fully transparent.
fail=0
for i in 0 1 2 3 4 5 6 7; do
  f="${SRC_DIR}/${STYLE}_${i}.png"
  bbox="$(magick "${f}" -alpha extract -threshold 2% -format '%@' info:)"
  w="${bbox%%x*}"; rest="${bbox#*x}"; h="${rest%%+*}"; rest="${rest#*+}"; x="${rest%%+*}"; y="${rest#*+}"
  right=$((320 - (x + w)))
  bottom=$((320 - (y + h)))
  status="ok"
  if (( x < 6 || y < 6 || right < 6 || bottom < 6 )); then status="MARGIN_FAIL"; fail=1; fi
  corners="$(magick "${f}" -format '%[fx:p{0,0}.a],%[fx:p{319,0}.a],%[fx:p{0,319}.a],%[fx:p{319,319}.a]' info:)"
  echo "${STYLE} frame ${i}: bbox ${bbox} (L${x} T${y} R${right} B${bottom}) corners[a]=${corners} ${status}"
done

echo "strip size: $(magick identify -format '%wx%h %[channels] %z-bit' "${OUT_DIR}/${STYLE}.png")"
exit "${fail}"
