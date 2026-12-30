"""Fenn, surveyed on the 430-pixel profile. Coordinates are lateral, down, back."""
import math
import numpy as np
from PIL import Image, ImageFilter
from parts_profile import Profile
from face_drawn import pick, _shift
from parts_props import turned_piece
from kit import grid_tris, unit, corner_normals, spline, frames, sweep, half_round, dome
from hair_paint import columns


def build_head(F, H):
    k = H.s*.103/120
    ratio = 120/134
    skin = (251,178,128)
    identity = [(0,0),(429,429)]
    p = Profile(F.M, 'wall_archer', (196,396,ratio), (209,210),
                H.place((0,.879,0)), k, skin, (53,30,22), (identity,identity))
    # Fit the low ring inside the mail, then incline towards the chin.
    a = np.arange(16)*np.pi/8
    rings = [(248,58,166,279),(284,47,145,272),(308,40,150,268),
             (315,38,162,266),(323,39,166,265),(339,40,171,268),(349,41,180,272),(425,44,186,278)]
    throat = np.array([np.stack([w*np.sin(a),y+0*a,(d+h+(d-h)*np.cos(a))/2],-1)
                       for y,w,d,h in rings])
    q = grid_tris(p.world(throat),True,wrap_u=True)
    tone = np.interp(209+(p.origin[1]-q[...,1])/k,[280,309,323,345],[.42,.54,.84,1])
    F.M.add('neck','neck','Skin',q,corner_normals(q,70),np.full((*q.shape[:2],2),.004),
            col=np.broadcast_to(tone[...,None],q.shape),ao=.5)
    # Horizontal sections. The last three depth marks turn under the ear.
    rows = np.array([
        # y  radius tip base pupil lash temple rear
        (125,45,149,149,156,180,213,267),
        (158,67,118,118,126,149,199,288),
        (181,67,111,111,119,144,193,290),
        (194,65,112,111,117,144,189,289),
        (200,64,115,116,124,151,189,287),
        (207,63,118,123,134,160,191,285),
        (212,63,117,123,134,160,191,282),
        (218,63,114,120,129,155,189,279),
        (227,62,109,117,124,151,187,272),
        (239,60,103,117,124,152,185,263),
        (249,58,96,116,125,153,184,252),
        (255,57,93,115,126,154,183,246),
        (259,56,96,114,126,155,183,240),
        (262,55,104,114,126,155,183,234),
        (265,54,112,114,126,155,183,228),
        (269,53,113,114,126,155,183,221),
        (276,51,110,114,130,156,182,210),
        (279,50,113,116,131,156,181,207),
        (281,49,117,118,131,156,180,205),
        (285,47,114,117,130,155,179,203),
        (289,44,115,118,129,154,177,201),
        (296,39,120,121,131,153,173,192),
        (303,33,118,119,128,148,162,180),
        (311,26,114,116,125,141,151,165),
        (319,20,113,115,121,134,141,150),
        (325,15,116,117,121,128,133,138),
        (330,6,121,122,123,125,126,128),
        (331,.2,124,124,124,124,124,124.2)])
    y,w,r,b,m,o,t,h = rows.T[:,:,None]
    f = np.array([0,.08,.16,.25,.36,.5,.64,.77,.86,.94,1])
    x = w*f
    depth = np.array([np.interp(f,[0,.16,.5,.86,.94,1],[B,B+1,M,O,(T+O)*.5,T])
                      for _,_,_,B,M,O,T,_ in rows])
    depth += (r-b)*np.exp(-(x/np.interp(y,[200,227,255,265],[7,6,8,6]))**2)
    depth -= 6*np.exp(-((x-12)/4)**2-((y-255)/5)**2)
    # The inner sclera turns away behind the bridge when seen edge on.
    depth += np.interp(y,[194,205,214,227],[0,1,1,0])*np.array(
        [0,4,11,10,7,2,-1,1,1,0,0])
    depth[:,1:-1] += .14*np.diff(depth,2,axis=1)
    a = np.linspace(0,np.pi/2,5)[1:]
    X = np.column_stack((x,w*np.cos(a)))
    D = np.column_stack((depth,t+(h-t)*np.sin(a)))
    X = np.column_stack((-X[:,1:][:,::-1],X))
    D = np.column_stack((D[:,1:][:,::-1],D))
    grid = np.stack([X,y+0*X,D],-1)
    # A continuous UV chart indexed by station keeps the jaw return paintable.
    U = np.arange(-14,15)*32+512
    V = (rows[:,0]-125)*4+32
    uv = np.stack(np.meshgrid(U,V),-1)
    p.add('head',grid_tris(p.world(grid),True),grid_tris(uv,True)/1024)
    v,u = np.mgrid[0:880,0:1024]
    Y = (v-32)/4+125
    X,Y,D = pick(grid,np.interp(Y,rows[:,0],np.arange(len(rows))), (u-64)/32).transpose(2,0,1)
    ox = X/ratio
    fy = 396+(Y-209)/ratio
    def fade(a,b,q):
        z = np.clip((q-a)/(b-a),0,1)
        return z*z*(3-2*z)
    side = np.asarray(Image.open(F.picture('drawn/profile_wall_archer.png')).convert('RGB'),float)
    edge = np.interp(fy,[325,354,372,389,406,422,441,456,470,485,500,520,531],
                       [22,36,57,66,66,59,55,58,57,49,37,23,9])
    alpha = fade(0,9,edge-abs(ox))*fade(11,9,abs(u-512)/32)
    # Limit the profile eye to Normal, independently of the cheek mask.
    # Use profile pigment for stubble, freckles and the far end of the brow.
    cheek = fade(124,148,D)*fade(173,154,D)*fade(221,232,Y)*fade(267,249,Y)
    beard = fade(274,294,Y)*fade(116,138,D)
    jaw = np.interp(Y,[277,288,297,311,320,330],[205,201,189,163,147,126])
    profile = pick(side,Y*1024/430,np.minimum(D,jaw-1)*1024/430)
    for i,tile in enumerate(p.atlas):
        src = p.sheet.crop((384*i,0,384*(i+1),768))
        top = src.crop((0,0,384,330))
        if not i:
            first = top
        dx,dy = _shift(first,top) if i else (0,0)
        sample = fy+dy
        if i in (1,2):
            # Match the tip, nostrils, lip edges and chin on the shared mesh.
            marks = ([396,436,441,454,480,497,530] if i==1 else
                     [396,422,428,445,476,496,530])
            aligned = np.interp(Y,[209,255,263,273,297,309,329],marks)
            sample = sample+(aligned-sample)*fade(209,228,Y)*fade(57,31,abs(ox))
        front = pick(np.asarray(src,float),sample,196+ox+dx)
        # Shade the brow and forehead continuously under the fringe.
        temple = fade(201,173,Y)*fade(22,60,abs(ox))
        ground = skin*(1-.62*temple[...,None])
        rgb = ground+(front-ground)*alpha[...,None]
        blend = np.maximum(cheek*.90,beard)
        if i==0:
            eye = fade(38,46,abs(X))*fade(171,162,D)*fade(196,201,Y)*fade(225,216,Y)
            brow = fade(122,132,D)*fade(170,158,D)*fade(176,185,Y)*fade(201,195,Y)
            blend = np.maximum(blend,np.maximum(.72*eye,.82*brow))
        rgb += (profile-rgb)*blend[...,None]
        # Recover ink lost to texture filtering at the lids and beard.
        rgb = rgb+(rgb-154)*.12
        paint = Image.fromarray(np.uint8(np.clip(rgb,0,255)))
        tile.paste(paint.filter(ImageFilter.UnsharpMask(3,135,4)))
        tile.paste(skin,(0,0,32,32))
        tile.paste((47,40,44),(0,900,128,1024))
        tile.paste(p.side.crop((180,180,260,300)),(400,890))
    # Map the sculpted ear into its own patch below the chin.
    p.ears([(205,61,4,201,222),(215,66,11,196,238),(228,69,12,196,242),
            (242,68,11,198,237),(254,65,10,199,229),(267,61,8,201,218),
            (271,59,4,205,214)],10)
    for part in F.M.parts[-2:]:
        part['uv'][...,1] += (890-445-180)/1024
    p.finish()

    # Continuous dark roots behind the curls. Recess the forehead and ears.
    p.volume('roots',[(120,-53,53,156,267),(154,-76,76,136,300,6),
                      (184,-81,81,136,306,42),(209,-79,79,164,309,50),
                      (238,-69,69,200,300,26),(264,-66,66,221,292),
                      (287,-57,57,226,284),(304,-36,36,237,273)],
             n=20,mode=(12,12),tint=.025)
    light = ('#241410','#673824','#eb9e60','#bd7850')
    mid = ('#1c100d','#49281c','#b96c41','#814729')
    deep = ('#140e0d','#2c1915','#864734','#553021')
    columns(F.picture('wall_archer_hair.png'),[light,mid,deep,mid,light,deep,mid,light],
            lines=17,contrast=.28)

    def curl(path,w,h,strip,normal,steps=11):
        t = np.linspace(0,1,steps)
        c = spline(p.world(path),t)
        if steps>4:
            # Round abrupt turns without changing the two end points.
            curve = np.broadcast_to(p.world(path),(steps,len(path),3))
            while curve.shape[1]>1:
                curve = curve[:,:-1]+t[:,None,None]*np.diff(curve,axis=1)
            c = .58*c+.42*curve[:,0]
        _,n,b = frames(c,normal)
        a = np.arange(5)*2*np.pi/5
        env = np.interp(t,[0,.22,.46,.69,.85,.96,1],[.65,1,.92,.57,.23,.062,.004])
        g = c[:,None]+k*env[:,None,None]*(w*b[:,None]*np.sin(a)[None,:,None]+
                                           h*n[:,None]*np.cos(a)[None,:,None])
        tex = np.stack(np.meshgrid((strip+.5+.46*np.sin(a))/8,.015+.97*t),-1)
        q = grid_tris(g,wrap_u=True)
        uv = grid_tris(tex,wrap_u=True)
        ref = grid_tris(np.broadcast_to(c[:,None],g.shape),wrap_u=True)
        if (np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0])*(q-ref).mean(1)).sum()<0:
            q,uv = q[:,::-1],uv[:,::-1]
        F.add('curl','head','Hair',q,corner_normals(q,115),uv,ao=.48)

    # Fine beard points cross the lower silhouette in profile and head-on.
    for j in range(-5,6):
        x = j*3.5
        d = 114+.057*x*x
        y = 331-.024*x*x
        curl([(x*.7,y-16,d+3),(x,y-5,d+.5),(x*.94,y+.6+(j%3),d+5)],
             2.0,1.25,1 if j%2 else 3,(.035*x,0,1),steps=4)
    for s in (-1,1):
        def locks(path,w,h,strip,z=.18):
            path = [(s*x,y+(max(x-70,0)/60)**2*(3 if s>0 else -3),d) for x,y,d in path]
            curl(path,w,h,strip,(s,0,z))
        # S-shaped sideburn and small inner hook in front of the ear.
        locks([(57,166,168),(68,202,189),(66,228,182),(56,254,176),(53,271,181),(55,281,194)],12,9,4)
        locks([(64,179,184),(74,207,201),(71,233,201),(63,259,188)],13,9,1)
        locks([(59,176,157),(66,210,181),(61,226,172),(54,241,161),(54,249,162)],5,5,3)
        # Lifted fringe, then two layers sweeping back past the ear.
        locks([(15,140,130),(55,173,151),(84,201,188),(111,224,211),(116,225,245)],18,13,0,.83)
        locks([(56,150,172),(86,188,203),(106,210,236),(123,230,268),(129,219,298)],22,14,3,.55)
        locks([(72,169,192),(92,203,221),(112,230,246),(130,263,281),(130,243,302)],18,15,4)
        locks([(72,173,228),(97,206,255),(111,237,286),(125,260,320),(132,260,349),(139,246,361)],24,15,1,-.25)
        locks([(66,175,246),(93,213,285),(100,237,318),(105,244,348)],17,13,2,-.4)
        locks([(65,207,234),(78,246,260),(88,272,285),(104,295,317),(120,300,335),(120,284,349)],22,16,6,-.45)
        locks([(64,222,232),(80,254,257),(87,277,282),(92,299,291),(99,309,305)],17,15,3)
        locks([(54,222,227),(65,257,242),(65,282,239),(69,298,230),(81,300,217) if s>0 else (87,311,203)],13,13,1)
        locks([(53,227,253),(68,266,258),(76,297,253),(74,320,262),(90,332,283)],17,14,5,-.4)
        # Staggered layers over the nape, with wider roots under the brim.
        for i in range(3):
            angle = .19+i*.39
            def rear(r,y,turn=0):
                return (r*math.sin(angle+turn),y,216+r*math.cos(angle+turn))
            locks([rear(66,163),rear(89,211),rear(102,244,.04),rear(112,271,.15),
                   rear(121,282-i*5,.28),rear(130,276-i*6,.38)],22,14,[3,2,1][i],-1)
            locks([rear(67,218),rear(85,257,.06),rear(81,291,.09),
                   rear(87,316-i*3,.02),rear(86,336-i*6,-.09)],18,14,[2,1,5][i],-1)
    curl([(47,163,143),(79,194,165),(113,214,183),(130,231,193),
          (135,249,201),(127,261,207)],11,7,4,(.5,0,1))
    curl([(-66,196,204),(-89,229,232),(-115,244,250),(-132,263,256),
          (-134,281,246),(-126,292,236)],13,9,4,(-.6,0,1))
    # Loose strands swept forward on his right.
    curl([(-17,152,135),(-44,180,111),(-65,206,101),(-94,218,88),(-110,216,94),(-118,201,99)],
         10,7,4,(-.65,0,1))
    curl([(-37,149,142),(-65,188,125),(-94,224,105),(-128,241,84),(-137,234,75)],
         14,9,1,(-.55,0,1))
    curl([(-29,156,267),(-12,223,310),(6,260,314),(5,295,314),(-4,336,307)],21,14,3,(0,0,-1))

    # Kettle helm. Turn the underside back through the rolled rim.
    hub = p.world((0,155,224))
    axis = unit(np.array([0.,1.,-.216]))
    across = np.array([1.,0.,0.])
    forward = np.cross(across,axis)
    def radial(a):
        return across*np.sin(a)+forward*np.cos(a)
    def spin(name,rows,count,mat='Steel',tint=1):
        start = len(F.M.parts)
        turned_piece(F,name,'head',mat,np.array(rows)*k,hub,axis,count,crease=36)
        piece = F.M.parts[start]
        piece['col'] = np.full_like(piece['P'],tint)
        return piece
    rim = spin('brim',[(111,-3),(155,-17),(187,-33),(200,-44),(203,-43),
                       (203,-39),(189,-28),(158,-12),(122,0),(113,1)],44)
    rel = (rim['P']-hub)/k
    roll = fade(115,203,np.hypot(rel@forward,rel@across))
    lateral = rel@across/203
    length = rel@forward/203
    rim['P'][...,0] *= 1-.16*roll
    rim['P'][...,1] += k*roll*(6*lateral**2-4*length)
    rim['N'] = corner_normals(rim['P'],40)
    rim['col'] *= np.where(rim['N']@axis<-.2,.075,1.)[...,None]
    # Deep shaded return. Its swatch repeats on all four expression tiles.
    lining = spin('lining',[(111,-6),(150,-22),(179,-36),(196,-44),(201,-43)],44,mat='Skin',tint=1)
    lining['uv'] = np.broadcast_to([.0625,.9375],(*lining['P'].shape[:2],2)).astype(np.float32)
    lining['col'] *= [.84,.87,.93]
    q = (lining['P']-hub)/k
    lining['P'][...,0] *= 1-.16*fade(115,203,np.hypot(q@forward,q@across))
    radius = np.hypot(q@forward,q@across)
    end = (q@forward)/radius
    drop = np.interp(radius,[111,150,179,196,201],[0,29,24,11,0])
    lining['P'][...,1] += k*(6*(q@across/203)**2-4*(q@forward/203)
                              -drop*(end**2.0)*np.where(end>0,.93,1.23))
    lining['N'] = corner_normals(lining['P'],50)
    bowl = spin('bowl',[(119*math.cos(a),116*math.sin(a)) for a in np.linspace(0,1.57,11)],32)
    bowl['col'] *= (.66+.34*fade(24,88,(bowl['P']-hub)@axis/k))[...,None]
    band = spin('band',[(116,-2),(124,0),(124,4),(121,5),(118,26),(120,27),(119,31),(113,31)],36,tint=.53)
    level = (band['P']-hub)@axis/k
    band['col'] *= np.where((level>4.5)&(level<26.5),.75,1.6)[...,None]
    # Give the rolled edge a separate value from the shaded crown.
    rim['col'] *= (.62+.38*roll[...,None])
    for a in np.arange(10)*np.pi/5:
        n = radial(a)+axis*.15
        c = hub+k*(radial(a)*119+axis*15)
        q,_ = dome(c,n,11*k,8*k,10,3)
        F.add('boss','head','Gold',q,unit(q-c),col=np.full_like(q,[1,.78,.29]))
    for a in np.arange(6)*np.pi/3:
        n = np.array([radial(a)*math.cos(b)+axis*math.sin(b) for b in np.linspace(.25,1.48,9)])
        F.add('rib','head','Steel',*sweep(hub+k*n*[119,116,119],half_round(4*k,1.8*k,3),n))
    spin('finial',[(16,112),(18,116),(22,122),(22,126),(16,127),(12,134),(6,138),(.1,139)],18,'Gold')
