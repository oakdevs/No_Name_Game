"""Cloth and finery for the desert people: turban, head cloth, feathers, set diamonds."""
from surfaces import *  # noqa: F401,F403


def turban(H, rolls, base, low, mat="Cream", cell=0.0060, tris=1900, blend=0.0035, name="turban"):
    """Wound cloth in the head's space. rolls: list of cloth_roll(..) loops; base: (centre, radii) of the ball inside; low(P): height of the border below."""
    def f(p):
        d = ball(p, *base)
        for path, r in rolls:
            d = join(d, loop_field(p, path, r), blend)
        return np.maximum(d, low(p) - p[..., 1])
    pts = np.concatenate([p for p, _ in rolls])
    t = max(r.max() for _, r in rolls) + 0.012
    P, N = field_mesh(f, pts.min(0) - t, pts.max(0) + [t, t + 0.02, t], cell, tris)
    H.add(name, mat, P, N, ao=0.8)


def head_band(H, path, mat="Gold", field="Leather", w=0.030, h=0.008, border=0.0090, name="head_band"):
    """Leather band with two metal borders round the turban. path: closed line in the head's space."""
    p = np.asarray(path, float)
    out = unit((p - p.mean(0)) * [1, 0, 1])
    d = unit(np.roll(p, -1, 0) - np.roll(p, 1, 0))
    up = unit(np.cross(d, out))
    up = np.where(up[:, 1:2] < 0, -up, up)
    H.add(name, field, *sweep(p, bar(w, h, 0.2), out, closed=True, crease=45))
    for s in (1, -1):
        H.add(name + "_border", mat, *sweep(p + up * s * (w / 2 - border * 0.3) + out * 0.002, bar(border, h + 0.004, 0.35), out, closed=True, crease=45))
    return p, out, up


def head_cloth(F, H, y, radii, wrap, hem, chain="veil", folds=7, fold=0.007, mat="Cream", z=-0.020, nu=41, nv=9, thick=0.006, seed=2, start=0.12, swing=0.8, name="veil", shade=0.42, phase=0.0, ao=0.45):
    """Cloth that hangs from the turban round the back of the head, all in the head's space. y: height it starts at (a function of the angle or a number),
    radii: ((half width, depth) above, half-way, at the hem), wrap: degrees from the middle of the back (above, half-way, at the hem), hem(u): height of the lower edge, u -1..1."""
    rng = np.random.default_rng(seed)
    U, V = np.meshgrid(np.linspace(-1, 1, nu), np.linspace(0, 1, nv))
    R = spline(np.array(radii, float), V.ravel())
    A = np.radians(spline(np.array([(w, 0) for w in wrap], float), V.ravel())[:, 0].reshape(V.shape)) * U
    knots = np.cumsum(rng.uniform(0.7, 1.3, folds + 1))
    knots = (knots - knots[0]) / (knots[-1] - knots[0]) * folds
    x = np.interp((U + 1) / 2 * folds, np.arange(folds + 1), knots) + phase + 0.25 * np.sin(2.4 * V + 2 * U)
    ridge = np.sqrt(np.sin(np.pi * x) ** 2 + 0.02)
    k = (ridge - 0.62) * fold * (0.35 + 0.65 * V)
    rx, rz = R[:, 0].reshape(V.shape) + k, R[:, 1].reshape(V.shape) + k
    top = y(np.degrees(A)) if callable(y) else np.full(V.shape, float(y))
    low = np.broadcast_to(hem(U[0]), V.shape)
    G = np.stack([rx * np.sin(A), top + (low - top) * V, z - rz * np.cos(A)], -1)
    tone = 1 - shade * np.clip(1.10 - ridge * 1.25, 0, 1)
    P, N = sheet(G, thick, crease=75, center=(0, 0.85, z))
    near = np.linalg.norm(P.reshape(-1, 1, 3) - G.reshape(1, -1, 3), axis=-1).argmin(1)
    col = np.repeat(tone.reshape(-1)[near].reshape(P.shape[:2])[..., None], 3, -1)
    share = swing * smoothstep(start, 1.0, V).reshape(-1)[near].reshape(P.shape[:2])
    H.add(name, mat, P, N, None, col, region="dyn:" + chain, share=share, ao=ao)


def feather(H, path, normal, w, mat="Cream", quill="Cream", cuts=5, side=0.62, steps=17, name="feather", depth=0.006, veins=0):
    """Feather along points of the head's space. w: half width; side: width of the narrower vane against the broad one; cuts: slits in the border; veins: pairs of raised side veins."""
    t = np.linspace(0, 1, steps)
    c = even(np.array(path, float), t)
    d = unit(np.gradient(c, axis=0))
    n = unit(normal - d * (d @ unit(normal))[:, None])
    b = np.cross(d, n)
    env = np.interp(t, [0, 0.08, 0.30, 0.62, 0.86, 1], [0.10, 0.55, 0.95, 1.0, 0.62, 0.015])
    saw = lambda q: 1 - 0.20 * ((t * cuts + q) % 1) * (t > 0.15) * (t < 0.97)
    G = np.stack([c + b * (env * saw(0.0) * w)[:, None] * k + n * (-depth * k ** 2 * 1.2) for k in (1.0, 0.5)] +
                 [c + n * depth * 0.6] + [c - b * (env * saw(0.4) * w * side)[:, None] * k + n * (-depth * k ** 2 * 1.2) for k in (0.5, 1.0)], 1)
    P, N = sheet(G, 0.0030, crease=35, center=c.mean(0) - unit(normal) * 0.1)
    H.add(name, mat, P, N)
    H.add(name + "_quill", quill, *sweep(c[:-1] + n[:-1] * depth * 0.75, round_profile(5), n[:-1], scale=np.interp(t[:-1], [0, 1], [0.0034, 0.0012])[:, None] * [[1, 1]], crease=70))
    for i in range(veins):
        v = 0.14 + 0.66 * i / max(veins - 1, 1)
        j, e = int(v * (steps - 1)), min(int(v * (steps - 1)) + 3, steps - 1)
        for q in (1, -side):
            tip = c[e] + b[e] * env[e] * w * q * 0.80 - n[e] * depth * 0.55
            H.add(name + "_vein", quill, *sweep([c[j] + n[j] * depth * 0.7, (c[j] + tip) / 2 + b[j] * q * w * 0.10 + n[j] * depth * 0.35, tip + n[e] * 0.0012], half_round(0.0024, 0.0016, 4), n[j]))


def diamond(F, name, region, mat, c, n, up, w, h, depth=0.012, **k):
    """Flat pyramid on a diamond outline, the golden studs of the drawings."""
    F.gem(name, region, mat, c, n, up, w, h, depth, **k)
