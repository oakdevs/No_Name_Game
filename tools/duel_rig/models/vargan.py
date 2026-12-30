"""Vargan: grey-skinned dragoon with ram's horns and a dark mane, black plate with gold, red plume on his left shoulder, winged helmet on the hip, winged lance."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_bald import FrontSkin
from parts_curls import Curls
from parts_man import man
from parts_poles import outline_blade
from parts_props import *
from parts_wings import emblem, ram_horn, tufts, wing

SKELETON = {
    "hip": (0.084, 0.550, -0.006), "knee": (0.102, 0.319, 0.017), "ankle": (0.128, 0.119, -0.022),
    "shoulder": (0.157, 0.779, -0.002), "neck": (0, 0.930, -0.029), "waist": 0.600,
    "elbow": (0.219, 0.637, -0.009), "hand": (0.279, 0.457, 0.034),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.820, "base": 0.500},
    "chains": {"tabard0": ("hips", 4, [(0, 0.560, 0.120), (0, 0.46, 0.140), (0, 0.360, 0.150)]),
               "tabard1": ("hips", 4, [(0, 0.560, -0.112), (0, 0.46, -0.136), (0, 0.360, -0.148)]),
               "helm0": ("hips", 2, [(0, 0.600, -0.130), (0, 0.500, -0.160)])},
}
F = Fighter("vargan", SKELETON, {
    "Skin": painted("vargan_face.png", 0.62, faces=4), "Hair": painted("vargan_hair.png", 0.50, 0.06),
    "Dark": metal("#4c3c47", 0.40, 0.35), "Gold": GOLD, "Steel": metal("#c9c2cc"), "Visor": metal("#75687a", 0.40, 0.40), "Black": matte("#17121a", 0.8),
    "Horn": matte("#a37a6c", 0.55), "HornLine": matte("#5d4038", 0.60), "Scale": metal("#b9afbc", 0.50, 0.12), "Shirt": matte("#3b303c", 0.80), "Glove": matte("#5b4d5a", 0.70), "Boot": matte("#574955", 0.55), "Sole": matte("#463a45", 0.70), "Wood": matte("#4a3d4a", 0.50),
})
# ---------------------------------------------------------------- head
from head_vargan import build_head
build_head(F, F.head())

# ---------------------------------------------------------------- trunk
from parts_body_vargan import lower, glove, sleeve, lance_hand

F.trunk([(.490,.128,.098,.089),(.555,.111,.104,.089),(.605,.102,.112,.084),
         (.655,.115,.129,.091),(.719,.138,.150,.108),(.752,.142,.146,.110),
         (.803,.132,.116,.098),(.843,.087,.077,.075)])
F.cuirass(.513,.841,"Dark",rows=12)

def on(a, y, off=0.0):
    return F.T.on(np.asarray(y, float), np.radians(np.asarray(a, float)), off)


F.trunk_band("breast_edge", lambda a: 0.664 + 0.010 * np.sin(np.clip(np.abs(a) / 52, 0, 1) * np.pi) - 0.028 * np.clip(1 - np.abs(a) / 24, 0, 1), -52, 52, "Gold", 0.0190, 0.0068, off=0.004, n=29)
for s in (1, -1):
    a, y = np.array([50, 56, 58, 52, 47]) * s, np.array([0.660, 0.690, 0.730, 0.770, 0.812])
    p, n = on(a, y, 0.004)
    F.add("breast_edge", "torso", "Gold", *sweep(p, bar(0.0165, 0.0068, 0.3), n, crease=42))
    for x0, x1 in ((22, 26),):
        p, n = on([x0 * s, x1 * s], [0.650, 0.606], 0.003)
        F.add("belly_line", "torso", "Gold", *sweep(p, bar(0.0095, 0.0050, 0.3), n, crease=42))
F.trunk_band("neck_edge", lambda a: np.where(np.abs(a) < 90, 0.782 + 0.058 * np.clip(np.abs(a) / 60, 0, 1), 0.840 - 0.024 * np.clip(1 - (180 - np.abs(a)) / 40, 0, 1)), -180, 180, "Gold", 0.0180, 0.0075, off=0.006, n=45, closed=True)
F.trunk_band("belt", lambda a: 0.609 - 0.048 * np.clip(1.6 - np.abs(a) / 20, 0, 1), -180, 180, "Gold", 0.0220, 0.0080, off=0.005, n=49, closed=True)
SHAPE = [(221, 419), (228, 407), (238, 398), (252, 393), (269, 392), (262, 402), (253, 425), (264, 415), (279, 407), (303, 405), (300, 424), (301, 447), (310, 424), (322, 404), (338, 388), (360, 370), (342, 373), (322, 380), (302, 387), (290, 387), (286, 380), (290, 370), (277, 367), (260, 371), (244, 380), (231, 396)]
emblem(F, lambda q: F.T.on((965 - q[:, 1]) * 0.0013, np.arcsin(np.clip((q[:, 0] - 298) * 0.00121 / 0.140, -1, 1)), 0.0025), SHAPE, thick=0.0062,size=.045)
# ---------------------------------------------------------------- collars
stand_collar(F, 0.796, 0.887, (0.084, 0.092), (0.072, 0.082), -0.002, open_=0.5, open_top=0.5, mat="Dark", trim=None)
q = np.radians(np.linspace(-62, 62, 13))
F.add("inner_edge", "chest", "Gold", *sweep(np.stack([0.0735 * np.sin(q), 0 * q + 0.878, 0.083 * np.cos(q) - 0.002], -1), bar(0.0150, 0.0070, 0.3), np.stack([np.sin(q), 0 * q, np.cos(q)], -1), crease=42))
F.add("inner_edge", "chest", "Gold", *sweep(np.array([(0, 0.882, 0.082), (0, 0.826, 0.089), (0, 0.798, 0.097)]), bar(0.0145, 0.0070, 0.3), (0, 0, 1), crease=42))
for y, z, r in ((0.855, 0.083, 0.0125), (0.811, 0.096, 0.0135)):
    F.add("collar_stud", "chest", "Gold", *dome(v3(0, y, z), (0, 0.1, 1), r, r * 0.9, 12, 3))
for s in (1, -1):
    F.add("collar_stud", "chest", "Gold", *dome(v3(0.034 * s, 0.828, 0.083), (0.45 * s, 0.1, 1), 0.0062, 0.0055, 8, 2))
stand_collar(F, 0.808, 0.921, (0.092, 0.092), (0.124, 0.119), -0.009, open_=48, open_top=38, mat="Dark", trim=("Gold", 0.0170, 0.0068), notch=0.044, back_up=-0.028)
stand_collar(F, 0.802, 0.886, (0.102, 0.098), (0.137, 0.116), -0.011, open_=58, open_top=56, mat="Dark", trim=("Gold", 0.0140, 0.0062), notch=0.030, back_up=-0.022, name="collar_low")

# ---------------------------------------------------------------- arms
from parts_body_vargan import right_armour
right_armour(F)
# The folds spread from the clasp across the crown to the back of the arm.
ways=[]
for path in [
    [(154,734,108),(141,791,101),(150,832,62),(166,846,-7),(171,818,-78),(174,739,-107)],
    [(167,733,113),(184,793,106),(211,833,52),(224,834,-19),(217,785,-89),(199,702,-103)],
    [(182,733,112),(225,780,100),(256,805,40),(262,798,-33),(245,747,-89),(223,686,-101)],
    [(197,730,106),(250,751,88),(281,765,27),(285,744,-43),(264,701,-78),(247,666,-83)]]:
    ways.append((np.array(path)*.001,.044,(.166,.722,0)))
tufts(F,"plume","pauldron",ways,steps=15,thick=.71,point=3.6,side="l")
boss=v3(.231,.724,.111)
bn=unit(v3(.83,0,.56))
turned_piece(F, "clasp", "pauldron", "Gold", [(0.0240, -0.012), (0.0255, 0.002), (0.0225, 0.0065), (0.0175, 0.0065), (0.0165, 0.0125), (0.0095, 0.0175), (0.0004, 0.0190)], boss, bn, 16, side="l")
# Raised ribs follow the outside of the drape, then fan apart.
for i,(tip,wide) in enumerate([((.312,.785,.012),.016),((.308,.735,.024),.015),((.284,.695,.044),.014)]):
    t=np.linspace(0,1,9)[:,None]
    mid=(boss+.008*bn+v3(.012,0,-.016))*(1-t)+t*tip+t*(1-t)*[.091,-.032,.053]
    normal=unit((mid-[.18,.724,-.012])*[1,0,1])
    across=unit(np.cross(normal,np.gradient(mid,axis=0)))
    span=wide*np.interp(t,[0,.3,.58,.82,1],[.48,.96,1,.71,.02])*across
    for side in (1,-1):
        ridge=mid+side*normal*(.012-.002*i)*(1-.65*t)
        P=grid_tris(np.stack([mid-span,ridge,mid+span],1))
        P=facing(P,np.broadcast_to(normal[4]*side,P.shape))
        F.add('wing','pauldron','Gold',P,corner_normals(P,28),side='l')
for s in (1, -1):
    sleeve(F,s)
    guard = F.vambrace(s,r=(.071,.060,.050,.054),start=.055,end=.736,crest=.041,notch=0,
               mat="Dark",trims=(("Gold",.023,.008),("Gold",.022,.008)),count=18)
    # Inlaid branch from the inside of the wrist to the elbow chevron.
    line = guard[[0,1,2,3,4], [5*s,5*s,6*s,6*s,6*s]]
    n = unit(line-guard.mean(axis=1))
    F.add("bracer_inlay","farm","Gold",*sweep(line+n*.002,bar(.016,.006,.25),n,crease=40),side=TAG[s])
lance_hand(F)
glove(F)
lower(F)

# ---------------------------------------------------------------- the helmet on his hip, its face to the back
# Folded leather hanger anchored through the back of the girdle.
loop = np.array([(0,.580,-.074),(0,.606,-.093),(0,.611,-.105),
                 (0,.603,-.120),(0,.580,-.126),(0,.554,-.115)])
F.add("hanger","hips","Boot",*sweep(loop,bar(.068,.020,.24),
      [(0,0,1),(0,.7,.7),(0,1,0),(0,.7,-.7),(0,0,-1),(0,0,-1)],crease=45))
O, lean = v3(0, 0.570, -0.134), rot((1, 0, 0), -5)
h = lambda x, y, z: O + lean @ v3(-x, y, -z) * 1.06
hd = lambda x, y, z: lean @ v3(-x, y, -z)
add_ = F.add


def hung(name, region, mat, P, N, uv=None, col=None, **k):
    """Everything on this chain hangs as one stiff piece."""
    if region == "dyn:helm0":
        k["share"] = np.full(np.shape(P)[:2], 0.35)
    add_(name, region, mat, P, N, uv, col, **k)


F.add = hung


def hang(name, mat, P, N, uv=None):
    F.add(name, "dyn:helm0", mat, P, N, uv)


shell = [(0.0400, -0.062), (0.0480, -0.040), (0.0500, -0.010), (0.0480, 0.012), (0.0400, 0.032), (0.0260, 0.046), (0.0140, 0.051)]
a = np.linspace(0, 2 * np.pi, 16, endpoint=False)
G = np.array([[h(r * math.sin(b), y, r * 1.02 * math.cos(b)) for b in a] for r, y in shell])
P = outward(grid_tris(G, wrap_u=True), h(0, -0.01, 0))
hang("helm", "Dark", P, corner_normals(P, 45))
az = np.linspace(-66, 66, 13)
low = -0.034 - 0.030 * np.clip(1 - np.abs(az) / 60, 0, 1)
up = 0.004 + 0.014 * np.cos(np.radians(az) * 1.2)
G = np.array([[h((0.0545 + 0.004 * math.exp(-(b / 12) ** 2)) * math.sin(D(b)), u + (l - u) * v, (0.0565 + 0.007 * math.exp(-(b / 14) ** 2)) * math.cos(D(b))) for b, u, l in zip(az, up, low)] for v in np.linspace(0, 1, 4)])
P, N = sheet(G, 0.004, crease=40, center=h(0, -0.01, 0), back=False)
hang("visor", "Visor", P, N)
edge = np.concatenate([G[0], G[1:-1, -1], G[-1, ::-1], G[1:-1, 0][::-1]])
hang("visor_edge", "Gold", *sweep(edge, bar(0.0130, 0.0075, 0.3), unit(edge - h(0, -0.01, 0)), closed=True, crease=50))
for b in (-34, -13, 13, 34):
    n = hd(math.sin(D(b)), 0, math.cos(D(b)))
    p = np.array([h(0.0592 * math.sin(D(b)), y, 0.0625 * math.cos(D(b))) for y in (0.002, -0.032 + 0.006 * (abs(b) > 20))])
    hang("slot", "Black", *sweep(p, bar(0.0068, 0.0040, 0.2), n, crease=30))
turned_piece(F, "helm_ring", "dyn:helm0", "Gold", [(0.0200, -0.010), (0.0270, -0.008), (0.0320, 0.010), (0.0260, 0.019)], h(0, 0.053, 0), hd(0, 1, 0), 14)
for s in (1, -1):
    p = h(0.0545 * s, -0.010, 0.020)
    hang("helm_boss", "Gold", *dome(p, hd(0.90 * s, 0, 0.45), 0.0175, 0.0135, 12, 3))
    wing(F, p + hd(0.002 * s, 0.006, 0), hd(0.35 * s, 0, 1), hd(0.42 * s, 1, 0), [(0.094, 0.0140, 0), (0.064, 0.0130, 24 * s), (0.044, 0.0120, 48 * s)], region="dyn:helm0", name="helm_wing", both=True)
# Broad swept crest. Each lock rolls from the ferrule toward the visor.
ways = []
for u in (-1,0,1):
    path=[h(u*.009,.054,0),h(u*.025,.085,-.018),
          h(.012+u*.043,.111-.015*u*u,.009),h(.028+u*.043,.103-.017*u,.046),
          h(.046+u*.037,.080-.017*u,.069),h(.041+u*.030,.041-.018*u,.063)]
    ways.append((path,.038,tuple(h(0,.063,.016))))
tufts(F,"helm_plume","dyn:helm0",ways,steps=15,thick=.77,point=3.4)
F.add = add_

# ---------------------------------------------------------------- winged lance
F.lathe("shaft", "Wood", [(0.0165, y) for y in np.linspace(-0.360, 0.560, 5)], 12)
for y, w in ((0.553, 0.012), (0.477, 0.013), (0.402, 0.013)):
    F.lathe("shaft_ring", "Gold", [(0.0165, y - w), (0.0245, y - w * 0.92), (0.0245, y + w * 0.92), (0.0165, y + w)], 12, crease=35)
F.lathe("butt", "Gold", [(0.0004, -0.500), (0.0250, -0.388), (0.0300, -0.380), (0.0300, -0.366), (0.0165, -0.358)], 10, crease=30)
edge = [(0.820, 0.0), (0.765, 0.0120), (0.710, 0.0245), (0.668, 0.0350), (0.638, 0.0440), (0.604, 0.0270), (0.560, 0.0200)]
line = [(0.790, 0.0), (0.750, 0.0050), (0.705, 0.0105), (0.665, 0.0150), (0.640, 0.0180), (0.604, 0.0130), (0.560, 0.0100)]
outline_blade(F, "blade", edge, line, [(y, 0.0) for y, _ in line], ("Steel", "Steel"), (0.0110, 0.0170))
wx, wy, wz = (F.bones["weapon"][1][:, i] for i in range(3))
for s in (1, -1):
    wing(F, F.wp((0, 0.490, 0.018 * s)), wx, wy * 0.8 + wz * s * 0.50, [(0.084, 0.0165, 0), (0.066, 0.0150, -20 * s), (0.048, 0.0130, -40 * s)], region="weapon", name="lance_wing", both=True, thick=0.0060)
F.save()
