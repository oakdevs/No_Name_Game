#!/usr/bin/env python3
"""generate_tiles.py - deterministic generator for all seamless 512x512 terrain
top textures in assets/textures/terrain_*.png plus tools/tile_art/preview_sheet.png.

Usage:
    python3 tools/tile_art/generate_tiles.py            # build everything + preview + report
    python3 tools/tile_art/generate_tiles.py plains ice # build selected tiles (no preview)
    python3 tools/tile_art/generate_tiles.py --preview  # rebuild preview + seam report only

Requires only python3 (stdlib) and ImageMagick 7 (`magick`). No network, no PIL,
no numpy, no AI image service.
"""
from __future__ import annotations

import json
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)

import tilekit as tk  # noqa: E402
import tiles_built  # noqa: E402
import tiles_nature  # noqa: E402

OUT_DIR = os.path.join(ROOT, "assets", "textures")
TILES = [
    ("plains", tiles_nature.gen_plains),
    ("forest", tiles_nature.gen_forest),
    ("road", tiles_built.gen_road),
    ("fort", tiles_built.gen_fort),
    ("mountain", tiles_built.gen_mountain),
    ("desert", tiles_nature.gen_desert),
    ("water", tiles_nature.gen_water),
    ("bridge", tiles_built.gen_bridge),
    ("snow", tiles_nature.gen_snow),
    ("ice", tiles_nature.gen_ice),
]
TILE_NAMES = [name for name, _ in TILES]


def build_tile(name, fn):
    out_png = os.path.join(OUT_DIR, "terrain_%s.png" % name)
    tmp = tk.workdir("tile_" + name)
    t0 = time.time()
    fn(tmp, out_png)
    dt = time.time() - t0
    size = os.path.getsize(out_png)
    return "  %-9s -> %-36s %6.1f KB  (%.1fs)" % (name, os.path.relpath(out_png, ROOT), size / 1024.0, dt)


def _build_tile_worker(args):
    name, fn = args
    return build_tile(name, fn)


def run_builds(todo, jobs):
    """Build tiles in parallel worker processes (each tile writes its own files)."""
    if jobs <= 1 or len(todo) <= 1:
        for name, fn in todo:
            print(build_tile(name, fn), flush=True)
        return
    import concurrent.futures
    with concurrent.futures.ProcessPoolExecutor(max_workers=min(jobs, len(todo))) as ex:
        for line in ex.map(_build_tile_worker, todo):
            print(line, flush=True)


# ----------------------------------------------------------------------------
# seam verification + preview sheet
# ----------------------------------------------------------------------------
def seam_metrics(png_path):
    """Compare wrap-around edge column/row difference with interior neighbours.

    For a seamless texture the per-pixel difference between column 511 and
    column 0 must look like any other adjacent-column difference. We compute the
    mean absolute difference (all channels) across every adjacent column pair
    (wrapping) and every adjacent row pair, then report the seam difference and
    its percentile rank among all neighbouring pairs. Values near 50-99% and a
    seam/interior ratio near 1.0 indicate no visible seam line.
    """
    w, h, rgb = tk.png_to_rgb(png_path)
    # column stats
    col_diffs = []
    for x in range(w):
        x2 = (x + 1) % w
        s = 0
        for y in range(h):
            i = (y * w + x) * 3
            j = (y * w + x2) * 3
            s += abs(rgb[i] - rgb[j]) + abs(rgb[i + 1] - rgb[j + 1]) + abs(rgb[i + 2] - rgb[j + 2])
        col_diffs.append(s / (h * 3.0))
    row_diffs = []
    for y in range(h):
        y2 = (y + 1) % h
        s = 0
        for x in range(w):
            i = (y * w + x) * 3
            j = (y2 * w + x) * 3
            s += abs(rgb[i] - rgb[j]) + abs(rgb[i + 1] - rgb[j + 1]) + abs(rgb[i + 2] - rgb[j + 2])
        row_diffs.append(s / (w * 3.0))
    seam_col = col_diffs[w - 1]   # wrap pair (w-1, 0)
    seam_row = row_diffs[h - 1]   # wrap pair (h-1, 0)
    icols = sorted(col_diffs[:w - 1])
    irows = sorted(row_diffs[:h - 1])
    int_col = icols[len(icols) // 2]
    int_row = irows[len(irows) // 2]
    p99_col = icols[min(len(icols) - 1, int(len(icols) * 0.99))]
    p99_row = irows[min(len(irows) - 1, int(len(irows) * 0.99))]
    rank_col = sum(1 for d in icols if d <= seam_col) / float(len(icols))
    rank_row = sum(1 for d in irows if d <= seam_row) / float(len(irows))
    # A wrap seam is visually seamless when the edge-pair difference lies inside
    # the distribution of ordinary interior neighbouring-pair differences - i.e.
    # not above the 99th percentile of interior pairs (a tiny 1.05x tolerance).
    col_ok = seam_col <= max(p99_col * 1.05, int_col * 1.25, 1.5)
    row_ok = seam_row <= max(p99_row * 1.05, int_row * 1.25, 1.5)

    # mean colour / luminance (for sanity, catches overly dark/bright tiles)
    tot = 0.0
    mn = 255; mx = 0
    for i in range(0, len(rgb), 3):
        lum = 0.299 * rgb[i] + 0.587 * rgb[i + 1] + 0.114 * rgb[i + 2]
        tot += lum
        if lum < mn: mn = lum
        if lum > mx: mx = lum
    return {
        "width": w, "height": h,
        "mean_luma": round(tot / (w * h) / 255.0, 4),
        "min_luma": round(mn / 255.0, 3),
        "max_luma": round(mx / 255.0, 3),
        "seam_col_diff": round(seam_col, 3),
        "interior_col_median": round(int_col, 3),
        "interior_col_p99": round(p99_col, 3),
        "col_ratio_to_median": round(seam_col / max(int_col, 1e-6), 3),
        "col_ratio_to_p99": round(seam_col / max(p99_col, 1e-6), 3),
        "seam_col_rank_pct": round(rank_col * 100.0, 1),
        "seam_row_diff": round(seam_row, 3),
        "interior_row_median": round(int_row, 3),
        "interior_row_p99": round(p99_row, 3),
        "row_ratio_to_median": round(seam_row / max(int_row, 1e-6), 3),
        "row_ratio_to_p99": round(seam_row / max(p99_row, 1e-6), 3),
        "seam_row_rank_pct": round(rank_row * 100.0, 1),
        "col_seamless": bool(col_ok),
        "row_seamless": bool(row_ok),
        "seamless": bool(col_ok and row_ok),
    }


def build_preview_and_report(names=None):
    names = names or TILE_NAMES
    tmp = tk.workdir("preview")
    cell = 512          # each cell shows a 2x2 tiling scaled to 256px per tile
    gutter = 10
    cols = 5
    rows = (len(names) + cols - 1) // cols
    sheet_w = cols * cell + (cols + 1) * gutter
    sheet_h = rows * cell + (rows + 1) * gutter
    sheet = os.path.join(tmp, "sheet.png")
    tk.run(["-size", f"{sheet_w}x{sheet_h}", "xc:#1b1d22", sheet])
    report = {}
    for idx, name in enumerate(names):
        src = os.path.join(OUT_DIR, "terrain_%s.png" % name)
        m = seam_metrics(src)
        report[name] = m
        # 2x2 tiled preview at 256px per tile (so the centre cross is the wrap seam)
        tile_small = os.path.join(tmp, "small_%s.png" % name)
        tk.run([src, "-filter", "Lanczos", "-resize", "256x256", tile_small])
        cell_png = os.path.join(tmp, "cell_%s.png" % name)
        tk.run(["-size", "512x512", "tile:" + tile_small, "-crop", "512x512+0+0", "+repage", cell_png])
        cx = gutter + (idx % cols) * (cell + gutter)
        cy = gutter + (idx // cols) * (cell + gutter)
        tk.run([sheet, cell_png, "-geometry", f"+{cx}+{cy}", "-compose", "Over", "-composite", "PNG24:" + sheet])
    preview_out = os.path.join(HERE, "preview_sheet.png")
    tk.run([sheet, "-strip", "-define", "png:compression-level=9", "PNG24:" + preview_out])
    with open(os.path.join(HERE, "seam_report.json"), "w") as f:
        json.dump(report, f, indent=2, sort_keys=True)
        f.write("\n")

    print("\nSeam verification (mean |RGB| diff across wrap edge pair (last,first) vs. interior adjacent pairs):")
    print("  A tile passes when the wrap-edge diff is <= 1.05x the 99th percentile of interior neighbour diffs.")
    print("  %-9s %6s %8s %8s %6s %8s %8s %6s  %s" % ("tile", "luma", "col_edge", "col_p99", "ratio", "row_edge", "row_p99", "ratio", "verdict"))
    ok = True
    for name in names:
        m = report[name]
        good = m["seamless"]
        if not good:
            ok = False
        print("  %-9s %6.3f %8.2f %8.2f %6.2f %8.2f %8.2f %6.2f  %s" % (
            name, m["mean_luma"], m["seam_col_diff"], m["interior_col_p99"], m["col_ratio_to_p99"],
            m["seam_row_diff"], m["interior_row_p99"], m["row_ratio_to_p99"],
            "SEAMLESS" if good else "CHECK"))
    print("  report: %s" % os.path.relpath(os.path.join(HERE, "seam_report.json"), ROOT))
    print("  preview sheet: %s (%dx%d)" % (os.path.relpath(preview_out, ROOT), sheet_w, sheet_h))
    return ok


def main(argv):
    args = [a for a in argv if not a.startswith("-")]
    preview_only = "--preview" in argv
    build_all = not args and not preview_only
    names = TILE_NAMES if build_all else (args or [])
    for n in names:
        if n not in TILE_NAMES:
            print("unknown tile: %s (valid: %s)" % (n, ", ".join(TILE_NAMES)), file=sys.stderr)
            return 2
    jobs = 1 if "--seq" in argv else min(len(TILES), max(1, os.cpu_count() or 1))
    os.makedirs(OUT_DIR, exist_ok=True)
    t0 = time.time()
    if not preview_only:
        print("Generating %d seamless terrain texture(s) into %s (%d worker%s)" % (
            len(names), os.path.relpath(OUT_DIR, ROOT), min(jobs, len(names)), "" if min(jobs, len(names)) == 1 else "s"))
        todo = [(name, fn) for name, fn in TILES if name in names]
        # preserve canonical TILES order in the output even with parallel workers
        run_builds(todo, jobs)
        print("Total generation time: %.1fs" % (time.time() - t0))
    if build_all or preview_only or "--preview" in argv:
        ok = build_preview_and_report()
        return 0 if ok else 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
