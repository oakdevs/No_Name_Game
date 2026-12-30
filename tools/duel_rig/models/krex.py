"""Krex: teal dragonling with an orange crest and swept horns, scale mail under crossed straps, spiked shoulders, teal cape, silver lance and round shield."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_dragon import dragon_head, fin, plain_neck, scales, throat, whole
from parts_finery import strap
from parts_poles import outline_blade
from parts_props import stand_collar, turned_piece

SKELETON = {
    "hip": (.095, .513, -.010), "knee": (.116, .310, .030), "ankle": (.141, .114, -.012),
    "shoulder": (.174, .765, .001), "neck": (0, .921, .013), "waist": .564,
    "elbow_r": (-.243, .604, -.018), "hand_r": (-.310, .431, .048),
    "elbow": (.235, .600, -.036), "hand": (.264, .536, .144),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.660, "base": 0.440},
    "shield": {"hand": "l", "out": (0.12, 0, 1), "face": 0.078, "held": -0.010},
    "cape": [(.136, .795, -.102), (.198, .550, -.127), (.272, .180, -.135)],
    "chains": {"tabard0": ("hips", 4, [(0, .550, .137), (0, .46, .140), (0, .365, .145)]),
               "ribbon0": ("weapon", 4, [(-0.288, 0.482, 0.438), (-0.272, 0.462, 0.350), (-0.262, 0.450, 0.255)])},
}
F = Fighter("krex", SKELETON, {
    "Skin": painted("krex_face.png", 0.58, faces=4), "Hair": painted("krex_hair.png", 0.50, 0.18),
    "Dark": metal("#4b4b59", 0.38, 0.45), "Scale": metal("#808091", 0.36, 0.45), "Gold": GOLD, "Steel": metal("#dcd8e2", 0.24, 0.7),
    "Ivory": matte("#efdcc4", 0.45), "Belly": matte("#9cc49a", 0.62), "Cloak": matte("#0b7e8a", 0.80), "Shirt": matte("#32313e", 0.82), "Collar": matte("#2b2c38", 0.6),
    "Leather": matte("#6b3f2b", 0.60), "Boot": matte("#6b4030", 0.58), "Sole": matte("#4c2c22", 0.75), "Wood": matte("#a9603a", 0.55), "Ribbon": matte("#f2741f", 0.70), "Turquoise": metal("#19a5a5", 0.16, 0.2, glow=0.25), "Shield": metal("#17455f", 0.40, 0.35), "Grip": matte("#8a4c30", 0.65),
})
# ---------------------------------------------------------------- head
from head_krex import build_head
from parts_body_krex import breeches, hip_plate, marching_boot, dragon_arm, grip, mantle

H = F.head(scale=1.36)
build_head(F, H)
# The portrait loft is in absolute units. Scale it as one piece about the eyes.
pivot = H.place((0, .879, 0))
for part in F.M.parts:
    P = part["P"]
    P[:] = pivot + .84 * (P - pivot)
    if part["region"] == "neck":
        # Broaden the base and bring the throat down behind the V of the gorget.
        spread = np.clip((.942-P[...,1])/.155,0,1)
        P[...,0] *= 1+.39*spread
        P[...,2] += spread*(.58*(P[...,2]-.107)+.083*np.clip((.851-P[...,1])/.064,0,1))
        P[...,1] -= .016*spread
        part["N"] = corner_normals(P,105)


# ---------------------------------------------------------------- trunk
F.trunk([(.440,.149,.113,.116), (.518,.135,.119,.112),
         (.566,.126,.118,.108), (.622,.137,.132,.119),
         (.704,.158,.153,.134), (.761,.164,.145,.133),
         (.806,.135,.108,.116), (.832,.093,.076,.086)], power=2.18)
F.cuirass(.507,.826,"Dark",rows=9,count=24)
on = lambda a, y, off=0.0: F.T.on(np.asarray(y, float), np.radians(np.asarray(a, float)), off)
rows = [(0.787 - 0.041 * i, *((-117, 117, 10) if i % 2 else (-104, 104, 9))) for i in range(6)]
scales(F, on, rows, (.039, .065), lift=.012, ridge=.005, tone=(1.0, .79))
for s, off in ((1, 0.014), (-1, 0.022)):  # crossed straps
    q = spline(np.array([(-70 * s, .814), (-26 * s, .762), (0, .706), (30 * s, .645), (72 * s, .559)], float), np.linspace(0, 1, 13))
    p, n = on(q[:, 0], q[:, 1], off * np.interp(np.linspace(0,1,13),[0,.12,.85,1],[-.45,1,1,-.3]))
    F.add("strap", "torso", "Leather", *sweep(p, bar(0.034, 0.009, 0.3), n, crease=42))
    for a, y in ((-34 * s, .777),):
        p, n = (v[0] for v in on([a], [y], off + 0.005))
        F.add("strap_stud", "torso", "Gold", *dome(p, n, 0.0100, 0.0080, 10, 3))
p, n = (v[0] for v in on([0], [.706], .029))
turned_piece(F, "clasp", "torso", "Gold", [(0.0190, -0.004), (0.0200, 0.003), (0.0165, 0.0075), (0.0130, 0.0060)], p, n, 16)
F.add("clasp_gem", "torso", "Turquoise", *dome(p + n * 0.002, n, 0.0135, 0.0100, 12, 4))
for a, y, ln, r in ((-13, .722, .058, .0100), (0, .688, .070, .0115), (13, .722, .058, .0100)):
    p, n = (v[0] for v in on([a], [y], .026))
    if a:
        F.add("strap_stud", "torso", "Gold", *dome(p, n, 0.0115, 0.0100, 10, 3))
    q = unit(v3(math.sin(D(a)) * 0.25, -1, 0.10))
    c = p + n * 0.003 + q * np.array([0.004, 0.018, 0.034, 0.050, 0.064])[:, None] * (ln / 0.064)
    F.add("tooth", "torso", "Ivory", *sweep(c, round_profile(7), n, scale=np.array([0.55, 0.95, 1.0, 0.62, 0.04]) * r, crease=60))
F.trunk_band("belt", lambda a: 0.563 - 0.044 * np.clip(1 - np.abs(a) / 26, 0, 1), -180, 180, "Leather", 0.038, 0.010, off=0.016, n=45, closed=True)
belt = F.M.parts[-1]["P"]
belt[...,2] += .014*np.clip(-belt[...,2]/.108,0,1)**2
for a in (-34, 34):
    p, n = (v[0] for v in on([a], [.563], .023))
    F.add("belt_loop", "torso", "Gold", *sweep(np.array([p + v3(0, 0.024, 0), p, p - v3(0, 0.024, 0)]), bar(0.0150, 0.0065, 0.35), n, crease=42))

# ---------------------------------------------------------------- collar and cape
stand_collar(F, 0.781, 0.873, (.112, .145), (.103, .117), .016, open_=1, open_top=31, mat="Collar", trim=("Gold", 0.0145, 0.0062), notch=0.022, back_up=0.010)
F.cape(mat="Cloak", width=(0.148, 0.213, 0.274), wrap=(68, 100, 85), depth=(.063, .140, .198), z=(-.094, -.078, -.086), hem=0.176, top=.798, folds=5, fold=.031, wave=.009, nu=27, nv=9)
# Keep the returned edges close while the train catches the wind.
cape = F.M.parts[-1]
cape["share"] *= 1-.29*np.clip((cape["P"][...,2]+.21)/.16,0,1)
mantle(F)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.shoulder_plate("lame", s, [(.075, -.008), (.089, -.047), (.108, -.085)], (-127, 122), center=(.039,0,-.004), lean=(.03,1,0), dip=lambda a: .009*np.cos(np.radians(a*2))-.008, region="uarm", nv=4, mat="Dark", trim=("Gold", "lbr", 0.0150, 0.0060))
    F.shoulder_plate("pauldron", s, [(.001, .056), (.052, .049), (.090, .023), (.111, -.026)], (-138, 138), lean=(-.06,1,0), center=(.016,.010,0), closed=True, mat="Dark", dip=lambda a: -.048 * np.clip(1 - np.abs(np.abs(a) - 62) / 55, 0, 1), trim=("Gold", "b", 0.0165, 0.0064), rivets=[(0.72, 0.62, 0.0105), (0.28, 0.62, 0.0105)])
    a0 = F.j("uarm_" + TAG[s]) + v3(.030 * s, .055, .026)
    way = unit(v3(.54 * s, 1, .04))
    c = a0 + way * np.array([0, .023, .048, .069, .082])[:, None] + v3(.006 * s, 0, 0) * (np.linspace(0, 1, 5) ** 2)[:, None]
    F.add("spike", "pauldron", "Ivory", *sweep(c, round_profile(9), scale=np.array([1.0, 0.76, 0.46, 0.20, 0.02]) * .031, crease=50), side=TAG[s])
    dragon_arm(F, s)
    F.vambrace(s, r=(.064, .060, .054, .052), start=.04, end=.608, crest=.018, notch=0, count=16, mat="Dark", trims=(("Gold", 0.0190, 0.0070), ("Gold", 0.0175, 0.0070)), rivets=[(-38, .30, .015), (-38, .68, .014)])
    grip(F, s)


# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt", hip_r=(.130,.053,.075), r=(.044,.040,.034,.030), folds=0, tris=410, to=.34)
for s in (1, -1):
    breeches(F,s)
    hip_plate(F,s)
    marching_boot(F, s)
F.tabard(.544,.406,half=(.088,.072),z=([.34,.45,.55],[.218,.180,.121]),
         mat="Dark",trim=("Gold",.020,.007),point=.058,nv=7)
def apron(a,y,off):
    x=a*.001
    return np.stack([x,y,.134+(.54-y)*.40-x**2*1.3],-1), unit(np.stack([2.6*x,0*x+.39,0*x+1],-1))
scales(F,apron,[(.521,-36,36,2),(.480,-33,33,2),(.437,0,0,1)],
       (.034,.061),lift=.012,region="dyn:tabard0",name="apron_scales")

# ---------------------------------------------------------------- lance and shield
F.lathe("shaft", "Wood", [(0.0150, y) for y in np.linspace(-0.425, 0.440, 5)], 12)
F.lathe("butt", "Gold", [(0.0004, -0.442), (0.0140, -0.440), (0.0190, -0.432), (0.0190, -0.418), (0.0215, -0.414), (0.0215, -0.396), (0.0150, -0.393)], 12, crease=35)
for y, r in ((0.446, 0.0270), (0.398, 0.0235)):
    F.lathe("socket", "Gold", [(0.0150, y - 0.013), (r, y - 0.011), (r, y + 0.011), (0.0150, y + 0.013)], 12, crease=35)
F.lathe("knot", "Ribbon", [(0.0150, 0.408), (0.0225, 0.412), (0.0245, 0.421), (0.0225, 0.430), (0.0150, 0.434)], 10, crease=70)
edge = [(0.660, 0.0), (0.606, 0.0110), (0.552, 0.0225), (0.500, 0.0340), (0.458, 0.0440), (0.470, 0.0190), (0.452, 0.0140)]
line = [(0.640, 0.0), (0.594, 0.0045), (0.545, 0.0100), (0.500, 0.0150), (0.468, 0.0190), (0.474, 0.0120), (0.452, 0.0090)]
outline_blade(F, "blade", edge, line, [(y, 0.0) for y, _ in line], ("Steel", "Steel"), (0.0105, 0.0190))
k0 = F.wp((0, 0.420, 0))
wy = F.bones["weapon"][1][:, 1]
for side_, ln, lead in ((1, 1.0, 0.012), (-0.55, 0.80, -0.014)):  # two tails that trail back along the shaft
    t = np.linspace(0, 1, 9)
    c = np.array([F.wp((0.016 * side_ + 0.034 * side_ * q + lead * math.sin(q * 6.0), 0.418 - 0.185 * ln * q, -0.014 - 0.040 * math.sin(q * 2.2) - lead * math.sin(q * 5.0))) for q in t])
    half = np.interp(t, [0, 0.25, 0.8, 1], [0.006, 0.0150, 0.0190, 0.0170])
    x = unit(F.bones["weapon"][1] @ v3(0.55 * side_, 0.12, -0.83))
    G = np.stack([c + x * (half * q)[:, None] for q in (-1, 0, 1)], 1)
    G[-1, 1] += wy * 0.016  # swallowtail
    P, N = sheet(G, 0.0035, crease=75)
    F.add("ribbon", "dyn:ribbon0", "Ribbon", P, N, share=np.clip(((k0 - P) @ wy) / 0.18, 0, 1))
F.round_shield(0.172, 0.078, 0.034, "Shield", ("Gold", 0.0300, 0.0100), boss=("Gold", 0.064, 0.040), studs=[(0.156, 8, 0.0085, 0)], back="Dark")
F.save()
