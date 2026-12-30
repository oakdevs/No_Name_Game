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
        (275,108,143,148,170,216,286,440),
        (288,108,144,154,180,224,286,434),
        (300,108,145,157,182,229,286,430),
        (311,108,148,160,184,232,285,424),
        (320,108,151,165,186,234,285,416),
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
        (381,11,6,3),[(302,16),(332,5),(370,10),(382,12),(395,19)],(411,27,1))
    # Round the return from the lips to the cheek, preserving the centre profile.
    face = F.M.parts[-1]
    xyz = (face['P']-p.origin)/[scale,-scale,-scale]+[0,326,265]
    x,y,z = xyz.transpose(2,0,1)
    z += 4*np.exp(-((y-409)/24)**2)*(1-np.exp(-(x/21)**2))*np.exp(-(x/54)**4)*np.clip((230-z)/40,0,1)
    # Ease the shared muzzle recess off the cheek beyond the smile.
    z -= 8*np.exp(-((y-411)/15)**2)*np.clip((abs(x)-17)/22,0,1)*np.clip((80-abs(x))/26,0,1)*np.clip((239-z)/34,0,1)
    face['P'][:] = p.world(xyz)
    face['N'][:] = corner_normals(face['P'],100)
    # Compensate for the shadow under the fringe at the eye plane.
    face['col'] *= (1+.36*np.exp(-((y-325)/15)**4)*np.clip((abs(x)-19)/10,0,1)*np.clip((95-abs(x))/11,0,1)*(z<248))[...,None]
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
    mix = (eye*(.05+.95*np.clip((sx-57)/17,0,1))+lip*.85*np.clip((sx-12)/15,0,1)*np.clip((195-d)/14,0,1))[...,None]
    neutral = np.array(p.atlas[0])[:560,:384]
    p.atlas[0].paste(Image.fromarray(np.uint8(neutral*(1-mix)+pick(np.asarray(side,float),sy,np.minimum(d,246))*mix)))
    for tile,atlas in enumerate(p.atlas):
        pixels = np.array(atlas)[:560,:384].astype(float)
        if tile == 1:
            # Lift the inner brow away from the moving lid.
            offset = 7*np.clip((347-.71*sx-sy)/11,0,1)*np.clip((62-sx)/36,0,1)
            pixels = pick(pixels,yy+offset,xx)
        if tile == 0:
            offset = 2.7*np.clip((sx-14)/16,0,1)*np.clip((46-sx)/10,0,1)*np.clip((15-abs(sy-409))/8,0,1)
            pixels = pick(pixels,yy+offset,xx)
        eyes = (sy>300)&(sy<342)&(sx>22)&(sx<90)
        white = np.clip((pixels[:,:,1]-145)/58,0,1)*np.clip((pixels[:,:,2]-pixels[:,:,0]+6)/12,0,1)
        pixels[eyes] += (white[...,None]*43)[eyes]
        atlas.paste(Image.fromarray(np.uint8(np.clip(pixels,0,255))))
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
    # The drawing has skin between painted partings. Carry the last
    # uninterrupted row through those slits. Mesh edges form the gaps.
    fade = np.linspace(0,1,len(front)-107)[:,None,None]
    front[107:] = np.clip(front[106:107].astype(float)-fade*16,0,255)
    tex.paste(Image.fromarray(front),(510,0))
    v,u = np.mgrid[:512,:248]
    u,v = (u-124)/118,v/512
    for i in range(4):
        q = u+.05*np.sin(v*10+i)*(1-u*u)
        value = (217-92*u*u+18*np.exp(-((q+.24)/.32)**2)
                 +5*np.sin(19*q+i)+3*np.cos(q*39)+2*np.sin(q*78)
                 -8*np.exp(-((q-.53)/.061)**2)
                 +14*np.cos(v*15+i)-25*np.exp(-(v/.14)**2))
        tex.paste(Image.fromarray(np.uint8(np.clip(value[:,:,None]+[2,-17,37],0,255))),(i*256,512))
    # Velvet tie with a narrow reflected light along the rolled edge.
    h,k = np.mgrid[:112,:256]
    shade = 24+128*np.exp(-((h-59)/17)**2)*np.exp(-((k-124)/55)**2)+13*np.exp(-((h-25)/6)**2)
    tex.paste(Image.fromarray(np.uint8(shade[...,None]*[.95,.88,1.24])),(600,300))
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
            (204,130,162,447),(244,137,158,460),(275,137,167,464),
            (299,134,228,464),(329,124,289,459),(361,105,327,448),
            (394,82,319,422),(420,56,323,389),(449,0,336,336)]
    y,w,d,e = np.array(rows,float).T[:,:,None]
    angle = np.arange(24)*np.pi/12
    G = np.stack((w*np.sin(angle),y+0*angle,(e+d)/2-(e-d)/2*np.cos(angle)),-1)
    hair('crown',G,G[:,:,[2,1]],wrap=True)
    # Fringe edge with narrow partings. Roll its lower lip back under the hair.
    x = np.array([-108,-96,-83,-77,-73,-70,-56,-46,-43,-40,-30,-16,0,17,33,41,44,48,60,73,76,79,90,100,108])
    f = x/108
    edge = 283-13*f*f+5*f**6-np.where(np.isin(abs(x),[43,44]),23,np.where(abs(x)==76,12,0))
    bang = []
    for y,d,w,fac in [(121,312,.04,0),(131,249,.49,0),(149,202,.72,0),(167,175,.82,0),
                      (186,155,.9,0),(206,141,.94,0),
                      (227,131,.97,0),(251,126,1,.37),(268,126,1,.64),(281,129,1,.84),(289,133,1,1),(293,139,1,1),(274,185,.83,1)]:
        bend=f*f
        bang.append(np.stack((x*w*(1-.08*bend),y+11*bend*(1-fac)+(edge-293)*fac,d+83*w*bend+.25*np.cos(x*.16)),-1))
    G=np.array(bang)
    uv=np.stack((637+G[:,:,0]*.77/ratio,np.clip(224+(G[:,:,1]-119)*.76,224,342)-190),-1)
    hair('bangs',G,uv)

    # Each path carries two radii. Use a fixed lateral direction for the
    # waves turning in profile and a depth direction for those seen from behind.
    def lock(path, steps, strip=0, tint=1, chain=None, s=1, axis=(1,0,0), n=8):
        t = np.linspace(0,1,steps)
        q = spline(np.array(path,float),t)
        q[:,0] *= s
        if axis[2]:
            # On rear sweeps the fixed axis measures depth, not width.
            q[:,3:5] = q[:,[4,3]]
        c = p.world(q[:,:3])
        tangent = unit(np.gradient(c,axis=0))
        normal = unit(np.cross(tangent,axis))
        across = np.cross(normal,tangent)
        a = np.arange(n)*2*np.pi/n
        offsets = (np.maximum(.25,q[:,3,None,None])*across[:,None]*np.cos(a)[:,None]
                   + np.maximum(.25,q[:,4,None,None])*normal[:,None]*np.sin(a)[:,None])
        G = q[:,None,:3]+offsets*[1,-1,-1]
        phase = -.12 if axis[2] else 0
        uv = np.stack(np.broadcast_arrays(124+256*strip+117*np.sin(a+phase),519+t[:,None]*497),-1)
        hair('wave',G,uv,False,True,tint,chain)

    for s in (-1,1):
        chain = 'hair3' if s>0 else 'hair4'
        lock([(17,153,274,5,4),(66,195,276,17,16),(97,243,282,20,21),
              (112,305,291,22,24),(117,370,282,21,23),(145,424,253,16,15),
              (151,475,208,15,13),(142,520,154,15,13),(153,558,109.5,18,16),
              (172,601,93,19,15),(175,641,92,17,14),(159,686,99,14,11),
              (157,716,104,9,7),(174,735,98,5,4),(196,731,83,.4,.4)],
             35,1,1.17,chain,s,n=7)
        lock([(32,145,271,4,4),(65,174,234,20,19),(89,221,234,26,27),
              (107,273,267,28,24),(119,319,281,24,22),(114,364,261,17,17),
              (99,385,236,8,8),(76,393,222,.3,.3)],24,0,1.16,None,s)
        lock([(49,164,269,5,4),(92,210,257,9,8),(117,275,284,6,6),
              (160,336,290,6,5),(183,383,289,6,5),(179,417,280,4,4),
              (152,436,266,.25,.25)],17,2,1,None,s,n=6)
        # Swept ridge from the temples into the knot.
        lock([(95,211,250,8,7),(118,264,304,14,15),(119,300,362,14,19),
              (101,283,412,14,16),(81,225,432,13,17),(45,170,413,5,7)],
             18,3,.97,None,s)
    # Gathered band. Axis points diagonally up and back.
    axis=unit([0,.68,-.73])
    u=np.array([1,0,0])
    v=np.cross(axis,u)
    a=np.arange(18)*np.pi/9
    ring=u*np.cos(a[:,None])+v*np.sin(a[:,None])
    C=p.world((0,170,413))
    G=np.array([C+scale*(axis*(z+14*(r/75)*np.cos(a[:,None])**2)+ring*r) for z,r in
                [(-24,0),(-23,55),(-16,69),(-7,74),(4,75),(13,71),(20,60),(21,0)]])
    uv=np.stack(np.broadcast_arrays(724+90*np.sin(a),np.linspace(304,407,len(G))[:,None]),-1)
    hair('tie',(G-p.origin)/[scale,-scale,-scale]+[0,326,265],uv,False,True)
    def tail(path,steps,i,tint=1,**kw):
        lock(path,steps,i,tint,'tail0',**kw)
    # Broad inner fold, ending in the central curl.
    tail([(0,170,408,56,64),(0,122,462,68,59),(0,114,519,81,52),
          (0,178,531,108,68),(0,279,520,123,66),(0,371,544,123,82),
          (0,462,530,122,80),(0,526,558,106,67),(0,583,575,79,61),
          (0,629,567,49,47),(-8,682,547,37,33),(0,718,564,26,23),
          (12,744,577,15,15),(18,759,564,8,7),(21,765,545,.4,.4)],28,3,.78,n=8)
    tail([(-31,139,426,12,11),(-40,72,430,17,13),(-23,31,465,15,9),
          (13,22,510,11,6),(43,41,541,7,5),(59,95,558,.3,.3)],17,1,1.05,n=6)
    for s in (-1,1):
        # Upper roll returns into the underlayer.
        tail([(16,158,422,33,34),(44,108,454,46,42),(63,93,518,53,43),
              (70,123,567,51,46),(72,173,581,40,40),(61,215,578,25,22),
              (53,243,549,11,10),(42,286,521,.4,.4)],23,0,1.04,s=s,n=7)
        # Raised ribbon over the second swell. Its taper follows the hollow.
        tail([(25,156,430,20,18),(71,150,488,38,33),(97,183,544,40,36),
              (103,249,575,39,35),(117,309,609,34,33),(112,350,636,27,27),
              (97,380,642,19,19),(82,400,635,11,10),(71,416,614,.4,.4)],26,2,1.04,s=s,n=7)
        tail([(26,164,430,24,24),(82,190,478,38,33),(109,253,514,45,40),
              (120,327,528,47,41),(124,384,565,42,39),(129,431,620,39,37),
              (116,484,640,37,36),(97,531,627,28,26),(87,558,602,16,15),
              (90,578,573,.4,.4)],29,1,1.08,s=s,n=7)
        # The two side lengths separate into fine upturned ends.
        tail([(35,161,438,20,20),(79,223,466,32,28),(105,315,481,35,32),
              (119,400,457,43,40),(120,466,461,47,43),(109,515,519,46,40),
              (87,562,578,43,38),(68,608,578,37,32),
              (56,654,532 if s>0 else 599,27,24),(48,686,517 if s>0 else 596,20,18),
              (41,718 if s>0 else 708,526 if s>0 else 613,12,10),
              (35,731 if s>0 else 706,542 if s>0 else 637,6,5),
              (30,730 if s>0 else 689,553 if s>0 else 649,.3,.3)],38,0,1.06,s=s,n=7)
    # The outer wave passes over the return fold and narrows into the curl.
    tail([(-10,151,436,23,22),(-26,108,506,52,41),(-42,143,579,77,49),
          (-29,208,597,86,52),(33,277,608,77,51),(53,340,622,68,47),
          (11,411,625,68,48),(-48,474,638,66,44),(-61,529,632,57,42),
          (-34,586,614,51,36),(10,640,595,38,32),(21,686,579,20,17),
          (6,719,571,.5,.5)],32,2,.68,axis=(0,0,1),n=7)
    tail([(0,141,448,20,20),(38,129,498,44,34),(62,176,555,64,43),
          (40,233,565,67,47),(-24,292,579,68,52),(-52,348,573,68,39),
          (-40,415,579,68,44),(15,477,612,60,44),(48,537,620,55,41),
          (42,596,606,48,34),(10,648,565,30,25),(-6,696,542,.4,.4)],32,1,.61,axis=(0,0,1),n=7)
