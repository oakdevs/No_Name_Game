"""Cuts the unit sprites of the older cast out of their front/side/back sheets, without holes in light steel.

    python tools/mini_mesh/cut_cast_sprites.py <sheet_<id>.png> [more sheets ...]

Writes assets/sprites/<sprite id of the character>.png.
"""
import os
import re
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

from cut_class_sprites import ROOT
from cut_sprite import write_sprite

GAP_EVEN = 7.0
FRONT = {       # character id: (end of the front view on the sheet, sprite id)
    "rowan": (540, "unit_rowan"), "maren": (540, "unit_maren"), "talia": (520, "unit_talia"), "bram": (547, "unit_bram"),
    "wren": (520, "unit_wren"), "seren": (546, "unit_seren"), "cedric": (555, "unit_cedric"), "draven": (531, "unit_draven"),
    "garrison_captain": (558, "unit_garrison_captain"), "citadel_warden": (548, "unit_dwarf_tank"), "knight_boss": (540, "unit_knight_boss"),
    "trial_commander": (539, "unit_trial_commander"), "trial_sentinel": (560, "unit_trial_sentinel"),
    "glacier_castellan": (546, "unit_glacier_castellan"), "gauntlet_champion": (574, "unit_gauntlet_champion"), "highland_chieftain": (534, "unit_highland_chieftain"),
    "orc_warlord": (545, "unit_orc_warlord"), "zogzog": (562, "unit_goblin_shaman"), "rattlebones": (548, "unit_skeleton"), "archer_1": (501, "unit_enemy_archer"),
    "wall_archer": (490, "unit_wall_archer"), "aldric": (426, "unit_aldric"), "cavalier_1": (432, "unit_cavalier"), "vexis": (485, "unit_wyvern"),
}


def cut(sheet, right):
    rgb = np.asarray(sheet.convert("RGB").crop((0, 0, right, sheet.height))).astype(float)
    edge = ndimage.gaussian_filter1d(np.median(rgb[:, :7], axis=1), 25, axis=0)[:, None]
    off = np.linalg.norm(rgb - edge, axis=2)
    disc = np.hypot(*np.mgrid[-3:4, -3:4]) < 3.3
    # the backdrop does not creep through gaps of a few pixels into steel of nearly the same grey
    empty = off < 13
    wide = ndimage.binary_opening(np.pad(empty, 8, constant_values=True), disc)[8:-8, 8:-8]
    labels, _ = ndimage.label(wide)
    border = np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))
    outside = np.isin(labels, border[border > 0])
    # closed gaps, e.g. between arm and body, show the bare backdrop: large and quite even
    for k in range(1, labels.max() + 1):
        inside = labels == k
        if k not in border and inside.sum() > 350 and off[inside].mean() < GAP_EVEN and np.std(rgb[inside], axis=0).max() < 3.0:
            outside |= inside
    outside = ndimage.binary_dilation(outside, disc) & (off < 17) | outside
    solid = ndimage.binary_opening(~outside, iterations=1)
    labels, count = ndimage.label(solid)
    sizes = ndimage.sum(solid, labels, range(1, count + 1))
    return rgb, np.isin(labels, 1 + np.flatnonzero(sizes > 0.04 * sizes.max()))


for path in sys.argv[1:]:
    right, sprite = FRONT[re.search(r"sheet_(\w+)\.png$", path).group(1)]
    write_sprite(*cut(Image.open(path), right), os.path.join(ROOT, "assets", "sprites", sprite + ".png"))
