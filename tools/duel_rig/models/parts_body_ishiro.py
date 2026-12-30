"""Ishiro's travelling clothes. Pattern stations in millimetres, positive depth forward."""
import numpy as np
from parts_props import other_hand
from parts import TAG, sheet, grid_tris, outward, corner_normals, unit, field_mesh, box, closed_fist, common


def panel(F, name, region, mat, rows, centre, edges='', thickness=6, side=''):
    # The binding occupies the last course of the cloth on both faces.
    # Preserve shared normals and coincident seam vertices across material cuts.
    g = np.array(rows) / 1000
    p, n = sheet(g, thickness / 1000, center=np.array(centre)/1000, crease=65)
    h, w = np.array(g.shape[:2])-1
    i, j = np.indices((h, w))
    trim = ((i == h-1) & ('b' in edges) | (i == 0) & ('t' in edges) |
            (j == 0) & ('l' in edges) | ((j == 0) | (j == w-1)) & ('s' in edges))
    mask = np.r_[np.tile(trim.ravel(), 4), np.full(len(p)-4*h*w, bool(edges))]
    for m, keep in [(mat, ~mask), ('Trim', mask)]:
        if not keep.any():
            continue
        opts = {}
        if region.startswith('dyn:coat'):
            x,y,z = np.moveaxis(p[keep],-1,0)
            share = np.clip((.531-y)/.105,0,1)
            # Ease the outer corners toward the hanging side panel.
            if region[-1] in '0235':
                share *= 1-.55*np.clip((abs(x)-.181)/.033,0,1)
            opts['share'] = share
        F.add(name, region, m, p[keep], n[keep], side=side, **opts)


def tube(F, name, region, mat, rows, side='', borders=()):
    g = np.array(rows)/1000
    p = outward(grid_tris(g, wrap_u=True), g.mean((0,1)))
    n = corner_normals(p, 60)
    band = np.tile(np.repeat(np.isin(np.arange(len(g)-1), borders), g.shape[1]), 2)
    for m, keep in [(mat, ~band), ('Trim', band)]:
        if keep.any():
            F.add(name, region, m, p[keep], n[keep], side=side)


def ring(a, x, y, z, rx, rz):
    return np.stack([x+rx*np.sin(a), y+0*a, z+rz*np.cos(a)], -1)


def coat(F):
    # Back pleats start under the yoke, pinch at the belt and open at the hem.
    rows = []
    for y, width, front, back, gap, fold in [
            (739,74,70,73,48,0), (715,104,89,100,51,1),
            (665,117,107,115,63,2), (617,119,108,119,68,4),
            (570,117,103,117,69,4), (536,126,106,123,70,6),
            (472,139,119,123,70,5), (405,158,128,135,77,7),
            (333,178,135,152,84,10), (254,199,139,165,92,13),
            (207,208,143,167,98,15), (176,216,145,171,101,16)]:
        t = (739-y)/563
        edge = np.arcsin(gap/width)
        a = np.r_[edge, np.linspace(edge+(14+19*t*t)/width, np.pi, 25)]
        a = np.r_[a, 2*np.pi-a[-2::-1]]
        c, s = np.cos(a), np.sin(a)
        ripple = fold*(.52*np.cos(8*a+.65*t)-.32*np.cos(12*a-1.5*t)+.18*np.sin(5*a))
        ripple *= .65-.35*c
        for angle in (2.32, 3.03, 3.89):
            ripple -= fold*(1.43-1.2*t**4)*np.exp(-((a-angle-.18*(1-t))/.12)**2)
        ripple += 6*np.exp(-((y-600+35*np.cos(3*a))/25)**2) * np.minimum(c,0)**2
        k = (abs(c)**2.45+abs(s)**2.45)**(-1/2.45)
        # A soft diagonal tension fold below the armhole on each side.
        ripple += 8*np.exp(-((y-555-80*c)/27)**2)*s**2
        ripple -= 6*np.exp(-((y-506-100*c)/39)**2)*s**2
        ripple += 8*t*t*np.sin(9*a+2*t)*s**4
        drop = np.zeros_like(c) if y == 536 else t**3*(12*c+3*np.sin(4*a+.3)-13*s**4)
        rows.append(np.stack([(width*k+ripple)*s, y-drop, (np.where(c>0,front,back)*k+ripple)*c], -1))
    # A continuous back, two fronts and overlapping side gores.
    # Fan out the gores across the vents while keeping the tops on the hips.
    g = np.array(rows)
    panel(F,'overcoat','torso','Coat',g[:6],(0,600,0),'s',7)
    h = g[5:]
    panel(F,'overcoat','dyn:coat0','Coat',h[:,12:39],(0,350,0),'b',7)
    for s,front,flank in [(1,3,4),(-1,2,1)]:
        half = h[:,::s]
        panel(F,'overcoat',f'dyn:coat{front}','Coat',half[:,:10],(0,350,0),'lb',7)
        gore = half[:,5:17].copy()
        v = np.clip((536-gore[:,:,1])/330,0,1)
        gore[:,:,0] += s*(5+20*np.linspace(-1,1,12)**2)*v
        gore[:,:,2] += np.linspace(28,-42,12)*v
        gore[:,:,1] += (9+8*np.sin(np.linspace(0,2*np.pi,12)))*v**3
        panel(F,'overcoat',f'dyn:coat{flank}','Coat',gore,(0,350,0),'b',7)

    # Two lower fronts of the kimono separate below the knot.
    for sign in [-1,1]:
        rows = []
        for y,w,d in [(538,103,90),(485,115,106),(444,123,110),(410,131,127),(330,148,144),
                      (256,164,153),(225,169,157),(202,174,160)]:
            v = (538-y)/336
            a = np.r_[0, np.linspace(18/w,.615,7)]
            rows.append(np.stack([sign*(9*v*v+w*np.sin(a)), y+12*v*np.sin(a)**2,
                                  d*np.cos(a)**1.22-28*v*np.exp(-(a/.42)**2)],-1))
        panel(F,'tunic',f'dyn:coat{3 if sign>0 else 2}','Under', rows,(0,360,0),'bs' if sign<0 else 'b',5)


def bodice(F):
    a = np.arange(24)*np.pi/12
    levels = [(460,103,85),(520,100,87),(565,98,106),(602,103,116),
              (640,111,115),(674,110,107),(713,95,81),(745,70,65),(766,53,53)]
    tube(F,'wrap','torso','Under',[ring(a,0,y,0,w,d) for y,w,d in levels])
    # Cut the crossing bands in surface coordinates on the barrel of the chest.
    for sign,low in [(-1,685),(1,563)]:
        rows = []
        for y in np.linspace(754,low,10):
            w,d = [np.interp(y,*zip(*[(r[0],r[k]) for r in levels])) for k in (1,2)]
            x = 41-(754-y)*.77
            u = np.linspace(max(x-32,-.94*w), min(x+33,.94*w),6)
            offset = (19 if sign>0 else 12) * np.clip((y-low)/35,0,1) - 5
            rows.append(np.stack([sign*u, y+u*0, d*np.sqrt(1-(u/w)**2)+offset],-1))
        panel(F,'crossing','torso','Under',rows,(0,650,0),'l' if sign>0 else 's',5)
    tube(F,'obi','torso','Sash',[ring(a,0,y+4*np.sin(2*a+y*.025),13,w,d+3)
        for y,w,d in [(491,99,86),(495,108,98),(507,110,101),(526,109,99),
                      (531,104,96),(535,110,101),(553,108,102),(562,103,98),(565,99,87)]])
    for s in [-1,1]:
        rows = []
        for v in np.linspace(0,1,8):
            u = np.linspace(-1,1,7)
            rows.append(np.stack([s*(14+19*v)+u*(15+11*v),
                517-183*v+10*u*s*v**3+6*s*v,132+62*v+21*np.sin(v*np.pi)+3*s-10*u*u+3*np.sin(v*4+u)],-1))
        panel(F,'ties','dyn:sash0','Sash',rows,(0,410,0),'',14)
    def knot(p):
        x,y,z = np.moveaxis(p-[.004,.518,.130],-1,0)
        q = np.stack([.93*x-.37*y,.37*x+.93*y,z+.36*y],-1)
        return box(q,(0,0,0),(.029,.026,.022),.007)+.003*np.exp(-((q[...,0]-.004)/.004)**2)
    F.add('knot','torso','Sash',*field_mesh(knot,(-.04,.47,.09),(.05,.57,.17),.003,300))


def mantle(F):
    rows = []
    a = np.radians(np.linspace(130,230,17))
    for y,w,d in [(721,62,75),(700,92,97),(683,108,112),(642,121,127),(623,125,133)]:
        rows.append(ring(a,0,y+6*np.sin(a)**2,0,w,d))
    panel(F,'yoke','chest','Coat',rows,(0,650,0),'b',8)
    for s in [-1,1]:
        rows = []
        # A single bound hood over each deltoid. The pauldron
        # carries the whole rim and clasp together over the rotating sleeve.
        for t,w,d in [(0,78,63),(.15,108,89),(.32,134,101),(.55,164,110),
                      (.82,191,112),(1,204,119)]:
            a = np.radians(np.r_[44-22*t, np.linspace(55-25*t,129,17),141])
            c = np.cos(a)
            x = s*w*np.sin(a)
            y = 762-123*t**1.6-42*c*c*(1-t)+t*(17*c+2*np.cos(6*a+.4))
            rows.append(np.stack([x,y,-11+d*c-28*np.maximum(-c,0)],-1))
        panel(F,'mantle','pauldron','Coat',rows,(0,635,-13),'sb',9,side=TAG[s])
        p = (.65*rows[-2][1]+.35*rows[-1][1])/1000 + [.003*s,.002,.004]
        normal = unit(np.array([.34*s,.55,.82]))
        F.add('stud','pauldron','Gold',*field_mesh(lambda q: np.linalg.norm(q-p-.003*normal,axis=-1)-.013,
             p-.02,p+.02,.002,128),side=TAG[s])
    a = np.radians(np.linspace(33,327,31))
    rows = [ring(a,0,y-19*np.cos(a)-15*np.cos(a)**2,-6,w,d) for y,w,d in
            [(778,81,73),(769,85,81),(740,74,68),(714,78,81)]]
    panel(F,'collar','chest','Coat',rows,(0,726,0),'ts',8)


def arm(F,s):
    side = TAG[s]
    el,wr,axis = F.forearm_frame(s)[:3]
    sh = F.j('uarm_'+side)
    a = np.arange(24)*np.pi/12
    # Rings normal to the arm. Hang more material below and behind the elbow.
    def course(t,r,sag=0,fold=0):
        p = el+t*(el-sh if t<0 else wr-el)
        d = unit((el-sh)*(1-np.clip(t+.5,0,1))+axis*.14*np.clip(t+.5,0,1))
        u = unit(np.cross(d,[0,0,1]))*s
        v = np.cross(u,d)*s
        b = np.cos(a)[:,None]*u+np.sin(a)[:,None]*v
        return p*1000+np.array([-s*10,0,0])*np.clip(-2*t-.6,0,1)+sag*(u-.21*v)+b*(r+fold*np.sin(5*a+2*t)[:,None])
    tube(F,'sleeve','sleeve','Coat',[course(*r) for r in [
        (-1.24,0),(-1.14,22),(-.94,31),(-.72,33),(-.54,41,1,2),(-.44,46,0,2),
        (-.20,56,3,4),(-.11,59,4,3),(-.06,57,4,3),(0,61,6,3),(.19,70,9,2),(.35,76,12,1),
        (.37,73,12),(.37,68,12),(.19,62,9),(.16,40,6)]],side,[10,11,12,13])
    tube(F,'cuff','farm','Under',[course(*r) for r in [
        (0,43),(.27,48,4),(.42,50,5),(.55,54,5),(.58,52,5),(.58,47,5),(.51,36,2),
        (.56,34),(.65,28),(.77,18)]],side)

    def grip(radius):
        # Keep the finger span within the guard. Carve the grip channel
        # through the palm in the actual katana or scabbard frame.
        along, down = F.bones["weapon"][1][:,1:].T
        frame = np.stack([-s*np.cross(along, down), along, down], 1)
        scale = np.array([1.15, .91, 1.16])
        wrist = unit((-axis @ frame) / scale) * .051

        def hand(p):
            q = (p-wr) @ frame
            d, shade = closed_fist(q/scale, wrist, radius/1.15)
            bore = np.hypot(q[...,0], q[...,2]*(.70 if s>0 else 1))
            return common(d, .0115-bore, .002), shade

        p,n = field_mesh(lambda p: hand(p)[0],wr-.095,wr+.095,.0021,1660)
        tint = 1-hand(p)[1][...,None]*np.array([.20,.38,.48])
        F.add('fist','hand','Skin',p,n,np.full((*p.shape[:2],2),.004),tint,side=side,ao=.9)

    if s == 1:
        scabbard = F.table["weapon_l"]
        with other_hand(F,s,scabbard["way"],scabbard["edge"]):
            grip(.017)
    else:
        grip(.015)


def leg(F,s):
    side = TAG[s]
    a = np.arange(18)*np.pi/9
    rows = []
    for y,r,depth in [(354,30,32),(335,37,38),(310,38,35),
                      (279,40,39),(233,44,46),(192,55,60),(164,66,73),
                      (151,64,70),(143,57,63),(136,47,52),(125,42,47)]:
        x,z = [np.interp(y,[105,298,512],c) for c in ([121,92,71],[-18,15,-8])]
        rows.append(ring(a,s*x,y+4*np.sin(a*3+y/40),z,r,depth))
    tube(F,'trouser','leg','Under',rows,side)
    rows = [ring(a,s*(121-.14*(y-105)),y+7*np.cos(a+.7),-18+(.15*(y-105)),w,d) for y,w,d in [
        (157,48,49),(149,57,61),(139,57,62),(112,49,54),(101,50,57),
        (97,55,60),(92,54,59),(87,51,55),(54,52,57)]]
    tube(F,'shaft','boot','Boot',rows,side)
    # Broad toe, narrow heel, bevelled welt.
    a = np.arange(24)*np.pi/12
    def last(y,x,z,d):
        c = np.cos(a)
        q = ring(a,0,y,z+17,x*(1+.09*c)*(1+.15*c*c),d*np.maximum(abs(c),1e-6)**-.18)
        angle = s*np.radians(16)
        ca,sa = np.cos(angle),np.sin(angle)
        return q @ np.array([[ca,0,-sa],[0,1,0],[sa,0,ca]]) + [121*s,0,-18]
    tube(F,'shoe','foot','Boot',[last(*r) for r in [
        (23,71,11,106),(39,74,11,107),(58,72,10,105),(76,66,8,97),
        (85,59,3,86),(92,51,-10,67),(100,45,-17,51),(108,20,-18,26),(109,0,-18,0)]],side)
    tube(F,'sole','foot','Sole',[last(y,78*k,11,114*k) for y,k in
        [(0,0),(0,.95),(3,1),(30,1),(35,.98),(35,0)]],side)


def dress(F):
    bodice(F)
    coat(F)
    mantle(F)
    for s in (-1,1):
        arm(F,s)
        leg(F,s)
