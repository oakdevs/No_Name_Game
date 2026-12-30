"""Silvan. Survey coordinates in a 650 px square, increasing down and back."""
import numpy as np
from PIL import Image, ImageFilter
from face_drawn import pick
from parts_profile import Profile, HERE
from kit import spline, frames, grid_tris, corner_normals


def build(F, H):
    ratio = 167/113
    scale = H.s*.103/167
    origin = H.place((0,.879,0))
    ident = [(0,0),(650,430)]
    p = Profile(F.M,'silvan',(196,403,ratio),(303,299),origin,scale,
                (246,169,118),(109,38,17),(ident,ident))
    p.face([
        (126,65,213,215,224,244,290,381),
        (181,99,180,181,189,212,286,410),
        (213,105,171,172,180,205,284,421),
        (241,107,163,164,172,202,279,422),
        (260,108,161,163,171,202,278,420),
        (279,108,162,166,178,210,275,418),
        (291,107,166,172,192,227,274,416),
        (303,106,167,174,194,229,273,412),
        (313,105,160,171,189,224,271,410),
        (325,104,149,164,177,212,270,405),
        (337,103,131,159,172,207,269,401),
        (342,102,126,157,170,205,268,398),
        (349,101,127,155,168,203,266,395),
        (357,100,133,154,166,202,264,392),
        (365,99,145,153,164,201,263,388),
        (371,98,148,150,162,200,262,384),
        (381,97,144,146,159,198,261,379),
        (387,96,146,147,159,198,260,375),
        (391,95,151,152,161,197,259,372),
        (396,94,150,151,161,196,258,368),
        (402,92,151,152,162,195,256,363),
        (410,88,156,157,164,194,254,354),
        (423,77,155,156,165,192,251,333),
        (437,62,153,155,166,192,246,302),
        (450,46,157,158,168,193,235,268),
        (462,31,169,170,177,193,222,244),
        (470,17,184,185,190,200,210,226),
        (472,2,195,196,197,198,200,204)],
        [(337,51),(368,58),(398,61),(422,61),(440,56),(471,55),(487,44),(517,15)],
        (356,16,9,7),[(283,13),(330,16),(351,19),(368,15)],(390,43,1.6),
        exceptions=[[(125,347),(146,363),(156,364),(181,373),(183,360),(215,370),
                     (227,350),(254,363),(272,381),(278,315),(115,315)],
                    [(155,518),(177,494),(183,503),(196,488),(210,503),(216,495),(243,534)]])
    # Recess the inner eye and turn the outer sclera around the temple.
    # The painted iris lies on a shallow plane even at the socket rim.
    face=F.M.parts[-1]
    pos=face['P']
    X,Y,D=((pos-origin)/[scale,-scale,-scale]+[0,303,299]).transpose(2,0,1)
    x=abs(X)
    eye=np.interp(Y,[275,290,312,328],[0,1,1,0])
    brow=np.interp(Y,[212,238,266,281],[0,1,1,0])
    eye*=D<280
    brow*=D<280
    D+=eye*(np.interp(x,[0,10,25,36,48,60,68,80,90,106],
                         [167,179,187,190,193,196,207,238,249,273])-D)*np.clip(x/22,0,1)
    D+=brow*(np.interp(x,[0,15,44,66,84,108],[162,166,185,215,249,278])-D)
    # Pull the angle of the mandible forward and define its lower edge.
    D-=np.interp(Y,[387,410,423,437,450,462,470],[0,3,14,27,27,14,0])*np.clip((D-188)/70,0,1)
    pos[:]=p.world(np.stack((X,Y,D),-1))
    face['N']=corner_normals(pos,100)
    # Reserve separate UV islands below the nose for the two jaw poses.
    lower=Y.mean(1)>365
    rest=pos[lower].copy()
    uv=face['uv'][lower].copy()
    face['uv'][lower,:,0]+=400/1024
    x,y,d=((rest-origin)/[scale,-scale,-scale]+[0,303,299]).transpose(2,0,1)
    fall=np.interp(y,[365,381,410,437,470],[0,0,15,23,28])*np.clip((310-d)/100,0,1)
    # Keep the hidden surface clear of the active one, including the
    # occipital return where only the contour of the throat changes.
    inset=np.clip((y-365)/6,0,1)
    x*=1-.013*inset
    d+=fall*.43+(235-d)*.023*inset
    y+=fall
    jaw=p.world(np.stack((x,y,d),-1))
    F.add('open_jaw','head','Skin',jaw,corner_normals(jaw,100),uv,ao=.16)
    # Replace only the lip patch for the clenched teeth. Keep the perimeter
    # vertices fixed so the cheeks are shared across both closed poses.
    t=np.interp(Y,[365,371,381,391,402,410,423],[0,6,13,9,8,5,0])
    t*=np.clip((63-abs(X))/22,0,1)*(D<202)
    t[t<.01]=0
    panel=t.max(1)>0
    teeth=pos[panel].copy()
    teeth[...,2]-=scale*t[panel]
    tooth_uv=face['uv'][panel].copy()
    tooth_uv[...,1]-=200/1024
    face['uv'][panel,:,1]-=300/1024
    F.add('snarl','head','Skin',teeth,corner_normals(teeth,100),tooth_uv,ao=.2)
    p.neck(76*scale,72*scale,-24*scale,.75,.91)
    # Keep the cheek outside the eyelid clean.
    for tile in p.atlas:
        patch = np.array(tile)
        Y,X = np.indices((710,384))
        edge = np.clip((abs(X-192)-51)/7,0,1)
        skin = np.array(p.skin)*(1-.16*np.clip((Y-430)/110,0,1))[...,None]
        # Remove painted tips of the fringe above the brows.
        fade=np.interp(abs(X-192),[0,14,30,50,72],[327,326,317,312,302])
        if tile is p.atlas[1]:
            fade=np.interp(abs(X-192),[0,14,30,50,72],[331,333,325,315,302])
        if tile is p.atlas[0]:
            fade=np.maximum(fade,338-abs(X-192)*.53)
        if tile is p.atlas[0] or tile is p.atlas[1]:
            edge=np.maximum(edge,np.clip((fade-Y)/3,0,1))
        edge=np.maximum(edge,np.clip((Y-442-abs(X-192)*1.1)/3,0,1))
        patch[:710,:384] = patch[:710,:384]*(1-edge[...,None])+skin*edge[...,None]
        # Tip the outer lid up and extend the brow around the bone.
        ox=abs(X-192)
        if tile is p.atlas[0] or tile is p.atlas[1]:
            dy=np.interp(ox,[0,14,30,48,59],[0,0,1,4,7])
            dy*=np.interp(Y,[317,340,360,379],[0,1,1,0])
            if tile is p.atlas[0]:
                dy+=np.interp(ox,[0,13,32,42,56],[0,-1,2,2,-5])*np.interp(Y,[306,320,337,348],[0,1,1,0])
            if tile is p.atlas[1]:
                dy*=.5
                wipe=np.clip((317+.85*(49-ox)-Y)/3,0,1)
                patch[:710,:384]=patch[:710,:384]*(1-wipe[...,None])+skin*wipe[...,None]
            patch[:710,:384]=pick(patch.astype(float),Y+dy,X)
            if tile is p.atlas[0]:
                wipe=np.clip((321-.34*(ox-13)-Y)/3,0,1)
                patch[:710,:384]=patch[:710,:384]*(1-wipe[...,None])+skin*wipe[...,None]
        if tile is p.atlas[1]:
            # Inset the dental arch behind the lips.
            mask=np.clip((Y-394)/8,0,1)*np.clip((447-Y)/9,0,1)
            patch[:710,:384]=pick(patch.astype(float),Y,192+(X-192)*(1+.13*mask))
        tile.paste(Image.fromarray(patch))
    # A single faces4 offset switches both the face paint and the silhouette.
    rgba=Image.new('RGBA',(4096,1024))
    for i,tile in enumerate(p.atlas):
        a=tile.convert('RGBA')
        a.paste(tile.crop((0,380,384,540)),(400,380))
        for shift,visible in [(300,i in (0,3)),(200,i==1)]:
            patch=tile.crop((0,380,384,460)).convert('RGBA')
            patch.putalpha(255 if visible else 0)
            a.paste(patch,(400,380-shift))
        off=400 if i==2 else 0
        a.paste((246,169,118,0),(off,390,off+384,540))
        rgba.paste(a,(1024*i,0))
    upper=~lower
    # Shift the entire upper chart to an opaque copy.
    for i,tile in enumerate(p.atlas):
        rgba.paste(tile.crop((0,215,384,410)),(1024*i,600))
    face['uv'][upper,:,1]+=385/1024

    # A continuous spiral from the buried base to the inward-turning point.
    guide = [(66,190,326,42),(117,153,321,51),(165,122,376,54),
             (211,143,433,54),(234,187,468,53),(230,239,466,50),
             (206,279,430,45),(174,304,389,39),(146,291,359,31),
             (138,263,349,23),(148,239,361,15),(175,224,388,1)]
    for s in (-1,1):
        u = np.r_[0,np.array([[i-.13,i,i+.13,i+.51] for i in range(1,11)]).flatten(),11]/11
        line = spline(guide,u)
        path = line[:,:3]*[s,1,1]
        _,n,b = frames(path)
        a = np.arange(10)[:,None]*2*np.pi/10
        groove = np.isclose(u*11,np.round(u*11)) & (u>0)
        r = line[:,3]*(1-.039*groove)
        ring = path[:,None]+r[:,None,None]*(n[:,None]*np.cos(a)+b[:,None]*np.sin(a))
        P = grid_tris(p.world(ring),wrap_u=True)
        light = 1-.32*groove+.17*np.isclose(u*11%1,.13)
        col = grid_tris(np.broadcast_to(light[:,None,None],ring.shape),wrap_u=True)
        F.add('horn','head','Horn',P,corner_normals(P,85),col=col,ao=.25)

    # Reserve one quadrant per view. Bleed the hair colour out under the
    # horns and skin so the silhouette can move independently of the UVs.
    atlas = Image.new('RGB',(2048,2048),(92,29,13))
    side = Image.open(HERE/'drawn/profile_silvan.png').convert('RGB')
    front = p.sheet.crop((0,0,384,768))
    back = Image.open(HERE/'drawn/sheet_silvan.png').convert('RGB').crop((1050,0,1440,340))
    for src,pos in [(side,(0,0)),(front,(1024,0)),(back,(0,1024))]:
        r,g,b = np.array(src,float).transpose(2,0,1)
        keep = (r>g*1.7)&(g<98)&(b<65)&(g>b*1.19)&(r>44)
        mask = Image.fromarray(np.uint8(keep)*255)
        base = Image.new('RGB',src.size,(108,36,16))
        cut = Image.new('RGB',src.size)
        cut.paste(src,mask=mask)
        for rad in (20,6,2):
            blur = ImageFilter.GaussianBlur(rad)
            w = np.array(mask.filter(blur),float)
            c = np.array(cut.filter(blur),float)*255/np.maximum(w[...,None],1)
            base.paste(Image.fromarray(np.uint8(c.clip(0,255))),mask=Image.fromarray(np.uint8((w*4).clip(0,255))))
        base.paste(src,mask=mask)
        if src is side:
            y,x=np.indices(r.shape)
            flash=(r>220)&(g>90)&(g<201)&(x<300)&(y<319)&(y>193)
            base.paste(src,mask=Image.fromarray(np.uint8(flash)*255))
        if src is front or src is back:
            y,x=np.indices(r.shape)
            zone=((y>260)&(y<345)&(x>112)&(x<218)) if src is front else ((y>76)&(y<130)&(x>140)&(x<250))
            base.paste(src,mask=Image.fromarray(np.uint8(zone&(r>220)&(g<200))*255))
        atlas.paste(base,pos)
    # Longitudinal pigment for the underlayers. A soft ridge turns
    # towards the hooked end and a narrower shadow runs beside it.
    v,u=np.mgrid[0:512,0:512]/511
    k=u-.43+.06*np.sin(5*v)
    light=.72+.33*np.cos((u-.5)*4)+.22*np.exp(-(k/.16)**2)-.13*np.exp(-((k-.21)/.06)**2)
    light*=.71+.36*np.sin(np.pi*v)
    atlas.paste(Image.fromarray(np.uint8(light[...,None]*[146,51,24])),(1100,1100))
    fringe=[]

    def clear_collar(Q):
        # Extend the nape down the outside of the raised collar. The lower
        # ends have to clear its back edge in the rest pose as well.
        x,y,d=Q.transpose(2,0,1)
        low=np.clip((y-397)/64,0,1)
        rear=np.clip((d-336)/30,0,1)
        limit=486-.0042*x*x
        d+=low*rear*np.maximum(0,limit-d)*.96
        # At 30 degrees of forward pitch the jaw curls brush the sides
        # of the collar. Lift their tips and narrow the beard in depth.
        front=np.clip((240-d)/52,0,1)
        d-=front*np.clip((y-428)/48,0,1)*(15+(d-140)*.49)
        y-=front*np.clip((y-440)/66,0,1)*6
        y-=19*(1-front)*np.clip((y-388)/55,0,1)*np.clip((405-d)/84,0,1)
        return Q

    def hair(name,Q,view='side',gain=1):
        x,y,d=clear_collar(Q).transpose(2,0,1)
        if view=='front':
            uv=np.stack((1220+x/ratio,403+(y-303)/ratio),-1)
        elif view=='back':
            uv=np.stack((195-x*.50,1024+y*.50),-1)
        else:
            uv=np.stack((d,y),-1)*1024/650
        p.add(name,p.world(Q),uv/2048,'Hair',gain)

    def curl(path,view='side',depth=.85,steps=9,sides=8,gain=1):
        # Each control point gives centre and radius in the drawing plane.
        line=spline(path,np.linspace(0,1,steps))
        c=line[:,:3]
        _,n,b=frames(c,[1,0,0] if view in ('side','strand') else [0,0,1])
        if view=='strand' and c[0,2]>380:
            # Transport the cross-section around the lateral bend so that
            # the inner edge of the curl doesn't twist through its tip.
            _,n,b=frames(c)
        a=np.arange(sides)[:,None]*2*np.pi/sides
        G=c[:,None]+line[:,3,None,None].clip(.35)*(depth*n[:,None]*np.cos(a)+b[:,None]*np.sin(a))
        if view=='front':
            # Unroll each bang into a seamless strip. Project just the gold
            # marking onto the outside, with the same registration on every
            # overlapping lock. The underside keeps its strand colour.
            start=256*len(fringe)
            fringe.append(start)
            R=np.concatenate([G,G[:,:1]],1)
            v,u=np.mgrid[0:376,0:256]
            t=np.clip((v-4)/367,0,1)
            angle=(u-5)/245
            x,y,d=pick(R,t*(steps-1),np.mod(angle,1)*sides).transpose(2,0,1)
            shade=.84+.30*np.cos(2*np.pi*(angle-.54))+.16*np.cos(4*np.pi*(angle-.48))
            shade*=.74+.29*np.sin(np.pi*t)
            paint=shade[...,None]*[154,55,24]
            pigment=pick(np.asarray(front,float),403+(y-303)/ratio,196+x/ratio)
            mark=np.clip((pigment[...,0]-210)/31,0,1)*np.clip((pigment[...,1]-93)/35,0,1)
            mark*=((y<215)&(y>100)&(x<32)&(x>-118)&(d<177))
            lateral=pick(np.asarray(side,float),y*1024/650,d*1024/650)
            flash=np.clip((lateral[...,0]-219)/26,0,1)*((y<198)&(y>123)&(d<188))
            side_mix=np.clip((abs(x)-78)/33,0,1)
            weight=mark*(1-side_mix)+flash*side_mix
            colour=paint+(np.array([255,165,96])-paint)*weight[...,None]
            atlas.paste(Image.fromarray(np.uint8(colour.clip(0,255))),(start,1650))
            uv=np.empty((steps,sides+1,2))
            uv[...,0]=start+5+245*np.arange(sides+1)/sides
            uv[...,1]=1654+np.linspace(0,367,steps)[:,None]
            p.add('fringe',p.world(grid_tris(R)),grid_tris(uv)/2048,'Hair')
        elif view=='strand':
            uv=np.empty((steps,sides,2))
            uv[...,0]=1356+243*np.sin(a[:,0]+.22)
            uv[...,1]=1104+np.linspace(0,500,steps)[:,None]
            p.add('ringlet',p.world(clear_collar(grid_tris(G,wrap_u=True))),grid_tris(uv,wrap_u=True)/2048,'Hair',gain)
        else:
            hair('curl',grid_tris(G,wrap_u=True),view,gain)

    # Core beneath the curls.
    a=np.arange(12)*np.pi/6
    rows=[(43,16,304,370),(72,90,236,435),(112,140,183,480),
          (164,130,176,486),(202,129,190,487),(262,132,276,493),
          (333,131,293,484),(409,116,326,467),(462,105,356,458),(492,55,387,437),(503,4,410,415)]
    core=np.array([np.stack((w*np.sin(a),y+0*a,(d+h)/2-(h-d)/2*np.cos(a)),-1) for y,w,d,h in rows])
    cap=clear_collar(grid_tris(core,True,True))
    p.add('crown',p.world(cap),np.full(cap.shape[:2]+(2,),.96),'Hair')
    for s in (-1,1):
        def pair(*path,**kw):
            curl([(s*x,y,d,r) for x,y,d,r in path],**kw)
        # Temple, cheek and jaw.
        pair((95,192,299,30),(115,211,277,45),(120,251,291,43),(119,281,283,25),(102,293,244,1),view='strand')
        pair((107,255,306,25),(116,300,306,37),(117,329,301,46),(117,349,273,26),(94,342,233,1),view='strand',steps=10,sides=9)
        pair((101,329,305,28),(113,376,286,38),(115,404,286,36),(115,431,302,24),(108,450,287,13),(96,455,269,1),view='strand',steps=12,sides=9)
        pair((63,168,257,27),(93,183,248,41),(125,194,245,38),(141,213,301,37),(145,197,367,1),view='strand')
        # Rear curls turn up at different heights.
        pair((81,134,425,38),(114,183,488,50),(119,234,508,51),(106,292,475,30),(87,315,457,1),view='strand',gain=.86,steps=8,sides=7)
        pair((89,219,452,38),(114,276,474,51),(136,323,516,44),(144,341,554,19),(138,314,579,1),view='strand',gain=.86,steps=8,sides=7)
        pair((79,311,438,42),(98,374,474,55),(101,420,510,39),(114,436,546,17),(121,408,567,1),view='strand',gain=.86,steps=8,sides=7)
        pair((70,313,405,37),(98,365,429,54),(113,413,442,55),(106,454,413,28),(91,449,375,1),view='strand',gain=.86,steps=8,sides=7)
        pair((68,133,402,26),(103,166,430,54),(145,202,423,50),(163,238,409,35),(133,248,395,1),view='strand',steps=8,sides=7)
        pair((66,224,424,25),(82,243,495,52),(115,288,531,48),(153,306,538,23),(179,285,531,1),view='strand',steps=8,sides=7)
        pair((44,341,448,30),(62,380,474,51),(84,417,484,40),(124,441,479,17),(142,426,465,1),view='strand',steps=8,sides=7)
        pair((60,397,406,38),(77,441,442,48),(74,478,475,36),(79,485,511,1),view='strand',gain=.86,steps=8,sides=7)
        pair((49,419,386,32),(48,469,414,42),(42,496,431,30),(31,507,468,1),view='strand',gain=.86,steps=8,sides=7)
        # Drooped, cupped ear with a rolled lower rim.
        rings=[]
        for x,top,low,d,h in [(82,303,375,307,331),(111,307,398,316,350),
                               (149,333,415,334,382),(189,358,421,359,412),
                               (223,379,414,399,440),(247,394,398,454,458)]:
            rings.append([(x*s,top+f*(low-top),d+(h-d)*f+off*(low-top)) for f,off in
                         [(0,0),(.14,-.06),(.28,.13),(.58,.09),(.81,-.18),(.94,-.14),(1,0),(.89,.17),(.53,.29),(.18,.18)]])
        Q=grid_tris(np.array(rings),s<0,True)
        shade=[(.96,.55,.44),(1,.61,.46),(.78,.23,.18),(.91,.4,.28),(1,.85,.74),(1,1,1),(.86,.55,.42),(.92,.68,.58),(.97,.78,.64),(.95,.78,.62)]
        col=grid_tris(np.broadcast_to(shade,np.shape(rings)),s<0,True)
        P=p.world(Q)
        F.add('ear','head','Skin',P,corner_normals(P,85),np.full(P.shape[:2]+(2,),.004),col,ao=.22)
    # Split mass tucked under the jaw, with the outer points curling back.
    for opened in (0,1):
        for s in (-1,0,1):
            path=([(17*s,433,166,6),(19*s,452,163,17),(20*s,474,168,19),(15*s,496,171,.6)]
                  if s else [(0,431,165,6),(0,452,152,21),(0,479,147,20),(0,509,152,.6)])
            line=spline(path,np.linspace(0,1,8))
            c=line[:,:3]+[0,opened*28,opened*12]
            tuck=np.clip((line[:,1]-447)/45,0,1)
            c[:,2]-=opened*tuck*6
            c[:,1]-=opened*tuck*8
            _,n,b=frames(c,[1,0,0])
            a=np.arange(7)[:,None]*2*np.pi/7
            G=c[:,None]+line[:,3,None,None]*(n[:,None]*np.cos(a)+b[:,None]*np.sin(a))
            uv=np.empty((8,7,2))
            uv[...,0]=540+opened*260+109*np.sin(a[:,0]+.22)
            uv[...,1]=625+np.linspace(0,300,8)[:,None]
            p.add('goatee',p.world(grid_tris(G,wrap_u=True)),grid_tris(uv,wrap_u=True)/1024)
        strip=atlas.crop((1100,1100,1612,1612)).resize((240,330)).convert('RGBA')
        for i in range(4):
            strip.putalpha(255 if (i==2)==bool(opened) else 0)
            rgba.paste(strip,(1024*i+420+260*opened,610))
    rgba.save(HERE/p.path)
    curl([(0,86,382,33),(-23,119,465,64),(-11,193,514,83),(17,247,528,68),(62,280,536,35),(112,256,510,1)],'back',1.12,12,10)
    curl([(1,257,471,31),(-49,302,518,62),(-61,355,538,57),(-23,393,534,34),(40,382,526,1)],'back')
    curl([(4,383,437,30),(8,439,473,47),(-14,479,477,32),(-50,490,457,1)],'back')
    # Crown and the lightning forelock.
    for s in (-1,1):
        curl([(40*s,102,341,32),(74*s,94,270,50),(109*s,138,233,43),(123*s,166,222,22),(109*s,171,185,1)],'strand',steps=9)
    curl([(18,122,359,42),(72,86,406,63),(88,103,460,32),(66,144,467,1)],'strand',steps=10,sides=9)
    curl([(52,104,353,44),(27,70,304,52),(-48,80,271,38),(-98,54,242,1)],'strand',steps=10,sides=9)
    curl([(48,145,230,47),(3,120,203,47),(-61,131,180,42),(-122,111,141,1)],'strand',steps=11,sides=9)
    # Forward wave, running behind the diagonal fringe.
    curl([(0,195,245,35),(8,158,222,43),(14,179,186,43),(20,211,177,25),(24,224,187,13),(25,230,199,1)],'side',depth=1.10,steps=13,sides=10)
    curl([(54,171,221,32),(32,151,192,47),(-41,167,149,47),(-115,216,162,34),(-180,193,193,1)],'front')
    curl([(32,146,196,35),(-31,176,161,48),(-85,204,141,39),(-106,235,143,26),(-84,268,177,1)],'front')
    curl([(26,156,190,32),(-16,188,144,38),(-45,223,141,24),(-20,259,164,1)],'front')
    curl([(63,176,217,28),(34,178,160,36),(9,204,144,28),(33,252,166,1)],'front')
    atlas.save(F.picture('silvan_hair.png'))

if __name__ == '__main__':
    # Run after the shared exporter, which writes opaque materials only.
    import json,struct,sys
    from pathlib import Path
    file=Path(sys.argv[1])
    data=file.read_bytes()
    length=struct.unpack_from('<I',data,12)[0]
    doc=json.loads(data[20:20+length])
    skin=next(m for m in doc['materials'] if m['name']=='Skin_faces4')
    skin.update(alphaMode='MASK',alphaCutoff=.5)
    header=json.dumps(doc,separators=(',',':')).encode()
    header+=b' '*(-len(header)%4)
    body=bytearray(data[20+length:])
    # The shared rig has no beard chain. Blend the ends back towards the
    # chest to let the tuft bend against the raised collar when he nods.
    prim=next(q for q in doc['meshes'][0]['primitives'] if doc['materials'][q['material']]==skin)
    def channel(name,dtype,width):
        a=doc['accessors'][prim['attributes'][name]]
        v=doc['bufferViews'][a['bufferView']]
        return np.ndarray((a['count'],width),dtype,body,8+v['byteOffset'])
    u,v=channel('TEXCOORD_0','<f4',2).T*1024
    tuft=(u>410)&(v>610)
    bones=[doc['nodes'][i]['name'] for i in doc['skins'][0]['joints']]
    joints=channel('JOINTS_0','u1',4)
    weights=channel('WEIGHTS_0','<f4',4)
    assert np.all(joints[tuft,0]==bones.index('head'))
    progress=np.clip((v[tuft]-625)/300,0,1)
    bend=np.where(u[tuft]>670,.67*progress**.58,.46*np.clip((progress-.15)/.85,0,1))
    joints[tuft,1]=bones.index('chest')
    weights[tuft,0]=1-bend
    weights[tuft,1]=bend
    file.write_bytes(data[:8]+struct.pack('<II',20+len(header)+len(body),len(header))+b'JSON'+header+body)
    print('triangles',sum(doc['accessors'][p['indices']]['count']//3 for p in doc['meshes'][0]['primitives']))
