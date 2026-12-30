"""Cloth that lies in layers round neck and shoulders, each with a crisp edge running down to a point in front and behind:
lowered hoods, scarves, shoulder capes. The folds lie in shadow where one layer slips under the next.

    fold_layer(F, "hood_low", "capelet", "Robe", inner, outer, 0.018)          # inner, outer: (half width, height at the side,
    fold_layer(F, "hood_top", "capelet", "Robe", inner, outer, 0.014, start=..)  # in front, behind, depth in front, behind)
"""
from surfaces import *  # noqa: F401,F403

UP = v3(0, 1, 0)


def fold_layer(F, name, region, mat, inner, outer, bulge, thick=0.011, count=44, start=None, z=0.0, dark=(0.42, 0.50, 0.68, 0.88, 1.0, 1.10, 1.12, 0.75, 0.40), crease=42, square=0.80, front=(1.5, 1.15)):
    """One layer from the loop `inner`, below the layer above, to its edge `outer`. bulge: how round it lies; start: a further loop
    inside the opening, for the uppermost layer; dark: tone per row from inner to outer; square: below 1 the back is broad and flat,
    1 is round; front: seen from above the two loops run round (1) or straight (2) to the point in front. A seventh number in a loop,
    below 1: behind the shoulders it reaches its height there early, as a collar that stands up at the nape."""
    a = np.linspace(0, 2 * np.pi, count, endpoint=False)
    b = np.abs(np.pi - a)  # 0 behind, pi in front
    s, c = np.sin(a), np.cos(a)

    def loop(e, p):
        w, y, yf, yb, zf, zb, *early = e
        ahead, back = np.clip(c, 0, 1) ** p, np.clip(-c, 0, 1) ** square
        # Straight lines that meet in a point, seen from the front, from the side and from behind.
        f = np.where(c > 0, (1 - np.abs(s) ** p + ahead) / 2, 0)
        g = np.where(c < 0, back ** early[0] if early else 1 - np.abs(s) ** square, 0)
        return np.stack([w * np.sign(s) * np.abs(s) ** np.where(c > 0, p, square), y + (yf - y) * f + (yb - y) * g, zf * ahead - zb * back + z], 1)

    lo, hi = loop(inner, front[0]), loop(outer, front[1])
    out = unit((hi - [0, 0, z]) * [1, 0, 1])
    G = [lo + (hi - lo) * v + (out * bulge + UP * bulge * 0.7) * math.sin(math.pi * v ** 0.75) for v in (0, 0.18, 0.4, 0.62, 0.82, 0.94)]
    G += [hi + out * 0.004, hi - UP * 0.010, hi - UP * 0.006 - out * 0.024]
    dark = list(dark)
    if start is not None:
        first = loop(start, front[0])
        G, dark = [first, lo * 0.5 + first * 0.5 + UP * 0.006] + G, [0.40, 0.60, 0.95, 1.05, 1.0, 0.95, 1.0, 1.10, 1.12, 0.75, 0.40]
    # The rows are closed by hand: sheet() has open edges.
    G = np.array(G)
    G = np.concatenate([G, G[:, :1]], 1)
    P, N = sheet(G, thick, crease=crease, center=(0, G[..., 1].mean() - 0.10, z))
    fold = 1 - 0.20 * np.exp(-(np.append(b, b[0]) / 0.10) ** 2)  # the middle fold behind
    near = np.linalg.norm(P.reshape(-1, 1, 3) - G.reshape(1, -1, 3), axis=-1).argmin(1)
    tone = (np.array(dark)[:, None] * fold[None]).reshape(-1)[near].reshape(P.shape[:2])
    F.add(name, region, mat, P, N, None, np.repeat(tone[..., None], 3, -1), ao=0.8)
    return G
