"""Goblins: narrow head after the drawn face, long ears with a pink hollow, caps, stitches and patches.

    H = goblin_head(F, OUTLINE, scale=1.0, nose=[...])
    drawn_face(H, "goblin_raider_face.png", "faces_goblin_raider.png", marks=(204, 358, 474), outline=OUTLINE, rose=0)
    goblin_ears(H, length=0.150, half=0.036)

The head has the space of parts_woman.py: pupils at 0.879, chin at 0.776.
"""
from PIL import Image

from parts_woman import lady
from surfaces import *  # noqa: F401,F403

UP = v3(0, 1, 0)


def goblin_head(F, outline, scale=1.0, nose=None, **changes):
    """nose: [((y, z), radius)] from the root to the tip of a long nose instead of the small one, with nostrils beside its foot."""
    k = lady(outline, **{"width": 0.84, "ear": 0, "socket": 1.1, "lips": 0.9, "neck": (0.040, 0.034), **changes})
    if nose:
        way, r = [v3(0, *q[0]) for q in nose], [q[1] for q in nose]
        face_, (calm, share) = k["field"], k["soft"]
        foot = v3(0, 0.846, 0.088)

        def beak(q):
            p = mirror(q)
            d = join(chain(p, way, r, 0.006), ball(p, foot, (0.0125, 0.0150, 0.0230)), 0.010)
            return join(d, ball(p, foot + v3(0.0130, -0.003, 0.002), (0.0070, 0.0070, 0.0095)), 0.006)
        k["field"] = lambda q: join(face_(q), beak(q), 0.009)
        k["soft"] = (lambda q: join(calm(q), beak(q), 0.009), share)
    return F.head(scale=scale, **k)


def tone_skin(path, by):
    """Multiplies the green skin in a painted face, and nothing else, by three factors (linear in the picture's values)."""
    im = np.asarray(Image.open(path).convert("RGB"), float)
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    k = np.clip((g / np.maximum(r, 1) - 0.86) / 0.08, 0, 1) * np.clip((g / np.maximum(b, 1) - 1.15) / 0.25, 0, 1)
    Image.fromarray(np.clip(im * (1 + (np.array(by) - 1) * k[..., None]), 0, 255).astype(np.uint8)).save(path, optimize=True)


def goblin_ears(H, length=0.150, half=0.036, way=(0.95, 0.24, -0.34), root=(0.074, 0.868, -0.014), curl=0.0, inner="EarIn", name="ear"):
    """Long ears that stand out sideways. curl: metres by which the tip bends up. inner: material of the hollow."""
    k = np.linspace(0, 1, 13)
    h = np.interp(k, [0, 0.10, 0.28, 0.45, 0.65, 0.85, 1], [0.62, 0.92, 1.0, 0.82, 0.50, 0.22, 0.012]) * half
    u = np.linspace(-1, 1, 9)
    for s in (1, -1):
        axis = unit(np.array(way, float) * [s, 1, 1])
        ahead = unit(v3(0.10 * s, 0.05, 1.0) - axis * (v3(0.10 * s, 0.05, 1.0) @ axis))
        up = np.cross(ahead, axis) * s
        line = np.array(root, float) * [s, 1, 1] + axis * (length * k)[:, None] + up * (curl * k ** 2.2 - half * 0.10 * np.sin(np.pi * k))[:, None]
        cup = half * 0.62 * (1 - 0.72 * k)
        G = line[:, None] + up * (u[None] * h[:, None])[..., None] - ahead * ((1 - np.abs(u[None]) ** 2.4) * cup[:, None])[..., None]
        P, N = sheet(G, 0.0070, center=G.mean((0, 1)) - ahead * 0.06, crease=75)
        H.add(name, H.skin, P, N, np.full(P.shape[:2] + (2,), 0.004), ao=0.6)
        w = np.linspace(-0.76, 0.78, 7)
        K = (k > 0.02) & (k < 0.93)
        Q = line[K][:, None] + up * (w[None] * h[K][:, None])[..., None] - ahead * ((1 - np.abs(w[None]) ** 2.4) * cup[K][:, None])[..., None] + ahead * 0.0016
        P = grid_tris(Q)
        P = facing(P, np.broadcast_to(ahead, P.shape))
        d = np.abs(((P - line[0]) @ axis) / length)
        H.add(name + "_in", inner, P, corner_normals(P, 80), None, (0.68 + 0.36 * np.clip(d, 0, 1))[..., None] * np.ones(3), ao=0.5)


def on_cap(H, f, az, y, off=0.0, z=-0.02):
    """Point and normal on a cap's field f, in the head's space. az: degrees from the front to the left, y: height."""
    a = D(az)
    p, n = reach(f, v3(0, y, z)[None], v3(math.sin(a), 0, math.cos(a))[None])
    return p[0] + n[0] * off, n[0]


def stitch(H, a, b, n, r=0.0028, h=0.0050, mat="Beige", name="stitch"):
    """Thick thread from a to b (head's space) that stands off the cloth."""
    a, b, n = (np.asarray(q, float) for q in (a, b, n))
    way = spline(np.array([a - n * 0.003, a + n * h * 0.8 + (b - a) * 0.14, (a + b) / 2 + n * h, b + n * h * 0.8 - (b - a) * 0.14, b - n * 0.003]), np.linspace(0, 1, 8))
    H.add(name, mat, *sweep(way, round_profile(6) * r, n, crease=80), ao=0.4)


def patch(H, f, corners, mat="Cloth", lift=0.0045, nu=6, nv=5, name="patch"):
    """Square of cloth sewn onto a cap. corners: (azimuth, height) upper left, upper right, lower right, lower left."""
    c = np.array(corners, float)
    G = np.array([[on_cap(H, f, *((c[0] * (1 - i) + c[1] * i) * (1 - j) + (c[3] * (1 - i) + c[2] * i) * j), lift)[0] for i in np.linspace(0, 1, nu)] for j in np.linspace(0, 1, nv)])
    P, N = sheet(G, 0.0060, center=G.mean((0, 1)) * [0.3, 1, 0.3], crease=50)
    H.add(name, mat, P, N, ao=0.4)


def lacing(F, low, high, r, mat="Beige", count=6, span=(0.16, 0.86), out=(-0.1, 0, -1), squash=0.92, w=0.0125, region="chest", dark="Dark"):
    """Short cross threads over the seam of a quiver (parts_bow.quiver with the same low, high, r and out)."""
    a, b = np.asarray(low, float), np.asarray(high, float)
    d, L = unit(b - a), np.linalg.norm(b - a)
    n = unit(np.asarray(out, float) - d * (np.asarray(out, float) @ d))
    x = np.cross(d, n)
    foot = lambda v, q, h: a + d * v * L + (n * math.cos(q) * squash + x * math.sin(q)) * (r[0] + (r[1] - r[0]) * v + h)
    seam = np.array([foot(v, 0, 0.0002) for v in np.linspace(0.06, 0.94, 6)])
    F.add("lace_seam", region, dark, *sweep(seam, half_round(0.0030, 0.0016, 3), n, crease=80), ao=0.3)
    for v in np.linspace(*span, count):
        k = w / r[1]
        path = np.array([foot(v, q, h) for q, h in ((-k, -0.002), (-k * 0.85, 0.0030), (0, 0.0042), (k * 0.85, 0.0030), (k, -0.002))])
        F.add("lace", region, mat, *sweep(path, round_profile(6) * 0.0030, n, crease=80), ao=0.3)
