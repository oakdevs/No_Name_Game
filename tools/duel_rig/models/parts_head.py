"""Heads for the duel fighters: shape and painted face, ears, hair, beards, headgear.

A head is described in its own space, that of Rowan's head: y up in metres with the chin at 0.778, the mouth at 0.820,
the eyes at 0.884, the brows at 0.905 and the top of the skull at 1.012; x to the fighter's left, the face at
z = +0.09, the ears at x = 0.090. `scale` and the "neck" joint of the skeleton put it on the body, so hair and paint
can be copied from one fighter to the next.
"""
import face as face_paint
from surfaces import *  # noqa: F401,F403

ANCHOR = v3(0, 0.801, -0.042)  # this point sits on the "neck" joint
SKULL = v3(0, 0.915, -0.018)
RADII = v3(0.100, 0.104, 0.110)
AXIS_Z = -0.012  # the painted label is wrapped round this line

HUMAN = {
    "width": 1.0,     # whole skull
    "jaw": 0.056,     # half width at the corners of the jaw
    "jaw_y": 0.838,   # height of those corners
    "chin": 0.018,    # half width of the chin
    "chin_out": 0.0,  # further forward
    "long": 0.0,      # longer lower face, metres
    "cheek": 1.0,     # cheekbones
    "round": 0.0,     # full cheeks (0 lean, 1 child or dwarf)
    "brow": 1.0,      # ridge above the eyes
    "socket": 1.0,    # depth of the eyes
    "nose": {},       # see NOSE
    "lips": 1.0,
    "mouth": None,    # (half width, height, y) of an open mouth, hollowed out below the paint
    "ear": 1.0,       # size; 0 for none (or pointed ones, see Head.pointed_ears)
    "neck": (0.047, 0.042),
    "crown": 0.100,   # height of the skull
}
NOSE = {"bridge": 0.0050, "tip": 0.0064, "y": 0.8535, "z": 0.1075, "wing": 0.0050, "wing_x": 0.0065, "hook": 0.0}


def human(shape):
    """Field of a human (elf, dwarf) head."""
    a = {**HUMAN, **shape}
    nose = {**NOSE, **a["nose"]}
    W, J, L = a["width"], a["jaw"], a["long"]
    cy = 0.794 - L
    full = a["round"]

    def f(q):
        p = mirror(q)
        d = ball(p, (0, 0.912, -0.012), (0.092 * W, a["crown"], 0.104))
        d = join(d, ball(p, (0, 0.862 - L * 0.4, 0.016), (0.074 * W, 0.070 + L * 0.5, 0.076)), 0.034)
        d = join(d, chain(p, [v3(J - 0.006, a["jaw_y"] + 0.022, -0.010), v3(J - 0.017, a["jaw_y"] - 0.018 - L * 0.7, 0.020), v3(max(a["chin"] - 0.004, 0.003), cy + 0.002, 0.056 + a["chin_out"])], [0.020, 0.0185, 0.0165], 0.012), 0.030)
        d = join(d, ball(p, (a["chin"] * 0.35, cy, 0.064 + a["chin_out"]), (0.013 + a["chin"] * 0.45, 0.015, 0.018)), 0.020)
        d = join(d, ball(p, (0.049 * W, 0.858, 0.050), (0.026 + 0.010 * full, 0.019 + 0.012 * full, 0.026 * a["cheek"] + 0.012 * full)), 0.030)
        # The front of the face is a gentle curve, never a plane, so that light rolls round it.
        d = join(d, ball(p, (0, 0.880, 0.020), (0.070 * W, 0.050, 0.070)), 0.030)
        d = carve(d, ball(p, (0.036, 0.884, 0.121), (0.028, 0.0155, 0.026 + 0.004 * a["socket"])), 0.014)
        r = 0.0062 * a["brow"]
        d = join(d, chain(p, [v3(0.012, 0.9005, 0.085), v3(0.036, 0.909, 0.080), v3(0.060 * W, 0.906, 0.060)], [r, r * 1.05, r * 0.6], 0.004), 0.014)
        y, z = nose["y"], nose["z"]
        d = join(d, chain(p, [v3(0, 0.894, 0.086), v3(0, (0.894 + y) / 2, (0.086 + z) / 2 + 0.002 + nose["hook"]), v3(0, y, z)], [nose["bridge"], nose["bridge"], nose["tip"]], 0.004), 0.011)
        d = join(d, ball(p, (nose["wing_x"], y - 0.0030, z - 0.009), (nose["wing"], nose["wing"] * 0.86, nose["wing"] * 1.2)), 0.006)
        d = join(d, ball(p, (0, 0.822 - L * 0.5, 0.072), (0.030, 0.018, 0.018)), 0.024)
        k = a["lips"]
        d = join(d, chain(p, [v3(0, 0.8110 - L * 0.5, 0.0895), v3(0.013, 0.8135 - L * 0.5, 0.0850)], [0.0036 * k, 0.0022 * k]), 0.008)
        d = join(d, chain(p, [v3(0, 0.8265 - L * 0.5, 0.0890), v3(0.014, 0.8240 - L * 0.5, 0.0845)], [0.0026 * k, 0.0014 * k]), 0.008)
        if a["mouth"]:
            w, h, my = a["mouth"]
            d = carve(d, ball(p, (0, my, 0.104), (w, h / 2, 0.026)), 0.006)
        if a["ear"]:
            d = join(d, human_ear(p, a["ear"], W)[0], 0.006)
        r0, r1 = a["neck"]
        return join(d, chain(p, [v3(0, 0.690, -0.022), v3(0, 0.800, -0.014)], [r0, r1]), 0.016)
    return f


def human_ear(p, size, W, turn=24):
    """(field, hollow 0..1) of a round ear. turn: degrees that it stands off the head, so that it shows from the front."""
    m = rot((0, 0, 1), -12) @ rot((0, 1, 0), turn)
    c = v3(0.0895 * W, 0.868, -0.010)
    e = (turned(p, c, m) - c) / size
    ear = ball(e, (0, 0, 0), (0.0088, 0.029, 0.0190))
    inner = ball(e, (0.0090, 0.003, 0.0035), (0.0075, 0.0195, 0.0118))
    d = carve(ear, inner, 0.004)
    d = join(d, ball(e, (0.0030, -0.006, 0.0095), (0.0042, 0.0065, 0.0045)), 0.004)
    d = join(d, chain(e, [v3(0.0055, -0.002, -0.006), v3(0.0060, 0.012, -0.001)], [0.0028, 0.0022]), 0.003)
    return d * size, np.clip(-inner / 0.0030 + 0.5, 0, 1)


class Head:
    def __init__(self, F, shape=None, scale=1.0, field=None, skin="Skin", soft=None):
        """shape: changes to HUMAN; field: a field of your own instead (orc, lizard), in the head's space.
        soft: (simpler field, share 0..1): the light on the face follows that field so much, without edges at nose and lips."""
        self.soft = soft
        self.F, self.s, self.skin, self.shape = F, scale, skin, {**HUMAN, **(shape or {})}
        self.field = field or human(self.shape)
        self.origin = F.j("head")

    # ------------------------------------------------------------ placing

    def place(self, P):
        return self.origin + self.s * (np.asarray(P, float) - ANCHOR)

    def local(self, P):
        """The other way round: from the model's space to the head's."""
        return (np.asarray(P, float) - self.origin) / self.s + ANCHOR

    def point(self, az, el, h=0.0, about=None):
        """Point above the skull: azimuth (0 front, positive to the left), elevation, height. about: (center, radii) of
        another body to lay hair on, a beard for instance."""
        a, e = D(az), D(el)
        if about:
            return v3(*about[0]) + v3(math.sin(a) * math.cos(e), math.sin(e), math.cos(a) * math.cos(e)) * (np.array(about[1]) + h)
        return SKULL + v3(math.sin(a) * math.cos(e), math.sin(e), math.cos(a) * math.cos(e)) * (RADII * [self.shape["width"], 1, 1] + h)

    def ring(self, y, a, off=0.0, z=AXIS_Z):
        """Points on the head round the vertical axis at height y (numbers or arrays), and the normals."""
        a = np.asarray(a, float)
        y = np.broadcast_to(np.asarray(y, float), a.shape)
        p, n = reach(self.field, np.stack([0 * a, y, 0 * a + z], -1), np.stack([np.sin(a), 0 * a, np.cos(a)], -1))
        return p + n * (np.asarray(off)[..., None] if np.ndim(off) else off), n

    def add(self, name, mat, P, N, uv=None, col=None, region="head", **k):
        self.F.add(name, region, mat, self.place(P), N, uv, col, **k)

    def label(self, P):
        """Picture coordinates of the painted face."""
        u = face_paint.AROUND * np.arctan2(P[..., 0], P[..., 2] - AXIS_Z)
        uv = np.stack([(u + face_paint.U) / (2 * face_paint.U), (face_paint.HI - P[..., 1]) / (face_paint.HI - face_paint.LO)], -1)
        far = (np.abs(u) > face_paint.U - 0.004).any(-1) | (np.ptp(u, axis=-1) > 0.1) | (P[..., 1].min(-1) < face_paint.LO + 0.002)
        uv[far] = 0.004
        return np.clip(uv, 0.001, 0.999)

    # ------------------------------------------------------------ skin

    def build(self, tris=3500, hide=None, tint=None):
        """Head and neck. hide(points): True where hair or a helmet covers the skin for good."""
        f = self.field
        P, N = field_mesh(f, (-0.150, 0.690, -0.135), (0.150, 1.045, 0.170), 0.0027, tris, relax=3)
        if self.soft:
            g, share = self.soft
            n = unit(np.stack([g(P + e) - g(P - e) for e in np.eye(3) * 3e-3], -1))
            face_ = smoothstep(-0.005, 0.030, P[..., 2]) * smoothstep(0.072, 0.064, np.abs(P[..., 0])) * smoothstep(0.768, 0.780, P[..., 1])
            N = unit(N + (n - N) * (share * face_)[..., None])
        c = P.mean(1)
        low = c[:, 1] < 0.782 - self.shape["long"]
        low &= (c[:, 2] < 0.035)
        gone = hide(c) if hide else np.zeros(len(c), bool)
        uv = self.label(P)
        col = np.ones(P.shape)
        if self.shape["ear"]:
            hollow = human_ear(mirror(P) + v3(0, self.shape.get("ear_low", 0.0), 0), self.shape["ear"], self.shape["width"], self.shape.get("ear_turn", 24))[1] * (np.abs(P[..., 0]) > self.shape.get("ear_from", 0.078))
            col = 1 - hollow[..., None] * v3(0.30, 0.46, 0.50)
        if tint:
            col = col * tint(P)
        if self.soft:  # the shadow of the chin on the neck
            under = smoothstep(0.048, 0.030, P[..., 2]) * smoothstep(0.802, 0.784, P[..., 1])
            col = col * (1 - v3(0.40, 0.52, 0.55) * under[..., None])
        for name, sel, ao in (("neck", low & ~gone, 0.15 if self.soft else 0.9), ("head", ~low & ~gone, 0.15 if self.soft else 0.55)):
            self.add(name, self.skin, P[sel], N[sel], uv[sel], col[sel], ao=ao)

    def paint(self, picture, **k):
        face_paint.paint_face(self.F.picture(picture), **k)

    def pointed_ears(self, length=0.088, half=0.030, way=(0.80, 0.46, -0.30), root=(0.086, 0.905, -0.004), inner=(1.0, 0.72, 0.62), rings=()):
        """Long ears of elves, orcs and goblins, cupped towards the front."""
        for s in (1, -1):
            axis = unit(np.array(way, float) * [s, 1, 1])
            front = unit(v3(0.25 * s, 0.0, 1.0) - axis * (v3(0.25 * s, 0, 1.0) @ axis))
            up = np.cross(front, axis) * s
            G, depth = [], []
            for k in np.linspace(0, 1, 11):
                h = half * (0.55 + 0.55 * math.sin(math.pi * min(1, 0.18 + k * 0.62))) * (1 - k ** 2.6) + 0.0008
                m = np.array(root) * [s, 1, 1] + axis * length * k + up * length * 0.11 * math.sin(math.pi * k * 0.5)
                u = np.linspace(-1, 1, 7)
                G.append(m + up * (u * h)[:, None] - front * (half * 0.55 * (1 - u ** 2) * (1 - 0.6 * k))[:, None])
                depth.append((1 - u ** 2) * (1 - k * 0.5))
            G = np.array(G)
            P, N = sheet(G, 0.0075, center=G.mean((0, 1)) - front * 0.05, crease=75)
            ahead = np.clip((N @ front), 0, 1)[..., None]
            self.add("ear", self.skin, P, N, np.full(P.shape[:2] + (2,), 0.004), 1 - ahead * (1 - np.array(inner)) * 0.8, ao=0.7)

    # ------------------------------------------------------------ hair and beard

    def hair_cap(self, mat="Hair", radii=(0.104, 0.112, 0.112), center=(0, 0.918, -0.026), cut=(0.975, 0.060, 0.76, 0.65), tris=640, uv=(0.06, 0.06), tint=1.0, ears=True):
        """Dark ground below the locks. cut: (y, z) of a point on the hair line and the slope of the plane there."""
        y, z, a, b = cut

        def f(p):
            d = ball(p, center, np.array(radii) * [self.shape["width"], 1, 1])
            if ears:
                d = carve(d, ball(mirror(p), (0.104 * self.shape["width"], 0.866, 0.0), (0.030, 0.038, 0.030)), 0.006)
            return common(d, (p - v3(0, y, z)) @ unit(v3(0, -a, b)), 0.012)
        P, N = field_mesh(f, (-0.14, 0.78, -0.16), (0.14, 1.05, 0.13), 0.0055, tris)
        self.add("hair_cap", mat, P, N, np.full(P.shape[:2] + (2,), uv), np.full(P.shape, tint), ao=0.8)

    def lay(self, L, w, *way, h=0.62, about=None, **k):
        """Lays a lock over the skull. way: (azimuth, elevation, height above the skull) from the root to the tip, see
        point(); w: half width; h: thickness as a share of it."""
        L.add([self.point(*p, about=about) for p in way], w, w * h, center=about[0] if about else SKULL, **k)

    def beard_body(self, about, mouth=(0.052, 0.030), y=0.815, top=0.850, mat="Hair", tris=460, uv=(0.06, 0.30), tint=0.72):
        """Solid ground of a full beard below its locks: about = (center, radii), open round the mouth (half width, half height)."""
        c, r = about

        def f(p):
            d = ball(p, c, r)
            d = carve(d, ball(p, (0, y, 0.125), (mouth[0], mouth[1], 0.085)), 0.008)
            d = common(d, p[..., 1] - top - 0.35 * np.abs(p[..., 0]), 0.010)
            return np.maximum(d, -self.field(p) - 0.012)
        c, r = np.array(c), np.array(r) + 0.012
        P, N = field_mesh(f, c - r, c + r, 0.0055, tris)
        self.add("beard_body", mat, P, N, np.full(P.shape[:2] + (2,), uv), np.full(P.shape, tint), ao=0.8)

    def locks(self, L, mat="Hair", name="hair", region="head", swing=0.0, start=0.3, ao=0.85, tint=None, hide=True):
        """Adds collected locks. region "dyn:hair0" with swing > 0 lets the ends follow a chain of the skeleton."""
        P, N, uv, t = L.arrays()
        if hide:  # what lies inside the head is never seen
            keep = self.field(P.mean(1)) > -0.004
            P, N, uv, t = P[keep], N[keep], uv[keep], t[keep]
        k = {"share": swing * smoothstep(start, 1.0, t)} if region.startswith("dyn:") else {}
        self.add(name, mat, P, N, uv, None if tint is None else np.broadcast_to(np.array(tint, float), P.shape), region, ao=ao, **k)

    def moustache(self, mat="Hair", y=0.838, reach_=0.075, w=0.016, z=0.100, lift=0.016, drop=0.012, strip=1, strips=8, curl=0.010, back=0.040, h=0.8):
        """Two full wings that hang from under the nose and turn up at the ends."""
        for s in (1, -1):
            path = [(0.002 * s, y, z), (reach_ * 0.34 * s, y - drop * 0.35, z - back * 0.10), (reach_ * 0.70 * s, y - drop, z - back * 0.52), (reach_ * 0.93 * s, y - drop * 0.40 + lift * 0.3, z - back * 0.86), (reach_ * (1.02 - curl * 2) * s, y + lift, z - back)]
            P, N, uv, t = lock(path, w, w * h, (0, y - 0.01, 0.02), strip, strips, steps=11, sides=6, root=0.50, belly=0.40, point=1.9, flat=0.75)
            self.add("moustache", mat, P, N, uv, ao=0.6)

    def braid(self, path, r, mat="Hair", region="head", name="braid", count=5, strips=8, taper=0.75, tail=0.055, ring=None, swing=0.9, front=(0, 0, 1)):
        """Plait along a path (in the head's space), with an optional metal ring and a pointed tuft. ring: (material, height, width factor)."""
        path = np.array(path, float)
        n = unit(front)
        P, N, uv, y = [], [], [], []
        for i in range(count):
            t = (i + 0.15) / count
            c, e = spline(path, [t])[0], spline(path, [min(t + 1.25 / count, 1.12) if t + 1.25 / count <= 1 else 1.0])[0]
            d = unit(e - c)
            b = np.cross(d, n)
            q = r * (1 + (taper - 1) * t)
            s = 1 if i % 2 else -1
            a = lock([c + b * s * q * 0.72 - d * q * 0.5, c + b * s * q * 0.50 + d * q * 0.35 + n * q * 0.25, c - b * s * q * 0.10 + d * q * 1.20 + n * q * 0.18, c - b * s * q * 0.46 + d * q * 1.75], q * 0.72, q * 0.78, c - n * q, i % strips, strips, steps=7, sides=5, root=0.62, belly=0.42, point=2.4, flat=0.9, normals=n)
            for o, v in zip((P, N, uv), a):
                o.append(v)
        P, N, uv = np.concatenate(P), np.concatenate(N), np.concatenate(uv)
        share = lambda P: {"share": np.full(P.shape[:2], swing)} if region.startswith("dyn:") else {}
        self.add(name, mat, P, N, uv, region=region, ao=0.8, **share(P))
        end = path[-1]
        d = unit(path[-1] - path[-2])
        q = r * taper
        if ring:
            m, height, grow = ring
            x = np.cross(d, n)
            a = np.linspace(0, 2 * np.pi, 12, endpoint=False)
            rows = [(0.55, 0.0), (1.05, 0.02), (1.05, 0.20), (0.90, 0.26), (0.90, 0.44), (1.01, 0.51), (0.90, 0.58), (0.90, 0.76), (1.05, 0.82), (1.05, 0.98), (0.55, 1.0)]
            G = np.array([end + d * (v - 0.15) * height + (x * np.cos(a)[:, None] + n * np.sin(a)[:, None]) * q * grow * k for k, v in rows])
            P = facing(grid_tris(G, wrap_u=True), grid_tris(np.broadcast_to(np.cos(a)[:, None] * x + np.sin(a)[:, None] * n, G.shape) + 0.0, wrap_u=True))
            self.add(name + "_ring", m, P, corner_normals(P, 38), region=region, ao=0.8, **share(P))
            end = end + d * height * 0.8
        if tail:
            for off, w in ((-0.45, 0.62), (0.45, 0.62), (0.0, 0.95)):
                b = np.cross(d, n)
                P, N, uv, _ = lock([end - d * 0.006 + b * off * q * 0.5, end + d * tail * 0.35 + b * off * q * 1.1 + n * q * 0.1, end + d * tail * (0.98 if off == 0 else 0.80) + b * off * q * 0.9], q * w, q * w * 0.85, end - n * q, int(off > 0), strips, steps=7, sides=5, root=0.55, belly=0.42, point=1.8, flat=0.9, normals=n)
                self.add(name + "_tail", mat, P, N, uv, region=region, ao=0.8, **share(P))

    # ------------------------------------------------------------ headgear

    def band(self, y, off, w, h, mat, tilt=0.0, name="band", arc=(0, 360), folds=0, count=36, prof=None):
        """Circlet or headband round the brow. y: middle; tilt: higher in front by this much."""
        full = arc[1] - arc[0] >= 360
        a = np.radians(np.linspace(arc[0], arc[1], count, endpoint=not full))
        yy = y + tilt * np.cos(a)
        p, n = self.ring(yy, a, off)
        n = unit(n * [1, 0.25, 1])
        if folds:  # soft cloth
            rows = []
            for i, t in enumerate(np.linspace(-0.5, 0.5, 2 * folds + 3)):
                bump = h * (0.55 + 0.45 * math.cos(i * math.pi)) if 0 < i < 2 * folds + 2 else -0.002
                q = self.ring(yy + 0.0 * a, a, off)[0]
                rows.append(q * [1, 0, 1] + v3(0, 1, 0) * (yy + t * w + 0.0015 * np.sin(3 * a + i))[:, None] + n * bump)
            G = np.array(rows)
            P = facing(grid_tris(G, wrap_u=full), grid_tris(np.broadcast_to(n, G.shape), wrap_u=full))
            self.add(name, mat, P, corner_normals(P, 70), ao=0.7)
        else:
            self.add(name, mat, *sweep(p, prof if prof is not None else bar(w, h, 0.3, 0.8), n, closed=full, crease=42), ao=0.7)
        return p, n

    def helmet(self, top, front, back, radii=(0.112, 0.118), z=-0.010, mat="Helm", band=("Gold", 0.028, 0.007), rivets=14, guard=None, ridge=None, power=1.0, rows=8, count=32):
        """Round helmet. top: height of its crown; front, back: height of its lower edge there; band: (material, width, height).

        guard: plate below the band round the back, dict(open=degrees left free in front, length=(front corner, back), flare=, trim=).
        ridge: (material, width, height) of a crest from front to back. Returns a function (azimuth, share of the height) -> (point, normal).
        """
        def surf(a, v, off=0.0):
            """v: 0 lower edge .. 1 crown."""
            a = np.asarray(a, float)
            low = back + (front - back) * (1 + np.cos(a)) / 2
            k, y = np.cos(v * np.pi / 2) ** power, np.sin(v * np.pi / 2)
            return np.stack([(radii[0] + off) * np.sin(a) * k, low + (top + off - low) * y, (radii[1] + off) * np.cos(a) * k + z], -1)

        a = np.linspace(0, 2 * np.pi, count, endpoint=False)
        G = np.array([surf(a, v) for v in np.linspace(0, 0.995, rows)])
        P = facing(grid_tris(G, wrap_u=True), grid_tris(G - v3(0, (front + back) / 2, z), wrap_u=True))
        self.add("helmet", mat, P, corner_normals(P, 60), ao=0.8)

        def normal(az, v):
            e = 1e-3
            n = unit(np.cross(surf(az + e, v) - surf(az - e, v), surf(az, v + e) - surf(az, v - e)))
            return n if (n @ (surf(az, v) - v3(0, (front + back) / 2, z))) > 0 else -n

        if band:
            m, w, h = band
            n = np.array([normal(q, 0.02) for q in a])
            up = unit(surf(a, 0.10) - surf(a, 0.0))
            self.add("helmet_band", m, *rim(surf(a, 0.0) - up * w * 0.25, up, n, w, h, closed=True), ao=0.8)
            for i in range(rivets):
                q = 2 * np.pi * (i + 0.5) / rivets
                nn = normal(np.array(q), 0.05)
                self.add("helmet_rivet", m, *dome(surf(np.array(q), 0.0) + unit(surf(np.array(q), 0.1) - surf(np.array(q), 0.0)) * w * 0.25 + nn * h * 0.9, nn, w * 0.17, w * 0.11, 7, 2), ao=0.8)
        if ridge:
            m, w, h = ridge
            line = np.concatenate([[surf(np.array(0.0), v) for v in np.linspace(0.12, 0.97, 8)], [surf(np.array(np.pi), v) for v in np.linspace(0.97, 0.12, 8)]])
            nn = unit(line - v3(0, (front + back) / 2, z))
            self.add("helmet_ridge", m, *sweep(line, half_round(w, h, 5), nn, crease=50), ao=0.8)
        if guard:
            q = np.linspace(D(guard["open"]), 2 * np.pi - D(guard["open"]), 25)
            ahead = np.clip((np.cos(q) - math.cos(D(guard.get("corner", 100)))) / (math.cos(D(guard["open"])) - math.cos(D(guard.get("corner", 100)))), 0, 1)
            ln = guard["length"][1] + (guard["length"][0] - guard["length"][1]) * ahead ** guard.get("sharp", 0.5)
            G = []
            for v in np.linspace(0, 1, 4):
                p = surf(q, 0.0)
                out = unit(p * [1, 0, 1] - v3(0, 0, z))
                G.append(p + out * (guard.get("flare", 0.02) * v ** 1.3 - 0.002) - v3(0, 1, 0) * (ln * v)[:, None])
            G = np.array(G)
            c = v3(0, G[..., 1].mean(), z)
            n = surface_normals(G, c)
            P, N = sheet(G, 0.005, crease=50, center=c, back=guard.get("back", True))
            self.add("helmet_guard", mat, P, N, ao=0.8)
            if guard.get("trim"):
                m, w, h = guard["trim"]
                for path, inward, nn, closed in edge_path(G, n, "lbr"):
                    self.add("helmet_guard_trim", m, *rim(path, inward, nn, w, h, closed=closed), ao=0.8)
        return lambda az, v: (surf(np.array(D(az)), v), normal(np.array(D(az)), v))

    def horn(self, points, r, mat="Ivory", sides=9, steps=10, socket=None, rings=0, dark=0.72, name="horn", squash=1.0):
        """Horn, tusk or claw along a curve. socket: (material, length, factor) of a metal collar; rings: ridges of a ram's horn."""
        t = np.linspace(0, 1, steps)
        c = spline(np.array(points, float), t)
        w = r * np.interp(t, [0, 0.25, 0.7, 0.9, 1], [1.0, 0.94, 0.52, 0.22, 0.03]) * (1 + 0.10 * np.sin(t * rings * 2 * np.pi) if rings else 1)
        P, N = sweep(c, round_profile(sides), scale=np.stack([w, w * squash], 1), crease=80)
        d = np.linalg.norm(P[..., None, :] - c, axis=-1).argmin(-1) / (steps - 1)
        self.add(name, mat, P, N, col=np.repeat((dark + (1 - dark) * smoothstep(0.0, 0.45, d))[..., None], 3, -1), ao=0.6)
        if socket:
            m, ln, grow = socket
            d0 = unit(c[1] - c[0])
            x = unit(np.cross(d0, v3(0, 0, 1) if abs(d0[2]) < 0.9 else v3(1, 0, 0)))
            y = np.cross(d0, x)
            a = np.linspace(0, 2 * np.pi, 15, endpoint=False)
            G = np.array([c[0] + d0 * ln * v + (x * np.cos(a)[:, None] + y * np.sin(a)[:, None]) * r * grow * k for k, v in ((1.06, -0.9), (1.18, -0.05), (1.18, 0.25), (1.06, 0.33), (1.06, 0.70), (1.16, 0.78), (1.16, 1.0), (0.85, 1.08))])
            P = outward(grid_tris(G, wrap_u=True), c[0])
            self.add(name + "_socket", m, P, corner_normals(P, 40), ao=0.8)

    def hood(self, mat="Cloak", radii=(0.128, 0.128, 0.130), center=(0, 0.915, -0.024), face_=(0.080, 0.112, 0.060), face_c=(0, 0.888, 0.100), peak=(0, 1.03, -0.13), peak_r=0.03, thick=0.007, drop=0.735, tris=2300, trim=None):
        """Raised hood. face_, face_c: the opening; peak: where the cloth runs out behind; drop: height where it ends inside the cowl. trim: (material, radius)."""
        c = v3(*center)

        def shape(p, grow=0.0):
            d = ball(p, c, np.array(radii) + grow)
            d = join(d, bone(p, c + v3(0, 0.03, -0.03), peak, 0.085 + grow, peak_r + grow), 0.05)
            return join(d, bone(p, (0, 0.86, -0.030), (0, drop, -0.030), 0.108 + grow, 0.115 + grow), 0.04)

        def f(p):
            d = np.maximum(shape(p), -shape(p, -thick))
            hole = ball(p, face_c, face_)
            hole = join(hole, bone(p, v3(*face_c), v3(*face_c) + v3(0, 0, 0.12), min(face_[:2]) * 0.98), 0.02)
            d = carve(d, hole, 0.004)
            return np.maximum(d, drop - p[..., 1])

        P, N = field_mesh(f, (-0.17, drop - 0.01, -0.22), (0.17, 1.10, 0.15), 0.0042, tris)
        self.add("hood", mat, P, N, region="neck", ao=0.9)
        if trim:
            a = np.linspace(0, 2 * np.pi, 40, endpoint=False)
            way = np.stack([np.sin(a) * face_[0], np.cos(a) * face_[1], 0 * a], 1) * 0.985
            o = v3(*face_c) + way
            # The border follows the edge of the opening: the last point of the hood along +z.
            zs = np.linspace(-0.05, 0.14, 96)
            z = np.array([max([q for q in zs if shape(np.array([[x, y, q]]))[0] < 0] or [0.05]) for x, y, _ in o])
            path = np.stack([o[:, 0], o[:, 1], z], 1)
            whole = path[:, 1].min() > drop + 0.012
            if not whole:  # the opening runs out below: start and end there
                path = np.roll(path, -20, 0)
                path = path[path[:, 1] > drop + 0.012]
            self.add("hood_trim", trim[0], *sweep(path, round_profile(6) * trim[1], unit(path - c), closed=whole, crease=70), region="neck")

    def gem(self, name, mat, az, y, w, h, depth, setting="Gold", off=0.004, setting_w=0.006):
        """Faceted stone on the brow."""
        p, n = self.ring(np.array([y]), np.array([D(az)]), off)
        k = self.s
        self.F.gem(name, "head", mat, self.place(p[0]), n[0], v3(0, 1, 0), w * k, h * k, depth * k, setting, setting_w * k)
