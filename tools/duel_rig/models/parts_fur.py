"""Soft thick fur in a few big rows, for collars, shawls and cuffs.

    strokes(F.picture("<key>_fur.png"), root="#8a5a38", body="#c98d60", light="#e2ae80", tip="#f2cda4")
    collar(F, "shawl", KEYS, [(0.30, 1.12, 9, 1.0), (-0.10, 0.62, 8, 0.8)], thick=0.030, region="capelet")
    cuff(F, "boot_fur", "shin", centre, [(y, radius), ...], ...)

A row is one closed coat round the body. Its tufts share their skin at the root and only part near the tips, so
nothing outlines a single tuft; each row lies on the tips of the next. The hair itself is in the picture: fine strokes from the root
(top) to the lighter tips (bottom), the same all the way round.
"""
from PIL import Image, ImageDraw, ImageFilter

from surfaces import *  # noqa: F401,F403

UP = v3(0, 1, 0)
OVER = 0.5  # the picture goes on for this share of a repeat, because the materials do not wrap round


def _rgb(c):
    c = c.lstrip("#")
    return np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], float)


def strokes(path, root, body, light, tip, seed=5, size=512, hairs=1500, contrast=0.20, tip_from=0.60):
    """Picture of combed fur that can be repeated sideways. contrast: how much single hairs differ from the coat."""
    rng = np.random.default_rng(seed)
    v = np.linspace(0, 1, size)[:, None]
    root, body, light, tip = map(_rgb, (root, body, light, tip))
    c = root + (body - root) * smoothstep(0.02, 0.40, v)
    c = c + (light - c) * smoothstep(0.35, 0.72, v) * 0.75
    c = c + (tip - c) * smoothstep(tip_from, 0.98, v)
    c = np.repeat(c[:, None], size, 1)
    k = 2
    shade = np.zeros((size, size))
    for sign, count, w0, w1 in ((-1, hairs // 2, 1, 3), (1, hairs, 1, 2), (-1, hairs // 14, 4, 7), (1, hairs // 14, 4, 8)):
        im = Image.new("L", (size * k, size * k), 0)
        d = ImageDraw.Draw(im)
        for _ in range(count):
            x, y, ln = rng.uniform(0, size), rng.uniform(-0.15, 0.85) * size, rng.uniform(0.18, 0.50) * size
            sway, w, tone = rng.uniform(-0.035, 0.035) * size, int(rng.integers(w0, w1 + 1)), int(rng.uniform(70, 235))
            t = np.linspace(0, 1, 7)
            px, py = x + sway * np.sin(t * 2.2), y + ln * t
            for off in (-size, 0, size):
                if -20 < x + off < size + 20:
                    d.line([((a + off) * k, b * k) for a, b in zip(px, py)], fill=tone, width=w)
        im = im.filter(ImageFilter.GaussianBlur(0.8 if w1 < 4 else 3.0)).resize((size, size), Image.LANCZOS)
        shade += sign * np.asarray(im, float) / 255 * (1.0 if w1 < 4 else 0.55)
    c = c * np.exp(contrast * shade)[..., None]
    c = np.concatenate([c, c[:, :int(size * OVER)]], 1)
    Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).save(path, optimize=True)


def pelt(on, rows, lo, hi, thick=0.030, seed=4, turn=lambda a: 0 * a, split=0.64, curl=0.55, droop=0.012, across=8, along=8, tile=90.0, jitter=0.26, lap=0.006, full=None, uneven=0.24, calm=0.5, shadow=0.34, blunt=1.30, longest=None):
    """Rows of tufts over the surface on(degrees, v) -> (points, outward normals); v is 0 at the root line, 1 at the hem.

    rows: (v at the root, v at the tips, tufts, share of `thick`), the lowest first. turn: degrees by which the tips at an angle sweep sideways.
    split: share of a tuft's length from which it stands alone. droop: metres by which tips sink. tile: degrees one picture covers. full: thickness by angle.
    calm: how much the light sees the coat as a whole instead of its tufts.
    shadow: how dark a row is right under the tips of the one above. blunt: 1 = pointed tufts, 3 = round ones.
    longest: (degrees, share, width in degrees) lets the lowest row hang down further there.
    Returns (P, N, uv, shade).
    """
    rng = np.random.default_rng(seed)
    closed = abs(hi - lo - 360) < 1e-6
    out = []
    s = np.linspace(-1, 1, across + 1)
    u = np.concatenate([np.linspace(0, split, 4)[:-1], split + (1 - split) * np.linspace(0, 1, along - 2) ** 0.85])
    plan = []
    for r, (v0, v1, count, share) in enumerate(rows):
        step = (hi - lo) / count
        start = lo + (step * rng.uniform(0.3, 0.7) if closed else 0)
        if closed and longest and r == 0:  # one tuft right on that spot
            start = lo + (longest[0] - lo - step / 2) % step
        edges = start + step * (np.arange(count + 1) + np.r_[0, rng.uniform(-uneven, uneven, count - 1), 0])
        forks = split + rng.uniform(-0.09, 0.09, count + 1)
        forks[-1] = forks[0]
        ends = v1 + rng.uniform(-jitter, jitter, count) * (v1 - v0)
        bend = rng.uniform(-curl, curl, count) * step
        puff = rng.uniform(0.86, 1.16, count)
        if longest and r == 0:
            off = ((edges[:-1] + edges[1:]) / 2 - longest[0] + 180) % 360 - 180
            i = int(np.argmin(np.abs(off)))
            edges[i:i + 2] -= off[i]
            ends = np.where(np.abs(off) < longest[2], np.minimum(ends, v1), ends) + longest[1] * (v1 - v0) * np.exp(-(off / longest[2]) ** 2)
            bend[i] = 0.0
        plan.append((edges, forks, ends, bend, puff))

    def hem(r, A):
        """v of the lower border of row r at the angles A."""
        edges, forks, ends = plan[r][:3]
        A = edges[0] + (A - edges[0]) % 360 if closed else np.clip(A, edges[0], edges[-1] - 1e-6)
        i = np.clip(np.searchsorted(edges, A, side="right") - 1, 0, len(ends) - 1)
        q = np.abs((A - edges[i]) / (edges[i + 1] - edges[i]) * 2 - 1)
        v0, v1 = rows[r][:2]
        fork = v0 + (v1 - v0) * np.where((A - edges[i]) < (edges[i + 1] - edges[i]) / 2, forks[i], forks[i + 1])
        return fork + (ends[i] - fork) * np.clip(1 - q, 0, 1) ** (1 / blunt)

    for r, (v0, v1, count, share) in enumerate(rows):
        step = (hi - lo) / count
        edges, forks, ends, bend, puff = plan[r]
        H = thick * share
        for i in range(count):
            a0, a1 = edges[i], edges[i + 1]
            mid = (a0 + a1) / 2
            U, S = np.meshgrid(u, s, indexing="ij")
            fork = np.where(S < 0, forks[i], forks[i + 1])
            # Down to the fork the borders are shared, below it they run together in the tip.
            # `down` is the same for both neighbours on their common border.
            w = np.clip((U - split) / (1 - split), 0, 1)
            shared = np.clip(U / split, 0, 1)
            side_v = v0 + (v1 - v0) * (fork * shared + (1 - fork) * w)
            side_v = side_v + (ends[i] - v1) * w
            mid_v = v0 + (ends[i] - v0) * U
            k = np.abs(S) ** 1.6
            V = mid_v * (1 - k) + side_v * k
            half = 1 - w ** blunt
            A = mid + S * step / 2 * half * ((a1 - a0) / step)
            A = A + turn(A) * U ** 1.4 + bend[i] * w ** 1.5
            p, n = on(A, V)
            rise = np.interp(U, [0, 0.10, 0.34, 0.62, 0.86, 1.0], [-0.35, 0.10, 0.80, 1.0, 0.62, 0.18])
            valley = 1 - np.interp(U, [0, 0.25, split, 1.0], [0.06, 0.22, 0.60, 0.80])
            round_ = np.sqrt(np.clip(1 - S ** 2, 0, 1))
            body = valley + (1 - valley) * round_ * (1 + (puff[i] - 1) * smoothstep(0.1, 0.5, U))
            h = H * rise * body + lap * r
            h = h * full(A) if full else h
            G = p + n * h[..., None] - UP * (droop * w ** 2)[..., None]
            du, ds = np.gradient(G, axis=0), np.gradient(G, axis=1)
            N = np.cross(ds, du)
            N = N * np.sign((N * n).sum(-1, keepdims=True).sum() + 1e-12)
            N = np.where(np.linalg.norm(N, axis=-1, keepdims=True) < 1e-10, n, N)
            N = unit(N)
            # On a shared border the coat is smooth: no crease, no line.
            q = np.stack(on(A + 1.0, V)[0:1])[0] - on(A - 1.0, V)[0]
            q = unit(q)
            flat = unit(N - q * (N * q).sum(-1, keepdims=True))
            blend = (np.abs(S) ** 4 * (1 - smoothstep(split * 0.75, split * 1.15, U)))[..., None]
            N = unit(N * (1 - blend) + flat * blend)
            N[-1] = unit(N[-2].mean(0))
            N = unit(N * (1 - calm) + n * calm)  # one coat in the light, not many leaves
            uv = np.stack([(A / tile - np.floor(A.min() / tile)) / (1 + OVER), np.clip(0.03 + 0.94 * U, 0, 1)], -1)
            dark = 1 - shadow * np.exp(-np.maximum(V - hem(r + 1, A), 0) / 0.15) if r + 1 < len(rows) else np.ones(V.shape)
            under = G - n * (H * 0.55 * round_ * np.interp(U, [0, 0.5, 0.9, 1], [0, 0.55, 0.45, 0]))[..., None] * 0.8
            for g, m, low in ((G, N, 0), (under, -n, 3)):
                T, M, W_ = grid_tris(g[low:]), grid_tris(m[low:]), grid_tris(np.concatenate([uv, (dark if not low else dark * 0 + 0.62)[..., None]], -1)[low:])
                f = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])
                keep = np.linalg.norm(f, axis=1) > 1e-10
                T, M, W_, f = T[keep], M[keep], W_[keep], f[keep]
                bad = (f * M.mean(1)).sum(1) < 0
                T[bad], M[bad], W_[bad] = T[bad][:, ::-1], M[bad][:, ::-1], W_[bad][:, ::-1]
                if low:
                    W_ = W_ * [1, 0.55, 1]
                out.append((T, M, W_))
    P, N, W = (np.concatenate([o[i] for o in out]) for i in range(3))
    return P, N, W[..., :2], W[..., 2:] * np.ones(3)


def collar(F, name, keys, rows, bulge=0.030, thick=0.030, region="chest", mat="Fur", lean=0.0, arc=None, base=True, ao=0.7, front=1.0, **k):
    """Fur round the neck and over the shoulders. keys: [(degrees from the front, inner point, outer point)] round the body, growing;
    the last one is the first + 360 for a closed collar. lean: degrees by which the tips sweep to the back.
    front: how full the fur is on the chest against the shoulders. rows and the rest: see pelt."""
    K = np.array([q[0] for q in keys], float)
    A, B = np.array([q[1] for q in keys], float), np.array([q[2] for q in keys], float)
    full = abs(K[-1] - K[0] - 360) < 1e-6
    lo, hi = arc or (K[0], K[-1])

    def pick(V, a):
        a = np.asarray(a, float)
        a = K[0] + (a - K[0]) % 360 if full else np.clip(a, K[0], K[-1])
        t = np.interp(a, K, np.arange(len(K))) / (len(K) - 1)
        return spline(V, np.ravel(t)).reshape(np.shape(a) + (3,))

    ends = lambda a: 1.0 if full else 0.15 + 0.85 * smoothstep(0, 22, np.minimum(np.asarray(a, float) - lo, hi - np.asarray(a, float)))
    full_ = lambda a: ends(a) * (front + (1 - front) * smoothstep(25, 75, np.abs((np.asarray(a, float) + 180) % 360 - 180)))

    def points(a, v):
        a, v = np.broadcast_arrays(np.asarray(a, float), np.asarray(v, float))
        p, q = pick(A, a), pick(B, a)
        b = bulge * full_(a)[..., None]
        m = (p + q) / 2 + unit((q - p) * [1, 0, 1] + 1e-6) * b * 0.55 + UP * b
        w = np.clip(v, 0, 1)[..., None]
        r = (1 - w) ** 2 * p + 2 * w * (1 - w) * m + w ** 2 * q
        end = unit(q - m) * np.linalg.norm(q - p, axis=-1, keepdims=True)
        return r + np.maximum(v - 1, 0)[..., None] * end + np.minimum(v, 0)[..., None] * (m - p) * 2

    def on(a, v):
        p = points(a, v)
        n = unit(np.cross(points(a + 2.0, v) - points(a - 2.0, v), points(a, np.asarray(v) + 0.02) - points(a, np.asarray(v) - 0.02)))
        ref = unit(p * [1, 0, 1] + 1e-6) * 0.6 + UP * 0.8
        return p, np.where((n * ref).sum(-1, keepdims=True) < 0, -n, n)

    way = lambda a: lean * np.sin(np.radians(a)) * (0.55 + 0.45 * np.cos(np.radians(a)))
    P, N, uv, shade = pelt(on, rows, lo, hi, thick=thick, turn=way, full=full_, **k)
    F.add(name, region, mat, P, N, uv, shade, ao=ao)
    if base:
        a = np.linspace(lo, hi, 25)
        G = np.array([points(a, 0 * a + v) for v in (0.02, 0.25, 0.45, 0.62)])
        P, N = sheet(G, 0.010, center=v3(0, G[..., 1].min() - 0.05, 0), crease=80)
        F.add(name + "_base", region, mat, P, N, np.full(P.shape[:2] + (2,), [0.06, 0.20]), 0.66, ao=0.9)
    return on


def cuff(F, name, region, rings, rows, thick=0.018, mat="Fur", turn=0.0, ao=0.7, side=None, **k):
    """Fur round a limb. rings: [(centre, radius)] from the root line of the fur to its hem; `turn`: degrees the tufts sweep."""
    C, R = np.array([r[0] for r in rings], float), np.array([r[1] for r in rings], float)
    axis = unit(C[-1] - C[0])
    x = unit(np.cross(axis, v3(0, 0, 1)))
    z = np.cross(x, axis)

    def points(a, v):
        a, v = np.broadcast_arrays(np.radians(np.asarray(a, float)), np.asarray(v, float))
        t = np.clip(v, 0, 1)
        c, r = spline(C, np.ravel(t)).reshape(t.shape + (3,)), spline(R[:, None], np.ravel(t)).reshape(t.shape + (1,))
        return c + (x * np.sin(a)[..., None] + z * np.cos(a)[..., None]) * r + axis * ((v - t) * np.linalg.norm(C[-1] - C[0]))[..., None], a

    def on(a, v):
        p, q = points(a, v)
        d = points(a, np.asarray(v) + 0.02)[0] - points(a, np.asarray(v) - 0.02)[0]
        n = x * np.sin(q)[..., None] + z * np.cos(q)[..., None]
        return p, unit(n - unit(d) * (n * unit(d)).sum(-1, keepdims=True))

    P, N, uv, shade = pelt(on, rows, 0, 360, thick=thick, turn=lambda a: turn + 0 * a, **k)
    F.add(name, region, mat, P, N, uv, shade, ao=ao, **({"side": side} if side else {}))
