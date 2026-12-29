"""Board miniature of Captain Vael: black plate with silver edges and red stones, pale violet ponytail, burnt cheek, red cloak, lance."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f7c2a3"), "lip": ("Skin", "#9a5145"), "burn": ("Skin", "#dc746b"),
    "hair": ("Hair", "#c6b5c7"), "hair_dark": ("Hair", "#aa99ac"), "hair_light": ("Hair", "#dccfdc"), "brow": ("Hair", "#84748d"),
    "plate": ("Metal", "#8d8599"), "plate_dark": ("Metal", "#777084"), "silver": ("Metal", "#dbcfd0"), "silver_dark": ("Metal", "#bdb1b5"), "gold": ("Metal", "#e8ba6f"),
    "red": ("Cloth", "#d85163"), "red_dark": ("Cloth", "#be0c51"), "lining": ("Cloth", "#a31c50"), "black": ("Cloth", "#615c70"), "sole": ("Cloth", "#cabebe"),
    "dark": ("Cloth", "#1e1a24"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#d85c51"),
}
f = Figure("mini_knight_boss", {**MATTE, "Glow": (None, 0.1, 0.3, 0.35)}, {**PAINTS, "ruby": ("Glow", "#f02830"), "ruby_dark": ("Glow", "#c01c28")}, source="tools/mini_mesh/build_knight_boss.py")

boots(f, "plate", "sole", x=0.126, wide=0.082)
legs(f, "black", bottom=0.220, top=0.425, x=0.120, radii=(0.064, 0.082, 0.082))
greaves(f, "plate", "plate_dark", "silver", x=0.124, wide=0.074, top=0.262, knee=0.276, gem="ruby")
f.rings("hips", "black", [(0.360, 0.140, 0.114), (0.456, 0.116, 0.096)], n=10, hide="ab")
tassets(f, "plate", "silver", count=8, y=0.456, rx=0.120, rz=0.100, wide=0.050, long=0.112, flare=0.42, skip=(0, 4), tip=0.020)
tabard(f, "black", "silver", 0.450, 0.214)
star(f, "ruby", "ruby_dark", (0, 0.296, 0.156), (0, 0.1, 1), 2, 0.034, 0.022, 0.016)
cuirass(f, "plate", "plate_dark", "silver", rows=((0.446, 0.120, 0.100), (0.510, 0.126, 0.108), (0.590, 0.158, 0.124), (0.648, 0.146, 0.104), (0.692, 0.082, 0.068)), wedge=(0.090, 0.590, 0.540))
f.rings("belt", "silver", [(0.444, 0.128, 0.108), (0.474, 0.128, 0.108)], n=12)
star(f, "silver", "silver_dark", (0, 0.460, 0.112), (0, 0, 1), 2, 0.056, 0.046, 0.012)
star(f, "ruby", "ruby_dark", (0, 0.460, 0.120), (0, 0, 1), 2, 0.036, 0.028, 0.020)
cloak(f, "red", "red_dark", "red", "lining", [(0.710, 0.100, -0.070, -0.030), (0.580, 0.186, -0.142, -0.070), (0.390, 0.234, -0.190, -0.092), (0.140, 0.286, -0.240, -0.114)], hem=False, wave=0.020)
pauldron(f, "plate", "silver", 1, at=(0.156, 0.632, 0.0), size=1.02, lames=1)
pauldron(f, "plate", "silver", -1, at=(0.156, 0.632, 0.0), size=1.02, lames=2)
neck(f, "skin", "black", high=0.752)
# the mantle runs from the clasp at the right shoulder over the left one
f.loft("mantle", lambda band, side: "red" if (band + side // 2) % 2 else "red_dark", [
    [np.array([0.004 + wide * np.cos(a), y - (0.050 * np.cos(a) if np.cos(a) > 0 else -0.030 * np.cos(a)) * drop, depth * np.sin(a) - 0.008]) for a in 2 * np.pi * (np.arange(12) + 0.5) / 12]
    for y, wide, depth, drop in ((0.610, 0.206, 0.138, 1.6), (0.662, 0.196, 0.130, 1.3), (0.668, 0.166, 0.116, 0.9), (0.712, 0.136, 0.106, 0.4), (0.708, 0.090, 0.080, 0.0))
], "ab")
standing_collar(f, "plate", "silver", low=0.690, high=0.756, wide=0.084, deep=0.078)
star(f, "ruby", "ruby_dark", (0, 0.706, 0.094), (0, 0.2, 1), 2, 0.024, 0.018, 0.014)
clasp = np.array([-0.092, 0.646, 0.126])
f.stud("clasp", "silver", clasp, (-0.2, 0.2, 1), 0.038, 0.016, n=8)
star(f, "ruby", "ruby_dark", clasp + (-0.002, 0.002, 0.010), (-0.2, 0.2, 1), 2, 0.026, 0.020, 0.016)
f.tube("cord", "silver_dark", [clasp + p for p in ((0.004, -0.030, 0.006), (-0.022, -0.070, 0.004), (0.004, -0.104, 0.002), (0.028, -0.070, 0.004), (0.010, -0.030, 0.0065))], [0.008] * 5, n=4)

hand = np.array([-0.286, 0.510, 0.128])
plated_arm(f, "black", "plate", "silver", "plate", (-0.254, 0.502, -0.004), hand, -1, shoulder=(0.146, 0.620, 0.0), out=(-0.2, 0, 1), grip=1.25, thick=1.04)
with f.at((hand[0], 0, hand[2])):
    f.tube("pole", "plate_dark", [(0, 0.110, 0), (0, 0.930, 0)], [0.0175, 0.0175], n=6, hide="ab")
    f.tube("foot", ["silver", "ruby", "silver"], [(0, 0.0, 0), (0, 0.060, 0), (0, 0.092, 0), (0, 0.124, 0)], [0.0, 0.026, 0.028, 0.020], n=4, turn=0.0)
    f.tube("pole_band", "silver", [(0, 0.850, 0), (0, 0.880, 0)], [0.026, 0.026], n=6)
    f.tube("socket", "silver", [(0, 0.890, 0), (0, 0.930, 0), (0, 0.968, 0)], [(0.018, 0.016), (0.040, 0.020), (0.020, 0.014)], n=4, turn=0.0, hint=(0, 0, 1))
    with f.both_sides():
        f.plate("barb", "silver", [(0.010, 0.900), (0.056, 0.880), (0.036, 0.930), (0.048, 0.960), (0.010, 0.950)], (0, 0, -0.008), (1, 0, 0), (0, 1, 0), 0.016, hide="")
    spear_head(f, "silver", "silver_dark", 0.950, 0.268, 0.050, 0.020, low=0.18)
    f.loft("lance_core", "plate", [[np.array(p) for p in ((w, h, 0), (0, h, t), (-w, h, 0), (0, h, -t))] for h, w, t in ((0.964, 0.012, 0.022), (1.002, 0.026, 0.026), (1.150, 0.0, 0.010))])
    star(f, "ruby", "ruby_dark", (0, 0.930, 0.018), (0, 0, 1), 2, 0.030, 0.020, 0.016)
plated_arm(f, "black", "plate", "silver", "plate", (0.250, 0.496, -0.010), (0.214, 0.424, 0.122), 1, shoulder=(0.146, 0.620, 0.0), axis=(1, 0.2, -0.4), out=(0.2, 0.2, 1), thick=1.04)
with f.at(*shield(f, ((-0.112, 0.116), (0.0, 0.160), (0.112, 0.116), (0.108, -0.030), (0.0, -0.200), (-0.108, -0.030)), "plate", "silver", "plate_dark", (0.232, 0.408, 0.158), (0.50, 0.08, 1), shade="plate_dark", border=0.17, grow=1.17)):
    star(f, "silver", "silver_dark", (0, 0.0, 0), (0, 0, 1), 4, 0.080, 0.026, 0.016, tall=1.45)
    star(f, "ruby", "ruby_dark", (0, 0.0, 0.010), (0, 0, 1), 2, 0.052, 0.028, 0.026)

with f.at((0.0, 0.880, 0.012), turned(x=-10), 0.97):
    head(f)
    plain_face(f, "iris", "brow", slant=0.20, frown=0.012, open=0.018, wide=0.031, thick=0.015)
    f.emblem("burn", "burn", [(0.066, -0.052), (0.074, -0.074), (0.066, -0.096), (0.084, -0.094), (0.100, -0.066), (0.118, -0.040), (0.092, -0.040)], "head", 0.007)
    f.decal("mouth", "lip", [(-0.034, -0.080), (-0.020, -0.102), (0.026, -0.102), (0.042, -0.074)], "head", 0.004)
    f.decal("teeth", "white", [(-0.028, -0.083), (-0.017, -0.097), (0.023, -0.097), (0.035, -0.079)], "head", 0.006)
    hair_cap(f, "hair_dark", grow=0.012, puff=0.008, hairline=0.086, nape=-0.060)
    wisps(f, ["hair", "hair_light", "hair_dark"], [
        (0, 2, 70, 34, 16, 0.046, 1.07, "hair"), (30, 40, 66, 32, 18, 0.050, 1.12, "hair"), (-28, -40, 66, 32, 18, 0.050, 1.12, "hair"),
        (-14, -42, 66, 46, 22, 0.058, 1.40, ["hair", "hair", "hair_light"]), (-44, -72, 66, 34, 14, 0.064, 1.60, "hair"), (-74, -96, 60, 12, -6, 0.062, 1.50, "hair_light"), (-84, -96, 40, -6, -32, 0.050, 1.24, "hair"),
        (4, 26, 40, 48, 60, 0.056, 1.34, "hair_light"), (40, 60, 40, 50, 56, 0.054, 1.26, "hair"), (62, 84, 56, 16, -10, 0.060, 1.38, "hair_dark"), (82, 96, 30, -8, -34, 0.046, 1.20, "hair"),
        (112, 130, 30, 40, 60, 0.062, 1.14, "hair"), (150, 160, 24, 40, 64, 0.064, 1.14, "hair_light"), (210, 200, 24, 40, 64, 0.064, 1.14, "hair"), (248, 230, 30, 40, 60, 0.062, 1.14, "hair_light"), (170, 170, 6, -20, -36, 0.060, 1.12, "hair_dark"),
    ])
    f.tube("ring", ["gold", "plate"], [(0.020, 0.170, -0.090), (0.030, 0.198, -0.112), (0.036, 0.212, -0.124)], [0.062, 0.062, 0.054], n=8, hint=(0, 0, 1))
    star(f, "ruby", "ruby_dark", (0.030, 0.226, -0.064), (0.0, 0.6, 1), 2, 0.024, 0.020, 0.014)
    root = np.array([0.034, 0.204, -0.120])
    for i, (turn, wide, points) in enumerate((      # the ponytail falls to the left side
        ((0.5, 0.5, -1.0), 0.066, ((0.080, 0.262, -0.150), (0.170, 0.210, -0.186), (0.214, 0.070, -0.200), (0.196, -0.090, -0.200), (0.230, -0.190, -0.176))),
        ((0.2, 0.5, -1.0), 0.076, ((0.060, 0.264, -0.190), (0.120, 0.190, -0.246), (0.150, 0.040, -0.262), (0.110, -0.130, -0.254), (0.130, -0.270, -0.236))),
        ((-0.2, 0.5, -1.0), 0.066, ((0.020, 0.250, -0.190), (0.050, 0.170, -0.240), (0.070, 0.020, -0.262), (0.040, -0.110, -0.256), (0.060, -0.200, -0.244))))):
        f.tube("ponytail", [("hair", "hair_light", "hair", "hair_light", "hair_dark"), ("hair_light", "hair", "hair_light", "hair", "hair_light"), ("hair_dark", "hair", "hair_dark", "hair", "hair_dark")][i],
               [root, *points], [0.036, wide * 0.8, wide, wide * 1.06, wide * 0.84, 0], n=6, hint=turn, hide="a")

f.run()
