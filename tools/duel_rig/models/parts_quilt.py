"""Quilted cloth: a picture of stitched diamonds and the way to lay it round trunk, skirt and sleeves.

    quilt(F.picture("bram_quilt.png"), body="#3b3541", seam="#1c1920", light="#575061")
    round_body(F, ("cuirass", "coat"), "Quilt", 0.44, 0.94)        # what is already built gets the picture
    round_arm(F, "sleeve", "Quilt", 1)

The picture goes once round the body; the materials do not repeat, so it holds a little more than one turn.
"""
from PIL import Image

from surfaces import *  # noqa: F401,F403

COUNT, ROWS, OVER = 18, 9, 0.10


def quilt(path, body, seam, light, size=(1536, 720), puff=1.0, seed=4):
    rng = np.random.default_rng(seed)
    rgb = lambda c: np.array([int(c.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)], float)
    w, h = size
    u, v = np.meshgrid((np.arange(w) + 0.5) / w * COUNT * (1 + OVER), (np.arange(h) + 0.5) / h * ROWS)
    a, b = u + v, u - v
    x, y = a - np.floor(a) - 0.5, b - np.floor(b) - 0.5  # -0.5 .. 0.5 across one diamond
    edge = 0.5 - np.maximum(np.abs(x), np.abs(y))
    i, j = np.floor(a).astype(int) % 64, np.floor(b).astype(int) % 64
    tone = rng.uniform(-0.05, 0.05, (64, 64))[i, j]
    dome_ = np.clip(edge / 0.5, 0, 1) ** 0.55
    lit = np.clip((x * -0.2 + y * 1.25) * 0.9 + 0.35, 0, 1) * smoothstep(0.03, 0.16, edge)  # light from above
    c = rgb(body) * (0.78 + 0.26 * dome_ + tone)[..., None]
    c = c + (rgb(light) - c) * (0.62 * puff * lit * np.clip(1 - 1.5 * np.hypot(x, y - 0.12) ** 2 * 2, 0, 1))[..., None]
    c = c + (rgb(seam) - c) * (1 - smoothstep(0.012, 0.050, edge))[..., None]
    Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).quantize(96, dither=Image.Dither.NONE).convert("RGB").save(path, optimize=True)


def _turns(a):
    """Angles of a triangle's corners in turns, without a jump inside it."""
    a = a / (2 * np.pi)
    a = a[:, :1] + (a - a[:, :1] + 0.5) % 1 - 0.5
    return a - np.floor(a.min(1, keepdims=True))


def _lay(F, names, mat, fn, side=None):
    for p in F.M.parts:
        if p["name"] in ((names,) if isinstance(names, str) else names) and (side is None or p["extra"].get("side") == side):
            t, v = fn(np.asarray(p["P"], float))
            p["uv"] = np.stack([np.clip(_turns(t) / (1 + OVER), 0.001, 0.999), np.clip(v, 0.002, 0.998)], -1).astype(np.float32)
            p["mat"] = mat


def round_body(F, names, mat, low, high, z=0.0):
    """low, high: heights at which the picture ends and begins. The join lies behind."""
    _lay(F, names, mat, lambda P: (np.arctan2(P[..., 0], P[..., 2] - z) + np.pi, (high - P[..., 1]) / (high - low)))


def round_arm(F, name, mat, s, around=8, pitch=0.056):
    """around: diamonds round the arm, pitch: height of one, metres."""
    t = TAG[s]
    sh, el, wr = F.j("uarm_" + t), F.j("farm_" + t), F.j("hand_" + t)

    def fn(P):
        ua, fa = unit(el - sh), unit(wr - el)
        L = np.linalg.norm(el - sh)
        k = (P - sh) @ ua
        low = ((P.mean(1) - el) @ unit(ua + fa) > 0)[:, None]
        way = np.where(low, L + (P - el) @ fa, k)
        ax = np.where(low[..., None], fa, ua)
        o = np.where(low[..., None], el, sh)
        q = P - o
        q = q - ax * (q * ax).sum(-1, keepdims=True)
        x = unit(np.cross(ax, v3(0, 0, 1)))
        y = np.cross(ax, x)
        a = np.arctan2((q * y).sum(-1), (q * x).sum(-1)) + np.pi
        return a, (way + 0.06) / pitch / ROWS
    # Fewer diamonds round an arm: the picture is wider than the arm needs.
    for p in F.M.parts:
        if p["name"] == name and p["extra"].get("side") == t:
            a, v = fn(np.asarray(p["P"], float))
            p["uv"] = np.stack([np.clip(_turns(a) * around / COUNT / (1 + OVER), 0.001, 0.999), np.clip(v, 0.002, 0.998)], -1).astype(np.float32)
            p["mat"] = mat
