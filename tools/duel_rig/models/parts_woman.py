"""The head of a grown woman, turned from two outlines, so that it can follow a drawn face closely. For Fighter.head():

    H = F.head(scale=0.80, **lady(outline=OUTLINE))
    drawn_face(H, "lyra_face.png", "faces_lyra.png", marks=(215, 335, 449), outline=OUTLINE)     # face_drawn.py

outline: (height, half width) of the face as seen from the front, measured in the drawing (pupils at 0.879, chin at 0.773; see
README, "Faces after a drawing"). profile: (height, distance forward) of the middle line without the nose. Everything else has
a size of its own: nose=dict(y=, z=, tip=, wing_x=), lips, socket, ear, neck. Older and leaner: an outline that falls in below
the cheekbones, socket 1.5, soft 0.5. Same space as HUMAN in parts_head.py.
"""
from parts_head import human_ear
from surfaces import *  # noqa: F401,F403

OUTLINE = ((0.7735, 0.0080), (0.7800, 0.0265), (0.7900, 0.0405), (0.8000, 0.0495), (0.8100, 0.0555), (0.8200, 0.0600), (0.8300, 0.0635), (0.8450, 0.0680), (0.8700, 0.0715), (0.8900, 0.0720), (0.9200, 0.0710), (0.9500, 0.0670))
PROFILE = ((0.7700, 0.040), (0.7760, 0.064), (0.7830, 0.0750), (0.7920, 0.0790), (0.8020, 0.0790), (0.8110, 0.0830), (0.8200, 0.0845), (0.8320, 0.0845), (0.8500, 0.0865), (0.8650, 0.0862), (0.8800, 0.0845), (0.9000, 0.0880), (0.9200, 0.0875), (0.9450, 0.0810), (0.9700, 0.0650))
LADY = {"width": 0.80, "socket": 1.0, "lips": 1.0, "ear": 0.95, "ear_low": 0.010, "ear_turn": 24, "ear_from": 0.078, "soft": 0.75, "tip": 1.12, "under": 0.80,
        "nose": {"y": 0.8420, "z": 0.0985, "tip": 0.0050, "bridge": 0.0034, "wing": 0.0042, "wing_x": 0.0085}, "neck": (0.043, 0.0375)}


def lady(outline=OUTLINE, profile=PROFILE, **changes):
    """Arguments for Fighter.head(). soft: how much the light sees a head without nose, lips and eye sockets (0..1);
    under: how fast the jaw rises from the chin to the ear."""
    a = {**LADY, **changes, "nose": {**LADY["nose"], **changes.get("nose", {})}}
    nose, W = a["nose"], a["width"]
    yo, wo = np.array(sorted(outline), float).T
    yp, zp = np.array(sorted(profile), float).T
    # The mesh rounds the tip of the chin off by a few millimetres; give them back.
    yo, yp = (np.where(y < 0.80, 0.80 - (0.80 - y) * a["tip"], y) for y in (yo, yp))
    # Smooth curves through the points, ready for np.interp.
    yy = np.linspace(yo[0] - 0.004, 1.02, 260)

    def line(y, v, end):
        y, v = np.concatenate([[y[0] - 0.02], y, [1.02]]), np.concatenate([[v[0] * 0.3], v, [end]])
        t = np.interp(yy, y, v)
        for _ in range(3):  # round off the corners at the points
            t = np.convolve(np.pad(t, 4, mode="edge"), np.ones(9) / 9, mode="valid")
        return t

    wide, deep_ = line(yo, wo, 0.045), line(yp, zp, 0.045)
    Z0 = -0.008

    def loft(p, w):
        """The mask of the face: at every height an oval of the drawn width and depth. Further back it hangs higher, which makes the jaw."""
        y = p[..., 1] - a["under"] * np.logaddexp(0, (0.040 - p[..., 2]) / 0.012) * 0.012 * smoothstep(0.872, 0.805, p[..., 1])
        x, z = np.abs(p[..., 0]), p[..., 2] - Z0
        rx, rz = np.interp(y, yy, w), np.interp(y, yy, deep_) - Z0
        rz = np.where(z < 0, 0.075, np.maximum(rz, 0.006))
        n = 2.25
        k = ((x / np.maximum(rx, 0.002)) ** n + (np.abs(z) / rz) ** n) ** (1 / n)
        d = (k - 1) * np.minimum(rx, rz) * 0.9
        return np.maximum(d, np.maximum((yy[0] - y) * 0.8, (p[..., 1] - 0.965) * 0.8))

    def skull(p):
        return ball(p, (0, 0.913, -0.020), (0.0935 * W, 0.100, 0.104))

    def calm(q, w=None):
        p = mirror(q)
        r0, r1 = a["neck"]
        d = join(skull(p), loft(p, wide if w is None else w), 0.034)
        return join(d, chain(p, [v3(0, 0.690, -0.026), v3(0, 0.800, -0.018)], [r0, r1]), 0.012)

    # The seen outline is what counts: widen or narrow the rows until the head shows the drawn width from the front.
    rows = np.linspace(yo[0] + 0.003, 0.900, 24)
    xs, zs = np.linspace(0, 0.095, 96), np.linspace(-0.03, 0.095, 40)
    G = np.stack(np.meshgrid(rows, xs, zs, indexing="ij"), -1)[..., [1, 0, 2]]
    want = np.interp(rows, yy, wide)
    rate = np.ones(len(rows))
    for _ in range(6):
        w = wide * np.interp(yy, rows, rate)
        d = loft(G, w).min(-1)
        seen = np.array([np.interp(0.0, r, xs) if r[0] < 0 else 0.002 for r in np.maximum.accumulate(d, 1)])
        rate = np.clip(rate * want / np.maximum(seen, 0.004), 0.90, 1.30)
        rate = np.convolve(np.pad(rate, 2, mode="edge"), np.array([1, 2, 3, 2, 1]) / 9, mode="valid")
    wide = wide * np.interp(yy, rows, rate)

    def f(q):
        p = mirror(q)
        d = calm(q)
        d = carve(d, ball(p, (0.038, 0.8800, 0.1130), (0.029, 0.0130, 0.0265 + 0.003 * a["socket"])), 0.014)
        y, z = nose["y"], nose["z"]
        d = join(d, chain(p, [v3(0, 0.893, 0.0840), v3(0, (0.893 + y) / 2, (0.0840 + z) / 2 - 0.0012), v3(0, y, z - nose["tip"] * 0.3)], [nose["bridge"], nose["bridge"], nose["tip"]], 0.004), 0.013)
        d = join(d, ball(p, (nose["wing_x"], y - 0.0040, z - 0.0125), (nose["wing"], nose["wing"] * 0.9, nose["wing"] * 1.4)), 0.007)
        k = a["lips"]
        d = join(d, chain(p, [v3(0, 0.8185, 0.0835), v3(0.014, 0.8165, 0.0790)], [0.0030 * k, 0.0014 * k]), 0.007)
        d = join(d, chain(p, [v3(0, 0.8090, 0.0820), v3(0.012, 0.8105, 0.0785)], [0.0036 * k, 0.0018 * k]), 0.007)
        if a["ear"]:
            d = join(d, human_ear(p + v3(0, a["ear_low"], 0), a["ear"], W, a["ear_turn"])[0], 0.006)
        return d
    return {"field": f, "shape": {"width": W, "ear": a["ear"], "ear_low": a["ear_low"], "ear_turn": a["ear_turn"], "ear_from": a["ear_from"], "long": 0.0}, "soft": (calm, a["soft"])}
