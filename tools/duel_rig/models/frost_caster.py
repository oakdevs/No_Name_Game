"""The Rime Acolyte: elf with white locks and a diamond on the brow, deep blue hood with a white border, white mantle with ice crystals, long robe, spell book."""
from parts import *
from parts_orc import Orc
from parts_body_frost_caster import skirt, leg, SECTIONS, sleeve, glove
from parts_robe import collar, gown_chains, panel
from parts_shroud import on_grid
from parts_tome import above_hand, open_tome
from head_frost_caster import build_head

ROBE0, ROBE1, ROBE_Z = (.066,.055), (.188,.144), -.007
SKELETON = {
    "hip": (.055,.574,.009), "knee": (.079,.351,.012), "ankle": (.086,.102,-.012),
    "shoulder": (.093,.790,-.004), "elbow": (.150,.675,-.024), "hand": (.207,.553,.004),
    "neck": (0,.930,-.005), "waist": .655,
    "skirt": {"follow": 1.0, "swing": 0.56},
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.160, "base": 0.060},
    "chains": gown_chains("robe", (-150, -90, -30, 30, 90, 150), 0.630, 0.104, ROBE0, ROBE1, z=ROBE_Z, joints=5, bulge=0.004),
}
F = Orc("frost_caster", SKELETON, {
    "Skin": painted("frost_caster_face.png", 0.60, 0.15, faces=4), "Hair": painted("frost_caster_hair.png", 0.55, 0.10),
    "Navy": matte("#1a2b82", 0.82, glow=0.03), "Sky": matte("#668bdc", 0.76, glow=0.02), "White": matte("#d3cad4", 0.80, glow=0.0), "Dark": matte("#0b1238", 0.90),
    "Ice": metal("#6aaef2", 0.16, 0.05, glow=0.12), "Pearl": metal("#f1f4fa", 0.24, 0.05, glow=0.12), "Silver": metal("#a9a6b2", 0.30, 0.40),
    "Boot": matte("#203399", 0.55), "Paper": matte("#f3ecec", 0.80),
})
UP = v3(0, 1, 0)

# ---------------------------------------------------------------- head
H = F.head(scale=.744)
build_head(F, H)

# ---------------------------------------------------------------- body
F.trunk([
    (.605,.076,.064,.060), (.628,.065,.058,.050), (.651,.058,.054,.044),
    (.678,.059,.056,.046), (.700,.064,.062,.051), (.723,.070,.075,.056),
    (.749,.077,.084,.061), (.767,.081,.083,.064), (.791,.085,.070,.066),
    (.817,.079,.056,.060), (.842,.061,.042,.051), (.865,.039,.032,.039)
], power=2.12)
F.cuirass(.630,.865,"Navy",rows=17,count=24)
F.trunk_plate("chest_white", .687,.786,-30,30,"White",off=.003,bulge=0,nu=9,nv=7,thick=.003)
for y,w,off in ((.654,.030,.007),(.687,.031,.006)):
    F.trunk_band("sash",y,0,360,"Sky",w,.006,off,28,closed=True)

# Long robe: a sky blue stripe and a white hem lie on it, peplum above.
def on_robe(G, v0, v1, mat, lift, name, nv=2, **k):
    """A band of other cloth on the skirt between two shares of its length."""
    n = surface_normals(G, (0, 0.40, ROBE_Z))
    u = np.linspace(0, 1, G.shape[1])
    Q = np.array([[at(G, a, v) + unit(at(n, a, v)) * lift for a in u] for v in np.linspace(v0, v1, nv)])
    F.cloth(name, "gown:robe", mat, Q, 0.005, 60, (0, 0.40, ROBE_Z), None, **k)
    return Q


def share(y):
    return np.interp(-1000*y, -np.array(SECTIONS)[:,0], np.linspace(0,1,len(SECTIONS)))

def hem_stone(c,n):
    # A closed, double-cut stone. The side facets remain visible when
    # the ribbon rolls away from the viewer.
    n = unit(n)
    y = unit(UP-n*(UP@n))
    x = np.cross(y,n)
    ring = np.array([y*.0265,x*.0215,-y*.0265,-x*.0215])
    front = c + ring + n*.003
    back = c + ring*.89 - n*.005
    P = []
    for i in range(4):
        P.extend([[front[i],front[i-1],c+n*.018],
                  [front[i],back[i],back[i-1]],
                  [front[i],back[i-1],front[i-1]],
                  [back[i],c-n*.012,back[i-1]]])
    P = np.array(P)
    P = facing(P,P-c)
    F.add("robe_gem","gown:robe","Pearl",P,corner_normals(P,5),ao=0.0)


for s in (1, -1):
    G = skirt(F,s)
    S = on_robe(G, share(0.2400), share(0.2170), "Sky", 0.0035, "robe_stripe")
    on_robe(G, share(0.1720), share(0.1580), "Sky", 0.0035, "robe_line")
    W = on_robe(G, share(0.1640), 1.004, "White", 0.0075, "robe_hem", 3)
    c, n = on_grid(S[:, :13], (0, 0.40, ROBE_Z), 0.001)(.114 * s, 0.2285)
    hem_stone(c,n)
    skirt(F,s,outer=True)
    # White ribbons that hang at the side.
    for a0, a1, y1, w in ((58, 66, 0.392, 0.0135), (118, 122, 0.400, 0.0135)):
        L, R = [], []
        for v in np.linspace(0, 1, 5):
            y, a = 0.636 + (y1 - 0.636) * v, D(a0 + (a1 - a0) * v)
            w0, front_z, back_z = [np.interp(y*1000,*np.array(SECTIONS)[::-1,[0,i]].T)*.001 for i in (1,2,3)]
            out = np.interp(y,[.39,.51,.55,.64],[.010,.008,.014,.009])
            rx, rz = w0+out, (front_z-back_z)/2+out
            p = v3(s*rx*math.sin(a),y,rz*math.cos(a)+(front_z+back_z)/2)
            t = unit(v3(s*rx*math.cos(a),0,-rz*math.sin(a)))
            L.append(p - t * w * (0.8 + 0.3 * v) + UP * (0.012 if v == 1 else 0)), R.append(p + t * w * (0.8 + 0.3 * v))
        panel(F, "ribbon", "gown:robe", "White", L, R, nu=3, nv=7, thick=0.006)
hem_stone(v3(0,.2285,-.141),v3(0,.1,-1))

front = [(.699,.075),(.657,.070),(.600,.074),(.540,.087),(.423,.104),(.282,.136)]
wide = [.033,.033,.037,.040,.048,.059]
Q = panel(F, "tabard", "gown:robe", "Sky", [(w, y, z) for w, (y, z) in zip(wide, front)], [(-w, y, z) for w, (y, z) in zip(wide, front)], bulge=0.004, trim=("White", "lbr", 0.0185, 0.0045), nu=7, nv=12, point=0.096)
on = on_grid(Q, off=0.001)
for y in (0.622, 0.499, 0.385, 0.289):
    c, n = on(0.0, y)
    F.gem("tabard_gem", "gown:robe", "Pearl", c, n, UP, 0.0190, 0.026, 0.0090, ao=0.0)
c, n = on(0.0, 0.6875)
F.add("tabard_top", "gown:robe", "Navy", *sweep(np.array([c + v3(-0.0225, 0, 0.0005), c + v3(0.0225, 0, 0.0005)]), bar(0.0230, 0.0040, 0.2), n))

# Collar with its yoke, mantle with an open front, stones and ice.
collar(F, [(.039,.041,.038,.902,.002),(.038,.040,.038,.870,.002),
           (.051,.049,.046,.846,0),(.070,.063,.059,.828,0),
           (.078,.073,.065,.794,0)],"White",None,slit=1.2,count=31)
HW, YS = (.052,.087,.118,.145,.162,.174), (.855,.846,.833,.811,.786,.752)
FRONT, BACK = (.072,.078,.084,.088,.091,.094), (.055,.066,.081,.099,.112,.116)
YF, YP, YB = (0.8000, 0.7950, .7890, 0.7830, 0.7770, 0.7700), (0.8300, 0.8190, 0.8000, .783, .760, .740), (0.8470, 0.8300, 0.7870, 0.740, .699, .656)
G = []
for v in np.linspace(0, 5, 11):
    x, ys, f, b, y0, yp, yb = (np.interp(v, range(6), q) for q in (HW, YS, FRONT, BACK, YF, YP, YB))
    a = np.radians(np.linspace(0, 360, 45))
    sn, cs = np.sin(a), np.cos(a)
    q = np.abs(sn) ** 0.95
    y = np.where(cs > 0, y0 + (yp-y0)*np.sin(np.minimum(q/.50,1)*np.pi/2)**2 + (ys-yp)*np.maximum((q-.50)*2,0)**1.5, yb + (ys - yb) * q)
    G.append(np.stack([x * np.sign(sn) * q, y, np.where(cs > 0, f, b) * np.sign(cs) * np.abs(cs) ** 0.95 - 0.004], -1))
G = np.array(G)
F.cloth("mantle", "chest", "White", G, 0.012, 60, (0, 0.72, 0), ("Sky", "b", 0.0210, 0.0055))
part = G[0][np.r_[34:44, 0:11]]
out = unit(part * [1, 0, 1] + [0, 0.045, 0.02])
F.add("mantle_line", "chest", "Sky", *sweep(part + out * 0.002 + v3(0, 0.001, 0), bar(0.0130, 0.0080, 0.3), out, crease=50))
F.add("hood_fold", "chest", "Navy", *sweep(part * [0.94, 1, 0.95] + v3(0, 0.0130, 0), bar(0.0180, 0.0100, 0.4), out, crease=60))
on = on_grid(G[:, np.r_[32:44, 0:13]], (0, 0.72, 0), 0.001)
for x in (.068,-.068):
    c, n = on(x, 0.7920)
    F.gem("mantle_gem", "chest", "Ice", c, n, UP, 0.0125, 0.0160, 0.0080, ao=0.0)
F.gem("brooch", "chest", "Ice", v3(0, .789,.084), v3(0, 0.15, 1), UP, 0.016, 0.020, 0.012, ao=0.0)
F.gem("chest_gem", "chest", "Ice", v3(0, .744,.086), v3(0, 0.05, 1), UP, 0.0150, 0.0205, 0.0120, setting="Silver", setting_w=0.0060, ao=0.0)


def crystal(foot, tip, w, high=0.60, turn=0.0):
    """Six-sided column of ice that widens to its shoulder and ends in a point."""
    foot, tip = v3(*foot), v3(*tip)
    foot, tip = (q * [.88,1,.93] for q in (foot,tip))
    d = unit(tip - foot)
    x = unit(np.cross(d, v3(0, 0, 1)))
    z = np.cross(x, d)
    q = np.linspace(0, 2 * np.pi, 6, endpoint=False) + turn
    R = np.array([foot + d * np.linalg.norm(tip - foot) * t + (x * np.cos(q)[:, None] + z * np.sin(q)[:, None]) * w * k for t, k in ((0, 0.55), (high, 1.0), (1, 0.03))])
    P = facing(grid_tris(R, wrap_u=True), grid_tris(R - (foot + tip) / 2, wrap_u=True))
    F.add("shoulder_ice", "chest", "Ice", P, corner_normals(P, 8), ao=0.15)


crystal((0.0580, 0.8060, 0.0560), (0.0700, 0.8760, 0.0460), 0.0180, 0.56, 0.3)
crystal((0.0800, 0.8180, 0.0310), (0.1190, 0.9170, 0.0210), 0.0235, 0.66, 0.1)
crystal((0.1100, 0.8240, 0.0020), (0.1480, 0.8830, 0.0070), 0.0145, 0.50, 0.2)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    sleeve(F,s)
    glove(F,s)

# ---------------------------------------------------------------- legs
for s in (1,-1):
    leg(F,s)

# ---------------------------------------------------------------- book
FRAME = [([(0.14, -0.40), (0.88, -0.40)], 0.010), ([(0.88, -0.40), (0.88, 0.40)], 0.010), ([(0.88, 0.40), (0.14, 0.40)], 0.010), ([(0.14, 0.40), (0.14, -0.40)], 0.010)]
B = above_hand(F, 0.086, 0.036)
open_tome(F, B, page=(0.096, 0.150), rise=24, cover="White", metal_="Sky", emblem=FRAME, ink="Sky", corner=0.024)
c, X_, Y_, Z_ = B
r = D(24)
for s in (1, -1):  # the stone on each cover
    n = -(Y_ * math.cos(r) - X_ * s * math.sin(r))
    F.gem("cover_gem", "weapon", "Ice", c + X_ * s * (0.012 + 0.054 * math.cos(r)) + Y_ * 0.054 * math.sin(r) + n * 0.0005, n, Z_, 0.0220, 0.0340, 0.0070, setting="Silver", setting_w=0.0045, ao=0.0)
    for z in (0.060, -0.060):
        F.gem("cover_gem", "weapon", "Ice", c + X_ * s * (0.012 + 0.054 * math.cos(r)) + Y_ * 0.054 * math.sin(r) + Z_ * z + n * 0.0040, n, Z_, 0.0090, 0.0125, 0.0045, ao=0.0)
F.save()
