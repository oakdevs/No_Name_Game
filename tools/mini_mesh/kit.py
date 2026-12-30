"""Parts kit for board miniatures built in plain Python (numpy only, no Blender).

Every figure follows docs/BAKU_ART_PIPELINE.md section 2.1: one mesh, at most 2800 triangles and
7 materials, feet at Y = 0, inside +-0.42, facing +Z, 1.03 to 1.22 high. `Figure.write` checks this.

A figure is a short script:

    from kit import *
    f = Figure("mini_someone", MATERIALS, PAINTS)
    head(f, ...); f.rings("robe", "blue", [...]); ...
    f.run()

Coordinates are metres: +X is the figure's LEFT hand (right in a front view), +Y up, +Z forward.
A "paint" is a colour. Paints that name the same material share it through vertex colours, so the
material limit does not limit the number of colours.
"""
import json
import os
import struct
import sys
from contextlib import contextmanager

import numpy as np

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
UNITS = os.path.join(ROOT, "assets", "models", "units")
MAX_TRIS, MAX_MATERIALS, MAX_REACH, MAX_HEIGHT = 2800, 7, 0.42, 1.22

# name: (colour or None, metallic, roughness, emission strength)
MATTE = {
    "Cloth": (None, 0.0, 0.80, 0.0),
    "Skin": (None, 0.0, 0.62, 0.0),
    "Hair": (None, 0.0, 0.78, 0.0),
    "Metal": (None, 0.35, 0.42, 0.0),
}


# ---- vectors --------------------------------------------------------------------------------------

def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


def frame(axis, hint=(0, 1, 0)):
    """Sideways, upwards (as close to hint as possible) and forwards for a direction."""
    ez = unit(axis)
    ex = np.cross(hint, ez)
    if np.linalg.norm(ex) < 1e-4:
        ex = np.cross((0, 0, 1), ez)
    ex = unit(ex)
    return ex, np.cross(ez, ex), ez


def turned(x=0.0, y=0.0, z=0.0):
    """Rotation in degrees: first around z, then x, then y. x > 0 tips the front down."""
    a, b, c = np.radians((x, y, z))
    rx = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
    ry = np.array([[np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]])
    rz = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return ry @ rx @ rz


def aimed(up, front=(0, 0, 1)):
    """Rotation that takes +Y to `up` and turns +Z as far to `front` as that allows."""
    ey = unit(up)
    ex = unit(np.cross(ey, front))
    return np.column_stack([ex, ey, np.cross(ex, ey)])


def level_ring(y, rx, rz, cx=0.0, cz=0.0, n=10, turn=0.5, square=1.0, fold=0.0):
    """Level outline. square < 1 pushes it towards a box, fold moves every second point in and out."""
    out = []
    for i in range(n):
        a = 2 * np.pi * (i + turn) / n
        c, s = np.cos(a), np.sin(a)
        grow = 1 + (fold if i % 2 else -fold)
        out.append(np.array([
            cx + rx * np.sign(c) * abs(c) ** square * grow, y, cz + rz * np.sign(s) * abs(s) ** square * grow,
        ]))
    return out


# ---- mesh -----------------------------------------------------------------------------------------

class Figure:
    """Collects closed parts and writes them as one mesh.

    materials: name -> (sRGB colour or None, metallic, roughness, emission strength)
    paints:    name -> (material, sRGB colour); a material with a colour of its own is also a paint
    """

    def __init__(self, name, materials, paints=None, max_height=MAX_HEIGHT, source="tools/mini_mesh/kit.py"):
        self.name, self.materials, self.paints = name, materials, paints or {}
        self.max_height, self.source = max_height, source
        self.parts = []

    # -- adding parts

    def add(self, name, paint, verts, faces, hidden=()):
        """Stores one closed part. Faces are turned so that they point outwards.

        `paint` is one name or a list with one name per face.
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
        if isinstance(paint, str):
            paint = [paint] * len(faces)
        assert len(paint) == len(faces), "%s: one paint per face" % name
        shown = [i for i in range(len(faces)) if i not in hidden]
        self.parts.append((
            name, [paint[i] for i in shown], verts,
            [list(faces[i] if volume > 0 else faces[i][::-1]) for i in shown],
        ))

    def loft(self, name, paint, rings, hide=""):
        """Skin over rings with the same number of points. hide: "a" = first end, "b" = last end.

        paint: a name, a list with one name per band, or a function (band, side) -> name.
        The ends take the paint of the band next to them. A ring may be one repeated point (a tip).
        """
        n = len(rings[0])
        bands = len(rings) - 1
        if callable(paint):
            pick = paint
        elif isinstance(paint, str):
            def pick(band, side): return paint
        else:
            assert len(paint) == bands, "%s: one paint per band" % name
            def pick(band, side): return paint[band]
        verts = [p for ring in rings for p in ring]
        faces, paints = [], []
        for r in range(bands):
            for i in range(n):
                j = (i + 1) % n
                faces.append((r * n + i, r * n + j, (r + 1) * n + j, (r + 1) * n + i))
                paints.append(pick(r, i))
        last = bands * n
        faces.append(tuple(range(n))[::-1])
        faces.append(tuple(last + i for i in range(n)))
        paints += [pick(0, 0), pick(bands - 1, 0)]
        self.add(name, paints, verts, faces, [len(faces) - 2 + "ab".index(end) for end in hide])

    def rings(self, name, paint, rows, n=10, turn=0.5, square=1.0, fold=0.0, hide=""):
        """Upright round part from rows (y, rx, rz[, cx, cz]); fold can be one value per row."""
        folds = fold if isinstance(fold, (list, tuple)) else [fold] * len(rows)
        self.loft(name, paint, [
            level_ring(*row[:3], *row[3:], n=n, turn=turn, square=square, fold=bend) for row, bend in zip(rows, folds)
        ], hide)

    def tube(self, name, paint, points, radii, n=6, hint=(0, 1, 0), turn=0.5, hide=""):
        """Tube through points. A radius may be a (sideways, towards hint) pair; 0 makes a tip."""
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
        self.loft(name, paint, rings, hide)

    def plate(self, name, paint, outline, origin, ex, ey, thickness, bevel=0.0, hide="a"):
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
        self.loft(name, paint, rings, hide)

    def box(self, name, paint, centre, half, hide=""):
        """Box from its middle and half sizes (x, y, z)."""
        (x, y, z), (a, b, c) = centre, half
        self.loft(name, paint, [[np.array([x + i * a, y + j * b, z + k * c]) for i, k in ((1, 1), (-1, 1), (-1, -1), (1, -1))] for j in (-1, 1)], hide)

    def stud(self, name, paint, position, normal, radius, height, n=6):
        """Low cone without a base: rivets, gems, spikes."""
        ex, ey, ez = frame(normal)
        position = np.asarray(position, float)
        rim = [position + (ex * np.cos(2 * np.pi * k / n) + ey * np.sin(2 * np.pi * k / n)) * radius for k in range(n)]
        self.add(name, paint, rim + [position + ez * height], [
            *[(k, (k + 1) % n, n) for k in range(n)], tuple(range(n))[::-1],
        ], [n])

    def gem(self, name, paint, centre, up, radius, height, n=6, waist=0.5, tail=None):
        """Double cone: crystals, buds, beads. `waist` is where the widest ring sits (0 bottom, 1 top)."""
        up = unit(up)
        centre = np.asarray(centre, float)
        low, high = centre - up * height * waist * (tail or 1.0), centre + up * height * (1 - waist)
        self.tube(name, paint, [low, centre, high], [0, radius, 0], n=n)

    def surface_points(self, outline, on, lift=0.0, back=False):
        """(x, y) points put on the front (or back) of the parts called `on`, `lift` above it."""
        sign = -1.0 if back else 1.0
        triangles = [
            verts[[face[0], face[i], face[i + 1]]]
            for part, _, verts, faces in self.parts if part == on for face in faces for i in range(1, len(face) - 1)
        ]
        assert triangles, "no part called %s" % on
        t = np.array(triangles)
        a, u, v = t[:, 0], t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
        area = u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]
        good = abs(area) > 1e-12
        a, u, v, area = a[good], u[good], v[good], area[good]
        points = []
        for x, y in outline:
            dx, dy = x - a[:, 0], y - a[:, 1]
            s, w = (dx * v[:, 1] - dy * v[:, 0]) / area, (u[:, 0] * dy - u[:, 1] * dx) / area
            hit = (s > -1e-6) & (w > -1e-6) & (s + w < 1 + 1e-6)
            assert hit.any(), "(%.3f, %.3f) misses %s" % (x, y, on)
            depth = (a[:, 2] + s * u[:, 2] + w * v[:, 2])[hit]
            points.append(np.array([x, y, (sign * depth).max() * sign + sign * lift]))
        return points

    def decal(self, name, paint, outline, on, lift=0.004, back=False):
        """Flat shape laid on the front (or back) of the parts called `on`: eyes, emblems, trims.

        outline: (x, y) points in the coordinates of the moment; costs len(outline) - 2 triangles.
        """
        front = [p for p in self.surface_points(outline, on, lift, back)]
        n = len(front)
        rear = [p + (0, 0, 0.002 if back else -0.002) for p in front]
        self.loft(name, paint, [rear, front], "a")
        # only the visible face stays: drop the rim
        part, paints, verts, faces = self.parts.pop()
        self.parts.append((part, paints[n:], verts, faces[n:]))

    def emblem(self, name, paint, outline, on, lift=0.006, back=False):
        """Decal of any outline, also a hollowed one (moon, heraldic beast): cut into triangles first."""
        points = [tuple(p) for p in outline]
        turn = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(points, points[1:] + points[:1])) < 0:
            points.reverse()
        while len(points) > 2:
            ears = []
            for i, b in enumerate(points):
                a, c = points[i - 1], points[(i + 1) % len(points)]
                if turn(a, b, c) <= 0:
                    continue
                if any(min(turn(a, b, p), turn(b, c, p), turn(c, a, p)) >= 0 for p in points if p not in (a, b, c)):
                    continue
                sides = [np.hypot(p[0] - q[0], p[1] - q[1]) for p, q in ((a, b), (b, c), (c, a))]
                ears.append((turn(a, b, c) / max(sides) ** 2, i))
            assert ears, "%s: the outline crosses itself" % name
            i = max(ears)[1]
            self.decal(name, paint, [points[i - 1], points[i], points[(i + 1) % len(points)]], on, lift, back)
            points.pop(i)

    # -- moving parts

    @contextmanager
    def at(self, origin=(0, 0, 0), turn=None, scale=1.0, pivot=(0, 0, 0)):
        """Parts made inside the block are scaled, turned around `pivot` and moved to `origin`."""
        first = len(self.parts)
        yield
        turn = np.eye(3) if turn is None else turn
        for i in range(first, len(self.parts)):
            name, paint, verts, faces = self.parts[i]
            self.parts[i] = (name, paint, (verts * scale - pivot) @ turn.T + pivot + np.asarray(origin, float), faces)

    @contextmanager
    def both_sides(self):
        """Parts made inside the block are repeated as a mirror image (x -> -x)."""
        first = len(self.parts)
        yield
        for name, paint, verts, faces in self.parts[first:]:
            self.parts.append((name, paint, verts * (-1, 1, 1), [face[::-1] for face in faces]))

    @contextmanager
    def swapped(self):
        """Parts made inside the block change sides (x -> -x)."""
        first = len(self.parts)
        yield
        for i in range(first, len(self.parts)):
            name, paint, verts, faces = self.parts[i]
            self.parts[i] = (name, paint, verts * (-1, 1, 1), [face[::-1] for face in faces])

    # -- export

    def _surface(self, paint):
        if paint in self.paints:
            return self.paints[paint]
        return paint, self.materials[paint][0]

    def surfaces(self):
        """Flat shaded triangles per material. Points are shared only inside one flat face."""
        out = {}
        for name, paints, verts, faces in self.parts:
            for face, paint in zip(faces, paints):
                material, colour = self._surface(paint)
                positions, normals, uvs, indices, colours = out.setdefault(material, ([], [], [], [], []))
                groups = [face]
                corners = verts[face]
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
                        colours.append(colour)
                    for i in range(1, len(group) - 1):
                        indices += [start, start + i, start + i + 1]
        return out

    def write(self, path):
        data = self.surfaces()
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

        for name, (own, metallic, roughness, glow) in self.materials.items():
            if name not in data:
                continue
            positions, normals, uvs, indices, colours = data[name]
            attributes = {
                "POSITION": store(np.array(positions, "<f4"), 34962, "VEC3", 5126, True),
                "NORMAL": store(np.array(normals, "<f4"), 34962, "VEC3", 5126),
                "TEXCOORD_0": store(np.array(uvs, "<f4"), 34962, "VEC2", 5126),
            }
            painted = len(set(colours)) > 1
            if painted:
                table = {c: linear(c) + [1] for c in set(colours)}
                attributes["COLOR_0"] = store(np.array([table[c] for c in colours], "<f4"), 34962, "VEC4", 5126)
            primitives.append({
                "attributes": attributes, "indices": store(np.array(indices, "<u2"), 34963, "SCALAR", 5123),
                "material": len(materials),
            })
            material = {"name": name, "doubleSided": True, "pbrMetallicRoughness": {
                "baseColorFactor": [1, 1, 1, 1] if painted else linear(colours[0]) + [1],
                "metallicFactor": metallic, "roughnessFactor": roughness,
            }}
            if glow > 0:
                material["emissiveFactor"] = [c * glow for c in linear(own or colours[0])]
            materials.append(material)
        while len(blob) % 4:
            blob.append(0)
        document = json.dumps({
            "asset": {"version": "2.0", "generator": self.source},
            "scene": 0, "scenes": [{"name": "Scene", "nodes": [0]}],
            "nodes": [{"mesh": 0, "name": self.name}], "meshes": [{"name": self.name, "primitives": primitives}],
            "materials": materials, "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}],
        }, separators=(",", ":")).encode()
        document += b" " * (-len(document) % 4)
        points = np.concatenate([np.array(d[0]) for d in data.values()])
        low, high = points.min(axis=0), points.max(axis=0)
        triangles = sum(len(d[3]) for d in data.values()) // 3
        print("%s: %d triangles, %d points, %d materials, %s to %s" % (
            os.path.basename(path), triangles, len(points), len(data), low.round(3), high.round(3)))
        assert triangles <= MAX_TRIS and len(data) <= MAX_MATERIALS
        assert abs(low[1]) < 0.002 and high[1] <= self.max_height
        assert max(abs(low[[0, 2]]).max(), abs(high[[0, 2]]).max()) <= MAX_REACH
        with open(path, "wb") as out:
            out.write(struct.pack("<4sII", b"glTF", 2, 28 + len(document) + len(blob)))
            out.write(struct.pack("<I4s", len(document), b"JSON") + document)
            out.write(struct.pack("<I4s", len(blob), b"BIN\0") + blob)

    def count(self):
        """Triangles per part name, largest first."""
        totals = {}
        for name, _, verts, faces in self.parts:
            solid = sum(
                np.linalg.norm(np.cross(verts[f[i]] - verts[f[0]], verts[f[i + 1]] - verts[f[0]])) > 1e-10
                for f in faces for i in range(1, len(f) - 1))
            totals[name] = totals.get(name, 0) + int(solid)
        return dict(sorted(totals.items(), key=lambda item: -item[1]))

    def run(self):
        """Command line of every figure script: [--count] [output.glb]"""
        if "--count" in sys.argv:
            print(self.count())
        paths = [a for a in sys.argv[1:] if not a.startswith("--")]
        self.write(paths[0] if paths else os.path.join(UNITS, self.name + ".glb"))


def linear(colour):
    out = []
    for i in (1, 3, 5):
        c = int(colour[i:i + 2], 16) / 255
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return out


# ---- head -------------------------------------------------------------------------------------------
# Everything in this section is drawn around the middle of the head. Use it inside
#     with in_head(f):
# which also lifts the face a little towards the board camera. The chin ends up at y = 0.715.

HEAD, HEAD_SIZE, LIFT = (0.0, 0.862, 0.012), 0.96, -9.0
# y, half width, front, back
SKULL = (
    (-0.158, 0.032, 0.114, 0.010), (-0.118, 0.080, 0.132, 0.070), (-0.045, 0.135, 0.137, 0.118),
    (0.040, 0.148, 0.137, 0.140), (0.100, 0.136, 0.124, 0.132), (0.152, 0.080, 0.066, 0.084),
)


def in_head(f, lift=LIFT, side=0.0):
    return f.at(HEAD, turned(x=lift, y=side), HEAD_SIZE)


def skull_ring(y, wide, front, back, grow=0.0, open_front=False):
    """Head slice with a flat face panel. open_front pulls the face side in, for hair around a face."""
    w, zf, zb = wide + grow, front + grow, back + grow
    half = [(0.60 * w, zf), (0.94 * w, zf - 0.050), (w, -0.010), (0.74 * w, -0.74 * zb), (0.28 * w, -zb)]
    if open_front:
        half[0], half[1] = (0.62 * w, 0.030), (0.97 * w, min(zf - 0.046, 0.082))
    return [np.array([x, y, z]) for x, z in half] + [np.array([-x, y, z]) for x, z in half[::-1]]


def head(f, skin="skin", ears=True):
    f.loft("head", skin, [skull_ring(*row) for row in SKULL], "b")
    f.stud("nose", skin, (0, -0.045, 0.133), (0, 0.15, 1), 0.012, 0.014, n=4)
    if ears:
        with f.both_sides():
            f.gem("ear", skin, (0.150, -0.022, 0.004), (0.35, 1, -0.2), 0.018, 0.070, n=4)


def oval(x, y, rx, ry, n=6, turn=0.0):
    return [(x + rx * np.cos(2 * np.pi * (k + turn) / n), y + ry * np.sin(2 * np.pi * (k + turn) / n)) for k in range(n)]


def face(f, iris, brow, lip="lip", dark="dark", white="white", open=1.0, slant=0.10, frown=0.006, mouth="smile", x=0.055, y=-0.016, size=1.12):
    """Painted almond eyes, brows and mouth on the front of the head, about 50 triangles.

    open: height of the eye below the lid; slant: how much the eyes rise outwards; frown: brow angle
    in metres; mouth: smile, grin, laugh, line
    """
    def shape(points):
        return [(x + px * size, y + (py * (open if py < 0.010 else 1.0) + slant * px) * size) for px, py in points]

    with f.both_sides():
        f.decal("eye_white", white, shape([(-0.026, -0.004), (-0.012, -0.022), (0.014, -0.022), (0.028, -0.003), (0.028, 0.016), (-0.024, 0.016)]), "head", 0.003)
        f.decal("iris", iris, shape([(-0.017, 0.016), (-0.0175, -0.008), (-0.009, -0.023), (0.007, -0.023), (0.0155, -0.008), (0.015, 0.016)]), "head", 0.005)
        f.decal("pupil", dark, shape([(-0.008, 0.014), (-0.008, -0.007), (-0.001, -0.013), (0.006, -0.007), (0.006, 0.014)]), "head", 0.0065)
        f.decal("lash", dark, shape([(-0.031, 0.008), (0.029, 0.011), (0.048, 0.027), (0.022, 0.0255), (-0.024, 0.021)]), "head", 0.008)
        f.decal("brow", brow, [
            (x - 0.036, y + 0.038 - frown), (x + 0.034, y + 0.046 + frown), (x + 0.030, y + 0.056 + frown), (x - 0.034, y + 0.052 - frown),
        ], "head", 0.004)
    for sx in (-1, 1):   # both glints on the same side, as from one light
        cx, cy = sx * (x - 0.001 * size) - 0.0065 * size, y + 0.004 * size
        f.decal("glint", white, oval(cx, cy, 0.0050 * size, 0.0062 * size, 4), "head", 0.010)
    m = -0.090
    if mouth in ("grin", "laugh"):
        deep = 0.030 if mouth == "laugh" else 0.018
        f.decal("mouth", lip, [(-0.036, m + 0.010), (-0.022, m + 0.008 - deep), (0.022, m + 0.008 - deep), (0.036, m + 0.010)], "head", 0.003)
        f.decal("teeth", white, [(-0.030, m + 0.008), (-0.025, m - 0.001), (0.025, m - 0.001), (0.030, m + 0.008)], "head", 0.005)
    elif mouth == "smile":
        f.emblem("mouth", lip, [(-0.031, m + 0.011), (-0.012, m - 0.007), (0.012, m - 0.007), (0.031, m + 0.011), (0.010, m + 0.002), (-0.010, m + 0.002)], "head", 0.003)
    else:
        f.decal("mouth", lip, [(-0.020, m - 0.004), (0.020, m - 0.004), (0.018, m + 0.004), (-0.018, m + 0.004)], "head", 0.003)


def hair_cap(f, paint, grow=0.018, hairline=0.085, nape=-0.105, top=0.186, puff=0.0, crown=None):
    """Hair shell that leaves the face free below `hairline`; puff widens the sides and back; crown = paint of the top."""
    rows = [(nape, 0.108, 0.13, 0.075), (-0.040, 0.142, 0.137, 0.120), (0.045, 0.149, 0.137, 0.142)]
    rings = [skull_ring(y, w + puff * 0.7, zf, zb + puff, grow, True) for y, w, zf, zb in rows]
    rings.append(skull_ring(hairline, 0.143 + puff * 0.5, 0.130, 0.138 + puff, grow))
    rings.append(skull_ring((hairline + top) / 2 + 0.018, 0.112 + puff * 0.3, 0.098, 0.112 + puff * 0.6, grow))
    rings.append(skull_ring(top, 0.040, 0.030, 0.044, grow))
    f.loft("hair", [paint] * (len(rings) - 2) + [crown or paint], rings)


def lock(f, paint, points, widths, thick=0.45, out=None, n=4, name="lock"):
    """Strand of hair: flat, pointed where a width is 0. out = direction of its flat side."""
    points = [np.asarray(p, float) for p in points]
    if out is None:
        out = np.mean(points, axis=0) * (1, 0.3, 1)
    radii = [(w, w * thick) for w in widths]
    hide = ("" if widths[0] == 0 else "a") + ("" if widths[-1] == 0 else "b")
    f.tube(name, paint, points, radii, n=n, hint=out, turn=0.0, hide=hide)


def strands(f, paint, items, size=(0.180, 0.206, 0.172), centre=(0, 0, 0), name="strand", start=84, bends=(0.0, 0.34, 0.68, 1.0)):
    """Layered hair that runs from the crown over the head, fringe included.

    items: (azimuth where it starts, azimuth of the tip, elevation of the tip, half width[, flick]).
    Azimuth 0 is the front, 90 the figure's left, 180 the back; elevation 90 is the crown, 0 eye level.
    flick pushes the tip away from the head. bends = where along the way the strand has its corners; a
    late third corner makes a blunt lock. paint may be a list, used in turn.
    """
    size, centre = np.asarray(size), np.asarray(centre)
    for i, (first, last, end, wide, *flick) in enumerate(items):
        points = []
        for k, t in enumerate(bends):
            az, el = np.radians(first + (last - first) * t), np.radians(start + (end - start) * t)
            push = 1.0 + (flick[0] * (0.0, 0.0, 0.35, 1.0)[k] if flick else 0.0) + 0.05 * (t > 0) + 0.012 * (i % 2)
            points.append(centre + size * (np.sin(az) * np.cos(el), np.sin(el), np.cos(az) * np.cos(el)) * push)
        lock(f, paint if isinstance(paint, str) else paint[i % len(paint)], points,
             [wide * 0.55, wide, wide * 0.86, 0], 0.42, out=points[1] + points[2] - 2 * centre, name=name)
    f.stud("crown", paint if isinstance(paint, str) else paint[0], centre + size * (0, 1.008, 0), (0, 1, 0), size[0] * 0.30, 0.016, n=8)


def waves(f, paint, items, swing=0.030, count=6, n=5, thick=0.75, name="wave"):
    """Long zigzag hair: (start, end, half width[, first swing direction]) with start and end as points.

    The strands swing sideways by turns, which gives the stepped outline of heavy curls.
    """
    for i, (start, end, wide, *first) in enumerate(items):
        start, end = np.asarray(start, float), np.asarray(end, float)
        out = unit(((start[0] + end[0]) * 1.2, 0, min(start[2] + end[2], -0.02)))
        side = unit(np.cross(unit(end - start), out))
        way = first[0] if first else (1 if i % 2 else -1)
        points, widths = [], []
        for k in range(count):
            t = k / (count - 1)
            bend = 0.0 if k == 0 else way * swing * (1 if k % 2 else -1) * (1.0 if k < count - 1 else 1.4)
            points.append(start + (end - start) * t + side * bend)
            widths.append(wide * (0.70 if k == 0 else 1.0 if k % 2 else 0.84) * (1 - 0.35 * t))
        widths[-1] = 0
        lock(f, paint if isinstance(paint, str) else paint[i % len(paint)], points, widths, thick, out=out, n=n, name=name)


def temples(f, paint, part=0.018, low=-0.100, wide=0.030):
    """Two locks from the parting down the sides of the face; they take the square corners off the hairline."""
    with f.both_sides():
        lock(f, paint, [(part, 0.150, 0.128), (0.086, 0.094, 0.144), (0.140, 0.010, 0.104), (0.142, low, 0.078)],
             [wide * 0.5, wide, wide * 0.80, 0], 0.40, out=(0.8, 0.25, 1), name="temple")


# ---- body and clothes -----------------------------------------------------------------------------------

def feet(f, paint, sole=None, x=0.105, z=0.022, long=0.088, wide=0.064, top=0.115, shaft=(0.052, 0.056), toe=None):
    """Pair of chunky shoes from the ground to `top`; toe = paint of the band above the sole."""
    with f.both_sides():
        f.rings("boot", [sole or paint, toe or paint, paint], [
            (0.0, wide, long, x, z), (0.026, wide, long, x, z), (0.064, wide * 0.94, long * 0.84, x, z - 0.004),
            (top, *shaft, x * 0.97, z - 0.026),
        ], n=8, square=0.75)


def legs(f, paint, bottom=0.10, top=0.40, x=0.105, radii=(0.048, 0.062, 0.074), knee=None):
    """Pair of legs; knee = paint of a pointed knee plate."""
    middle = (bottom + top) / 2
    with f.both_sides():
        f.rings("leg", paint, [
            (bottom, radii[0], radii[0] * 1.08, x * 0.97, -0.006), (middle, radii[1], radii[1] * 1.08, x * 0.96, 0.0),
            (top, radii[2], radii[2] * 1.1, x * 0.72, 0.0),
        ], n=8, hide="ab")
        if knee:
            f.stud("knee", knee, (x * 0.97, middle, 0.052), (0.1, 0.1, 1), 0.050, 0.034, n=6)


def fist(f, paint, at, axis=(0, 1, 0), side=1, size=1.0, out=(0, 0, 1)):
    """Closed hand around a shaft that runs along `axis`; `out` is where the knuckles point."""
    with f.at(at, aimed(axis, out), size):
        f.rings("hand", paint, [(-0.036, 0.026, 0.028), (-0.024, 0.038, 0.040), (0.022, 0.039, 0.041), (0.036, 0.028, 0.030)], n=7, square=0.8)
        f.gem("thumb", paint, (-side * 0.026, 0.018, 0.030), (side * 0.9, 0.35, 0.3), 0.016, 0.060, n=4)


def palm(f, paint, at, reach, up=(0, 1, 0), side=1, size=1.0):
    """Open hand that carries something: fingers along `reach`, palm towards `up`."""
    ex, ey, ez = frame(reach, up)
    with f.at(at, np.column_stack([ex, ey, ez]), size):
        f.tube("hand", paint, [(0, 0, -0.040), (0, -0.004, 0.0), (0, 0.004, 0.036), (0, 0.022, 0.072)], [(0.022, 0.020), (0.036, 0.016), (0.034, 0.012), (0.020, 0.007)], n=6)
        f.gem("thumb", paint, (side * 0.036, 0.016, 0.004), (side * 0.5, 0.8, 0.5), 0.013, 0.056, n=4)


def arm(f, paint, points, radii, n=7, name="arm", hide="ab"):
    f.tube(name, paint, points, radii, n=n, hint=(0, 0.2, 1), hide=hide)


def bell_sleeve(f, paint, trim, elbow, wrist, start=0.050, end=0.070, drop=0.15, inside=None, n=8):
    """Wide sleeve that opens towards the hand and hangs down behind it."""
    elbow, wrist = np.asarray(elbow, float), np.asarray(wrist, float)
    ex, ey, ez = frame(wrist - elbow)

    def ring(t, r, hang):
        c = elbow + (wrist - elbow) * t
        out = []
        for k in range(n):
            a = 2 * np.pi * (k + 0.5) / n
            p = c + ex * np.cos(a) * r + ey * np.sin(a) * r * 1.05
            if np.sin(a) < 0:
                p = p + np.array([0, -hang * -np.sin(a), 0])
            out.append(p)
        return out

    f.loft("sleeve", [paint, paint, trim, trim, inside or trim], [
        ring(0.0, start, 0), ring(0.55, (start + end) / 2, drop * 0.45), ring(0.80, end, drop * 0.8),
        ring(1.0, end * 1.04, drop), ring(0.995, end * 0.84, drop * 0.90), ring(0.72, end * 0.6, drop * 0.45),
    ], "a")


def stripe(f, paint, points, on, wide=0.012, lift=0.004, back=False, name="stripe"):
    """Flat ribbon laid on the parts called `on`, through (x, y[, half width]) points.

    Put a point on every ring of that part, or the ribbon cuts through the bend.
    """
    for (x0, y0, *w0), (x1, y1, *w1) in zip(points, points[1:]):
        across = np.array((1, 0) if abs(y1 - y0) > abs(x1 - x0) else (0, 1), float)   # cut level, so that pieces join
        a, b = across * (w0[0] if w0 else wide), across * (w1[0] if w1 else wide)
        f.decal(name, paint, [(x0 - a[0], y0 - a[1]), (x1 - b[0], y1 - b[1]), (x1 + b[0], y1 + b[1]), (x0 + a[0], y0 + a[1])], on, lift, back)


def strap(f, paint, start, end, on, wide=0.018, thick=0.010, steps=6, back=False, name="strap"):
    """Belt across the chest: follows the front (or back) of the parts called `on` between two (x, y) points."""
    line = [np.asarray(start, float) + (np.asarray(end, float) - start) * t for t in np.linspace(0, 1, steps)]
    middle = f.surface_points(line, on, 0.0, back)
    along = unit(np.append(line[-1] - line[0], 0))
    across = np.array([-along[1], along[0], 0]) * wide
    out = np.array([0, 0, -1.0 if back else 1.0])
    f.loft(name, paint, [[p - across - out * 0.012, p + across - out * 0.012, p + across + out * thick, p - across + out * thick] for p in middle])


def cape(f, paint, rows, cols=4, thick=0.014, wave=0.0, name="cape"):
    """Hanging cloth. rows: (y, half width, z in the middle, z at the edges), top to bottom.

    paint: name, list per band, or function (band, column) -> name for the outside. wave folds the hem.
    """
    def outer(r, c):
        y, half, zm, ze = rows[r]
        t = 2 * c / cols - 1
        fold = wave * r / (len(rows) - 1) * (1 if c % 2 else -1)
        return np.array([half * t, y, zm + (ze - zm) * t * t + fold])

    if callable(paint):
        pick = paint
    elif isinstance(paint, str):
        def pick(band, column): return paint
    else:
        def pick(band, column): return paint[band]
    rings = []
    for r in range(len(rows)):
        back = [outer(r, c) for c in range(cols + 1)]
        rings.append(back + [p + (0, 0, thick) for p in back[::-1]])
    rings.append(back + back[::-1])
    f.loft(name, lambda band, side: pick(min(band, len(rows) - 2), side if side < cols else 2 * cols - side if side > cols else 0), rings, "ab")


def sash(f, paint, rows, width, thick=0.012, name="sash", tip=0.0):
    """Hanging strip from points (x, y, z); tip makes a point at the end."""
    points = [np.asarray(p, float) for p in rows]
    rings = []
    for i, p in enumerate(points):
        along = unit(points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)])
        out = unit(np.cross(along, (1, 0, 0)))
        if out[2] * (1 if p[2] >= 0 else -1) < 0:
            out = -out
        side = unit(np.cross(along, out))
        w = width[i] if isinstance(width, (list, tuple)) else width
        rings.append([p - side * w, p + side * w, p + side * w + out * thick, p - side * w + out * thick])
    if tip:
        along = unit(points[-1] - points[-2])
        middle = np.mean(rings[-1], axis=0) + along * tip
        rings.append([middle] * 4)
    f.loft(name, paint, rings)


def pauldron(f, plate, trim, side, at=(0.150, 0.632, 0.0), size=1.0, lames=2, axis=(0.80, -0.60, 0.0), spike=0.0):
    """Shoulder guard of overlapping rings around the upper arm; side = 1 left, -1 right."""
    ez = unit((axis[0] * side, axis[1], axis[2]))
    ex, ey, ez = frame(ez, (0, 0, 1))
    at = np.array([at[0] * side, at[1], at[2]])

    def ring(along, r):
        return [at + (ez * along + ex * np.cos(a) * r + ey * np.sin(a) * r * 1.08) * size
                for a in 2 * np.pi * (np.arange(8) + 0.5) / 8]

    f.loft("pauldron", [plate, plate, trim, trim], [ring(-0.050, 0.030), ring(-0.030, 0.074), ring(0.030, 0.098), ring(0.044, 0.100), ring(0.046, 0.080)], "a")
    for k in range(lames):
        a = 0.036 + 0.036 * k
        f.loft("lame", [plate, trim], [ring(a, 0.086 - 0.008 * k), ring(a + 0.034, 0.090 - 0.010 * k), ring(a + 0.042, 0.090 - 0.010 * k)], "a")
    if spike:
        f.stud("pauldron_spike", trim, at + (-ez * 0.030 + np.array([0, 0.060, 0])) * size, (side * 0.45, 1, 0), 0.030 * size, spike, n=5)


def buckle(f, paint, hole, at, half=(0.030, 0.027), ex=(1, 0, 0), ey=(0, 1, 0), thick=0.020):
    """Square frame with the strap showing inside."""
    ez = unit(np.cross(ex, ey))
    for name, colour, k, base, high in (("buckle", paint, 1.0, 0.0, thick), ("buckle_hole", hole, 0.55, thick * 0.5, thick * 0.6)):
        a, b = half[0] * k, half[1] * k
        f.plate(name, colour, [(-a, -b), (a, -b), (a, b), (-a, b)], np.asarray(at, float) + ez * base, ex, ey, high)


def belt(f, paint, metal=None, y=0.440, rx=0.125, rz=0.100, high=0.040, n=12):
    f.rings("belt", paint, [(y - high / 2, rx, rz), (y + high / 2, rx, rz)], n=n, square=0.9)
    if metal:
        buckle(f, metal, paint, (0, y, rz - 0.010), thick=0.024)


def tiers(f, name, paints, rows, lip=0.010, n=12, square=0.92, hide="ab"):
    """Armour of overlapping hoops, or a skirt in steps. rows: (y, rx, rz) from the bottom up.

    Every hoop runs from one row to the next and stands out by `lip` at its lower edge.
    """
    levels, colours = [], []
    for i in range(len(rows) - 1):
        (y0, x0, z0), (y1, x1, z1) = rows[i], rows[i + 1]
        levels += [(y0, x0 + lip, z0 + lip), (y1, x1, z1)]
        colours += [paints[i % len(paints)]] * 2
    f.rings(name, colours[:-1], levels, n=n, square=square, hide=hide)


def tassets(f, paint, trim, count=8, y=0.425, rx=0.130, rz=0.104, wide=0.050, long=0.110, flare=0.35, skip=(), tip=0.014):
    """Hanging plates around the hips, the first one in front. trim colours the lower edge."""
    for i in range(count):
        if i in skip:
            continue
        a = 2 * np.pi * i / count + np.pi / 2
        out = unit((np.cos(a) / rx, 0, np.sin(a) / rz))
        side = unit(np.cross((0, 1, 0), out))
        down = unit((out[0] * flare, -1, out[2] * flare))
        top = np.array([rx * np.cos(a), y, rz * np.sin(a)]) + out * (0.004 if i % 2 else 0.0)
        cut = long * 0.80
        for name, colour, outline in (
            ("tasset", paint, [(-wide * 0.76, 0), (wide * 0.76, 0), (wide * 0.95, -cut), (-wide * 0.95, -cut)]),
            ("tasset_trim", trim, [(-wide * 0.95, -cut), (wide * 0.95, -cut), (wide, -long), (0, -long - tip), (-wide, -long)]),
        ):
            f.plate(name, colour, outline, top, side, -down, 0.018, 0.0)


# ---- gear ------------------------------------------------------------------------------------------------
# Weapons stand upright with the grip at the origin; place them with `with f.at(hand, aimed(direction, front)):`

def blade(f, paint, outline, thick, name="blade", edge=None, keep=0.55):
    """Flat body with a sharp rim: outline in x and y, thickest in the middle."""
    outline = np.asarray(outline, float)
    middle = outline.mean(axis=0)

    def level(grow, z):
        return [np.array([*(middle + (p - middle) * grow), z]) for p in outline]

    f.loft(name, edge or paint, [level(keep, -thick), level(1.0, 0.0), level(keep, thick)])


def crescent(f, paint, size, thick=0.016, open=70, name="crescent"):
    """Moon in the x-y plane around the origin, open towards +X."""
    points, radii = [], []
    for t in np.linspace(-1, 1, 7):
        a = np.radians(180 + t * (180 - open))
        points.append((np.cos(a) * size, np.sin(a) * size, 0))
        radii.append((size * 0.34 * (1 - t * t), thick * (1 - t * t)))
    f.tube(name, paint, points, radii, n=4, hint=(0, 0, 1), turn=0.0)


def sword(f, steel, guard, grip, length=0.50, wide=0.034, thick=0.012, handle=0.09, span=0.075, core=None):
    """Straight sword; the hand holds the middle of the handle."""
    h = handle / 2
    f.tube("grip", grip, [(0, -h, 0), (0, h, 0)], [0.013, 0.013], n=5, hide="ab")
    f.gem("pommel", guard, (0, -h - 0.012, 0), (0, 1, 0), 0.022, 0.046, n=6)
    f.rings("guard", guard, [(h - 0.004, span * 0.92, 0.014), (h + 0.006, span, 0.018), (h + 0.022, span * 0.9, 0.014)], n=8, square=0.7)

    def ring(y, w, t):
        return [np.array(p) for p in ((w, y, 0), (0, y, t), (-w, y, 0), (0, y, -t))]

    y0, y1 = h + 0.018, h + 0.018 + length
    f.loft("blade", steel if core is None else (lambda band, side: core if side % 2 else steel), [
        ring(y0, wide * 0.92, thick), ring(y0 + length * 0.78, wide, thick * 0.9), ring(y1, 0, 0)], "a")


def pole(f, paint, cap, low, high, radius=0.0155, n=6, bands=()):
    """Shaft from y = low to y = high with a cap at the foot; bands = heights of rings."""
    f.tube("pole", paint, [(0, low, 0), (0, high, 0)], [radius, radius], n=n, hide="b")
    f.tube("pole_cap", cap, [(0, low, 0), (0, low + 0.034, 0)], [radius * 1.35, radius * 1.35], n=n)
    for y in bands:
        f.tube("pole_band", cap, [(0, y - 0.011, 0), (0, y + 0.011, 0)], [radius * 1.5, radius * 1.5], n=n)


def tassel(f, paint, cap, at, long=0.090, wide=0.022, name="tassel"):
    """Hanging tassel; `at` is its upper end."""
    x, y, z = at
    f.rings(name, [cap, cap, paint], [(y, wide * 0.4, wide * 0.4, x, z), (y - long * 0.22, wide * 0.66, wide * 0.66, x, z), (y - long * 0.30, wide * 0.62, wide * 0.62, x, z), (y - long, wide, wide, x, z)], n=6, hide="b")


def knot(f, paint, at, normal, size=0.030, loops=4, heart=None):
    """Flat knot of loops: ribbon bows, cord flowers."""
    ex, ey, ez = frame(normal)
    at = np.asarray(at, float)
    for k in range(loops):
        a = 2 * np.pi * (k + 0.5) / loops
        d = ex * np.cos(a) + ey * np.sin(a)
        f.tube("knot", paint, [at, at + d * size * 0.75 + ez * size * 0.15, at + d * size * 1.25], [(0.0, 0.0), (size * 0.44, size * 0.24), (0.0, 0.0)], n=4, hint=ez, turn=0.0)
    f.stud("knot_heart", heart or paint, at + ez * size * 0.12, normal, size * 0.36, size * 0.30, n=5)


def flower(f, petal, heart, at, normal, size=0.040, petals=5):
    ex, ey, ez = frame(normal)
    at = np.asarray(at, float)
    for k in range(petals):
        a = 2 * np.pi * k / petals + 0.3
        d, s = ex * np.cos(a) + ey * np.sin(a), -ex * np.sin(a) + ey * np.cos(a)
        f.add("petal", petal, [at, at + d * size * 0.7 + s * size * 0.62 + ez * size * 0.25, at + d * size * 1.15 + ez * size * 0.2, at + d * size * 0.7 - s * size * 0.62 + ez * size * 0.25, at + d * size * 0.6 + ez * size * 0.55],
              [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (0, 3, 2, 1)], [4])
    f.stud("flower_heart", heart, at + ez * size * 0.2, normal, size * 0.36, size * 0.42, n=5)


# ---- additions for the class figures ---------------------------------------------------------------------

def bald_head(f, skin="skin", rows=SKULL, top=0.176, ears=True, nose=True):
    """Head with a closed crown, for people without a hair cap. rows as in SKULL."""
    y, wide, front, back = rows[-1]
    rings = [skull_ring(*row) for row in rows]
    rings.append(skull_ring(top, wide * 0.50, front * 0.50, back * 0.50))
    f.loft("head", skin, rings)
    if nose:
        f.stud("nose", skin, (0, -0.045, 0.133), (0, 0.15, 1), 0.012, 0.014, n=4)
    if ears:
        with f.both_sides():
            f.gem("ear", skin, (0.150, -0.022, 0.004), (0.35, 1, -0.2), 0.018, 0.070, n=4)


def drape(f, name, paint, rows, n=12, zigzag=0.0, hide="ab"):
    """Cloth around the body whose edge may hang lower in front, behind or at the sides: mantles, cowls, hems.

    rows: (y in front, y at the sides, y behind, half width, depth in front, depth behind[, centre z]).
    zigzag moves every second point of the first row up, which gives a torn or pointed edge.
    """
    rings = []
    for r, (front, side, back, wide, near, far, *cz) in enumerate(rows):
        ring = []
        for i in range(n):
            a = 2 * np.pi * (i + 0.5) / n
            c, s = np.cos(a), np.sin(a)
            y = side * c * c + (front if s > 0 else back) * s * s + (zigzag if r == 0 and i % 2 else 0.0)
            ring.append(np.array([wide * c, y, (near if s > 0 else far) * s + (cz[0] if cz else 0.0)]))
        rings.append(ring)
    f.loft(name, paint, rings, hide)


def curved_blade(f, steel, core, rows, name="blade", hide="a"):
    """Blade that bends in the y-z plane. rows: (y, z, half width, half thickness), 0 width at the tip."""
    rings = [[np.array(p) for p in ((0, y, z + w), (-t, y, z), (0, y, z - w), (t, y, z))] for y, z, w, t in rows]
    f.loft(name, lambda band, side: steel if side in (0, 3) else core, rings, hide)


def plain_face(f, iris, brow, dark="dark", white="white", x=0.054, y=-0.012, wide=0.031, open=0.023, slant=0.10, frown=0.006, thick=0.015, round=0.0125):
    """Eyes and brows without lashes, for weathered faces; the mouth is left to the figure.

    wide, open: half width and height of the eye; slant: how much it rises outwards; frown: how far the
    brow dips towards the nose; thick: height of the brow; round: radius of the iris
    """
    def shape(points, sx=1):
        return [(sx * (x + px), y + py + slant * px) for px, py in points]

    top = open * 0.72
    with f.both_sides():
        f.decal("eye_white", white, shape([(-wide, -open * 0.10), (-wide * 0.55, -open * 0.85), (wide * 0.5, -open * 0.85), (wide, -open * 0.05), (wide * 0.92, top), (-wide * 0.85, top)]), "head", 0.003)
        low = min(round * 1.15, open * 0.80)
        f.decal("iris", iris, shape([(-round, top), (-round, -low * 0.35), (-round * 0.55, -low), (round * 0.55, -low), (round, -low * 0.35), (round, top)]), "head", 0.005)
        f.decal("pupil", dark, shape([(-round * 0.45, top * 0.9), (-round * 0.45, -low * 0.4), (round * 0.45, -low * 0.4), (round * 0.45, top * 0.9)]), "head", 0.0065)
        f.decal("lid", dark, shape([(-wide * 1.08, top * 0.55), (wide * 1.12, top * 0.75), (wide * 1.02, top + 0.007), (-wide * 0.85, top + 0.006)]), "head", 0.008)
        b = open + 0.012
        f.decal("brow", brow, shape([(-wide * 1.15, b - frown), (wide * 0.35, b + frown * 0.6), (wide * 1.35, b + frown * 0.3), (wide * 0.40, b + frown * 0.6 + thick), (-wide * 1.05, b - frown + thick)]), "head", 0.0085)
    for sx in (-1, 1):
        f.decal("glint", white, oval(sx * x - round * 0.45, y + open * 0.18, round * 0.36, round * 0.42, 4), "head", 0.010)


# ---- additions for the older cast: plate armour, cloaks, shields, tousled hair -----------------------------

def boots(f, paint, sole, toe=None, x=0.120, z=0.024, long=0.104, wide=0.080, top=0.112, shaft=(0.056, 0.060)):
    """Heavy boots on a flat sole; toe = paint of the cap over the front."""
    def pick(band, side):
        return sole if band == 0 else toe if toe and side < 3 and band < 3 else paint
    with f.both_sides():
        f.rings("boot", pick, [
            (0.0, wide, long, x, z), (0.028, wide, long, x, z), (0.062, wide * 0.93, long * 0.90, x, z - 0.002), (0.084, wide * 0.80, long * 0.66, x, z - 0.010),
            (top, *shaft, x * 0.98, z - 0.028),
        ], n=8, square=0.78)


def greaves(f, plate, shade, trim, x=0.118, low=0.096, top=0.252, wide=0.072, knee=0.262, gem=None):
    """Shin plates with a rim above the boot and a pointed knee plate; gem = paint of a stone on the knee."""
    with f.both_sides():
        f.rings("greave", lambda band, side: trim if band in (0, 1, 3) else shade if side in (0, 3, 6) else plate, [
            (low, wide * 1.02, wide * 1.10, x, -0.004), (low + 0.026, wide * 0.98, wide * 1.06, x, -0.004), (low + 0.028, wide * 0.80, wide * 0.88, x, -0.004),
            (top - 0.028, wide * 1.02, wide * 1.10, x * 0.99, 0.0), (top, wide * 1.06, wide * 1.14, x * 0.99, 0.0),
        ], n=8, hide="ab")
        k = wide / 0.072
        f.plate("knee_rim", trim, [(-0.056 * k, 0.030), (-0.062 * k, 0.004), (0, -0.062), (0.062 * k, 0.004), (0.056 * k, 0.030), (0, 0.062)], (x, knee, wide * 0.92), (1, 0, 0), (0, 1, 0), 0.018)
        f.add("knee", [plate, shade, shade, plate, plate], [(x + a * k, knee + b, wide * 0.92 + c) for a, b, c in ((-0.044, 0.004, 0.018), (0, -0.036, 0.018), (0.044, 0.004, 0.018), (0, 0.046, 0.018), (0, 0.006, 0.040))],
              [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)], [4])
        if gem:
            star(f, gem, gem, (x, knee + 0.004, wide * 0.92 + 0.030), (0, 0, 1), 2, 0.026, 0.016, 0.018)


def star(f, paint, shade, at, normal, points=8, outer=0.080, inner=0.032, height=0.016, tall=1.0, short=0.74, up=(0, 1, 0), name="star"):
    """Raised star whose rays have a light and a dark side. points = 2 gives a diamond, 4 a compass star.

    With 8 points every second ray is shorter by `short`; tall stretches the star along `up`.
    """
    ex, ey, ez = frame(normal, up)
    at, rim = np.asarray(at, float), []
    for k in range(2 * points):
        a = np.pi * k / points
        r = inner if k % 2 else outer * (short if points > 4 and k % 4 else 1.0)
        rim.append(at + ex * np.sin(a) * r + ey * np.cos(a) * r * tall)
    n = len(rim)
    f.add(name, [paint if k % 2 else shade for k in range(n)] + [paint], rim + [at + ez * height], [*[(k, (k + 1) % n, n) for k in range(n)], tuple(range(n))[::-1]], [n])


def tabard(f, cloth, trim, top, low, wide=0.052, flare=1.12, tip=0.034, z=(0.112, 0.142), rim=0.011, mark=None):
    """Cloth panel with a border and a pointed end that hangs from the belt; z = in front of the body at top and end."""
    slope = unit((0, top - low, z[0] - z[1]))
    long = np.hypot(top - low, z[1] - z[0])
    base = (0, top, z[0])
    f.plate("tabard_rim", trim, [(-wide, 0), (wide, 0), (wide * flare, -long + tip), (0, -long), (-wide * flare, -long + tip)], base, (1, 0, 0), slope, 0.014)
    f.plate("tabard", cloth, [(-wide + rim, 0), (wide - rim, 0), (wide * flare - rim, -long + tip + rim * 0.7), (0, -long + rim * 1.4), (-wide * flare + rim, -long + tip + rim * 0.7)], np.asarray(base) + (0, 0, 0.006), (1, 0, 0), slope, 0.012)
    if mark:
        star(f, mark, mark, np.asarray(base) - slope * (long * 0.66) + (0, 0.004, 0.017), (0, 0.1, 1), 2, 0.034, 0.017, 0.012)


def cuirass(f, plate, shade, trim=None, rows=((0.436, 0.116, 0.098), (0.500, 0.122, 0.106), (0.575, 0.150, 0.122), (0.632, 0.138, 0.102), (0.676, 0.080, 0.068)), n=12, wedge=(0.108, 0.606, 0.560)):
    """Breastplate in facets; wedge = (half width, outer height, middle height) of a trim in the shape of a V."""
    f.rings("chest", lambda band, side: shade if side in (0, 4, 5, 7, 10, 11) or band == 0 else plate, list(rows), n=n, hide="ab")
    if trim:
        w, y0, y1 = wedge
        for sx in (-1, 1):
            f.decal("wedge", trim, [(0, y1 - 0.012), (sx * w * 0.5, (y0 + y1) / 2 - 0.010), (sx * w * 0.5, (y0 + y1) / 2 + 0.010), (0, y1 + 0.012)], "chest", 0.007)
            f.decal("wedge", trim, [(sx * w * 0.5, (y0 + y1) / 2 - 0.010), (sx * w, y0 - 0.007), (sx * w, y0 + 0.007), (sx * w * 0.5, (y0 + y1) / 2 + 0.010)], "chest", 0.007)


def plated_arm(f, under, plate, trim, skin, elbow, hand, side=1, shoulder=(0.146, 0.606, 0.0), axis=(0, 1, 0), out=(0, 0, 1), grip=1.15, thick=1.0):
    """Upper arm, forearm guard with two rims and a fist. side = 1 left, -1 right (then elbow and hand have x < 0)."""
    shoulder, elbow, hand = np.array(shoulder) * (side, 1, 1), np.asarray(elbow, float), np.asarray(hand, float)
    arm(f, under, [shoulder, elbow, elbow + (hand - elbow) * 0.30], [0.052 * thick, 0.056 * thick, 0.048 * thick])
    d = hand - elbow
    f.tube("vambrace", [trim, plate, trim], [elbow + d * t for t in (0.02, 0.20, 0.62, 0.78)], [0.062 * thick, 0.061 * thick, 0.050 * thick, 0.054 * thick], n=8)
    fist(f, skin, hand, axis, side, grip, out)


def cloak(f, cloth, shade, trim, inside, rows, edge=0.10, folds=4, wave=0.012, thick=0.014, hem=True, name="cloak"):
    """Long cloak with a border along the edges and the hem and a lining.

    rows as in cape: (y, half width, z in the middle, z at the edges), top to bottom; with hem the last band is trim.
    """
    ts = [-1.0, *np.linspace(-1 + edge, 1 - edge, folds + 1), 1.0]
    m, last = len(ts) - 1, len(rows) - 2

    def outer(r, c):
        y, half, zm, ze = rows[r]
        bend = wave * r / (len(rows) - 1) * (1 if c % 2 else -1) * (0 < c < m)
        return np.array([half * ts[c], y, zm + (ze - zm) * ts[c] ** 2 + bend])

    def pick(band, side):
        if side > m:
            return inside
        if side in (0, m - 1, m) or (hem and band >= last):
            return trim
        return shade if (side + (side > m / 2)) % 2 else cloth
    rings = []
    for r in range(len(rows)):
        back = [outer(r, c) for c in range(m + 1)]
        rings.append(back + [p + (0, 0, thick) for p in back[::-1]])
    rings.append(back + back[::-1])
    f.loft(name, pick, rings, "ab")


def cowl(f, cloth, shade, front=0.596, side=0.656, back=0.500, wide=0.190, near=0.136, far=0.156, neck=0.700, dip=0.030, trim=None):
    """Thrown-back hood: folds around the neck, pointed between the shoulder blades."""
    rows = [(front, side, back, wide, near, far, -0.012), (front + 0.050, side + 0.034, back + 0.096, wide * 0.94, near * 0.96, far * 0.98, -0.010),
            (front + 0.056, side + 0.044, neck - 0.066, wide * 0.70, near * 0.80, far * 0.80, -0.004), (neck - dip, neck + 0.006, neck + 0.004, wide * 0.62, near * 0.80, far * 0.74, -0.004),
            (neck - dip - 0.012, neck, neck - 0.004, wide * 0.48, near * 0.56, far * 0.54, 0.0)]
    if trim:
        rows.insert(0, tuple(v - (0.018 if i < 3 else 0) for i, v in enumerate(rows[0])))
    first = 1 if trim else 0
    drape(f, "cowl", lambda band, i: trim if band < first else shade if (band + i // 2) % 2 or band - first == 1 else cloth, rows, n=12)


def standing_collar(f, cloth, trim, low=0.664, high=0.744, wide=0.082, deep=0.076, flare=0.016):
    """Stiff collar with a rim, a little lower in front so that the chin stays free."""
    drape(f, "collar", [cloth, trim, trim], [
        (low, low, low, wide, deep, deep), (high - 0.034, high - 0.018, high - 0.014, wide + flare * 0.7, deep + flare * 0.7, deep + flare * 0.7),
        (high - 0.018, high, high + 0.002, wide + flare, deep + flare, deep + flare), (high - 0.024, high - 0.006, high - 0.004, wide * 0.80, deep * 0.80, deep * 0.80),
    ], n=10)


def shield(f, outline, field, rim, back, at, normal, border=0.16, thick=0.022, up=(0, 1, 0), shade=None, grow=1.0):
    """Board with a raised rim. outline: (x, y) around its middle, times `grow`. Returns (place, axes, size) for an emblem:

        with f.at(*shield(...)): star(f, ..., (0, 0, 0), (0, 0, 1))
    """
    ex, ey, ez = frame(normal, up)
    turn, at = np.column_stack([ex, ey, ez]), np.asarray(at, float)
    outline = np.asarray(outline, float) * grow
    with f.at(at, turn):
        f.plate("shield_rim", rim, outline, (0, 0, 0), (1, 0, 0), (0, 1, 0), thick, 0.007)
        f.plate("shield_back", back, outline * (-0.97, 0.97), (0, 0, 0), (-1, 0, 0), (0, 1, 0), 0.008)
        inner = outline * (1 - border)
        n = len(inner)
        f.add("shield", [shade if shade and k % 2 else field for k in range(n)] + [field], [(x, y, thick) for x, y in inner] + [(0, 0, thick + 0.012)], [*[(k, (k + 1) % n, n) for k in range(n)], tuple(range(n))[::-1]], [n])
    return at + ez * (thick + 0.010), turn, grow


HEATER = ((-0.108, 0.120), (0.0, 0.172), (0.108, 0.120), (0.108, 0.0), (0.070, -0.106), (0.0, -0.176), (-0.070, -0.106), (-0.108, 0.0))


def wisps(f, paints, items, size=(0.176, 0.200, 0.170), thick=0.46, name="wisp"):
    """Curved tufts that leave the head. items: (azimuth of root, of tip, elevation of root, middle, tip, half width, reach
    [, paint]).

    Azimuth 0 is the front, 90 the figure's left; reach 1.0 lies on the hair, 1.4 sticks far out. A paint may be a
    list of three for root, middle and tip.
    """
    size = np.asarray(size)
    spot = lambda az, el, push: size * (np.sin(az) * np.cos(el), np.sin(el), np.cos(az) * np.cos(el)) * push
    for i, (a0, a1, e0, em, e1, wide, reach, *own) in enumerate(items):
        a0, a1, e0, em, e1 = np.radians((a0, a1, e0, em, e1))
        points = [spot(a0, e0, 0.98), spot(a0 + (a1 - a0) * 0.35, e0 * 0.35 + em * 0.65, 1.10), spot(a0 + (a1 - a0) * 0.7, em, 1.06 + (reach - 1.0) * 0.45), spot(a1, e1, reach)]
        lock(f, own[0] if own else paints if isinstance(paints, str) else paints[i % len(paints)], points, [wide * 0.6, wide, wide * 0.80, 0], thick, out=points[1], name=name)


def tousled(f, paints, front=(), size=(0.176, 0.200, 0.170), sides=1.50, top=1.34, nape=1.16, wide=0.062, curl=12, lean=8, cap="hair_dark", hairline=0.100, low=-0.040, skip=(), extra=()):
    """Short wild hair: a cap, `front` wisps for the fringe, tips that flare out over the ears, a row on top and one at the nape.

    sides, top, nape: how far the tips reach; curl: how much the side tips turn up; lean: twist of all tips.
    """
    hair_cap(f, cap, grow=0.012, puff=0.006, hairline=hairline, nape=low)
    items = list(front)
    items += [(a, a + lean * (1 if a < 180 else -1), 66, 24 - 16 * (k % 2), curl - 16 * (k % 2), wide, sides * (1 if k % 2 == 0 else 0.92)) for k, a in enumerate((76, 100, 132, 164, 196, 228, 260, 284)) if k not in skip]
    items += [(a, a, 14, -22, -40, wide * 0.9, nape) for a in (118, 148, 180, 212, 242)]
    items += [(a, a + lean, 84, 50, 46, wide, top) for a in (60, 122, 180, 238, 300)]
    wisps(f, paints, [*items, *extra], size)
    f.stud("crown", paints[0] if isinstance(paints[0], str) else paints[0][0], size * np.array((0, 0.99, 0)), (0, 1, 0), size[0] * 0.42, 0.022, n=8)


def grin(f, lip, dark="dark", white="white", y=-0.084, wide=0.040, deep=0.030, tongue=None):
    """Open laughing mouth with the upper teeth."""
    f.decal("mouth", dark if tongue else lip, [(-wide, y + 0.010), (-wide * 0.62, y - deep * 0.72), (0, y - deep), (wide * 0.62, y - deep * 0.72), (wide, y + 0.010)], "head", 0.004)
    f.decal("teeth", white, [(-wide * 0.86, y + 0.009), (-wide * 0.70, y - 0.003), (wide * 0.70, y - 0.003), (wide * 0.86, y + 0.009)], "head", 0.006)
    if tongue:
        f.decal("tongue", tongue, [(-wide * 0.40, y - deep * 0.72), (0, y - deep * 0.92), (wide * 0.40, y - deep * 0.72), (0, y - deep * 0.44)], "head", 0.006)


def mouth_line(f, lip, points, thick=0.0035, lift=0.005):
    """Closed mouth as a drawn line through (x, y) points."""
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        f.decal("mouth", lip, [(x0, y0 - thick), (x1, y1 - thick), (x1, y1 + thick), (x0, y0 + thick)], "head", lift)


def neck(f, skin, under=None, high=0.735):
    """Neck between collar and chin, with the edge of an undershirt."""
    f.rings("neck", [under or skin, skin], [(0.640, 0.084, 0.070), (0.692, 0.062, 0.058), (high, 0.050, 0.050, 0, 0.006)], n=8, hide="ab")


def whiskers(f, paint, goatee=0.060, wide=0.056, droop=0.004, thick=0.013, y=-0.068):
    """Moustache of two locks and a pointed chin beard of the given length."""
    with f.both_sides():
        lock(f, paint, [(0.0, y, 0.140), (wide * 0.5, y - 0.005, 0.143), (wide, y - droop, 0.124)], [thick * 0.6, thick, 0], 0.7, out=(0, 0.2, 1), name="moustache")
    if goatee:
        lock(f, paint, [(0, -0.112, 0.128), (0, -0.140, 0.130), (0, -0.146 - goatee, 0.126)], [0.018, 0.026, 0], 0.7, out=(0, 0, 1), name="goatee")


def disc(rx, ry, n=12):
    """Outline of a round or oval shield."""
    return [(rx * np.sin(2 * np.pi * (k + 0.5) / n), ry * np.cos(2 * np.pi * (k + 0.5) / n)) for k in range(n)]


def spear_head(f, light, shade, y, long=0.190, wide=0.044, thick=0.018, low=0.30, name="spear"):
    """Broad leaf-shaped point on top of a pole, its widest place at `low` of the length."""
    f.loft(name, lambda band, side: light if side in (0, 1) else shade, [[np.array(p) for p in ((w, h, 0), (0, h, t), (-w, h, 0), (0, h, -t))]
           for h, w, t in ((y, wide * 0.30, thick * 0.8), (y + long * low, wide, thick), (y + long, 0.0, 0.0))], "a")


def earrings(f, paint, y=-0.086, size=0.020):
    """Small rings under the ears."""
    with f.both_sides():
        f.tube("earring", paint, [(0.146, y + size, 0.040), (0.150, y, 0.040 + size), (0.150, y - size, 0.040), (0.150, y, 0.040 - size), (0.146, y + size, 0.0399)], [0.006] * 5, n=4, hint=(1, 0, 0), hide="ab")


def hood(f, cloth, shade, trim, inside, wide=0.178, top=0.226, low=-0.176, near=0.132, far=-0.190, open_wide=0.146, open_top=0.150, peak=0.0):
    """Raised hood around the head (use it inside `in_head`): a pointed opening with a border, closed behind."""
    def ring(z, w, hi, lo):
        middle, half = (hi + lo) / 2, (hi - lo) / 2
        return [np.array([w * np.cos(a) * (0.86 if np.sin(a) < -0.5 else 1.0), middle + half * np.sin(a) + peak * (np.sin(a) > 0.95), z - (0.030 if np.sin(a) < -0.5 else 0.0)]) for a in 2 * np.pi * (np.arange(12) + 0.0) / 12]
    f.loft("hood", lambda band, side: inside if band == 0 else trim if band in (1, 2) else shade if side in (0, 5) or (side + band) % 4 == 0 else cloth, [
        ring(near - 0.080, open_wide * 0.96, open_top - 0.004, low + 0.030), ring(near, open_wide, open_top, low + 0.020), ring(near + 0.006, open_wide + 0.022, open_top + 0.030, low - 0.002),
        ring(near - 0.012, open_wide + 0.030, open_top + 0.042, low - 0.008), ring(0.020, wide + 0.010, top, low), ring(-0.090, wide * 0.97, top - 0.022, low + 0.004),
        ring(far + 0.024, wide * 0.66, top * 0.50, low + 0.010), ring(far - 0.006, wide * 0.24, top * 0.02, low + 0.060),
    ], "a")


def bow(f, wood, grip, string, up=0.50, down=0.44, deep=0.075, wide=0.021, bands=None, tips=None):
    """Bow in the x-y plane, the hand at the origin; it bends towards -X and the string runs at +X."""
    curve = ((0.0, 0.0), (0.13, -0.10), (0.36, 0.10), (0.66, 0.42), (0.88, 0.92), (1.0, 0.86))
    for sign, long in ((1, up), (-1, down)):
        points = [(deep * x, sign * (0.040 + (long - 0.040) * t), 0) for t, x in curve]
        f.tube("bow", [wood] * 4 + [tips or wood], points, [(wide * 0.80, wide * 0.9), (wide * 1.1, wide), (wide * 1.15, wide), (wide, wide * 0.9), (wide * 0.72, wide * 0.7), (wide * 0.40, wide * 0.4)], n=6, hint=(0, 0, 1))
        if bands:
            for k in (1, 3):
                p, q = np.array(points[k]), np.array(points[k + 1])
                f.tube("bow_band", bands, [p + (q - p) * 0.02, p + (q - p) * 0.28], [wide * 1.42, wide * 1.36], n=6, hint=(0, 0, 1))
    f.tube("bow_grip", grip, [(0, -0.062, 0), (0, 0.062, 0)], [wide * 1.05, wide * 1.05], n=6, hint=(0, 0, 1))
    x = deep * 0.90
    f.tube("bow_string", string, [(x, -down * 0.93, 0), (x, up * 0.93, 0)], [0.0045, 0.0045], n=4, hint=(0, 0, 1), hide="ab")


def quiver(f, leather, rim, shaft, feather, at, up, long=0.270, wide=0.044, arrows=5, front=(0, 0, -1)):
    """Quiver with arrows; `at` is the middle of its mouth, `up` the direction of the arrows."""
    with f.at(at, aimed(up, front)):
        f.rings("quiver", [rim, leather, rim, "dark"], [(-long, wide * 0.72, wide * 0.72), (-long + 0.020, wide * 0.78, wide * 0.78), (-0.024, wide, wide), (0.0, wide * 1.10, wide * 1.10), (-0.006, wide * 0.72, wide * 0.72)], n=8)
        for k in range(arrows):
            a = 2 * np.pi * k / arrows
            x, z, h = wide * 0.52 * np.cos(a), wide * 0.52 * np.sin(a), 0.086 + 0.020 * (k % 3)
            f.tube("arrow", shaft, [(x, -0.010, z), (x * 1.3, h, z * 1.3)], [0.006, 0.006], n=3, hide="ab")
            with f.at((x * 1.28, h - 0.012, z * 1.28), turned(y=50 * k)):
                f.gem("fletching", feather, (0, 0, 0), (0, 1, 0), 0.019, 0.078, n=4, waist=0.55)


def book(f, cover, trim, page, at, facing, size=1.0, spread=20, gem=None):
    """Open book; `facing` is where the pages look. Its covers are held together by the spine."""
    ex, ey, ez = frame(facing, (0, 1, 0.3))
    with f.at(at, np.column_stack([ex, ey, ez]), size):
        with f.both_sides():
            with f.at((0.004, 0, 0), turned(y=-spread)):
                f.box("cover", cover, (0.060, 0, -0.004), (0.060, 0.078, 0.007))
                f.loft("pages", page, [[np.array(p) for p in ((x, -0.066, 0.002), (x, 0.066, 0.002), (x, 0.066, z), (x, -0.066, z))] for x, z in ((0.0, 0.016), (0.030, 0.030), (0.110, 0.014))], "a")
                for y in (-0.064, 0.064):
                    f.box("corner", trim, (0.106, y, -0.004), (0.018, 0.018, 0.010))
                if gem:
                    star(f, gem, gem, (0.060, 0, -0.011), (0, 0, -1), 2, 0.036, 0.022, 0.012)
        f.box("spine", trim, (0, 0, -0.006), (0.010, 0.080, 0.009))


def crystal(f, light, middle, dark, at, up=(0, 1, 0), high=0.170, wide=0.042, n=6, waist=0.42):
    """Tall cut stone with sides in three shades."""
    ex, ey, ez = aimed(up).T
    at = np.asarray(at, float)
    rings = [[at + ey * y + (ex * np.cos(a) + ez * np.sin(a)) * r for a in 2 * np.pi * np.arange(n) / n] for y, r in ((0.0, wide * 0.30), (high * waist, wide), (high, 0.0))]
    f.loft("crystal", lambda band, side: (light, middle, dark)[(band + side) % 3], rings)


# ---- additions for the older cast, second part: fur, beards, goblins, helmets, horses --------------------------

def fur_mantle(f, light, dark, y=0.640, wide=0.206, deep=0.136, first=24, counts=(13, 11), drop=0.082, back=0.040, width=0.052, n=12):
    """Fur over the shoulders, open in front: a shell with two rows of pointed tufts.

    first: how many degrees from the front the fur begins; drop: length of the tufts; back: how much longer they get behind.
    """
    s0, d0 = wide / 0.206, deep / 0.136
    f.rings("fur_shell", [dark, light, dark], [(y - 0.070, wide, deep, 0, -0.030), (y - 0.006, wide * 0.95, deep * 0.93, 0, -0.026), (y + 0.050, wide * 0.68, deep * 0.74, 0, -0.014), (y + 0.072, wide * 0.45, deep * 0.59, 0, -0.008)], n=n, fold=[0.05, 0.03, 0.02, 0], hide="ab")
    for row, count in enumerate(counts):
        r, begin, long, high = -0.050 * row, first + 14 * row, drop - 0.012 * row, y + 0.052 * row
        for i in range(count):
            a = np.radians(begin + (360 - 2 * begin) * i / (count - 1))
            s, c = np.sin(a), np.cos(a)
            top = np.array([s * (0.150 + r) * s0, high + 0.030, c * (0.104 + r * 0.5) * d0 - 0.024])
            mid = np.array([s * (0.212 + r) * s0, high - 0.020, c * (0.142 + r * 0.5) * d0 - 0.030])
            low = mid + (s * 0.022, -long - back * max(0.0, -c) ** 3 * (row == 0), c * 0.018)
            lock(f, light if (i + row) % 2 else dark, [top, mid, low], [0.034, width, 0], 0.55, out=(s, 0.6, c), name="fur")


def beard(f, light, dark, rows=((-0.104, 0.124, 0.142, 0.060), (-0.150, 0.118, 0.156, 0.050), (-0.204, 0.076, 0.146, 0.064), (-0.250, 0.022, 0.122, 0.096))):
    """Full beard around the jaw. rows: (y, half width, front, back), top to bottom."""
    ring = lambda y, w, zf, zb: [np.array([x * w, y, z]) for x, z in ((0.42, zf), (0.86, zf * 0.72 + zb * 0.28), (1.0, zb), (0.6, zb - 0.030), (-0.6, zb - 0.030), (-1.0, zb), (-0.86, zf * 0.72 + zb * 0.28), (-0.42, zf))]
    f.loft("beard", lambda band, side: light if side % 2 else dark, [ring(*row) for row in rows])


def braid(f, light, dark, ring, points, wide=0.030, tip=0.050):
    """Plait of beads through `points` with a metal ring before the loose end."""
    points = [np.asarray(p, float) for p in points]
    for k, (p, q) in enumerate(zip(points, points[1:])):
        f.tube("braid", dark if k % 2 else light, [p, (p + q) / 2, q], [wide * 0.62, wide, wide * 0.62], n=5, hint=(0, 0.2, 1))
    d = unit(points[-1] - points[-2])
    f.tube("braid_ring", ring, [points[-1] - d * 0.004, points[-1] + d * 0.026], [wide * 0.96, wide * 0.96], n=6, hint=(0, 0.2, 1))
    f.tube("braid_tip", light, [points[-1] + d * 0.024, points[-1] + d * (0.026 + tip * 0.45), points[-1] + d * (0.026 + tip)], [wide * 0.6, wide * 0.95, 0], n=5, hint=(0, 0.2, 1), hide="a")


GOBLIN = ((-0.166, 0.030, 0.112, 0.000), (-0.128, 0.078, 0.128, 0.060), (-0.062, 0.122, 0.134, 0.110), (0.010, 0.134, 0.137, 0.130), (0.066, 0.130, 0.130, 0.136), (0.120, 0.106, 0.100, 0.110))


def big_ears(f, paint, inside, long=0.316, rise=0.046, tall=1.0, x=0.120):
    """Long pointed ears that stand out sideways; `long` = how far the tips reach from the middle of the head."""
    s = (long - x) / (0.316 - 0.120)
    with f.both_sides():
        f.loft("big_ear", lambda band, side: inside if side == 0 else paint, [[np.array([x + (px - 0.120) * s, py * tall + rise * t, pz]) for px, py, pz in ring] for t, ring in (
            (0.0, ((0.122, -0.066, 0.020), (0.124, 0.022, 0.024), (0.120, 0.020, -0.020), (0.120, -0.060, -0.020))),
            (0.3, ((0.176, -0.066, 0.022), (0.172, 0.038, 0.036), (0.172, 0.036, -0.010), (0.176, -0.064, -0.006))),
            (0.6, ((0.232, -0.028, 0.010), (0.226, 0.024, 0.024), (0.226, 0.022, -0.016), (0.232, -0.026, -0.012))),
            (1.0, ((0.316, 0.0, -0.010),) * 4))])


def spike_nose(f, paint, shade, long=0.100, drop=0.092, wide=0.028):
    """Long hooked nose of a goblin; long = how far it sticks out."""
    k = long / 0.100
    f.loft("nose", [paint, paint, shade], [[np.array(p) for p in ring] for ring in (
        ((-wide * 0.5, 0.016, 0.130), (wide * 0.5, 0.016, 0.130), (0.0, 0.018, 0.140)), ((-wide, -0.036, 0.130), (wide, -0.036, 0.130), (0.0, -0.008, 0.138 + 0.050 * k)),
        ((-wide * 0.78, -0.058, 0.144), (wide * 0.78, -0.058, 0.144), (0.0, -0.038, 0.138 + 0.084 * k)), ((0.0, -drop, 0.138 + 0.100 * k),) * 3)], "a")


def studs_around(f, paint, y, rx, rz, count, radius=0.013, height=0.012, turn=0.5, cz=0.0, n=5, start=0.0, sweep=360.0, x=0.0):
    """Row of rivets on a ring; start and sweep in degrees, 0 = front."""
    for k in range(count):
        a = np.radians(start + sweep * (k + turn) / count)
        s, c = np.sin(a), np.cos(a)
        f.stud("rivet", paint, (x + rx * s, y, cz + rz * c), (s / rx, 0.02, c / rz), radius, height, n=n)


# Riders: build the mount first, then the person in infantry measures inside `with in_saddle(f):`

SADDLE = ((0.0, 0.138, -0.056), 0.88)      # hips of a standing figure (y = 0.40) come to 0.49, just above the horse's back
HORSE_HEAD = ((0, 0.626, 0.254), turned(x=32), 1.18)


def in_saddle(f, lift=0.0):
    (x, y, z), size = SADDLE
    return f.at((x, y + lift, z), turned(), size)


def riding_legs(f, thigh, plate, trim, boot, sole, knee=(0.204, 0.346, 0.122), ankle=(0.216, 0.216, 0.076)):
    """Legs of a rider around the mount, with greaves, knee plates and boots (infantry measures)."""
    knee, ankle = np.array(knee), np.array(ankle)
    with f.both_sides():
        f.tube("thigh", thigh, [(0.060, 0.410, 0.0), (0.130, 0.396, 0.066), knee], [0.082, 0.078, 0.064], n=6, hint=(0, 1, 0), hide="ab")
        d = ankle - knee
        f.tube("greave", [trim, plate, trim], [knee + d * t for t in (0.10, 0.24, 0.84, 0.98)], [0.068, 0.066, 0.052, 0.058], n=6, hint=(0, 0, 1), hide="ab")
        f.stud("knee", plate, knee + (0.010, 0.004, 0.030), (0.35, 0.35, 1), 0.056, 0.044, n=5)
        x, y, z = ankle
        f.rings("rider_boot", [sole, boot, boot], [(y - 0.094, 0.062, 0.096, x + 0.006, z + 0.034), (y - 0.072, 0.063, 0.099, x + 0.006, z + 0.034), (y - 0.034, 0.056, 0.078, x + 0.004, z + 0.020), (y + 0.012, 0.050, 0.054, x, z)], n=6, square=0.8, hide="b")


def horse(f, coat, shade, mane, hoof, muzzle=None, eye="dark", mane_light=None, crest=True):
    """Low, sturdy war horse that looks along +Z: back at y = 0.46, chest at z = 0.21, head at HORSE_HEAD, about 650 triangles.

    Its parts are called horse (trunk), horse_neck, horse_head and horse_leg.
    """
    muzzle, light = muzzle or shade, mane_light or mane
    slice_ = lambda z, y, w, h: [np.array(p) for p in ((w * 0.45, y + h, z), (w * 0.94, y + h * 0.45, z), (w, y - h * 0.25, z), (w * 0.55, y - h, z), (-w * 0.55, y - h, z), (-w, y - h * 0.25, z), (-w * 0.94, y + h * 0.45, z), (-w * 0.45, y + h, z))]
    f.loft("horse", lambda band, side: shade if side in (2, 3, 4) else coat, [slice_(*row) for row in (
        (-0.300, 0.372, 0.056, 0.060), (-0.256, 0.360, 0.112, 0.102), (-0.170, 0.350, 0.128, 0.118), (-0.030, 0.340, 0.116, 0.114), (0.090, 0.346, 0.124, 0.124), (0.170, 0.366, 0.112, 0.124), (0.222, 0.386, 0.064, 0.084))])
    with f.both_sides():
        for z, bend, wide in ((0.140, 0.010, 0.0), (-0.190, -0.014, 0.006)):
            x = 0.080
            f.rings("horse_leg", [shade, coat, coat], [(0.040, 0.066, 0.070, x, z + 0.004), (0.098, 0.047, 0.052, x, z), (0.180, 0.060, 0.066, x, z + bend), (0.330, 0.062 + wide, 0.092, x * 0.92, z)], n=6, hide="ab")
            f.rings("hoof", hoof, [(0.0, 0.068, 0.076, x, z + 0.008), (0.046, 0.060, 0.066, x, z + 0.006)], n=6)
    f.tube("horse_neck", coat, [(0, 0.380, 0.122), (0, 0.500, 0.196), (0, 0.622, 0.246)], [(0.092, 0.122), (0.070, 0.102), (0.052, 0.072)], n=8, hint=(0, 0.5, 1), hide="ab")
    with f.at(*HORSE_HEAD):
        f.loft("horse_head", [coat, coat, coat, muzzle, muzzle], [slice_(*row) for row in ((-0.062, 0.000, 0.036, 0.040), (-0.016, 0.004, 0.060, 0.058), (0.050, -0.004, 0.049, 0.046), (0.092, -0.010, 0.037, 0.034), (0.126, -0.012, 0.045, 0.037), (0.146, -0.012, 0.032, 0.025))])
        with f.both_sides():
            f.stud("horse_ear", coat, (0.034, 0.046, -0.034), (0.25, 1, -0.10), 0.023, 0.074, n=4)
            f.gem("horse_eye", eye, (0.052, 0.020, 0.026), (0, 0.25, 1), 0.018, 0.044, n=4)
            f.stud("nostril", "dark", (0.026, -0.004, 0.142), (0.3, 0.2, 1), 0.010, 0.004, n=4)
        if crest:
            lock(f, light, [(0.0, 0.052, -0.040), (0.004, 0.076, 0.004), (0.012, 0.056, 0.056)], [0.028, 0.034, 0], 0.5, out=(0, 1, 0.3), name="forelock")
    if crest:
        for k, (y, z) in enumerate(((0.690, 0.216), (0.632, 0.166), (0.566, 0.116), (0.506, 0.064))):
            lock(f, light if k % 2 else mane, [(0, y + 0.012, z + 0.018), (0.028, y + 0.012, z - 0.032), (0.082, y - 0.070, z - 0.016)], [0.034, 0.052, 0], 0.55, out=(0.6, 0.6, -0.6), name="mane")
    f.tube("horse_tail", [mane, light, mane], [(0, 0.386, -0.276), (0, 0.398, -0.318), (0, 0.270, -0.360), (0, 0.080, -0.372)], [(0.024, 0.022), (0.042, 0.032), (0.062, 0.038), 0], n=6, hint=(0, 0, 1), hide="a")


def side_cloth(f, cloth, trim, z0, z1, top, low, x=0.134, rim=0.014, lean=0.012, name="cloth"):
    """Rectangle of cloth on both flanks of a mount, with a border at the front, the back and below."""
    up = unit((-lean, top - low, 0))
    with f.both_sides():
        base = np.array([x, low, (z0 + z1) / 2])
        w, h = abs(z1 - z0) / 2, top - low
        f.plate(name + "_rim", trim, [(-w, 0), (w, 0), (w, h), (-w, h)], base, (0, 0, -1), up, 0.010)
        f.plate(name, cloth, [(-w + rim, rim), (w - rim, rim), (w - rim, h - rim * 0.3), (-w + rim, h - rim * 0.3)], base + (0.004, 0, 0), (0, 0, -1), up, 0.010)


def sun(f, gold, shade, at, normal, size, rays=8, tall=1.0, heart=None):
    """Sun with pointed rays and a raised round middle."""
    star(f, gold, shade, at, normal, rays, size, size * 0.34, size * 0.14, tall=tall, short=0.82)
    f.stud("sun_heart", heart or gold, np.asarray(at) + unit(normal) * size * 0.08, normal, size * 0.38, size * 0.16, n=8)
