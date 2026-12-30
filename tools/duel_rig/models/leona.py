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
    "cape": [(.083, .812, -.078), (.137, .573, -.099), (.148, .309, -.114)],
    "chains": {"hairbraid0": ("head", 4, [(0.070, 0.945, 0.005), (0.072, 0.880, 0.040), (0.072, 0.790, 0.090)])},
}
F = Fighter("leona", SKELETON, {
    "Skin": painted("leona_face.png", 0.60, 0.17, faces=4), "Hair": painted("leona_hair.png", 0.55, 0.08),
    "Green": matte("#124739", 0.72), "Cloak": matte("#fc9c19", 0.80, glow=0.05), "Lion": painted("leona_lion.png", 0.80, 0.05),
    "Steel": metal("#dae5fa", 0.30), "Gold": GOLD, "Shirt": matte("#fff1c9", 0.84), "Breeches": matte("#322333", 0.84),
    "Leather": matte("#5c3a30", 0.60), "Glove": matte("#34242a", 0.64), "Boot": matte("#46302e", 0.58), "Sole": matte("#5b3a31", 0.72),
})

# ---------------------------------------------------------------- head
from head_leona import build_head

build_head(F, F.head(scale=.611))
# A smooth cheek under directional light. Keep freckles, eyes and all four expressions.
face=next(p for p in F.M.parts if p['name']=='head')
x,y,z=np.moveaxis(face['P'],-1,0)
normal=face['N']
weight=np.clip((z-.001)/.024,0,1)*np.clip((.048-abs(x))/.017,0,1)
soft=unit(np.stack([x/.048,np.clip((y-.926)*7,-.44,.26),np.ones_like(x)],axis=-1))
face['N']=unit(normal+(soft-normal)*(.72*weight)[...,None])

# ---------------------------------------------------------------- body
F.trunk([
    (.510,.090,.063,.065), (.560,.086,.066,.071), (.596,.078,.060,.061),
    (.657,.068,.057,.054), (.694,.058,.052,.046), (.721,.061,.061,.047),
    (.747,.068,.074,.051), (.771,.078,.088,.057), (.790,.082,.091,.061),
    (.810,.086,.079,.062), (.836,.075,.051,.057), (.866,.040,.032,.043)
], power=2.15)
F.cuirass(.660, .866, "Green", rows=10, count=17)
HALF = ([.665,.692,.740,.790,.838], [48,46,46,45,48])
y = np.linspace(.838,.665,10)
Q = np.array([F.T.on(np.full(11, b), np.radians(np.linspace(-w, w, 11)), 0.0050)[0] for b, w in zip(y, np.interp(y, *HALF))])
F.plate("front", "torso", Q, "Green", (0, 0.70, 0), 0.005, trim=("Gold", "lr", 0.0085, 0.0044))
# Articulated courses and a raised gilt sprig down the centre.
for b in (.705,.739,.774,.808):
    a=np.linspace(-44,44,13)
    points,normals=F.T.on(b+.009*(a/44)**2,np.radians(a),.006)
    F.add("course","torso","Green",*sweep(points,half_round(.011,.0045,4),normals))
for b in np.linspace(.802, .689, 4):
    for a in (-34,34):
        p, n = F.T.on(np.array([b]), np.radians([float(a)]), 0.0050)
        F.add("stud", "torso", "Gold", *dome(p[0], n[0], 0.0050, 0.0040, 7, 2))
h=np.linspace(.699,.812,14)
p,n=F.T.on(h,np.zeros_like(h),.011)
F.add("stem","torso","Gold",*sweep(p,half_round(.0045,.002,3),n))
for s in (-1,1):
    for h in (.716,.743,.771,.793):
        p,n=F.T.on(np.array([h]),np.radians([s*2.]),.011)
        small_leaf(F,p[0],unit(v3(s*.81,.67,.10)),n[0],.027,.007,region="torso")
# Both edges follow the trunk at their own height, even on the waist curve.
for b in (.749,.701):
    q = np.radians(np.linspace(47,313,20))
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
    # Staggered, pointed steel lames on the outside of each thigh.
    for layer in range(3):
        # Roll the last third back toward the thigh, with a shallow
        # diagonal end that tucks inside the layer above it.
        a=np.linspace(0,1,11)
        g=[]
        for v in (0.,.48,1.):
            drop=layer*.037+.055*v
            curl=smoothstep(.58,1.,a)
            theta=np.radians(19+112*a-curl*(21+4*v))
            r=.063+.013*v-.004*layer
            x=.048+r*np.sin(theta)+.10*drop-(.022+.012*v)*curl
            y=.633-drop-.032*np.sin(a*np.pi)*(.3+.7*v)+(.027*v-.005)*curl
            z=(.093+.014*v-.006*layer)*np.cos(theta)-.011+.007*curl
            g.append(np.stack([s*x,y,z],-1))
        F.plate("hip_guard","tasset",np.array(g),"Steel" if layer==1 else "Green",
                (.054*s,.55,0),.005,trim=("Gold","lbr",.006,.003),side=TAG[s],back=True)

# The flat strap follows the trunk at both edges. The buckle sits on a
# solid leather backing that sinks into the strap even when the torso twists.
a=np.linspace(-np.pi,np.pi,37)
y=.661+.006*np.sin(a)
g=np.array([F.T.on(y+h,a,d)[0] for h,d in
            ((.015,.003),(.014,.0095),(.012,.011),(-.012,.011),(-.014,.0095),(-.015,.003))])
F.plate("sword_belt","torso",g,"Leather",(0,.66,0),.004,back=True,crease=36)
mount=v3(0,.661,.070)
nn=unit(v3(0,.22,1))
up=unit(v3(0,1,-.22))
rim=np.array([.024*up,v3(.026,0,0),-.024*up,v3(-.026,0,0),.024*up])
pad=np.array([mount+rim*scale+nn*d for scale,d in ((.85,-.014),(1.,-.002),(.93,.002))])
F.plate("buckle_base","torso",pad,"Leather",mount-.018*nn,.002,back=True,crease=28)
F.gem("buckle","torso","Green",mount+.002*nn,nn,up,.017,.016,.006,setting="Gold",setting_w=.005)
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
          folds=3, depth=.021, z=-.006, nu=31, per=4, hem=.003, sway=.025)
c, nn = v3(.040,.845,.079), unit(v3(.40,.28,1))
F.disc("clasp", "capelet", "Gold", c, nn, 0.022, 0.0080, ring="Gold")
for turn, ln in ((0, .030), (42, .026), (-42, .026)):
    small_leaf(F, c + nn * 0.0100 - v3(0, 0.012, 0), rot(nn, turn) @ v3(0, 1, 0), nn, ln, 0.0062)
G = F.cape("Cloak", width=(.071,.137,.148), wrap=(57,68,72,72), depth=(.035,.047,.055,.069),
           z=(-.041,-.054,-.048,-.051), hem=.305, top=.818, folds=5, fold=.012, wave=-.016, nu=25, nv=12, shade=.35)
field_texture(F.picture("drawn/lion_leona.png"), F.picture("leona_lion.png"), "#5a2c1c", [(24, 0), (18, 80), (17, 120), (22, 190), (52, 245), (82, 280), (178, 280), (198, 240), (206, 200), (206, 125), (204, 108), (198, 88), (182, 62), (178, 0)], light=1.02)
lion_field(F, G)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.arm(s, "Skin", r=(.024,.020,.022,.017), wrinkles=0, tris=220, to=0.72, uv=0.004)
    short_sleeve(F, s, r=(.026,.029), to=0.80, roll=0.007)
    F.vambrace(s, r=(.031,.029,.024,.024), start=.38, end=0.88, crest=0.0, notch=0.0, trims=(("Gold", 0.0110, 0.0050), ("Gold", 0.008, 0.004)), mat="Green", count=12, rows=4)
    if s == 1:
        from parts_tome import loose_hand
        loose_hand(F,s,"Glove",scale=.72,curl=.55,tris=610)
    else:
        sword_glove(F,s)
# Three silver plates over the right shoulder, the upper one with a branch in relief.
low = F.shoulder_plate("lame", -1, [(0.0409, -0.0248), (0.0482, -0.0453), (0.0540, -0.0672)], (-108, 108), region="lame", center=(.007,.003,-.003), lean=(-.25,.97,.11), nv=3, nu=13, trim=("Gold", "lbr", 0.0084, 0.0038))
mid = F.shoulder_plate("lame", -1, [(0.0423, 0.0029), (0.0518, -0.0190), (0.0584, -0.0423)], (-114, 114), region="lame", center=(.007,.003,-.003), lean=(-.25,.97,.11), nv=3, nu=13, trim=("Gold", "lbr", 0.0088, 0.0039))
top = F.shoulder_plate("pauldron", -1, [(0.0007, 0.0394), (0.0307, 0.0343), (0.0511, 0.0161), (0.0613, -0.0146)], (-128, 128), closed=True, nu=15, nv=5, center=(.007,.003,-.003), lean=(-.25,.97,.11), trim=("Gold", "b", 0.0109, 0.0047), rivets=[(.10, .70, 0.0042), (.90, .70, 0.0042)])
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
    a=np.linspace(-1,1,7)
    g=[]
    for h,c,r,z in ((.365,.078,.033,.054),(.329,.082,.040,.049),(.279,.087,.040,.040),(.222,.091,.034,.034),(.162,.095,.029,.030)):
        g.append(np.stack([s*(c+r*a), h-.024*a*a, z-.036*a*a],-1))
    F.plate("greave","shin",np.array(g),"Steel",(s*.09,.23,0),.005,
            trim=("Gold","ltr",.008,.003),side=TAG[s],back=True)
    path=np.array(g)[:,3,:]
    F.add("greave_ridge","shin","Gold",*sweep(path,half_round(.007,.004,4),np.tile(v3(0,0,1),(5,1))),side=TAG[s])
    F.gem("knee","shin","Green",v3(s*.081,.328,.051),unit(v3(0,.18,1)),v3(0,1,0),.017,.021,.006,setting="Gold",setting_w=.004,side=TAG[s])

# Leave the pommel clear of the hip plates in the block pose.
greatsword(F, pommel=-.202)
F.save()
