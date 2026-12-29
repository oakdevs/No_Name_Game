"""Bald and half-bald heads: a lower, rounder skull that may be seen from all sides, ears that stand off it, and locks laid on the real skin.

    args, bare = bald(man(FACE, ear=0, width=0.655), EAR)          # the arguments for Fighter.head(), and the field without ears
    H = F.head(scale=1.06, **args)
    S = OnSkin(H, bare, pixel=0.00143, middle=1258, ear=(765, -0.005), eyes=221)
    S.side(L, [(column, row, height), ..], w=0.018, strip=1)       # traced from the sheet's side view, on both sides; a fourth
                                                                   # number is the distance to the middle, for tips that stand off
    S.back(L, [(column, row, height), ..], w=0.018, strip=2)       # traced from the back view
"""
from kit import *  # noqa: F401,F403
from parts_head import human_ear

EAR = {"width": 0.740, "ear": 0.95, "ear_low": 0.018, "ear_turn": -38, "ear_from": 0.060}


def bald(args, ear=EAR, radii=(0.082, 0.084, 0.112), low=0.60, short=1.20):
    """args: from man() or lady() with ear=0. radii: half width, height above 0.872 and half depth of the skull; low, short: how much
    the usual skull is pressed together above the brows and behind the ears."""
    def pressed(p):
        y, z = p[..., 1], p[..., 2]
        return np.stack([p[..., 0], y + low * np.maximum(0, y - 0.900), np.where(z < -0.020, -0.020 + (z + 0.020) * short, z)], -1)

    def round_(f):
        def g(p):
            q = np.stack([p[..., 0], np.maximum(p[..., 1], 0.872), p[..., 2]], -1)
            return common(f(pressed(p)) * 0.8, ball(q, (0, 0.872, 0.0), radii), 0.014)
        return g

    def eared(f):
        return lambda p: join(f(p), human_ear(mirror(p) + v3(0, ear["ear_low"], 0), ear["ear"], ear["width"], ear["ear_turn"])[0], 0.005)

    calm, share = args["soft"]
    bare = round_(args["field"])
    return {**args, "field": eared(bare), "soft": (eared(round_(calm)), share), "shape": {**args["shape"], **ear}}, bare


class OnSkin:
    """Points on the skin that lie where the drawing's side or back view shows them."""
    def __init__(self, H, field, pixel, middle, ear, eyes, eye=0.879):
        self.H, self.f, self.k, self.m, self.ear, self.eyes, self.eye = H, field, pixel, middle, ear, eyes, eye
        self.a = np.radians(np.arange(0, 181, 2.5))

    def ring(self, y):
        a = self.a
        return reach(self.f, np.stack([0 * a, 0 * a + y, 0 * a - 0.012], -1), np.stack([np.sin(a), 0 * a, np.cos(a)], -1))

    def at(self, y, h, z=None, x=None, side=1):
        """The point at height y whose depth is z (seen from the side) or whose distance to the middle is x (seen from behind)."""
        p, n = self.ring(y)
        if x is not None:
            back = self.a > np.pi / 2
            p, n = p[back], n[back]
            i = int(np.argmin(np.abs(p[:, 0] - abs(x))))
            side = 1 if x >= 0 else -1
        else:
            i = int(np.argmin(np.abs(p[:, 2] - z)))
        q = p[i] + n[i] * h
        q[1] = y
        if z is not None and z < p[:, 2].min():
            q[2] = z
        return q * [side, 1, 1]

    def side(self, L, way, w, h=0.55, on=(1, -1), **k):
        for s in on:
            pts = []
            for u, v, up, *x in way:
                p = self.at(self.eye + (self.eyes - v) * self.k, up, z=self.ear[1] - (u - self.ear[0]) * self.k, side=s)
                pts.append(p if not x else np.array([x[0] * s, p[1], p[2]]))
            L.add(pts, w, w * h, center=(0, 0.885, -0.012), **k)

    def back(self, L, way, w, h=0.55, both=False, **k):
        for s in (1, -1) if both else (1,):
            pts = [self.at(self.eye + (self.eyes - v) * self.k, up, x=(self.m - u) * self.k) * [s, 1, 1] for u, v, up in way]
            L.add(pts, w, w * h, center=(0, 0.885, -0.012), **k)


class FrontSkin:
    """Points on the finished skin of the head as the face sheet shows them, looked at from the front. Call it after H.build()."""
    def __init__(self, H):
        off = H.place(np.zeros((1, 3)))[0]
        self.k = (H.place(np.ones((1, 3)))[0] - off)[0]
        self.P = np.concatenate([p["P"] for p in H.F.M.parts if p["name"] == "head"]).astype(float)
        self.P = (self.P - off) / self.k

    def at(self, x, y, up=0.0):
        """The skin at x, y, and `up` in front of it (away from the middle of the head)."""
        A, B, C = (self.P[:, i] for i in range(3))
        u, v, w = B - A, C - A, np.array([x, y, 0.0]) - A
        den = u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]
        den = np.where(np.abs(den) < 1e-14, 1e-14, den)
        s, t = (w[:, 0] * v[:, 1] - w[:, 1] * v[:, 0]) / den, (u[:, 0] * w[:, 1] - u[:, 1] * w[:, 0]) / den
        hit = (s > -1e-6) & (t > -1e-6) & (s + t < 1 + 1e-6)
        z = (A[:, 2] + s * u[:, 2] + t * v[:, 2])[hit]
        if len(z):
            q = np.array([x, y, z.max()])
        else:  # beside the head: the outermost corner at this height
            near = self.P.reshape(-1, 3)
            near = near[(np.abs(near[:, 1] - y) < 0.006) & (near[:, 0] * x > 0)]
            q = near[np.argmax(np.abs(near[:, 0]) + 0.3 * near[:, 2])].copy()
            q[1] = y
        return q + unit(q - v3(0, y, -0.012)) * up
