#!/usr/bin/env python3
"""silhouette.py - generates assets/ui/title_silhouette.png (1280x300 RGBA).

Decorative transparent foreground strip for the title screen: dark hill line,
crimson/gold war banner with a knight, small heroes, swords in the ground and
a horned beast silhouette on the right.
"""
from __future__ import annotations

import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)

import mk
from mk import mix, lighten, darken, lerp
from scenery import Scene, flag_pole, pine_forest

W, H = 1280, 300
OUT = os.path.join(ROOT, "assets", "ui", "title_silhouette.png")

SIL = "#070b16"
SIL2 = "#0c1324"
RIM = "#ff9a52"
GOLD = "#e8b858"
GOLD_L = "#ffe09a"
CRIM = "#a81f2a"
CRIM_L = "#d43a38"
CRIM_D = "#6e121c"


def ground_y(x):
    pts = [(0, 262), (80, 250), (200, 252), (330, 240), (460, 246), (600, 254), (760, 246), (900, 238), (1020, 232), (1140, 222), (1280, 228)]
    for i in range(len(pts) - 1):
        x0, y0 = pts[i]
        x1, y1 = pts[i + 1]
        if x0 <= x <= x1:
            t = (x - x0) / (x1 - x0)
            return lerp(y0, y1, t)
    return 240


def title_silhouette():
    S = Scene("title_silhouette", W, H)
    # transparent starting canvas (Scene.start writes an opaque vgrad, so create base manually)
    mk.run(["-size", f"{W}x{H}", "xc:none", "PNG32:" + S.base])

    # ---- atmospheric glow behind the strip -------------------------------------
    S.glow(190, 120, 240, 120, "#e0542a", inner=0.5, power=2.0, opacity=0.30, mode="over")
    S.glow(1010, 130, 250, 130, "#b82a3a", inner=0.5, power=2.0, opacity=0.30, mode="over")
    S.glow(560, 240, 300, 80, "#e8a050", inner=0.4, power=2.2, opacity=0.22, mode="over")

    # ---- ground hill silhouette -------------------------------------------------
    gpts = [(0, 262), (80, 250), (200, 252), (330, 240), (460, 246), (600, 254), (760, 246), (900, 238), (1020, 232), (1140, 222), (1280, 228)]
    gpoly = gpts + [(1280, 300), (0, 300)]

    def ground(L):
        L.poly(gpoly, fill="#ffffff")
    S.grad(ground, [(0.0, "#0b1222"), (0.4, "#070c17"), (1.0, "#04060d")], label="ground")
    # thin warm rim along hill top
    S.draw(lambda L: L.polyline([(x, y + 1.5) for x, y in gpts], stroke="#e8a25c", sw=2.0, opacity=0.5), "ground_rim", blur=0.8, mode="over")

    # far-right cliff + pines silhouettes
    def right_cliff(L):
        L.poly([(1280, 300), (1280, 150), (1250, 162), (1226, 196), (1206, 214), (1180, 226), (1160, 236), (1140, 246), (1140, 300)], fill=SIL2)
    S.draw(right_cliff, "right_cliff")

    # ---- big war banner (behind knight, pole at x=202) ----------------------------
    POLE_X = 204
    POLE_TOP = 26

    def banner(L):
        # pole
        L.line(POLE_X, 252, POLE_X, POLE_TOP, "#0a0f1c", sw=6.5)
        L.line(POLE_X - 1.4, 252, POLE_X - 1.4, POLE_TOP, "#7a4a30", sw=1.6, opacity=0.8)
        # spear finial
        L.poly([(POLE_X, POLE_TOP - 22), (POLE_X + 8, POLE_TOP + 2), (POLE_X, POLE_TOP + 8), (POLE_X - 8, POLE_TOP + 2)], fill=GOLD)
        L.poly([(POLE_X, POLE_TOP - 22), (POLE_X + 8, POLE_TOP + 2), (POLE_X, POLE_TOP + 8)], fill=GOLD_L, opacity=0.85)
        L.circle(POLE_X, POLE_TOP + 12, 6.0, fill=GOLD)
        # main banner cloth waving right
        d = (f"M {POLE_X + 2} {POLE_TOP + 14} C {POLE_X + 50} {POLE_TOP + 2} {POLE_X + 96} {POLE_TOP + 36} {POLE_X + 150} {POLE_TOP + 20} "
             f"L {POLE_X + 134} {POLE_TOP + 50} L {POLE_X + 166} {POLE_TOP + 64} C {POLE_X + 110} {POLE_TOP + 86} {POLE_X + 56} {POLE_TOP + 66} {POLE_X + 2} {POLE_TOP + 84} Z")
        L.path(d, fill=CRIM)
        # lit upper folds
        d2 = (f"M {POLE_X + 2} {POLE_TOP + 14} C {POLE_X + 50} {POLE_TOP + 2} {POLE_X + 96} {POLE_TOP + 36} {POLE_X + 150} {POLE_TOP + 20} "
              f"L {POLE_X + 140} {POLE_TOP + 38} C {POLE_X + 92} {POLE_TOP + 50} {POLE_X + 48} {POLE_TOP + 26} {POLE_X + 2} {POLE_TOP + 38} Z")
        L.path(d2, fill=CRIM_L, opacity=0.85)
        # shadow lower fold
        d3 = (f"M {POLE_X + 2} {POLE_TOP + 66} C {POLE_X + 56} {POLE_TOP + 52} {POLE_X + 110} {POLE_TOP + 68} {POLE_X + 160} {POLE_TOP + 58} "
              f"L {POLE_X + 166} {POLE_TOP + 64} C {POLE_X + 110} {POLE_TOP + 86} {POLE_X + 56} {POLE_TOP + 66} {POLE_X + 2} {POLE_TOP + 84} Z")
        L.path(d3, fill=CRIM_D, opacity=0.85)
        # gold trim bands along top & bottom edge
        L.path(f"M {POLE_X + 2} {POLE_TOP + 17} C {POLE_X + 50} {POLE_TOP + 5} {POLE_X + 96} {POLE_TOP + 39} {POLE_X + 150} {POLE_TOP + 23}", fill=None, stroke=GOLD, sw=3.0, opacity=0.95)
        L.path(f"M {POLE_X + 2} {POLE_TOP + 80} C {POLE_X + 56} {POLE_TOP + 63} {POLE_X + 110} {POLE_TOP + 82} {POLE_X + 162} {POLE_TOP + 62}", fill=None, stroke=GOLD, sw=2.4, opacity=0.85)
        # sun emblem
        ex, ey = POLE_X + 62, POLE_TOP + 44
        L.circle(ex, ey, 15, fill=GOLD)
        L.circle(ex - 2, ey - 2, 10, fill=GOLD_L, opacity=0.9)
        for k in range(8):
            a = k * math.pi / 4 + 0.2
            L.line(ex + math.cos(a) * 19, ey + math.sin(a) * 19, ex + math.cos(a) * 27, ey + math.sin(a) * 27, GOLD, sw=3.2)
        # second smaller pennant below
        d4 = (f"M {POLE_X + 2} {POLE_TOP + 96} C {POLE_X + 34} {POLE_TOP + 88} {POLE_X + 60} {POLE_TOP + 104} {POLE_X + 86} {POLE_TOP + 96} "
              f"L {POLE_X + 74} {POLE_TOP + 116} L {POLE_X + 92} {POLE_TOP + 130} C {POLE_X + 58} {POLE_TOP + 138} {POLE_X + 30} {POLE_TOP + 124} {POLE_X + 2} {POLE_TOP + 132} Z")
        L.path(d4, fill="#7c1622")
        L.path(f"M {POLE_X + 2} {POLE_TOP + 96} C {POLE_X + 34} {POLE_TOP + 88} {POLE_X + 60} {POLE_TOP + 104} {POLE_X + 86} {POLE_TOP + 96} L {POLE_X + 80} {POLE_TOP + 106} C {POLE_X + 56} {POLE_TOP + 112} {POLE_X + 30} {POLE_TOP + 98} {POLE_X + 2} {POLE_TOP + 106} Z", fill=CRIM_L, opacity=0.7)
        L.circle(POLE_X - 2, POLE_TOP + 6, 4.5, fill=GOLD_L, opacity=0.9)
    S.draw(banner, "banner")

    # ---- big knight silhouette gripping the pole ----------------------------------
    def knight(L):
        col = "#080d1a"
        # flowing cape to the left
        L.path("M 150 148 C 120 156 88 186 66 232 C 86 226 96 236 108 246 C 122 226 138 208 158 196 Z", fill=SIL2)
        L.path("M 140 164 C 118 180 98 204 84 232", fill=None, stroke="#243456", sw=2.2, opacity=0.7)
        # legs (wide stance)
        L.poly([(152, 190), (176, 190), (170, 224), (164, 250), (142, 250), (148, 222)], fill=col)
        L.poly([(176, 190), (200, 192), (204, 222), (208, 250), (186, 250), (184, 222)], fill=col)
        # boots
        L.path("M 140 248 L 166 248 L 172 256 L 132 256 C 128 254 132 250 140 248 Z", fill=col)
        L.path("M 184 248 L 208 248 L 220 255 C 222 258 216 258 210 256 L 184 256 Z", fill=col)
        # armoured skirt / tassets
        L.poly([(148, 176), (204, 176), (212, 204), (188, 212), (176, 200), (164, 212), (140, 204)], fill=col)
        # torso with cuirass
        L.path("M 142 126 C 156 114 196 114 210 126 C 218 146 214 172 204 184 L 148 184 C 136 172 134 146 142 126 Z", fill=col)
        # tabard panel with faint crimson/gold
        L.poly([(166, 130), (190, 130), (194, 188), (178, 198), (162, 188)], fill="#151020")
        L.polyline([(167, 132), (178, 140), (189, 132)], stroke="#b89048", sw=2.2, opacity=0.75)
        L.line(178, 144, 178, 186, "#b89048", sw=2.0, opacity=0.65)
        # pauldrons
        L.path("M 128 126 C 136 112 158 108 170 118 C 164 132 148 140 132 138 Z", fill=col)
        L.path("M 212 126 C 216 116 202 112 190 122 C 194 134 204 140 214 136 Z", fill=col)
        # helm: rounded with plume
        L.path("M 158 104 C 158 82 174 70 194 72 C 206 74 212 86 212 102 C 212 112 204 122 188 124 C 172 124 158 116 158 104 Z", fill=col)
        # visor slit glint
        L.path("M 196 96 C 202 94 208 94 212 97 L 212 101 C 206 99 200 99 194 101 Z", fill="#ffb45c", opacity=0.85)
        # helmet crest/plume sweeping left
        L.path("M 190 72 C 172 60 150 62 132 78 C 150 72 166 74 178 82 C 184 78 188 76 190 72 Z", fill=CRIM)
        L.path("M 172 68 C 158 66 146 70 136 78", fill=None, stroke=CRIM_L, sw=2.2, opacity=0.8)
        # crest ridge
        L.path("M 192 70 C 198 64 206 66 210 74", fill=None, stroke=GOLD, sw=2.6, opacity=0.85)
        # right arm reaching to pole
        L.poly([(200, 132), (214, 136), (214, 166), (200, 168), (192, 168), (188, 160), (198, 156)], fill=col)
        # gauntlet gripping pole
        L.circle(POLE_X + 1, 160, 9, fill=col)
        L.path("M 197 156 Q 204 154 211 158", fill=None, stroke="#3a5280", sw=1.8, opacity=0.8)
        # left arm down with gauntlet fist
        L.poly([(126, 132), (142, 136), (138, 176), (128, 190), (114, 186), (120, 168)], fill=col)
        L.circle(121, 190, 9, fill=col)
        # shield on left arm
        L.path("M 100 164 C 118 158 134 160 140 168 C 142 188 134 206 118 216 C 102 208 94 190 98 170 Z", fill="#101828")
        L.path("M 104 168 C 118 163 130 164 136 170", fill=None, stroke=GOLD, sw=2.2, opacity=0.8)
        L.circle(119, 186, 5, fill=GOLD, opacity=0.85)
    S.draw(knight, "knight")
    # warm rim light on knight
    def knight_rim(L):
        L.polyline([(164, 80), (176, 73), (190, 72), (204, 80), (212, 96)], stroke=RIM, sw=2.4, opacity=0.7)
        L.polyline([(212, 128), (216, 148), (210, 170), (202, 184)], stroke=RIM, sw=2.2, opacity=0.55)
        L.polyline([(200, 194), (204, 222), (208, 248)], stroke=RIM, sw=2.0, opacity=0.5)
        L.polyline([(100, 166), (98, 186), (108, 204)], stroke="#c8403a", sw=2.0, opacity=0.5)
    S.draw(knight_rim, "knight_rim", blur=0.6)

    # ---- second hero: sword bearer with raised blade (x~312) ------------------------
    def hero2(L):
        col = "#070c18"
        # cape
        L.path("M 306 196 C 286 204 270 224 258 248 C 274 244 282 250 290 256 C 300 240 310 226 322 216 Z", fill=SIL2)
        # legs
        L.poly([(298, 226), (312, 226), (310, 244), (306, 258), (292, 258), (296, 242)], fill=col)
        L.poly([(312, 226), (326, 226), (330, 244), (332, 258), (318, 258), (316, 242)], fill=col)
        # torso
        L.path("M 296 190 C 304 182 320 182 328 190 C 332 206 330 222 324 232 L 300 232 C 292 222 290 206 296 190 Z", fill=col)
        # pauldrons
        L.ellipse(294, 192, 10, 8, fill=col)
        L.ellipse(330, 192, 10, 8, fill=col)
        # head with headband/tousled hair
        L.circle(312, 172, 15, fill=col)
        L.poly([(300, 164), (304, 156), (310, 162), (316, 154), (320, 162), (326, 160), (322, 168)], fill=col)
        L.poly([(298, 168), (314, 162), (328, 168), (324, 172), (312, 166), (300, 172)], fill="#8e2230", opacity=0.9)
        # arms: left arm holding sword raised high
        L.poly([(296, 196), (286, 190), (282, 172), (290, 166), (296, 180), (304, 190)], fill=col)
        # sword: raised up-right from hand (278,168) to tip (350,92)
        L.poly([(282, 168), (288, 174), (352, 100), (344, 94)], fill="#1a2540")
        L.poly([(282, 168), (285, 171), (350, 97), (344, 94)], fill="#cfd8e8", opacity=0.9)
        L.line(286, 160, 298, 172, GOLD, sw=4.0)
        L.circle(278, 172, 5.0, fill=GOLD)
        # right arm down holding round shield
        L.poly([(326, 196), (336, 202), (338, 222), (328, 228), (322, 212)], fill=col)
        L.path("M 322 206 C 336 200 350 204 354 214 C 354 232 344 246 330 252 C 318 244 314 226 318 212 Z", fill="#101a2c")
        L.path("M 324 210 C 336 206 346 208 350 214", fill=None, stroke=GOLD, sw=2.0, opacity=0.85)
        L.circle(334, 228, 4.5, fill=CRIM_L)
        # dagger at belt
        L.poly([(298, 230), (302, 232), (292, 248), (288, 246)], fill="#2a3a5a")
    S.draw(hero2, "hero2")
    def hero2_rim(L):
        L.polyline([(312, 157), (322, 158), (329, 166), (331, 178)], stroke="#e8a25c", sw=2.0, opacity=0.65)
        L.polyline([(345, 95), (350, 99), (318, 136)], stroke="#ffd490", sw=1.6, opacity=0.8)
        L.polyline([(288, 186), (284, 172), (290, 166)], stroke=RIM, sw=1.8, opacity=0.6)
    S.draw(hero2_rim, "hero2_rim", blur=0.5)

    # ---- swords stuck in the ground + small banner near center -----------------------
    def center_props(L):
        # broken sword 1
        for (bx, by, tx, ty, w, col) in [(548, 262, 520, 196, 9, "#131e34"), (640, 268, 664, 210, 8, "#131e34"), (716, 264, 700, 218, 7, "#101a2c")]:
            dx, dy = tx - bx, ty - by
            ln = math.hypot(dx, dy)
            px, py = -dy / ln, dx / ln
            L.poly([(bx - px * w * 0.5, by - py * w * 0.5), (tx - px * w * 0.25, ty - py * w * 0.25), (tx + px * w * 0.25, ty + py * w * 0.25), (bx + px * w * 0.5, by + py * w * 0.5)], fill=col)
            L.poly([(bx - px * w * 0.5, by - py * w * 0.5), (bx - px * w * 0.5 + 2, by - py * w * 0.5), (tx - px * w * 0.25 + 2, ty - py * w * 0.25), (tx - px * w * 0.25, ty - py * w * 0.25)], fill="#aebcd4", opacity=0.75)
            # crossguard perpendicular at top
            gx, gy = tx - dx * 0.08, ty - dy * 0.08
            L.line(gx - px * 14, gy - py * 14, gx + px * 14, gy + py * 14, "#0a1120", sw=5.0)
            L.line(gx - px * 14, gy - py * 14 - 1, gx + px * 14, gy + py * 14 - 1, "#c8a050", sw=1.6, opacity=0.8)
            # grip
            L.line(gx, gy, gx + dx * 0.14, gy + dy * 0.14, "#0a1120", sw=4.4)
            # crimson rag tied to hilt
            L.path(f"M {gx + dx * 0.1:.1f} {gy + dy * 0.1:.1f} q 10 4 18 -2 q -6 10 2 16 q -12 0 -20 -8 Z", fill=CRIM, opacity=0.9)
        # small tattered banner in center-left
        L.line(430, 256, 446, 172, "#0a101c", sw=4.2)
        L.poly([(446, 172), (490, 180), (474, 196), (496, 206), (448, 208)], fill="#6e1622")
        L.path("M 446 172 L 490 180 L 478 192 L 448 188 Z", fill=CRIM_L, opacity=0.7)
        L.line(444, 180, 486, 188, GOLD, sw=1.8, opacity=0.75)
        L.circle(446, 168, 4.0, fill=GOLD)
    S.draw(center_props, "center_props")

    # ---- horned beast / dragon silhouette (right side, facing left) -------------------
    def beast(L):
        col = "#070b16"
        col2 = "#0c1322"
        # tail sweeping right & curling up
        L.path("M 1046 190 C 1090 200 1126 226 1162 214 C 1188 204 1196 176 1180 156 C 1182 180 1166 196 1142 198 C 1112 198 1080 178 1050 170 Z", fill=col)
        # rear leg (far)
        L.path("M 1002 176 C 1016 178 1036 190 1042 206 L 1052 228 L 1044 246 L 1066 254 L 1068 258 L 1024 258 L 1022 240 L 1006 222 Z", fill=col2)
        # body / haunches
        L.path("M 956 128 C 992 124 1036 140 1060 168 C 1070 186 1062 208 1040 222 C 1016 236 984 234 964 220 C 948 206 944 180 948 160 Z", fill=col)
        # front leg (near) with claws
        L.path("M 968 188 C 982 198 988 218 984 234 L 976 250 L 1000 258 L 1002 262 L 950 262 L 954 244 L 946 220 Z", fill=col)
        L.poly([(950, 258), (942, 266), (952, 264)], fill=col)
        L.poly([(962, 259), (956, 267), (968, 263)], fill=col)
        # second front arm (far, reaching forward/left)
        L.path("M 962 138 C 946 148 934 166 930 184 L 916 196 L 908 214 L 920 222 L 938 208 L 950 182 C 956 170 964 158 974 152 Z", fill=col2)
        L.poly([(908, 214), (896, 222), (912, 222)], fill=col2)
        L.poly([(914, 218), (906, 230), (922, 222)], fill=col2)
        # open mouth cavity connecting upper and lower jaws at the hinge (no background gap)
        L.path("M 868 136 L 932 138 L 936 160 L 908 164 L 872 152 Z", fill="#140914")
        # neck & upper head (lowered, snarling, facing left)
        L.path("M 974 134 C 962 112 946 96 924 92 C 904 90 884 98 872 112 L 858 120 C 852 128 856 138 868 140 L 916 144 C 924 148 932 156 944 158 C 960 156 972 146 978 138 Z", fill=col)
        # lower jaw cleanly hinged into the throat/cheek
        L.path("M 946 154 C 934 166 914 172 894 168 C 878 165 866 157 862 149 L 872 146 C 884 152 900 156 916 155 C 924 154 930 148 934 142 Z", fill=col2)
        # upper & lower fangs seated directly along the jaw edges
        for (tx, ty, h) in [(869, 139, 8.0), (880, 140, 7.0), (891, 141, 6.5), (902, 142, 6.0)]:
            L.poly([(tx, ty), (tx + 4.5, ty + 0.5), (tx + 2.0, ty + h)], fill="#d4c096", opacity=0.92)
        for (tx, ty, h) in [(873, 151, 6.5), (884, 154, 6.0), (895, 156, 5.5), (906, 156, 5.0)]:
            L.poly([(tx, ty), (tx + 4.2, ty + 0.4), (tx + 2.0, ty - h)], fill="#b29e74", opacity=0.88)
        # horns sweeping back
        L.path("M 916 94 C 916 70 934 48 964 40 C 950 52 940 70 938 92 Z", fill=col)
        L.path("M 938 96 C 944 76 962 60 990 56 C 974 66 962 82 956 102 Z", fill=col2)
        L.path("M 964 40 C 946 50 932 66 928 84", fill=None, stroke="#b8403a", sw=2.2, opacity=0.7)
        # ear frill / spikes
        L.poly([(944, 138), (934, 150), (952, 150)], fill=col)
        L.poly([(964, 120), (978, 114), (972, 132)], fill=col)
        # back spines along the spine
        for (sx, sy, sxx, syy) in [(980, 128, 994, 112), (1000, 132, 1016, 118), (1022, 142, 1040, 130), (1042, 156, 1060, 146), (1058, 172, 1074, 166)]:
            L.poly([(sx, sy), (sxx, syy), (sx + 8, sy + 14)], fill=col)
        # tattered wing membrane hint
        L.path("M 1010 134 C 1030 108 1066 96 1102 96 C 1088 108 1086 118 1094 130 C 1078 122 1066 126 1058 138 C 1048 130 1036 130 1028 146 Z", fill="#0a101e")
        L.path("M 1014 132 C 1036 108 1066 98 1096 98", fill=None, stroke="#8a2a34", sw=2.2, opacity=0.65)
        # eye (glowing)
        L.ellipse(896, 116, 7.0, 4.0, fill="#ffb43c", rot=-18)
        L.ellipse(895, 116, 3.4, 2.4, fill="#fff0b0", rot=-18)
        L.line(886, 112, 906, 110, "#1a0c10", sw=2.4, opacity=0.9)
    S.draw(beast, "beast")
    # beast glowing eye + rim light
    S.glow(896, 116, 34, 26, "#ff9a3a", inner=0.85, power=2.0, opacity=0.75, mode="over")
    def beast_rim(L):
        L.polyline([(964, 40), (936, 52), (921, 76), (915, 94)], stroke="#e8643a", sw=2.6, opacity=0.7)
        L.polyline([(874, 112), (888, 100), (906, 94)], stroke="#ffb05a", sw=2.2, opacity=0.75)
        L.polyline([(922, 100), (940, 108), (952, 126), (958, 150)], stroke="#d8503a", sw=2.4, opacity=0.55)
        L.polyline([(950, 198), (958, 178), (968, 162)], stroke="#d8503a", sw=2.2, opacity=0.5)
        L.polyline([(1046, 190), (1080, 206), (1114, 216), (1146, 212)], stroke="#a8303a", sw=2.4, opacity=0.5)
    S.draw(beast_rim, "beast_rim", blur=0.7)

    # small goblin-like imp with spear between center and beast
    def imp(L):
        col = "#070c18"
        L.path("M 806 262 C 800 244 802 230 810 222 C 822 218 834 224 838 236 C 842 246 840 254 838 262 Z", fill=col)
        L.circle(818, 212, 12, fill=col)
        L.poly([(808, 206), (796, 196), (810, 200)], fill=col)
        L.poly([(828, 206), (840, 196), (826, 200)], fill=col)
        L.line(838, 260, 862, 188, "#0a101c", sw=3.4)
        L.poly([(862, 188), (870, 194), (858, 198)], fill="#8f9cb4", opacity=0.85)
        L.poly([(838, 260), (840, 262), (864, 190), (862, 188)], fill="#3a4a68", opacity=0.9)
        L.ellipse(814, 212, 2.6, 1.7, fill="#ff9a3a")
    S.draw(imp, "imp")

    # ---- foreground grasses, reeds & rocks along the ground -------------------------
    def fg_grass(L):
        rnd = random.Random(77)
        xs = [30, 70, 120, 260, 350, 390, 470, 510, 590, 680, 760, 840, 880, 920, 1100, 1140, 1190, 1240]
        for x in xs:
            gy = ground_y(x) + 6
            for _ in range(rnd.randint(4, 7)):
                bx = x + rnd.uniform(-16, 16)
                hh = rnd.uniform(14, 38)
                bend = rnd.uniform(-0.5, 0.5) * hh
                d = f"M {bx - 2:.1f} {gy:.1f} Q {bx + bend * 0.3:.1f} {gy - hh * 0.6:.1f} {bx + bend:.1f} {gy - hh:.1f} Q {bx + bend * 0.3 + 3:.1f} {gy - hh * 0.5:.1f} {bx + 3:.1f} {gy:.1f} Z"
                L.path(d, fill=rnd.choice(["#060b15", "#0a1322", "#0d1828"]))
    S.draw(fg_grass, "fg_grass")

    # flying birds / bats silhouettes in strip
    def bats(L):
        for (x, y, s) in [(520, 96, 9), (552, 80, 7), (588, 104, 6), (760, 70, 8), (800, 92, 6), (1110, 70, 7)]:
            L.path(f"M {x - s} {y - s * 0.2} Q {x - s * 0.5} {y - s * 0.9} {x} {y} Q {x + s * 0.5} {y - s * 0.9} {x + s} {y - s * 0.2} Q {x + s * 0.5} {y - s * 0.1} {x} {y + s * 0.35} Q {x - s * 0.5} {y - s * 0.1} {x - s} {y - s * 0.2} Z", fill="#0a101c", opacity=0.8)
    S.draw(bats, "bats")

    # glowing embers / gold motes drifting above the strip
    def motes(L):
        rnd = random.Random(88)
        for _ in range(70):
            x = rnd.uniform(0, W)
            y = rnd.uniform(20, 250)
            r = rnd.uniform(0.8, 2.8)
            col = rnd.choice(["#ffd27a", "#ff9a52", "#ffe8b0", "#e85a3a"])
            op = rnd.uniform(0.3, 0.9)
            L.circle(x, y, r * 2.8, fill=col, opacity=op * 0.18)
            L.circle(x, y, r, fill=col, opacity=op)
    S.draw(motes, "motes", blur=0.4, mode="over")

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    mk.save_rgba(S.base, OUT)
    return OUT


if __name__ == "__main__":
    p = title_silhouette()
    print("wrote", os.path.relpath(p, ROOT))
