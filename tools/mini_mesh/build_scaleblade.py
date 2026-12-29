"""Builds the board miniature of the Highland Scaleblade without Blender.

    python tools/mini_mesh/build_scaleblade.py [output.glb]

Writes assets/models/units/mini_highland_scaleblade.glb and follows the miniature contract in
docs/BAKU_ART_PIPELINE.md section 2.1: one mesh, at most 2800 triangles and 7 materials, feet at Y = 0,
inside +-0.42, facing +Z. Only numpy is needed.

Shapes were read off a front/side/back sheet, so most numbers are sheet pixels: `P(px, py, z)` takes
the distance from the middle line and the picture row, and returns metres.
"""
import json
import os
import struct
import sys

import numpy as np

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "models", "units", "mini_highland_scaleblade.glb")
NAME = "mini_highland_scaleblade"
MAX_TRIS, MAX_MATERIALS, MAX_REACH, MAX_HEIGHT = 2800, 7, 0.42, 1.08

PX = 0.00158
GROUND_ROW = 857
HEAD_LIFT = 9.0  # degrees

# name: (sRGB colour, metallic, roughness, emission strength)
MATERIALS = {
    "ScalebladeScale": ("#42566a", 0.0, 0.62, 0.0),
    "ScalebladeThroat": ("#90a6b5", 0.0, 0.62, 0.0),
    "ScalebladeBronze": ("#b57f34", 0.25, 0.50, 0.0),
    "ScalebladeLeather": ("#4f3122", 0.0, 0.80, 0.0),
    "ScalebladeHorn": ("#e2cb9a", 0.0, 0.50, 0.0),
    "ScalebladeSteel": ("#a3a8b2", 0.55, 0.36, 0.0),
    "ScalebladeEye": ("#ffd21f", 0.0, 0.30, 0.45),
}
SCALE, THROAT, BRONZE, LEATHER, HORN, STEEL, EYE = MATERIALS

parts = []


def P(px, py, z):
    return np.array([px * PX, (GROUND_ROW - py) * PX, z])


def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


def add(name, material, verts, faces, hidden=()):
    """Stores one closed part. Faces are turned so that they point outwards.

    `hidden` lists faces that lie inside another part and are left out of the mesh.
    """
    verts = np.asarray(verts, float)
    middle = verts.mean(axis=0)
    volume = 0.0
    edges = {}
    for face in faces:
        for i in range(1, len(face) - 1):
            a, b, c = (verts[face[k]] - middle for k in (0, i, i + 1))
            volume += np.dot(a, np.cross(b, c))
        for i, start in enumerate(face):
            key = (start, face[(i + 1) % len(face)])
            assert key not in edges, "%s: inconsistent faces" % name
            edges[key] = True
    assert all((b, a) in edges for a, b in edges), "%s is not closed" % name
    parts.append((name, material, verts, [
        list(face if volume > 0 else face[::-1]) for i, face in enumerate(faces) if i not in hidden
    ]))


def loft(name, material, rings, hide=""):
    """Skin over rings with the same number of points. hide: "a" = first end, "b" = last end."""
    n = len(rings[0])
    verts = [p for ring in rings for p in ring]
    faces = []
    for r in range(len(rings) - 1):
        for i in range(n):
            j = (i + 1) % n
            faces.append((r * n + i, r * n + j, (r + 1) * n + j, (r + 1) * n + i))
    last = (len(rings) - 1) * n
    faces.append(tuple(range(n))[::-1])
    faces.append(tuple(last + i for i in range(n)))
    add(name, material, verts, faces, [len(faces) - 2 + "ab".index(end) for end in hide])


def ring_y(row, rx, rz, cx=0.0, cz=0.0, n=10, turn=0.5, square=1.0):
    """Level ring. square < 1 pushes the outline towards a box."""
    y = (GROUND_ROW - row) * PX
    out = []
    for i in range(n):
        a = 2 * np.pi * (i + turn) / n
        c, s = np.cos(a), np.sin(a)
        out.append(np.array([
            cx + rx * np.sign(c) * abs(c) ** square, y, cz + rz * np.sign(s) * abs(s) ** square,
        ]))
    return out


def frame(axis, hint=(0, 1, 0)):
    ez = unit(axis)
    ex = np.cross(hint, ez)
    if np.linalg.norm(ex) < 1e-4:
        ex = np.cross((0, 0, 1), ez)
    ex = unit(ex)
    return ex, np.cross(ez, ex), ez


def tube(name, material, points, radii, n=6, hint=(0, 1, 0), turn=0.5, hide=""):
    """Tube through points. A radius may be a (sideways, upwards) pair."""
    points = [np.asarray(p, float) for p in points]
    rings = []
    for i, p in enumerate(points):
        axis = points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]
        ex, ey, _ = frame(axis, hint)
        ra, rb = radii[i] if isinstance(radii[i], tuple) else (radii[i], radii[i])
        rings.append([
            p + ex * ra * np.cos(2 * np.pi * (k + turn) / n) + ey * rb * np.sin(2 * np.pi * (k + turn) / n)
            for k in range(n)
        ])
    loft(name, material, rings, hide)


def plate(name, material, outline, origin, ex, ey, thickness, bevel=0.0):
    """Flat plate from a 2D outline, without its back; the front edge can be bevelled."""
    outline = np.asarray(outline, float)
    ex, ey = unit(ex), unit(ey)
    ez = unit(np.cross(ex, ey))
    middle = outline.mean(axis=0)

    def level(shape, height):
        return [np.asarray(origin) + ex * x + ey * y + ez * height for x, y in shape]

    rings = [level(outline, 0.0)]
    if bevel > 0:
        size = np.linalg.norm(outline - middle, axis=1).mean()
        rings.append(level(outline, thickness - bevel))
        rings.append(level(middle + (outline - middle) * (1 - bevel * 1.3 / size), thickness))
    else:
        rings.append(level(outline, thickness))
    loft(name, material, rings, "a")


def stud(name, material, position, normal, radius, height, n=6):
    ex, ey, ez = frame(normal)
    rim = [position + (ex * np.cos(2 * np.pi * k / n) + ey * np.sin(2 * np.pi * k / n)) * radius for k in range(n)]
    add(name, material, rim + [position + ez * height], [
        *[(k, (k + 1) % n, n) for k in range(n)], tuple(range(n))[::-1],
    ], [n])


def mirrored(half, z):
    """Head slice: half outline from the top middle over the side to the bottom middle."""
    right = [P(x, y, z) for x, y in half]
    left = [P(-x, y, z) for x, y in half[1:-1][::-1]]
    return right + left


# ---- body -------------------------------------------------------------------------------------

def torso_radii(row):
    rows = [440, 470, 510, 560, 610, 660]
    return np.interp(row, rows, [0.125, 0.182, 0.212, 0.208, 0.196, 0.202]), \
        np.interp(row, rows, [0.105, 0.140, 0.160, 0.160, 0.146, 0.146])


def build_body():
    loft("cuirass", BRONZE, [
        ring_y(row, *torso_radii(row), n=12, square=0.9) for row in (668, 612, 560, 505, 468, 440)
    ], "ab")
    # breastplate: a second layer that dips to a point in the middle of the chest and back
    rings = []
    for step, (row, grow) in enumerate(((594, 0.010), (585, 0.014), (520, 0.012), (478, 0.004))):
        rx, rz = torso_radii(row)
        ring = ring_y(row, rx + grow, rz + grow, n=12, turn=0.0, square=0.9)
        if step < 2:
            for p in ring:
                p[1] += 0.045 * (abs(p[0]) / rx) ** 1.2 - 0.008
        rings.append(ring)
    loft("breastplate", BRONZE, rings, "ab")
    loft("belt", LEATHER, [ring_y(r, 0.216 + g, 0.158 + g, n=12, square=0.9) for r, g in ((684, -0.004), (680, 0), (644, 0), (640, -0.004))], "ab")
    front = 0.158
    plate("buckle", BRONZE, [(-0.056, -0.040), (0.056, -0.040), (0.056, 0.040), (-0.056, 0.040)],
          P(0, 662, front - 0.006), (1, 0, 0), (0, 1, 0), 0.026, 0.007)
    plate("buckle_hole", LEATHER, [(-0.032, -0.019), (0.032, -0.019), (0.032, 0.019), (-0.032, 0.019)],
          P(0, 662, front + 0.012), (1, 0, 0), (0, 1, 0), 0.0105)

    # one strap from the lance shoulder to the shield hip, in front and behind
    for side, name in ((1, "strap_front"), (-1, "strap_back")):
        rings = []
        for t in np.linspace(0, 1, 7):
            x = -0.150 + 0.315 * t
            row = 478 + 160 * t
            rx, rz = torso_radii(row)
            rx, rz = rx + 0.012, rz + 0.010
            depth = rz * np.sqrt(max(0.0, 1 - min(abs(x) / rx, 0.97) ** 2.3))
            middle = np.array([x, (GROUND_ROW - row) * PX, side * depth])
            out = unit((x / rx ** 2, 0, side * depth / rz ** 2))
            along = unit((0.315, -160 * PX, 0))
            across = unit(np.cross(out, along))
            rings.append([middle + across * a * 0.027 + out * b for a, b in ((-1, -0.03), (1, -0.03), (1, 0.007), (-1, 0.007))])
        loft(name, LEATHER, rings, "ab")
    chest = P(0, 560, 0.176)
    tube("medallion", BRONZE, [chest, chest + (0, 0, 0.014), chest + (0, 0, 0.022)], [0.052, 0.052, 0.042], n=10, hide="a")
    tube("medallion_boss", BRONZE, [chest + (0, 0, 0.018), chest + (0, 0, 0.032)], [0.028, 0.018], n=8, hide="a")

    # skirt of hanging plates over a dark lining
    loft("skirt_lining", LEATHER, [
        ring_y(757, 0.226, 0.166, n=10), ring_y(680, 0.198, 0.142, n=10),
    ], "b")
    count = 10
    for i in range(count):
        a = 2 * np.pi * i / count + np.pi / 2
        if i == count // 2:
            wide, tip, bottom = 0.052, 0.0, 0.080   # short plate above the tail
        else:
            wide, tip, bottom = 0.064, 0.018, 0.134
        out = unit((np.cos(a) / 0.21, 0, np.sin(a) / 0.155))
        side = unit(np.cross((0, 1, 0), out))
        top = np.array([0.204 * np.cos(a), (GROUND_ROW - 676) * PX, 0.148 * np.sin(a)])
        down = unit((out[0] * 0.30, -1, out[2] * 0.30))
        lift = 0.004 if i % 2 else 0.0
        plate("skirt_plate", BRONZE,
              [(-wide * 0.72, 0), (wide * 0.72, 0), (wide, -bottom), (0, -bottom - tip - 0.001), (-wide, -bottom)],
              top + out * lift, side, -down, 0.022, 0.006)


def build_legs():
    for sx in (-1, 1):
        cx = sx * 0.142
        loft("leg", SCALE, [
            ring_y(815, 0.068, 0.072, cx, -0.012, n=8), ring_y(790, 0.072, 0.078, cx, -0.012, n=8),
            ring_y(752, 0.078, 0.086, cx, -0.010, n=8), ring_y(690, 0.072, 0.084, sx * 0.112, -0.004, n=8),
        ], "ab")
        fx = sx * 0.152
        loft("foot", SCALE, [
            ring_y(857, 0.084, 0.102, fx, 0.030, n=8, square=0.8), ring_y(838, 0.082, 0.098, fx, 0.028, n=8, square=0.8),
            ring_y(812, 0.064, 0.072, fx, 0.004, n=8, square=0.9),
        ], "b")
        for k in (-1, 0, 1):
            root = np.array([fx + k * 0.050 + sx * 0.004, 0.036, 0.098 - abs(k) * 0.014])
            tube("claw", HORN, [root, root + (sx * 0.003 + k * 0.004, 0.004, 0.034), root + (sx * 0.004 + k * 0.008, -0.029, 0.064)],
                 [(0.022, 0.026), (0.021, 0.025), (0.007, 0.007)], n=5, hide="a")
    tube("tail", SCALE, [(0, 0.262, -0.09), (0, 0.222, -0.175), (0, 0.150, -0.250), (0, 0.092, -0.318), (0, 0.088, -0.372), (0, 0.108, -0.408)],
         [(0.082, 0.085), (0.080, 0.078), (0.066, 0.060), (0.045, 0.040), (0.024, 0.021), (0.004, 0.004)], n=8, hide="a")


# ---- head -------------------------------------------------------------------------------------

def build_neck():
    loft("neck", SCALE, [
        ring_y(505, 0.158, 0.120, 0, -0.030, n=10), ring_y(470, 0.176, 0.140, 0, -0.036, n=10),
        ring_y(425, 0.172, 0.140, 0, -0.040, n=10),
    ], "ab")
    loft("throat", THROAT, [
        ring_y(545, 0.030, 0.026, 0, 0.158, n=8), ring_y(510, 0.082, 0.062, 0, 0.116, n=8),
        ring_y(478, 0.104, 0.090, 0, 0.066, n=8), ring_y(448, 0.100, 0.090, 0, 0.056, n=8),
    ], "ab")


def build_head():
    first = len(parts)
    loft("head", SCALE, [
        mirrored(half, z) for z, half in (
            (0.212, [(0, 372), (24, 375), (40, 384), (50, 395), (54, 404), (48, 411), (0, 412)]),
            (0.176, [(0, 358), (30, 362), (54, 375), (68, 390), (77, 403), (70, 412), (0, 413)]),
            (0.112, [(0, 334), (32, 340), (62, 358), (84, 380), (100, 402), (94, 418), (0, 420)]),
            (0.062, [(0, 298), (44, 303), (84, 322), (98, 356), (118, 386), (100, 426), (0, 430)]),
            (-0.030, [(0, 279), (50, 285), (92, 312), (100, 350), (130, 390), (106, 440), (0, 448)]),
            (-0.120, [(0, 294), (54, 300), (92, 324), (104, 356), (126, 398), (108, 450), (0, 462)]),
            (-0.200, [(0, 372), (46, 374), (80, 384), (92, 396), (98, 412), (88, 452), (0, 462)]),
        )
    ])
    loft("jaw", THROAT, [
        [P(x, y, z) for x, y in ((0, top), (w, top), (w * 0.98, mid), (w * 0.72, low), (0, low + 3),
                                 (-w * 0.72, low), (-w * 0.98, mid), (-w, top))]
        for z, w, top, mid, low in (
            (0.202, 50, 416, 430, 448), (0.168, 74, 416, 436, 460), (0.100, 92, 418, 444, 474), (0.010, 96, 422, 450, 482),
        )
    ], "b")
    loft("mouth", LEATHER, [
        [P(x, y, z) for x, y in ((-w, r), (w, r), (w, r + 6), (-w, r + 6))]
        for z, w, r in ((0.214, 48, 411), (0.176, 76, 411), (0.108, 99, 413), (0.050, 106, 418))
    ], "b")
    for sx in (-1, 1):
        # eye: a bright disc that looks forward and a little to the side, half covered by the brow
        look = unit((sx * 0.42, 0.10, 1))
        middle = P(sx * 57, 360, 0.140)
        tube("eye", EYE, [middle - look * 0.03, middle, middle + look * 0.007], [0.038, 0.038, 0.029], n=10, hide="a")
        side = unit(np.cross((0, 1, 0), look))
        plate("pupil", LEATHER, [(-0.0095, 0), (0, -0.033), (0.0095, 0), (0, 0.033)],
              middle + look * 0.004, side, np.cross(look, side), 0.006)
        outline = [(sx * x, y) for x, y in ((8, -360), (13, -328), (58, -311), (96, -301), (106, -322), (68, -340))]
        if sx < 0:
            outline = outline[::-1]
        plate("brow", SCALE, [(x * PX, y * PX) for x, y in outline],
              np.array([0, GROUND_ROW * PX, 0.070]), (1, 0, sx * -0.42), (0, 1, 0), 0.113, 0.014)
        stud("nostril", LEATHER, P(sx * 23, 385, 0.2085), (sx * 0.25, 0.35, 1), 0.0150, 0.007, n=5)
        tube("fang", HORN, [P(sx * 62, 421, 0.186), P(sx * 62, 408, 0.192), P(sx * 60, 388, 0.194)], [0.013, 0.013, 0.002], n=5, hide="a")
        tube("horn", HORN, [
            P(sx * 68, 330, -0.020), P(sx * 96, 322, -0.026), P(sx * 121, 303, -0.042),
            P(sx * 131, 275, -0.066), P(sx * 116, 243, -0.090),
        ], [0.050, 0.050, 0.043, 0.026, 0.002], n=8, hint=(0, 0, 1), hide="a")
    # the board is seen from above, so the face is lifted a little towards the camera
    pivot = np.array([0, 0.60, -0.03])
    c, s = np.cos(np.radians(HEAD_LIFT)), np.sin(np.radians(HEAD_LIFT))
    turn = np.array([[1, 0, 0], [0, c, s], [0, -s, c]])
    for i in range(first, len(parts)):
        name, material, verts, faces = parts[i]
        parts[i] = (name, material, (verts - pivot) @ turn.T + pivot, faces)


# ---- arms and gear ------------------------------------------------------------------------------

def build_pauldron(sx, notched):
    # a flared cap that hangs over the arm; the shield side has a piece broken out of its edge
    inner = np.array([sx * 0.112, 0.672, -0.005])
    axis = unit((sx * 0.80, -0.60, 0.03))
    ex, ey, ez = frame(axis, (0, 0, 1))
    n = 9

    def ring(along, radius, shift=None):
        out = []
        for k in range(n):
            a = 2 * np.pi * (k + 0.5) / n
            d = along + (shift[k] if shift else 0.0)
            out.append(inner + ez * d + ex * np.cos(a) * radius + ey * np.sin(a) * radius * 1.08)
        return out

    chip = [0.0] * n
    if notched:
        best = max(range(n), key=lambda k: float(np.dot(ring(0.1, 0.1)[k], (sx * 0.6, 0.8, 0.75))))
        chip[best] = -0.045
    loft("pauldron_rim", LEATHER, [ring(-0.014, 0.076), ring(-0.004, 0.102), ring(0.026, 0.121), ring(0.030, 0.108)], "ab")
    loft("pauldron", BRONZE, [ring(0.016, 0.110), ring(0.066, 0.124), ring(0.128, 0.134, chip), ring(0.142, 0.114, chip)], "a")
    loft("pauldron_lame", BRONZE, [ring(0.126, 0.110), ring(0.186, 0.106), ring(0.196, 0.084)], "a")
    for z in (-1, 1):
        stud("pauldron_stud", BRONZE, inner + ez * 0.010 + np.array([0, 0.035, z * 0.116]), (sx * 0.15, 0.25, z), 0.015, 0.016, n=5)


def build_arms():
    # lance arm
    grip = np.array([-0.311, 0.424, 0.196])
    tube("arm_lance", SCALE, [(-0.225, 0.560, -0.005), (-0.300, 0.440, 0.015), (-0.306, 0.415, 0.090), grip + (0.0, -0.004, -0.030)],
         [0.062, 0.064, 0.062, 0.056], n=7, hint=(1, 0, 0), hide="ab")
    loft("fist_lance", SCALE, [
        ring_y(GROUND_ROW - (grip[1] + dy) / PX, r, r * 0.98, grip[0], grip[2] - 0.006, n=8)
        for dy, r in ((-0.066, 0.040), (-0.044, 0.062), (0.040, 0.064), (0.064, 0.044))
    ])
    for k in range(4):
        y = grip[1] - 0.042 + k * 0.027
        plate("finger", SCALE, [(-0.040, -0.0115), (0.040, -0.0115), (0.040, 0.0115), (-0.040, 0.0115)],
              np.array([grip[0] + 0.012, y, grip[2] + 0.044]), (1, 0, -0.12), (0, 1, 0), 0.022, 0.005)
    # lance
    foot = np.array([grip[0], 0.0, grip[2]])
    tube("shaft", LEATHER, [foot, foot + (0, 0.835, 0)], [0.0235, 0.0235], n=6, hide="ab")
    tube("shaft_cap", BRONZE, [foot, foot + (0, 0.030, 0)], [0.028, 0.028], n=6)
    tube("collar", BRONZE, [foot + (0, 0.796, 0), foot + (0, 0.802, 0), foot + (0, 0.826, 0), foot + (0, 0.832, 0)],
         [0.032, 0.038, 0.038, 0.030], n=8, hide="b")
    rings = []
    for y, wide, deep in ((0.826, 0.026, 0.022), (0.935, 0.072, 0.040), (1.079, 0.002, 0.002)):
        rings.append([foot + (wide, y, 0), foot + (0, y, -deep), foot + (-wide, y, 0), foot + (0, y, deep)])
    loft("lance_head", STEEL, rings)

    # shield arm
    normal = unit((0.56, 0.03, 0.83))
    centre = np.array([0.246, 0.325, 0.150])
    tube("arm_shield", SCALE, [(0.225, 0.560, -0.005), (0.312, 0.440, -0.020), (0.312, 0.370, 0.012), centre - normal * 0.030],
         [0.062, 0.064, 0.060, 0.050], n=7, hint=(1, 0, 0), hide="ab")
    ex, ey, ez = frame(normal)
    n, radius = 14, 0.176

    def ring(r, height):
        return [centre + ez * height + (ex * np.cos(2 * np.pi * (k + 0.5) / n) + ey * np.sin(2 * np.pi * (k + 0.5) / n)) * r for k in range(n)]

    loft("shield", BRONZE, [
        ring(radius * 0.96, -0.010), ring(radius, 0.004), ring(radius, 0.026), ring(radius * 0.965, 0.034),
        ring(radius * 0.76, 0.034), ring(radius * 0.72, 0.018),
    ])
    tube("shield_field", LEATHER, [centre + ez * 0.012, centre + ez * 0.0195], [radius * 0.745, radius * 0.745], n=n, turn=0.5, hide="a")
    tube("shield_boss", BRONZE, [centre + ez * 0.016, centre + ez * 0.030, centre + ez * 0.062, centre + ez * 0.072],
         [0.068, 0.064, 0.034, 0.014], n=8, hide="a")
    for k in range(8):
        a = 2 * np.pi * (k + 0.5) / 8
        stud("shield_stud", BRONZE, centre + ez * 0.033 + (ex * np.cos(a) + ey * np.sin(a)) * radius * 0.865, normal, 0.0135, 0.012, n=5)
    build_pauldron(-1, False)
    build_pauldron(1, True)


# ---- export -------------------------------------------------------------------------------------

def linear(colour):
    out = []
    for i in (1, 3, 5):
        c = int(colour[i:i + 2], 16) / 255
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return out


def surfaces():
    """Flat shaded triangles per material. Points are shared only inside one flat face."""
    out = {}
    for name, material, verts, faces in parts:
        positions, normals, uvs, indices = out.setdefault(material, ([], [], [], []))
        for face in faces:
            groups = [face]
            corners = verts[face]
            normal = sum(np.cross(corners[i] - corners[0], corners[i + 1] - corners[0]) for i in range(1, len(face) - 1))
            if len(face) == 4:
                # fold a bent quad along its shorter diagonal
                if np.linalg.norm(corners[0] - corners[2]) > np.linalg.norm(corners[1] - corners[3]):
                    face = face[1:] + face[:1]
                    corners = verts[face]
                a = np.cross(corners[1] - corners[0], corners[2] - corners[0])
                b = np.cross(corners[2] - corners[0], corners[3] - corners[0])
                la, lb = np.linalg.norm(a), np.linalg.norm(b)
                if min(la, lb) < 1e-9 or np.dot(a, b) < 0.995 * la * lb:
                    groups = [[face[0], face[1], face[2]], [face[0], face[2], face[3]]]
                else:
                    groups = [face]
            for group in groups:
                corners = verts[group]
                normal = sum(np.cross(corners[i] - corners[0], corners[i + 1] - corners[0]) for i in range(1, len(group) - 1))
                size = np.linalg.norm(normal)
                if size < 1e-10:
                    continue
                normal = normal / size
                ex, ey, _ = frame(normal)
                start = len(positions)
                for p in corners:
                    positions.append(p)
                    normals.append(normal)
                    uvs.append((float(np.dot(p, ex)) + 0.5, float(np.dot(p, ey)) + 0.5))
                for i in range(1, len(group) - 1):
                    indices += [start, start + i, start + i + 1]
    return out


def write_glb(path):
    data = surfaces()
    blob, views, accessors, primitives, materials = bytearray(), [], [], [], []

    def store(array, target, kind, component, bounds=False):
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": array.nbytes, "target": target})
        entry = {"bufferView": len(views) - 1, "componentType": component, "count": len(array), "type": kind}
        if bounds:
            entry["min"], entry["max"] = array.min(axis=0).tolist(), array.max(axis=0).tolist()
        accessors.append(entry)
        blob.extend(array.tobytes())
        return len(accessors) - 1

    for name, (colour, metallic, roughness, glow) in MATERIALS.items():
        positions, normals, uvs, indices = data[name]
        primitives.append({
            "attributes": {
                "POSITION": store(np.array(positions, "<f4"), 34962, "VEC3", 5126, True),
                "NORMAL": store(np.array(normals, "<f4"), 34962, "VEC3", 5126),
                "TEXCOORD_0": store(np.array(uvs, "<f4"), 34962, "VEC2", 5126),
            },
            "indices": store(np.array(indices, "<u2"), 34963, "SCALAR", 5123),
            "material": len(materials),
        })
        material = {"name": name, "doubleSided": True, "pbrMetallicRoughness": {
            "baseColorFactor": linear(colour) + [1], "metallicFactor": metallic, "roughnessFactor": roughness,
        }}
        if glow > 0:
            material["emissiveFactor"] = [c * glow for c in linear(colour)]
        materials.append(material)
    while len(blob) % 4:
        blob.append(0)
    document = json.dumps({
        "asset": {"version": "2.0", "generator": "tools/mini_mesh/build_scaleblade.py"},
        "scene": 0, "scenes": [{"name": "Scene", "nodes": [0]}],
        "nodes": [{"mesh": 0, "name": NAME}], "meshes": [{"name": NAME, "primitives": primitives}],
        "materials": materials, "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}],
    }, separators=(",", ":")).encode()
    document += b" " * (-len(document) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(document) + len(blob)))
        f.write(struct.pack("<I4s", len(document), b"JSON") + document)
        f.write(struct.pack("<I4s", len(blob), b"BIN\0") + blob)

    points = np.concatenate([np.array(d[0]) for d in data.values()])
    low, high = points.min(axis=0), points.max(axis=0)
    triangles = sum(len(d[3]) for d in data.values()) // 3
    print("%s: %d triangles, %d points, %d materials, %s to %s" % (
        os.path.basename(path), triangles, len(points), len(data), low.round(3), high.round(3)))
    assert triangles <= MAX_TRIS and len(data) <= MAX_MATERIALS
    assert abs(low[1]) < 0.002 and high[1] <= MAX_HEIGHT
    assert max(abs(low[[0, 2]]).max(), abs(high[[0, 2]]).max()) <= MAX_REACH


def main():
    build_body()
    build_legs()
    build_neck()
    build_head()
    build_arms()
    if "--count" in sys.argv:
        totals = {}
        for name, _, _, faces in parts:
            totals[name] = totals.get(name, 0) + sum(len(f) - 2 for f in faces)
        print(totals)
    paths = [a for a in sys.argv[1:] if not a.startswith("--")]
    write_glb(paths[0] if paths else OUT)


if __name__ == "__main__":
    main()
