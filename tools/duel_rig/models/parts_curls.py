"""Free curls: thick single locks whose tips stand off the head. They make the outline, so they are laid out first.

    C = Curls(H, seed=4)
    C.front([(690, 380, .03), (450, 285, .05), (290, 250, .04), (430, 150, .03)], .016)   # traced from a drawn head
    C.flick((184, 80, .01), (120, 40, .05), (100, 10, .06), w=.03, turn=30, up=40, out=.04)
    C.done()
"""
from surfaces import *  # noqa: F401,F403
from parts_head import RADII, SKULL


def curl(path, w, h, center=None, normals=None, strip=0, strips=8, steps=12, sides=5, root=0.55, belly=0.42, point=1.7, flat=0.55, open_=False):
    """A lock() whose rings sit closer together where it bends, so a hooked tip stays round. Returns (P, N, uv, t)."""
    q = np.linspace(0, 1, 120)
    fine = even(path, q)
    d = unit(np.gradient(fine, axis=0))
    turn = np.concatenate([[0], np.arccos(np.clip((d[1:] * d[:-1]).sum(-1), -1, 1))])
    turn = np.convolve(np.pad(turn, 4, mode="edge"), np.ones(9) / 9, "valid")
    way = np.cumsum(turn / max(turn.sum(), 1e-9) * 1.1 + 1 / 120)
    t = np.interp(np.linspace(0, 1, steps), (way - way[0]) / (way[-1] - way[0]), q)
    c = np.stack([np.interp(t, q, fine[:, i]) for i in range(3)], -1)
    d = np.stack([np.interp(t, q, d[:, i]) for i in range(3)], -1)
    if normals is None:
        n = [unit(c[0] - center)]
        for k in range(1, steps):
            o = unit(c[k] - center)
            grip = max(0.0, 1 - abs(o @ d[k]) * 1.25)
            o = o if o @ n[-1] > 0 else -o
            v = n[-1] * (1 - grip) + o * grip
            n.append(unit(v - d[k] * (v @ d[k])))
        n = np.array(n)
    else:
        n = np.broadcast_to(np.asarray(normals, float), c.shape)
    n = unit(n - d * (n * d).sum(-1, keepdims=True))
    b = np.cross(d, n)
    env = np.where(t < belly, root + (1 - root) * np.sin(np.pi / 2 * np.clip(t / belly, 0, 1)), 1 - np.clip((t - belly) / (1 - belly), 0, 1) ** point)
    env = np.maximum(env, 0.004)
    a = np.linspace(0, np.pi, sides)
    top = np.stack([np.cos(a), np.sin(a) ** 0.85 - (0.5 * (np.sin(a) < 0.01) if open_ else 0)], 1)
    prof = top if open_ else np.concatenate([top, [(-0.62, -flat), (0.62, -flat)]])
    G = c[:, None] + b[:, None] * prof[None, :, :1] * (w * env)[:, None, None] + n[:, None] * prof[None, :, 1:] * (h * env ** 0.85)[:, None, None]
    T, X = np.broadcast_to(t[:, None], G.shape[:2]), np.broadcast_to(prof[None, :, 0], G.shape[:2])
    A = grid_tris(np.concatenate([G, T[..., None], X[..., None]], -1), wrap_u=not open_)
    mid = grid_tris(np.broadcast_to(c[:, None], G.shape), wrap_u=not open_)
    P = A[..., :3]
    if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * (P.mean(1) - mid.mean(1))).sum() < 0:
        A = A[:, ::-1]
        P = A[..., :3]
    uv = np.stack([(strip + 0.5 + A[..., 4] * 0.46) / strips, np.clip(A[..., 3], 0.01, 0.99)], -1)
    return P, corner_normals(P, 72), uv, A[..., 3]


class Curls(Locks):
    def __init__(self, H, strips=8, seed=5, pixel=0.00034, middle=525, eyes=752, sheet=None):
        """pixel, middle, eyes: scale of the drawn front view that front() is traced from: metres of the head's space
        for one pixel, the column of the nose and the row of the eyes. sheet: the same for side() and back(): metres per
        pixel, (columns, their z) in the side view, (rows, their height)."""
        super().__init__(strips, seed)
        self.H, self.map, self.sheet = H, (pixel, middle, eyes), sheet

    def add(self, path, w, h=None, strip=None, **k):
        pick = strip if strip is not None and np.ndim(strip) == 0 else int(self.rng.choice(strip if strip is not None else self.strips))
        self.items.append(curl(path, w, h or w * 0.55, strip=pick, strips=self.strips, **k))

    def at(self, u, v, z):
        k, m, e = self.map
        return v3((u - m) * k, 0.884 + (e - v) * k, z)

    def front(self, way, w, h=0.62, face=(0, 0.25, 1), lean=0.0, **k):
        """way: (column, row, depth) in the drawing. face: where the broad side looks; lean: turned outwards by the way's side."""
        p = [self.at(*q) for q in way]
        n = unit(v3(*face) + v3(lean * np.sign(p[-1][0]), 0, 0))
        self.add(p, w, w * h, normals=n, **{**dict(steps=12, sides=5, root=0.60, belly=0.45, point=1.55, flat=0.55), **k})

    def over(self, x, y, z, h):
        """The point over the skull, `h` above it, for the one coordinate that is a side (+1 or -1) instead of a number."""
        r = RADII * [self.H.shape["width"], 1, 1] + h
        q = [x, y, z]
        i = next(k for k in range(3) if isinstance(q[k], str))
        sign = 1 if q[i] == "+" else -1
        rest = 1 - sum(((q[k] - SKULL[k]) / r[k]) ** 2 for k in range(3) if k != i)
        q[i] = SKULL[i] + sign * r[i] * math.sqrt(max(rest, 0.0))
        return v3(*q)

    def back(self, way, w, h=0.62, middle=2120, **k):
        """Traced from the drawing's back view: (column, row, height above the skull)."""
        s, _, e = self.sheet
        p = [self.over((middle - u) * s, float(np.interp(v, e[0], e[1])), "-", a) for u, v, a in way]
        self.add(p, w, w * h, center=SKULL, **{**dict(steps=12, point=1.6), **k})

    def side(self, way, w, h=0.62, sides=(1, -1), **k):
        """Traced from the drawing's side view, for both sides: (column, row, height above the skull)."""
        s, m, e = self.sheet
        for q in sides:
            p = [self.over("+" if q > 0 else "-", float(np.interp(v, e[0], e[1])), float(np.interp(u, m[0], m[1])), a) for u, v, a in way]
            self.add(p, w, w * h, center=SKULL, **{**dict(steps=12, point=1.6), **k})

    def flick(self, *way, w, side=1, out=0.030, up=0.030, along=0.020, h=0.62, **k):
        """A lock that lies on the skull along (azimuth, elevation, height) points and then leaves it: out: metres away from
        the head, up: metres upwards at the tip, along: metres round it (side 1: from the front over his left to the back, -1: the other way)."""
        p = [self.H.point(*q) for q in way]
        o = unit((p[-1] - SKULL) * [1, 0.2, 1])
        s = unit(np.cross(v3(0, 1, 0), o)) * side
        d = unit(p[-1] - p[-2])
        y = v3(0, 1, 0)
        e = p[-1]
        # An arc that leaves the skull along the lock, swings outwards and hooks back up over itself.
        r = e + o * out * 0.62 + d * out * 0.55 + s * along * 0.45
        p += [e + (r - e) * 0.55 - o * out * 0.05, r, e + o * out * 1.02 + s * along * 0.95 + y * up * 0.45, e + o * out * 0.98 + s * along * 1.20 + y * up]
        self.add(p, w, w * h, center=SKULL, **{**dict(steps=12, sides=5, root=0.55, belly=0.42, point=1.7, flat=0.55), **k})

    def done(self, name="hair", **k):
        self.H.locks(self, name=name, **k)
        self.items = []


def fit_hair(H, k, drop=0.0, width=None, back=1.0):
    """Everything that is put on the head after this call is pressed together about the height of the eyes: k times as wide and
    high, `drop` metres lower, behind the ears `back` times as deep. For hair that was traced at another scale than the face.
    width: skull width that cap and locks reckon with."""
    place = H.place
    k = np.broadcast_to(np.array(k, float), 2)

    def fitted(P):
        P = np.array(P, float)
        x, y, z = P[..., 0], P[..., 1], P[..., 2]
        return place(np.stack([x * k[0], 0.884 + (y - 0.884) * k[1] - drop, np.where(z < 0, z * back, z)], -1))

    H.place = fitted
    # Points that were measured on the drawn face, for paths that go through fitted().
    H.unfit = lambda x, y, z: v3(x / k[0], 0.884 + (y + drop - 0.884) / k[1], z / back if z < 0 else z)
    if width:
        H.shape = {**H.shape, "width": width}


def over_top(C, xs, h, w, start=42, end=138, strips=(0, 2, 1, 3, 4), steps=8, **k):
    """Broad locks from the hair line over the crown to the back, side by side, so that no bare cap shows between front and back.
    xs: how far to the left each lies; h: height above the skull in the middle; start, end: degrees from the front over the top."""
    c, r = C.H.point(0, 0) * [0, 1, 0] + [0, 0, -0.018], np.array([0.092, 0.104, 0.110])
    for i, x in enumerate(xs):
        q = np.radians(np.linspace(start, end, 5))
        side = np.sqrt(max(0.05, 1 - (x / r[0]) ** 2))
        lift = h * np.array([0.35, 0.95, 1.0, 0.8, 0.3])
        path = np.stack([np.full(5, x) * [0.9, 1, 1.08, 1.05, 0.9], c[1] + np.sin(q) * (r[1] * side + lift), c[2] + np.cos(q) * (r[2] * side + lift)], -1)
        C.add(list(path), w, w * 0.5, strip=strips[i % len(strips)], center=tuple(c), steps=steps, **{**dict(root=.7, belly=.5, point=1.8, open_=True), **k})
