"""The cavalier's horse: slate grey, black rough mane, red cloth with golden borders, a golden boss on the breast strap."""
from horse import *

COLORS = ["#696573", "#3b3640", "#7b4630", "#55301f", "#8d7f8a", "#5c5763", "#242230", "#3a3a42"]
B = Horse("horse_cavalier", COLORS, {
    "Coat": painted("horse_cavalier.png", 0.62, 0.05, faces=4), "Mane": painted("horse_cavalier_mane.png", 0.50, 0.08),
    "Steel": metal("#ada5a5", 0.32), "Gold": GOLD, "Cloth": matte("#ac2026", 0.80),
})
paint_head(B.picture("horse_cavalier.png"), COLORS, iris=("#1c0f0c", "#4a2a1c", "#8a5836"), muzzle="#55505c", brow="#2a2632", lash="#17131b")
M1, M2 = ("#15131d", "#2b2937", "#4a485c", "#211f2b"), ("#12111a", "#262431", "#403e50", "#1c1a26")
columns(B.picture("horse_cavalier_mane.png"), [M1, M2, M1, M2, M1, M2, M1, M2], lines=6, contrast=0.22)


def covered(p):  # skin under saddle and cloth
    return np.where((p[..., 2] < 0.14) & (p[..., 2] > -0.17) & (p[..., 1] > 0.54), -1.0, 1.0)


B.body(legs=(0.92, 0.92, 0.94), hidden=covered)
B.mane(length=0.165, spike=0.012, fringe=(1.15, 0.004))
B.tail()
B.bridle()
B.saddle(horn=True)
B.blanket(front=0.165, rear=-0.195, hem=0.475)
B.girth(places=(0.060,), w=0.040, buckle=True)
B.breast(mat="Cloth", w=0.044, boss=0.040, down=True, y=(0.590, 0.700), sharp=1.0)
B.reins()
B.save()
