"""scenery.py - shared landscape/architecture building blocks for backdrops."""
from __future__ import annotations

import math
import os
import random

import mk
from mk import mix, lighten, darken, shade, hexc


class Scene:
    def __init__(self, name, w=1280, h=720):
        self.name = name
        self.w = w
        self.h = h
        self.d = mk.workdir(name)
        self.base = os.path.join(self.d, "base.png")
        self._n = 0

    def tmp(self, label):
        self._n += 1
        return os.path.join(self.d, f"l{self._n:03d}_{label}.png")

    # ------------------------------------------------------------------ base
    def start(self, stops):
        mk.vgrad(self.base, self.w, self.h, stops)
        return self.base

    def overlay(self, layer, mode="over", opacity=None):
        if opacity is not None:
            layer = mk.layer_with_opacity(layer, opacity, layer.replace(".png", "_o.png"))
        mk.composite(self.base, layer, mode=mode)
        return self.base

    def draw(self, fn, label="layer", blur=None, mode="over", opacity=None):
        L = mk.Layer(self.w, self.h)
        fn(L)
        p = L.render(self.tmp(label), blur=blur)
        if opacity is not None:
            p = mk.layer_with_opacity(p, opacity, p.replace(".png", "_o.png"))
        mk.composite(self.base, p, mode=mode)
        return p

    def draw_cut(self, fn, cut_fn, label="cut", blur=None, mode="over", opacity=None):
        """Render layer from fn(L), punch transparent holes where cut_fn(L) draws, then composite."""
        L = mk.Layer(self.w, self.h)
        fn(L)
        p = L.render(self.tmp(label))
        M = mk.Layer(self.w, self.h)
        cut_fn(M)
        m = M.render(self.tmp(label + "_cut"))
        out = p.replace(".png", "_cut.png")
        mk.run([p, m, "-compose", "DstOut", "-composite", "PNG32:" + out])
        if blur:
            mk.blur(out, blur)
        if opacity is not None:
            out = mk.layer_with_opacity(out, opacity, out.replace(".png", "_o.png"))
        mk.composite(self.base, out, mode=mode)
        return out

    def grad(self, fn, stops, label="gshape", blur=None, mode="over", opacity=None, horizontal=False):
        L = mk.Layer(self.w, self.h)
        fn(L)
        mask = L.render_mask(self.tmp(label + "_m"), blur=blur)
        g = self.tmp(label + "_g")
        if horizontal:
            mk.hgrad(g, self.w, self.h, stops)
        else:
            mk.vgrad(g, self.w, self.h, stops)
        mk.clip_to_mask(g, mask)
        if opacity is not None:
            g = mk.layer_with_opacity(g, opacity, g.replace(".png", "_o.png"))
        mk.composite(self.base, g, mode=mode)
        return g

    def hgrad(self, fn, x0, x1, stops, label="hshape", blur=None, mode="over", opacity=None):
        """Gradient-filled shapes where gradient spans x0..x1 (rest clamped)."""
        L = mk.Layer(self.w, self.h)
        fn(L)
        mask = L.render_mask(self.tmp(label + "_m"), blur=blur)
        g = self.tmp(label + "_g")
        span = max(2, int(round(x1 - x0)))
        strip = os.path.join(self.d, "_hg_strip.pam")
        sp = sorted(stops, key=lambda s: s[0])
        cols = bytearray()
        for x in range(span):
            t = x / max(1, span - 1)
            r, gg, b = mk._interp_stops(sp, t)
            cols += bytes((r, gg, b))
        with open(strip, "wb") as f:
            f.write(b"P7\nWIDTH %d\nHEIGHT 1\nDEPTH 3\nMAXVAL 255\nTUPLTYPE RGB\nENDHDR\n" % span)
            f.write(cols)
        # place on full canvas via extent
        full = self.tmp(label + "_full")
        mk.run(["-size", f"{self.w}x{self.h}", "xc:black", strip, "-geometry", f"+{int(round(x0))}+0", "-compose", "over", "-composite", full])
        mk.clip_to_mask(full, mask)
        if opacity is not None:
            full = mk.layer_with_opacity(full, opacity, full.replace(".png", "_o.png"))
        mk.composite(self.base, full, mode=mode)
        return full

    def glow(self, cx, cy, rx, ry=None, color="#ffffff", inner=1.0, power=1.0, mode="screen", opacity=None):
        mk.add_glow(self.base, self.d, f"glow{self._n}", self.w, self.h, cx, cy, rx, ry, color, inner, power, mode, opacity)
        self._n += 1
        return self.base

    def vband(self, y0, y1, stops, mode="over", opacity=None, blur=None):
        """Vertical RGBA gradient band spanning y0..y1 (float positions allowed)."""
        hh = max(2, int(round(y1 - y0)))
        g = self.tmp("vband")
        mk.vgrad_alpha(g, self.w, hh, stops)
        if opacity is not None:
            g = mk.layer_with_opacity(g, opacity, g.replace(".png", "_o.png"))
        mk.add_image(self.base, g, 0, y0, mode)
        return g

    def hband(self, x0, x1, stops, mode="over", opacity=None):
        ww = max(2, int(round(x1 - x0)))
        g = self.tmp("hband")
        mk.hgrad_alpha(g, ww, self.h, stops)
        if opacity is not None:
            g = mk.layer_with_opacity(g, opacity, g.replace(".png", "_o.png"))
        mk.add_image(self.base, g, x0, 0, mode)
        return g

    def finish(self, out_path, vignette=0.55, vig_power=1.8, vig_color="#000000", noise=0.22, noise_blur=1.0, seed=11, grain_amt=0.0, grade=None):
        if grade:
            # grade: list of (mode, stops_rgba or (color, opacity)) full-canvas washes
            pass
        mk.noise_overlay(self.base, self.w, self.h, noise, seed, noise_blur, d=self.d)
        if grain_amt:
            mk.grain(self.base, grain_amt, seed + 1, d=self.d)
        if vignette:
            mk.vignette(self.base, self.w, self.h, vignette, vig_power, vig_color)
        os.makedirs(os.path.dirname(out_path), exist_ok=True)
        mk.save_rgb(self.base, out_path)
        return out_path


# ----------------------------------------------------------------------------
# sky / clouds / celestial bodies
# ----------------------------------------------------------------------------
def draw_sun_disc(S, cx, cy, r, color="#fff6d8", glow_color="#ffcf70", glow_rx=420, glow_ry=280, halo=True):
    if halo:
        S.glow(cx, cy, glow_rx, glow_ry, glow_color, inner=0.85, power=1.7, mode="screen", opacity=0.85)
        S.glow(cx, cy, glow_rx * 0.45, glow_ry * 0.45, lighten(glow_color, 0.35), inner=1.0, power=1.8, mode="screen", opacity=0.9)
    def body(L):
        L.circle(cx, cy, r, fill=color)
    S.draw(body, "sun", blur=1.2)


def cloud_bank(S, cx, cy, width, height, body_color, light_color, rim_color=None, seed=1, n=9, opacity=1.0,
               blur_body=5.0, blur_light=7.0, mode="over", drift=0.0, flat_base=True, body_blur=None):
    """Painterly cumulus/stratus bank built from puffs: dark body + lit upper puffs + rim."""
    rnd = random.Random(seed)
    puffs = []
    for i in range(n):
        u = (i + 0.5) / n
        u = 0.5 + (u - 0.5) * 0.92
        env = math.sin(u * math.pi) ** 0.7
        px = cx - width * 0.5 + u * width
        py = cy + rnd.uniform(-0.10, 0.10) * height - env * height * 0.18 + drift * (u - 0.5)
        rx = width / n * rnd.uniform(0.75, 1.35) * (0.7 + 0.5 * env)
        ry = height * rnd.uniform(0.34, 0.62) * (0.65 + 0.45 * env)
        puffs.append((px, py, rx, ry))
        # secondary small top puff
        if rnd.random() < 0.8:
            puffs.append((px + rx * rnd.uniform(-0.3, 0.3), py - ry * rnd.uniform(0.35, 0.7),
                          rx * rnd.uniform(0.35, 0.6), ry * rnd.uniform(0.35, 0.6)))

    def body(L):
        for (px, py, rx, ry) in puffs:
            L.ellipse(px, py, rx, ry, fill=body_color)
        if flat_base:
            L.ellipse(cx, cy + height * 0.10, width * 0.5, height * 0.20, fill=body_color)

    def lights(L):
        for (px, py, rx, ry) in puffs:
            L.ellipse(px - rx * 0.10, py - ry * 0.42, rx * 0.80, ry * 0.55, fill=light_color)

    def rims(L):
        for (px, py, rx, ry) in puffs:
            L.ellipse(px - rx * 0.14, py - ry * 0.66, rx * 0.55, ry * 0.28, fill=rim_color)

    p1 = S.draw(body, "cloud_b", blur=blur_body if body_blur is None else body_blur, opacity=opacity)
    p2 = S.draw(lights, "cloud_l", blur=blur_light, opacity=opacity)
    if rim_color is not None:
        p3 = S.draw(rims, "cloud_r", blur=blur_light * 0.8, opacity=opacity * 0.85)
    return p1


def haze_band(S, y0, y1, color, alpha=0.55, mid=0.5, mode="over"):
    c = mk.rgb(color)
    stops = [(0.0, (c[0], c[1], c[2], 0.0)), (mid, (c[0], c[1], c[2], alpha)), (1.0, (c[0], c[1], c[2], 0.0))]
    return S.vband(y0, y1, stops, mode=mode)


def stars(S, n=160, seed=5, y_max=360, color="#ffffff", big_every=11, rmin=0.4, rmax=1.5, glow_color=None, opacity=1.0, label="stars"):
    rnd = random.Random(seed)

    def body(L):
        for i in range(n):
            x = rnd.uniform(0, S.w)
            y = y_max * (rnd.random() ** 1.3)
            r = rmin + (rmax - rmin) * (rnd.random() ** 2.0)
            op = (0.30 + 0.70 * rnd.random()) * (1.0 - 0.5 * y / y_max) * opacity
            L.circle(x, y, r, fill=color, opacity=max(0.04, min(1.0, op)))
            if i % big_every == 0:
                rr = r * (3.2 + rnd.random() * 2.4)
                L.line(x - rr, y, x + rr, y, color, sw=max(0.6, r * 0.5), opacity=op * 0.5)
                L.line(x, y - rr, x, y + rr, color, sw=max(0.6, r * 0.5), opacity=op * 0.5)
                if glow_color:
                    L.circle(x, y, r * 3.2, fill=glow_color, opacity=op * 0.22)
    S.draw(body, label, blur=0.35)
    # tiny sharp copy for crisp bright stars
    S.draw(body, label + "_crisp", opacity=0.55)


def rays(S, ox, oy, angles_deg, length, spread_deg, color, opacity=0.16, blur=8.0, label="rays"):
    def body(L):
        for a in angles_deg:
            a0 = math.radians(a - spread_deg)
            a1 = math.radians(a + spread_deg)
            p1 = (ox + math.cos(a0) * length, oy + math.sin(a0) * length)
            p2 = (ox + math.cos(a1) * length, oy + math.sin(a1) * length)
            L.poly([(ox, oy), p1, p2], fill=color, opacity=opacity)
    S.draw(body, label, blur=blur, mode="screen")


def birds(S, specs, color="#1a1a24", opacity=0.8, label="birds"):
    """specs: list of (x, y, size, flap)."""
    def body(L):
        for (x, y, s, flap) in specs:
            d = (f"M {x - s:.1f} {y - s * flap:.1f} Q {x - s * 0.45:.1f} {y - s * (0.55 + flap * 0.4):.1f} {x:.1f} {y:.1f} "
                 f"Q {x + s * 0.45:.1f} {y - s * (0.55 + flap * 0.4):.1f} {x + s:.1f} {y - s * flap:.1f}")
            L.path(d, fill=None, stroke=color, sw=max(1.0, s * 0.16), opacity=opacity)
    S.draw(body, label, blur=0.3)


# ----------------------------------------------------------------------------
# terrain layers
# ----------------------------------------------------------------------------
def ridge_poly(pts, bottom=None):
    bottom = bottom if bottom is not None else 100000
    return list(pts) + [(pts[-1][0], bottom), (pts[0][0], bottom)]


def mountain_layer(S, pts, top_color, bottom_color, bottom, label="mtn", haze=None, blur=None, opacity=None):
    """Gradient-filled mountain silhouette from ridge pts."""
    def shape(L):
        L.poly(ridge_poly(pts, bottom), fill="#ffffff")
    S.grad(shape, [(0.0, top_color), (0.55, mix(top_color, bottom_color, 0.55)), (1.0, bottom_color)], label=label, blur=blur, opacity=opacity)


def ridge_y(pts, x):
    """Interpolate ridge polyline y at x."""
    if x <= pts[0][0]:
        return pts[0][1]
    for i in range(len(pts) - 1):
        x0, y0 = pts[i]
        x1, y1 = pts[i + 1]
        if x0 <= x <= x1:
            t = 0.0 if x1 == x0 else (x - x0) / (x1 - x0)
            return y0 + (y1 - y0) * t
    return pts[-1][1]


def jagged_ridge(x0, x1, base_y, peaks, seed=1, rough=0.18, bottom=820):
    """Build sharp-peaked ridge. peaks: list of (u, y, width_u) describing peaks above base_y.
    Returns ridge points list. y absolute; base_y is the valley floor-ish reference line."""
    rnd = random.Random(seed)
    n = 140
    pts = []
    for i in range(n + 1):
        u = i / n
        x = x0 + (x1 - x0) * u
        y = base_y
        for (pu, py, wu) in peaks:
            d = abs(u - pu) / wu
            if d < 1.0:
                # triangular peak with slight concave slope and roughness
                prof = (1.0 - d) ** 1.15
                y = min(y, base_y - (base_y - py) * prof)
        y += rnd.uniform(-rough, rough) * 30
        pts.append((x, y))
    return pts


def snow_caps(S, pts, snowline_y, color="#ffffff", shade_color="#c9d8ee", seed=3, depth=46, opacity=0.95, label="snow", bottom=None):
    """Add snow fields to ridge portions above snowline_y, with jagged lower edges."""
    rnd = random.Random(seed)
    n = len(pts)
    i = 0
    caps = []
    while i < n:
        if pts[i][1] < snowline_y:
            j = i
            while j + 1 < n and pts[j + 1][1] < snowline_y:
                j += 1
            if j - i >= 1:
                seg = pts[i:j + 1]
                # lower zigzag boundary
                low = []
                for k in range(len(seg) - 1, -1, -1):
                    x, y = seg[k]
                    d = min(depth, depth * 0.35 + (snowline_y - y) * 0.75 + rnd.uniform(-10, 16))
                    d = max(6.0, d) + rnd.uniform(0, 14)
                    low.append((x + rnd.uniform(-3, 3), y + d))
                caps.append((seg, low))
            i = j + 1
        else:
            i += 1

    def body(L):
        for seg, low in caps:
            L.poly(list(seg) + low, fill=color, opacity=opacity)

    def shd(L):
        for seg, low in caps:
            # shadow facets under lower edge
            for k in range(0, len(low) - 1, 2):
                x, y = low[k]
                L.poly([(x, y - 4), low[k + 1], (x + rnd.uniform(6, 18), y + rnd.uniform(2, 10))], fill=shade_color, opacity=opacity * 0.8)

    if caps:
        S.draw(body, label, blur=0.6)
        S.draw(shd, label + "_sh", blur=1.8, opacity=0.55)


def peak_facets(S, pts, light_color, dark_color, peaks_x, base_y, light_op=0.35, dark_op=0.3, label="facets"):
    """Triangular light/shadow facets radiating down from given peak x positions."""
    def shape(L):
        for (px, side, reach, drop) in peaks_x:
            py = ridge_y(pts, px)
            # right face (shadow) or left face (light)
            if side > 0:
                qx, qy = px + reach, base_y - drop
                L.poly([(px, py), (px + reach * 0.25, py + (base_y - py) * 0.5), (qx, qy)], fill=dark_color, opacity=dark_op)
            else:
                qx, qy = px - reach, base_y - drop
                L.poly([(px, py), (px - reach * 0.25, py + (base_y - py) * 0.5), (qx, qy)], fill=light_color, opacity=light_op)
    S.draw(shape, label, blur=2.2)


def pine_forest(S, x0, x1, base_fn, count, hmin, hmax, colors, seed=1, label="forest", blur=None, opacity=None, width_ratio=0.40, tiers=4, jitter=6.0, min_step=0.0):
    """Draw a band of pine silhouettes. base_fn(x) -> ground y. colors: list of colors cycled/randomly chosen."""
    rnd = random.Random(seed)
    trees = []
    for i in range(count):
        u = (i + rnd.uniform(0.15, 0.85)) / count
        x = x0 + (x1 - x0) * u
        # size envelope: bigger toward center of band or random
        env = 0.72 + 0.28 * math.sin(u * math.pi * 2.7 + rnd.uniform(0, 1.5)) ** 2
        h = (hmin + (hmax - hmin) * (rnd.random() ** 1.3)) * env
        trees.append((x, h, rnd.choice(colors), rnd.uniform(-1, 1) * jitter * 0.2, rnd.choice((3, 4, 4, 5)), rnd.uniform(-0.02, 0.02) * h))

    def body(L):
        for (x, h, col, _, tr, lean) in trees:
            gy = base_fn(x) + rnd.uniform(-jitter, jitter) * 0.35
            mk.pine_tree(L, x, gy, h, col, width_ratio=width_ratio, tiers=tr, lean=lean)

    S.draw(body, label, blur=blur, opacity=opacity)
    return trees


# ----------------------------------------------------------------------------
# architecture: towers, walls, flags, windows, banners
# ----------------------------------------------------------------------------
def flag_pole(L, x, y, pole_h, flag_size, pole_color, flag_color, flag_light=None, direction=1, opacity=None):
    L.line(x, y, x, y - pole_h, pole_color, sw=max(1.2, flag_size * 0.06), opacity=opacity)
    top = y - pole_h
    s = flag_size
    d = direction
    # wavy pennant
    p = (f"M {x:.1f} {top:.1f} Q {x + d * s * 0.55:.1f} {top - s * 0.10:.1f} {x + d * s * 1.7:.1f} {top + s * 0.28:.1f} "
         f"Q {x + d * s * 0.95:.1f} {top + s * 0.42:.1f} {x + d * s * 0.25:.1f} {top + s * 0.72:.1f} L {x:.1f} {top + s * 0.66:.1f} Z")
    L.path(p, fill=flag_color, opacity=opacity)
    if flag_light:
        p2 = (f"M {x:.1f} {top:.1f} Q {x + d * s * 0.55:.1f} {top - s * 0.10:.1f} {x + d * s * 1.7:.1f} {top + s * 0.28:.1f} "
              f"Q {x + d * s * 0.8:.1f} {top + s * 0.22:.1f} {x:.1f} {top + s * 0.34:.1f} Z")
        L.path(p2, fill=flag_light, opacity=(opacity or 1.0) * 0.85)


def banner(L, x, y, w, h, color, trim=None, trim_color="#ffd27a", emblem=None, emblem_color=None, opacity=None, notch=True):
    """Hanging vertical banner from (x,y) centered."""
    bot = y + h
    if notch:
        d = f"M {x - w / 2:.1f} {y:.1f} L {x + w / 2:.1f} {y:.1f} L {x + w / 2:.1f} {bot:.1f} L {x:.1f} {bot - h * 0.12:.1f} L {x - w / 2:.1f} {bot:.1f} Z"
    else:
        d = f"M {x - w / 2:.1f} {y:.1f} L {x + w / 2:.1f} {y:.1f} L {x + w / 2:.1f} {bot:.1f} L {x - w / 2:.1f} {bot:.1f} Z"
    L.path(d, fill=color, opacity=opacity)
    if trim:
        L.rect(x - w / 2, y, w, max(1.5, h * 0.06), fill=trim_color, opacity=opacity)
    if emblem:
        cx, cy = x, y + h * 0.42
        if emblem == "diamond":
            r = w * 0.26
            L.poly([(cx, cy - r), (cx + r * 0.8, cy), (cx, cy + r), (cx - r * 0.8, cy)], fill=emblem_color or trim_color, opacity=opacity)
        elif emblem == "sun":
            L.circle(cx, cy, w * 0.2, fill=emblem_color or trim_color, opacity=opacity)
            for k in range(8):
                a = k * math.pi / 4
                L.line(cx + math.cos(a) * w * 0.24, cy + math.sin(a) * w * 0.24, cx + math.cos(a) * w * 0.34, cy + math.sin(a) * w * 0.34,
                       emblem_color or trim_color, sw=max(1.0, w * 0.05), opacity=opacity)
        elif emblem == "cross":
            L.rect(cx - w * 0.06, cy - w * 0.28, w * 0.12, w * 0.56, fill=emblem_color or trim_color, opacity=opacity)
            L.rect(cx - w * 0.22, cy - w * 0.10, w * 0.44, w * 0.12, fill=emblem_color or trim_color, opacity=opacity)


def tower(L, x, base_y, w, h, color, roof="flat", roof_color=None, roof_h=None, light_color=None, dark_color=None,
          light_side="left", windows=2, win_color="#ffd27a", win_alpha=0.9, win_w=None, flag=None, flag_color=None,
          flag_light=None, flag_dir=1, banner_cfg=None, merlons=True, rim=None, rim_side=None, rim_w=None,
          taper=0.0, flatten=0.10, roof_overhang=0.12, opacity=None, window_top=0.2, window_gap=0.55, door=False,
          door_color=None, top_band=True, bands=None):
    """Draw a fantasy tower. roof: 'flat' | 'cone' | 'dome' | 'battlement' (same as flat)."""
    hw_b = w * 0.5
    hw_t = w * 0.5 - taper
    ytop = base_y - h
    light_color = light_color or lighten(color, 0.18)
    dark_color = dark_color or darken(color, 0.22)
    if rim_side is None:
        rim_side = light_side
    rim_w = rim_w if rim_w is not None else max(1.5, w * 0.06)

    # body
    body = [(x - hw_b, base_y), (x - hw_t, ytop), (x + hw_t, ytop), (x + hw_b, base_y)]
    L.poly(body, fill=color, opacity=opacity)
    # cylindrical shading: lit strip + dark strip (interpolate widths across taper)
    sw_l = w * 0.24
    if light_color:
        if light_side == "left":
            L.poly([(x - hw_b, base_y), (x - hw_t, ytop), (x - hw_t + sw_l * 0.8, ytop), (x - hw_b + sw_l, base_y)], fill=light_color, opacity=opacity)
        else:
            L.poly([(x + hw_b, base_y), (x + hw_t, ytop), (x + hw_t - sw_l * 0.8, ytop), (x + hw_b - sw_l, base_y)], fill=light_color, opacity=opacity)
    if dark_color:
        sw_d = w * 0.20
        if light_side == "left":
            L.poly([(x + hw_b, base_y), (x + hw_t, ytop), (x + hw_t - sw_d * 0.8, ytop), (x + hw_b - sw_d, base_y)], fill=dark_color, opacity=opacity)
        else:
            L.poly([(x - hw_b, base_y), (x - hw_t, ytop), (x - hw_t + sw_d * 0.8, ytop), (x - hw_b + sw_d, base_y)], fill=dark_color, opacity=opacity)
    # optional stone bands
    if bands:
        for frac in bands:
            yy = ytop + h * frac
            hw = mk.lerp(hw_t, hw_b, frac)
            L.line(x - hw, yy, x + hw, yy, darken(color, 0.18), sw=max(1.0, h * 0.012), opacity=(opacity or 1.0) * 0.5)

    # roof / battlements
    if roof in ("cone", "spire"):
        rh = roof_h or w * 1.25
        ov = w * roof_overhang
        rc = roof_color or darken(color, 0.25)
        rl = lighten(rc, 0.22)
        rd = darken(rc, 0.22)
        # curved spire silhouette
        d = (f"M {x - hw_t - ov:.1f} {ytop:.1f} Q {x - hw_t * 0.42:.1f} {ytop - rh * 0.55:.1f} {x:.1f} {ytop - rh:.1f} "
             f"Q {x + hw_t * 0.42:.1f} {ytop - rh * 0.55:.1f} {x + hw_t + ov:.1f} {ytop:.1f} Z")
        L.path(d, fill=rc, opacity=opacity)
        # lit facet
        if light_side == "left":
            dl = (f"M {x - hw_t - ov:.1f} {ytop:.1f} Q {x - hw_t * 0.42:.1f} {ytop - rh * 0.55:.1f} {x:.1f} {ytop - rh:.1f} "
                  f"L {x:.1f} {ytop:.1f} Z")
            L.path(dl, fill=rl, opacity=(opacity or 1.0) * 0.85)
            dr = (f"M {x:.1f} {ytop:.1f} L {x:.1f} {ytop - rh:.1f} Q {x + hw_t * 0.42:.1f} {ytop - rh * 0.55:.1f} {x + hw_t + ov:.1f} {ytop:.1f} Z")
        else:
            dr = (f"M {x + hw_t + ov:.1f} {ytop:.1f} Q {x + hw_t * 0.42:.1f} {ytop - rh * 0.55:.1f} {x:.1f} {ytop - rh:.1f} "
                  f"L {x:.1f} {ytop:.1f} Z")
            L.path(dr, fill=rl, opacity=(opacity or 1.0) * 0.85)
            dl = (f"M {x:.1f} {ytop:.1f} L {x:.1f} {ytop - rh:.1f} Q {x - hw_t * 0.42:.1f} {ytop - rh * 0.55:.1f} {x - hw_t - ov:.1f} {ytop:.1f} Z")
        L.path(dl, fill=rd, opacity=(opacity or 1.0) * 0.8)
        tip_y = ytop - rh
        if flag:
            flag_pole(L, x, tip_y + 1, flag * 1.15, flag, darken(rc, 0.3), flag_color, flag_light, direction=flag_dir, opacity=opacity)
    elif roof == "dome":
        rh = roof_h or w * 0.62
        rc = roof_color or color
        d = (f"M {x - hw_t - w * 0.05:.1f} {ytop:.1f} C {x - hw_t - w * 0.05:.1f} {ytop - rh * 1.15:.1f} {x + hw_t + w * 0.05:.1f} {ytop - rh * 1.15:.1f} {x + hw_t + w * 0.05:.1f} {ytop:.1f} Z")
        L.path(d, fill=rc, opacity=opacity)
        L.ellipse(x - hw_t * 0.3, ytop - rh * 0.55, hw_t * 0.55, rh * 0.28, fill=lighten(rc, 0.2), opacity=(opacity or 1.0) * 0.7)
        tip_y = ytop - rh * 0.86
        if flag:
            flag_pole(L, x, tip_y, flag * 1.15, flag, darken(rc, 0.3), flag_color, flag_light, direction=flag_dir, opacity=opacity)
    else:
        mh = max(3.5, min(11.0, w * 0.20))
        ext = w * 0.07
        if top_band:
            L.rect(x - hw_t - ext, ytop - mh * 0.25, 2 * (hw_t + ext), mh * 0.75, fill=color, opacity=opacity)
            L.rect(x - hw_t - ext, ytop - mh * 0.25, 2 * (hw_t + ext), max(1.2, mh * 0.22), fill=lighten(color, 0.16), opacity=(opacity or 1.0) * 0.8)
        if merlons:
            n_m = max(2, int(round(2 * (hw_t + ext) / max(5.0, w * 0.26))))
            mw = 2 * (hw_t + ext) / (2 * n_m - 1)
            for k in range(n_m):
                mx = x - hw_t - ext + k * 2 * mw
                L.rect(mx, ytop - mh, mw, mh * 0.9, fill=color, opacity=opacity)
                L.rect(mx, ytop - mh, mw, max(1.0, mh * 0.2), fill=lighten(color, 0.18), opacity=(opacity or 1.0) * 0.75)
        tip_y = ytop - mh
        if banner_cfg:
            banner(L, x, ytop + h * 0.06, banner_cfg.get("w", w * 0.5), banner_cfg.get("h", h * 0.42),
                   banner_cfg.get("color", "#8e1f2a"), trim=banner_cfg.get("trim", True), trim_color=banner_cfg.get("trim_color", "#ffd27a"),
                   emblem=banner_cfg.get("emblem"), emblem_color=banner_cfg.get("emblem_color"), opacity=opacity)

    # rim light strip along one edge
    if rim:
        rw = rim_w
        if rim_side == "left":
            L.poly([(x - hw_b, base_y), (x - hw_t, ytop), (x - hw_t + rw, ytop), (x - hw_b + rw, base_y)], fill=rim, opacity=opacity)
        else:
            L.poly([(x + hw_b, base_y), (x + hw_t, ytop), (x + hw_t - rw, ytop), (x + hw_b - rw, base_y)], fill=rim, opacity=opacity)

    # windows
    if windows > 0:
        ww = win_w or max(2.2, w * 0.10)
        wh = ww * 2.1
        for i in range(windows):
            fy = window_top + i * (window_gap / max(1, windows))
            wy = ytop + h * fy
            if wy + wh > base_y - 2:
                continue
            L.rect(x - ww * 0.5, wy, ww, wh, fill=win_color, opacity=win_alpha * (opacity if opacity is not None else 1.0))
            L.circle(x, wy, ww * 0.5, fill=win_color, opacity=win_alpha * (opacity if opacity is not None else 1.0))
    if door:
        dw = w * 0.32
        dh = h * 0.34
        dc = door_color or darken(color, 0.45)
        L.rect(x - dw * 0.5, base_y - dh, dw, dh, fill=dc, opacity=opacity)
        L.circle(x, base_y - dh, dw * 0.5, fill=dc, opacity=opacity)


def wall(L, x0, x1, base_y, h, color, light_color=None, dark_color=None, merlons=True, mh=None, mw=None, gap=None,
         rim=None, rim_side="left", rim_w=2.0, opacity=None, top_color=None, base_flare=0.0, base_taper=0.0, blocks=True,
         win_color=None, windows=0, seed=4, has_gate=None, gate_color=None):
    """Curtain wall between x0..x1 with crenellations. base_y is bottom (ground); top at base_y - h."""
    xl, xr = min(x0, x1), max(x0, x1)
    ytop = base_y - h
    mh = mh if mh is not None else max(4.0, h * 0.16)
    # wall body (slight trapezoid flare at base)
    L.poly([(xl - base_flare, base_y), (xl - base_taper, ytop), (xr + base_taper, ytop), (xr + base_flare, base_y)], fill=color, opacity=opacity)
    # top slab
    L.rect(xl - base_taper, ytop, (xr - xl) + 2 * base_taper, max(2.5, mh * 0.55), fill=top_color or lighten(color, 0.10), opacity=opacity)
    if light_color:
        # upper band lit
        L.poly([(xl - base_taper, ytop), (xr + base_taper, ytop), (xr + base_taper, ytop + h * 0.22), (xl - base_taper, ytop + h * 0.22)],
               fill=light_color, opacity=(opacity or 1.0) * 0.5)
    if dark_color:
        L.poly([(xl - base_flare, base_y), (xl - base_taper, ytop + h * 0.5), (xr + base_taper, ytop + h * 0.5), (xr + base_flare, base_y)],
               fill=dark_color, opacity=(opacity or 1.0) * 0.6)
    if blocks:
        rnd = random.Random(seed)
        rows = max(2, int(h / max(8.0, h * 0.14)))
        for r in range(1, rows):
            yy = ytop + h * r / rows
            L.line(xl, yy, xr, yy, darken(color, 0.22), sw=1.0 + h * 0.004, opacity=(opacity or 1.0) * 0.35)
            # vertical joints
            step = max(14.0, h * 0.36)
            off = rnd.uniform(0, step)
            xx = xl + off
            while xx < xr:
                L.line(xx, yy - h / rows, xx, yy, darken(color, 0.22), sw=1.0, opacity=(opacity or 1.0) * 0.25)
                xx += step
    if merlons:
        mw = mw if mw is not None else max(6.0, h * 0.22)
        gap = gap if gap is not None else mw * 0.85
        step = mw + gap
        n = max(1, int(round((xr - xl - gap) / step)))
        total = n * mw + (n - 1) * gap
        start = xl + ((xr - xl) - total) * 0.5
        for k in range(n):
            mx = start + k * step
            L.rect(mx, ytop - mh, mw, mh * 0.92, fill=color, opacity=opacity)
            L.rect(mx, ytop - mh, mw, max(1.2, mh * 0.22), fill=top_color or lighten(color, 0.16), opacity=(opacity or 1.0) * 0.8)
    if rim:
        if rim_side == "left":
            L.poly([(xl - base_flare, base_y), (xl - base_taper, ytop), (xl - base_taper + rim_w, ytop), (xl - base_flare + rim_w, base_y)], fill=rim, opacity=opacity)
        else:
            L.poly([(xr + base_flare, base_y), (xr + base_taper, ytop), (xr + base_taper - rim_w, ytop), (xr + base_flare - rim_w, base_y)], fill=rim, opacity=opacity)
    if windows and win_color:
        rnd = random.Random(seed + 9)
        for k in range(windows):
            wx = xl + (xr - xl) * (k + 0.5) / windows + rnd.uniform(-4, 4)
            wy = ytop + h * 0.42
            ww = max(2.2, h * 0.07)
            L.rect(wx - ww * 0.5, wy, ww, ww * 2.2, fill=win_color, opacity=(opacity or 1.0) * 0.9)
    if has_gate:
        gx, gw, gh = has_gate
        gc = gate_color or darken(color, 0.5)
        L.rect(gx - gw * 0.5, base_y - gh, gw, gh, fill=gc, opacity=opacity)
        L.circle(gx, base_y - gh, gw * 0.5, fill=gc, opacity=opacity)
        L.circle(gx, base_y - gh, gw * 0.36, fill=gate_color or darken(color, 0.65), opacity=opacity)
        L.rect(gx - gw * 0.36, base_y - gh, gw * 0.72, gh, fill=darken(color, 0.62), opacity=opacity)


def castle(L, cx, base_y, scale, color, light_color=None, dark_color=None, rim=None, rim_side="left",
           layout=None, win_color="#ffd27a", win_alpha=0.9, flag_color="#c0392b", flag_light=None, roof_color=None,
           opacity=None, flat=False, flag_dir=1):
    """Compose a castle from a list of component dicts in local coords (origin = cx, base_y, unit = scale px).
    component: {'t': 'tower'|'wall'|'keep'|'gate', ...}
    """
    light_color = light_color or lighten(color, 0.16)
    dark_color = dark_color or darken(color, 0.22)
    for comp in layout or []:
        t = comp.get("t", "tower")
        if t == "tower":
            x = cx + comp["x"] * scale
            w = comp["w"] * scale
            h = comp["h"] * scale
            roof = comp.get("roof", "flat")
            rc = comp.get("roof_color", roof_color)
            tower(L, x, base_y + comp.get("dy", 0) * scale, w, h, color,
                  roof=roof, roof_color=rc, roof_h=comp.get("roof_h", 0) * scale if comp.get("roof_h") else None,
                  light_color=light_color if comp.get("lit", not flat) else None,
                  dark_color=dark_color if comp.get("lit", not flat) else None,
                  light_side=comp.get("light_side", "left"),
                  windows=comp.get("windows", 1), win_color=comp.get("win_color", win_color), win_alpha=comp.get("win_alpha", win_alpha),
                  win_w=comp.get("win_w", 0) * scale if comp.get("win_w") else None,
                  flag=comp.get("flag", 0) * scale if comp.get("flag") else None, flag_color=comp.get("flag_color", flag_color),
                  flag_light=comp.get("flag_light", flag_light), flag_dir=comp.get("flag_dir", flag_dir),
                  banner_cfg=comp.get("banner"), rim=comp.get("rim", rim), rim_side=comp.get("rim_side", rim_side),
                  rim_w=comp.get("rim_w", 0) * scale if comp.get("rim_w") else None,
                  taper=comp.get("taper", 0.0) * scale, door=comp.get("door", False),
                  opacity=opacity, window_top=comp.get("window_top", 0.22), window_gap=comp.get("window_gap", 0.55),
                  bands=comp.get("bands"))
        elif t == "wall":
            x0 = cx + comp["x0"] * scale
            x1 = cx + comp["x1"] * scale
            h = comp["h"] * scale
            wall(L, x0, x1, base_y + comp.get("dy", 0) * scale, h, color,
                 light_color=None if flat else light_color, dark_color=None if flat else dark_color,
                 merlons=comp.get("merlons", True),
                 mh=comp.get("mh", 0) * scale if comp.get("mh") else None,
                 mw=comp.get("mw", 0) * scale if comp.get("mw") else None,
                 rim=comp.get("rim", rim), rim_side=comp.get("rim_side", rim_side),
                 rim_w=comp.get("rim_w", 2.0) * scale, opacity=opacity,
                 gate_color=comp.get("gate_color"), has_gate=tuple([cx + comp["gate"][0] * scale, comp["gate"][1] * scale, comp["gate"][2] * scale]) if comp.get("gate") else None,
                 windows=comp.get("windows", 0), win_color=comp.get("win_color", win_color), seed=comp.get("seed", 4))
        elif t == "banner":
            banner(L, cx + comp["x"] * scale, base_y + comp["y"] * scale, comp["w"] * scale, comp["h"] * scale,
                   comp.get("color", "#8e1f2a"), trim=comp.get("trim", True), trim_color=comp.get("trim_color", "#ffd27a"),
                   emblem=comp.get("emblem"), emblem_color=comp.get("emblem_color"), opacity=opacity)


# ----------------------------------------------------------------------------
# water / particles / foreground
# ----------------------------------------------------------------------------
def reflection_streaks(S, d, x0, x1, y0, y1, color, count=40, seed=1, opacity=0.5, max_len=None, thickness=5.0, blur=3.0, mode="screen", label="refl", taper=True):
    rnd = random.Random(seed)

    def body(L):
        for i in range(count):
            t = rnd.random()
            y = y0 + (y1 - y0) * (t ** 1.2)
            span = (x1 - x0)
            cx = (x0 + x1) * 0.5 + rnd.uniform(-0.5, 0.5) * span * (0.35 + 0.65 * t)
            half = (max_len or span * 0.5) * rnd.uniform(0.08, 0.38) * (0.5 + 0.7 * t)
            th = thickness * rnd.uniform(0.35, 1.1) * (0.6 + 0.7 * t)
            a = opacity * rnd.uniform(0.35, 1.0)
            L.ellipse(cx, y, half, th, fill=color, opacity=a)
    S.draw(body, label, blur=blur, mode=mode)


def sparkle_dots(S, specs, color="#ffffff", glow_color=None, label="sparkle", blur=0.4):
    """specs: (x,y,r,opacity)."""
    def body(L):
        for (x, y, r, op) in specs:
            if glow_color and r > 1.4:
                L.circle(x, y, r * 3.4, fill=glow_color, opacity=op * 0.20)
            L.circle(x, y, r, fill=color, opacity=op)
    S.draw(body, label, blur=blur, mode="screen")


def particles(S, n, seed, x0, x1, y0, y1, colors, rmin=1.0, rmax=3.2, op_min=0.3, op_max=0.95, glow_color=None, glow_scale=3.5, glow_op=0.25, label="particles", blur=0.5, mode="screen", y_power=1.0):
    rnd = random.Random(seed)
    specs = []
    for _ in range(n):
        x = rnd.uniform(x0, x1)
        y = y0 + (y1 - y0) * (rnd.random() ** y_power)
        r = rmin + (rmax - rmin) * (rnd.random() ** 1.8)
        op = op_min + (op_max - op_min) * rnd.random()
        specs.append((x, y, r, op, rnd.choice(colors)))
    def body(L):
        for (x, y, r, op, col) in specs:
            if glow_color:
                L.circle(x, y, r * glow_scale, fill=glow_color, opacity=op * glow_op)
            L.circle(x, y, r, fill=col, opacity=op)
    S.draw(body, label, blur=blur, mode=mode)
    return specs


def snow_streaks(S, n, seed, colors=("#ffffff",), rmin=0.9, rmax=3.0, op_min=0.25, op_max=0.85, label="snow"):
    rnd = random.Random(seed)

    def body(L):
        for _ in range(n):
            x = rnd.uniform(-20, S.w + 20)
            y = rnd.uniform(-10, S.h)
            r = rmin + (rmax - rmin) * (rnd.random() ** 1.7)
            op = op_min + (op_max - op_min) * rnd.random()
            col = rnd.choice(colors)
            if r > rmax * 0.72 and rnd.random() < 0.6:
                # soft bokeh flake
                L.circle(x, y, r * 1.7, fill=col, opacity=op * 0.35)
            if rnd.random() < 0.4:
                L.ellipse(x + r * 0.8, y - r * 0.4, r * 1.5, r * 0.42, fill=col, opacity=op * 0.6, rot=-20)
            else:
                L.circle(x, y, r, fill=col, opacity=op)

    S.draw(body, label, blur=0.55)


def grass_tufts(S, x0, x1, base_fn, count, seed, colors, hmin=14, hmax=44, sw=2.2, label="grass", blur=None, opacity=None, spread=3.0):
    rnd = random.Random(seed)

    def body(L):
        for _ in range(count):
            x = rnd.uniform(x0, x1)
            by = base_fn(x)
            n_blades = rnd.randint(3, 6)
            for _b in range(n_blades):
                bx = x + rnd.uniform(-10, 10)
                hh = rnd.uniform(hmin, hmax)
                bend = rnd.uniform(-0.45, 0.45) * hh
                col = rnd.choice(colors)
                d = f"M {bx - spread * 0.4:.1f} {by:.1f} Q {bx + bend * 0.3:.1f} {by - hh * 0.6:.1f} {bx + bend:.1f} {by - hh:.1f} Q {bx + bend * 0.3 + spread * 0.5:.1f} {by - hh * 0.55:.1f} {bx + spread * 0.4:.1f} {by:.1f} Z"
                L.path(d, fill=col, opacity=opacity)
    S.draw(body, label, blur=blur)


def dead_tree(layer, x, base_y, height, color, seed=1, lean=0.0, branches=7, opacity=None, width=None):
    """Gnarled leafless tree silhouette."""
    rnd = random.Random(seed)
    w0 = width or height * 0.085
    top_x = x + lean
    top_y = base_y - height

    def branch(x0, y0, length, angle, w, depth):
        x1 = x0 + math.cos(angle) * length
        y1 = y0 + math.sin(angle) * length
        mx = (x0 + x1) * 0.5 + rnd.uniform(-0.18, 0.18) * length
        my = (y0 + y1) * 0.5 + rnd.uniform(-0.12, 0.12) * length
        d = (f"M {x0:.1f} {y0:.1f} Q {mx:.1f} {my:.1f} {x1:.1f} {y1:.1f} "
             f"Q {mx + w * 0.6:.1f} {my + w * 0.5:.1f} {x0 + w * 0.35:.1f} {y0:.1f} Z")
        layer.path(d, fill=color, opacity=opacity)
        if depth > 0:
            nb = 2 if depth > 1 else rnd.choice((1, 2, 2))
            for k in range(nb):
                ang = angle + rnd.uniform(-0.75, 0.75) + (0.35 if k else -0.35)
                ang = max(-1.9, min(-0.25, ang)) if depth == 1 else ang
                branch(x1, y1, length * rnd.uniform(0.55, 0.75), ang, w * 0.62, depth - 1)

    # trunk as tapered polygon with slight curve
    mid_x = (x + top_x) * 0.5 + rnd.uniform(-0.06, 0.06) * height
    mid_y = (base_y + top_y) * 0.5
    trunk = (f"M {x - w0 * 1.05:.1f} {base_y:.1f} Q {mid_x - w0 * 0.5:.1f} {mid_y:.1f} {top_x - w0 * 0.28:.1f} {top_y:.1f} "
             f"L {top_x + w0 * 0.22:.1f} {top_y:.1f} Q {mid_x + w0 * 0.5:.1f} {mid_y:.1f} {x + w0 * 1.0:.1f} {base_y:.1f} Z")
    layer.path(trunk, fill=color, opacity=opacity)
    for k in range(branches):
        t = rnd.uniform(0.35, 0.95)
        bx = mk.lerp(x, top_x, t)
        by = mk.lerp(base_y, top_y, t)
        side = rnd.choice((-1, 1))
        ang = -math.pi * 0.5 + side * rnd.uniform(0.45, 1.05)
        branch(bx, by, height * rnd.uniform(0.22, 0.42) * (1.15 - t * 0.5), ang, w0 * rnd.uniform(0.36, 0.55) * (1.1 - t * 0.6), 2)
    # roots flare
    layer.poly([(x - w0 * 2.0, base_y + 2), (x - w0 * 0.9, base_y - height * 0.08), (x + w0 * 0.9, base_y - height * 0.08), (x + w0 * 2.0, base_y + 2)], fill=color, opacity=opacity)


def snow_flake(L, x, y, r, color="#ffffff", opacity=0.8, sw=1.2, rot=0.0):
    for k in range(3):
        a = rot + k * math.pi / 3
        dx, dy = math.cos(a) * r, math.sin(a) * r
        L.line(x - dx, y - dy, x + dx, y + dy, color, sw=sw, opacity=opacity)
    for k in range(6):
        a = rot + k * math.pi / 3
        bx, by = x + math.cos(a) * r * 0.62, y + math.sin(a) * r * 0.62
        for s in (-0.6, 0.6):
            aa = a + s
            L.line(bx, by, bx + math.cos(aa) * r * 0.3, by + math.sin(aa) * r * 0.3, color, sw=sw * 0.8, opacity=opacity)


def saguaro(layer, x, base_y, height, color, light_color=None, arms=2, seed=1, opacity=None, sw=None):
    """Saguaro cactus silhouette with arms. Draw with thick round-capped strokes."""
    rnd = random.Random(seed)
    sw = sw or height * 0.16
    rust = lighten(color, 0.16) if not light_color else light_color

    def limb(pts, w):
        layer.polyline(pts, stroke=color, sw=w, opacity=opacity, cap="round", join="round")
        if light_color:
            off = w * 0.16
            layer.polyline([(px - off, py) for px, py in pts], stroke=light_color, sw=w * 0.28, opacity=(opacity if opacity is not None else 1.0) * 0.8)

    limb([(x, base_y + 4), (x, base_y - height * 0.50), (x, base_y - height)], sw)
    for k in range(arms):
        side = -1 if k % 2 == 0 else 1
        ay = base_y - height * rnd.uniform(0.34, 0.52)
        reach = height * rnd.uniform(0.20, 0.28) * side
        up = height * rnd.uniform(0.18, 0.30)
        ar = sw * 0.70
        limb([(x, ay + height * 0.05), (x + reach, ay + height * 0.05), (x + reach, ay + height * 0.05), (x + reach, ay - up)], ar)
