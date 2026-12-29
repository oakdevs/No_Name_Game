"""Dragon folk: a head with a muzzle that carries the drawn face, ridged fins and spines, plates of the throat, scales, claws.

    H = dragon_head(F, 1.42, sections=((z, half width, top, bottom), ..), skull=((0, .878, -.010), (.070, .042, .052)), ...)
    drawn_face(H, "krex_face.png", "faces_krex.png", marks=(196, 362, 490), outline=FACE, keep=[whole(FACE)], hold=0.0, rose=0.0)
    plain_neck(F.picture("krex_face.png"))
    H.build(2800)
    throat(H, "Belly", "BellyDark", (.690, .800))
    fin(H, [(x, y, z), ..], .018, strip=0, face=(0, 0, 1))
    scales(F, on, rows=[(y, first degree, last degree, count), ..], size=(.030, .034))
    claws(F, -1)
"""
from parts import *  # noqa: F401,F403


def dragon_head(F, scale, sections, skull, brow, cheek, nostril, neck, bridge=(), bumps=(), blend=0.016):
    """sections: the muzzle from back to front as ovals; brow: ridge over the eye as [((x, y, z), radius)]; cheek, nostril:
    (center, radii) of the left one; neck: [((x, y, z), radius)]; bridge: the ridge from between the eyes down
    to the nose, like brow; bumps: further (center, radii, blend) of the left side."""
    zs, w, hi, lo = np.array(sections, float).T
    fine = np.linspace(zs[0], zs[-1], 200)

    def even_(v):
        v = np.interp(fine, zs, v)
        for _ in range(2):
            v = np.convolve(np.pad(v, 7, mode="edge"), np.ones(15) / 15, "valid")
        return v
    W, T, B = even_(w), even_(hi), even_(lo)
    end = 0.026  # the tip is round
    cap = np.sqrt(np.clip(1 - np.clip((fine - (zs[-1] - end)) / end, 0, 1) ** 2, 0, 1))
    M = (T + B) / 2
    HH = (T - B) / 2 * (0.12 + 0.88 * cap)
    W = W * (0.12 + 0.88 * cap)

    def muzzle(p):
        z = p[..., 2]
        a, h, m = (np.interp(z, fine, v) for v in (W, HH, M))
        r = np.sqrt((p[..., 0] / a) ** 2 + ((p[..., 1] - m) / h) ** 2)
        return np.maximum((r - 1) * np.minimum(a, h) * 0.85, np.maximum(z - zs[-1], zs[0] - z))

    def f(q):
        p = mirror(q)
        d = join(ball(p, *skull), muzzle(p), 0.020)
        d = join(d, ball(p, *cheek), blend)
        for c, r, b in bumps:
            d = join(d, ball(p, c, r), b)
        d = join(d, chain(p, [v3(*c) for c, _ in brow], [r for _, r in brow], 0.005), 0.009)
        if bridge:
            d = join(d, chain(p, [v3(*c) for c, _ in bridge], [r for _, r in bridge], 0.005), 0.012)
        d = join(d, ball(p, *nostril), 0.010)
        return join(d, chain(p, [v3(*c) for c, _ in neck], [r for _, r in neck]), 0.014)
    return F.head(scale=scale, field=f, shape={"width": 0.8, "ear": 0, "long": 0.0, "crown": 0.05})


def plain_neck(path, share=0.112):
    """The neck takes its colour from the lowest rows of the face picture: make them plain skin."""
    from PIL import Image
    a = np.asarray(Image.open(path).convert("RGB"), float).copy()
    n = int(a.shape[0] * share)
    k = np.clip(np.arange(n) / (n * 0.5), 0, 1)[:, None, None]
    a[-n:] = a[-n:] * (1 - k) + a[4, 4] * k
    Image.fromarray(a.clip(0, 255).astype(np.uint8)).save(path, optimize=True)


def whole(outline, inset=0.0025, low=0.0):
    """The drawn face as one polygon for keep=."""
    o = sorted(outline)
    return [(w - inset, y + low) for y, w in o] + [(-(w - inset), y + low) for y, w in reversed(o)]


def throat(H, mat, dark, span, wide=58, rows=5, lift=0.0035, dip=0.014, nu=11):
    """Broad plates down the front of the neck, each with a pointed lower edge."""
    q = np.linspace(-wide, wide, nu)
    ys = np.linspace(span[1], span[0], rows + 1)
    point = dip * (1 - np.abs(q) / wide)
    for i, (a, b) in enumerate(zip(ys, ys[1:])):
        G = []
        for v, off in ((0.0, lift * 0.35), (0.75, lift), (0.96, lift * 0.9), (1.0, 0.0)):
            y = a + (b - a) * v - point
            G.append(H.ring(y, np.radians(q), off)[0])
        P = grid_tris(np.array(G))
        c = P.mean(1)
        P = facing(P, np.repeat(unit(c * [1, 0, 1] - [0, 0, c[:, 2].min() - 0.03])[:, None], 3, 1))
        H.add("throat", mat, P, corner_normals(P, 60), ao=0.5)


def fin(H, path, w, strip=0, face=(0, 0, 1), h=0.38, steps=9, root=0.55, belly=0.34, point=1.5, strips=8, name="fin", mat="Hair", region="head", add=None, **k):
    """Leathery fin or tuft of a crest: a blade with a ridge on both sides, carved, not round. face: where its broad side looks."""
    t = np.linspace(0, 1, steps)
    c = spline(np.array(path, float), t)
    d = unit(np.gradient(c, axis=0))
    n = np.broadcast_to(np.array(face, float), c.shape)
    n = unit(n - d * (n * d).sum(-1, keepdims=True))
    b = np.cross(d, n)
    env = np.where(t < belly, root + (1 - root) * np.sin(np.pi / 2 * t / belly), 1 - np.clip((t - belly) / (1 - belly), 0, 1) ** point)
    env = np.maximum(env, 0.004) * w
    G = np.stack([c + b * env[:, None], c + n * (env * h)[:, None], c - b * env[:, None], c - n * (env * h)[:, None]], 1)
    P = grid_tris(G, wrap_u=True)
    mid = grid_tris(np.broadcast_to(c[:, None], G.shape), wrap_u=True)
    if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * (P.mean(1) - mid.mean(1))).sum() < 0:
        P = P[:, ::-1]
    cap = np.array([[G[0, 0], G[0, 1], G[0, 2]], [G[0, 0], G[0, 2], G[0, 3]]])
    P = np.concatenate([P, facing(cap, np.broadcast_to(-d[0], cap.shape))])
    # Where each corner lies in the painted strip: across from edge to edge, along from the root to the tip.
    near = np.linalg.norm(P[:, :, None] - c, axis=-1).argmin(-1)
    x = ((P - c[near]) * b[near]).sum(-1) / env[near]
    uv = np.stack([(strip + 0.5 + np.clip(x, -1, 1) * 0.44) / strips, np.clip(t[near], 0.01, 0.99)], -1)
    keep = np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=-1) > 1e-11
    P, uv = P[keep], uv[keep]
    if add:
        add(name, region, mat, P, corner_normals(P, 40), uv, **k)
    else:
        H.add(name, mat, P, corner_normals(P, 40), uv, region=region, **k)


def scales(F, on, rows, size, mat="Scale", region="torso", name="scales", lift=0.0085, tone=(1.0, 0.84), ridge=0.0035, **k):
    """Overlapping shield-shaped scales. on(degrees, heights, off) -> (P, N); rows from the top: (height, first, last degree, count);
    size: half width, length."""
    w, ln = size
    for i, (y, a0, a1, count) in enumerate(rows):
        for j, a in enumerate(np.linspace(a0, a1, count)):
            p, n = (v[0] for v in on(np.array([float(a)]), np.array([float(y)]), 0.0))
            dn = v3(0, -1, 0) - n * -n[1]
            dn = unit(dn)
            x = np.cross(dn, n)
            q = lambda u, v, o: p + x * u * w + dn * v * ln + n * o
            top = [q(-1, 0, 0.0005), q(-0.98, 0.52, lift * 0.62), q(-0.55, 0.86, lift * 0.92), q(0, 1.06, lift), q(0.55, 0.86, lift * 0.92), q(0.98, 0.52, lift * 0.62), q(1, 0, 0.0005)]
            m0, m1 = q(0, 0, ridge * 0.4), q(0, 0.62, lift * 0.75 + ridge)
            tri = [[top[0], top[1], m0], [top[1], m1, m0], [top[1], top[2], m1], [top[2], top[3], m1], [top[3], top[4], m1], [top[4], top[5], m1], [top[5], m0, m1], [top[5], top[6], m0]]
            for s, e in zip(top[1:5], top[2:6]):
                tri += [[s, e, e - n * lift * 0.9], [s, e - n * lift * 0.9, s - n * lift * 0.9]]
            P = np.array(tri)
            out = np.repeat(np.concatenate([np.tile(n, (8, 1)), np.repeat(unit(np.array([(s + e) / 2 for s, e in zip(top[1:5], top[2:6])]) - q(0, 0.3, 0)), 2, 0)])[:, None], 3, 1)
            P = facing(P, out)
            col = np.full(P.shape, tone[(i + j) % len(tone)])
            F.add(name, region, mat, P, corner_normals(P, 28), None, col, **{a_: (v_(P) if callable(v_) else v_) for a_, v_ in k.items()})


def claws(F, s, mat="Ivory", scale=1.0, grip=0.0145, size=0.0062, length=0.024, second=False):
    """Claws at the finger tips of a fist made by Fighter.fist() with the same numbers."""
    t = TAG[s]
    el, wr, fa = F.forearm_frame(s)[:3]
    held = next((b for b in ("weapon", "shield") if b in F.table and F.table[b].get("hand", "r" if b == "weapon" else "l") == t), None)
    if held or second:
        y, z = (F.bones[held or "weapon"][1][:, i] for i in (1, 2))
    else:
        y = unit(v3(0, 0.15, 1) - fa * (v3(0, 0.15, 1) @ fa))
        z = fa
    H = np.stack([np.cross(y, z) * -s, y, z], 1)
    o = grip / scale + 0.0085
    for yy, r in ((0.0270, 1.0), (0.0085, 1.05), (-0.0105, 1.0), (-0.0285, 0.9)):
        path = np.array([(o * 1.02, yy, -o * 0.30), (o * 1.10, yy - 0.001, -o * 0.30 - length * 0.5), (o * 0.62, yy - 0.004, -o * 0.30 - length)])
        c = spline(path * scale, np.linspace(0, 1, 5)) @ H.T + wr
        F.add("claw", "hand", mat, *sweep(c, round_profile(6), scale=np.array([1.0, 0.95, 0.72, 0.40, 0.04]) * size * r * scale, crease=70), side=t)


def paw(F, s, r, size=(0.078, 0.055, 0.115), toes=3, turn=8, mat="Skin", claw="Ivory", tris=760, uv=0.004, top=1.0):
    """Bare foot with toes and claws. r: radius of the leg at the ankle, top: how far it narrows upwards; size: half width, height, how far it reaches forward."""
    an = F.j("foot_" + TAG[s])
    ground = an * v3(1, 0, 1)
    m = rot((0, 1, 0), turn * s)
    w, h, ln = size
    xs = np.linspace(-1, 1, toes) * w * 0.62
    tip = lambda x: v3(x, 0, ln - 0.18 * abs(x) / w * ln)

    def f(p):
        q = (p - ground) @ m
        d = join(bone(q, (0, h * 0.72, -0.030), (0, h * 0.62, ln * 0.45), w * 0.80, w * 0.86), bone(q, (0, h, -0.006), (0, an[1] + 0.05, -0.004), r * 1.04, r * top), 0.032)
        for x in xs:
            d = join(d, ball(q, tip(x) * [1, 1, 0.80] + v3(0, h * 0.52, 0), (w * 0.36, h * 0.52, ln * 0.34)), 0.008)
        return common(d, -q[..., 1] + 0.001, 0.008)
    P, N = field_mesh(f, ground + v3(-w * 1.5, -0.002, -0.13), ground + v3(w * 1.5, an[1] + 0.045, ln + 0.05), 0.0055, tris)
    F.add("paw", "boot", mat, P, N, np.full(P.shape[:2] + (2,), uv), side=TAG[s])
    for x in xs:
        a = np.linspace(-np.pi / 2, np.pi / 2, 9)
        c = tip(x)
        rows = []
        for v, k in ((0.0, 0.86), (0.0, 1.0), (0.22, 1.0), (0.45, 1.0), (0.66, 1.0), (0.84, 1.0), (0.95, 1.0), (1.0, 1.0)):  # a blunt half shell over the toe
            q = math.sqrt(max(1 - v ** 2.4, 0.0)) * 0.98 + 0.02
            rows.append(np.stack([c[0] + np.sin(a) * w * 0.385 * q * k, 0.002 + np.cos(a) * h * 1.12 * q * k, c[2] * 0.86 + (1 - np.cos(a)) * ln * 0.10 * (1 - v) + v * ln * 0.38], -1))
        P, N = sheet(np.array(rows) @ m.T + ground, 0.003, crease=60, back=False, center=(v3(c[0], 0.0, c[2] * 0.9)) @ m.T + ground)
        F.add("foot_claw", "foot", claw, P, N, side=TAG[s])


def tail(F, chain_, path, r, mat="Skin", belly="Belly", top=None, plates=6, rows=24, sides=16, uv=0.004, flat=0.9):
    """Tail along points, on a chain of the skeleton: overlapping pointed plates on top, a lighter band below. r: radii along it."""
    c = spline(np.array(path, float), np.linspace(0, 1, 200))
    far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))])
    c = np.stack([np.interp(np.linspace(0, far[-1], 200), far, c[:, i]) for i in range(3)], -1)
    d = unit(np.gradient(c, axis=0))
    x = np.broadcast_to(v3(1, 0, 0), d.shape)
    up = np.cross(d, x)
    up = up * np.where(up[:1] @ v3(0, 0, -1) < 0, -1, 1)[:, None]

    def skin(t, a, off=0.0):
        f = np.clip(t, 0, 1) * 199
        q = np.interp(t, np.linspace(0, 1, len(r)), r)
        pick = lambda m: np.stack([np.interp(f, np.arange(200), m[:, i]) for i in range(3)], -1)
        out = pick(x) * np.sin(a)[..., None] + pick(unit(up)) * (np.cos(a) * flat)[..., None]
        return pick(c) + out * (q + off)[..., None]

    def put(name, m, P, N):
        f = np.linalg.norm(P[:, :, None] - c[::4], axis=-1).argmin(-1) * 4 / 199.0
        F.add(name, chain_, m, P, N, np.full(P.shape[:2] + (2,), uv) if m == "Skin" else None, share=np.clip(f, 0, 1))
    half = 2 * np.pi * 0.30
    t = np.linspace(0, 1, rows)
    for m, a in ((mat, np.linspace(-half, half, sides - 4)), (belly, np.linspace(half, 2 * np.pi - half, 7))):
        G = skin(*np.meshgrid(t, a, indexing="ij"))
        P = grid_tris(G)
        out = grid_tris(G - np.stack([np.interp(t * 199, np.arange(200), c[:, i]) for i in range(3)], -1)[:, None])
        P = facing(P, out)
        put("tail", m, P, corner_normals(P, 60))
    edge = np.linspace(0.03, 0.93, plates + 1)
    a = np.linspace(-1, 1, 9)
    for t0, t1 in zip(edge, edge[1:]):
        rad = np.interp(t1, np.linspace(0, 1, len(r)), r)
        G = []
        for v, off in ((0.0, 0.0), (0.45, 0.055), (0.90, 0.13), (1.0, 0.11), (1.0, -0.03)):
            low = t1 + (t1 - t0) * (0.34 - 0.62 * np.abs(a))
            G.append(skin(t0 + (low - t0) * v, a * np.radians(74), rad * off * (1 - 0.35 * np.abs(a) ** 3) + 0.001))
        G = np.array(G)
        P = facing(grid_tris(G), grid_tris(G - np.interp((t0 + t1) / 2 * 199, np.arange(200), c[:, 1]) * v3(0, 1, 0) - np.interp((t0 + t1) / 2 * 199, np.arange(200), c[:, 2]) * v3(0, 0, 1)))
        put("tail_plate", top or mat, P, corner_normals(P, 40))
