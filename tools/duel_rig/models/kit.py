"""Shared modelling kit for the detailed duel fighters. Runs inside Blender (background mode).

Space is the game's: metres, +Y up, +Z is the way the fighter looks, -X is the fighter's right hand.

Two ways to make shapes:
  * fields: smooth blends of round bodies (faces, hands, cloth), turned into a mesh by OpenVDB, reduced by
    Blender and shaded with the exact normal of the field, so few triangles still look round
  * sheets and sweeps: armour plates, trims, straps, hair strands and capes from curves and surfaces

Every part keeps its name, material and the region the rig builder binds it to.
"""
import json
import math
import os
import sys

import bpy
import numpy as np

try:
    import openvdb
except ImportError:
    # Blender as a Python module keeps its own packages in a folder of its own.
    sys.path.append(os.path.join(bpy.utils.resource_path("LOCAL"), "python", "lib", "python%d.%d" % sys.version_info[:2], "site-packages"))
    import openvdb


def v3(*a):
    return np.array(a, float)


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def smoothstep(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def spline(points, t):
    """Catmull-Rom through `points` at parameters t in 0..1."""
    P = np.asarray(points, float)
    if P.ndim == 1:
        P = P[:, None]
        return spline(P, t)[..., 0]
    n = len(P) - 1
    x = np.clip(np.atleast_1d(np.asarray(t, float)), 0, 1) * n
    i = np.minimum(x.astype(int), n - 1)
    f = (x - i)[:, None]
    a, b, c, d = P[np.maximum(i - 1, 0)], P[i], P[i + 1], P[np.minimum(i + 2, n)]
    return 0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3)


def rot(axis, deg):
    a, c, s = unit(axis), math.cos(math.radians(deg)), math.sin(math.radians(deg))
    K = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]])
    return np.eye(3) + s * K + (1 - c) * K @ K


# ---------------------------------------------------------------- fields (negative inside)

def ball(p, c, r):
    """Ellipsoid; r is a number or three radii."""
    r = np.broadcast_to(np.asarray(r, float), (3,))
    q = (p - np.asarray(c, float)) / r
    k = np.linalg.norm(q, axis=-1)
    g = np.linalg.norm(q / r, axis=-1)
    return k * (k - 1) / np.maximum(g, 1e-6)


def turned(p, c, m):
    """Points in the frame of a shape centred on c and rotated by m."""
    return (p - np.asarray(c, float)) @ m + np.asarray(c, float)


def bone(p, a, b, ra, rb=None):
    """Capsule with two end radii."""
    rb = ra if rb is None else rb
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    t = np.clip(((p - a) @ d) / max(d @ d, 1e-12), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * d, axis=-1) - (ra + (rb - ra) * t)


def chain(p, pts, radii, k=0.0):
    """Capsules along a polyline."""
    out = None
    for i in range(len(pts) - 1):
        d = bone(p, pts[i], pts[i + 1], radii[i], radii[i + 1])
        out = d if out is None else (join(out, d, k) if k else np.minimum(out, d))
    return out


def box(p, c, half, r=0.0, m=None):
    q = p - np.asarray(c, float)
    if m is not None:
        q = q @ m
    q = np.abs(q) - (np.asarray(half, float) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r


def join(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def carve(a, b, k):
    """Takes b out of a with a soft edge."""
    return -join(-a, b, k)


def common(a, b, k):
    return -join(-a, -b, k)


def mirror(p):
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    return q


def fist(q, wrist):
    """Hand closed around a grip along y. q: hand space, palm at -x, knuckles at +z, thumb up. `wrist`: towards the arm."""
    d = box(q, (-0.0185, 0.000, -0.008), (0.0150, 0.0340, 0.0270), 0.0130)
    d = join(d, bone(q, wrist * 1.15, (-0.012, 0.0, -0.016), 0.0290, 0.0250), 0.016)
    d = join(d, ball(q, (-0.010, 0.020, -0.026), (0.018, 0.018, 0.018)), 0.012)
    fingers = None
    for y, r, f in ((0.0270, 0.0107, 1.00), (0.0092, 0.0112, 1.05), (-0.0088, 0.0108, 1.02), (-0.0262, 0.0096, 0.93)):
        g = chain(q, [v3(-0.0260, y, 0.0125 * f), v3(-0.0120, y - 0.0004, 0.0300 * f), v3(0.0120, y - 0.0010, 0.0275 * f), v3(0.0215, y - 0.0012, 0.0080), v3(0.0125, y - 0.0012, -0.0065)],
                  [r * 1.06, r * 1.04, r, r * 0.95, r * 0.86], 0.004)
        fingers = g if fingers is None else join(fingers, g, 0.0022)
    d = join(d, fingers, 0.0060)
    # The thumb locks over the first finger.
    thumb = chain(q, [v3(-0.012, 0.0240, -0.0300), v3(0.0080, 0.0375, -0.0200), v3(0.0240, 0.0370, 0.0020), v3(0.0240, 0.0310, 0.0200)], [0.0135, 0.0125, 0.0112, 0.0092], 0.005)
    return join(d, thumb, 0.0040)


def big_fist(q, wrist, grip=0.020, full=False):
    """Heavy cartoon fist: four fat fingers rolled around the grip, the thumb across them. Same space as `fist`.

    full: closes the hole of a hand that holds nothing.
    """
    d = ball(q, (-0.037, -0.001, -0.004), (0.025, 0.056, 0.044))
    d = join(d, bone(q, wrist * 1.25, (-0.030, 0.0, -0.010), 0.047, 0.036), 0.022)
    if full:
        d = join(d, bone(q, (0, -0.036, 0), (0, 0.034, 0), 0.024), 0.004)
    fingers = None
    for y, r, back in ((0.0400, 0.0160, -40), (0.0134, 0.0166, -48), (-0.0134, 0.0162, -44), (-0.0390, 0.0146, -34)):
        a = np.radians(np.linspace(188, back, 8))
        ring = np.stack([np.cos(a) * (grip + 0.0125), np.full(8, y), np.sin(a) * (grip + 0.0165)], 1)
        ring[0] += v3(-0.010, 0, 0)
        g = chain(q, ring, r * np.array([1.0, 1.10, 1.08, 1.02, 1.0, 1.0, 0.96, 0.88]))
        fingers = g if fingers is None else join(fingers, g, 0.0018)
    d = join(d, fingers, 0.0070)
    thumb = chain(q, [v3(-0.034, 0.018, -0.036), v3(-0.012, 0.032, -0.044), v3(0.018, 0.036, -0.036), v3(0.038, 0.034, -0.014)], [0.0215, 0.0190, 0.0175, 0.0150], 0.006)
    return join(d, thumb, 0.0045)


def reach(f, start, way, far=0.4, steps=26):
    """Where rays from inside the shape f leave it: (points, normals)."""
    start, way = np.broadcast_arrays(np.asarray(start, float), unit(way))
    lo, hi = np.zeros(way.shape[:-1]), np.full(way.shape[:-1], far)
    for _ in range(steps):
        mid = (lo + hi) / 2
        inside = f(start + way * mid[..., None]) < 0
        lo, hi = np.where(inside, mid, lo), np.where(inside, hi, mid)
    p = start + way * lo[..., None]
    n = unit(np.stack([f(p + e) - f(p - e) for e in np.eye(3) * 2e-3], -1))
    return p, n


# ---------------------------------------------------------------- parts

class Model:
    def __init__(self):
        self.parts = []
        self.guides = {}
        self.materials = {}

    def material(self, name, color, metallic, roughness, **extra):
        """Linear base colour; `texture` names a picture next to the model script."""
        self.materials[name] = {"color": color, "metallic": metallic, "roughness": roughness, **extra}

    def add(self, name, region, mat, P, N, uv=None, col=None, **extra):
        """P, N: (triangles, 3, 3). col: tint per corner, multiplied with the baked shading."""
        P, N = np.asarray(P, np.float32), np.asarray(N, np.float32)
        good = np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1) > 1e-10
        part = {"name": name, "region": region, "mat": mat, "P": P[good], "N": unit(N[good]).astype(np.float32),
                "uv": None if uv is None else np.asarray(uv, np.float32)[good],
                "col": None if col is None else np.asarray(col, np.float32)[good], "extra": extra}
        self.parts.append(part)
        return part

    def tris(self, prefix=""):
        return sum(len(p["P"]) for p in self.parts if p["name"].startswith(prefix))

    def save(self, path):
        arrays, meta = {}, []
        for i, p in enumerate(self.parts):
            arrays[f"P{i}"], arrays[f"N{i}"] = p["P"], p["N"]
            if p["uv"] is not None:
                arrays[f"U{i}"] = p["uv"]
            if p["col"] is not None:
                arrays[f"C{i}"] = p["col"]
            meta.append({"name": p["name"], "region": p["region"], "mat": p["mat"], **p["extra"]})
        guides = {k: np.asarray(v, float).tolist() for k, v in self.guides.items()}
        arrays["meta"] = np.frombuffer(json.dumps({"parts": meta, "guides": guides, "materials": self.materials}).encode(), np.uint8)
        np.savez_compressed(path, **arrays)
        groups = {}
        for p in self.parts:
            groups[p["region"]] = groups.get(p["region"], 0) + len(p["P"])
        print("MODEL", path, sum(groups.values()), "triangles", groups)


def corner_normals(P, crease=48.0, weld=5e-5):
    """Normals per corner: neighbours within the crease angle share one, large faces count more."""
    P = np.asarray(P, float)
    fn = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    un = unit(fn)
    keys = np.round(P.reshape(-1, 3) / weld).astype(np.int64)
    _, inv = np.unique(keys, axis=0, return_inverse=True)
    inv = inv.ravel()
    order = np.argsort(inv, kind="stable")
    starts = np.flatnonzero(np.r_[True, np.diff(inv[order]) > 0])
    out = np.zeros((len(inv), 3))
    limit = math.cos(math.radians(crease))
    for s, e in zip(starts, np.r_[starts[1:], len(order)]):
        c = order[s:e]
        f = c // 3
        near = (un[f] @ un[f].T) > limit
        out[c] = near.astype(float) @ fn[f]
    return unit(out).reshape(-1, 3, 3)


def grid_tris(G, flip=False, wrap_u=False, wrap_v=False):
    """Triangles of a (rows, columns, k) grid of values."""
    if wrap_v:
        G = np.concatenate([G, G[:1]], 0)
    if wrap_u:
        G = np.concatenate([G, G[:, :1]], 1)
    a, b, c, d = G[:-1, :-1], G[:-1, 1:], G[1:, 1:], G[1:, :-1]
    t1, t2 = (np.stack([a, b, c], 2), np.stack([a, c, d], 2)) if not flip else (np.stack([a, c, b], 2), np.stack([a, d, c], 2))
    return np.concatenate([t1.reshape(-1, 3, G.shape[-1]), t2.reshape(-1, 3, G.shape[-1])])


def outward(P, reference):
    """Turns a triangle soup inside out if it faces `reference` (a point inside)."""
    n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    return P if (n * (P.mean(1) - reference)).sum() > 0 else P[:, ::-1]


def field_mesh(f, lo, hi, cell, tris, normal_eps=None, shade=None, relax=2):
    """Mesh of f == 0 inside the box. `shade` may be a second, simpler field that gives the normals.

    Returns (P, N) with the triangles facing outwards.
    """
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    dim = np.ceil((hi - lo) / cell).astype(int) + 1
    ax = [lo[i] + cell * np.arange(dim[i]) for i in range(3)]
    D = np.empty(dim, np.float32)
    for i in range(0, dim[0], 12):
        g = np.stack(np.meshgrid(ax[0][i:i + 12], ax[1], ax[2], indexing="ij"), -1)
        D[i:i + 12] = f(g)
    # Closed even where the shape runs out of the box.
    for a in range(3):
        for e in (0, -1):
            s = [slice(None)] * 3
            s[a] = e
            D[tuple(s)] = np.maximum(D[tuple(s)], cell * 0.5)
    vdb = openvdb.FloatGrid(3.0 * cell)
    vdb.copyFromArray(np.clip(D, -3 * cell, 3 * cell))
    V, T, Q = vdb.convertToPolygons(0.0, 0.0)
    V = V * cell + lo
    F = np.concatenate([T, Q[:, [0, 1, 2]], Q[:, [0, 2, 3]]]) if len(T) else np.concatenate([Q[:, [0, 1, 2]], Q[:, [0, 2, 3]]])
    me = bpy.data.meshes.new("field")
    me.from_pydata(V.tolist(), [], F.tolist())
    ob = bpy.data.objects.new("field", me)
    bpy.context.scene.collection.objects.link(ob)
    if len(F) > tris:
        m = ob.modifiers.new("less", "DECIMATE")
        m.ratio = tris / len(F)
    got = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    got.calc_loop_triangles()
    V = np.empty(len(got.vertices) * 3, np.float32)
    got.vertices.foreach_get("co", V)
    V = V.reshape(-1, 3).astype(float)
    F = np.empty(len(got.loop_triangles) * 3, np.int32)
    got.loop_triangles.foreach_get("vertices", F)
    F = F.reshape(-1, 3)
    bpy.data.objects.remove(ob)
    eps = normal_eps or cell * 0.8

    def gradient(fn, p):
        g = np.stack([fn(p + e) - fn(p - e) for e in np.eye(3) * eps], -1)
        return g / (2 * eps)

    for _ in range(relax):
        g = gradient(f, V)
        V = V - g * np.clip(f(V) / np.maximum((g * g).sum(-1), 0.05), -cell, cell)[:, None]
    n = unit(gradient(shade or f, V))
    P, N = V[F], n[F]
    turn = (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * N.mean(1)).sum(1) < 0
    P[turn], N[turn] = P[turn][:, ::-1], N[turn][:, ::-1]
    return P, N


def sheet(G, thick, bevel=0.25, crease=50.0, back=True, center=None):
    """A plate with thickness from a (rows, columns, 3) grid of its outer face. The edge is rounded.

    back=False leaves out the inner face of plates that lie on the body. `center` is a point behind the plate.

    The outer side is the one the rows x columns cross product points to.
    """
    G = np.asarray(G, float)
    n = unit(np.cross(np.gradient(G, axis=1), np.gradient(G, axis=0)))
    if center is not None and (n * (G - np.asarray(center, float))).sum() < 0:
        G, n = G[:, ::-1], -n[:, ::-1]
    th = np.broadcast_to(np.asarray(thick, float), G.shape[:2])[..., None]
    outer, inner = G, G - n * th
    # Border loops: outer edge pulled in a little, a ridge, then the inner edge.
    r = [(0, c) for c in range(G.shape[1])] + [(i, G.shape[1] - 1) for i in range(1, G.shape[0])]
    r += [(G.shape[0] - 1, c) for c in range(G.shape[1] - 2, -1, -1)] + [(i, 0) for i in range(G.shape[0] - 2, 0, -1)]
    ix = tuple(np.array(r).T)
    out_dir = np.zeros_like(G)
    out_dir[0] += unit(G[0] - G[1])
    out_dir[-1] += unit(G[-1] - G[-2])
    out_dir[:, 0] += unit(G[:, 0] - G[:, 1])
    out_dir[:, -1] += unit(G[:, -1] - G[:, -2])
    o, i, e, t = outer[ix], inner[ix], unit(out_dir[ix]), th[ix]
    mid1, mid2 = o + (e * 0.75 - n[ix] * bevel) * t * 0.6, i + (e * 0.75 + n[ix] * bevel) * t * 0.6
    P = np.concatenate([grid_tris(outer, True)] + ([grid_tris(inner, False)] if back else []) + [grid_tris(np.stack([o, mid1, mid2, i]), False, wrap_u=True)])
    # The grid winding depends on the caller's axes; decide by the outer normal.
    f = grid_tris(outer, True)
    fn = np.cross(f[:, 1] - f[:, 0], f[:, 2] - f[:, 0])
    if (fn * grid_tris(n, True).mean(1)).sum() < 0:
        P = P[:, ::-1]
    return P, corner_normals(P, crease)


def frames(path, normals=None, closed=False):
    path = np.asarray(path, float)
    if closed:
        t = np.roll(path, -1, 0) - np.roll(path, 1, 0)
    else:
        t = np.gradient(path, axis=0)
    t = unit(t)
    if normals is None:
        n = [unit(np.cross(t[0], v3(0.3, 1, 0.2) if abs(t[0][1]) < 0.9 else v3(1, 0, 0)))]
        for i in range(1, len(t)):
            n.append(unit(n[-1] - t[i] * (n[-1] @ t[i])))
        n = np.array(n)
    else:
        n = np.broadcast_to(np.asarray(normals, float), path.shape)
        n = unit(n - t * (n * t).sum(-1, keepdims=True))
    return t, n, np.cross(t, n)


def sweep(path, profile, normals=None, closed=False, scale=None, cap=True, crease=50.0):
    """Moves a closed profile (k, 2: along the side, along the normal) down a path."""
    path, prof = np.asarray(path, float), np.asarray(profile, float)
    _, n, b = frames(path, normals, closed)
    s = np.ones((len(path), 2)) if scale is None else np.broadcast_to(np.asarray(scale, float).reshape(len(path), -1), (len(path), 2))
    R = path[:, None] + b[:, None] * (prof[None, :, :1] * s[:, None, :1]) + n[:, None] * (prof[None, :, 1:] * s[:, None, 1:])
    # Trims stand on a surface: a profile that starts and ends below it at the same depth has no underside.
    around = not (len(prof) > 4 and prof[0, 1] < 0 and prof[0, 1] == prof[-1, 1] and prof[0, 0] == -prof[-1, 0])
    P = grid_tris(R, False, wrap_u=around, wrap_v=closed)
    ref = grid_tris(np.broadcast_to(path[:, None], R.shape), False, wrap_u=around, wrap_v=closed)
    if ((np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])) * (P.mean(1) - ref.mean(1))).sum() < 0:
        P = P[:, ::-1]
    if cap and not closed:
        for e in (0, -1):
            ring, c = R[e], R[e].mean(0)
            fan = np.stack([np.broadcast_to(c, ring.shape), ring, np.roll(ring, -1, 0)], 1)
            axis = (path[e] - path[1 if e == 0 else -2])
            nn = np.cross(fan[:, 1] - fan[:, 0], fan[:, 2] - fan[:, 0])
            P = np.concatenate([P, fan if (nn @ axis).sum() > 0 else fan[:, ::-1]])
    return P, corner_normals(P, crease)


def half_round(w, h, n=5, foot=0.3):
    """Profile of a raised trim: flat below, round on top."""
    a = np.linspace(0, np.pi, n)
    top = np.stack([np.cos(a) * w / 2, np.sin(a) * h], 1)
    return np.concatenate([[[w / 2, -h * foot]], top, [[-w / 2, -h * foot]]])


def bar(w, h, bevel=0.25, foot=0.4):
    """Profile of a flat strap with bevelled upper edges."""
    b = min(w, h) * bevel
    return np.array([[w / 2, -h * foot], [w / 2, h - b], [w / 2 - b, h], [-w / 2 + b, h], [-w / 2, h - b], [-w / 2, -h * foot]])


def round_profile(n=8, squash=1.0):
    a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    return np.stack([np.cos(a), np.sin(a) * squash], 1)


def dome(c, n, r, h=None, sides=10, rings=3, up=None):
    """Rivet, stud or boss lying on a surface with normal n."""
    h = r * 0.6 if h is None else h
    n = unit(n)
    x = unit(np.cross(n, up if up is not None else (v3(0, 1, 0) if abs(n[1]) < 0.9 else v3(1, 0, 0))))
    y = np.cross(n, x)
    a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    G = []
    for k in range(rings + 1):
        t = k / rings * np.pi / 2
        rr = r * max(math.cos(t), 0.001)
        G.append(np.asarray(c) + (x * np.cos(a)[:, None] + y * np.sin(a)[:, None]) * rr + n * h * math.sin(t))
    P = outward(grid_tris(np.array(G), False, wrap_u=True), np.asarray(c, float) - n * r)
    return P, corner_normals(P, 60)


def solid(outline, depth, frame, bevel=0.2, crumple=0.0):
    """Extruded and bevelled flat shape (star, emblem, crossguard). outline (k, 2), frame = (origin, x, y, n)."""
    o, x, y, n = [np.asarray(q, float) for q in frame]
    K = np.asarray(outline, float)
    c = K.mean(0)
    inner = c + (K - c) * (1 - bevel)
    loops = [K, K, inner]
    lift = [-depth * 0.4, depth * 0.55, depth]
    R = np.array([o + l[:, :1] * x + l[:, 1:] * y + n * d for l, d in zip(loops, lift)])
    P = grid_tris(R, False, wrap_u=True)
    top = np.stack([np.broadcast_to(o + c[0] * x + c[1] * y + n * depth * (1 + crumple), R[2].shape), R[2], np.roll(R[2], -1, 0)], 1)
    nt = np.cross(top[:, 1] - top[:, 0], top[:, 2] - top[:, 0]) @ n
    top = top if nt.sum() > 0 else top[:, ::-1]
    side = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    if (side * (P.mean(1) - (o + c[0] * x + c[1] * y))).sum() < 0:
        P = P[:, ::-1]
    P = np.concatenate([P, top])
    return P, corner_normals(P, 30)


def strand(path, width, thick, normals, sides=8, steps=None, ridge=0.55, sharp=1.0, belly=0.35):
    """A lock of hair: a leaf-shaped tube with a soft ridge that runs out to a point."""
    path = np.asarray(path, float)
    steps = steps or 9
    t = np.linspace(0, 1, steps) ** 0.92
    c = spline(path, t)
    nn = spline(np.broadcast_to(np.asarray(normals, float), path.shape), t)
    w = spline(width, t) if np.ndim(width) else width * np.interp(t, [0, belly, 1], [0.62, 1.0, 0.0]) ** sharp
    h = spline(thick, t) if np.ndim(thick) else thick * np.interp(t, [0, belly, 1], [0.7, 1.0, 0.0])
    w, h = np.maximum(w, 0.0004), np.maximum(h, 0.0003)
    a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    # Lens with a raised spine: flat sides catch one light, the spine another.
    x = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.9
    y = np.sin(a)
    y = np.where(y > 0, y * (1 - ridge + ridge * (1 - np.abs(x))), y * 0.55)
    P, _ = sweep(c, np.stack([x, y], 1), nn, scale=np.stack([w, h], 1))
    return P, corner_normals(P, 75)


class Clumps:
    """Hair or fur modelled as one sculpted surface: flattened, pointed clumps along curves, melted together.

    Each clump remembers its course, so the finished surface gets picture coordinates that run with the hair:
    u across the clump, v from the root to the tip. The picture holds `strips` columns side by side.
    """

    def __init__(self, blend=0.002, strips=8, groove=0.10):
        self.items, self.blend, self.strips, self.groove = [], blend, strips, groove

    def add(self, path, w, h, center, strip=0, steps=14, tip=0.0, root=0.55, belly=0.38, grooves=1.5, normals=None, taper=(0.80, 0.42)):
        """w, h: half width and half thickness at the belly. `center`: point the clump's flat side looks at."""
        t = np.linspace(0, 1, steps) ** 0.95
        c = spline(path, t)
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
        env = np.interp(t, [0, belly * 0.4, belly, belly + (1 - belly) * 0.45, belly + (1 - belly) * 0.8, 1], [root, 0.5 + root / 2, 1.0, *taper, 0.04 + tip])
        self.items.append({"c": c, "n": n, "b": np.cross(d, n), "d": d, "t": t, "w": np.maximum(w * env, 0.0020), "h": np.maximum(h * env ** 0.75, 0.0020), "strip": strip,
                           "g": grooves, "lo": c.min(0) - w * 1.1, "hi": c.max(0) + w * 1.1})

    def _one(self, q, p, want=False):
        """Distance of the points p to clump q, and where along (0..1) and across (-1..1) they lie."""
        a, e = q["c"][:-1], q["c"][1:] - q["c"][:-1]
        f = np.clip(((p[:, None] - a) * e).sum(-1) / np.maximum((e * e).sum(-1), 1e-12), 0, 1)
        k = ((p[:, None] - a - f[..., None] * e) ** 2).sum(-1).argmin(1)
        f = f[np.arange(len(p)), k][:, None]

        def mix(v):
            v = v if v.ndim > 1 else v[:, None]
            return v[k] * (1 - f) + v[k + 1] * f

        r = p - mix(q["c"])
        w, h = mix(q["w"])[:, 0], mix(q["h"])[:, 0]
        x, y, z = (r * mix(q["b"])).sum(-1), (r * mix(q["n"])).sum(-1), (r * mix(q["d"])).sum(-1)
        m = np.sqrt((x / w) ** 2 + (y / h) ** 2 + (z / h) ** 2)
        g = np.sqrt((x / w ** 2) ** 2 + (y / h ** 2) ** 2 + (z / h ** 2) ** 2)
        s = m * (m - 1) / np.maximum(g, 1e-6)
        s = np.where(m < 0.05, -h, s)
        s = s + self.groove * h * (0.5 - 0.5 * np.cos(2 * np.pi * q["g"] * x / w)) * (y > 0) * np.clip(1.3 - np.abs(x / w), 0, 1)
        return (s, mix(q["t"])[:, 0], np.clip(x / w, -1, 1)) if want else s

    def field(self, base=None):
        def f(p):
            shape = p.shape[:-1]
            p = p.reshape(-1, 3)
            out = np.full(len(p), 0.05) if base is None else base(p)
            for q in self.items:
                near = np.flatnonzero(((p > q["lo"] - 0.012) & (p < q["hi"] + 0.012)).all(1))
                if len(near):
                    out[near] = join(out[near], self._one(q, p[near]), self.blend)
            return out.reshape(shape)
        return f

    def uv(self, P):
        """Picture coordinates of a triangle soup."""
        c = P.mean(1)
        best, own = np.full(len(P), 1e9), np.full(len(P), 0)
        for i, q in enumerate(self.items):
            near = np.flatnonzero(((c > q["lo"] - 0.012) & (c < q["hi"] + 0.012)).all(1))
            if len(near):
                s = self._one(q, c[near])
                win = s < best[near]
                best[near[win]], own[near[win]] = s[win], i
        uv = np.zeros((len(P), 3, 2))
        for i, q in enumerate(self.items):
            sel = np.flatnonzero(own == i)
            if len(sel):
                _, u, x = self._one(q, P[sel].reshape(-1, 3), True)
                uv[sel] = np.stack([(q["strip"] + 0.5 + x * 0.46) / self.strips, np.clip(u, 0.01, 0.99)], -1).reshape(-1, 3, 2)
        return uv


def moved(P, N, m=None, t=(0, 0, 0)):
    m = np.eye(3) if m is None else np.asarray(m, float)
    flip = np.linalg.det(m) < 0
    A, B = np.asarray(P) @ m.T + np.asarray(t), unit(np.asarray(N) @ m.T)
    return (A[:, ::-1], B[:, ::-1]) if flip else (A, B)


def flipped(P, N):
    """Mirror image across the middle of the body."""
    return moved(P, N, np.diag([-1.0, 1, 1]))


def planar_uv(P, lo, hi):
    """Front projection: x to u, y down to v. lo and hi are the picture's corners (x, y)."""
    u = (P[..., 0] - lo[0]) / (hi[0] - lo[0])
    v = (hi[1] - P[..., 1]) / (hi[1] - lo[1])
    return np.stack([u, v], -1)
