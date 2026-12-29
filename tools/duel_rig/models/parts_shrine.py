"""Shrine dress: wide kimono sleeves that hang, pleated skirt, sash with a cord bow, camellias, knotted cords, tassels, bells, sandals."""
from surfaces import *  # noqa: F401,F403
from parts_finery import small_leaf
from parts_witch import flat_leaf

UP = v3(0, 1, 0)


def basis(n, up=UP):
    """(x, y, n): y as far up as the surface allows."""
    n = unit(n)
    y = unit(np.asarray(up, float) - n * (np.asarray(up, float) @ n))
    return np.cross(y, n), y, n


def rope(F, name, region, mat, path, r, normals=None, pitch=5.0, closed=False, sides=4, **k):
    """Two strands laid round each other. pitch: length of one turn in radii."""
    fine = even(np.array(path, float), np.linspace(0, 1, 80))
    ln = np.linalg.norm(np.diff(fine, axis=0), axis=1).sum()
    turns = max(1, round(ln / (r * pitch)))
    m = max(6, int(turns * 5))
    c = even(fine, np.linspace(0, 1, m + 1))
    d = unit(np.gradient(c, axis=0))
    if closed:
        d[0] = d[-1] = unit(d[0] + d[-1])
    ref = np.asarray(v3(0, 0, 1) if normals is None else normals, float)
    ref = np.broadcast_to(ref, c.shape) if ref.ndim == 1 else spline(ref, np.linspace(0, 1, m + 1))
    x = unit(ref - d * (ref * d).sum(-1, keepdims=True))
    y = np.cross(d, x)
    for s in (0, np.pi):
        a = (np.linspace(0, 2 * np.pi * turns, m + 1) + s)[:, None]
        o = x * np.cos(a) + y * np.sin(a)
        p = c + o * r * 0.48
        if closed:
            p, o = p[:-1], o[:-1]
        F.add(name, region, mat, *sweep(p, round_profile(sides) * r * [0.80, 0.62], o, closed=closed, crease=80), **k)


def cord(F, name, region, mat, path, r, n, closed=False, sides=5, steps=9, **k):
    """Smooth cord along a rounded line."""
    p = np.array(path, float)
    if closed:
        q = np.concatenate([p[-2:], p, p[:2]])
        t = np.linspace(2, len(p) + 2, steps, endpoint=False) / (len(q) - 1)
        c = spline(q, t)
    else:
        c = spline(p, np.linspace(0, 1, steps))
    F.add(name, region, mat, *sweep(c, round_profile(sides) * r, n, closed=closed, crease=80), **k)


def tassel(F, c, way, ln, r, mat="Red", cap="Gold", region="head", name="tassel", folds=7, front=(0, 0, 1), cap_ln=0.34, **k):
    """Metal cap and a skirt of threads below it. c: where the cap begins; r: half width at the lower end."""
    c, d = np.asarray(c, float), unit(way)
    x = unit(np.asarray(front, float) - d * (np.asarray(front, float) @ d))
    y = np.cross(d, x)

    def turned(tag, m, rows, wave, crease, count):
        a = np.linspace(0, 2 * np.pi, count, endpoint=False)
        w = np.where(np.arange(len(a)) % 2, 1 - wave, 1.0)
        G = np.array([c + d * v * ln + (x * np.cos(a)[:, None] + y * np.sin(a)[:, None]) * (q * r * (w if v > cap_ln else w * 0 + 1))[:, None] for q, v in rows])
        P = grid_tris(G, wrap_u=True)
        out = grid_tris(np.array([x * np.cos(a)[:, None] + y * np.sin(a)[:, None] + d * (0.0 if v < 0.98 else 1.5) for q, v in rows]), wrap_u=True)
        P = facing(P, out)
        F.add(name + tag, region, m, P, corner_normals(P, crease), **k)
    turned("_threads", mat, [(0.44, cap_ln * 0.9), (0.60, cap_ln + 0.10), (0.86, cap_ln + 0.36), (1.0, 0.985), (0.90, 1.0), (0.05, 0.985)], 0.20, 50, folds * 2)
    turned("_cap", cap, [(0.05, 0.0), (0.46, 0.0), (0.50, cap_ln * 0.62), (0.64, cap_ln * 0.70), (0.64, cap_ln), (0.40, cap_ln * 1.03)], 0.0, 40, 10)


def camellia(F, c, n, r, mat="Petal", heart="Yellow", region="head", turn=0.0, petals=5, name="camellia", **k):
    """Open blossom with broad cupped petals and a bunch of stamens."""
    c = np.asarray(c, float)
    x, y, n = basis(n)
    for i in range(petals):
        g = D(turn + 360 * i / petals)
        d = y * math.cos(g) + x * math.sin(g)
        s = np.cross(n, d)
        lift = 0.05 if i % 2 else 0.0
        rows = []
        for v, w, h in ((0.12, 0.10, 0.05), (0.42, 0.36, 0.17), (0.76, 0.45, 0.25), (1.02, 0.24, 0.21)):
            rows.append([c + r * (d * (v - 0.13 * u * u * (v > 0.9)) + s * u * w + n * (h + lift - 0.09 * u * u)) for u in (-1, -0.45, 0.45, 1)])
        P, N = sheet(np.array(rows), r * 0.13, crease=75, center=c - n * r * 3)
        tone = 0.72 + 0.28 * smoothstep(0.25, 0.75, np.linalg.norm(P - c, axis=-1) / r)  # darker towards the heart
        F.add(name, region, mat, P, N, None, np.stack([tone, tone * 0.97, tone * 0.92], -1), **k)
    F.add(name + "_heart", region, heart, *dome(c + n * r * 0.20, n, r * 0.34, r * 0.22, 8, 2), **k)
    for i in range(7):
        g = 2 * np.pi * i / 6
        o = (x * math.cos(g) + y * math.sin(g)) * r * 0.23 if i < 6 else n * 0
        F.add(name + "_heart", region, heart, *dome(c + o + n * r * (0.27 if i < 6 else 0.36), unit(n + o / r * 1.6), r * 0.115, r * 0.12, 5, 2), **k)


def cord_knot(F, c, n, r, thick, mat="Cord", region="head", name="knot", loops=((14, 1.05, 0.46), (166, 1.05, 0.46), (62, 0.62, 0.32), (118, 0.62, 0.32), (-46, 0.80, 0.34), (226, 0.80, 0.34)), out=1, **k):
    """Bow of cord loops round a small knot. loops: (degrees from the side `out` turned upwards, length, half width) in units of r."""
    c = np.asarray(c, float)
    x, y, n = basis(n)
    x = x * out
    for i, (g, ln, w) in enumerate(loops):
        d = x * math.cos(D(g)) + y * math.sin(D(g))
        s = np.cross(n, d)
        o = c + n * thick * (0.3 if i % 2 else -0.2)
        cord(F, name, region, mat, [o + d * a * r * ln + s * b * r + n * e * r for a, b, e in ((0.12, 0.0, 0.05), (0.48, w * 0.86, 0.10), (0.86, w * 0.74, 0.06), (1.0, 0.0, 0.0), (0.86, -w * 0.74, 0.06), (0.48, -w * 0.86, 0.10))],
             thick, n, closed=True, steps=12 if ln > 0.9 else 8, sides=5 if ln > 0.9 else 4, **k)
    F.add(name + "_heart", region, mat, *dome(c + n * thick * 0.5, n, thick * 1.55, thick * 1.5, 8, 3), **k)


def print_branch(F, on, path, leaves=8, size=0.026, w=0.0075, mat="Print", region="capelet", stem=0.0026, spread=48, name="print", tip=True, sink=0.0, **k):
    """Leaves printed on cloth: like parts_witch.sprig, but flat on the ground and in uneven pairs."""
    t = np.linspace(0, 1, max(5, int(leaves * 0.9)))
    p, n = on(spline(np.array(path, float), t))
    d = unit(np.gradient(p, axis=0))
    side = unit(np.cross(n, d)) * stem / 2
    G = np.stack([p - side, p + side], 1)
    P = grid_tris(G)
    P = facing(P, grid_tris(np.stack([n, n], 1)))
    F.add(name, region, mat, P, grid_tris(np.stack([n, n], 1)) * 1.0, **k)
    for i in range(leaves):
        u = (i + 0.7) / (leaves + 0.3)
        j = u * (len(t) - 1)
        a, f = int(j), j - int(j)
        b = min(a + 1, len(t) - 1)
        c, m, way = p[a] + (p[b] - p[a]) * f, unit(n[a] + (n[b] - n[a]) * f), unit(d[a] + (d[b] - d[a]) * f)
        s = 1 if i % 2 else -1
        q = 0.75 + 0.35 * math.sin(math.pi * min(u * 1.1, 1))
        flat_leaf(F, c + m * 0.0004, unit(rot(m, (spread - 14 * u) * s) @ way - m * sink), m, size * q, w * q, mat, region, name, **k)
    if tip:
        flat_leaf(F, p[-1] + n[-1] * 0.0004 - d[-1] * size * 0.15, unit(d[-1] - n[-1] * sink), n[-1], size * 0.95, w, mat, region, name, **k)


def print_flower(F, c, n, r, petals=5, turn=0.0, mat="Ochre", region="torso", name="print", **k):
    """Flat blossom of pointed petals."""
    x, y, n = basis(n)
    for i in range(petals):
        g = D(turn + 360 * i / petals)
        flat_leaf(F, np.asarray(c, float) + (y * math.cos(g) + x * math.sin(g)) * r * 0.14, y * math.cos(g) + x * math.sin(g), n, r * 0.86, r * 0.27, mat, region, name, **k)


def pleats(F, name, region, mat, y0, y1, r0, r1, count=18, depth=(0.004, 0.022), z=0.0, flare=0.9, rows=8, turn=0.0, thick=0.005, dark=0.60, front=0.0):
    """Skirt of flat pressed pleats: each one is a straight panel that steps back under the next. front: how much lower it hangs there."""
    q, s = [], []
    for i in range(count):
        for u, e in ((0.00, 1.0), (0.80, 0.82), (0.90, 0.0)):
            q.append((i + u) / count)
            s.append(e)
    a = np.array(q) * 2 * np.pi + D(turn)
    # The pleats run away from the middle of the front on both sides.
    a, s = np.append(a, a[0] + 2 * np.pi), np.array(s + s[:1])
    G, C = [], []
    for v in np.linspace(0, 1, rows):
        rx, rz = (r0[j] + (r1[j] - r0[j]) * v ** flare for j in (0, 1))
        e = (depth[0] + (depth[1] - depth[0]) * v) * (s - 1)
        G.append(np.stack([(rx + e) * np.sin(a), y0 + (y1 - y0) * v - front * v * np.cos(a), (rz + e) * np.cos(a) + z], -1))
        C.append(np.stack([dark + (1 - dark) * s] * 3, -1))
    G = np.array(G)
    n = unit(np.stack([np.sin(a), 0 * a + 0.2, np.cos(a)], -1))
    n = np.broadcast_to(n, G.shape)
    for side, off, nn, i0 in (("", 0.0, n, 0), ("_inside", -thick, -n, rows // 2)):  # the inside shows only near the hem
        P = grid_tris((G + n * off)[i0:])
        flip = (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * grid_tris(nn[i0:]).mean(1)).sum(1) < 0
        P[flip] = P[flip][:, ::-1]
        col = grid_tris(np.array(C)[i0:])
        col[flip] = col[flip][:, ::-1]
        F.add(name + side, region, mat, P, corner_normals(P, 34), None, col if not side else col * 0.55)
    hem = np.stack([G[-1], G[-1] - n[-1] * thick], 0)
    P = facing(grid_tris(hem), np.broadcast_to(v3(0, -1, 0), grid_tris(hem).shape))
    F.add(name, region, mat, P, corner_normals(P, 30))
    return G


def kimono_sleeve(F, s, mat="Cream", inner="Red", trim=("Red", 0.0150, 0.0050), start=0.56, r=0.050, mouth=None, nu=24, rows=9, chain=None, back=None):
    """Wide sleeve from the middle of the upper arm: a bag whose far corner hangs behind and below the hand.

    mouth: (degrees round the forearm: 0 in front, 90 outside, 180 behind, 270 inside; distance from the arm; how far beyond
    the wrist) for a few directions. chain: name of a chain of the skeleton table that carries the hanging part.
    Returns on(points) for prints: (degrees, 0 at the top .. 1 at the opening)."""
    t = TAG[s]
    sh, el, wr = F.j("uarm_" + t), F.j("farm_" + t), F.j("hand_" + t)
    ua, fa = unit(el - sh), unit(wr - el)
    L = np.linalg.norm(wr - el)
    front = unit(v3(0, 0, 1) - fa * fa[2])
    out = np.cross(fa, front)
    out = out if out[0] * s > 0 else -out
    f2 = unit(v3(0, 0, 1) - ua * ua[2])
    o2 = np.cross(ua, f2)
    o2 = o2 if o2[0] * s > 0 else -o2
    a = np.linspace(0, 360, nu + 1)
    m = np.array(mouth, float)
    m = np.concatenate([m, m[:1] + [360, 0, 0]])
    x = np.concatenate([m[:-1, 0] - 360, m[:, 0], m[1:, 0] + 360])
    near = lambda c: spline_at(x, np.concatenate([m[:-1, c], m[:, c], m[1:, c]]), a)
    R1, H1 = near(1), near(2)
    c, si = np.cos(np.radians(a))[:, None], np.sin(np.radians(a))[:, None]
    top = sh + (el - sh) * start + (f2 * c + o2 * si) * r
    low = lambda q: (front * c + out * si) * q
    G = [top, top + (el - top.mean(0)) * 0.42 + low(0.006) * 0.6]
    for v in np.linspace(0.12, 1, rows - 2):
        k = v ** 0.95
        rr = (r + 0.002) * (1 - k) + R1 * k
        h = -L * (1 - v) * 0.92 + H1 * v ** 1.4
        G.append(wr + fa * h[:, None] + low(rr[:, None]))
    G = np.array(G)
    G[1] = (G[0] + G[2]) / 2 + low(0.005)
    mid = G[:, :-1].mean(1, keepdims=True)
    N = surface_normals(G, G.mean((0, 1)))
    N = np.where(((G - mid) * N).sum(-1, keepdims=True) < 0, -N, N)
    N[:, 0] = N[:, -1] = unit(N[:, 0] + N[:, -1])
    along = ((G - el) @ fa).mean(1)
    cut_ = int(np.argmax(along > 0.030))  # below this row the forearm carries everything
    if chain:
        d = np.clip(((G - wr) @ fa + 0.35 * L) / (H1.max() + 0.35 * L), 0, 1) * smoothstep(0.045, 0.110, np.linalg.norm(np.cross(G - wr, fa), axis=-1))
    for name, off, sg, mm, i0 in (("kimono_sleeve", 0.0, 1, mat, 0), ("kimono_lining", -0.0045, -1, inner, 1)):
        for part, i, j in (("", i0, cut_ + 1), ("_low", cut_, len(G))):
            Q, M = (G + N * off)[i:j], (N * sg)[i:j]
            if len(Q) < 2:
                continue
            P, n = grid_tris(Q), grid_tris(M)
            bad = (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * n.mean(1)).sum(1) < 0
            sh_ = grid_tris(d[i:j, :, None])[..., 0] if chain and part else None
            for q in (P, n) + ((sh_,) if sh_ is not None else ()):
                q[bad] = q[bad][:, ::-1]
            k = {"region": "dyn:" + chain, "share": sh_} if sh_ is not None else {"region": "farm" if part else "sleeve"}
            F.add(name + part, k.pop("region"), mm, P, n, side=t, ao=0.45, **k)
    edge, nn = G[-1][:-1], N[-1][:-1]
    inward = unit(G[-2] - G[-1])[:-1]
    for q in (nn, -nn):
        P, n = rim(edge - nn * 0.0022, inward, q, trim[1], trim[2] + 0.0022, 0.002, closed=True, sink=0.0)
        k = {"region": "dyn:" + chain, "share": nearest(P, edge, d[-1][:-1])} if chain else {"region": "farm"}
        F.add("kimono_trim", k.pop("region"), trim[0], P, n, side=t, **k)

    def on(q, off=0.0014):
        q = np.asarray(q, float)
        u, v = (q[:, 0] % 360) / 360, np.clip(q[:, 1], 0, 1)
        p, n = (np.array([at(g, i, j) for i, j in zip(u, v)]) for g in (G, N))
        return p + unit(n) * off, unit(n)
    on.share = (lambda P: nearest(P, G.reshape(-1, 3), d.reshape(-1))) if chain else None
    return on


def spline_at(x, y, q):
    """Smooth curve through (x, y) at the places q."""
    i = np.clip(np.searchsorted(x, q, side="right") - 1, 1, len(x) - 3)
    f = (q - x[i]) / (x[i + 1] - x[i])
    a, b, c, d = y[i - 1], y[i], y[i + 1], y[i + 2]
    f2 = f * f * (3 - 2 * f)
    return 0.5 * (b + (c - b) * f2) + 0.5 * 0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3)


def nearest(P, points, values):
    q = np.asarray(P).reshape(-1, 3)
    k = ((q[:, None] - points[None]) ** 2).sum(-1).argmin(1)
    return np.asarray(values)[k].reshape(np.asarray(P).shape[:-1])


class OnChain:
    """Lets things that are added with one region follow what carries the cloth below them: F for print_branch and the like."""

    def __init__(self, F, chain, share, side):
        self.F, self.chain, self.share, self.side = F, chain, share, side

    def add(self, name, region, mat, P, N, uv=None, col=None, **k):
        k.pop("side", None)
        self.F.add(name, "dyn:" + self.chain, mat, P, N, uv, col, side=self.side, share=self.share(P), **k)


def tabi_foot(F, s, ankle_top=0.235, mat="Cream", sole="Red", strap="Red", height=0.044, tris=470, turn=6.0, long=1.0, wide=1.0):
    """White sock with a parted toe on a thick wooden sandal with two straps."""
    t = TAG[s]
    an = F.j("foot_" + t)
    ground = an * v3(1, 0, 1)
    m = rot((0, 1, 0), turn * s)
    place = lambda p: (np.asarray(p, float) * [wide, 1, long]) @ m.T + ground
    ix = -s  # the inner side of the foot

    def f(p):
        q = ((p - ground) @ m) / [wide, 1, long]
        d = join(bone(q, (0, height + 0.034, -0.028), (0, height + 0.022, 0.058), 0.044, 0.040), bone(q, (0, 0.080, -0.010), (0, ankle_top + 0.03, -0.004), 0.046, 0.042), 0.040)
        d = join(d, ball(q, (0, height + 0.020, 0.062), (0.057, 0.038, 0.046)), 0.026)
        d = join(d, np.minimum(ball(q, (0.029, height + 0.016, 0.096), (0.0275, 0.0225, 0.034)), ball(q, (-0.029, height + 0.016, 0.096), (0.0275, 0.0225, 0.034))), 0.007)
        d = d - 0.0012 * np.sin((q[..., 1] - 0.10) * 2 * np.pi / 0.040) * smoothstep(0.125, 0.150, q[..., 1])
        return np.maximum(d, np.maximum(height + 0.001 - q[..., 1], q[..., 1] - ankle_top))
    corners = np.array([place((x, y, z)) for x in (-0.085, 0.085) for y in (height - 0.01, ankle_top + 0.01) for z in (-0.10, 0.155)])
    F.add("tabi", "boot", mat, *field_mesh(f, corners.min(0), corners.max(0), 0.0040, tris), side=t, ao=0.5)
    a = np.linspace(0, 2 * np.pi, 20, endpoint=False)
    ca, sa = np.cos(a), np.sin(a)
    line = np.stack([sa * np.interp(ca, [-1, -0.3, 0.4, 1], [0.056, 0.060, 0.070, 0.064]), np.where(ca > 0, 0.134, 0.090) * np.sign(ca) * np.abs(ca) ** 0.72 + 0.012], 1)

    def pad(name, shape, y0, y1):
        c = shape.mean(0)
        rows = np.array([np.stack([c[0] + (shape[:, 0] - c[0]) * q, 0 * shape[:, 0] + y, c[1] + (shape[:, 1] - c[1]) * q], 1) for q, y in (((0.965, y0), (1.0, y0 + 0.004), (1.0, y1 - 0.004), (0.965, y1), (0.4, y1)) if y0 else ((0.0, y0), (0.97, y0), (1.0, y0 + 0.004), (1.0, y1)))])
        P = outward(grid_tris(place(rows), wrap_u=True), place((c[0], (y0 + y1) / 2, c[1])))
        F.add(name, "foot", sole, P, corner_normals(P, 40), side=t)
    pad("sole", line, 0.017, height)
    for name, lo, hi in (("sole_heel", -9, -0.012), ("sole_front", 0.030, 9)):
        q = line.copy()
        q[:, 1] = np.clip(q[:, 1], lo, hi)
        pad(name, q, 0.0, 0.021)
    # The straps start between the toes and run over the instep to the edge of the sole.
    base = v3(0, height + 0.012, 0.078)
    p, n = reach(f, np.repeat(place(base)[None], 4, 0), unit(np.array([(0, 0.95, 0.30), (0, 0.70, 0.70), (0, 0.35, 0.95), (0, 0.02, 1.0)])) @ m.T)
    F.add("strap", "boot", strap, *sweep(p + n * 0.001, half_round(0.0110, 0.0070, 3), n), side=t)
    for e in (1, -1):
        v = np.linspace(0, 1, 8)
        w = np.stack([e * np.sin(v * D(100)), np.cos(v * D(100)) * 0.95 + 0.02, 0.30 - 0.95 * v], -1)
        o = place(base * [0, 1, 1] - np.stack([0 * v, 0 * v, 0.030 * v], -1))
        p, n = reach(f, o, unit(w) @ m.T)
        F.add("strap", "boot", strap, *sweep(p + n * 0.001, half_round(0.0165, 0.0075, 4), n, scale=np.interp(v, [0, .3, 1], [0.7, 1, 1.05])), side=t)


def bell(F, name, c, d, x, r, region="weapon", mat="Gold", slot="Dark"):
    """Round bell with a raised girdle and a slot. d: where it hangs to, x: towards the viewer."""
    c, d = np.asarray(c, float), unit(d)
    x = unit(np.asarray(x, float) - d * (np.asarray(x, float) @ d))
    y = np.cross(d, x)
    a = np.linspace(0, 2 * np.pi, 12, endpoint=False)
    rows = [(0.05, -1.0), (0.42, -0.90), (0.76, -0.62), (0.96, -0.20), (0.97, -0.02), (1.10, 0.0), (1.10, 0.13), (0.96, 0.16), (0.84, 0.52), (0.50, 0.86), (0.05, 0.99)]
    G = np.array([c + d * v * r + (x * np.cos(a)[:, None] + y * np.sin(a)[:, None]) * q * r for q, v in rows])
    P = outward(grid_tris(G, wrap_u=True), c)
    F.add(name, region, mat, P, corner_normals(P, 44))
    for s in (1, -1):  # slot with a round upper end, in front and behind
        L = [(0.0, 0.30), (0.16, 0.36), (0.16, 0.56), (0.08, 0.62), (0.08, 0.96), (-0.08, 0.96), (-0.08, 0.62), (-0.16, 0.56), (-0.16, 0.36)]
        q = np.array([c + (d * v + y * u + x * s * math.sqrt(max(0, 1.0 - (v * 0.99) ** 2 - u * u)) * 1.02) * r for u, v in L])
        m = q.mean(0) + x * s * r * 0.02
        P = np.array([[m, q[i], q[(i + 1) % len(q)]] for i in range(len(q))])
        P = facing(P, np.broadcast_to(x * s, P.shape))
        F.add(name + "_slot", region, slot, P, corner_normals(P, 80))
