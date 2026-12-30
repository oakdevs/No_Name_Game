"""Zogzog, the goblin shaman: crimson cap pulled over one eye, big nose, fur collar, bone necklace, purple tunic, staff of bones."""
from face_drawn import drawn_face
from parts_charms import bead, bone_shaft, horned_crystal, small_skull, soft_leaf, spike, tooth
from parts_fur import strokes
from parts_goblin import *
from parts_orc import *
from parts_body_zogzog import coat, limbs, ruff

SKELETON = {
    "hip": (.098, .347, -.009), "knee": (.122, .200, .058), "ankle": (.129, .063, -.020),
    "shoulder": (.161, .557, -.026), "elbow": (.238, .477, -.042), "hand": (.285, .386, -.021),
    "hand_r": (-.292, .332, .008),
    "neck": (0, .655, -.045), "waist": .438,
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.440, "base": 0.340},
    "chains": {"tabard0": ("hips", 4, [(0, 0.414, 0.146), (0, 0.285, 0.154), (0, 0.200, 0.160)]), "tabard1": ("hips", 4, [(0, 0.414, -0.134), (0, 0.285, -0.156), (0, 0.200, -0.172)])},
}
F = Orc("zogzog", SKELETON, {
    "Skin": painted("zogzog_face.png", 0.55, 0.10, faces=4), "EarIn": matte("#d98a58", 0.70), "Red": matte("#b31a30", 0.74, glow=0.04), "Purple": matte("#4e2449", 0.80, glow=0.04),
    "Fur": painted("zogzog_fur.png", 0.85, 0.05), "Bone": matte("#ecd3a8", 0.55), "Leaf": matte("#4f9423", 0.60, side_colour=False), "Bead": metal("#e3140f", 0.18, 0.05),
    "Leather": matte("#6e3a22", 0.58), "Gold": GOLD, "Steel": metal("#aca2a4", 0.34, 0.72), "Dark": matte("#3a2120", 0.74), "Crystal": matte("#b4ff1e", 0.20, glow=0.95),
})

# ---------------------------------------------------------------- head
from head_zogzog import head
head(F, F.head())

# ---------------------------------------------------------------- body
coat(F)

# Neck cloth: two folds that meet in a point.
a = np.radians(np.linspace(-180, 180, 25))
near = np.clip(1 - np.abs(np.degrees(a)) / 75, 0, 1)
G = []
for v in (0, 0.07, 0.20, 0.36, 0.46, 0.60, 0.80, 1):
    top = 0.703 - 0.065 * near ** 0.74
    low_ = 0.624 - 0.046 * near ** 1.1
    out = np.interp(v, [0, 0.07, 0.20, 0.36, 0.46, 0.60, 0.80, 1], [-0.011, 0.003, 0.006, -0.004, 0.002, 0.011, 0.008, -0.003])
    y = top + (low_ - top) * v
    rx, rf, rb = 0.122 + 0.008 * v + out, 0.192 + 0.002 * v + out, 0.082 + 0.012 * v + out
    G.append(np.stack([rx * np.sin(a), y, np.where(np.cos(a) > 0, rf, rb) * np.cos(a) * (1 + 0.02 * near ** 6) - 0.014], -1))
F.cloth("neckcloth", "chest", "Red", np.array(G), 0.006, 60, (0, 0.62, -0.02))

# Fur over the shoulders.
strokes(F.picture("zogzog_fur.png"), root="#74503a", body="#a88062", light="#c39c7c", tip="#d8b797", contrast=0.12, hairs=2200)
ruff(F)

# Necklace.
first = len(F.M.parts)
n = v3(0, 0.10, 1)
small_skull(F, v3(0, 0.531, 0.139), v3(0, -0.05, 1), 0.060)
for s in (1, -1):
    at_s = lambda x, y, z: v3(x * s, y, z)
    bead(F, at_s(0.063, 0.592, 0.126), 0.0098, "Leather", sides=10, rows=6)
    bead(F, at_s(0.048, 0.571, 0.135), 0.0112, "Bead")
    bead(F, at_s(0.0305, 0.555, 0.139), 0.0100, "Leaf")
    for x, y, z in ((0.0555, 0.582, 0.131), (0.0395, 0.562, 0.138), (0.0400, 0.549, 0.138)):
        bead(F, at_s(x, y, z), 0.0048, "Gold", sides=8, rows=5)
    tooth(F, at_s(0.066, 0.588, 0.130), at_s(0.094, 0.534, 0.128), 0.0140)
    tooth(F, at_s(0.0440, 0.557, 0.138), at_s(0.0570, 0.490, 0.140), 0.0128)
    bead(F, at_s(0.0915, 0.531, 0.130), 0.0042, "Gold", sides=8, rows=5)
    soft_leaf(F, at_s(0.0915, 0.529, 0.131), v3(0.02 * s, -1, 0.06), v3(0.25 * s, 0.05, 1), 0.072, 0.0165, "EarIn" if s > 0 else "Leaf", "chest", steps=8, tone=(1.1, 0.92, 0.55) if s > 0 else None)

for part in F.M.parts[first:]:
    p=part["P"]
    p[...,1]+=.022
    p[...,2]+=.014*np.clip(1-abs(p[...,0])/.058,0,1)
    # Lay the lower ornaments on the rounded chest below the scarf.
    p[...,2]+=np.interp(p[...,1],[.47,.53,.56,.58,.61],[.001,.005,.017,.026,.036])

limbs(F)

# ---------------------------------------------------------------- staff
U = 0.00083
y = lambda px: (560 - px) * U
bone_shaft(F, y(990), y(396), [y(q) for q in (828, 718, 612, 505)], r=0.0148, knob=0.0225)
F.lathe("staff_wood", "Leather", [(0.0140, y(398)), (0.0150, y(380)), (0.0142, y(345)), (0.0158, y(300)), (0.0170, y(262)), (0.0190, y(236)), (0.0150, y(222))], 10, crease=70)
for a, b in ((330, 300), (300, 268)):
    F.lathe("staff_wrap", "Red", [(0.0150, y(a)), (0.0235, y(a - 4)), (0.0250, y((a + b) / 2)), (0.0235, y(b + 4)), (0.0150, y(b))], 14, crease=70)
horned_crystal(F, y(236), [(0.004, 0.0), (0.026, 0.022), (0.052, 0.058), (0.058, 0.092), (0.044, 0.116), (0.026, 0.122)], gem=(0.0325, 0.040, 0.108, 0.178), wood="Leather")
W = F.bones["weapon"][1]
soft_leaf(F, F.wp((0.004, y(262), 0.018)), W @ v3(0, 0.05, 1), W @ v3(0.2, 1, 0), 0.070, 0.0120, "Leaf", "weapon", bend=-0.55)
F.save()
