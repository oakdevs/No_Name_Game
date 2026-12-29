"""Kit for the scenery of the 3D duels. Runs with Blender as a Python module (background mode).

A prop is a list of parts in the game's space: metres, +Y up, +Z towards the camera, base at y = 0. A standing fighter
is about 1.05 m tall. Two kinds of surface share one picture per prop:

  * solids: a smooth field (see tools/duel_rig/models/kit.py) becomes a mesh with few triangles; its picture and normal
    map are painted from the full detail of the field, texel by texel
  * swatches: plates, blocks, leaves and blades that all lie on the same small painted patch

Vertex colour: rgb multiplies the picture (light that reaches the corner, and a tint), alpha is how far the wind moves it.
Picture: alpha 1 = lit surface, 0 = glows by itself.
"""
import json
import os
import struct
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "duel_rig", "models"))
import kit as K  # noqa: E402
from kit import ball, bone, box, chain, common, carve, corner_normals, grid_tris, join, rot, smoothstep, spline, turned, unit, v3  # noqa: E402,F401

OUT = os.path.join(HERE, "..", "..", "assets", "models", "duel", "scenery")


# ---------------------------------------------------------------- noise

def _hash(ix, iy, iz, seed):
    h = (ix.astype(np.uint32) * np.uint32(374761393) + iy.astype(np.uint32) * np.uint32(668265263)
         + iz.astype(np.uint32) * np.uint32(2147483647) + np.uint32(seed * 974711 + 12345))
    h = (h ^ (h >> np.uint32(13))) * np.uint32(1274126177)
    h = h ^ (h >> np.uint32(16))
    h = (h ^ (h >> np.uint32(15))) * np.uint32(2246822519)
    return (h ^ (h >> np.uint32(13))).astype(np.float64) / 4294967295.0


def noise(p, freq=1.0, seed=0):
    """Smooth random values, about -1 to 1."""
    p = np.asarray(p, float) * freq
    i = np.floor(p).astype(np.int64)
    f = p - i
    u = f * f * f * (f * (f * 6 - 15) + 10)
    out = 0.0
    for dx in (0, 1):
        wx = u[..., 0] if dx else 1 - u[..., 0]
        for dy in (0, 1):
            wy = u[..., 1] if dy else 1 - u[..., 1]
            for dz in (0, 1):
                wz = u[..., 2] if dz else 1 - u[..., 2]
                out = out + wx * wy * wz * _hash(i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz, seed)
    return out * 2 - 1


def fbm(p, freq=1.0, octaves=4, seed=0, gain=0.5):
    out, amp, total = 0.0, 1.0, 0.0
    for o in range(octaves):
        out = out + amp * noise(p, freq * 2.03 ** o, seed + o * 17)
        total += amp
        amp *= gain
    return out / total


def cells(p, freq=1.0, seed=0, way=False):
    """Distances to the nearest and second nearest of scattered points, and a random number of the nearest.

    way: also the vector from the nearest point to p, in cell sizes."""
    p = np.asarray(p, float) * freq
    i = np.floor(p).astype(np.int64)
    f1 = np.full(p.shape[:-1], 9.0)
    f2 = np.full(p.shape[:-1], 9.0)
    who = np.zeros(p.shape[:-1])
    off = np.zeros(p.shape)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                c = [i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz]
                q = np.stack([c[k] + _hash(*c, seed + 101 * (k + 1)) for k in range(3)], -1)
                d = np.linalg.norm(q - p, axis=-1)
                near = d < f1
                f2 = np.where(near, f1, np.minimum(f2, d))
                who = np.where(near, _hash(*c, seed + 7), who)
                if way:
                    off = np.where(near[..., None], p - q, off)
                f1 = np.where(near, d, f1)
    return (f1, f2, who, off) if way else (f1, f2, who)


def lerp(a, b, t):
    t = np.asarray(t, float)
    a, b = np.asarray(a, float), np.asarray(b, float)
    if a.ndim or b.ndim:
        t = t[..., None]
    return a + (b - a) * t


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float) / 255.0


def ramp(t, *stops):
    """Colour ramp: stops are (position, "#rrggbb")."""
    x = [s[0] for s in stops]
    c = np.array([rgb(s[1]) for s in stops])
    t = np.asarray(t, float)
    return np.stack([np.interp(t, x, c[:, k]) for k in range(3)], -1)


# ---------------------------------------------------------------- shapes

def lathe(profile, sides=16, center=(0, 0, 0), squash=1.0, crease=40.0, wobble=None, up=1.0, uv=(1, 1), caps=True, arc=None):
    """Turned body from (radius, height) pairs, bottom to top. Returns P, N, UV (u around, v along, 0 at the top)."""
    prof = np.asarray(profile, float)
    a = np.linspace(0, 2 * np.pi, sides + 1) if arc is None else np.linspace(*arc, sides + 1)
    r, h = prof[:, 0], prof[:, 1]
    R = np.broadcast_to(r[:, None], (len(r), sides + 1)).copy()
    if wobble is not None:
        R = R * wobble(a[None], h[:, None])
    G = np.stack([np.sin(a)[None] * R, np.broadcast_to(h[:, None] * up, R.shape), np.cos(a)[None] * R * squash], -1) + np.asarray(center, float)
    along = np.r_[0, np.cumsum(np.hypot(np.diff(r), np.diff(h)))]
    along = 1 - along / max(along[-1], 1e-9)
    T = np.stack([np.broadcast_to(np.linspace(0, uv[0], sides + 1)[None], R.shape), np.broadcast_to(along[:, None] * uv[1], R.shape)], -1)
    P, U = grid_tris(G, False), grid_tris(T, False)
    good = np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1) > 1e-9
    P, U = P[good], U[good]
    n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    c = P.mean(1) - np.asarray(center, float)
    if (n[:, 0] * c[:, 0] + n[:, 2] * c[:, 2]).sum() < 0:
        P, U = P[:, ::-1], U[:, ::-1]
    return P, corner_normals(P, crease), U


def tube(path, radius, sides=8, steps=None, crease=60.0, squash=1.0, cap=True, turn=0.0):
    """Round body along a curve, u around and v along. radius: one per given point."""
    path = np.asarray(path, float)
    steps = steps or len(path)
    t = np.linspace(0, 1, steps)
    c = spline(path, t)
    r = spline(np.asarray(radius, float), t) if np.ndim(radius) else np.full(steps, float(radius))
    _, n, b = K.frames(c)
    a = np.linspace(0, 2 * np.pi, sides + 1) + turn
    G = c[:, None] + (n[:, None] * np.cos(a)[None, :, None] + b[:, None] * np.sin(a)[None, :, None] * squash) * r[:, None, None]
    T = np.stack(np.broadcast_arrays(np.linspace(0, 1, sides + 1)[None], t[:, None]), -1)
    P, U = grid_tris(G), grid_tris(T)
    ref = grid_tris(np.broadcast_to(c[:, None], G.shape))
    if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * (P.mean(1) - ref.mean(1))).sum() < 0:
        P, U = P[:, ::-1], U[:, ::-1]
    if cap:
        for e, s in ((0, 1), (-1, -2)):
            if r[e] < 0.004:
                continue
            ring = G[e, :-1]
            fan = np.stack([np.broadcast_to(c[e] + (c[e] - c[s]) * 0.0, ring.shape), ring, np.roll(ring, -1, 0)], 1)
            ft = np.broadcast_to(np.array([[0.5, float(e != 0)]] * 3), (len(ring), 3, 2))
            if (np.cross(fan[:, 1] - fan[:, 0], fan[:, 2] - fan[:, 0]) @ (c[e] - c[s])).sum() < 0:
                fan = fan[:, ::-1]
            P, U = np.concatenate([P, fan]), np.concatenate([U, ft])
    return P, corner_normals(P, crease), U


def stone(c, size, m=None, bevel=0.03, rng=None, rough=0.0):
    """A block with rounded edges, 44 triangles. UV: every face fills the unit square, edges fold over its border.

    Returns P, N, UV and per triangle the size (width, height) of the face it belongs to and the face's axis.
    """
    h = np.asarray(size, float) / 2
    b = min(bevel, h.min() * 0.45)
    signs = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], float)
    jit = np.zeros((8, 3)) if rng is None else rng.uniform(-1, 1, (8, 3)) * rough

    def corner(s, axis):
        """Corner point of the face `axis` next to the box corner with signs s."""
        q = s * h
        for k in range(3):
            if k != axis:
                q[k] -= s[k] * b
        i = int((s[0] + 1) * 2 + (s[1] + 1) + (s[2] + 1) / 2)
        return q + jit[i]
    P, U, F = [], [], []

    def quad(pts, uvs, face, out):
        pts, uvs = np.array(pts), np.array(uvs)
        for t in ((0, 1, 2), (0, 2, 3)) if len(pts) == 4 else ((0, 1, 2),):
            p, u = pts[list(t)], uvs[list(t)]
            if np.cross(p[1] - p[0], p[2] - p[0]) @ out < 0:
                p, u = p[::-1], u[::-1]
            P.append(p)
            U.append(u)
            F.append(face)
    ax = {0: (2, 1), 1: (0, 2), 2: (0, 1)}

    def place(s, axis):
        """UV of that corner on its own face."""
        i, j = ax[axis]
        e = [b / (2 * h[i]), b / (2 * h[j])]
        side = s[axis] if axis == 0 else 1
        return [0.5 + s[i] * (0.5 - e[0]) * (-side if axis == 0 else 1), 0.5 - s[j] * (0.5 - e[1])]

    def past(s, axis):
        """UV on the face's border, for the strip that runs over the edge."""
        i, j = ax[axis]
        side = s[axis] if axis == 0 else 1
        return [0.5 + s[i] * 0.5 * (-side if axis == 0 else 1), 0.5 - s[j] * 0.5]
    for axis in range(3):
        i, j = ax[axis]
        for s0 in (-1, 1):
            s = np.zeros(3)
            s[axis] = s0
            ring = []
            for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                q = s.copy()
                q[i], q[j] = x, y
                ring.append(q)
            quad([corner(q, axis) for q in ring], [place(q, axis) for q in ring], axis, s)
    for axis in range(3):          # edges run along `axis`
        i, j = [k for k in range(3) if k != axis]
        for x in (-1, 1):
            for y in (-1, 1):
                q0, q1 = np.zeros(3), np.zeros(3)
                q0[[axis, i, j]], q1[[axis, i, j]] = (-1, x, y), (1, x, y)
                own = i if i != 1 else j
                other = j if own == i else i
                # The strip belongs to the upright face, stretched over its rim.
                quad([corner(q0, own), corner(q1, own), corner(q1, other), corner(q0, other)],
                     [place(q0, own), place(q1, own), past(q1, own), past(q0, own)], own, q0 + q1)
    for s in signs:
        quad([corner(s, 0), corner(s, 1), corner(s, 2)], [place(s, 2), past(s, 2), place(s, 2)], 2, s)
    P = np.array(P)
    N = corner_normals(P, 100)
    if m is not None:
        P, N = P @ np.asarray(m).T, N @ np.asarray(m).T
    ext = {0: (size[2], size[1]), 1: (size[0], size[2]), 2: (size[0], size[1])}
    return P + np.asarray(c, float), N, np.array(U), np.array([ext[f] for f in F]), np.array(F)


def leaf(base, tip, side, width, bend=0.0, rows=3, fold=0.25, shape=((0, 0.12), (0.45, 1.0), (1, 0.0)), up=None):
    """A leaf or petal: curved strip with a fold along the middle. v runs from the stem (1) to the point (0)."""
    base, tip, side = np.asarray(base, float), np.asarray(tip, float), unit(side)
    d = tip - base
    n = unit(np.cross(side, d)) if up is None else unit(up)
    t = np.linspace(0, 1, rows + 1)
    mid = base + d * t[:, None] + n * (bend * np.linalg.norm(d) * 4 * t * (1 - t))[:, None]
    w = np.interp(t, [s[0] for s in shape], [s[1] for s in shape]) * width / 2
    G = np.stack([mid - side * w[:, None] - n * (w * fold)[:, None], mid, mid + side * w[:, None] - n * (w * fold)[:, None]], 1)
    T = np.stack(np.broadcast_arrays(np.array([0.0, 0.5, 1.0])[None], (1 - t)[:, None]), -1)
    P, U = grid_tris(G), grid_tris(T)
    good = np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1) > 1e-10
    P, U = P[good], U[good]
    f = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    if (f @ n).sum() < 0:
        P, U = P[:, ::-1], U[:, ::-1]
    return P, corner_normals(P, 80), U


def merge(*soups):
    return tuple(np.concatenate([s[i] for s in soups]) for i in range(len(soups[0])))


def moved(soup, m=None, t=(0, 0, 0), s=1.0):
    m = np.eye(3) if m is None else np.asarray(m, float)
    return (np.asarray(soup[0]) * s @ m.T + np.asarray(t, float), np.asarray(soup[1]) @ m.T) + tuple(soup[2:])


# ---------------------------------------------------------------- props

class Prop:
    def __init__(self, name, size=1024, normal=0):
        """size: edge of the picture; normal: edge of the normal map, 0 for none."""
        self.name, self.size, self.normal = name, size, normal
        self.parts, self.swatches = [], []

    # -- swatches
    def swatch(self, rect, paint):
        """rect: x, y, width, height in the picture (0 to 1). paint(u, v) gives colours, optionally with alpha."""
        self.swatches.append((rect, paint))
        return rect

    def add(self, soup, rect, tint=1.0, wind=0.0, lit=None):
        """A soup whose UV lie in 0..1 of the swatch `rect`. tint, wind: numbers or one per corner."""
        P, N, U = soup[:3]
        # Half a texel and a bit, so that small versions of the picture do not mix with the neighbours.
        e = 3.0 / self.size
        r = np.asarray(rect, float)
        uv = r[:2] + e + np.clip(U, 0, 1) * (r[2:] - 2 * e)
        col = np.ones(P.shape[:2] + (3,)) * (np.asarray(tint, float) if np.ndim(tint) != 2 else np.asarray(tint, float)[..., None])
        self.parts.append({"P": P, "N": N, "U": uv, "C": col, "W": np.broadcast_to(np.asarray(wind, float), P.shape[:2]).copy(), "solid": None, "lit": lit})

    # -- solids
    def solid(self, field, lo, hi, cell, tris, rect, paint, detail=None, tint=1.0, bottom=True, relax=2, angle=60):
        """Mesh of `field`; `detail` is the same shape with everything too small for triangles.

        paint(p, n, light, edge) gives the colour of points on the surface: `light` 0..1 is how open the place is,
        `edge` -1..1 tells hollows from ridges.
        """
        P, N = K.field_mesh(field, lo, hi, cell, tris, relax=relax)
        if bottom:
            # What nobody sees: the flat underside.
            keep = ~((P[..., 1].max(1) < 0.015) & (N[..., 1].mean(1) < -0.5))
            P, N = P[keep], N[keep]
        U = unwrap(P, angle)
        r = np.asarray(rect, float)
        self.parts.append({"P": P, "N": N, "U": r[:2] + U * r[2:], "C": np.ones(P.shape) * tint, "W": np.zeros(P.shape[:2]),
                           "solid": (detail or field, paint, rect), "lit": None})

    def tris(self):
        return sum(len(p["P"]) for p in self.parts)

    # -- finishing
    def shade(self, reach=0.45, strength=0.75, rays=40, ground=True):
        """Light that reaches each corner, from rays against the prop itself and the ground."""
        P = np.concatenate([p["P"] for p in self.parts])
        N = np.concatenate([p["N"] for p in self.parts])
        tree = BVHTree.FromPolygons([tuple(v) for v in P.reshape(-1, 3)], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(len(P))])
        i = np.arange(rays) + 0.5
        phi, z = np.pi * (1 + 5 ** 0.5) * i, 1 - i / rays
        dirs = np.stack([np.sqrt(1 - z * z) * np.cos(phi), np.sqrt(1 - z * z) * np.sin(phi), z], 1)
        dirs = unit(dirs + [0, 0, 0.15])
        mid = P.mean(1, keepdims=True)
        V, M = (P + (mid - P) * 0.04).reshape(-1, 3), unit(N.reshape(-1, 3))
        keys, inv = np.unique(np.round(np.concatenate([V, M * 0.3], 1), 3), axis=0, return_inverse=True)
        first = np.zeros(len(keys), int)
        first[inv.ravel()] = np.arange(len(V))
        out = np.empty(len(keys))
        for k, j in enumerate(first):
            n = M[j]
            x = unit(np.cross(n, [0.3, 1, 0.2] if abs(n[1]) < 0.9 else [1, 0, 0]))
            y = np.cross(n, x)
            D = dirs @ np.stack([x, y, n])
            o = Vector(V[j] + n * 0.004)
            hit = 0.0
            for d in D:
                h = tree.ray_cast(o, Vector(d), reach)
                far = h[3] if h[0] is not None else None
                if ground and d[1] < -0.02:
                    g = V[j][1] / -d[1]
                    if g < reach and (far is None or g < far):
                        far = max(g, 0.0) * 1.6 + 0.12
                if far is not None:
                    hit += max(0.0, 1 - far / reach) ** 0.5
            out[k] = 1 - strength * hit / rays
        light = out[inv.ravel()].reshape(-1, 3)
        at = 0
        for p in self.parts:
            k = len(p["P"])
            p["C"] = p["C"] * (light[at:at + k] if p["lit"] is None else 1 - (1 - light[at:at + k]) * p["lit"])[..., None]
            at += k

    def picture(self, paint_of=None, normals=True):
        """Paints the picture and the normal map. paint_of: other paints for a variant, by index of the solid."""
        n = self.size
        img = np.zeros((n, n, 4))
        img[..., 3] = 1
        done = np.zeros((n, n), bool)
        bump = None
        for rect, paint in self.swatches:
            x0, y0 = int(round(rect[0] * n)), int(round(rect[1] * n))
            w, h = int(round(rect[2] * n)), int(round(rect[3] * n))
            u, v = np.meshgrid((np.arange(w) + 0.5) / w, (np.arange(h) + 0.5) / h)
            c = np.asarray(paint(u, v), float)
            img[y0:y0 + h, x0:x0 + w, :c.shape[-1]] = c
            done[y0:y0 + h, x0:x0 + w] = True
        solids = [p for p in self.parts if p["solid"]]
        if self.normal and normals:
            bump = np.zeros((n, n, 3))
            bump[..., 2] = 1
        for si, p in enumerate(solids):
            field, paint, rect = p["solid"]
            paint = (paint_of or {}).get(si, paint)
            tri, ix, iy, w = raster(p["U"], n)
            q = (p["P"][tri] * w[..., None]).sum(1)
            nn = unit((p["N"][tri] * w[..., None]).sum(1))
            size = np.ptp(p["P"].reshape(-1, 3), axis=0).max()
            fine = max(size / n * 1.5, 0.0015)
            out = np.empty((len(q), 4))
            deep = np.empty((len(q), 3))
            for s in range(0, len(q), 60000):
                e = slice(s, s + 60000)
                a, b = q[e], nn[e]
                # Down to the detailed surface along the normal of the plain one.
                f0 = field(a)
                a = a - b * np.clip(f0, -0.05, 0.05)[:, None]
                g = np.stack([field(a + d) - field(a - d) for d in np.eye(3) * fine], -1)
                g = unit(g)
                open_, total = 0.0, 0.0
                for d, k in ((0.015, 1.0), (0.04, 1.0), (0.10, 1.0), (0.22, 0.8)):
                    open_ = open_ + k * np.clip(field(a + b * d) / d, -0.2, 1)
                    total += k
                edge = np.clip((field(a + b * 0.012) - 0.012 + field(a - b * 0.012) + 0.012) / 0.012, -1, 1)
                c = np.asarray(paint(a, g, np.clip(open_ / total, 0, 1), edge), float)
                out[e, :3] = c[..., :3]
                out[e, 3] = c[..., 3] if c.shape[-1] == 4 else 1.0
                deep[e] = g
            img[iy, ix] = out
            done[iy, ix] = True
            if bump is not None:
                T, S = tangents(p)
                t = (T[tri] * w[..., None]).sum(1)
                t = unit(t - nn * (t * nn).sum(-1, keepdims=True))
                bt = np.cross(nn, t) * S[tri][:, None]
                bump[iy, ix] = unit(np.stack([(deep * t).sum(-1), (deep * bt).sum(-1), np.maximum((deep * nn).sum(-1), 0.2)], -1))
        img = bleed(img, done)
        if bump is not None:
            bump = bleed(bump, done)
        return img, bump

    def save(self, name=None, variants=None, mesh=True, look=True):
        """Writes <name>.glb, <name>.png and <name>_n.png, and pictures for `variants`: {name: {solid: paint}}."""
        os.makedirs(OUT, exist_ok=True)
        name = name or self.name
        if mesh:
            write_glb(os.path.join(OUT, name + ".glb"), name, self.parts)
        if look:
            for n, paints in {name: None, **(variants or {})}.items():
                img, bump = self.picture(paints, n == name)
                a = np.clip(img * 255 + 0.5, 0, 255).astype(np.uint8)
                Image.fromarray(a if (a[..., 3] < 255).any() else a[..., :3]).save(os.path.join(OUT, n + ".png"))
                if bump is not None:
                    b = Image.fromarray(np.clip(bump * 127.5 + 128, 0, 255).astype(np.uint8))
                    if self.normal != self.size:
                        b = b.resize((self.normal, self.normal), Image.BOX)
                    b.save(os.path.join(OUT, n + "_n.png"))
        lo = np.min([p["P"].min((0, 1)) for p in self.parts], 0)
        hi = np.max([p["P"].max((0, 1)) for p in self.parts], 0)
        print("PROP %-14s %5d triangles, size %s" % (name, self.tris(), np.round(hi - lo, 2)), flush=True)


def unwrap(P, angle=60):
    """UV of a triangle soup by Blender's smart projection, in 0..1."""
    keys, inv = np.unique(np.round(P.reshape(-1, 3), 5), axis=0, return_inverse=True)
    me = bpy.data.meshes.new("u")
    F = inv.reshape(-1, 3)
    ok = (F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])
    me.from_pydata(keys.tolist(), [], F[ok].tolist())
    ob = bpy.data.objects.new("u", me)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    me.uv_layers.new(name="u")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=np.radians(angle), island_margin=0.006, area_weight=0.3, correct_aspect=False, scale_to_bounds=False)
    # Its own packing leaves most of the picture empty.
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=0.004, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    uv = np.empty(len(me.loops) * 2, np.float32)
    me.uv_layers.active.data.foreach_get("uv", uv)
    U = np.zeros(P.shape[:2] + (2,))
    # from_pydata keeps the order of faces and corners.
    U[ok] = uv.reshape(-1, 3, 2)
    bpy.data.objects.remove(ob)
    lo, hi = U[ok].reshape(-1, 2).min(0), U[ok].reshape(-1, 2).max(0)
    print("  picture used: %d %%" % (100 * np.abs((U[:, 1, 0] - U[:, 0, 0]) * (U[:, 2, 1] - U[:, 0, 1]) - (U[:, 1, 1] - U[:, 0, 1]) * (U[:, 2, 0] - U[:, 0, 0])).sum() / 2 / np.prod(hi - lo)))
    return np.clip((U - lo) / (hi - lo), 0, 1)


def raster(U, n, grow=0.75):
    """Texels whose middle lies in a triangle (a little grown): triangle, x, y, weights."""
    T, X, Y, W = [], [], [], []
    for t, uv in enumerate(U * n):
        lo = np.maximum(np.floor(uv.min(0) - grow).astype(int), 0)
        hi = np.minimum(np.ceil(uv.max(0) + grow).astype(int), n - 1)
        if (hi < lo).any():
            continue
        x, y = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
        a, b, c = uv
        d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(d) < 1e-9:
            continue
        px, py = x + 0.5, y + 0.5
        w1 = ((px - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (py - a[1])) / d
        w2 = ((b[0] - a[0]) * (py - a[1]) - (px - a[0]) * (b[1] - a[1])) / d
        w0 = 1 - w1 - w2
        e = grow * np.array([np.hypot(*(b - c)), np.hypot(*(c - a)), np.hypot(*(a - b))]) / abs(d)
        ok = (w0 > -e[0]) & (w1 > -e[1]) & (w2 > -e[2])
        if ok.any():
            w = np.clip(np.stack([w0[ok], w1[ok], w2[ok]], 1), 0, 1)
            T.append(np.full(ok.sum(), t))
            X.append(x[ok])
            Y.append(y[ok])
            W.append(w / w.sum(1, keepdims=True))
    return np.concatenate(T), np.concatenate(X), np.concatenate(Y), np.concatenate(W)


def tangents(p):
    """Tangent per corner (shared by corners with the same place, normal and side) and the sign per triangle."""
    P, U, N = p["P"], p["U"], p["N"]
    e1, e2 = P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]
    d1, d2 = U[:, 1] - U[:, 0], U[:, 2] - U[:, 0]
    det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    s = np.where(det < 0, -1.0, 1.0)
    # v runs down in the picture and up in glTF's tangent space.
    t = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) * s[:, None]
    key = np.concatenate([np.round(P.reshape(-1, 3) * 1e4), np.round(U.reshape(-1, 2) * 1e5), np.repeat(s, 3)[:, None]], 1)
    _, inv = np.unique(key, axis=0, return_inverse=True)
    inv = inv.ravel()
    acc = np.zeros((inv.max() + 1, 3))
    np.add.at(acc, inv, np.repeat(t, 3, 0))
    T = acc[inv].reshape(-1, 3, 3)
    T = T - N * (T * N).sum(-1, keepdims=True)
    return unit(T), -s


def bleed(img, done, steps=8):
    """Lets colours run a few texels over the borders of the painted patches, then fills the rest softly."""
    img, w = img * done[..., None], done.astype(float)
    for _ in range(steps):
        si, sw = np.zeros_like(img), np.zeros_like(w)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            si += np.roll(img * w[..., None], (dy, dx), (0, 1))
            sw += np.roll(w, (dy, dx), (0, 1))
        new = (w == 0) & (sw > 0)
        img[new] = si[new] / sw[new][:, None]
        w[new] = 1

    def fill(c, a):
        if c.shape[0] <= 1:
            return c
        q = lambda m: m[0::2, 0::2] + m[1::2, 0::2] + m[0::2, 1::2] + m[1::2, 1::2]
        ca, aa = q(c * a[..., None]), q(a)
        small = fill(ca / np.maximum(aa, 1e-9)[..., None], np.minimum(aa, 1))
        return c * a[..., None] + small.repeat(2, 0).repeat(2, 1) * (1 - a[..., None])
    return fill(img, w)


def without_crumbs(P):
    """Which triangles (n,3,3) to keep: where a prop is one big carved piece, thinning it out leaves a few specks behind
    that hang in the air."""
    _, at = np.unique(np.round(P.reshape(-1, 3), 4), axis=0, return_inverse=True)
    F = at.reshape(-1, 3)
    own = np.arange(F.max() + 1)
    while True:
        low = own[F].min(1)
        new = own.copy()
        np.minimum.at(new, F.ravel(), low.repeat(3))
        new = new[new]
        if (new == own).all():
            break
        own = new
    _, piece, count = np.unique(own[F[:, 0]], return_inverse=True, return_counts=True)
    if count.max() < 0.8 * len(P):
        return np.ones(len(P), bool)
    return count[piece.ravel()] > 10


def write_glb(path, name, parts):
    P = np.concatenate([p["P"] for p in parts]).reshape(-1, 3).astype(np.float32)
    N = unit(np.concatenate([p["N"] for p in parts]).reshape(-1, 3)).astype(np.float32)
    U = np.concatenate([p["U"] for p in parts]).reshape(-1, 2).astype(np.float32)
    T, S = [], []
    for p in parts:
        t, s = tangents(p)
        T.append(t.reshape(-1, 3))
        S.append(np.repeat(s, 3))
    T = np.concatenate([np.concatenate(T), np.concatenate(S)[:, None]], 1).astype(np.float32)
    C = np.concatenate([np.concatenate([np.clip(p["C"], 0, 1), p["W"][..., None]], -1) for p in parts]).reshape(-1, 4)
    C = (np.clip(C, 0, 1) * 255 + 0.5).astype(np.uint8)
    key = np.concatenate([np.round(P * 2e4), np.round(N * 200), np.round(U * 8192), C, T[:, 3:]], 1).astype(np.int64)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    I = inv.ravel().astype(np.uint32).reshape(-1, 3)[without_crumbs(P.reshape(-1, 3, 3))]
    chunks, views, acc = [], [], []

    def put(a, target, kind, comp, norm=False, box=False):
        b = a.tobytes()
        views.append({"buffer": 0, "byteOffset": sum(len(c) for c in chunks), "byteLength": len(b), "target": target})
        chunks.append(b + b"\0" * (-len(b) % 4))
        d = {"bufferView": len(views) - 1, "componentType": comp, "count": len(a), "type": kind}
        if norm:
            d["normalized"] = True
        if box:
            d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        acc.append(d)
        return len(acc) - 1
    at = {"POSITION": put(P[first], 34962, "VEC3", 5126, box=True), "NORMAL": put(N[first], 34962, "VEC3", 5126), "TANGENT": put(T[first], 34962, "VEC4", 5126),
          "TEXCOORD_0": put(U[first], 34962, "VEC2", 5126), "COLOR_0": put(C[first], 34962, "VEC4", 5121, True)}
    ind = put(I.reshape(-1), 34963, "SCALAR", 5125)
    doc = {"asset": {"version": "2.0", "generator": "tools/duel_scenery"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": name}],
           "meshes": [{"name": name, "primitives": [{"attributes": at, "indices": ind}]}], "accessors": acc, "bufferViews": views,
           "buffers": [{"byteLength": sum(len(c) for c in chunks)}]}
    j = json.dumps(doc, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    body = b"".join(chunks)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(body)))
        f.write(struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(body), 0x004E4942) + body)
