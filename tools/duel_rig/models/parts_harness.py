"""Leg plates and boots drawn for the side view: front and back have outlines of their own, read from the drawn profile."""
from parts import *


def shin(F, s, rows, upper, lower, trims=(("Gold", 0.0215, 0.0070), ("Gold", 0.0210, 0.0078)), mat="Steel", count=26, steps=6, keel=0.004, name="greave"):
    """Closed plate round the shin. rows: (height, half width, front, back) as distances from the line knee - ankle, any order.
    upper, lower: the edges as functions of the angle in degrees (0 ahead, 180 behind) that give the height."""
    t = TAG[s]
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    ph = np.linspace(0, 2 * np.pi, count, endpoint=False)
    a = np.degrees(np.abs(np.angle(np.exp(1j * ph))))
    R = np.array(sorted(rows), float)
    top, low = upper(a), lower(a)
    G = []
    for k in np.linspace(0, 1, steps):
        y = top + (low - top) * k
        x = np.interp(y, R[:, 0], np.arange(len(R))) / (len(R) - 1)
        w, f, b = [spline(R[:, i], x) for i in (1, 2, 3)]
        c = an + (kn - an) * np.clip((y - an[1]) / (kn[1] - an[1]), -0.5, 1.5)[:, None]
        z = np.cos(ph)
        G.append(np.stack([c[:, 0] + np.sin(ph) * w, y, c[:, 2] + np.where(z > 0, f + keel * np.exp(-(a / 11) ** 2), b) * z], -1))
    G = np.array(G)
    F.tube(name, "shin", mat, G, 45, 2, [(i, *q) for i, q in zip((0, -1), trims) if q], side=t)
    return G


def knee(F, s, up=0.062, down=0.060, round_=68, half=0.062, out=(0.080, 0.104, 0.062), high=0.004, trim=("Gold", 0.0125, 0.0060), mat="Steel", count=28):
    """Diamond cap that reaches round the knee, so that it is seen from the side too. round_: degrees to its side corners;
    half: half width there; out: how far it stands ahead of the joint at the upper tip, in the middle, at the lower tip."""
    t = TAG[s]
    kn = F.j("shin_" + t)
    h = np.linspace(0, 1, count // 4 + 1)
    # From the tip above to the corner at the side, and from there to the tip below: both bulge outwards a little.
    b = np.sin(np.pi * h)
    q1 = np.stack([h + 0.17 * b, high + (up - high) * (1 - h + 0.20 * b)], 1)
    q2 = np.stack([1 - h + 0.10 * b, high - (down + high) * (h + 0.10 * b)], 1)[1:]
    side = np.concatenate([q1, q2])
    line = np.concatenate([side, (side * [-1, 1])[-2:0:-1]])
    wide = half / np.sin(D(round_))

    def on(q):
        u, y = q[..., 0], q[..., 1]
        a = D(round_) * u
        z = np.interp(y, [-down, high, up], [out[2], out[1], out[0]])
        z = z - 0.10 * (np.abs(y - high) * (1 - np.abs(y - high) / np.where(y > high, up - high, down + high)))
        rear = wide * np.cos(D(round_))
        return kn + np.stack([np.sin(a) * wide, y, rear * 0.55 + (z - rear * 0.55) * (0.62 * (np.cos(a) - np.cos(D(round_))) / (1 - np.cos(D(round_))) + 0.38 * (1 - np.abs(u)))], -1)

    mid = np.array([0, high])
    G = on(mid + (line[None] - mid) * np.array([1.0, 0.80, 0.52, 0.25, 0.01])[:, None, None])
    ahead = unit(G - (kn - v3(0, 0, 0.02)))
    P = facing(grid_tris(G, wrap_u=True), grid_tris(ahead, wrap_u=True))
    F.add("knee_cap", "kneecap", mat, P, corner_normals(P, 30), side=t)
    n = unit(np.cross(np.roll(G[0], -1, 0) - np.roll(G[0], 1, 0), G[1] - G[0]))
    n = np.where((n * ahead[0]).sum(-1, keepdims=True) < 0, -n, n)
    inward = np.cross(n, unit(np.roll(G[0], -1, 0) - np.roll(G[0], 1, 0)))
    inward = np.where((inward * (G[1] - G[0])).sum(-1, keepdims=True) < 0, -inward, inward)
    F.add("knee_cap_trim", "kneecap", trim[0], *rim(G[0], inward, n, trim[1], trim[2], closed=True, sink=0.018), side=t)


def shoe(F, s, size=(1.0, 1.0, 1.0), turn=9.0, mat="Boot", sole="Sole", toe="Steel", shaft=0.160, thick=0.036, cap=((0.094, 0.104), (0.050, 0.030)), tris=580, cap_tris=230):
    """Heavy boot with a round steel toe over nearly half its length and a thick sole. size: width, height, length (1 = 0.146, up to
    the ankle, 0.245). cap: the seam of the toe cap seen from the side, (ahead of the ankle, height) above and below."""
    t = TAG[s]
    an = F.j("foot_" + t)
    ground = an * v3(1, 0, 1)
    m = rot((0, 1, 0), turn * s)
    k = np.array(size, float)
    into = lambda p: ((p - ground) @ m) / k
    place = lambda p: (np.asarray(p, float) * k) @ m.T + ground

    def body(q):
        d = join(bone(q, (0, 0.058, -0.034), (0, 0.056, 0.040), 0.055, 0.052), bone(q, (0, 0.075, -0.022), (0, shaft, 0.000), 0.055, 0.055), 0.034)
        return join(d, ball(q, (0, 0.048, 0.078), (0.065, 0.053, 0.069)), 0.030)

    def leather(p):
        q = into(p)
        e = q[..., 2] * 0.78 + q[..., 1] * 0.62
        d = body(q) - 0.0030 * smoothstep(0.024, 0.020, np.abs(e - 0.103)) * smoothstep(0.03, 0.05, q[..., 1])
        d = d - 0.0024 * smoothstep(-0.052, -0.058, q[..., 2] + 0.25 * (q[..., 1] - 0.05)) * smoothstep(0.112, 0.106, q[..., 1])
        return common(d, thick - 0.006 - q[..., 1], 0.004) * k.min()

    a, b = np.array(cap[0], float), np.array(cap[1], float)
    along = unit(a - b)
    n = np.array([along[1], -along[0]])  # forward

    def steel(p):
        q = into(p)
        g = (q[..., 2] - b[0]) * n[0] + (q[..., 1] - b[1]) * n[1]
        h = ((q[..., 2] - b[0]) * along[0] + (q[..., 1] - b[1]) * along[1]) / np.linalg.norm(a - b)
        g = g + 0.013 * np.sin(np.pi * np.clip(h, 0, 1))  # the seam is bowed towards the heel
        return common(common(body(q) - 0.0055, -g, 0.003), thick - 0.004 - q[..., 1], 0.002) * k.min()

    box = np.array([place((x, y, z)) for x in (-0.085, 0.085) for y in (thick - 0.012, shaft + 0.065) for z in (-0.105, 0.165)])
    P, N = field_mesh(leather, box.min(0), box.max(0), 0.0046, tris)
    F.add("boot", "boot", mat, P, N, side=t)
    if toe:
        P, N = field_mesh(steel, box.min(0), box.max(0), 0.0044, cap_tris)
        back = (place((0, n[1], n[0])) - ground)
        keep = (N.mean(1) @ unit(back) > -0.90) & (N.mean(1)[:, 1] > -0.90)
        F.add("toe_cap", "foot", toe, P[keep], N[keep], side=t)
    w = np.linspace(0, 2 * np.pi, 22, endpoint=False)
    c = np.cos(w)
    line = np.stack([np.sin(w) * np.interp(c, [-1, -0.2, 0.5, 1], [0.066, 0.066, 0.074, 0.073]), np.where(c > 0, 0.130, 0.112) * np.sign(c) * np.abs(c) ** 0.72 + 0.022], 1)

    def pad(name, shape, y0, y1, grow=0.05):
        c = shape.mean(0)
        rows = np.array([np.stack([c[0] + (shape[:, 0] - c[0]) * q, 0 * shape[:, 0] + y, c[1] + (shape[:, 1] - c[1]) * q], 1)
                         for q, y in ((0.0, y0), (1 - grow, y0), (1.0, y0 + 0.004), (1.0, y1 - 0.004), (0.95, y1), (0.5, y1))])
        P = outward(grid_tris(place(rows), wrap_u=True), place((c[0], (y0 + y1) / 2, c[1])))
        F.add(name, "foot", sole, P, corner_normals(P, 45), side=t)

    pad("sole", line, 0.012, thick)
    pad("sole_heel", np.stack([line[:, 0], np.minimum(line[:, 1], -0.026)], 1) * 0.975, 0.0, 0.018, 0.02)
    pad("sole_front", np.stack([line[:, 0], np.maximum(line[:, 1], 0.014)], 1) * 0.975, 0.0, 0.018, 0.02)


def arch_plate(F, name, s, rows, turn=(-104, 104), center=(0.0, 0.0, 0.0), region="pauldron", nu=19, nv=6, sweep_=1.6, mat="Steel", **k):
    """Shoulder plate given as the side view shows it: arched edges, high in the middle, with the corners in front and behind hanging lower.
    rows: from the upper to the lower edge (height in the middle, how much lower the corners are, reach outwards, reach ahead and behind),
    all from the shoulder joint + center. turn: how far it goes round, degrees (behind, ahead) from straight outwards."""
    t = TAG[s]
    c = F.j("uarm_" + t) + np.array(center) * [s, 1, 1]
    R = spline(np.array(rows, float), np.linspace(0, 1, nv))
    a = np.radians(np.linspace(*turn, nu))
    fall = (1 - np.cos(np.clip(a * 90 / max(np.abs(turn)), -np.pi / 2, np.pi / 2))) ** (sweep_ / 2)
    G = np.array([np.stack([(c[0] * s + x * np.cos(a)) * s, c[1] + h - d * fall, c[2] + z * np.sin(a)], -1) for h, d, x, z in R])
    F.plate(name, region, G, mat, center=c - [0, 0.03, 0], side=t, **k)
    return G
