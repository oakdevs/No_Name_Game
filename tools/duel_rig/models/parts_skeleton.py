"""Bones for skeleton fighters: skull with jaw, the four drawn faces on it, rib cage with breastbone and collar bones, spine,
knee, shin; hands and single bones are in parts_bones.py. The drawn skeletons wear a black suit, so every bone lies on a dark body: whatever
bends keeps its bones, nothing floats and nothing is pulled long.

    SKULL = {...}                                     # changes to BONES, see there
    H = F.head(field=skull(SKULL), shape={"ear": 0}, scale=1.03)
    skull_faces(H, "rattlebones_face.png", "faces_skeleton.png", marks=(196, 354, 493), outline=((0.776, 0.018), ...), body=skull(SKULL, filled=True),
                side=dict(sheet="side_skeleton.png", ...))
    skull_mesh(H, 4000, hide=...)
    rib_cage(F, ...); spine(F, ...); knee(F, s); shin(F, s); gloved_bones(F, s)
"""
import os

import face
from face_drawn import CHIN, EYE, gaussian, pick
from parts_head import AXIS_Z
from parts_bones import bone_rod
from PIL import Image, ImageDraw
from surfaces import *  # noqa: F401,F403

# ---------------------------------------------------------------- skull

BONES = {
    "width": 1.0,    # all of it
    "brow": 1.0,     # ridge above the sockets
    "cheek": 1.0,    # how far the cheekbones stand out
    "jaw": 1.0,      # width of the lower jaw
    "socket": 1.0,   # depth of the eyes
    "forehead": 0.0,  # metres further back
}


def skull(shape=None, filled=False):
    """Field of a skull in the head's space. The black gap between the upper jaw and the branch of the lower one is a real hollow.
    filled: the same without hollows, the body the picture is wrapped round."""
    a = {**BONES, **(shape or {})}
    W, C, J = a["width"], a["cheek"], a["jaw"]
    turn = rot((0, 1, 0), 36)

    def f(q):
        p = mirror(q) / v3(W, 1, 1)
        d = ball(p, (0, 0.928, -0.014 - a["forehead"]), (0.0735, 0.080, 0.098))
        d = join(d, ball(p, (0, 0.898, 0.030), (0.066, 0.030, 0.056)), 0.020)
        # Upper jaw with the bed of the teeth.
        d = join(d, box(p, (0, 0.846, 0.044), (0.031, 0.034, 0.040), 0.018), 0.018)
        d = join(d, ball(p, (0, 0.822, 0.050), (0.0375, 0.020, 0.0375)), 0.006)
        # Bridge of the nose, cheekbones and the arch that runs back to the ear.
        d = join(d, bone(p, (0, 0.888, 0.080), (0, 0.868, 0.088), 0.0095, 0.0085), 0.010)
        d = join(d, chain(p, [v3(0.024, 0.858, 0.074), v3(0.050 * C, 0.857, 0.056), v3(0.0655 * C, 0.8625, 0.034), v3(0.0660 * C, 0.868, -0.014)], [0.0115, 0.0110, 0.0088, 0.0055], 0.004), 0.010)
        # Edge of the socket at the temple.
        d = join(d, bone(p, (0.0635, 0.893, 0.028), (0.0655 * C, 0.866, 0.032), 0.0065, 0.0070), 0.008)
        eye = ball((p - v3(0.0395, 0.8805, 0.070)) @ turn, (0, 0, 0), (0.0290, 0.0165, 0.0215 * a["socket"]))
        d = join(d, ball(p, (0.0390, 0.8800, 0.048), (0.0275, 0.0210, 0.0320)), 0.004) if filled else carve(d, eye, 0.004)
        b = a["brow"]
        d = join(d, chain(p, [v3(0.004, 0.8895, 0.0865), v3(0.026, 0.8990, 0.0830), v3(0.050, 0.9080, 0.0650), v3(0.0665, 0.8990, 0.0330)], [0.0085 * b, 0.0095 * b, 0.0088 * b, 0.0065 * b], 0.004), 0.006)
        d = d if filled else carve(d, ball(p, (0.0045, 0.8525, 0.094), (0.0090, 0.0125, 0.0150)), 0.003)
        # Lower jaw: chin, body, and the branch that rises to the ear behind the hollow of the cheek.
        d = join(d, ball(p, (0, 0.834, 0.022), (0.0500 * J, 0.050, 0.052)), 0.008) if filled else carve(d, ball(p, (0.0470, 0.833, 0.030), (0.0110, 0.021, 0.021)), 0.004)
        low = chain(p, [v3(0, 0.7920, 0.0745), v3(0.0180, 0.7905, 0.0720), v3(0.0375 * J, 0.8035, 0.0400), v3(0.0425 * J, 0.8110, 0.0120)], [0.0150, 0.0145, 0.0120, 0.0095], 0.004)
        low = join(low, box(p, (0, 0.8030, 0.060), (0.0335 * J, 0.0100, 0.0250), 0.009), 0.008)
        low = join(low, chain(p, [v3(0.0425 * J, 0.8110, 0.0120), v3(0.0480 * J, 0.8350, 0.0120), v3(0.0520 * J, 0.8600, 0.0040)], [0.0095, 0.0075, 0.0060], 0.004), 0.006)
        low = join(low, ball(p, (0, 0.8110, 0.0500), (0.0350 * J, 0.0150, 0.0350)), 0.006)  # bed of the lower teeth
        return join(d, low, 0.003) * min(W, 1.0)
    return f


def _cast(f, y, across, way):
    """Third coordinate of a filled shape seen straight from ahead (way 2) or from its left (way 0), and where nothing is hit."""
    y, across = np.broadcast_arrays(np.asarray(y, float), np.asarray(across, float))
    put = lambda t: np.stack([across, y, t] if way == 2 else [t, y, across], -1)
    end = -0.060 if way == 2 else 0.0
    t = np.linspace(0.125, end, 70)
    hit, found = np.full(y.shape, np.nan), np.zeros(y.shape, bool)
    for hi, lo in zip(t[:-1], t[1:]):
        new = (f(put(np.full(y.shape, lo))) < 0) & ~found
        hit[new] = lo
        found |= new
    x, z = np.where(found, hit, end), np.where(found, hit + t[0] - t[1], end)
    for _ in range(8):
        m = (x + z) / 2
        q = f(put(m)) < 0
        x, z = np.where(q & found, m, x), np.where(q | ~found, z, m)
    return x, ~found


# Layout of one face in the picture: the skull from ahead on the left, from its left side on the right, both to the same scale.
_FX, _SZ, _GAP, _Y = 0.084, (-0.048, 0.106), 0.006, (0.764, 1.004)
_WIDE = 2 * _FX + _GAP + _SZ[1] - _SZ[0]
SEAM = ((0.770, 25), (0.790, 23), (0.838, 23), (0.858, 62), (0.868, 66), (0.900, 66), (0.925, 56), (0.980, 46))  # degrees from ahead where the side view takes over, by height


def _turned(p, seam):
    """How many degrees a spot lies beyond the seam between front and side view."""
    return np.degrees(np.arctan2(np.abs(p[..., 0]), p[..., 2] - AXIS_Z)) - np.interp(p[..., 1], *np.array(seam, float).T)


def skull_faces(H, path, sheet, marks, outline, body, side, squeeze=None, wide=None, seam=SEAM, soft=5, flat=0.35, gain=1.0, warm=1.0, crisp=0.45, width=1024, hood=None, top=None):
    """The four drawn skulls on the head. Unlike face_drawn.drawn_face everything is taken over: bone, sockets, teeth, gaps.
    The head shows the drawing from ahead and the drawn side view as they are, without any warping; near the seam both pictures
    carry the same mixture of the two, so it is not seen.

    body: skull(.., filled=True) of the same shape. marks: pixel column of the middle, rows of the pupils and of the chin in the
    first head. outline: (height, half width) of what is drawn as skull; beyond it the edge goes on. side: dict(sheet, eye=(row),
    chin=(row), zero=(column of the foremost brow, its distance ahead), back=((height, z), ...), front=((height, z), ...),
    teeth=(where the row of teeth ends on the model, where in the drawing),
    dark=(from here back, to here) the jaw lies in the dark, behind the cheek guard of a helmet).
    seam: see SEAM; soft: degrees of mixture on either side. squeeze: {"hurt": (height, chin)}: an open jaw that is drawn longer
    than the skull is pressed together below that height, its drawn chin being at the second one. wide: {"hurt": degrees}:
    an open mouth reaches that much further round. hood: from this height upwards
    the drawing lies in the shadow of a hood and plain bone takes over. top: nothing is taken from above this height, where a
    helmet is drawn. flat: how much drawn light and shade is taken out."""
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "drawn")
    img = np.asarray(Image.open(os.path.join(here, sheet)).convert("RGB"), float) / 255
    cell = img.shape[1] // 4
    cx, ey, cy = marks
    s = (EYE - CHIN) / (cy - ey)
    H.seam = seam
    h = int(round((_Y[1] - _Y[0]) / _WIDE * width))
    yy, uu = np.meshgrid(np.linspace(_Y[1], _Y[0], h), (np.arange(width) + 0.5) / width * _WIDE, indexing="ij")
    ahead = uu < 2 * _FX + _GAP / 2
    # Every pixel's place on the head. The rays run on a coarse grid; the shape is smooth.
    yg, xg, zg = np.linspace(_Y[1], _Y[0], 121), np.linspace(-_FX, _FX, 121), np.linspace(*_SZ, 121)
    depth, _ = _cast(body, yg[:, None], xg[None], 2)
    aside, _ = _cast(body, yg[:, None], zg[None], 0)
    depth, aside = (gaussian(q[..., None], 3.0)[..., 0] for q in (depth, aside))  # a step between two bones would tear the mixture
    row = (_Y[1] - yy) / (_Y[1] - _Y[0]) * 120
    x1, z2 = np.clip(uu - _FX, -_FX, _FX), np.clip(_SZ[1] - (uu - 2 * _FX - _GAP), *_SZ)
    px = np.where(ahead, x1, pick(aside, row, (z2 - _SZ[0]) / (_SZ[1] - _SZ[0]) * 120))
    pz = np.where(ahead, pick(depth, row, (x1 + _FX) / (2 * _FX) * 120), z2)
    py = yy
    beyond = _turned(np.stack([px, py, pz], -1), seam)
    mix = smoothstep(-soft, soft, beyond)[..., None]
    oy, ow = np.array(sorted(outline)).T
    half = np.interp(py, oy, ow) - 0.0018
    fx = np.clip(px, -half, half)

    def sharp(c):
        return (c + crisp * (c - gaussian(c, 1.6))).clip(0, 1) if crisp else c

    def level(c):
        """Takes out the broad drawn light: the duel has its own."""
        lum = c.mean(-1)
        bone_ = ((lum > 0.42) & (np.ptp(c, axis=-1) < 0.42)).astype(float)
        base = np.median(c[(lum > 0.60)], 0) if (lum > 0.60).any() else np.array([0.88, 0.76, 0.63])
        soft_ = (gaussian(c * bone_[..., None], 30) + 0.05 * base) / (gaussian(bone_, 30) + 0.05)[..., None]
        return c * (1 - bone_[..., None] + bone_[..., None] * (base / np.maximum(soft_, 0.1)) ** flat), base

    a = np.asarray(Image.open(os.path.join(here, side["sheet"])).convert("RGB"), float) / 255
    s2 = (EYE - CHIN) / (side["chin"] - side["eye"])
    lo, hi = (np.interp(py, *np.array(sorted(side[k])).T) for k in ("back", "front"))
    z = pz
    if "teeth" in side:
        new, old = side["teeth"]
        w = smoothstep(0.800, 0.808, py) * smoothstep(0.850, 0.842, py)
        z = pz * (1 - w) + np.interp(pz, [0.010, new, 0.086], [0.010, old, 0.086]) * w
    z = np.clip(z, lo + 0.0015, hi - 0.0015)
    sides, own = level(sharp(pick(a, side["eye"] + (EYE - (py if top is None else np.minimum(py, top))) / s2, side["zero"][0] + (side["zero"][1] - z) / s2)))
    if "dark" in side:
        sides = sides * (1 - 0.88 * (1 - smoothstep(*side["dark"], pz)) * smoothstep(0.856, 0.848, py))[..., None]
    done, plain = [], None
    for i, name in enumerate(face.FACES):
        one = img[:, i * cell:(i + 1) * cell]
        fy = py if top is None else np.minimum(py, top)
        if squeeze and name in squeeze:
            y0, chin = squeeze[name]
            fy = np.where(fy < y0, y0 - (y0 - fy) * (y0 - chin) / (y0 - CHIN), fy)
        c, base = level(sharp(pick(one, ey + (EYE - fy) / s, cx + fx / s)))
        if plain is None:
            plain = base
        m = mix
        if wide and name in wide:
            m = smoothstep(-soft, soft, beyond - wide[name] * smoothstep(0.850, 0.840, py) * smoothstep(0.782, 0.792, py))[..., None]
        c = c * (1 - m) + (sides * plain / own).clip(0, 1) * m
        if hood:
            w = smoothstep(hood - 0.006, hood + 0.010, py)[..., None]
            c = c * (1 - w) + plain * 0.92 * w
        grey = c.mean(-1, keepdims=True)
        c = ((grey + (c - grey) * warm) * gain).clip(0, 1)
        q = Image.fromarray((c * 255).astype(np.uint8))
        ImageDraw.Draw(q).rectangle([0, 0, 16, 16], fill=tuple(int(v * 255) for v in (plain * gain).clip(0, 1)))
        done.append(q)
    face.side_by_side(done, H.F.picture(path))
    return plain


def _split(P, N, g):
    """Cuts triangles along the line where g (one value for each corner) changes its sign. Returns corners, normals and which side."""
    out = [[], [], []]

    def put(p, n, side):
        for i in range(1, len(p) - 1):
            out[0].append([p[0], p[i], p[i + 1]])
            out[1].append([n[0], n[i], n[i + 1]])
            out[2].append(side)
    for p, n, v in zip(P, N, g):
        v = np.where(np.abs(v) < 0.4, 0.0, v)
        if (v >= 0).all() or (v <= 0).all():
            put(p, n, v.sum() > 0)
            continue
        for sign in (1, -1):
            q, m = [], []
            for i in range(3):
                j = (i + 1) % 3
                if v[i] * sign >= 0:
                    q.append(p[i])
                    m.append(n[i])
                if v[i] * v[j] < 0:
                    t = v[i] / (v[i] - v[j])
                    q.append(p[i] + (p[j] - p[i]) * t)
                    m.append(unit(n[i] + (n[j] - n[i]) * t))
            if len(q) > 2:
                put(q, m, sign > 0)
    return np.array(out[0]), np.array(out[1]), np.array(out[2])


def skull_label(P, beside):
    """Picture coordinates: straight from ahead, or for the triangles marked in beside straight from their side."""
    u = np.where(beside[:, None], 2 * _FX + _GAP + _SZ[1] - np.clip(P[..., 2], *_SZ), np.clip(P[..., 0], -_FX, _FX) + _FX) / _WIDE
    return np.clip(np.stack([u, (_Y[1] - np.maximum(P[..., 1], CHIN + 0.003)) / (_Y[1] - _Y[0])], -1), 0.001, 0.999)


def skull_mesh(H, tris=4000, hide=None, cell=0.0026):
    """The skull as one part. hide(points): True where hood or helmet cover it for good."""
    P, N = field_mesh(H.field, (-0.105, 0.760, -0.125), (0.105, 1.020, 0.120), cell, tris, relax=3)
    if hide:
        keep = ~hide(P.mean(1))
        P, N = P[keep], N[keep]
    P, N, beside = _split(P, N, _turned(P, H.seam))
    H.add("head", H.skin, P, N, skull_label(P, beside), ao=0.45)


# ---------------------------------------------------------------- bones

def gloved_bones(F, s, mat="Bone", core="Suit", scale=1.0, grip=0.0145, fat=1.0, core_scale=0.76, core_tris=300, sides=7):
    """Closed hand as drawn: fat finger bones on a dark glove. parts_bones.bone_hand has the thin hand of bare bones; here the glove
    (Fighter.fist, smaller) fills the gaps, so the hand holds weapon and shield like any other."""
    t = TAG[s]
    el, wr, fa = F.forearm_frame(s)[:3]
    F.fist(s, core, scale * core_scale, grip=grip, tris=core_tris)
    held = next(b for b in ("weapon", "shield") if b in F.table and F.table[b].get("hand", "r" if b == "weapon" else "l") == t)
    y, z = F.bones[held][1][:, 1], F.bones[held][1][:, 2]
    M = np.stack([np.cross(y, z) * -s, y, z], 1)
    put = lambda q: wr + M @ (np.asarray(q, float) * scale)
    back = unit((-fa @ M) * [0.6, 0.45, 1])  # where the arm comes from
    lay = lambda a, b, r, n: bone_rod(F, "hand_bone", "hand", mat, put(a - unit(b - a) * 0.0015), put(b + unit(b - a) * 0.0015), r * fat * scale / 1.16, n, 1.16, 0.22, side=t, ao=0.7)
    o = grip / scale + 0.0085
    for h, r, f in ((0.0290, 0.0106, 1.00), (0.0095, 0.0112, 1.07), (-0.0100, 0.0108, 1.03), (-0.0285, 0.0096, 0.92)):
        pts = [v3(-o * 0.30, h * 0.50, 0) + back * 0.046, v3(-o - 0.0060, h, 0.004), v3(-o * 0.62, h, o * 1.12 * f), v3(o * 0.74, h - 0.0005, o * 1.12 * f), v3(o * 1.16, h - 0.0008, 0.0010), v3(o * 0.66, h - 0.0008, -o * 0.58)]
        for j, q in enumerate((0.90, 1.0, 1.0, 0.95, 0.86)):
            lay(pts[j], pts[j + 1], r * q, sides if j < 4 else 5)
    o = grip / scale + 0.0095
    thumb = [v3(-0.002, 0.026, -0.036), v3(o * 0.85, 0.0440, -0.018), v3(o * 0.98, 0.0480, o * 0.62), v3(-o * 0.18, 0.0460, o * 1.24)]
    for a, b, r in zip(thumb[:-1], thumb[1:], (0.0122, 0.0114, 0.0106)):
        lay(a, b, r, sides)


def rib_cage(F, top, bottom, ribs, mat="Bone", breast=(0.017, 0.0105), collar=None, off=0.0, plate=(0.0125, 0.0225), region="torso"):
    """Breastbone, ribs and collar bones on the trunk (Fighter.trunk has to be there).

    top, bottom: heights of the breastbone. ribs: (height at the breastbone, height at the end, degrees where it ends) each,
    from the top one down. breast: half width and thickness; plate: thickness and width of a rib. collar: (height at the
    breastbone, height at the end, degrees) of the collar bones."""
    T = F.T

    def strip(name, y, a, w, h, scale=None, o=off):
        p, n = T.on(np.asarray(y, float), np.radians(np.asarray(a, float)), o)
        F.add(name, region, mat, *sweep(p, bar(w, h, 0.34, 0.5), n, scale=scale, crease=40), ao=0.8)

    # Three pieces one above the other: handle, body, and the point.
    span = top - bottom
    for y1, y0, w1, w0, up in ((top, top - span * 0.145, 1.02, 0.96, 1.25), (top - span * 0.155, top - span * 0.565, 0.92, 1.02, 1.0), (top - span * 0.575, bottom, 1.02, 0.12, 0.92)):
        y = np.linspace(y1, y0, 7)
        v = np.linspace(0, 1, 7)
        # The point keeps its width at first and then runs out.
        wide = w1 + (w0 - w1) * (v if w0 > 0.5 else np.clip((v - 0.62) / 0.38, 0, 1))
        wide = wide * np.interp(v, [0, 0.12, 0.88, 1], [0.84, 1, 1, 0.84 if w0 > 0.5 else 1])
        strip("breastbone", y, 0 * y, breast[0] * 2, breast[1] * up, np.stack([wide, 0 * v + 1], 1), off + 0.0045)
    x0 = np.degrees(np.arctan2(breast[0] * 0.80, T.at((top + bottom) / 2, 0.0)[2] - T.z))
    for s in (1, -1):
        for y0, y1, end in ribs:
            v = np.linspace(0, 1, 9)
            # Level at the breastbone, then down in a soft bow.
            y = y0 + (y1 - y0) * v ** 1.15
            wide = np.interp(v, [0, 0.10, 0.55, 0.93, 1], [0.66, 0.74, 0.98, 1.02, 0.78])
            strip("rib", y, s * (x0 + (end - x0) * v), plate[1], plate[0], np.stack([wide, np.interp(v, [0, 0.9, 1], [1, 1, 0.75])], 1))
        if collar:
            y0, y1, end = collar
            v = np.linspace(0, 1, 7)
            strip("collar_bone", y0 + (y1 - y0) * v, s * (x0 + (end - x0) * v), plate[1] * 0.95, plate[0] * 1.10, np.stack([np.interp(v, [0, .2, .7, 1], [.8, .85, 1, 1.1]), 0 * v + 1], 1), off + 0.002)


def spine(F, top, bottom, count=7, mat="Bone", w=0.017, off=0.002, region="torso"):
    """Vertebrae down the back, each a block with a spur, so the back bends without a stretched bone."""
    h = (top - bottom) / count
    for i in range(count):
        y = top - h * (i + 0.5)
        p, n = F.T.on(np.array([y]), np.array([np.pi]), off)
        c, n = p[0], n[0]
        q = np.array([(-1, -.36), (-.52, -.42), (.52, -.42), (1, -.36), (1, .16), (.5, .42), (-.5, .42), (-1, .16)]) * [w, h]
        F.add("spine", region, mat, *solid(q, 0.013, (c, np.cross(v3(0, 1, 0), n), v3(0, 1, 0), n), 0.30), ao=0.8)


def knee(F, s, w=0.050, up=0.046, down=0.036, out=0.066, mat="Bone", depth=0.030, lift=0.0, tris=230):
    """Kneecap as drawn: a broad blunt diamond with a ridge across. It moves with the shin (region kneecap)."""
    t = TAG[s]
    kn = F.j("shin_" + t) + v3(0, lift, 0)

    def f(p):
        q = p - kn
        # Diamond in front view, rounded forwards; the upper half slopes back more than the lower one.
        x, y = np.abs(q[..., 0]) / w, q[..., 1]
        v = np.where(y > 0, y / up, -y / down)
        d = (np.power(np.power(x, 1.7) + np.power(v, 1.7), 1 / 1.7) - 1) * min(up, w) * 0.72
        face_ = out - 0.010 * np.maximum(x, 0) - depth * x ** 2 - np.where(y > 0, 0.020, 0.012) * v ** 1.4
        return common(d, common(q[..., 2] - face_, (out - depth * 1.5) - q[..., 2], 0.004), 0.007)
    lo, hi = kn + v3(-w - .01, -down - .01, out - depth * 1.8), kn + v3(w + .01, up + .01, out + .012)
    F.add("knee_bone", "kneecap", mat, *field_mesh(f, lo, hi, 0.0030, tris), side=t, ao=0.8)


def shin(F, s, y0, y1, r=0.0150, mat="Bone", out=0.046, gap=0.0165, spread=1.45):
    """The two bones of the lower leg side by side, from the height y0 below the knee to y1 inside the boot; `spread`: how much
    thicker and further apart they are at the ends. out: distance ahead of the joints' line."""
    t = TAG[s]
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    v = np.linspace(0, 1, 9)
    y = y0 + (y1 - y0) * v
    c = an + (kn - an) * ((y - an[1]) / (kn[1] - an[1]))[:, None]
    wide = np.interp(v, [0, 0.10, 0.45, 0.80, 1], [1.05 * spread, spread, 1.0, 1.08, 1.22])
    for q in (1, -1):
        x = q * gap * np.interp(v, [0, 0.2, 0.5, 1], [spread * 0.98, 1.12, 0.92, 1.02])
        path = c + np.stack([x, 0 * x, out + 0.004 * np.sin(np.pi * v) - np.abs(x) * 0.10], -1)
        a = np.linspace(0, 2 * np.pi, 9, endpoint=False)
        F.add("shin_bone", "shin", mat, *sweep(path, np.stack([np.cos(a), np.sin(a) * 1.05], 1) * r, v3(0, 0, 1), scale=np.stack([wide, np.interp(v, [0, .1, .4, 1], [1.05, 1.15, 1, 1.05])], 1), crease=65), side=t, ao=0.8)
