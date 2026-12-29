"""Gives the class figure mini_wyvern_rider two legs: takes the forelegs and the old wings out of the Baku model and builds wings that grow from the shoulders.

    python tools/mini_mesh/two_legged_wyvern_rider.py <four-legged mini_wyvern_rider.glb> <out.glb>

Everything else stays as it is, vertex for vertex. The same change stands in tools/baku/iterate_class05.js, for a rebuild with Baku.
"""
import json
import struct
import sys

import numpy as np

# points as in the Baku script: x, y to the back, z up; the right half is mirrored
SHOULDER, ELBOW, WRIST, THUMB = (0.085, -0.150, 0.665), (0.292, -0.160, 0.535), (0.338, 0.030, 1.010), (0.356, -0.045, 1.110)
ARM = [("WRust", 6, 0.082, 0.050, SHOULDER, ELBOW), ("WRust", 6, 0.050, 0.030, ELBOW, WRIST), ("WBone", 4, 0.028, 0.002, WRIST, THUMB)]
TIPS = [(0.408, 0.120, 0.985), (0.402, 0.245, 0.840), (0.345, 0.330, 0.700), (0.220, 0.320, 0.610)]
FOREARM, HIP = (0.319, -0.050, 0.790), (0.115, 0.225, 0.640)
MEMBRANE = [(WRIST, TIPS[0], TIPS[1]), (WRIST, TIPS[1], TIPS[2]), (WRIST, TIPS[2], TIPS[3]), (FOREARM, WRIST, TIPS[3], HIP)]


def limb(sides, r1, r2, a, b):
    a, b = np.array(a, float), np.array(b, float)
    axis = (b - a) / np.linalg.norm(b - a)
    u = np.cross(axis, (0, 1, 0) if abs(axis[1]) < 0.9 else (1, 0, 0))
    u /= np.linalg.norm(u)
    v = np.cross(axis, u)
    turn = [np.cos(t) * u + np.sin(t) * v for t in 2 * np.pi * np.arange(sides) / sides]
    low, high = [a + r1 * d for d in turn], [b + r2 * d for d in turn]
    out = []
    for i in range(sides):
        j = (i + 1) % sides
        out += [(low[i], low[j], high[j]), (low[i], high[j], high[i]), (a, low[j], low[i]), (b, high[i], high[j])]
    return out


def plate(points, thick=0.010):
    p = [np.array(q, float) for q in points]
    n = np.cross(p[1] - p[0], p[2] - p[0])
    n = n / np.linalg.norm(n) * thick / 2
    top, bottom, m = [q + n for q in p], [q - n for q in p], len(p)
    out = [t for k in range(1, m - 1) for t in ((top[0], top[k], top[k + 1]), (bottom[0], bottom[k + 1], bottom[k]))]
    for i in range(m):
        j = (i + 1) % m
        out += [(bottom[i], bottom[j], top[j]), (bottom[i], top[j], top[i])]
    return out


def new_parts():
    parts = {"WRust": [], "WSand": [], "WBone": []}
    for paint, *row in ARM:
        parts[paint] += limb(*row)
    for tip in TIPS:
        parts["WRust"] += limb(4, 0.024, 0.008, WRIST, tip)
    for points in MEMBRANE:
        parts["WSand"] += plate(points)
    out = {}
    for paint, tris in parts.items():
        t = np.array(tris)
        other = (t * (-1, 1, 1))[:, ::-1]
        both = np.concatenate([t, other])
        out[paint] = np.stack([both[..., 0], both[..., 2], -both[..., 1]], -1)      # to glTF: y up, front +z
    return out


def islands(points, tris):
    _, key = np.unique(np.round(points, 5), axis=0, return_inverse=True)
    key = key.ravel()
    parent = list(range(key.max() + 1))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for t in tris:
        a, b, c = (find(key[k]) for k in t)
        parent[b] = a
        parent[find(c)] = a
    return np.array([find(key[t[0]]) for t in tris])


def goes(paint, lo, hi):
    """Which parts of the old model are taken out; h is the height, front is +z."""
    side = lo[0] > 0.015 or hi[0] < -0.015
    wide = max(abs(lo[0]), abs(hi[0]))
    if paint == "WRust":
        return side and (wide > 0.40 and hi[1] > 1.0 or hi[1] < 0.65 and lo[2] > 0.10)      # wing; upper foreleg, forearm, forefoot
    if paint == "WSand":
        return side and wide > 0.40
    return paint == "WBone" and side and (hi[1] > 1.1 or hi[1] < 0.42 and lo[2] > 0.30)      # wing claw; foreclaws


def main(source, target):
    raw = open(source, "rb").read()
    size = struct.unpack("<I", raw[12:16])[0]
    doc, blob = json.loads(raw[20:20 + size]), raw[28 + size:]

    def read(index):
        a = doc["accessors"][index]
        v = doc["bufferViews"][a["bufferView"]]
        kind = {5126: "<f4", 5123: "<u2", 5125: "<u4"}[a["componentType"]]
        wide = {"VEC3": 3, "VEC2": 2, "SCALAR": 1}[a["type"]]
        return np.frombuffer(blob, kind, a["count"] * wide, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, wide)
    fresh, views, accessors, data, removed, total = new_parts(), [], [], b"", {}, 0

    def write(values, kind, goal, **more):
        nonlocal data
        raw_values = values.astype({5126: "<f4", 5123: "<u2"}[kind]).tobytes()
        views.append({"buffer": 0, "byteOffset": len(data), "byteLength": len(raw_values), "target": goal})
        data += raw_values + b"\0" * (-len(raw_values) % 4)
        accessors.append({"bufferView": len(views) - 1, "componentType": kind, "count": len(values), "type": {1: "SCALAR", 2: "VEC2", 3: "VEC3"}[values.shape[1]], **more})
        return len(accessors) - 1
    low, high = np.full(3, 9.0), np.full(3, -9.0)
    for part in doc["meshes"][0]["primitives"]:
        paint = doc["materials"][part["material"]]["name"]
        points, normals, uv = (read(part["attributes"][k]) for k in ("POSITION", "NORMAL", "TEXCOORD_0"))
        tris = read(part["indices"]).reshape(-1, 3)
        label = islands(points, tris)
        keep = np.ones(len(tris), bool)
        for k in np.unique(label):
            corner = points[tris[label == k].ravel()]
            if goes(paint, corner.min(0), corner.max(0)):
                keep[label == k] = False
                removed[paint] = removed.get(paint, 0) + 1
        used, index = np.unique(tris[keep], return_inverse=True)
        points, normals, uv, index = points[used], normals[used], uv[used], index.reshape(-1, 1)
        if paint in fresh:
            t = fresh[paint]
            n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
            n /= np.linalg.norm(n, axis=1)[:, None]
            index = np.concatenate([index, len(points) + np.arange(len(t) * 3)[:, None]])
            points, normals, uv = np.concatenate([points, t.reshape(-1, 3)]), np.concatenate([normals, np.repeat(n, 3, 0)]), np.concatenate([uv, np.zeros((len(t) * 3, 2))])
        points = points.astype("<f4")
        low, high = np.minimum(low, points.min(0)), np.maximum(high, points.max(0))
        total += len(index) // 3
        part["attributes"] = {"POSITION": write(points, 5126, 34962, min=points.min(0).tolist(), max=points.max(0).tolist()), "NORMAL": write(normals, 5126, 34962), "TEXCOORD_0": write(uv, 5126, 34962)}
        part["indices"] = write(index, 5123, 34963)
    # forelegs: 3 pieces and 3 claws a side; wings: arm with fingers, membrane, claw a side
    assert removed == {"WRust": 8, "WSand": 2, "WBone": 8}, "not the four-legged model: %s" % removed
    assert total <= 2800 and max(-low[0], high[0], -low[2], high[2]) <= 0.42 and high[1] <= 1.22, (total, low, high)
    doc.update(accessors=accessors, bufferViews=views, buffers=[{"byteLength": len(data)}])
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(target, "wb") as out:
        out.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(data)) + struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(data), b"BIN\0") + data)
    print("%s: %d triangles, %s to %s" % (target, total, low.round(3), high.round(3)))


main(*sys.argv[1:3])
