"""Bram: broad grinning axeman with a copper beard and undercut, a scar over the left eye, quilted black jacket with blue borders, fur collar, bearded axe."""
from hair_paint import ribbons
from parts_orc import Orc
from parts import *
from parts_props import stand_collar
from parts_quilt import quilt, round_body

SKELETON = {
    "hip": (0.082, 0.540, 0.020), "knee": (0.101, 0.344, 0.017), "ankle": (0.134, 0.128, -0.035),
    "shoulder": (0.163, 0.854, -0.027), "neck": (0, 0.970, -0.040), "waist": 0.625,
    "elbow": (0.220, 0.704, -0.042), "hand": (0.268, 0.552, -0.006),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.370, 0.150), "base": (0.120, 0.128)},
}
F = Orc("bram", SKELETON, {
    "Skin": painted("bram_face.png", 0.62, faces=4), "Hair": painted("bram_hair.png", 0.52, 0.06), "Fur": painted("bram_fur.png", 0.85, 0.05), "Quilt": painted("bram_quilt.png", 0.80, 0.04),
    "Jacket": matte("#302b3a", 0.82), "Blue": matte("#3456ca", 0.62), "Trousers": matte("#1f1b26", 0.82), "Leather": matte("#673c30", 0.60), "Edge": matte("#87513a", 0.58), "Glove": matte("#5c3526", 0.62),
    "Boot": matte("#512c1d", 0.58), "Sole": matte("#33201a", 0.72), "Gold": GOLD, "Steel": metal("#a9a6b2", 0.34, 0.75), "Blade": metal("#d9d7e2", 0.20), "Wood": matte("#a8602e", 0.62), "Iron": matte("#3a2d2c", 0.55),
})
# ---------------------------------------------------------------- head
from head_bram import build_head

H = F.head(scale=0.84)
build_head(F, H)

# ---------------------------------------------------------------- quilted jacket
from parts_body_bram import mantle, skirt, sleeve, legs, glove

F.trunk([
    (.590,.119,.136,.099), (.628,.112,.130,.095), (.653,.112,.130,.095),
    (.678,.117,.134,.103), (.728,.135,.143,.121), (.777,.151,.154,.134),
    (.810,.158,.158,.139), (.845,.162,.146,.136), (.875,.156,.128,.123),
    (.906,.136,.098,.104), (.935,.083,.073,.073)], power=2.18)
F.cuirass(.629, .935, "Jacket", rows=16, count=32)
skirt(F)


def line(name, points, w, h, off, mat="Blue", count=13):
    """Border over the chest along (x, height) points."""
    q = even(np.array([(a, b, 0) for a, b in points], float), np.linspace(0, 1, count))
    t = np.radians(np.linspace(-89, 89, 179))
    ang = np.array([np.interp(p[0], F.T.at(np.full(179, p[1]), t)[:, 0], t) for p in q])
    p, n = F.T.on(q[:, 1], ang, off)
    F.add(name, "chest" if q[:, 1].mean() > 0.85 else "torso", mat, *sweep(p, bar(w, h, 0.3), n, crease=42))


line("placket", [(0, 0.878), (0, 0.80), (0, 0.72), (0, 0.640)], 0.018, 0.006, 0.001)
stand_collar(F, 0.861, 0.979, (0.102, 0.112), (0.087, 0.077), -0.012, open_=14, open_top=34, mat="Jacket", trim=("Blue", 0.0150, 0.0060), notch=0.066, back_up=.001, thick=0.008)
for s in (1, -1):
    line("neckline", [(0.030 * s, 0.914), (0.020 * s, 0.896), (0.0, 0.870)], 0.0170, 0.0070, 0.002, count=7)
F.belt(0.647, "Leather", w=0.049, off=0.009, buckle="Gold", size=(0.037, 0.026))
for part in F.M.parts:
    if part["name"].startswith(("belt", "buckle")):
        part["region"] = "torso"
        if part["name"].startswith("buckle"):
            part["P"][...,2] += .005
for a in (-34,-24,-12,12,24,34):
    c,n = F.T.on(.647, D(a), .017)
    F.add("punch", "torso", "Sole", *dome(c, n, .0044, .0016, 8, 1))
quilt(F.picture("bram_quilt.png"), body="#382d40", seam="#100d13", light="#584e5e")
round_body(F, ("cuirass", "coat"), "Quilt", 0.411, 0.973)

# ---------------------------------------------------------------- fur
T1, T2 = ("#6a4022", "#9c653a", "#dca673", "#c68c5c"), ("#5e381e", "#8d5932", "#cf9763", "#ba8051")
ribbons(F.picture("bram_fur.png"), [T1, T2, T1, ("#70462a", "#a66e42", "#e6b27e", "#cf9766"), T2, T1, T2, T1], dark=0.40, shine=0.65, at_=(0.45, 0.72))
mantle(F)

for s in (1, -1):
    sleeve(F, s)
    legs(F, s)
F.fist(-1, "Glove", 1.18, grip=.0165)
glove(F)

# ---------------------------------------------------------------- bearded axe
F.lathe("shaft", "Wood", [(0.0190, y) for y in np.linspace(-0.400, 0.352, 7)], 12)
F.lathe("butt", "Wood", [(0.0004, -0.446), (0.0160, -0.440), (0.0232, -0.422), (0.0232, -0.404), (0.0190, -0.396)], 14)
F.lathe("shaft_top", "Wood", [(0.0190, 0.352), (0.0222, 0.356), (0.0222, 0.376), (0.0190, 0.384), (0.0004, 0.385)], 14)
for y in (-0.385, -0.205, 0.090):
    F.lathe("shaft_ring", "Iron", [(0.0185, y - 0.0165), (0.0228, y - 0.0150), (0.0228, y + 0.0150), (0.0185, y + 0.0165)], 14)
F.block("axe_socket", "Steel", 0.262, 0.350, -0.036, 0.034, 0.0265, 0.008, chamfer=0.34)
EDGE = [(0.378, 0.148), (0.345, 0.171), (0.290, 0.187), (0.230, 0.186), (0.170, 0.164), (0.120, 0.128), (0.086, 0.098)]
BACK = [(0.371, 0.146), (0.336, 0.157), (0.288, 0.165), (0.234, 0.162), (0.180, 0.146), (0.130, 0.120), (0.0865, 0.0978)]
NECK = [(0.342, 0.030), (0.320, 0.029), (0.296, 0.029), (0.276, 0.030), (0.264, 0.050), (0.215, 0.090), (0.0870, 0.0976)]
NECK = [(0.344, 0.030), (0.328, 0.030), (0.306, 0.030), (0.284, 0.030), (0.262, 0.040), (0.214, 0.092), (0.0870, 0.0976)]
F.crescent(EDGE, BACK, NECK, thick=(0.0170, 0.0110, 0.0085, 0.0003), mats=("Steel", "Blade"), rows=21)
wx = F.bones["weapon"][1][:, 0]
for s in (1, -1):
    F.add("axe_rivet", "weapon", "Iron", *dome(F.wp((0.0262 * s, 0.306, 0.0)), wx * s, 0.0135, 0.0085, 14, 3))
# Nearly the same colours share one material: at most 13 on a fighter.
SAME = {"Glove": "Leather", "Boot": "Leather", "Trousers": "Jacket"}
for part in F.M.parts:
    part["mat"] = SAME.get(part["mat"], part["mat"])
F.save()
