"""Builds the rigged duel models (assets/models/duel/duel_<key>.glb) from the board miniatures.

    node tools/duel_rig/recover_parts.js parts.json
    python tools/duel_rig/build_duel_rigs.py parts.json [key ...]

Fighters with a detailed model (tools/duel_rig/models/<key>.py) take three steps:

    python tools/duel_rig/build_duel_rigs.py parts.json <key> --skeleton=<key>_rig.json
    blender --background --factory-startup --python tools/duel_rig/models/<key>.py -- <key>_rig.json <key>.npz
    python tools/duel_rig/build_duel_rigs.py parts.json <key> --detail=<key>.npz

Newer fighters bring their own skeleton as a short table in the model script (skeleton.py, models/README.md) and need
neither the miniature nor parts.json:

    blender --background --factory-startup --python tools/duel_rig/models/<key>.py -- <key>.npz
    python tools/duel_rig/build_duel_rigs.py <key> --detail=<key>.npz

Otherwise the skeleton comes from the miniature, so poses and timing are the same for both looks.

The input is assets/models/units/mini_<key>.glb plus the named parts found by recover_parts.js.
Every connected piece of the mesh is matched to its named part, the name picks the bone, and joint
positions come from the ends of the limb pieces. Capes and hair get spring chains (more geometry is
added to capes so they can fold), and a soft ambient occlusion is stored as vertex colour.

Bone conventions the animation code relies on (src/ui/duel/duel_rig.gd):
  * every bone rests with no rotation, except "weapon" and "shield"
  * "weapon": origin in the hand, +Y along the weapon to its tip, +Z towards the cutting edge
  * "shield": origin in the hand, +Z out of the shield face, +Y up
  * "weapon_tip" and "weapon_base" mark the part of the weapon that leaves a trail
  * "dyn_<name>_<n>" is a hanging chain; "cape_l_<n>" / "cape_r_<n>" are the two edges of a cape
"""
import json
import os
import re
import struct
import sys

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

import skeleton as skeleton_table

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SRC = os.path.join(ROOT, "assets", "models", "units")
DST = os.path.join(ROOT, "assets", "models", "duel")

# First match wins. The name is the part name without its unit prefix.
RULES = [
    ("dyn:hair", r"^(ponytail|pony_?\d*|ponytail_strand|braid(_seg|_tie|_bead|_tip|_cuff|_tuft)?|necktail)$"),
    ("dyn:bandana", r"^bandana_tail|^tail_bead"),
    ("shield", r"^shield|^sh_|^buckler"),
    ("weapon", r"^(blade|guard|pommel|grip|gripwrap|haft|axe|sword|lance|spear|staff|hammer|cleaver|scimitar|quillon|socket|charm|ricasso)"),
    ("cape", r"^(cape|cloak)"),
    ("dyn:tabard", r"^tab(ard|top|v|stud|edge|trim)"),
    ("dyn:sash", r"^sash(?!_band|_tie|_knot)|^tail_patch"),
    ("pauldron", r"pauldron|^spike|^iron_|^leather_pad|^pad_|^shoulder|^crest_fin|^lame|^rivet$|epaulette"),
    ("hips", r"^(pelvis|hips|belt|buckle|pouch|net_|sash|waist)"),
    ("head", r"head|bandana|face|brow|eye|nose|nostril|mouth|jaw|tusk|(^|_)ear|cheek|hair|bang|fringe|sidelock|sideburn|circlet|helm|visor|hood|beard|must|mous|goatee|horn|plume|crest|hat|crown|tiara|diadem|topknot|skull|cranium|tooth|pupil|^lips?$|^scar|temple|halo|chin|glint|iris|pony_cuff|coif|turban|maxilla|^paint_[ab]$"),
    ("hand", r"^hand|^glove|^finger|^gauntlet"),
    ("farm", r"^(farm|forearm|vambrace|bracer|cuff_[lr]|cuff$|wrist|elbow)"),
    ("uarm", r"^(uarm|uparm|bicep|arm_)"),
    ("foot", r"^(boot(?!_?cuff|shaft)|toe|sole|ankle|sabaton|foot|fur_cuff)"),
    ("knee", r"^knee"),
    ("leg", r"^(trouser|leg)$"),
    ("shin", r"^(greave|shin|boot_?cuff|bootshaft|cuff_buckle|wrap_)"),
    ("thigh", r"^(thigh|cuisse)"),
    ("skirt", r"^(skirt|tunic_skirt|kilt|tasset|fauld)"),
]
DEFAULT_REGION = "chest"

# Parts whose name says something else than where they hang.
OVERRIDES = {
    "rowan": {"chain": "chest", "crest_fin": "pauldron", "neck": "chest"},
    "brigand": {"wrap_a": "shin", "wrap_b": "shin"},
    "brigand_1": {"totem_head": "chest", "totem_horn_a": "chest", "totem_horn_b": "chest", "totem_eye_a": "chest", "totem_eye_b": "chest", "charm_cord": "weapon", "charm_fang": "weapon"},
}
# Materials that carry the side colour (blue, red, green) on units shared by several sides.
CLOTH = {"rowan": [], "brigand": ["BRed"], "brigand_1": ["RaiderTeal", "Red"]}


def unit(v):
    v = np.asarray(v, float)
    n = np.linalg.norm(v)
    return v / n if n > 1e-9 else v


def base_name(n):
    return re.sub(r"\.\d+$", "", n)


# ---------------------------------------------------------------- reading

def read_glb(path):
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n])
    blob = b[20 + n + 8:]

    def acc(i):
        a = j["accessors"][i]
        bv = j["bufferViews"][a["bufferView"]]
        dt = {5126: np.float32, 5123: np.uint16, 5125: np.uint32}[a["componentType"]]
        c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        o = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        r = np.frombuffer(blob, dt, a["count"] * c, o)
        return r.reshape(-1, c) if c > 1 else r

    prims = []
    for q in j["meshes"][0]["primitives"]:
        prims.append((j["materials"][q["material"]], acc(q["attributes"]["POSITION"]).astype(float),
                      acc(q["attributes"]["NORMAL"]).astype(float), acc(q["indices"]).astype(int).reshape(-1, 3)))
    return prims


class Piece:
    """One named part: triangles as (n, 3, 3) corner positions and normals."""

    def __init__(self, name, mat, pos, nrm, src):
        self.name, self.mat, self.pos, self.nrm, self.src = name, mat, pos, nrm, src
        self.region = None
        self.side = ""

        self.uv = self.col = self.share = None
        self.ao_share = self.loose = 1.0

    @property
    def pts(self):
        return self.pos.reshape(-1, 3)

    def center(self):
        return (self.pts.min(0) + self.pts.max(0)) / 2


def split_pieces(prims, parts):
    pieces = {}
    for mi, (mat, P, N, T) in enumerate(prims):
        name = base_name(mat["name"])
        cand = [(i, np.array(p["pts"], float)) for i, p in enumerate(parts) if name in [base_name(m) for m in p["mats"]]]
        cand = [(i, a, a.min(0), a.max(0)) for i, a in cand if np.isfinite(a).all()]
        _, w = np.unique(np.round(P, 4), axis=0, return_inverse=True)
        a = w.ravel()[T]
        r, c = np.concatenate([a[:, 0], a[:, 1]]), np.concatenate([a[:, 1], a[:, 2]])
        _, lab = connected_components(coo_matrix((np.ones(len(r)), (r, c)), shape=(a.max() + 1,) * 2), directed=False)
        tl = lab[a[:, 0]]
        for q in np.unique(tl):
            tris = T[tl == q]
            V = P[tris.ravel()]
            lo, hi = V.min(0), V.max(0)
            err = [np.abs(m[2] - lo).sum() + np.abs(m[3] - hi).sum() for m in cand]
            k = int(np.argmin(err))
            groups = {k: np.ones(len(tris), bool)}
            if err[k] > 0.05:
                # Two parts that share corner points look like one island: assign triangle by triangle.
                own = np.full(len(tris), k)
                for t in range(len(tris)):
                    tv = P[tris[t]]
                    inside = [(np.prod(m[3] - m[2] + 0.01), i) for i, m in enumerate(cand) if (tv > m[2] - 0.006).all() and (tv < m[3] + 0.006).all()]
                    if inside:
                        own[t] = min(inside)[1]
                groups = {g: own == g for g in np.unique(own)}
            for g, sel in groups.items():
                i = cand[g][0]
                pieces.setdefault((i, mi), []).append(tris[sel])
    out = []
    for (i, mi), tl in sorted(pieces.items()):
        t = np.concatenate(tl)
        out.append(Piece(re.sub(r"^[a-z0-9]+?_", "", parts[i]["name"]), mi, prims[mi][1][t], prims[mi][2][t], np.array(parts[i]["pts"], float)))
    return out


def load_detail(path, texture_dir):
    """Named parts written by tools/duel_rig/models/kit.py: (materials, pieces, chain guides, skeleton table)."""
    z = np.load(path)
    meta = json.loads(z["meta"].tobytes().decode())
    prims, slot = [], {}
    for name, m in meta["materials"].items():
        r, g, b = m["color"]
        # Materials that carry the colour of the side are painted over by the duel (DuelRig.FACTION_CLOTH).
        mat = {"name": name + ("_cloth" if m.get("side_colour") else ""), "pbrMetallicRoughness": {"baseColorFactor": [r, g, b, 1.0], "metallicFactor": m["metallic"], "roughnessFactor": m["roughness"]}}
        if m.get("alphaMode") == "MASK" or m.get("alpha_mask"):
            mat["alphaMode"] = "MASK"
        if m.get("glow"):
            # A little light of its own lifts the shadows of skin and cloth.
            mat["emissiveFactor"] = [min(1.0, c * m["glow"]) for c in m.get("glow_color", m["color"])]
        if "texture" in m:
            mat["picture"] = os.path.join(texture_dir, m["texture"])
            if m.get("faces", 1) > 1:
                # Several faces side by side in one picture: DuelRig.set_face() knows them by the name and shifts the picture.
                mat["name"] += "_faces%d" % m["faces"]
                mat["faces"] = m["faces"]
        slot[name] = len(prims)
        prims.append((mat,))
    out = []
    for i, q in enumerate(meta["parts"]):
        p = Piece(q["name"], slot[q["mat"]], z[f"P{i}"].astype(float), z[f"N{i}"].astype(float), z[f"P{i}"].reshape(-1, 3).astype(float))
        p.region = q["region"]
        p.side = q.get("side") or ("l" if p.center()[0] > 0 else "r")
        p.uv = z[f"U{i}"] if f"U{i}" in z else None
        p.col = z[f"C{i}"] if f"C{i}" in z else None
        p.ao_share = q.get("ao", 1.0)
        p.loose = q.get("loose", 1.0)
        p.share = z[f"S{i}"].reshape(-1).astype(float) if f"S{i}" in z else None
        out.append(p)
    return prims, out, {k: np.array(v, float) for k, v in meta["guides"].items()}, meta.get("skeleton")


# ---------------------------------------------------------------- geometry helpers

def ends(points):
    """End points of an elongated piece along its main axis."""
    c = points.mean(0)
    _, _, vt = np.linalg.svd(points - c)
    t = (points - c) @ vt[0]
    lo, hi = points[t < t.min() + 0.12 * np.ptp(t)].mean(0), points[t > t.max() - 0.12 * np.ptp(t)].mean(0)
    return lo, hi


def cut(pos, nrm, origin, axis):
    """Splits triangles along a plane so the piece can bend there."""
    outp, outn = [], []
    for P, N in zip(pos, nrm):
        d = (P - origin) @ axis
        if (d > -1e-4).all() or (d < 1e-4).all():
            outp.append(P), outn.append(N)
            continue
        for sgn in (1, -1):
            pp, nn = [], []
            for i in range(3):
                j = (i + 1) % 3
                if d[i] * sgn >= 0:
                    pp.append(P[i]), nn.append(N[i])
                if d[i] * d[j] < 0:
                    f = d[i] / (d[i] - d[j])
                    pp.append(P[i] + f * (P[j] - P[i])), nn.append(unit(N[i] + f * (N[j] - N[i])))
            for i in range(1, len(pp) - 1):
                outp.append([pp[0], pp[i], pp[i + 1]]), outn.append([nn[0], nn[i], nn[i + 1]])
    return np.array(outp, float), np.array(outn, float)


def catmull(rows, t):
    n = len(rows) - 1
    x = np.clip(t, 0, 1) * n
    i = min(int(x), n - 1)
    f = x - i
    p0, p1, p2, p3 = rows[max(i - 1, 0)], rows[i], rows[i + 1], rows[min(i + 2, n)]
    return 0.5 * (2 * p1 + (p2 - p0) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f * f + (3 * p1 - p0 - 3 * p2 + p3) * f ** 3)


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def polyline_param(nodes, p):
    """Position of p along a chain of nodes, in node units (0 .. len-1)."""
    best, bd = 0.0, 1e9
    for i in range(len(nodes) - 1):
        a, d = nodes[i], nodes[i + 1] - nodes[i]
        f = np.clip(np.dot(p - a, d) / max(np.dot(d, d), 1e-9), 0, 1)
        dist = np.linalg.norm(p - (a + f * d))
        if dist < bd - 1e-6:
            best, bd = i + f, dist
    return best


# ---------------------------------------------------------------- rig

class Rig:
    def __init__(self):
        self.names, self.parent, self.pos, self.rot = [], [], [], []

    def add(self, name, parent, pos, rot=None):
        self.names.append(name)
        self.parent.append(self.names.index(parent) if parent else -1)
        self.pos.append(np.asarray(pos, float))
        self.rot.append(np.eye(3) if rot is None else np.asarray(rot, float))

    def id(self, name):
        return self.names.index(name)


def classify(key, pieces):
    ov = OVERRIDES.get(key, {})
    for p in pieces:
        region = ov.get(p.name)
        if region is None:
            region = next((r for r, rx in RULES if re.search(rx, p.name)), DEFAULT_REGION)
        p.region = region
        m = re.search(r"_(l|r)(_|$)", p.name)
        p.side = m.group(1) if m and region not in ("cape", "weapon", "shield") else ("l" if p.center()[0] > 0 else "r")


def group(pieces, region, side=None):
    return [p for p in pieces if p.region == region and (side is None or p.side == side)]


def limb_joint(a_ends, b_center):
    return sorted(a_ends, key=lambda e: np.linalg.norm(e - b_center))


def build_rig(key, pieces):
    rig = Rig()
    allp = np.concatenate([p.pts for p in pieces])
    J = {}
    for s in "lr":
        sx = 1 if s == "l" else -1
        hand = max(group(pieces, "hand", s), key=lambda p: np.ptp(p.pts, 0).sum())
        uarm = next(p for p in group(pieces, "uarm", s) if re.match(r"u(p)?arm", p.name))
        farms = [p for p in group(pieces, "farm", s) if re.match(r"farm|forearm|vambrace", p.name)]
        elbow_end, shoulder = limb_joint(ends(uarm.pts), hand.center())
        J["hand_" + s] = hand.center()
        J["shoulder_" + s] = shoulder
        J["elbow_" + s] = (elbow_end + limb_joint(ends(farms[0].pts), shoulder)[0]) / 2 if farms else elbow_end
        boot = [p for p in group(pieces, "foot", s)]
        big = max(boot, key=lambda p: np.prod(np.ptp(p.pts, 0)))
        legs = group(pieces, "leg", s)
        if legs:
            top, bottom = legs[0].pts[:, 1].max(), big.pts[:, 1].max()
            cx, cz = legs[0].center()[0], legs[0].center()[2]
            J["hip_" + s] = np.array([cx, top + 0.01, cz])
            J["knee_" + s] = np.array([cx, bottom + 0.5 * (top - bottom), cz + 0.012])
            J["ankle_" + s] = np.array([cx, bottom, cz])
        else:
            thigh = next(p for p in group(pieces, "thigh", s))
            e = sorted(ends(thigh.pts), key=lambda q: -q[1])
            shin = max(group(pieces, "shin", s), key=lambda p: np.ptp(p.pts, 0)[1])
            f = sorted(ends(shin.pts), key=lambda q: -q[1])
            J["hip_" + s], J["knee_" + s], J["ankle_" + s] = e[0], (e[1] + f[0]) / 2, f[1]
    hip_y = (J["hip_l"][1] + J["hip_r"][1]) / 2
    sh_y = (J["shoulder_l"][1] + J["shoulder_r"][1]) / 2
    headp = max(group(pieces, "head"), key=lambda p: np.prod(np.ptp(p.pts, 0)))
    neck_y = min(headp.pts[:, 1].min() + 0.01, sh_y + 0.12)
    rig.add("root", None, [0, 0, 0])
    rig.add("hips", "root", [0, hip_y, 0])
    rig.add("chest", "hips", [0, hip_y + 0.06, 0])
    rig.add("head", "chest", [0, neck_y, headp.center()[2] - 0.02])
    for s in "lr":
        rig.add("pauldron_" + s, "chest", J["shoulder_" + s])
        rig.add("uarm_" + s, "chest", J["shoulder_" + s])
        rig.add("farm_" + s, "uarm_" + s, J["elbow_" + s])
        rig.add("hand_" + s, "farm_" + s, J["hand_" + s])
        rig.add("thigh_" + s, "hips", J["hip_" + s])
        rig.add("shin_" + s, "thigh_" + s, J["knee_" + s])
        rig.add("foot_" + s, "shin_" + s, J["ankle_" + s])
    # Weapon frame: +Y to the tip, +Z to the edge.
    wp = group(pieces, "weapon")
    if wp:
        pts = np.concatenate([p.pts for p in wp])
        longest = max(wp, key=lambda p: np.linalg.norm(np.ptp(p.pts, 0)))
        shaft = max((p for p in wp if re.match(r"haft|.*shaft|blade$|cleaver_blade|scimitar", p.name)), key=lambda p: np.linalg.norm(np.ptp(p.pts, 0)), default=longest)
        a, b = ends(shaft.pts)
        s = min("lr", key=lambda q: np.linalg.norm(np.cross(b - a, J["hand_" + q] - a)))
        hand = J["hand_" + s]
        if np.linalg.norm(a - hand) > np.linalg.norm(b - hand):
            a, b = b, a
        heads = [p for p in wp if re.search(r"blade|head|crystal|spike", p.name)]
        if "haft" in shaft.name and heads:
            hc = np.concatenate([p.pts for p in heads]).mean(0)
            if np.dot(b - a, hc - (a + b) / 2) < 0:
                a, b = b, a
        y = unit(b - a)
        grip = a + y * np.dot(hand - a, y)
        if "haft" in shaft.name and heads:
            z = hc - grip
        else:
            q = shaft.pts - shaft.pts.mean(0)
            q = q - np.outer(q @ y, y)
            _, _, vt = np.linalg.svd(q, full_matrices=False)
            z = vt[0] * (1 if vt[0][2] >= 0 else -1)
        z = unit(z - y * np.dot(z, y))
        R = np.stack([np.cross(y, z), y, z], 1)
        loc = (pts - grip) @ R
        rig.add("weapon", "hand_" + s, grip, R)
        blades = [p for p in wp if re.search(r"blade|cheek", p.name)] or [longest]
        bl = (np.concatenate([p.pts for p in blades]) - grip) @ R
        if "haft" in shaft.name:
            # The trail of an axe follows its edge, so both marks sit on the blade side.
            zmax = bl[:, 2].max()
            edge = bl[bl[:, 2] > 0.6 * zmax]
            tip, base = [0, edge[:, 1].max(), zmax * 0.9], [0, edge[:, 1].min(), zmax * 0.9]
        else:
            tip, base = [0, loc[:, 1].max(), 0], [0, max(0.1, loc[:, 1].max() * 0.35), 0]
        rig.add("weapon_tip", "weapon", grip + R @ np.array(tip, float))
        rig.add("weapon_base", "weapon", grip + R @ np.array(base, float))
        J["weapon_side"] = s
    sp = group(pieces, "shield")
    if sp:
        pts = np.concatenate([p.pts for p in sp])
        c = pts.mean(0)
        s = min("lr", key=lambda q: np.linalg.norm(J["hand_" + q] - c))
        _, _, vt = np.linalg.svd(max(sp, key=lambda p: np.ptp(p.pts, 0).sum()).pts - c)
        z = vt[2] * (1 if np.dot(vt[2], c - J["hand_" + s] + np.array([0, 0, 0.05])) > 0 else -1)
        y = unit(np.array([0, 1, 0]) - z * z[1])
        rig.add("shield", "hand_" + s, J["hand_" + s], np.stack([np.cross(y, z), y, z], 1))
        rig.add("shield_face", "shield", c + z * 0.03)
    return rig, J


def rig_from_table(table):
    """Rig and joints of a fighter that brings its own skeleton (see skeleton.py)."""
    rig = Rig()
    for name, parent, pos, rot in skeleton_table.bones(table):
        rig.add(name, parent, pos, rot)
    J = {}
    for s in "lr":
        for joint, bone in (("shoulder", "uarm"), ("elbow", "farm"), ("hand", "hand"), ("hip", "thigh"), ("knee", "shin"), ("ankle", "foot")):
            J[f"{joint}_{s}"] = rig.pos[rig.id(f"{bone}_{s}")]
    if "string" in table.get("weapon", {}):
        i, w = rig.id("weapon"), table["weapon"]
        across = w["string"].get("across", False)  # a crossbow: the limbs reach to both sides of the stock (+X, -X), "ends" are their tips
        J["bow"] = (rig.pos[i], rig.rot[i][:, [1, 0, 2]] if across else rig.rot[i], [y - (0.0 if across else w.get("held", 0.0)) for y in w["string"]["ends"]])
    # A skirt that hides the legs must keep up with them: "skirt": {"follow": share of the thigh's turn, "swing": share of a gown that hangs loose}.
    J["skirt"] = {"follow": 0.85, "swing": GOWN_SWING, **table.get("skirt", {})}
    return rig, J


def rig_chains(rig):
    """{chain name: weight function} for the hanging chains a rig already has."""
    chains = {}
    for n in rig.names:
        m = re.match(r"(?:dyn_)?(.+)_(\d+)$", n)
        if m and n.startswith(("dyn_", "cape_")):
            chains.setdefault(m.group(1), []).append(n)
    out = {}
    for tag, names in chains.items():
        if tag in ("cape_l", "cape_r"):
            continue
        nodes = np.array([rig.pos[rig.id(n)] for n in names])

        def along(p, nodes=nodes, names=names):
            v = polyline_param(nodes, p)
            i = min(int(v), len(nodes) - 2)
            return {names[i]: 1 - (v - i), names[i + 1]: v - i}

        out[tag] = along
    if "cape_l" in chains:
        nl, nr = (np.array([rig.pos[rig.id(n)] for n in chains[q]]) for q in ("cape_l", "cape_r"))
        mid = (nl + nr) / 2

        def cape(p):
            # A cape wraps round the body, so height counts for the row and the side for the edge.
            v = polyline_param(mid * [0, 1, 0], p * [0, 1, 0])
            i = min(int(v), len(mid) - 2)
            f = v - i
            a, b = nr[i] + f * (nr[i + 1] - nr[i]), nl[i] + f * (nl[i + 1] - nl[i])
            u = float(smoothstep(-0.12, 1.12, np.dot(p - a, b - a) / np.dot(b - a, b - a)))
            return {f"cape_l_{i}": u * (1 - f), f"cape_l_{i + 1}": u * f, f"cape_r_{i}": (1 - u) * (1 - f), f"cape_r_{i + 1}": (1 - u) * f}

        out["cape"] = cape
    return out


# ---------------------------------------------------------------- skin weights and cloth

def dynamic_chains(rig, pieces, J, guides=None):
    """Adds the hanging chains and returns {piece id: weight function}.

    guides: {chain name: points} replaces the lines read from the miniature's hair and loose cloth.
    """
    out = {}
    capes = group(pieces, "cape")
    if capes:
        main = max(capes, key=lambda p: np.prod(np.sort(np.ptp(p.pts, 0))[1:]))
        rows = main.src.reshape(-1, 4, 3) if len(main.src) % 4 == 0 else None
        if rows is not None and len(rows) >= 3:
            left = (rows[:, 1] + rows[:, 2]) / 2
            right = (rows[:, 0] + rows[:, 3]) / 2
            if left[:, 0].mean() < right[:, 0].mean():
                left, right = right, left
            count = 6
            ts = np.linspace(0, 1, count)
            nl, nr = np.array([catmull(left, t) for t in ts]), np.array([catmull(right, t) for t in ts])
            for tag, nodes in (("l", nl), ("r", nr)):
                for i in range(count):
                    rig.add(f"cape_{tag}_{i}", "chest" if i == 0 else f"cape_{tag}_{i - 1}", nodes[i])
            mid = (nl + nr) / 2

            def cape_weights(p):
                v = polyline_param(mid, p)
                i = min(int(v), count - 2)
                f = v - i
                a, b = nr[i] + f * (nr[i + 1] - nr[i]), nl[i] + f * (nl[i + 1] - nl[i])
                u = np.clip(np.dot(p - a, b - a) / np.dot(b - a, b - a), 0, 1)
                return {f"cape_l_{i}": u * (1 - f), f"cape_l_{i + 1}": u * f, f"cape_r_{i}": (1 - u) * (1 - f), f"cape_r_{i + 1}": (1 - u) * f}

            out["cape"] = cape_weights
            rebuild_cape(main, left, right, np.linalg.norm(rows[0, 0] - rows[0, 3]) / 2)
            for p in capes:
                out[id(p)] = cape_weights
    names = sorted({p.region for p in pieces if p.region.startswith("dyn:")})
    for region in names:
        members = group(pieces, region)
        tag = region[4:]
        by_origin = {}
        for p in members:
            # Pieces with their own hanging point get their own chain, small trims join the nearest.
            by_origin.setdefault(re.sub(r"_?(trim|emblem|gem|hem|patch|bead|cuff|tie|strand|tip|edge)$", "", p.name) or p.name, []).append(p)
        mains = []
        for n, ps in by_origin.items():
            m = max(ps, key=lambda p: np.linalg.norm(np.ptp(p.pts, 0)))
            if np.ptp(m.pts, 0).max() > 0.085:
                mains.append(m)
        for k, m in enumerate(mains):
            if guides is not None and f"{tag}{k}" not in guides:
                continue
            if len(m.src) >= 12 and tag == "hair":
                sides = 6 if len(m.src) % 6 == 0 else 5
                line = m.src.reshape(-1, sides, 3).mean(1)
            else:
                a, b = ends(m.pts)
                line = np.array([a, b] if a[1] > b[1] else [b, a])
            count = 5 if tag == "hair" else (4 if np.linalg.norm(line[-1] - line[0]) > 0.2 else 3)
            if guides is not None:
                line = guides[f"{tag}{k}"]
            nodes = np.array([catmull(line, t) for t in np.linspace(0, 1, count)])
            parent = "head" if tag in ("hair", "bandana") else "hips"
            for i in range(count):
                rig.add(f"dyn_{tag}{k}_{i}", parent if i == 0 else f"dyn_{tag}{k}_{i - 1}", nodes[i])
            if tag != "hair":
                for i in range(1, count - 1):
                    m.pos, m.nrm = cut(m.pos, m.nrm, nodes[i], unit(nodes[-1] - nodes[0]))

            def chain_weights(p, nodes=nodes, k=k, count=count, tag=tag):
                v = polyline_param(nodes, p)
                i = min(int(v), count - 2)
                return {f"dyn_{tag}{k}_{i}": 1 - (v - i), f"dyn_{tag}{k}_{i + 1}": v - i}

            def owns(p, nodes=nodes):
                return min(np.linalg.norm(p.center() - catmull(nodes, t)) for t in np.linspace(0, 1, 9))

            m.chain = out[f"{tag}{k}"] = chain_weights
            m.owns = owns
        for p in members:
            if mains:
                out[id(p)] = p.chain if hasattr(p, "chain") else min(mains, key=lambda m: m.owns(p)).chain
    return out


def rebuild_cape(piece, left, right, half):
    """Replaces the coarse cape strip by a finer sheet with soft folds."""
    R, C = 12, 8
    grid = np.zeros((R + 1, C + 1, 3))
    for r in range(R + 1):
        a, b = catmull(right, r / R), catmull(left, r / R)
        t = catmull(left, min(1, r / R + 0.02)) - catmull(left, max(0, r / R - 0.02))
        n = unit(np.cross(b - a, t))
        n = n if n[2] < 0 else -n
        for c in range(C + 1):
            u = c / C
            fold = 0.020 * (r / R) ** 0.8 * np.cos(u * np.pi * 5) + 0.030 * (r / R) * (np.sin(np.pi * u) - 0.6)
            grid[r, c] = a + u * (b - a) + n * fold
    dr, dc = np.gradient(grid, axis=0), np.gradient(grid, axis=1)
    nor = np.cross(dc, dr)
    nor /= np.linalg.norm(nor, axis=2, keepdims=True)
    if nor[..., 2].mean() > 0:
        nor = -nor
    outer, inner = grid + nor * half, grid - nor * half
    pos, nrm = [], []

    def quad(p, n, want):
        for t in ((0, 1, 2), (0, 2, 3)):
            tri, tn = [p[i] for i in t], [n[i] for i in t]
            if np.dot(np.cross(tri[1] - tri[0], tri[2] - tri[0]), want) < 0:
                tri, tn = [tri[0], tri[2], tri[1]], [tn[0], tn[2], tn[1]]
            pos.append(tri), nrm.append(tn)

    for r in range(R):
        for c in range(C):
            ix = [(r, c), (r, c + 1), (r + 1, c + 1), (r + 1, c)]
            quad([outer[i] for i in ix], [nor[i] for i in ix], nor[r, c])
            quad([inner[i] for i in ix], [-nor[i] for i in ix], -nor[r, c])
    rim = [(r, 0) for r in range(R + 1)] + [(R, c) for c in range(1, C + 1)] + [(r, C) for r in range(R - 1, -1, -1)]
    mid = grid.mean((0, 1))
    for i, j in zip(rim, rim[1:]):
        e = grid[j] - grid[i]
        n = unit(np.cross(e, nor[i]))
        n = n if np.dot(n, grid[i] - mid) > 0 else -n
        quad([outer[i], outer[j], inner[j], inner[i]], [n] * 4, n)
    piece.pos, piece.nrm = np.array(pos), np.array(nrm)


def bind(rig, pieces, J, dyn):
    """Bone weights per corner, as a list of {bone: weight}."""
    waist = rig.pos[rig.id("chest")][1]
    for p in pieces:
        s, r = p.side, p.region
        if id(p) in dyn:
            fn = dyn[id(p)]
        elif r == "leg" or (r == "thigh" and p.pts[:, 1].min() < J["knee_" + s][1] - 0.08):
            knee = J["knee_" + s]
            for dy in (0.045, 0.0, -0.045):
                p.pos, p.nrm = cut(p.pos, p.nrm, knee + [0, dy, 0], np.array([0, 1.0, 0]))
            fn = lambda q, s=s, y=knee[1]: {"thigh_" + s: float(smoothstep(y - 0.06, y + 0.06, q[1])), "shin_" + s: 1 - float(smoothstep(y - 0.06, y + 0.06, q[1]))}
        elif r == "knee":
            fn = lambda q, s=s: {"thigh_" + s: 0.5, "shin_" + s: 0.5}
        elif r == "skirt":
            top, bottom = max(q.pts[:, 1].max() for q in group(pieces, "skirt")), min(q.pts[:, 1].min() for q in group(pieces, "skirt"))

            def fn(q, top=top, bottom=bottom):
                f = 0.8 * float(np.clip((top - 0.03 - q[1]) / (top - bottom), 0, 1))
                left = float(smoothstep(-0.07, 0.07, q[0]))
                return {"hips": 1 - f, "thigh_l": f * left, "thigh_r": f * (1 - left)}
        elif r in ("uarm", "farm", "hand", "thigh", "shin", "foot", "pauldron"):
            fn = lambda q, b=f"{r}_{s}": {b: 1.0}
        elif r == "chest":
            # The lower rim of the breastplate stays with the hips so twisting the torso leaves no gap.
            fn = lambda q: {"chest": float(smoothstep(waist - 0.05, waist + 0.10, q[1])), "hips": 1 - float(smoothstep(waist - 0.05, waist + 0.10, q[1]))}
        elif r in rig.names:
            fn = lambda q, b=r: {b: 1.0}
        else:
            fn = lambda q: {"chest": 1.0}
        p.weights = [fn(q) for q in p.pts]


# Share of a gown that swings (the rest follows the legs), and how far the tips of a bow follow the string.
GOWN_SWING, LIMB_GIVE = 0.42, 0.12


def bind_detail(rig, pieces, J, dyn):
    """Bone weights of a detailed model. Cloth bends softly over the joints, plates stay stiff."""
    waist = rig.pos[rig.id("chest")][1]
    neck = rig.pos[rig.id("head")][1]

    def along(q, a, b, c, half):
        """0 before joint b on the way from a to c, 1 behind it."""
        n = unit(unit(b - a) + unit(c - b))
        return float(smoothstep(-half, half, np.dot(q - b, n)))

    def torso(q):
        f = float(smoothstep(waist - 0.05, waist + 0.10, q[1]))
        return {"chest": f, "hips": 1 - f}

    # A long skirt: hangs from the hips, opens with the thighs, and its hem follows the shins a little.
    hip, knee = J["hip_l"][1], J["knee_l"][1]
    follow, swing = (J.get("skirt") or {"follow": 0.85, "swing": GOWN_SWING}).values()

    def robe(q):
        f = follow * float(smoothstep(hip + 0.02, hip - 0.16, q[1]))
        low = 0.45 * float(smoothstep(knee + 0.04, knee - 0.16, q[1]))
        left = float(smoothstep(-0.13, 0.13, q[0]))
        return {"hips": 1 - f, "thigh_l": f * (1 - low) * left, "thigh_r": f * (1 - low) * (1 - left), "shin_l": f * low * left, "shin_r": f * low * (1 - left)}

    def gown(tag):
        """The same skirt, but its lower part hangs from the chains tag0, tag1, .. that stand round the body: part of it follows
        the legs, part of it swings. Between two chains it blends, except across a gap of more than 100 degrees."""
        ring = []
        for n in dyn:
            if re.fullmatch(re.escape(tag) + r"\d+", n):
                a, b = (rig.pos[rig.id(f"dyn_{n}_{k}")] for k in (0, len([m for m in rig.names if re.fullmatch(f"dyn_{n}_\\d+", m)]) - 1))
                ring.append((float(np.arctan2(a[0] + b[0], a[2] + b[2])), a[1], b[1], dyn[n]))
        ring.sort(key=lambda c: c[0])

        def fn(q):
            az = float(np.arctan2(q[0], q[2]))
            k = next((i for i, c in enumerate(ring) if c[0] > az), 0)
            (a, ya, la, fa), (b, yb, lb, fb) = ring[k - 1], ring[k]
            gap, u = (b - a) % (2 * np.pi) or 2 * np.pi, (az - a) % (2 * np.pi)
            u = float(smoothstep(0, 1, u / gap)) if gap < np.radians(100) else float(u > gap / 2)
            top, low = ya + (yb - ya) * u, la + (lb - la) * u
            part = swing * float(smoothstep(top - 0.02, top - 0.45 * (top - low), q[1]))
            w = {b: v * (1 - part) for b, v in robe(q).items()}
            for f, share in ((fa, 1 - u), (fb, u)):
                for b, v in f(q).items():
                    w[b] = w.get(b, 0.0) + v * share * part
            return w
        return fn

    for p in pieces:
        s, r = p.side, p.region
        if r.startswith("gown:"):
            fn = gown(r[5:])
            p.wide = True
        elif r in ("bow", "string"):
            # Limbs give a little and the string runs straight from their tips to the fingers, all with the one bone "weapon_string".
            o, R, (high, low) = J["bow"]

            def fn(q, string=r == "string"):
                y = float((q - o) @ R[:, 1])
                a = min(abs(y / (high if y > 0 else low)), 1.0)
                f = 1 - (1 - LIMB_GIVE) * a if string else LIMB_GIVE * a ** 2.2
                return {"weapon_string": f, "weapon": 1 - f}
        elif r.startswith("dyn:") or r == "cape":
            name = r[4:] if r != "cape" else r
            fn = dyn[name]
            if p.share is not None:
                fn = None  # every corner has its own share, see below
            elif p.loose < 1:
                # Hair that moves only a little: the rest of the weight stays on the bone the chain hangs from.
                root = rig.names[rig.parent[rig.id(f"dyn_{name}_0")]]
                fn = lambda q, swing=dyn[name], root=root, part=p.loose: {root: 1 - part, **{b: v * part for b, v in swing(q).items()}}
        elif r == "hair":
            # Short hair: the skull carries it, the ends at the back follow the hanging chain a little.
            swing = dyn["hair0"]

            def fn(q, swing=swing):
                f = p.loose * float(smoothstep(0.875, 0.80, q[1]) * smoothstep(0.0, -0.06, q[2]))
                return {"head": 1 - f, **{b: v * f for b, v in swing(q).items()}}
        elif r == "neck":
            def fn(q):
                f = float(smoothstep(neck - 0.075, neck - 0.030, q[1]))
                return {"head": f, "chest": 1 - f}
        elif r == "sleeve":
            def fn(q, s=s):
                f = along(q, J["shoulder_" + s], J["elbow_" + s], J["hand_" + s], 0.030)
                c = 1 - float(smoothstep(-0.035, 0.030, np.dot(q - J["shoulder_" + s], unit(J["elbow_" + s] - J["shoulder_" + s]))))
                return {"chest": c * (1 - f), "uarm_" + s: (1 - c) * (1 - f), "farm_" + s: f}
        elif r == "glove":
            def fn(q, s=s):
                d = unit(J["hand_" + s] - J["elbow_" + s])
                f = float(smoothstep(-0.052, -0.028, np.dot(q - J["hand_" + s], d)))
                return {"hand_" + s: f, "farm_" + s: 1 - f}
        elif r == "leg":
            def fn(q, s=s):
                f = along(q, J["hip_" + s], J["knee_" + s], J["ankle_" + s], 0.045)
                h = float(smoothstep(J["hip_" + s][1] - 0.05, J["hip_" + s][1] + 0.03, q[1]))
                w = {"hips": h, "thigh_" + s: (1 - f) * (1 - h), "shin_" + s: f * (1 - h)}
                # Between the legs both thighs pull alike, so the two halves stay together.
                o = "r" if s == "l" else "l"
                far = 1 - float(smoothstep(-0.030, 0.030, q[0] if s == "l" else -q[0]))
                w["thigh_" + o] = w["thigh_" + s] * far
                w["thigh_" + s] *= 1 - far
                return w
        elif r == "boot":
            def fn(q, s=s):
                f = float(smoothstep(J["ankle_" + s][1] - 0.02, J["ankle_" + s][1] + 0.03, q[1]))
                return {"shin_" + s: f, "foot_" + s: 1 - f}
        elif r == "knee":
            fn = lambda q, s=s: {"thigh_" + s: 0.5, "shin_" + s: 0.5}
        elif r == "kneecap":
            # Stays with the greave below it, so that their trims never cross; the thigh only tips it a little.
            def fn(q, s=s):
                f = 0.32 * float(smoothstep(J["knee_" + s][1] - 0.03, J["knee_" + s][1] + 0.07, q[1]))
                return {"thigh_" + s: f, "shin_" + s: 1 - f}
        elif r == "capelet":
            # Cloth over both shoulders: the chest carries it, a raised arm lifts its side.
            wide = abs(J["shoulder_l"][0])

            def fn(q):
                f = 0.55 * float(smoothstep(0.62, 1.35, abs(q[0]) / wide))
                return {"chest": 1 - f, "uarm_" + ("l" if q[0] > 0 else "r"): f}
        elif r == "robe":
            fn = robe
        elif r == "lame":
            fn = lambda q, s=s: {"pauldron_" + s: 0.55, "uarm_" + s: 0.45}
        elif r == "tasset":
            def fn(q, s=s):
                # Hip plates move like the trousers below them, so a raised thigh lifts them and never comes through.
                h = float(smoothstep(J["hip_" + s][1] - 0.05, J["hip_" + s][1] + 0.03, q[1]))
                return {"hips": h, "thigh_" + s: 1 - h}
        elif r == "torso":
            fn = torso
        elif r in rig.names:
            fn = lambda q, b=r: {b: 1.0}
        else:
            fn = lambda q, b=f"{r}_{s}": {b: 1.0}
        if r == "neck" and p.share is not None:
            # Optional head influence for flexible attachments under the jaw.
            p.weights = [{"head": float(v), "chest": 1 - float(v)} for v in p.share]
            continue
        if p.share is not None:
            # Shape memory per corner: the share of the chain, the rest stays on the bone the chain hangs from.
            name = r[4:] if r != "cape" else r
            root = rig.names[rig.parent[rig.id(f"dyn_{name}_0" if r != "cape" else "cape_l_0")]]
            p.weights = []
            for q, part in zip(p.pts, p.share):
                w = {b: v * part for b, v in dyn[name](q).items()}
                w[root] = w.get(root, 0.0) + 1 - part
                p.weights.append(w)
            continue
        # Corners at the same spot get the same weights, so nothing tears.
        spots, inv = np.unique(np.round(p.pts, 5), axis=0, return_inverse=True)
        w = [fn(q) for q in spots]
        p.weights = [w[i] for i in inv.ravel()]


# ---------------------------------------------------------------- ambient occlusion

def bake_ao(pieces, cell=0.0125):
    """Soft occlusion from a voxel copy of the body. Limbs and weapons only shade themselves."""
    def family(p):
        return "arm" + p.side if p.region in ("sleeve", "glove") else p.region + p.side if p.region in ("uarm", "farm", "hand") else p.region if p.region in ("weapon", "weapon_l", "shield", "cape") else "weapon" if p.region in ("bow", "string") else "body"

    rng = np.random.default_rng(7)
    dirs = rng.normal(size=(72, 3))
    dirs /= np.linalg.norm(dirs, axis=1, keepdims=True)
    lo, dim = np.array([-0.62, -0.05, -0.62]), int(1.3 / cell)
    fams = {}
    for p in pieces:
        fams.setdefault(family(p), []).append(p)
    for name, ps in fams.items():
        vox = np.zeros((dim, dim, dim), bool)
        w = np.array([(i, j, 14 - i - j) for i in range(15) for j in range(15 - i)]) / 14
        for p in ps:
            s = np.einsum("wk,tkc->twc", w, p.pos).reshape(-1, 3)
            ix = np.clip(((s - lo) / cell).astype(int), 0, dim - 1)
            vox[ix[:, 0], ix[:, 1], ix[:, 2]] = True
        steps = np.array([2.2, 3.4, 5, 7, 9.5, 12.5]) * 0.0125
        for p in ps:
            P, N = p.pts, p.nrm.reshape(-1, 3)
            facing = N @ dirs.T
            hit = np.zeros(facing.shape)
            for k, d in enumerate(steps):
                q = P[:, None] + N[:, None] * cell * 1.3 + dirs[None] * d
                ix = np.clip(((q - lo) / cell).astype(int), 0, dim - 1)
                hit = np.maximum(hit, vox[ix[..., 0], ix[..., 1], ix[..., 2]] * (1 - 0.13 * k))
                if name == "body":
                    hit = np.maximum(hit, (q[..., 1] < 0) * 0.35)
            wgt = np.clip(facing, 0, 1)
            p.ao = 1 - p.ao_share * (1 - np.clip(1 - 0.85 * (hit * wgt).sum(1) / wgt.sum(1), 0.30, 1))


# ---------------------------------------------------------------- writing

def size_of(name):
    """How tall the figure `name` ("duel_<key>") stands against the size it was modelled in: assets/models/sizes.json."""
    with open(os.path.join(DST, "..", "sizes.json")) as f:
        return json.load(f)["duel"].get(name.removeprefix("duel_"), 1.0)


def write_glb(path, name, prims, pieces, rig, cloth):
    blob, views, accs, images = bytearray(), [], [], []
    size = size_of(name)

    def put(arr, ctype, atype, target=None, minmax=False):
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": arr.nbytes, **({"target": target} if target else {})})
        blob.extend(arr.tobytes())
        a = {"bufferView": len(views) - 1, "componentType": ctype, "count": len(arr), "type": atype}
        if ctype == 5121 and atype == "VEC4":
            a["normalized"] = False
        if minmax:
            a["min"], a["max"] = arr.min(0).tolist(), arr.max(0).tolist()
        accs.append(a)
        return len(accs) - 1

    mats, out = [], []
    for mi, (mat, *_rest) in enumerate(prims):
        ps = [p for p in pieces if p.mat == mi]
        if not ps:
            continue
        m = json.loads(json.dumps(mat))
        m["doubleSided"] = False
        if "picture" in m:
            data = open(m.pop("picture"), "rb").read()
            while len(blob) % 4:
                blob.append(0)
            views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)})
            blob.extend(data)
            m["pbrMetallicRoughness"]["baseColorTexture"] = {"index": len(images)}
            if "emissiveFactor" in m:
                m["emissiveTexture"] = {"index": len(images)}
            if "faces" in m:
                # The UVs are those of a single picture; this shows the first one, also without any help from the game.
                for t in (m["pbrMetallicRoughness"]["baseColorTexture"], m.get("emissiveTexture", {})):
                    t["extensions"] = {"KHR_texture_transform": {"offset": [0, 0], "scale": [1.0 / m["faces"], 1]}}
                del m["faces"]
            images.append({"name": re.sub(r"_faces\d+$", "", base_name(m["name"])).lower(), "mimeType": "image/png", "bufferView": len(views) - 1})
        if base_name(m["name"]) in cloth:
            m["name"] = base_name(m["name"]) + "_cloth"
        mats.append(m)
        P = (np.concatenate([p.pts for p in ps]) * size).astype(np.float32)
        N = np.concatenate([p.nrm.reshape(-1, 3) for p in ps])
        N = (N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6)).astype(np.float32)
        ao = np.concatenate([p.ao for p in ps])
        many = 8 if any(getattr(p, "wide", False) for p in ps) else 4  # bones per corner
        jt, wt = np.zeros((len(P), many), np.uint8), np.zeros((len(P), many), np.float32)
        for i, d in enumerate(w for p in ps for w in p.weights):
            top = sorted(((v, rig.id(b)) for b, v in d.items() if v > 1e-3), reverse=True)[:many]
            tot = sum(v for v, _ in top)
            for k, (v, b) in enumerate(top):
                jt[i, k], wt[i, k] = b, v / tot
        tint = np.concatenate([np.ones((len(p.pts), 3)) if p.col is None else p.col.reshape(-1, 3) for p in ps]) * ao[:, None]
        uv = np.concatenate([np.zeros((len(p.pts), 2)) if p.uv is None else p.uv.reshape(-1, 2) for p in ps]).astype(np.float32)
        keys = np.concatenate([np.round(P, 5), np.round(N, 3), np.round(tint * 255), np.round(uv, 5), jt, np.round(wt, 3)], 1)
        _, first, inv = np.unique(keys, axis=0, return_index=True, return_inverse=True)
        col = np.concatenate([tint, np.ones((len(P), 1))], 1).astype(np.float32)
        wide = len(first) > 65535
        out.append({
            "attributes": {
                "POSITION": put(P[first], 5126, "VEC3", 34962, True), "NORMAL": put(N[first], 5126, "VEC3", 34962),
                "COLOR_0": put(col[first], 5126, "VEC4", 34962), "JOINTS_0": put(jt[first][:, :4], 5121, "VEC4", 34962),
                "WEIGHTS_0": put(wt[first][:, :4], 5126, "VEC4", 34962),
                **({"JOINTS_1": put(jt[first][:, 4:], 5121, "VEC4", 34962), "WEIGHTS_1": put(wt[first][:, 4:], 5126, "VEC4", 34962)} if many > 4 else {}),
                **({"TEXCOORD_0": put(uv[first], 5126, "VEC2", 34962)} if any(p.uv is not None for p in ps) else {})},
            "indices": put(inv.ravel().astype(np.uint32 if wide else np.uint16), 5125 if wide else 5123, "SCALAR", 34963), "material": len(mats) - 1})
    nodes, ibm = [], []
    for i, n in enumerate(rig.names):
        G = np.eye(4)
        G[:3, :3], G[:3, 3] = rig.rot[i], rig.pos[i] * size
        ibm.append(np.linalg.inv(G).T)
        L = G
        if rig.parent[i] >= 0:
            Q = np.eye(4)
            Q[:3, :3], Q[:3, 3] = rig.rot[rig.parent[i]], rig.pos[rig.parent[i]] * size
            L = np.linalg.inv(Q) @ G
        node = {"name": n, "matrix": [float(x) for x in L.T.ravel()]}
        kids = [k for k, q in enumerate(rig.parent) if q == i]
        if kids:
            node["children"] = kids
        nodes.append(node)
    ib = put(np.array(ibm, np.float32).reshape(-1, 16), 5126, "MAT4")
    nodes.append({"name": name, "mesh": 0, "skin": 0})
    j = {
        "asset": {"version": "2.0", "generator": "tools/duel_rig/build_duel_rigs.py"}, "scene": 0,
        "extensionsUsed": ["KHR_materials_emissive_strength"],
        "scenes": [{"nodes": [0, len(nodes) - 1]}], "nodes": nodes, "materials": mats,
        "meshes": [{"name": name, "primitives": out}],
        "skins": [{"joints": list(range(len(rig.names))), "inverseBindMatrices": ib, "skeleton": 0}],
        "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    if any("_faces" in m["name"] for m in mats):
        j["extensionsUsed"].append("KHR_texture_transform")
    if images:
        j["images"], j["textures"] = images, [{"source": i, "sampler": 0} for i in range(len(images))]
        j["samplers"] = [{"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071}]
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    blob += b"\0" * (-len(blob) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blob)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))


def build_from_table(key, detail, out_path):
    """A fighter whose model file holds everything, skeleton included."""
    prims, pieces, _, table = load_detail(detail, os.path.join(os.path.dirname(os.path.abspath(__file__)), "models"))
    if table is None:
        raise ValueError(f"{detail} has no skeleton table")
    rig, J = rig_from_table(table)
    bind_detail(rig, pieces, J, rig_chains(rig))
    bake_ao(pieces, 0.0075)
    os.makedirs(DST, exist_ok=True)
    write_glb(out_path or os.path.join(DST, f"duel_{key}.glb"), f"duel_{key}", prims, pieces, rig, [])
    print(f"{key}: {len(pieces)} pieces, {len(rig.names)} bones, {sum(len(p.pos) for p in pieces)} triangles")


def build(key, parts, verbose, skeleton=None, detail=None, out_path=None):
    prims = read_glb(os.path.join(SRC, f"mini_{key}.glb"))
    pieces = split_pieces(prims, parts)
    classify(key, pieces)
    if verbose:
        reg = {}
        for p in pieces:
            reg.setdefault(p.region, []).append(p.name)
        for r, n in sorted(reg.items()):
            print(f"   {r}: {' '.join(sorted(set(n)))}")
    rig, J = build_rig(key, pieces)
    guides = None
    if detail:
        prims, detailed, guides, _ = load_detail(detail, os.path.join(os.path.dirname(os.path.abspath(__file__)), "models"))
    dyn = dynamic_chains(rig, pieces, J, guides)
    if skeleton:
        with open(skeleton, "w") as f:
            json.dump({n: {"pos": p.tolist(), "rot": r.tolist()} for n, p, r in zip(rig.names, rig.pos, rig.rot)}, f, indent=1)
        print(f"{key}: skeleton written to {skeleton}")
        return
    if detail:
        pieces = detailed
        bind_detail(rig, pieces, J, dyn)
        bake_ao(pieces, 0.0075)
    else:
        bind(rig, pieces, J, dyn)
        bake_ao(pieces)
    os.makedirs(DST, exist_ok=True)
    write_glb(out_path or os.path.join(DST, f"duel_{key}.glb"), f"duel_{key}", prims, pieces, rig, CLOTH.get(key, []))
    print(f"{key}: {len(pieces)} pieces, {len(rig.names)} bones, {sum(len(p.pos) for p in pieces)} triangles")


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    options = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    if len(args) == 1 and not args[0].endswith(".json"):
        build_from_table(args[0], options["detail"], options.get("out"))
        sys.exit(0)
    data = json.load(open(args[0]))
    if options and len(args) != 2:
        sys.exit("--skeleton, --detail and --out work on one fighter at a time")
    failed = []
    for unit_key in args[1:] or sorted(data):
        try:
            build(unit_key, data[unit_key], "-v" in sys.argv, options.get("skeleton"), options.get("detail"), options.get("out"))
        except (StopIteration, ValueError, KeyError) as e:
            failed.append(unit_key)
            print(f"{unit_key}: FAILED {type(e).__name__} {e}")
    sys.exit(1 if failed else 0)
