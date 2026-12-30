"""What a hedge witch wears: a wide bent hat with charms (bones, bird's skull, herbs, flowers, a chain), sprigs of golden leaves
stitched on cloth, ruffles, coiled hair, a lantern that hangs from the fist."""
from parts_finery import small_leaf
from parts_props import ring, turned_piece
from surfaces import *  # noqa: F401,F403


# ---------------------------------------------------------------- hat (head's space)

class WitchHat:
    """Brim and crown. brim: height of its surface as a function of (x, z); path, radii: middle line and size of the crown from
    the band to the bent tip; size: half width and half depth of the brim. After build(), top(x, y) finds a spot to pin things on."""

    def __init__(self, H, brim, path, radii, size=(0.270, 0.285), centre=(0.0, -0.020), hole=0.112):
        self.H, self.brim, self.path, self.radii, self.size, self.centre, self.hole = H, brim, np.array(path, float), np.array(radii, float), size, centre, hole
        self.seen = []

    def build(self, mat="Green", inside="Dark", trim=("Gold", 0.0085), nu=40, rings=4, steps=18, sides=20, crease=0.10, thick=0.007):
        H = self.H
        a = np.linspace(0, 2 * np.pi, nu, endpoint=False)
        G = []
        for t in np.linspace(0, 1, rings + 1):
            rx, rz = (self.hole * 0.9 + (s - self.hole * 0.9) * t for s in self.size)
            x, z = np.sin(a) * rx + self.centre[0], np.cos(a) * rz + self.centre[1]
            G.append(np.stack([x, self.brim(x, z), z], -1))
        G = np.array(G)
        up = np.broadcast_to(v3(0, 1, 0), G.shape)
        P = facing(grid_tris(G, wrap_u=True), grid_tris(up, wrap_u=True))
        H.add("hat_brim", mat, P, corner_normals(P, 80), ao=0.6)
        # Below, the lining goes on over the skull, so that no light falls through the crown.
        S = np.array([np.stack([np.sin(a) * r_ * self.hole + self.centre[0], np.maximum(y_, G[0, :, 1] + (0.9 - r_) * 0.06), np.cos(a) * r_ * self.hole + self.centre[1]], -1) for r_, y_ in ((0.02, 1.040), (0.55, 1.024), (0.84, 0.985))])
        P = facing(grid_tris(np.concatenate([S, G]) - v3(0, thick, 0), wrap_u=True), -grid_tris(up[[0] * 3 + list(range(len(G)))], wrap_u=True))
        H.add("hat_under", inside, P, corner_normals(P, 80), ao=0.6)
        H.add("hat_rim", trim[0], *sweep(G[-1] - v3(0, thick / 2, 0), round_profile(6) * [trim[1], trim[1] * 0.85], up[0], closed=True, crease=70), ao=0.4)
        # Crown: rings along the bent line, pinched where it folds over.
        t = np.linspace(0, 1, steps)
        c = even(self.path, t)
        way = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(self.path, axis=0), axis=1))])
        r = np.interp(t, way / way[-1], self.radii)
        d = unit(np.gradient(c, axis=0))
        bend = np.concatenate([[0], np.linalg.norm(np.diff(d, axis=0), axis=1)])
        R, x = [], v3(1, 0, 0)
        b = np.linspace(0, 2 * np.pi, sides, endpoint=False)
        for i in range(steps):
            x = unit(x - d[i] * (x @ d[i]))
            y = np.cross(d[i], x)
            wave = 1 + crease * np.sin(2.0 * b + 7 * t[i]) * np.sin(t[i] * 17) * smoothstep(0.12, 0.35, t[i]) + 0.05 * np.sin(5 * b + 9 * t[i]) * smoothstep(0.1, 0.3, t[i])
            R.append(c[i] + (x * np.cos(b)[:, None] + y * np.sin(b)[:, None]) * (r[i] * wave * (1 - 0.10 * bend[i] * 4))[:, None])
        R = np.array(R)
        R[0, :, 1] = self.brim(R[0, :, 0], R[0, :, 2]) - 0.004
        P = facing(grid_tris(R, wrap_u=True), grid_tris(R - c[:, None], wrap_u=True))
        H.add("hat_crown", mat, P, corner_normals(P, 80), ao=0.6)
        self.seen.append(P)
        self.pts = np.concatenate([np.concatenate([q.reshape(-1, 3), q.mean(1), (q[:, 0] + q[:, 1]) / 2, (q[:, 1] + q[:, 2]) / 2]) for q in self.seen])
        return self

    def on_brim(self, x, z, off=0.0):
        return v3(x, float(self.brim(np.float64(x), np.float64(z))) + off, z)

    def covers(self, P):
        """Points above the brim or inside the crown, where no hair is seen."""
        q = P + v3(0, 0.016, 0)
        return q[..., 1] > self.brim(q[..., 0], q[..., 2])

    def pin(self, az, y, dx=0.0, dy=0.0, off=0.0):
        """(spot, normal) for a charm: dx to her left and dy up from the place at azimuth az and height y, laid round the crown;
        what would hang below the band lies on the brim."""
        foot = self.path[0]
        yy = y + dy
        mid = np.array([np.interp(max(yy, foot[1]), self.path[:3, 1], self.path[:3, k]) for k in range(3)])
        a = math.radians(az) + dx / self.hole
        d = v3(math.sin(a), 0, math.cos(a))
        band = foot + d * self.hole
        low = float(self.brim(band[0], band[2]))
        if yy < low + 0.004:
            q = foot + d * (self.hole + (low - yy) * 1.15)
            e = 0.004
            n = unit(v3(-(self.brim(q[0] + e, q[2]) - self.brim(q[0] - e, q[2])) / (2 * e), 1, -(self.brim(q[0], q[2] + e) - self.brim(q[0], q[2] - e)) / (2 * e)))
            q[1] = float(self.brim(q[0], q[2]))
            n = unit(n + d * 0.8)
            return q + n * (off + 0.002), n
        rel = self.pts - mid
        near = (np.abs(self.pts[:, 1] - yy) < 0.016) & (np.abs(rel @ np.cross(v3(0, 1, 0), d)) < 0.022) & (rel @ d > 0)
        r = (rel @ d)[near].max() if near.any() else self.hole
        n = unit(d + v3(0, 0.16, 0))
        return mid + d * r + v3(0, yy - mid[1], 0) + n * off, n


def bird_skull(H, c, beak, n, size=0.034, mat="Bone", tris=460, dark=0.16):
    """Skull of a raven. beak: where it points, n: the side with the visible eye."""
    z = unit(np.asarray(n, float) - unit(beak) * (np.asarray(n, float) @ unit(beak)))
    x = unit(beak)
    M = np.stack([x, np.cross(z, x), z], 1)
    k = size / 0.034
    eye = lambda q: ball(q, (0.012, 0.002, 0.026), (0.0135, 0.0125, 0.0160))
    hole = lambda q: ball(q, (0.044, 0.003, 0.0140), (0.0085, 0.0042, 0.0075))

    def f(p):
        q = (p - c) @ M / k
        d = ball(q, (-0.004, 0.004, 0.002), (0.0335, 0.0300, 0.0250))
        d = join(d, chain(q, [v3(0.012, 0, 0.002), v3(0.048, -0.001, 0.003), v3(0.080, -0.010, 0.000), v3(0.100, -0.024, -0.003)], [0.0235, 0.0140, 0.0080, 0.0016]), 0.010)
        d = carve(d, eye(q), 0.0035)
        return carve(d, hole(q), 0.0022) * k

    P, N = field_mesh(f, c - 0.115 * k, c + 0.115 * k, 0.0026 * k, tris)
    q = (P - c) @ M / k
    shade = np.clip(np.minimum(eye(q), hole(q)) / 0.0024, 0, 1)
    col = np.repeat((dark + (1 - dark) * shade)[..., None], 3, -1) * [1, 0.97, 0.94]
    H.add("skull", mat, P, N, None, np.clip(col, 0, 1), ao=0.5)


def long_bone(H, a, b, r, mat="Bone", sides=7):
    """Bone with two knuckles at the end a."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a)
    x = unit(np.cross(d, v3(0, 0, 1)))
    H.add("bone", mat, *sweep([a, a + (b - a) * 0.25, b], round_profile(sides) * r, v3(0, 0, 1), crease=75), ao=0.5)
    for s in (1, -1):
        c = a + x * s * r * 1.0 - d * r * 0.2
        y = np.linspace(0, 2 * np.pi, 8, endpoint=False)
        t = np.linspace(-1.5, 1.5, 5)
        G = np.array([np.stack([np.cos(q) * np.sin(y), 0 * y + np.sin(q), np.cos(q) * np.cos(y)], -1) for q in t]) * r * 1.42 + c
        P = outward(grid_tris(G, wrap_u=True), c)
        H.add("bone", mat, P, corner_normals(P, 80), ao=0.5)


def flower(F, c, n, r, petals=5, mat="Petal", heart="Gold", region="head", up=(0, 1, 0), **k):
    """Open flower with rounded petals."""
    c, n = np.asarray(c, float), unit(n)
    y = unit(np.asarray(up, float) - n * (np.asarray(up, float) @ n))
    for i in range(petals):
        d = rot(n, 360 * i / petals) @ y
        x = np.cross(d, n)
        o = np.array([d * 0.16, d * 0.55 + x * 0.34, d * 0.92 + x * 0.26, d * 1.05, d * 0.92 - x * 0.26, d * 0.55 - x * 0.34]) * r + c + n * r * 0.10
        m = c + d * r * 0.62 + n * r * 0.24
        P = np.array([[m, o[j], o[(j + 1) % 6]] for j in range(6)])
        P = facing(P, np.broadcast_to(n, P.shape))
        F.add("petal", region, mat, P, corner_normals(P, 60), **k)
    F.add("flower_heart", region, heart, *dome(c + n * r * 0.12, n, r * 0.30, r * 0.24, 8, 2), **k)


def lavender(F, a, b, n, buds=9, size=0.0062, mat="Lavender", stem="Leaf", region="head", **k):
    """Sprig with pointed buds from the stalk a to the tip b."""
    a, b, n = np.asarray(a, float), np.asarray(b, float), unit(n)
    d = unit(b - a)
    F.add("sprig", region, stem, *sweep([a, (a + b) / 2, b], round_profile(4) * size * 0.16, n), **k)
    for i in range(buds):
        t = i / (buds - 1)
        way = rot(n, (0 if i == buds - 1 else 38 if i % 2 else -38)) @ d
        small_leaf(F, a + (b - a) * t + n * size * 0.2, way + n * 0.25, n, size * 2.6 * (1.1 - 0.3 * t), size * 0.72, size * 0.6, mat, region, name="bud", **k)


def chain_of(F, path, r=0.0036, mat="Gold", region="head", **k):
    """Links that lie flat and on edge by turns."""
    fine = even(np.array(path, float), np.linspace(0, 1, 90))
    ln = np.linalg.norm(np.diff(fine, axis=0), axis=1).sum()
    n = max(3, int(ln / (r * 2.4)))
    c = even(fine, np.linspace(0, 1, n))
    d = unit(np.gradient(c, axis=0))
    for i in range(n):
        x = unit(np.cross(d[i], v3(0, 0, 1)))
        side = x if i % 2 else np.cross(d[i], x)
        t = np.linspace(0, 2 * np.pi, 6, endpoint=False)[:, None]
        F.add("chain", region, mat, *sweep(c[i] + d[i] * np.cos(t) * r * 1.45 + side * np.sin(t) * r * 0.85, round_profile(3) * r * 0.34, np.cross(d[i], side), closed=True, crease=80), **k)


# ---------------------------------------------------------------- cloth

def flat_leaf(F, c, way, n, ln, w, mat="Gold", region="capelet", name="sprig", **k):
    """Leaf stitched on cloth: flat, four triangles."""
    x = unit(np.cross(way, n))
    q = lambda t, u: c + way * ln * t + x * u * w
    a, b, l1, l2, r1, r2 = q(0, 0), q(1, 0), q(0.30, 0.9), q(0.64, 0.75), q(0.30, -0.9), q(0.64, -0.75)
    P = np.array([[a, l1, r1], [l1, l2, r1], [r1, l2, r2], [l2, b, r2]])
    F.add(name, region, mat, facing(P, np.broadcast_to(n, P.shape)), np.broadcast_to(n, P.shape).copy(), **k)


def sprig(F, on, path, leaves=6, size=0.024, w=0.0062, stem=0.0032, mat="Gold", region="capelet", tip=True, spread=42, grow=(0.8, 1.0), name="sprig", sink=0.0, **k):
    """Stitched branch: a stem with leaves in pairs. on(flat points): (points, normals) on the cloth; path: the stem in those coordinates.
    sink: how much the leaves bend down to a narrow round surface."""
    t = np.linspace(0, 1, max(5, int(leaves * 1.4)))
    p, n = on(spline(np.array(path, float), t))
    F.add(name, region, mat, *sweep(p + n * 0.0004, half_round(stem, stem * 0.40, 2), n, scale=np.linspace(1.1, 0.5, len(t))), **k)
    d = unit(np.gradient(p, axis=0))
    for i in range(leaves):
        u = (i + 0.6) / leaves * 0.94
        j = u * (len(t) - 1)
        a, f = int(j), j - int(j)
        b = min(a + 1, len(t) - 1)
        c, m, way = p[a] + (p[b] - p[a]) * f, unit(n[a] + (n[b] - n[a]) * f), unit(d[a] + (d[b] - d[a]) * f)
        s = 1 if i % 2 else -1
        q = grow[0] + (grow[1] - grow[0]) * math.sin(math.pi * min(u * 1.2, 1))
        flat_leaf(F, c + m * 0.0010, rot(m, spread * s) @ way - m * sink, m, size * q, w * q, mat, region, name, **k)
    if tip:
        flat_leaf(F, p[-1] + n[-1] * 0.0010 - d[-1] * size * 0.2, d[-1], n[-1], size, w, mat, region, name, **k)


def on_grid(G, center, off=0.0028):
    """on() for sprig() and scroll(): flat coordinates are (0..1 across, 0..1 down) of a cloth grid."""
    N = surface_normals(G, center)

    def on(q):
        q = np.clip(np.asarray(q, float), 0, 1)
        p, n = (np.array([at(g, a, b) for a, b in q]) for g in (G, N))
        return p + unit(n) * off, unit(n)
    return on


def ruffle(F, name, region, mat, a0, a1, line, waves=22, depth=0.012, drop=0.004, nu=None, nv=4, thick=0.004, center=(0, 0.45, 0), **k):
    """Gathered band round the body. line(angles in degrees): (rx, rz, y) of its upper edge and of its lower edge, as two tuples of arrays."""
    nu = nu or waves * 3 + 1
    q = np.linspace(a0, a1, nu)
    (x0, z0, y0), (x1, z1, y1) = line(q)
    s, c = np.sin(np.radians(q)), np.cos(np.radians(q))
    f = np.linspace(0, waves * 2 * np.pi, nu)
    w = np.sin(f) + 0.35 * np.sin(2 * f + 0.8)
    G = []
    for v in np.linspace(0, 1, nv):
        o = w * depth * v ** 0.8
        G.append(np.stack([(x0 + (x1 - x0) * v + o) * s, y0 + (y1 - y0) * v - drop * v * np.cos(f), (z0 + (z1 - z0) * v + o) * c], -1))
    F.cloth(name, region, mat, np.array(G), thick, 75, center, **k)
    return np.array(G)


def coil(M, path, r, count=6, w=0.024, turns=0.5, chain=None, strip=None, steps=11, point=5.0, name=None, **k):
    """Hair wound to a thick roll: strands side by side round a middle line. r: radius, one number or one per point of the path."""
    t = np.linspace(0, 1, 9)
    c = spline(np.array(path, float), t)
    rr = np.full(9, float(r)) if np.ndim(r) == 0 else spline(np.array(r, float)[:, None], t)[:, 0]
    d = unit(np.gradient(c, axis=0))
    x = v3(0, 1, 0)
    X = []
    for i in range(9):
        x = unit(x - d[i] * (x @ d[i]))
        X.append(x)
    X = np.array(X)
    Y = np.cross(d, X)
    for i in range(count):
        a = 2 * np.pi * (i / count + turns * t)
        o = X * np.cos(a)[:, None] + Y * np.sin(a)[:, None]
        pts = c + o * rr[:, None]
        nn = unit(spline(o, np.linspace(0, 1, steps) ** 0.88))
        M.raw(pts, w, w * 0.62, chain=chain, strip=strip, steps=steps, root=0.8, belly=0.5, point=point, normals=nn, **k)


# ---------------------------------------------------------------- lantern

def hanging_lantern(F, c, h=0.250, r=0.054, ring_r=0.040, axis=(1, 0, 0), region="dyn:lantern0", metal_="Gold", glass="Dark", flame="Flame"):
    """Ornate lantern below a ring whose top lies in the fist at c. axis: the hole of the ring. A flame shows on each of its six panes."""
    c = np.asarray(c, float)
    ring(F, "lantern_ring", region, metal_, c - v3(0, ring_r, 0), axis, ring_r, r * 0.105, 6, 20)
    top = c - v3(0, ring_r * 2 + 0.002, 0)
    lathe = lambda name, m, rows, sides=16, crease=42: turned_piece(F, name, region, m, [(a * r, b * h) for a, b in rows], top, sides=sides, crease=crease)
    lathe("lantern_cap", metal_, [(0.02, 0.022), (0.20, 0.015), (0.24, -0.01), (0.14, -0.035), (0.32, -0.055), (0.32, -0.075), (0.20, -0.10), (0.42, -0.125), (0.46, -0.15), (0.66, -0.205), (1.06, -0.250), (1.14, -0.270), (1.10, -0.292), (0.90, -0.305), (0.90, -0.335)], 18)
    turned_piece(F, "lantern_glass", region, glass, [(0.74 * r, -0.325 * h), (0.74 * r, -0.715 * h)], top, sides=12, crease=5)
    lathe("lantern_foot", metal_, [(0.88, -0.700), (1.04, -0.712), (1.08, -0.735), (0.98, -0.755), (0.72, -0.800), (0.36, -0.835), (0.20, -0.850), (0.34, -0.870), (0.34, -0.890), (0.16, -0.910), (0.22, -0.930), (0.01, -1.0)], 16)
    UP = v3(0, 1, 0)
    for i in range(6):
        a = np.pi / 3 * (i + 0.5)
        d, e = v3(math.sin(a), 0, math.cos(a)), v3(math.cos(a), 0, -math.sin(a))
        F.add("lantern_post", region, metal_, *sweep(np.array([top + d * r * 0.88 - UP * h * 0.33, top + d * r * 0.88 - UP * h * 0.71]), round_profile(5) * r * 0.075, d))
        for y in (0.345, 0.695):
            F.add("lantern_stud", region, metal_, *dome(top + d * r * 0.95 - UP * h * y, d, r * 0.14, r * 0.11, 6, 2))
        for s in (1, -1):  # little arches under the cap
            F.add("lantern_arch", region, metal_, *sweep([top + d * r * 0.90 - UP * h * 0.420, top + unit(d + e * s * 0.22) * r * 0.84 - UP * h * 0.362, top + unit(d + e * s * 0.56) * r * 0.80 - UP * h * 0.338], half_round(r * 0.10, r * 0.06, 3), d))
        q = v3(math.sin(a + np.pi / 6), 0, math.cos(a + np.pi / 6))
        side = np.cross(UP, q)
        o = top + q * r * 0.745 - UP * h * 0.700
        line = [(0, 0), (0.22, 0.03), (0.34, 0.14), (0.30, 0.28), (0.16, 0.40), (0.17, 0.56), (0.06, 0.82), (-0.02, 0.60), (-0.10, 0.46), (-0.26, 0.34), (-0.32, 0.17), (-0.22, 0.04)]
        L = np.array([o + side * x * r * 0.98 + UP * y * h * 0.42 for x, y in line])
        m = L[0] * 0.4 + L.mean(0) * 0.6 + q * r * 0.10
        P = np.array([[m, L[j], L[(j + 1) % len(L)]] for j in range(len(L))])
        P = facing(P, np.broadcast_to(q, P.shape))
        F.add("lantern_flame", region, flame, P, corner_normals(P, 80))
    return top


def fist_round_ring(F, s, thumb, mat="Skin", scale=0.90, **k):
    """Fist round a bar that is not the weapon's shaft. thumb: where the thumb points."""
    el, wr, fa = F.forearm_frame(s)[:3]
    y = unit(np.asarray(thumb, float) - fa * (np.asarray(thumb, float) @ fa))
    keep = F.table, F.bones.get("shield")
    F.table = {**{a: b for a, b in F.table.items() if a != "weapon"}, "shield": {"hand": TAG[s]}}
    F.bones["shield"] = (wr, np.stack([np.cross(y, fa), y, fa], 1))
    F.fist(s, mat, scale, **k)
    F.table = keep[0]
    if keep[1] is None:
        del F.bones["shield"]
    else:
        F.bones["shield"] = keep[1]
