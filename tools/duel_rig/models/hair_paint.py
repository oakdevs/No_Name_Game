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
    if path is None:
        return img * 255
    Image.fromarray((img * 255).astype(np.uint8)).save(path)
    print(path)


def columns(path, specs, seed=3, lines=9, contrast=0.35):
    """One clump per column, each with its own colours: (root, body, light, tip) or with a fifth entry, a bright
    streak that starts and ends in a zigzag. The number of columns is free; Clumps and locks need the same `strips`."""
    global STRIPS
    keep, STRIPS = STRIPS, 1
    parts = []
    for i, spec in enumerate(specs):
        tmp = clumps(None, *[tuple(int(c.lstrip("#")[k:k + 2], 16) for k in (0, 2, 4)) if isinstance(c, str) else c for c in spec[:4]], seed + i, tip_plain=1.0, lines=lines, contrast=contrast, tip_from=0.55)
        if len(spec) > 4:
            v, u = np.meshgrid(np.linspace(0, 1, H), np.linspace(-1, 1, W), indexing="ij")
            c = spec[4]
            c = np.array(tuple(int(c.lstrip("#")[k:k + 2], 16) for k in (0, 2, 4)) if isinstance(c, str) else c, float)
            teeth = 0.16 * np.abs(((u * 2.1 + 0.3 * i) % 1.0) - 0.5)
            on = smooth(0.0, 0.012, v - 0.26 - teeth * 1.6) * (1 - smooth(0.0, 0.012, v - 0.84 + teeth * 1.6))
            on = on * (np.abs(u + 0.12 * (-1) ** i) < 0.50)
            tmp = tmp + (c * (0.86 + 0.14 * (tmp.mean(2, keepdims=True) / max(tmp.mean(), 1))).clip(0, 1.05) - tmp) * on[..., None]
        parts.append(tmp)
    STRIPS = keep
    Image.fromarray(np.clip(np.concatenate(parts, 1), 0, 255).astype(np.uint8)).save(path, optimize=True)
    print(path)


def ribbons(path, specs, seed=3, shine=0.75, dark=0.55, at_=(0.30, 0.68)):
    """Big shining strands as in the drawings: per column (dark, body, light, tip). Broad soft bands of light run along the strand
    and are strongest at the heights at_ (0 root, 1 tip), a dark line lies in each valley and both edges sink into shadow. No fine hairs."""
    v, u = np.meshgrid(np.linspace(0, 1, H), np.linspace(-1, 1, W), indexing="ij")
    parts = []
    for i, spec in enumerate(specs):
        low, body, light, tip = (lin([int(c.lstrip("#")[k:k + 2], 16) for k in (0, 2, 4)]) for c in spec)
        rng = np.random.default_rng(seed + i)
        x = u + 0.05 * np.sin(2.6 * v + rng.uniform(0, 6.3))
        c = low + (body - low) * smooth(-0.02, 0.24, v)[..., None]
        c = c + (tip - c) * smooth(0.52, 0.96, v)[..., None]
        glow = sum(g * np.exp(-((v - a) / 0.17) ** 2) for a, g in zip(at_, (1.0, 0.75)))
        for a, wd, g in ((rng.uniform(-0.40, -0.25), 0.24, 1.0), (rng.uniform(0.30, 0.45), 0.17, 0.45)):
            on = np.exp(-(np.abs(x - a) / wd) ** 2.2) * (0.25 + 0.75 * np.clip(glow, 0, 1))
            c = c + (np.maximum(light, tip * 0.9) - c) * (shine * g * on)[..., None]
        for a, g in ((rng.uniform(-0.02, 0.10), 0.75),):
            c = c * (1 - 0.45 * g * dark * np.exp(-((x - a) / 0.055) ** 2) * smooth(0.02, 0.2, v) * (1 - smooth(0.7, 0.95, v)))[..., None]
        c = c * (1 - dark * np.abs(u) ** 4)[..., None]
        parts.append(np.clip(c, 0, 1) ** (1 / 2.2) * 255)
    Image.fromarray(np.clip(np.concatenate(parts, 1), 0, 255).astype(np.uint8)).save(path, optimize=True)
    print(path)


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    clumps(os.path.join(here, "rowan_hair.png"), (84, 34, 18), (152, 70, 32), (206, 116, 56), (238, 156, 60), 3, tip_plain=0.28, tip_from=0.50)
    clumps(os.path.join(here, "raider_fur.png"), (132, 76, 32), (182, 110, 48), (214, 146, 78), (226, 164, 92), 8, tip_plain=0.60, lines=7, contrast=0.17, tip_from=0.55)
