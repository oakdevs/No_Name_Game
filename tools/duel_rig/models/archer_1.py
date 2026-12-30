"""Goblin archer: long hooked nose, stitched brown hood with one orange horn, red shawl, brown vest, crooked bow."""
from parts_bow import arrow, bow, bow_table, quiver
from parts_crossbow import brick
from parts_finery import ball_mesh, buckle
from parts_goblin import *
from parts_orc import *
from parts_body_archer_1 import coat, shawl, legs, arms

LIMB = [(0.0, 0.0), (0.050, -0.004), (0.098, -0.022), (0.185, 0.036), (0.265, -0.004), (0.340, -0.050), (0.384, -0.086)]
SKELETON = {
    "hip": (0.067, 0.436, 0.006), "knee": (0.092, 0.280, 0.044), "ankle": (0.108, 0.088, -0.018),
    "shoulder": (0.128, 0.676, 0.022), "elbow": (0.162, 0.553, -0.032),
    "elbow_r": (-0.184, 0.555, -0.026),
    "hand": (0.274, 0.410, 0.015), "hand_r": (-0.244, 0.460, 0.008),
    "neck": (0, 0.813, -0.065), "waist": 0.530,
    "weapon": bow_table(LIMB, -0.084),
}
F = Orc("archer_1", SKELETON, {
    "Skin": painted("archer_1_face.png", 0.60, 0.10, faces=4), "EarIn": matte("#c4786a", 0.70), "Hood": matte("#4d2c22", 0.70), "Cloth": matte("#b03218", 0.80), "Horn": matte("#dd6a14", 0.45),
    "Vest": matte("#5c3524", 0.62), "Boot": matte("#6f412a", 0.60), "Sleeve": matte("#3a2a38", 0.82), "Trousers": matte("#38231f", 0.80), "Beige": matte("#d2a878", 0.72),
    "Gold": GOLD, "Steel": metal("#b8b2b0", 0.30, 0.75), "Wood": matte("#7d4527", 0.52),
})

# ---------------------------------------------------------------- head
from head_archer_1 import build_head

build_head(F, F.head(scale=1.20))

# ---------------------------------------------------------------- body
F.trunk([(0.447, 0.098, 0.090, 0.089), (0.500, 0.096, 0.092, 0.079),
         (0.533, 0.092, 0.091, 0.076), (0.552, 0.101, 0.099, 0.081),
         (0.565, 0.098, 0.096, 0.080), (0.614, 0.106, 0.095, 0.091),
         (0.660, 0.117, 0.092, 0.097), (0.691, 0.109, 0.082, 0.085),
         (0.734, 0.061, 0.048, 0.066)])
F.bare_trunk(0.460, 0.730, "Vest", rows=17, count=24)
F.sash("placket", [(0, 0.525), (0, 0.590), (0, 0.660)], "Vest", w=0.030, h=0.0035, n=6, off=0.0010)
for y in (0.644, 0.608, 0.572):
    p, n = F.skin_at(np.array([y]), np.array([0.0]), 0.0035)
    F.add("button", "torso", "Steel", *dome(p[0], n[0], 0.0125, 0.0095, 12, 3))
    for s in (() if y > 0.630 else (1, -1)):  # stitched button loops
        F.sash("loop", [(12 * s, y), (24 * s, y), (37 * s, y)], "Hood", w=0.0060, h=0.0022, n=6, off=0.0008)
for s in (1, -1):
    F.mark("bow_tie", "torso", "Cloth", [(0.029 * s, 0.6400), (0.029 * s, 0.6510), (0.066 * s, 0.6600), (0.060 * s, 0.6450), (0.066 * s, 0.6300)], F.on_front, size=0.03, lift=0.0035)
    F.sash("seam", [(64 * s, 0.665), (58 * s, 0.610), (60 * s, 0.530)], "Boot", w=0.0080, h=0.0030, n=8, off=0.0008)
F.belt(0.520, "Boot", w=0.049, off=0.008, buckle=None)
c = F.T.on(np.array([0.520]), np.array([0.0]), 0.0260)[0][0]
# Folded leather keeper behind the frame.
brick(F, "keeper", "torso", "Boot", c - v3(0, 0, .012), (.041, .029, .011), bevel=.004)
buckle(F, c, v3(0, 0, 1), (1, 0, 0), (0.0370, 0.0370), mat="Steel", wire=0.0115)
coat(F)
shawl(F)
arms(F)
legs(F)

# ---------------------------------------------------------------- quiver and bow
low, high = v3(0.004, 0.468, -0.138), v3(-0.142, 0.742, -0.176)


def shafts(add, mouth, d):
    x = unit(np.cross(d, v3(0, 0, 1)))
    y = np.cross(d, x)
    for i, (a, b, h) in enumerate(((-.022, .006, .090), (-.004, .018, .104), (.020, .010, .096), (.004, -.014, .100), (.026, -.008, .084))):
        w = unit(d + x * a * 6 + y * b * 6)
        arrow(add, mouth + x * a + y * b + w * h, -w, x + y * 0.4 * i, h + 0.030, fletch=(("Cloth", 20), ("Cloth", 140), ("Cloth", 260)), size=(0.052, 0.0175), head=None, ring=None, back=0.012, sides=5)


quiver(F, low, high, (0.0370, 0.0460), "Vest", trim="Boot", bands=(0.0, 0.22, 0.82, 1.0), arrows=(shafts,), out=(-0.1, 0, -1), inside="Hood")
lacing(F, low, high, (0.0370, 0.0460), count=4, span=(0.34, 0.70), dark="Hood")
bow(F, LIMB, w=(0.0125, 0.0135, 0.0075), d=(0.0130, 0.0140, 0.0075), string=(-0.084, 0.0017), grip_=None, rings=None, tips=None, string_mat="Beige", steps=19)
for i in range(7):
    y = (i - 3) * 0.0145
    F.lathe("bow_grip", "Cloth", [(0.0120, y - 0.0074), (0.0165, y - 0.0052), (0.0175, y), (0.0165, y + 0.0052), (0.0120, y + 0.0074)], 10, crease=70, at_=(0, 0, np.interp(abs(y), [q[0] for q in LIMB], [q[1] for q in LIMB])))
for s in (1, -1):
    P, N = ball_mesh(v3(0, 0, 0), 0.0125, 9, 6)
    W = F.bones["weapon"][1]
    F.add("bow_curl", "bow", "Wood", P * 1.0 @ W.T + F.wp((0, 0.386 * s, -0.096)), N @ W.T, ao=0.5)
F.save()
