"""Aldric's horse: white coat, silver mane, face guard and neck bands of silver plate, blue cloths with golden suns."""
from horse import *

COLORS = ["#cfc6cb", "#5a4640", "#7d4a30", "#5b3322", "#b79a9e", "#a08c92", "#8f8892", "#3a3a42"]
B = Horse("horse_aldric", COLORS, {
    "Coat": painted("horse_aldric.png", 0.62, 0.05, faces=4), "Mane": painted("horse_aldric_mane.png", 0.55, 0.05),
    "Steel": metal("#bdb9c8", 0.28), "Gold": GOLD, "Cloth": matte("#24398f", 0.80), "Gem": metal("#1859ce", 0.12, 0.2, glow=0.25),
})
paint_head(B.picture("horse_aldric.png"), COLORS)
M1, M2 = ("#777079", "#b5acb7", "#e2dbe3", "#a59ca8"), ("#6f6872", "#a89faa", "#d8d0da", "#988f9b")
columns(B.picture("horse_aldric_mane.png"), [M1, M2, M1, M2, M1, M2, M1, M2], lines=6, contrast=0.22)
def covered(p):  # skin under neck plates, saddle and cloth
    return np.where(((p[..., 2] < 0.14) & (p[..., 2] > -0.19) & (p[..., 1] > 0.52)) | ((p[..., 2] > 0.20) & (p[..., 1] > 0.80) & (p[..., 1] < 0.885)), -1.0, 1.0)


B.body(tris=(3360, 2970, 700), feather=(1.0, 1.0, 1.0), legs=(0.95, 0.94, 0.96), hidden=covered)
B.mane(off=0.020, fringe=(0.9, -0.022))
B.tail()
B.bridle(brow=False)
B.chamfron(gem=("Gem", {}))
B.crinet()
B.saddle()
B.blanket(sun=(0.70, 0.68, 0.060))
B.girth()
B.breast()
B.bib()
B.croup()
B.reins()
B.save()
