"""Split leather jerkin, folded shoulder cloth and limbs of the small archer."""
import numpy as np
from parts import TAG
from kit import chain, ball, join, sheet

from surfaces import closed_fist
from kit import field_mesh, unit, v3, corner_normals, dome, grid_tris


def rings(F, name, region, mat, grid, side=None, shade=1, crease=62):
    p = grid_tris(np.array(grid), region != "farm", wrap_u=True)
    F.add(name, region, mat, p, corner_normals(p, crease), col=shade,
          **({'side': side} if side else {}))


def coat(F):
    # The front slit separates the leaves where the legs pull apart.
    for s in (1,-1):
        t = TAG[s]
        a = np.radians([0, 3, 6, 10, 16, 23, 32, 41, 49, 54, 60, 68, 78, 90, 102, 112, 120, 126, 131, 139, 148, 157, 164, 170, 176, 180])
        def surface(v, a, lift=0):
            phi = a + (.012 + .101*v**2)*np.maximum(0,1-a/1.4)
            hem = np.interp(a, np.radians([0,10,23,41,60,78,90,112,139,157,180]), [.359,.365,.378,.395,.408,.41,.404,.407,.404,.398,.395])
            x = .096 + .084*v - .020*v*v
            d = .091 + .052*v - .017*v*v
            r = lift + .002*v*np.cos(6*phi)
            y = .505 + (hem-.505)*v
            # A hollow just under the clasp lets the leather fold inward.
            tuck = .014*np.clip((y-.36)/.075,0,1)*np.clip((.505-y)/.05,0,1)
            return np.stack((s*(x+r)*np.sin(phi), y,
                             (d+r-0.027*v**3*np.cos(phi)**8)*np.cos(phi)-tuck*np.maximum(np.cos(phi),0)+.004-.009*v),-1)
        # Cut the facing and red piping from the same sheet as the coat.
        # The panel now shares every moving edge with the leather beneath.
        rows = np.array([0,.12,.25,.38,.5,.62,.72,.78,.84,.89,1])
        grid=[]
        for v in rows:
            bump=np.interp(a,np.radians([41,49,54,126,131,139]),[0,.009,.016,.016,.009,0])
            grid.append(surface(v,a,bump*np.interp(v,[0,.12,.72,.84],[0,1,1,0])))
        P,N=sheet(grid,.006,crease=62,center=(0,.43,0))
        # sheet reverses one half to wind both outer faces outwards.
        labels=np.zeros((len(rows)-1,len(a)-1),int)
        labels[:,0]=labels[-1,:]=1
        labels[:8,8:18]=2
        labels[:5,9:17]=1
        if abs(P[0,0,2]-grid[0][0,2])>.01:
            labels=labels[:,::-1]
        face=np.zeros(len(P),int)
        face[:2*labels.size]=np.tile(labels.ravel(),2)
        for k,(name,mat) in enumerate([('tails','Vest'),('facing','Boot'),('hip_patch','Cloth')]):
            F.add(name,'leg',mat,P[face==k],N[face==k],side=t)


def shawl(F):
    a=np.arange(56)*np.pi/28
    u,c=np.sin(a),np.cos(a)
    fabric=[]
    # A diagonal cut around the deltoid, descending to a point at centre back.
    rear=np.maximum(-c,0)
    vee=np.maximum(0,1-np.arccos(-c)/1.22)
    for w,d,y,f in [(77,68,761,0),(124,92,742,.15),(159,111,731,.32),
                    (181,116,716,.50),(195,118,696,.68),(205,120,677,.84),
                    (210,122,657,.98),(210,122,653,1),(207,118,651,1),
                    (200,110,656,.97),(186,102,683,.68),(126,79,720,.15)]:
        h=y-f*(12*u*u-48*c*u*u-38*np.maximum(c,0)**3+112*vee**1.18+8*rear)
        fold=np.sin(np.pi*f)*np.cos(6*a)*5
        fabric.append(np.stack(((w+fold+12*f+18*f*rear)*np.sign(u)*abs(u)**.72,h,
                                (d+fold-7*np.maximum(c,0)**3)*np.sign(c)*abs(c)**.91-10),1)*.001)
    rings(F,'mantle','capelet','Cloth',fabric,crease=65)
    rings(F,'hem','capelet','Cloth',[g+[0,.0004,0]+.0015*np.stack((u,u*0,c),1)
                                       for g in fabric[6:9]],shade=1.32)
    # Bias-cut scarf. Rounded lips turn in toward a shaded valley.
    a=np.arange(48)*np.pi/24
    u,c=np.sin(a),np.cos(a)
    grid=[]
    # Width, depth and crest height, then the front and rear falls.
    for w,d,y,front,back,tilt in [
            (57,55,747,18,17,0),(73,72,794,37,24,4),
            (89,84,804,40,25,6),(104,97,801,43,33,7),
            (114,105,788,48,43,8),(117,110,775,56,51,9),
            (111,103,763,55,57,9),
            (132,122,775,62,65,-6),(146,133,771,66,74,-7),
            (159,142,760,68,77,-7),(158,141,748,69,83,-7),
            (143,123,740,69,86,-7),
            (164,140,748,74,93,6),(177,147,743,77,97,7),
            (185,156,732,79,103,8),(188,156,723,80,108,8),
            (185,149,718,79,110,8),(168,131,716,69,98,7),
            (94,76,705,40,55,0)]:
        drop=front*np.maximum(c,0)**1.55+back*np.maximum(0,1-np.arccos(-c)/1.58)**1.16
        grid.append(np.stack((w*u,y-drop+5*u*u-10*(w/185)**2*u**8+tilt*u*c*2,
                              d*c-10+16*np.maximum(-c,0)**3-12*np.maximum(c,0)**4),1)*.001)
    rings(F,'scarf','capelet','Cloth',grid,crease=47)


def bow_hand(F):
    # In grip coordinates the second axis runs along the bow. Keep the
    # curved passage open through both the heel of the palm and the thumb.
    el, wr, fa = F.forearm_frame(1)[:3]
    frame = F.bones['weapon'][1].copy()
    frame[:, 0] *= -1
    wrist = unit((-fa @ frame) * [.60, .45, 1]) * .052
    scale = 1.21

    def hand(p):
        q = (p - wr) @ frame
        field, crease = closed_fist(q / scale, wrist, .018 / scale)
        x, y, z = np.moveaxis(q, -1, 0)
        z = z + np.interp(abs(y), [0, .05, .098], [0, .004, .022])
        return np.maximum(field * scale, .0176 - np.hypot(x,z)), crease

    p, n = field_mesh(lambda q: hand(q)[0], wr-.103, wr+.103, .00245, 2240)
    color = 1 - hand(p)[1][...,None] * [.26,.24,.36]
    F.add('fist','hand','Skin',p,n,np.full((*p.shape[:2],2),.004),color,side='l',ao=.8)


def free_hand(F):
    # Bent fingers have different lengths and a little daylight at the tips.
    # Distances below are millimetres from the wrist, positive x into the palm.
    wr = F.j('hand_r')
    def hand(p):
        q = (p-wr)*1000
        d = chain(q, [(29,47,-12),(1,-1,0),(-15,-44,9)], [26,32,28], 7)
        d = join(d,ball(q,(-16,-45,9),(31,43,51)),13)
        thumb = chain(q,[(0,-21,21),(21,-39,53),(37,-65,86),(37,-90,95)],
                      [23,20,17,14],8)
        d = join(d,thumb,13)
        digits = []
        for z,tip,r,lean,spread in [(45,-150,13,0,21),(21,-176,14,6,11),(-4,-164,13,13,2),(-27,-137,12,21,-9)]:
            path = [(-24,-47,z),(-37,-81,z+spread*.45),(-39+lean*.45,tip+32,z+spread),
                    (-26+lean,tip+10,z+spread+3),(-10+lean,tip,z+spread+6)]
            digits.append(chain(q,path,[r*1.23,r*1.08,r,r*.94,r*.91],5))
        for finger in digits:
            d = join(d,finger,4)
        return d*.001
    p,n=field_mesh(hand,wr+[-.069,-.202,-.068],wr+[.068,.081,.119],.0022,2740)
    F.add('open_hand','hand','Skin',p,n,np.full((*p.shape[:2],2),.004),side='r',ao=.8)


def arms(F):
    for s in (1,-1):
        t=TAG[s]
        el,wr,fa,o,side=F.forearm_frame(s)
        # The sleeve hangs behind the shoulder pivot under the short mantle.
        shoulder=F.j('uarm_'+t) + v3(0,.002,-.028)
        axis=unit(el-shoulder)
        across=unit(np.cross(axis,[0,0,1]))
        along=np.cross(across,axis)
        a=np.arange(20)*np.pi/10
        rays=across*np.cos(a[:,None])+along*np.sin(a[:,None])
        g=[]
        for f,r,bias in [(-.15,9,0),(0,22,0),(.24,27,0),(.49,35,3),
                         (.58,42,8),(.66,49,11),(.73,44,6),(.77,42,3),
                         (.82,48,-3),(.89,51,-6),(.97,47,-5),(1.06,43,0),(1.16,30,0)]:
            ripple=np.sin(a+.45)[:,None]*bias
            g.append(shoulder+(el-shoulder)*f+.001*(rays*r+axis*ripple))
        rings(F,'sleeve','sleeve','Sleeve',g,t)
        a=np.arange(16)*np.pi/8
        radial=np.cos(a[:,None])*o+np.sin(a[:,None])*side
        end=.126 if s==1 else .104
        for name,mat,profile in [
            ('bracer','Vest',[(.015,.050),(.042,.051),(end-.012,.042),(end,.041)]),
            ('turnback','Boot',[(.007,.044),(.004,.058),(.008,.062),(.011,.063),(.038,.059),(.043,.056),(.041,.046)]),
            ('lip','Boot',[(end-.019,.040),(end-.018,.046),(end-.014,.048),(end,.046),(end+.003,.042),(end,.022)])]:
            rings(F,name,'farm',mat,[el+fa*y+radial*r for y,r in profile],t)
        for ang in (-105,-52,1,54,107):
            d=o*np.cos(np.radians(ang))+side*np.sin(np.radians(ang))
            F.add('stud','farm','Steel',*dome(el+fa*(end-.033)+d*.045,d,.009,.007,8,3),side=t)
        if s==1:
            bow_hand(F)
        else:
            free_hand(F)


def legs(F):
    for s in (1,-1):
        t=TAG[s]
        a=np.arange(20)*np.pi/10
        u,c=np.sin(a),np.cos(a)
        # Tilt successive creases in opposite directions at the bent knee.
        def loft(name,region,mat,rows,shade=1,power=1):
            grid=[]
            for y,x,z,w,d,tilt in rows:
                grid.append(np.stack((s*x+w*np.sign(u)*abs(u)**power,
                                      y+tilt*(s*u-.55*c),z+d*np.sign(c)*abs(c)**power),1)*.001)
            if region == 'foot':
                # Fan the forefoot out about the heel, including the entire welt.
                angle = np.radians(16)*s
                for row in grid:
                    dx = (row[:,0] - s*.108)*1.085
                    dz = (row[:,2] + .021)*.969
                    row[:,0] = s*.108 + dx*np.cos(angle) + dz*np.sin(angle)
                    row[:,2] = -.021 + dz*np.cos(angle) - dx*np.sin(angle)
            rings(F,name,region,mat,grid,t,shade)
            return grid
        loft('breeches','leg','Trousers',[
            (465,53,-6,37,33,0),(418,62,-1,42,32,0),(392,68,7,50,40,0),
            (368,74,14,57,50,0),(343,79,17,64,59,1),(322,83,20,64,62,6),
            (305,86,23,62,60,13),(296,88,24,53,54,17),
            (290,90,24,62,62,16),(282,92,23,65,64,11),
            (275,93,21,63,61,6),(265,94,18,54,54,-1),
            (260,95,16,49,49,-5),(252,96,13,56,57,-9),
            (244,97,11,56,57,-6),(233,98,7,50,51,0),(201,100,-2,48,50,0)])
        # Round the socket into the instep. The upper stays on the shin.
        loft('shaft','shin','Vest',[(199,100,-4,54,58,0),(149,105,-13,54,56,0),
            (125,107,-16,52,54,0),(105,108,-18,53,54,0),(88,108,-18,54,54,0),
            (68,108,-18,49,49,0),(51,108,-18,38,38,0),(39,108,-18,18,18,0)])
        seam=[]
        for h,w,d in [(119,50,50),(117,56,57),(112,57,58),(108,56,57),(107,49,49)]:
            seam.append(np.stack((108*s+w*u,h-21*abs(u)**3+7*np.maximum(c,0)**3,-17+d*c),1)*.001)
        rings(F,'ankle_seam','shin','Boot',seam,t)
        cuff=loft('cuff','shin','Boot',[(220,98,6,48,53,0),(232,98,6,57,61,2),
            (232,98,6,66,69,3),(227,98,6,69,72,3),(202,101,0,71,76,4),
            (169,104,-7,77,85,5),(162,104,-7,78,86,4),(158,104,-7,74,82,4),(165,104,-7,55,62,2)])
        n=unit(v3(.47*s,0,.88))
        F.add('boot_stud','shin','Steel',*dome(cuff[4][2*s],n,.012,.009,10,3),side=t)
        loft('vamp','foot','Boot',[(123,108,-17,16,18,0),(115,108,-12,37,40,0),(105,108,2,49,62,0),
             (96,108,16,55,82,0),(87,108,24,61,96,0),(72,108,28,68,105,0),(51,108,29,75,109,0),
             (28,108,31,77,103,0)],power=.74)
        loft('welt','foot','Boot',[(39,108,28,0,0,0),(38,108,28,78,112,0),
             (34,108,28,81,114,0),(20,108,28,81,114,0),(17,108,28,78,112,0),
             (17,108,28,0,0,0)],.68,.68)
        for z,d,w in [(68,74,79),(-53,31,69)]:
            loft('sole','foot','Boot',[(19,108,z,w-1,d-1,0),(4,108,z,w,d,0),
                 (0,108,z,w-2,d-2,0),(0,108,z,0,0,0)],.64,.53)
