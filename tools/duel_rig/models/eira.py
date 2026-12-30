"""Eira, the frost warden: wind-blown silver hair with an ice flower, white fur over silver plate, blue cape and tabard, crystal lance with a pennon."""
from hair_paint import clumps
from parts import *
from parts_finery import ball_mesh
from parts_robe import collar
from parts_tufts import tufts

SCALE, NECK = 0.715, v3(0, .909, -.013)
AT = lambda x, y, z: tuple(NECK + SCALE * (v3(x, y, z) - v3(0, 0.801, -0.042)))  # the head's space in the model's
SKELETON = {
    "hip": (.055, .548, .018), "knee": (.078, .356, .012), "ankle": (.100, .102, -.012),
    "shoulder": (.097, .818, -.012), "elbow": (.154, .671, -.034), "hand": (.224, .526, .001),
    "neck": tuple(NECK), "waist": 0.640,
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.738, "base": 0.518},
    "cape": [(.084,.830,-.096), (.135,.575,-.139), (.213,.200,-.195)],
    "chains": {"tabard0": ("hips", 4, [(0,.666,.065), (0,.50,.091), (0,.350,.099)]),
               "hair0": ("head", 5, [AT(0.050, 0.960, -0.100), AT(0.070, 0.800, -0.200), AT(0.030, 0.600, -0.255)]),
               "hair1": ("head", 5, [AT(-0.040, 0.960, -0.120), AT(-0.055, 0.780, -0.215), AT(-0.070, 0.560, -0.265)]),
               "hair3": ("head", 5, [AT(0.095, 0.930, 0.000), AT(0.110, 0.840, 0.030), AT(0.092, 0.740, 0.040)]),
               "hair4": ("head", 5, [AT(-0.100, 0.930, -0.010), AT(-0.140, 0.830, 0.010), AT(-0.125, 0.720, 0.020)])},
}
F = Fighter("eira", SKELETON, {
    "Skin": painted("eira_face.png", 0.60, 0.17, faces=4), "Hair": painted("eira_hair.png", 0.60, 0.12), "Fur": painted("eira_fur.png", 0.85, 0.06),
    "Steel": metal("#c6c1d1", 0.33), "Dark": metal("#5b5a6c", 0.40, 0.55), "Gold": GOLD, "Cloak": matte("#00387c", 0.74, glow=0.04), "Cloth": matte("#262a42", 0.80),
    "Leather": matte("#58342a", 0.60), "Shaft": matte("#10347e", 0.42), "Ice": metal("#6cbcff", 0.10, 0.15, glow=0.42), "Frost": metal("#d2efff", 0.10, 0.15, glow=0.40),
})

# ---------------------------------------------------------------- head
from head_eira import head
head(F, F.head(scale=SCALE))

# ---------------------------------------------------------------- body
from parts_body_eira import armour_skirt, leg, glove
F.trunk([
    (.500,.089,.062,.066), (.552,.090,.065,.075), (.592,.076,.061,.062),
    (.630,.061,.056,.047), (.660,.060,.058,.044), (.691,.061,.060,.045),
    (.710,.064,.066,.050), (.735,.072,.081,.058), (.756,.078,.087,.062), (.770,.081,.085,.063),
    (.800,.086,.070,.065), (.831,.076,.049,.059), (.866,.041,.035,.044)
], power=2.15)
F.cuirass(.528, .866, rows=19, count=20)
vee = lambda y, rise, wide=60: (lambda a: y + rise * np.abs(np.asarray(a, float)) / wide)
F.trunk_plate("chest_plate", vee(0.752, 0.050), 0.846, -62, 62, off=0.0040, thick=0.004, nu=15, nv=6)
F.trunk_band("chest_vee", vee(0.7520, 0.050), -62, 62, "Gold", .017,.004,.002, 23, round_=True)
F.trunk_plate("chest_plate", vee(0.792, 0.034, 40), 0.850, -44, 44, off=0.0070, thick=0.004, nu=13, nv=2)
F.trunk_band("chest_vee", vee(0.7940, 0.034, 40), -44, 44, "Gold", .010,.005,.005, 17)
F.trunk_plate("chest_plate", vee(0.822, 0.028, 40), 0.856, -44, 44, off=0.0105, thick=0.004, nu=13, nv=2)
for s in (1, -1):  # seams of the plate below the breast
    for pts in (((58, .765), (44, .728), (30, .716), (24, .690), (22, .672)), ((60, .705), (44, .700), (32, .690), (27, .672))):
        q = spline(np.array(pts, float), np.linspace(0, 1, 6))
        p, n = F.T.on(q[:, 1], np.radians(q[:, 0]) * s, 0.0004)
        F.add("plate_seam", "torso", "Dark", *sweep(p, half_round(0.0040, 0.0020, 4), n))
F.belt(0.674, w=.041, off=.007, buckle=None)
c = F.T.on(np.array([0.674]), np.array([0.0]), .020)[0][0]
from parts_finery import buckle  # noqa: E402
buckle(F, c, v3(0, 0, 1), v3(1, 0, 0), (.021,.024), wire=.009)
collar(F, [(.055,.078,.052,.923,-.003), (.050,.061,.048,.884,-.005),
           (.048,.051,.048,.865,-.006), (.056,.059,.053,.850,-.008)],
       "Dark", slit=2, count=21, trim=("Gold",.008,.004), deep=.016)
q = np.linspace(-78, 78, 17)
p = np.stack([0.0575 * np.sin(np.radians(q)), 0.8440 + 0.022 * np.abs(q) / 78, 0.0660 * np.cos(np.radians(q)) - 0.008], -1)
F.add("collar_vee", "chest", "Gold", *sweep(p, bar(0.0120, 0.0060, 0.3), unit(p * [1, 0, 1] + [0, 0.02, 0.016])))

# Hip plates in three layers, tabard with a golden diamond.
for s in (1, -1):
    armour_skirt(F, s)
F.tabard(0.656, 0.377, half=(.037,.047), z=([.34,.50,.58,.62,.656], [.099,.091,.090,.088,.074]), point=0.034, mat="Cloak", trim=("Gold", 0.0105, 0.0044), gem=("Gold", 0.427, 0.0215, 0.0390))
# Keep the turned edge outside the last fold so both faces show the braid.
u, v = np.meshgrid(np.linspace(-1,1,25),np.linspace(0,1,10))
t = abs(u)
width = .093 + .122*v+.009*v**6
# The front fold retreats continuously. Turn the last section in at the hem.
edge = -.090 - .040*v**1.8
back = -.110 - .133*v - .020*np.exp(-((v-.13)/.105)**2)
ridge = .5+.5*np.cos(5*np.pi*u)
fold = (.009 + .027*v)*(1-t**6)*ridge
x = width*(1.07*u-.07*u**3)
z = edge + (back-edge)*(1-t**3) - fold + .011*v**12*(1-t**2)
y = .855 - .674*v + v*(.026*(1-t**3)-.004*ridge)
G = np.stack([x,y,z],-1)
F.cloth_on_chain("cape","Cloak",G,smoothstep(0,.35,v),.005,
                 ("Gold","lbr",.020,.008),tone=.53+.58*ridge)

# ---------------------------------------------------------------- fur
clumps(F.picture("eira_fur.png"), (150, 134, 152), (212, 199, 209), (242, 233, 239), (253, 247, 250), 6, tip_plain=1.0, lines=6, contrast=0.07, tip_from=0.45)
KEYS = [(16,(.036,.869,.045),(.042,.790,.068)),
        (38,(.050,.888,.028),(.076,.821,.061)),
        (61,(.057,.898,.006),(.124,.862,.050)),
        (91,(.063,.917,-.019),(.151,.870,-.020)),
        (135,(.046,.922,-.050),(.128,.821,-.135)),
        (180,(0,.922,-.066),(0,.790,-.144))]
KEYS += [(360 - a, tuple(v3(*p) * [-1, 1, 1]), tuple(v3(*q) * [-1, 1, 1])) for a, p, q in KEYS[-2::-1]]
tufts(F, "fur", KEYS, ((.48,.64,24),(.18,.61,21),(-.02,.49,16)),
      w=.0235, tint=.98, thick=.68, lean=14, jitter=.41, base=.84, steps=6, sides=4,
      bulge=.032, lift=.009, strips=8, hook=-.38, point=1.08, region="chest")
from parts_body_eira import trailing_waves
trailing_waves(F)
# Overlapping, closed curls run all the way down to the gold V.
from parts_curls import curl
for side in (-1,1):
    path = np.array([(46,864,48),(61,845,69),(46,817,82),
                     (39,796,82),(45,781,73)]) * [side*.001,.001,.001]
    P,N,U,_ = curl(path,.020,.013,normals=(0,.26,1),strip=2,strips=8,
                   sides=4,steps=8,belly=.52,point=1.25)
    F.add("fur","chest","Fur",P,N,U,ao=.65)

for p in F.M.parts:  # the light sees the soft shape of the whole collar more than the single tufts
    if p["name"] == "fur":
        p["N"] = unit(p["N"] * 0.45 + unit((p["P"] - v3(0, 0.790, -0.030)) * [1, 1.3, 1]) * 0.55).astype(np.float32)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.arm(s, "Cloth", r=(.020,.025,.025,.021), wrinkles=0.0034, tris=340, to=.757)
    dip = lambda ph, a=0.020: -a * np.clip(1 - np.abs(ph - 52) / 40, 0, 1)
    F.shoulder_plate("lame", s, [(.046,.013), (.057,-.014), (.066,-.048)], (-110, 103), region="lame", nv=4, nu=15, lean=(.20,.98,.02), dip=dip, squash=.88, trim=("Gold", "lbr", 0.0135, 0.0056), rivet_mat="Steel", rivets=((0.74, 0.60, 0.0040),))
    F.shoulder_plate("pauldron", s, [(.001,.047), (.032,.040), (.052,.023), (.064,0)], (-128, 122), closed=True, nu=15, lean=(.20,.98,.02), dip=dip, squash=.88, trim=("Gold", "b", 0.0115, 0.0056), rivets=((0.62, 0.70, 0.0092),))
    F.vambrace(s, r=(.039,.034,.028,.030), start=0.04, end=0.80, crest=.025, notch=0.010, trims=(("Gold", .014,.005), ("Gold", .013,.005)), ridge="Gold", count=14, rows=4)
    if s == 1:
        from parts_tome import loose_hand
        loose_hand(F,s,"Cloth",scale=.77,curl=.32,tris=995)
        # Turn the palm slightly toward the viewer and fan the fingertips.
        palm = F.M.parts[-1]
        wr,axis = F.forearm_frame(s)[1:3]
        across = unit(np.cross(v3(-1,0,-.25),axis))
        delta = palm["P"]-wr
        spread = smoothstep(.038,.082,delta@axis)
        delta += (.33*spread*(delta@across))[...,None]*across
        def turn(a):
            return (a*np.cos(.38)+np.cross(axis,a)*np.sin(.38)
                    +(a@axis)[...,None]*axis*(1-np.cos(.38)))
        palm["P"] = wr + turn(delta)
        palm["N"] = turn(palm["N"])
    else:
        glove(F,s)

# ---------------------------------------------------------------- legs
for s in (1,-1):
    leg(F,s)

# ---------------------------------------------------------------- lance: crystal, socket with two fins, pennon, blue shaft
F.lathe("shaft", "Shaft", [(0.0145, y) for y in np.linspace(-0.360, 0.440, 5)], 12)
for y, w in ((0.290, 0.024), (-0.150, 0.016)):
    F.lathe("shaft_ring", "Gold", [(0.0145, y - w / 2), (0.0205, y - w / 2 + 0.001), (0.0205, y + w / 2 - 0.001), (0.0145, y + w / 2)], 12)
F.lathe("shaft_ring", "Gold", [(0.0145, 0.408), (0.0225, 0.410), (0.0225, 0.422), (0.0190, 0.4235), (0.0190, 0.4265), (0.0225, 0.428), (0.0225, 0.440), (0.0145, 0.442)], 12)
F.lathe("socket", "Steel", [(0.0200, 0.438), (0.0215, 0.444), (0.0255, 0.500), (0.0265, 0.536), (0.0200, 0.540)], 12)
F.lathe("shaft_ring", "Gold", [(0.0255, 0.530), (0.0305, 0.532), (0.0305, 0.544), (0.0200, 0.546)], 12)
F.lathe("butt", "Gold", [(0.0145, -0.356), (0.0205, -0.358), (0.0205, -0.370), (0.0150, -0.372)], 12)
F.lathe("butt", "Steel", [(0.0165, -0.370), (0.0190, -0.378), (0.0285, -0.420), (0.0290, -0.432), (0.0200, -0.434)], 12)
F.lathe("butt", "Gold", [(0.0290, -0.428), (0.0320, -0.431), (0.0320, -0.439), (0.0255, -0.442), (0.0330, -0.452), (0.0345, -0.464), (0.0290, -0.480), (0.0160, -0.490), (0.0004, -0.493)], 12, crease=50)
wx, wy, wz = (F.bones["weapon"][1][:, i] for i in range(3))
rows = [(0.0240, 0.540), (0.0330, 0.566), (0.0470, 0.612), (0.0004, 0.780)]
F.lathe("crystal", "Ice", rows[:3], 6, squash=0.55, crease=6)
F.lathe("crystal", "Frost", rows[2:], 6, squash=0.55, crease=6)
for q in (1, -1):
    F.gem("socket_gem", "weapon", "Ice", F.wp((0.0245 * q, 0.490, 0)), wx * q, wy, 0.0125, 0.0220, 0.0080, "Gold", 0.0050)
    F.gem("shaft_gem", "weapon", "Gold", F.wp((0.0135 * q, -0.265, 0)), wx * q, wy, 0.0100, 0.0350, 0.0060)
    # Fins: from the socket outwards and down, their long point beside the crystal.
    K_ = np.array([(0.022, 0.505), (0.022, 0.528), (0.034, 0.548), (0.046, 0.590), (0.0510, 0.552), (0.0600, 0.522), (0.0760, 0.490), (0.0530, 0.5010)]) * [q, 1]
    for f in (1, -1):
        F.add("fin", "weapon", "Steel", *solid(K_, 0.0075, (F.wp((0, 0, 0)), wz, wy, wx * f), bevel=0.42))
# The pennon hangs from a small knob beside the socket, its free end falls away from the shaft.
F.add("pennon_knob", "weapon", "Gold", *ball_mesh(F.wp((0, 0.452, 0.0290)), 0.0090, 10, 6))
u, v = np.linspace(0, 1, 9), np.linspace(0, 1, 5)
top = spline(np.array([(0.448, 0.026), (0.440, 0.048), (0.424, 0.076), (0.418, 0.096)], float), u)
low = spline(np.array([(0.338, 0.018), (0.342, 0.042), (0.332, 0.070), (0.314, 0.098)], float), u)
P = np.array([F.wp(np.stack([0.010 * np.sin(u * 5.2 + 0.3) * u, *(top * (1 - b) + low * b).T], -1)) for b in v])
F.cloth("pennon", "weapon", "Cloak", P, 0.004, 60, F.wp((-0.3, 0.4, 0.07)), ("Gold", "tbr", 0.0090, 0.0036))
# The shaft is a hand shorter ahead of the grip than first laid out: the point stays clear of the other one's head on guard.
for p in F.M.parts:
    if p["region"] == "weapon":
        y = (p["P"] - F.wp((0, 0, 0))) @ wy
        p["P"] = p["P"] - 0.042 * np.clip((y - 0.05) / 0.20, 0, 1)[..., None] * wy
F.save()
