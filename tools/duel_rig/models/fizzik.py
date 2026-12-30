"""Fizzik, the goblin alchemist: brass goggles on the brow, long hooked nose, violet coat with a gold-rimmed collar, bandolier with vials, stained apron, two flasks."""
from parts_flask import bottle, cone_flask, potions, round_flask, stained, tube
from parts_fleece import plain
from parts_body_fizzik import breeches, boot, apron, sleeve, hands
from parts_orc import Orc
from parts_props import stand_collar
from parts import *

SKELETON = {
    "hip": (0.068, 0.382, 0.018), "knee": (0.092, 0.218, 0.065), "ankle": (0.096, 0.081, -0.034),
    "shoulder": (0.122, 0.553, -0.019), "elbow": (0.199, 0.448, -0.043), "hand": (0.257, 0.315, 0.022),
    "neck": (0, 0.700, -0.021), "waist": 0.432,
    # The cyan flask stands on the open right hand, where others have their light; the red one hangs in the left hand like a book.
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.095, "base": 0.045},
    "shield": {"hand": "l", "out": (0.10, 0, 1), "face": 0.020},
    "chains": {"tabard0": ("hips", 4, [(0, 0.491, 0.075), (0, 0.300, 0.137), (0, 0.232, 0.157)]),
               "tabard1": ("hips", 4, [(0, 0.409, -0.101), (0, 0.310, -0.106), (0, 0.232, -0.103)])},
}
F = Orc("fizzik", SKELETON, {
    "Skin": painted("fizzik_face.png", 0.60, faces=4), "Hair": painted("fizzik_hair.png", 0.68, 0.05), "Coat": matte("#52256b", 0.82, glow=0.04), "Dark": matte("#2b1838", 0.85),
    "Apron": painted("fizzik_apron.png", 0.72, 0.04), "Strap": matte("#74412f", 0.62), "Boot": matte("#844835", 0.58), "Gold": GOLD,
    "Lens": {**matte("#8d5fd0", 0.16), "glow": 0.18}, "Potion": painted("fizzik_potions.png", 0.16, 0.06),
})
stained(F.picture("fizzik_apron.png"), "#a5603f", "#74402d", [(0.24, 0.24, 0.10), (0.78, 0.27, 0.10), (0.60, 0.60, 0.15), (0.34, 0.66, 0.026)])
potions(F.picture("fizzik_potions.png"), [("#057f88", "#38c2bd", 0.70), ("#e02f34", "#ff8078", 0.56), ("#7e3fc4", "#b98aec", 0.80), ("#f39c12", "#ffd06a", 0.80), ("#4fae37", "#a0e27c", 0.80)])

# ---------------------------------------------------------------- head
from head_fizzik import build_head
build_head(F, F.head(scale=1.12))

# ---------------------------------------------------------------- body
# The drawn ear span is just over half the standing height.
pivot = F.j("head")
for part in F.M.parts:
    if part["region"] == "head":
        part["P"][:] = pivot + 1.070 * (part["P"] - pivot) + v3(0, .020, -.014)
    elif part["region"] == "neck":
        part["P"] += np.clip((part["P"][..., 1:2] - .63) / .06, 0, 1) * v3(0, .014, .014)

F.trunk([(.292, .012, .012, .012), (.320, .073, .052, .046),
         (.373, .101, .079, .071),
         (.415, .105, .099, .082), (.461, .099, .094, .079),
         (.528, .104, .084, .093), (.567, .105, .075, .092),
         (.601, .089, .068, .073), (.627, .051, .056, .051)], power=2.15)
F.bare_trunk(.292, .626, "Coat", rows=18, count=28)
stand_collar(F, .584, .657, (.068, .068), (.091, .087), -.015, open_=2, open_top=24,
             mat="Coat", trim=("Gold", .010, .004), notch=.024, back_up=.016, thick=.008)


def shoulder_strap(name, front, back, s, w, off, h=0.0065):
    """Over the shoulder in one piece: front and back are (degrees, height) points on the trunk, from the shoulder on."""
    a, na = F.skin_at(np.array([q[1] for q in front]), np.radians([q[0] for q in front]), off)
    b, nb = F.skin_at(np.array([q[1] for q in back]), np.radians([q[0] for q in back]), off)
    top = np.array([(0.098 * s, 0.595, 0.035), (0.110 * s, 0.611, -0.018), (0.098 * s, 0.595, -0.067)]) + v3(0, off, 0)
    nt = unit(np.array([(0.25 * s, 0.75, 0.65), (0.15 * s, 1, 0), (0.25 * s, 0.75, -0.65)]))
    way, n = np.concatenate([a[::-1], top, b]), np.concatenate([na[::-1], nt, nb])
    q = np.linspace(0, 1, 41)
    fine = spline(way, np.linspace(0, 1, 240))
    bend = np.stack([np.interp(np.linspace(0, 1, 240), np.linspace(0, 1, len(n)), n[:, i]) for i in range(3)], 1)
    k = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(fine, axis=0), axis=1))])
    path, nn_ = (np.stack([np.interp(q, k / k[-1], g[:, i]) for i in range(3)], 1) for g in (fine, bend))
    F.add(name, "torso", "Strap", *sweep(path, bar(w, h, 0.25), unit(nn_), crease=42))


# Each strap continues past the ribs and tucks beneath the belt.
shoulder_strap("strap_b", [(48,.572),(27,.535),(0,.493),(-30,.456),(-56,.440),(-79,.443),(-109,.437),(-128,.419)],
               [(134,.572),(158,.535),(190,.485),(230,.444),(252,.432),(266,.419)], 1, .052, .009)
shoulder_strap("strap_a", [(-48,.572),(-34,.541),(-10,.478),(14,.425),(23,.407)],
               [(-134,.572),(-158,.535),(-190,.485),(-230,.444),(-256,.437),(-286,.435),(-308,.419)], -1, .052, .005)
F.trunk_band("belt", .414, 0, 360, "Strap", .042, .012, .009, 32, closed=True)
for g, y, turn in ((-36, 0.551, (1, 0.68, 0)), (-149, 0.555, (-1, 1.15, 0))):
    rear = g < -90
    p, n = F.skin_at(np.array([y]), np.array([D(g)]), .010 if rear else .015)
    F.loop("buckle", "torso", "Gold", p[0], n[0], turn,
           (.023, .027) if rear else (.026, .032), wire=.011 if rear else .0125,
           h=.004 if rear else .0085, pin=False)
    if rear:
        # Curve the brass around the ribs instead of leaving a tangent frame.
        P = F.M.parts[-1]["P"]
        P[..., 2] += 4.5*(P[..., 0]-p[0, 0])**2
for g, y, o in ((43, 0.562, 0.019), (-46, 0.441, 0.019), (-196, 0.476, 0.0150)):
    p, n = F.skin_at(np.array([y]), np.array([D(g)]), o)
    F.add("stud", "torso", "Gold", *dome(p[0], n[0], 0.0110, 0.0080, 12, 3))
lean = unit(v3(-0.26, 0.96, 0.10))
for x, y, cell in ((-0.010, 0.463, 2), (0.032, 0.475, 3), (0.069, 0.487, 4)):
    g = np.linspace(-0.2, 1.4, 161)
    q = F.skin_at(np.full(161, y), g)[0]
    p, n = F.skin_at(np.array([y]), np.array([np.interp(x, q[:, 0], g)]), 0.0360)
    up = unit(lean - n[0] * (lean @ n[0]) * 0.85)
    bottle(F, "vial", "torso", tube(0.0155, 0.094), p[0] - up * 0.050, up, cell=cell, sides=12, front=n[0])
    F.spin("vial_loop", "torso", "Strap", [(0.0150, -0.0150), (0.0225, -0.0140), (0.0230, 0.0), (0.0225, 0.0140), (0.0150, 0.0150)], p[0], up, sides=12)


apron(F)
for s in (1, -1):
    breeches(F, s)
    boot(F, s)
    sleeve(F, s)
    hands(F, s)
W, M = F.bones["weapon"][1], F.bones["shield"][1]
bottle(F, "flask", "weapon", round_flask(0.052), F.wp((0, 0.014, 0.036)), W[:, 1], cell=0, sides=18, front=-W[:, 0])
bottle(F, "red_flask", "shield", cone_flask(0.058, high=2.95), F.sp((0, -0.126, 0)), M[:, 1], cell=1, sides=18, front=M[:, 2])

plain(F, "Skin", (0.004, 0.004))
plain(F, "Apron", (0.02, 0.96))
F.save()
