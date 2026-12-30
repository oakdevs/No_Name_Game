"""Building blocks for the detailed duel fighters: a new fighter is a short script of descriptions (see README.md).

    F = Fighter("cedric", SKELETON, PALETTE)
    H = F.head(HEAD_SHAPE, scale=0.92)
    ...
    F.save()

Everything is placed from the joints of the skeleton table, in the game's space: metres, +Y up, +Z ahead, +X to the
fighter's left. `s` is the side: 1 left, -1 right. Angles round the body start at the front and grow to the left.
Needs kit.py (runs inside Blender's Python); pictures are painted by face.py and hair_paint.py in the same run.
"""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.dirname(HERE)]
import skeleton as skeleton_table  # noqa: E402
from parts_arms import Arms  # noqa: E402
from parts_head import Head  # noqa: E402
from surfaces import *  # noqa: E402,F403


# ---------------------------------------------------------------- the fighter

class Fighter(Arms):
    def __init__(self, key, table, palette, seed=5):
        """palette: {material name: matte(..) / metal(..) / painted(..)}."""
        self.key, self.table = key, table
        self.M = Model()
        self.M.skeleton = table
        self.bones = {n: (p, r) for n, _, p, r in skeleton_table.bones(table)}
        self.rng = np.random.default_rng(seed)
        for name, m in palette.items():
            m = dict(m)
            self.M.material(name, m.pop("color"), m.pop("metallic"), m.pop("roughness"), **m)
        # PARTS=head,cape builds only the parts whose names start like that, for quick looks.
        self.only = tuple(q for q in os.environ.get("PARTS", "").split(",") if q)

    def j(self, bone):
        return self.bones[bone][0]

    def add(self, name, region, mat, P, N, uv=None, col=None, **k):
        if self.only and not name.startswith(self.only):
            return
        self.M.add(name, region, mat, P, N, uv, col, **k)

    def picture(self, name):
        return os.path.join(HERE, name)

    def head(self, **k):
        """See parts_head.Head."""
        return Head(self, **k)

    def save(self, path=None):
        self.M.save(path or sys.argv[sys.argv.index("--") + 1])

    # ------------------------------------------------------------ general pieces

    def plate(self, name, region, G, mat="Steel", center=(0, 0, 0), thick=0.005, trim=None, rivets=(), rivet_mat="Gold", back=False, crease=50, **k):
        """Armour plate from a grid of points (rows from top to bottom).

        trim: (material, edges, width, height) or a list of those; edges are letters out of "tblr".
        rivets: (u, v, radius) on the plate, both 0..1.
        """
        G = np.asarray(G, float)
        n = surface_normals(G, center)
        self.add(name, region, mat, *sheet(G, thick, crease=crease, center=center, back=back), **k)
        for m, edges, w, h in [] if trim is None else trim if isinstance(trim, list) else [trim]:
            for path, inward, nn, closed in edge_path(G, n, edges):
                self.add(name + "_trim", region, m, *rim(path, inward, nn, w, h, closed=closed, sink=thick), **k)
        for u, v, r in rivets:
            self.add(name + "_rivet", region, rivet_mat, *dome(at(G, u, v) - at(n, u, v) * 0.001, at(n, u, v), r, r * 0.62, 10, 2), **k)

    def tube(self, name, region, mat, G, crease=60, inside=0, trims=(), cap=False, **k):
        """Closed ring surface from rows of points (columns go all the way round). inside: rows that also get an inner face.

        trims: (row, material, width, height); the border runs from the row into the plate.
        """
        G = np.asarray(G, float)
        mid = np.broadcast_to(G.mean(1, keepdims=True), G.shape)
        out = unit(G - mid)
        P = facing(grid_tris(G, wrap_u=True), grid_tris(out, wrap_u=True))
        soup = [P]
        if inside:
            I = G[:inside] - out[:inside] * 0.005
            soup.append(facing(grid_tris(I, wrap_u=True), -grid_tris(out[:inside], wrap_u=True)))
        P = np.concatenate(soup)
        self.add(name, region, mat, P, corner_normals(P, crease), **k)
        n = surface_normals(np.concatenate([G, G[:, :1]], 1))[:, :-1]
        n = np.where((n * out).sum(-1, keepdims=True) < 0, -n, n)
        for row, m, w, h in trims:
            row = row % len(G)
            inward = unit(G[row + 1] - G[row] if row < len(G) - 1 else G[row - 1] - G[row])
            self.add(name + "_trim", region, m, *rim(G[row], inward, n[row], w, h, closed=True), **k)

    def disc(self, name, region, mat, c, n, r, h, boss=None, ring=None, **k):
        """Round clasp or medal: a flat disc, a rim and a boss."""
        c, n = np.asarray(c, float), unit(n)
        self.add(name, region, mat, *dome(c, n, r, h * 0.45, 18, 1), **k)
        self.add(name + "_boss", region, boss or mat, *dome(c + n * h * 0.25, n, r * 0.66, h * 1.1, 16, 4), **k)
        x = unit(np.cross(v3(0, 1, 0) if abs(n[1]) < 0.9 else v3(1, 0, 0), n))
        y = np.cross(n, x)
        a = np.linspace(0, 2 * np.pi, 15, endpoint=False)[:, None]
        self.add(name + "_rim", region, ring or mat, *sweep(c + (x * np.cos(a) + y * np.sin(a)) * r * 0.94 + n * h * 0.3, round_profile(5) * r * 0.17, n, closed=True, crease=70), **k)

    def gem(self, name, region, mat, c, n, up, w, h, depth, setting=None, setting_w=0.006, setting_h=None, **k):
        """Faceted diamond, with a raised metal frame if `setting` names a material. setting_h: how far the frame stands up, else 0.75 of the depth."""
        n = unit(n)
        y = unit(np.asarray(up, float) - n * (np.asarray(up, float) @ n))
        x = np.cross(y, n)
        c = np.asarray(c, float)
        ring = np.array([y * h, x * w, -y * h, -x * w])
        P = np.array([[c + ring[i] - n * 0.002, c + ring[(i + 1) % 4] - n * 0.002, c + n * depth] for i in range(4)])
        P = facing(P, np.broadcast_to(n, P.shape))
        self.add(name, region, mat, P, corner_normals(P, 5), **k)
        if setting:
            deep = w * h / math.hypot(w, h)  # from the middle to the side of the stone
            grow = 1 + setting_w * 0.92 / deep
            path = np.array([ring[i] * grow for i in range(4)]) + c
            bed = np.array([[c, path[i], path[(i + 1) % 4]] for i in range(4)]) + n * setting_w * 0.18
            bed = facing(bed, np.broadcast_to(n, bed.shape))
            self.add(name + "_bed", region, setting, bed, corner_normals(bed, 30), **k)
            into = np.zeros((4, 3))
            for i in range(4):
                a, b = unit(ring[(i + 1) % 4] - ring[i]), unit(ring[(i - 1) % 4] - ring[i])
                into[i] = (a + b) / max(np.linalg.norm(np.cross(a, b)), 0.3)
            self.add(name + "_frame", region, setting, *rim(path, into, np.broadcast_to(n, path.shape), setting_w, depth * 0.75 if setting_h is None else setting_h, closed=True, crease=25), **k)

    def cloth(self, name, region, mat, G, thick=0.005, crease=75, center=(0, 0.5, 0), trim=None, **k):
        """Hanging cloth with both faces; trim as in plate()."""
        G = np.asarray(G, float)
        self.add(name, region, mat, *sheet(G, thick, crease=crease, center=center), **k)
        n = surface_normals(G, center)
        for m, edges, w, h in [] if trim is None else [trim]:
            for path, inward, nn, closed in edge_path(G, n, edges):
                # A hem goes round both faces.
                self.add(name + "_trim", region, m, *rim(path - nn * thick * 0.5, inward, nn, w, h + thick * 0.5, 0.0022, closed, sink=0.0), **k)
                self.add(name + "_trim", region, m, *rim(path - nn * thick * 0.5, inward, -nn, w, h + thick * 0.5, 0.0022, closed, sink=0.0), **k)

    # ------------------------------------------------------------ trunk

    def trunk(self, levels, power=2.35, z=0.0):
        self.T = Trunk(levels, power, z)
        return self.T

    def cuirass(self, y0, y1, mat="Steel", off=0.0, rows=7, count=28):
        a = np.linspace(0, 2 * np.pi, count, endpoint=False)
        self.tube("cuirass", "torso", mat, [self.T.on(np.full(count, y), a, off)[0] for y in np.linspace(y1, y0, rows)])

    def trunk_plate(self, name, y0, y1, a0, a1, mat="Steel", off=0.008, keel=0.0, bulge=0.5, nu=17, nv=5, region="torso", thick=0.006, **k):
        """Plate on the trunk between the heights y0 (lower) and y1 (upper), numbers or functions of the angle in degrees."""
        q = np.linspace(a0, a1, nu)
        lo, hi = (f(q) if callable(f) else np.full(nu, float(f)) for f in (y0, y1))
        G = []
        for v in np.linspace(0, 1, nv):
            o = off * (1 - bulge + bulge * math.sin(math.pi * min(1, 0.15 + (1 - v)))) + keel * np.exp(-(q / 9) ** 2) * math.sin(math.pi * np.clip((1 - v) * 0.9 + 0.1, 0, 1))
            G.append(self.T.on(hi + (lo - hi) * v, np.radians(q), o)[0])
        self.plate(name, region, np.array(G), mat, (0, (y0 if not callable(y0) else lo.mean()), self.T.z), thick, **k)

    def trunk_band(self, name, y, a0, a1, mat, w, h, off=0.01, n=27, region="torso", round_=False, closed=False):
        """Strap or trim round the trunk; y is a height or a function of the angle in degrees."""
        q = np.linspace(a0, a1, n, endpoint=not closed)
        p, nn = self.T.on(y(q) if callable(y) else np.full(n, float(y)), np.radians(q), off)
        self.add(name, region, mat, *sweep(p, half_round(w, h, 4) if round_ else bar(w, h, 0.3), nn, closed=closed, crease=42))

    def belt(self, y, mat="Leather", w=0.042, off=0.012, buckle="Gold", size=(0.036, 0.032), pin=True):
        self.trunk_band("belt", y, 0, 360, mat, w, 0.0085, off, 26, closed=True)
        for d in (-1, 1):
            self.trunk_band("belt_edge", y + d * w * 0.40, 0, 360, mat, 0.0045, 0.0022, off + 0.0080, 26, round_=True, closed=True)
        if not buckle:
            return
        c = self.T.on(np.array([y]), np.array([0.0]), off + 0.0095)[0][0]
        n, r = v3(0, 0, 1), 0.009
        ring = [c + v3(cx * (size[0] - r) + r * math.cos(g), cy * (size[1] - r) + r * math.sin(g), 0)
                for cx, cy in ((-1, -1), (1, -1), (1, 1), (-1, 1)) for k in (-0.65, 0, 0.65) for g in [math.atan2(cy, cx) + k]]
        self.add("buckle", "torso", buckle, *sweep(np.array(ring), bar(0.0125, 0.0095, 0.32, 0.8), n, closed=True, crease=38))
        if pin:
            self.add("buckle_pin", "torso", buckle, *sweep(np.array([c + v3(-size[0] - 0.003, 0, 0.007), c + v3(-0.006, 0, 0.010), c + v3(0.004, 0, 0.004)]), half_round(0.0088, 0.0055), n))

    # ------------------------------------------------------------ cloth on the body

    def cowl(self, rolls, base=(0.12, 0.04, 0.08), base_y=None, mat="Cloak", tris=2300, blend=0.004, cell=0.006, region="chest", extra=None, name="cowl"):
        """Scarf or lowered hood: thick folds melted together. rolls: list of cloth_roll(..). base: ellipsoid that closes the gaps."""
        neck = self.j("head")
        # Cloth behind the gaps between two folds, so that no armour shows through.
        between = [((a + b) / 2 * [0.93, 1, 1] - [0, 0.004, 0] - unit(((a + b) / 2 - [0, 0, neck[2]]) * [1, 0, 1]) * 0.010, np.minimum(p, q) * 0.80) for (a, p), (b, q) in zip(rolls, rolls[1:])]
        y = base_y if base_y is not None else np.mean([p[:, 1].mean() for p, _ in rolls]) - 0.012

        def f(p):
            d = None
            for path, r in rolls:
                q = loop_field(p, path, r)
                d = q if d is None else join(d, q, blend)
            for path, r in between:
                d = join(d, loop_field(p, path, r), blend)
            if base:
                d = join(d, ball(p, (0, y, neck[2]), base), 0.008)
            return extra(p, d) if extra else d

        pts = np.concatenate([p for p, _ in rolls])
        thick = max(r.max() for _, r in rolls) + 0.012
        P, N = field_mesh(f, pts.min(0) - thick, pts.max(0) + thick, cell, tris)
        # The hollow round the neck is seen from above, the underside never.
        c = P.mean(1)
        ax = np.abs(pts[:, 0]).max(), np.where(c[:, 2] > 0, pts[:, 2].max(), -pts[:, 2].min())
        under = (N.mean(1)[:, 1] < -0.55) & (np.hypot(c[:, 0] / ax[0], c[:, 2] / ax[1]) < 0.70) & (c[:, 1] < y)
        self.add(name, region, mat, P[~under], N[~under])
        return f

    def on_field(self, f, x, y, way=(0, 0, 1), z=-0.02):
        """Point and normal where a ray from inside meets a field (a cowl, say), to put a clasp there."""
        p, n = reach(f, v3(x, y, z)[None], np.asarray(way, float)[None])
        return p[0], n[0]

    def capelet(self, collar, rim_, bulge=(0.036, 0.030, 0.040), folds=2.6, depth=0.010, mat="Cloak", nu=34, nv=10, trim=None, region="capelet", name="capelet", calm=0.45):
        """Cloth that lies round neck and shoulders. collar: (rx, y, rz, z); rim_: (rx, y, rz front, rz back, z, front sinks, back sinks)."""
        def shape(u, v):
            s, c = np.sin(u), np.cos(u)
            front, back = np.clip(c, 0, 1) ** 1.6, np.clip(-c, 0, 1) ** 1.3
            r0 = np.stack([collar[0] * s, collar[1] + 0 * s, collar[2] * c + collar[3]], -1)
            r1 = np.stack([rim_[0] * np.sign(s) * np.abs(s) ** 0.85, rim_[1] - rim_[5] * front - rim_[6] * back, np.where(c > 0, rim_[2], rim_[3]) * np.sign(c) * np.abs(c) ** 0.9 + rim_[4]], -1)
            mid = (r0 + r1) / 2 + np.stack([bulge[0] * s, bulge[1] * (0.6 + 0.4 * np.abs(s)), bulge[2] * c], -1)
            w = v[..., None]
            p = (1 - w) ** 2 * r0 + 2 * w * (1 - w) * mid + w ** 2 * r1
            wave = np.sin(2 * np.pi * (folds * v + 0.10 * np.sin(3 * u + 0.6) + 0.05 * np.sin(5 * u)))
            return p, depth * np.sin(np.pi * np.clip(v * 1.04, 0, 1)) ** 0.7 * (calm + (1.2 - calm) * np.maximum(front, back)) * np.sign(wave) * np.abs(wave) ** 0.8

        U, V = np.meshgrid(np.linspace(0, 2 * np.pi, nu, endpoint=False), np.linspace(0, 1, nv))
        p, d = shape(U, V)
        e = 1e-3
        n = unit(np.cross(shape(U, np.clip(V + e, 0, 1))[0] - shape(U, np.clip(V - e, 0, 1))[0], shape(U + e, V)[0] - shape(U - e, V)[0]))
        n = np.where((n * (p - v3(0, collar[1] - 0.12, collar[3]))).sum(-1, keepdims=True) < 0, -n, n)
        G, I = p + n * (d[..., None] + 0.006), p + n * (d[..., None] * 0.6 - 0.002)
        P = np.concatenate([facing(grid_tris(G, wrap_u=True), grid_tris(n, wrap_u=True)), facing(grid_tris(I[nv // 2:], wrap_u=True), -grid_tris(n[nv // 2:], wrap_u=True))])
        self.add(name, region, mat, P, corner_normals(P, 80))
        self.add(name + "_hem", region, mat, *sweep((G[-1] + I[-1]) / 2, round_profile(5) * [0.0060, 0.0072], n[-1], closed=True, crease=70))
        if trim:
            self.add(name + "_trim", region, trim[0], *rim(G[-1], unit(G[-2] - G[-1]), n[-1], trim[1], trim[2], closed=True))
        return G, n

    def cape(self, mat="Cloak", width=(0.135, 0.215, 0.300), wrap=(62, 86, 100), depth=(0.060, 0.120, 0.150), z=(-0.075, -0.080, -0.085), top=None, hem=0.155,
             folds=6, fold=0.026, trim=None, nu=33, nv=10, tuck=0.35, seed=1, thick=0.005, wave=0.012, shade=0.45):
        """Cape as part of a cone round the back, with tubular folds that open towards the hem.

        width, wrap, depth, z: at the top, half-way and at the hem: half width, how far it reaches round (degrees from
        the middle of the back), how deep it bulges behind the line z. top: height of the upper edge (default: the
        chain's). tuck: share of the length that moves with the shoulders more than with the wind. shade: how dark the valleys are.
        """
        y_top = top if top is not None else self.j("cape_l_0")[1]
        rng = np.random.default_rng(seed)
        U, V = np.meshgrid(np.linspace(-1, 1, nu), np.linspace(0, 1, nv) ** 0.95)
        W, A, B, Z = (spline(np.array(q, float), V.ravel()).reshape(V.shape) for q in (width, wrap, depth, z))
        # Folds differ in width and lean, as cloth does.
        knots = np.cumsum(rng.uniform(0.75, 1.3, folds + 1))
        knots = (knots - knots[0]) / (knots[-1] - knots[0]) * folds
        x = np.interp((U + 1) / 2 * folds, np.arange(folds + 1), knots) + 0.10 * np.sin(2.2 * V + 3 * U)
        ridge = np.sqrt(np.sin(np.pi * x) ** 2 + 0.012)
        grow = smoothstep(0.02, 0.9, V) ** 0.8
        R = 1 + (ridge - 0.62) * fold * (0.15 + 0.85 * grow) / np.maximum(B, 0.03)
        ph = np.radians(A) * U
        s, c = np.sin(ph), np.cos(ph)
        edge = np.sin(np.radians(A))
        G = np.stack([W * R * s / np.where(A > 90, 1, edge), y_top + (hem - y_top) * V - 0.010 * (1 - ridge) * V + wave * np.cos(2 * ph) * V, Z - B * R * c], -1)
        share = smoothstep(0.0, tuck, V)
        tone = 1 - shade * np.clip(1.15 - ridge * 1.25, 0, 1) * (0.35 + 0.65 * grow)
        self.cloth_on_chain("cape", mat, G, share, thick, trim, tone=tone)
        return G

    def cloth_on_chain(self, name, mat, G, share, thick, trim, region=None, crease=75, center=(0, 0.45, 0.10), tone=None):
        """Cloth whose rows follow a hanging chain by `share` (same shape as the grid)."""
        region = region or name
        rows = np.linspace(0, 1, G.shape[0])
        line = G.mean(1)

        def shares(P):
            y = P[..., 1]
            o = np.argsort(line[:, 1])
            return np.interp(y, line[o, 1], share.mean(1)[o])

        P, N = sheet(G, thick, crease=crease, center=center)
        col = None
        if tone is not None:
            near = np.linalg.norm(P.reshape(-1, 1, 3) - G.reshape(1, -1, 3), axis=-1).argmin(1)
            col = np.repeat(tone.reshape(-1)[near].reshape(P.shape[:2])[..., None], 3, -1)
        self.add(name, region, mat, P, N, None, col, share=shares(P))
        if trim:
            m, edges, w, h = trim
            n = surface_normals(G, center)
            for path, inward, nn, closed in edge_path(G, n, edges):
                for q in (nn, -nn):
                    P, N = rim(path - nn * thick * 0.5, inward, q, w, h + thick * 0.5, 0.0022, closed, sink=0.0)
                    self.add(name + "_trim", region, m, P, N, share=shares(P))

    def tabard(self, y0, y1, half=(0.043, 0.057), z=None, point=0.036, mat="Tabard", trim=("Gold", 0.0145, 0.0048), gem=None, chain="tabard0", nv=10, front=1):
        """Cloth strip that hangs from the belt with a pointed end. z: (heights, distances in front). gem: (material, y, w, h)."""
        v = np.linspace(0, 1, nv)
        y = y0 + (y1 - y0) * v
        zs = np.interp(y, *z)
        u = np.linspace(-1, 1, 9)
        G = np.array([np.stack([u * (half[0] + (half[1] - half[0]) * a), b - point * (1 - np.abs(u)) * smoothstep(0.55, 1, a), front * (c - 0.010 * u ** 2 + 0.0015 * np.cos(u * 6) * a)], -1) for a, b, c in zip(v, y, zs)])
        self.cloth("tabard", "dyn:" + chain, mat, G, 0.005, 60, (0, (y0 + y1) / 2, 0), (trim[0], "lbr", trim[1], trim[2]) if trim else None)
        if gem:
            c = v3(0, gem[1], np.interp(gem[1], z[0][::-1] if z[0][0] > z[0][-1] else z[0], z[1][::-1] if z[0][0] > z[0][-1] else z[1]) * front)
            self.gem("tabard_gem", "dyn:" + chain, gem[0], c, v3(0, 0, front), v3(0, 1, 0), gem[2], gem[3], 0.014)
        return G

    def skirt(self, name, y0, y1, r0, r1, mat, folds=12, fold=0.024, z=0.0, a0=0, a1=360, region="robe", trim=None, nu=57, nv=12, flare=1.0, side_drop=0.0, thick=0.005, point=0.0):
        """Robe or coat skirt: a cone from (rx, rz) r0 at height y0 to r1 at y1, all round or open in front. trim as in plate(), edges "b" or, open in front, "blr".
        point: how much lower the hem runs to a V behind."""
        full = a1 - a0 >= 360
        q = np.radians(np.linspace(a0, a1, nu, endpoint=not full))
        G = []
        for v in np.linspace(0, 1, nv):
            f = v ** flare
            ridge = np.sqrt(np.sin(q * folds / 2) ** 2 + 0.02) - 0.62
            rx, rz = (r0[i] + (r1[i] - r0[i]) * f + ridge * fold * v for i in (0, 1))
            G.append(np.stack([rx * np.sin(q), y0 + (y1 - y0) * v - side_drop * v * np.abs(np.sin(q)) ** 2 - point * v * np.clip(1 - np.abs(np.pi - q) / 1.2, 0, 1), rz * np.cos(q) + z], -1))
        G = np.array(G)
        if full:
            G = np.concatenate([G, G[:, :1]], 1)
        self.cloth(name, region, mat, G, thick, 75, (0, (y0 + y1) / 2, z), trim)
        return G

    # ------------------------------------------------------------ armour of the limbs

    def shoulder_frame(self, s, lean=(0.50, 0.87, 0.02)):
        ax = unit(v3(lean[0] * s, lean[1], lean[2]))
        out = unit(v3(s, 0, 0) - ax * ax[0] * s)
        fwd = np.cross(ax, out)
        return ax, out, fwd if fwd[2] > 0 else -fwd

    def shoulder_plate(self, name, s, profile, arc, region="pauldron", center=(0.012, 0.0, 0.0), lean=(0.50, 0.87, 0.02), squash=1.0, dip=None, nu=19, nv=6, closed=False, **k):
        """Turned plate over the shoulder. profile: (radius, height along the leaning axis) from the top to the lower edge.

        arc: degrees it reaches round from the outside, (back, front) such as (-120, 120). dip(angle): lifts or lowers the
        lower edge, metres along the axis. closed: the crown goes all the way round.
        """
        ax, out, fwd = self.shoulder_frame(s, lean)
        c = self.j("uarm_" + TAG[s]) + np.array(center) * [s, 1, 1]
        prof = spline(np.array(profile, float), np.linspace(0, 1, nv))
        ph = np.linspace(arc[0], arc[1], nu)
        low = dip(ph) if dip else 0 * ph
        G = []
        for i, (r, h) in enumerate(prof):
            v = i / (nv - 1)
            f = np.radians(ph * (1 + (180 / np.abs(arc).max() - 1) * (1 - smoothstep(0.30, 0.85, v)) if closed else 1))
            G.append(c + (out * np.cos(f)[:, None] + fwd * (np.sin(f) * squash)[:, None]) * r + ax * (h + low * v ** 2)[:, None])
        G = np.array(G)
        self.plate(name, region, G, center=c - ax * 0.02, side=TAG[s], **k)
        return G

    def arm(self, s, mat="Shirt", r=(0.052, 0.045, 0.043, 0.034), wrinkles=0.0030, tris=360, to=0.86, uv=None):
        """Sleeve (or bare arm) in one piece over the elbow. r: shoulder, elbow, forearm, wrist."""
        t = TAG[s]
        sh, el, wr = self.j("uarm_" + t), self.j("farm_" + t), self.j("hand_" + t)
        ua, L = unit(el - sh), np.linalg.norm(el - sh)

        def f(p):
            d = join(bone(p, sh - ua * 0.01, el, r[0], r[1]), bone(p, el, el + (wr - el) * to, r[2], r[3]), 0.02)
            if wrinkles:
                h = (p - sh) @ ua
                k = np.clip(1 - np.abs(h - L * 0.74) / (L * 0.38), 0, 1)
                d = d - wrinkles * k * np.sin((h + 0.35 * (p[..., 2] - sh[2]) + 0.012 * np.sin(p[..., 2] * 90)) * 2 * np.pi / 0.023)
            return d

        pad = max(r) + 0.02
        P, N = field_mesh(f, np.minimum(np.minimum(sh, el), wr) - pad, np.maximum(np.maximum(sh, el), wr) + pad, 0.0048, tris)
        self.add("sleeve", "sleeve", mat, P, N, None if uv is None else np.full(P.shape[:2] + (2,), uv), side=t)

    def forearm_frame(self, s):
        """(elbow, wrist, along, outwards over the elbow, across)."""
        t = TAG[s]
        sh, el, wr = self.j("uarm_" + t), self.j("farm_" + t), self.j("hand_" + t)
        fa = unit(wr - el)
        out = (el - (sh + wr) / 2) * 2.0 + v3(0.06 * s, 0, -0.012)
        out = unit(out - fa * (out @ fa))
        return el, wr, fa, out, np.cross(fa, out)

    def vambrace(self, s, r=(0.056, 0.044, 0.040, 0.046), start=-0.004, end=0.76, crest=0.034, notch=0.010, trims=(("Gold", 0.015, 0.0060), ("Gold", 0.015, 0.0062)), ridge=None, rivets=(), mat="Steel", count=22, rows=5):
        """Forearm guard, rising to a crest over the elbow. r: along its length; start/end: share of the forearm."""
        el, wr, fa, out, side = self.forearm_frame(s)
        L = np.linalg.norm(wr - el)
        ph = np.linspace(0, 2 * np.pi, count, endpoint=False)
        w = np.angle(np.exp(1j * ph))
        up = crest * (np.clip(np.cos(ph), 0, 1) ** 1.3 - notch / max(crest, 1e-6) * np.exp(-(w / 0.20) ** 2)) - crest * 0.45 * np.clip(-np.cos(ph), 0, 1)
        G = []
        for k in np.linspace(0, 1, rows):
            t = (start * L - up) * (1 - k) + end * L * k
            rr = spline(np.array(r, float), [k])[0] + 0.004 * np.clip(np.cos(ph), 0, 1) * (1 - k)
            G.append(el + fa * t[:, None] + out * (np.cos(ph) * rr)[:, None] + side * (np.sin(ph) * rr)[:, None])
        G = np.array(G)
        t = TAG[s]
        self.tube("vambrace", "farm", mat, G, 55, 2, [(i, *q) for i, q in zip((0, -1), trims) if q], side=t)
        if ridge:
            line = G[:, 0] + out * 0.0005
            self.add("vambrace_ridge", "farm", ridge, *sweep(line, half_round(0.0062, 0.0036, 5), out), side=t)
        for a, k, rad in rivets:  # degrees from the outside, share of the length, radius
            p = at(np.concatenate([G, G[:, :1]], 1), (a % 360) / 360, k)
            n = unit(p - el - fa * ((p - el) @ fa))
            self.add("vambrace_rivet", "farm", "Gold", *dome(p, n, rad, rad * 0.62, 12, 3), side=t)
        return G

    def fist(self, s, mat="Glove", scale=1.0, grip=0.0145, tris=1080, uv=None, tint=(0.66, 0.52, 0.48), second=False):
        """Closed hand with the thumb across. Its place and turn come from the weapon or shield in the skeleton table.
        second: an empty hand that will hold the weapon as well (staff, lance), so it closes round a shaft."""
        t = TAG[s]
        el, wr, fa = self.forearm_frame(s)[:3]
        held = next((b for b in ("weapon", "shield") if b in self.table and self.table[b].get("hand", "r" if b == "weapon" else "l") == t), None)
        if held:
            y, z = self.bones[held][1][:, 1], self.bones[held][1][:, 2]
        elif second:  # the duel turns this hand with the weapon
            y, z = self.bones["weapon"][1][:, 1], self.bones["weapon"][1][:, 2]
        else:
            y = unit(v3(0, 0.15, 1) - fa * (v3(0, 0.15, 1) @ fa))
            z = fa
        H = np.stack([np.cross(y, z) * -s, y, z], 1)
        b = (-fa @ H) * [0.6, 0.45, 1]  # the arm meets the hand from behind, not through the thumb
        b = unit(b) * 0.052

        def f(p):
            return closed_fist((p - wr) @ H / scale, b, grip / scale, held is None and not second)

        P, N = field_mesh(lambda p: f(p)[0] * scale, wr - 0.082 * scale, wr + 0.082 * scale, 0.0021 * scale, tris)
        col = 1 - f(P)[1][..., None] * (1 - np.array(tint))
        self.add("fist", "hand", mat, P, N, None if uv is None else np.full(P.shape[:2] + (2,), uv), col, side=t, ao=0.9)

    # ------------------------------------------------------------ hips and legs

    def tasset(self, name, s, y0, low, a0, a1, r=(0.130, 0.102), flare=0.34, off=0.010, nu=12, nv=6, belly=0.006, mat="Steel", **k):
        """Hip plate on a cone that opens downwards. low: lower edge, a height or a function of 0 (front) .. 1 (back)."""
        u = np.linspace(0, 1, nu)
        q = np.radians(a0 + (a1 - a0) * u) * s
        end = low(u) if callable(low) else np.full(nu, float(low))
        G = []
        for v in np.linspace(0, 1, nv):
            y = y0 + (end - y0) * v
            f = (y0 - y) * flare + off + belly * math.sin(math.pi * v)
            G.append(np.stack([(r[0] + f) * np.sin(q), y, (r[1] + f) * np.cos(q)], -1))
        self.plate(name, "tasset", np.array(G), mat, (0, y0 - 0.06, 0), side=TAG[s], **k)
        return np.array(G)

    def trousers(self, mat="Trousers", hip_r=(0.118, 0.062, 0.094), r=(0.058, 0.066, 0.058, 0.044), folds=0.0035, tris=980, cell=0.0055, puff=0.0, to=0.55):
        """Both legs in one piece. r: at the hip, mid thigh, knee and below it. puff: cloth that bulges over the knee."""
        hp, kn, an = self.j("thigh_l"), self.j("shin_l"), self.j("foot_l")

        def f(q):
            p = mirror(q)
            d = ball(p, (0, hp[1] + 0.018, hp[2]), hip_r)
            leg = chain(p, [hp + v3(-0.012, -0.010, 0), (hp + kn) / 2 + v3(0.004, 0, 0.002), kn + v3(0, 0.02, 0), kn + (an - kn) * to], r, 0.03)
            if puff:
                leg = join(leg, ball(p, kn + v3(0, 0.050, 0.0), (r[1] + puff, 0.036, r[1] + puff)), 0.02)
            y = kn[1] + 0.058
            k = np.clip(1 - np.abs(p[..., 1] - y) / 0.055, 0, 1)
            return join(d, leg - folds * k * np.sin((p[..., 1] + 0.16 * p[..., 0] + 0.010 * np.sin(p[..., 2] * 60)) * 2 * np.pi / 0.027), 0.022)

        w = max(hip_r[0], kn[0] + max(r) + puff, hp[0] + max(r)) + 0.02
        P, N = field_mesh(f, (-w, (kn + (an - kn) * to)[1] - 0.05, -hip_r[2] - 0.05), (w, hp[1] + 0.09, hip_r[2] + 0.05), cell, tris)
        for s in (1, -1):
            sel = (P.mean(1)[:, 0] > 0) == (s > 0)
            self.add("trousers", "leg", mat, P[sel], N[sel], side=TAG[s])

    def greave(self, s, top=0.0, bottom=0.012, r=(0.061, 0.060, 0.056, 0.053, 0.060), dip=0.075, wide=80, back=0.0, trims=(("Gold", 0.017, 0.0062), ("Gold", 0.017, 0.0072)), keel=0.004, lean=0.0, mat="Steel", count=24, rows=6):
        """Closed plate round the shin whose upper edge runs down to a point in front. top: above the knee joint;
        bottom: above the ankle; back: how much lower the edge is behind."""
        t = TAG[s]
        kn, an = self.j("shin_" + t), self.j("foot_" + t)
        ph = np.linspace(0, 2 * np.pi, count, endpoint=False)
        w = np.abs(np.angle(np.exp(1j * ph)))
        edge = kn[1] + top - dip * np.clip(1 - w / D(wide), 0, 1) - back * np.clip(-np.cos(ph), 0, 1)
        G = []
        for k in np.linspace(0, 1, rows):
            y = edge + (an[1] + bottom - edge) * k
            f = np.clip((kn[1] + top - y) / (kn[1] + top - an[1] - bottom), 0, 1)
            rr = spline(np.array(r, float), f)
            c = an + (kn - an) * np.clip((y - an[1]) / (kn[1] - an[1]), -0.5, 1.5)[:, None]
            G.append(np.stack([c[:, 0] + np.sin(ph) * rr, y, c[:, 2] + lean * f + np.cos(ph) * (rr + 0.003 + keel * np.exp(-(w / 0.18) ** 2))], -1))
        self.tube("greave", "shin", mat, np.array(G), 45, 2, [(i, *q) for i, q in zip((0, -1), trims) if q], side=t)
        return np.array(G)

    def kneecap(self, s, w=0.060, up=0.066, down=0.068, out=0.076, ridge=0.010, trim=("Gold", 0.0120, 0.0056), mat="Steel", count=24, full=False):
        """Pointed cap that sits in the dip of the greave. It moves with the shin, so the borders never cross.

        full: border all the way round, not just over the top."""
        t = TAG[s]
        kn = self.j("shin_" + t)
        half = spline(np.array([(0.0, up), (w * 0.50, up * 0.80), (w * 0.94, up * 0.26), (w * 0.92, -down * 0.22), (w * 0.52, -down * 0.70), (0.0, -down)]), np.linspace(0, 1, count // 2 + 1))
        line = np.concatenate([half, (half * [-1, 1])[-2:0:-1]])

        def on(q):
            x, y = q[..., 0], q[..., 1]
            v = np.clip((y + down) / (up + down), 0, 1)
            z = out * np.sqrt(np.maximum(1 - (x / (w * 1.36)) ** 2, 0)) - 0.020 * np.clip(y / up, 0, 1) ** 2 - 0.016 * np.clip(-y / down, 0, 1) ** 1.5
            z = z + ridge * np.sin(np.pi * (0.06 + 0.88 * v)) * (0.6 + np.maximum(0, 1 - np.abs(x) / (w * 0.9)))
            return kn + np.stack([x, y, z], -1)

        G = on(line[None] * np.array([1.0, 0.82, 0.55, 0.28, 0.01])[:, None, None])
        ahead = unit(G - (kn - v3(0, 0, 0.02)))
        P = facing(grid_tris(G, wrap_u=True), grid_tris(ahead, wrap_u=True))
        self.add("knee_cap", "kneecap", mat, P, corner_normals(P, 26), side=t)
        n = unit(np.cross(np.roll(G[0], -1, 0) - np.roll(G[0], 1, 0), G[1] - G[0]))
        n = np.where((n * ahead[0]).sum(-1, keepdims=True) < 0, -n, n)
        along = unit(np.roll(G[0], -1, 0) - np.roll(G[0], 1, 0))
        inward = np.cross(n, along)
        inward = np.where((inward * (G[1] - G[0])).sum(-1, keepdims=True) < 0, -inward, inward)
        # The lower half lies behind the border of the greave.
        pick = np.arange(count) if full else np.arange(-round(count * 0.33), round(count * 0.33) + 1) % count
        if trim:
            self.add("knee_cap_trim", "kneecap", trim[0], *rim(G[0][pick], inward[pick], n[pick], trim[1], trim[2], closed=full, sink=0.012), side=t)

    def boot(self, s, size=(1.0, 1.0, 1.0), turn=7.0, mat="Boot", sole="Sole", toe="Steel", shaft=0.0, tris=460, seams=True, shift=0.0):
        """Heavy boot: leather body, optional steel toe, thick sole with a heel. size: width, height, length (1 = 0.12, 0.10, 0.24).
        shift: how far the boot sits in front of the ankle joint. The toe cap should end 0.11 to 0.15 in front of the joint, or it scrapes when the heel lifts."""
        t = TAG[s]
        an = self.j("foot_" + t)
        ground = an * v3(1, 0, 1) + v3(0, 0, shift)
        m = rot((0, 1, 0), turn * s)
        k = np.array(size, float)

        def place(p):
            return (np.asarray(p, float) * k) @ m.T + ground

        def f(p):
            q = ((p - ground) @ m) / k * v3(0.90, 1, 1)
            d = join(bone(q, (0, 0.046, -0.036), (0, 0.044, 0.050), 0.046, 0.046), bone(q, (0, 0.052, -0.012), (0, 0.105 + shaft, -0.010), 0.047, 0.041), 0.030)
            d = join(d, ball(q, (0, 0.040, 0.076), (0.050, 0.042, 0.047)), 0.02)
            if seams:
                # Straps of leather: a raised instep and a cuff.
                e = np.abs(q[..., 2] * 0.80 + q[..., 1] * 0.62 - 0.072)
                d = d - 0.0026 * smoothstep(0.022, 0.016, e) * (q[..., 1] > 0.02)
            return common(d, 0.014 - q[..., 1], 0.006) * k.min()

        corners = np.array([place((x, y, z)) for x in (-0.075, 0.075) for y in (0, 0.17 + shaft) for z in (-0.10, 0.145)])
        self.add("boot", "boot", mat, *field_mesh(f, corners.min(0) - [0, -0.004, 0], corners.max(0), 0.0046, tris), side=t)
        if toe:
            cap = []
            for a in np.linspace(0, 1, 5):  # from the seam forward to the tip
                g = np.linspace(-0.04, 1.04, 13) * np.pi
                r = math.cos(a * math.pi / 2 * 0.985)
                cap.append(np.stack([-0.0660 * np.cos(g) * r ** 0.9, np.maximum(0.038 - 0.018 * a + np.sin(g) * 0.0550 * r ** 0.9, 0.034), 0.070 + 0.016 * (1 - a) * np.sin(g) + 0.074 * math.sin(a * math.pi / 2)], -1))
            self.add("toe_cap", "foot", toe, *sheet(place(cap), 0.004, crease=60, back=False, center=place((0, 0.02, 0.05))), side=t)
        a = np.linspace(0, 2 * np.pi, 18, endpoint=False)
        ca = np.cos(a)
        line = np.stack([np.sin(a) * np.interp(ca, [-1, -0.2, 0.5, 1], [0.058, 0.060, 0.074, 0.070]), np.where(ca > 0, 0.132, 0.112) * np.sign(ca) * np.abs(ca) ** 0.8 + 0.016], 1)

        def pad(name, shape, y0, y1, grow=0.05):
            c = shape.mean(0)
            rows = np.array([np.stack([c[0] + (shape[:, 0] - c[0]) * q, 0 * a[:len(shape)] + y, c[1] + (shape[:, 1] - c[1]) * q], 1)
                             for q, y in ((0.0, y0), (1 - grow, y0), (1.0, y0 + 0.004), (1.0, y1 - 0.004), (0.95, y1), (0.5, y1))])
            P = outward(grid_tris(place(rows), wrap_u=True), place((c[0], (y0 + y1) / 2, c[1])))
            self.add(name, "foot", sole, P, corner_normals(P, 45), side=t)

        pad("sole", line, 0.008, 0.034)
        heel = line.copy()
        heel = np.stack([np.clip(heel[:, 0], -0.060, 0.060), np.minimum(heel[:, 1], -0.030)], 1)
        pad("sole_heel", heel * [0.97, 0.97], 0.0, 0.014, 0.02)
        ball_ = line.copy()
        ball_[:, 1] = np.maximum(ball_[:, 1], 0.004)
        pad("sole_front", ball_ * [0.97, 0.97], 0.0, 0.014, 0.02)

    def boot_cuff(self, s, y0, y1, r0, r1, mat="Boot", notch=0.0, thick=0.007, name="boot_cuff", count=24, trim=None):
        """Folded cuff or fur band round the shin, from height y0 (top) to y1. notch: cut in front."""
        t = TAG[s]
        kn, an = self.j("shin_" + t), self.j("foot_" + t)
        ph = np.linspace(0, 2 * np.pi, count, endpoint=False)
        cut = notch * np.exp(-(np.angle(np.exp(1j * ph)) / 0.17) ** 2)
        G = []
        for k, o in ((0.0, -thick * 1.6), (0.0, 0.0), (0.5, 0.0), (1.0, 0.0), (1.0, -thick * 1.6)):
            y = y0 + (y1 - y0) * k + cut * k
            c = an + (kn - an) * ((y0 + y1) / 2 - an[1]) / (kn[1] - an[1])
            rr = r0 + (r1 - r0) * k + o
            G.append(np.stack([c[0] + np.sin(ph) * rr, y, c[2] + np.cos(ph) * rr * 1.04], -1))
        self.tube(name, "shin", mat, np.array(G), 50, side=t, trims=trim or ())

    # ------------------------------------------------------------ fur

    def fur(self, name, region, roots, mat="Fur", size=0.030, length=0.075, lift=0.55, center=(0, 0, 0), strips=8, jitter=0.22, steps=7, curl=0.30, **k):
        """Fur of overlapping pointed tufts. roots: (point, direction the hair is combed, normal, scale) for every tuft, the
        lowest row first, so that each row covers the roots of the one below."""
        L = Locks(strips, 7)
        g = L.rng
        for p, way, n, q in roots:
            p, n = np.asarray(p, float), unit(n)
            way = unit(np.asarray(way, float) - n * (np.asarray(way, float) @ n) * 0.6)
            across = np.cross(n, way)
            ln, w = length * q * g.uniform(1 - jitter, 1 + jitter), size * q * g.uniform(1 - jitter * 0.6, 1 + jitter * 0.6)
            lean = across * g.uniform(-0.28, 0.28)
            L.add([p, p + (way + lean * 0.4) * ln * 0.38 + n * w * lift, p + (way + lean) * ln * 0.74 + n * w * lift * 0.9, p + (way + lean * 1.5) * ln + n * w * (lift * 0.4 + curl * g.uniform(-0.6, 1))],
                  w, w * 0.50, normals=n, steps=steps, sides=4, root=0.75, belly=0.35, point=1.9, flat=0.2)
        P, N, uv, _ = L.arrays()
        self.add(name, region, mat, P, N, uv, **k)

    def fur_collar(self, rows, y, z=0.0, open_=30, mat="Fur", base=True, region="chest", **k):
        """Fur round the neck and over the shoulders. rows: (rx, rz, height above y, count, comb outwards, comb down, scale) from the
        outermost to the innermost; open_: degrees left free in front on each side."""
        roots = []
        for i, (rx, rz, h, count, out, down, q) in enumerate(rows):
            for a in np.linspace(open_, 360 - open_, count) + (180 / count if i % 2 else 0):
                if a > 360 - open_:
                    continue
                d = v3(math.sin(D(a)), 0, math.cos(D(a)))
                back = max(0, -d[2])
                p = v3(rx * d[0], y + h - 0.02 * back, rz * d[2] + z)
                roots.append((p, d * out - v3(0, down + 0.5 * back, 0), unit(d * 0.55 + v3(0, 0.8, 0)), q))
        self.fur("collar_fur", region, roots, mat, **k)
        if base:
            rx, rz, h = rows[0][0] * 0.80, rows[0][1] * 0.80, np.mean([r[2] for r in rows])
            path = np.array([(rx * math.sin(D(a)), y + h - 0.030, rz * math.cos(D(a)) + z) for a in np.linspace(open_ + 6, 354 - open_, 22)])
            P, N = sweep(path, round_profile(8) * [0.036, 0.024], v3(0, 1, 0), crease=80)
            self.add("collar_base", region, mat, P, N, np.full(P.shape[:2] + (2,), [0.06, 0.35]))


class Trunk:
    """The body between hips and neck as rounded rings: levels = (height, half width, front, back)."""

    def __init__(self, levels, power=2.35, z=0.0):
        self.L, self.power, self.z = np.array(levels, float), power, z

    def at(self, y, a):
        """Point at height y; a = 0 is the front, positive to the fighter's left."""
        y, a = np.broadcast_arrays(np.asarray(y, float), np.asarray(a, float))
        x = np.interp(y, self.L[:, 0], np.arange(len(self.L))) / (len(self.L) - 1)
        h, f, b = [spline(self.L[:, i], x.ravel()).reshape(y.shape) for i in (1, 2, 3)]
        s, c, e = np.sin(a), np.cos(a), self.power
        k = (np.abs(s) ** e + np.abs(c) ** e) ** (-1 / e)
        return np.stack([h * s * k, y, np.where(c > 0, f, b) * c * k + self.z], -1)

    def on(self, y, a, off=0.0):
        """(points `off` above the surface, normals)."""
        e = 1e-3
        p = self.at(y, a)
        n = unit(np.cross(self.at(np.asarray(y) + e, a) - self.at(np.asarray(y) - e, a), self.at(y, np.asarray(a) + e) - self.at(y, np.asarray(a) - e)))
        n = np.where(((p - v3(0, 0, self.z)) * v3(1, 0, 1) * n).sum(-1, keepdims=True) < 0, -n, n)
        return p + n * (np.asarray(off)[..., None] if np.ndim(off) else off), n
