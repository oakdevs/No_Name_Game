"""Captain Vael: black leather armour with silver edges and rubies, red cloak draped over the left shoulder, violet ponytail, burnt cheek, long spear."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_body_knight_boss import mantle, glove, greave, sleeve, poleyn, hip_plates, fit_boot, spear_hand, jewel, breeches
from parts_curls import Curls, curl, fit_hair
from parts_finery import star
from parts_poles import diamond_butt, outline_blade, pole
from parts_man import man
from parts_props import *

SCALE, NECK = 0.92, v3(0, 0.913, -0.006)
AT = lambda x, y, z: tuple(NECK + SCALE * (v3(x, y, z) - v3(0, 0.801, -0.042)))  # the head's space in the model's
SKELETON = {
    "hip": (0.103, 0.553, -0.009), "knee": (0.135, 0.319, 0.013), "ankle": (0.157, 0.119, 0.004),
    "shoulder": (0.154, 0.805, -0.022), "neck": tuple(NECK), "waist": 0.606,
    "elbow": (0.232, 0.652, -0.043), "hand": (0.299, 0.486, -0.003),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.780, "base": 0.560},
    "cape": [(0.118, 0.810, -0.085), (0.198, 0.580, -0.130), (0.308, 0.175, -0.112)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.590, 0.118), (0, 0.45, 0.138), (0, 0.330, 0.146)]),
               "tail0": ("head", 5, [AT(0, 1.055, -0.150), AT(0.036, 0.960, -0.225), AT(0.044, 0.830, -0.232), AT(0.028, 0.680, -0.200)])},
}
F = Fighter("knight_boss", SKELETON, {
    "Skin": painted("knight_boss_face.png", 0.62, faces=4), "Hair": painted("knight_boss_hair.png", 0.52, 0.05),
    "Dark": metal("#34303c", 0.42, 0.35), "Cloth": matte("#25222c", 0.80), "Silver": metal("#cfc3c4", 0.34, 0.75), "Cord": matte("#d9cbc8", 0.55), "Ruby": metal("#d81a16", 0.15, 0.2, glow=0.25), "Gold": GOLD,
    "Cloak": matte("#a81a26", 0.80), "Glove": matte("#2c2934", 0.62), "Boot": matte("#2a2731", 0.50), "Sole": metal("#a89da1", 0.40, 0.5), "Steel": metal("#c6c2cc", 0.22),
})
# ---------------------------------------------------------------- head
FACE = ((0.7745, 0.0060), (0.7800, 0.0170), (0.7850, 0.0240), (0.7900, 0.0300), (0.8000, 0.0420), (0.8100, 0.0505), (0.8200, 0.0560), (0.8300, 0.0588), (0.8400, 0.0608), (0.8600, 0.0625), (0.8800, 0.0635), (0.9000, 0.0640), (0.9200, 0.0610), (0.9400, 0.0540))
H = F.head(scale=SCALE, **man(FACE, width=0.77, ear=1.12, ear_low=0.006, neck=(0.048, 0.044), nose={"y": 0.8420, "z": 0.1010, "tip": 0.0050, "bridge": 0.0040, "wing": 0.0042, "wing_x": 0.0085}))
from head_knight_boss import build_head
build_head(F, H)

# ---------------------------------------------------------------- trunk
F.trunk([(0.545, 0.104, 0.094, 0.086), (0.606, 0.105, 0.115, 0.079), (0.675, 0.103, 0.119, 0.078), (0.750, 0.132, 0.123, 0.101), (0.810, 0.137, 0.098, 0.101), (0.850, 0.080, 0.062, 0.070)])
F.cuirass(0.575, 0.842, "Cloth")
F.trunk_plate("breast", lambda a: 0.694 + 0.020 * np.abs(np.sin(np.radians(a) * 2.6)), 0.815, -76, 76, mat="Dark", off=0.006, keel=0.004, trim=("Silver", "b", 0.0115, 0.0055))
F.trunk_plate("belly", 0.618, lambda a: 0.690 + 0.018 * np.abs(np.sin(np.radians(a) * 2.6)), -62, 62, mat="Dark", off=0.004, keel=0.004)
for s in (1, -1):
    F.trunk_band("belly_line", lambda a: 0.690 - 0.00006 * (np.abs(a) - 58) ** 2 * 0.55, *sorted((14 * s, 58 * s)), "Silver", 0.0085, 0.0050, 0.0085, 13)
F.trunk_band("belt", 0.607, 0, 360, "Dark", 0.044, 0.0085, 0.011, 26, closed=True)
for d in (-1, 1):
    F.trunk_band("belt_edge", 0.607 + d * 0.0170, 0, 360, "Silver", 0.0110, 0.0055, 0.0200, 26, round_=True, closed=True)
jewel(F,"buckle", "torso", (0, 0.602, 0.138), (0, 0.05, 1), (0, 1, 0), 0.0285, 0.0345, 0.024)

# ---------------------------------------------------------------- cloak: cape, drape from the brooch over the left shoulder, folds behind
B = v3(-0.085, 0.800, 0.124)
mantle(F)
stand_collar(F, 0.822, 0.914, (0.082, 0.088), (0.078, 0.078), -0.009, open_=1.5, open_top=13, mat="Dark", trim=("Silver", 0.0120, 0.0050), notch=0.016)
F.gem("collar_gem", "chest", "Ruby", (0, 0.834, 0.088), (0, 0.22, 1), (0, 1, 0), 0.0150, 0.0185, 0.010, setting="Silver", setting_w=0.0085)
bn = unit(v3(-0.30, 0.18, 1))
bc = B + bn * 0.016
turned_piece(F, "brooch", "capelet", "Dark", [(0.031, -0.008), (0.031, 0.003), (0.0005, 0.003)], bc, bn, 20)
ring(F, "brooch_rim", "capelet", "Silver", bc + bn * 0.004, bn, 0.0310, 0.0052, 5, 20)
star(F, bc + bn * 0.004, bn, v3(0, 1, 0), 0.0290, 0.0320, 0.0080, mat="Silver", region="capelet", pinch=0.34, name="brooch_star")
F.gem("brooch_gem", "capelet", "Ruby", bc + bn * 0.009, bn, v3(0, 1, 0), 0.0125, 0.0165, 0.010)
q = np.linspace(-0.15, np.pi + 0.15, 15)
rope(F, "brooch_rope", "capelet", "Cord", np.stack([bc[0] - 0.006 + 0.0255 * np.cos(q), bc[1] - 0.023 - 0.081 * np.sin(q), bc[2] + 0.004 - 0.004 * np.sin(q)], -1), 0.0094, pitch=0.029, step=0.0068, sides=7)
F.add("shoulder_strap", "chest", "Silver", *sweep(even(np.array([bc + (-0.004, 0.028, -0.006), (-0.092, 0.841, 0.090), (-0.088, 0.854, 0.006)]), np.linspace(0, 1, 7)), bar(0.0140, 0.0060, 0.3), unit(v3(-0.3, 0.8, 0.5)), crease=42))

# ---------------------------------------------------------------- arms
chevron = lambda ph: -0.024*np.sin(np.radians(ph)) -0.014 * np.clip(1 - np.abs(np.abs(ph) - 30) / 44, 0, 1)
for s in (1, -1):
    t = TAG[s]
    if s < 0:
        F.shoulder_plate("lame", s, [(.052,-.010), (.074,-.050), (.106,-.069)], (-108,111), center=(.044,0,.006), lean=(.08,1,0), region="lame", squash=1.13, nv=4, dip=chevron, mat="Dark", trim=("Silver","b",.016,.006))
        F.shoulder_plate("pauldron", s, [(.001,.052),(.047,.045),(.080,.018),(.109,-.010)], (-160,160), center=(.023,.006,0), lean=(.13,1,0), closed=True, region="lame", dip=chevron, mat="Dark", trim=("Silver","b",.016,.006))
    if s > 0:
        sleeve(F)
    else:
        F.arm(s, "Cloth", r=(0.033, 0.034, 0.039, 0.032), tris=280, to=0.66)
    F.vambrace(s, r=(0.061, 0.052, 0.034, 0.043), count=18, start=0.03, crest=0.010, notch=0.0, mat="Dark", trims=(("Silver", 0.0270, 0.0075), ("Silver", 0.0220, 0.0070)))
    if s < 0:
        spear_hand(F)
    else:
        glove(F)

# ---------------------------------------------------------------- hips and legs
breeches(F)
for s in (1, -1):
    hip_plates(F,s)
    greave(F,s)
    poleyn(F,s)
    fit_boot(F,s)
    kn, an = F.j("shin_" + TAG[s]), F.j("foot_" + TAG[s])
    f = unit(v3(0.03 * s, 0.02, 1))
    jewel(F,"knee_gem", "shin", kn + f * 0.085, f, v3(0, 1, 0), 0.0240, 0.0340, 0.024, side=TAG[s])
F.tabard(0.582, 0.378, point=.049, half=(0.047, 0.056), z=([.30,.40,.50,.60], [.127,.121,.122,.125]), mat="Dark", trim=("Silver", 0.0130, 0.0050), gem=None)
jewel(F,"tabard_gem", "dyn:tabard0", (0, 0.402, 0.121), (0, 0.05, 1), (0, 1, 0), 0.0225, 0.0325, 0.023)

# ---------------------------------------------------------------- spear
pole(F, -0.375, 0.470, 0.0145, "Cloth", (-0.345, 0.405, 0.455), "Silver", w=0.020)
outer = [(0.780, 0.0), (0.700, 0.0155), (0.610, 0.0330), (0.552, 0.0480), (0.566, 0.0285), (0.545, 0.0250), (0.520, 0.0330), (0.487, 0.0630), (0.500, 0.0300), (0.478, 0.0170), (0.462, 0.0165)]
inner = [(0.752, 0.0), (0.690, 0.0085), (0.612, 0.0215), (0.576, 0.0290), (0.576, 0.0190), (0.548, 0.0160), (0.520, 0.0200), (0.506, 0.0280), (0.502, 0.0180), (0.480, 0.0100), (0.462, 0.0100)]
ridge = [(y, 0.0) for y in (0.752, 0.690, 0.612, 0.580, 0.566, 0.546, 0.522, 0.508, 0.496, 0.480, 0.462)]
outline_blade(F, "spearhead", outer, inner, ridge, ("Silver", "Dark"), (0.0095, 0.0135))
wx, wy = F.bones["weapon"][1][:, 0], F.bones["weapon"][1][:, 1]
for q in (1, -1):
    F.gem("spear_gem", "weapon", "Ruby", F.wp((0.0125 * q, 0.522, 0)), wx * q, wy, 0.0125, 0.0230, 0.0110, setting="Silver", setting_w=0.0055)
diamond_butt(F, -0.480, -0.370, 0.0270)
F.save()
