"""Arrows as scenes of their own, without a skeleton: assets/models/duel/arrow_<key>.glb.

    python tools/duel_rig/models/arrows.py [folder]

The origin is the nock, +Y points to the head, +Z is the vane that looks up. <key> is the archer the look comes from;
others may use the same one. Needs the same Python with bpy as the model scripts.
"""
import json
import os
import struct
import sys

sys.path[:0] = [os.path.dirname(os.path.abspath(__file__))]
from parts_bow import arrow  # noqa: E402
from parts import GOLD, matte, metal  # noqa: E402
import numpy as np  # noqa: E402

ARROWS = {
    # Red and cream vanes, pale head.
    "lyra": dict(length=0.475, fletch=(("Red", 0), ("Fletch", 120), ("Fletch", 240)), size=(0.078, 0.0200), head=("Pale", 0.040, 0.0115), ring="Gold",
                 mats={"Wood": matte("#8d4d28", 0.50), "Red": matte("#b8291c", 0.75), "Fletch": matte("#ecdcc0", 0.8), "Gold": GOLD, "Pale": metal("#e9dfc8", 0.30)}),
    # Cream vanes, dark binding, steel head.
    "talia": dict(length=0.475, fletch=(("Fletch", 0), ("Fletch", 120), ("Fletch", 240)), size=(0.072, 0.0195), head=("Steel", 0.040, 0.0115), ring="Dark",
                  mats={"Wood": matte("#87481f", 0.50), "Fletch": matte("#ecdcc0", 0.8), "Dark": matte("#3a2820", 0.75), "Steel": metal("#8d939c", 0.30)}),
    # Blue vanes on a night-blue shaft, silver binding and head.
    "seren": dict(length=0.475, fletch=(("Fletch", 0), ("Fletch", 120), ("Fletch", 240)), size=(0.074, 0.0195), head=("Silver", 0.040, 0.0115), ring="Silver",
                  mats={"Wood": matte("#262a4a", 0.42), "Fletch": matte("#5c94e2", 0.72), "Silver": metal("#cbc4d2", 0.30, 0.6)}),
    # Yellow and turquoise vanes round a red one, golden binding and head.
    "faye": dict(length=0.475, fletch=(("Red", 0), ("Turquoise", 72), ("Yellow", 144), ("Yellow", 216), ("Turquoise", 288)), size=(0.078, 0.0205), head=("Gold", 0.044, 0.0115), ring="Gold",
                 mats={"Wood": matte("#7d3f26", 0.50), "Red": matte("#c4242a", 0.72), "Turquoise": matte("#1cb8b4", 0.50), "Yellow": matte("#f0b02c", 0.72), "Gold": GOLD}),
    # Orange vanes, beige binding, steel head.
    "goblin_raider": dict(length=0.450, fletch=(("Cloth", 0), ("Cloth", 120), ("Cloth", 240)), size=(0.066, 0.0200), head=("Steel", 0.042, 0.0125), ring="Beige",
                          mats={"Wood": matte("#5a3324", 0.60), "Cloth": matte("#d0560f", 0.80), "Beige": matte("#b98a56", 0.82), "Steel": metal("#aca2a4", 0.34, 0.72)}),
    # Red vanes, pale binding, steel head.
    "archer_1": dict(length=0.450, fletch=(("Cloth", 0), ("Cloth", 120), ("Cloth", 240)), size=(0.078, 0.0215), head=("Steel", 0.048, 0.0140), ring="Beige",
                     mats={"Wood": matte("#7d4527", 0.52), "Cloth": matte("#b03218", 0.80), "Beige": matte("#d2a878", 0.72), "Steel": metal("#b8b2b0", 0.30, 0.75)}),
    # Short heavy bolt of a siege crossbow: leather vanes, big steel head.
    "dolgrim": dict(length=0.190, fletch=(("Leather", 0), ("Leather", 120), ("Leather", 240)), size=(0.050, 0.0170), head=("Steel", 0.060, 0.0180), ring="Steel", shaft=0.0080,
                    mats={"Wood": matte("#8a4a2c", 0.55), "Leather": matte("#4a2c24", 0.70), "Steel": metal("#b9b0b8", 0.32, 0.60)}),
}


def write(path, name, mats, soup):
    blob, views, accs, prims, used = bytearray(), [], [], [], []

    def put(a, kind, shape, target, span=False):
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target})
        blob.extend(a.tobytes())
        accs.append({"bufferView": len(views) - 1, "componentType": kind, "count": len(a), "type": shape, **({"min": a.min(0).tolist(), "max": a.max(0).tolist()} if span else {})})
        return len(accs) - 1

    for m in mats:
        q = [(P, N) for k, P, N in soup if k == m]
        if not q:
            continue
        P, N = (np.concatenate([i[j] for i in q]).reshape(-1, 3).astype(np.float32) for j in (0, 1))
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6)
        _, first, inv = np.unique(np.round(np.hstack([P, N]), 5), axis=0, return_index=True, return_inverse=True)
        prims.append({"attributes": {"POSITION": put(P[first], 5126, "VEC3", 34962, True), "NORMAL": put(N[first], 5126, "VEC3", 34962), "COLOR_0": put(np.ones((len(first), 4), np.float32), 5126, "VEC4", 34962)},
                      "indices": put(inv.ravel().astype(np.uint16), 5123, "SCALAR", 34963), "material": len(used)})
        c = mats[m]
        used.append({"name": m, "doubleSided": False, "pbrMetallicRoughness": {"baseColorFactor": [*c["color"], 1.0], "metallicFactor": c["metallic"], "roughnessFactor": c["roughness"]}})
    j = {"asset": {"version": "2.0", "generator": "tools/duel_rig/models/arrows.py"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": name, "mesh": 0}],
         "materials": used, "meshes": [{"name": name, "primitives": prims}], "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    blob += b"\0" * (-len(blob) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blob)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    folder = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "..", "..", "..", "assets", "models", "duel")
    with open(os.path.join(here, "..", "..", "..", "assets", "models", "sizes.json")) as f:
        sizes = json.load(f)["duel"]
    for key, a in ARROWS.items():
        soup = []
        arrow(lambda name, m, P, N: soup.append((m, P, N)), (0, 0, 0), (0, 1, 0), (0, 0, 1), a["length"], fletch=a["fletch"], size=a["size"], ring=a["ring"], head=a["head"], back=0.014, shaft_=("Wood", a.get("shaft", 0.0042)))
        # As small or tall as the archer.
        soup = [(m, np.asarray(P) * sizes.get(key, 1.0), N) for m, P, N in soup]
        write(os.path.join(folder, f"arrow_{key}.glb"), f"arrow_{key}", a["mats"], soup)
        print(f"arrow_{key}: {sum(len(P) for _, P, _ in soup)} triangles, {a['length'] + a['head'][1]:.3f} m")
