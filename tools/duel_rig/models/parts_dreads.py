"""Dreadlocks: thick round ropes of hair with a pointed end, tied with bands.

    D_ = Dreads(H, strips=8)
    D_.lock([(x, height, forward), ...], w=1.7, strip=0)                    # centimetres of the head's space, read off the drawn face
    D_.body([(x, height, forward), ...], w=0.034, strip=1, ties=(0.45,))    # metres of the model, read off the drawn sheet
    D_.done()

ties: shares of the length where a band sits. chain: name of a hanging chain ("hair0"), swing and start say how much of it moves the lock.
"""
from PIL import Image, ImageDraw

from parts_curls import curl
from surfaces import *  # noqa: F401,F403


class Dreads:
    def __init__(self, H, strips=8, mat="Hair", band="Fleece", center=None):
        self.H, self.strips, self.mat, self.band = H, strips, mat, band
        self.center = H.place(v3(0, 0.90, -0.02)) if center is None else v3(*center)
        self.items = {}
        self.wave = 0.0  # metres by which the locks of body() wind from side to side

    def lock(self, way, w, both=False, **k):
        for s in (1, -1) if both else (1,):
            self.body([self.H.place(v3(q[0] * s, q[1], q[2]) * 0.01) for q in way], w * 0.01 * self.H.s, **k)

    def body(self, way, w, strip=0, h=0.86, ties=(), chain=None, swing=0.9, start=0.15, both=False, shift=0, normals=None, root=0.62, belly=0.55, point=2.6, steps=12, sides=6, band=(0.023, 1.14), center=None, squeeze=0.80):
        for s in (1, -1) if both else (1,):
            p = np.array(way, float) * [s, 1, 1]
            if self.wave:
                p = even(p, np.linspace(0, 1, 15))
                q = np.linspace(0, 1, 15)
                p[:, 0] += self.wave * np.sin(2 * np.pi * (1.25 * q + 0.23 * strip)) * np.clip(q * 3, 0, 1)
            c = self.center if center is None else v3(*center)
            n = None if normals is None else unit(v3(*normals) * [s, 1, 1])
            P, N, uv, t = curl(p, w, w * h, center=c, normals=n, strip=(strip + (shift if s < 0 else 0)) % self.strips, strips=self.strips, steps=steps, sides=sides, root=root, belly=belly, point=point, flat=0.75)
            line = even(p, np.linspace(0, 1, 81))
            for q in ties:  # the band squeezes the rope
                d = np.linalg.norm(P - line[int(round(q * 80))], axis=-1)
                i = np.linalg.norm(P[..., None, :] - line, axis=-1).argmin(-1)
                f = (1 - squeeze) * np.exp(-(((i / 80 - q) * np.linalg.norm(np.diff(line, axis=0), axis=1).sum()) / 0.020) ** 2)
                P = P + (line[i] - P) * f[..., None]
            self.items.setdefault((chain, swing, start), []).append((P, N, uv, t))
            for q in ties:
                self.tie(line, q, w * np.interp(q, [0, belly, 1], [root, 1, 0.45]), h, c, n, chain, swing * float(smoothstep(start, 0.9, q)), band)

    def tie(self, line, q, r, h, center, normals, chain, share, band):
        i = int(round(q * 80))
        c, d = line[i], unit(line[min(i + 2, 80)] - line[max(i - 2, 0)])
        n = unit(c - center) if normals is None else np.asarray(normals)
        n = unit(n - d * (n @ d))
        b = np.cross(d, n)
        a = np.linspace(0, 2 * np.pi, 12, endpoint=False)
        L, grow = band
        rows = [(0.62, -1.0), (1.0, -0.96), (1.06, -0.62), (1.02, -0.20), (0.93, 0.0), (1.02, 0.20), (1.06, 0.62), (1.0, 0.96), (0.62, 1.0)]
        G = np.array([c + d * v * L * 0.62 + (b * np.cos(a)[:, None] + n * np.sin(a)[:, None] * h) * r * grow * k for k, v in rows])
        P = outward(grid_tris(G, wrap_u=True), c)
        self.H.F.add("tie", "dyn:" + chain if chain else "head", self.band, P, corner_normals(P, 50), ao=0.6, **({"share": np.full(P.shape[:2], share)} if chain else {}))

    def done(self, name="hair", hide=True, ao=0.9, inner=-0.004):
        for (chain, swing, start), items in self.items.items():
            P, N, uv, t = (np.concatenate([q[i] for q in items]) for i in range(4))
            if hide:
                keep = self.H.field(self.H.local(P.mean(1))) > inner
                P, N, uv, t = P[keep], N[keep], uv[keep], t[keep]
            k = {"share": swing * smoothstep(start, 0.9, t)} if chain else {}
            self.H.F.add(name, "dyn:" + chain if chain else "head", self.mat, P, N, uv, ao=ao, **k)
        self.items = {}


def stamp(F, name, column, columns, picture, outline, colour, fine=4):
    """Paints a mark on one lock that has a column of the hair picture for itself. outline: (x, y) in metres of the model, as one sees it
    from the front; every point goes to the spot of the lock in front of it."""
    P, uv = (np.concatenate([np.asarray(p[k], float) for p in F.M.parts if p["name"] == name and p["uv"] is not None]) for k in ("P", "uv"))
    on = (uv[..., 0].mean(1) * columns // 1 == column) & (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])[:, 2] > 0)
    P, uv = P[on], uv[on]
    a, b = np.meshgrid(np.linspace(0, 1, 24), np.linspace(0, 1, 24))
    w = np.stack([a, b, 1 - a - b], -1)[a + b <= 1]
    P, uv = (np.einsum("kj,tjc->tkc", w, q).reshape(-1, q.shape[-1]) for q in (P, uv))
    line = np.array([*outline, outline[0]], float)
    line = np.concatenate([p + (q - p) * np.linspace(0, 1, 12, endpoint=False)[:, None] for p, q in zip(line[:-1], line[1:])])
    spot = uv[[np.linalg.norm(P[:, :2] - q, axis=1).argmin() for q in line]]
    path = F.picture(picture)
    im = Image.open(path).convert("RGB")
    big = im.resize((im.width * fine, im.height * fine), Image.LANCZOS)
    ImageDraw.Draw(big).polygon([(u * big.width, v * big.height) for u, v in spot], fill=colour)
    big.resize(im.size, Image.LANCZOS).save(path, optimize=True)
