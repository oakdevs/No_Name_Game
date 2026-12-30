"""Ground and distance pictures of the duel: brings the paintings to size without breaking their seams and paints the
two grounds that were not drawn (planks of a bridge, open water).

pictures.py <folder with stage_a, stage_b, stage_c>
"""
import os
import sys

import numpy as np
from PIL import Image

from scenery_kit import HERE, fbm, lerp, noise, ramp, rgb, smoothstep

OUT = os.path.join(HERE, "..", "..", "assets", "textures", "duel")
GROUND = {"earth": "stage_a/ground_1", "turf": "stage_a/ground_2", "flags": "stage_b/ground_1", "stony": "stage_b/ground_2", "sand": "stage_c/ground_1", "snow": "stage_c/ground_2", "ice": "stage_c/ground_ice"}
STRONGER = {"sand": np.array([1.7, 2.1, 2.3]), "snow": np.array([2.6, 2.4, 1.6]), "ice": np.array([2.2, 1.9, 1.8])}
DISTANCE = {"green": "stage_a/distance_green", "burned": "stage_a/distance_burned", "castle": "stage_b/distance_castle", "mountain": "stage_b/distance_mountain", "desert": "stage_c/distance_desert", "snow": "stage_c/distance_snow"}


def around(p, period):
    """Noise position that repeats after `period` in both directions."""
    a, b = p[..., 0] / period * 2 * np.pi, p[..., 1] / period * 2 * np.pi
    r = period / (2 * np.pi)
    return np.stack([np.cos(a) * r + np.cos(b) * r * 0.7, np.sin(a) * r + 9, np.sin(b) * r * 1.1 + np.cos(b) * r * 0.7], -1)


def planks(n=1024):
    """Five boards of a bridge across the picture, 1.6 m to the repeat; they run away from the camera."""
    u, v = np.meshgrid((np.arange(n) + 0.5) / n, (np.arange(n) + 0.5) / n)
    k = 7
    x = u * k
    i = np.floor(x).astype(int)
    f = x - i
    q = np.stack([np.cos(v * 2 * np.pi) * 0.8 + i * 3.7, np.sin(v * 2 * np.pi) * 0.8, f * 0.9], -1)
    g = noise(q * [1, 1, 5.0], 1.3, 3) * 0.6 + noise(q * [1, 1, 12.0], 1.6, 5) * 0.4
    side = np.minimum(f, 1 - f)
    t = 0.47 + 0.16 * g + 0.13 * np.sin(i * 2.6 + 1) + 0.06 * noise(q, 7, 8)
    t = t + 0.20 * smoothstep(0.10, 0.05, side)
    c = ramp(t, (0, "#6f4a2c"), (0.5, "#b48552"), (1, "#e2bd88"))
    c = lerp(c, rgb("#4a2f1c"), smoothstep(0.035, 0.010, side) * 0.9)
    # Joints and nails.
    for j in range(k):
        at = (0.17 + 0.377 * j) % 1
        d = np.abs(((v - at + 0.5) % 1) - 0.5)
        here = i == j
        c = lerp(c, rgb("#4a2f1c"), np.where(here, smoothstep(0.0045, 0.0015, d) * 0.9, 0))
        for s in (-1, 1):
            for w in (0.27, 0.73):
                r = np.hypot((f - w) / k, ((v - at - s * 0.022 + 0.5) % 1) - 0.5)
                c = lerp(c, rgb("#3d332e"), np.where(here, smoothstep(0.0058, 0.0040, r), 0))
                c = lerp(c, rgb("#a89c90"), np.where(here, smoothstep(0.0030, 0.0015, np.hypot((f - w) / k + 0.0015, ((v - at - s * 0.022 + 0.5) % 1) - 0.5 + 0.0015)) * 0.8, 0))
    return c


def water(n=1024):
    u, v = np.meshgrid((np.arange(n) + 0.5) / n, (np.arange(n) + 0.5) / n)
    p = np.stack([u, v], -1)
    a = around(p, 1.0) * 6
    w = fbm(a, 1.0, 3, 3)
    b = around(np.stack([u + 0.02 * w, v * 1.0], -1), 1.0)
    e = np.abs(noise(b * [11, 11, 26], 1.0, 7) + 0.35 * noise(b * [23, 23, 40], 1.0, 8))
    line = smoothstep(0.16, 0.0, e) * smoothstep(-0.25, 0.35, noise(a, 0.7, 12))
    t = 0.45 + 0.35 * w + 0.10 * noise(b * 18, 1.0, 9)
    c = ramp(t, (0, "#2f86ad"), (0.5, "#4fa9c9"), (1, "#86cddd"))
    return lerp(c, rgb("#dff6f7"), line * 0.55)


def without_cut_rock(m):
    """The painted desert begins with a rock that is cut off where the strip closes. The mirrored piece to its right
    takes its place."""
    x = np.arange(m.shape[1])
    keep = smoothstep(490, 580, x)[None, :, None]
    return m * keep + m[:, np.clip(1130 - x, 0, m.shape[1] - 1)] * (1 - keep)


def even_sky(m):
    """The camera sees the topmost rows drawn out into a tall sky, where a glow in the painting would stand as a pillar.
    Takes the wide differences from left to right out of the top."""
    x = np.arange(m.shape[1])
    d = np.minimum(x, m.shape[1] - x)
    near = np.exp(-0.5 * (d / 30.0) ** 2)
    row = m[10:100].mean(0)
    wide = np.fft.irfft(np.fft.rfft(row, axis=0) * np.fft.rfft(near / near.sum())[:, None], m.shape[1], axis=0)
    down = smoothstep(400, 110, np.arange(m.shape[0]))[:, None, None]
    return m - (wide - wide.mean(0))[None] * down


def main(source):
    os.makedirs(OUT, exist_ok=True)
    for name, path in GROUND.items():
        m = np.asarray(Image.open(os.path.join(source, path + ".png")).convert("RGB"))
        n = m.shape[0]
        e = n // 8
        wide = Image.fromarray(np.pad(m, ((e, e), (e, e), (0, 0)), "wrap"))
        s = 1024 / n
        if n != 1024:
            box = (0, 0, wide.width, wide.height)
            k = int(round(wide.width * s))
            wide = wide.resize((k, k), Image.LANCZOS, box)
        o = (wide.width - 1024) // 2
        out = wide.crop((o, o, o + 1024, o + 1024))
        if name in STRONGER:
            # Seen flat from the side ripples and cracks need stronger light and shade.
            m = np.asarray(out).astype(float)
            mean = m.mean((0, 1))
            out = Image.fromarray(np.clip(mean + (m - mean) * STRONGER[name], 0, 255).astype(np.uint8))
        out.save(os.path.join(OUT, f"ground_{name}.png"))
    for name, path in DISTANCE.items():
        m = np.asarray(Image.open(os.path.join(source, path + ".png")).convert("RGB")).astype(float)
        if name == "desert":
            m = without_cut_rock(m)
        m = even_sky(m)
        Image.fromarray(np.clip(m + 0.5, 0, 255).astype(np.uint8)).save(os.path.join(OUT, f"distance_{name}.png"))
    for name, f in (("planks", planks), ("water", water)):
        Image.fromarray(np.clip(f() * 255 + 0.5, 0, 255).astype(np.uint8)).save(os.path.join(OUT, f"ground_{name}.png"))


if __name__ == "__main__":
    main(sys.argv[1])
