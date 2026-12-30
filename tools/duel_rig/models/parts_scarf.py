"""Scarf or lowered hood from separate smooth rolls. Crisp valleys between the folds, unlike `Fighter.cowl`, which melts them together."""
from parts import *
from parts import loop_field


def scarf(F, rolls, mat="Cloak", flat=0.66, sides=8, lean=0.55, region="chest", name="cowl", under=True):
    """rolls: list of cloth_roll(..), from the neck outwards. Each is a band that hangs over the next one: radius r along the fall of
    the cloth, flat * r thick. lean: how much the bands lie on the shoulders instead of standing upright.
    Returns the field of all rolls, for Fighter.on_field."""
    q = np.linspace(0, 2 * np.pi, sides, endpoint=False) + np.pi / sides
    prof = np.stack([np.cos(q), np.sin(q) * flat], 1)
    prof = prof / (np.abs(prof / [1, flat]) ** 2.6).sum(1, keepdims=True) ** (1 / 2.6)
    for i, (path, r) in enumerate(rolls):
        c = path.mean(0)
        n = unit(unit((path - c) * [1, 0, 1]) + v3(0, lean, 0))
        F.add(f"{name}_{i}", region, mat, *sweep(path, prof, n, closed=True, scale=np.stack([r, r], 1), crease=75))
    if under:
        # Cloth below, so that nothing shows between two rolls.
        G = np.array([p * [0.96, 1, 0.96] - [0, 0.006, 0] for p, _ in rolls])
        G = np.concatenate([G, G[:, :1]], 1)
        ref = np.broadcast_to(unit((G - G.mean((0, 1))) * [1, 0, 1] + v3(0, 0.05, 0)), G.shape)
        P = facing(grid_tris(G), grid_tris(ref))
        F.add(name + "_under", region, mat, P, corner_normals(P, 75))

    def field(p):
        d = None
        for path, r in rolls:
            e = loop_field(p, path, r * (flat + 1) / 2)
            d = e if d is None else np.minimum(d, e)
        return d
    return field


def swags(F, folds, mat="Cloak", flat=0.55, sides=6, steps=15, region="chest", name="swag"):
    """Folds that hang behind from shoulder to shoulder, each a sagging band. folds, from above:
    (half width, height of the ends, height in the middle, z of the ends, z in the middle, thickness at the ends, in the middle)."""
    q = np.linspace(0, 2 * np.pi, sides, endpoint=False) + np.pi / sides
    prof = np.stack([np.cos(q), np.sin(q) * flat], 1)
    a = np.linspace(-np.pi / 2, np.pi / 2, steps)
    c = np.cos(a)
    for i, (w, y0, y1, z0, z1, r0, r1) in enumerate(folds):
        path = np.stack([w * np.sin(a), y0 + (y1 - y0) * c ** 1.25, z0 + (z1 - z0) * c ** 0.8], -1)
        r = r0 + (r1 - r0) * c ** 0.8
        n = unit(np.stack([np.sin(a) * 0.55, 0 * a + 0.30, -0.25 - c], -1))
        F.add(f"{name}_{i}", region, mat, *sweep(path, prof, n, scale=np.stack([r, r], 1), crease=75))
