"""Ice for the duel fighters: crystals whose facets are painted, a blade of ice, a cape in two tails.

    ice_picture(F, "ice_king_ice.png", "drawn/blade_ice_king.png", OUTLINE, middle=(74, 76))
    shard(F, "spike", "head", foot, tip, front, w=.02, d=.012)
    stone(F, "gem", "torso", "Ice", c, n, up, .02, .03, .012, "Silver")
    ice_blade(F, OUTLINE, scale=.00086, hand=745)

The material is an ordinary painted one: everything is opaque, the depth of the ice is in the picture. The picture has seven
columns with one triangle each (three tones for spikes, four for cut stones) and the drawn blade on the right.
"""
from PIL import Image

from surfaces import *  # noqa: F401,F403

W, H, COL, FACETS = 1024, 512, 116, 7
BLADE = COL * FACETS / W  # the blade fills the rest of the picture
WHITE = (1.0, 1.0, 1.0)


def _mix(a, b, t):
    return np.asarray(a, float) * (1 - t[..., None]) + np.asarray(b, float) * t[..., None]


def ice_picture(F, target, blade, outline, middle, tones=None):
    """blade: cut of the drawn sheet; outline: (row, half width) of the blade in its pixels; middle: its column at the first and last row."""
    rgb = lambda c: np.array([int(c[i:i + 2], 16) for i in (1, 3, 5)]) / 255
    # Foot, middle, tip and the deep zone at the foot; for the cut stones: outside, inside.
    spikes = tones or (("#8ecdf2", "#c3e4f8", "#eef8fe", "#6db9ea"), ("#70b2e3", "#9dc9ef", "#d5ecfa", "#4f9edb"), ("#86bfe6", "#a9d0ee", "#cfe6f6", "#6aaade"))
    stones = (("#d2f1fd", "#8fd9fb"), ("#93d8fa", "#4fb9f2"), ("#4aaeea", "#2683cd"), ("#62bff2", "#3396dc"))
    v, u = np.meshgrid((np.arange(H) + .5) / H, (np.arange(COL) + .5) / COL, indexing="ij")
    half = np.maximum(v * .5, 1e-3)
    x = (u - .5) / half  # -1 .. 1 between the two edges of the facet, the tip at the top
    out = []
    for low, mid, top, deep in spikes:
        up = 1 - v
        c = _mix(_mix(np.broadcast_to(rgb(low), v.shape + (3,)), rgb(mid), smoothstep(0, .5, up)), rgb(top), smoothstep(.45, 1, up))
        line = .26 + .17 * np.clip(x, -1.2, 1.2)  # the deep zone climbs towards the ridge
        c = _mix(c, rgb(deep), .54 * smoothstep(.016, -.016, up - line) * (1 - .5 * smoothstep(.1, 0, up)))
        c = _mix(c, WHITE, .25 * np.exp(-((up - line) / .012) ** 2))
        far = (1 - np.abs(x)) * half
        c = _mix(c, WHITE, .90 * np.exp(-np.maximum(far, 0) / .030))
        out.append(c)
    for a, b in stones:
        c = _mix(np.broadcast_to(rgb(b), v.shape + (3,)), rgb(a), smoothstep(.15, 1, v))
        far = (1 - np.abs(x)) * half
        c = _mix(c, WHITE, .80 * np.exp(-np.maximum(far, 0) / .022))
        c = _mix(c, WHITE, .35 * smoothstep(.95, 1, v))
        out.append(c)
    a = np.asarray(Image.open(F.picture(blade)).convert("RGB"), float) / 255
    r = np.linspace(outline[0][0], outline[-1][0], H)
    m, w = np.interp(r, [r[0], r[-1]], middle), np.interp(r, *np.array(outline, float).T)
    n = W - COL * FACETS
    z = np.linspace(-1, 1, n) * max(q[1] for q in outline)
    inside = np.sign(z)[None] * np.minimum(np.abs(z)[None], np.maximum(w - 2.0, 0)[:, None])  # beside the blade its edge goes on
    q, p = np.clip(m[:, None] + inside, 0, a.shape[1] - 1.01), np.clip(np.broadcast_to(r[:, None], inside.shape), 0, a.shape[0] - 1.01)
    i, j = p.astype(int), q.astype(int)
    f, g = (p - i)[..., None], (q - j)[..., None]
    out.append((a[i, j] * (1 - g) + a[i, j + 1] * g) * (1 - f) + (a[i + 1, j] * (1 - g) + a[i + 1, j + 1] * g) * f)
    Image.fromarray((np.clip(np.concatenate(out, 1), 0, 1) * 255).astype(np.uint8)).save(F.picture(target), optimize=True)


def _spot(column, u, v):
    e = .012
    return [(column + e + (1 - 2 * e) * u) * COL / W, e + (1 - 2 * e) * v]


def facets(corners, tip, tones, inner, center):
    """Triangles from pairs of neighbouring corners to the tip. inner: the corners whose edge is a ridge."""
    P, uv = [], []
    for k, tone in enumerate(tones):
        i, j = k, (k + 1) % len(corners)
        a, b = (i, j) if j in inner else (j, i)  # the ridge lies at the right end of the picture
        t = [corners[a], corners[b], tip]
        q = [_spot(tone, 0, 1), _spot(tone, 1, 1), _spot(tone, .5, 0)]
        if np.dot(np.cross(t[1] - t[0], t[2] - t[0]), (t[0] + t[1] + t[2]) / 3 - center) < 0:
            t, q = t[::-1], q[::-1]
        P.append(t), uv.append(q)
    return np.array(P), np.array(uv)


def shard(F, name, region, foot, tip, n, w, d, drop=0.0, back=0.7, mat="Ice", place=None, **k):
    """Spike of ice with four facets. foot: middle of its base; n: where its ridge looks; w: half width; d: how far the ridge stands
    out; drop: how much lower the ridge starts, as on a rounded plate; place: from another space (H.place)."""
    foot, tip = np.asarray(foot, float), np.asarray(tip, float)
    y = unit(tip - foot)
    n = unit(np.asarray(n, float) - y * (np.asarray(n, float) @ y))
    x = np.cross(y, n)
    C = [foot - x * w, foot + n * d - y * drop, foot + x * w, foot - n * d * back]
    P, uv = facets(C, tip, (0, 1, 1, 2), (1, 3), (foot + tip) / 2)
    if place:
        P = place(P)
    F.add(name, region, mat, P, corner_normals(P, 5), uv, **k)


def crystal_on(F, name, region, c, n, up, w, h, depth, mat="Ice", low=1.0, place=None, **k):
    """Rhomb of four facets that sits on a band. low: its lower half is so much longer."""
    n = unit(n)
    y = unit(np.asarray(up, float) - n * (np.asarray(up, float) @ n))
    x = np.cross(y, n)
    c = np.asarray(c, float)
    C = [c + y * h, c + x * w, c - y * h * low, c - x * w]
    P, uv = facets(C, c + n * depth, (4, 5, 6, 3), (0, 2), c - n * depth)
    if place:
        P = place(P)
    F.add(name, region, mat, P, corner_normals(P, 5), uv, **k)


def stone(F, name, region, c, n, up, w, h, depth, setting="Silver", setting_w=0.007, mat="Ice", **k):
    """F.gem() with painted facets."""
    F.gem(name, region, setting, c, n, up, w * .9, h * .9, depth * .2, setting, setting_w + min(w, h) * .1, **k)
    crystal_on(F, name + "_ice", region, np.asarray(c, float) + unit(n) * depth * .15, n, up, w, h, depth, mat, **k)


def ice_blade(F, outline, scale, hand, thick=0.0115, mat="Ice"):
    """The drawn blade. outline: as in ice_picture(); scale: metres per pixel; hand: the row that lies in the hand."""
    wide = max(q[1] for q in outline)
    y0, y1 = outline[0][0], outline[-1][0]
    rows = np.array(outline, float)
    G, U = [], []
    for r, w in rows:
        k = min(1, w / (wide * .7))
        line = [(0.0008 * k, 1.0), (thick * .72 * k, .50), (thick * k, 0.0), (thick * .72 * k, -.50), (0.0008 * k, -1.0)]
        ring = line + [(-x, z) for x, z in line[::-1]]
        G.append([(x, (hand - r) * scale, z * max(w, .3) * scale) for x, z in ring])
        U.append([(BLADE + (1 - BLADE) * (.5 + .485 * z * w / wide), (r - y0) / (y1 - y0)) for x, z in ring])
    A = grid_tris(np.concatenate([F.wp(np.array(G)), np.array(U)], -1), wrap_u=True)
    P = A[..., :3]
    c = np.repeat(F.wp(np.stack([0 * rows[:, 0], (hand - rows[:, 0]) * scale, 0 * rows[:, 0]], -1))[:, None], 10, 1)
    mid = grid_tris(c, wrap_u=True)
    turn = (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * (P.mean(1) - mid.mean(1))).sum(1) < 0
    A[turn] = A[turn][:, ::-1]
    F.add("blade", "weapon", mat, A[..., :3], corner_normals(A[..., :3], 9), np.clip(A[..., 3:5], .002, .998))


def split_cape(F, mat, gap, width=(0.135, 0.215, 0.300), wrap=(62, 86, 100), depth=(0.060, 0.120, 0.150), z=(-0.075, -0.080, -0.085), top=None, hem=0.155,
               folds=3, fold=0.026, trim=None, nu=15, nv=10, tuck=0.35, thick=0.005, wave=0.012, shade=0.45, slant=0.0):
    """F.cape() in two tails. gap: how far each tail stays away from the middle at the top, half-way and at the hem, as a share of the
    half width; slant: how much lower the hem hangs at the inner edge. folds, nu: for each tail."""
    y_top = top if top is not None else F.j("cape_l_0")[1]
    for s in (1, -1):
        v = np.linspace(0, 1, nv) ** 0.95
        g = spline(np.array(gap, float), v)
        q, V = np.meshgrid(np.linspace(0, 1, nu), v)
        U = g[:, None] + (1 - g[:, None]) * q
        A, B, Z, X = (spline(np.array(i, float), V.ravel()).reshape(V.shape) for i in (wrap, depth, z, width))
        ridge = np.sqrt(np.sin(np.pi * (q * folds + .10 * np.sin(2.2 * V + 3 * q))) ** 2 + 0.012)
        grow = smoothstep(0.02, 0.9, V) ** 0.8
        R = 1 + (ridge - 0.62) * fold * (0.15 + 0.85 * grow) / np.maximum(B, 0.03)
        ph = np.radians(A) * U
        G = np.stack([s * X * R * np.sin(ph) / np.sin(np.radians(np.minimum(A, 90))), y_top + (hem - y_top) * V - 0.010 * (1 - ridge) * V + wave * np.cos(2 * ph) * V - slant * (1 - q) * V ** 3, Z - B * R * np.cos(ph)], -1)
        tone = 1 - shade * np.clip(1.15 - ridge * 1.25, 0, 1) * (0.35 + 0.65 * grow)
        F.cloth_on_chain("cape", mat, G, smoothstep(0.0, tuck, V), thick, trim, tone=tone)


def prismatic_ice(F, name, region, foot, tip, normal, width, depth, rise=.27, place=None, bed=None, **kw):
    """A short flared socket and four long faces meeting at a point.
    The socket is level by default. Pass bed for a sloping seat."""
    n = unit(normal)
    x = unit(np.cross((0, 1, 0), n))
    axis = tip - foot
    corners = np.array([-x * width, n * depth, x * width, -n * depth])
    if bed is not None:
        # Tilt the socket to the tangent of the shoulder shell.
        corners[:,1] = corners @ bed
    rim = foot + axis * rise + corners
    base = foot + corners * .72
    upper, tex = facets(rim, tip, (0, 1, 2, 0), (1, 3), foot + axis * rise)
    wall = []
    uv = []
    for i in range(4):
        j = (i + 1) % 4
        tone = (1, 2, 1, 0)[i]
        wall.extend([[base[i], base[j], rim[j]], [base[i], rim[j], rim[i]]])
        a, b, c, d = [_spot(tone, u, v) for u, v in ((0,1),(1,1),(.84,.69),(.16,.69))]
        uv.extend([[a,b,c],[a,c,d]])
    bottom, bt = facets(base, foot - v3(0,.002,0), (2,1,2,1), (1,3), foot)
    P = np.concatenate([upper, wall, bottom])
    F.add(name, region, "Ice", place(P) if place else P, corner_normals(P, 3),
          np.concatenate([tex, uv, bt]), **kw)
