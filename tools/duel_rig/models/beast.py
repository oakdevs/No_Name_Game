"""Building blocks for the animals of the mounted fighters (horse.py, wyvern.py).

An animal is made like a fighter (parts.Fighter: plates, straps, gems, cloth), with three differences:

  * its skeleton is a list of joints of its own (JOINTS in the model script): name, parent, place. Every bone rests without
    rotation. Joints ending in "_l" get a mirror image "_r". src/ui/duel/duel_mount.gd finds them by name.
  * its body is one field put together from limbs. A limb knows its shape and its bones, so the same description gives
    the surface and the bone weights: where two limbs melt together, their bones share the skin.
  * whatever lies on the body (tack, armour) asks the body where its surface is (`on`) and how it moves (`skin`), so it never
    floats and never comes through.

The picture of an animal holds four faces side by side like that of a fighter, and a row of plain colours (SWATCHES) at its
upper edge: coat, hooves, leather and so on share one material.
"""
import json

from parts import *  # noqa: F401,F403
from parts import HERE, Fighter

SWATCHES = 10  # plain colours in a row at the upper edge of the picture
SWATCH = 1 / 12  # height of that row


def mirrored(joints):
    """[(name, parent, place)] with the right side added."""
    out = []
    for name, parent, at_ in joints:
        out.append((name, parent, v3(*at_)))
        if name.rstrip("0123456789").rstrip("_").endswith("_l"):
            swap = lambda n: n if n is None else n.replace("_l", "_r") if n.rstrip("0123456789").rstrip("_").endswith("_l") else n
            out.append((swap(name), swap(parent), v3(*at_) * [-1, 1, 1]))
    order, names = [], set()
    while len(order) < len(out):  # parents first
        for j in out:
            if j[0] not in names and (j[1] is None or j[1] in names):
                order.append(j)
                names.add(j[0])
    return order


class Limb:
    """A part of the body: its field and the bones that carry it.

    bones: names from the root of the limb outwards; every joint bends the skin softly over `half` metres on both sides.
    side: "l" for limbs that exist twice; the field is then given for the left one only.
    """

    def __init__(self, name, field, bones, half=0.035, side=None, blend=0.03, lead=None):
        self.name, self.field, self.bones, self.side, self.blend, self.lead = name, field, bones, side, blend, lead
        self.half = half if np.ndim(half) else [half] * (len(bones) - 1)


class Beast(Fighter):
    def __init__(self, key, joints, palette, seed=5):
        self.key, self.table = key, {}
        self.M = Model()
        self.joints = mirrored(joints)
        self.names = [j[0] for j in self.joints]
        self.bones = {n: (p, np.eye(3)) for n, _, p in self.joints}
        self.rng = np.random.default_rng(seed)
        self.limbs = []
        for name, m in palette.items():
            m = dict(m)
            self.M.material(name, m.pop("color"), m.pop("metallic"), m.pop("roughness"), **m)
        self.only = tuple(q for q in os.environ.get("PARTS", "").split(",") if q)
        self.rule = None

    # ------------------------------------------------------------ body

    def limb(self, *a, **k):
        self.limbs.append(Limb(*a, **k))
        return self.limbs[-1]

    def _of(self, limb, p, s):
        """Field of a limb on side s (1 left, -1 right)."""
        return limb.field(p if s > 0 else p * [-1, 1, 1])

    def field(self, *names):
        """The body as one field, or only the named limbs."""
        limbs = [q for q in self.limbs if not names or q.name in names]

        def f(p):
            d = None
            m = mirror(p)
            for q in limbs:
                e = q.field(m if q.side else p)
                d = e if d is None else join(d, e, q.blend)
            return d
        return f

    def along(self, bones, p, half):
        """Weights (points, bones) along a chain: each joint hands the skin over softly."""
        J = [self.j(b) for b in bones]
        n = len(J)
        f = np.ones((len(p), n + 1))
        f[:, n] = 0
        for i in range(1, n):
            a = J[i - 1]
            c = J[i + 1] if i + 1 < n else J[i] + (J[i] - a)
            way = unit(unit(J[i] - a) + unit(c - J[i]))
            f[:, i] = np.minimum(f[:, i - 1], smoothstep(-half[i - 1], half[i - 1], (p - J[i]) @ way))
        return f[:, :-1] - f[:, 1:]

    def skin(self, p, names=None, soft=0.022):
        """Bone weights (points, all bones) of the body at p."""
        p = np.asarray(p, float).reshape(-1, 3)
        dist, put = [], []
        for q in self.limbs:
            if names and q.name not in names:
                continue
            for s in (1, -1) if q.side else (0,):
                e = self._of(q, p, s or 1)
                if q.side:
                    e = e + 0.6 * np.maximum(0, -p[:, 0] * s)  # the other side's leg has no say
                bones = [b if s >= 0 else b.replace("_l", "_r") for b in q.bones]
                w = q.lead(p) if q.lead else self.along(bones, p, q.half)
                dist.append(e)
                put.append((bones, w))
        D_ = np.stack(dist, 1)
        D_ = np.exp(-(D_ - D_.min(1, keepdims=True)) / soft)
        D_ /= D_.sum(1, keepdims=True)
        out = np.zeros((len(p), len(self.names)))
        for k, (bones, w) in enumerate(put):
            for i, b in enumerate(bones):
                out[:, self.names.index(b)] += D_[:, k] * w[:, i]
        return out

    def stiff(self, bone):
        """Rule for parts that belong to one bone: bone(...)-> weights."""
        def rule(p):
            out = np.zeros((len(p), len(self.names)))
            out[:, self.names.index(bone)] = 1
            return out
        return rule

    def chained(self, bones, half=None):
        """Rule for something that hangs along a chain of bones: linear between the joints."""
        J = np.array([self.j(b) for b in bones])

        def rule(p):
            a, e = J[:-1], J[1:] - J[:-1]
            t = np.clip(((p[:, None] - a) * e).sum(-1) / np.maximum((e * e).sum(-1), 1e-12), 0, 1)
            d = np.linalg.norm(p[:, None] - a - t[..., None] * e, axis=-1)
            i = d.argmin(1)
            f = t[np.arange(len(p)), i]
            out = np.zeros((len(p), len(self.names)))
            ix = np.array([self.names.index(b) for b in bones])
            out[np.arange(len(p)), ix[i]] += 1 - f
            out[np.arange(len(p)), ix[i + 1]] += f
            return out
        return rule

    def on(self, f, start, way, off=0.0):
        """Points `off` above the surface of the field f, where rays leave it, and the normals."""
        p, n = reach(f, start, way)
        return p + n * (np.asarray(off, float)[..., None] if np.ndim(off) else off), n

    def swatch(self, i, shape):
        """Picture coordinates of the i-th plain colour."""
        return np.full(tuple(shape) + (2,), [(i + 0.5) / SWATCHES, SWATCH * 0.5])

    def add(self, name, region, mat, P, N, uv=None, col=None, rule=None, plain=None, side=None, share=None, **k):
        """region: a bone's name for stiff parts, "skin" for what moves with the body. rule: weight function of its own, else
        that of the group being built (`with_rule`). plain: number of a plain colour in the picture."""
        if self.only and not name.startswith(self.only):
            return
        if plain is not None:
            uv = self.swatch(plain, np.shape(P)[:2])
        k.setdefault("ao", 0.85)
        part = self.M.add(name, region, mat, P, N, uv, col, **k)
        rule = rule or self.rule
        spots, inv = np.unique(np.round(part["P"].reshape(-1, 3).astype(float), 5), axis=0, return_inverse=True)
        w = (rule or (self.skin if region == "skin" else self.stiff(region)))(spots)
        top = np.argsort(-w, 1)[:, :4]
        q = np.take_along_axis(w, top, 1)
        q = np.where(q < 0.004, 0, q)
        q /= q.sum(1, keepdims=True)
        part["J"], part["W"] = top[inv.ravel()].astype(np.uint8), q[inv.ravel()].astype(np.float32)

    def save(self, path=None):
        path = path or sys.argv[sys.argv.index("--") + 1]
        arrays, meta = {}, []
        for i, p in enumerate(self.M.parts):
            for tag in "PNJW":
                arrays[f"{tag}{i}"] = p[tag]
            for tag, key in (("U", "uv"), ("C", "col")):
                if p[key] is not None:
                    arrays[f"{tag}{i}"] = p[key]
            meta.append({"name": p["name"], "mat": p["mat"], **p["extra"]})
        info = {"parts": meta, "guides": {}, "materials": self.M.materials, "joints": [(n, q, p.tolist()) for n, q, p in self.joints]}
        arrays["meta"] = np.frombuffer(json.dumps(info).encode(), np.uint8)
        np.savez_compressed(path, **arrays)
        groups = {}
        for p in self.M.parts:
            groups[p["name"]] = groups.get(p["name"], 0) + len(p["P"])
        print("BEAST", path, sum(groups.values()), "triangles", dict(sorted(groups.items(), key=lambda q: -q[1])))

    # ------------------------------------------------------------ pieces shared by all animals

    def strap(self, name, path, normals, w=0.022, h=0.006, mat="Coat", plain=2, closed=False, crease=42, **k):
        P, N = sweep(path, bar(w, h, 0.3, 0.9), normals, closed=closed, crease=crease)
        self.add(name, k.pop("region", "skin"), mat, P, N, plain=plain, **k)

    def buckle(self, name, c, n, way, w=0.020, h=0.017, r=0.0042, pin=True, mat="Gold", **k):
        """Square ring with a pin on a strap that runs along `way`."""
        c, n = np.asarray(c, float), unit(n)
        x = unit(np.asarray(way, float) - n * (np.asarray(way, float) @ n))
        y = np.cross(n, x)
        q = r * 1.6
        ring = [c + x * (sx * (w - q) + q * math.cos(g)) + y * (sy * (h - q) + q * math.sin(g)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)) for g in [math.atan2(sy, sx) + k_ for k_ in (-0.6, 0.6)]]
        region = k.pop("region", "skin")
        self.add(name, region, mat, *sweep(np.array(ring), round_profile(6) * r * [1.0, 0.8], n, closed=True, crease=60), **k)
        if pin:
            self.add(name, region, mat, *sweep(np.array([c - x * w, c + x * w * 0.2 + n * r * 0.6, c + x * w]), half_round(r * 1.5, r, 4), n), **k)

    def ring(self, name, c, n, R, r=0.0045, mat="Gold", count=12, **k):
        n = unit(n)
        x = unit(np.cross(n, v3(0, 1, 0) if abs(n[1]) < 0.9 else v3(1, 0, 0)))
        y = np.cross(n, x)
        a = np.linspace(0, 2 * np.pi, count, endpoint=False)[:, None]
        self.add(name, k.pop("region", "skin"), mat, *sweep(np.asarray(c, float) + (x * np.cos(a) + y * np.sin(a)) * R, round_profile(5) * r, n, closed=True, crease=80), **k)

    def sun(self, name, place, r, mat="Gold", rays=8, core=0.46, height=0.006, **k):
        """Raised sun. place(xy) -> (points, normals) on the surface that carries it."""
        region = k.pop("region", "skin")
        soup = []
        for i in range(rays):
            a = 2 * np.pi * i / rays
            d, s = np.array([math.sin(a), math.cos(a)]), np.array([math.cos(a), -math.sin(a)])
            long = r * (1.0 if i % 2 == 0 else 0.80)
            q = np.array([d * core * 0.8 * r + s * r * 0.165, d * long, d * core * 0.8 * r - s * r * 0.165, d * core * 0.8 * r])
            p, n = place(q)
            p = p + n * np.array([-0.001, 0.0005, -0.001, height])[:, None]
            soup += [[p[0], p[1], p[3]], [p[3], p[1], p[2]]]
        c, n = place(np.zeros((1, 2)))
        P = np.array(soup)
        P = facing(P, np.broadcast_to(n[0], P.shape))
        self.add(name, region, mat, P, corner_normals(P, 12), **k)
        self.add(name, region, mat, *dome(c[0] - n[0] * 0.001, n[0], r * core, height * 1.7, 16, 3), **k)


def paint_swatches(img, colors, fields=1):
    """Fills the row of plain colours into every field of a picture (numpy, h x w x 3, 0..255)."""
    h, w = img.shape[:2]
    one = w // fields
    for f in range(fields):
        for i in range(SWATCHES):
            c = colors[i] if i < len(colors) else colors[0]
            img[:int(h * SWATCH), f * one + i * one // SWATCHES:f * one + (i + 1) * one // SWATCHES] = [int(c.lstrip("#")[q:q + 2], 16) for q in (0, 2, 4)]
    return img


def swatch_picture(path, colors):
    """A small picture of plain colours side by side, for riders whose cloth, leather and enamel share one material."""
    from PIL import Image
    img = Image.new("RGB", (16 * len(colors), 16))
    for i, c in enumerate(colors):
        img.paste(c, (16 * i, 0, 16 * i + 16, 16))
    img.save(path)


class Rider(Fighter):
    """Fighter with few materials: `tints` {name: colour} are used like materials but share one picture."""

    def __init__(self, key, table, palette, tints, seed=5):
        self.tints = list(tints)
        swatch_picture(os.path.join(HERE, f"{key}_colors.png"), list(tints.values()))
        super().__init__(key, table, {**palette, "Matte": painted(f"{key}_colors.png", 0.74, 0.10)}, seed)

    def add(self, name, region, mat, P, N, uv=None, col=None, **k):
        if mat in self.tints:
            uv = np.full(np.shape(P)[:2] + (2,), [(self.tints.index(mat) + 0.5) / len(self.tints), 0.5])
            mat = "Matte"
        super().add(name, region, mat, P, N, uv, col, **k)

    sun = Beast.sun
