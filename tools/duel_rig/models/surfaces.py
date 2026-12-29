"""Shapes shared by the parts of the duel fighters: materials, plates with borders, locks of hair, folds, fists.

kit.py has the raw tools (fields, sheets, sweeps), this file what the builders in parts*.py are made of.
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *  # noqa: E402,F403

D = math.radians
TAG = {1: "l", -1: "r"}


# ---------------------------------------------------------------- materials

def linear(c):
    """sRGB hex to the linear colour a material wants."""
    if not isinstance(c, str):
        return list(c)
    v = [int(c.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in v]


def matte(c, rough=0.78, **k):
    """Cloth and leather. side_colour=True lets the duel paint it in the colour of the side."""
    return {"color": linear(c), "metallic": 0.0, "roughness": rough, **k}


def metal(c, rough=0.26, shine=0.88, **k):
    """Steel. The duel caps the metal look (DuelRig._prepare_materials), so tune the colour, not the shine."""
    return {"color": linear(c), "metallic": shine, "roughness": rough, **k}


def painted(texture, rough=0.6, glow=0.10, faces=1):
    """faces=4 for the picture of Head.paint(), which holds four expressions side by side."""
    return {"color": [1, 1, 1], "metallic": 0.0, "roughness": rough, "texture": texture, "glow": glow, **({"faces": faces} if faces > 1 else {})}


GOLD = metal([1.0, 0.50, 0.085], 0.30, 0.45, glow=0.06)


# ---------------------------------------------------------------- surfaces

def surface_normals(G, center=None):
    G = np.asarray(G, float)
    n = unit(np.cross(np.gradient(G, axis=1), np.gradient(G, axis=0)))
    if center is not None and (n * (G - np.asarray(center, float))).sum() < 0:
        n = -n
    return n


def at(G, u, v):
    """Point of a grid at u (0..1 across the columns) and v (0..1 down the rows)."""
    r, c = v * (G.shape[0] - 1), u * (G.shape[1] - 1)
    i, j = min(int(r), G.shape[0] - 2), min(int(c), G.shape[1] - 2)
    f, g = r - i, c - j
    return (G[i, j] * (1 - g) + G[i, j + 1] * g) * (1 - f) + (G[i + 1, j] * (1 - g) + G[i + 1, j + 1] * g) * f


def facing(P, normals):
    """Turns triangles so that they face along `normals` (same shape, one per corner)."""
    P = np.array(P, float)
    bad = (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * normals.mean(1)).sum(1) < 0
    P[bad] = P[bad][:, ::-1]
    return P


def rim(path, inward, normals, w, h, over=0.0015, closed=False, sink=0.004, crease=42):
    """Raised metal border: starts `over` outside the path, runs w inwards, stands h above the surface."""
    b = min(w * 0.28, h * 0.9)
    prof = np.array([(-over, -sink), (-over, h * 0.45), (-over + b, h), (w - b, h), (w, -h * 0.4)])
    p, i, n = (np.asarray(q, float) for q in (path, inward, normals))
    R = p[:, None] + i[:, None] * prof[None, :, :1] + n[:, None] * prof[None, :, 1:]
    out = n[:, None] * np.array([0.3, 0.6, 1, 1, 0.3])[None, :, None] + i[:, None] * np.array([-1, -0.8, -0.2, 0.2, 1])[None, :, None]
    P = facing(grid_tris(R, wrap_v=closed), grid_tris(out, wrap_v=closed))
    if not closed:
        for e, k in ((0, 1), (-1, -2)):
            fan = np.stack([np.broadcast_to(R[e, 0], R[e, 1:-1].shape), R[e, 1:-1], R[e, 2:]], 1)
            P = np.concatenate([P, facing(fan, np.broadcast_to(unit(p[e] - p[k]), fan.shape))])
    return P, corner_normals(P, crease)


def mitred(path, normals, rough, closed=False):
    """Directions square to a border line, lengthened at its corners so that a border keeps its width. rough: about inwards."""
    q = np.concatenate([path, path[:1]]) if closed else path
    d = unit(np.diff(q, axis=0))
    m = len(d)
    n, r = (unit(a[:m] + np.roll(a, -1, 0)[:m]) for a in (normals, rough))
    s = unit(np.cross(n, d))
    s = np.where((s * r).sum(-1, keepdims=True) < 0, -s, s)
    a, b = (np.roll(s, 1, 0), s) if closed else (np.concatenate([s[:1], s]), np.concatenate([s, s[-1:]]))
    return (a + b) / np.maximum(1 + (a * b).sum(-1, keepdims=True), 0.45)


def edge_path(G, n, edges):
    """Border runs of a grid as (path, inward, normals, closed). edges: any of t(op) b(ottom) l(eft) r(ight) column."""
    sides = {"t": [(0, j) for j in range(G.shape[1])], "r": [(i, G.shape[1] - 1) for i in range(G.shape[0])],
             "b": [(G.shape[0] - 1, j) for j in range(G.shape[1] - 1, -1, -1)], "l": [(i, 0) for i in range(G.shape[0] - 1, -1, -1)]}
    into = {"t": (1, 0), "b": (-1, 0), "l": (0, 1), "r": (0, -1)}
    order = "trbl"
    runs, k = [], 0
    if all(e in edges for e in order):
        runs, closed = [list(order)], True
    else:
        closed = False
        start = next(i for i in range(4) if order[i - 1] not in edges)
        for q in (order[(start + i) % 4] for i in range(4)):
            if q in edges:
                if k:
                    runs[-1].append(q)
                else:
                    runs.append([q])
            k = q in edges
    out = []
    for run in runs:
        way = {}
        for e in run:
            for i, j in sides[e]:
                a, b = into[e]
                way.setdefault((i, j), []).append(unit(G[i + a, j + b] - G[i, j]))
        ix = list(way)
        p, nn = np.array([G[i] for i in ix]), np.array([n[i] for i in ix])
        out.append((p, mitred(p, nn, np.array([unit(sum(w)) for w in way.values()]), closed), nn, closed))
    return out


# ---------------------------------------------------------------- hair

def even(path, t):
    """Points along a smooth line, t by its length: a short last step must not make a blunt end."""
    fine = spline(np.asarray(path, float), np.linspace(0, 1, 80))
    way = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(fine, axis=0), axis=1))])
    return np.stack([np.interp(t, way / way[-1], fine[:, i]) for i in range(3)], -1)


def lock(path, w, h, center=(0, 0, 0), strip=0, strips=8, steps=8, sides=5, root=0.55, belly=0.38, point=1.7, flat=0.35, normals=None, twist=0.0, open_=False):
    """One thick strand that runs out to a sharp point. Returns (P, N, uv, t) with t = 0 at the root and 1 at the tip.

    w, h: half width and height at the belly. center: point the flat underside looks at. point: below 1.5 the tip is
    long and thin, above 2 the lock stays full until just before its end. flat: depth of the underside as a share of h.
    open_: no underside, for locks that lie on a solid body and are never seen from behind.
    """
    t = np.linspace(0, 1, steps) ** 0.88
    c = even(path, t)
    d = unit(np.gradient(c, axis=0))
    if normals is None:
        n = [unit(c[0] - center)]
        for k in range(1, steps):
            out = unit(c[k] - center)
            grip = max(0.0, 1 - abs(out @ d[k]) * 1.25)
            out = out if out @ n[-1] > 0 else -out  # a curling tip must not turn over
            q = n[-1] * (1 - grip) + out * grip
            n.append(unit(q - d[k] * (q @ d[k])))
        n = np.array(n)
    else:
        n = np.broadcast_to(np.asarray(normals, float), c.shape)
    n = unit(n - d * (n * d).sum(-1, keepdims=True))
    b = np.cross(d, n)
    if twist:
        a = np.radians(twist) * t[:, None]
        n, b = n * np.cos(a) + b * np.sin(a), b * np.cos(a) - n * np.sin(a)
    env = np.where(t < belly, root + (1 - root) * np.sin(np.pi / 2 * np.clip(t / belly, 0, 1)), 1 - np.clip((t - belly) / (1 - belly), 0, 1) ** point)
    env = np.maximum(env, 0.004)
    a = np.linspace(0, np.pi, sides)
    top = np.stack([np.cos(a), np.sin(a) ** 0.85 - (0.5 * (np.sin(a) < 0.01) if open_ else 0)], 1)
    prof = top if open_ else np.concatenate([top, [(-0.62, -flat), (0.62, -flat)]])
    G = c[:, None] + b[:, None] * prof[None, :, :1] * (w * env)[:, None, None] + n[:, None] * prof[None, :, 1:] * (h * env ** 0.85)[:, None, None]
    T = np.broadcast_to(t[:, None], G.shape[:2])
    X = np.broadcast_to(prof[None, :, 0], G.shape[:2])
    A = grid_tris(np.concatenate([G, T[..., None], X[..., None]], -1), wrap_u=not open_)
    P = A[..., :3]
    mid = grid_tris(np.broadcast_to(c[:, None], G.shape), wrap_u=not open_)
    if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * (P.mean(1) - mid.mean(1))).sum() < 0:
        A = A[:, ::-1]
        P = A[..., :3]
    uv = np.stack([(strip + 0.5 + A[..., 4] * 0.46) / strips, np.clip(A[..., 3], 0.01, 0.99)], -1)
    return P, corner_normals(P, 72), uv, A[..., 3]


class Locks:
    """Collects locks and adds them as one part."""

    def __init__(self, strips=8, seed=5):
        self.items, self.strips, self.rng = [], strips, np.random.default_rng(seed)

    def add(self, path, w, h=None, strip=None, **k):
        pick = strip if strip is not None and np.ndim(strip) == 0 else int(self.rng.choice(strip if strip is not None else self.strips))
        self.items.append(lock(path, w, h or w * 0.55, strip=pick, strips=self.strips, **k))

    def arrays(self):
        return [np.concatenate([q[i] for q in self.items]) for i in range(4)]


# ---------------------------------------------------------------- cloth

def loop_field(p, path, radii):
    """Distance to a closed tube with changing thickness."""
    a, b = np.asarray(path, float), np.roll(path, -1, 0)
    r, q = np.asarray(radii, float), np.roll(radii, -1)
    e = b - a
    shape = p.shape[:-1]
    p = p.reshape(-1, 3)
    t = np.clip(((p[:, None] - a) * e).sum(-1) / np.maximum((e * e).sum(-1), 1e-12), 0, 1)
    d = np.sqrt(((p[:, None] - a - t[..., None] * e) ** 2).sum(-1)) - (r + (q - r) * t)
    return d.min(1).reshape(shape)


def cloth_roll(rx, rz, y, front=0.0, back=0.0, side=0.0, z=0.0, r=0.028, r_front=None, r_back=None, tilt=0.0, point=0.0, count=36, turn=0.0):
    """Path and radii of one thick fold round the neck. front, back, side: how far it sinks there; point: V shape behind;
    tilt: higher on the left; turn: degrees the lowest front point moves to the left."""
    a = np.linspace(0, 2 * np.pi, count, endpoint=False)
    s, c = np.sin(a), np.cos(a)
    f = np.clip(np.cos(a - D(turn)), 0, 1) ** 1.5
    g = np.clip(-c, 0, 1)
    g = (1 - point) * g ** 1.5 + point * np.clip(1 - np.abs(np.angle(np.exp(1j * (a - np.pi)))) / D(75), 0, 1)
    path = np.stack([rx * s, y - front * f - back * g - side * np.abs(s) ** 2 + tilt * s, rz * c + z], 1)
    return path, r + ((r if r_front is None else r_front) - r) * f + ((r if r_back is None else r_back) - r) * g


# ---------------------------------------------------------------- hands

def closed_fist(q, wrist, grip=0.0145, full=False):
    """Fist round a grip along y, thumb across it. x: palm side of the body, y: towards the thumb, z: away from the arm.

    Returns the field and the depth of the furrows between the fingers (0..1), for a darker tint. wrist: where the arm
    comes from, in this space. full: nothing in the hand.
    """
    g = grip
    d = box(q, (-g - 0.0075, 0.000, -0.012), (0.0135, 0.0370, 0.0280), 0.0120)
    d = join(d, bone(q, wrist, (-g * 0.5, 0.0, -0.022), 0.0265, 0.0290), 0.018)
    d = join(d, ball(q, (-0.002, 0.026, -0.030), (0.018, 0.020, 0.024)), 0.014)
    if full:
        d = join(d, bone(q, (0, -0.030, 0), (0, 0.034, 0), g + 0.004), 0.004)
    near = []
    for y, r, f in ((0.0270, 0.0112, 1.00), (0.0085, 0.0118, 1.07), (-0.0105, 0.0114, 1.03), (-0.0285, 0.0101, 0.92)):
        o = g + 0.0085
        near.append(chain(q, [v3(-o - 0.004, y, 0.004), v3(-o * 0.72, y, o * 1.02 * f), v3(o * 0.66, y - 0.0005, o * 1.05 * f), v3(o * 1.08, y - 0.0008, 0.0015), v3(o * 0.52, y - 0.0008, -o * 0.62)],
                          [r * 1.02, r * 1.08, r * 1.02, r * 0.98, r * 0.86], 0.004))
    near = np.stack(near, -1)
    fingers = near[..., 0]
    for k in range(1, 4):
        fingers = join(fingers, near[..., k], 0.0030)
    two = np.sort(near, -1)
    furrow = np.clip(1 - (two[..., 1] - two[..., 0]) / 0.0048, 0, 1) * smoothstep(-0.012, 0.004, q[..., 2] + 0.5 * np.abs(q[..., 0]))
    d = join(d, fingers, 0.0050)
    # The thumb rises from the wrist, crosses the grip above the first finger and comes round its front.
    o = g + 0.0095
    if full:  # an empty fist: the thumb lies over the fingers
        path = [v3(-0.002, 0.030, -0.036), v3(o * 0.95, 0.036, -0.018), v3(o * 1.45, 0.028, 0.006), v3(o * 1.10, 0.014, o * 1.30), v3(o * 0.20, 0.006, o * 1.62)]
    else:
        path = [v3(-0.002, 0.030, -0.036), v3(o * 0.75, 0.0425, -0.022), v3(o * 1.12, 0.0455, 0.004), v3(o * 0.62, 0.0455, o * 0.98), v3(-o * 0.12, 0.0440, o * 1.16)]
    thumb = chain(q, path, [0.0150, 0.0138, 0.0128, 0.0122, 0.0098], 0.006)
    furrow = np.maximum(furrow, np.clip(1 - np.abs(thumb - d) / 0.004, 0, 1) * (q[..., 1] > 0.018))
    return join(d, thumb, 0.0024), furrow
