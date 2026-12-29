#!/usr/bin/env bash
# Regenerates every locally authored art asset (backdrops, portraits, sprites, wave-3 character sprites, class fallbacks, title strip).
# Requirements: python3 (stdlib only) + ImageMagick 7 (`magick`). Deterministic byte-identical output.
set -euo pipefail
cd "$(dirname "$0")/../.."
export PYTHONDONTWRITEBYTECODE=1

python3 tools/art/backdrops.py             # 10 x assets/backdrops/backdrop_*.png (1280x720 RGB)
python3 tools/art/portraits.py             # 5 x assets/portraits/portrait_*.png  (512x512 RGB, core cast)
python3 tools/art/portraits_wave2.py       # 21 x assets/portraits/portrait_*.png (512x512 RGB, nightwatch + roster)
python3 tools/art/sprites.py               # 5 x assets/sprites/unit_*.png        (256x256 RGBA transparent)
python3 tools/art/class_sprites.py         # 18 x assets/sprites/class_*.png      (256x256 RGBA transparent, class fallbacks)
python3 tools/art/sprites_wave3.py         # 14 x assets/sprites/unit_*.png       (256x256 RGBA transparent, unique characters)
python3 tools/art/silhouette.py            # assets/ui/title_silhouette.png      (1280x300 RGBA, optional foreground strip)

echo "Art build complete."
