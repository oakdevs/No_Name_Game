"""Skeleton of a duel fighter from a short table, with the bone names and rules the duel code relies on.

The table replaces the joints that used to be read from the board miniature. Metres, +Y up, the fighter looks to +Z,
its left side is +X. Only the left side is given; the right one is its mirror image unless "<joint>_r" says otherwise:

    SKELETON = {
        "hip": (0.10, 0.52, 0), "knee": (0.13, 0.32, 0.01), "ankle": (0.15, 0.12, 0),
        "shoulder": (0.19, 0.79, 0), "elbow": (0.26, 0.66, 0), "hand": (0.32, 0.50, 0.03),
        "neck": (0, 0.90, -0.03),                                # where the head turns
        "weapon": {"hand": "r", "way": (0, 0.1, 1), "edge": (0, -1, 0), "tip": 0.52, "base": 0.18},
        "shield": {"hand": "l", "out": (0.1, 0, 1), "face": 0.10},              # leave out without one
        "cape": [(0.13, 0.78, -0.11), (0.20, 0.45, -0.17), (0.24, 0.17, -0.22)],  # left edge, top to hem
        "chains": {"tabard0": ("hips", 4, [(0, 0.55, 0.13), (0, 0.32, 0.14)])},   # hanging parts
    }

Rules (src/ui/duel/duel_rig.gd):
  * every bone rests without rotation, except "weapon" and "shield"
  * "weapon": origin in the hand, +Y to the tip, +Z to the cutting edge. "tip"/"base" (height, or height and distance
    towards the edge) mark what draws the trail: the blade of a sword, the edge of an axe
    "held": height of the hand on the drawn weapon, if that is not 0. A swung axe slips through the hand by up to 0.30:
    leave so much shaft below the hand, or the fist closes on air
  * a bow: "hand": "l", +Y to the tip of the upper limb, +Z to the target. "string": {"nock": (height, distance towards the
    target, so below 0), "ends": (upper, lower height)} adds the bone "weapon_string"; moved back it draws string and limbs
  * "shield": origin in the hand, +Z out of the face, +Y up; "held": height of the hand on the drawn shield, 0 is its middle
  * "weapon_l": {"hand": "l", "way", "edge", "tip", "base"}: a second weapon in the other hand. Bones "weapon_l",
    "weapon_l_tip", "weapon_l_base", built like those of "weapon"; its mesh parts have the region "weapon_l"
  * the fist is stiff on the weapon: in the resting pose the forearm must meet the grip as it does in a fight, about at
    a right angle, with the edge on the far side of the forearm. A hanging arm therefore points the weapon forwards.
  * the shield arm rests bent, with the forearm pointing at the back of the shield
  * "skirt": {"follow": 0..1, "swing": 0..1}: how far the regions "robe" and "gown:.." go along with the thighs (0.85 if left
    out) and how much of a gown hangs from its chains (0.42)
  * a cape has six joints at each edge; chains with "hair" in the name swing like hair, "bandana" like ribbons,
    everything else like cloth
"""
import numpy as np

CAPE_JOINTS = 6


def unit(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-9)


def curve(points, count):
    """`count` points along a smooth line, evenly spaced in the parameter."""
    P = np.array(points, float)
    if len(P) == 2:
        return P[0] + (P[1] - P[0]) * np.linspace(0, 1, count)[:, None]
    n = len(P) - 1
    out = []
    for t in np.linspace(0, n, count):
        i = min(int(t), n - 1)
        f = t - i
        a, b, c, d = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, n)]
        out.append(0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3))
    return np.array(out)


def frame(y, z):
    y = unit(y)
    z = unit(np.asarray(z, float) - y * np.dot(z, y))
    return np.stack([np.cross(y, z), y, z], 1)


def bones(table):
    """[(name, parent, position, rotation)], parents first."""
    out = []

    def add(name, parent, pos, rot=None):
        out.append((name, parent, np.array(pos, float), np.eye(3) if rot is None else rot))

    def joint(name, s):
        if s == "r" and name + "_r" in table:
            return np.array(table[name + "_r"], float)
        return np.array(table[name], float) * ([1, 1, 1] if s == "l" else [-1, 1, 1])

    hip_y = joint("hip", "l")[1]
    add("root", None, (0, 0, 0))
    add("hips", "root", (0, hip_y, 0))
    add("chest", "hips", (0, table.get("waist", hip_y + 0.06), 0))
    add("head", "chest", table["neck"])
    for s in "lr":
        add("pauldron_" + s, "chest", joint("shoulder", s))
        add("uarm_" + s, "chest", joint("shoulder", s))
        add("farm_" + s, "uarm_" + s, joint("elbow", s))
        add("hand_" + s, "farm_" + s, joint("hand", s))
        add("thigh_" + s, "hips", joint("hip", s))
        add("shin_" + s, "thigh_" + s, joint("knee", s))
        add("foot_" + s, "shin_" + s, joint("ankle", s))
    if "weapon" in table:
        w = table["weapon"]
        s = w.get("hand", "r")
        o, R = joint("hand", s), frame(w["way"], w["edge"])
        add("weapon", "hand_" + s, o, R)
        for tag in ("tip", "base"):
            y, z = w[tag] if np.ndim(w[tag]) else (w[tag], 0.0)
            add("weapon_" + tag, "weapon", o + R @ np.array([0, y - w.get("held", 0.0), z], float))
        if "string" in w:
            y, z = w["string"]["nock"]
            add("weapon_string", "weapon", o + R @ np.array([0, y - w.get("held", 0.0), z], float))
    if "weapon_l" in table:
        w = table["weapon_l"]
        s = w.get("hand", "l")
        o, R = joint("hand", s), frame(w["way"], w["edge"])
        add("weapon_l", "hand_" + s, o, R)
        for tag in ("tip", "base"):
            y, z = w[tag] if np.ndim(w[tag]) else (w[tag], 0.0)
            add("weapon_l_" + tag, "weapon_l", o + R @ np.array([0, y, z], float))
    if "shield" in table:
        w = table["shield"]
        s = w.get("hand", "l")
        z = unit(w["out"])
        o, R = joint("hand", s), frame(np.array([0, 1, 0]) - z * z[1], z)
        add("shield", "hand_" + s, o, R)
        add("shield_face", "shield", o + z * w["face"])
    if "cape" in table:
        left = curve(table["cape"], CAPE_JOINTS)
        for tag, side in (("l", 1), ("r", -1)):
            for i, p in enumerate(left):
                add(f"cape_{tag}_{i}", "chest" if i == 0 else f"cape_{tag}_{i - 1}", p * [side, 1, 1])
    for name, (parent, count, points) in table.get("chains", {}).items():
        for i, p in enumerate(curve(points, count)):
            add(f"dyn_{name}_{i}", parent if i == 0 else f"dyn_{name}_{i - 1}", p)
    return out
