"""Builds the rigged animals of the mounted fighters (assets/models/duel/beast_<key>.glb).

    <blender python> tools/duel_rig/models/horse_aldric.py -- /tmp/horse_aldric.npz
    python tools/duel_rig/build_mounts.py horse_aldric --detail=/tmp/horse_aldric.npz

The model script (models/beast.py) brings its own joints and bone weights; this adds the soft shadows and writes the file.
"""
import json
import os
import sys

import numpy as np

from build_duel_rigs import DST, Piece, Rig, write_glb

MODELS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "models")


def load(path):
    z = np.load(path)
    meta = json.loads(z["meta"].tobytes().decode())
    prims, slot = [], {}
    for name, m in meta["materials"].items():
        mat = {"name": name + ("_cloth" if m.get("side_colour") else ""), "pbrMetallicRoughness": {"baseColorFactor": [*m["color"], 1.0], "metallicFactor": m["metallic"], "roughnessFactor": m["roughness"]}}
        if m.get("glow"):
            mat["emissiveFactor"] = [min(1.0, c * m["glow"]) for c in m["color"]]
        if "texture" in m:
            mat["picture"] = os.path.join(MODELS, m["texture"])
            if m.get("faces", 1) > 1:
                mat["name"] += "_faces%d" % m["faces"]
                mat["faces"] = m["faces"]
        slot[name] = len(prims)
        prims.append((mat,))
    names = [j[0] for j in meta["joints"]]
    rig = Rig()
    for name, parent, pos in meta["joints"]:
        rig.add(name, parent, pos)
    pieces = []
    for i, q in enumerate(meta["parts"]):
        p = Piece(q["name"], slot[q["mat"]], z[f"P{i}"].astype(float), z[f"N{i}"].astype(float), None)
        p.uv = z[f"U{i}"] if f"U{i}" in z else None
        p.col = z[f"C{i}"] if f"C{i}" in z else None
        p.ao_share, p.family = q.get("ao", 1.0), q.get("shade", "body")
        p.weights = [{names[b]: float(v) for b, v in zip(j, w) if v > 0} for j, w in zip(z[f"J{i}"], z[f"W{i}"])]
        pieces.append(p)
    return prims, pieces, rig


def soft_shadows(pieces, cell=0.009, rays=72, seed=7):
    """Occlusion from a voxel copy, like bake_ao() of the fighters but for any size. Parts with another `shade` family
    (tail, wings, reins) do not darken the body they move over."""
    dirs = np.random.default_rng(seed).normal(size=(rays, 3))
    dirs /= np.linalg.norm(dirs, axis=1, keepdims=True)
    w = np.array([(i, j, 14 - i - j) for i in range(15) for j in range(15 - i)]) / 14
    steps = np.array([0.0275, 0.0425, 0.0625, 0.0875, 0.119, 0.156])
    fams = {}
    for p in pieces:
        fams.setdefault(p.family, []).append(p)
    for name, ps in fams.items():
        every = np.concatenate([p.pts for p in ps])
        lo = every.min(0) - 0.03
        dim = np.ceil((every.max(0) + 0.03 - lo) / cell).astype(int) + 1
        vox = np.zeros(dim, bool)
        for p in ps:
            s = np.einsum("wk,tkc->twc", w, p.pos).reshape(-1, 3)
            ix = ((s - lo) / cell).astype(int)
            vox[ix[:, 0], ix[:, 1], ix[:, 2]] = True
        for p in ps:
            P, N = p.pts, p.nrm.reshape(-1, 3)
            p.ao = np.empty(len(P))
            for a in range(0, len(P), 20000):
                q0, n = P[a:a + 20000], N[a:a + 20000]
                facing = n @ dirs.T
                hit = np.zeros(facing.shape)
                for k, d in enumerate(steps):
                    q = q0[:, None] + n[:, None] * cell * 1.3 + dirs[None] * d
                    ix = ((q - lo) / cell).astype(int)
                    good = ((ix >= 0) & (ix < dim)).all(-1)
                    ix = np.where(good[..., None], ix, 0)
                    hit = np.maximum(hit, vox[ix[..., 0], ix[..., 1], ix[..., 2]] * good * (1 - 0.13 * k))
                    hit = np.maximum(hit, (q[..., 1] < 0) * 0.35)
                g = np.clip(facing, 0, 1)
                p.ao[a:a + 20000] = 1 - p.ao_share * (1 - np.clip(1 - 0.85 * (hit * g).sum(1) / g.sum(1), 0.30, 1))


if __name__ == "__main__":
    key = next(a for a in sys.argv[1:] if not a.startswith("-"))
    options = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    prims, pieces, rig = load(options["detail"])
    soft_shadows(pieces)
    write_glb(options.get("out") or os.path.join(DST, f"beast_{key}.glb"), f"beast_{key}", prims, pieces, rig, [])
    used = {p.mat for p in pieces}
    print(f"{key}: {len(pieces)} pieces, {len(rig.names)} bones, {len(used)} materials, {sum(len(p.pos) for p in pieces)} triangles")
