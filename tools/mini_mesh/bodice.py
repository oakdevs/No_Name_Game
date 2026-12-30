"""Continuous garment and shoulder lofts for the board figures. Profiles in millimetres."""

import numpy as np


def bodice(f, waist, cloth, shade, edging, neckline, trim=10, depth=1.0):
    """The neckline defines both the edge of the garment and the silhouette.

    Each half profile runs from sternum to spine. Keep the centre and back
    vertices shared, so the two panels meet even at a deep notch.
    """
    y, x, z = waist
    edge = np.array(neckline, dtype=float)
    underside = edge.copy()
    underside[:, 1] -= trim
    underside[:, 2] -= [6, 2, 1, 1, 0, 0, 0, 0, 0]
    half = np.array([
        [(0, y, z), (.16*x, y, .99*z), (.52*x, y, .86*z), (.85*x, y, .52*z),
         (x, y, 0), (.90*x, y, -.43*z), (.68*x, y, -.75*z), (.38*x, y, -.93*z), (0, y, -z)],
        [(0, 543, 99), (13, 542, 104), (56, 540, 102), (93, 540, 71),
         (108, 540, 9), (96, 540, -35), (73, 540, -60), (41, 540, -77), (0, 540, -83)],
        underside, edge,
        [(0, 617, 120), (15, 616, 140), (61, 622, 143), (98, 633, 105),
         (122, 618, 47), (107, 621, -24), (78, 628, -59), (42, 629, -77), (0, 629, -82)],
        [(0, 644, 104), (17, 651, 100), (56, 652, 93), (93, 649, 68),
         (113, 635, 23), (109, 634, -22), (78, 644, -53), (42, 648, -67), (0, 650, -70)],
        [(0, 675, 49), (15, 675, 47), (32, 675, 42), (47, 675, 27),
         (56, 675, 0), (49, 675, -25), (36, 675, -39), (20, 675, -46), (0, 675, -49)],
    ], dtype=float)
    half[1:6, :4, 2] *= depth
    # A narrow shadow along the centre pleat keeps the contour at board scale.
    fold = half[:, 0] * 0.78 + half[:, 1] * 0.22
    fold[3, 0] = 2.5
    fold[4, :] = [4, 617, 127 * depth]
    fold[5, :] = [0.4, 644, 104 * depth]
    half = np.insert(half, 1, fold, axis=1)
    rings = np.concatenate((half, half[:, -2:0:-1] * [-1, 1, 1]), axis=1) * 0.001

    def paint(band, side):
        if band in (3, 4) and side in (0, len(rings[0]) - 1):
            return "skin_shadow"
        return [shade, cloth, edging, "skin", "skin", "skin"][band]

    f.loft("bodice", paint, rings, "ab")
    # Extend the throat into the head so a tilted face leaves no gap above the collar.
    f.rings("neck", "skin", [(0.669, 0.055, 0.050), (0.754, 0.052, 0.050)], n=8, hide="ab")
    return rings[3, [0, 2, 3, 4, 5]]


def sleeve(f, start, elbow, wrist, cloth, edge, radius=0.048):
    """Shoulder, contrasting cuff and oversleeve along a single arm path."""
    a, b = np.array(start), np.array(elbow)
    f.tube("arm", ["skin", edge, cloth, cloth],
           [a, a + (b-a)*0.38, a + (b-a)*0.57, b, wrist],
           [0.039, radius, radius, radius, radius], n=7, hint=(0, 0.2, 1), hide="ab")
