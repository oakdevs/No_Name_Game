"""Leona, the sword lord: wild dark hair with a golden laurel, studded green cuirass, silver shoulder guard, lion cloak, greatsword."""
from parts import *
from parts_cloak import drape, field_texture, short_sleeve
from parts_finery import buckle, small_leaf
from parts_greatsword import greatsword
from parts_robe import collar
from parts_body_leona import leg, skirt, sword_glove, lion_field

SKELETON = {
    "hip": (.055, .578, .012), "knee": (.078, .360, -.007), "ankle": (.100, .102, -.012),
    "shoulder": (.092, .798, -.003), "elbow": (.149, .671, -.024), "hand": (.219, .524, .009),
    "neck": (0, .907, -.014), "waist": .640,
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.560, "base": 0.120},
    "cape": [(.083, .812, -.078), (.119, .573, -.103), (.140, .309, -.103)],
    "chains": {"hairbraid0": ("head", 4, [(0.070, 0.945, 0.005), (0.072, 0.880, 0.040), (0.072, 0.790, 0.090)])},
}
F = Fighter("leona", SKELETON, {
    "Skin": painted("leona_face.png", 0.60, 0.17, faces=4), "Hair": painted("leona_hair.png", 0.55, 0.08),
    "Green": matte("#28301f", 0.72), "Cloak": matte("#f29a0c", 0.80, glow=0.05), "Lion": painted("leona_lion.png", 0.80, 0.05),
    "Steel": metal("#c5c0c9", 0.30), "Gold": GOLD, "Shirt": matte("#ecdcc2", 0.84), "Breeches": matte("#51363a", 0.84),
    "Leather": matte("#5c3a30", 0.60), "Glove": matte("#5a3a36", 0.64), "Boot": matte("#694339", 0.58), "Sole": matte("#5b3a31", 0.72),
})

# ---------------------------------------------------------------- head
from head_leona import build_head

build_head(F, F.head(scale=.611))

# ---------------------------------------------------------------- body
F.trunk([
    (.510,.090,.063,.065), (.560,.086,.066,.071), (.596,.078,.060,.061),
    (.657,.068,.057,.054), (.694,.058,.052,.046), (.721,.057,.054,.046),
    (.747,.062,.060,.051), (.771,.071,.073,.057), (.790,.078,.079,.061),
    (.810,.083,.069,.062), (.836,.075,.051,.057), (.866,.040,.032,.043)
], power=2.15)
F.cuirass(.660, .866, "Green", rows=15, count=20)
HALF = ([.665,.692,.740,.790,.838], [48,46,46,45,48])
y = np.linspace(.838,.665,10)
Q = np.array([F.T.on(np.full(11, b), np.radians(np.linspace(-w, w, 11)), 0.0050)[0] for b, w in zip(y, np.interp(y, *HALF))])
F.plate("front", "torso", Q, "Green", (0, 0.70, 0), 0.005, trim=("Gold", "lr", 0.0085, 0.0044))
for b in np.linspace(.812, .687, 5):
    for a in (-22, 1, 24):
        p, n = F.T.on(np.array([b]), np.radians([float(a)]), 0.0050)
        F.add("stud", "torso", "Gold", *dome(p[0], n[0], 0.0070, 0.0056, 7, 2))
# Both edges follow the trunk at their own height, even on the waist curve.
for b in (.749,.701):
    q = np.radians(np.linspace(47,313,29))
    band = np.array([F.T.at(b+dy,q) + dr*np.stack([np.sin(q),0*q,np.cos(q)],-1)
                     for dy,dr in ((.012,0),(.012,.003),(.011,.004),(-.011,.004),(-.012,.003),(-.012,0))])
    faces = grid_tris(band,flip=True)
    F.add("side_belt","torso","Leather",faces,corner_normals(faces,42))
    n = unit(v3(-.84,0,.54))
    buckle(F, F.T.at(b,np.radians(-59.))+.006*n, n, np.cross(n,v3(0,1,0)), (.015,.014), wire=.005)
    p, n = F.T.on(np.array([b]), np.radians([68.0]), .004)
    F.add("belt_stud", "torso", "Gold", *dome(p[0], n[0], 0.0036, 0.0030, 6, 2))
for s in (1, -1):
    skirt(F, s)
collar(F, [(.046,.046,.061,.899,-.004), (.044,.045,.060,.880,-.004),
           (.047,.048,.061,.857,-.004), (.054,.056,.063,.835,-.004)],
       "Green", slit=3, count=21, trim=("Gold",.006,.003))
for s in (1,-1):
    F.add("collar_stud", "chest", "Gold", *dome(v3(.014*s,.881,.039), v3(.25*s,0,1), .004,.004,8,2))

# ---------------------------------------------------------------- cloak
G = drape(F, [(-96,(.049,.866),(.088,.837),.004),(-60,(.056,.867),(.089,.839),.004),
              (0,(.064,.863),(.088,.823),.004),(25,(.083,.851),(.094,.830),.002),
              (48,(.072,.870),(.102,.823),.008),(70,(.063,.885),(.134,.808),.014),
              (90,(.061,.881),(.142,.777),.013),(110,(.063,.878),(.122,.748),.011),
              (135,(.062,.871),(.102,.733),.006),(178,(.060,.843),(.090,.745),.006),
              (216,(.061,.859),(.099,.759),.008),(251,(.060,.865),(.093,.815),.005)],
          folds=3, depth=.021, z=-.006, nu=44, per=5, hem=.003, sway=.025)
c, nn = v3(.040,.845,.079), unit(v3(.40,.28,1))
F.disc("clasp", "capelet", "Gold", c, nn, 0.022, 0.0080, ring="Gold")
for turn, ln in ((0, .030), (42, .026), (-42, .026)):
    small_leaf(F, c + nn * 0.0100 - v3(0, 0.012, 0), rot(nn, turn) @ v3(0, 1, 0), nn, ln, 0.0062)
G = F.cape("Cloak", width=(.071,.119,.140), wrap=(57,75,87,82), depth=(.035,.064,.088,.093),
           z=(-.041,-.045,-.020,-.038), hem=.305, top=.818, folds=5, fold=.012, wave=-.016, nu=25, shade=.35)
field_texture(F.picture("drawn/lion_leona.png"), F.picture("leona_lion.png"), "#5a2c1c", [(24, 0), (18, 80), (17, 120), (22, 190), (52, 245), (82, 280), (178, 280), (198, 240), (206, 200), (206, 125), (204, 108), (198, 88), (182, 62), (178, 0)], light=1.02)
lion_field(F, G)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.arm(s, "Skin", r=(.024,.020,.022,.017), wrinkles=0, tris=220, to=0.72, uv=0.004)
    short_sleeve(F, s, r=(.026,.029), to=0.80, roll=0.007)
    F.vambrace(s, r=(.031,.029,.024,.024), start=.50, end=0.88, crest=0.0, notch=0.0, trims=(("Glove", 0.0170, 0.0080), None), mat="Glove", count=20, rows=5)
    if s == 1:
        from parts_tome import loose_hand
        loose_hand(F,s,"Glove",scale=.72,curl=.55,tris=930)
    else:
        sword_glove(F,s)
# Three silver plates over the right shoulder, the upper one with a branch in relief.
low = F.shoulder_plate("lame", -1, [(0.0409, -0.0248), (0.0482, -0.0453), (0.0540, -0.0672)], (-108, 108), region="lame", center=(.007,.003,-.003), lean=(-.25,.97,.11), nv=4, trim=("Gold", "lbr", 0.0084, 0.0038))
mid = F.shoulder_plate("lame", -1, [(0.0423, 0.0029), (0.0518, -0.0190), (0.0584, -0.0423)], (-114, 114), region="lame", center=(.007,.003,-.003), lean=(-.25,.97,.11), nv=4, trim=("Gold", "lbr", 0.0088, 0.0039))
top = F.shoulder_plate("pauldron", -1, [(0.0007, 0.0394), (0.0307, 0.0343), (0.0511, 0.0161), (0.0613, -0.0146)], (-128, 128), closed=True, center=(.007,.003,-.003), lean=(-.25,.97,.11), trim=("Gold", "b", 0.0109, 0.0047), rivets=[(.10, .70, 0.0042), (.90, .70, 0.0042)])
for g, reg, v, us in ((top, "pauldron", 0.66, np.linspace(0.30, 0.70, 5)), (mid, "lame", 0.46, np.linspace(0.38, 0.62, 3)), (low, "lame", 0.46, np.linspace(0.40, 0.60, 3))):
    g = np.asarray(g[0] if isinstance(g, tuple) else g)
    n = surface_normals(g, F.j("uarm_r"))
    p = np.array([at(g, u, v) for u in us])
    m = np.array([at(n, u, v) for u in us])
    F.add("relief", reg, "Gold", *sweep(p + m * 0.0006, half_round(0.0040, 0.0030, 4), m), side="r")
    d = unit(np.gradient(p, axis=0))
    k = 1.0 if reg == "pauldron" else 0.74
    for i in range(len(us)):
        for q in (1, -1):
            small_leaf(F, p[i] + m[i] * 0.0014, rot(m[i], 46 * q) @ d[i], m[i], .020 * k, .005 * k, region=reg, name="relief", side="r")
    small_leaf(F, p[-1] + m[-1] * 0.0014, d[-1], m[-1], .020 * k, .005 * k, region=reg, name="relief", side="r")

for s in (1, -1):
    leg(F, s)

greatsword(F)
F.save()
