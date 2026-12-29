"""Coats of the steppe: soft rolls of fleece along a border, and a picture with zigzag bands for coat and sleeves.

    woven(F.picture("torgal_cloth.png"), ground="#c97633", coat=[...], sleeve_ground="#64382c", sleeve=[...])
    lay_coat(F, "coat", "Cloth", 0.30, 0.62)          # the upper half of the picture goes once round the body, from the front
    lay_sleeve(F, "sleeve", "Cloth", s, 0.30)         # the lower half goes round an arm, from the shoulder on
    plain(F, "Cloth")                                 # everything else of that material gets the colour of the ground
    fleece(F, "hem", "robe", "Fleece", path, normals, w=0.030, h=0.022)
"""
from PIL import Image, ImageDraw

from surfaces import *  # noqa: F401,F403

OVER = 0.10  # a sleeve's picture goes on for this share of a turn, because the materials do not repeat
HALF = 0.5


def _rgb(c):
    return tuple(int(c.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4))


def woven(path, ground, coat, sleeve_ground, sleeve, size=1024, fine=2):
    """coat, sleeve: bands from the lowest layer to the top one as (colour, waves in one turn, share of the height where the upper edge
    runs, amplitude, thickness, phase); all shares of the piece's height, 0 at its upper end. thickness None: down to the lower end."""
    n = size * fine
    im = Image.new("RGB", (n, n), _rgb(ground))
    d = ImageDraw.Draw(im)
    h = n // 2
    d.rectangle([0, h, n, n], fill=_rgb(sleeve_ground))
    for bands, y0, over in ((coat, 0, 0.0), (sleeve, h, OVER)):
        for colour, waves, top, amp, thick, phase in bands:
            count = int(np.ceil(waves * (1 + over))) * 2 + 4
            x = (np.arange(count) / 2 - 1 - phase) / waves / (1 + over) * n
            y = np.array([top - amp if i % 2 else top + amp for i in range(count)])
            low = np.full(count, 1.02) if thick is None else y + thick
            clip = lambda v: np.clip(y0 + v * h, y0, y0 + h - 1)
            d.polygon([*zip(x, clip(y)), *zip(x[::-1], clip(low)[::-1])], fill=_rgb(colour))
    # A little plain ground in the corner for `plain`.
    d.rectangle([0, 0, n * 0.02, n * 0.02], fill=_rgb(ground))
    im.resize((size, size), Image.LANCZOS).save(path, optimize=True)


def _turns(a):
    a = a / (2 * np.pi)
    a = a[:, :1] + (a - a[:, :1] + 0.5) % 1 - 0.5
    return a - np.floor(a.min(1, keepdims=True))


def _parts(F, name, side=None):
    return [p for p in F.M.parts if p["name"] == name and (side is None or p["extra"].get("side") == side)]


def lay_coat(F, name, mat, low, high, z=0.0, lining=None):
    """The coat is open in front, so no triangle crosses the seam of the picture. lining: material of the side towards the legs."""
    for p in _parts(F, name):
        P = np.asarray(p["P"], float)
        a = np.arctan2(P[..., 0], P[..., 2] - z) % (2 * np.pi)
        mid = a.mean(1, keepdims=True)
        a = np.where(np.ptp(a, axis=1, keepdims=True) > np.pi, np.where(P[..., :1].mean(1, keepdims=True)[..., 0] > 0, 0.001, 2 * np.pi - 0.001), a) if mid.size else a
        v = (high - P[..., 1]) / (high - low)
        p["uv"] = np.stack([np.clip(a / (2 * np.pi), 0.0, 1.0), np.clip(v, 0.03, 0.99) * HALF], -1).astype(np.float32)
        p["mat"] = mat
        if lining:
            inside = (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * (P.mean(1) - [0, 0, z]) * [1, 0, 1]).sum(1) < 0
            q = {k: v[inside] if isinstance(v, np.ndarray) and len(v) == len(P) else v for k, v in p.items()}
            for k, v in list(p.items()):
                if isinstance(v, np.ndarray) and len(v) == len(P):
                    p[k] = v[~inside]
            q.update(mat=lining, uv=None, extra={k: v[inside] if isinstance(v, np.ndarray) and len(v) == len(P) else v for k, v in p["extra"].items()})
            p["extra"] = {k: v[~inside] if isinstance(v, np.ndarray) and len(v) == len(P) else v for k, v in p["extra"].items()}
            F.M.parts.append(q)


def lay_sleeve(F, name, mat, s, length):
    """length: metres along the arm, from the shoulder joint, that the lower half of the picture covers. The elbow bends it."""
    t = TAG[s]
    sh, el, wr = F.j("uarm_" + t), F.j("farm_" + t), F.j("hand_" + t)
    ua, fa, L = unit(el - sh), unit(wr - el), np.linalg.norm(el - sh)
    for p in _parts(F, name, t):
        P = np.asarray(p["P"], float)
        k = smoothstep(-0.03, 0.03, (P - el) @ unit(ua + fa))
        way = ((P - sh) @ ua) * (1 - k) + (L + (P - el) @ fa) * k
        c = sh + ua * np.clip((P - sh) @ ua, 0, L)[..., None]
        c = c * (1 - k[..., None]) + (el + fa * np.maximum((P - el) @ fa, 0)[..., None]) * k[..., None]
        q = (P - c) * [s, 1, 1]
        a = np.arctan2(q[..., 0], q[..., 2]) + np.pi
        p["uv"] = np.stack([np.clip(_turns(a) / (1 + OVER), 0.001, 0.999), HALF + np.clip(way / length, 0.01, 0.99) * HALF], -1).astype(np.float32)
        p["mat"] = mat


def plain(F, mat, spot=(0.008, 0.008)):
    for p in F.M.parts:
        if p["mat"] == mat and p["uv"] is None:
            p["uv"] = np.full(p["P"].shape[:2] + (2,), spot, np.float32)


def fleece(F, name, region, mat, path, normals, w=0.026, h=0.020, closed=False, seed=3, lump=0.13, sides=8, wave=0.055, tone=0.14, taper=0.0, sway=0.0, across=None, count=None, **k):
    """Soft roll along a path: an oval that swells and shrinks a little, never twice alike. w: half width across the border, h: half height
    along the normal. wave: metres from swell to swell. sway: metres the roll wanders along `across` (scalloped hem). count: points."""
    path = np.asarray(path, float)
    normals = np.broadcast_to(np.asarray(normals, float), path.shape)
    if count:
        q = np.concatenate([path, path[:1]]) if closed else path
        n_ = np.concatenate([normals, normals[:1]]) if closed else normals
        way = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
        t = np.linspace(0, way[-1], count, endpoint=not closed)
        path, normals = (np.stack([np.interp(t, way, g[:, i]) for i in range(3)], 1) for g in (q, n_))
    rng = np.random.default_rng(seed)
    n = len(path)
    way = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    knots = max(4, int(way[-1] / wave))
    swell = lambda: np.interp(way / way[-1] * knots, np.arange(knots + 1), (lambda r: np.r_[r, r[0]])(rng.uniform(-1, 1, knots))) if closed else np.interp(way / way[-1] * knots, np.arange(knots + 1), rng.uniform(-1, 1, knots + 1))
    s = np.stack([w * (1 + lump * swell()), h * (1 + lump * swell())], 1)
    if taper:
        s = s * np.clip(np.minimum(way, way[-1] - way) / taper, 0.45, 1)[:, None]
    if sway:
        path = path + np.asarray(across, float) * (sway * swell())[:, None]
    P, N = sweep(path, round_profile(sides), normals, closed=closed, scale=s, crease=85)
    near = np.linalg.norm(P.reshape(-1, 1, 3) - path[None], axis=-1).argmin(1)
    col = 1 - tone * np.clip(0.5 - 0.5 * (s[near, 1] / h - 1) / max(lump, 1e-6), 0, 1).reshape(P.shape[:2])
    F.add(name, region, mat, P, N, None, np.repeat(col[..., None], 3, -1), **k)
