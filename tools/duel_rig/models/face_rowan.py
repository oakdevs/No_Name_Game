"""Paints rowan_face.png: skin, eyes, brows and mouth for the front projection of Rowan's head, four faces side by side.

    python tools/duel_rig/models/face_rowan.py

Coordinates are metres on the model (x to the fighter's left, y up), so paint and shape stay in step.
"""
import os

import numpy as np

from face import FACES, OnCanvas, express, paint_brow, paint_eye, paint_mouth, side_by_side
from paint import Canvas, both, curve, cut, stroke

SKIN = (247, 190, 146)
LINE = (58, 26, 20)
# What the other three faces are made from.
EYES = dict(x=0.0165, y=0.8790, width=0.040, height=0.0155, r=0.0104, iris=((14, 34, 92), (28, 104, 214), (104, 214, 255)), line=LINE, lid=0.0044)
BROWS = dict(points=[(0.0125, 0.8938), (0.0280, 0.9033), (0.0450, 0.9108), (0.0680, 0.9130)], width=[0.0085, 0.0090, 0.0080, 0.0008], color=(92, 40, 18), frown=0.6)
MOUTH = dict(kind="line", y=0.8215, width=0.044, corner=-0.0010, line=LINE)


def draw(face):
    canvas = Canvas((-0.1, 0.77), (0.1, 0.97), SKIN, 768, 4)
    mask, oval, paint = canvas.mask, canvas.oval, canvas.paint

    # Soft colour in the skin: warm cheeks and nose, darker eye sockets.
    for s in (1, -1):
        paint((226, 128, 100), oval((0.050 * s, 0.856), 0.020, 0.011, 0.007), 0.22)
        paint((186, 112, 84), oval((0.034 * s, 0.897), 0.024, 0.010, 0.005), 0.45)
    paint((222, 128, 98), oval((0, 0.853), 0.010, 0.008, 0.004), 0.45)

    if face == "normal":
        for s in (1, -1):
            upper = [(0.0165, 0.8780), (0.0215, 0.8855), (0.0310, 0.8925), (0.0430, 0.8945), (0.0560, 0.8890)]
            lower = [(0.0560, 0.8890), (0.0525, 0.8790), (0.0420, 0.8735), (0.0290, 0.8730), (0.0165, 0.8780)]
            eye = both(np.concatenate([curve(upper), curve(lower)]), s)
            inside = mask(eye)
            paint((246, 246, 250), inside)
            paint((150, 160, 196), cut(inside, mask(both(np.concatenate([curve(upper) + [0, 0.004], (curve(upper) - [0, 0.0045])[::-1]]), s), 0.0012)), 0.75)
            c = np.array([0.0355 * s, 0.8838])
            paint((14, 34, 92), cut(inside, oval(c, 0.0104, 0.0118, 0.0003)))
            paint((28, 104, 214), cut(inside, oval(c, 0.0089, 0.0103, 0.0006)))
            paint((104, 214, 255), cut(inside, oval(c - [0, 0.0052], 0.0066, 0.0046, 0.0013)))
            paint((10, 34, 110), cut(inside, oval(c + [0, 0.0080], 0.0100, 0.0050, 0.0014)), 0.85)
            paint((6, 12, 40), cut(inside, oval(c + [0, 0.0004], 0.0040, 0.0050, 0.0004)))
            paint((255, 255, 255), cut(inside, oval(c + [-0.0040, 0.0042], 0.0027, 0.0030)))
            paint((214, 244, 255), cut(inside, oval(c + [0.0042, -0.0052], 0.0014, 0.0015)))
            paint(LINE, mask(both(stroke([(0.0155, 0.8768), (0.0212, 0.8862), (0.0310, 0.8938), (0.0430, 0.8960), (0.0560, 0.8904), (0.0612, 0.8915)],
                                         [0.0010, 0.0026, 0.0040, 0.0046, 0.0044, 0.0004]), s)))
            paint((120, 62, 46), mask(both(stroke([(0.0555, 0.8870), (0.0520, 0.8780), (0.0420, 0.8724), (0.0320, 0.8717)], [0.0018, 0.0013, 0.0009, 0.0002]), s)), 0.9)
            paint((160, 88, 62), mask(both(stroke([(0.0240, 0.8950), (0.0340, 0.9002), (0.0450, 0.9010), (0.0550, 0.8965)], [0.0002, 0.0011, 0.0011, 0.0002]), s)), 0.85)
            paint((92, 40, 18), mask(both(np.concatenate([curve([(0.0115, 0.8985), (0.0270, 0.9075), (0.0450, 0.9150), (0.0680, 0.9130)]),
                                                          curve([(0.0680, 0.9130), (0.0450, 0.9065), (0.0290, 0.8990), (0.0140, 0.8890)])]), s), 0.0002))
    else:
        # Same head, other look: see express() in face.py.
        c = OnCanvas(canvas)
        look = express(face, EYES, BROWS, MOUTH)
        for s in (1, -1):
            paint_eye(c, s, look["eyes"], SKIN)
            paint_brow(c, s, look["brows"], SKIN)
        paint_mouth(c, look["mouth"], SKIN)

    # Nose: a lit bridge comes from the shape, paint only adds the shadow below it.
    paint((176, 96, 70), mask(stroke([(-0.0085, 0.8462), (-0.0030, 0.8438), (0.0030, 0.8438), (0.0085, 0.8462)], [0.0006, 0.0022, 0.0022, 0.0006]), 0.0006), 0.85)

    if face == "normal":
        # Grin, a little higher on the fighter's left.
        top = [(-0.0215, 0.8262), (-0.0110, 0.8232), (0.0, 0.8224), (0.0120, 0.8238), (0.0240, 0.8290)]
        low = [(0.0240, 0.8290), (0.0150, 0.8188), (0.0, 0.8142), (-0.0130, 0.8172), (-0.0215, 0.8262)]
        grin = np.concatenate([curve(top), curve(low)])
        paint((92, 34, 30), mask(grin))
        paint((250, 247, 242), mask((grin - [0.001, 0.8216]) * [0.90, 0.80] + [0.001, 0.8218]))
        paint(LINE, mask(stroke([(-0.0245, 0.8285)] + top + [(0.0268, 0.8318)], [0.0004, 0.0019, 0.0016, 0.0016, 0.0016, 0.0019, 0.0004])))
        paint((132, 60, 46), mask(stroke(low, [0.0008, 0.0011, 0.0013, 0.0011, 0.0008])))
        paint((190, 106, 80), mask(stroke([(-0.0080, 0.8072), (0.0, 0.8060), (0.0080, 0.8072)], [0.0003, 0.0020, 0.0003]), 0.0006), 0.8)
    return canvas.picture()


side_by_side([draw(face) for face in FACES], os.path.join(os.path.dirname(os.path.abspath(__file__)), "rowan_face.png"))
