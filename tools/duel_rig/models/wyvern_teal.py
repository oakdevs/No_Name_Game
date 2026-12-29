"""The wyvern of the plain wyvern riders: blue scales, teal wings, horns and spines of its own colour, golden mask with reins, a cyan
stone on the breast and a tail that ends in a blade."""
from wyvern import *

COLORS = {"scale": "#2b4a60", "dark": "#101d2e", "light": "#4b788b", "belly": "#93a28f", "belly_dark": "#5a6f66", "skin": "#58ab9f", "skin_dark": "#2f7b7b", "skin_light": "#8bd0c0",
          "head_scale": "#2f5167", "head_belly": "#9aaa97"}
PLAIN = ["#27435b", "#2b3d50", "#70432e", "#4c2c20", "#6d2529", "#93a28f", "#365c71", "#182a3d", "#eadfc6", "#a83f44"]
B = Wyvern("wyvern_teal", COLORS, PLAIN, {"Gold": GOLD, "Gem": metal("#27b8ff", 0.14, 0.15, glow=0.55)}, seed=9)
B.pictures()
B.body()
B.head()
B.horns(((0.050, 1.000, 0.520), (0.074, 1.040, 0.450), (0.090, 1.062, 0.365), (0.094, 1.092, 0.275)), r=0.0340, steps=13)
B.head_spikes(size=0.85)
B.mane()
B.ridge(size=1.45)
B.tail_tip(plain=0, spade=True)
B.wings()
B.saddle()
B.harness(gem="Gem")
B.bridle()
B.reins()
B.save()
