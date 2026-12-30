"""Akane’s sleeves, back waves, pleated hem, grip and sandal construction."""
from surfaces import *
from parts_shrine import spline_at, nearest


def tabi_foot(F, s, ankle_top=0.235, mat="Cream", sole="Red", strap="Red", height=0.035, tris=544, turn=17.0, long=1.045, wide=0.93):
    """White sock with a parted toe on a thick wooden sandal with two straps."""
    t = TAG[s]
    an = F.j("foot_" + t)
    ground = an * v3(1, 0, 1)
    m = rot((0, 1, 0), turn * s)
    place = lambda p: (np.asarray(p, float) * [wide, 1, long]) @ m.T + ground

    def f(p):
        q = ((p - ground) @ m) / [wide, 1, long]
        d = join(bone(q, (0, height + 0.034, -0.005), (0, height + 0.022, 0.058), 0.035, 0.034), bone(q, (0, 0.078, 0.008), (0, ankle_top + 0.03, -0.004), 0.039, 0.036), 0.025)
        d = join(d, ball(q, (0, height + 0.020, 0.062), (0.056, 0.033, 0.046)), 0.026)
        d = join(d, np.minimum(ball(q, (0.029, height + 0.016, 0.096), (0.0275, 0.0225, 0.034)), ball(q, (-0.029, height + 0.016, 0.096), (0.0275, 0.0225, 0.034))), 0.007)
        d = d - 0.0046 * np.cos((q[..., 1] + .16*q[...,2] - .113)*2*np.pi/.030) * smoothstep(.084,.11,q[...,1])
        return np.maximum(d, np.maximum(height - 0.002 - q[..., 1], q[..., 1] - ankle_top))
    corners = np.array([place((x, y, z)) for x in (-0.085, 0.085) for y in (height - 0.01, ankle_top + 0.01) for z in (-0.10, 0.155)])
    F.add("tabi", "boot", mat, *field_mesh(f, corners.min(0), corners.max(0), 0.0034, tris), side=t, ao=0.5)
    a = np.linspace(0, 2 * np.pi, 20, endpoint=False)
    ca, sa = np.cos(a), np.sin(a)
    line = np.stack([sa * np.interp(ca, [-1, -0.3, 0.4, 1], [0.056, 0.060, 0.070, 0.064]), np.where(ca > 0, 0.138, 0.061) * np.sign(ca) * np.abs(ca) ** 0.89 + 0.012], 1)

    def pad(name, shape, y0, y1):
        c = shape.mean(0)
        rows = np.array([np.stack([c[0] + (shape[:, 0] - c[0]) * q, y + q*(.008*smoothstep(.105,.148,shape[:,1]) + .003*smoothstep(-.025,-.048,shape[:,1])), c[1] + (shape[:, 1] - c[1]) * q], 1) for q, y in (((0.92, y0), (1.0, y0 + 0.004), (1.0, y1 - 0.004), (0.92, y1), (0.4, y1)) if y0 else ((0.0, y0), (0.90, y0), (1.0, y0 + 0.004), (1.0, y1)))])
        P = outward(grid_tris(place(rows), wrap_u=True), place((c[0], (y0 + y1) / 2, c[1])))
        F.add(name, "foot", sole, P, corner_normals(P, 40), side=t)
    pad("sole", line, 0.013, height)
    for name, lo, hi in (("sole_heel", -9, 0.010), ("sole_front", 0.030, 9)):
        q = line.copy()
        q[:, 1] = np.clip(q[:, 1], lo, hi)
        pad(name, q, 0.0, 0.015)
    # The straps start between the toes and run over the instep to the edge of the sole.
    base = v3(0, height + 0.012, 0.078)
    p, n = reach(f, np.repeat(place(base)[None], 4, 0), unit(np.array([(0, 0.95, 0.30), (0, 0.70, 0.70), (0, 0.35, 0.95), (0, 0.02, 1.0)])) @ m.T)
    F.add("strap", "boot", strap, *sweep(p + n * 0.001, half_round(0.0110, 0.0070, 3), n), side=t)
    for e in (1, -1):
        v = np.linspace(0, 1, 8)
        w = np.stack([e * np.sin(v * D(100)), np.cos(v * D(100)) * 0.95 + 0.02, 0.30 - 0.95 * v], -1)
        o = place(base * [0, 1, 1] - np.stack([0 * v, 0 * v, 0.030 * v], -1))
        p, n = reach(f, o, unit(w) @ m.T)
        F.add("strap", "boot", strap, *sweep(p + n * 0.001, half_round(0.0165, 0.0075, 4), n, scale=np.interp(v, [0, .3, 1], [0.7, 1, 1.05])), side=t)


def grip(F):
    """Keep the channel on the shaft axis through the blended fingers."""
    centre, frame = F.bones["weapon"]
    wrist = unit((-F.forearm_frame(-1)[2] @ frame)*[.6,.45,1])*.052
    scale = .79

    def field(p):
        q = (p-centre) @ frame
        d, crease = closed_fist(q/scale, wrist, .015/scale, False)
        return np.maximum(scale*d, .01495-np.hypot(q[...,0],q[...,2])), crease

    P,N = field_mesh(lambda p: field(p)[0], centre-.069, centre+.069, .0016, 920)
    tint = 1-field(P)[1][...,None]*np.array([.28,.44,.50])
    F.add("fist","hand","Skin",P,N,np.full(P.shape[:2]+(2,),.004),col=tint,side="r")

def leggings(F, s):
    # Stop inside the solid part of the skirt, above the knee.
    a = np.arange(10)*np.pi/5
    G = []
    for y,x,w,front,back in [
            (405,74,34,47,-24), (370,77,31,43,-21),
            (348,79,30,43,-21), (325,81,28,35,-24), (296,83,30,33,-37),
            (264,86,32,30,-43), (228,89,30,25,-42), (202,93,24,18,-36)]:
        G.append(np.stack([s*(x+w*np.sin(a)), y+0*a,
                           (front+back+(front-back)*np.cos(a))/2], -1))
    F.tube("trousers", "leg", "Red", np.array(G)*.001, side=TAG[s])


def kimono_sleeve(F, s, mat="Cream", inner="Red", trim=("Red", 0.0150, 0.0050), start=0.56, r=0.050, mouth=None, nu=24, rows=9, chain=None, back=None):
    """Wide sleeve from the middle of the upper arm: a bag whose far corner hangs behind and below the hand.

    mouth: (degrees round the forearm: 0 in front, 90 outside, 180 behind, 270 inside; distance from the arm; how far beyond
    the wrist) for a few directions. chain: name of a chain of the skeleton table that carries the hanging part.
    Returns on(points) for prints: (degrees, 0 at the top .. 1 at the opening)."""
    t = TAG[s]
    sh, el, wr = F.j("uarm_" + t), F.j("farm_" + t), F.j("hand_" + t)
    ua, fa = unit(el - sh), unit(wr - el)
    L = np.linalg.norm(wr - el)
    front = unit(v3(0, 0, 1) - fa * fa[2])
    out = np.cross(fa, front)
    out = out if out[0] * s > 0 else -out
    f2 = unit(v3(0, 0, 1) - ua * ua[2])
    o2 = np.cross(ua, f2)
    o2 = o2 if o2[0] * s > 0 else -o2
    a = np.linspace(0, 360, nu + 1)
    m = np.array(mouth, float)
    m = np.concatenate([m, m[:1] + [360, 0, 0]])
    x = np.concatenate([m[:-1, 0] - 360, m[:, 0], m[1:, 0] + 360])
    near = lambda c: spline_at(x, np.concatenate([m[:-1, c], m[:, c], m[1:, c]]), a)
    R1, H1 = near(1), near(2)
    c, si = np.cos(np.radians(a))[:, None], np.sin(np.radians(a))[:, None]
    top = sh + (el - sh) * start + (f2 * c + o2 * si) * r
    low = lambda q: (front * c + out * si) * q
    G = [top, top + (el - top.mean(0)) * 0.42 + low(0.006) * 0.6]
    for v in np.linspace(0.12, 1, rows - 2):
        k = v ** 0.95
        rr = (r + 0.002) * (1 - k) + R1 * k
        h = -L * (1 - v) * 0.92 + H1 * v ** 1.4
        G.append(wr + fa * h[:, None] + low(rr[:, None]))
    G = np.array(G)
    G[1] = (G[0] + G[2]) / 2 + low(0.005)
    # Trace the two mouths separately. The staff-side opening arcs up
    # over the knuckles and the tail drops inside the line of the shaft.
    # The opening turns outwards around the palm, with the lower
    # return passing inside the shaft on the staff side.
    if s < 0:
        hem = [(191,555,68),(212,563,65),(233,570,55),(247,574,36),
               (256,575,10),(255,573,-17),(248,569,-43),(233,565,-65),
               (215,550,-83),(196,522,-97),(189,480,-104),(185,431,-98),
               (180,387,-78),(171,367,-49),(157,372,-17),(147,396,16),
               (140,431,43),(137,468,59),(138,499,68),(141,523,73),
               (147,540,75),(155,550,75),(165,554,73),(178,555,70)]
    else:
        hem = [(202,495,86),(218,520,83),(236,537,74),(253,546,57),
               (265,547,34),(273,539,8),(277,523,-17),(277,501,-41),
               (273,475,-62),(265,444,-81),(252,410,-94),(236,377,-96),
               (217,352,-84),(197,342,-61),(178,345,-32),(161,355,-1),
               (150,371,26),(146,390,47),(148,408,63),(154,423,75),
               (162,436,82),(171,447,86),(180,459,88),(190,476,88)]
    end = np.array(hem + hem[:1])*[s*.001,.001,.001]
    for i,v in enumerate(np.linspace(0,1,rows-2),2):
        G[i] = G[2]*(1-v) + end*v
        turn = np.sin(np.pi*v)
        G[i,:,0] += s*turn*(.031*si[:,0]-.012)
        G[i,:,2] += turn*(.032*c[:,0]-.015)

    # Roll the bottom lip back towards the hip. Ease the inside wall
    # around the envelope of the coat while keeping the front fold in.
    x,y,z = G.transpose(2,0,1)
    z += .037*smoothstep(.475,.340,y)*smoothstep(-.015,-.095,z)
    z -= .039*smoothstep(.480,.340,y)*smoothstep(.0,.075,z)
    # Gather the upper inside fold behind the sash before it fans
    # out over the hip. Keep it off the moving front flap.
    gather = np.exp(-((y-.599)/.074)**2)*smoothstep(.175,.115,s*x)*smoothstep(.012,-.043,z)
    tuck = smoothstep(.160,.117,s*x)*smoothstep(-.002,-.035,z)*np.exp(-((y-.639)/.027)**2)
    z -= .011*tuck
    x -= s*.021*tuck
    z -= .061*gather
    x -= s*.061*gather
    if s < 0:
        x -= .020*np.exp(-((y-.507)/.055)**2)*smoothstep(.185,.129,-x)*smoothstep(-.025,.030,z)
    radius = np.interp(y,[.34,.41,.47,.53,.61,.68],[.168,.171,.154,.137,.111,.092])
    limit = radius*np.sqrt(np.maximum(.05,1-(z/(radius*.85))**2))
    x += s*.005*np.logaddexp(0,(limit-s*x)/.005)
    mid = G[:, :-1].mean(1, keepdims=True)
    N = surface_normals(G, G.mean((0, 1)))
    N = np.where(((G - mid) * N).sum(-1, keepdims=True) < 0, -N, N)
    N[:, 0] = N[:, -1] = unit(N[:, 0] + N[:, -1])
    along = ((G - el) @ fa).mean(1)
    cut_ = int(np.argmax(along > 0.030))  # below this row the forearm carries everything
    if chain:
        d = np.clip(((G - wr) @ fa + 0.35 * L) / (H1.max() + 0.35 * L), 0, 1) * smoothstep(0.045, 0.110, np.linalg.norm(np.cross(G - wr, fa), axis=-1))
    for name, off, sg, mm, i0 in (("kimono_sleeve", 0.0, 1, mat, 0), ("kimono_lining", -0.0045, -1, inner, 1)):
        for part, i, j in (("", i0, cut_ + 1), ("_low", cut_, len(G))):
            Q, M = (G + N * off)[i:j], (N * sg)[i:j]
            if len(Q) < 2:
                continue
            P, n = grid_tris(Q), grid_tris(M)
            bad = (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * n.mean(1)).sum(1) < 0
            sh_ = grid_tris(d[i:j, :, None])[..., 0] if chain and part else None
            for q in (P, n) + ((sh_,) if sh_ is not None else ()):
                q[bad] = q[bad][:, ::-1]
            k = {"region": "dyn:" + chain, "share": sh_} if sh_ is not None else {"region": "farm" if part else "sleeve"}
            F.add(name + part, k.pop("region"), mm, P, n, side=t, ao=0.45, **k)
    edge, nn = G[-1][:-1], N[-1][:-1]
    inward = unit(G[-2] - G[-1])[:-1]
    for q in (nn, -nn):
        P, n = rim(edge - nn * 0.0022, inward, q, trim[1], trim[2] + 0.0022, 0.002, closed=True, sink=0.0)
        k = {"region": "dyn:" + chain, "share": nearest(P, edge, d[-1][:-1])} if chain else {"region": "farm"}
        F.add("kimono_trim", k.pop("region"), trim[0], P, n, side=t, **k)

    def on(q, off=0.0014):
        q = np.asarray(q, float)
        u, v = (q[:, 0] % 360) / 360, np.clip(q[:, 1], 0, 1)
        p, n = (np.array([at(g, i, j) for i, j in zip(u, v)]) for g in (G, N))
        return p + unit(n) * off, unit(n)
    on.share = (lambda P: nearest(P, G.reshape(-1, 3), d.reshape(-1))) if chain else None
    return on


def rewave(P, n, start, normal, controls, side=1):
    # grid_tris stores the first triangle of every quad first.
    grid = P[:len(P)//2,0].reshape(-1,n,3)
    path = spline(np.array(controls,float),np.linspace(0,1,len(grid)+1-start))*.001
    path[:,0] *= side
    C = path[:,:3]
    _,N,B = frames(C,normal)
    a = np.arange(n)*2*np.pi/n
    rings = (C[:,None]+N[:,None]*np.cos(a)[None,:,None]*path[:,None,4:]
             +B[:,None]*np.sin(a)[None,:,None]*path[:,None,3:4])
    w = smoothstep(0,5,np.arange(len(rings)-1))[:,None,None]
    rings[:-1] = (1-w)*grid[start:]+w*rings[:-1]
    P[:] = grid_tris(np.concatenate([grid[:start],rings]),wrap_u=True)


def back_fall(F):
    """Fit the hanging waves to the shoulder blades and lower gold binding."""
    for part in F.M.parts:
        if not part["region"].startswith("dyn:hair"):
            continue
        P = part["P"]
        x,y,z = P.transpose(2,0,1)
        w = smoothstep(.934,.805,y)
        inner = smoothstep(-.17,-.075,z)
        z += w*(-.013+.061*inner+.016*np.sin((y-.7)*48))
        # Keep the front of the side locks just behind the sleeve cap.
        cap = smoothstep(.864,.825,y)*smoothstep(.682,.752,y)*smoothstep(.05,.09,abs(x))
        z -= cap*np.maximum(z+.049,0)
        z += .032*smoothstep(.757,.66,y) - .028*smoothstep(.661,.637,y)
        # Round the inner surface away from the sleeve rolls and obi.
        clearance = .071 + .010*smoothstep(.675,.606,y)
        # Follow the hollow between the back panel and the raised trim.
        hollow = smoothstep(.028,.056,abs(x))*smoothstep(.084,.067,abs(x))
        clearance -= .029*hollow*smoothstep(.642,.706,y)
        z -= .011*np.logaddexp(0,(z+clearance)/.011)*smoothstep(.821,.776,y)
        x *= 1 + w*.09
        y -= .055*smoothstep(.919,.615,y)
        # Re-loft the hanging sections only, retaining the painted
        # rings and their chain assignments up to the nape.
        if part["name"] == "hair_wave":
            rear = part["region"] == "dyn:hair1"
            side = np.sign(x.mean())
            if rear and abs(x.mean()) < .02:
                rewave(P, 8, 21, (0,0,-1), [
                    (10,938,-126,32,26),(-20,869,-147,35,30),
                    (-16,821,-173,37,32),(15,774,-156,36,31),
                    (11,735,-128,34,29),(-16,695,-149,29,25),
                    (-7,658,-143,24,22),(18,620,-110,18,16),
                    (11,585,-111,11,10),(-10,572,-139,5,5),
                    (-29,582,-163,.5,.5)])
            elif rear:
                rewave(P, 8, 16, (0,0,-1), [
                    (33,938,-115,35,28),(32,884,-125,42,35),
                    (77,830,-148,45,39),(74,781,-135,46,37),
                    (43,739,-105,39,33),(57,694,-126,32,27),
                    (92,675,-122,23,20),(123,686,-118,11,10),
                    (132,711,-107,.6,.6)],side)
            elif part["region"] in ("dyn:hair3","dyn:hair4"):
                rewave(P, 9, 11, (side,0,0), [
                    (66,904,-29,26,21),(83,862,-49,26,23),
                    (135,821,-84,31,26),(137,784,-94,28,23),
                    (109,744,-95,22,20),(102,709,-96,15,13),
                    (121,693,-111,7,6),(141,705,-114,.5,.5)],side)
            elif y.min() < .8:
                rewave(P, 9, 10, (side,0,0), [
                    (75,919,-94,29,25),(87,870,-105,33,28),
                    (111,823,-139,38,29),(101,781,-150,32,26),
                    (75,742,-122,27,22),(85,704,-140,21,18),
                    (73,672,-163,12,10),(52,660,-164,.5,.5)],side)
        part["N"] = corner_normals(P,115)


def curved_hem(F):
    """Keep the original fold grid at the knee. Bisect only the broad
    edges at the bottom of each panel, including the underside."""
    for part in F.M.parts:
        if part["name"] not in ("skirt","skirt_inside"):
            continue
        P = part["P"]
        x,y,z = P.transpose(2,0,1)
        a = np.arctan2(x/.196,z/.155)
        lift = .030*np.sin(a)**2 + .003*np.sin(3*a) + .007*np.cos(2*a) - .002*np.cos(4*a)
        y += lift*smoothstep(.27,.14,y)
        # Split the two long edges of each hem quad and the matching
        # edge on each wall. Preserve winding and vertex colours.
        for j in range(3):
            k = (j+1)%3
            P = part["P"]
            split = (np.maximum(P[:,j,1],P[:,k,1]) < .18) & (
                np.linalg.norm(P[:,j]-P[:,k],axis=1) > .042)
            for key in ("P","col"):
                if part[key] is None:
                    continue
                data = part[key]
                extra = data[split].copy()
                mid = (extra[:,j]+extra[:,k])*.5
                if key == "P":
                    mid[:,1] -= .0045
                data[split,k] = extra[:,j] = mid
                part[key] = np.concatenate([data,extra])
        part["N"] = corner_normals(part["P"],34)
