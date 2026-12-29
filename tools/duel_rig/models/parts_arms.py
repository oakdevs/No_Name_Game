"""Weapons and shields for the duel fighters. Mixed into parts.Fighter.

Weapons are drawn in the weapon's own space: x across the flat, y to the tip, z to the cutting edge, the origin in the
hand, or `held` below it if the skeleton table names that height. The table's "tip" and "base" are heights on the same drawing. Shields: x, y on the face, z out of
it, the origin in the hand.
"""
from surfaces import *  # noqa: F401,F403


class Arms:
    def wp(self, p):
        """Weapon space to model space."""
        o, W = self.bones["weapon"]
        return o + (np.asarray(p, float) - [0, self.table["weapon"].get("held", 0.0), 0]) @ W.T

    def sp(self, p):
        """Shield space to model space."""
        o, S = self.bones["shield"]
        return o + (np.asarray(p, float) - [0, self.table["shield"].get("held", 0.0), 0]) @ S.T

    def lathe(self, name, mat, rows, sides=12, squash=1.0, crease=45, region="weapon", at_=(0, 0, 0)):
        """Turned piece along the shaft: rows of (radius, height)."""
        q = np.linspace(0, 2 * np.pi, sides, endpoint=False)
        G = np.array([np.stack([np.sin(q) * r * squash + at_[0], 0 * q + y, np.cos(q) * r + at_[2]], 1) for r, y in rows])
        P = outward(grid_tris((self.wp if region == "weapon" else self.sp)(G), wrap_u=True), (self.wp if region == "weapon" else self.sp)((at_[0], (rows[0][1] + rows[-1][1]) / 2, at_[2])))
        self.add(name, region, mat, P, corner_normals(P, crease))

    def grip(self, y0, y1, r=0.0125, mat="Leather", pitch=0.0175, sides=9, groove=0.0018, rows=None):
        """Handle with a leather strip wound round it."""
        n = rows or max(8, int((y1 - y0) / pitch * 2.6))
        y, a = np.linspace(y0, y1, n), np.linspace(0, 2 * np.pi, sides, endpoint=False)
        A, Y = np.meshgrid(a, y)
        rr = r - groove * (1 - np.abs(np.sin(np.pi * Y / pitch + A / 2)) ** 0.6)
        P = outward(grid_tris(self.wp(np.stack([np.sin(A) * rr, Y, np.cos(A) * rr], -1)), wrap_u=True), self.wp((0, (y0 + y1) / 2, 0)))
        self.add("grip", "weapon", mat, P, corner_normals(P, 62))

    def ball_pommel(self, y, r, mat="Gold", collar=True):
        rows = [(0.0005, y - r), (r * 0.45, y - r * 0.90), (r * 0.80, y - r * 0.60), (r, y), (r * 0.86, y + r * 0.52), (r * 0.70, y + r * 0.74)]
        if collar:
            rows += [(r * 0.98, y + r * 0.80), (r * 0.98, y + r * 1.12), (r * 0.72, y + r * 1.22)]
        self.lathe("pommel", mat, rows, 16, crease=50)

    def sword(self, tip, y0=0.060, half=0.029, thick=0.0085, point=0.085, mat="Steel", flat=0.0, taper=0.94):
        """Straight blade from y0 to tip. half: half width; point: length of the tapering end; flat: half width of a flat middle."""
        ys = np.array([y0, y0 + 0.03, (y0 + tip) / 2, tip - point, tip - point * 0.995, tip - point * 0.45, tip])
        w = np.array([half, half, half * (1 + taper) / 2, half * taper, half * taper, half * taper * 0.52, 0.0004])
        G = []
        for y, q in zip(ys, w):
            k = min(1, q / (half * 0.7))
            f = min(flat, q * 0.6)
            G.append([(0, y, q), (thick * 0.42 * k, y, q * 0.76), (thick * k, y, f), (thick * k, y, -f), (thick * 0.42 * k, y, -q * 0.76), (0, y, -q), (-thick * 0.42 * k, y, -q * 0.76), (-thick * k, y, -f), (-thick * k, y, f), (-thick * 0.42 * k, y, q * 0.76)])
        P = outward(grid_tris(self.wp(np.array(G)), wrap_u=True), self.wp((0, (y0 + tip) / 2, 0)))
        self.add("blade", "weapon", mat, P, corner_normals(P, 11))

    def guard(self, span=0.105, top=(0.070, 0.060, 0.050, 0.030), low=(0.036, 0.040, 0.030, 0.012), deep=(0.0185, 0.0145, 0.0085), mat="Gold", gem=None, gem_y=None, gem_size=(0.020, 0.026), crease=34):
        """Crossguard. top, low: heights of its upper and lower outline from the middle to the end (falling numbers droop to the hand).

        gem: material of a stone on both faces.
        """
        z = np.linspace(-1, 1, 25)
        a = np.abs(z)
        t, b = spline(np.array(top, float), a), spline(np.array(low, float), a)
        d = np.interp(a, [0, 0.55, 1], deep)
        G = []
        for q, hi, lo, dd in zip(z * span, t, b, d):
            m, h = (hi + lo) / 2, (hi - lo) / 2
            G.append([(0, m + h, q), (dd * 0.70, m + h * 0.78, q), (dd, m + h * 0.30, q), (dd, m - h * 0.30, q), (dd * 0.70, m - h * 0.78, q), (0, m - h, q), (-dd * 0.70, m - h * 0.78, q), (-dd, m - h * 0.30, q), (-dd, m + h * 0.30, q), (-dd * 0.70, m + h * 0.78, q)])
        G = np.array(G)
        G = np.concatenate([np.broadcast_to(G[0].mean(0), G[:1].shape), G, np.broadcast_to(G[-1].mean(0), G[:1].shape)])
        P = outward(grid_tris(self.wp(G), wrap_u=True), self.wp((0, (top[0] + low[0]) / 2, 0)))
        self.add("guard", "weapon", mat, P, corner_normals(P, crease))
        if gem:
            _, W = self.bones["weapon"]
            y = gem_y if gem_y is not None else (top[0] + low[0]) / 2
            for s in (-1, 1):
                self.gem("guard_gem", "weapon", gem, self.wp((deep[0] * s, y, 0)), W[:, 0] * s, W[:, 1], *gem_size, 0.010, mat, 0.0075)

    def crescent(self, edge, back, neck, thick=(0.014, 0.0100, 0.0088, 0.0003), mats=("Steel", "Steel"), border=None, side=1, name="axe", rows=17):
        """Axe blade: three outlines from top to bottom as (y, z) points: cutting edge, inner line of the bevel, the root at the socket.

        mats: (cheek, edge). border: material of a raised band between the two, as (material, width). side -1: a second blade behind.
        """
        a = np.linspace(0, 1, rows)
        E, B, C = (spline(np.array(q, float), a) * [1, side] for q in (edge, back, neck))
        lay = [("cheek", mats[0], [(C, thick[0]), (C * 0.45 + B * 0.55, (thick[0] + thick[1]) / 2), (B, thick[1])]), ("edge", mats[1], [(B, thick[1]), (B * 0.55 + E * 0.45, thick[2] * 0.72), (E, thick[3])])]
        c = self.wp((0, C[:, 0].mean(), (C[:, 1].mean() + B[:, 1].mean()) / 2))
        for part, mat, r in lay:
            g = np.array([np.column_stack([np.full(rows, x), p]) for p, x in r])
            soup = []
            for q in (1, -1):
                G = self.wp(g * [q, 1, 1])
                n = np.broadcast_to(self.bones["weapon"][1][:, 0] * q, G.shape)
                soup.append(facing(grid_tris(G), grid_tris(n)))
            if part == "cheek":
                for e in (0, -1):
                    soup.append(outward(grid_tris(self.wp(np.stack([g[:, e], g[:, e] * [-1, 1, 1]]))), c))
            P = np.concatenate(soup)
            self.add(f"{name}_{part}", "weapon", mat, P, corner_normals(P, 28))
        if border:
            m, w = border
            for q in (1, -1):
                path = self.wp(np.column_stack([np.full(rows, thick[1] * q), B]))
                inward = unit(self.wp(np.column_stack([np.full(rows, thick[1] * q), C])) - path)
                self.add(f"{name}_border", "weapon", m, *rim(path, inward, np.broadcast_to(self.bones["weapon"][1][:, 0] * q, path.shape), w, 0.0042, over=0.004, crease=30))

    def block(self, name, mat, y0, y1, z0, z1, x, bevel=0.006, chamfer=0.22, crease=32):
        """Bevelled bar across the shaft (hammer head, poll, socket) from z0 to z1. x: half thickness."""
        yc, h = (y0 + y1) / 2, (y1 - y0) / 2
        G = []
        for z, k in ((z0, 0.0), (z0, 1 - bevel / h * 1.2), (z0 + bevel, 1.0), (z1 - bevel, 1.0), (z1, 1 - bevel / h * 1.2), (z1, 0.0)):
            c = 1 - chamfer
            G.append([(sx * x * k, yc + sy * h * k, z) for sx, sy in ((-1, -c), (-c, -1), (c, -1), (1, -c), (1, c), (c, 1), (-c, 1), (-1, c))])
        P = outward(grid_tris(self.wp(G), wrap_u=True), self.wp((0, yc, (z0 + z1) / 2)))
        self.add(name, "weapon", mat, P, corner_normals(P, crease))

    def spearhead(self, y0, tip, half=0.034, thick=0.012, mat="Steel", belly=0.32):
        """Leaf-shaped point of a lance or spear."""
        t = np.linspace(0, 1, 10)
        w = half * np.interp(t, [0, belly, 0.75, 1], [0.35, 1.0, 0.52, 0.01])
        G = np.array([[(0, y, q), (thick * min(1, q / half * 1.6), y, 0), (0, y, -q), (-thick * min(1, q / half * 1.6), y, 0)] for y, q in zip(y0 + (tip - y0) * t, w)])
        P = outward(grid_tris(self.wp(G), wrap_u=True), self.wp((0, (y0 + tip) / 2, 0)))
        self.add("spearhead", "weapon", mat, P, corner_normals(P, 14))

    def crystal(self, name, mat, y, r, h, sides=6, z=0.0):
        """Faceted stone on a staff."""
        rows = [(0.0005, y - h * 0.5), (r * 0.8, y - h * 0.16), (r, y + h * 0.08), (r * 0.62, y + h * 0.30), (0.0005, y + h * 0.5)]
        self.lathe(name, mat, rows, sides, crease=8, at_=(0, 0, z))

    # ------------------------------------------------------------ shields

    def shield_handle(self, face, r=0.0125, half=0.060, mat="Leather", mount="Gold"):
        """Bow-shaped handle through the fist. face: distance of the shield in front of the hand."""
        S = self.bones["shield"][1]
        y = np.linspace(-half, half, 11)
        z = np.interp(np.abs(y), [0, half * 0.62, half], [0.0, 0.004, face * 0.80])
        low = self.table["shield"].get("held", 0.0)  # the hand need not be behind the middle
        self.add("shield_handle", "shield", mat, *sweep(self.sp(np.stack([0 * y, y + low, z], 1)), round_profile(8) * r, S[:, 0], crease=70))
        for q in (-half, half):
            self.add("shield_mount", "shield", mount, *sweep(self.sp([[0, q + low, face * 0.62], [0, q + low, face * 0.92]]), bar(0.036, 0.013, 0.3, 1.0), S[:, 1]))

    def round_shield(self, r, face, bulge=0.030, mat="Shield", rim_=("Gold", 0.020, 0.0085), ring=None, boss=("Gold", 0.050, 0.030), studs=(), back="Leather", segments=30):
        """Round shield, its face `face` in front of the hand. ring: (material, radius, width); studs: (radius, count, size, first degree)."""
        z = lambda q: face + bulge * (1 - (np.asarray(q) / r) ** 2)
        a = np.linspace(0, 2 * np.pi, segments, endpoint=False)
        S = self.bones["shield"][1]
        polar = lambda q, up=0.0: np.stack([np.sin(a) * q, np.cos(a) * q, 0 * a + z(q) + up], -1)
        out = np.broadcast_to(S[:, 2], (segments, 3))
        for name, m, sgn, dz in (("shield_field", mat, 1, 0.0), ("shield_back", back, -1, -0.012)):
            G = self.sp(np.array([polar(r * k, dz) for k in (0.004, 0.45, 0.78, 1.0)]))
            P = facing(grid_tris(G, wrap_u=True), grid_tris(np.broadcast_to(S[:, 2] * sgn, G.shape), wrap_u=True))
            self.add(name, "shield", m, P, corner_normals(P, 60))
        m, w, h = rim_
        edge = self.sp(polar(r))
        self.add("shield_rim", "shield", m, *sweep(edge, np.array([[w * 0.35, -0.016], [w * 0.5, 0.0], [w * 0.38, h * 0.8], [w * 0.12, h * 1.1], [-w * 0.12, h * 1.1], [-w * 0.5, h * 0.3], [-w * 0.52, -0.016]]), out, closed=True, crease=45))
        if ring:
            m, q, w = ring
            self.add("shield_ring", "shield", m, *sweep(self.sp(polar(q)), half_round(w, w * 0.62, 6), out, closed=True, crease=60))
        for q, count, size, first in studs:
            for i in range(count):
                g = D(first + 360 * i / count)
                self.add("shield_stud", "shield", rim_[0], *dome(self.sp((math.sin(g) * q, math.cos(g) * q, z(q) - 0.001)), S[:, 2], size, size * 0.65, 8, 2))
        if boss:
            m, q, h = boss
            self.add("shield_boss", "shield", m, *dome(self.sp((0, 0, z(0) + 0.004)), S[:, 2], q * 0.86, h, 20, 4))
            self.add("shield_boss_rim", "shield", m, *sweep(self.sp(polar(q, 0.001)), half_round(q * 0.34, q * 0.16, 5), out, closed=True, crease=60))
        self.shield_handle(face)

    def heater_shield(self, outline, face, mat="Shield", trim="Gold", curve_=1.1, line=0.026, back="Leather", w=0.027):
        """Shield with an outline of your own: (x, y) points of the right half from top to bottom, 0 <= x. curve_: how much it bends round the arm."""
        right = spline(np.array(outline, float), np.linspace(0, 1, 22))
        L = np.concatenate([right, (right * [-1, 1])[-2:0:-1]])
        S = self.bones["shield"][1]
        c = L.mean(0)

        def on(q, up=0.0):
            return self.sp(np.stack([q[:, 0], q[:, 1], face + up - curve_ * q[:, 0] ** 2], -1))

        def inset(d):
            t = np.roll(L, -1, 0) - np.roll(L, 1, 0)
            n = unit(np.stack([t[:, 1], -t[:, 0]], 1))
            q = L - n * d * np.where((n * (L - c)).sum(1) > 0, 1, -1)[:, None]
            q[:, 0] = np.where(np.sign(q[:, 0]) == np.sign(L[:, 0]), q[:, 0], 0.0)
            return q

        for name, m, sgn, up in (("shield_field", mat, 1, 0.0), ("shield_back", back, -1, -0.011)):
            G = np.array([on(c + (L - c) * k, up) for k in (0.02, 0.5, 0.98)])
            P = facing(grid_tris(G, wrap_u=True), grid_tris(np.broadcast_to(S[:, 2] * sgn, G.shape), wrap_u=True))
            self.add(name, "shield", m, P, corner_normals(P, 60))
        z = np.broadcast_to(S[:, 2], (len(L), 3))
        self.add("shield_rim", "shield", trim, *sweep(on(inset(w * 0.48)), np.array([[w / 2, -0.012], [w * 0.53, 0.004], [w * 0.35, 0.0105], [-w * 0.35, 0.0105], [-w * 0.52, 0.004], [-w / 2, -0.012]]), z, closed=True, crease=40))
        if line:
            self.add("shield_line", "shield", trim, *sweep(on(inset(w + line * 0.5)), half_round(0.0054, 0.0034, 4), z, closed=True, crease=50))
        self.shield_handle(face)
        return on
