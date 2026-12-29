#!/usr/bin/env bash
# Assemble the CRIT bow_release combat-animation flipbook strip from the
# 320x320 RGBA frames rendered by tools/baku/render_combat_anim_crit_bow_release.js.
#
# Usage (from anywhere, after the Baku render script has completed):
#   bash tools/baku/assemble_combat_anim_crit_bow_release.sh
#
# Outputs:
#   assets/animations/combat/crit_bow_release.png          2560x320 RGBA (8 x 320x320)
#   /tmp/baku_qa/preview_anim_crit_bow_release.png         2560x368 dark-background preview
#   /tmp/baku_qa/sheet_anim_crit_bow_release.png           (built by the render script)
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
STYLE="crit_bow_release"
SRC_DIR="/tmp/baku_canim_crit_bow"
OUT_DIR="${REPO_ROOT}/assets/animations/combat"
QA_DIR="/tmp/baku_qa"
OUT="${OUT_DIR}/${STYLE}.png"
mkdir -p "${OUT_DIR}" "${QA_DIR}"

for i in 0 1 2 3 4 5 6 7; do
  if [[ ! -f "${SRC_DIR}/${STYLE}_${i}.png" ]]; then
    echo "missing frame: ${SRC_DIR}/${STYLE}_${i}.png (run tools/baku/render_combat_anim_crit_bow_release.js first)" >&2
    exit 1
  fi
done

magick \
  "${SRC_DIR}/${STYLE}_0.png" "${SRC_DIR}/${STYLE}_1.png" \
  "${SRC_DIR}/${STYLE}_2.png" "${SRC_DIR}/${STYLE}_3.png" \
  "${SRC_DIR}/${STYLE}_4.png" "${SRC_DIR}/${STYLE}_5.png" \
  "${SRC_DIR}/${STYLE}_6.png" "${SRC_DIR}/${STYLE}_7.png" \
  +append -define png:color-type=6 "PNG32:${OUT}"

# Dark-background preview strip (saturated 8-bit RGB).
magick -size 2560x368 "xc:#141a28" -depth 8 \
  "${OUT}" -geometry +0+24 -composite \
  "PNG24:${QA_DIR}/preview_anim_crit_bow_release.png"

identify "${OUT}" "${QA_DIR}/preview_anim_crit_bow_release.png"

# Per-cell sanity: alpha bbox (WxH+X+Y) must keep >= 6 px transparent margin on
# every side of its 320x320 cell. Report both >2% and >0.5% alpha bounds.
bad=0
for i in 0 1 2 3 4 5 6 7; do
  for thr in 2% 0.5%; do
    bbox="$(magick "${SRC_DIR}/${STYLE}_${i}.png" -alpha extract -threshold "${thr}" -format '%@' info:)"
    if [[ "${bbox}" =~ ^([0-9]+)x([0-9]+)\+([0-9]+)\+([0-9]+)$ ]]; then
      w="${BASH_REMATCH[1]}"; h="${BASH_REMATCH[2]}"; x="${BASH_REMATCH[3]}"; y="${BASH_REMATCH[4]}"
      m_l="${x}"; m_t="${y}"; m_r="$((320 - x - w))"; m_b="$((320 - y - h))"
      min="$((m_l < m_t ? (m_l < m_r ? (m_l < m_b ? m_l : m_b) : (m_r < m_b ? m_r : m_b)) : (m_t < m_r ? (m_t < m_b ? m_t : m_b) : (m_r < m_b ? m_r : m_b))))"
      flag=""
      if (( min < 6 )); then flag="  <-- MARGIN < 6px"; bad=1; fi
      echo "frame ${i} [alpha>${thr}]: bbox ${bbox}  margins L=${m_l} T=${m_t} R=${m_r} B=${m_b}${flag}"
    else
      echo "frame ${i} [alpha>${thr}]: EMPTY${flag}"
      bad=1
    fi
  done
done
if (( bad != 0 )); then
  echo "WARNING: margin check failed" >&2
  exit 2
fi
echo "OK: ${OUT} assembled; all frames keep >= 6 px transparent margins."
