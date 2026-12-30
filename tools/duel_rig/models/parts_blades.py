"""Katana, scabbard and one-sided face paint such as a blind eye. Functions with the Fighter first."""
from face import paint_brow, paint_eye, express
from parts_props import curved_blade
from surfaces import *  # noqa: F401,F403


def katana(F, tip=0.53, guard=0.046, butt=-0.088, width=0.026, bend=0.034, steel="Steel", gold="Gold", wrap="Wrap", r=0.0128, disc=0.034):
    """Single-edged sword with a round guard. Heights count from the hand; bend: how far the point leans back from the edge."""
    F.grip(butt + 0.012, guard - 0.010, r, wrap, pitch=0.0150)
    F.lathe("pommel", gold, [(0.0005, butt), (r * 0.95, butt + 0.001), (r * 1.18, butt + 0.005), (r * 1.18, butt + 0.020), (r * 0.9, butt + 0.024)], 12)
    F.lathe("guard", gold, [(r, guard - 0.013), (r * 1.25, guard - 0.011), (r * 1.25, guard - 0.005), (disc * 0.94, guard - 0.0045), (disc, guard - 0.002), (disc, guard + 0.002), (disc * 0.94, guard + 0.0045), (r * 1.2, guard + 0.005), (r * 1.15, guard + 0.016), (r * 0.6, guard + 0.017)], 18)
    b, h = width / 2, tip - guard
    curved_blade(F, [(guard + 0.006, -b), (guard + h * 0.35, -b + 0.003), (guard + h * 0.70, -b - bend * 0.28), (guard + h * 0.90, -b - bend * 0.68), (tip, -b - bend)], [width, width, width * 0.98, width * 0.90, 0.0], thick=0.0065, mat=steel, steps=14)


def scabbard(F, mouth=0.050, end=-0.46, r=(0.0135, 0.0215), bend=0.030, mat="Lacquer", gold="Gold", steps=10):
    """Lacquered sheath held near its mouth; +Y points to the mouth. r: half thickness and half width."""
    def at_(t):
        y = mouth + (end - mouth) * t
        return np.stack([0 * t, y, -bend * np.maximum(t, 0) ** 1.8], -1)

    def piece(name, m, a, b, grow, count):
        P, N = sweep(F.wp(at_(np.linspace(a, b, count))), round_profile(10) * np.array([r[1], r[0]]) * grow, np.broadcast_to(F.bones["weapon"][1][:, 0], (count, 3)), crease=60)
        F.add(name, "weapon", m, P, N)
    piece("scabbard", mat, 0.0, 0.985, 1.0, steps)
    piece("scabbard_mouth", gold, -0.004, 0.035, 1.14, 2)
    piece("scabbard_band", gold, 0.215, 0.240, 1.16, 2)
    piece("scabbard_end", gold, 0.925, 1.0, 1.13, 3)


def blind(eyes, brows=None, s=-1, face="normal"):
    """The eye of one side again without iris (s = -1: his right one), for `extras` of the open faces."""
    look = express(face, eyes, brows)

    def paint(c):
        paint_eye(c, s, {**look["eyes"], "look": 9.0}, c.skin)
        if look["brows"]:
            paint_brow(c, s, look["brows"], c.skin)
    return paint
