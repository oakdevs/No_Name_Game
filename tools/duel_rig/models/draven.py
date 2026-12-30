"""Draven, the lantern warden: plate with gold trim, blue mantle and cape, curly hair with grey temples, lance and lantern."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_curls import Curls, fit_hair
from parts_man import man
from parts_props import *

SKELETON = {
    "hip": (0.076, 0.567, -0.007), "knee": (0.095, 0.329, 0.016), "ankle": (0.120, 0.118, -0.004),
    "shoulder": (0.148, 0.809, -0.019), "neck": (0, 0.895, -0.040), "waist": 0.625,
    "elbow_r": (-0.219, 0.661, -0.038), "hand_r": (-0.274, 0.476, 0.002),   # hangs, the lance points forwards
    "elbow": (0.214, 0.648, -0.041), "hand": (0.236, 0.655, 0.145),         # holds the lantern in front of him
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.70, "base": 0.53},
    "cape": [(0.134, 0.827, -0.100), (0.182, 0.585, -0.108), (0.279, 0.190, -0.093)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.608, 0.125), (0, 0.45, 0.188), (0, 0.330, 0.192)]),
               "lantern0": ("hand_l", 2, [(0.236, 0.655, 0.145), (0.236, 0.455, 0.145)])},
}
F = Fighter("draven", SKELETON, {
    "Skin": painted("draven_face.png", 0.62, faces=4), "Hair": painted("draven_hair.png", 0.55, 0.06),
    "Steel": metal("#bfbccc"), "Gold": GOLD, "Sapphire": metal("#1a6ad8", 0.16, 0.2, glow=0.25),
    "Cloak": matte("#1835a0", 0.80), "Shirt": matte("#262f50", 0.82), "Glow": matte("#ff9a28", 0.4, glow=0.85), "Flame": matte("#fff0a0", 0.4, glow=1.0),
    "Leather": matte("#6a3f28", 0.62), "Glove": matte("#5c3322", 0.66), "Wood": matte("#6b3a22", 0.60), "Boot": matte("#64402c", 0.60), "Sole": matte("#4a2c1e", 0.75),
})
# ---------------------------------------------------------------- head
from head_draven import build_head
build_head(F, F.head(scale=1.02))

from parts_body_draven import dress
dress(F)

# ---------------------------------------------------------------- lance and lantern
F.lathe("shaft", "Wood", [(0.0150, -0.395), (0.0150, -0.1), (0.0150, 0.2), (0.0150, 0.540)], 10)
F.ball_pommel(-0.412, 0.0295)
for y in (-0.175, 0.105, 0.340):
    F.lathe("shaft_ring", "Gold", [(0.0145, y - 0.0185), (0.0205, y - 0.0180), (0.0205, y - 0.0115), (0.0180, y - 0.0100), (0.0180, y + 0.0100), (0.0205, y + 0.0115), (0.0205, y + 0.0180), (0.0145, y + 0.0185)], 11)
F.lathe("socket", "Gold", [(0.0145, 0.500), (0.0210, 0.502), (0.0210, 0.520), (0.0190, 0.524), (0.0205, 0.536), (0.0300, 0.540), (0.0300, 0.554), (0.0200, 0.557)], 16)
F.spearhead(0.552, 0.700, half=0.0285, thick=0.0200, belly=0.10)
lantern(F, (0.236, 0.672, 0.145), h=0.175, r=0.043)
F.save()
