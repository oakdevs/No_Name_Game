"""Lyra, the ranger: copper hair with a thick braid, green mantle and cape under a leaf clasp, leather tunic, bow and quiver."""
from parts import *
from parts_bow import arrow, bow, bow_table, quiver
from parts_finery import buckle, leaf, strap
from parts_robe import collar, mantle
from parts_body_lyra import glove_hand, coat, leg, sleeve
from head_lyra import build_head

LIMB = [(0.0, 0.0), (0.070, -0.004), (0.174, -0.034), (0.250, -0.030), (0.330, -0.030), (0.385, -0.062)]
SKELETON = {
    "hip": (0.055, 0.543, 0.021), "knee": (0.078, 0.360, 0.012), "ankle": (0.100, 0.102, -0.012),
    "shoulder": (0.091, 0.782, 0.002), "elbow": (0.146, 0.670, -0.028), "hand": (0.209, 0.525, 0.001),
    "neck": (0, 0.928, -0.008), "waist": 0.640,
    "weapon": bow_table(LIMB, -0.066),
    "cape": [(0.085, 0.810, -0.064), (0.125, 0.575, -0.104), (0.207, 0.190, -0.090)],
    "chains": {"hairbraid0": ("head", 5, [(-0.078, 0.902, -0.020), (-0.104, 0.842, 0.040), (-0.100, 0.700, 0.092)])},
}
F = Fighter("lyra", SKELETON, {
    "Skin": painted("lyra_face.png", 0.60, 0.17, faces=4), "Hair": painted("lyra_hair.png", 0.58, 0.10),
    "Cloak": matte("#374c1c", 0.84), "Lining": matte("#7d8c30", 0.80), "Shirt": matte("#d9bd92", 0.84), "Trousers": matte("#5b4a30", 0.86),
    "Tunic": matte("#63402b", 0.66), "Leather": matte("#583322", 0.62), "Tan": matte("#8f5a38", 0.62), "Boot": matte("#6d3f2a", 0.60),
    "Gold": GOLD, "Emerald": metal("#3f9a34", 0.16, 0.2, glow=0.20), "Wood": matte("#8d4d28", 0.50), "Red": matte("#b8291c", 0.75), "Fletch": matte("#ecdcc0", 0.8),
})

# ---------------------------------------------------------------- head
build_head(F, F.head(scale=0.744))

# ---------------------------------------------------------------- body
T = F.trunk([
    (.510,.090,.063,.065), (.560,.086,.066,.071), (.596,.073,.061,.058),
    (.630,.060,.056,.046), (.660,.058,.060,.044), (.688,.062,.061,.050),
    (.717,.068,.073,.056), (.746,.076,.086,.062), (.768,.081,.090,.065),
    (.800,.086,.081,.065), (.831,.077,.058,.059), (.866,.040,.032,.043)
], power=2.15)
F.cuirass(.567, .866, "Tunic", rows=16, count=20)
for s in (1, -1):  # seams of the tunic
    p, n = F.T.on(np.linspace(0.780, 0.650, 9), np.radians(np.interp(np.linspace(0, 1, 9), [0, .5, 1], [40, 36, 28])) * s, 0.0008)
    F.add("seam", "torso", "Leather", *sweep(p, half_round(0.0050, 0.0026, 4), n))
F.trunk_band("chest_seam", lambda a: 0.713 + 0.009 * np.cos(np.radians(a) * 3), -62, 62, "Leather", 0.0045, 0.0024, 0.0008, 19, round_=True)
p, n = F.T.on(np.linspace(0.785, 0.650, 7), np.zeros(7), 0.0006)
F.add("seam", "torso", "Leather", *sweep(p, half_round(0.0055, 0.0020, 4), n))
for y in (0.720, 0.691, 0.662):  # tabs that close it
    F.trunk_band("tab", y, -15, 15, "Tan", 0.0095, 0.0048, 0.0012, 7, round_=True)
    for a in (-15, 15):
        p, n = F.T.on(np.array([y]), np.radians([float(a)]), 0.0014)
        F.add("tab_stud", "torso", "Leather", *dome(p[0], n[0], 0.0062, 0.0046, 8, 2))
F.belt(0.629, w=0.030, off=.008, buckle=None)
c = F.T.on(np.array([0.629]), np.array([0.0]), 0.017)[0][0]
buckle(F, c, v3(0, 0, 1), v3(1, 0, 0), (0.019, 0.022), wire=0.0095)
collar(F, [(.051,.056,.053,.917,.007), (.048,.052,.048,.886,.005),
           (.051,.055,.050,.864,.005), (.060,.063,.055,.840,.005)],
       "Cloak", slit=5, deep=.013, count=25, trim=("Gold",.006,.003))
# Strap from the left shoulder to the right hip.
a, y = np.linspace(46, -70, 11), np.linspace(0.817, 0.590, 11)
p, n = F.T.on(y, np.radians(a), 0.007)
p[-2:] += n[-2:] * 0.012
strap(F, p, n, 0.028, 0.0060, "Leather", edge="Tan")
for i in (3, 9):
    d = unit(p[i + 1] - p[i - 1])
    buckle(F, p[i] + n[i] * 0.004, n[i], d, (0.017, 0.015))
# The lining and the leather above it bend together on each side.
for s in (1, -1):
    coat(F, s)
# Mantle with a golden hem, the leaf clasp on it, the long cape below.
ROWS = [
    (.054,.060,.056,.880,0,0,0,.002),
    (.080,.067,.071,.882,-.010,0,-.002,-.002),
    (.103,.074,.089,.875,-.014,.009,-.003,-.005),
    (.121,.082,.100,.865,-.016,.016,-.004,-.006),
    (.130,.087,.106,.849,-.006,.018,-.006,-.007),
    (.128,.087,.104,.838,.001,.019,-.006,-.008),
    (.120,.085,.098,.834,.003,.019,-.005,-.008),
    (.132,.091,.102,.826,.008,.020,-.004,-.009),
    (.146,.097,.106,.806,.026,.026,-.006,-.010),
    (.150,.099,.106,.789,.042,.031,-.004,-.010),
    (.156,.103,.109,.783,.047,.051,.002,-.011),
    (.162,.106,.111,.777,.052,.066,.016,-.011)]
mantle(F, ROWS, "Cloak", ("Gold", .008, .003), open_=10, depth=.003,
           folds=3, nu=27, calm=.90)
# The lowered hood: a fold that hangs in a bow below the collar.
a = np.linspace(-1.53,1.53,17)
# Two nested rolls, lifted at the ends where they meet the collar.
Q = np.array([np.stack([w*np.sin(a), y-drop*np.cos(a)**2,
                        -.014-d*np.cos(a)],-1)
              for y,w,d,drop in [
                (.861,.079,.073,.006),(.856,.103,.103,.023),
                (.847,.116,.111,.037),(.839,.119,.104,.040),
                (.834,.124,.117,.052),(.825,.131,.121,.062),
                (.817,.127,.104,.069)]])
F.plate("hood_down","capelet",Q,"Cloak",(0,.80,0),.004,crease=98)
c, nn = v3(0, 0.833, 0.096), unit(v3(0, 0.40, 1))
F.disc("clasp", "capelet", "Gold", c, nn, 0.0195, 0.0085, ring="Gold")
F.add("clasp_gem", "capelet", "Emerald", *dome(c + nn * 0.0080, nn, 0.0130, 0.0075, 12, 2))
for s in (1, -1):
    leaf(F, c + v3(.013*s, .002, .004), v3(s,.40,-.45),
         unit(v3(.33*s,.5,1)), .053, .012, curve_=-.10*s)
F.cape("Cloak", width=(.085,.149,.214), wrap=(68,76,86), depth=(.048,.094,.161),
       z=(-.045,-.058,-.059), hem=.190, top=.810, folds=6, fold=.036, wave=.005,
       trim=("Gold","b",.009,.004), nu=29, shade=.45)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    sleeve(F, s)
    F.vambrace(s, r=(.033,.030,.024,.023), start=.20, end=.81, crest=0, notch=0,
               trims=(("Tan",.011,.005),("Tan",.010,.004)), mat="Leather", ridge="Tan", count=14, rows=4)
    glove_hand(F,s)
    leg(F,s)

# Strap and pouch round the right thigh.
hp, kn = F.j("thigh_r"), F.j("shin_r")
m = hp + (kn - hp) * 0.49 + v3(0,0,-.006)
a = np.linspace(0, 2 * np.pi, 20, endpoint=False)
out = np.stack([np.sin(a), 0 * a, np.cos(a)], -1)
F.add("thigh_strap", "thigh", "Leather", *sweep(m + out * [.049,.049,.055] + v3(0, 1, 0) * (0.014 * np.sin(a + 0.6))[:, None], bar(0.0225, 0.0060, 0.3), out, closed=True, crease=42), side="r")
buckle(F, m + v3(0.010, 0, 0.057), v3(0.2, 0, 1), v3(0, 1, 0), (0.0180, 0.0170), region="thigh", side="r")
c = m + v3(-0.055, -0.004, 0.010)
Q = np.array([[c + v3(math.sin(b) * 0.020 * w - 0.004, y, math.cos(b) * 0.021 * w) for b in np.linspace(0, 2 * np.pi, 13)[:-1]] for y, w in ((0.036, 0.05), (0.036, 0.9), (0.028, 1.0), (-0.026, 1.0), (-0.036, 0.8), (-0.036, 0.05))])
F.tube("pouch", "thigh", "Leather", Q, 40, side="r")
F.tube("pouch_flap", "thigh", "Tan", np.array([[c + v3(math.sin(b) * 0.0225 * w - 0.004, y - 0.006 * max(0, -math.sin(b)), math.cos(b) * 0.0235 * w) for b in np.linspace(0, 2 * np.pi, 13)[:-1]] for y, w in ((0.040, 0.05), (0.040, 0.9), (0.034, 1.0), (0.004, 1.0))]), 40, side="r")

# ---------------------------------------------------------------- quiver and bow
low, high = v3(0.012, 0.645, -0.147), v3(-0.108, 0.862, -0.135)


def shafts(add, mouth, d):
    x = unit(np.cross(d, v3(0, 0, 1)))
    y = np.cross(d, x)
    for i, (u, v, h, red) in enumerate(((-.019, .012, .112, 0), (.006, .017, .118, 1), (.023, -.002, .106, 0), (-.010, -.008, .124, 1), (.010, -.015, .116, 0))):
        o = mouth + x * u + y * v
        w = unit(d + x * u * 7 + y * v * 7)
        arrow(add, o + w * h, -w, x + y * 0.3 * i, h + 0.030, fletch=((("Red" if red else "Fletch"), 20), (("Red" if red else "Fletch"), 140), ("Fletch", 260)), size=(0.066, 0.0150), head=None, ring=None, back=-0.010, sides=4)


quiver(F, low, high, (0.0345, 0.0385), "Tunic", bands=(0.10, 0.80, 1.0), stitches=("Tan", 4, 0.30, 0.68), arrows=(shafts,), out=(-0.1, 0, -1), inside="Leather")
strap(F, [low+v3(0,.016,-.021),(.044,.617,-.148),(.093,.566,-.132),
          (.135,.521,-.100),(.140,.507,-.075),(.108,.519,-.042)],
      [(0,0,-1),(.2,0,-1),(.45,0,-1),(.84,0,-.64),(1,0,0),(.8,0,.5)],
      .026,.0055,"Leather",region="torso",edge="Tan")
bow(F, LIMB, w=(0.0125, 0.0120, 0.0065), d=(0.0130, 0.0115, 0.0065), string=(-0.066, 0.0017), grip_y=(-0.058, 0.058), steps=14, string_mat="Fletch")
# Nearly the same colours share one material: at most 13 on a fighter.
SAME = {"Boot": "Tunic"}
for part in F.M.parts:
    part["mat"] = SAME.get(part["mat"], part["mat"])
F.save()
