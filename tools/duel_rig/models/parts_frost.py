"""What the frost lancer wears: breastplate and apron of overlapping plates with cords at the sides, a wrapped scarf, a snowflake,
a high ponytail in a metal ring with lightning in the hair, a spear with a head of ice."""
from PIL import Image, ImageDraw

from surfaces import *  # noqa: F401,F403


def lames(F, name, on, rows, half, mat="Steel", region="torso", lip=0.0065, nu=11, center=(0, 0.6, 0), thick=0.005):
    """Plates one below the other, each laid over the next. on(degrees, height, off) -> points; rows: heights of the seams from the
    top to the bottom; half: half width in degrees at the top and at the bottom."""
    n = len(rows) - 1
    for i in reversed(range(n)):
        y1, y0 = rows[i] + 0.004, rows[i + 1]
        G = []
        for v, off in ((0.0, 0.0030), (0.45, 0.0072), (0.86, 0.0118), (1.0, 0.0122)):
            y = y1 + (y0 - y1) * v
            w = np.interp((i + v) / n, [0, 1], half)
            q = np.linspace(-w, w, nu)
            G.append(on(q, np.full(nu, y), off))
        F.plate(name, region, np.array(G), mat, center, thick, trim=(mat, "lbr", lip, 0.0030), crease=55)


def lacing(F, a, b, na, nb, count, r=0.0033, mat="Leather", region="torso", name="lacing", side=None):
    """Cord that crosses from one edge to the other: a, b are two lines of the same length from top to bottom (functions of 0..1),
    na, nb the directions away from the body there."""
    for i in range(count):
        t0, t1 = (i + 0.12) / count, (i + 0.88) / count
        for p, q, n, up in ((a(t0), b(t1), na, 0.0016), (b(t0), a(t1), nb, 0.0052)):
            m = (p + q) / 2 + n * (0.0045 + up)
            F.add(name, region, mat, *sweep(np.array([p + n * 0.001, m, q + n * 0.001]), round_profile(5) * r, n, crease=80), ao=0.6, side=side)


def snowflake(F, c, n, up, r, mat="Silver", region="capelet", name="snowflake", depth=0.10, wide=0.095, twigs=((0.40, 0.30), (0.66, 0.26)), **k):
    """Six-armed crystal with two pairs of twigs on every arm; each beam has a ridge like a cut stone."""
    n = unit(n)
    up = unit(np.asarray(up, float) - n * (np.asarray(up, float) @ n))
    out = []

    def beam(p, d, ln, w, h):
        s = np.cross(n, d)
        a, e = p - d * w * 0.5, p + d * ln
        m0, m1 = p + d * ln * 0.10, p + d * ln * 0.74
        ridge = [p + n * h, m1 + n * h]
        left, right = [m0 + s * w, m1 + s * w * 0.95], [m0 - s * w, m1 - s * w * 0.95]
        for side in (left, right):
            low = [q - n * h * 0.9 for q in side]
            out.extend([[a, side[0], ridge[0]], [ridge[0], side[0], side[1]], [ridge[0], side[1], ridge[1]], [ridge[1], side[1], e],
                        [side[0], low[0], low[1]], [side[0], low[1], side[1]], [side[1], low[1], e - n * h * 0.9], [side[1], e - n * h * 0.9, e]])

    for i in range(6):
        d = rot(n, 60 * i) @ up
        beam(d * 0, d, r, r * wide, r * depth)
        for t, ln in twigs:
            for q in (1, -1):
                beam(d * r * t, rot(n, 52 * q) @ d, r * ln, r * wide * 0.72, r * depth * 0.78)
    P = np.array(out) + np.asarray(c, float)
    mid = P.mean(1)
    flat = np.broadcast_to(n, P.shape).copy()
    # Side walls look away from their beam: turn by the drawn face only where it is not a wall.
    f = unit(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]))
    wall = np.abs(f @ n) < 0.2
    P = np.where((~wall)[:, None, None], facing(P, flat), P)
    W = P[wall]
    P = np.concatenate([P[~wall], W, W[:, ::-1]])
    F.add(name, region, mat, P, corner_normals(P, 8), **k)
    ring = np.array([c + (rot(n, 60 * i + 30) @ up) * r * 0.20 + n * r * depth * 0.6 for i in range(6)])
    B = np.array([[ring[i], ring[(i + 1) % 6], c + n * r * depth * 1.9] for i in range(6)])
    B = facing(B, np.broadcast_to(n, B.shape))
    F.add(name + "_heart", region, mat, B, corner_normals(B, 8), **k)
    return mid


def long_crystal(F, c, d, ln, w, mat="Silver", region="head", name="ear_drop", low=0.55, sides=4, turn=45, **k):
    """Pointed at both ends, widest a little above the middle; c: its upper point, d: the way it hangs."""
    d = unit(d)
    x = unit(np.cross(d, v3(0, 0, 1)))
    z = np.cross(x, d)
    a = np.radians(turn) + np.linspace(0, 2 * np.pi, sides, endpoint=False)
    R = c + d * ln * (1 - low) + (x * np.cos(a)[:, None] + z * np.sin(a)[:, None]) * w
    P = np.array([[e, R[i], R[(i + 1) % sides]] for e in (np.asarray(c, float), c + d * ln) for i in range(sides)])
    P = facing(P, (P.mean(1) - (c + d * ln * (1 - low)))[:, None] * np.ones((1, 3, 1)))  # every facet on its own: `outward` only turns all of them
    F.add(name, region, mat, P, corner_normals(P, 8), **k)


BOLT = [(0.52, 0.0), (-0.60, 0.56), (-0.12, 0.52), (-0.50, 1.0), (0.66, 0.40), (0.14, 0.45)]


def lightning(path, bolts, colour="#efe0dc", strips=8):
    """Draws pale bolts into columns of a hair picture. bolts: (column, height of the upper point, of the lower one, width, 1 or -1)."""
    img = Image.open(path).convert("RGB")
    k = 4
    W, H = img.width // strips, img.height
    mask = Image.new("L", (img.width * k, H * k), 0)
    d = ImageDraw.Draw(mask)
    for col, v0, v1, w, s in bolts:
        d.polygon([((col + 0.5 + x * s * w * 0.46) * W * k, (v0 + (v1 - v0) * y) * H * k) for x, y in BOLT], fill=255)
    mask = mask.resize(img.size, Image.LANCZOS)
    pale = Image.new("RGB", img.size, colour)
    # A little of the shading of the hair stays in the bolt.
    grey = np.asarray(img.convert("L"), float)[..., None]
    shade = np.clip(0.86 + 0.14 * grey / max(grey.mean(), 1), 0.8, 1.05)
    pale = Image.fromarray(np.clip(np.asarray(pale, float) * shade, 0, 255).astype(np.uint8))
    img.paste(pale, (0, 0), mask)
    img.save(path, optimize=True)


def comb(M, root, end, w, lift=0.012, bow=0.0, flat=0.80, strip=0, root_w=0.36, steps=11, **k):
    """A strand combed close over the skull from the hair line, root: (azimuth, elevation, height), up to a point `end` of the head's
    space. flat: how much the crown is pressed down under it."""
    C = v3(0, 0.915, -0.018)
    a = M.H.point(*root)
    u, v = unit(a - C), unit(np.asarray(end, float) - C)
    ang = math.acos(float(np.clip(u @ v, -1, 1)))
    side = unit(np.cross(u, v))
    side = side if side[2] > 0 else -side
    pts = []
    for t in np.linspace(0, 1, 9):
        d = (u * math.sin((1 - t) * ang) + v * math.sin(t * ang)) / math.sin(ang)
        q = M.H.point(math.degrees(math.atan2(d[0], d[2])), math.degrees(math.asin(np.clip(d[1], -1, 1))), root[2] * (1 - t) + lift * math.sin(math.pi * t) ** 0.6)
        q = v3(q[0], q[1] if q[1] < 0.93 else 0.93 + (q[1] - 0.93) * flat, q[2]) + side * bow * math.sin(math.pi * t)
        pts.append(q * (1 - t ** 6) + np.asarray(end, float) * t ** 6)
    M.raw(pts, w, w * 0.60, strip=strip, steps=steps, root=root_w, **{**dict(sides=5, belly=0.50, point=5.0), **k})


def tail(M, middle, strands, chain, fall, ref=(0, 0, 0), **k):
    """Strands of a tail: (half width, column, points). Each shows its broad side away from the middle line of the tail."""
    line = even(np.asarray(middle, float), np.linspace(0, 1, 60))
    for w, strip, way in strands:
        steps = 11 + len(way) // 2
        p = even(np.asarray(way, float), np.linspace(0, 1, steps) ** 0.88)
        near = line[((p[:, None] - line[None]) ** 2).sum(-1).argmin(1)]
        n = unit(p - near + np.asarray(ref, float))
        for _ in range(3):
            n[1:-1] = unit(n[:-2] + n[1:-1] * 2 + n[2:])
        M.raw(way, w, w * 0.66, chain, strip=strip, steps=steps, fall=fall, normals=n, **{**dict(sides=6, root=0.50, belly=0.42, point=1.6), **k})


def arm_plates(F, s, rows, arc=(-112, 112), mat="Steel", under="Blue", trim=0.0085, region="lame", nu=15, rivet="Silver", name="arm_plate"):
    """Plates one under the other round the upper arm, each with a strip of cloth under its lower edge. rows: (from, to: metres down
    the arm, radius there, radius here), the lowest first."""
    t = TAG[s]
    sh, el = F.j("uarm_" + t), F.j("farm_" + t)
    ua = unit(el - sh)
    out = unit(v3(s, 0, 0) - ua * ua[0] * s)
    fwd = np.cross(ua, out)
    fwd = fwd if fwd[2] > 0 else -fwd
    f = np.radians(np.linspace(arc[0], arc[1], nu))
    ring = lambda d, r: sh + ua * d + out * 0.006 + (out * np.cos(f)[:, None] + fwd * np.sin(f)[:, None]) * r
    for d0, d1, r0, r1 in rows:
        F.plate("arm_cloth", region, np.array([ring(d1 - 0.012, r1 - 0.006), ring(d1 + 0.0085, r1 - 0.002)]), under, sh, 0.004, side=t)
        G = np.array([ring(d0, r0), ring(d0 * 0.5 + d1 * 0.5, r0 * 0.4 + r1 * 0.6 + 0.002), ring(d1, r1)])
        F.plate(name, region, G, mat, sh, 0.006, trim=(mat, "lbr", trim, 0.0036), rivets=[(0.17, 0.60, 0.0052), (0.83, 0.60, 0.0052)], rivet_mat=rivet, back=True, side=t)


def tail_ring(H, c, axis, r, h, mat="Silver", thick=0.007, count=22, squash=1.0, name="tail_ring", region="head"):
    """Smooth metal band round the root of a ponytail."""
    axis = unit(axis)
    x = unit(np.cross(axis, v3(0, 0, 1)))
    z = np.cross(x, axis)
    a = np.linspace(0, 2 * np.pi, count, endpoint=False)
    o = x * np.cos(a)[:, None] + z * np.sin(a)[:, None] * squash
    path = c + o * r
    prof = np.array([(-h / 2, -thick), (-h / 2, 0.0), (-h * 0.40, thick * 0.5), (0, thick * 0.72), (h * 0.40, thick * 0.5), (h / 2, 0.0), (h / 2, -thick)])
    H.add(name, mat, *sweep(path, prof, unit(o), closed=True, crease=40), region=region, ao=0.6)


def ice_head(F, y0, y1, w, mat="Ice", squash=0.62):
    """Long cut crystal: a slender point above a broad belly, with a small kite of its own on each side."""
    h = y1 - y0
    F.lathe("ice", mat, [(w * 0.34, y0), (w * 0.62, y0 + h * 0.12), (w, y0 + h * 0.34), (w * 0.62, y0 + h * 0.62), (0.0004, y1)], 6, squash=squash, crease=6)
    b = F.bones["weapon"][1]
    for q in (1, -1):
        x = b[:, 0] * q
        o = squash * w
        pts = [F.wp((q * (o * 1.02 + e), y0 + h * v, z * w)) for v, z, e in ((0.66, 0, -0.006), (0.34, 0.56, -0.002), (0.10, 0, -0.008), (0.34, -0.56, -0.002))]
        m = F.wp((q * (o + 0.007), y0 + h * 0.38, 0))
        P = np.array([[m, pts[i], pts[(i + 1) % 4]] for i in range(4)])
        P = facing(P, np.broadcast_to(x, P.shape))
        F.add("ice_facet", "weapon", mat, P, corner_normals(P, 5))
