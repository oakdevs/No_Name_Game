#!/usr/bin/env bash
# Assemble the melee combat-animation flipbook strips from rendered frames,
# verify strip dimensions + per-frame alpha bbox/margins, and build a dark-bg
# preview sheet for visual QA.
#
# Prerequisite: render the 16 frames first via Baku:
#   export BAKU_RUNTIME_DIR=/tmp/baku
#   ~/.local/bin/ba --session ds-baku-canim-melee script \
#     --timeout_ms 600000 --root <repo> \
#     tools/baku/render_combat_anim_melee.js
#
# Usage:
#   bash tools/baku/assemble_combat_anim_melee.sh
#
# Outputs:
#   assets/animations/combat/slash.png   (2560x320 RGBA, 8 x 320x320 cells)
#   assets/animations/combat/thrust.png  (2560x320 RGBA, 8 x 320x320 cells)
#   /tmp/baku_qa/sheet_anim_slash.png    (4x2 QA contact sheet, from Baku)
#   /tmp/baku_qa/sheet_anim_thrust.png   (4x2 QA contact sheet, from Baku)
#   /tmp/baku_qa/preview_anim_melee.png  (both strips stacked on dark bg)

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
FRAME_DIR="/tmp/baku_canim_melee"
QA_DIR="/tmp/baku_qa"
OUT_DIR="${REPO_ROOT}/assets/animations/combat"

mkdir -p "${OUT_DIR}" "${QA_DIR}"

for style in slash thrust; do
  frames=()
  for i in 0 1 2 3 4 5 6 7; do
    f="${FRAME_DIR}/${style}_${i}.png"
    if [[ ! -f "${f}" ]]; then
      echo "missing frame: ${f} (run render_combat_anim_melee.js first)" >&2
      exit 1
    fi
    frames+=("${f}")
  done
  magick "${frames[@]}" +append "${OUT_DIR}/${style}.png"
  echo "== ${style} =="
  identify -format '%f: %wx%h %[channels] depth=%z\n' "${OUT_DIR}/${style}.png"
  # per-frame alpha bbox + opaque content + transparent corners/margins
  for i in 0 1 2 3 4 5 6 7; do
    f="${FRAME_DIR}/${style}_${i}.png"
    bbox="$(magick "${f}" -alpha extract -threshold 2% -format '%@' info:)"
    # %@ on a mask gives WxH+X+Y of the non-transparent region
    geom="${bbox%% *}"
    w="${geom%%x*}"; rest="${geom#*x}"; h="${rest%%+*}"
    off="${rest#*+}"; x="${off%%+*}"; y="${off#*+}"
    rx=$(( 320 - x - w )); by=$(( 320 - y - h ))
    corners="$(magick "${f}" -format '%[fx:p{0,0}.a],%[fx:p{319,0}.a],%[fx:p{0,319}.a],%[fx:p{319,319}.a]' info:)"
    opaque="$(magick "${f}" -alpha extract -threshold 50% -format '%[fx:mean*100]' info:)"
    printf '  %s_%d: bbox=%s  margins L=%s T=%s R=%s B=%s  opaque=%.1f%%  corners(a)=%s\n' \
      "${style}" "${i}" "${geom}" "${x}" "${y}" "${rx}" "${by}" "${opaque}" "${corners}"
  done
done

# Dark-background preview sheet (both strips stacked, 24px gutters)
magick -size 2560x712 xc:'#121826' \
  \( "${OUT_DIR}/slash.png" \) -geometry +0+16 -composite \
  \( "${OUT_DIR}/thrust.png" \) -geometry +0+376 -composite \
  -fill '#9fb4d8' -font DejaVu-Sans -pointsize 14 \
  -annotate +8+11 'slash  0..7' -annotate +8+371 'thrust 0..7' \
  "${QA_DIR}/preview_anim_melee.png"
echo "preview: ${QA_DIR}/preview_anim_melee.png"
