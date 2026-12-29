"""Paints shared by the scenery: bark, stone, moss, foliage. Colours are the ones of the target pictures."""
import numpy as np

from scenery_kit import cells, chain, fbm, join, lerp, noise, ramp, rgb, smoothstep, unit, v3


# ---------------------------------------------------------------- wood that grows in strands

class Strands:
    """Branches and roots as thick curves. Knows for every point where along and around the nearest curve it lies, so
    that the bark can run with the wood."""

    def __init__(self, blend=0.03):
        self.seg, self.blend = [], blend

    def add(self, pts, radii, steps=None, start=0.0):
        from kit import frames, spline
        steps = steps or max(4, len(pts) * 2)
        t = np.linspace(0, 1, steps)
        c = spline(pts, t)
        r = spline(np.asarray(radii, float), t)
        _, n, b = frames(c)
        s = start + np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]
        who = len(self.seg)
        self.seg.append((c, np.maximum(r, 0.004), n, b, s, who * 1.7))
        return c

    def _near(self, p, want):
        shape = p.shape[:-1]
        p = p.reshape(-1, 3)
        out = np.full(len(p), 9.0)
        best = np.full(len(p), 9.0)
        S, A, W = np.zeros(len(p)), np.zeros(len(p)), np.zeros(len(p))
        for c, r, n, b, s, who in self.seg:
            lo, hi = c.min(0) - r.max() - 0.12, c.max(0) + r.max() + 0.12
            box = np.maximum(np.maximum(lo - p, p - hi), 0)
            far = np.linalg.norm(box, axis=1)
            sel = np.flatnonzero(far < 0.10)
            # Far away the box is a good enough bound.
            out = np.where(far >= 0.10, np.minimum(out, far + 0.10), out)
            if not len(sel):
                continue
            q = p[sel]
            a, e = c[:-1], c[1:] - c[:-1]
            f = np.clip(np.einsum("nkj,kj->nk", q[:, None] - a[None], e) / np.maximum((e * e).sum(-1), 1e-12), 0, 1)
            rel = q[:, None] - a[None] - f[..., None] * e[None]
            dist = np.linalg.norm(rel, axis=-1) - (r[:-1] + (r[1:] - r[:-1]) * f)
            k = dist.argmin(1)
            i = np.arange(len(q))
            d = dist[i, k]
            out[sel] = join(out[sel], d, self.blend)
            if want:
                ff = f[i, k]
                nn = unit(n[k] * (1 - ff[:, None]) + n[k + 1] * ff[:, None])
                bb = unit(b[k] * (1 - ff[:, None]) + b[k + 1] * ff[:, None])
                win = d < best[sel]
                w = sel[win]
                best[w] = d[win]
                S[w] = (s[k] * (1 - ff) + s[k + 1] * ff)[win]
                A[w] = np.arctan2((rel[i, k] * nn).sum(-1), (rel[i, k] * bb).sum(-1))[win]
                W[w] = who
        if want:
            return out.reshape(shape), S.reshape(shape), A.reshape(shape), W.reshape(shape)
        return out.reshape(shape)

    def field(self, p):
        return self._near(np.asarray(p, float), False)

    def grain(self, p):
        """0 in the grooves of the bark, 1 on its ridges."""
        _, s, a, who = self._near(np.asarray(p, float), True)
        q = np.stack([np.cos(a) * 1.5 + who, np.sin(a) * 1.5 - who, s * 1.5], -1)
        g = noise(q, 1.6, 3) * 0.6 + noise(q * v3(2.3, 2.3, 1.2), 1.7, 9) * 0.4
        return smoothstep(-0.05, 0.22, np.abs(g)), g

    def detailed(self, depth=0.012, below=None):
        def f(p):
            d = self.field(p)
            near = np.abs(d) < 0.08
            if near.any():
                g = np.zeros(d.shape)
                g[near] = 1 - self.grain(p[near])[0]
                d = d + g * depth
            return d if below is None else below(p, d)
        return f


def bark(strands, moss=None, tones=("#6a452b", "#a1713f", "#cf9d66"), moss_tones=("#54701a", "#8aa526", "#b7c83c")):
    def paint(p, n, light, edge):
        g, wave = strands.grain(p)
        c = ramp(0.20 + 0.36 * g + 0.16 * wave + 0.10 * n[..., 1] + 0.14 * edge, (0.0, tones[0]), (0.5, tones[1]), (1.0, tones[2]))
        c = c * (0.68 + 0.32 * light)[..., None] * (1 + 0.10 * fbm(p, 5, 3, 4))[..., None]
        if moss is not None:
            m = moss(p, n)
            tone = 0.35 + 0.35 * n[..., 1] + 0.30 * fbm(p, 42, 2, 8) + 0.15 * edge
            c = lerp(c, ramp(tone, (0, moss_tones[0]), (0.5, moss_tones[1]), (1, moss_tones[2])) * (0.6 + 0.4 * light)[..., None], m)
        return c
    return paint


def charred(strands, glow=1.0):
    """Burned wood with embers in some of the cracks; alpha 0 glows."""
    def paint(p, n, light, edge):
        g, wave = strands.grain(p)
        c = ramp(0.08 + 0.45 * g + 0.2 * wave + 0.12 * n[..., 1] + 0.16 * edge, (0.0, "#17110f"), (0.5, "#3b3231"), (1.0, "#6f625c"))
        c = lerp(c, rgb("#7a4526"), smoothstep(0.25, 0.6, fbm(p, 2.2, 3, 21)) * 0.55)
        c = c * (0.6 + 0.4 * light)[..., None]
        hot = smoothstep(0.55, 0.02, g) * smoothstep(0.10, 0.34, fbm(p, 1.7, 2, 33)) * smoothstep(1.9, 0.9, p[..., 1])
        c = lerp(c, ramp(hot, (0, "#c03a08"), (0.6, "#ff7a14"), (1, "#ffc04a")), np.clip(hot * 1.4, 0, 1))
        return np.concatenate([c, (1 - np.clip(hot * 1.3 * glow, 0, 1))[..., None]], -1)
    return paint


# ---------------------------------------------------------------- stone

def cracks(p, freq, seed=0, width=0.05):
    """1 in the lines between irregular pieces."""
    q = p + (0.34 * np.stack([noise(p, freq * 1.3, seed + k) for k in (50, 51, 52)], -1) + 0.12 * np.stack([noise(p, freq * 5, seed + k) for k in (53, 54, 55)], -1)) / freq
    f1, f2, _ = cells(q, freq, seed)
    return smoothstep(width, 0.0, f2 - f1)


def rock_paint(tones, moss=None, moss_tones=("#5d7a17", "#93ad22", "#bfcf45"), freq=1.0, crack=2.6, crack_tone="#4a4a52", some=0.15):
    def paint(p, n, light, edge):
        t = 0.45 + 0.30 * n[..., 1] + 0.10 * n[..., 2] - 0.06 * n[..., 0] + 0.22 * fbm(p, 3.0 * freq, 4, 2) + 0.20 * np.clip(edge, -0.4, 1)
        t = t + 0.05 * noise(p, 60, 77)
        c = ramp(t, (0, tones[0]), (0.45, tones[1]), (1, tones[2]))
        k = cracks(p, crack, 5, 0.035) * smoothstep(some, some + 0.20, fbm(p, 1.9 * freq, 2, 14))
        c = lerp(c, rgb(crack_tone), k * 0.55)
        c = c * (0.55 + 0.45 * light)[..., None]
        if moss is not None:
            m = moss(p)
            tone = 0.30 + 0.35 * n[..., 1] + 0.35 * fbm(p, 38, 2, 8) + 0.15 * edge
            c = lerp(c, ramp(tone, (0, moss_tones[0]), (0.5, moss_tones[1]), (1, moss_tones[2])) * (0.6 + 0.4 * light)[..., None], m)
        return c
    return paint


# ---------------------------------------------------------------- foliage in masses

def puffs(p, freq=7.0, seed=0):
    f1, f2, who = cells(p, freq, seed)
    return np.clip(1 - f1 * 1.15, 0, 1), who


def leafy(field, freq=7.0, depth=0.035):
    def f(p):
        d = field(p)
        near = np.abs(d) < 0.12
        if near.any():
            b = puffs(p[near], freq)[0] + 0.35 * puffs(p[near], freq * 2.6, 5)[0]
            d = d.copy()
            d[near] -= b * depth - depth * 0.55
        return d
    return f


def leaf_paint(tones, freq=7.0, dab=4.0):
    """Masses of leaves: light on top of every puff, small leaf-shaped dabs that overlap like shingles."""
    def paint(p, n, light, edge):
        a, who = puffs(p, freq)
        q = p + 0.02 * np.stack([noise(p, 9, 61), noise(p, 9, 62), noise(p, 9, 63)], -1)
        f1, f2, k, off = cells(q * v3(1, 1.25, 1), freq * dab, 5, True)
        lip = off[..., 1] + 0.25 * off[..., 0]                 # upper side of a dab is lit, the lower one in the shade
        gap = smoothstep(0.0, 0.22, f2 - f1)
        t = 0.24 + 0.26 * a + 0.26 * n[..., 1] + 0.05 * n[..., 2] + 0.16 * lip + 0.10 * (k - 0.5) - 0.10 * (1 - gap)
        t = t * (0.30 + 0.70 * light)
        return ramp(t, (0, tones[0]), (0.28, tones[1]), (0.58, tones[2]), (0.95, tones[3]))
    return paint


def leaf_swatch(tones, veins=5, streaks=0.0, slope=0.38):
    """One leaf: u across, v from the point (0) to the stem (1)."""
    def paint(u, v):
        x = np.abs(u - 0.5) * 2
        q = np.stack([u * 6, v * 1.2, np.zeros_like(u)], -1)
        t = 0.43 + slope / 2 - slope * v + 0.10 * noise(q, 3.0, 2) + 0.10 * (1 - x)
        rib = smoothstep(0.10, 0.02, x) * smoothstep(0.0, 0.15, v)
        t = t + 0.16 * rib
        if veins:
            k = np.abs(((v + x * 0.22) * veins) % 1 - 0.5) * 2
            t = t - 0.09 * smoothstep(0.75, 1.0, k) * smoothstep(1.0, 0.6, x)
        t = t + 0.14 * smoothstep(0.72, 0.98, x) * (1 - v)
        t = t + streaks * noise(np.stack([u * 22, v * 1.5, np.zeros_like(u)], -1), 1.0, 7)
        return ramp(t, (0, tones[0]), (0.45, tones[1]), (1, tones[2]))
    return paint
