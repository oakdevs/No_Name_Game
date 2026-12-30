"""Fitted bodices. Keep the slim trunk's waist, back and shoulder joints intact."""
import numpy as np
from parts import Trunk, TAG, grid_tris, smoothstep, sweep, half_round, unit, v3


class Fitted(Trunk):
    def __init__(self, trunk, height, projection, span):
        super().__init__(trunk.L, trunk.power, trunk.z)
        self.height, self.projection, self.span = height, projection, span

    def at(self, y, a):
        p = super().at(y, a)
        x, h, z = np.moveaxis(p, -1, 0)
        # Graduated shaping at the front only. The centre seam eases out
        # into a single plane of fabric above the sash.
        t = (h - self.height) / self.span
        v = np.clip(1 - t*t, 0, 1)**1.65 * smoothstep(0, .042, z)
        u = np.abs(x) / self.span
        roll = np.exp(-((u-.59)/.68)**2)
        seam = np.exp(-(u/.125)**2) * smoothstep(-.45, .12, t)
        z += v * self.projection * (.43 + .76*roll - .23*seam)
        x *= 1 + .065*v
        return p


def bodice(F, fabric, bottom, top, cut, height, projection, span, binding, width,
           lace=False, rows=10, name="bodice"):
    """Use a single boundary ring for the fabric, skin and raised binding."""
    F.T = T = Fitted(F.T, height, projection, span)
    front = np.array([0, 3, 6, 10, 15, 21, 28, 36, 45, 55, 66, 78, 90, 105, 120, 140, 160])
    degrees = np.r_[-180, -front[:0:-1], front]
    a = np.radians(degrees)
    line = np.interp(abs(degrees), *np.asarray(cut).T)
    # All rows run from bottom to top. Winding is shared at the seam.
    for label, mat, low, high, count in ((name, fabric, bottom, line, rows),
                                         ("decollete", "Skin", line, top, 9)):
        y = np.linspace(low + a*0, high + a*0, count)
        g, n = T.on(y, a)
        p, normals = (grid_tris(u, wrap_u=True) for u in (g, n))
        if mat == "Skin":
            x, h, z = np.moveaxis(p, -1, 0)
            shade = np.exp(-(x/.0055)**2 - ((h-height-.006)/.024)**2)*smoothstep(.04,.065,z)
            tint = 1 - shade[...,None] * np.array([.26,.52,.48])
            F.add(label, "torso", mat, p, normals, np.full(p.shape[:2]+(2,), .004), col=tint, ao=.55)
        else:
            F.add(label, "torso", mat, p, normals)
    edge, n = T.on(line, a, .0006)
    F.add("binding", "torso", binding, *sweep(edge,half_round(width,.0034,4),n,closed=True))
    if lace:
        # Scallops on the black lace rise above the finer gold cord.
        a = np.radians(np.linspace(-80,80,49))
        h = np.interp(np.abs(np.degrees(a)), *np.asarray(cut).T)
        y = h + .005 + .005*np.sin(np.linspace(0,16*np.pi,49))**2
        g, n = T.on(np.stack([h,y]), a, .002)
        F.add("scallops","torso","Lace", grid_tris(g),grid_tris(n))
        F.add("piping","torso","Gold",*sweep(g[0]+.001*n[0],half_round(.003,.0018,3),n[0]))


def drop_sleeve(F, s, material, trim, distance, radius):
    """Join the upper sleeve to a bound cuff below the shoulder."""
    tag = TAG[s]
    sh, el = F.j("uarm_"+tag), F.j("farm_"+tag)
    axis = unit(el-sh)
    u = unit(np.cross(axis, v3(0,0,1)))
    v = np.cross(axis,u)
    a = np.arange(16)[:,None]*np.pi/8
    n = np.cos(a)*u + np.sin(a)*v
    for part in F.M.parts:
        if part["name"] != "sleeve" or part["mat"] != material or part["extra"].get("side") != tag:
            continue
        keep = (part["P"].mean(1)-sh)@axis > distance+.009
        for key in ("P","N","uv","col","share"):
            if part[key] is not None:
                part[key] = part[key][keep]
    c = sh + axis*distance
    F.tube("gather", "sleeve", material, [c + axis*d + n*r*radius for d,r in
        ((-.004,.64),(.001,1.05),(.017,1.09),(.040,1.00),(.058,.89))],side=tag)
    F.add("arm_trim","sleeve",trim,*sweep(c+.002*axis+radius*1.05*n,half_round(.011,.0035,4),n,closed=True),side=tag)
