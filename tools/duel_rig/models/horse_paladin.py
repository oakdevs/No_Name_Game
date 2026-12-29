"""The paladin's horse: chestnut with a white blaze, silver breastplate with a winged sun, blue cloth with ivory drops."""
from horse import *

COLORS = ["#a54f31", "#a7a0a6", "#6b3f2c", "#4c2b20", "#c98a70", "#e6cdbf", "#fbe6d1", "#3a3a42"]
B = Horse("horse_paladin", COLORS, {
    "Coat": painted("horse_paladin.png", 0.62, 0.05, faces=4), "Mane": painted("horse_paladin_mane.png", 0.50, 0.08),
    "Steel": metal("#c3bec8", 0.28), "Gold": GOLD, "Cloth": matte("#2347a2", 0.80), "Ivory": matte("#efdcc0", 0.78),
})
paint_head(B.picture("horse_paladin.png"), COLORS, iris=("#1c0d08", "#4d2614", "#965a30"), muzzle="#d9b9a8", brow="#4a2018", lash="#241211")
M1, M2 = ("#241413", "#452c2a", "#6e4c47", "#362220"), ("#1f1110", "#3c2624", "#5f413d", "#2f1d1b")
columns(B.picture("horse_paladin_mane.png"), [M1, M2, M1, M2, M1, M2, M1, M2], lines=6, contrast=0.22)


def covered(p):  # skin under saddle and cloth
    return np.where((p[..., 2] < 0.14) & (p[..., 2] > -0.20) & (p[..., 1] > 0.54), -1.0, 1.0)


B.body(tris=(3150, 2850, 680), feather=(0.90, 0.86, 0.84), legs=(0.90, 0.86, 0.84), hidden=covered)
B.blaze()
B.mane(length=0.170, spike=0.006, fringe=(1.10, 0.002))
B.tail()
B.bridle()
B.saddle()
B.blanket(front=0.175, rear=-0.262, hem=0.470, slope=0.0)
B.blanket("Ivory", front=-0.128, rear=-0.212, hem=0.470, slope=0.0, point=0.045, off=0.022, rows=7, lily=(0.5, 0.80, 0.072))
B.girth(places=(0.105,))
B.breast(trim=None, buckles=False, until=0.60, y=(0.640, 0.690))
B.bib(sun=None, half=0.125, corner=0.505, point=0.500, top=0.610, lift=0.014, name="bib_blue")
B.bib("Ivory", sun=None, half=0.050, corner=0.470, point=0.425, top=0.610, lift=0.024, lily=(0.66, 0.080))
B.breastplate()
B.reins()
B.save()
