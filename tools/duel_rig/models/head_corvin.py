"""Corvin. Coordinates in the 750px side study, x measured from the nose."""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from parts import grid_tris, corner_normals, sweep, round_profile, unit, spline, dome, bar
from parts_profile import Profile, pick

BACK = .042  # over the shoulders like the head before it


def build_head(F, H):
    k = H.s * .103 / 175
    origin = H.place((0,.879,0)) - [0,0,BACK]
    def world(q):
        return origin + (np.asarray(q)-[0,414,397])*[k,-k,-k]

    # Use a reduced copy for Profile's fixed ear island.
    reg = ([(40,0),(490,430)],[(0,0),(450,430)])
    p = Profile(F.M,'corvin',(210,419,175/117*.6),(248.4,278.2),origin,k/.6,
                (245,180,137),(34,25,29),reg)
    # Keep the ridge fixed. Turn the cheek later, and flatten the
    # eye section across the pupil before turning away at the outer lash.
    rows = np.array([
        (140,70,305,308,318,340,388,460),
        (218,125,251,254,264,300,374,520),
        (290,137,229,230,245,282,374,535),
        (335,135,220,225,242,290,371,532),
        (372,133,217,229,242,291,368,525),
        (393,132,219,239,251,286,366,520),
        (414,131,225,245,257,286,365,513),
        (427,130,223,243,255,284,366,503),
        (438,130,215,232,248,282,369,488),
        (456,128,198,216,241,287,370,463),
        (467,126,182,212,239,288,371,450),
        (471,125,182,211,238,288,372,443),
        (481,123,191,211,237,290,373,429),
        (498,118,210,214,234,292,374,405),
        (514,110,211,213,237,294,370,391),
        (519,106,215,216,238,296,366,386),
        (523,102,219,220,239,297,363,383),
        (531,95,219,221,242,301,352,377),
        (541,82,226,227,245,293,334,358),
        (555,63,230,231,248,278,303,326),
        (575,32,233,234,242,259,274,289),
        (584,16,236,237,241,249,257,267),
        (589,1,245,245,245,246,247,248)])
    survey=rows*.6
    survey[:,2:]+=40
    p.face(survey,[(310,65),(370,91),(388,92),(405,86),(435,81),(457,75),(485,62),(507,42),(535,11)],
           (288,6,4,1),[(204,22),(248,9),(281,7),(300,10)],(311,23,.45),
           exceptions=[[(90,300),(313,300),(308,354),(284,363),(221,398),(222,448),
                        (206,435),(194,409),(149,373),(129,410),(133,448),(146,475),(90,479)]])
    # Preserve the dark inner ear. A colour threshold also selects broken
    # pieces of the shaved stripes along the helix, so trace its inside edge.
    ear_mask = Image.new('L',(220,200))
    helix = [(391,427),(402,400),(416,389),(431,387),(444,396),
             (450,411),(450,446),(429,469),(410,481),(391,480),(384,465)]
    ImageDraw.Draw(ear_mask).polygon([(d*.6-140,y*.6-100) for d,y in helix],255)
    ear_mask = ear_mask.filter(ImageFilter.GaussianBlur(1.5))
    ear = p.side.crop((180,100,400,300))
    for tile in p.atlas:
        tile.paste(ear,(400,545),ear_mask)
    p.ears([(y*.6,x*.6,w*.6,40+d*.6,40+e*.6) for y,x,w,d,e in
            [(381,144,5,413,432),(390,148,13,399,445),(413,147,19,387,452),
             (440,142,22,378,455),(462,139,21,377,442),(483,131,15,383,420),(489,128,5,395,409)]])
    p.neck(.038,.037,-.023+BACK,.817,.939)

    def mesh(name,mat,P,uv=None,tone=1,crease=80):
        F.add(name,'head',mat,P,corner_normals(P,crease),uv,np.ones_like(P)*tone,ao=.3)

    # Undercut with narrow shaved lines.
    yy,xx=np.mgrid[:768,:768]
    paint=np.zeros((768,768,3),float)
    paint[:]=[44,31,36]
    paint[480:]=[65,48,46]
    for h in range(319,465,24):
        paint[(yy>480)&(abs(yy-200-h-.35*(xx-325))<2)]=[36,25,27]
    for s in [-1,1]:
        g=np.array([[(s*x,y,d) for x,d in [(l,b),(w,382),(w-12,455),(45,513)]]
                    for y,l,w,b in [(217,96,133,297),(280,122,147,300),(306,127,145,324),(335,126,143,325),
                                     (357,134,141,346),(412,134,137,352),(434,132,136,354),(450,119,130,380)]])
        q=grid_tris(g,s<0)
        mesh('undercut','Hair',world(q),np.stack((q[...,2],200+q[...,1]),-1)/768)
    p.volume('roots',[(y*.6,-w*.6,w*.6,d*.6+40,e*.6+40) for y,w,d,e in
             [(102,60,302,454),(162,119,240,507),(230,142,232,545),(290,146,245,548),
              (330,137,312,546),(400,127,395,540),(475,110,420,509),(550,76,441,474)]],
             mode=(15,735))
    for a in p.atlas:
        ImageDraw.Draw(a).rectangle((0,714,48,760),(34,22,24))
    # Reinforce the narrow neutral mouth at grazing angles.
    for x in range(-24,25):
        y=429+int(abs(x)>20)
        ImageDraw.Draw(p.atlas[0]).line((192+x,y-1,192+x,y+1),(99,50,38))
    # Keep the painted teeth off the nose, even at grazing incidence.
    # Preserve the chin shading below the moving lip.
    v,u=np.mgrid[290:480,92:292]
    for i,a in enumerate(p.atlas):
        src=np.array(a,float)
        x=abs(u-192)
        outer=np.clip((x-44)/32,0,1)
        sy=v+outer*np.interp(v,[290,312,345,371,384],[0,8,9,4,0])
        if i in (1,2):
            start=409 if i==1 else 397
            sy+=np.interp(v,[390,422,455,470],[0,start-422,-3,0])
        patch=pick(src,sy,u)
        if i in (1,2):
            # The nose stays registered to the neutral mesh while the
            # lower face changes expression.
            nose=np.clip((23-x)/8,0,1)*np.interp(v,[375,383,424,427] if i==1 else [375,383,406,414],[0,1,1,0])
            patch+=nose[...,None]*(np.asarray(p.atlas[0])[290:480,92:292]-patch)
        # Remove the source painting's fringe shadow at the part.
        clean=np.clip((17-x)/5,0,1)*np.clip((360-v)/8,0,1)
        if i<2:
            # The inner part line and the stray outer hairline.
            clean=np.maximum(clean,np.clip((25-x)/4,0,1)*np.clip((346-v)/3,0,1))
            clean=np.maximum(clean,np.clip((x-74)/4,0,1)*np.clip((318-v)/4,0,1))
            if not i:
                clean=np.maximum(clean,np.clip((15-abs(u-184-.72*(v-360)))/5,0,1)*
                                 np.clip((v-356)/4,0,1)*np.clip((385-v)/4,0,1))
        patch+=clean[...,None]*(p.skin-patch)
        a.paste(Image.fromarray(patch.astype('uint8')),(92,290))
    p.finish()

    # Project dye along a diagonal so the same bolt turns around the fringe.
    dye=Image.new('RGB',(768,768))
    ImageDraw.Draw(dye).polygon([(116,279),(171,208),(246,164),(201,201),(285,172),
                                 (238,222),(275,208),(175,277),(211,220)],(231,172,150))
    mask=np.asarray(dye)
    paint[mask[:,:,0]>0]=mask[mask[:,:,0]>0]
    Image.fromarray(paint.astype('uint8')).save(F.picture('corvin_hair.png'))

    def tuft(path,r,depth,dyed=False):
        t=np.linspace(0,1,14)
        c=spline(np.array(path,float),t)
        tangent=unit(np.gradient(c,axis=0))
        n=unit(np.cross(tangent,[.72,0,-.69]))
        b=np.cross(tangent,n)
        a=np.arange(10)*np.pi/5
        env=np.interp(t,[0,.22,.44,.65,.85,1],[.56,.93,1,.8,.43,0])
        G=c[:,None]+env[:,None,None]*(n[:,None]*np.cos(a)[None,:,None]*r+b[:,None]*np.sin(a)[None,:,None]*depth)
        if dyed:
            # Flatten the exposed ridges into a common swept surface
            # where the dye crosses the three locks.
            x,y,d=G.transpose(2,0,1)
            along=(x+d)/2
            level=323-.00055*(along+6)**2-.001*(y-215)**2
            lift=np.clip((d-x-140)/125,0,1)*np.interp(y,[110,158,270,340],[0,1,1,0])
            delta=(level-(d-x))*lift*.42
            G[...,0]-=delta
            G[...,2]+=delta
        q=grid_tris(G,wrap_u=True)
        ref=grid_tris(np.broadcast_to(c[:,None],G.shape),wrap_u=True)
        if (np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0])*(q-ref).mean(1)).sum()<0:
            q=q[:,::-1]
        x,y,d=q.transpose(2,0,1)
        uv=np.stack((np.clip(.50*d+.50*x+165,5,490),np.clip(y,5,485)),-1)/768 if dyed else np.full((*x.shape,2),.04)
        tone=.28+1.28*np.maximum(0,np.cos(a+.87))**5
        shade=grid_tris(np.broadcast_to(tone[None,:,None],(*G.shape[:2],1)),wrap_u=True)
        mesh('fringe','Hair',world(q),uv,shade)

    tuft([(57,179,380),(-35,109,318),(-127,90,224),(-210,103,135),(-267,151,75)],34,48)
    tuft([(85,220,363),(-23,161,285),(-147,174,168),(-240,220,81),(-299,314,40)],47,54,True)
    tuft([(94,239,362),(1,203,272),(-119,237,168),(-210,322,106),(-272,430,89)],52,54,True)
    tuft([(97,248,360),(41,228,280),(-67,271,201),(-136,357,163),(-130,458,164)],52,49,True)
    tuft([(110,239,350),(58,251,297),(-2,309,227),(-24,370,197),(-8,424,202)],36,33)
    tuft([(108,230,353),(64,270,281),(39,325,238),(30,365,246)],42,40)
    tuft([(-46,207,370),(-156,263,311),(-207,369,324),(-194,470,334)],49,54)
    tuft([(-66,235,353),(-119,323,282),(-149,424,359),(-116,485,388)],31,27)

    tuft([(60,168,406),(105,201,347),(99,250,304),(79,291,271),(57,331,253)],37,34)
    tuft([(-72,185,392),(-129,226,345),(-164,282,307),(-168,363,296)],45,43)

    # Hood. Each half runs from the turned rim to the centre back.
    hood=np.array([
        # y, opening, rim depth, widest x, depth there, back
        (27,0,399,0,399,399),(30,0,382,28,390,425),(35,0,350,65,406,478),
        (48,0,331,99,427,511),(65,0,316,126,444,546),
        (84,0,291,146,459,563),(105,73,308,164,464,578),
        (152,117,336,182,470,594),(211,145,365,195,483,606),
        (270,161,387,198,490,613),(330,170,421,197,503,619),
        (393,175,446,194,513,609),(449,179,456,196,532,622),
        (492,183,458,208,548,644),(523,185,455,219,556,653),
        (544,184,433,223,547,655),(567,174,403,214,522,639),
        (600,152,372,186,483,591),(631,125,352,147,445,533),
        (664,104,341,108,367,395)],float)
    def section(y,u):
        _,l,d,w,m,h=[np.interp(y,hood[:,0],v) for v in hood.T]
        a=u*np.pi/2
        return np.stack((np.where(u<=1,l+(w-l)*np.sin(a),w*np.sin(a)),
                         y+0*u,np.where(u<=1,m-(m-d)*np.cos(a),m-(h-m)*np.cos(a))),-1)

    for s in (1,-1):
        u=np.linspace(0,2,21)[None,:]
        Y=hood[:,0,None]
        G=section(Y,u)
        G[...,0]*=s
        G[...,1]+=np.clip((Y-470)/164,0,1)*u*9
        G[...,1]-=np.clip((Y-525)/100,0,1)*np.minimum(u,1)*16
        G[...,1]-=np.clip((u-1)*2,0,1)*np.interp(Y,[105,270,393,544,631,664],[0,65,106,53,30,0])*np.sin(u*np.pi/2)
        # Angle the crown seams down towards the nape.
        G[...,1]+=np.interp(Y,[27,48,105,152,211],[0,9,72,50,0])*np.interp(u,[.78,1.6,2],[0,1,.52])
        fold=G[...,1]+abs(G[...,0])*.68
        rear=np.clip((u-1)*2.5,0,1)
        G[...,2]+=np.interp(Y,[211,330,393,449,523,567],[0,14,22,-6,0,0])*rear
        G[...,2]+=np.interp(fold,[230,370,420,466,541,590],[0,26,-18,-14,4,0])*rear
        shade=np.interp(Y,[270,330,393,449,492,544],[1,1,1,.29,.56,1])
        tone=1.4*(1+rear*(shade-1))*np.interp(G[...,1],[490,544,576,632],[1,1,.60,.33])
        tone=grid_tris(tone[...,None],s==1)
        if s==1:
            cloth=G.copy()
        inner=G.copy()
        inner[...,0]*=.91
        inner[...,2]-=18*(u-1)
        inner[...,1]+=np.interp(Y,[30,145,526,664],[16,4,0,-14])
        inner[:6,0,2]=G[:6,0,2]+9
        for g,flip,tone in [(G,s==1,tone),(inner,s!=1,.19),
                            (np.stack((G[:,0],inner[:,0]),1),s!=1,.85),
                            (np.stack((G[-1],inner[-1])),s==1,.57),
                            (np.stack((G[0],inner[0])),s!=1,.8)]:
            mesh('hood','Hood',grid_tris(world(g),flip),tone=tone)
    # Broad folded flap narrows to the centreline over the recessed V.
    angle=np.linspace(0,2*np.pi,24,endpoint=False)
    flap=[]
    for y,w,d,h,drop in [(140,95,492,38,0),(196,143,519,63,18),
                          (269,183,565,96,52),(325,166,597,103,87),
                          (368,117,634,79,65),(405,38,678,27,19),(420,0,701,0,0)]:
        flap.append(np.stack((w*np.sin(angle),y-drop*abs(np.sin(angle)),
                              d+h*np.cos(angle)),-1))
    flap=np.array(flap)
    mesh('peak','Hood',grid_tris(world(flap),wrap_u=True),tone=1.28)

    def band(name,mat,points,width,height,n):
        P,N=sweep(world(points),bar(width*k,height*k,.32),np.asarray(n),crease=42)
        F.add(name,'head',mat,P,N)

    # Turned patch follows the crown.
    # Cut from the same vertices, with the seam turned down into the cloth.
    backing=cloth[2:7,8:21]
    G=backing+np.array([3,-4,4])
    mesh('patch','Patch',grid_tris(world(G),True))
    for a,b in [(G[0],backing[0]),(G[-1],backing[-1]),(G[:,0],backing[:,0]),(G[:,-1],backing[:,-1])]:
        mesh('patch_edge','Patch',grid_tris(world(np.stack((a,b)))),tone=.55)
    for j in [10,14,18]:
        path=np.stack([cloth[5,j]*.6+cloth[6,j]*.4,cloth[6,j],cloth[6,j]*.32+cloth[7,j]*.68])+[6,-5,9]
        band('stitch','Thread',path,16,9,[.82,.51,-.18])
    for s in [1,-1]:
        def seam(t,h):
            y=480-.27*t+h
            return section(y,1+(t-11)/168)*[s,1,1]+[s*2,0,0]
        for t,h in [(np.linspace(-54,54,9),0),(-25+np.linspace(-7,7,4),np.linspace(-26,26,4)),(25+np.linspace(-7,7,4),np.linspace(-26,26,4))]:
            band('stitch','Thread',seam(t,h)+[s*(0 if np.isscalar(h) else 7),0,0],15,10,[s,0,0])

    way=spline(np.array([(101,261,302),(153,279,359),(193,303,434),(202,333,515)],float),np.linspace(0,1,13))
    out=unit(np.stack((np.linspace(.59,1,13),np.zeros(13),np.linspace(.75,.06,13)),-1))
    band('pick_strap','Leather',way,60,17,out)
    for j in (3,10):
        F.add('stud','head','Gold',*dome(world(way[j])+out[j]*k*17,out[j],16*k,11*k,12,3))
    for j,length in [(5,109),(7,97),(9,88)]:
        n=out[j]
        o=world(way[j])+k*25*n
        up=unit([.052 if j == 5 else -.09,1,-.30])
        across=unit(np.cross(up,n))
        for label,r,lo,hi in [('foot',13,18,62),('pick',6,56,length+19)]:
            c=[o+k*up*lo,o+k*up*hi]
            if label=='pick':
                c.extend(c[1]+k*13*(across*(1-np.cos(a))+up*np.sin(a)) for a in np.linspace(.6,5,8))
            F.add(label,'head','Steel',*sweep(np.array(c),round_profile(8)*k*r,n,crease=65))
