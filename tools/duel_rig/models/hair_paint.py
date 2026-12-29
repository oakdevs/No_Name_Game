"""Paints the hair and fur pictures: eight columns, each one clump from the root (top) to the tip (bottom).

    python tools/duel_rig/models/hair_paint.py

Columns 0-3 are the plain colour, 4-7 run out into a lighter tip.
"""
import os

import numpy as np
from PIL import Image

W, H, STRIPS = 128, 512, 8


def lin(c):
    return (np.array(c, float) / 255) ** 2.2


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def clumps(path, root, body, light, tip, seed, tip_plain=0.0, lines=9, contrast=0.35, tip_from=0.5):
    rng = np.random.default_rng(seed)
    root, body, light, tip = map(lin, (root, body, light, tip))
    v, u = np.meshgrid(np.linspace(0, 1, H), np.linspace(-1, 1, W), indexing="ij")
    out = []
    for s in range(STRIPS):
        # Strands follow the outline: they run together towards the tip.
        lines_at = np.sort(rng.uniform(-1, 1, lines))
        shade = np.zeros_like(u)
        for x0 in lines_at:
            bend = rng.uniform(-0.10, 0.10)
            x = x0 + bend * np.sin(v * np.pi)
            wd = rng.uniform(0.02, 0.055)
            on = smooth(0.0, 0.15, v) * (1 - smooth(rng.uniform(0.75, 0.95), 1.0, v))
            shade += rng.choice([-1.0, -1.0, 0.9]) * rng.uniform(0.4, 1.0) * np.exp(-((u - x) / wd) ** 2) * on
        fine = np.repeat(rng.normal(size=(1, W)), H, 0)
        fine = np.apply_along_axis(np.convolve, 1, fine, np.exp(-np.linspace(-2, 2, 7) ** 2) / 2.2, mode="same") * 1.2
        shade = shade + 0.35 * fine
        c = root + (body - root) * smooth(0.0, 0.42, v)[..., None]
        # A soft band of light over the belly of the clump, dark creases along both sides.
        band = np.exp(-((v - 0.46) / 0.16) ** 2) * np.clip(1 - u ** 2, 0, 1) ** 0.7
        c = c + (light - c) * (0.42 * band)[..., None]
        reach = 1.0 if s >= 4 else tip_plain
        c = c + (tip - c) * (reach * smooth(tip_from, 0.93, v + 0.05 * np.abs(shade)))[..., None]
        c = c * np.exp(contrast * shade - 0.40 * np.abs(u) ** 5)[..., None]
        out.append(c)
    img = np.clip(np.concatenate(out, 1), 0, 1) ** (1 / 2.2)
    Image.fromarray((img * 255).astype(np.uint8)).save(path)
    print(path)


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    clumps(os.path.join(here, "rowan_hair.png"), (84, 34, 18), (152, 70, 32), (206, 116, 56), (238, 156, 60), 3, tip_plain=0.28, tip_from=0.50)
    clumps(os.path.join(here, "raider_fur.png"), (132, 76, 32), (182, 110, 48), (214, 146, 78), (226, 164, 92), 8, tip_plain=0.60, lines=7, contrast=0.17, tip_from=0.55)
