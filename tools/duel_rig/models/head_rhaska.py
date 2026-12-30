"""Rhaska. Survey units are pixels of the profile at 430 square."""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from face_drawn import pick, _shift
from hair_paint import ribbons
from parts import v3, unit, spline, grid_tris, corner_normals, sweep, half_round, smoothstep
from parts_fringe import core
from parts_hair import plait
from parts_locks import Traced
from parts_magic import rhomb_drop
from parts_profile import Profile


def head(F, H):
    S, NECK = H.s, H.origin
    # These two slots belonged exclusively to the old cheek plates and drops.
    for name in ('Cheek', 'Ruby'):
        F.M.materials.pop(name, None)
    scale = S * .103 / 82
    eye = H.place((0, .879, -.023)) + v3(0,.031,.011)
    ratio = 82/116
    knots = [(0,0),(429,429)]
    p = Profile(F.M, 'rhaska', (206,385,ratio), (183,184), eye, scale,
                (232,128,91), (127,10,21), (knots,knots))
    # Nose, upper and lower lip and the underside of the jaw have separate stations.
    rows = [
        (88,24,148,148,154,164,180,210),
        (110,49,122,122,128,143,178,239),
        (131,58,111,111,115,132,174,248),
        (146,60,106,106,112,130,174,251),
        (157,60,105,105,111,131,175,251),
        (165,60,105,105,111,132,176,250),
        (173,60,107,109,116,141,176,246),
        (178,60,108,111,120,146,176,241),
        (183,60,106,111,120,146,176,237),
        (189,60,101,109,116,140,176,232),
        (195,59,95,106,111,136,176,229),
        (201,58,88,103,110,136,176,226),
        (205,57,87.5,102,110,136,175,223),
        (209,56,90,101,110,136,174,218),
        (213,55,97,101,109,135,173,215),
        (217,54,98,99,108,134,172,213),
        (222,52,94,96,105,133,171,209),
        (225,51,95,97,106,132,169,205),
        (228,50,99,99,107,132,167,201),
        (231,49,96,98,108,132,165,197),
        (235,47,97,99,109,132,163,192),
        (240,44,101,102,112,132,160,184),
        (245,40,101,102,111,131,156,177),
        (251,34,99,100,108,127,149,166),
        (257,26,99,100,106,120,139,154),
        (262,17,100,101,105,114,129,145),
        (265,8,104,105,108,112,120,130),
        (265.5,1,110,110,111,112,113,115)]
    p.face(rows,[(0,84),(768,84)], (208,10,5,3),
           [(150,15),(183,9),(204,7),(214,6)], (228,19,2))
    # Reparameterise the front by lateral distance plus depth so the
    # tiny foreshortened band beyond the canthus has room for each scale.
    part = F.M.parts[-1]
    X,Y,D = ((part['P']-eye)/[scale,-scale,-scale]+[0,183,184]).transpose(2,0,1)
    # Give the brow an extended temporal plane. Fair the lip return so
    # teeth stay in a single arc across the seam of the resting mouth.
    def ramp(x,a,b):
        return np.clip((x-a)/(b-a),0,1)
    ax=abs(X)
    D+=(D<160)*ramp(ax,14,46)*ramp(ax,60,50)*np.interp(Y,[146,157,165,173,183,195],[0,12,12,9,7,0])
    m=ramp(Y,209,218)*ramp(Y,248,238)*ramp(ax,39,25)
    D+=m*(D<150)*(96.8+.54*ax+.004*ax**2+.14*(Y-225)-D)*ramp(ax,0,9)
    part['P'][...,2]=eye[2]-(D-184)*scale
    part['N']=corner_normals(part['P'],100)
    bounds=np.array(rows)
    temple=np.interp(Y,bounds[:,0],bounds[:,6])
    width=np.interp(Y,bounds[:,0],bounds[:,1])
    U=np.where(D>temple+.01,width+.62*(temple-85)+(D-temple),abs(X)+.62*(D-85))
    U*=np.where(X==0,np.sign(X.mean(1,keepdims=True)),np.sign(X))
    part['uv'][:] = np.stack([360+2.35*np.clip(U,-150,150),3*(Y-80)+30],-1)/1024
    yy,xx=np.mgrid[:610,:720]
    y=(yy-30)/3+80
    u=abs(xx-360)/2.35
    stations=[]
    for h,*_ in rows:
        k=(abs(Y-h)<.01)&(X>=0)&(D<=temple+.01)&(U>0)
        order=np.argsort(U[k])
        stations.append(np.interp(u[0],U[k][order],X[k][order]))
    x=pick(np.array(stations),np.interp(y,np.array(rows)[:,0],np.arange(len(rows))),xx)
    d=85+(u-x)/.62
    high=np.asarray(Image.open(Path(__file__).parent/'drawn/profile_rhaska.png').convert('RGB'),float)
    side=pick(high,y*1024/430,d*1024/430)
    fy=385+(y-183)/ratio
    fx=206+(xx-360).clip(-1,1)*x/ratio
    for i,tile in enumerate(p.atlas):
        src=p.sheet.crop((384*i,0,384*i+384,768))
        top=src.crop((0,0,384,300))
        if not i:
            first=top
        dx,dy=_shift(first,top)
        source=np.asarray(src,float)
        # Pin nostrils to the alae and fit the open mouths below the philtrum.
        mouth_y=fy
        if i in (1,2):
            landmarks=[392,411,425,434,442,467,484,501]
            target=[392,407,420,430,436,467,484,501] if i==1 else [392,395,403,413,420,466,482,501]
            mouth_y=fy+(np.interp(fy,landmarks,target)-fy)*ramp(x,34,17)*ramp(fy,388,398)
        # Widen the lip corners a little in the falling-away part of the muzzle.
        lipmask=ramp(fy,428,440)*ramp(fy,483,472)*ramp(x,9,20)
        front=pick(source,mouth_y+dy,fx+dx-(fx-206)*lipmask*.045)
        # Continue the clean brow under the loose forelock.
        flip=(fx<205)&(fy<370)&(fy<348+(fx-152)*.6)
        front[flip]=pick(np.asarray(src,float),fy+dy,412-fx+dx)[flip]
        edge=np.interp(y,[130,162,174,183,190,195,209,230,245,260],
                       [130,150,157,153,144,134,129,129,132,150])
        mix=ramp(d,edge-13,edge+1)
        # Replace red hair in the face chart with unobstructed skin.
        hair=ramp(x,32,44)*ramp(y,178,167)
        front+=(np.array([210,103,73])-front)*hair[...,None]
        mix*=1-ramp(y,177,168)*ramp(d,135,147)
        if i==0:
            mix=np.maximum(mix,ramp(d,138,148)*ramp(y,168,174)*ramp(y,195,188))
        plain=np.array(p.skin)*(1-.27*ramp(y,214,265))[...,None]
        front=plain+(front-plain)*(1-ramp(x,31,42)*ramp(y,188,195))[...,None]*(ramp(fy,504,492)*ramp(fy,307,329))[...,None]
        pixels=front+(side-front)*mix[...,None]
        if i in (0,3):
            brow=ramp(y,155,160)*ramp(y,177,171)*ramp(d,105,109)*ramp(d,154,147)
            pigment=side.copy()
            pigment[...,0]=np.minimum(pigment[...,0],239)
            pigment[...,1]=np.minimum(pigment[...,1],139)
            pigment[...,2]=np.minimum(pigment[...,2],103)
            pixels+=(pigment-pixels)*brow[...,None]
        # Shift the sublabial shadow and chin light with the lower lip.
        if i in (1,2):
            h=245 if i==1 else 249
            shadow=np.exp(-((y-h)/3.6)**2)
            light=np.exp(-((y-h-8)/5.)**2)
            pixels*=1+((.13*light-.20*shadow)*ramp(x,23,6))[...,None]
        limit=np.interp(y,[130,156,176,193,214,232,243,255],[142,150,163,183,183,176,158,128])
        pixels=plain+(pixels-plain)*(ramp(d,limit+5,limit-3)*ramp(y,119,139))[...,None]
        tile.paste(Image.fromarray(np.uint8(np.clip(pixels,0,255))))
        ImageDraw.Draw(tile).rectangle((0,0,25,25),p.skin)
        ey,ex=np.mgrid[364:462,354:440]/2
        lobe=pick(high,np.minimum(ey,215)*1024/430,ex*1024/430)
        tile.paste(Image.fromarray(lobe.astype('uint8')),(780,512))
    # Concha and lobes in their own island.
    p.ears([(186,54,4,180,198),(193,59,7,177,211),(204,61,7,177,210),
            (215,60,6,180,202),(223,59,4,184,195),(225,58,2,187,191)],10)
    for ear in F.M.parts[-2:]:
        ear['uv'][:]=((ear['uv']*1024-[397,627])*2+[780,512])/1024
    p.neck(.041,.040,-.01672,.816,.966)
    neck=F.M.parts[-1]
    neck['P'][...,2]+=.027*ramp(neck['P'][...,1],.85,.90)
    neck["N"]=corner_normals(neck["P"])
    for s in (-1,1):
        rhomb_drop(F,p.world((65*s,214,191)),v3(.72*s,0,.72),(.013,.023),
                   "Red","Gold",beads=(.005,.0034),tail=0,wire=.0033)
    hair_start=len(F.M.parts)
    C1, C2 = ("#5a0810", "#c50e19", "#ff5c50", "#b8161d"), ("#4a060d", "#ab0a13", "#ef4345", "#a11118")
    ribbons(F.picture("rhaska_hair.png"), [C1, C2, C1, C2, C1, C2, C1, C2], shine=.93, dark=.69)
    B = lambda *q: H.local(v3(*q))  # a point of the body in the head's space


    # The mane behind, strand by strand from the drawing of her back: (across, down, half width) in pixels of that picture at twice its size.
    CH = lambda x: "hair0" if abs(x) < 0.060 else "hair1" if x > 0 else "hair2"
    FALL = (B(0, 0.960, 0)[1], B(0, 0.800, 0)[1])
    PX = 0.9536 / 816 / 2


    def behind(X, Y, lift):
        """Where the surface of the mane lies behind a spot of that picture, and which way is out."""
        def at_(X, Y):
            x, y = -(X - 372) * PX, (2000 - Y) * PX
            q = B(0, y, 0)[1]
            back = np.interp(y, [.500, .580, .660, .740, .800, .860, .920, .960], [.150, .186, .222, .234, .226, .206, .186, .166])
            wide, deep = np.interp(y, [.50, .70, .90, .98], [.160, .190, .185, .130]), .125
            z = -(back - deep) - deep * math.sqrt(max(0.0, 1 - min(1.0, abs(x) / wide) ** 2))
            if y > .960:  # over the crown
                k = math.sqrt(max(0.0, 1 - ((q - .915) / .124) ** 2 - (x / S / .128) ** 2))
                z = max(z, B(0, y, 0)[2] * 0 + S * (-.018 + .042 - .132 * k) + NECK[2]) if q > .93 else z
            return v3(x, y, z)
        p = at_(X, Y)
        n = unit(np.cross(at_(X - 6, Y) - at_(X + 6, Y), at_(X, Y - 6) - at_(X, Y + 6)))
        n = n if n[2] < 0 else -n
        n = unit(n + v3(0, .10, 0))
        p[1] += .006*np.clip((350-Y)/130,0,1)
        return B(*(p + n * lift)), n


    L = Traced(H)


    def traced(way, lift, strip, tint=1.0, steps=19, thick=0.52, **k):
        q = [behind(X, Y, lift + (h if len(r) else 0)) for (X, Y, w, *r) in way for h in [r[0] if r else 0]]
        x = -(np.mean([c[0] for c in way]) - 372) * PX
        L.lock([c[0] for c in q], [c[2] * PX / S for c in way], thick, [c[1] for c in q], strip, tint, steps, chain=CH(x), fall=FALL, **k)


    core(H, [((0, .950, -.060), .064), (tuple(B(0, .930, -.090)), .068), (tuple(B(0, .840, -.115)), .074), (tuple(B(0, .750, -.135)), .072), (tuple(B(.004, .660, -.135)), .062), (tuple(B(.000, .585, -.110)), .034)], chain="hair0", fall=FALL, tris=200, uv=(0.06, 0.20), tint=0.40)
    # Below: what shows dark between the strands on top.
    for i, (way, sh) in enumerate(((((300, 200, 24), (290, 330, 38), (330, 470, 42), (320, 620, 44), (350, 760, 44), (300, 900, 42), (330, 1010, 32), (300, 1050, 4)), .58),
                                   (((420, 200, 24), (440, 330, 38), (420, 470, 42), (430, 620, 44), (420, 760, 44), (470, 900, 42), (440, 1010, 32), (470, 1050, 4)), .58),
                                   (((250, 240, 18), (225, 380, 32), (235, 520, 38), (190, 640, 38), (235, 780, 38), (195, 900, 32), (170, 985, 20), (190, 1020, 3)), .62),
                                   (((500, 240, 18), (530, 380, 32), (560, 520, 38), (545, 640, 38), (610, 780, 36), (560, 900, 32), (580, 985, 20), (600, 1025, 3)), .62))):
        traced(way, -.012, i % 4, sh, 5)
    # Stagger the crests and let the ends turn under in the rear view.
    waves=[
        (.003,21,[(287,200,22),(253,323,42),(165,405,49),(153,493,43),
                  (231,602,49),(204,733,42),(159,812,28),(169,867,16),(216,875,1)]),
        (.011,26,[(306,174,24),(294,297,40),(342,400,52),(306,471,56),
                  (218,552,54),(213,647,49),(302,781,52),(298,876,41),
                  (240,962,31),(249,1022,17),(295,1036,2)]),
        (.019,31,[(344,166,30),(355,258,45),(455,354,52),(452,445,54),
                  (345,566,57),(356,652,59),(465,759,57),(479,847,52),
                  (375,966,49),(368,1023,38),(397,1089,24),(362,1120,13),(307,1110,1)]),
        (.013,26,[(388,175,27),(444,284,43),(521,381,46),(477,538,54),
                  (507,624,54),(564,694,49),(556,801,46),(478,941,43),
                  (506,1033,28),(475,1085,15),(426,1091,1)]),
        (.006,21,[(439,203,23),(516,312,38),(548,439,43),(552,536,48),
                  (644,625,44),(630,734,43),(570,843,34),(594,913,22),
                  (642,923,12),(660,892,1)])]
    for i,(lift,steps,way) in enumerate(waves):
        traced(way,lift,i%4,1.,steps,end=.036)
    # The thin plait behind her right ear with its ring.
    q = [behind(X, Y, .024)[0] for X, Y in ((478, 300), (505, 350), (535, 395), (552, 425))]
    plait(H, q, 0.0150, 3, region="dyn:hair2", fall=FALL, tie=None, tail=0, taper=.85, front=(-.5, .1, -1), sides=5, steps=4, name="small_plait")
    e = np.linspace(0, 2 * np.pi, 9, endpoint=False)
    d = unit(q[3] - q[2])
    x = unit(np.cross(d, v3(0, 0, 1)))
    o = np.cos(e)[:, None] * x + np.sin(e)[:, None] * np.cross(d, x)
    for k in (.004, .020):
        P, N = sweep(q[3] + d * k + o * .0125, half_round(.0110, .0040, 4), o, closed=True, crease=60)
        H.add("small_ring", "Gold", P, N, region="dyn:hair2", share=smoothstep(*FALL, P[..., 1]))
    traced(((553, 440, 12), (548, 500, 24), (580, 560, 26), (606, 620, 18), (598, 668, 3)), .022, 2, 1.0, 9)
    # The sides, from the drawing of her left side: (back, down, half width, how far out) and the same mirrored.
    def beside(X, Y, out, s):
        return B(out * s, (2000 - Y) * PX, -.017 - (X - 270) * PX - np.interp(Y,[250,330,400,480,565],[.01,.022,.047,.051,0]))


    for s in (1, -1):
        for i, (tint, way) in enumerate(((.60, ((300, 400, 40, .080), (380, 500, 56, .092), (440, 620, 60, .098), (440, 760, 56, .100), (480, 900, 48, .090), (450, 1010, 30, .078), (480, 1050, 3, .076))),
                                         (1.0, ((300, 368, 18, .081), (328, 424, 37, .113), (414, 476, 51, .137), (497, 550, 52, .141), (520, 671, 52, .136), (586, 785, 46, .134), (582, 866, 36, .140), (558, 918, 24, .136), (574, 951, 13, .133), (620, 940, 2, .133))),
                                         (.95, ((280, 380, 26, .092), (406, 414, 41, .110), (537, 487, 51, .115), (579, 620, 54, .118), (660, 721, 44, .106), (650, 800, 30, .100), (660, 851, 16, .096), (694, 857, 10, .093), (711, 828, 2, .093))),
                                         (1.0, ((334, 488, 16, .090), (384, 589, 48, .112), (456, 710, 51, .118), (459, 823, 50, .110), (530, 920, 46, .108), (526, 995, 31, .104), (548, 1037, 16, .092), (592, 1038, 2, .090))),
                                         (1.0, ((255, 330, 20, .039), (270, 368, 34, .098), (360, 385, 38, .126), (425, 425, 34, .150), (420, 485, 20, .158), (385, 505, 3, .150))),
                                         (.95, ((280, 330, 21, .030), (360, 355, 33, .084), (480, 365, 36, .124), (548, 425, 28, .146), (535, 480, 12, .152), (505, 490, 3, .148))))):
            points = np.array([beside(X, Y, o, s) for X, Y, w, o in way])
            L.lock(points, [c[2] * PX / S for c in way], .50, unit((points - v3(0, 0, -.06)) * [1.6, 0, .35] + v3(0, .02, 0)), (i + (s > 0)) % 4, tint, (8,20,20,18,12,12)[i], chain="hair1" if s > 0 else "hair2", fall=FALL)
    # Join the hanging mane to the temples with continuous sweeps.
    p.volume('undercoat',[(87,-18,18,151,197),(90,-51,51,129,242),
             (114,-68,68,113,273,18),(137,-75,75,108,290,48),
             (165,-81,81,117,304,61),(196,-83,83,149,313,41),
             (228,-68,68,215,318,18),(262,-51,51,257,320),
             (283,-29,29,274,313),(299,-8,8,291,300)],n=14,
             chain='hair0',mode=(980,870),tint=.7)
    def wave(path, normal, strip=0, steps=15, thick=.68, chain=None):
        points=np.array(path)
        L.lock(H.local(p.world(points[:,:3])),points[:,3]*scale/S,thick,normal,
               strip,1.05,steps,chain=chain,fall=FALL)
    for s in (-1,1):
        side=(s,.2,.15)
        wave([(24*s,98,137,14),(44*s,125,163,23),(66*s,167,198,28),
              (79*s,162,251,27),(99*s,181,283,25),(100*s,197,320,19),
              (103*s,221,332,11),(104*s,236,319,1)],side,1,20,chain='hair1' if s>0 else 'hair2')
        wave([(37*s,125,146,13),(56*s,169,185,26),(73*s,168,234,29),
              (80*s,203,263,28),(91*s,235,299,26),(106*s,250,334,20),
              (112*s,277,340,12),(115*s,296,319,1)],side,0,21,chain='hair1' if s>0 else 'hair2')
        wave([(37*s,129,160,15),(49*s,149,208,30),(48*s,142,251,28),
              (44*s,149,282,29),(49*s,179,303,19),(58*s,200,312,1)],side,2)
        wave([(7*s,126,117,5),(24*s,117,119,12),(37*s,122,126,18),
              (52*s,141,141,14),(75*s,172,186,16),(94*s,190,225,18),
              (107*s,201,250,16),(112*s,222,257,10),(103*s,242,250,1)],
              (.82*s,.18,.64),0,24,.87)
    wave([(1,131,122,4),(-2,110,112,14),(-16,98,117,22),(-30,112,106,24),
          (-29,133,109,19),(-16,154,106,10),(-7,171,107,1)],(-.24,.22,1),0,22,.77)
    wave([(0,132,124,7),(12,104,121,19),(9,87,145,22),(-8,85,176,21),
          (-23,98,207,16),(-35,119,227,1)],(.44,.91,.34),2,18)
    wave([(0,130,119,5),(-14,100,120,15),(-36,98,138,19),(-53,112,163,21),
          (-63,142,198,15),(-68,172,218,1)],(-.6,.9,.4),1)
    wave([(0,127,120,7),(22,99,119,17),(16,83,145,20),(-7,82,188,23),
          (-22,111,233,24),(-20,140,268,7)],(.3,1,.15),0,16,.76)
    wave([(0,104,145,18),(0,137,191,43),(0,194,226,48),
          (0,237,229,40),(0,262,242,30),(0,283,273,2)],(0,0,1),1,11,.72)
    L.done('locks',hide=False,ao=.38)
    plait(H, [B(-.088, 1.004, -.042), B(-.099, .936, -.047), B(-.107, .893, .002),
              B(-.100, .800, .096), B(-.096, .765, .116)], .020,4,region="dyn:hair3",
          fall=(B(0,.930,0)[1],B(0,.830,0)[1]),tie=("Gold",.030),tail=0,
          taper=.86,front=(-.35,0,1),sides=5,steps=4)
    L = Traced(H)
    L.lock([B(-.096,.752,.121),B(-.092,.725,.130),B(-.099,.700,.140),B(-.112,.683,.143)],
           [.014,.020,.013,.001],.8,(-.35,0,1),0,1,10,chain="hair3",fall=FALL)
    L.done("braid_tip",hide=False)
    # Keep the plait forward of the pauldron as its parent pitches.
    # Ease the rest of the hanging hair away from the collar at the nape.
    for piece in F.M.parts[hair_start:]:
        region=piece['region']
        if region.startswith('dyn:hair'):
            pts=piece['P']
            if region=='dyn:hair3':
                pts[...,2]+=.020*smoothstep(.891,.794,pts[...,1])
            else:
                pts[...,2]-=.033*smoothstep(.958,.850,pts[...,1])
            piece['N']=corner_normals(pts,70 if piece['mat']=='Hair' else 42)
    # Rings specified by the inner and outer bends and the transverse radius.
    horns=[
        (35,109,149, 96,147,256, 58),
        (44,100,181, 109,117,277, 46),
        (49,89,202, 119,85,301, 39),
        (55,73,223, 112,51,292, 32),
        (55,60,232, 103,34,272, 26),
        (51,43,234, 85,21,253, 20),
        (42,30,224, 63,13,232, 15),
        (29,23,205, 39,11,208, 10),
        (15,22,188, 18,16,188, 4),
        (10,22,181, 10,21,181, .4)]
    # A continuous chart winds round each horn. Broad plum flutes, a
    # narrow highlight on the arris, and shadow under each growth ring.
    v,u=np.mgrid[:360,:960]
    phase=(u-8)/944*2*np.pi
    h=(v-8)/344
    flute=np.cos(phase*4+.6)
    band=(h*7.8+.145*flute+.025*np.sin(phase*3))%1
    tone=(.50+.52*band+.29*flute+.31*np.maximum(0,flute)**18
          +.64*np.exp(-((band-.93)/.048)**2)-.24*np.exp(-((band-.035)/.06)**2))
    horn=np.array([21,5,13])+np.maximum(tone[...,None],0)**1.48*[60,34,45]
    horn=Image.fromarray(np.uint8(np.clip(horn,0,255)))
    for tile in p.atlas:
        tile.paste(horn,(0,660))
        tile.paste((134,12,23),(965,820,1010,940))
    for s in (-1,1):
        a=np.arange(12)*np.pi/6
        t=np.linspace(0,1,25)
        q=spline(horns,t)
        c=(q[:,:3]+q[:,3:6])/2
        e=(q[:,3:6]-q[:,:3])/2
        b=unit(np.cross(np.gradient(c,axis=0),e))*q[:,6:7]
        if b[0,0]<0:
            b=-b
        o=e[:,None]*np.cos(a)[:,None]+b[:,None]*np.sin(a)[:,None]
        k=(np.arange(len(t))%3)/2
        g=c[:,None]+o*(.967+.083*k[:,None,None])
        # Trace the lip of the socket around the root, from the rear
        # point through the exposed scallops to the inner hairline.
        rim=np.array([(109,119,264),(106,119,237),(99,136,205),
                      (91,134,189),(80,148,164),(65,141,139),
                      (52,119,132),(39,109,147),(32,112,177),
                      (31,113,212),(52,121,244),(78,119,255)])
        # Loft the first two plates out of the cuff.
        for j in range(1,7):
            f=j/7
            g[j]=(1-f)*rim+f*g[7]+np.sin(np.pi*f)*unit(rim-c[0])*10
            g[j]+=(j%3)*unit(rim-c[0])*3.5
        g[:8,:,0]+=np.linspace(6,0,8)[:,None]
        rim[:,0]+=6
        g[0]=rim
        G=p.world(g*[s,1,1])
        P=grid_tris(G,wrap_u=True)
        flip=(np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0])*grid_tris(o*[s,-1,-1],wrap_u=True).mean(1)).sum()<0
        chart=np.stack(np.meshgrid(np.linspace(8,952,len(a)+1),668+t*344),-1)
        uv=grid_tris(chart,flip)/1024
        P=grid_tris(np.concatenate([G,G[:,:1]],axis=1),flip)
        F.add('horn','head','Skin',P,corner_normals(P,68),uv,ao=.3)
        edge=G[0]
        n=unit(edge-p.world(c[0]*[s,1,1]))
        F.add('horn_cuff','head','Gold',*sweep(edge,half_round(.014,.009,5),n,closed=True,crease=42))
        socket=p.world((rim*[.71,1,1]+[0,12,0])*[s,1,1])
        P=grid_tris(np.array([G[0],socket,np.broadcast_to(p.world(c[0]*[s,1,1]),edge.shape)]),not flip,True)
        F.add('horn_base','head','Horn',P,corner_normals(P))
        inner=G[:20,6]
        F.add('horn_trim','head','Gold',*sweep(inner,half_round(.005,.003,4),unit(inner-p.world(c[:20]*[s,1,1])),crease=55))
    p.finish()
