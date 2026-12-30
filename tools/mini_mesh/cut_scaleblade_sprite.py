"""Cuts the front view out of the Scaleblade concept sheet and writes the 256x256 unit sprite.

    python tools/mini_mesh/cut_scaleblade_sprite.py <scaleblade_sheet.png> [output.png]
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "sprites", "unit_scaleblade.png")
BOX = (40, 100, 580, 880)      # front view on the sheet
SHADOW_FROM = 800 - BOX[1]     # below this row the backdrop also holds the ground shadow
SIZE, HEIGHT, BASELINE = 256, 236, 247


def main():
    sheet = Image.open(sys.argv[1]).convert("RGB").crop(BOX)
    rgb = np.asarray(sheet).astype(float)
    backdrop = np.median(np.concatenate([rgb[:20].reshape(-1, 3), rgb[:, -12:].reshape(-1, 3)]), axis=0)
    shade = (rgb @ backdrop) / (backdrop @ backdrop)
    tint = np.linalg.norm(rgb - shade[..., None] * backdrop, axis=2)
    lowest = np.where(np.arange(rgb.shape[0]) >= SHADOW_FROM, 0.45, 0.93)[:, None]
    empty = (tint < 11) & (shade > lowest)
    labels, _ = ndimage.label(empty)
    border = np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))
    sizes = np.bincount(labels.ravel())
    outside = np.isin(labels, border[border > 0]) | ((labels > 0) & (sizes[labels] > 400))
    solid = ndimage.binary_opening(~outside, iterations=2)
    labels, count = ndimage.label(solid)
    solid = labels == 1 + np.argmax(ndimage.sum(solid, labels, range(1, count + 1)))
    solid = ndimage.binary_erosion(solid, iterations=1)   # drops the rim mixed with the backdrop

    # spread the figure's own colours outwards so that no backdrop colour bleeds into the edge
    nearest = ndimage.distance_transform_edt(~solid, return_distances=False, return_indices=True)
    colour = rgb[nearest[0], nearest[1]].astype(np.uint8)
    figure = Image.fromarray(np.dstack([colour, solid.astype(np.uint8) * 255]), "RGBA")
    figure = figure.crop(figure.getchannel("A").getbbox())
    width = round(figure.width * HEIGHT / figure.height)
    premultiplied = figure.convert("RGBa").resize((width, HEIGHT), Image.LANCZOS).convert("RGBA")
    sprite = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    sprite.paste(premultiplied, ((SIZE - width) // 2, BASELINE - HEIGHT))
    sprite.save(sys.argv[2] if len(sys.argv) > 2 else OUT, optimize=True)


if __name__ == "__main__":
    main()
