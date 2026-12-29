"""Cedric. Survey units are pixels of the profile reduced to 700 square."""
import numpy as np
from PIL import Image
from parts_profile import Profile, HERE
from face_drawn import pick
from kit import grid_tris, spline, frames


def head(F, H):
    scale = H.s * .103 / 166
    reg = [[(0,0),(429,429)]]*2
    p = Profile(F.M, 'cedric', (512,350,1), (350,338),
                H.place((0,.879,0))+[0,47*scale,0], scale,
                (240,162,97), (37,27,39), reg)
    p.neck(.053,.053,-.016,.81,.979)
    # y, width, depth at bridge, root, inner lid, iris, cheek, temple, hinge, rear
    rows = np.array([
        (158,58,230,231,236,245,263,284,324,405),
        (216,119,212,214,220,228,245,272,323,461),
        (265,132,201,203,209,217,237,265,326,475),
        (294,135,190,192,198,209,229,260,322,476),
        (317,136,181,184,190,204,227,259,321,475),
        (334,136,177,181,189,205,230,260,320,470),
        (345,135,181,189,201,218,247,271,322,466),
        (353,135,187,197,205,220,248,273,322,461),
        (364,135,183,197,204,218,245,267,322,453),
        (376,134,174,196,203,216,236,259,322,443),
        (393,131,161,190,197,213,235,259,322,428),
        (404,129,152,183,193,211,236,260,323,411),
        (409,128,152,181,190,210,235,260,323,400),
        (416,126,160,178,191,210,235,260,325,386),
        (425,123,179,181,192,210,234,261,325,368),
        (439,119,175,180,192,211,236,265,326,353),
        (444,117,175,181,195,214,238,267,327,348),
        (449,115,182,186,198,217,239,268,326,342),
        (455,112,180,185,195,215,238,266,318,335),
        (462,105,180,184,194,213,234,257,301,321),
        (472,92,186,189,195,211,231,251,278,301),
        (483,78,185,187,193,207,225,241,259,276),
        (498,58,181,182,186,198,215,225,239,252),
        (508,47,184,185,188,195,208,220,230,241),
        (515,33,192,193,195,199,206,214,222,230),
        (519,17,205,206,207,208,210,212,215,219),
        (520,1,210,210,210,211,211,211,211,212)
    ],float)
    stations = [0,.13,.25,.46,.67,.84,1]
    f = np.array([0,.06,.13,.19,.25,.35,.46,.56,.67,.76,.84,.91,.97,1])
    depth = np.array([np.interp(f,stations,r[2:-1]) for r in rows])
    depth[:,1:-1] = .16*depth[:,:-2]+.68*depth[:,1:-1]+.16*depth[:,2:]
    y,w=rows[:,:2].T[:,:,None]
    arc=np.linspace(0,np.pi/2,6)[1:]
    x=np.column_stack((w*f,w*np.cos(arc)))
    d=np.column_stack((depth,rows[:,8:9]+(rows[:,9:]-rows[:,8:9])*np.sin(arc)))
    u=np.r_[f,1+.14*np.sin(arc)]
    def mirror(a, sign=1):
        return np.column_stack((sign*a[:,1:][:,::-1],a))
    # A very narrow ridge gives the lip a visible edge in profile
    # while keeping the teeth continuous in the front projection.
    fold=np.interp(y,[416,425,483,498],[0,1,1,0])
    x[:,1:2]*=1-.992*fold
    d[:,0:1]-=2.25*fold
    d[:,1:2]=d[:,1:2]*(1-fold)+(d[:,0:1]+3.6)*fold
    X=mirror(x,-1)
    G=np.stack((X,y+0*X,mirror(d)),-1)
    uv=np.stack((400+335*mirror(u[None],-1)+0*X,40+(y+0*X-158)*2),-1)
    p.add('head',grid_tris(p.world(G),True),grid_tris(uv,True)/1024)

    # Bake the side drawing into the section chart. Keep the beard on the
    # turning jaw, with separate expression changes inside the lids and lips.
    src=np.asarray(Image.open(HERE/'drawn/profile_cedric.png').convert('RGB'),float)
    Y,U=np.mgrid[:790,:800]
    Y=158+(Y-40)*.5
    q=np.abs(U-400)/335
    W=np.interp(Y,rows[:,0],rows[:,1])
    xx=q*W
    Z=np.array([np.interp(a,f,b) for a,b in zip(q,np.stack(
        [np.interp(Y[:,0],rows[:,0],v) for v in depth.T],1))])
    def ramp(a):
        return np.clip(a,0,1)[...,None]
    def mix(a,b,t):
        return a+(b-a)*t
    skin=np.array([251.,171.,107.])
    edge=np.interp(Y,[230,295,329,365,400,410,424,449,460,484,520],
                     [247,285,297,304,304,316,330,331,325,271,208])
    near=np.interp(Y,rows[:,0],rows[:,2])
    sample=np.maximum(Z,near+np.interp(Y,[330,360,405,425,445,450,470,520],[3,3,4,6,3,4,9,9]))
    portrait=pick(src,Y*1024/700,np.minimum(sample,edge)*1024/700)
    base=mix(skin,portrait,ramp((edge-Z+9)/14)*ramp((Y-253)/31))
    base=mix(base,skin,ramp((18-xx)/11)*ramp((380-Y)/12))
    base=mix(base,skin,ramp((Y-509)/9))
    # A single scar on his right cheek, as in the front portrait.

    band=ramp((Y-354)/9)*ramp((435-Y)/11)*ramp((Z-218)/10)*ramp((315-Z)/7)*ramp(U-400)
    base=mix(base,skin,band)
    # The short cheek hatching belongs on both sides.
    hatch=pick(src,Y*1024/700,Z*1024/700)
    base=mix(base,hatch,ramp((Y-370)/5)*ramp((393-Y)/7)*ramp((Z-218)/6)*ramp((254-Z)/6))
    base=mix(base,skin,ramp((Y-460)/16)*ramp((495-Y)/14)*ramp((32-xx)/13))
    # Preserve the single frontal nose, chin, and the shape of the irises.
    front=np.asarray(Image.open(HERE/'drawn/front_cedric.png').convert('RGB'),float)
    fy=np.interp(Y,[264,293,350,407,420,449,500,520],[46,65,88,118,124,137,159,171])
    center=pick(front,fy,129+xx*.462)
    weight=np.interp(Y,[330,363,399,420,432,451,465,490,520],[0,22,35,39,40,44,41,45,34])
    base=mix(base,center,ramp((weight-xx)/12)*ramp((Y-329)/16))
    # Raise the outer canthus and sample the high-resolution profile
    # along the actual surface depth, retaining the frontal brow.
    lid=pick(front,fy,129+xx*.459)
    eyezone=ramp((Y-276)/15)*ramp((378-Y)/11)*ramp((126-xx)/11)
    # Feather to clear skin outside the brow, before the painted sideburn.
    outer=np.interp(Y,[280,300,315,335,345,370],[88,116,122,115,113,105])
    base=mix(base,skin,ramp((xx-97)/13)*ramp((Y-248)/16)*ramp((386-Y)/14))
    base=mix(base,lid,eyezone*ramp((outer-xx)/8))
    eye_mask=ramp((Y-331)/6)*ramp((373-Y)/6)*ramp((xx-25)/12)*ramp((113-xx)/9)
    eye_d=.68*Z+.32*(219+(xx-62)*.86)
    # Reduce the compression of the gold iris at the turn of the socket.
    eye_d-=.32*(eye_d-220)*np.exp(-((eye_d-220)/15)**2)
    eye_y=Y+np.clip((xx-65)*.105,-2,4)
    profile_eye=pick(src,eye_y*1024/700,np.maximum(eye_d,205)*1024/700)
    base=mix(base,profile_eye,eye_mask)
    base=mix(base,skin*[.85,.77,.73],ramp((q-.98)/.047))
    base=mix(base,skin,ramp((289-Y)/15))
    for i,atlas in enumerate(p.atlas):
        color=base.copy()
        cell=np.asarray(p.sheet.crop((1024*i,0,1024*(i+1),682)),float)
        if i:
            eye=pick(cell,350+(Y-350)*1.59,512+xx*1.46)
            # Retain a lit lip along the sagittal ridge. Broaden the
            # opening across the turning cheek instead of the silhouette.
            if i==2:
                mouth=pick(cell,501+(Y-454)*1.6,512+xx*1.28)
            else:
                mouth=pick(cell,501+(Y-449)*1.42,512+xx*1.55)
            def lift(a):
                return a+(skin-[224,156,88])*ramp((a[...,0]-90)/105)*ramp((230-a[...,2])/90)
            color=mix(color,lift(eye),ramp((126-xx)/12)*ramp((Y-268)/20)*ramp((387-Y)/14))
            zone=ramp((65-xx)/10)*ramp((Y-415)/10)*ramp((493-Y)/9)
            if i in (1,2):
                rim=ramp((q-.031)/.02)
                lip=np.array([201.,112.,68.])+ramp((Y-463)/15)*[50,56,39]
                mouth=mix(lip,lift(mouth),rim)
                zone*=ramp((Y-421)/7)
            else:
                mouth=lift(mouth)
            color=mix(color,mouth,zone)
        atlas.paste(Image.fromarray(np.uint8(np.clip(color,0,255))))
        atlas.paste((233,153,90),(0,0,24,24))
        atlas.paste(Image.fromarray(np.uint8(src)).crop((470,460,620,640)),(815,50))
    for s in (-1,1):
        ears=[(331,145,6,376,389),(336,150,14,364,398),(347,154,20,355,407),
              (364,157,25,348,412),(380,156,24,340,409),(396,151,22,334,399),
              (411,145,18,337,383),(421,131,12,343,367),(424,130,5,351,361)]
        a=np.arange(14)*np.pi/7
        ear=np.array([np.stack((s*(c+r*np.sin(a)-17*np.maximum(np.sin(a),0)**4*np.exp(-((h-378)/19)**2)),
                    h+0*a,(b+e)/2-(e-b)/2*np.cos(a)),1) for h,c,r,b,e in ears])
        tri=grid_tris(ear,s==1,wrap_u=True)
        p.add('ear',p.world(tri),(tri[...,[2,1]]*1024/700+[345,-410])/1024)

    # Longitudinal hair paint. Two different forked apricot streaks.
    v,u=np.mgrid[:512,:256]
    v,u=v/511,(u-128)/118
    hair=Image.new('RGB',(1024,512))
    for j in range(4):
        z=u+.12*np.sin(v*5+j)
        light=(.22+.75*(1-u*u)+.32*np.exp(-((z+.4)/.24)**2)
               -.21*np.exp(-((z-.36)/.09)**2))*(.55+.54*np.sin(v*3.5))
        pigment=light[...,None]*[58,45,63]
        if j>=2:
            streak=.31*np.sin(np.pi*np.clip((v-.26)*1.39,0,1))**1.12
            if j==3:
                streak=.27*np.sin(np.pi*np.clip((v-.23)*1.30,0,1))**.78
            gold=(np.abs(z+.11)<streak)&~((v>.56)&(np.abs(z+.22)<(v-.56)*.47))
            pigment[gold]=([245,186,145]*np.clip(light,.72,1.1)[...,None])[gold]
        hair.paste(Image.fromarray(np.uint8(np.clip(pigment,0,255))),(j*256,0))
    hair.save(F.picture('cedric_hair.png'))
    p.volume('ground',[(116,-42,41,275,385),(144,-99,96,218,427),
        (172,-156,149,196,512),(218,-174,161,194,529),(250,-172,162,174,540,40),
        (285,-166,157,193,539,106),(324,-153,150,237,526,143),
        (363,-135,135,300,510,118),(405,-124,124,343,493,80),
        (444,-101,98,376,478,46),(466,-65,66,409,460)],mode=(813,330))
    for atlas in p.atlas:
        atlas.paste((23,16,26),(800,300,840,350))
    def lock(path,width,height,normal,strip=0,steps=9):
        t=np.linspace(0,1,steps)
        c=p.world(spline(np.array(path,float),t))
        _,n,b=frames(c,normal)
        a=np.arange(7)*2*np.pi/7
        env=np.interp(t,[0,.18,.4,.58,.77,.9,1],[0,.82,1,.9,.61,.3,0])
        ring=c[:,None]+scale*env[:,None,None]*(
            width*.87*b[:,None]*np.cos(a)[:,None]+height*.91*n[:,None]*np.sin(a)[:,None])
        uv=np.stack((128+strip*256+118*np.cos(a)+0*t[:,None],4+503*t[:,None]+0*a),-1)
        p.add('lock',grid_tris(ring,True,True),grid_tris(uv,True,True)/[1024,512],mat='Hair')
    for s in (-1,1):
        def side(w,r,*points,strip=0):
            lock([(s*x,y,d) for x,y,d in points],w,r,(s,.1,.1),strip)
        side(32,20,(111,242,283),(131,295,305),(135,353,322),(126,410,307))
        side(39,29,(86,303,441),(116,371,440),(126,437,414),(112,471,381))
        side(54,41,(65,276,436),(91,358,464),(94,436,478),(64,471,533))
        side(51,37,(115,239,437),(126,321,459),(126,399,441),(160,450,472))
        side(59,41,(76,240,450),(110,304,493),(95,396,502),(144,451,548))
        side(58,44,(30,192,476),(45,278,529),(83,349,542),(41,432,549))
        side(58,42,(90,188,437),(114,253,510),(144,320,563),(83,389,583))
        side(63,43,(23,147,383),(53,207,494),(92,247,573),(63,331,614))
        side(49,36,(123,227,336),(146,284,402),(151,363,459),(144,392,523))
        side(51,41,(107,191,310),(158,243,406),(160,292,500),(125,307,570))
        side(42,36,(101,190,243),(155,247,327),(173,286,411),(171,354,476))
        side(33,24,(91,218,238),(129,255,289),(149,297,311),(152,348,343))
        side(49,43,(67,163,290),(115,156,430),(112,195,538),(121,201,573),(126,174,620))
        side(45,40,(92,213,255),(150,190,373),(168,197,462),(147,227,541),(104,208,581))
        side(33,30,(63,244,229),(118,217,289),(168,211,384),(183,240,462),(167,249,507))
        side(32,26,(55,245,222),(104,246,264),(142,265,318),(160,313,378))
        side(47,41,(44,206,226),(97,149,303),(130,128,413),(151,144,493))
        side(46,38,(13,186,237),(55,131,325),(84,107,456),(126,143,559))
    lock([(57,183,225),(68,119,272),(46,68,341),(-69,57,435)],38,33,(.6,.8,0),steps=13)
    # Overlapping arcs on the occiput, staggered returns at the nape.
    for path,w,h in [
        ([(-67,137,410),(12,142,513),(87,196,564),(104,259,559),(85,352,524)],58,38),
        ([(-21,138,444),(-105,202,506),(-146,264,523),(-151,331,512),(-114,390,462)],48,33),
        ([(-68,162,464),(-23,223,555),(62,286,575),(83,355,547),(48,416,512)],59,37),
        ([(-41,188,503),(-112,263,557),(-98,352,548),(-39,418,512),(-62,483,492)],49,35),
        ([(-47,131,428),(29,153,517),(108,185,540),(119,237,512),(103,309,489)],39,26),
        ([(-62,124,372),(5,103,456),(69,129,505),(100,179,535),(134,213,507)],45,28),
        ([(-35,110,392),(-86,154,465),(-121,208,517),(-130,281,518),(-104,343,506)],49,29),
        ([(15,274,493),(-40,329,542),(-5,392,521),(40,447,496),(7,499,507)],50,32),
        ([(71,276,476),(124,329,506),(105,410,508),(67,468,484),(83,508,516)],50,33)]:
        lock(path,w,h,(0,.25,-1),steps=10)
    # Fringe, hooked forelock and upswept streaks.
    def fore(w,r,*points,strip=0):
        lock(points,w,r,(0,.12,1),strip,12)
    fore(32,28,(20,258,218),(69,234,218),(134,241,255),(163,291,312))
    fore(37,32,(14,245,213),(-83,214,191),(-176,249,177),(-211,282,219))
    fore(39,35,(22,238,207),(-46,185,182),(-135,222,165),(-208,247,153),(-224,293,174),strip=3)
    fore(37,32,(-13,169,259),(-89,111,209),(-143,89,191),(-106,40,258))
    fore(34,29,(-33,202,243),(-111,170,212),(-184,193,216),(-236,170,256))
    fore(36,33,(22,258,219),(103,189,230),(166,213,268),(204,294,365))
    fore(47,41,(28,218,249),(69,138,216),(39,127,264),(-44,123,325),(-98,142,397))
    fore(38,35,(21,260,207),(57,177,177),(101,124,233),(107,121,294))
    for sign in (-1,1):
        def wave(w,r,*path):
            lock([(sign*x,y,d) for x,y,d in path],w,r,(sign,.26,.32),steps=11)
        wave(42,34,(47,226,233),(116,178,243),(159,141,318),(177,124,393),(172,146,483))
        wave(37,35,(53,243,233),(133,212,250),(184,202,322),(190,215,415),(179,253,502))
        wave(29,26,(51,243,228),(111,244,255),(156,264,301),(177,311,376))
    lock([(-51,207,243),(-109,153,228),(-164,147,249),(-210,183,318)],
         34,27,(-.5,.25,1))
    # Project the forelock in two curves, one on each side of
    # the part. The gold hook doubles back clear of the forehead.
    fore(24,21,(18,257,215),(-3,223,201),(-46,241,166),(-58,269,152),(-48,292,166))
    fore(27,25,(16,258,218),(-5,219,196),(-68,222,150),(-110,250,125),(-126,290,118),(-128,320,134))
    fore(41,32,(21,256,205),(12,187,190),(-35,157,187),(-102,178,150),(-171,219,109),strip=2)
    lock([(21,250,226),(46,169,249),(5,126,217),(-66,137,169),
          (-135,158,142),(-161,143,116),(-148,96,132)],
         42,37,(.77,.24,1),3,20)
    # Widow's peak, tucked under the roots.
    p.volume('part',[(201,-58,79,191,273),(227,-34,63,191,249),
                     (246,-5,46,193,233),(264,19,22,196,209)],n=12,mode=(813,330))
    p.finish()
