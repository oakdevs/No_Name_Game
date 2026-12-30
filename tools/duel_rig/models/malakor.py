"""Malakor, the dark mage: tall pointed hood, face as dark as night with glowing eyes, white beard in the wind, hands of bone, open book."""
from parts import *
from parts_bones import bone_hand
from parts_finery import buckle
from parts_orc import Orc
from parts_robe import gown_chains
from parts_body_malakor import mantle, coat, sleeves, legs
from parts_tome import above_hand, open_tome

SKELETON = {
    "hip": (0.072, 0.500, 0.000), "knee": (0.108, 0.295, 0.010), "ankle": (0.121, 0.095, -0.017),
    "shoulder": (0.122, 0.752, -0.014), "elbow": (0.178, 0.625, -0.018), "hand": (0.237, 0.514, 0.021),
    "neck": (0, 0.814, -0.055), "waist": 0.590,
    "skirt": {"follow": 1.0, "swing": 0.07},
    # The book floats over the open right hand: the palm looks along +Y, the fingers point along +Z.
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.150, "base": 0.060},
    "chains": {**gown_chains("coat", (-150, -90, -30, 30, 90, 150), 0.560, 0.185, (0.092, 0.088), (0.215, 0.165), joints=4, bulge=0.004),
               "hairbeard0": ("head", 3, [(-0.005, 0.796, 0.078), (-0.050, 0.765, 0.098), (-0.092, 0.742, 0.106)])},
}
F = Orc("malakor", SKELETON, {
    "Skin": painted("malakor_face.png", 0.55, 0.26, faces=4), "Hair": painted("malakor_hair.png", 0.60, 0.10),
    "Purple": matte("#311549", 0.80, glow=0.04), "Violet": matte("#8c22b8", 0.55, glow=0.08), "Dark": matte("#1b0f29", 0.86), "Belt": matte("#43294a", 0.60),
    "Silver": metal("#cbb8cb", 0.36, 0.55), "Boot": matte("#432c49", 0.56), "Band": matte("#927496", 0.60), "Bone": matte("#dccbd6", 0.58),
    "Orb": metal("#8a35ff", 0.10, 0.1, glow=0.70), "Paper": matte("#f0dfcf", 0.80),
})
UP = v3(0, 1, 0)

# ---------------------------------------------------------------- head
from head_malakor import build_head
build_head(F, F.head(scale=0.88))


# The belt settles lower in front, under the breastbone.
F.trunk([(0.475,.102,.090,.095),(.54,.089,.089,.081),(.59,.084,.086,.078),
         (.625,.093,.093,.082),(.69,.112,.099,.091),(.735,.118,.084,.097),
         (.766,.096,.060,.089),(.803,.055,.025,.075),(.844,.043,.016,.073)])
F.cuirass(.524,.839,"Purple",rows=14,count=28)
for s in (-1,1):
    y=np.linspace(.705,.578,7)
    p,n=F.T.on(y,np.full_like(y,s*.49),.002)
    F.add("strip","torso","Violet",*sweep(p,bar(.012,.004),n),col=.46)
def chevron(on, y, half, drop, region, w=0.0125):
    q = [on(x, y - drop * (1 - abs(x) / half)) for x in np.linspace(-half, half, 9)]
    F.add("chevron", region, "Silver", *sweep(np.array([a for a, _ in q]), bar(w, 0.0060, 0.22), np.array([b for _, b in q]), crease=30))


chest = lambda x, h: (lambda q: (q[0][0], q[1][0]))(F.T.on(np.array([h]), np.array([math.asin(x / 0.100)]), 0.0010))

for y in (.674,.637):
    chevron(chest,y,.040,.026,"torso")
for y,w,m,off in [(.563,.048,"Belt",.007),(.584,.007,"Band",.014),(.542,.007,"Band",.014)]:
    F.trunk_band("belt",y,0,360,m,w,.005,off,28,closed=True)
    belt=F.M.parts[-1]
    belt["P"][...,1]+=.012*np.sin(np.arctan2(belt["P"][...,0],belt["P"][...,2]))**2
    if m=="Band":belt["col"]=np.ones_like(belt["P"])*.46
buckle(F,v3(0,.562,.109),v3(0,0,1),(1,0,0),(.026,.029),"Silver",wire=.012)
coat(F,chevron)
mantle(F)
c, n = v3(0,.716,.103), unit(v3(0,.22,1))
F.gem("brooch","capelet","Dark",c,n,UP,.033,.030,.009,"Silver",.013)
frame = F.M.parts[-1]
frame["col"] = np.ones_like(frame["P"])*np.clip(.74+frame["N"][...,1:2]*1.4-frame["N"][...,0:1]*.75,.24,1.9)
P,N = dome(c+n*.005,n,.015,.015,16,6)
# Colour the convex stone across its surface. The luminous core sits under the glaze.
F.add("brooch_orb","capelet","Orb",P,N)
P,N = dome(c+n*.005,n,.0167,.018,20,8)
l = np.clip(.52+33*(P[...,1:2]-.716)-9*P[...,0:1],0,1)
tone = (.07+1.24*l)*[.56,.055,1.55] + np.maximum(0,l-.61)*[.68,.29,0]
F.add("orb_glaze","capelet","Paper",P,N,col=tone,ao=.06)
F.add("glint","capelet","Paper",*dome(c+n*.022+v3(-.005,.004,0),n,.004,.0025,10,2),col=1.6)


sleeves(F)
bone_hand(F, -1, "open", scale=1.08)
bone_hand(F, 1, "loose", scale=1.30)
# Fan the relaxed fingertips and curl their final joints towards the palm.
for piece in F.M.parts:
    if piece["name"] == "bone_hand" and piece["extra"]["side"] == "l":
        P = piece["P"]
        curl = np.clip((.450-P[...,1])/.075,0,1)
        P[...,2] += .024*curl**2
        P[...,0] -= .011*curl**2
        piece["N"] = corner_normals(P,75)
legs(F)

# ---------------------------------------------------------------- book
open_tome(F, above_hand(F, 0.092, 0.040), page=(0.092, 0.150), rise=20, cover="Purple", metal_="Silver", emblem=[([(0.18, 0.0), (0.52, 0.34)], 0.020), ([(0.86, 0.0), (0.52, 0.34)], 0.020), ([(0.18, 0.0), (0.52, -0.34)], 0.020), ([(0.86, 0.0), (0.52, -0.34)], 0.020), ([(0.52, -0.15), (0.52, 0.17)], 0.036)])
F.save()
