"""Fizzik's working clothes. Pattern stations in millimetres, +Z forward."""
import numpy as np
from parts import TAG, bar, corner_normals, dome, grid_tris, sheet, sweep, unit, v3


def loft(F, s, name, region, mat, rings, crease=52):
    # Rings run from the top down, starting at the front and going towards +X.
    P = grid_tris(np.array(rings) * .001, True, True)
    F.add(name, region, mat, P, corner_normals(P, crease), side=TAG[s])


def breeches(F, s):
    # Centre travels forward over the kneecap, then back into the boot.
    # Height, lateral centre, half breadth, front, rear, gather amplitude.
    rows = [(393, 47, 40, 43, -49, 0), (368, 50, 46, 42, -46, 1),
            (342, 55, 51, 47, -54, 2), (302, 66, 59, 61, -63, 2),
            (264, 77, 69, 105, -78, 2), (234, 84, 76, 119, -83, 2),
            (213, 87, 81, 121, -84, 2), (207, 88, 81, 121, -83, 2),
            (200, 89, 78, 115, -79, 2), (174, 91, 58, 80, -58, 3),
            (154, 92, 45, 56, -46, 2), (136, 93, 41, 44, -42, 0)]
    a = np.arange(24) * np.pi / 12
    rings = []
    for y, x, w, front, back, fold in rows:
        r = 1 + fold * (.65*np.sin(6*a + y*.014) + .35*np.cos(9*a - .015*y))/70
        h = y + fold * (np.cos(a + .6*s) + .45*np.sin(3*a))
        rings.append(np.stack([s*x + w*r*np.sin(a), h,
                               (front+back + (front-back)*r*np.cos(a))/2], -1))
    loft(F, s, "breeches", "leg", "Coat", rings, 72)


def boot(F, s):
    x, _, z = F.j("foot_" + TAG[s]) * 1000
    z += 8  # Seat the joint slightly behind the shaft centre.
    a = np.arange(28)*np.pi/14

    def section(y, w, front, heel, e=.85, arch=0):
        def curve(t):
            return np.sign(t)*abs(t)**e
        d = (front + heel + (front-heel)*curve(np.cos(a)))/2
        d += 4.81*np.clip((d-75)/85, 0, 1)
        h = y + arch*np.interp(d, [-29, -4, 38, 73], [0, 1, .78, 0])
        # Splay the foot about the ankle and blend back into the shaft.
        turn = np.radians(s*21)*np.clip((142-y)/44, 0, 1)
        width = w*curve(np.sin(a))*(.92+.19*np.cos(a))
        return np.stack([x+width*np.cos(turn)+d*np.sin(turn), h,
                         z+d*np.cos(turn)-width*np.sin(turn)], -1)

    loft(F, s, "outsole", "foot", "Boot", [section(*r) for r in [
        (32, 74, 160, -65), (28, 79, 164, -67), (5, 80, 165, -68, .85, 21),
        (0, 78, 163, -66, .85, 21), (0, 70, 151, -58, .85, 21), (0, 0, 5, 5, .85, 21)]])
    F.M.parts[-1]["col"] = np.full_like(F.M.parts[-1]["P"], .66)
    # The front of each ring arches over the toe while
    # its sides and heel descend from the shaft in an unbroken curve.
    upper = []
    for y, w, front, heel, rise in [
        (111, 40, 45, -42, 0),
        (104, 52, 58, -54, 0), (97, 56, 66, -58, 0),
        (90, 59, 77, -60, 0), (81, 63, 96, -62, 3),
        (74, 67, 119, -63, 7), (66, 71, 138, -64, 8),
        (56, 75, 151, -65, 7), (44, 77, 158, -65, 5),
        (33, 77, 160, -65, 2), (26, 73, 155, -62, 0)]:
        ring = section(y, w, front, heel)
        ring[:, 1] += rise*np.maximum(0, np.cos(a))**2
        upper.append(ring)
    loft(F, s, "vamp", "foot", "Boot", upper, 72)
    loft(F, s, "instep", "boot", "Boot", [section(*r) for r in [
        (142, 46, 62, -37), (114, 49, 59, -46), (102, 49, 54, -50),
        (90, 47, 51, -49), (71, 44, 48, -46), (55, 40, 43, -44)]], 70)
    loft(F, s, "turnover", "shin", "Boot", [section(*r) for r in [
        (151, 44, 69, -33), (157, 54, 80, -41), (157, 60, 87, -47),
        (153, 62, 89, -49), (114, 63, 81, -51), (109, 61, 79, -50),
        (108, 51, 69, -41), (113, 46, 64, -36)]])


def sleeve(F, s):
    t = TAG[s]
    el, hand = (F.j(b + t) for b in ("farm_", "hand_"))
    axis = unit(hand-el)
    # Keep the shoulder cap round when the arm swings overhead.
    shoulder = F.j("uarm_" + t)
    upper = unit(el-shoulder)
    length = np.linalg.norm(el-shoulder)
    profile = [(0,-46),(26,-40),(43,-28),(52,-10),(54,8),
               (52,22),(47,33),(46,43),(47,57)]
    profile += [(r,length*1000+d) for r,d in
                [(51,-49),(56,-31),(58,-17),(57,-6),(54,3),
                 (47,17),(34,30),(19,38),(0,41)]]
    F.spin("sleeve", "uarm", "Coat", np.array(profile)*.001,
           shoulder, upper, sides=22, crease=68, side=t)

    def turn(name, mat, profile):
        F.spin(name, "farm", mat, np.array(profile)*.001, el, axis, sides=22, side=t)
    turn("cuff", "Coat", [(0, -8), (42, 0), (48, 18), (54, 26), (60, 30), (62, 41), (64, 85), (64, 91)])
    turn("edging", "Gold", [(64, 84), (68, 86), (69, 94), (66, 99), (59, 99), (56, 95)])
    turn("lining", "Dark", [(57, 97), (54, 80), (45, 65), (30, 62)])
    # Meet the heel of the gripping hand behind the stopper.
    if s > 0:
        aim = unit(hand - v3(.006, .004, .034) - el)
        F.spin("forearm", "farm", "Skin",
               [(.032, .046), (.031, .078), (.027, .098), (.022, .117), (.015, .127)],
               el, aim, sides=20, side=t)
    else:
        turn("forearm", "Skin", [(33, 46), (34, 76), (30, 99), (26, 116), (17, 132)])


def apron(F):
    u = np.linspace(-1, 1, 15)

    def bib(v, u):
        w = .079 + .024*v
        depth = .111 + .020*v + .013*v*v
        fold = .0025*np.cos(u*9+.5)*np.sin(v*2.4)
        return np.stack([w*u, .405 - v*(.169-.009*u*u),
                         depth - (.026-.010*v)*u*u + .004*v*v + fold], -1)
    # Pin the top under the belt. Both edges lift together from the front
    # chain, so the trailing thigh cannot drag a corner through the stance.
    def lift(P):
        t = np.clip((.405-P[...,1])/.063, 0, 1)
        return t*t*(3-2*t)

    welt = [bib(v, u) + v3(0, 0, .004) for v in (.015, .055, .095)]
    P, N = sheet(welt, .006, center=(0, .4, 0))
    F.add("welt", "dyn:tabard0", "Apron", P, N, share=lift(P))
    G = [bib(v, u) for v in np.linspace(0, 1, 13)]
    P, N = sheet(G, .009, center=(0, .3, 0))
    uv = np.stack([.5+P[..., 0]/.25, (.410-P[..., 1])/.185], -1)
    F.add("apron", "dyn:tabard0", "Apron", P, N, uv, share=lift(P))
    for s in (1, -1):
        F.add("stud_apron", "dyn:tabard0", "Gold",
              *dome(bib(.82, s*.76), unit(v3(.5*s, .25, 1)), .015, .010, 14, 3))
        # Wrap from the bib around the thigh. The two sides can open
        # independently as the knees separate.
        G = []
        for v in np.linspace(0, 1, 8):
            a = np.radians(np.linspace(42-18*v*v, 144, 12))
            # Round the leading edge forward to cover the slit in profile.
            lap = (.030-.013*v)*min(1, 4*v)*np.maximum(0, 1-(a-a[0])/.85)**2
            x = .033 + .049*v
            w = .086 + .009*v
            z = -.004 + .018*v
            G.append(np.stack([s*(x+w*np.sin(a)), .405-.142*v-.012*v*np.cos(a),
                               z+(.086+.033*v)*np.cos(a)+lap], -1))
        P, N = sheet(G, .010, crease=65, center=(s*.06, .32, 0))
        uv = np.stack([.52+P[..., 2]/.22, (.427-P[..., 1])/.197], -1)
        F.add("flap", "leg", "Apron", P, N, uv, side=TAG[s])
        F.add("stud_apron", "leg", "Gold",
              *dome(G[6][2], unit(v3(.80*s, .30, .51)), .013, .008, 12, 3),
              side=TAG[s])

        k = np.linspace(-1, 1, 7)
        loops, tails = [], []
        for v in np.linspace(0, 1, 7):
            loops.append(np.stack([s*(.007+.066*v+.012*k*v),
                                   .418-.014*v+k*(.012+.018*v**.6),
                                   -.104-.019*np.sin(np.pi*v)-.009*k*k-.010*v
                                   +.006*np.cos(k*5)*v], -1))
            # Turn in below the knot, then follow the swell of the seat.
            rear = np.interp(v, [0, .17, .33, .50, .67, .83, 1],
                             [-.106, -.107, -.105, -.103, -.101, -.098, -.096])
            tails.append(np.stack([s*(.031+.032*v+k*(.012+.012*v)),
                                   .406-.145*v+.009*k*v,
                                   np.full_like(k, rear)+.002*k*k], -1))
        F.cloth("bow", "dyn:tabard1", "Apron", loops, .009, 65, (0, .4, 0), loose=.23)
        F.cloth("tail", "leg", "Apron", tails, .008, 65, (0, .3, 0), side=TAG[s])
    path = np.array([(0,.435,-.099), (0,.432,-.123), (0,.426,-.131),
                     (0,.403,-.130), (0,.393,-.124), (0,.392,-.101)])
    F.add("knot", "hips", "Apron", *sweep(path, bar(.036,.010,.35),
          unit(np.array([(0,1,0),(0,1,-1),(0,.2,-1),(0,-.2,-1),(0,-1,-1),(0,-1,0)])), crease=55))


def hands(F, s):
    """Sculpt the three digits and opposing thumb in the flask frame."""
    from kit import ball, bone, chain, field_mesh, join
    _, wrist, fore = F.forearm_frame(s)[:3]
    closed = s > 0
    basis = F.bones["shield" if closed else "weapon"][1]
    y, z = basis[:, 1], basis[:, 2]
    frame = np.stack([-np.cross(y, z), y, z], 1)
    start = -fore @ frame
    if closed:
        start *= [.6, .45, 1]
    start = unit(start)*59
    fingers = []
    if closed:
        for h, r, reach in [(30, 16, 32), (0, 17, 36), (-30, 15, 29)]:
            fingers.append(([(-30,h,-6), (-24,h,reach-12), (-5,h,reach),
                             (18,h-5,reach-5), (32,h-4,7), (25,h-6,-14)],
                            [17, r, r, r, r-1, r-3]))
        thumb = ([(-7,30,-35), (18,48,-25), (34,50,1),
                  (21,47,26), (2,43,38)], [20,18,16,15,13])
    else:
        for x, height, tip in [(29, 58, 103), (0, 64, 114), (-29, 55, 101)]:
            fingers.append(([(x*.85,-4,33), (x,-3,height),
                             (x*1.16,9,tip-16), (x*1.18,44,tip),
                             (x*1.05,74,tip-11)], [17,16,15,14,12]))
        thumb = ([(14,0,3),(38,11,19),(54,29,37),(54,52,52)], [20,19,16,13])

    def shape(q):
        if closed:
            palm = ball(q, (-29,0,-13), (19,45,35))
            heel = (-16,0,-26)
        else:
            palm = ball(q, (0,-4,29), (45,24,43))
            heel = (0,0,5)
        d = join(palm, bone(q, start, heel, 26, 30), 16)
        digits = np.stack([chain(q, path, radii, 5) for path,radii in fingers], -1)
        a,b,_ = np.moveaxis(np.sort(digits, axis=-1), -1, 0)
        d = join(d, join(a,b,3), 8)
        d = join(d, chain(q, *thumb, 6), 6)
        return d, np.clip(1-(b-a)/7, 0, 1)*np.clip(1-(a-d)*.1, 0, 1)

    def local(p):
        return (p-wrist) @ frame * 1000
    corners = np.array(np.meshgrid([-80,80], [-88,83], [-90,85 if closed else 135])).reshape(3,-1).T
    bounds = wrist + corners @ frame.T * .001
    P,N = field_mesh(lambda p: shape(local(p))[0]*.001, bounds.min(0), bounds.max(0),
                     .0029, 1250, relax=1)
    col = 1-shape(local(P))[1][...,None]*np.array([.29,.32,.42])
    F.add("fist" if closed else "open_hand", "hand", "Skin", P, N,
          np.full(P.shape[:2]+(2,), .004), col, side=TAG[s], ao=.9)
