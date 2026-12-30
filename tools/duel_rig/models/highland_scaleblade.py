"""The highland scaleblade: heavy blue dragonman with bull's horns and a mane of plates, bronze armour, strap with a medal, broad tail, spear and bronze shield."""
from parts import *
from parts_poles import outline_blade
from parts_props import turned_piece

from parts_body_highland_scaleblade import legs, skirt, TAIL, build_tail, spear_grip

SKELETON = {
    "hip": (0.115, 0.426, 0.000), "knee": (0.137, 0.225, 0.039), "ankle": (0.153, 0.114, -0.004),
    "shoulder": (0.208, 0.755, -0.039), "neck": (0, 0.892, -0.056), "waist": 0.462,
    "elbow_r": (-0.287, 0.562, -0.008), "hand_r": (-0.352, 0.370, 0.050),
    "elbow": (0.287, 0.562, -0.049), "hand": (0.307, 0.480, 0.167),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.660, "base": 0.440},
    "shield": {"hand": "l", "out": (0.12, 0, 1), "face": 0.082, "held": -0.010},
    "chains": {"tabard0": ("hips", 4, [(0, 0.440, 0.176), (0, 0.330, 0.206), (0, 0.205, 0.220)]), "tail0": ("hips", 6, TAIL)},
}
F = Fighter("highland_scaleblade", SKELETON, {
    "Skin": painted("highland_scaleblade_face.png", 0.58, faces=4), "Hair": painted("highland_scaleblade_hair.png", 0.55, 0.08),
    "Bronze": metal("#a5682a", 0.36, 0.60), "Gold": metal("#dc962c", 0.30, 0.62), "Steel": metal("#d2d0dc", 0.26, 0.7), "Lame": metal("#6e574b", 0.50, 0.30), "LameEdge": metal("#927a6b", 0.45, 0.35),
    "Hide": matte("#3c4869", 0.60), "Plates": matte("#4b5a80", 0.55), "Ivory": matte("#e4bd8a", 0.45), "Belly": matte("#798bae", 0.62), "Leather": matte("#452c2b", 0.58), "Dark": matte("#3a2b2a", 0.75), "Wood": matte("#7a4630", 0.55),
})


from head_highland_scaleblade import head


def body(F):
    """Everything from the neck down: armour, arms, skirt, legs, tail."""
    F.trunk([
        (.395, .165, .153, .141), (.474, .172, .178, .147),
        (.544, .182, .193, .154), (.605, .194, .195, .179),
        (.681, .208, .186, .204), (.742, .202, .151, .202),
        (.790, .177, .115, .190), (.830, .131, .090, .164)])
    on = lambda a, y, off=0.0: F.T.on(np.asarray(y, float), np.radians(np.asarray(a, float)), off)
    # The neckline: a point in front, high at the sides, a shallow dip behind.
    line = lambda a: np.where(np.abs(a) < 90, 0.746 + 0.064 * np.clip(np.abs(a) / 60, 0, 1), 0.810 - 0.025 * np.clip(1 - (180 - np.abs(a)) / 40, 0, 1))
    a = np.linspace(-180, 180, 40, endpoint=False)
    F.tube("cuirass", "torso", "Bronze", [on(a, line(a) + (0.420 - line(a)) * v)[0] for v in np.linspace(0, 1, 8)])
    F.trunk_band("neck_edge", line, -180, 180, "Gold", 0.0190, 0.0080, off=0.003, n=45, closed=True)
    # Skin between the neckline and the neck, light in front.
    neck = lambda a, y, r: np.stack([np.sin(np.radians(a)) * r, y, -0.023 + np.cos(np.radians(a)) * r], -1)
    for mat, a in (("Belly", np.linspace(-52, 52, 13)), ("Hide", np.linspace(52, 308, 25))):
        w = np.angle(np.exp(1j * np.radians(a))) * 180 / np.pi
        lo, hi = on(a, line(w) - 0.006, -0.004)[0], neck(a, np.interp(np.abs(w), [0, 60, 180], [0.846, 0.879, 0.903]), 0.116)
        hi[:,0] *= 1.23
        mid = (lo + hi) / 2 + unit((lo + hi) / 2 - v3(0, 0.70, -0.03)) * 0.016
        F.plate("neck_base", "torso", np.array([hi, (hi + mid) / 2 + (mid - (lo + hi) / 2) * 0.4, mid, (lo + mid) / 2 + (mid - (lo + hi) / 2) * 0.4, lo]), mat, (0, 0.68, -0.03), 0.004)
    for y0, d, a0, a1, w, h in ((0.587, 0.094, -88, 88, 0.0155, 0.0070), (0.542, 0.066, -88, 88, 0.0130, 0.0062), (0.582, 0.085, 95, 265, 0.0140, 0.0060)):
        F.trunk_band("ridge", lambda a: y0 + d * np.cos(np.radians(a)) ** 2, a0, a1, "Gold", w, h, off=0.002, n=25, round_=True)
    for pts in ([(-62, .801), (-24, .743), (3, .688), (35, .595), (62, .509)], [(242, .801), (204, .743), (177, .688), (145, .595), (118, .509)]):
        q = spline(np.array(pts, float), np.linspace(0, 1, 15))
        # Project each edge separately onto the curved breastplate.
        da, dy = np.gradient(q, axis=0).T
        angle = np.arctan2(dy, np.radians(da)*.19)
        offsets = np.linspace(-.030, .030, 5)
        grid = [on(q[:,0]-np.degrees(w*np.sin(angle)/.19),
                   q[:,1]+w*np.cos(angle), .013)[0] for w in offsets]
        F.plate("strap", "torso", np.stack(grid,1), "Leather", (0,.66,0), .016, back=True)
    p, n = (v[0] for v in on([-2], [0.699], 0.012))
    # Seat the lower lip against the flatter part of the breastplate.
    n = unit(n * [1,.69,1])
    turned_piece(F, "medal", "torso", "Gold", [(0.0490, -0.023), (0.0510, 0.002), (0.0480, 0.0085), (0.0410, 0.0085), (0.0385, 0.0040), (0.0310, 0.0040), (0.0290, 0.0100), (0.0004, 0.0180)], p, n, 24, crease=32)
    F.belt(0.474, "Leather", w=0.067, off=0.012, buckle="Gold", size=(0.057, 0.044))
    for s in (1, -1):
        arm(F, s)
    skirt(F)
    legs(F)
    build_tail(F)


def arm(F, s):
    t = TAG[s]
    c = F.j("uarm_"+t)
    # Two arched shells. Continue the lower gold band around both corners.
    k = np.linspace(-1,1,19)
    e = np.radians(89*k)
    inner = np.stack([-.054-.031*(1-np.cos(e)), .003+.116*np.cos(e),.183*np.sin(e)],-1)
    hem = np.stack([.137*np.cos(e)-.008*abs(k), -.019-.041*abs(k)**1.6,.160*np.sin(e)],-1)
    over = np.stack([.113*np.cos(e)-.043*abs(k),.006+.136*np.cos(e),.181*np.sin(e)],-1)
    v = np.linspace(0,1,7)[:,None,None]
    G = c + (inner*(1-v)**2+2*v*(1-v)*over+hem*v**2)*[s,1,1]
    F.plate("pauldron","pauldron",G,"Bronze",c+v3(-.01*s,-.03,0),.007,
            trim=("Gold","tblr",.021,.008),rivets=[(.09,.33,.015),(.91,.33,.015)],back=True,side=t)
    u = np.radians(np.linspace(-115,115,19))
    lower = []
    for v in np.linspace(0,1,5):
        r = .108+.018*v+.007*v**4
        lower.append(c+np.stack([s*(.021+r*np.cos(u)),
            -.040-.071*v+(.037+.007*v)*np.cos(u),1.09*r*np.sin(u)],-1))
    F.plate("lame","lame",lower,"Lame",c+v3(.02*s,-.07,0),.006,
            trim=("LameEdge","lbr",.015,.005),back=True,side=t)
    elbow, wrist = F.j("farm_"+t), F.j("hand_"+t)
    def muscle(p):
        belly = .39*c + .61*elbow + v3(.006*s,0,.005)
        upper = bone(p,c,elbow,.079,.075)
        biceps = bone(p,belly,belly+.016*(elbow-c),.094,.093)
        lower = bone(p,elbow,elbow+.65*(wrist-elbow),.073,.050)
        return join(join(upper,biceps,.018),lower,.020)
    bounds = np.array([c,elbow,wrist])
    F.add("sleeve","sleeve","Hide",*field_mesh(muscle,bounds.min(0)-.11,
          bounds.max(0)+.11,.0048,740),side=t)
    F.vambrace(s, r=(0.096, 0.092, 0.076, 0.072), count=18, start=.06, end=.70 if s < 0 else .74, crest=0.018, notch=0, mat="Bronze", trims=(("Gold", 0.0245, 0.0080), ("Gold", 0.0200, 0.0080)), rivets=[(30, 0.28, 0.0145), (-16, 0.70, 0.0145)])
    if s < 0:
        spear_grip(F)
    else:
        F.fist(s, "Hide", 1.73, grip=.017, tris=1180, tint=(0.66, 0.68, 0.74))


def arms(F):
    """Spear and shield."""
    F.lathe("shaft", "Wood", [(0.0170, y) for y in np.linspace(-0.425, 0.440, 5)], 12)
    F.lathe("butt", "Gold", [(0.0004, -0.445), (0.0200, -0.443), (0.0225, -0.436), (0.0225, -0.398), (0.0170, -0.394)], 12, crease=35)
    F.lathe("socket", "Gold", [(0.0170, 0.412), (0.0230, 0.414), (0.0230, 0.428), (0.0280, 0.432), (0.0280, 0.450), (0.0225, 0.454), (0.0225, 0.464), (0.0150, 0.468)], 12, crease=35)
    edge = [(0.660, 0.0), (0.625, 0.0140), (0.590, 0.0285), (0.548, 0.0470), (0.515, 0.0330), (0.485, 0.0215), (0.458, 0.0185)]
    line = [(0.645, 0.0), (0.615, 0.0040), (0.585, 0.0080), (0.548, 0.0130), (0.515, 0.0105), (0.485, 0.0080), (0.458, 0.0075)]
    outline_blade(F, "blade", edge, line, [(y, 0.0) for y, _ in line], ("Steel", "Steel"), (0.0150, 0.0210))
    R_, FACE_, BULGE = 0.188, 0.082, 0.026
    F.round_shield(R_, FACE_, BULGE, "Bronze", ("Gold", 0.0100, 0.0110), boss=None, ring=("Gold", 0.142, 0.0100), studs=[(0.163, 8, 0.0110, 0)], back="Dark")
    S = F.bones["shield"][1]
    turned_piece(F, "shield_boss", "shield", "Gold", [(0.0800, -0.002), (0.0760, 0.0040), (0.0600, 0.0060), (0.0570, 0.0120), (0.0540, 0.0180), (0.0004, 0.0420)], F.sp((0, 0, FACE_ + BULGE * 0.92)), S[:, 2], 24, crease=25)


H = F.head(scale=1.36)
H.origin = H.origin + v3(0,.051,.040)
head(F,H)
body(F)
arms(F)
F.save()
