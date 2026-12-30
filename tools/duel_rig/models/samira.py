"""Samira, the sun dancer: plum curls with a tail of tied tufts, golden suns, a halter top and skirt panels with golden scrolls, sabre."""
from parts import *
from parts_body_samira import leg, sleeve, sabre_hand
from parts_dancer import RIDGE, bare_arm, coins, halter, print_on, printed_cloth, sabre, sun
from parts_magic import open_hand
from parts_robe import collar, gown_chains, panel
from parts_witch import chain_of

SKELETON = {
    "hip": (0.057, 0.563, -0.006), "knee": (0.083, 0.334, -0.017), "ankle": (0.110, 0.102, -0.027),
    "shoulder": (0.084, 0.805, -0.008), "elbow": (0.148, 0.662, -0.018), "hand": (0.232, 0.537, 0.000),
    "neck": (0, 0.902, -0.009), "waist": 0.640,
    "skirt": {"follow": 1.0, "swing": 0.035},
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.500, "base": 0.110},
    "chains": {**gown_chains("skirt", (-150, -90, -30, 30, 90, 150), 0.600, 0.340, (0.066, 0.062), (0.141, 0.082), joints=3, bulge=0.006),
               "hairtail0": ("head", 7, [(0.000, 1.000, -0.128), (0.000, 0.800, -0.158), (0.000, 0.560, -0.174), (0.000, 0.380, -0.194)]),
               "hair1": ("head", 4, [(-0.085, 0.945, -0.030), (-0.105, 0.865, -0.030), (-0.100, 0.780, -0.020)]),
               "hair2": ("head", 4, [(0.080, 0.945, -0.040), (0.088, 0.880, -0.040), (0.080, 0.810, -0.040)])},
}
F = Fighter("samira", SKELETON, {
    "Skin": painted("samira_face.png", 0.60, 0.17, faces=4), "Hair": painted("samira_hair.png", 0.78, 0.10),
    "Cloth": painted("samira_cloth.png", 0.72, 0.06), "Pink": matte("#d62a60", 0.76, glow=0.05), "Inner": matte("#bb1552", 0.80, glow=0.05), "Dark": matte("#520528", 0.85),
    "Gold": GOLD, "Ruby": metal("#e3115c", 0.14, 0.2, glow=0.40), "Steel": metal("#cdc8d6", 0.28), "Leather": matte("#5b2f22", 0.60),
})

# ---------------------------------------------------------------- head
from head_samira import head

# The tail and its bands use absolute coordinates. Place the complete
# head together, then fit the hanging tail and its guide below the tie.
anchor = v3(0, .882, -.030)
H = F.head(scale=.80)
H.origin = anchor
head(F, H)


def place(p, tail=False):
    if tail:
        p = np.array(p, dtype=float)
        # Shorten below the first tie and bring the lower tufts over the back.
        drop = np.maximum(.945 - p[...,1], 0)
        p[...,1] += .105 * drop
        p[...,2] += np.interp(drop, [0,.17,.28,.39,.51,.61], [0,.004,.005,.010,.021,.036])
    return F.j("head") + .895 * (np.asarray(p) - anchor)


for part in F.M.parts:
    part["P"] = place(part["P"], part["region"] == "dyn:hairtail0").astype(np.float32)
for name, (parent, count, path) in SKELETON["chains"].items():
    if name.startswith("hair"):
        SKELETON["chains"][name] = (parent, count, place(path, name == "hairtail0").tolist())

# ---------------------------------------------------------------- body
MAGENTA = "#a60a43"
maps = printed_cloth(F.picture("drawn/cloth_samira.png"), F.picture("samira_cloth.png"), MAGENTA, {
    "top": (-0.095, 0.095, 0.655, 0.800, 24, 24, [[(-0.006, 0.655), (-0.030, 0.695), (-0.066, 0.700), (-0.084, 0.735), (-0.080, 0.765), (-0.054, 0.796), (-0.036, 0.794), (-0.010, 0.745), (-0.001, 0.700), (0.001, 0.700), (0.010, 0.745), (0.036, 0.794), (0.054, 0.796), (0.080, 0.765), (0.084, 0.735), (0.066, 0.700), (0.030, 0.695), (0.006, 0.655)]]),
    "panel": (-0.085, 0.085, 0.240, 0.600, 540, 24, [[(-0.0265, 0.575), (-0.0520, 0.334), (0.000, 0.2790), (0.0520, 0.334), (0.0265, 0.575)]]),
    "flap": (0.030, 0.170, 0.330, 0.560, 24, 420, [[(0.0600, 0.545), (0.0925, 0.3870), (0.160, 0.3730), (0.168, 0.392), (0.150, 0.420), (0.135, 0.470), (0.110, 0.510)]]),
}, middle=303, soles=986, metre=0.00115)
F.trunk([
    (.553,.074,.060,.066), (.590,.072,.059,.062), (.632,.059,.052,.049),
    (.673,.045,.044,.041), (.701,.046,.048,.044), (.731,.053,.058,.047),
    (.762,.061,.071,.051), (.783,.062,.062,.054), (.800,.060,.046,.052),
    (.818,.050,.034,.049), (.835,.032,.021,.041), (.855,.026,.016,.039)])
F.cuirass(.731,.833,"Skin",rows=5,count=16)
halter(F, front=((.831,.029),(.810,.040),(.780,.054),(.750,.066)),
       back=((.831,.030),(.806,.043),(.778,.055),(.750,.066)), rows=7,nu=13)
# Replace the two open halter edges with closed bindings on the shoulders.
F.M.parts[:] = [p for p in F.M.parts if p["name"] != "top_trim"]
for name in ("top","top_low"):
    print_on(F,name,lambda p: maps["top"](p*[1.32,1.18]-[0,.145]),where=lambda c:c[:,2]>.005)
G = collar(F, [(0.033, 0.033, 0.033, 0.871, 0.001), (0.034, 0.034, 0.034, 0.851, 0.000), (0.041, 0.041, 0.041, 0.826, -0.005)], "Cloth", trim=("Gold", 0.0085, 0.0046), slit=2.5, count=27, deep=0.013)
F.add("collar_foot", "chest", "Gold", *sweep(G[-1] + unit((G[-1] - G[-1].mean(0)) * [1, 0, 1]) * 0.0010, RIDGE * [0.0056, 0.0056], unit((G[-1] - G[-1].mean(0)) * [1, 0, 1])))
for s in (1, -1):  # a curl on each side of the opening
    m = lambda u, v: (lambda p: p + unit((p - G.mean((0, 1))) * [1, 0, 1]) * 0.0006)(at(G, u, v))
    us = [0.035, 0.075, 0.105, 0.085, 0.060]
    p = np.array([m(u if s > 0 else 1 - u, v) for u, v in zip(us, (0.62, 0.64, 0.40, 0.22, 0.36))])
    F.add("collar_curl", "chest", "Gold", *sweep(spline(p, np.linspace(0, 1, 9)), half_round(0.0042, 0.0026, 3), unit((p.mean(0) - G.mean((0, 1))) * [1, 0, 1])))
for x, y, w, h in ((0.0, 0.7920, 0.0074, 0.0115), (0.0210, 0.8010, 0.0055, 0.0080), (-0.0210, 0.8010, 0.0055, 0.0080)):
    a = np.linspace(-1.2, 1.2, 60)
    p, nn = F.T.on(np.full(60, y), a, 0.0048)
    i = int(np.abs(p[:, 0] - x).argmin())
    F.gem("ruby", "chest", "Ruby", p[i], nn[i], v3(0, 1, 0), w, h, 0.0060, setting="Gold", setting_w=0.0040)
# Belt: two bands, the sun, coins on a chain.
F.trunk_band("belt_ground", 0.6760, 0, 360, "Dark", 0.026, 0.0040, 0.005, 24, closed=True)
for y in (0.6890, 0.6630):
    F.trunk_band("belt", y, 0, 360, "Gold", 0.0098, 0.0075, 0.006, 26, closed=True)
c = F.T.on(np.array([0.6720]), np.array([0.0]), 0.017)[0][0]
sun(F, c, v3(0, 0, 1), v3(0, 1, 0), 0.021, [(30 * i, .047 if i % 3 == 0 else .041, .010, 0) for i in range(12)])
for s in (1, -1):
    q = np.radians(np.linspace(20, 165, 40)) * s
    y = 0.6440 - 0.005 * np.abs(np.sin(np.linspace(0, 3 * np.pi, 40)))
    p, nn = F.T.on(y, q, 0.016)
    chain_of(F, p, r=0.0050, region="torso")
    coins(F, p, nn, (0.10, 0.32, 0.72, 0.92), r=.0115, drop=.009)

# ---------------------------------------------------------------- skirt
for s in (1,-1):
    rows = []
    for h,w,front,rear,drop in [
        (643,57,54,51,0),(610,72,64,65,0),(567,87,69,78,0),
        (530,102,73,84,0),(504,110,75,85,4),(480,115,76,85,9),
        (462,119,77,85,15),(446,123,78,85,21),(435,127,79,86,26)]:
        q = np.radians(np.linspace(12,164,16))
        x,z = np.sin(q),np.cos(q)
        rise = np.maximum(-z,0)**5 * 1.88
        rows.append(.001*np.stack([s*w*x**.86, h+drop*(np.sign(z)*abs(z)**.76 - .15*x**2 + .08*z + rise),
                    np.where(z>0,front,rear)*np.sign(z)*abs(z)**.76],-1))
    rows = np.array(rows)
    F.cloth("skirt", "tasset", "Cloth", rows, 0.0055, 75, (0, 0.45, 0), ("Gold", "blr", 0.0110, 0.0046), side=TAG[s])
    nn = surface_normals(rows, (0, 0.45, 0))
    u = np.linspace(0.065, 0.935, 46)  # a fine wave above the hem
    p = np.array([at(rows, a, 0.885 + 0.016 * math.sin(i * 1.45)) for i, a in enumerate(u)])
    F.add("skirt_wave", "tasset", "Gold", *sweep(p, RIDGE * [0.0026, 0.0022], np.array([at(nn, a, 0.885) for a in u]), crease=80), side=TAG[s])
print_on(F, "skirt", lambda p: maps["flap"](p*[1.53,1]-[0,.035]), mirror=True)
for z, nm in ((1,"panel"),(-1,"panel_back")):
    ys = np.array([.644,.592,.526,.472,.404])
    xs = np.array([.018,.022,.025,.027,.032])
    zs = np.array([.057,.071,.078,.082,.085])
    if z<0:
        ys = np.array([.644,.592,.526,.456,.398])
        xs = np.array([.019,.026,.036,.042,.046])
        zs = np.array([.057,.078,.090,.094,.096])
    left, right = ([(x * k, y, w * z) for x, y, w in zip(xs, ys, zs)] for k in (1, -1))
    panel(F, nm, "gown:skirt", "Cloth", left, right, bulge=0.004, trim=("Gold", "blr", 0.0080, 0.0036), nu=9 if z > 0 else 5, nv=10 if z > 0 else 7, center=(0, 0.42, 0), point=.054 if z>0 else .052)
    print_on(F, nm, lambda p: maps["panel"](p*([1.88,1.14] if z>0 else [1.21,1.00])-[0,.099 if z>0 else .064]))

# ---------------------------------------------------------------- arms
for s in (1, -1):
    # The deltoid fills the armhole independently of the rotating humerus.
    a = np.arange(24)*np.pi/12
    def ring(x,y,r,d,lean):
        return .001*np.stack([s*(x-lean*np.cos(a)), y+r*np.cos(a), -7+d*np.sin(a)],-1)
    cap = np.array([ring(*v) for v in [(32,786,52,45,9),(51,788,49,42,10),
                                         (73,795,38,34,6),(89,798,31,30,2),
                                         (103,799,22,21,0),(110,799,12,12,0),(113,799,0,0,0)]])
    P = grid_tris(cap,wrap_u=True)
    P = P[np.linalg.norm(np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]),axis=1)>1e-10]
    P = facing(P,P-v3(.050*s,.79,-.007))
    F.add("deltoid","chest","Skin",P,corner_normals(P,85),np.full(P.shape[:2]+(2,),.004))
    rim = ring(54,788,51,45,10)
    F.add("armhole","chest","Gold",*sweep(rim,round_profile(6)*.0048,
          v3(s,0,0),closed=True,crease=80))
    bare_arm(F,s,r=(.025,.019,.021,.015),neck=(.080,.801,-.008),slope=(.012,.012),to=.82,tris=350)
    sleeve(F,s)
sabre_hand(F)
keep = F.bones["weapon"]
el, wr, fa = F.forearm_frame(1)[:3]
y = unit(v3(-0.75, 0.1, 0.65) - fa * (v3(-0.75, 0.1, 0.65) @ fa))
F.bones["weapon"] = (wr, np.stack([np.cross(y, fa), y, fa], 1))
open_hand(F, 1, "Skin", 0.76, tris=580, nails="Ruby")
F.bones["weapon"] = keep

# ---------------------------------------------------------------- legs
# A continuous lining behind the two openings, under the swinging flaps.
a = np.arange(20)*np.pi/10
F.tube("hip_lining","hips","Cloth",np.array([
    np.stack([w*np.sin(a), h+0*a, d*np.cos(a)],-1)
    for h,w,d in ((.60,.061,.048),(.567,.066,.048),(.535,.062,.039),
                  (.516,.048,.031),(.504,.024,.016),(.501,.002,.002))]))
for s in (1,-1):
    leg(F,s)

sabre(F)
F.save()
