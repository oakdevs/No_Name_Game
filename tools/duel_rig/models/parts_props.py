"""Things fighters carry and wear besides plain armour: rope, lantern, mail, mace, prayer beads, curved blades, a second
weapon in the other hand, stand-up collars, wide sleeves, pouches, stitches. All are functions with the Fighter first.
"""
from contextlib import contextmanager

from surfaces import *  # noqa: F401,F403

UP = v3(0, 1, 0)


# ---------------------------------------------------------------- hands

@contextmanager
def other_hand(F, s, way, edge, region=None):
    """Weapons drawn inside this block (blade, guard, grip, fist) sit in the hand of side s: on the bone "weapon_l" if the
    skeleton has one, otherwise as a fixed part of the hand."""
    import skeleton as table
    region = region or ("weapon_l" if "weapon_l" in F.table else "hand")
    keep, add = (F.bones["weapon"], F.table["weapon"]), F.add
    F.bones["weapon"] = (F.j("hand_" + TAG[s]), table.frame(way, edge))
    F.table = {**F.table, "weapon": {**F.table["weapon"], "hand": TAG[s], "held": 0.0}}

    def moved(name, where, mat, P, N, uv=None, col=None, **k):
        if where == "weapon":
            name, where = name + "_2", region
            k["side"] = TAG[s]
        add(name, where, mat, P, N, uv, col, **k)
    F.add = moved
    try:
        yield
    finally:
        F.bones["weapon"], F.add = keep[0], add
        F.table = {**F.table, "weapon": keep[1]}


def fist_across(F, s, thumb, mat="Glove", scale=1.0, **k):
    """Fist round a handle that lies across, for a lantern or a bucket. thumb: where the thumb points."""
    el, wr, fa = F.forearm_frame(s)[:3]
    y = unit(np.asarray(thumb, float) - fa * (np.asarray(thumb, float) @ fa))
    had = F.bones.get("shield"), F.table
    F.bones["shield"], F.table = (wr, np.stack([np.cross(y, fa), y, fa], 1)), {**F.table, "shield": {"hand": TAG[s]}}
    F.fist(s, mat, scale, **k)
    F.table = had[1]
    if had[0] is None:
        del F.bones["shield"]
    else:
        F.bones["shield"] = had[0]


# ---------------------------------------------------------------- turned and wound pieces

def turned_piece(F, name, region, mat, rows, c, axis=(0, 1, 0), sides=16, crease=40, **k):
    """Lathe work anywhere on the model: rows of (radius, height along the axis from c)."""
    a, y = unit(axis), np.linspace(0, 2 * np.pi, sides, endpoint=False)
    x = unit(np.cross(a, v3(0, 0, 1) if abs(a[2]) < 0.9 else v3(1, 0, 0)))
    z = np.cross(x, a)
    c = np.asarray(c, float)
    G = np.array([c + a * h + (x * np.cos(y)[:, None] + z * np.sin(y)[:, None]) * r for r, h in rows])
    mid = np.broadcast_to(np.array([c + a * h for _, h in rows])[:, None], G.shape)
    slope = np.gradient(np.array(rows, float), axis=0)
    out = unit(G - mid) * slope[:, 1][:, None, None] - a * slope[:, 0][:, None, None]
    P = facing(grid_tris(G, wrap_u=True), grid_tris(out, wrap_u=True))
    F.add(name, region, mat, P, corner_normals(P, crease), **k)


def ring(F, name, region, mat, c, axis, r, thick, sides=6, count=24, squash=1.0, **k):
    """Round ring (torus) with its hole along `axis`."""
    a = unit(axis)
    x = unit(np.cross(a, UP if abs(a[1]) < 0.9 else v3(1, 0, 0)))
    y = np.cross(a, x)
    t = np.linspace(0, 2 * np.pi, count, endpoint=False)[:, None]
    F.add(name, region, mat, *sweep(np.asarray(c, float) + (x * np.cos(t) + y * np.sin(t) * squash) * r, round_profile(sides) * thick, a, closed=True, crease=75), **k)


def rope(F, name, region, mat, path, r, strands=3, pitch=0.045, step=0.0075, sides=9, closed=False, ends=0.0, **k):
    """Twisted rope along a path. pitch: length of one full turn; ends: length of a wrapped end piece."""
    path = np.asarray(path, float)
    if closed:
        path = np.concatenate([path, path[:1]])
    fine = even(path, np.linspace(0, 1, 160)) if not closed else spline(path, np.linspace(0, 1, 160))
    ln = np.linalg.norm(np.diff(fine, axis=0), axis=1).sum()
    n = max(4, int(ln / step))
    c = even(fine, np.linspace(0, 1, n))
    d = unit(np.gradient(c, axis=0))
    if closed:
        d[0] = d[-1] = unit(c[1] - c[-2])
    ref = v3(0.13, 0.99, 0.05) if np.abs(d[:, 1]).mean() < 0.6 else v3(0.05, 0.1, 1)
    x = unit(np.cross(d, ref))
    y = np.cross(d, x)
    turns = round(ln / pitch * strands) / strands if closed else ln / pitch
    a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    A, T = np.meshgrid(a, np.linspace(0, 1, n))
    rr = r * (1 - 0.26 * (1 - np.abs(np.sin((A + T * turns * 2 * np.pi) * strands / 2)) ** 0.7))
    G = c[:, None] + (x[:, None] * np.cos(A)[..., None] + y[:, None] * np.sin(A)[..., None]) * rr[..., None]
    P = facing(grid_tris(G, wrap_u=True), grid_tris(G - c[:, None], wrap_u=True))
    shade = grid_tris(np.repeat(((rr / r - 0.74) / 0.26 * 0.35 + 0.65)[..., None], 3, -1), wrap_u=True)
    same = np.abs(P - grid_tris(G, wrap_u=True)).max((1, 2)) < 1e-12
    shade = np.where(same[:, None, None], shade, shade[:, ::-1])
    F.add(name, region, mat, P, corner_normals(P, 80), None, shade, **k)
    if ends:
        turned_piece(F, name + "_end", region, mat, [(r * 0.5, -0.002), (r * 1.25, 0.0), (r * 1.25, ends * 0.30), (r * 1.05, ends * 0.36), (r * 1.18, ends * 0.42), (r * 1.55, ends), (r * 0.2, ends + 0.002)], c[-1], d[-1], 10, **k)


def tassel(F, name, region, mat, c, down, length, r, **k):
    turned_piece(F, name, region, mat, [(r * 0.30, 0), (r * 0.55, length * 0.05), (r * 0.62, length * 0.18), (r * 0.42, length * 0.26), (r * 0.80, length * 0.42), (r, length * 0.98), (r * 0.3, length)], c, down, 9, crease=38, **k)


def beads(F, name, region, mat, path, r, **k):
    """String of round beads that touch each other."""
    fine = even(path, np.linspace(0, 1, 200))
    way = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(fine, axis=0), axis=1))])
    n = max(2, int(way[-1] / (r * 1.86)))
    for t in np.linspace(0, way[-1], n):
        c = v3(*[np.interp(t, way, fine[:, i]) for i in range(3)])
        turned_piece(F, name, region, mat, [(r * math.sin(a), -r * math.cos(a)) for a in np.linspace(0.05, np.pi - 0.05, 6)], c, unit(v3(1, 0.3, 0.2)), 8, crease=80, **k)


# ---------------------------------------------------------------- lantern

def lantern(F, c, h=0.19, r=0.044, region="dyn:lantern0", metal_="Gold", glass="Glow", flame="Flame"):
    """Storm lantern that hangs with the top of its ring at c: domed cap with vents, lit panes between posts, foot."""
    c = np.asarray(c, float)
    big = r * 0.92
    ring(F, "lantern_ring", region, metal_, c - UP * big, (0, 0, 1), big, r * 0.115, 6, 18)
    top = c - UP * (big * 2 + h * 0.02)
    rows = [(r * 0.20, 0.03), (r * 0.30, 0.0), (r * 0.22, -0.05), (r * 0.42, -0.09), (r * 0.62, -0.15), (r * 1.02, -0.22), (r * 1.06, -0.25), (r * 0.86, -0.27), (r * 0.86, -0.34), (r * 1.0, -0.36), (r * 1.0, -0.40), (r * 0.80, -0.41)]
    turned_piece(F, "lantern_cap", region, metal_, [(a, b * h) for a, b in rows], top, sides=18)
    turned_piece(F, "lantern_glass", region, glass, [(r * 0.80, -0.40 * h), (r * 0.80, -0.82 * h)], top, sides=12, crease=5)
    rows = [(r * 0.80, -0.81), (r * 1.0, -0.82), (r * 1.0, -0.86), (r * 0.90, -0.88), (r * 0.62, -0.95), (r * 0.66, -0.98), (r * 0.60, -1.01), (0.0005, -1.01)]
    turned_piece(F, "lantern_foot", region, metal_, [(a, b * h) for a, b in rows], top, sides=18)
    for i in range(6):
        a = np.pi / 3 * (i + 0.5)
        d = v3(math.sin(a), 0, math.cos(a))
        F.add("lantern_post", region, metal_, *sweep(np.array([top + d * r * 0.88 - UP * h * 0.38, top + d * r * 0.88 - UP * h * 0.84]), round_profile(5) * r * 0.085, d))
        for y in (0.42, 0.80):
            F.add("lantern_stud", region, metal_, *dome(top + d * r * 0.93 - UP * h * y, d, r * 0.15, r * 0.12, 7, 2))
        q = v3(math.sin(a + np.pi / 6), 0, math.cos(a + np.pi / 6))
        F.add("lantern_vent", region, "Sole", *dome(top + q * r * 0.85 - UP * h * 0.305, q, r * 0.10, r * 0.03, 7, 1))
        # A flame on every pane, so it shows from all sides.
        side = np.cross(UP, q)
        o = top + q * r * 0.80 - UP * h * 0.79
        line = [(0, 0), (0.24, 0.05), (0.33, 0.16), (0.26, 0.30), (0.12, 0.42), (0.10, 0.62), (0.02, 0.72), (-0.08, 0.50), (-0.24, 0.32), (-0.32, 0.17), (-0.22, 0.05)]
        L = np.array([o + side * x * r + UP * y * h * 0.46 for x, y in line])
        m = L.mean(0) + q * r * 0.12
        P = np.array([[m, L[j], L[(j + 1) % len(L)]] for j in range(len(L))])
        P = facing(P, np.broadcast_to(q, P.shape))
        F.add("lantern_flame", region, flame, P, corner_normals(P, 80))


# ---------------------------------------------------------------- mail

def mail(F, name, region, mat, on, us, vs, r=0.0085, thick=0.0021, count=8):
    """Net of linked rings. on(u, v) -> (point, normal); us: list of u per row or one list; vs: rows from top to bottom."""
    for i, v in enumerate(vs):
        row = us(v) if callable(us) else us
        row = np.asarray(row, float)
        if i % 2:
            row = (row[1:] + row[:-1]) / 2
        for j, u in enumerate(row):
            p, n = on(u, v)
            tip = unit(n + UP * (0.42 if (i + j) % 2 else -0.30) + v3(0.30 if i % 2 else -0.30, 0, 0))
            ring(F, name, region, mat, p + n * thick, tip, r, thick, 3, count)


# ---------------------------------------------------------------- weapons

def mace_head(F, y, r, h, flanges=8, mat="Steel", core="Dark"):
    """Ball of bevelled flanges on a dark core, with collars and a point. y: middle, h: height without the point."""
    F.lathe("mace_core", core, [(r * 0.30, y - h * 0.48), (r * 0.62, y - h * 0.30), (r * 0.74, y + h * 0.05), (r * 0.62, y + h * 0.32), (r * 0.30, y + h * 0.46)], 16)
    F.lathe("mace_collar", mat, [(r * 0.30, y - h * 0.62), (r * 0.42, y - h * 0.60), (r * 0.42, y - h * 0.47), (r * 0.30, y - h * 0.45)], 14)
    F.lathe("mace_top", mat, [(r * 0.30, y + h * 0.44), (r * 0.42, y + h * 0.46), (r * 0.42, y + h * 0.56), (r * 0.26, y + h * 0.60), (r * 0.24, y + h * 0.64), (0.0004, y + h * 0.95)], 12, crease=28)
    prof = np.array([(0.36, -0.47), (0.74, -0.24), (1.0, 0.12), (0.98, 0.24), (0.62, 0.42), (0.36, 0.45)])
    for i in range(flanges):
        a = 2 * np.pi * i / flanges
        d, x = v3(math.sin(a), 0, math.cos(a)), v3(math.cos(a), 0, -math.sin(a))
        G = []
        for q, v in prof:
            c = UP * (y + v * h) + d * q * r
            w = r * (0.13 + 0.09 * math.sin(math.pi * np.clip((v + 0.47) / 0.92, 0, 1)))
            G.append([c - d * r * 0.24 - x * w, c - d * r * 0.02 - x * w, c + d * r * 0.05 - x * w * 0.45, c + d * r * 0.05 + x * w * 0.45, c - d * r * 0.02 + x * w, c - d * r * 0.24 + x * w])
        G = F.wp(np.array(G))
        c = F.wp(UP * y + d * r * 0.30)
        P = np.concatenate([outward(grid_tris(G), c)])
        F.add("mace_flange", "weapon", mat, P, corner_normals(P, 24))
        F.add("mace_stud", "weapon", mat, *dome(F.wp(UP * (y + h * 0.14) + d * r * 1.03), F.bones["weapon"][1] @ d, r * 0.12, r * 0.08, 7, 2))


def studded_band(F, y, r, w, mat="Steel", studs=8, stud=0.0045):
    F.lathe("shaft_band", mat, [(r * 0.8, y - w / 2 - 0.001), (r, y - w / 2), (r, y + w / 2), (r * 0.8, y + w / 2 + 0.001)], 14)
    for i in range(studs):
        a = 2 * np.pi * i / studs
        d = v3(math.sin(a), 0, math.cos(a))
        F.add("shaft_stud", "weapon", mat, *dome(F.wp(UP * y + d * r), F.bones["weapon"][1] @ d, stud, stud * 0.7, 6, 1))


def curved_blade(F, spine, width, thick=0.0075, mat="Steel", bevel=0.55, steps=16, name="blade"):
    """Blade along a curve. spine: (height, distance towards the edge) points from the guard to the tip, the blunt back of
    the blade; width: width at each of those points. bevel: share of the width that is ground to the edge."""
    t = np.linspace(0, 1, steps)
    s = spline(np.array(spine, float), t)
    w = np.maximum(np.interp(t, np.linspace(0, 1, len(width)), width), 0.0006)
    d = unit(np.gradient(s, axis=0))
    n = np.stack([-d[:, 1], d[:, 0]], 1)
    n = np.where(n[:, 1:] < 0, -n, n)  # across the blade, towards the edge
    G = []
    for p, m, q in zip(s, n, w):
        k = thick * min(1.0, q / (max(width) * 0.55))
        row = [(0.0, p), (k, p + m * q * 0.10), (k, p + m * q * (1 - bevel)), (0.0, p + m * q), (-k, p + m * q * (1 - bevel)), (-k, p + m * q * 0.10)]
        G.append([(x, *o) for x, o in row])
    G = np.array(G)
    G = np.concatenate([np.broadcast_to(G[0].mean(0), G[:1].shape), G])
    mid = np.broadcast_to(G.mean(1, keepdims=True), G.shape)
    A, B = F.wp(G), F.wp(mid)
    P = facing(grid_tris(A, wrap_u=True), grid_tris(A - B, wrap_u=True))
    F.add(name, "weapon", mat, P, corner_normals(P, 13))


def bent_guard(F, span, y=0.045, droop=0.022, r=0.0125, mat="Gold", hook=1.0):
    """Short crossguard of a dagger or sabre whose ends bend towards the hand. hook: how much the end on the edge side does."""
    z = np.linspace(-1, 1, 15)
    path = np.stack([0 * z, y - droop * np.abs(z) ** 2.2 * np.where(z > 0, hook, 1), z * span], 1)
    w = r * np.interp(np.abs(z), [0, 0.35, 0.8, 1], [1.25, 1.0, 0.95, 0.55])
    F.add("guard", "weapon", mat, *sweep(F.wp(path), round_profile(8), F.bones["weapon"][1][:, 0], scale=np.stack([w, w * 0.85], 1), crease=60))
    for q in (1, -1):
        F.add("guard_stud", "weapon", mat, *dome(F.wp((q * r * 1.0, y + 0.001, 0)), F.bones["weapon"][1][:, 0] * q, r * 0.55, r * 0.35, 9, 2))


# ---------------------------------------------------------------- clothes

def stand_collar(F, y0, y1, r0, r1, z, open_=28, mat="Cloak", trim=("Gold", 0.0095, 0.0042), notch=0.0, region="chest", thick=0.005, name="collar", back_up=0.0, open_top=None):
    """Stiff collar round the neck, open in front. r0, r1: (half width, half depth) below and above; notch: how much lower
    the front corners are. open_top: the opening at the upper edge, for a V."""
    open_top = open_ if open_top is None else open_top
    G = []
    for v in np.linspace(0, 1, 5):
        a = open_top + (open_ - open_top) * v
        q = np.radians(np.linspace(a, 360 - a, 29))
        rx, rz = r1[0] + (r0[0] - r1[0]) * v, r1[1] + (r0[1] - r1[1]) * v
        top = y1 - notch * np.clip(np.cos(q), 0, 1) + back_up * np.clip(-np.cos(q), 0, 1)
        G.append(np.stack([rx * np.sin(q), top + (y0 - top) * v, rz * np.cos(q) + z], -1))
    F.cloth(name, region, mat, np.array(G), thick, 60, (0, (y0 + y1) / 2, z), (trim[0], "tlr", trim[1], trim[2]) if trim else None)


def wide_sleeve(F, s, r=(0.070, 0.085, 0.098), end=0.45, mat="Robe", hem=None, fold=0.006, lead=0.02, rows=9, count=22, sag=0.02):
    """Open sleeve over a bare arm. r: at the shoulder, the elbow and the opening; end: share of the forearm it covers;
    sag: how much lower the cloth hangs below the arm at the opening."""
    t = TAG[s]
    sh, el, wr = F.j("uarm_" + t), F.j("farm_" + t), F.j("hand_" + t)
    ua = unit(el - sh)
    stop = el + (wr - el) * end
    path = even(spline(np.array([sh - ua * lead, (sh + el) / 2, el - ua * 0.02, stop]), np.linspace(0, 1, 60)), np.linspace(0, 1, rows))
    d = unit(np.gradient(path, axis=0))
    q = np.linspace(0, 2 * np.pi, count, endpoint=False)
    G = []
    for i, (p, a) in enumerate(zip(path, d)):
        v = i / (rows - 1)
        x = unit(np.cross(a, v3(0, 0.3, 1)))
        y = np.cross(a, x)
        rr = np.interp(v, [0, 0.55, 1], r) + fold * np.sin(q * 5 + v * 4) * v
        g = p + x * (np.cos(q) * rr)[:, None] + y * (np.sin(q) * rr)[:, None]
        g[:, 1] -= sag * v ** 2 * np.clip(-(g[:, 1] - p[1]) / max(r), 0, 1)
        G.append(g)
    F.tube("wide_sleeve", "sleeve", mat, np.array(G)[::-1], 70, 3, [(0, *hem)] if hem else (), side=t)


def pouch(F, name, region, c, n, size=(0.036, 0.046, 0.022), mat="Leather", button="Gold", up=(0, 1, 0), **k):
    """Belt or thigh pouch with a pointed flap. n: away from the body."""
    n = unit(n)
    y = unit(np.asarray(up, float) - n * (np.asarray(up, float) @ n))
    x = np.cross(y, n)
    c = np.asarray(c, float)
    M = np.stack([x, y, n], 1)
    w, h, d = size
    G = []
    for z, g in ((0, 0.98), (d * 0.75, 1.0), (d, 0.90)):
        G.append([(-w * g, -h * g, z), (-w * g, h * g, z), (w * g, h * g, z), (w * g, -h * g, z)])
    G.append([(0, 0, d)] * 4)
    P = outward(grid_tris(c + np.array(G) @ M.T, wrap_u=True), c + n * d * 0.4)
    F.add(name, region, mat, P, corner_normals(P, 40), **k)
    z = d + 0.0035
    flap = np.array([[(-w * 1.06, h * 1.06, 0.0), (0, h * 1.06, 0.0), (w * 1.06, h * 1.06, 0.0)], [(-w * 1.06, h * 1.04, z), (0, h * 1.04, z), (w * 1.06, h * 1.04, z)], [(-w * 1.06, h * 0.28, z), (0, -h * 0.12, z + 0.002), (w * 1.06, h * 0.28, z)]])
    F.add(name + "_flap", region, mat, *sheet(c + flap @ M.T, 0.005, crease=30, center=c), **k)
    F.add(name + "_button", region, button, *dome(c + M @ v3(0, h * 0.14, z + 0.001), n, w * 0.24, w * 0.17, 10, 2), **k)


def stitches(F, name, region, on, spots, mat="Thread", r=0.0030, length=0.020, **k):
    """Coarse stitches. on(x, y) -> (point, normal, across, along); spots: (x, y, degrees) of each."""
    for x, y, deg in spots:
        p, n, a, b = on(x, y)
        w = a * math.cos(D(deg)) + b * math.sin(D(deg))
        F.add(name, region, mat, *sweep(np.array([p - w * length / 2, p - w * length * 0.3 + n * r * 0.9, p + w * length * 0.3 + n * r * 0.9, p + w * length / 2]), round_profile(6) * r, n, crease=60), **k)


def strap(F, name, region, mat, a, b, y, r, w=0.018, h=0.006, count=22, squash=1.0, **k):
    """Belt round a limb: from joint a to joint b (points), at the height y, radius r."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    c = a + (b - a) * (y - a[1]) / (b[1] - a[1])
    d = unit(b - a)
    q = np.linspace(0, 2 * np.pi, count, endpoint=False)
    x = unit(np.cross(d, v3(0, 0, 1)))
    z = np.cross(x, d)
    out = x * np.cos(q)[:, None] + z * np.sin(q)[:, None]
    F.add(name, region, mat, *sweep(c + out * r * np.stack([np.ones(count), np.ones(count), np.full(count, squash)], 1), bar(w, h, 0.3), out, closed=True, crease=42), **k)
    return c


def v_roll(rx, rz, y, front=0.0, back=0.0, z=0.0, r=0.028, r_front=None, r_back=None, side=0.0, wide=(75, 85), sharp=(1.0, 1.0), count=40):
    """Like cloth_roll, but the fold runs straight down to a V in front and behind. wide: degrees on each side of the
    middle over which it sinks (front, back); sharp: above 1 the V is hollow, below 1 it is round."""
    a = np.linspace(-np.pi, np.pi, count, endpoint=False)
    f = np.clip(1 - np.abs(a) / D(wide[0]), 0, 1) ** sharp[0]
    g = np.clip(1 - (np.pi - np.abs(a)) / D(wide[1]), 0, 1) ** sharp[1]
    path = np.stack([rx * np.sin(a), y - front * f - back * g - side * np.sin(a) ** 2, rz * np.cos(a) + z], 1)
    return path, r + ((r if r_front is None else r_front) - r) * f + ((r if r_back is None else r_back) - r) * g


# ---------------------------------------------------------------- loose hood and shoulder cape

class LooseHood:
    """Raised hood that has slipped back: the front edge is a line edge = [(height, z), ..] seen from the side, so face, ear and
    hair stay free. All in the head's space. peak: points and radii of the end that hangs behind.

        hood = LooseHood(H, "Hood", edge=[..]); hood.build(); hood.patch(..); p, n = hood.on(direction)
    """

    def __init__(self, H, mat, edge, center=(0, 0.945, -0.045), radii=(0.150, 0.155, 0.150), skirt=((0.90, 0.150), (0.80, 0.168), (0.735, 0.120)), peak=(), shift=0.0, thick=0.008, z=-0.040, slant=0.0):
        self.H, self.mat, self.c = H, mat, v3(*center)
        y, e = np.array(edge, float).T
        order = np.argsort(y)

        def shape(p, grow=0.0):
            d = ball(p, center, np.array(radii) + grow)
            for (ya, ra), (yb, rb) in zip(skirt, skirt[1:]):
                d = join(d, bone(p, (shift, ya, z), (shift, yb, z), ra + grow, rb + grow), 0.02)
            for (a, ra), (b, rb) in zip(peak, peak[1:]):
                d = join(d, bone(p, a, b, ra + grow, max(rb + grow, 0.002)), 0.035)
            return d

        def f(p):
            d = np.maximum(shape(p), -shape(p, -thick))
            front = p[..., 2] - np.interp(p[..., 1], y[order], e[order]) - slant * p[..., 0]
            return np.maximum(common(d, front, 0.004), skirt[-1][0] - p[..., 1])
        self.shape, self.f, self.low = shape, f, skirt[-1][0]

    def build(self, tris=2600, tint=(0.42, 0.36, 0.36), region="head"):
        P, N = field_mesh(self.f, (-0.235, self.low - 0.01, -0.29), (0.235, 1.17, 0.13), 0.0046, tris)
        inside = self.shape(P) < -0.004
        col = np.where(inside[..., None], np.array(tint), 1.0)
        self.H.add("hood", self.mat, P, N, col=col, region=region, ao=0.9)

    def on(self, d, off=0.0, start=None):
        p, n = reach(self.shape, np.broadcast_to(self.c if start is None else np.asarray(start, float), np.shape(d)), np.asarray(d, float))
        return p + n * off, n

    def frame(self, d, up=(0, 1, 0)):
        """Point, normal, across and along at the direction d."""
        p, n = self.on(np.asarray(d, float)[None], 0.0)
        p, n = p[0], n[0]
        b = unit(np.asarray(up, float) - n * (np.asarray(up, float) @ n))
        return p, n, np.cross(b, n), b

    def spot(self, d, up=(0, 1, 0)):
        """A function (x, y) -> (point, normal, across, along) for stitches and patches round the direction d."""
        p0, n0, a0, b0 = self.frame(d, up)

        def on(x, y):
            p, n, a, b = self.frame(p0 + a0 * x + b0 * y - self.c, up)
            return p, n, a, b
        return on

    def patch(self, on, outline, mat, h=0.004, rows=4, region="head", name="patch"):
        """Four-cornered patch: outline as (x, y) of the corners bottom left, bottom right, top right, top left."""
        A, B, C, E = np.array(outline, float)
        G = [[on(*((A * (1 - u) + B * u) * (1 - v) + (E * (1 - u) + C * u) * v))[:2] for u in np.linspace(0, 1, rows)] for v in np.linspace(1, 0, rows)]
        self.H.add(name, mat, *sheet(np.array([[p + n * h for p, n in row] for row in G]), h * 1.6, crease=40, center=self.c), region=region)


def open_mantle(F, name, mat, collar, hem, z=-0.03, open_=(34, 40), folds=9, fold=0.008, round_=0.55, nu=41, nv=8, region="capelet", thick=0.006, trim=None):
    """Short cape over the shoulders, open in front. collar: (half width, front, back, height); hem: (half width, front, back,
    height at the front edge, at the side, behind); open_: half the gap in degrees at the collar and at the hem;
    round_: how far the cloth bulges over the shoulders."""
    G = []
    for v in np.linspace(0, 1, nv):
        g = open_[0] + (open_[1] - open_[0]) * v
        a = np.radians(np.linspace(g, 360 - g, nu))
        s, c = np.sin(a), np.cos(a)
        rear = np.clip(1 - np.abs(np.pi - a) / D(95), 0, 1) ** 1.1  # runs out in a point behind
        low = np.where(c > 0, hem[4] + (hem[3] - hem[4]) * np.clip(c / math.cos(D(open_[1])), 0, 1) ** 1.3, hem[4]) + (hem[5] - hem[4]) * rear
        w, h = math.sin(math.pi / 2 * v) ** (1 - round_ * 0.4), v ** (1 + round_)
        rx = collar[0] + (hem[0] - collar[0]) * w
        rz = np.where(c > 0, collar[1] + (hem[1] - collar[1]) * w, collar[2] + (hem[2] - collar[2]) * w)
        wave = fold * v * np.sin(a * folds)
        G.append(np.stack([(rx + wave) * s, collar[3] + (low - collar[3]) * h, (rz + wave) * c + z], -1))
    G = np.array(G)
    F.cloth(name, region, mat, G, thick, 75, (0, hem[4] - 0.05, z), trim)
    return G
