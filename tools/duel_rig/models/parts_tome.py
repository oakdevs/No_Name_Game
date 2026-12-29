"""Open spell book that hovers above a hand, with curved pages, thick covers and metal corners; flames that rise from it.

    c, X, Y, Z = above_hand(F)              # over the open right hand: X to the right page, Y out of the pages, Z to the head of the page
    open_tome(F, (c, X, Y, Z), cover="Purple", metal_="Silver", paper="Paper")
"""
from surfaces import *  # noqa: F401,F403


def above_hand(F, height=0.105, ahead=0.045, tilt=0.0, bone="weapon"):
    """Frame of a book over an open hand whose palm looks along the bone's +Y and whose fingers point along its +Z. tilt: degrees the head
    of the page is raised."""
    o, W = F.bones[bone]
    x, y, z = W[:, 0], W[:, 1], W[:, 2]
    if tilt:
        m = rot(x, -tilt)
        y, z = m @ y, m @ z
    return o + W[:, 1] * height + W[:, 2] * ahead, np.cross(y, z), y, z


def open_tome(F, frame, page=(0.098, 0.150), rise=24, stack=0.026, region="weapon", cover="Cover", paper="Paper", metal_="Gold", corner=0.030, leaves=2, emblem=None, name="tome", ink=None, **k):
    """page: width and height of a page. rise: degrees the covers stand up from flat. stack: thickness of each half.
    leaves: loose pages on top. ink: material of the written lines. emblem: raised strokes on the outside of both covers,
    [([(share of the width, share of the height), ..], width)], from (0, -0.5) at the spine's foot to (1, 0.5)."""
    c, X, Y, Z = (np.asarray(q, float) for q in frame)
    w, h = page
    r = D(rise)
    put = lambda x, y, z: c + X * np.asarray(x)[..., None] + Y * np.asarray(y)[..., None] + Z * np.asarray(z)[..., None]

    def slab(tag, mat, sec, z0, z1, crease=30, tint=None, flip=False):
        """Prism over a closed outline of (x, y) points, from z0 to z1."""
        sec = np.array(sec, float)
        G = np.stack([put(sec[:, 0], sec[:, 1], 0 * sec[:, 0] + z) for z in (z0, z1)])
        P = grid_tris(G, wrap_u=True)
        n = len(sec)
        mid = put(*(np.array([v]) for v in (*sec.mean(0), (z0 + z1) / 2)))[0]
        side = np.roll(G, -1, 1) - G
        out = np.cross(side, np.broadcast_to(Z, side.shape))
        area = np.sum(sec[:, 0] * np.roll(sec[:, 1], -1) - np.roll(sec[:, 0], -1) * sec[:, 1])
        ref = grid_tris(np.broadcast_to(out * np.sign(area) * np.sign(np.cross(X, Y) @ Z), G.shape), wrap_u=True)
        P = facing(P, ref)
        # Ends as strips between the upper and the lower half of the outline.
        caps = []
        for g, d in ((G[0], -Z), (G[1], Z)):
            i, j = 0, n - 1
            while j - i > 1:
                caps.append((g[[i, i + 1, j]], d))
                if j - 1 > i + 1:
                    caps.append((g[[i + 1, j - 1, j]], d))
                i, j = i + 1, j - 1
        C = np.array([q for q, _ in caps])
        C = facing(C, np.array([np.broadcast_to(d, (3, 3)) for _, d in caps]))
        P = np.concatenate([P, C])
        F.add(name + tag, region, mat, P, corner_normals(P, crease), None, None if tint is None else np.broadcast_to(np.array(tint, float), P.shape), **k)
        return mid
    t = 0.0075
    u = np.linspace(0, 1, 9)
    for s in (1, -1):
        # The cover: straight, from the spine outwards and up. along(q, o): share of its width, height above it.
        a, n = np.array([math.cos(r), math.sin(r)]), np.array([-math.sin(r), math.cos(r)])
        root = np.array([0.012, 0.0])
        W_ = w + 0.010
        along = lambda q, o: (root + a * q * W_ + n * o) * [s, 1]
        slab("_cover", cover, [along(0, 0), along(1, 0), along(1, t), along(0, t)], -h / 2 - 0.007, h / 2 + 0.007)
        for way, wide in emblem or ():
            q = even(np.array([(u_, v_, 0.0) for u_, v_ in way], float), np.linspace(0, 1, 9))
            g = np.array([along(v[0], -0.0004) for v in q])
            m = put(*(np.array([v]) for v in (-math.sin(r) * s, math.cos(r), 0.0)))[0] - c
            F.add(name + "_emblem", region, metal_, *sweep(put(g[:, 0], g[:, 1], q[:, 1] * h), bar(wide, 0.0045, 0.3), -unit(m), scale=np.interp(np.linspace(0, 1, 9), [0, 0.3, 0.7, 1], [0.7, 1.0, 0.7, 0.06]), crease=50), **k)
        # The pages: a hump next to the fold, then down to the fore edge.
        hump = stack * np.interp(u, [0, 0.08, 0.22, 0.42, 0.70, 1], [0.16, 0.72, 1.10, 1.22, 1.10, 0.92])
        lay = lambda q, f: along(q * w / W_, t) + np.array([-math.sin(r) * s, math.cos(r)]) * f
        for i, (lo, hi, out) in enumerate(((0.0, 0.36, 1.0), (0.36, 0.70, 0.975), (0.70, 1.0, 0.95))):  # three packets whose fore edges step back
            top = [lay(q * out, m * hi) for q, m in zip(u, hump)]
            low = [lay(q * out, m * lo) for q, m in zip(u[::-1], hump[::-1])] if lo else [lay(out, 0), lay(0, 0)]
            slab("_pages", paper, top + low, -h / 2 + 0.0012 * i, h / 2 - 0.0012 * i, 24, (1.0 - 0.10 * (2 - i),) * 3)
        for i in range(leaves):  # loose pages that curl
            g = np.array([lay(q * (0.90 - 0.06 * i), m * (1.03 + 0.03 * i) + 0.0016 + (0.005 + 0.008 * i) * q ** 3) for q, m in zip(u, hump)])
            z = np.array([-1, 1]) * (h / 2 - 0.004 - 0.003 * i)
            G = np.stack([put(g[:, 0], g[:, 1], 0 * g[:, 0] + q) for q in z])
            P, N = sheet(G, 0.0012, center=put(*(np.array([v]) for v in (g[:, 0].mean(), -0.2, 0)))[0], crease=60)
            F.add(name + "_leaf", region, paper, P, N, **k)
        if ink:
            for j in range(5):
                z = h * (0.32 - 0.16 * j)
                v = np.linspace(0.20, 0.80 if j < 4 else 0.55, 5)
                g = np.array([lay(q * 0.88, np.interp(q, u, hump) * (1.03 + 0.03 * max(leaves - 1, 0)) + 0.0032 + (0.005 + 0.008 * max(leaves - 1, 0)) * q ** 3) for q in v])
                F.add(name + "_ink", region, ink, *sweep(put(g[:, 0], g[:, 1], 0 * v + z), half_round(0.0050, 0.0010, 3), Y, crease=70), **k)
        # Metal corners round the cover.
        for z in (1, -1):
            e, d, m = 0.0025, corner, z * (h / 2 + 0.007)
            q0 = 1 - d / W_
            for a0, a1, b0, b1 in ((q0, 1.0, m - z * d * 0.42, m + z * e), (1 - d * 0.42 / W_, 1.0, m - z * d, m - z * d * 0.42)):
                slab("_corner", metal_, [along(a0, -e), along(a1 + e / W_, -e), along(a1 + e / W_, t + e), along(a0, t + e)], min(b0, b1), max(b0, b1))
    # The spine: a half round trough between the covers.
    q = np.linspace(np.pi, 2 * np.pi, 9)
    R = 0.0165
    outer = [(R * math.cos(v), R * 0.80 * math.sin(v) + 0.004) for v in q]
    inner = [(R * 0.55 * math.cos(v), R * 0.35 * math.sin(v) + 0.006) for v in q[::-1]]
    slab("_spine", cover, outer + inner, -h / 2 - 0.007, h / 2 + 0.007, 50)
    for z in (-1, 1):
        m = z * (h / 2 + 0.0075)
        slab("_cap", metal_, [(x * 0.92, y + 0.0035) for x, y in outer] + [(x * 0.9, y + 0.006) for x, y in inner], min(m, m - z * 0.010), max(m, m - z * 0.010), 50)


def flames(F, frame, paths, mat="Flame", core=None, region="weapon", steps=12, thick=0.42, name="flame", **k):
    """Fire drawn as tongues. frame as for open_tome; paths: [(half width, [(x, y), ..]), ..] from the foot to the tip, x along the book's X,
    y out of the pages, or (x, y, z) with z along its Z. core: second material that shows as a bright vein on both faces."""
    c, X, Y, Z = (np.asarray(q, float) for q in frame)
    for w, way in paths:
        q = np.array([c + X * p[0] + Y * p[1] + Z * (p[2] if len(p) > 2 else 0.0) for p in way])
        P, N = lock(q, w, w * thick, normals=Z, steps=steps, sides=5, root=0.45, belly=0.30, point=1.25, flat=1.0)[:2]
        F.add(name, region, mat, P, N, ao=0.0, **k)
        if core:
            for s in (1, -1):
                fine = even(q, np.linspace(0.02, 0.66, 7)) + Z * s * w * thick * 0.55
                P, N = lock(fine, w * 0.52, w * thick * 0.62, normals=Z * s, steps=8, sides=4, root=0.45, belly=0.35, point=1.3)[:2]
                F.add(name + "_core", region, core, P, N, ao=0.0, **k)


def loose_hand(F, s, mat="Skin", scale=1.0, curl=1.7, **k):
    """parts_magic.open_hand for an arm that holds nothing: it hangs in line with the forearm, half curled, the palm to the body."""
    from parts_magic import open_hand
    wr, fa = F.forearm_frame(s)[1:3]
    y = v3(-s, 0, -0.25)
    y = unit(y - fa * (y @ fa))
    kept = F.bones["weapon"]
    F.bones["weapon"] = (wr, np.stack([np.cross(y, fa), y, fa], 1))
    open_hand(F, s, mat, scale, curl=curl, **k)
    F.bones["weapon"] = kept
