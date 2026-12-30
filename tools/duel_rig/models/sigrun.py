"""Sigrun, the frost lancer: high violet ponytail with pale lightning in a silver ring, lamellar armour laced at the sides, white fur, blue scarf and cape, spear of ice."""
from hair_paint import clumps
from parts_body_sigrun import leg, coat, gauntlet
from parts import *
from parts_finery import buckle
from parts_frost import arm_plates, ice_head, lacing, lames, snowflake
from parts_poles import pole

SCALE, NECK = 0.725, v3(0, 0.894, -0.012)
AT = lambda x, y, z: tuple(NECK + SCALE * (v3(x, y, z) - v3(0, 0.801, -0.042)))  # the head's space in the model's
SKELETON = {
    "hip": (0.057, 0.551, 0.008), "knee": (0.082, 0.349, 0.012), "ankle": (0.100, 0.102, -0.012),
    "shoulder": (0.095, 0.784, -0.005), "elbow": (0.155, 0.656, -0.023), "hand": (0.220, 0.502, 0.029),
    "neck": tuple(NECK), "waist": 0.626,
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.780, "base": 0.560},
    "cape": [(0.083, 0.835, -0.069), (0.155, 0.530, -0.060), (0.200, 0.235, -0.079)],
    "chains": {"apron0": ("hips", 4, [(0, 0.606, 0.076), (0, 0.52, 0.071), (0, 0.438, 0.060)]),
               "hairtail0": ("head", 5, [AT(-0.050, 1.060, -0.130), AT(0.103, 1.000, -0.215), AT(0.133, 0.880, -0.235), AT(0.118, 0.740, -0.215)])},
}
F = Fighter("sigrun", SKELETON, {
    "Skin": painted("sigrun_face.png", 0.60, 0.17, faces=4), "Hair": painted("sigrun_hair.png", 0.80, 0.10), "Fur": painted("sigrun_fur.png", 0.85, 0.08),
    "Steel": metal("#c1aeb1", 0.46, 0.42), "Silver": metal("#dccbc8", 0.36, 0.45, glow=0.08), "Pearl": matte("#d6cad0", 0.34, glow=0.16), "Purple": matte("#3a2250", 0.82, glow=0.04), "Blue": matte("#2c2270", 0.86, glow=0.02),
    "Leather": matte("#6e3f28", 0.62), "Shaft": matte("#332c3a", 0.48), "Ice": metal("#5aa6f2", 0.12, 0.20, glow=0.50), "Sole": matte("#4a3852", 0.70),
})

# ---------------------------------------------------------------- head
from head_sigrun import head
head(F, F.head(scale=SCALE))
# Reverse the loose plume about the tie, preserving the painted corners.
tie_x = -24 * SCALE * .103 / 155
for part in F.M.parts:
    if part["region"] == "dyn:hairtail0":
        part["P"][..., 0] = 2 * tie_x - part["P"][..., 0]
        part["N"][..., 0] *= -1
        for field in ("P", "N", "col", "uv", "share"):
            if part[field] is not None:
                part[field] = part[field][:, ::-1].copy()

# ---------------------------------------------------------------- body
F.trunk([(0.508, .102, .068, .079), (.553, .093, .062, .073),
         (.605, .072, .052, .059), (.674, .053, .044, .043),
         (.705, .061, .051, .046), (.754, .080, .074, .059),
         (.773, .084, .072, .062), (.793, .086, .057, .062),
         (.819, .065, .045, .051), (.854, .038, .031, .039)])
F.cuirass(.566, .840, "Purple", rows=12, count=20)
on = lambda q, y, off: F.T.on(np.asarray(y, float), np.radians(np.asarray(q, float)), off)[0]
lames(F, "lame_chest", on, np.linspace(0.824, 0.684, 6), (52, 50), center=(0, 0.68, 0))
for s in (1, -1):
    q = lambda t, g, off: on([g * s], [0.805 - 0.121 * t], off)[0]
    n = lambda g: unit(v3(math.sin(D(g * s)), 0, math.cos(D(g * s))))
    lacing(F, lambda t: q(t, 50, 0.0110), lambda t: q(t, 74, 0.0040), n(54), n(74), 4, region="torso")
# The strap from the left shoulder to the right hip, with its buckle.
a = np.linspace(31, -48, 14)
p, n = F.T.on(np.interp(a, [-48, 14, 47], [0.680, 0.763, 0.850]), np.radians(a), 0.0119)
F.add("strap", "torso", "Leather", *sweep(p, bar(0.0210, 0.0058, 0.3, foot=1.85), n, crease=42))
i = int(np.argmin(np.abs(a - 20)))
buckle(F, p[i] + n[i] * 0.0040, n[i], unit(p[i - 1] - p[i + 1]), (0.018, 0.015), mat="Silver", wire=0.005, pin=False)
F.belt(.680, w=.029, off=.010, buckle=None)
buckle(F, v3(0,.680,.066), v3(0,0,1), v3(1,0,0), (.017,.020), mat="Silver", wire=.007)
for a in (-46, -34, 30, 44):
    p, n = F.T.on(np.array([.680]), np.radians([float(a)]), .022)
    F.add("belt_hole", "torso", "Shaft", *dome(p[0], n[0], 0.0030, 0.0010, 6, 1))
for s in (1, -1):
    coat(F, s)

# Height, half width and centre front of the suspended plates.
APRON = np.array([(.674, .037, .046), (.605, .044, .062), (.567, .048, .066),
                  (.515, .052, .069), (.480, .055, .064), (.446, .057, .045)])


def apron(q, y, off):
    w, z = (np.interp(-y, -APRON[:, 0], APRON[:, i]) for i in (1, 2))
    x = np.asarray(q, float) / 50
    return np.stack([x * w, y, z - np.interp(y, [.446,.48,.55], [-.019,-.003,.004]) * np.minimum(np.abs(x), 1.0) ** 1.6 + off], -1)


lames(F, "lame_apron", apron, np.linspace(.606, .446, 6), (50, 50), region="dyn:apron0", center=(0, 0.45, 0))
# The two plates above the pivot stay at the waist during a kick.
lames(F, "lame_waist", apron, [.667, .636, .606], (50, 50), center=(0,.55,0))
# Extend the moving cloth past the outer eyelets.
G = np.array([apron(np.linspace(-w, w, 9), np.full(9, y), -.001)
              for y, w in [(.606, 70), (.56, 70), (.52, 69), (.485, 68), (.469, 67), (.447, 49)]])
F.plate("apron_lining", "dyn:apron0", G, "Purple", (0, 0.45, 0.6), 0.003)
for s in (1, -1):
    lacing(F, lambda t: apron(48*s, .664-.058*t, .010),
           lambda t: on([58*s], [.664-.058*t], .003)[0],
           unit(v3(.4*s, 0, 1)), unit(v3(.75*s, 0, 1)), 2, r=.0026,
           region="torso", name="waist_cord")
    lacing(F, lambda t: apron(48*s, .603-.134*t, .010),
           lambda t: apron(64*s, .603-.134*t, .000),
           unit(v3(.4*s, 0, 1)), unit(v3(.75*s, 0, 1)), 5, r=.0026,
           region="dyn:apron0", name="apron_cord")

# ---------------------------------------------------------------- scarf, cape, fur
F.cowl([
    cloth_roll(.048, .050, .897, front=.008, back=-.003, r=.012, z=-.006, tilt=.002),
    cloth_roll(.058, .057, .879, front=.015, back=.002, r=.012, z=-.009, tilt=-.004, turn=-10),
    cloth_roll(.069, .063, .862, front=.019, back=.008, r=.013, z=-.006, tilt=.006, turn=16),
    cloth_roll(.079, .071, .845, front=.024, back=.012, r=.014, z=-.003, tilt=.004, turn=22),
], base=(.062, .031, .057), mat="Blue", tris=2050, blend=.0025)
F.cape("Blue", width=(.092, .155, .200), wrap=(72, 84, 84), depth=(.035, .106, .146),
       z=(-.051, -.049, -.064), hem=.226, top=.835, folds=5, fold=.021, wave=-.013, nu=26, nv=13, shade=.42)
clumps(F.picture("sigrun_fur.png"), (170, 152, 156), (222, 205, 196), (242, 229, 219), (252, 242, 232), 5, tip_plain=0.8, lines=6, contrast=0.13, tip_from=0.5)
sh = F.j("uarm_r")
FC, FR = sh + v3(0.012, 0.050, 0.000), np.array([.058, .047, .057])  # the body the coat lies on
origin = unit(v3(0.62, 0.50, 0.42))  # the tufts are combed away from the brooch
rng = np.random.default_rng(8)
roots = []
for ring, count, q in ((126, 15, 1.0), (106, 17, 1.05), (88, 17, 1.10), (70, 16, 1.12), (52, 12, 1.10), (34, 9, 1.00), (16, 6, 0.85)):
    x = unit(np.cross(origin, v3(0, 1, 0)))
    y = np.cross(x, origin)
    for k in range(count):
        g = 2 * np.pi * (k + 0.5 * (ring // 22 % 2)) / count + rng.uniform(-0.10, 0.10)
        e = D(ring + rng.uniform(-4, 4))
        o = unit(x * math.cos(g) + y * math.sin(g))
        d = origin * math.cos(e) + o * math.sin(e)
        if d[0] > 0.62 or d[1] < (-0.30 if d[2] > 0.45 else -0.80):
            continue
        way = o * math.cos(e) - origin * math.sin(e)
        roots.append((FC + d * FR, unit(way + v3(-0.10, -0.42, -0.05)), unit(d / FR), q))
F.fur("shoulder_fur", "pauldron_r", roots, "Fur", size=.014, length=.064, lift=0.55, jitter=0.20, steps=5, curl=0.55)
a = np.linspace(0, 2 * np.pi, 14, endpoint=False)
P = grid_tris(np.array([FC + np.stack([np.sin(a) * math.cos(D(e)), 0 * a + math.sin(D(e)), np.cos(a) * math.cos(D(e))], -1) * FR * 1.02 for e in (-24, 0, 24, 48, 70, 89)]), wrap_u=True)
P = outward(P, FC)
F.add("fur_ground", "pauldron_r", "Fur", P, corner_normals(P, 80), np.full(P.shape[:2] + (2,), [0.06, 0.18]), np.full(P.shape, 0.75), ao=0.8)
snowflake(F, v3(-.060, .852, .066), unit(v3(-0.30, 0.16, 1)), v3(0, 1, 0), .036, region="chest")

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.arm(s, "Purple", r=(.030, .028, .027, .019), wrinkles=.002, tris=330, to=0.45)
    F.vambrace(s, r=(.032, .028, .021, .020), start=0.16, end=.815, crest=0.0, notch=0.0, trims=(("Steel", .015, .005), ("Steel", .011, .004)), mat="Steel", count=20, rows=5)
    gauntlet(F, s)
LOW = (.013, .049, .035, .039)
# Stack both lower shells under the crown on the same axis.
for dx, h, radius in [(.023, -.021, .038), (.015, .009, .046)]:
    F.shoulder_plate("under_cloth", 1, ((radius-.003,.004),(radius-.003,-.007)),
                     (-129,129), center=(dx,h,0), lean=(.28,.96,0), nu=15, nv=2,
                     mat="Blue", thick=.003)
    F.shoulder_plate("arm_plate", 1, ((radius-.010,.033),(radius-.005,.014),(radius,0)),
                     (-134,134), center=(dx,h,0), lean=(.28,.96,0), nu=15, nv=4,
                     mat="Steel", back=True, trim=("Sole","b",.005,.002))
arm_plates(F, -1, [LOW])
TOP = ((0.0008, .044), (.035, .032), (.050, .014), (.058, .001))
F.shoulder_plate("under_cloth", 1, ((.050, -.003), (.050, -.012)), (-125, 125), center=(.008,.046,0), lean=(.28,.96,0), mat="Blue", nu=15, nv=2, thick=0.004)
F.shoulder_plate("pauldron", 1, TOP, (-102, 118), center=(.008,.040,0), lean=(.28,.96,0), nu=17, nv=6, mat="Steel", closed=True, back=True, trim=("Sole", "b", .005, .002), rivets=[(0.20, 0.70, 0.0060), (0.80, 0.70, 0.0060)], rivet_mat="Silver")

# ---------------------------------------------------------------- legs
for s in (1, -1):
    leg(F, s)

# ---------------------------------------------------------------- spear
pole(F, -0.385, 0.500, 0.0140, "Shaft", (), "Silver")
F.lathe("socket", "Silver", [(0.0145, 0.452), (0.0205, 0.454), (0.0215, 0.460), (0.0205, 0.466), (0.0165, 0.468), (0.0165, 0.474), (0.0200, 0.476), (0.0205, 0.484), (0.0185, 0.488), (0.0195, 0.530), (0.0230, 0.534), (0.0230, 0.542), (0.0150, 0.545)], 12, crease=35)
for q in (1, -1):
    snowflake(F, F.wp((q * 0.0185, 0.509, 0)), F.bones["weapon"][1][:, 0] * q, F.bones["weapon"][1][:, 1], 0.0140, region="weapon", name="socket_flake", twigs=(), wide=0.15)
F.lathe("butt", "Silver", [(0.0004, -0.440), (0.0100, -0.437), (0.0165, -0.426), (0.0180, -0.414), (0.0140, -0.404), (0.0205, -0.400), (0.0205, -0.388), (0.0145, -0.385)], 12, crease=40)
ice_head(F, 0.538, 0.780, 0.0420)
F.save()
