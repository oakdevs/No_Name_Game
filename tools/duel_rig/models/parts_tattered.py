"""Old and worn things: a picture of rusty metal for plates (`Weathered`), cloth with a torn hem and slits (`ragged`, `torn`)."""
from contextlib import contextmanager

from PIL import Image, ImageFilter

from surfaces import *  # noqa: F401,F403


# ---------------------------------------------------------------- rust

class Weathered:
    """One picture with four fields for one material: steel, blade, border, wood. Parts pick their field by a material name of
    their own ("Rust:steel"); the picture coordinates come from the place on the body, so nobody has to lay them out.

        W = Weathered(F, "rattlebones_metal.png", "Rust", steel=("#8d7f86", "#b5653a", 0.10), ...)
        F.vambrace(s, mat="Rust:steel", trims=(("Rust:border", 0.02, 0.007), ...))
    Fields: name=(colour, colour of the rust, share of rusty spots) in the order given, at most four.
    swap: {"Gold": "Steel"}: other materials for what shared parts name themselves."""

    def __init__(self, F, picture, material, tile=0.26, size=512, seed=3, swap=None, **fields):
        self.tile, self.names = tile, list(fields)
        rng = np.random.default_rng(seed)
        big = Image.new("RGB", (size * 2, size * 2))
        for i, (color, rust, share) in enumerate(fields.values()):
            big.paste(self._field(rng, size, color, rust, share), ((i % 2) * size, (i // 2) * size))
        big.save(F.picture(picture))
        plain = F.add
        swap = swap or {}

        def add(name, region, mat, P, N, uv=None, col=None, **k):
            mat = swap.get(mat, mat)
            if ":" in mat and mat.split(":")[0] == material:
                uv = self.uv(np.asarray(P, float), np.asarray(N, float), self.names.index(mat.split(":")[1]))
                mat = material
            plain(name, region, mat, P, N, uv, col, **k)
        F.add = add

    @staticmethod
    def _noise(rng, size, cells):
        q = Image.fromarray((rng.random((cells, cells)) * 255).astype(np.uint8)).resize((size, size), Image.BICUBIC)
        return np.asarray(q, float) / 255

    def _field(self, rng, size, color, rust, share):
        c, r = (np.array([int(q.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)], float) for q in (color, rust))
        n = 0.55 * self._noise(rng, size, 5) + 0.30 * self._noise(rng, size, 13) + 0.15 * self._noise(rng, size, 40)
        out = c * (0.90 + 0.20 * n[..., None])
        if share:
            # Flecks with hard, broken edges, in groups, as the drawing has them.
            m = 0.38 * self._noise(rng, size, 7) + 0.37 * self._noise(rng, size, 34) + 0.25 * self._noise(rng, size, 80)
            cut = np.quantile(m, 1 - share)
            spot = np.clip((m - cut) / 0.010, 0, 1)[..., None]
            halo = np.clip((m - cut + 0.055) / 0.055, 0, 1)[..., None] * 0.35
            out = out * (1 - halo) + (out * 0.5 + r * 0.5) * halo
            out = out * (1 - spot) + r * (0.86 + 0.28 * self._noise(rng, size, 30)[..., None]) * spot
        return Image.fromarray(out.clip(0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.7))

    def uv(self, P, N, k):
        """Seen from the side a triangle faces most."""
        ax = np.abs(N.mean(1)).argmax(-1)
        pair = np.array([[2, 1], [0, 2], [0, 1]])[ax]
        q = np.stack([np.take_along_axis(P, np.repeat(pair[:, None, j:j + 1], 3, 1), 2)[..., 0] for j in (0, 1)], -1) / self.tile
        q = np.clip(q - np.floor(q.min(1, keepdims=True)), 0, 1.5)
        q = np.where(q > 1, 2 - q, q) * 0.96 + 0.02
        return (q + [k % 2, k // 2]) / 2


# ---------------------------------------------------------------- torn cloth

@contextmanager
def unseen(F):
    """Parts built inside this block are not added: for their grids only."""
    add, F.add = F.add, lambda *a, **k: None
    try:
        yield
    finally:
        F.add = add


def ragged(G, hem):
    """Shortens the columns of a cloth grid: hem = ((share of the width, share of the length), ...), straight between the points."""
    G = np.asarray(G, float)
    u, v = np.linspace(0, 1, G.shape[1]), np.linspace(0, 1, G.shape[0])
    h = np.interp(u, *np.array(hem, float).T)
    out = np.empty_like(G)
    share = np.empty(G.shape[:2])
    for j in range(G.shape[1]):
        # Rows stay level above and only the last ones follow the hem.
        w = np.minimum(v * (1 - 0.0 * v), 1) * (1 - (1 - h[j]) * v ** 2.5)
        share[:, j] = w
        for a in range(3):
            out[:, j, a] = np.interp(w, v, G[:, j, a])
    return out, share


def zigzag(count, deep, seed=1, long_=1.0, power=1.0):
    """Points of a torn hem: teeth of different width and length. deep: how far the gaps go up, as a share of the length."""
    g = np.random.default_rng(seed)
    x = np.cumsum(g.uniform(0.7, 1.3, count * 2 + 1))
    x = (x - x[0]) / (x[-1] - x[0])
    return [(float(a), float(long_ - (deep * g.uniform(0.55, 1.0) if i % 2 else deep * 0.35 * g.uniform(0, 1) ** power))) for i, a in enumerate(x)]


def torn(F, name, region, mat, G, center, slits=(), thick=0.005, tone=None, share=None, crease=75, **k):
    """Cloth with both faces from a grid, with slits: (column, first row, last row, half width in metres). The edges of a slit are
    drawn apart and closed, so one looks through it. share: how far each corner follows the hanging chain."""
    G = np.asarray(G, float)
    n = surface_normals(G, center)
    rows, cols = G.shape[:2]
    left, right = G.copy(), G.copy()  # what the cells to the left and right of a column see
    walls = []
    for c, r0, r1, w in slits:
        q = np.arange(r0, r1 + 1)
        across = unit(G[q, min(c + 1, cols - 1)] - G[q, c - 1])
        d = (w * np.sin(np.pi * (q - r0) / (r1 - r0)) ** 0.8)[:, None] * across
        left[q, c], right[q, c] = G[q, c] - d, G[q, c] + d
        walls.append((c, r0, r1))
    val = np.concatenate([np.zeros((rows, cols, 1)) + 1 if tone is None else np.asarray(tone, float)[..., None], np.zeros((rows, cols, 1)) if share is None else np.asarray(share, float)[..., None]], -1)
    soup, extra = [], []

    def quad(a, b, c, d, ea, eb, ec, ed):
        soup.extend([[a, b, c], [a, c, d]])
        extra.extend([[ea, eb, ec], [ea, ec, ed]])
    front = [right, left]
    for i in range(rows - 1):
        for j in range(cols - 1):
            a, b, c, d = right[i, j], left[i, j + 1], left[i + 1, j + 1], right[i + 1, j]
            m = [n[i, j], n[i, j + 1], n[i + 1, j + 1], n[i + 1, j]]
            e = [val[i, j], val[i, j + 1], val[i + 1, j + 1], val[i + 1, j]]
            out = sum(m)
            flip = np.dot(np.cross(b - a, d - a), out) < 0
            f, bk = [a, b, c, d], [q - t * thick for q, t in zip((a, b, c, d), m)]
            quad(*(f[::-1] if flip else f), *(e[::-1] if flip else e))
            quad(*(bk if flip else bk[::-1]), *(e if flip else e[::-1]))
    # The edge all round and the inner edges of the slits.
    ring_ = [(0, j) for j in range(cols)] + [(i, cols - 1) for i in range(1, rows)] + [(rows - 1, j) for j in range(cols - 2, -1, -1)] + [(i, 0) for i in range(rows - 2, 0, -1)]
    runs = [([G[q] for q in ring_ + ring_[:1]], ring_ + ring_[:1], None)]
    for c, r0, r1 in walls:
        ix = [(i, c) for i in range(r0, r1 + 1)]
        runs += [([left[q] for q in ix], ix, 1), ([right[q] for q in ix], ix, -1)]
    for pts, ix, way in runs:
        for a, b, p, q in zip(pts, pts[1:], ix, ix[1:]):
            c, d = b - n[q] * thick, a - n[p] * thick
            if np.linalg.norm(b - a) < 1e-7:
                continue
            w = np.cross(b - a, d - a)
            if way is None:
                inner = G[min(max(p[0], 1), rows - 2), min(max(p[1], 1), cols - 2)]
                flip = np.dot(w, a - inner) < 0
            else:
                flip = np.dot(w, (right[p] - left[p] + right[q] - left[q]) * way) < 0
            e = [val[p], val[q], val[q], val[p]]
            f = [a, b, c, d]
            quad(*(f[::-1] if flip else f), *(e[::-1] if flip else e))
    P, E = np.array(soup), np.array(extra)
    col = np.repeat(E[..., :1], 3, -1)
    F.add(name, region, mat, P, corner_normals(P, crease), None, col, **({} if share is None else {"share": E[..., 1]}), **k)


def valleys(G, center, deep=0.45, scale=0.010, reach=2):
    """Darker in the valleys between folds: tone per grid point."""
    G = np.asarray(G, float)
    pad = np.pad(G, ((0, 0), (reach, reach), (0, 0)), mode="edge")
    soft = np.mean([pad[:, i:i + G.shape[1]] for i in range(2 * reach + 1)], 0)
    d = ((G - soft) * surface_normals(G, center)).sum(-1)
    return 1 - deep * np.clip(-d / scale, 0, 1)
