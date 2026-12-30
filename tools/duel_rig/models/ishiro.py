"""Ishiro, the blade master: old, blind on one side, white hair in a bun with ribbons, hanging moustache, open grey coat, katana and scabbard."""
from parts import Fighter, GOLD, matte, metal, painted
from parts_blades import katana, scabbard
from parts_props import other_hand
from parts_robe import gown_chains
from head_ishiro import build_head
from parts_body_ishiro import dress

SKELETON = {
    "hip": (0.071, 0.512, -0.008), "knee": (0.092, 0.298, 0.015), "ankle": (0.121, 0.105, -0.018),
    "shoulder": (0.112, 0.668, -0.016), "neck": (0, 0.780, -0.014), "waist": 0.590,
    "elbow": (0.181, 0.546, -0.023), "hand": (0.225, 0.413, 0.015),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.530, -0.047), "base": (0.070, 0.010)},
    # The scabbard, held near its mouth: +Y points to the mouth, it runs out behind him.
    "skirt": {"follow": 1.0, "swing": 0.52},
    "weapon_l": {"hand": "l", "way": (0, -0.42, 0.9), "edge": (0, 1, 0), "tip": 0.050, "base": -0.460},
    "chains": {"sash0": ("hips", 3, [(0, 0.520, 0.112), (0, 0.430, 0.128), (0, 0.330, 0.140)]),
               "ribbon0": ("head", 4, [(0, 1.000, -0.142), (0, 0.900, -0.182), (0, 0.770, -0.205)]),
               **gown_chains("coat", (-150, -90, -32, 32, 90, 150), 0.556, 0.185, (0.118, 0.100), (0.222, 0.140), z=-0.020)},
}
F = Fighter("ishiro", SKELETON, {
    "Skin": painted("ishiro_face.png", 0.62, faces=4), "Hair": painted("ishiro_hair.png", 0.60, 0.04),
    "Coat": matte("#7b7563", 0.84), "Trim": matte("#cdb491", 0.80), "Under": matte("#403732", 0.84), "Sash": matte("#896e36", 0.80),
    "Boot": matte("#52423d", 0.62), "Sole": matte("#352c2a", 0.75), "Gold": GOLD, "Steel": metal("#cfd0dc", 0.22), "Wrap": matte("#6b1f24", 0.70), "Lacquer": matte("#17141a", 0.30),
})
# ---------------------------------------------------------------- head
build_head(F, F.head(scale=1.10))

# The portrait uses its own depth origin. Seat the entire assembly forward.
for part in F.M.parts:
    part["P"][..., 2] += 0.006

dress(F)

# ---------------------------------------------------------------- katana and scabbard
katana(F)
with other_hand(F, 1, (0, -0.42, 0.9), (0, 1, 0)):
    scabbard(F)
F.save()
