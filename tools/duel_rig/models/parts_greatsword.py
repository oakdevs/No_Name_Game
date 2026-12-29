"""Greatsword for two hands: broad blade with a ridge, golden guard with a roaring lion's head on both faces, long wrapped grip.

Weapon space as in parts_arms.py: y to the tip, z to the edge, the right hand at 0, the left one near the pommel.
"""
from surfaces import *  # noqa: F401,F403


def lion_head(F, y, size=0.040, out=0.010, mat="Gold", tris=340, sides=(1, -1)):
    """Roaring lion's head on the guard, its brow towards the tip. size: half height with the mane; out: how far the guard stands out."""
    k = size / 0.040

    def f(q):  # x across, y up, z out of the guard
        p = mirror(q)
        d = ball(p, (0, 0.004, 0.004), (0.0205, 0.0240, 0.0165))
        d = join(d, ball(p, (0.0085, -0.0020, 0.0170), (0.0092, 0.0072, 0.0085)), 0.004)  # muzzle
        d = join(d, ball(p, (0, 0.0060, 0.0170), (0.0050, 0.0130, 0.0070)), 0.004)  # bridge of the nose
        d = join(d, ball(p, (0, 0.0015, 0.0250), (0.0052, 0.0032, 0.0032)), 0.002)
        d = join(d, chain(p, [v3(0.003, 0.0135, 0.0190), v3(0.0125, 0.0165, 0.0165)], [0.0034, 0.0026], 0.002), 0.003)  # brows
        d = join(d, ball(p, (0, -0.0215, 0.0130), (0.0088, 0.0058, 0.0080)), 0.004)  # lower jaw
        d = join(d, ball(p, (0.0185, 0.0190, 0.0080), (0.0058, 0.0058, 0.0050)), 0.003)  # ears
        d = carve(d, ball(p, (0, -0.0120, 0.0210), (0.0082, 0.0068, 0.0110)), 0.002)  # open mouth
        d = carve(d, ball(p, (0.0088, 0.0095, 0.0220), (0.0042, 0.0026, 0.0046)), 0.002)  # eyes
        d = join(d, chain(p, [v3(0.0062, -0.0050, 0.0225), v3(0.0055, -0.0115, 0.0215)], [0.0020, 0.0006], 0.001), 0.001)  # fangs
        return np.maximum(d, -q[..., 2] - 0.004)

    P0, N0 = field_mesh(f, (-0.030, -0.034, -0.008), (0.030, 0.034, 0.034), 0.0014, tris)
    _, W = F.bones["weapon"]
    for s in sides:
        m = np.stack([v3(0, 0, -s), v3(0, 1, 0), v3(s, 0, 0)], 1)  # head axes in weapon space
        put = lambda q: F.wp((np.asarray(q, float) * k) @ m.T + v3(out * s, y, 0))
        F.add("lion", "weapon", mat, put(P0), N0 @ m.T @ W.T)
        L = Locks(8, 3)
        for n, r0, r1, z0, z1, w, turn in ((12, 0.020, 0.042, 0.002, -0.002, 0.0080, 0.0), (9, 0.014, 0.033, 0.010, 0.006, 0.0078, 0.5)):
            for i in range(n):
                a = 2 * np.pi * (i + turn) / n
                if r0 < 0.016 and abs(np.angle(np.exp(1j * (a - np.pi)))) < 0.5:
                    continue
                d, e = v3(math.sin(a), math.cos(a), 0), v3(math.cos(a), -math.sin(a), 0)
                long_ = 1.0 + 0.10 * math.cos(2 * a)
                L.add([put(d * r0 + v3(0, 0, z0)), put(d * (r0 + r1) / 2 * long_ + e * 0.0030 + v3(0, 0, z0 + 0.0035)), put(d * r1 * long_ - e * 0.0035 + v3(0, 0, z1))], w * k, 0.0052 * k, normals=W @ v3(s, 0, 0), steps=4, sides=3, root=0.8, belly=0.35, point=1.8)
        P, N, uv, _ = L.arrays()
        F.add("lion_mane", "weapon", mat, P, N)


def greatsword(F, tip=0.56, pommel=-0.222, half=0.031, thick=0.0095, span=0.098, guard_y=0.072, r=0.0148, gold="Gold", steel="Steel", grip="Leather", head=0.040):
    """The whole weapon. tip, pommel: ends of the blade and of the ball."""
    y = guard_y
    F.sword(tip, y0=y + 0.004, half=half, thick=thick, point=0.092, mat=steel, flat=0.0045, taper=0.96)
    # Arms that swing to the tip and end in a flared edge.
    z = np.linspace(-1, 1, 23)
    a = np.abs(z)
    mid = y + 0.004 + spline(np.array([0, -0.001, 0.004, 0.012], float), a)
    h = spline(np.array([0.0155, 0.0120, 0.0115, 0.0265], float), a)
    d = np.interp(a, [0, 0.5, 0.93, 1], [0.0135, 0.0105, 0.0085, 0.0040])
    G = np.array([[(0, m + q, t), (e * 0.75, m + q * 0.72, t), (e, m, t), (e * 0.75, m - q * 0.72, t), (0, m - q, t), (-e * 0.75, m - q * 0.72, t), (-e, m, t), (-e * 0.75, m + q * 0.72, t)] for t, m, q, e in zip(z * span + np.sign(z) * 0.0, mid, h, d)])
    G = np.concatenate([np.broadcast_to(G[0].mean(0), G[:1].shape), G, np.broadcast_to(G[-1].mean(0), G[:1].shape)])
    P = outward(grid_tris(F.wp(G), wrap_u=True), F.wp((0, y, 0)))
    F.add("guard", "weapon", gold, P, corner_normals(P, 40))
    F.lathe("guard_foot", gold, [(r * 0.8, y - 0.024), (r * 1.30, y - 0.023), (r * 1.36, y - 0.014), (r * 1.15, y - 0.011), (r * 1.30, y + 0.004)], 14)
    lion_head(F, y + 0.012, head, mat=gold)
    F.grip(pommel + 0.036, y - 0.018, r, grip, pitch=0.034, sides=10, groove=0.0020, rows=26)
    F.ball_pommel(pommel, 0.0230, gold)
    for s in (1, -1):
        c = F.wp((0.0205 * s, pommel, 0))
        F.add("pommel_disc", "weapon", gold, *dome(c, F.bones["weapon"][1][:, 0] * s, 0.0125, 0.0045, 12, 2))
