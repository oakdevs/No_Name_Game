"""Vexis' wyvern: green scales, cream belly and wings, long bright horns, plain brown leather with brass buckles."""
from wyvern import *

COLORS = {"scale": "#5b8040", "dark": "#27401e", "light": "#90b566", "head_scale": "#628a48", "head_belly": "#e0c493", "belly": "#d9bb84", "belly_dark": "#a5814f", "skin": "#e2c48c", "skin_dark": "#b98f57", "skin_light": "#f2dcab"}
PLAIN = ["#5f8443", "#dba765", "#7d4a30", "#56301f", "#7a2620", "#d9bb84", "#749a52", "#2f5023", "#f0dfb8", "#b8423e"]
B = Wyvern("wyvern_vexis", COLORS, PLAIN, {"Gold": GOLD})
B.pictures()
B.body()
B.head()
B.horns()
B.head_spikes()
B.mane()
B.ridge()
B.tail_tip()
B.wings()
B.saddle()
B.harness()
B.grip()
B.save()
