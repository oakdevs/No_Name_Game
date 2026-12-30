"""The gauntlet champion: big bald man with a full beard, golden mask pushed up on the brow between laurel leaves, red drape with a medal, dark plate with one spiked arm, spear."""
from parts_body_gauntlet_champion import torso, arms, legs
from parts import *
from parts_poles import outline_blade
from parts_props import *

S_ = 1.32  # he is stocky: the head is large for the body
SKELETON = {
    "hip": (0.101, 0.553, -0.009), "knee": (0.119, 0.308, 0.024), "ankle": (0.131, 0.109, -0.013),
    "shoulder": (0.187, 0.810, -0.006), "neck": (0, 0.920, -0.037), "waist": 0.600,
    "elbow": (0.251, 0.667, -0.018), "hand": (0.307, 0.470, 0.008),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.800, "base": 0.500},
    "cape": [(0.130, 0.815, -0.095), (0.180, 0.580, -0.135), (0.262, 0.165, -0.125)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.560, 0.128), (0, 0.45, 0.148), (0, 0.300, 0.154)])},
}
F = Fighter("gauntlet_champion", SKELETON, {
    "Skin": painted("gauntlet_champion_face.png", 0.60, faces=4), "Dark": metal("#413c42", 0.38, 0.40), "Steel": metal("#6c666c", 0.32, 0.50), "Gold": GOLD, "Silver_": metal("#cfcdd6"),
    "Cloth": matte("#2a2527", 0.82), "Mail": metal("#5c5a62", 0.42, 0.40), "Cloak": matte("#a8261f", 0.80), "Hole": matte("#2c2423", 0.85),
    "Leather": matte("#35302f", 0.62), "Glove": matte("#3f393b", 0.66), "Boot": matte("#40383a", 0.55), "Sole": matte("#3a2f2e", 0.74), "Wood": matte("#643829", 0.55),
})
# ---------------------------------------------------------------- head
from head_gauntlet_champion import build_head
H = F.head(scale=S_)
H.origin = H.origin + v3(0,.005,-.026)
build_head(F, H)



torso(F)
# The medal with a laurel wreath.
mc, mn = v3(-0.123, 0.809, 0.148), unit(v3(-0.30, 0.16, 1))
turned_piece(F, "medal", "chest", "Gold", [(0.0500, -0.016), (0.0500, 0.005), (0.0470, 0.0085), (0.0400, 0.0085), (0.0380, 0.0050)], mc, mn, 26)
turned_piece(F, "medal_field", "chest", "Hole", [(0.0385, 0.0045), (0.0005, 0.0050)], mc, mn, 20)
mx = unit(np.cross(v3(0, 1, 0), mn))
my = np.cross(mn, mx)
for s in (1, -1):
    for i in range(5):
        t = D(-82 + 30 * i)
        p = mc + mn * 0.0055 + (mx * s * math.cos(t) + my * math.sin(t)) * 0.0235
        way = -mx * s * math.sin(t) + my * math.cos(t)
        for q in ((0.55, -0.62) if i < 4 else (0.0,)):
            tip = p + unit(way + (mx * s * math.cos(t) + my * math.sin(t)) * q) * .017
            wing = np.cross(unit(tip-p), mn)*.005
            mid = (tip+p)/2
            edge = np.array([p,mid+wing,tip,mid-wing])
            P = np.array([[a,b,mid+mn*.004] for a,b in zip(edge,np.roll(edge,-1,0))])
            P = facing(P, np.broadcast_to(mn,P.shape))
            F.add("wreath","chest","Gold",P,corner_normals(P,30))

arms(F)
legs(F)

# ---------------------------------------------------------------- spear
F.lathe("shaft", "Wood", [(0.0165, y) for y in np.linspace(-0.420, 0.440, 6)], 12)
F.ball_pommel(-0.460, 0.0340)
F.lathe("pommel_rings", "Gold", [(0.0165, -0.420), (0.0245, -0.419), (0.0245, -0.409), (0.0205, -0.407), (0.0205, -0.402), (0.0245, -0.400), (0.0245, -0.390), (0.0165, -0.389)], 14)
F.lathe("socket", "Gold", [(0.0160, 0.420), (0.0260, 0.421), (0.0270, 0.424), (0.0270, 0.436), (0.0225, 0.440), (0.0225, 0.484), (0.0270, 0.488), (0.0270, 0.500), (0.0255, 0.503), (0.0120, 0.505)], 14)
for q in (1, -1):
    wx = F.bones["weapon"][1][:, 0]
    F.add("socket_stud", "weapon", "Gold", *dome(F.wp((0.0215 * q, 0.462, 0)), wx * q, 0.0100, 0.0070, 12, 3))
edge = [(0.800, 0.0), (0.770, 0.0125), (0.730, 0.0270), (0.680, 0.0400), (0.664, 0.0415), (0.640, 0.0380), (0.580, 0.0290), (0.500, 0.0200)]
outline_blade(F, "blade", edge, [(y, z * 0.50) for y, z in edge], [(y, 0.0) for y, _ in edge], ("Silver_", "Silver_"), (0.0080, 0.0170))
F.save()
