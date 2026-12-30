"""Cuts the front views of the class figures out of their concept sheets: the 256x256 unit sprites.

    python tools/mini_mesh/cut_class_sprites.py <folder with sheet_<id>.png> [id ...]

Writes assets/sprites/unit_<id>.png. The backdrop is a plain grey, so everything grey that hangs
together with the picture edge is taken away; closed gaps between arm and body are opened as well.
Unlike `cut_sprite.py` it compares with the backdrop's own grey, so that steel parts keep no holes.
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

from cut_sprite import write_sprite

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
RIGHT_EDGE = {      # end of the front view on the sheet
    "corvin": 533, "ishiro": 540, "vargan": 548, "oswin": 540, "silvan": 545, "fizzik": 568, "torgal": 490, "dolgrim": 555,
}


def cut(sheet, right):
    rgb = np.asarray(sheet.convert("RGB").crop((0, 0, right, sheet.height))).astype(float)
    # the backdrop gets a little darker towards the corners: measure it per row at the left edge
    edge = ndimage.gaussian_filter1d(np.median(rgb[:, :7], axis=1), 25, axis=0)[:, None]
    off = np.linalg.norm(rgb - edge, axis=2)
    empty = off < 17
    labels, _ = ndimage.label(empty)
    border = np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))
    sizes = np.bincount(labels.ravel())
    outside = np.isin(labels, border[border > 0]) | ((labels > 0) & (sizes[labels] > 500))
    solid = ndimage.binary_opening(~outside, iterations=1)
    labels, count = ndimage.label(solid)
    sizes = ndimage.sum(solid, labels, range(1, count + 1))
    solid = np.isin(labels, 1 + np.flatnonzero(sizes > 0.04 * sizes.max()))
    return rgb, solid


def main():
    folder, names = sys.argv[1], sys.argv[2:] or list(RIGHT_EDGE)
    for name in names:
        sheet = Image.open(os.path.join(folder, "sheet_%s.png" % name))
        write_sprite(*cut(sheet, RIGHT_EDGE[name]), os.path.join(ROOT, "assets", "sprites", "unit_%s.png" % name))


if __name__ == "__main__":
    main()
