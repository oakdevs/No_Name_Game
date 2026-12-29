"""Long hair for the duel fighters: waves, manes, ponytails, thick braids. Everything in the head's space (parts_head.py).

    M = Mane(H, strips=8, seed=3)
    M.flow([(150, 0.90, .10), (155, 0.70, .17), (160, 0.50, .16)], 0.030, wave=0.014, chain="hair1")
    M.done()

Points are (azimuth, height, distance): degrees round the head from the front to the left, the height in the head's
space, metres from the vertical axis behind the face. A strand that names a chain of the skeleton follows it below the
line `fall` = (still on the skull, all of it swings); one without a chain sits on the skull.
"""
from surfaces import *  # noqa: F401,F403

AXIS = -0.020  # the vertical line hair hangs around
CROWN = v3(0, 0.915, -0.018)


def ring_point(az, y, r):
    return v3(math.sin(D(az)) * r, y, math.cos(D(az)) * r + AXIS)


def around(p):
    """Directions away from skull and neck."""
    p = np.asarray(p, float)
    c = np.stack([0 * p[..., 0], np.minimum(p[..., 1], CROWN[1]), 0 * p[..., 0] + AXIS], -1)
    return unit(p - c)


def wavy(path, amp, turns=1.6, phase=0.0, lift=0.45, start=0.10, n=26, out=None):
    """A path with waves that grow from the root: `amp` sideways and `lift` of it up and down. out: fixed direction away from the body."""
    t = np.linspace(0, 1, n)
    c = even(path, t)
    d = unit(np.gradient(c, axis=0))
    o = around(c) if out is None else np.broadcast_to(unit(out), c.shape)
    o = unit(o - d * (o * d).sum(-1, keepdims=True))
    b = np.cross(d, o)
    w = amp * smoothstep(start, start + 0.35, t)[:, None]
    a = (phase + 2 * np.pi * turns * t ** 1.1)[:, None]
    return c + b * w * np.sin(a) + o * w * lift * np.cos(a)


def strand(path, w, h, strip, strips, steps=13, sides=5, normals=None, **k):
    """A lock() that looks away from the body all the way down."""
    if normals is None:
        normals = around(even(path, np.linspace(0, 1, steps) ** 0.88))
    return lock(path, w, h, strip=strip, strips=strips, steps=steps, sides=sides, normals=normals, **k)


class Mane:
    def __init__(self, H, strips=8, seed=3, mat="Hair", fall=(0.90, 0.72)):
        self.H, self.strips, self.mat, self.fall = H, strips, mat, fall
        self.rng = np.random.default_rng(seed)
        self.items = {}

    def raw(self, path, w, h=None, chain=None, strip=None, steps=13, sides=5, fall=None, **k):
        """One strand along points of the head's space."""
        pick = strip if np.ndim(strip) == 0 and strip is not None else int(self.rng.choice(self.strips if strip is None else strip))
        P, N, uv, _ = strand(path, w, h or w * 0.55, pick, self.strips, steps, sides, **k)
        self.items.setdefault((chain, fall or self.fall), []).append((P, N, uv))

    def flow(self, way, w, wave=0.0, turns=1.6, phase=None, lift=0.45, start=0.10, **k):
        """One strand along (azimuth, height, distance) points, with waves."""
        path = [ring_point(*q) for q in way]
        if wave:
            path = wavy(path, wave, turns, self.rng.uniform(0, 6.28) if phase is None else phase, lift, start)
        self.raw(path, w, **k)

    def front(self, pts, w, h=None, **k):
        """One strand traced from the drawing of the face. pts: (x to the fighter's left, height, distance above the skull) as seen
        from the front, or (x, height, None, z) where it hangs free. Outside the head it runs on level with the ears."""
        out = []
        for q in pts:
            if len(q) > 3:
                out.append(v3(q[0], q[1], q[3]))
                continue
            r = np.array([0.100 * self.H.shape["width"], 0.104, 0.110]) + q[2]
            up = (q[1] - 0.915) / r[1] * (1 if q[1] > 0.915 else 0.35)
            out.append(v3(q[0], q[1], -0.018 + r[2] * math.sqrt(max(0.0, 1 - (q[0] / r[0]) ** 2 - up ** 2))))
        self.raw(out, w, h, **k)

    def swoop(self, root, end, lift=0.04, bow=0.0, w=0.032, h=0.021, wave=0.0, phase=0.0, chain=None, steps=14, sides=6, peak=0.45, **k):
        """A big strand combed over the skull. root: (azimuth, elevation, height) as in Head.point(); end: (azimuth, height, distance)
        as in flow(). lift: how far it rises in between, peak: where; bow: how far it swings out sideways (positive: towards the front)."""
        a, b = self.H.point(*root), ring_point(*end)
        u, v = unit(a - CROWN), unit(b - CROWN)
        ang = math.acos(float(np.clip(u @ v, -1, 1)))
        side = unit(np.cross(u, v))
        side = side if side[2] > 0 or abs(side[2]) < 0.05 and side[1] > 0 else -side
        pts = []
        for t in np.linspace(0, 1, 9):
            d = (u * math.sin((1 - t) * ang) + v * math.sin(t * ang)) / math.sin(ang) if ang > 0.02 else u
            q = t / peak * 0.5 if t < peak else 0.5 + (t - peak) / (1 - peak) * 0.5
            top = self.H.point(math.degrees(math.atan2(d[0], d[2])), math.degrees(math.asin(np.clip(d[1], -1, 1))), 0.0)
            base = np.linalg.norm(a - CROWN) * (1 - t) + np.linalg.norm(b - CROWN) * t
            skull = np.linalg.norm(top - CROWN)
            rr = base if t in (0, 1) else max(base, skull) + (lift + min(base - skull, 0) * 0) * math.sin(math.pi * q)
            pts.append(CROWN + d * rr + side * bow * math.sin(math.pi * q))
        path = wavy(pts, wave, 1.0, phase, 0.3) if wave else pts
        self.raw(path, w, h, chain, steps=steps, sides=sides, **{**dict(root=0.62, belly=0.42, point=5.0), **k})

    def sheaf(self, left, right, count, w, chain=None, wave=0.0, phase=0.0, step=0.35, uneven=0.4, low=0.0, **k):
        """Strands side by side from the guide line `left` to `right` (both as in flow()), with waves that run in parallel as in
        combed curls. chain: a name, or a function of the azimuth at the root. step: how much later each strand's wave comes;
        uneven: how much they differ; low: how far the strands in the middle hang below the guides."""
        a, b = np.array(left, float), np.array(right, float)
        for i in range(count):
            u = i / max(count - 1, 1)
            way = a + (b - a) * u
            g = np.linspace(0, 1, len(way))
            way[:, 0] += self.rng.uniform(-1, 1) * uneven * 9 * g
            way[:, 1] -= (low * math.sin(math.pi * u) + self.rng.uniform(-1, 1) * uneven * 0.05) * g ** 1.5
            way[1:-1, 2] += self.rng.uniform(-1, 1) * uneven * 0.012
            self.flow(way, w * self.rng.uniform(1 - 0.25 * uneven, 1 + 0.25 * uneven), wave=wave, phase=phase + step * i + self.rng.uniform(-1, 1) * uneven * 0.5,
                      chain=chain(way[0][0]) if callable(chain) else chain, **k)

    def outer(self, az, y, near=0.007, wide=5.0):
        """How far the strands collected so far reach out at an azimuth and a height, for a band that lies on them."""
        P = np.concatenate([i[0] for q in self.items.values() for i in q])
        S = np.concatenate([P.reshape(-1, 3)] + [P @ np.array(v) if False else (P * np.array(v)[None, :, None]).sum(1) for v in ((.5, .5, 0), (0, .5, .5), (.5, 0, .5), (1 / 3,) * 3)])
        a = np.degrees(np.arctan2(S[:, 0], S[:, 2] - AXIS))
        ok = (np.abs(S[:, 1] - y) < near) & (np.abs((a - az + 180) % 360 - 180) < wide)
        return float(np.hypot(S[ok, 0], S[ok, 2] - AXIS).max()) if ok.any() else 0.0

    def body(self, rows, chain=None, arc=(70, 290), uv=(0.06, 0.2), tint=0.62, count=18, name="hair_body", fall=None):
        """Dark ground below the strands. rows: (height, half width, distance behind the axis) from top to bottom."""
        a = np.radians(np.linspace(*arc, count))
        G = np.array([np.stack([np.sin(a) * x, 0 * a + y, np.where(np.cos(a) < 0, z, x) * np.cos(a) + AXIS], -1) for y, x, z in rows])
        P, N = sheet(G, 0.016, crease=80, center=(0, G[..., 1].mean(), AXIS))
        self.add(name, P, N, np.full(P.shape[:2] + (2,), uv), chain, fall or self.fall, np.full(P.shape, tint))

    def add(self, name, P, N, uv, chain, fall, col=None):
        k = {}
        if chain:
            k = {"region": "dyn:" + chain, "share": smoothstep(fall[0], fall[1], P[..., 1])}
        self.H.add(name, self.mat, P, N, uv, col, ao=0.8, **k)

    def done(self, name="hair", hide=True):
        for (chain, fall), q in self.items.items():
            P, N, uv = (np.concatenate([i[j] for i in q]) for j in range(3))
            if hide:
                keep = self.H.field(P.mean(1)) > -0.004
                P, N, uv = P[keep], N[keep], uv[keep]
            self.add(name, P, N, uv, chain, fall)
        self.items = {}


def plait(H, path, r, count=6, mat="Hair", region="head", swing=0.95, fall=None, strips=8, strip=(0, 1, 2, 3), taper=0.8, front=(0, 0, 1), name="braid", tie=None, tail=0.09, tail_w=1.0, curl=(0.02, 0, 0.01), seed=1, sides=7, steps=9):
    """Thick braid: fat strands that cross from side to side, front and back, so it is round from every side.

    path: from the root to the tie. r: half width. fall: (height where it still sits on the head, height where all of it swings).
    tie: (material, length) of a ringed band; tail: length of the brush below it, tail_w its width, curl where its tip bends to.
    """
    rng = np.random.default_rng(seed)
    path = np.array(path, float)
    fine = even(path, np.linspace(0, 1, 60))
    parts = []

    def frame(t):
        i = float(np.clip(t, 0, 1)) * 59
        k = min(int(i), 58)
        c = fine[k] + (fine[k + 1] - fine[k]) * (i - k) + unit(fine[-1] - fine[-2]) * max(t - 1, 0) * 0.05
        d = unit(fine[min(k + 2, 59)] - fine[max(k - 1, 0)])
        n = unit(np.asarray(front, float) - d * (np.asarray(front, float) @ d))
        return c, d, n, np.cross(d, n)

    for i in range(count * 2):
        s = 1 if i % 2 else -1
        t0 = (i - 0.6) / (count * 2)
        for face in (1, -1):
            pts, nor = [], []
            for u, across, out in ((0.0, 0.86, 0.10), (0.30, 0.74, 0.52), (0.62, 0.10, 0.74), (1.0, -0.62, 0.46)):
                t = t0 + u * 2.3 / (count * 2)
                c, d, n, b = frame(max(t, 0))
                q = r * (1 + (taper - 1) * np.clip(t, 0, 1))
                pts.append(c + (b * s * across * 0.80 + n * face * out * 0.66) * q + d * min(t, 0) * 0.05)
                nor.append(unit(b * s * across * 0.75 + n * face * max(out, 0.35)))
            q = r * (1 + (taper - 1) * np.clip(t0, 0, 1))
            tt = np.linspace(0, 1, steps) ** 0.88
            P, N, uv, _ = lock(pts, q * 0.60, q * 0.50, strip=int(rng.choice(strip)), strips=strips, steps=steps, sides=sides - 2, root=0.60, belly=0.42, point=3.0, flat=0.3, normals=unit(spline(np.array(nor), tt)))
            parts.append((P, N, uv, mat, name))
    end, d, n, b = frame(1.0)
    q = r * taper
    if tie:
        m, ln = tie
        a = np.linspace(0, 2 * np.pi, 16, endpoint=False)
        rows = [(0.62, 0.0), (0.86, 0.02), (0.94, 0.12), (0.86, 0.30), (0.80, 0.34), (0.86, 0.38), (0.90, 0.50), (0.86, 0.62), (0.80, 0.66), (0.86, 0.70), (0.94, 0.88), (0.86, 0.98), (0.55, 1.0)]
        R = [(b * np.cos(a)[:, None] + n * np.sin(a)[:, None])] * len(rows)
        G = np.array([end + d * (v - 0.25) * ln + e * q * k for (k, v), e in zip(rows, R)])
        P = facing(grid_tris(G, wrap_u=True), grid_tris(np.array(R), wrap_u=True))
        parts.append((P, corner_normals(P, 38), None, m, name + "_tie"))
        end = end + d * ln * 0.65
    if tail:
        bend = np.asarray(curl, float)
        for k in range(9):
            a = 2 * np.pi * k / 8
            o = (b * math.cos(a) + n * math.sin(a)) if k < 8 else n * 0
            ln = tail * (rng.uniform(0.78, 1.0) if k < 8 else 1.08)
            P, N, uv, _ = lock([end - d * 0.006 + o * q * 0.30, end + d * ln * 0.30 + o * q * 0.80 * tail_w, end + d * ln * 0.68 + o * q * 0.62 * tail_w + bend * 0.35, end + d * ln + o * q * 0.10 + bend],
                               q * 0.50 * tail_w, q * 0.42 * tail_w, strip=int(rng.choice(range(strips) if k % 2 else strip)), strips=strips, steps=7, sides=5, root=0.55, belly=0.42, point=1.7, flat=0.4, normals=o if k < 8 else n)
            parts.append((P, N, uv, mat, name + "_tail"))
    for m, nm in dict.fromkeys((p[3], p[4]) for p in parts):
        q = [p for p in parts if (p[3], p[4]) == (m, nm)]
        P, N = (np.concatenate([p[j] for p in q]) for j in range(2))
        uv = None if q[0][2] is None else np.concatenate([p[2] for p in q])
        k = {}
        if region.startswith("dyn:"):
            k["share"] = swing * (smoothstep(fall[0], fall[1], P[..., 1]) if fall else np.ones(P.shape[:2]))
        H.add(nm, m, P, N, uv, region=region, ao=0.8, **k)
