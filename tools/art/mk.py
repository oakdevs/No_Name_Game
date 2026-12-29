"""mk.py - tiny deterministic vector/raster illustration toolkit.

Builds painterly PNG artwork locally with ImageMagick (MVG draw commands,
gradients, blurs, compositing) and the Python standard library only.
No network, no PIL, no external fonts.
"""
from __future__ import annotations

import math
import os
import random
import shutil
import subprocess
import tempfile

MAGICK = shutil.which("magick") or "magick"
TMP_ROOT = os.environ.get("ART_TMP", "/tmp/opencode/art_build")


# ----------------------------------------------------------------------------
# color helpers
# ----------------------------------------------------------------------------
def rgb(color):
    """Accept '#rrggbb', '#rrggbbaa', (r,g,b), (r,g,b,a) -> (r,g,b) ints."""
    if isinstance(color, str):
        s = color.lstrip("#")
        if len(s) == 3:
            s = "".join(ch * 2 for ch in s)
        return int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16)
    return int(color[0]), int(color[1]), int(color[2])


def alpha_of(color, default=1.0):
    if isinstance(color, str):
        s = color.lstrip("#")
        if len(s) == 8:
            return int(s[6:8], 16) / 255.0
    elif isinstance(color, (tuple, list)) and len(color) > 3:
        return float(color[3])
    return default


def mix(c1, c2, t):
    r1, g1, b1 = rgb(c1)
    r2, g2, b2 = rgb(c2)
    t = max(0.0, min(1.0, t))
    return (int(round(r1 + (r2 - r1) * t)), int(round(g1 + (g2 - g1) * t)), int(round(b1 + (b2 - b1) * t)))


def lighten(c, t):
    return mix(c, (255, 255, 255), t)


def darken(c, t):
    return mix(c, (0, 0, 0), t)


def shade(c, k):
    """Multiply brightness by k (may exceed 1)."""
    r, g, b = rgb(c)
    return (max(0, min(255, int(r * k))), max(0, min(255, int(g * k))), max(0, min(255, int(b * k))))


def mvg_color(color, opacity=None):
    """Return an MVG color literal 'rgba(r,g,b,a)' / 'none'."""
    if color is None:
        return "none"
    if isinstance(color, str) and color.lower() in ("none", "transparent"):
        return "none"
    r, g, b = rgb(color)
    a = alpha_of(color)
    if opacity is not None:
        a *= opacity
    a = max(0.0, min(1.0, a))
    return f"rgba({r},{g},{b},{a:.4f})"


def hexc(color):
    r, g, b = rgb(color)
    return f"#{r:02x}{g:02x}{b:02x}"


# ----------------------------------------------------------------------------
# temp files / magick runner
# ----------------------------------------------------------------------------
def run(args, capture=False):
    res = subprocess.run([MAGICK] + [str(a) for a in args], capture_output=capture, text=False)
    if res.returncode != 0:
        err = res.stderr.decode("utf-8", "replace") if capture else ""
        raise RuntimeError(f"magick failed ({res.returncode}): {' '.join(str(a) for a in args)[:600]}\n{err[:2000]}")
    return res.stdout if capture else None


def workdir(name):
    d = os.path.join(TMP_ROOT, name)
    if os.path.exists(d):
        shutil.rmtree(d)
    os.makedirs(d, exist_ok=True)
    return d


def _tmp_path(d, name):
    return os.path.join(d, name)


# ----------------------------------------------------------------------------
# gradients (computed in Python as 1D strips, expanded by ImageMagick)
# ----------------------------------------------------------------------------
def _interp_stops(stops, t, with_alpha=False):
    def get(stop):
        col = stop[1]
        base = rgb(col)
        if with_alpha:
            return base + (int(round(alpha_of(col) * 255)),)
        return base

    if t <= stops[0][0]:
        return get(stops[0])
    for i in range(len(stops) - 1):
        p0, c0 = stops[i]
        p1, c1 = stops[i + 1]
        if p0 <= t <= p1:
            k = 0.0 if p1 == p0 else (t - p0) / (p1 - p0)
            # smoothstep for soft, non-banded blends
            k = k * k * (3 - 2 * k)
            if with_alpha:
                a0 = get((p0, c0))
                a1 = get((p1, c1))
                return tuple(int(round(a0[j] + (a1[j] - a0[j]) * k)) for j in range(4))
            return mix(c0, c1, k)
    return get(stops[-1])


def vgrad_alpha(path, w, h, stops):
    """Vertical multi-stop RGBA gradient (PAM strip -> PNG). Stops colors may be (r,g,b,a)."""
    stops = sorted(stops, key=lambda s: s[0])
    strip = os.path.join(os.path.dirname(path), "_strip_" + os.path.basename(path) + ".pam")
    rows = bytearray()
    for y in range(h):
        t = y / max(1, h - 1)
        rows += bytes(_interp_stops(stops, t, with_alpha=True))
    with open(strip, "wb") as f:
        f.write(b"P7\nWIDTH 1\nHEIGHT %d\nDEPTH 4\nMAXVAL 255\nTUPLTYPE RGB_ALPHA\nENDHDR\n" % h)
        f.write(rows)
    run([strip, "-filter", "cubic", "-resize", f"{w}x{h}!", "PNG32:" + path])
    os.remove(strip)
    return path


def hgrad_alpha(path, w, h, stops):
    """Horizontal multi-stop RGBA gradient (PAM strip -> PNG)."""
    stops = sorted(stops, key=lambda s: s[0])
    strip = os.path.join(os.path.dirname(path), "_strip_" + os.path.basename(path) + ".pam")
    cols = bytearray()
    for x in range(w):
        t = x / max(1, w - 1)
        cols += bytes(_interp_stops(stops, t, with_alpha=True))
    with open(strip, "wb") as f:
        f.write(b"P7\nWIDTH %d\nHEIGHT 1\nDEPTH 4\nMAXVAL 255\nTUPLTYPE RGB_ALPHA\nENDHDR\n" % w)
        f.write(cols)
    run([strip, "-filter", "cubic", "-resize", f"{w}x{h}!", "PNG32:" + path])
    os.remove(strip)
    return path


def vgrad(path, w, h, stops):
    """Vertical multi-stop gradient PNG (top -> bottom)."""
    stops = sorted(stops, key=lambda s: s[0])
    strip = os.path.join(os.path.dirname(path), "_strip_" + os.path.basename(path) + ".ppm")
    rows = bytearray()
    for y in range(h):
        t = y / max(1, h - 1)
        r, g, b = _interp_stops(stops, t)
        rows += bytes((r, g, b))
    with open(strip, "wb") as f:
        f.write(b"P6\n1 %d\n255\n" % h)
        f.write(rows)
    run([strip, "-filter", "cubic", "-resize", f"{w}x{h}!", path])
    os.remove(strip)
    return path


def hgrad(path, w, h, stops, horizontal=True):
    """Horizontal multi-stop gradient PNG (left -> right)."""
    stops = sorted(stops, key=lambda s: s[0])
    strip = os.path.join(os.path.dirname(path), "_strip_" + os.path.basename(path) + ".ppm")
    cols = bytearray()
    n = w if horizontal else h
    for x in range(n):
        t = x / max(1, n - 1)
        r, g, b = _interp_stops(stops, t)
        cols += bytes((r, g, b))
    with open(strip, "wb") as f:
        if horizontal:
            f.write(b"P6\n%d 1\n255\n" % w)
        else:
            f.write(b"P6\n1 %d\n255\n" % h)
        f.write(cols)
    if horizontal:
        run([strip, "-filter", "cubic", "-resize", f"{w}x{h}!", path])
    else:
        run([strip, "-filter", "cubic", "-resize", f"{w}x{h}!", path])
    os.remove(strip)
    return path


# ----------------------------------------------------------------------------
# vector layer builder (MVG)
# ----------------------------------------------------------------------------
class Layer:
    def __init__(self, w, h, name="layer"):
        self.w = w
        self.h = h
        self.name = name
        self.cmds = []

    # -- low level
    def raw(self, cmd):
        self.cmds.append(cmd)
        return self

    def _attrs(self, fill=None, stroke=None, sw=0.0, opacity=None, fill_opacity=None, stroke_opacity=None, cap="round", join="round", dash=None):
        f = mvg_color(fill, fill_opacity)
        s = mvg_color(stroke, stroke_opacity)
        if opacity is not None:
            f = _apply_op(f, opacity)
            s = _apply_op(s, opacity)
        out = f"fill '{f}' stroke '{s}'"
        if s != "none":
            out += f" stroke-width {sw:.3f} stroke-linecap {cap} stroke-linejoin {join}"
            if dash:
                out += f" stroke-dasharray {dash}"
        return out

    # -- primitives
    def poly(self, pts, fill=None, stroke=None, sw=0.0, opacity=None, fill_opacity=None, stroke_opacity=None, join="round"):
        if len(pts) < 3:
            return self
        coords = " ".join(f"{x:.2f},{y:.2f}" for x, y in pts)
        self.cmds.append(self._attrs(fill, stroke, sw, opacity, fill_opacity, stroke_opacity, join=join) + f" polygon {coords}")
        return self

    def path(self, d, fill=None, stroke=None, sw=0.0, opacity=None, fill_opacity=None, stroke_opacity=None, cap="round", join="round", dash=None, rule=None):
        a = self._attrs(fill, stroke, sw, opacity, fill_opacity, stroke_opacity, cap=cap, join=join, dash=dash)
        if rule:
            a += f" fill-rule {rule}"
        self.cmds.append(a + f" path '{d}'")
        return self

    def polyline(self, pts, stroke, sw=2.0, opacity=None, cap="round", join="round", fill=None, dash=None):
        coords = " ".join(f"{x:.2f},{y:.2f}" for x, y in pts)
        self.cmds.append(self._attrs(fill, stroke, sw, opacity, cap=cap, join=join, dash=dash) + f" polyline {coords}")
        return self

    def line(self, x1, y1, x2, y2, color, sw=2.0, opacity=None, cap="round", dash=None):
        self.cmds.append(self._attrs(None, color, sw, opacity, cap=cap, dash=dash) + f" line {x1:.2f},{y1:.2f} {x2:.2f},{y2:.2f}")
        return self

    def rect(self, x, y, w, h, fill=None, opacity=None, stroke=None, sw=0.0, rx=0.0, ry=0.0):
        if rx > 0 or ry > 0:
            self.cmds.append(self._attrs(fill, stroke, sw, opacity) + f" roundrectangle {x:.2f},{y:.2f} {x + w:.2f},{y + h:.2f} {rx:.2f},{ry:.2f}")
        else:
            self.cmds.append(self._attrs(fill, stroke, sw, opacity) + f" rectangle {x:.2f},{y:.2f} {x + w:.2f},{y + h:.2f}")
        return self

    def circle(self, cx, cy, r, fill=None, opacity=None, stroke=None, sw=0.0):
        self.cmds.append(self._attrs(fill, stroke, sw, opacity) + f" circle {cx:.2f},{cy:.2f} {cx + r:.2f},{cy:.2f}")
        return self

    def ellipse(self, cx, cy, rx, ry, fill=None, opacity=None, rot=0.0, stroke=None, sw=0.0):
        if rot:
            self.cmds.append("push graphic-context")
            self.cmds.append(f"translate {cx:.2f} {cy:.2f} rotate {rot:.2f}")
            self.cmds.append(self._attrs(fill, stroke, sw, opacity) + f" ellipse 0,0 {rx:.2f},{ry:.2f} 0,360")
            self.cmds.append("pop graphic-context")
        else:
            self.cmds.append(self._attrs(fill, stroke, sw, opacity) + f" ellipse {cx:.2f},{cy:.2f} {rx:.2f},{ry:.2f} 0,360")
        return self

    def group(self, transform, body_fn):
        self.cmds.append("push graphic-context")
        self.cmds.append(transform)
        tmp = Layer(self.w, self.h)
        body_fn(tmp)
        self.cmds.extend(tmp.cmds)
        self.cmds.append("pop graphic-context")
        return self

    # -- output
    def _chunks(self, limit=60000):
        """Split draw commands into balanced chunks (never split push/pop groups)."""
        chunks, cur, depth, size = [], [], 0, 0
        for cmd in self.cmds:
            c = cmd.strip()
            if c.startswith("push "):
                depth += 1
            elif c.startswith("pop "):
                depth -= 1
            cur.append(c)
            size += len(c) + 1
            if size >= limit and depth == 0:
                chunks.append("\n".join(cur))
                cur, size = [], 0
        if cur:
            chunks.append("\n".join(cur))
        return chunks

    def render(self, out, bg="none", blur=None):
        args = ["-size", f"{self.w}x{self.h}", f"xc:{bg}"]
        for ch in self._chunks():
            args += ["-draw", ch]
        if blur:
            args += ["-blur", f"0x{blur}"]
        args.append("PNG32:" + out)
        run(args)
        return out

    def render_mask(self, out, blur=None):
        """White shapes on black background (for gradient clipping)."""
        args = ["-size", f"{self.w}x{self.h}", "xc:black"]
        for ch in self._chunks():
            args += ["-draw", ch]
        if blur:
            args += ["-blur", f"0x{blur}"]
        args += ["-colorspace", "Gray", "PNG24:" + out]
        run(args)
        return out


def _apply_op(mvg_col, opacity):
    if mvg_col == "none":
        return mvg_col
    # rgba(r,g,b,a)
    inner = mvg_col[mvg_col.index("(") + 1 : -1]
    r, g, b, a = inner.split(",")
    a = float(a) * opacity
    return f"rgba({r},{g},{b},{max(0.0, min(1.0, a)):.4f})"


# ----------------------------------------------------------------------------
# compositing / effects
# ----------------------------------------------------------------------------
def composite(base, layers, out=None, mode="over", opacity=None, gravity=None, geometry=None):
    """Composite one or more PNG layers onto base. layers: path or list."""
    if isinstance(layers, str):
        layers = [layers]
    out = out or base
    args = [base]
    for lyr in layers:
        args += [lyr]
        args += ["-compose", mode, "-composite"]
    if opacity is not None:
        # apply opacity to top result is caller's job; not used here
        pass
    args.append("PNG32:" + out)
    run(args)
    return out


def screen(base, layer, out=None, opacity=None):
    if opacity is not None:
        layer = layer_with_opacity(layer, opacity)
    return composite(base, layer, out=out, mode="screen")


def layer_with_opacity(path, opacity, out=None):
    out = out or path.replace(".png", f"_op{int(opacity * 100)}.png")
    run([path, "-channel", "A", "-evaluate", "multiply", f"{opacity:.4f}", "+channel", "PNG32:" + out])
    return out


def blur(src, radius, dst=None, sigma=None):
    dst = dst or src
    rad = sigma if sigma is not None else radius
    run([src, "-blur", f"0x{rad}", "PNG32:" + dst])
    return dst


def resize(src, dst, w, h):
    run([src, "-filter", "Lanczos", "-resize", f"{w}x{h}!", "PNG32:" + dst])
    return dst


def radial_glow(d, name, w, h, cx, cy, rx, ry=None, color="#ffffff", inner=1.0, power=1.0):
    """Opaque-or-transparent elliptical radial glow PNG centered at (cx, cy)."""
    out = os.path.join(d, name + ".png")
    ry = ry or rx
    r, g, b = rgb(color)
    # build radial gradient at modest res then scale up
    base = os.path.join(d, "_rg.png")
    run(["-size", "256x256", f"radial-gradient:rgba({r},{g},{b},{inner})-rgba({r},{g},{b},0)", base])
    if power != 1.0:
        run([base, "-channel", "A", "-evaluate", "Pow", f"{power:.3f}", "+channel", base])
    run([base, "-filter", "cubic", "-resize", f"{int(round(rx * 2))}x{int(round(ry * 2))}!", out])
    return out, int(round(cx - rx)), int(round(cy - ry))


def add_glow(base, d, name, w, h, cx, cy, rx, ry=None, color="#ffffff", inner=1.0, power=1.0, mode="screen", opacity=None):
    gl, ox, oy = radial_glow(d, name, w, h, cx, cy, rx, ry, color, inner, power)
    if opacity is not None:
        gl = layer_with_opacity(gl, opacity, gl.replace(".png", "_o.png"))
    run([base, gl, "-geometry", f"{ox:+d}{oy:+d}", "-compose", mode, "-composite", "PNG32:" + base])
    return base


def add_image(base, layer, x=0, y=0, mode="over", opacity=None):
    if opacity is not None:
        layer = layer_with_opacity(layer, opacity, layer.replace(".png", f"_op{int(opacity * 100)}.png"))
    run([base, layer, "-geometry", f"{int(x):+d}{int(y):+d}", "-compose", mode, "-composite", "PNG32:" + base])
    return base


def clip_to_mask(img, mask, out=None):
    out = out or img
    run([img, mask, "-alpha", "off", "-compose", "CopyOpacity", "-composite", "PNG32:" + out])
    return out


def crop(src, dst, w, h, x=0, y=0):
    run([src, "-crop", f"{w}x{h}+{x}+{y}", "+repage", "PNG32:" + dst])
    return dst


def vignette(base, w, h, strength=0.75, power=1.7, color="#000000", cx=0.5, cy=0.5):
    d = os.path.dirname(base)
    vg = os.path.join(d, "_vig_grad.png")
    r, g, b = rgb(color)
    run(["-size", f"{w}x{h}", f"radial-gradient:rgba({r},{g},{b},0)-rgba({r},{g},{b},{strength})", "-channel", "A", "-evaluate", "Pow", f"{power:.3f}", "+channel", vg])
    run([base, vg, "-compose", "over", "-composite", "PNG32:" + base])
    return base


def noise_overlay(base, w, h, amount=0.25, seed=7, blur=0.8, mode="SoftLight", d=None):
    d = d or os.path.dirname(base)
    nz = os.path.join(d, "_noise_%s_%s.png" % (seed, mode))
    run(["-seed", str(seed), "-size", f"{w}x{h}", "plasma:fractal", "-blur", f"0x{blur}", "-colorspace", "gray", nz])
    run([nz, "-alpha", "set", "-channel", "A", "-evaluate", "set", f"{amount * 100:.1f}%", "+channel", nz])
    run([base, nz, "-compose", mode, "-composite", "PNG32:" + base])
    return base


def grain(base, amount=8.0, seed=3, d=None):
    """Fine film grain via additive gaussian noise."""
    d = d or os.path.dirname(base)
    out = os.path.join(d, "_grain.png")
    run(["-seed", str(seed), "-size", "1x1", "xc:gray50", "-attenuate", f"{amount / 50.0:.3f}", "+noise", "Gaussian", "-blur", "0x0.6", out])
    # tile a tiny noise patch across the canvas for speed
    w, h = _dims(base)
    run(["-seed", str(seed), "-size", f"{w}x{h}", "xc:gray50", "-attenuate", f"{amount / 50.0:.3f}", "+noise", "Gaussian", out])
    run([base, out, "-compose", "SoftLight", "-composite", "PNG32:" + base])
    return base


def _dims(path):
    out = run(["identify", "-format", "%w %h", path], capture=True)
    parts = out.decode().strip().split()
    return int(parts[0]), int(parts[1])


def finish(base, out, quality=95):
    """Write final optimized truecolor PNG (or RGBA if alpha present)."""
    w, h = _dims(base)
    run([base, "-strip", "-define", "png:compression-level=9", "PNG32:" + out])
    return out


def strip_png_metadata(path):
    """Remove timestamp/text chunks so repeated builds are byte-identical."""
    import struct
    with open(path, "rb") as f:
        data = f.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        return path
    out = [data[:8]]
    i = 8
    while i + 8 <= len(data):
        ln = struct.unpack(">I", data[i:i + 4])[0]
        typ = data[i + 4:i + 8]
        chunk = data[i:i + 12 + ln]
        if typ not in (b"tIME", b"tEXt", b"zTXt", b"iTXt"):
            out.append(chunk)
        i += 12 + ln
    with open(path, "wb") as f:
        f.write(b"".join(out))
    return path


def save_rgb(base, out):
    """Force opaque RGB (24-bit) PNG for backdrops."""
    run([base, "-alpha", "off", "-strip", "-define", "png:compression-level=9", "PNG24:" + out])
    strip_png_metadata(out)
    return out


def save_rgba(base, out):
    run([base, "-strip", "-define", "png:compression-level=9", "PNG32:" + out])
    strip_png_metadata(out)
    return out


# ----------------------------------------------------------------------------
# geometry helpers
# ----------------------------------------------------------------------------
def lerp(a, b, t):
    return a + (b - a) * t


def smoothstep(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def ridge_points(x0, x1, y_base, amp, seed, octaves=4, n=48, roughness=0.55, peak_fn=None, y_var=0.0):
    """Fractal-ish ridge line from noise. Returns list of (x, y) left->right."""
    rnd = random.Random(seed)
    phases = [(rnd.uniform(0, math.tau), (i + 1) * 1.0) for i in range(octaves)]
    xs = [x0 + (x1 - x0) * i / n for i in range(n + 1)]
    pts = []
    for i, x in enumerate(xs):
        u = i / n
        v = 0.0
        a = 1.0
        f = 1.0
        for ph, mult in phases:
            v += a * math.sin(u * math.tau * f * 1.7 + ph) * (0.6 + 0.4 * math.sin(u * 7.3 + ph * 0.7))
            a *= roughness
            f *= 2.0
        v = max(-1.0, min(1.0, v)) * amp
        if peak_fn is not None:
            v += peak_fn(u)
        pts.append((x, y_base + v + math.sin(u * math.pi) * y_var))
    return pts


def close_poly(pts, bottom):
    return list(pts) + [(pts[-1][0], bottom), (pts[0][0], bottom)]


def pine_tree(layer, x, base_y, height, color, width_ratio=0.42, tiers=4, opacity=None, trunk=None, lean=0.0):
    """Stylized conifer silhouette."""
    w = height * width_ratio
    top = base_y - height
    trunk = trunk or darken(color, 0.25)
    if trunk is not None:
        tw = max(1.2, w * 0.07)
        layer.poly([(x - tw + lean * 0.3, base_y), (x - tw * 0.75 + lean, top + height * 0.25),
                    (x + tw * 0.75 + lean, top + height * 0.25), (x + tw + lean * 0.3, base_y)],
                   fill=trunk, opacity=opacity)
    for t in range(tiers):
        f0 = t / tiers
        f1 = (t + 1.0) / tiers
        y_top = top + height * f0 * 0.82
        y_bot = top + height * min(1.0, f1 * 0.92 + 0.14)
        half = w * 0.5 * (0.28 + 0.78 * f1)
        cx = x + lean * (f1 * 0.9)
        # jagged tier: drooping boughs
        pts = [(cx, y_top),
               (cx + half * 0.35, lerp(y_top, y_bot, 0.55)),
               (cx + half * 0.55, lerp(y_top, y_bot, 0.42)),
               (cx + half, y_bot),
               (cx + half * 0.55, y_bot - height * 0.025),
               (cx + half * 0.15, y_bot - height * 0.005),
               (cx, y_bot - height * 0.06),
               (cx - half * 0.15, y_bot - height * 0.005),
               (cx - half * 0.55, y_bot - height * 0.025),
               (cx - half, y_bot),
               (cx - half * 0.55, lerp(y_top, y_bot, 0.42)),
               (cx - half * 0.35, lerp(y_top, y_bot, 0.55))]
        layer.poly(pts, fill=color, opacity=opacity)


def blob_cloud(pts_spec, fill, opacity=None):
    """pts_spec: list of (x, y, rx, ry) ellipses."""
    return [("ellipse", x, y, rx, ry) for (x, y, rx, ry) in pts_spec], fill, opacity


def draw_cloud(layer, ellipses, fill, opacity=None, base_y=None, base_x0=None, base_x1=None):
    for (x, y, rx, ry) in ellipses:
        layer.ellipse(x, y, rx, ry, fill=fill, opacity=opacity)
    if base_y is not None:
        layer.ellipse((base_x0 + base_x1) * 0.5, base_y, (base_x1 - base_x0) * 0.5, max(4.0, (base_y - ellipses[0][1]) * 0.35 if ellipses else 8), fill=fill, opacity=opacity)


def star_field(layer, w, h, n, seed, y_max, color="#ffffff", rmin=0.4, rmax=1.6, glow_color=None, big_every=9, opacity_scale=1.0):
    rnd = random.Random(seed)
    for i in range(n):
        x = rnd.uniform(0, w)
        y = rnd.uniform(0, y_max) ** 1.0 * 1.0
        # bias more stars near the top
        y = y_max * (rnd.random() ** 1.35)
        r = rmin + (rmax - rmin) * (rnd.random() ** 2.2)
        op = (0.35 + 0.65 * rnd.random()) * opacity_scale * (1.0 - 0.55 * y / y_max)
        layer.circle(x, y, r, fill=color, opacity=max(0.05, min(1.0, op)))
        if i % big_every == 0:
            rr = r * (3.2 + rnd.random() * 2)
            layer.line(x - rr, y, x + rr, y, color, sw=max(0.6, r * 0.55), opacity=op * 0.55)
            layer.line(x, y - rr, x, y + rr, color, sw=max(0.6, r * 0.55), opacity=op * 0.55)
            if glow_color:
                layer.circle(x, y, r * 3.0, fill=glow_color, opacity=op * 0.18)
