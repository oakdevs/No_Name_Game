"""Paints raider_face.png: green skin, eyes and mouth for the front projection of the raider's head, four faces side by side.

    python tools/duel_rig/models/face_brigand_1.py
"""
import os

import numpy as np

from face import FACES, OnCanvas, express, paint_eye, paint_mouth, side_by_side
from paint import Canvas, both, curve, cut, stroke

SKIN = (130, 163, 32)
LINE = (38, 30, 14)
# What the other three faces are made from. The tusks stand in front of the corners of the mouth.
EYES = dict(x=0.0190, y=0.9330, width=0.043, height=0.0165, r=0.0084, iris=((58, 26, 8), (104, 52, 16), (150, 84, 30)), line=LINE, lid=0.0050)
MOUTH = dict(kind="line", y=0.8740, width=0.082, line=(36, 34, 12), folds=False)


def draw(face):
    c = Canvas((-0.12, 0.79), (0.12, 1.03), SKIN, 768, 4)
    mask, oval, paint = c.mask, c.oval, c.paint
    look = express(face, EYES, None, MOUTH)

    for s in (1, -1):
        # Dark sockets, warm cheeks, a fold from the nose to the tusk.
        paint((74, 116, 20), oval((0.043 * s, 0.943), 0.031, 0.017, 0.006), 0.75)
        paint((142, 178, 58), oval((0.068 * s, 0.905), 0.018, 0.013, 0.007), 0.55)
        paint((70, 108, 20), mask(both(stroke([(0.030, 0.921), (0.044, 0.907), (0.050, 0.888)], [0.0004, 0.0040, 0.0006]), s), 0.0014), 0.75)
        if face == "normal":
            upper = [(0.0200, 0.9335), (0.0290, 0.9445), (0.0430, 0.9510), (0.0610, 0.9490)]
            lower = [(0.0610, 0.9490), (0.0560, 0.9370), (0.0420, 0.9290), (0.0280, 0.9280), (0.0200, 0.9335)]
            eye = both(np.concatenate([curve(upper), curve(lower)]), s)
            inside = mask(eye)
            paint((244, 240, 222), inside)
            paint((150, 140, 110), cut(inside, mask(both(np.concatenate([curve(upper) + [0, 0.004], (curve(upper) - [0, 0.0050])[::-1]]), s), 0.0012)), 0.8)
            e = np.array([0.0400 * s, 0.9385])
            paint((58, 26, 8), cut(inside, oval(e, 0.0082, 0.0086, 0.0003)))
            paint((104, 52, 16), cut(inside, oval(e - [0, 0.0014], 0.0064, 0.0062, 0.0008)))
            paint((16, 8, 4), cut(inside, oval(e, 0.0034, 0.0038, 0.0003)))
            paint((255, 255, 255), cut(inside, oval(e + [-0.0030, 0.0030], 0.0019, 0.0020)))
            paint(LINE, mask(both(stroke([(0.0170, 0.9310), (0.0285, 0.9455), (0.0430, 0.9525), (0.0640, 0.9510)], [0.0014, 0.0046, 0.0056, 0.0012]), s)))
            paint((62, 90, 16), mask(both(stroke([(0.0610, 0.9470), (0.0550, 0.9350), (0.0420, 0.9270), (0.0270, 0.9262)], [0.0016, 0.0020, 0.0018, 0.0006]), s)), 0.95)
            paint((74, 112, 20), mask(both(stroke([(0.0560, 0.9290), (0.0430, 0.9215), (0.0310, 0.9205)], [0.0004, 0.0024, 0.0004]), s), 0.0008), 0.7)
        else:
            paint_eye(OnCanvas(c), s, look["eyes"], SKIN)
        # Nostrils.
        paint((44, 66, 12), oval((0.0125 * s, 0.9065), 0.0052, 0.0034, 0.0008), 0.95)
    # Frown between the brows, a grim mouth.
    paint((66, 102, 18), mask(stroke([(-0.0060, 0.9540), (-0.0040, 0.9420)], [0.0006, 0.0028]), 0.0008), 0.8)
    paint((66, 102, 18), mask(stroke([(0.0060, 0.9540), (0.0040, 0.9420)], [0.0006, 0.0028]), 0.0008), 0.8)
    if face in ("normal", "closed"):
        mouth = [(-0.0700, 0.8640), (-0.0520, 0.8755), (-0.0260, 0.8815), (0.0, 0.8830), (0.0260, 0.8815), (0.0520, 0.8755), (0.0700, 0.8640)]
        paint((72, 112, 20), mask(stroke(mouth, [0.004, 0.012, 0.012, 0.004]), 0.0030), 0.8)
        paint((36, 34, 12), mask(stroke(mouth, [0.0006, 0.0042, 0.0050, 0.0050, 0.0042, 0.0006])))
        paint((142, 180, 60), mask(stroke([(-0.0480, 0.8650), (0.0, 0.8715), (0.0480, 0.8650)], [0.002, 0.007, 0.002]), 0.0030), 0.6)
    else:
        paint_mouth(OnCanvas(c), look["mouth"], SKIN)
    return c.picture()


side_by_side([draw(face) for face in FACES], os.path.join(os.path.dirname(os.path.abspath(__file__)), "raider_face.png"))
