"""Seren. Survey in a 770 square, measured from the left-facing portrait."""
import numpy as np
from PIL import Image
from face_drawn import pick
from kit import spline, grid_tris, corner_normals, unit
from parts_profile import Profile, HERE


def head(F, H):
    scale = H.s * .103 / 137
    ratio = 137 / 128
    reg = [(0, 0), (770, 430)]
    p = Profile(F.M, 'seren', (199,394,ratio), (326,265), H.place((0,.879,-.002)),
                scale, (248,197,179), (187,175,217), (reg,reg))
    side = Image.open(HERE/'drawn/profile_seren.png').convert('RGB').resize((770,770),Image.Resampling.LANCZOS)
    p.side = side
    p.face([
        (162,41,226,226,232,252,285,364),
        (203,90,171,171,179,208,289,417),
        (250,106,146,146,159,198,286,438),
        (279,108,143,143,157,201,286,440),
        (294,108,144,145,161,208,286,434),
        (304,108,146,158,181,232,286,428),
        (316,108,150,168,186,234,285,420),
        (326,108,153,170,187,235,284,411),
        (335,107,152,167,186,233,284,404),
        (345,106,148,156,176,226,283,396),
        (356,105,140,153,167,213,281,381),
        (365,104,130,151,165,211,279,366),
        (371,102,127,150,164,210,276,355),
        (376,101,129,149,163,209,274,347),
        (382,99,136,149,163,208,270,340),
        (389,96,146,150,162,207,265,332),
        (396,92,147,150,161,205,260,322),
        (403,88,145,148,160,203,254,310),
        (407,85,147,150,162,203,250,304),
        (412,81,154,155,165,203,244,296),
        (418,75,151,154,164,201,239,286),
        (423,69,153,155,164,199,234,276),
        (431,59,160,160,167,197,226,261),
        (441,46,160,160,166,191,218,246),
        (451,32,161,161,166,185,207,230),
        (458,20,165,165,169,181,195,209),
        (462,9,171,171,173,178,185,192),
        (463,1,176,176,177,178,179,180)],
        [(350,0),(354,70),(369,95),(377,96),(398,90),(425,84),(449,73),(473,58),(497,35),(522,0)],
        (381,11,6,5),[(302,16),(332,10),(370,10),(382,12),(395,19)],(411,27,1))
    # Reproject the neutral liner through the socket. Preserve the moving lids
    # in the other tiles and favour front paint near the pupil.
    face = F.M.parts[-1]
    xyz = (face['P']-p.origin)/[scale,-scale,-scale]+[0,326,265]
    yy,xx = np.mgrid[:560,:384]
    sy = 326+(yy-360)*ratio
    sx = np.abs(xx-192)*ratio
    d = np.zeros_like(sy)
    # Include the temple station past the wing tip. Ending at the lash
    # would smear its last colour across the outside of the lid.
    for y0 in np.unique(xyz[:,:,1]):
        sel = (np.abs(xyz[:,:,1]-y0)<.001)&(xyz[:,:,0]>=0)&(xyz[:,:,2]<286)
        knots = xyz[sel]
        depths = [np.min(knots[knots[:,0]==x,2]) for x in np.unique(knots[:,0])]
        line = np.interp(sx[0],np.unique(knots[:,0]),depths)
        if y0 > xyz[:,:,1].min():
            mask = (sy[:,0]>=prev)&(sy[:,0]<y0)
            d[mask] = last+(line-last)*(sy[mask]-prev)/(y0-prev)
        last,prev = line,y0
    eye = np.clip((sx-31)/12,0,1)*np.clip((103-sx)/5,0,1)*np.clip((28-abs(sy-318))/6,0,1)
    lip = np.clip((19-abs(sy-411))/9,0,1)*np.clip((42-sx)/12,0,1)
    mix = (eye*(.12+.88*np.clip((sx-57)/17,0,1))+lip*.26*np.clip((195-d)/14,0,1))[...,None]
    neutral = np.array(p.atlas[0])[:560,:384]
    p.atlas[0].paste(Image.fromarray(np.uint8(neutral*(1-mix)+pick(np.asarray(side,float),sy,np.minimum(d,246))*mix)))
    p.neck(.032,.032,-.028,.835,.957)
    ear = np.array(side.crop((280,310,365,405)))
    ear[ear[:,:,0] < ear[:,:,2]+14] = (222,157,138)
    for a in p.atlas:
        a.paste(Image.fromarray(ear),(500,755))
    for s in (-1,1):
        p.volume('ear',[(y,x*s-w,x*s+w,d,e) for y,x,w,d,e in [
            (319,114,3,327,340),(323,115,11,313,348),(334,116,16,301,355),
            (347,115,18,296,358),(361,114,17,294,355),(378,110,15,294,342),
            (392,104,12,296,324),(397,99,6,303,316)]],12,mode='ear')
    p.finish()

    # Isolated crown, fringe and longitudinal lock charts.
    tex = Image.new('RGB',(1024,1024),(170,155,202))
    a = np.array(side)
    r,g,b = a.astype(float).transpose(2,0,1)
    valid = (b>g+12)&(b>r+6)&(r>62)
    base = np.clip(223-(np.arange(770)-160)*.46,98,217)
    pigment = np.where(valid[...,None],a,base[:,None,None]+[0,-12,25])
    tex.paste(Image.fromarray(np.uint8(pigment[:460,:480])))
    front = np.array(p.sheet.crop((72,190,326,355)))
    front[front[:,:,0]>front[:,:,2]] = (188,175,210)
    tex.paste(Image.fromarray(front),(510,0))
    v,u = np.mgrid[:512,:248]
    u,v = (u-124)/118,v/512
    for i in range(4):
        q = u+.05*np.sin(v*10+i)*(1-u*u)
        value = (221-100*u*u+18*np.exp(-((q+.24)/.32)**2)
                 +8*np.sin(19*q+i)+3*np.cos(q*39)+2*np.sin(q*78)
                 -18*np.exp(-((q-.53)/.061)**2)
                 +14*np.cos(v*15+i)-25*np.exp(-(v/.14)**2))
        tex.paste(Image.fromarray(np.uint8(np.clip(value[:,:,None]+[0,-12,23],0,255))),(i*256,512))
    tex.save(F.picture('seren_hair.png'))

    # The lower crown cups the nape, receding behind the ears.
    def hair(name, G, uv, flip=True, wrap=False, tint=1, chain=None):
        P = grid_tris(p.world(G),flip,wrap)
        share = None
        if chain:
            share = np.clip(((1.035 if chain=='tail0' else .905)-P[...,1])/(.19 if chain=='tail0' else .085),0,1)
        F.M.add(name,'dyn:'+chain if chain else 'head','Hair',P,corner_normals(P,115),
                grid_tris(uv,flip,wrap)/1024,np.full_like(P,tint),share=share,ao=.24)

    rows = [(121,0,316,316),(126,42,268,362),(141,82,227,394),(166,112,192,424),
            (204,130,162,447),(244,137,147,460),(275,137,151,464),
            (299,134,228,464),(329,124,289,459),(361,105,327,448),
            (394,82,319,422),(420,56,323,389),(449,0,336,336)]
    y,w,d,e = np.array(rows,float).T[:,:,None]
    angle = np.arange(28)*np.pi/14
    G = np.stack((w*np.sin(angle),y+0*angle,(e+d)/2-(e-d)/2*np.cos(angle)),-1)
    hair('crown',G,G[:,:,[2,1]],wrap=True)
    # Fringe edge with two narrow partings. Roll its lower lip back under the hair.
    x = np.array([-108,-96,-83,-77,-73,-70,-56,-46,-43,-40,-30,-16,0,17,33,41,44,48,60,73,76,79,90,100,108])
    f = x/108
    edge = 284-9*f*f-np.where(abs(x)==44,34,np.where(abs(x)==43,34,np.where(abs(x)==76,17,0)))
    bang = []
    for y,d,w,fac in [(119,312,.04,0),(128,252,.49,0),(151,191,.78,0),(189,151,.91,0),
                      (230,131,.96,.1),(254,125,1,.45),(271,127,1,.8),(284,133,1,1),(281,158,.96,1)]:
        bang.append(np.stack((x*w*(1-.09*f*f),y+15*f*f*(1-fac)+(edge-284)*fac+0*f,d+89*w*f*f+.8*np.cos(x*.16)),-1))
    G=np.array(bang)
    uv=np.stack((637+G[:,:,0]/ratio,np.clip(224+(G[:,:,1]-119)*.76,224,350)-190),-1)
    hair('bangs',G,uv)

    # Each path carries two radii. Use a fixed lateral direction for the
    # waves turning in profile and a depth direction for those seen from behind.
    def lock(path, steps, strip=0, tint=1, chain=None, s=1, axis=(1,0,0), n=8):
        if chain == 'tail0':
            steps = round(steps*1.02)
            n = 6 if n==8 else 8
        t = np.linspace(0,1,steps)
        q = spline(np.array(path,float),t)
        q[:,0] *= s
        # Draw the sides of the fall inward as the central wave takes over.
        if chain == 'tail0' and not axis[2]:
            k = np.clip((q[:,1]-235)/320,0,1)
            q[:,0] *= 1-.2*k
            # Keep the inner waves clear of the cape and quiver.
            inner = np.clip(588-q[:,2],0,142)
            q[:,2] += 14*k + inner*np.interp(q[:,1],[315,515,600,720],[0,.71,.65,.78])
            q[:,3] *= 1+.09*k
        if chain == 'tail0':
            y = q[:,1].copy()
            q[:,1] += np.interp(y,[260,460,600,764],[0,24,83,140])
            q[:,2] += np.interp(y,[130,245,350,478,560,680,764],[0,-35,-10,6,12,27,58])
            if axis[2]:
                q[:,0] *= 1.26
                q[:,2] += 15*np.clip((y-150)/200,0,1)
                q[:,3:] *= np.interp(y,[90,160,450,690],[.52,1,1.19,1.2])[:,None]
        c = p.world(q[:,:3])
        tangent = unit(np.gradient(c,axis=0))
        normal = unit(np.cross(tangent,axis))
        across = np.cross(normal,tangent)
        a = np.arange(n)*2*np.pi/n
        offsets = (np.maximum(.25,q[:,3,None,None])*across[:,None]*np.cos(a)[:,None]
                   + np.maximum(.25,q[:,4,None,None])*normal[:,None]*np.sin(a)[:,None])
        G = q[:,None,:3]+offsets*[1,-1,-1]
        # Turn the strand highlights with the locks on the outer rear quarters.
        phase = 0
        if chain == 'tail0' and not axis[2]:
            phase = s*.83*np.clip((q[:,2,None]-525)/88,0,1)
        uv = np.stack(np.broadcast_arrays(124+256*strip+117*np.sin(a+phase),519+t[:,None]*497),-1)
        hair('wave',G,uv,False,True,tint,chain)

    for s in (-1,1):
        chain = 'hair3' if s>0 else 'hair4'
        lock([(17,153,274,5,4),(62,182,262,14,14),(107,235,259,23,24),
              (112,305,287,22,30),(108,374,282,21,26),(133,435,268,18,18),
              (147,479,246,19,18),(150,509,200,20,18),(154,545,115,21,19),
              (151,604,85,20,17),(128,668,84,16,14),(114,718,106,9,8),(134,752,90,.4,.4)],
             27,1,1.22,chain,s,n=7)
        lock([(15,148,270,5,5),(55,175,246,13,12),(96,216,241,22,24),
              (115,273,276,23,25),(121,333,280,22,21),(109,371,254,14,13),
              (76,393,222,.3,.3)],18,0,1.18,None,s)
        lock([(49,160,232,5,4),(101,210,248,10,9),(130,275,276,10,8),
              (164,336,288,7,6),(183,383,289,6,5),(179,417,280,4,4),
              (152,436,266,.25,.25)],17,2,1,None,s,n=6)
        # Swept ridge from the temples into the knot.
        lock([(95,211,250,8,7),(126,264,304,16,15),(119,300,362,14,19),
              (101,283,412,14,16),(81,225,432,13,17),(45,170,413,5,7)],
             18,3,.97,None,s)
    # Gathered band. Axis points diagonally up and back.
    axis=unit([0,.68,-.73])
    u=np.array([1,0,0])
    v=np.cross(axis,u)
    a=np.arange(18)*np.pi/9
    ring=u*np.cos(a[:,None])+v*np.sin(a[:,None])
    C=p.world((0,168,411))
    G=np.array([C+scale*(axis*z+ring*r) for z,r in
                [(-22,0),(-22,59),(-16,66),(-10,70),(7,70),(15,65),(18,0)]])
    P=grid_tris(G,False,True)
    F.M.add('tie','head','Dark',P,corner_normals(P,85),ao=.35)
    def tail(path,steps,i,tint=1,**kw):
        lock(path,steps,i,tint,'tail0',**kw)
    tail([(0,141,449,35,43),(0,122,503,77,48),(0,164,549,109,70),
          (0,267,534,114,65),(0,359,540,113,70),(0,471,527,104,74),
          (0,544,532,85,63),(0,632,516,56,46),(0,680,562,1,1)],24,3,.66,n=12)
    tail([(-31,139,426,12,11),(-40,72,430,17,13),(-23,31,465,15,9),
          (13,22,510,11,6),(43,41,541,7,5),(59,95,558,.3,.3)],17,1,1.05)
    for s in (-1,1):
        tail([(24,145,439,20,19),(58,97,478,40,40),(91,130,548,45,44),
              (110,179,581,45,43),(132,250,597,37,36),(112,332,628,30,36),
              (78,395,622,24,23),(61,437,589,15,16),(54,470,552,.4,.4)],25,0,.95,s=s)
        tail([(30,150,438,21,18),(88,158,474,45,40),(111,209,534,45,42),
              (113,295,553,43,46),(112,367,580,41,44),(100,442,631,38,39),
              (88,508,635,33,35),(67,562,604,26,26),(50,600,554,.4,.4)],26,2,.73,s=s)
        tail([(23,157,439,14,16),(64,204,473,37,30),(85,288,490,45,44),
              (105,357,467,40,42),(108,450,464,42,42),(97,516,485,37,35),
              (95,583,500,35,35),(75,636,475,28,27),(50,686,451,19,18),
              (19,720,471,7,7),(7,731,489,.3,.3)],29,3,.78,s=s)
        tail([(31,151,435,17,17),(89,185,482,33,29),(118,255,517,38,32),
              (126,353,532,38,38),(136,417,573,42,40),(128,476,627,40,43),
              (112,540,635,34,32),(76,583,600,.4,.4)],24,1,1.14,s=s)
        tail([(32,158,439,16,17),(82,221,477,26,23),(116,309,480,30,30),
              (136,399,494,38,36),(118,466,526,40,40),(106,530,591,38,36),
              (87,606,587,35,32),(71,657,543,21,19),(53,698,544,12,11),
              (43,713,600,9,8),(25,688,636,.3,.3)],30,0,1.13,s=s)
    # Braided curves across the broad rear of the fall.
    tail([(0,146,439,26,28),(-21,111,501,53,42),(-12,145,569,72,51),
          (-16,220,605,76,52),(27,303,615,76,52),(43,380,607,74,46),
          (28,457,585,65,46),(-22,514,595,64,44),(-36,574,583,50,42),
          (-37,642,543,31,26),(-11,696,515,15,13),(29,726,496,.3,.3)],34,2,.82,axis=(0,0,1))
    tail([(0,134,448,20,20),(37,125,512,51,44),(51,159,554,53,40),
          (61,220,584,58,41),(4,301,577,62,38),(-42,354,587,68,44),
          (-44,412,610,69,48),(-10,476,625,71,48),(32,544,610,61,45),
          (39,613,559,44,34),(8,674,529,37,35),(-4,730,565,24,19),
          (17,756,546,11,9),(43,764,524,.3,.3)],38,1,.86,axis=(0,0,1))
