"""Talia, the scout: raised olive hood with a golden edge over dark hair and a braid, folded cowl, shoulder guard, cream tunic, bow and quiver."""
from parts_body_talia import settle_braid, coat, leg, glove_hand, sleeve
from parts import *
from parts_bow import arrow, bow, bow_table, quiver
from parts_finery import buckle, star

LIMB = [(0.0, 0.0), (0.070, -0.006), (0.180, -0.030), (0.270, -0.050), (0.350, -0.062), (0.395, -0.084)]
SKELETON = {
    "hip": (0.055, 0.543, 0.021), "knee": (0.080, 0.308, 0.000), "ankle": (0.100, 0.102, -0.012),
    "shoulder": (0.091, 0.782, 0.002), "elbow": (0.144, 0.671, -0.031), "hand": (0.226, 0.531, 0.005),
    "neck": (0, 0.922, -0.013), "waist": 0.640,
    "skirt": {"follow": 1.0, "swing": 0.30},
    "weapon": bow_table(LIMB, -0.088),
    "cape": [(0.078, 0.810, -0.076), (0.134, 0.570, -0.116), (0.202, 0.214, -0.147)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.654, 0.062), (0, 0.52, 0.102), (0, 0.380, 0.112)]),
               "hairbraid0": ("chest", 4, [(0.052, 0.905, 0.030), (0.061, 0.845, 0.093), (0.035, 0.760, 0.116)])},
}
F = Fighter("talia", SKELETON, {
    "Skin": painted("talia_face.png", 0.60, 0.17, faces=4), "Hair": painted("talia_hair.png", 0.58, 0.10),
    "Cloak": matte("#565a1c", 0.84), "Cream": matte("#d3b390", 0.82), "Breeches": matte("#3a2820", 0.85),
    "Leather": matte("#573226", 0.60), "Boot": matte("#6a3f2c", 0.58), "Glove": matte("#593526", 0.62),
    "Gold": GOLD, "Wood": matte("#87481f", 0.50), "Fletch": matte("#ecdcc0", 0.8),
})

# ---------------------------------------------------------------- head
from head_talia import build_head
build_head(F, F.head(scale=0.753))
settle_braid(F)

# ---------------------------------------------------------------- body
F.trunk([
    (.510,.090,.063,.065), (.560,.086,.066,.071), (.596,.073,.061,.058),
    (.630,.060,.056,.046), (.660,.058,.060,.044), (.688,.059,.057,.046),
    (.717,.067,.069,.053), (.746,.076,.086,.062), (.768,.081,.086,.065),
    (.800,.086,.066,.065), (.831,.077,.049,.059), (.866,.040,.032,.043)
], power=2.15)
F.cuirass(.567, .866, "Cream", rows=16, count=20)
y = np.linspace(0.785, 0.652, 7)
a = np.interp(y, [0.652, 0.700, 0.785], [15, 17, 44])
Q = np.array([F.T.on(np.full(7, b), np.radians(np.linspace(-w, w, 7)), 0.0016)[0] for b, w in zip(y, a)])
F.plate("front", "torso", Q, "Cloak", (0, 0.72, 0), 0.002, trim=("Gold", "lr", 0.0095, 0.0034))
F.belt(0.655, w=0.036, off=.008, buckle=None)
c = F.T.on(np.array([0.655]), np.array([0.0]), 0.017)[0][0]
buckle(F, c, v3(0, 0, 1), v3(1, 0, 0), (0.022, 0.026), wire=0.0095)
for s in (1, -1):
    coat(F, s)
# The star follows the same depth curve and chain as the tabard.
fall = ([.38, .52, .60, .654], [.123, .105, .089, .062])
F.tabard(.654, .417, half=(.025, .041), z=fall, point=.032, mat="Cloak",
         trim=("Gold", .0105, .0046))
star(F, v3(0, .461, np.interp(.461, *fall) + .004), v3(0, .13, 1),
     v3(0, 1, 0), .029, .041, .0135, region="dyn:tabard0")

# ---------------------------------------------------------------- cape and cowl
F.cape("Cloak", width=(.079,.157,.219), wrap=(76,82,86), depth=(.054,.097,.153),
       z=(-.036,-.052,-.046), hem=.214, top=.810, folds=5, fold=.018, wave=.007,
       trim=("Gold","lbr",.020,.005), nu=29, nv=14, shade=.45)
F.cowl([
    cloth_roll(.066,.071,.890,front=.033,back=.004,r=.016,z=-.002,tilt=.005,turn=-8),
    cloth_roll(.093,.092,.866,front=.041,back=.012,r=.019,z=-.002,tilt=-.006,turn=16),
    cloth_roll(.115,.101,.842,front=.048,back=.020,r=.019,z=-.002,tilt=.002,turn=-6),
    cloth_roll(.131,.109,.819,front=.052,back=.033,r=.019,z=-.002,tilt=-.002,turn=5),
    cloth_roll(.136,.105,.792,front=.053,back=.046,r=.017,z=-.002,tilt=.004,turn=-6),
], base=(.122,.046,.072), base_y=.827, tris=3310, cell=.004, blend=.006, region="capelet")

for s in (1, -1):
    sleeve(F,s)
    F.vambrace(s, r=(.033,.034,.035,.037), start=.33, end=.73, crest=0, notch=0,
               trims=(("Gold",.011,.004),("Gold",.013,.004)), mat="Cloak", count=14, rows=3)
    F.vambrace(s, r=(.024,.025,.026,.027), start=.66, end=.94, crest=0, notch=0,
               trims=(None,("Glove",.006,.003)), mat="Glove", count=12, rows=3)
    glove_hand(F,s)
    leg(F,s)

lean = (.35,.94,.02)
F.shoulder_plate("pauldron", -1, [(0.001, 0.070), (0.040, 0.059), (0.070, 0.036), (0.078, 0.002)], (-180, 180), closed=True, trim=("Gold", "b", 0.0135, 0.0060), nu=20, nv=6, mat="Leather", lean=lean, center=(0.020, 0.020, 0.005))
ax, out, fwd = F.shoulder_frame(-1,lean)
for v in (1, -1):
    p = F.j("uarm_r") + v3(-0.020, 0.018, .005) + ax * 0.034 + unit(fwd * v + out * 0.05) * 0.0710
    F.add("pauldron_stud", "pauldron", "Gold", *dome(p, unit(p - F.j("uarm_r")), 0.0100, 0.0070, 10, 2), side="r")

# Shorten the inner wing under the mantle so the raised guard can
# pivot beside the hood. Keep the outer dome, rivets and rim together.
center = F.j("uarm_r") + v3(-.020, .020, .005)
for part in F.M.parts:
    if part['region'] == 'pauldron':
        P, N = part['P'], part['N']
        u = (P - center) @ out
        P -= np.minimum(u, 0)[..., None] * out * .76
        inner = N[u < 0]
        N[u < 0] = unit(inner + (inner @ out)[:, None] * out * (1/.24 - 1))

# Quiver and bow
low, high = v3(0.026, 0.640, -0.143), v3(-0.098, 0.872, -0.147)


def shafts(add, mouth, d):
    x = unit(np.cross(d, v3(0, 0, 1)))
    y = np.cross(d, x)
    for i, (u, v, h) in enumerate(((-.018, .004, .122), (.004, .014, .132), (.020, -.008, .118))):
        w = unit(d + x * u * 5 + y * v * 5)
        arrow(add, mouth + x * u + y * v + w * h, -w, x + y * 0.4 * i, h + 0.030, fletch=(("Fletch", 20), ("Fletch", 140), ("Fletch", 260)), size=(0.056, 0.0165), head=None, ring=None, back=0.016, sides=5)


quiver(F, low, high, (0.0330, 0.0365), "Leather", bands=(0.0, 0.76, 1.0), arrows=(shafts,), out=(-0.1, 0, -1), inside="Breeches")
bow(F, LIMB, w=(0.0120, 0.0120, 0.0065), d=(0.0125, 0.0110, 0.0060), string=(-0.088, 0.0017), grip_y=(-0.062, 0.062), rings=None, tips=None, string_mat="Fletch", steps=14)
F.save()
