"""Finery of a dancer: suns with waving rays, a tied tail of round tufts, engraved bands, coins on a chain, bare shoulders,
clogs, a sabre, and patterns taken from the drawn sheet and printed on cloth. Functions with the Fighter first."""
from PIL import Image, ImageDraw, ImageFilter

from parts_finery import ball_mesh
from parts_props import curved_blade, turned_piece
from surfaces import *  # noqa: F401,F403


RIDGE = np.array([(1.0, 0.0), (0.0, 1.0), (-1.0, 0.0)])  # the leanest border: four triangles a step


# ---------------------------------------------------------------- patterns from the drawing

def printed_cloth(source, target, ground, tiles, middle, soles, metre, size=1024, reach=0.22, light=1.0):
    """Picture for printed cloth: the golden ornaments of the drawn front view on a plain ground.

    tiles: {name: (x0, x1, y0, y1, u, v, [polygon, ...])}: a window of the drawing in metres of the model, the pixel of its upper left
    corner in the picture, and the outlines round the ornaments that count (golden borders are modelled, leave them out).
    middle, soles: pixel column and row of the drawing that are x = 0 and y = 0; metre: metres per pixel.
    Returns {name: function(points) -> uv} for print_on()."""
    d = Image.open(source).convert("RGB")
    g = np.array([int(ground[i:i + 2], 16) for i in (1, 3, 5)]) / 255
    out = np.broadcast_to(g, (size, size, 3)).copy()
    maps = {}
    zoom = size / 1024 * 2.6  # pixels of the picture for one of the drawing
    for name, (x0, x1, y0, y1, u, v, polys) in tiles.items():
        w, h = int((x1 - x0) / metre * zoom), int((y1 - y0) / metre * zoom)
        a = np.asarray(d.transform((w, h), Image.AFFINE, (1 / zoom, 0, middle + x0 / metre, 0, 1 / zoom, soles - y1 / metre), Image.BICUBIC), float) / 255
        m = Image.new("L", (w, h), 0)
        for q in polys:
            ImageDraw.Draw(m).polygon([((x - x0) / metre * zoom, (y1 - y) / metre * zoom) for x, y in q], fill=255)
        m = np.asarray(m.filter(ImageFilter.GaussianBlur(1.2)), float) / 255
        gold = (smoothstep(reach, reach + 0.16, (a[..., 0] + a[..., 1]) / 2 - a[..., 2] * 0.9) * m)[..., None]
        out[v:v + h, u:u + w] = g * (1 - gold) + np.clip(a * light, 0, 1) * gold

        def to_uv(P, box=(x0, x1, y0, y1), at_=(u, v), wh=(w, h)):
            s = np.clip((P[..., 0] - box[0]) / (box[1] - box[0]), 0.004, 0.996)
            t = np.clip((box[3] - P[..., 1]) / (box[3] - box[2]), 0.004, 0.996)
            return np.stack([(at_[0] + s * wh[0]) / size, (at_[1] + t * wh[1]) / size], -1)
        maps[name] = to_uv
    Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(target, optimize=True)
    print(target)
    return maps


def print_on(F, name, to_uv, mirror=False, where=None):
    """Lays a window of printed_cloth() on the parts called `name`, seen from the front. mirror: the other half shows it the
    other way round; where(points): only these triangles."""
    for p in F.M.parts:
        if p["name"] == name:
            P = p["P"].astype(float)
            uv = to_uv(np.stack([np.abs(P[..., 0]) if mirror else P[..., 0], P[..., 1]], -1))
            if where is not None:
                uv = np.where(where(P.mean(1))[:, None, None], uv, 0.004)
            p["uv"] = uv.astype(np.float32)


# ---------------------------------------------------------------- suns

def ray(F, c, n, way, r0, r1, w, h=None, bend=0.0, wave=0.0, mat="Gold", region="torso", name="ray", steps=7, **k):
    """One ray of a sun from the distance r0 to r1. wave: how far it winds to both sides."""
    n, t = unit(n), np.linspace(0, 1, steps)
    d = unit(np.asarray(way, float) - n * (np.asarray(way, float) @ n))
    x = np.cross(n, d)
    path = c + d * (r0 + (r1 - r0) * t)[:, None] + x * (wave * np.sin(t * 5.6) + bend * t * t)[:, None]
    F.add(name, region, mat, *sweep(path, half_round(w, h or w * 0.55, 4), n, scale=np.interp(t, [0, 0.25, 0.75, 1], [0.80, 1.0, 0.62, 0.10]), crease=40), **k)


def sun(F, c, n, up, r, rays, mat="Gold", region="torso", name="sun", face=True, **k):
    """Round medal with rays. rays: (degrees from `up` to the fighter's left, length from the middle, width, wave)."""
    c, n = np.asarray(c, float), unit(n)
    y = unit(np.asarray(up, float) - n * (np.asarray(up, float) @ n))
    for a, ln, w, wave in rays:
        ray(F, c, n, rot(n, a) @ y, r * 0.86, ln, w, wave=wave, mat=mat, region=region, name=name + "_ray", **k)
    F.add(name, region, mat, *dome(c + n * r * 0.10, n, r, r * 0.30, 18, 2), **k)
    x = np.cross(y, n)
    q = np.linspace(0, 2 * np.pi, 20, endpoint=False)[:, None]
    F.add(name + "_rim", region, mat, *sweep(c + n * r * 0.20 + (x * np.cos(q) + y * np.sin(q)) * r * 0.93, round_profile(5) * r * 0.13, n, closed=True, crease=70), **k)
    if face:  # curls in relief on the medal
        for s in (1, -1):
            for pts in (((.10, -.62), (.20, -.30), (.46, -.24), (.56, -.02), (.34, .06)), ((.12, .20), (.36, .24), (.46, .46), (.24, .54))):
                p = np.array([c + x * u * s * r + y * v * r + n * r * (0.10 + 0.30 * math.sqrt(max(0, 1 - u * u - v * v)) + 0.02) for u, v in pts])
                F.add(name + "_curl", region, mat, *sweep(spline(p, np.linspace(0, 1, 7)), half_round(r * 0.13, r * 0.09, 3), n, scale=np.array([.6, .9, 1, 1, 1, .8, .4])), **k)


# ---------------------------------------------------------------- hair

def tuft(F, c, r, h, mat="Hair", region="dyn:hairtail0", ribs=11, tip=0.0, strip=1, strips=8, squash=1.0, name="tuft", **k):
    """Round bulge of a tied tail, ribbed like a pumpkin. h: half its height; tip: length of the point it runs out to instead of a lower end."""
    c = np.asarray(c, float)
    a = np.linspace(0, 2 * np.pi, ribs * 2, endpoint=False)
    rows = [(1.0, .42), (.86, .72), (.58, .93), (.20, 1.0), (-.20, .98), (-.58, .86), (-.86, .64), (-1.0, .42)]
    if tip:
        rows = [(1.0, .42), (.84, .74), (.52, .95), (.12, 1.0), (-.34, .90), (-.80, .68), (-1.0 - tip * .35 / h, .42), (-1.0 - tip * .72 / h, .19), (-1.0 - tip / h, .01)]
    G, C = [], []
    for v, q in rows:
        rr = r * q * (1 - 0.085 * np.tile([0, 1], ribs))
        G.append(np.stack([c[0] + np.sin(a) * rr, 0 * a + c[1] + v * h, c[2] + np.cos(a) * rr * squash], -1))
    G = np.array(G)
    t = np.linspace(0.12, 0.88, len(rows))
    side = np.abs((np.arange(ribs * 2 + 1) % 2) * 0.80 - 0.12)
    U = np.stack([np.broadcast_to((strip + 0.5 + side * 0.44) / strips, (len(rows), ribs * 2 + 1)), np.broadcast_to(t[:, None], (len(rows), ribs * 2 + 1))], -1)
    A = grid_tris(np.concatenate([np.concatenate([G, G[:, :1]], 1), U], -1))
    P = A[..., :3]
    if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * (P.mean(1) - c) * [1, 0.2, 1]).sum() < 0:
        A = A[:, ::-1]
        P = A[..., :3]
    F.add(name, region, mat, P, corner_normals(P, 70), A[..., 3:], **k)


def hang(F, region, y0, y1):
    """Parts of a hanging chain sit still at the height y0 and swing freely from y1 down."""
    for p in F.M.parts:
        if p["region"] == region:
            p["share"] = smoothstep(y0, y1, p["P"][..., 1]).astype(np.float32)


def engraved_band(F, c, axis, r, h, mat="Gold", region="dyn:hairtail0", zigs=9, sides=18, squash=1.0, name="band", **k):
    """Broad ring with two raised rims and a wave between them."""
    rows = [(r * .92, -h * .5), (r * 1.10, -h * .42), (r * 1.00, -h * .24), (r * 1.00, h * .24), (r * 1.10, h * .42), (r * .92, h * .5)]
    turned_piece(F, name, region, mat, rows, c, axis, sides=sides, crease=40, **k)
    if zigs:
        a = unit(axis)
        x = unit(np.cross(a, v3(0, 0, 1) if abs(a[2]) < 0.9 else v3(1, 0, 0)))
        z = np.cross(x, a)
        q = (np.arange(zigs * 2) + 0.5) * np.pi / zigs
        o = x * np.cos(q)[:, None] + z * np.sin(q)[:, None]
        F.add(name + "_wave", region, mat, *sweep(np.asarray(c, float) + o * r * 1.005 + a * (h * 0.15 * np.sin(q * zigs))[:, None], RIDGE * [h * 0.075, r * 0.07], o, closed=True, crease=60), **k)


# ---------------------------------------------------------------- body

def bare_arm(F, s, r=(0.041, 0.033, 0.033, 0.026), to=0.90, neck=(0.040, 0.812, -0.020), slope=(0.022, 0.018), mat="Skin", tris=420, uv=0.004):
    """Bare arm whose shoulder runs on into the neck without a seam."""
    t = TAG[s]
    sh, el, wr = F.j("uarm_" + t), F.j("farm_" + t), F.j("hand_" + t)
    root = v3(neck[0] * s, neck[1], neck[2])

    def f(p):
        d = join(bone(p, sh, el, r[0], r[1]), bone(p, el, el + (wr - el) * to, r[2], r[3]), 0.02)
        return join(d, bone(p, sh + v3(-0.010 * s, 0.004, 0), root, *slope), 0.030)
    q = np.array([sh, el, wr, root])
    P, N = field_mesh(f, q.min(0) - 0.055, q.max(0) + 0.055, 0.0050, tris)
    F.add("sleeve", "sleeve", mat, P, N, np.full(P.shape[:2] + (2,), uv), side=t)


def halter(F, mat="Cloth", front=(), back=(), low=0.742, bottom=0.585, off=0.0045, trim=("Gold", 0.0085, 0.0045), rows=9, nu=15):
    """Closed top that leaves the shoulders free. front, back: (height, half width) of its edge from the neck to below the arm."""
    T = F.T

    def turn(y, x, behind):  # the angle at which the body is x wide at the height y
        a = np.linspace(np.pi, np.pi / 2, 200) if behind else np.linspace(0, np.pi / 2, 200)
        return float(np.interp(x, T.at(np.full(200, y), a)[:, 0], a))
    edge = {}
    for nm, spec, mid in (("front", front, 0.0), ("back", back, np.pi)):
        y0 = np.array(sorted(spec))
        y = np.linspace(y0[-1, 0], low - 0.004, rows)
        a = np.array([turn(v, float(np.interp(v, y0[:, 0], y0[:, 1])), mid > 0) for v in y])
        G = np.array([T.on(np.full(nu, v), np.linspace(-w, w, nu) if mid == 0 else np.linspace(w, 2 * np.pi - w, nu), off)[0] for v, w in zip(y, a)])
        F.add("top", "torso", mat, *sheet(G, 0.004, crease=60, center=(0, 0.78, F.T.z), back=False))
        edge[nm] = (y, a)
    F.tube("top_low", "torso", mat, [T.on(np.full(30, y), np.linspace(0, 2 * np.pi, 30, endpoint=False), off)[0] for y in np.linspace(low, bottom, 7)])
    for s in (1, -1):
        (yf, af), (yb, ab) = edge["front"], edge["back"]
        k = np.linspace(0, 1, 7)[1:-1]
        y = np.concatenate([yf[:-1], low + 0.004 * np.abs(2 * k - 1), yb[:-1][::-1]])
        a = np.concatenate([af[:-1], af[-2] + (ab[-2] - af[-2]) * k, ab[:-1][::-1]])
        p, n = T.on(y, a * s, off + 0.0005)
        F.add("top_trim", "torso", trim[0], *sweep(p, half_round(trim[1], trim[2], 4, foot=0.4), n, crease=60))


def coins(F, line, normals, spots, r=0.0145, drop=0.016, mat="Gold", region="torso", name="coin", **k):
    """Round coins under a chain. spots: shares of the line where they hang."""
    t = np.linspace(0, 1, len(line))
    for q in spots:
        p, n = (np.array([np.interp(q, t, np.asarray(m)[:, i]) for i in range(3)]) for m in (line, normals))
        c = p - v3(0, drop + r, 0) + n * 0.004
        F.add(name, region, mat, *dome(c, n, r * 0.84, r * 0.22, 10, 1), **k)
        x = unit(np.cross(v3(0, 1, 0), n))
        a = np.linspace(0, 2 * np.pi, 11, endpoint=False)[:, None]
        F.add(name + "_rim", region, mat, *sweep(c + (x * np.cos(a) + np.cross(n, x) * np.sin(a)) * r * 0.90, RIDGE * r * [0.22, 0.30], n, closed=True, crease=80), **k)
        F.add(name + "_link", region, mat, *sweep([p + n * 0.004, c + v3(0, r * 0.9, 0)], round_profile(4) * 0.0026, n), **k)


def clog(F, s, size=(1.24, 1.0, 1.0), mat="Gold", skin="Skin", turn=7.0, tris=420):
    """Closed shoe with a thick sole that leaves the instep free."""
    t = TAG[s]
    an = F.j("foot_" + t)
    m, ground, k = rot((0, 1, 0), turn * s), an * v3(1, 0, 1), np.array(size, float)
    F.boot(s, size, turn=turn, mat=mat, sole=mat, toe=None, shaft=-0.045, tris=tris, seams=False)
    place = lambda p: (np.asarray(p, float) * k) @ m.T + ground
    a = np.linspace(0, 2 * np.pi, 16, endpoint=False)
    G = np.array([an + v3(0, y - an[1], z) + np.stack([np.sin(a) * rx, 0 * a, np.cos(a) * rz], -1) for y, rx, rz, z in ((.185, .036, .038, 0), (.120, .040, .042, .002), (.096, .046, .054, .010), (.070, .050, .070, .020))])
    P = grid_tris(G, wrap_u=True)
    P = facing(P, grid_tris(G - G.mean(1, keepdims=True), wrap_u=True))
    F.add("ankle", "boot", skin, P, corner_normals(P, 80), np.full(P.shape[:2] + (2,), 0.004), side=t)
    q = np.linspace(-1, 1, 11)  # the edge of the shoe over the instep
    e = place(np.stack([q * 0.044, 0.086 - 0.030 * np.abs(q) ** 2.2, 0.052 - 0.055 * np.abs(q) ** 1.6], -1))
    F.add("shoe_edge", "foot", mat, *sweep(e, round_profile(5) * 0.0052, unit(e - place((0, 0.03, 0.0)))), side=t)


# ---------------------------------------------------------------- sabre

def sabre(F, tip=0.500, guard=0.052, butt=-0.100, width=0.034, bend=0.085, steel="Steel", gold="Gold", wrap="Leather", gem="Ruby"):
    """Curved sword with a jewelled cross guard and a round pommel; the edge is on the outside of the curve."""
    F.grip(butt + 0.020, guard - 0.008, 0.0125, wrap, pitch=0.0165)
    F.lathe("pommel", gold, [(0.010, butt + 0.024), (0.0155, butt + 0.021), (0.0150, butt + 0.012), (0.0120, butt + 0.008)], 12)
    F.add("pommel_ball", "weapon", gold, *ball_mesh(F.wp((0, butt - 0.006, 0)), 0.0185, 12, 7))
    F.guard(0.074, top=(0.082, 0.064, 0.060, 0.072), low=(0.034, 0.042, 0.040, 0.050), deep=(0.0160, 0.0120, 0.0100), mat=gold, gem=gem, gem_y=0.060, gem_size=(0.0100, 0.0155))
    b, h = width / 2, tip - guard
    curved_blade(F, [(guard + 0.010, -b), (guard + h * 0.30, -b + 0.012), (guard + h * 0.62, -b - bend * 0.02), (guard + h * 0.86, -b - bend * 0.46), (tip, -b - bend)], [width * 0.90, width, width * 1.08, width * 0.86, 0.0], thick=0.0065, mat=steel, steps=18)
