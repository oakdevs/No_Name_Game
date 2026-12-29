"""tilekit.py - deterministic seamless tile-texture toolkit (Python stdlib + ImageMagick 7).

Everything here is designed around TOROIDAL (wrap-around) coordinates on a
512x512 canvas so generated terrain textures tile seamlessly:

* Periodic value noise / fBm evaluated directly on the torus.
* Toroidal Voronoi (jittered grid, 3x3 neighbour search, optional coordinate
  warp, anisotropic metric and higher-order p-norm for angular/rounded cells).
* `TileLayer`: an MVG draw-list builder that automatically emits wrapped copies
  of every primitives that touches/crosses a canvas edge.
* ImageMagick helpers that ALWAYS pass `-virtual-pixel tile` before any blur or
  convolution so soft layers wrap around the edges instead of fading to black.
* Opaque RGB PNG writers that strip timestamps/metadata for byte-identical
  rebuilds.

No PIL, no numpy, no network. Only `python3` stdlib and ImageMagick 7 (`magick`).
"""
from __future__ import annotations

import math
import os
import random
import shutil
import struct
import subprocess

SIZE = 512
MAGICK = shutil.which("magick") or "magick"
TMP_ROOT = os.environ.get("TILE_ART_TMP", "/tmp/opencode/tile_art_build")


# ----------------------------------------------------------------------------
# basic helpers
# ----------------------------------------------------------------------------
def clamp(x, lo=0.0, hi=1.0):
    return lo if x < lo else (hi if x > hi else x)


def lerp(a, b, t):
    return a + (b - a) * t


def smoothstep(edge0, edge1, x):
    if edge0 == edge1:
        return 0.0 if x < edge0 else 1.0
    t = clamp((x - edge0) / (edge1 - edge0))
    return t * t * (3.0 - 2.0 * t)


def hexrgb(color):
    """'#rrggbb' or (r,g,b) -> (r,g,b) ints."""
    if isinstance(color, str):
        s = color.lstrip("#")
        if len(s) == 3:
            s = "".join(ch * 2 for ch in s)
        return int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16)
    return int(color[0]), int(color[1]), int(color[2])


def rgbhex(r, g, b):
    return "#%02x%02x%02x" % (max(0, min(255, int(round(r)))),
                              max(0, min(255, int(round(g)))),
                              max(0, min(255, int(round(b)))))


def mixc(c1, c2, t):
    r1, g1, b1 = hexrgb(c1)
    r2, g2, b2 = hexrgb(c2)
    t = clamp(t)
    return (int(round(r1 + (r2 - r1) * t)),
            int(round(g1 + (g2 - g1) * t)),
            int(round(b1 + (b2 - b1) * t)))


def lightenc(c, t):
    return mixc(c, (255, 255, 255), t)


def darkenc(c, t):
    return mixc(c, (0, 0, 0), t)


def scalec(c, k):
    r, g, b = hexrgb(c)
    return (max(0, min(255, int(round(r * k)))),
            max(0, min(255, int(round(g * k)))),
            max(0, min(255, int(round(b * k)))))


def mvg_rgba(color, opacity=1.0):
    if color is None:
        return "none"
    r, g, b = hexrgb(color)
    a = clamp(opacity, 0.0, 1.0)
    return f"rgba({r},{g},{b},{a:.4f})"


def jitter_color(rng, color, amount=0.08, hue_bias=(1.0, 1.0, 1.0)):
    """Randomly perturb a color's value/hue slightly for painterly variation."""
    r, g, b = hexrgb(color)
    k = 1.0 + rng.uniform(-amount, amount)
    r = clamp((r * k + rng.uniform(-amount, amount) * 255 * 0.35) * hue_bias[0], 0, 255)
    g = clamp((g * k + rng.uniform(-amount, amount) * 255 * 0.35) * hue_bias[1], 0, 255)
    b = clamp((b * k + rng.uniform(-amount, amount) * 255 * 0.35) * hue_bias[2], 0, 255)
    return (int(r), int(g), int(b))


# ----------------------------------------------------------------------------
# ImageMagick runner / temp files
# ----------------------------------------------------------------------------
def run(args, capture=False):
    res = subprocess.run([MAGICK] + [str(a) for a in args], capture_output=capture)
    if res.returncode != 0:
        err = res.stderr.decode("utf-8", "replace") if capture else ""
        raise RuntimeError("magick failed (%d): %s\n%s" % (res.returncode, " ".join(str(a) for a in args)[:600], err[:2000]))
    return res.stdout if capture else None


def workdir(name):
    d = os.path.join(TMP_ROOT, name)
    if os.path.exists(d):
        shutil.rmtree(d)
    os.makedirs(d, exist_ok=True)
    return d


# ----------------------------------------------------------------------------
# raw PPM / PGM IO (fast, no compression, deterministic)
# ----------------------------------------------------------------------------
def write_ppm(path, rgb, w=SIZE, h=SIZE):
    """rgb: bytes/bytearray of length w*h*3."""
    with open(path, "wb") as f:
        f.write(b"P6\n%d %d\n255\n" % (w, h))
        f.write(rgb)
    return path


def write_pgm(path, gray, w=SIZE, h=SIZE):
    """gray: bytes/bytearray of length w*h."""
    with open(path, "wb") as f:
        f.write(b"P5\n%d %d\n255\n" % (w, h))
        f.write(gray)
    return path


def save_rgb_png(out, rgb, w=SIZE, h=SIZE, tmp=None, pre_args=None, post_args=None, extra_ppm=None):
    """Write bytearray rgb as final opaque 8-bit RGB PNG (stripped, compressed)."""
    tmp = tmp or os.path.dirname(out)
    ppm = os.path.join(tmp, "_final_%s.ppm" % os.path.splitext(os.path.basename(out))[0])
    write_ppm(ppm, rgb, w, h)
    args = [ppm]
    if pre_args:
        args += list(pre_args)
    if extra_ppm:
        args += list(extra_ppm)
    if post_args:
        args += list(post_args)
    args += ["-alpha", "off", "-strip", "-define", "png:compression-level=9", "PNG24:" + out]
    run(args)
    strip_png_metadata(out)
    os.remove(ppm)
    return out


def strip_png_metadata(path):
    """Remove tIME/text chunks so repeated builds are byte-identical."""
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


def ppm_to_png(ppm_path, png_path, format="PNG32"):
    run([ppm_path, "-strip", format + ":" + png_path])
    return png_path


def rgb_to_png(rgb, tmp, name="base", format="PNG32"):
    """Write raw rgb bytes as intermediate PNG (in tmp) and return its path."""
    ppm = os.path.join(tmp, name + ".ppm")
    png = os.path.join(tmp, name + ".png")
    write_ppm(ppm, rgb)
    run([ppm, "-strip", format + ":" + png])
    os.remove(ppm)
    return png


def gray_to_png(gray_bytes, tmp, name="gray", format="PNG24"):
    pgm = os.path.join(tmp, name + ".pgm")
    png = os.path.join(tmp, name + ".png")
    write_pgm(pgm, gray_bytes)
    run([pgm, "-strip", format + ":" + png])
    os.remove(pgm)
    return png


def finish_tile(base_png, out_png, tmp, grain_seed=None, grain_sigma=0.6, grain_strength=0.45,
                grain_opacity=0.55, brightness=100.0, saturation=100.0, sigmoidal=None, gamma=None):
    """Final shared pass: optional periodic film grain, gentle grade, opaque RGB PNG."""
    cur = base_png
    if grain_seed is not None:
        cur = softlight_grain(cur, os.path.join(tmp, "grain.png"), seed=grain_seed, sigma=grain_sigma,
                              strength=grain_strength, opacity=grain_opacity, tmp=tmp)
    args = [cur]
    if gamma is not None:
        args += ["-gamma", f"{gamma:.4f}"]
    if sigmoidal is not None:
        args += ["-sigmoidal-contrast", f"{sigmoidal[0]:.2f}x{sigmoidal[1]:.2f}%"]
    if abs(brightness - 100.0) > 1e-6 or abs(saturation - 100.0) > 1e-6:
        args += ["-modulate", f"{brightness:.2f},{saturation:.2f},100"]
    args += ["-alpha", "off", "-strip", "-define", "png:compression-level=9", "PNG24:" + out_png]
    run(args)
    strip_png_metadata(out_png)
    return out_png


def png_to_rgb(png_path):
    """Read any PNG back as (w, h, rgb_bytes)."""
    raw = run([png_path, "-alpha", "off", "-depth", "8", "ppm:-"], capture=True)
    # parse P6 header
    idx = 0
    tokens = []
    while len(tokens) < 4:
        # skip whitespace/comments
        while raw[idx:idx + 1].isspace():
            idx += 1
        if raw[idx:idx + 1] == b"#":
            while raw[idx:idx + 1] != b"\n":
                idx += 1
            continue
        start = idx
        while not raw[idx:idx + 1].isspace():
            idx += 1
        tokens.append(raw[start:idx])
    idx += 1  # single whitespace after maxval
    w = int(tokens[1]); h = int(tokens[2])
    return w, h, raw[idx:idx + w * h * 3]


# ----------------------------------------------------------------------------
# periodic noise (evaluated on the torus at full resolution)
# ----------------------------------------------------------------------------
def value_noise(res, px, py, rng):
    """Periodic smooth value noise in [0,1], px x py lattice cells across res."""
    px = max(1, int(round(px)))
    py = max(1, int(round(py)))
    grid = [[rng.random() for _ in range(px)] for _ in range(py)]
    ax = []
    for x in range(res):
        v = x * px / res
        i = int(v)
        t = v - i
        t = t * t * (3.0 - 2.0 * t)
        ax.append((i % px, (i + 1) % px, t))
    out = [0.0] * (res * res)
    for y in range(res):
        v = y * py / res
        j = int(v)
        ty = v - j
        ty = ty * ty * (3.0 - 2.0 * ty)
        g0 = grid[j % py]
        g1 = grid[(j + 1) % py]
        omy = 1.0 - ty
        out[y * res:(y + 1) * res] = [
            (g0[i0] + (g0[i1] - g0[i0]) * t) * omy + (g1[i0] + (g1[i1] - g1[i0]) * t) * ty
            for (i0, i1, t) in ax
        ]
    return out


def fbm(res, px, py, octaves=4, gain=0.5, seed=1, ridged=False, res_y=None, normalize=True):
    """Periodic fractal noise normalised to [0,1] (mean ~0.5)."""
    res_y = res_y or res
    rng = random.Random(seed)
    n = res * res_y
    acc = [0.0] * n
    amp = 1.0
    total = 0.0
    fx, fy = float(px), float(py)
    for o in range(octaves):
        ipx = max(1, int(round(fx)))
        ipy = max(1, int(round(fy)))
        # value_noise generates square res x res; handle non-square by slicing rows
        if res_y == res:
            layer = value_noise(res, ipx, ipy, rng)
        else:
            # generate with res x res and resample rows crudely by direct evaluation
            layer = _value_noise_rect(res, res_y, ipx, ipy, rng)
        if ridged:
            layer = [1.0 - abs(v * 2.0 - 1.0) for v in layer]
            layer = [v * v for v in layer]
        for i in range(n):
            acc[i] += layer[i] * amp
        total += amp
        amp *= gain
        fx *= 2.0
        fy *= 2.0
    inv = 1.0 / total
    acc = [v * inv for v in acc]
    if not normalize:
        return acc
    mean = sum(acc) / n
    var = sum((v - mean) ** 2 for v in acc) / n
    std = math.sqrt(var) or 1e-6
    lo = mean - 2.6 * std
    hi = mean + 2.6 * std
    span = (hi - lo) or 1.0
    return [clamp((v - lo) / span) for v in acc]


def _value_noise_rect(w, h, px, py, rng):
    px = max(1, int(round(px)))
    py = max(1, int(round(py)))
    grid = [[rng.random() for _ in range(px)] for _ in range(py)]
    ax = []
    for x in range(w):
        v = x * px / w
        i = int(v)
        t = v - i
        t = t * t * (3.0 - 2.0 * t)
        ax.append((i % px, (i + 1) % px, t))
    out = [0.0] * (w * h)
    for y in range(h):
        v = y * py / h
        j = int(v)
        ty = v - j
        ty = ty * ty * (3.0 - 2.0 * ty)
        g0 = grid[j % py]
        g1 = grid[(j + 1) % py]
        omy = 1.0 - ty
        out[y * w:(y + 1) * w] = [
            (g0[i0] + (g0[i1] - g0[i0]) * t) * omy + (g1[i0] + (g1[i1] - g1[i0]) * t) * ty
            for (i0, i1, t) in ax
        ]
    return out


def sample_wrap(field, size, x, y):
    """Bilinear sample of a size x size periodic field at float (x, y)."""
    x0 = int(math.floor(x)); y0 = int(math.floor(y))
    fx = x - x0; fy = y - y0
    x0 %= size; y0 %= size
    x1 = (x0 + 1) % size; y1 = (y0 + 1) % size
    a = field[y0 * size + x0]; b = field[y0 * size + x1]
    c = field[y1 * size + x0]; d = field[y1 * size + x1]
    top = a + (b - a) * fx
    bot = c + (d - c) * fx
    return top + (bot - top) * fy


def warp_field(field, size, dx_field, dy_field):
    """Displace a periodic field by pixel offsets (dx_field, dy_field)."""
    out = [0.0] * (size * size)
    for y in range(size):
        row = y * size
        for x in range(size):
            i = row + x
            out[i] = sample_wrap(field, size, x + dx_field[i], y + dy_field[i])
    return out


def offset_field(field, size, dx, dy):
    """Integer toroidal shift."""
    out = [0.0] * (size * size)
    dx = int(dx) % size; dy = int(dy) % size
    for y in range(size):
        sy = (y - dy) % size
        src = sy * size
        dst = y * size
        for x in range(size):
            out[dst + x] = field[src + ((x - dx) % size)]
    return out


# ----------------------------------------------------------------------------
# color ramps / palette mapping
# ----------------------------------------------------------------------------
def make_lut(stops, n=256):
    """stops: [(pos0..1, '#rrggbb'), ...] sorted -> list of n (r,g,b) tuples."""
    stops = sorted(stops, key=lambda s: s[0])
    cols = [(p, hexrgb(c)) for p, c in stops]
    lut = []
    for i in range(n):
        t = i / (n - 1)
        if t <= cols[0][0]:
            lut.append(cols[0][1])
            continue
        if t >= cols[-1][0]:
            lut.append(cols[-1][1])
            continue
        for k in range(len(cols) - 1):
            p0, c0 = cols[k]
            p1, c1 = cols[k + 1]
            if p0 <= t <= p1:
                u = 0.0 if p1 == p0 else (t - p0) / (p1 - p0)
                u = u * u * (3.0 - 2.0 * u)
                lut.append((int(round(c0[0] + (c1[0] - c0[0]) * u)),
                            int(round(c0[1] + (c1[1] - c0[1]) * u)),
                            int(round(c0[2] + (c1[2] - c0[2]) * u))))
                break
    return lut


def map_lut(field, lut, n=256):
    """Map scalar field [0,1] through LUT -> flat list [r,g,b, r,g,b, ...] ints."""
    m = n - 1
    out = [0] * (len(field) * 3)
    j = 0
    for v in field:
        c = lut[int(clamp(v) * m + 0.5)]
        out[j] = c[0]; out[j + 1] = c[1]; out[j + 2] = c[2]
        j += 3
    return out


def blend_lut(field, lut_a, lut_b, tfield, ratio=1.0):
    """Blend two LUT-mapped fields. final = lut_a(field) * (1 - t) + lut_b(field) * t where t = tfield*ratio."""
    m = 255
    out = [0] * (len(field) * 3)
    j = 0
    for i in range(len(field)):
        a = lut_a[int(clamp(field[i]) * m + 0.5)]
        t = clamp(tfield[i] * ratio)
        b = lut_b[int(clamp(field[i]) * m + 0.5)]
        out[j] = int(a[0] + (b[0] - a[0]) * t)
        out[j + 1] = int(a[1] + (b[1] - a[1]) * t)
        out[j + 2] = int(a[2] + (b[2] - a[2]) * t)
        j += 3
    return out


def ints_to_bytes(ints):
    return bytearray(max(0, min(255, int(v))) for v in ints)


def to_bytes_list(vals):
    return bytearray(max(0, min(255, int(v + 0.5))) for v in vals)


def field_to_gray_bytes(field):
    return bytearray(max(0, min(255, int(v * 255.0 + 0.5))) for v in field)


# ----------------------------------------------------------------------------
# toroidal Voronoi
# ----------------------------------------------------------------------------
def voronoi(size, nx, ny, seed, jitter=0.85, wx=None, wy=None, sx=1.0, sy=1.0,
            power=2.0, warp_strength=1.0, site_fn=None, gate=None):
    """Toroidal Voronoi diagram on a jittered nx x ny grid.

    Returns (cid, d1, d2, ddx, ddy) lists of length size*size where
    d1/d2 are nearest/second-nearest distances (in pixels, scaled by sx/sy),
    ddx/ddy = pixel minus nearest-site offset (unscaled, wrapped).
    Optional wx/wy are pixel coordinate offsets (already periodic), multiplied
    by warp_strength. `gate` optionally restricts which pixels are evaluated
    (callable (x,y)->bool) leaving others with cid=-1; use for speed.
    """
    rng = random.Random(seed)
    cw = size / nx
    ch = size / ny
    sites = []
    for gy in range(ny):
        row = []
        for gx in range(nx):
            jx = rng.uniform(-0.5, 0.5) * jitter
            jy = rng.uniform(-0.5, 0.5) * jitter
            sx_ = (gx + 0.5 + jx) * cw
            sy_ = (gy + 0.5 + jy) * ch
            extra = site_fn(gx, gy, rng) if site_fn else None
            row.append((sx_, sy_, extra))
        sites.append(row)
    n = size * size
    cid = [-1] * n
    d1 = [0.0] * n
    d2 = [0.0] * n
    ddx = [0.0] * n
    ddy = [0.0] * n
    inv_cw = nx / size
    inv_ch = ny / size
    half = size * 0.5
    p = power
    for y in range(size):
        row_off = y * size
        for x in range(size):
            if gate is not None and not gate(x, y):
                continue
            idx = row_off + x
            if wx is not None:
                px = (x + wx[idx] * warp_strength) % size
                py = (y + wy[idx] * warp_strength) % size
            else:
                px = x + 0.0
                py = y + 0.0
            gx = int(px * inv_cw)
            gy = int(py * inv_ch)
            best = 1e18
            second = 1e18
            bid = 0
            bdx = 0.0
            bdy = 0.0
            for oy in (-1, 0, 1):
                cy = (gy + oy) % ny
                grow = sites[cy]
                cy_off = (gy + oy) * ch
                for ox in (-1, 0, 1):
                    cx = (gx + ox) % nx
                    spx, spy, _ = grow[cx]
                    dx_ = px - spx
                    # shift by multiples of size so |dx| is minimal (wrap)
                    if dx_ > half:
                        dx_ -= size
                    elif dx_ < -half:
                        dx_ += size
                    dy_ = py - spy
                    if dy_ > half:
                        dy_ -= size
                    elif dy_ < -half:
                        dy_ += size
                    ax = dx_ * sx
                    ay = dy_ * sy
                    if p == 2.0:
                        d = ax * ax + ay * ay
                    else:
                        d = (abs(ax) ** p + abs(ay) ** p) ** (2.0 / p)
                    if d < best:
                        second = best
                        best = d
                        bid = cy * nx + cx
                        bdx = dx_
                        bdy = dy_
                    elif d < second:
                        second = d
            cid[idx] = bid
            d1[idx] = best ** 0.5
            d2[idx] = second ** 0.5
            ddx[idx] = bdx
            ddy[idx] = bdy
    return cid, d1, d2, ddx, ddy


# ----------------------------------------------------------------------------
# MVG wrap-aware draw layer
# ----------------------------------------------------------------------------
class TileLayer:
    """Accumulates ImageMagick MVG draw commands, auto-wrapping every shape
    that crosses a canvas edge (so the rendered layer is tileable)."""

    def __init__(self, w=SIZE, h=SIZE):
        self.w = w
        self.h = h
        self.cmds = []

    # -- wrapping helper
    def _wraps(self, minx, miny, maxx, maxy, pad=0.0):
        dxs = []
        for k in (-1, 0, 1):
            if maxx + pad + k * self.w > 0.0 and minx - pad + k * self.w < self.w:
                dxs.append(k * self.w)
        dys = []
        for k in (-1, 0, 1):
            if maxy + pad + k * self.h > 0.0 and miny - pad + k * self.h < self.h:
                dys.append(k * self.h)
        return [(dx, dy) for dx in dxs for dy in dys]

    # -- primitives (all accept RGBA via color + opacity)
    def ellipse(self, cx, cy, rx, ry, fill, opacity=1.0, rot=None, stroke=None, sw=0.0, stroke_opacity=1.0):
        pad = max(rx, ry) + sw
        col = mvg_rgba(fill, opacity)
        scol = mvg_rgba(stroke, stroke_opacity)
        sw_part = f" stroke-width {sw:.2f}" if stroke is not None and sw > 0 else ""
        for dx, dy in self._wraps(cx - pad, cy - pad, cx + pad, cy + pad):
            x = cx + dx; y = cy + dy
            if rot:
                self.cmds.append("push graphic-context")
                self.cmds.append(f"translate {x:.2f} {y:.2f} rotate {rot:.2f}")
                self.cmds.append(f"fill '{col}' stroke '{scol}'{sw_part} ellipse 0,0 {rx:.2f},{ry:.2f} 0,360")
                self.cmds.append("pop graphic-context")
            else:
                self.cmds.append(f"fill '{col}' stroke '{scol}'{sw_part} ellipse {x:.2f},{y:.2f} {rx:.2f},{ry:.2f} 0,360")

    def circle(self, cx, cy, r, fill, opacity=1.0, stroke=None, sw=0.0):
        self.ellipse(cx, cy, r, r, fill, opacity, stroke=stroke, sw=sw)

    def poly(self, pts, fill, opacity=1.0, stroke=None, sw=0.0, stroke_opacity=1.0, join="round"):
        xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
        minx, maxx, miny, maxy = min(xs), max(xs), min(ys), max(ys)
        col = mvg_rgba(fill, opacity)
        scol = mvg_rgba(stroke, stroke_opacity)
        sw_part = f" stroke-width {sw:.2f} stroke-linejoin {join}" if stroke is not None and sw > 0 else ""
        for dx, dy in self._wraps(minx, miny, maxx, maxy, sw + 1.0):
            coords = " ".join(f"{x + dx:.2f},{y + dy:.2f}" for x, y in pts)
            self.cmds.append(f"fill '{col}' stroke '{scol}'{sw_part} polygon {coords}")

    def stroke(self, pts, color, sw=2.0, opacity=1.0, closed=False, cap="round", join="round", fill=None, fill_opacity=1.0):
        xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
        minx, maxx, miny, maxy = min(xs), max(xs), min(ys), max(ys)
        col = mvg_rgba(color, opacity)
        fcol = mvg_rgba(fill, fill_opacity)
        for dx, dy in self._wraps(minx, miny, maxx, maxy, sw * 0.5 + 1.0):
            coords = " ".join(f"{x + dx:.2f},{y + dy:.2f}" for x, y in pts)
            if closed:
                self.cmds.append(
                    f"fill '{fcol}' stroke '{col}' stroke-width {sw:.2f} stroke-linecap {cap} stroke-linejoin {join} polyline {coords} {pts[0][0] + dx:.2f},{pts[0][1] + dy:.2f}")
            else:
                self.cmds.append(
                    f"fill '{fcol}' stroke '{col}' stroke-width {sw:.2f} stroke-linecap {cap} stroke-linejoin {join} polyline {coords}")

    def line(self, x1, y1, x2, y2, color, sw=2.0, opacity=1.0, cap="round"):
        self.stroke([(x1, y1), (x2, y2)], color, sw, opacity, cap=cap)

    def path(self, d, minx, miny, maxx, maxy, fill=None, opacity=1.0, stroke=None, sw=0.0, stroke_opacity=1.0, cap="round", join="round"):
        fcol = mvg_rgba(fill, opacity)
        scol = mvg_rgba(stroke, stroke_opacity)
        sw_part = ""
        if stroke is not None and sw > 0:
            sw_part = f" stroke-width {sw:.2f} stroke-linecap {cap} stroke-linejoin {join}"
        for dx, dy in self._wraps(minx, miny, maxx, maxy, sw + 1.0):
            if dx == 0 and dy == 0:
                dd = d
            else:
                dd = f"translate {dx:.2f} {dy:.2f} {d}"
            self.cmds.append(f"fill '{fcol}' stroke '{scol}'{sw_part} path '{dd}'")

    def sparkle(self, cx, cy, r, color="#ffffff", opacity=0.9, width=None, diamond=True):
        """Small 4-point sparkle (two crossed thin diamonds / lines)."""
        w = width if width is not None else max(0.55, r * 0.22)
        if diamond:
            pts = [(cx, cy - r), (cx + w, cy), (cx, cy + r), (cx - w, cy)]
            self.poly(pts, color, opacity)
            pts = [(cx - r, cy), (cx, cy - w), (cx + r, cy), (cx, cy + w)]
            self.poly(pts, color, opacity)
        else:
            self.line(cx - r, cy, cx + r, cy, color, w * 2, opacity)
            self.line(cx, cy - r, cx, cy + r, color, w * 2, opacity)

    # -- output
    def _chunks(self, limit=48000):
        chunks, cur, size, depth = [], [], 0, 0
        for c in self.cmds:
            cur.append(c)
            size += len(c) + 1
            cs = c.strip()
            if cs.startswith("push "):
                depth += 1
            elif cs.startswith("pop "):
                depth -= 1
            if size >= limit and depth == 0:
                chunks.append("\n".join(cur))
                cur, size = [], 0
        if cur:
            chunks.append("\n".join(cur))
        return chunks

    def render(self, out, bg="none", blur=None, extra_pre=None):
        args = ["-size", f"{self.w}x{self.h}", f"xc:{bg}"]
        for ch in self._chunks():
            args += ["-draw", ch]
        if extra_pre:
            args += list(extra_pre)
        if blur:
            args += ["-virtual-pixel", "tile", "-blur", f"0x{blur}"]
        args += ["-strip", "PNG32:" + out]
        run(args)
        return out


# ----------------------------------------------------------------------------
# raster compositing helpers (all wrap-aware where geometry is involved)
# ----------------------------------------------------------------------------
def blur_png(src, dst, sigma, mode="PNG32"):
    run([src, "-virtual-pixel", "tile", "-blur", f"0x{sigma}", "-strip", mode + ":" + dst])
    return dst


def composite(base, layer, out=None, mode="over", opacity=None, extra=None):
    out = out or base
    args = [base]
    if opacity is not None and opacity < 1.0:
        tmp_layer = layer.replace(".png", "_op.png")
        run([layer, "-channel", "A", "-evaluate", "multiply", f"{opacity:.4f}", "+channel", tmp_layer])
        layer = tmp_layer
    args += [layer, "-compose", mode, "-composite"]
    if extra:
        args += list(extra)
    args += ["-alpha", "off", "-strip", "-define", "png:compression-level=9", "PNG24:" + out]
    run(args)
    return out


def modulate_png(src, dst, brightness=100.0, saturation=100.0, hue=100.0):
    run([src, "-modulate", f"{brightness:.2f},{saturation:.2f},{hue:.2f}", "-strip", "PNG24:" + dst])
    return dst


def level_png(src, dst, gamma=None, sigmoidal=None, brightness_contrast=None, colors=None):
    """Wrap-safe point operations (no neighbourhood sampling)."""
    args = [src]
    if gamma is not None:
        args += ["-gamma", f"{gamma:.4f}"]
    if sigmoidal is not None:
        args += ["-sigmoidal-contrast", f"{sigmoidal[0]:.2f}x{sigmoidal[1]:.2f}%"]
    if brightness_contrast is not None:
        args += ["-brightness-contrast", f"{brightness_contrast[0]:.2f}x{brightness_contrast[1]:.2f}"]
    if colors is not None:
        args += ["-colors", str(int(colors))]
    args += ["-strip", "-define", "png:compression-level=9", "PNG24:" + dst]
    run(args)
    return dst


def make_grain_png(out, seed=1, sigma=0.6, strength=0.5, size=SIZE, tmp=None):
    """Periodic grayscale noise texture (neutral 50% grey, wrapped blur)."""
    rng = random.Random(seed)
    n = size * size
    # white noise centred on 0.5, slightly clipped gaussian-ish via sum of uniforms
    vals = bytearray(n)
    for i in range(n):
        v = 0.5 + (rng.random() + rng.random() + rng.random() - 1.5) * strength
        vals[i] = max(0, min(255, int(v * 255.0 + 0.5)))
    pgm = (tmp or os.path.dirname(out)) + "/_grain_%d.pgm" % seed
    write_pgm(pgm, vals, size, size)
    run([pgm, "-virtual-pixel", "tile", "-blur", f"0x{sigma}", "-strip", "PNG24:" + out])
    os.remove(pgm)
    return out


def softlight_grain(base_png, out_png, seed=1, sigma=0.6, strength=0.45, opacity=1.0, tmp=None):
    tmp = tmp or os.path.dirname(base_png)
    gpng = os.path.join(tmp, "_grain_layer.png")
    make_grain_png(gpng, seed=seed, sigma=sigma, strength=strength, tmp=tmp)
    args = [base_png, gpng]
    if opacity < 1.0:
        run([gpng, "-alpha", "set", "-channel", "A", "-evaluate", "set", f"{opacity * 100:.1f}%", "+channel", gpng])
    args += ["-compose", "SoftLight", "-composite", "-alpha", "off", "-strip",
             "-define", "png:compression-level=9", "PNG24:" + out_png]
    run(args)
    return out_png


# ----------------------------------------------------------------------------
# small geometry helpers for generators
# ----------------------------------------------------------------------------
def bezier(p0, p1, p2, p3, n=16):
    pts = []
    for i in range(n + 1):
        t = i / n
        mt = 1.0 - t
        x = mt ** 3 * p0[0] + 3 * mt * mt * t * p1[0] + 3 * mt * t * t * p2[0] + t ** 3 * p3[0]
        y = mt ** 3 * p0[1] + 3 * mt * mt * t * p1[1] + 3 * mt * t * t * p2[1] + t ** 3 * p3[1]
        pts.append((x, y))
    return pts


def quad_bezier(p0, p1, p2, n=12):
    pts = []
    for i in range(n + 1):
        t = i / n
        mt = 1.0 - t
        x = mt * mt * p0[0] + 2 * mt * t * p1[0] + t * t * p2[0]
        y = mt * mt * p0[1] + 2 * mt * t * p1[1] + t * t * p2[1]
        pts.append((x, y))
    return pts


def catmull_rom(pts, samples_per_seg=8, closed=False):
    """Smooth Catmull-Rom spline through control points."""
    p = list(pts)
    if closed:
        p = [p[-1]] + p + [p[0], p[1]]
    else:
        p = [p[0]] + p + [p[-1]]
    out = []
    for i in range(1, len(p) - 2):
        p0, p1, p2, p3 = p[i - 1], p[i], p[i + 1], p[i + 2]
        for s in range(samples_per_seg):
            t = s / samples_per_seg
            t2 = t * t; t3 = t2 * t
            x = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2 + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
            y = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2 + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
            out.append((x, y))
    if not closed:
        out.append(p[-2])
    return out


def hash01(i, salt=0):
    """Deterministic scalar hash in [0,1)."""
    x = (int(i) * 374761393 + int(salt) * 668265263) & 0xFFFFFFFF
    x = (x ^ (x >> 13)) * 1274126177 & 0xFFFFFFFF
    x = x ^ (x >> 16)
    return (x & 0xFFFFFF) / float(0x1000000)


def hash_int(i, salt=0):
    x = (int(i) * 2654435761 + int(salt) * 40503 + 1013904223) & 0xFFFFFFFF
    x ^= x >> 15
    x = (x * 2246822519) & 0xFFFFFFFF
    x ^= x >> 13
    return x


def wrap_delta(a, b, size=SIZE):
    d = a - b
    if d > size * 0.5:
        d -= size
    elif d < -size * 0.5:
        d += size
    return d
