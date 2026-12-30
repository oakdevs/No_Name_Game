"""Faye, the archer: two big hair puffs under an orange band with a turquoise plume, golden crescent collar, teal tunic and cape, ochre tabard, bow and quiver."""
from parts import *
from parts_bow import arrow, bow, bow_table, quiver
from parts_finery import ball_mesh, buckle, strap
from parts_puffs import line_cape, plume
from parts_body_faye import coat, leg, glove_hand
from head_faye import head

LIMB = [(0.0, 0.0), (0.050, 0.000), (0.100, 0.014), (0.180, 0.032), (0.240, 0.029), (0.310, 0.000), (0.362, -0.040), (0.392, -0.074)]
SKELETON = {
    "hip": (0.055, 0.543, 0.021), "knee": (0.086, 0.360, 0.012), "ankle": (0.136, 0.102, -0.012),
    "shoulder": (0.101, 0.783, -0.009), "elbow": (0.152, 0.670, -0.028), "hand": (0.234, 0.520, 0.001),
    "neck": (0, 0.918, -0.026), "waist": 0.640,
    "weapon": bow_table(LIMB, -0.080),
    "cape": [(0.085, 0.810, -0.064), (0.144, 0.575, -0.084), (0.224, 0.218, -0.139)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.620, 0.071), (0, 0.50, 0.104), (0, 0.355, 0.106)])},
}
F = Fighter("faye", SKELETON, {
    "Skin": painted("faye_face.png", 0.60, 0.17, faces=4), "Hair": painted("faye_hair.png", 0.74, 0.07),
    "Teal": matte("#10626a", 0.72), "Lining": matte("#5c691a", 0.80), "Tabard": matte("#dc7f20", 0.62), "Trousers": matte("#432923", 0.78), "Leather": matte("#6e3c26", 0.56), "Boot": matte("#5e3728", 0.60),
    "Gold": GOLD, "Turquoise": matte("#1cb8b4", 0.36, glow=0.06), "Red": matte("#c4242a", 0.72), "Yellow": matte("#f0b02c", 0.72), "String": matte("#ecdcc0", 0.8),
})

# ---------------------------------------------------------------- head
head(F, F.head(scale=.744))

# ---------------------------------------------------------------- body
F.trunk([
    (.510,.090,.063,.065), (.560,.086,.066,.071), (.596,.073,.061,.058),
    (.630,.060,.056,.046), (.660,.058,.060,.044), (.688,.062,.061,.050),
    (.717,.069,.077,.057), (.746,.076,.088,.062), (.768,.081,.086,.065),
    (.800,.086,.066,.065), (.831,.077,.049,.059), (.846,.040,.032,.043)
], power=2.15)
F.cuirass(.567, .846, "Teal", rows=16, count=20)
for y in (0.7510, 0.7220):  # golden chevrons
    a = np.array([-32, -16, 0, 16, 32.0])
    p, n = F.T.on(y + 0.026 * np.abs(a) / 32, np.radians(a), 0.0014)
    F.add("chevron", "torso", "Gold", *sweep(p, half_round(0.0078, 0.0044, 5), n, crease=50))
p, n = F.T.on(np.linspace(0.775, 0.660, 6), np.zeros(6), 0.0004)
F.add("seam", "torso", "Teal", *sweep(p, half_round(0.0040, 0.0018, 4), n))
F.trunk_band("belt_upper", 0.6830, -180, 180, "Leather", 0.0140, 0.0050, 0.0030, 25, closed=True)
F.belt(0.640, w=0.033, off=.006, buckle=None)
c = F.T.on(np.array([0.640]), np.array([0.0]), 0.0185)[0][0]
F.disc("belt_disc", "torso", "Gold", c + v3(0, 0, 0.003), v3(0, 0, 1), 0.0235, 0.0075, ring="Gold")
F.add("belt_boss", "torso", "Gold", *dome(c + v3(0, 0, 0.0085), v3(0, 0, 1), 0.0170, 0.0060, 14, 3))
# Fold the standing collar down to the clasp.
a = np.linspace(-np.pi,np.pi,25)
v = np.linspace(0,1,4)[:,None]
front = np.maximum(np.cos(a),0)
V = front*(1-np.abs(np.sin(a)))
G = np.stack([(.039+.026*v)*np.sin(a), .892-.062*v-(.028-.012*v)*front**2-(.024-.016*v)*V,
              -.013+(.046+.022*v)*np.cos(a)+.016*front**2*(1-.5*v)],-1)
F.cloth("collar","capelet","Teal",G,.004,70,(0,.845,0),("Gold","t",.007,.003))
# The crescent: a ring that lies on the shoulders, broad and low in front, with a turquoise stone.
q = np.linspace(0, 2 * np.pi, 33)[:-1]
f = (1 + np.cos(q)) / 2
p = np.stack([0.0650 * np.sin(q), 0.868 - .026*f - .044*np.maximum(np.cos(q),0)**2, -.009 + np.where(np.cos(q) > 0, .082, .058) * np.cos(q)], -1)
out = unit(np.stack([np.sin(q), 0.34 + 0 * q, np.cos(q)], -1))
F.add("crescent_collar", "capelet", "Gold", *sweep(p, bar(0.0260, 0.0145, 0.42, 0.8), out, closed=True, scale=np.interp(f, [0, 0.4, 0.9, 1], [0.55, 0.80, 1.10, 1.12]), crease=40), ao=0.6)
c, n = p[0] + out[0] * 0.006, unit(v3(0, 0.45, 1))
F.disc("clasp", "capelet", "Gold", c, n, 0.0210, 0.0090, ring="Gold")
F.add("clasp_gem", "capelet", "Turquoise", *dome(c + n * 0.0085, n, 0.0140, 0.0080, 14, 3))
# Strap from the right shoulder to the left hip, with a diamond-shaped buckle.
a, y = np.interp(np.arange(13), [0,3,5,7,12], [-57,-32,-4,29,100]), np.linspace(0.805, 0.570, 13)
p, n = F.T.on(y, np.radians(a), 0.0062)
p[7:] += n[7:] * np.array([0.004, 0.009, 0.011, 0.010, 0.009, 0.010])[:, None]
p = np.vstack([p, (.107,.560,-.036), (.106,.559,-.050), (.091,.559,-.064)])
n = np.vstack([n, (.92,0,-.39), (.74,0,-.67), (.61,0,-.79)])
strap(F, p, n, 0.0220, 0.0052, "Leather", edge="Trousers")
i = 5
buckle(F, (p[i] + p[i + 1]) / 2 + n[i] * 0.005, n[i], unit(p[i + 1] - p[i - 1]), (0.0160, 0.0160), wire=0.0095, pin=False)
# Tunic skirt in two tiers with golden hems, the tabard over its opening.
for s in (1, -1):
    coat(F, s)
# Shallow camber and a pointed hem. The first joint sits under the buckle.
u = np.linspace(-1, 1, 9)
panel = []
for y, half, z, drop in [
        (.625,.031,.054,0), (.607,.034,.078,0), (.576,.038,.090,0),
        (.542,.043,.095,0), (.510,.047,.098,0), (.478,.050,.100,0),
        (.440,.054,.102,.009), (.410,.056,.101,.022), (.389,.058,.099,.041)]:
    panel.append(np.stack([u*half, y-drop*(1-abs(u)), z+.010-.009*u**2],-1))
# A central fold on the reverse seats the panel in the split between
# the skirts. Keep the turned gold edges and free point thin.
panel = np.array(panel)
fold_depth = np.array([0,.014,.024,.025,.025,.024,.023,.012,0])
thickness = .005 + fold_depth[:,None]*np.exp(-(u/.37)**2)
F.add("tabard","dyn:tabard0","Tabard",*sheet(panel,thickness,crease=60,center=(0,.5,0)))
normals = surface_normals(panel,(0,.5,0))
for path,inward,n,closed in edge_path(panel,normals,"lbr"):
    for direction in (1,-1):
        F.add("tabard_trim","dyn:tabard0","Gold",
              *rim(path-n*.0025,inward,direction*n,.014,.0085,.0022,closed,sink=0))
# Cape with an olive lining, the folds of a lowered hood at its top.
Q = np.array([[v3(math.sin(b) * w * .78 * (1 - 0.16 * abs(b / D(95)) ** 4), y - 0.004 - 0.048 * abs(b / D(95)) ** 4 - drop * math.cos(b / 2) ** 2, -.008 - math.cos(b) * d*.88) for b in np.linspace(D(-95), D(95), 15)] for y, w, d, drop in ((0.874, 0.082, 0.070, 0.000), (0.878, 0.106, 0.096, 0.010), (0.866, 0.128, 0.118, 0.030), (0.846, 0.130, 0.124, 0.054), (0.832, 0.122, 0.118, 0.066), (0.832, 0.108, 0.098, 0.060))])
F.plate("hood_down", "capelet", Q, "Teal", (0, 0.80, 0), 0.004)
# Curved rolls on the back of the hood.
a = np.linspace(-1.36,1.36,11)
out = np.stack([np.sin(a),0*a,-np.cos(a)],-1)
for h, drop, depth in [(.832,.105,.118), (.865,.065,.120)]:
    path = np.stack([.088*np.sin(a),h-drop*np.cos(a)**2-.050*np.sin(a)**4,-.008-depth*np.cos(a)],-1)
    F.add("hood_roll","capelet","Teal",*sweep(path,round_profile(8)*[.015,.009],
          out,scale=.06+.96*np.cos(a)))
# Keep a shallow cradle behind the case. The two flanking pleats
# fall behind it in profile, then open out into a rolled hem.
u, t = np.meshgrid(np.linspace(-1,1,27), np.linspace(0,1,10))
a = abs(u)
w = .091 + .148*t + .012*t*t
theta = u * np.radians(74)
ridge = np.cos(5*np.pi*u)
back = np.interp(t,[0,.15,.44,.56,.77,1],[.103,.093,.104,.149,.213,.254])
edge = .057 + .034*t
x = w*np.sin(theta)/np.sin(D(74)) - .037*u**13*t**2
z = -back + (back-edge)*a**3
z -= .107*np.exp(-((a-.69)/.19)**2)*np.interp(t,[0,.32,.45,.68,1],[0,.83,.95,.75,.31])
z -= .012*ridge*(.45+.55*t)*(1-a**6)
z -= .003*a**16*t**2
y = .810 - .620*t + t**3*(.016*a**2 - .010*np.cos(2.6*np.pi*u) + .021*np.exp(-(a/.23)**2))
G = np.stack([x,y,z],-1)
F.cloth_on_chain("cape","Teal",G,smoothstep(0,.35,t),.005,("Gold","b",.016,.005),
                 tone=1-.16*(1-ridge)*(.4+.6*t))
line_cape(F, G, "Lining")

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.arm(s, "Teal", r=(0.029, 0.028, 0.027, 0.021), wrinkles=0.0018, tris=380, to=0.60)
    dip = lambda ph, a=.013: a * np.sin(np.radians(ph))
    F.shoulder_plate("shoulder_cap", s, [(.001,.048), (.030,.039), (.053,.014), (.075,-.020)], (-128, 122), mat="Leather", closed=True, center=(.004,0,0), squash=.90, lean=(.26,.97,-.08), nu=15, dip=dip, trim=("Gold", "b", 0.0100, 0.0048), rivets=((0.24, 0.66, 0.0075), (0.74, 0.66, 0.0075)))
    F.vambrace(s, r=(.039,.036,.034,.035), start=.11, end=.765, crest=.004, notch=0,
               trims=(("Gold",.019,.007),("Gold",.019,.007)), mat="Teal", count=16, rows=4)
    glove_hand(F, s)
    leg(F, s)

# ---------------------------------------------------------------- quiver and bow
low, high = v3(0.048, 0.585, -0.144), v3(-0.083, 0.819, -0.158)


# Tie the quiver to the shoulder and the belt behind the cape.
for path in [
        [high+v3(0,-.033,.017),(-.074,.800,-.103),(-.072,.806,-.082),(-.068,.825,-.042)],
        [low+v3(0,.022,.019),(.055,.602,-.093),(.063,.628,-.079),(.055,.624,-.030)]]:
    F.add("quiver_loop","chest","Leather",*sweep(path,bar(.025,.007,.3),v3(0,1,0)))


def shafts(add, mouth, d):
    x = unit(np.cross(d, v3(0, 0, 1)))
    y = np.cross(d, x)
    for i, (u, v, h, m) in enumerate(((-.022, .008, .092, "Yellow"), (.004, .014, .116, "Red"), (.024, .002, .096, "Yellow"), (-.008, -.012, .108, "Turquoise"), (.013, -.014, .104, "Turquoise"))):
        o = mouth + x * u + y * v
        w = unit(d + x * u * 9 + y * v * 7)
        arrow(add, o + w * h, -w, x + y * 0.3 * i, h + 0.030, fletch=((m, 20), (m, 140), (m, 260)), size=(0.068, 0.0190), head=None, ring=None, back=-0.010, sides=4, shaft_=("Leather", 0.0042))


quiver(F, low, high, (0.0340, 0.0400), "Leather", squash=.76, bands=(0.02, 0.17, 0.84, 1.0), arrows=(shafts,), out=(-0.1, 0, -1), inside="Trousers")
bow(F, LIMB, w=(0.0150, 0.0150, 0.0085), d=(0.0145, 0.0140, 0.0080), grip_="Turquoise", rings="Turquoise", grip_y=(-0.052, 0.052), tips=None, string=(-0.080, 0.0017), steps=15, mat="Leather")
for s in (1, -1):
    F.add("bow_ball", "bow", "Gold", *ball_mesh(F.wp((0, 0.398 * s, -0.080)), 0.0165, 12, 8))
    d = unit(v3(0, 0.030 * s, -0.034))
    e = v3(0, 0.392 * s, -0.074) - d * 0.014
    F.add("bow_collar", "bow", "Gold", *sweep([F.wp(e - d * 0.006), F.wp(e + d * 0.006)], round_profile(10) * 0.0125, F.bones["weapon"][1][:, 0]))
plume(lambda n, m, P, N, **k: F.add("bow_" + n, "bow", m, P, N, **k), F.wp((0, 0.352, -0.040)), F.wp((0, 0.232, -0.012)), F.bones["weapon"][1][:, 0], 0.0165, ("Turquoise", "Turquoise"), steps=9, veins=3, quill=0.0022, ao=0.4)
F.save()
