#!/usr/bin/env python3
"""Lays painted items on the round enamel plate that all item icons share.

    python3 tools/item_icons/compose.py <folder with <item_id>.png, 1024x1024, transparent> [assets/icons]

Signs that are shown very small (BARE and sign_<weapon category>) get no plate.
"""
import pathlib
import sys

from PIL import Image, ImageDraw

SIZE = 256
BARE = {"boot", "shield", "hp_heart", "effective"}
# Radius in a 256 picture, colour; from the outside in.
RINGS = (
    (113.6, (8, 5, 10)), (110.4, (247, 190, 48)), (105.4, (8, 5, 8)),
    (102.9, (246, 214, 122)), (100.4, (12, 4, 34)), (98.8, (19, 2, 80)),
)


def plate(size: int) -> Image.Image:
    n = size * 4
    image = Image.new("RGBA", (n, n), (8, 5, 10, 0))
    draw = ImageDraw.Draw(image)
    for radius, colour in RINGS:
        r = radius * n / 256
        draw.ellipse((n / 2 - r, n / 2 - r, n / 2 + r, n / 2 + r), fill=colour + (255,))
    return image.resize((size, size), Image.BOX)


def main() -> None:
    source = pathlib.Path(sys.argv[1])
    target = pathlib.Path(sys.argv[2] if len(sys.argv) > 2 else "assets/icons")
    for path in sorted(source.glob("*.png")):
        item = Image.open(path).convert("RGBA")
        bare = path.stem in BARE or path.stem.startswith("sign_")
        base = Image.new("RGBA", item.size, (8, 5, 10, 0)) if bare else plate(item.size[0])
        base.alpha_composite(item)
        # Scaled with premultiplied alpha, so no light fringe appears.
        small = base.convert("RGBa").resize((SIZE, SIZE), Image.LANCZOS).convert("RGBA")
        small.save(target / f"icon_{path.stem}.png")
        print(path.stem)


if __name__ == "__main__":
    main()
