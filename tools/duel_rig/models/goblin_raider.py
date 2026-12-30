"""Goblin raider: young, freckled, floppy brown cap, orange scarf and short cape, leather tunic, recurve bow and quiver."""
from face_drawn import drawn_face
from hair_paint import columns
from parts_bow import arrow, bow, bow_table, quiver
from parts_finery import buckle
from parts_goblin import *
from parts_orc import *
from parts_robe import collar

LIMB = [(0.0, 0.0), (0.062, -0.003), (0.130, 0.012), (0.200, 0.022), (0.268, 0.000), (0.330, -0.042), (0.388, -0.088)]
SKELETON = {
    "hip": (0.064, 0.480, -0.030), "knee": (0.086, 0.310, 0.032), "ankle": (0.100, 0.100, -0.022),
    "shoulder": (0.115, 0.754, 0.009), "elbow": (0.159, 0.605, -0.012), "hand": (0.245, 0.468, 0.019),
    "elbow_r": (-0.166, 0.614, -0.012), "hand_r": (-0.211, 0.524, 0.006),
    "neck": (0, 0.861, 0.019), "waist": 0.590,
    "weapon": bow_table(LIMB, -0.084),
    "cape": [(0.080, 0.765, -0.072), (0.110, 0.580, -0.125), (0.160, 0.390, -0.170)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.560, 0.088), (0, 0.455, 0.116), (0, 0.360, 0.122)])},
}
F = Orc("goblin_raider", SKELETON, {
    "Skin": painted("goblin_raider_face.png", 0.60, 0.10, faces=4), "Hair": painted("goblin_raider_hair.png", 0.66, 0.06), "EarIn": matte("#c87a58", 0.70),
    "Hat": matte("#9a6238", 0.86), "Cloth": matte("#d0560f", 0.80), "Leather": matte("#573424", 0.64), "Boot": matte("#6a4028", 0.60), "Beige": matte("#b98a56", 0.82),
    "Trousers": matte("#452a20", 0.80), "Gold": GOLD, "Steel": metal("#aca2a4", 0.34, 0.72), "Dark": matte("#32211b", 0.72), "Wood": matte("#8d4d28", 0.52),
})

# ---------------------------------------------------------------- head
from head_goblin_raider import head
head(F, F.head())
# Slope the neck from the nape to the jaw without moving portrait vertices.
from kit import corner_normals
neck = next(part for part in F.M.parts if part["name"] == "neck")
neck["P"][...,2] -= .48 * np.maximum(.918-neck["P"][...,1],0)
neck["N"] = corner_normals(neck["P"])

# ---------------------------------------------------------------- body
from parts_body_goblin_raider import legs, coat, mantle, bow_hand
from parts_body_goblin_raider import free_hand

F.trunk([(0.488,.096,.073,.094),(.555,.089,.072,.088),(.589,.085,.074,.078),
         (.608,.093,.085,.083),(.624,.089,.081,.079),(.675,.100,.094,.082),
         (.721,.110,.090,.090),(.765,.106,.073,.091),(.816,.053,.055,.069)], power=2.1)
F.bare_trunk(.498,.809,"Leather",rows=17,count=24)
F.sash("lapel", [(66, 0.766), (40, 0.735), (14, 0.690), (-6, 0.650), (-22, 0.600)], "Leather", w=0.030, h=0.0050, n=12, off=0.0015)
F.sash("strap", [(-66, 0.772), (-42, 0.738), (-14, 0.692), (10, 0.650), (34, 0.612), (56, 0.584)], "Boot", w=0.026, h=0.0065, n=16, off=0.0050)
F.sash("strap", [(56, 0.584), (100, 0.600), (150, 0.640)], "Boot", w=0.026, h=0.0065, n=8, off=0.0040)
p, n = F.skin_at(np.array([0.674]), np.array([D(2)]), 0.0120)
buckle(F, p[0], n[0], (1, 1, 0), (0.0290, 0.0290), wire=0.0095, pin=False)
F.belt(0.572, "Boot", w=0.036, off=0.008, buckle=None)
c = F.T.on(np.array([0.572]), np.array([0.0]), 0.0185)[0][0]
buckle(F, c, v3(0, 0, 1), (1, 0, 0), (0.0250, 0.0270), wire=0.0085)
collar(F, [(.059,.063,.056,.837,.001),(.061,.066,.059,.813,-.003),
           (.072,.078,.067,.793,-.008)], "Leather", ("Boot",.007,.003),
       slit=7, deep=.020, count=25)
coat(F)
# Pouch on the right hip.
c = v3(-0.082, 0.528, 0.092)
out = unit(v3(-0.52, 0, 1))
x = np.cross(UP, out)
ring = lambda y, w, d, k=1.0: [c + UP * y + x * (np.sign(math.sin(b)) * abs(math.sin(b)) ** 0.45 * w * k) + out * (np.sign(math.cos(b)) * abs(math.cos(b)) ** 0.45 * d * k) for b in np.linspace(0, 2 * np.pi, 17)[:-1]]
F.tube("pouch", "tasset", "Boot", np.array([ring(-0.046, 0.0004, 0.0004), ring(-0.046, 0.034, 0.013), ring(-0.038, 0.041, 0.019), ring(0.020, 0.039, 0.019), ring(0.036, 0.035, 0.016), ring(0.040, 0.0004, 0.0004)]), 42, side="r")
flap = np.array([[c + UP * (0.042 - 0.050 * t * (1 - 0.10 * abs(q) ** 3)) + x * q * 0.0420 + out * (0.0215 * smoothstep(-0.05, 0.25, t) + 0.0015) for q in np.linspace(-1, 1, 7)] for t in (0, 0.12, 0.35, 0.7, 1.0)])
F.plate("pouch_flap", "tasset", flap, "Boot", tuple(c), 0.005, trim=("Boot", "lbr", 0.0065, 0.0025), side="r")
F.add("pouch_button", "tasset", "Gold", *dome(c + out * 0.0235 + UP * 0.006, out, 0.0085, 0.0060, 10, 3), side="r")

# ---------------------------------------------------------------- scarf and cape
mantle(F)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    sh, el, wr = (F.j(b + t) for b in ("uarm_", "farm_", "hand_"))
    F.arm(s, "Beige", r=(0.039, 0.035, 0.031, 0.021), wrinkles=0.0023, tris=500, to=0.69)
    G = F.shoulder_plate("cap_sleeve", s, [(0.004, 0.050), (0.038, 0.039), (0.055, 0.015), (0.062, -0.035)], (-180, 180), center=(0.009, -0.004, 0.0), lean=(-0.14, 0.99, 0.02), squash=1.06, dip=lambda a: -.013*np.sin(np.radians(a))**2, mat="Leather", closed=True, thick=0.006, nu=19, nv=6, back=True, trim=("Boot", "b", 0.0110, 0.0040))
    # Gather the sleeve all around the inside of the leather rim.
    # The shoulder bone carries this lining through the arm lift.
    rim = G[-1,:-1]
    centre = rim.mean(0)
    axis = unit(sh-el)
    cuff = np.array([centre + (rim-centre)*k + axis*h for k,h in
                     [(.89,.012),(.94,.004),(.87,-.002),(.71,-.009),(.49,-.011),(.34,0)]])
    F.tube("sleeve_lining","pauldron","Beige",cuff,75,side=t)
    ax, o, fwd = F.shoulder_frame(s, (-0.14, 0.99, 0.02))
    d = unit(o * 0.75 + fwd)
    F.add("sleeve_rivet", "pauldron", "Steel", *dome(sh + v3(0.009 * s, -0.004, 0) + d * 0.062 - ax * 0.024, d, 0.0080, 0.0060, 9, 2), side=t)
    F.limb_wrap(s, sh, el, .89, 1.13, (.040,.040), "Boot", "sleeve", folds=1, h=.0045, name="elbow_band")
    F.limb_wrap(s, el, wr, .10, .76 if s==1 else .96, (.037,.032), "Beige", "farm", folds=4, h=.005, tilt=.004)
    if s==1:
        bow_hand(F)
    else:
        free_hand(F)
    legs(F,s)

# ---------------------------------------------------------------- quiver and bow
low, high = v3(0.002, 0.619, -0.156), v3(-0.094, 0.803, -0.156)


def shafts(add, mouth, d):
    x = unit(np.cross(d, v3(0, 0, 1)))
    y = np.cross(d, x)
    for i, (a, b, h) in enumerate(((-.019, .006, .088), (.002, .016, .100), (.021, .004, .086), (.000, -.016, .094))):
        w = unit(d + x * a * 6 + y * b * 6)
        arrow(add, mouth + x * a + y * b + w * h, -w, x + y * 0.4 * i, h + 0.030, fletch=(("Cloth", 20), ("Cloth", 140), ("Cloth", 260)), size=(0.050, 0.0175), head=None, ring=None, back=0.012, sides=5)


quiver(F, low, high, (0.0390, 0.0410), "Leather", trim="Boot", bands=(0.0, 1.0), arrows=(shafts,), out=(-0.1, 0, -1), inside="Dark")
lacing(F, low, high, (0.0390, 0.0410))
bow(F, LIMB, w=(0.0120, 0.0125, 0.0070), d=(0.0130, 0.0125, 0.0070), string=(-0.084, 0.0017), grip_="Dark", rings=None, tips=None, grip_y=(-0.050, 0.050), string_mat="Dark", steps=16)
for s in (1, -1):
    for i in range(3):
        y = (0.056 + i * 0.0100) * s
        F.lathe("bow_binding", "Beige", [(0.0110, y - 0.0052), (0.0160, y - 0.0036), (0.0165, y), (0.0160, y + 0.0036), (0.0110, y + 0.0052)], 10, crease=70, at_=(0, 0, np.interp(abs(y), [q[0] for q in LIMB], [q[1] for q in LIMB])))
    for i in range(2):
        y = (0.350 + i * 0.0080) * s
        F.lathe("bow_binding", "Beige", [(0.0070, y - 0.0044), (0.0108, y - 0.0030), (0.0108, y + 0.0030), (0.0070, y + 0.0044)], 8, crease=70, at_=(0, 0, np.interp(abs(y), [q[0] for q in LIMB], [q[1] for q in LIMB])), region="bow")
F.save()
