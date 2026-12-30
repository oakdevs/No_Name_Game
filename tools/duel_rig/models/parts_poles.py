"""Heads and butts of lances, halberds and glaives: flat blades with ground edges, cut from an outline. The broad side
lies in the plane of the weapon's shaft (+Y) and its edge (+Z), so it shows from the side in a duel."""
from surfaces import *  # noqa: F401,F403


def outline_blade(F, name, outer, inner, ridge, mats=("Steel", "Dark"), thick=(0.010, 0.012), both_sides=True, steps=1, crease=20):
    """Blade from three lines of the same length that run from the tip to the root, as (y, z) points: the cutting edge,
    the inner line of the bevel, and the middle ridge. both_sides: mirrored to -z. thick: half thickness at the inner line
    and at the ridge. mats: bevel, middle."""
    o, i, r = (np.array(q, float) for q in (outer, inner, ridge))
    for s in (1, -1) if both_sides else (1,):
        for q in (1, -1):
            A = np.stack([np.full(len(o), 0.0004 * q), o[:, 0], o[:, 1] * s], -1)
            B = np.stack([np.full(len(i), thick[0] * q), i[:, 0], i[:, 1] * s], -1)
            C = np.stack([np.full(len(r), thick[1] * q), r[:, 0], r[:, 1] * s], -1)
            for m, G in ((mats[0], np.array([A, B])), (mats[1], np.array([B, C]))):
                P = grid_tris(F.wp(G))
                size = np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=-1)
                P = P[size > 1e-9]
                out = F.bones["weapon"][1][:, 0] * q
                P = facing(P, np.broadcast_to(out, P.shape))
                F.add(name, "weapon", m, P, corner_normals(P, crease))


def pole(F, y0, y1, r=0.0145, mat="Wood", bands=(), band="Gold", sides=10, w=0.022, grow=1.45):
    """Shaft with metal bands at the given heights."""
    F.lathe("shaft", mat, [(r, y) for y in np.linspace(y0, y1, 5)], sides)
    for y in bands:
        F.lathe("shaft_ring", band, [(r * 0.98, y - w / 2), (r * grow, y - w / 2 + 0.001), (r * grow, y + w / 2 - 0.001), (r * 0.98, y + w / 2)], 12)


def diamond_butt(F, y0, y1, r=0.026, mat="Silver", gem="Ruby"):
    """Four-sided spike below the shaft with a stone on both broad sides. y0: its point, y1: its upper end."""
    h = y1 - y0
    F.lathe("butt", mat, [(0.0005, y0), (r * 0.55, y0 + h * 0.36), (r, y0 + h * 0.74), (r * 0.62, y1 - h * 0.02), (r * 0.5, y1)], 4, crease=20)
    x = F.bones["weapon"][1][:, 0]
    for q in (1, -1):
        F.gem("butt_gem", "weapon", gem, F.wp((q * r * 0.70, y0 + h * 0.68, 0)), x * q, F.bones["weapon"][1][:, 1], r * 0.42, h * 0.24, r * 0.40)
