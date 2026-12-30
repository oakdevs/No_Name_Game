"""Dune Duelist: lean swordsman of the desert with a moustache, cream turban with a jewelled band and feathers, teal scarf and cape, brown leather with golden straps, scimitar and round shield."""
from parts import *
from parts_cloth import diamond
from parts_props import *

UP = v3(0, 1, 0)
NECK = (0, 1.014, -0.012)
SKELETON = {
    "skirt": {"follow": 1.0},
    "hip": (0.080, 0.580, 0.000), "knee": (0.096, 0.335, 0.014), "ankle": (0.114, 0.116, -0.004),
    "shoulder": (0.154, 0.886, -0.006), "neck": NECK, "waist": 0.650,
    "elbow": (0.236, 0.706, -0.030), "hand": (0.256, 0.634, 0.118),
    "elbow_r": (-0.226, 0.726, -0.006), "hand_r": (-0.275, 0.553, 0.036),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.500, -0.110), "base": 0.100},
    "shield": {"hand": "l", "out": (0.12, 0, 1), "face": 0.080, "held": -0.010},
    "cape": [(0.120, 0.868, -0.095), (0.150, 0.640, -0.135), (0.205, 0.360, -0.150)],
    "chains": {"veil": ("head", 3, [(0, 1.050, -0.115), (0, 0.930, -0.150), (0, 0.815, -0.180)])},
}
F = Fighter("dune_duelist", SKELETON, {
    "Skin": painted("dune_duelist_face.png", 0.62, faces=4), "Hair": painted("dune_duelist_hair.png", 0.52, 0.05),
    "Cream": matte("#dcc4a2", 0.84), "Leather": matte("#5c3528", 0.60), "Boot": matte("#5a3427", 0.56), "Sole": matte("#6e4433", 0.70),
    "Teal": matte("#0f6472", 0.78), "Gem": metal("#0c8f98", 0.12, 0.25, glow=0.18), "Gold": GOLD, "Bronze": matte("#8f5c1c", 0.5), "Steel": metal("#c9c7d2", 0.24), "Field": matte("#0f6f7e", 0.55),
})
# ---------------------------------------------------------------- head
from head_dune_duelist import build_head
build_head(F, F.head(scale=.94))

# ---------------------------------------------------------------- trunk
F.trunk([(.55,.116,.103,.112),(.625,.099,.101,.096),
         (.693,.088,.100,.076),(.733,.095,.109,.085),
         (.793,.122,.124,.104),(.836,.138,.122,.106),
         (.882,.146,.104,.096),(.91,.12,.081,.078),(.938,.065,.066,.065)],power=2.15)
F.cuirass(.607,.931,"Leather",rows=12,count=26)

def line(name, points, w, h, off, count=11):
    """Golden strap over the chest along (x, height) points."""
    q = even(np.array([(b, c, 0) for b, c in points], float), np.linspace(0, 1, count))
    t = np.radians(np.linspace(-89, 89, 179))
    ang = np.array([np.interp(o[0], F.T.at(np.full(179, o[1]), t)[:, 0], t) for o in q])
    P, n = F.T.on(q[:, 1], ang, off)
    F.add(name, "torso", "Gold", *sweep(P, bar(w, h, 0.3), n, crease=42))
    return P, n


def front(x, y, off=0.0):
    t = np.radians(np.linspace(-89, 89, 179))
    P, n = F.T.on(np.array([y]), np.array([np.interp(x, F.T.at(np.full(179, y), t)[:, 0], t)]), off)
    return P[0], n[0]


for s in (1, -1):
    # Continue the harness across the shoulder under the scarf.
    path=np.array([(s*x,y,z) for x,y,z in [
        (.086,.84,.102),(.106,.864,.096),(.13,.885,.09),
        (.163,.902,.079),(.193,.908,.054),(.208,.903,.016),
        (.205,.898,-.027),(.169,.89,-.066),(.144,.868,-.078)]])
    F.add("yoke","chest","Gold",*sweep(path,bar(.019,.008,.3),
          unit(path-v3(s*.15,.842,0))))
    line("strap", [(s*.098,.858),(s*.087,.842),(s*.065,.801),(s*.048,.765),(s*.038,.724)], .017,.007,.004)
    line("strap", [(s*.018,.80),(s*.043,.801),(s*.065,.801)], .016,.007,.003,count=6)
    line("strap", [(s*.065,.801),(s*.087,.784),(s*.101,.764)], .013,.006,.002,count=7)
    c, n = front(.109*s,.819,.005)
    diamond(F, "chest_stud", "torso", "Gold", c, n, v3(0, 1, 0), 0.0150, 0.0200, 0.009)
c, n = front(0, 0.808, 0.011)
F.gem("chest_gem", "torso", "Gem", c, n, v3(0, 1, 0), 0.0240, 0.0290, 0.014, setting="Gold", setting_w=0.0090)
# Belt: leather between two golden lines that dip in front.
dip = lambda y,d: lambda q: y-d*np.clip(1-np.abs(q)/62,0,1)
F.trunk_band("belt", dip(.691,.024), -180,180,"Leather",.076,.008,.006,40,closed=True)
F.trunk_band("belt_line",dip(.729,.008),-180,180,"Gold",.016,.008,.012,40,closed=True)
F.trunk_band("belt_line",dip(.663,.047),-180,180,"Gold",.017,.009,.019,48,closed=True)
for q,w,h in ((0,.024,.031),(34,.013,.016),(-34,.013,.016)):
    c,n=(z[0] for z in F.T.on(np.array([dip(.693,.021)(q)]),np.radians([float(q)]),.014))
    if q:
        diamond(F, "belt_stud", "torso", "Gold", c, n, v3(0, 1, 0), w, h, 0.009)
    else:
        F.gem("belt_gem", "torso", "Gem", c, n, v3(0, 1, 0), w * 0.86, h * 0.9, 0.014, setting="Gold", setting_w=0.0085)

# ---------------------------------------------------------------- skirt
from parts_body_dune_duelist import coat, breeches, mantle, gathered_sleeve, shoe
coat(F)

stand_collar(F,.88,1.002,(.089,.102),(.070,.074),-.007,open_=3,open_top=12,
             mat="Cream",trim=None,notch=.016,thick=.007)
mantle(F)
F.gem("collar_gem","chest","Gem",v3(0,.946,.084),v3(0,.34,1),UP,.018,.023,.012,setting="Gold",setting_w=.0075)
from parts_body_dune_duelist import cloak
cloak(F)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    gathered_sleeve(F,s)
    frame=dict(lean=(-.15,.989,0),center=(.025,0,0),mat="Leather")
    F.shoulder_plate("lame",s,[(.048,-.004),(.059,-.034),(.067,-.071)],(-98,79),
        region="lame",nv=5,dip=lambda ph:-.007*np.cos(np.radians(3*ph))+.012*np.maximum(ph/79,0)**4,nu=19,
        trim=("Gold","b",.016,.006),**frame)
    F.shoulder_plate("pauldron",s,[(.001,.025),(.038,.017),(.062,-.002),(.075,-.029)],
        (-104,85),closed=True,dip=lambda ph:.015*np.cos(np.radians(2*ph))-.004+.013*np.maximum(ph/85,0)**4,
        nu=19,trim=("Gold","b",.017,.007),**frame)
    V = F.vambrace(s, r=(0.057, 0.048, 0.038, 0.039), start=0.16, end=0.80, crest=0.0, notch=0.0, mat="Leather", trims=(("Gold", 0.0215, 0.0080), ("Gold", 0.0185, 0.0080)), rows=5,count=16)
    el, wr, fa, out_, side = F.forearm_frame(s)
    L = np.linalg.norm(wr - el)
    ring_ = np.concatenate([V, V[:, :1]], 1)

    def spot(deg, k):
        p_ = at(ring_, (deg % 360) / 360, k)
        return p_, unit(p_ - el - fa * ((p_ - el) @ fa))
    p_, n_ = spot(0, 0.40)
    diamond(F, "arm_stud", "farm", "Gold", p_ + n_ * 0.001, n_, fa, 0.0210, 0.0265, 0.012, side=t)
    for k in (54, -54):
        pts = [spot(k, x) for x in np.linspace(0.05, 0.95, 6)]
        F.add("arm_line", "farm", "Gold", *sweep(np.array([x + n * 0.002 for x, n in pts]), bar(0.0085, 0.0055, 0.3), np.array([n for _, n in pts]), crease=42), side=t)
    F.fist(s, "Skin", 1.08, uv=0.004)

# ---------------------------------------------------------------- legs
for s in (1,-1):
    breeches(F,s)
    t = TAG[s]
    shoe(F,s)
    F.boot_cuff(s, 0.212, 0.086, 0.0560, 0.0330, thick=0.007, mat="Boot", count=22)
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    # The shaft is vertical about its midpoint, even on an angled shin.
    mid = an + (kn - an) * (.149 - an[1]) / (kn[1] - an[1])
    def axis(y):
        return mid + UP * (y - mid[1])
    b = np.linspace(0, 2 * np.pi, 16, endpoint=False)
    o = np.stack([np.sin(b), 0 * b, np.cos(b)], -1)
    for y, r, w, sink in ((0.204, 0.0600, 0.0220, -0.011), (0.105, 0.0430, 0.0170, -0.027)):
        rise=np.clip(np.cos(b),0,1)**3
        if y<.15:
            rise=np.abs(np.cos(b)+.28)/1.28
        band=axis(y)+o*(r-.004*sink*rise/.011)[:,None]-UP*(sink*rise)[:,None]
        F.add("boot_band", "shin", "Gold", *sweep(band, bar(w, 0.0080, 0.3), o, closed=True, crease=45), side=t)
        f = unit(v3(0.10 * s, 0.05, 1))
        diamond(F, "boot_stud", "shin", "Gold", band[0] + f*.003, f, UP, 0.0195, 0.0260, 0.013, side=t)

# ---------------------------------------------------------------- scimitar
F.grip(-0.052, 0.034, 0.0150)
F.lathe("collar", "Gold", [(0.0150, 0.028), (0.0190, 0.030), (0.0190, 0.038), (0.0150, 0.042)], 12)
F.guard(0.088, top=(0.074, 0.056, 0.046, 0.072), low=(0.032, 0.036, 0.030, 0.052), deep=(0.0180, 0.0135, 0.0070), gem="Gem", gem_y=0.054, gem_size=(0.0145, 0.0190))
curved_blade(F, [(0.055, -0.022), (0.130, -0.014), (0.230, -0.012), (0.320, -0.024), (0.410, -0.058), (0.480, -0.108), (0.540, -0.168)], [0.044, 0.039, 0.060, 0.064, 0.056, 0.036, 0.0006], thick=0.0085, bevel=0.50, steps=19)
F.lathe("pommel_neck", "Gold", [(0.0140, -0.064), (0.0185, -0.062), (0.0185, -0.054), (0.0150, -0.050)], 12)
wx, wy = F.bones["weapon"][1][:, 0], F.bones["weapon"][1][:, 1]
turned_piece(F, "pommel", "weapon", "Gold", [(0.0005, -0.0130), (0.0220, -0.0130), (0.0255, 0.0), (0.0220, 0.0130), (0.0005, 0.0130)], F.wp((0, -0.088, 0)), wx, 18)
for k in (1, -1):
    F.gem("pommel_gem", "weapon", "Gem", F.wp((0.0125 * k, -0.088, 0)), wx * k, wy, 0.0100, 0.0125, 0.0070)

# ---------------------------------------------------------------- shield
R, OUT, BULGE = 0.168, 0.080, 0.026
F.round_shield(R, OUT, BULGE, "Field", ("Gold", 0.0290, 0.0095), ring=("Gold", 0.078, 0.0085), boss=None, back="Leather")
S = F.bones["shield"][1]
flat = lambda x, y, up=0.0: F.sp((x, y, OUT + BULGE * (1 - (x * x + y * y) / R ** 2) + up))
F.gem("shield_boss", "shield", "Gold", flat(0, 0, 0.001), S[:, 2], S[:, 1], 0.0400, 0.0450, 0.0220)
for g in (0, 90, 180, 270):
    d = S[:, 1] * math.cos(D(g)) + S[:, 0] * math.sin(D(g))
    F.gem("shield_spike", "shield", "Gold", flat(math.sin(D(g)) * 0.133, math.cos(D(g)) * 0.133, 0.002), S[:, 2], d, 0.0200, 0.0350, 0.0130)
F.save()
