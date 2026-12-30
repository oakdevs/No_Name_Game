"""Robes and long skirts: stand-up collars, bell sleeves, mantles, panels that hang from chains.

A skirt with region "gown:coat" hangs from the chains coat0, coat1, .. of the skeleton table (see gown_chains): about
half of it follows the legs, the rest swings like the cape and is kept off the legs by the duel.
"""
from surfaces import *  # noqa: F401,F403


def gown_chains(tag, angles, y0, y1, r0, r1, z=0.0, joints=4, bulge=0.0):
    """Entries for the "chains" of the skeleton table: one hanging line per angle (degrees from the front to the left)."""
    out = {}
    for i, a in enumerate(angles):
        s, c = math.sin(D(a)), math.cos(D(a))
        pts = [((r0[0] + (r1[0] - r0[0]) * v + bulge * math.sin(math.pi * v)) * s, y0 + (y1 - y0) * v, (r0[1] + (r1[1] - r0[1]) * v + bulge * math.sin(math.pi * v)) * c + z) for v in (0, 0.5, 1)]
        out[f"{tag}{i}"] = ("hips", joints, pts)
    return out


def collar(F, rows, mat="Cloth", trim=("Gold", 0.0085, 0.0045), slit=16, count=33, region="chest", thick=0.006, name="collar", deep=0.0):
    """Stand-up collar, open by `slit` degrees on each side of the front. rows from top to bottom: (half width, front, back, height, z).
    deep: how much lower the opening runs at the bottom."""
    a = np.radians(np.linspace(slit, 360 - slit, count))
    G = []
    for x, f, b, y, z in rows:
        near = np.clip(np.cos(a), 0, 1) ** 6
        G.append(np.stack([x * np.sin(a), y - deep * near, np.where(np.cos(a) > 0, f, b) * np.cos(a) + z], -1))
    G = np.array(G)
    F.cloth(name, region, mat, G, thick, 70, (0, G[..., 1].mean(), rows[0][4]), (trim[0], "ltr", trim[1], trim[2]) if trim else None)
    return G


def bell_sleeve(F, s, r=(0.050, 0.052, 0.062, 0.078), mat="Robe", inner="Dark", to=0.90, sag=0.020, wrinkles=0.0022, cuff=("Gold", 0.026, 0.0065), band=None, tris=520, lining=0.10):
    """Wide sleeve from shoulder to wrist that opens like a bell. r: shoulder, elbow, middle of the forearm, opening; sag: how
    much lower the opening hangs under the arm; cuff: (material, width, height) of its border; band: a second one above, with its distance."""
    t = TAG[s]
    sh, el, wr = F.j("uarm_" + t), F.j("farm_" + t), F.j("hand_" + t)
    ua, fa = unit(el - sh), unit(wr - el)
    end = el + (wr - el) * to
    L = np.linalg.norm(end - el)
    down = unit(v3(0, -1, 0) - fa * -fa[1])
    if np.linalg.norm(np.cross(v3(0, 1, 0), fa)) < 0.3:
        down = unit(v3(0, 0, -1) + fa * fa[2])

    def f(p):
        upper = bone(p, sh - ua * 0.012, el, r[0], r[1])
        h = (p - el) @ fa
        c = el + fa * np.clip(h, 0, L)[..., None] + down * (sag * smoothstep(0, L, h))[..., None]
        rr = np.interp(h, [0, L * 0.5, L], r[1:])
        d = join(upper, np.linalg.norm(p - c, axis=-1) - rr, 0.022)
        if wrinkles:
            w = np.exp(-(((p - el) @ unit(ua + fa)) / 0.045) ** 2)
            d = d - wrinkles * w * np.sin(((p - el) @ unit(ua + fa) + 0.25 * (p[..., 2] - el[2])) * 2 * np.pi / 0.026)
        return np.maximum(d, h - L)

    pts = np.array([sh, el, end + down * sag])
    pad = max(r) + 0.02
    P, N = field_mesh(f, pts.min(0) - pad, pts.max(0) + pad, 0.0050, tris)
    c = P.mean(1)
    keep = (c - end) @ fa < -0.0012  # the opening stays open
    F.add("sleeve", "sleeve", mat, P[keep], N[keep], side=t)
    a = np.linspace(0, 2 * np.pi, 24, endpoint=False)
    x = down
    y = np.cross(fa, x)
    o = end + down * sag
    R = o + (x * np.cos(a)[:, None] + y * np.sin(a)[:, None]) * r[3]
    out = unit(R - o)
    # Inside: a dark funnel up to the arm.
    G = np.array([R - out * 0.003, el + (R - out * 0.012 - el) * (1 - lining / L * 0.6), el + fa * L * 0.35 + out * 0.030])
    q = grid_tris(G, wrap_u=True)
    q = facing(q, grid_tris(np.broadcast_to(-out, G.shape), wrap_u=True))
    F.add("sleeve_lining", "farm", inner, q, corner_normals(q, 80), side=t)

    def ring(m, w, h, back, q):
        P = o - fa * back + out * (np.interp(L - back, [0, L * 0.5, L], r[1:]) + 0.0005)[..., None] - down * sag * (1 - smoothstep(0, L, L - back))
        F.add("cuff", "farm", m, *rim(P, np.broadcast_to(-fa, P.shape), out, w, h, 0.003 if back == 0 else 0.0, closed=True, sink=0.006), side=t)
    if cuff:
        ring(*cuff, 0.0, 0)
    if band:
        ring(*band[:3], band[3], 1)
    return R


def mantle(F, rows, mat="Robe", trim=("Violet", 0.020, 0.0055), open_=0.0, folds=5, depth=0.006, nu=49, region="capelet", name="mantle", thick=0.006, calm=0.35, twist=0.0, fine=0, open_top=0.0):
    """Short cape over the shoulders with a pointed back and an opening in front that meets under a brooch.

    rows from the neck to the hem: (half width, front, back, height, front lift, back drop, side drop, z): front lift raises the edge
    in the middle of the front, back drop pulls it down to a point behind, side drop lets it hang lower over the arms.
    open_: degrees left free in the middle of the front at the hem, open_top: at the neck. fine: this many rows instead, so that the folds round the neck show.
    """
    if fine:
        rows = spline(np.array(rows, float), np.linspace(0, 1, fine))
    v = np.linspace(0, 1, len(rows))
    G = []
    for q, (x, f, b, y, up, down, side, z) in zip(v, rows):
        gap = open_top + (open_ - open_top) * q
        a = np.radians(np.linspace(gap + 0.5, 360 - gap - 0.5, nu))
        s, c = np.sin(a), np.cos(a)
        rear = np.clip(1 - np.abs(np.angle(np.exp(1j * (a - np.pi)))) / D(95), 0, 1) ** 1.15
        front = np.clip(1 - np.abs(np.angle(np.exp(1j * a))) / D(80), 0, 1) ** 1.1
        wave = np.sin(2 * np.pi * (folds * q ** 0.9 * 0.55 + 0.16 * np.sin(2 * a + 0.4) + twist * a)) * depth * math.sin(math.pi * min(q * 1.1, 1)) ** 0.7 * (calm + (1 - calm) * np.maximum(front, rear))
        p = np.stack([x * np.sign(s) * np.abs(s) ** 0.90, y + up * front - down * rear - side * np.abs(s) ** 2, np.where(c > 0, f, b) * np.sign(c) * np.abs(c) ** 0.92 + z], -1)
        out = unit(np.stack([s, 0 * s + 0.5, c], -1))
        G.append(p + out * wave[:, None])
    G = np.array(G)
    F.cloth(name, region, mat, G, thick, 80, (0, G[..., 1].mean() - 0.05, rows[0][7]), (trim[0], "lbr" if open_ else "b", trim[1], trim[2]) if trim else None)
    return G


def panel(F, name, region, mat, left, right, bulge=0.0, trim=None, nu=7, nv=9, thick=0.005, folds=0, fold=0.0, center=(0, 0.45, 0), point=0.0, **k):
    """Hanging strip between two edge lines (points from top to bottom). bulge: how far its middle stands out; point: a pointed hem."""
    t = np.linspace(0, 1, nv)
    a, b = spline(np.array(left, float), t), spline(np.array(right, float), t)
    u = np.linspace(0, 1, nu)
    G = a[:, None] * (1 - u)[None, :, None] + b[:, None] * u[None, :, None]
    c = np.asarray(center, float)
    out = unit((G - c) * [1, 0, 1])
    wave = bulge * np.sin(np.pi * u)[None] + fold * np.sin(np.pi * u * folds)[None] * t[:, None]
    G = G + out * wave[..., None]
    G[..., 1] -= point * (1 - np.abs(2 * u - 1))[None] * smoothstep(0.55, 1, t)[:, None]
    F.cloth(name, region, mat, G, thick, 60, center, trim, **k)
    return G


def cape_border(F, G, mat, edges, w, h, tuck=0.35, thick=0.005):
    """A second border on what F.cape() returned (its own trim has one material). tuck: as given to F.cape()."""
    share = np.broadcast_to(smoothstep(0.0, tuck, np.linspace(0, 1, G.shape[0]) ** 0.95)[:, None], G.shape[:2])
    line = G.mean(1)
    o = np.argsort(line[:, 1])
    n = surface_normals(G, (0, 0.45, 0.10))
    for path, inward, nn, closed in edge_path(G, n, edges):
        for q in (nn, -nn):
            P, N = rim(path - nn * thick * 0.5, inward, q, w, h + thick * 0.5, 0.0022, closed, sink=0.0)
            F.add("cape_border", "cape", mat, P, N, share=np.interp(P[..., 1], line[o, 1], share.mean(1)[o]))


def leave_away(F, name, gone):
    """Drops the triangles of the parts called `name` whose middle is somewhere gone(points) says, such as legs that nobody sees below a robe."""
    for p in F.M.parts:
        if p["name"] == name:
            keep = ~gone(p["P"].mean(1))
            for k in ("P", "N", "uv", "col", "share"):
                if p[k] is not None:
                    p[k] = p[k][keep]
