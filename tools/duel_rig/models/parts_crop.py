"""Shaved hair: one column of a hair picture filled with short strokes on the light skin of the shaved head (used with OrcHead.shaved)."""
import numpy as np
from PIL import Image, ImageDraw


def crop_column(path, column, columns, ground, stroke, count=150, seed=5, length=0.035):
    """Paints column (0 ..) of a picture with so many columns. length: of a stroke, as a share of the picture's height."""
    im = Image.open(path).convert("RGB")
    w, h = im.width // columns, im.height
    z = 4
    tile = Image.new("RGB", (w * z, h * z), ground)
    d = ImageDraw.Draw(tile)
    rng = np.random.default_rng(seed)
    for i in range(count):
        y = h * z * (i + 0.5) / count
        x = w * z * rng.uniform(0.06, 0.94)
        ln = length * h * z * rng.uniform(0.6, 1.2)
        dx = ln * rng.uniform(-0.10, 0.22)
        b = w * z * rng.uniform(0.010, 0.018)
        d.polygon([(x - b, y), (x + b, y), (x + dx, y + ln)], fill=stroke)
    im.paste(tile.resize((w, h), Image.LANCZOS), (column * w, 0))
    im.save(path, optimize=True)
