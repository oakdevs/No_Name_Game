"""Cloaks that are draped to one side, pictures on a cape, short rolled sleeves."""
from PIL import Image, ImageDraw

from surfaces import *  # noqa: F401,F403


def drape(F, keys, folds=4, depth=0.010, z=-0.014, mat="Cloak", nu=48, per=4, name="drape", region="capelet", thick=0.006, sway=0.35, seed=2, closed=True, hem=0.0):
    """Cloth laid round the shoulders whose folds run round the body and gather where the cloth is narrow, as under a clasp.

    keys: (angle, (distance, height) of the upper edge, the same of the lower edge, bulge): degrees from the front to the fighter's
    left, distance from the vertical line through z; bulge: how far the middle stands out between the two. The first angle + 360
    closes the ring. folds: number of folds from top to bottom; sway: how much they wander.
    """
    rng = np.random.default_rng(seed)
    K = np.array([(a, *t, *b, o) for a, t, b, o in keys], float)
    if closed:
        K = np.concatenate([K[-2:] - [360, 0, 0, 0, 0, 0], K, K[:2] + [360, 0, 0, 0, 0, 0]])
    a = np.linspace(keys[0][0], keys[0][0] + 360, nu) if closed else np.linspace(keys[0][0], keys[-1][0], nu)

    def line(i):  # monotone between the keys, rounded
        q = np.interp(np.linspace(a[0], a[-1], 721), K[:, 0], K[:, i])
        w = np.hanning(25)
        q = np.convolve(np.pad(q, 12, mode="wrap" if closed else "edge"), w / w.sum(), mode="valid")
        return np.interp(a, np.linspace(a[0], a[-1], 721), q)

    r0, y0, r1, y1, bulge = (line(i) for i in range(1, 6))
    v = np.linspace(0, 1, folds * per + 1)[:, None]
    s, c = np.sin(np.radians(a)), np.cos(np.radians(a))
    r = r0 + (r1 - r0) * v ** 0.75 + bulge * np.sin(np.pi * v ** 0.8)
    y = y0 + (y1 - y0) * v ** 1.15 + bulge * 0.35 * np.sin(np.pi * v)
    high = np.hypot(r1 - r0, y1 - y0)
    p1, p2 = rng.uniform(0, 6.28, 2)
    wander = sway * (np.sin(np.radians(a) + p1) + 0.6 * np.sin(np.radians(2 * a) + p2)) * np.sin(np.pi * v)
    ridge = np.sqrt(np.sin(np.pi * (folds * v + wander)) ** 2 + 0.015)
    d = (ridge - 0.55) * np.minimum(depth, high / folds * 0.55) * np.minimum(1, 0.35 + 3 * np.minimum(v, 1 - v))
    up = np.clip((r1 - r0) / np.maximum(high, 1e-6), 0, 1)
    G = np.stack([(r + d) * s, y + d * up, (r + d) * c + z], -1)
    if closed:
        G[:, -1] = G[:, 0]
    F.plate(name, region, G, mat, (0, G[..., 1].mean() - 0.06, z), thick, crease=80)
    if hem:
        path = G[-1][:-1] if closed else G[-1]
        F.add(name + "_hem", region, mat, *sweep(path, round_profile(6) * hem, unit(path - v3(0, path[:, 1].mean(), z)), closed=closed, crease=80))
    return G


def cape_picture(F, G, mat, outline, box, off=0.0035, nu=11, nv=15, name="cape_field", tuck=0.35):
    """A coloured field with a picture on the back of a cape. G: what F.cape() returned; outline: (height, half width) from the
    top to the point; box: (left, right, bottom, top) in metres that the texture of `mat` covers, seen from behind."""
    ys, ws = np.array(sorted(outline), float).T
    line = G.mean(1)
    o = np.argsort(line[:, 1])
    X, Y, Z = G[..., 0], G[..., 1], G[..., 2]
    rows = []
    for y in np.linspace(ys[-1], ys[0], nv):
        w = max(np.interp(y, ys, ws), 0.0006)
        # The row of the cape at this height, then along it.
        cut = np.array([[np.interp(-y, -Y[:, j], q[:, j]) for q in (X, Z)] for j in range(G.shape[1])])
        back = np.argsort(cut[:, 0])
        x, fine = np.linspace(-w, w, nu), np.linspace(-w - 0.03, w + 0.03, 81)
        z = np.interp(fine, cut[back, 0], cut[back, 1])
        k = max(1, int(0.016 / (fine[1] - fine[0])))
        z = np.min([np.roll(z, i) for i in range(-k, k + 1)], 0)  # lies on the ridges of the folds
        rows.append(np.stack([x, 0 * x + y, np.interp(x, fine, z)], -1))
    Q = np.array(rows)
    n = surface_normals(Q, (0, 0.45, 0.10))
    off = np.linspace(*(off if np.ndim(off) else (off, off)), nv)[:, None, None]  # one number, or at the top and at the point
    P, N = sheet(Q + n * off, 0.002, crease=75, center=(0, 0.45, 0.10), back=False)
    uv = np.stack([(box[1] - P[..., 0]) / (box[1] - box[0]), (box[3] - P[..., 1]) / (box[3] - box[2])], -1)
    share = smoothstep(0.0, tuck, np.linspace(0, 1, G.shape[0]) ** 0.95)
    F.add(name, "cape", mat, P, N, np.clip(uv, 0.002, 0.998), share=np.interp(P[..., 1], line[o, 1], share[o]))
    return Q


def field_texture(source, target, ground, keep, size=(512, 512), light=1.0, reach=0.16):
    """Texture for cape_picture() from a cut of the drawn sheet: everything that is not the gold of the crest becomes plain ground
    colour. keep: polygon round the crest in pixels of the cut; light: brightness of the crest."""
    d = Image.open(source).convert("RGB")
    inside = Image.new("L", size, 0)
    ImageDraw.Draw(inside).polygon([(x * size[0] / d.width, y * size[1] / d.height) for x, y in keep], fill=255)
    a = np.asarray(d.resize(size, Image.LANCZOS), float) / 255
    g = np.array([int(ground[i:i + 2], 16) for i in (1, 3, 5)]) / 255
    crest = (smoothstep(reach, reach + 0.14, (a[..., 0] + a[..., 1]) / 2 - a[..., 2] * 0.9) * (np.asarray(inside) > 0))[..., None]
    out = g * (1 - crest) + np.clip(a * light, 0, 1) * crest
    Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(target)


def short_sleeve(F, s, r=(0.048, 0.054), to=0.80, roll=0.0095, mat="Shirt", wrinkles=0.0030, tris=300, rolls=2, lift=0.0):
    """Sleeve that ends above the elbow in rolled cuffs. r: at the shoulder and at the cuff; to: share of the upper arm."""
    t = TAG[s]
    sh, el = F.j("uarm_" + t), F.j("farm_" + t)
    ua, L = unit(el - sh), np.linalg.norm(el - sh)
    end = sh + (el - sh) * to

    def f(p):
        h = (p - sh) @ ua
        d = bone(p, sh - ua * 0.01, end, r[0], r[1])
        d = d - wrinkles * np.clip(1 - np.abs(h / L - to * 0.72) / 0.45, 0, 1) * np.sin((h + 0.30 * (p[..., 2] - sh[2])) * 2 * np.pi / 0.021)
        return np.maximum(d, h - L * to)

    pad = max(r) + 0.02
    P, N = field_mesh(f, np.minimum(sh, end) - pad, np.maximum(sh, end) + pad, 0.0048, tris)
    F.add("short_sleeve", "sleeve", mat, P, N, side=t)
    x = unit(np.cross(ua, v3(0, 0, 1)))
    y = np.cross(ua, x)
    q = np.linspace(0, 2 * np.pi, 17, endpoint=False)[:, None]
    out = x * np.cos(q) + y * np.sin(q)
    for i in range(rolls):
        c = end - ua * roll * 1.55 * i
        F.add("sleeve_roll", "sleeve", mat, *sweep(c + out * (r[1] - roll * 0.25 + 0.002 * (i == 0)), round_profile(6) * [roll, roll * 0.95], ua, closed=True, crease=80), side=t)
