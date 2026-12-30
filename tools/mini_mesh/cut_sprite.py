"""Cuts the front view out of a front/side/back concept sheet and writes a 256x256 unit sprite.

    python tools/mini_mesh/cut_sprite.py <sheet.png> <output.png>

The front view is everything left of the first empty column after the figure; the backdrop has to be plain.
"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

SIZE, HEIGHT, BASELINE = 256, 236, 247


def outside_mask(rgb, backdrop, shadow_from=None, hole=400):
    """Pixels of the plain backdrop: joined to the border, or a gap of more than `hole` pixels."""
    shade = (rgb @ backdrop) / (backdrop @ backdrop)
    tint = np.linalg.norm(rgb - shade[..., None] * backdrop, axis=2)
    lowest = np.full((rgb.shape[0], 1), 0.93)
    if shadow_from is not None:
        lowest[shadow_from:] = 0.45     # below this row the backdrop also holds the ground shadow
    labels, _ = ndimage.label((tint < 11) & (shade > lowest))
    border = np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))
    sizes = np.bincount(labels.ravel())
    return np.isin(labels, border[border > 0]) | ((labels > 0) & (sizes[labels] > hole))


def write_sprite(rgb, solid, path):
    """Puts the solid pixels on a clear 256x256 square, feet at the usual line."""
    solid = ndimage.binary_erosion(solid, iterations=1)   # drops the rim mixed with the backdrop
    # spread the figure's own colours outwards so that no backdrop colour bleeds into the edge
    nearest = ndimage.distance_transform_edt(~solid, return_distances=False, return_indices=True)
    colour = rgb[nearest[0], nearest[1]].astype(np.uint8)
    figure = Image.fromarray(np.dstack([colour, solid.astype(np.uint8) * 255]), "RGBA")
    figure = figure.crop(figure.getchannel("A").getbbox())
    width = round(figure.width * HEIGHT / figure.height)
    small = figure.convert("RGBa").resize((width, HEIGHT), Image.LANCZOS).convert("RGBA")
    sprite = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    sprite.paste(small, ((SIZE - width) // 2, BASELINE - HEIGHT))
    sprite.save(path, optimize=True)


def main():
    rgb = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(float)
    backdrop = np.median(np.concatenate([rgb[:12].reshape(-1, 3), rgb[-12:].reshape(-1, 3)]), axis=0)
    solid = ndimage.binary_opening(~outside_mask(rgb, backdrop), iterations=1)
    filled = np.where(solid.sum(axis=0) > 2)[0]
    gap = filled[np.where(np.diff(filled) > 8)[0]]        # last figure column before each empty stretch
    end = gap[gap > rgb.shape[1] * 0.2][0] + 2
    labels, count = ndimage.label(solid[:, :end])
    sizes = ndimage.sum(solid[:, :end], labels, range(1, count + 1))
    write_sprite(rgb[:, :end], np.isin(labels, 1 + np.where(sizes > 600)[0]), sys.argv[2])


if __name__ == "__main__":
    main()
