#!/usr/bin/env bash
# Assemble the crit "slash" combat-animation flipbook strip from rendered frames,
# verify strip dimensions + per-frame alpha bbox/margins, and build a dark-bg
# preview sheet for visual QA.
#
# Prerequisite: render the 8 frames via Baku inside the slot wrapper:
#   /tmp/opencode/baku_slot_run.sh bash -c '
#     set -uo pipefail
#     export BAKU_RUNTIME_DIR=/tmp/baku
#     BA=~/.local/bin/ba
#     session="ds-baku-crit-slash"
#     cleanup() { $BA --session "$session" session.shutdown >/dev/null 2>&1 || true; }
#     trap cleanup EXIT
#     mkdir -p /tmp/baku_canim_crit_slash
#     $BA --session "$session" script --timeout_ms 600000 \
#       --root <repo> \
#       tools/baku/render_combat_anim_crit_slash.js
#   '
#
# Usage:
#   bash tools/baku/assemble_combat_anim_crit_slash.sh
#
# Outputs:
#   assets/animations/combat/crit_slash.png   (2560x320 RGBA, 8 x 320x320 cells)
#   /tmp/baku_qa/sheet_anim_crit_slash.png    (4x2 QA contact sheet, from Baku)
#   /tmp/baku_qa/preview_anim_crit_slash.png  (dark-bg preview: crit above normal slash)

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
STYLE="crit_slash"
FRAME_DIR="/tmp/baku_canim_crit_slash"
QA_DIR="/tmp/baku_qa"
OUT_DIR="${REPO_ROOT}/assets/animations/combat"

mkdir -p "${OUT_DIR}" "${QA_DIR}"

frames=()
for i in 0 1 2 3 4 5 6 7; do
  f="${FRAME_DIR}/${STYLE}_${i}.png"
  if [[ ! -f "${f}" ]]; then
    echo "missing frame: ${f} (run render_combat_anim_crit_slash.js first)" >&2
    exit 1
  fi
  frames+=("${f}")
done

magick "${frames[@]}" +append "${OUT_DIR}/${STYLE}.png"
echo "== ${STYLE} =="
identify -format '%f: %wx%h %[channels] depth=%z\n' "${OUT_DIR}/${STYLE}.png"

# per-frame alpha bbox + opaque content + transparent corners/margins + baseline
for i in 0 1 2 3 4 5 6 7; do
  f="${FRAME_DIR}/${STYLE}_${i}.png"
  bbox="$(magick "${f}" -alpha extract -threshold 2% -format '%@' info:)"
  geom="${bbox%% *}"
  w="${geom%%x*}"; rest="${geom#*x}"; h="${rest%%+*}"
  off="${rest#*+}"; x="${off%%+*}"; y="${off#*+}"
  rx=$(( 320 - x - w )); by=$(( 320 - y - h ))
  corners="$(magick "${f}" -format '%[fx:p{0,0}.a],%[fx:p{319,0}.a],%[fx:p{0,319}.a],%[fx:p{319,319}.a]' info:)"
  opaque="$(magick "${f}" -alpha extract -threshold 50% -format '%[fx:mean*100]' info:)"
  printf '  %s_%d: bbox=%s  margins L=%s T=%s R=%s B=%s  opaque=%.1f%%  corners(a)=%s\n' \
    "${STYLE}" "${i}" "${geom}" "${x}" "${y}" "${rx}" "${by}" "${opaque}" "${corners}"
  if (( x < 6 || y < 6 || rx < 6 || by < 6 )); then
    echo "  WARNING: ${STYLE}_${i} violates >=6px margin" >&2
  fi
  if [[ "${corners}" != "0,0,0,0" ]]; then
    echo "  WARNING: ${STYLE}_${i} has non-transparent corner" >&2
  fi
done

# Seam check: columns at every cell boundary must be fully transparent.
seam_bad=0
for b in 319 320 639 640 959 960 1279 1280 1599 1600 1919 1920 2239 2240; do
  a="$(magick "${OUT_DIR}/${STYLE}.png" -crop "1x320+${b}+0" +repage -alpha extract -format '%[fx:maxima]' info:)"
  if [[ "${a}" != "0" ]]; then
    echo "  WARNING: strip column ${b} has alpha ${a}" >&2
    seam_bad=1
  fi
done
(( seam_bad == 0 )) && echo "  seams: columns 319/320/639/640/.../2240 fully transparent"

# Dark-background preview sheet: crit strip above normal slash strip for comparison.
magick -size 2560x712 xc:'#121826' \
  \( "${OUT_DIR}/${STYLE}.png" \) -geometry +0+16 -composite \
  \( "${OUT_DIR}/slash.png" \) -geometry +0+376 -composite \
  -fill '#9fb4d8' -font DejaVu-Sans -pointsize 14 \
  -annotate +8+11 'crit_slash  0..7' -annotate +8+371 'slash (normal) 0..7' \
  "${QA_DIR}/preview_anim_crit_slash.png"
echo "preview: ${QA_DIR}/preview_anim_crit_slash.png"
