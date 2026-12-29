"""Veils, layered overskirts and the pages of a star book. The veil is opaque: the picture shows cloth that lets the dark below through."""
from PIL import Image

from kit import Clumps, chain as chain_, field_mesh
from surfaces import *  # noqa: F401,F403


def veil_picture(F, target, deep="#6a3a76", body="#9a5ea0", light="#d79ad6", seed=3, size=(256, 512)):
    """Gauze: soft vertical folds, bright where the cloth lies double, a bright seam all round. u across, v from the root down."""
    rgb = lambda c: np.array([int(c[i:i + 2], 16) for i in (1, 3, 5)]) / 255
    w, h = size
    v, u = np.meshgrid((np.arange(h) + .5) / h, (np.arange(w) + .5) / w, indexing="ij")
    rng = np.random.default_rng(seed)
    fold = np.zeros_like(u)
    for c, wd, g in ((.10, .05, .8), (.34, .07, .9), (.62, .05, .7), (.86, .07, .9)):
        x = u - c - .04 * np.sin(2.2 * v + rng.uniform(0, 6))
        fold += g * np.exp(-(x / wd) ** 2) - .55 * g * np.exp(-((x - wd * 1.7) / (wd * .8)) ** 2)
    edge = np.exp(-np.minimum(np.minimum(u, 1 - u) * w / h * 1.2, (1 - v)) / .012)
    t = np.clip(.42 + .40 * fold + .16 * v, 0, 1)[..., None]
    c = np.where(t < .5, rgb(deep) + (rgb(body) - rgb(deep)) * t * 2, rgb(body) + (rgb(light) - rgb(body)) * (t - .5) * 2)
    c = c + (rgb(light) * 1.04 - c) * (.85 * edge)[..., None]
    Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).save(F.picture(target), optimize=True)


def veil(F, way, width, across, chain, mat="Veil", folds=3.0, fold=0.010, nu=11, nv=12, thick=0.003, tail=0.0, jag=0.0, place=None, fall=(0.0, 0.25), name="veil"):
    """Strip of thin cloth along a line. width: at the root .. at the end; across: directions of its width at the same places;
    fold: depth of its waves; tail: how much longer one edge hangs; jag: how far its hem goes up and down; fall: share of the length after which it hangs from the chain."""
    t = np.linspace(0, 1, nv)
    c = even(way, t)
    w = np.interp(t, np.linspace(0, 1, len(width)), width)
    a = unit(np.stack([np.interp(t, np.linspace(0, 1, len(across)), np.array(across, float)[:, i]) for i in range(3)], -1))
    d = unit(np.gradient(c, axis=0))
    a = unit(a - d * (a * d).sum(-1, keepdims=True))
    n = np.cross(d, a)
    out = unit(c * [1, 0, 1])
    n = np.where((n * out).sum(-1, keepdims=True) < 0, -n, n)
    u = np.linspace(-1, 1, nu)
    wave = np.sin(np.pi * folds * u[None] + 1.1 * t[:, None] + .4) * (fold * smoothstep(0, .6, t))[:, None]
    G = c[:, None] + a[:, None] * (w[:, None] * u)[..., None] + n[:, None] * wave[..., None] + d[:, None] * ((tail * (u * .5 + .5) + jag * np.cos(np.pi * 2.2 * u)) * t[:, None] ** 3)[..., None]
    if place:
        G = place(G)
    k = np.stack(np.broadcast_arrays((u[None] + 1) / 2, t[:, None]), -1)
    N0 = surface_normals(G, G.mean((0, 1)) * [0, 1, 0])
    A = grid_tris(np.concatenate([G, k, N0], -1))
    soup = []
    for s in (1, -1):
        B = A.copy()
        B[..., :3] += B[..., 5:] * s * thick / 2
        bad = (np.cross(B[:, 1, :3] - B[:, 0, :3], B[:, 2, :3] - B[:, 0, :3]) * B[..., 5:].mean(1) * s).sum(1) < 0
        B[bad] = B[bad][:, ::-1]
        soup.append((B, s))
    P = np.concatenate([B[..., :3] for B, _ in soup])
    N = np.concatenate([corner_normals(B[..., :3], 80) for B, _ in soup])
    uv = np.concatenate([B[..., 3:5] for B, _ in soup])
    F.add(name, "dyn:" + chain, mat, P, N, np.clip(uv, .004, .996), share=smoothstep(fall[0], fall[1] + 1e-6, uv[..., 1]))
    return G


def overskirt(F, name, y0, edge, r0, r1, z, a0, a1, mat, trim, region, flare=0.8, nu=41, nv=7, thick=0.005, wave=0.0, waves=9, pull=0.0, pulls=3.0):
    """Layer of a skirt whose lower edge is a curve. edge: (degrees from the front, height), taken for both sides; r0, r1: (half width,
    half depth) at y0 and at the lowest point of the edge; it is open between a1 and a0 + 360 in front.
    pull: depth of the folds that run from the waist in front down to the back, as in cloth that is gathered up; pulls: their number."""
    q = np.linspace(a0, a1, nu)
    turn = np.abs((q + 180) % 360 - 180)
    e = np.array(edge, float)
    low = np.interp(turn, e[:, 0], e[:, 1])
    bottom = e[:, 1].min()
    G = []
    for v in np.linspace(0, 1, nv):
        y = y0 + (low - y0) * v
        f = np.clip((y0 - y) / (y0 - bottom), 0, 1) ** flare
        b = wave * v * np.sin(np.radians(q) * waves)
        if pull:
            r = 2 * np.pi * pulls * (turn / 180 - .55 * v)
            b = b + pull * math.sin(math.pi * min(v * .75 + .12, 1)) * (np.sin(r) + .35 * np.sin(2 * r + .6)) * smoothstep(8, 40, turn - a0)
        G.append(np.stack([(r0[0] + (r1[0] - r0[0]) * f + b) * np.sin(np.radians(q)), y, (r0[1] + (r1[1] - r0[1]) * f + b) * np.cos(np.radians(q)) + z * f], -1))
    G = np.array(G)
    F.cloth(name, region, mat, G, thick, 75, (0, (y0 + bottom) / 2, z), trim)
    return G


def star_pages(F, frame, page, rise, stack, mat="Ink", region="weapon"):
    """Drawings on an open_tome(): stars and the paths of planets. The numbers are the same as there."""
    c, X, Y, Z = (np.asarray(q, float) for q in frame)
    w, h = page
    r = D(rise)

    def on(s, q, z):  # share of the width from the fold, share of the height from the middle
        q, z = np.asarray(q, float), np.asarray(z, float)
        hump = stack * np.interp(q, [0, 0.08, 0.22, 0.42, 0.70, 1], [0.16, 0.72, 1.10, 1.22, 1.10, 0.92]) + 0.0085 + 0.012 * q ** 3
        x, y = 0.012 + math.cos(r) * q * w * .88 - math.sin(r) * hump, math.sin(r) * q * w * .88 + math.cos(r) * hump
        return c + X * (s * x)[..., None] + Y * y[..., None] + Z * (z * h)[..., None]
    for s, stars, lines in ((1, ((.52, .02, .150), (.86, -.30, .070)), (((.10, .02), (.28, .22), (.55, .27), (.88, .10)), ((.14, -.06), (.36, -.24), (.66, -.20), (.86, -.02)), ((.12, -.38), (.34, -.32), (.60, -.38)), ((.20, .36), (.50, .42), (.88, .34)))),
                            (-1, ((.50, .06, .125), (.80, .34, .085), (.86, -.22, .075)), (((.10, .22), (.36, .30), (.70, .22), (.90, .06)), ((.20, -.14), (.50, -.20), (.72, -.06)), ((.14, -.40), (.44, -.30), (.80, -.36))))):
        for q, z, size in stars:
            pts = []
            for i in range(8):
                k = size * (1 if i % 2 == 0 else .34)
                pts.append(on(s, q + k * math.sin(i * math.pi / 4) * h / w / .88 * 0.95, z + k * math.cos(i * math.pi / 4)))
            m = on(s, q, z)
            P = np.array([[pts[i], pts[(i + 1) % 8], m] for i in range(8)]) + Y * .0012
            P = facing(P, np.broadcast_to(Y, P.shape))
            F.add("tome_star", region, mat, P, corner_normals(P, 60))
        for way in lines:
            p = spline(np.array(way), np.linspace(0, 1, 8))
            F.add("tome_line", region, mat, *sweep(on(s, p[:, 0], p[:, 1]), half_round(0.0040, 0.0014, 3), Y, crease=70))


def sculpted_hair(M, waves, core, chain, fall=(.90, .60), blend=.007, tris=4200, step=.0050, strips=8, groove=.05, name="hair_waves"):
    """Long hair as one closed body: broad waves melted into a core and into each other, without a single loose strand.
    waves: (path, half width, half thickness, strip of the picture[, more for Clumps.add]); core: (path, radii, how much wider than deep)."""
    way, radii, flat = core
    hair = Clumps(blend=blend, strips=strips, groove=groove)
    way = np.array(way, float)
    for path, w, h, strip, *more in waves:
        path = np.array(path, float)
        k = np.array([way[np.argmin(np.abs(way[:, 1] - y))] for y in path[:, 1]]) * [.4, 1, 1]
        t = np.linspace(0, 1, 18) ** .95
        out = spline(path - k, t)
        hair.add(path, w, h, None, strip=strip, steps=18, normals=unit(out * [1, .35, 1]), **{**dict(root=.70, belly=.50, taper=(.92, .62), tip=.10, grooves=2.0), **(more[0] if more else {})})
    squeeze = np.array([1 / flat, 1, 1])
    base = lambda p: chain_(p * squeeze, [v3(*q) * squeeze for q in way], list(radii), .02)
    f = hair.field(base)
    pts = np.concatenate([q["c"] for q in hair.items])
    P, N = field_mesh(f, pts.min(0) - .07, pts.max(0) + .07, step, tris, relax=2)
    keep = M.H.field(P.mean(1)) > -.004
    P, N = P[keep], N[keep]
    M.add(name, P, N, hair.uv(P), chain, fall)
