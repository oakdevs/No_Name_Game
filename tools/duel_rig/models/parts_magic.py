"""For those who fight with magic: eight-pointed stars, crescent moons, scrollwork, long drops, spell book, open hand with a light."""
from surfaces import *  # noqa: F401,F403


def star8(F, c, n, up, r, short=0.74, depth=None, inner=0.30, mat="Gold", region="torso", name="star", both=False, wide=1.0, **k):
    """Star with four long and four short points, each with a ridge. r: length of the points up and down; wide: of those to the sides;
    short: share of the four between them. both: a solid star, ridged on either side."""
    c, n = np.asarray(c, float), unit(n)
    y = unit(np.asarray(up, float) - n * (np.asarray(up, float) @ n))
    x = np.cross(y, n)
    depth = r * 0.075 if depth is None else depth
    a = np.arange(16) * np.pi / 8
    q = np.where(np.arange(16) % 2 == 1, inner, np.where(np.arange(16) % 4 == 0, 1.0, short)) * r
    flat = np.where(np.arange(16) % 8 == 4, wide, 1.0) * q
    ring = c + x * (np.sin(a) * flat)[:, None] + y * (np.cos(a) * q)[:, None]
    P = []
    for s in ((1, -1) if both else (1,)):
        t = np.array([[ring[i] - n * s * (0 if both else 0.002), ring[(i + 1) % 16] - n * s * (0 if both else 0.002), c + n * depth * s] for i in range(16)])
        P.append(facing(t, np.broadcast_to(n * s, t.shape)))
    P = np.concatenate(P)
    F.add(name, region, mat, P, corner_normals(P, 5), **k)


def crescent(F, c, n, up, r, turn=0.0, depth=0.006, hollow=0.72, shift=0.40, mat="Gold", region="torso", name="crescent", scrolls=0, back=False, rows=17, **k):
    """Crescent moon. turn: degrees its horns are turned from straight up, clockwise as one looks at it; hollow, shift: size and place of
    the circle cut out of it; scrolls: number of engraved curls; back: also seen from behind."""
    c, n = np.asarray(c, float), unit(n)
    y = unit(np.asarray(up, float) - n * (np.asarray(up, float) @ n))
    x = np.cross(y, n)  # to the left of the picture's viewer it runs the other way
    m = rot(n, -turn)
    x, y = m @ x, m @ y
    # The horns lie where both circles meet.
    d, h = shift * r, hollow * r
    v = (r * r - h * h + d * d) / (2 * d)
    a0, b0 = math.atan2(math.sqrt(max(r * r - v * v, 0)), v), math.atan2(math.sqrt(max(r * r - v * v, 0)), v - d)
    t = np.linspace(-1, 1, rows)
    t = np.sign(t) * np.abs(t) ** 0.85
    A, B = np.pi - (np.pi - a0) * -t, np.pi - (np.pi - b0) * -t
    outer = np.stack([np.sin(A) * r, np.cos(A) * r], -1)
    inner = np.stack([np.sin(B) * h, np.cos(B) * h + d], -1)
    lift = np.sqrt(np.clip(1 - np.abs(t) ** 3, 0, 1))
    put = lambda q, z: c + x * q[:, :1] + y * q[:, 1:] + n * np.reshape(z, (-1, 1))
    for s in ((1, -1) if back else (1,)):
        G = np.array([put(outer * (1 - u) + inner * u, s * depth * w * (0.25 + 0.75 * lift) - (0.002 if u in (0, 1) and not back else 0)) for u, w in ((0, 0.0), (0.06, 0.80), (0.16, 0.95), (0.24, 0.70), (0.76, 0.70), (0.84, 0.95), (0.94, 0.80), (1, 0.0))])
        P = facing(grid_tris(G), np.broadcast_to(n * s, grid_tris(G).shape))
        F.add(name, region, mat, P, corner_normals(P, 40), **k)
    for i in range(scrolls):
        u = (i + 0.5) / scrolls * 1.36 - 0.68
        j = np.interp(u, t, np.arange(rows))
        o, e = (np.array([np.interp(j, np.arange(rows), q[:, w]) for w in (0, 1)]) for q in (outer, inner))
        w = np.linalg.norm(o - e) * 0.33
        s = 1 if i % 2 else -1
        g = np.linspace(0.0, 5.2, 10)
        sp = (o + e) / 2 + np.stack([np.cos(g * s + u * 2) * w * (1.0 - g / 6.2), np.sin(g * s + u * 2) * w * (1.0 - g / 6.2)], -1)
        F.add(name + "_scroll", region, mat, *sweep(put(sp, np.full(10, depth * 0.88)), half_round(w * 0.34, w * 0.34, 3), n, scale=np.linspace(1.2, 0.8, 10)), **k)


def scroll(F, on, path, w=0.0060, h=0.0030, mat="Gold", region="chest", name="scroll", steps=12, ends=(0.55, 0.45), **k):
    """Raised curl on a surface. on(points): (points, normals) in space for flat ones; path: the curl in the same flat coordinates."""
    p, n = on(spline(np.array(path, float), np.linspace(0, 1, steps)))
    t = np.linspace(0, 1, steps)
    F.add(name, region, mat, *sweep(p, half_round(w, h, 4), n, scale=np.interp(t, [0, 0.35, 1], [ends[0], 1.0, ends[1]])), **k)


def rhomb_drop(F, c, n, size=(0.0115, 0.024), gem="Amethyst", mat="Gold", beads=(0.0060, 0.0042), tail=0.0034, wire=0.0030, region="head", name="long_drop", almond=0.0, **k):
    """Long pendant: two beads, a cut stone in a golden frame, a last bead. c: where it hangs; almond: 0 a rhomb, 1 a pointed oval."""
    from parts_finery import ball_mesh
    c, y = np.asarray(c, float), 0.0
    for r in beads:
        y -= r
        F.add(name + "_bead", region, mat, *ball_mesh(c + v3(0, y, 0), r, 8, 5), **k)
        y -= r * 0.9
    w, h = size
    n = unit(n)
    up = v3(0, 1, 0)
    x = unit(np.cross(up, n))
    m = c + v3(0, y - h - wire, 0)
    b = 0.5 + 0.30 * almond
    ring = np.array([(0, h), (w * b, h * 0.5), (w, 0), (w * b, -h * 0.5), (0, -h), (-w * b, -h * 0.5), (-w, 0), (-w * b, h * 0.5)])
    path = m + x * ring[:, :1] + up * ring[:, 1:]
    F.add(name + "_frame", region, mat, *sweep(path, round_profile(5) * wire * [0.62, 0.95], n, closed=True, crease=40), **k)
    for s in (1, -1):
        P = np.array([[path[i], path[(i + 1) % 8], m + n * s * w * 0.55] for i in range(8)])
        P = facing(P, np.broadcast_to(n * s, P.shape))
        F.add(name, region, gem, P, corner_normals(P, 5), **k)
    if tail:
        F.add(name + "_bead", region, mat, *ball_mesh(m - v3(0, h + wire + tail * 0.6, 0), tail, 7, 4), **k)
    return m


def spell_book(F, frame, size=(0.150, 0.205, 0.034), region="shield", cover="Panel", paper="Paper", gold="Gold", name="book", star=0.062, corner=0.044, **k):
    """Heavy closed book with golden corners and an eight-pointed star. frame = (centre, towards the fore edge, up, out of the front cover)."""
    from parts_staff import tome
    c, x, y, n = (np.asarray(q, float) for q in frame)
    x, y, n = unit(x), unit(y), unit(n)
    w, h, d = size
    tome(F, name, region, frame, size, cover, paper, gold, gem=None, **k)
    L = np.array([(-0.06, 1.06), (1.0, 1.06), (1.0, 0.72), (0.74, 0.62), (0.52, 0.44), (0.38, 0.22), (0.28, -0.02), (-0.06, -0.02)]) * corner
    for sx in (1, -1):
        for sy in (1, -1):
            for s in (1, -1):
                o = c + x * sx * w / 2 + y * sy * h / 2 + n * s * (d / 2 - 0.0005)
                q = np.stack([-L[:, 0], L[:, 1] - corner], -1)
                F.add(name + "_corner", region, gold, *solid(q, 0.0050, (o, x * sx, y * sy, n * s), bevel=0.12), **k)
                if s > 0:
                    F.add(name + "_stud", region, gold, *dome(o - x * sx * corner * 0.30 - y * sy * corner * 0.26 + n * 0.0045, n, 0.0062, 0.0040, 8, 2), **k)
    star8(F, c + n * (d / 2 + 0.0004), n, y, star, 0.72, star * 0.075, 0.30, gold, region, name + "_star", wide=0.86, **k)
    for v in (-0.17, 0.17):  # more bands on the spine
        a = np.linspace(-np.pi / 2, np.pi / 2, 7)
        F.add(name + "_ring", region, gold, *sweep([c - x * (w / 2 + math.cos(q) * 0.0095) + y * v * h + n * math.sin(q) * d * 0.52 for q in a], half_round(0.009, 0.004, 4), np.array([-x * math.cos(q) + n * math.sin(q) for q in a])), **k)


def open_hand(F, s, mat="Skin", scale=1.0, tris=900, uv=0.004, curl=1.0, nails=None, tint=(0.72, 0.56, 0.50)):
    """Open hand that carries a light: the palm looks along the weapon's +Y, the fingers point along its +Z (with "hand" in the table)."""
    t = TAG[s]
    el, wr, fa = F.forearm_frame(s)[:3]
    W = F.bones["weapon"][1]
    y, z = W[:, 1], W[:, 2]
    M = np.stack([np.cross(y, z) * s, y, z], 1)  # x: to the thumb
    b = unit((-fa) @ M) * 0.050

    # Knuckle, two bends and tip of the four fingers, first to little; then the thumb.
    fingers = []
    for x, z0, ln, r, bow in ((0.0225, 0.050, 0.94, 0.0098, 0.80), (0.0075, 0.054, 1.04, 0.0102, 0.95), (-0.0075, 0.052, 0.98, 0.0098, 1.15), (-0.0215, 0.046, 0.82, 0.0088, 1.45)):
        g = bow * curl
        fan = x * 0.20
        fingers.append(([v3(x * 0.92, 0.000, z0 - 0.018), v3(x, 0.001, z0 + 0.004), v3(x + fan * 0.6, 0.004 + 0.010 * g, z0 + 0.030 * ln), v3(x + fan, 0.012 + 0.024 * g, z0 + 0.050 * ln), v3(x + fan * 1.2, 0.020 + 0.036 * g, z0 + 0.062 * ln)], [r * 1.12, r * 1.08, r, r * 0.90, r * 0.70]))
    thumb = ([v3(0.012, 0.000, -0.004), v3(0.032, 0.010, 0.014), v3(0.043, 0.022, 0.034), v3(0.046, 0.034, 0.050)], [0.0150, 0.0130, 0.0108, 0.0078])

    def f(p):
        q = (p - wr) @ M / scale
        d = box(q, (0, -0.002, 0.026), (0.0300, 0.0120, 0.0290), 0.0110)
        d = join(d, bone(q, b, (0, -0.001, 0.004), 0.0230, 0.0235), 0.018)
        d = join(d, ball(q, (0.018, 0.005, 0.014), (0.0140, 0.0100, 0.0200)), 0.008)  # ball of the thumb
        d = join(d, ball(q, (-0.018, 0.004, 0.018), (0.0110, 0.0080, 0.0220)), 0.008)
        d = carve(d, ball(q, (0, 0.017, 0.030), (0.0160, 0.0085, 0.0200)), 0.010)
        near = np.stack([chain(q, *g, 0.004) for g in fingers], -1)
        e = near[..., 0]
        for i in range(1, 4):
            e = join(e, near[..., i], 0.0022)
        two = np.sort(near, -1)
        furrow = np.clip(1 - (two[..., 1] - two[..., 0]) / 0.0045, 0, 1) * smoothstep(0.044, 0.058, q[..., 2])
        d = join(d, e, 0.006)
        return join(d, chain(q, *thumb, 0.005), 0.008) * scale, furrow

    P, N = field_mesh(lambda p: f(p)[0], wr - 0.135 * scale, wr + 0.135 * scale, 0.0022 * scale, tris)
    col = 1 - f(P)[1][..., None] * (1 - np.array(tint))
    F.add("open_hand", "hand", mat, P, N, np.full(P.shape[:2] + (2,), uv), col, side=t, ao=0.8)
    if nails:
        for pts, r in fingers + [thumb]:
            way = unit(pts[-1] - pts[-2])
            out = unit(v3(0, -1, 0) - way * (v3(0, -1, 0) @ way))
            c = wr + M @ ((pts[-1] + out * r[-1] * 0.55) * scale)
            P, N = lock([c - M @ way * 0.006 * scale, c + M @ way * 0.004 * scale, c + M @ way * 0.014 * scale], r[-1] * 0.75 * scale, r[-1] * 0.45 * scale, normals=M @ out, steps=4, sides=4, root=0.9, belly=0.3, point=1.6)[:2]
            F.add("nail", "hand", nails, P, N, side=t)
