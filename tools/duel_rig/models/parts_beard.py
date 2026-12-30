"""Full beards, shaved sides and hair caps with a free border, all traced from the drawn face.

    B = Beard(H, rows=((0.86, 0.072, 0.050), (0.80, 0.086, 0.092), (0.72, 0.030, 0.090)), top=((0.0, 0.845), (0.07, 0.87)))
    B.ground(mouth=(0.045, 0.030, 0.812))
    B.lock([(1, 79, .4), (3, 74, .8), (2, 70, .2)], 1.4, strip=1)      # centimetres of the head's space
    B.done()

Numbers are those of the grid that lies over the drawn face (README, "Faces after a drawing"): x to the fighter's left and
height, here in centimetres so that they can be read straight off the grid. The beard is turned from two outlines, front
and side, and every lock lies on it at the drawn spot, so nobody has to guess depths.
"""
from parts_curls import curl
from surfaces import *  # noqa: F401,F403


class Beard:
    def __init__(self, H, rows, top=((0.0, 0.85),), z=0.0, strips=8, seed=5):
        """rows: (height, half width, distance forward), metres of the head's space. top: (distance from the middle, height) of the upper border.
        z: the axis the beard is turned round."""
        self.H, self.z, self.top, self.strips = H, z, np.array(top, float), strips
        self.rows = np.array(sorted(rows), float)
        self.items, self.rng = [], np.random.default_rng(seed)

    def size(self, y):
        yy = np.linspace(self.rows[0, 0], self.rows[-1, 0], 80)
        R = spline(self.rows, np.interp(yy, self.rows[:, 0], np.arange(len(self.rows))) / (len(self.rows) - 1))
        return np.interp(y, yy, R[:, 1]), np.interp(y, yy, R[:, 2]) - self.z

    def on(self, x, y, h=0.0):
        """Point of the beard at x and height as seen from the front, h above it. Beyond the outline it goes on sideways."""
        rx, rz = self.size(y)
        a = math.asin(np.clip(x / rx, -1, 1))
        n = unit(v3(math.sin(a) / rx, 0, math.cos(a) / rz))
        return v3(rx * math.sin(a), y, self.z + rz * math.cos(a)) + n * h + v3(x - rx * math.sin(a), 0, 0)

    def ground(self, mouth=None, mat="Hair", tris=520, uv=(0.06, 0.30), tint=0.72, cell=0.0050, inset=0.004, off=0.010):
        """Solid beard below the locks. mouth: (half width, half height, height) of the opening. off: how deep it sinks into the skin."""
        yy = np.linspace(self.rows[0, 0], self.rows[-1, 0], 80)
        rx, rz = (np.maximum(q - inset, 0.002) for q in self.size(yy))

        def f(p):
            y = p[..., 1]
            a, b = np.interp(y, yy, rx), np.interp(y, yy, rz)
            q = p[..., 2] - self.z
            k = np.sqrt((p[..., 0] / a) ** 2 + (q / np.where(q > 0, b, 0.055)) ** 2)
            d = np.maximum((k - 1) * np.minimum(a, b) * 0.85, yy[0] + inset - y)
            d = common(d, y - np.interp(np.abs(p[..., 0]), self.top[:, 0], self.top[:, 1]), 0.004)
            if mouth:
                d = carve(d, ball(p, (0, mouth[2], 0.110), (mouth[0], mouth[1], 0.090)), 0.006)
            return np.maximum(d, -self.H.field(p) - off)
        w = self.rows[:, 1].max() + 0.012
        P, N = field_mesh(f, (-w, yy[0] - 0.008, self.z - 0.065), (w, min(yy[-1], self.top[:, 1].max()) + 0.010, self.rows[:, 2].max() + 0.010), cell, tris)
        self.H.add("beard_body", mat, P, N, np.full(P.shape[:2] + (2,), uv), np.full(P.shape, tint), ao=0.8)

    def lock(self, way, w, h=0.55, strip=None, both=False, strips2=None, **k):
        """way: (x, height, above the beard) in centimetres; a fourth number is the distance forward, for tips that leave the beard.
        w: half width in centimetres, h: thickness as a share of it. both: the mirrored one as well."""
        for s in (1, -1) if both else (1,):
            p = []
            for q in way:
                g = self.on(q[0] * 0.01 * s, q[1] * 0.01, q[2] * 0.01)
                p.append(g if len(q) < 4 else v3(q[0] * 0.01 * s, q[1] * 0.01, q[3] * 0.01))
            pick = strip if strip is not None else int(self.rng.integers(self.strips))
            if s < 0 and strips2 is not None:
                pick = strips2
            mid = p[len(p) // 2]
            self.items.append(curl(p, w * 0.01, w * h * 0.01, center=v3(0, mid[1], self.z), strip=pick, strips=self.strips, **{**dict(steps=8, sides=5, root=0.60, belly=0.45, point=1.9, flat=0.5), **k}))

    def done(self, name="beard", mat="Hair", ao=0.85):
        P, N, uv, _ = (np.concatenate([q[i] for q in self.items]) for i in range(4))
        self.H.add(name, mat, P, N, uv, ao=ao)
        self.items = []


class Traced:
    """Locks through points in centimetres of the head's space: (x, height, forward)."""

    def __init__(self, H, strips=8, seed=5, center=(0, 0.915, -0.018)):
        self.H, self.strips, self.center, self.rng, self.items = H, strips, v3(*center), np.random.default_rng(seed), []

    def lock(self, way, w, h=0.60, strip=None, both=False, shift=0, normals=None, center=None, **k):
        for s in (1, -1) if both else (1,):
            p = [v3(q[0] * s, q[1], q[2]) * 0.01 for q in way]
            pick = strip if strip is not None else int(self.rng.integers(self.strips))
            n = None if normals is None else unit(v3(*normals) * [s, 1, 1])
            self.items.append(curl(p, w * 0.01, w * h * 0.01, center=self.center if center is None else v3(*center), normals=n, strip=(pick + (shift if s < 0 else 0)) % self.strips, strips=self.strips,
                                   **{**dict(steps=10, sides=5, root=0.60, belly=0.45, point=1.9, flat=0.55), **k}))

    def done(self, name="hair", mat="Hair", region="head", ao=0.85, hide=True, **k):
        P, N, uv, t = (np.concatenate([q[i] for q in self.items]) for i in range(4))
        if hide:
            keep = self.H.field(P.mean(1)) > -0.004
            P, N, uv, t = P[keep], N[keep], uv[keep], t[keep]
        if region.startswith("dyn:"):
            k = {"share": k.get("swing", 0.9) * smoothstep(k.get("start", 0.2), 0.9, t)}
        self.H.add(name, mat, P, N, uv, region=region, ao=ao, **k)
        self.items = []


def cap(H, low, radii=(0.100, 0.108, 0.112), center=(0, 0.918, -0.022), mat="Hair", tris=420, uv=(0.94, 0.35), tint=0.8, name="hair_cap"):
    """Dark ground below hair whose border is free: low = ((degrees from the front, height), ...), the same on both sides."""
    q = np.array(low, float)

    def f(p):
        a = np.degrees(np.abs(np.arctan2(p[..., 0], p[..., 2] - center[2])))
        return common(ball(p, center, np.array(radii) * [H.shape["width"], 1, 1]), np.interp(a, q[:, 0], q[:, 1]) - p[..., 1], 0.004)
    c, r = np.array(center), np.array(radii) + 0.01
    P, N = field_mesh(f, c - r, c + r, 0.0052, tris)
    H.add(name, mat, P, N, np.full(P.shape[:2] + (2,), uv), np.full(P.shape, tint), ao=0.8)
