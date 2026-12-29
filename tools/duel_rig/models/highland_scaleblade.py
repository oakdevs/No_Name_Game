"""The highland scaleblade: heavy blue dragonman with bull's horns and a mane of plates, bronze armour, strap with a medal, broad tail, spear and bronze shield."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_dragon import dragon_head, fin, paw, plain_neck, tail, throat, whole
from parts_poles import outline_blade
from parts_props import turned_piece

TAIL = [(0, 0.420, -0.095), (0, 0.330, -0.150), (0, 0.235, -0.190), (0, 0.140, -0.235), (0, 0.072, -0.305), (0, 0.050, -0.375), (0, 0.066, -0.425), (0, 0.112, -0.440)]
SKELETON = {
    "hip": (0.112, 0.420, 0.000), "knee": (0.134, 0.246, 0.010), "ankle": (0.152, 0.106, -0.006),
    "shoulder": (0.186, 0.738, -0.014), "neck": (0, 0.888, -0.030), "waist": 0.462,
    "elbow_r": (-0.262, 0.588, -0.024), "hand_r": (-0.322, 0.404, 0.026),
    "elbow": (0.262, 0.588, -0.024), "hand": (0.276, 0.510, 0.150),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.660, "base": 0.440},
    "shield": {"hand": "l", "out": (0.12, 0, 1), "face": 0.082, "held": -0.010},
    "chains": {"tabard0": ("hips", 4, [(0, 0.440, 0.176), (0, 0.330, 0.206), (0, 0.205, 0.220)]), "tail0": ("hips", 6, TAIL)},
}
F = Fighter("highland_scaleblade", SKELETON, {
    "Skin": painted("highland_scaleblade_face.png", 0.58, faces=4), "Hair": painted("highland_scaleblade_hair.png", 0.55, 0.08),
    "Bronze": metal("#a5682a", 0.36, 0.60), "Gold": metal("#dc962c", 0.30, 0.62), "Steel": metal("#d2d0dc", 0.26, 0.7), "Lame": metal("#6e574b", 0.50, 0.30), "LameEdge": metal("#927a6b", 0.45, 0.35),
    "Hide": matte("#3c4869", 0.60), "Plates": matte("#4b5a80", 0.55), "Ivory": matte("#e4bd8a", 0.45), "Belly": matte("#8b9cbd", 0.62), "Leather": matte("#452c2b", 0.58), "Dark": matte("#3a2b2a", 0.75), "Wood": matte("#7a4630", 0.55),
})


def head(F):
    """Face, throat, mane and horns. Nothing in body() depends on it; its neck stands at (0, y, -0.030) with a radius of 0.08 to 0.09."""
    FACE = ((0.7760, 0.0360), (0.7800, 0.0440), (0.7907, 0.0560), (0.8040, 0.0660), (0.8140, 0.0710), (0.8270, 0.0740), (0.8400, 0.0790), (0.8676, 0.0770), (0.8877, 0.0790), (0.9010, 0.0790), (0.9145, 0.0660), (0.9300, 0.0540), (0.9400, 0.0400))
    H = dragon_head(F, 1.42, sections=((-0.060, 0.072, 0.925, 0.800), (-0.020, 0.077, 0.920, 0.790), (0.020, 0.0750, 0.895, 0.784), (0.048, 0.0705, 0.8700, 0.7775), (0.072, 0.0640, 0.8660, 0.7755), (0.094, 0.0560, 0.8600, 0.7765), (0.110, 0.0480, 0.8500, 0.782)),
                    skull=((0, 0.893, -0.030), (0.0760, 0.0560, 0.0780)), brow=(((0.012, 0.8850, 0.0560), 0.0100), ((0.032, 0.8990, 0.0540), 0.0145), ((0.056, 0.9080, 0.0370), 0.0145), ((0.074, 0.8990, 0.0120), 0.0100)),
                    bridge=(((0, 0.8980, 0.0480), 0.0130), ((0, 0.8800, 0.0640), 0.0125), ((0, 0.8620, 0.0880), 0.0110)), cheek=((0.0640, 0.8480, 0.0000), (0.0170, 0.0280, 0.0400)), nostril=((0.0190, 0.8520, 0.0990), (0.0140, 0.0110, 0.0140)),
                    neck=(((0, 0.690, -0.030), 0.086), ((0, 0.780, -0.030), 0.076), ((0, 0.860, -0.038), 0.070)), bumps=(((0.0300, 0.8020, 0.0740), (0.0380, 0.0170, 0.0400), 0.008), ((0, 0.8500, -0.0750), (0.0760, 0.0800, 0.0560), 0.020)))
    drawn_face(H, "highland_scaleblade_face.png", "faces_highland_scaleblade.png", marks=(193, 333, 487), outline=FACE, hide=[[(0.058, 0.9180), (0.085, 0.9020), (0.095, 0.970), (0.030, 0.970)], [(-0.058, 0.9180), (-0.085, 0.9020), (-0.095, 0.970), (-0.030, 0.970)]], rows=421, keep=[whole(FACE)], hold=0.0, rose=0.0, flat=0.25, gain=0.95)
    plain_neck(F.picture("highland_scaleblade_face.png"))
    H.build(3200)
    throat(H, "Belly", None, (0.692, 0.788), wide=52, rows=4, dip=0.020)
    B1, B2 = ("#2b3350", "#435075", "#66749c", "#56648c"), ("#262e49", "#3c486b", "#5b6990", "#4d5a81")
    ribbons(F.picture("highland_scaleblade_hair.png"), [B1, B2] * 4, dark=0.35)
    fin(H, [(0, .908, .040), (0, .934, .022), (0, .943, -.020), (0, .930, -.080)], .0560, strip=0, face=(0, 1, .25), h=.16, root=.25, belly=.55)
    for i, (y0, z0, up, wide_, w) in enumerate(((.905, -.092, .030, .066, .026), (.862, -.112, .028, .078, .029), (.812, -.122, .026, .084, .031))):
        fin(H, [(0, y0 + .030, z0 + .036), (0, y0 + .006, z0 - .006), (0, y0 - .020, z0 - .030), (0, y0 - .046, z0 - .046)], w * 1.25, strip=i, face=(0, .5, -1), h=.40)
        for s in (1, -1):
            m = lambda x, y, z: (x * s, y, z)
            fin(H, [m(.020, y0 + .034, z0 + .034), m(.034, y0 + .012, z0 + .002), m(.046, y0 - .012, z0 - .018), m(.050, y0 - .036, z0 - .026)], w, strip=i + 1, face=(.55 * s, .4, -1), h=.36)
            fin(H, [m(.048, y0 + .026, z0 + .056), m(.066, y0 + .006, z0 + .030), m(wide_, y0 - .016, z0 + .012), m(wide_ + .012, y0 - .038, z0 + .004)], w, strip=i + 3, face=(1 * s, .3, -.5), h=.34)
    for s in (1, -1):
        m = lambda x, y, z: (x * s, y, z)
        fin(H, [m(.062, .880, .004), m(.080, .876, -.014), m(.094, .868, -.032), m(.106, .859, -.050)], .0190, strip=1, face=(.6 * s, .25, .8), h=.42)
        fin(H, [m(.060, .846, .004), m(.080, .846, -.014), m(.094, .838, -.032), m(.106, .826, -.048)], .0190, strip=2, face=(.6 * s, .25, .8), h=.42)
        fin(H, [m(.056, .820, -.022), m(.074, .812, -.040), m(.088, .798, -.054), m(.096, .778, -.064)], .0190, strip=0, face=(.7 * s, .25, .7), h=.42)
        H.horn([m(.052, .904, -.016), m(.078, .908, -.030), m(.096, .927, -.042), m(.097, .950, -.046), m(.084, .967, -.040), m(.065, .978, -.030)], 0.0240, "Ivory", sides=12, steps=15, dark=0.84)


def body(F):
    """Everything from the neck down: armour, arms, skirt, legs, tail."""
    F.trunk([(0.390, 0.158, 0.146, 0.146), (0.455, 0.166, 0.156, 0.150), (0.550, 0.174, 0.166, 0.158), (0.650, 0.178, 0.164, 0.158), (0.735, 0.156, 0.134, 0.142), (0.795, 0.110, 0.092, 0.108)])
    on = lambda a, y, off=0.0: F.T.on(np.asarray(y, float), np.radians(np.asarray(a, float)), off)
    # The neckline: a point in front, high at the sides, a shallow dip behind.
    line = lambda a: np.where(np.abs(a) < 90, 0.700 + 0.076 * np.clip(np.abs(a) / 60, 0, 1), 0.776 - 0.020 * np.clip(1 - (180 - np.abs(a)) / 40, 0, 1))
    a = np.linspace(-180, 180, 40, endpoint=False)
    F.tube("cuirass", "torso", "Bronze", [on(a, line(a) + (0.420 - line(a)) * v)[0] for v in np.linspace(0, 1, 8)])
    F.trunk_band("neck_edge", line, -180, 180, "Gold", 0.0190, 0.0080, off=0.003, n=45, closed=True)
    # Skin between the neckline and the neck, light in front.
    neck = lambda a, y, r: np.stack([np.sin(np.radians(a)) * r, y, -0.030 + np.cos(np.radians(a)) * r], -1)
    for mat, a in (("Belly", np.linspace(-52, 52, 13)), ("Hide", np.linspace(52, 308, 25))):
        w = np.angle(np.exp(1j * np.radians(a))) * 180 / np.pi
        lo, hi = on(a, line(w) - 0.006, -0.004)[0], neck(a, np.interp(np.abs(w), [0, 60, 180], [0.752, 0.808, 0.815]), 0.079)
        mid = (lo + hi) / 2 + unit((lo + hi) / 2 - v3(0, 0.70, -0.03)) * 0.012
        F.plate("neck_base", "torso", np.array([hi, (hi + mid) / 2 + (mid - (lo + hi) / 2) * 0.4, mid, (lo + mid) / 2 + (mid - (lo + hi) / 2) * 0.4, lo]), mat, (0, 0.68, -0.03), 0.004)
    for y0, d, a0, a1, w, h in ((0.606, 0.036, -88, 88, 0.0115, 0.0060), (0.556, 0.038, -88, 88, 0.0100, 0.0052), (0.610, 0.032, 95, 265, 0.0110, 0.0056)):
        F.trunk_band("ridge", lambda a: y0 + d * np.cos(np.radians(a)) ** 2, a0, a1, "Gold", w, h, off=0.002, n=33, round_=True)
    for pts in ([(-62, .776), (-22, .708), (4, .645), (34, .572), (62, .492)], [(242, .776), (202, .708), (176, .645), (146, .572), (118, .492)]):
        q = spline(np.array(pts, float), np.linspace(0, 1, 15))
        F.add("strap", "torso", "Leather", *sweep(on(q[:, 0], q[:, 1], 0.010)[0], bar(0.0420, 0.0085, 0.3), on(q[:, 0], q[:, 1])[1], crease=42))
    p, n = (v[0] for v in on([-2], [0.676], 0.014))
    turned_piece(F, "medal", "torso", "Gold", [(0.0490, -0.010), (0.0510, 0.002), (0.0480, 0.0085), (0.0410, 0.0085), (0.0385, 0.0040), (0.0310, 0.0040), (0.0290, 0.0100), (0.0004, 0.0180)], p, n, 24, crease=32)
    F.belt(0.452, "Leather", w=0.058, off=0.012, buckle="Gold", size=(0.052, 0.042))
    for s in (1, -1):
        arm(F, s)
    skirt(F)
    legs(F)
    tail(F, "dyn:tail0", TAIL, (0.076, 0.086, 0.082, 0.068, 0.052, 0.036, 0.020, 0.002), mat="Hide", top="Plates", plates=8, rows=28, sides=16)


def arm(F, s):
    t = TAG[s]
    F.shoulder_plate("lame_low", s, [(0.088, -0.060), (0.104, -0.090), (0.107, -0.120)], (-128, 128), center=(0.036, 0, 0), lean=(0.04, 1, 0), region="lame", nv=4, mat="Lame", trim=("LameEdge", "b", 0.0150, 0.0050))
    F.shoulder_plate("lame", s, [(0.090, -0.030), (0.110, -0.060), (0.116, -0.090)], (-130, 130), center=(0.030, 0, 0), lean=(0.04, 1, 0), region="lame", nv=4, mat="Lame", trim=("LameEdge", "b", 0.0150, 0.0050))
    # Shoulder shell: from the raised edge at the neck over the shoulder to the hem outside, with pointed corners in front and behind.
    c = F.j("uarm_" + t)
    k = np.linspace(-1, 1, 23)
    e = np.radians(96 * k)
    inner = np.stack([-0.018 - 0.066 * (1 - np.cos(e)), -0.036 + 0.132 * np.cos(e), 0.124 * np.sin(e)], -1)
    hem = np.stack([0.128 * np.cos(e) - 0.012 * np.abs(k), -0.042 - 0.050 * np.abs(k) ** 1.6, 0.134 * np.sin(e)], -1)
    over = np.stack([0.112 * np.cos(e) - 0.052 * np.abs(k), -0.050 + 0.152 * np.cos(e), 0.156 * np.sin(e)], -1)
    v = np.linspace(0, 1, 8)[:, None, None]
    G = c + (inner * (1 - v) ** 2 + 2 * v * (1 - v) * over + hem * v ** 2) * [s, 1, 1]
    F.plate("pauldron", "pauldron", G, "Bronze", c + v3(-0.01 * s, -0.03, 0), 0.006, trim=[("Gold", "blr", 0.0205, 0.0080)], rivets=[(0.11, 0.30, 0.0125), (0.89, 0.30, 0.0125)], back=True, side=t)
    F.add("pauldron_flange", "pauldron", "Gold", *sweep(G[0], bar(0.0270, 0.0130, 0.3), unit(G[0] - (c + v3(-0.05 * s, -0.04, 0))), crease=42), side=t)
    F.arm(s, "Hide", r=(0.058, 0.062, 0.060, 0.050), to=0.66, tris=320)
    F.vambrace(s, r=(0.078, 0.067, 0.060, 0.066), crest=0.014, mat="Bronze", trims=(("Gold", 0.0215, 0.0080), ("Gold", 0.0200, 0.0080)), rivets=[(30, 0.28, 0.0125), (-16, 0.70, 0.0125)])
    F.fist(s, "Hide", 1.34, tris=960, tint=(0.66, 0.68, 0.74))


def skirt(F):
    pointed = lambda y, d: (lambda u: y - d * (1 - np.abs(2 * u - 1)))
    for s in (1, -1):
        for a0, a1, y, off in ((18, 56, .276, .016), (58, 91, .290, .024), (93, 125, .290, .026), (127, 158, .276, .016)):
            F.tasset("tasset", s, 0.446, pointed(y, 0.022), a0, a1, r=(0.166, 0.152), flare=0.42, off=off, back=True, mat="Bronze", nu=7, nv=5, trim=("Gold", "lbr", 0.0140, 0.0058))
    F.tabard(0.430, 0.215, half=(0.050, 0.064), z=([0.43, 0.38, 0.30, 0.19], [0.154, 0.172, 0.200, 0.214]), mat="Bronze", trim=("Gold", 0.0150, 0.0060), gem=None, point=0.036, nv=9)


def legs(F):
    F.trousers("Hide", hip_r=(0.150, 0.070, 0.126), r=(0.078, 0.092, 0.099, 0.079), folds=0.0, tris=1000, to=0.60)
    for s in (1, -1):
        paw(F, s, 0.070, top=0.74, size=(0.092, 0.070, 0.128), tris=760, mat="Hide")


def arms(F):
    """Spear and shield."""
    F.lathe("shaft", "Wood", [(0.0170, y) for y in np.linspace(-0.425, 0.440, 5)], 12)
    F.lathe("butt", "Gold", [(0.0004, -0.445), (0.0200, -0.443), (0.0225, -0.436), (0.0225, -0.398), (0.0170, -0.394)], 12, crease=35)
    F.lathe("socket", "Gold", [(0.0170, 0.412), (0.0230, 0.414), (0.0230, 0.428), (0.0280, 0.432), (0.0280, 0.450), (0.0225, 0.454), (0.0225, 0.464), (0.0150, 0.468)], 12, crease=35)
    edge = [(0.660, 0.0), (0.625, 0.0140), (0.590, 0.0285), (0.548, 0.0470), (0.515, 0.0330), (0.485, 0.0215), (0.458, 0.0185)]
    line = [(0.645, 0.0), (0.615, 0.0040), (0.585, 0.0080), (0.548, 0.0130), (0.515, 0.0105), (0.485, 0.0080), (0.458, 0.0075)]
    outline_blade(F, "blade", edge, line, [(y, 0.0) for y, _ in line], ("Steel", "Steel"), (0.0150, 0.0210))
    R_, FACE_, BULGE = 0.188, 0.082, 0.026
    F.round_shield(R_, FACE_, BULGE, "Bronze", ("Gold", 0.0100, 0.0110), boss=None, ring=("Gold", 0.142, 0.0100), studs=[(0.163, 8, 0.0110, 0)], back="Dark")
    S = F.bones["shield"][1]
    turned_piece(F, "shield_boss", "shield", "Gold", [(0.0800, -0.002), (0.0760, 0.0040), (0.0600, 0.0060), (0.0570, 0.0120), (0.0540, 0.0180), (0.0004, 0.0420)], F.sp((0, 0, FACE_ + BULGE * 0.92)), S[:, 2], 24, crease=25)


head(F)
body(F)
arms(F)
F.save()
