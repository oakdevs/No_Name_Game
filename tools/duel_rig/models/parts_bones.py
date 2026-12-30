"""Bones: hands (open, hanging, closed round a grip), long bones, wrist rings. In the model's space."""
from parts_charms import frame  # noqa: F401
from parts_props import turned_piece
from surfaces import *  # noqa: F401,F403


def bone_rod(F, name, region, mat, a, b, r, sides=7, knob=1.45, share=0.24, **k):
    """Long bone from a to b: thin in the middle, thick at the ends. r: radius in the middle, or (at a, at b)."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    ln = np.linalg.norm(b - a)
    r0, r1 = (r, r) if np.ndim(r) == 0 else r
    rows = [(0.0004, 0), (r0 * knob * 0.86, ln * 0.03), (r0 * knob, ln * share * 0.45), (r0, ln * share * 1.35), (r1, ln * (1 - share * 1.35)), (r1 * knob, ln * (1 - share * 0.45)), (r1 * knob * 0.86, ln * 0.97), (0.0004, ln)]
    turned_piece(F, name, region, mat, rows, a, b - a, sides, crease=75, **k)


def bone_hand(F, s, pose="open", mat="Bone", scale=1.0, sides=7, wrist=0.0165, name="bone_hand"):
    """Hand of bare bones. pose: "open" (the palm looks along the weapon's +Y, the fingers along its +Z, as parts_magic.open_hand),
    "grip" (closed round the weapon's or shield's axis, as Fighter.fist) or "loose" (hangs, half curled, on an arm that holds nothing)."""
    t = TAG[s]
    el, wr, fa = F.forearm_frame(s)[:3]
    held = next((b for b in ("weapon", "shield") if b in F.table and F.table[b].get("hand", "r" if b == "weapon" else "l") == t), "weapon")
    if pose == "loose":
        z = fa
        y = unit(v3(-s, 0, -0.25) - fa * (v3(-s, 0, -0.25) @ fa))
    else:
        y, z = F.bones[held][1][:, 1], F.bones[held][1][:, 2]
    if pose == "grip":  # x: palm side to finger tips, y: along the grip, z: away from the arm
        M = np.stack([np.cross(y, z) * -s, y, z], 1)
        g = 0.0145 / scale
        o = g + 0.0085
        fingers = [([v3(-0.012, h * 0.7, -0.030), v3(-o - 0.004, h, 0.002), v3(-o * 0.55, h, o * 1.06 * f), v3(o * 0.72, h, o * 1.02 * f), v3(o * 0.85, h, -o * 0.35)], r) for h, r, f in ((0.0270, 0.0062, 1.0), (0.0088, 0.0066, 1.07), (-0.0095, 0.0063, 1.03), (-0.0268, 0.0056, 0.92))]
        thumb = ([v3(-0.004, 0.026, -0.034), v3(o * 0.95, 0.040, -0.014), v3(o * 0.80, 0.044, o * 0.80), v3(-o * 0.25, 0.043, o * 1.15)], 0.0066)
        foot = [v3(-0.010, h, -0.034) for h in (0.016, 0.0, -0.016)]
        back = v3(-0.004, 0, -0.050)
    else:
        M = np.stack([np.cross(y, z) * s, y, z], 1)  # x: to the thumb
        fingers = []
        for x, z0, ln, r, bow in ((0.0225, 0.046, 0.98, 0.0062, 0.75), (0.0075, 0.050, 1.10, 0.0066, 0.90), (-0.0075, 0.048, 1.04, 0.0063, 1.10), (-0.0215, 0.042, 0.86, 0.0056, 1.35)):
            g = bow * (1.0 if pose == "open" else 1.55)
            fan = x * (0.42 if pose == "open" else 0.10)
            reach_ = 1.0 if pose == "open" else 0.90
            fingers.append(([v3(x * 0.62, 0, 0.012), v3(x, 0.000, z0), v3(x + fan * 0.6, 0.006 + 0.008 * g, z0 + 0.027 * ln * reach_), v3(x + fan, 0.014 + 0.018 * g, z0 + 0.046 * ln * reach_), v3(x + fan * 1.3, 0.025 + 0.027 * g, z0 + 0.061 * ln * reach_)], r))
        thumb = ([v3(0.012, 0.000, 0.006), v3(0.030, 0.008, 0.020), v3(0.042, 0.018, 0.038), v3(0.047, 0.032, 0.056)], 0.0068)
        foot = [v3(x, 0, 0.006) for x in (0.012, 0.0, -0.012)]
        back = v3(0, 0, -0.012)
    put = lambda q: wr + M @ (np.asarray(q, float) * scale)
    for pts, r in fingers + [thumb]:
        for i, (a, b) in enumerate(zip(pts[:-1], pts[1:])):
            last = i == len(pts) - 2
            a, b = put(a), put(b)
            q = r * scale * (1 - 0.07 * i)
            if last:  # the end runs out to a blunt claw
                ln = np.linalg.norm(b - a) * 1.12
                turned_piece(F, name, "hand", mat, [(0.0004, 0), (q * 1.25, ln * 0.04), (q * 1.30, ln * 0.14), (q * 0.98, ln * 0.36), (q * 0.86, ln * 0.62), (q * 0.42, ln * 0.92), (0.0004, ln)], a, b - a, sides, crease=75, side=t, ao=0.7)
            else:
                bone_rod(F, name, "hand", mat, a, b, q * 0.92, sides, 1.42, side=t, ao=0.7)
    f = lambda p: np.minimum.reduce([ball(p, put(q), (0.0100 * scale,) * 3) for q in foot] + [ball(p, put(back), (0.0125 * scale,) * 3)])
    g = lambda p: join(f(p), bone(p, put(foot[0]), put(foot[2]), 0.0080 * scale, 0.0080 * scale), 0.004)
    c = put(foot[1])
    P, N = field_mesh(g, c - 0.036 * scale, c + 0.036 * scale, 0.0030 * scale, 260)
    F.add(name + "_wrist", "hand", mat, P, N, side=t, ao=0.7)
    bone_rod(F, name + "_arm", "farm", mat, el + (wr - el) * 0.45, put(back) + fa * 0.004, wrist * 0.72 * scale, 8, 1.3, 0.14, side=t)
    return put


def wrist_ring(F, s, at_=0.86, r=0.030, w=0.022, h=0.0065, mat="Silver", name="wrist_ring"):
    """Band round the forearm at the share `at_` between elbow and wrist."""
    el, wr = F.j("farm_" + TAG[s]), F.j("hand_" + TAG[s])
    d = unit(wr - el)
    c = el + (wr - el) * at_
    turned_piece(F, name, "farm", mat, [(r - h, -w / 2), (r - h * 0.2, -w / 2), (r, -w * 0.32), (r, w * 0.32), (r - h * 0.2, w / 2), (r - h, w / 2)], c, d, 20, crease=45, side=TAG[s])
