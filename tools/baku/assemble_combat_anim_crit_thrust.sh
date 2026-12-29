#!/usr/bin/env bash
# Assemble the CRIT thrust combat-animation flipbook strip from rendered
# frames, verify strip dimensions + per-cell alpha bbox/margins/corners/seams,
# and build a dark-bg preview sheet for visual QA.
#
# Prerequisite: render the 8 frames first via Baku (inside the machine-wide
# slot wrapper, see /tmp/opencode/CRIT_ANIM_BRIEF.md):
#   /tmp/opencode/baku_slot_run.sh bash -c '
#     set -uo pipefail
#     export BAKU_RUNTIME_DIR=/tmp/baku
#     BA=~/.local/bin/ba
#     session="ds-baku-crit-thrust"
#     cleanup() { $BA --session "$session" session.shutdown >/dev/null 2>&1 || true; }
#     trap cleanup EXIT
#     mkdir -p /tmp/baku_canim_crit_thrust
#     $BA --session "$session" script --timeout_ms 600000 \
#       --root <repo> \
#       tools/baku/render_combat_anim_crit_thrust.js
#   '
#
# Usage:
#   bash tools/baku/assemble_combat_anim_crit_thrust.sh
#
# Outputs:
#   assets/animations/combat/crit_thrust.png       (2560x320 RGBA, 8 x 320x320 cells)
#   /tmp/baku_qa/sheet_anim_crit_thrust.png        (4x2 QA contact sheet, from Baku)
#   /tmp/baku_qa/preview_anim_crit_thrust.png      (strip on dark bg for visual QA)

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
FRAME_DIR="/tmp/baku_canim_crit_thrust"
QA_DIR="/tmp/baku_qa"
OUT_DIR="${REPO_ROOT}/assets/animations/combat"
STYLE="crit_thrust"
STRIP="${OUT_DIR}/${STYLE}.png"
PREVIEW="${QA_DIR}/preview_anim_${STYLE}.png"

mkdir -p "${OUT_DIR}" "${QA_DIR}"

frames=()
for i in 0 1 2 3 4 5 6 7; do
  f="${FRAME_DIR}/${STYLE}_${i}.png"
  if [[ ! -f "${f}" ]]; then
    echo "missing frame: ${f} (run render_combat_anim_crit_thrust.js first)" >&2
    exit 1
  fi
  frames+=("${f}")
done

magick "${frames[@]}" +append "${STRIP}"
echo "== ${STYLE} =="
identify -format '%f: %wx%h %[channels] depth=%z type=%[type]\n' "${STRIP}"

fail=0
# Per-frame (raw) and per-cell (final strip) alpha bbox + margins + corners.
check_cell() {
  local label="$1" img="$2" geom="$3" x="$4" y="$5"
  local w="${geom%%x*}"; local rest="${geom#*x}"; local h="${rest%%+*}"
  local off="${rest#*+}"; local bx="${off%%+*}"; local by="${off#*+}"
  local rx=$(( 320 - bx - w )); local bym=$(( 320 - by - h ))
  local corners
  corners="$(magick "${img}" -crop 320x320+${x}+${y} +repage -format '%[fx:p{0,0}.a],%[fx:p{319,0}.a],%[fx:p{0,319}.a],%[fx:p{319,319}.a]' info:)"
  local opaque
  opaque="$(magick "${img}" -crop 320x320+${x}+${y} +repage -alpha extract -threshold 50% -format '%[fx:mean*100]' info:)"
  local flags=""
  if (( bx < 6 || by < 6 || rx < 6 || bym < 6 )); then flags="${flags} MARGIN<6"; fi
  if [[ "${corners}" != "0,0,0,0" ]]; then flags="${flags} CORNER_OPAQUE"; fi
  if (( $(echo "${opaque} < 0.5" | bc -l) )); then flags="${flags} EMPTY"; fi
  printf '  %s: bbox=%s  margins L=%s T=%s R=%s B=%s  opaque=%.1f%%  corners(a)=%s%s\n' \
    "${label}" "${geom}" "${bx}" "${by}" "${rx}" "${bym}" "${opaque}" "${corners}" "${flags}"
  if [[ -n "${flags}" ]]; then fail=1; fi
}

echo "-- raw frames (${FRAME_DIR}) --"
for i in 0 1 2 3 4 5 6 7; do
  f="${FRAME_DIR}/${STYLE}_${i}.png"
  bbox="$(magick "${f}" -alpha extract -threshold 2% -format '%@' info:)"
  check_cell "${STYLE}_${i}" "${f}" "${bbox}" 0 0
done

echo "-- final strip cells (${STRIP}) --"
for i in 0 1 2 3 4 5 6 7; do
  bbox="$(magick "${STRIP}" -crop 320x320+$(( i * 320 ))+0 +repage -alpha extract -threshold 2% -format '%@' info:)"
  check_cell "cell_${i}" "${STRIP}" "${bbox}" $(( i * 320 )) 0
done

# Seam columns between cells must be fully transparent (x = 320*k).
seam_max=0
for k in 1 2 3 4 5 6 7; do
  a="$(magick "${STRIP}" -crop 1x320+$(( k * 320 ))+0 +repage -alpha extract -format '%[fx:maxima*255]' info:)"
  ai="${a%.*}"
  if (( ai > seam_max )); then seam_max="${ai}"; fi
done
printf -- '-- seam column max alpha (should be 0): %s --\n' "${seam_max}"
if (( seam_max > 0 )); then fail=1; fi

# Dark-background preview: strip + 18px header band.
magick -size 2560x350 xc:'#121826' \
  \( "${STRIP}" \) -geometry +0+22 -composite \
  -fill '#9fb4d8' -font DejaVu-Sans -pointsize 14 \
  -annotate +10+16 'crit_thrust  0..7   (specialized CRIT flipbook — 8 x 320x320, 2560x320 RGBA)' \
  "${PREVIEW}"
echo "preview: ${PREVIEW}"

if (( fail != 0 )); then
  echo "QA FAILED: see flags above" >&2
  exit 1
fi
echo "QA OK"
