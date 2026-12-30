"""Straight-cut fringe and the solid core of a ponytail, both in the head's space.

    fringe(H, (0, 1.018, .006), [(x at the lower end, height there, half width, strip), ..])
    core(H, [((x, y, z), radius), ..], chain="tail0", fall=(1.0, .84))
"""
from surfaces import *  # noqa: F401,F403


def over_skull(H, x, y, off):
    """Point `off` in front of the skull at x, y, as Mane.front() reckons it."""
    r = np.array([0.100 * H.shape["width"], 0.104, 0.110]) + off
    up = (y - 0.915) / r[1] * (1 if y > 0.915 else 0.35)
    return v3(x, y, -0.018 + r[2] * math.sqrt(max(0.0, 1 - (x / r[0]) ** 2 - up ** 2)))


def fringe(H, part, strands, bulge=0.0055, off=0.010, steps=8, across=7, strips=8, top=0.26, sweep_=0.62, notch=0.0, mat="Hair", name="fringe"):
    """Strands side by side from the parting `part` (x, height, off) down to a straight cut. top: width at the parting as a share of the
    width below; sweep_: how fast they spread (below 1: at once). bulge: how round each strand is. notch: narrower by this share at the
    lower end, which leaves small gaps there."""
    out = []
    for x1, y1, w, strip in strands:
        rows = []
        for t in np.linspace(0, 1, steps):
            a = t ** sweep_
            c = part[0] + (x1 - part[0]) * math.sin(a * math.pi / 2) ** 0.9
            y = part[1] + (y1 - part[1]) * (1 - math.cos(t * math.pi / 2)) ** 0.85
            hw = w * (top + (1 - top) * min(1.0, a * 1.15) ** 0.8)
            hw *= 1 - notch * float(smoothstep(0.62, 1.0, np.array(t))) ** 1.5
            row = []
            for u in np.linspace(-1, 1, across):
                d = part[2] + (off - part[2]) * min(1.0, t * 2)
                row.append(over_skull(H, c + u * hw, y, d + bulge * (1 - u * u) ** 0.6 * (0.4 + 0.6 * t)))
            rows.append(row)
        G = np.array(rows)
        n = surface_normals(G, (0, 0.92, -0.02))
        back = G[-1] - n[-1] * (bulge + 0.004)
        edge = G[-1] - n[-1] * 0.0008 - v3(0, 0.0010, 0)
        full = np.concatenate([G, edge[None], back[None]])
        P = grid_tris(full)
        v = np.concatenate([np.linspace(0.10, 0.66, steps), [0.70, 0.80]])
        T = grid_tris(np.stack(np.meshgrid(np.linspace(-1, 1, across), v), -1))
        if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * (P.mean(1) - v3(0, 0.92, -0.02))).sum() < 0:
            P, T = P[:, ::-1], T[:, ::-1]
        sides = []
        for j, q in ((0, 1), (-1, -1)):  # the flanks, seen through the gaps
            a = G[:, j]
            b = a - n[:, j] * 0.007
            sides.append(facing(grid_tris(np.stack([a, b], 1)), np.broadcast_to(v3(-q, 0, 0.2), (2 * (steps - 1), 3, 3))))
        S = np.concatenate(sides)
        uv = np.concatenate([np.stack([(strip + 0.5 + T[..., 0] * 0.44) / strips, T[..., 1]], -1), np.full(S.shape[:2] + (2,), [(strip + 0.06) / strips, 0.4])])
        P = np.concatenate([P, S])
        out.append((P, corner_normals(P, 55), uv))
    P, N, uv = (np.concatenate([q[i] for q in out]) for i in range(3))
    H.add(name, mat, P, N, uv, ao=0.6)


def core(H, line, chain=None, fall=(0.95, 0.80), tris=420, uv=(0.06, 0.30), tint=0.62, squash=1.0, mat="Hair", name="hair_core"):
    """Dark solid body below big strands. line: [((x, y, z), radius), ..]."""
    pts, r = [v3(*p) for p, _ in line], [q for _, q in line]
    P, N = field_mesh(lambda p: globals()["chain_"](p, pts, r), np.min(pts, 0) - max(r) - 0.01, np.max(pts, 0) + max(r) + 0.01, 0.009, tris)
    k = {"region": "dyn:" + chain, "share": smoothstep(fall[0], fall[1], P[..., 1])} if chain else {}
    H.add(name, mat, P, N, np.full(P.shape[:2] + (2,), uv), np.full(P.shape, tint), ao=0.8, **k)


def chain_(p, pts, r):
    from kit import chain as capsules
    return capsules(p, pts, r, 0.02)
