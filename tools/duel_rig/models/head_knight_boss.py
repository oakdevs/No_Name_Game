"""Captain Vael. Survey in 650px portrait coordinates, x lateral, y down, d back."""
import numpy as np
from PIL import Image
from parts_profile import Profile, HERE, pick, _shift
from kit import grid_tris, corner_normals, frames, spline, unit
from surfaces import facing


def build_head(F, H):
    scale = .00062
    origin = H.place((0, .898, 0))
    knots = [(0, 0), (650, 430)]
    p = Profile(F.M, 'captain_vael', (205, 449, 1), (330, 218), origin, scale,
                (245, 171, 126), (113, 84, 113), (knots, knots))
    # Stations at the ridge, inner orbit, pupil, canthus, temple and rear.
    rows = [
        (158,44,191,191,196,211,244,300),
        (198,83,146,146,155,184,241,343),
        (230,97,128,128,136,170,237,356),
        (260,100,122,122,132,167,239,364),
        (285,100,119,119,130,164,240,365),
        (305,98,117,117,128,161,240,363),
        (317,96,116,118,131,167,240,361),
        (324,95,119,128,145,181,239,358),
        (331,95,124,131,150,183,239,355),
        (337,95,124,130,148,182,239,352),
        (345,95,120,126,140,174,238,347),
        (358,94,112,124,135,170,238,337),
        (369,93,105,123,135,170,238,329),
        (377,91,100,123,136,170,237,321),
        (381,90,99,123,136,171,236,315),
        (385,89,102,122,136,171,235,308),
        (390,88,112,121,136,171,234,300),
        (395,86,118,121,136,172,234,292),
        (403,84,120,122,137,173,233,282),
        (410,82,119,122,138,174,232,274),
        (414,80,123,125,142,176,230,267),
        (417,78,128,129,144,178,228,261),
        (423,73,125,126,141,175,221,253),
        (427,69,127,128,141,174,216,247),
        (433,63,131,132,143,171,208,238),
        (440,56,132,133,142,166,201,225),
        (451,45,131,132,139,159,186,204),
        (459,37,132,132,137,153,175,190),
        (465,29,134,134,138,149,165,178),
        (470,19,139,139,141,147,155,165),
        (473,2,147,147,148,149,150,151)]
    y,w,r,b,m,o,t,h = np.array(rows,float).T[:,:,None]
    f = np.array([0,.065,.13,.21,.3,.4,.5,.6,.7,.8,.87,.93,.975,1])
    x = w*f
    d = np.where(f<.5,b+(m-b)*(f*2)**1.6,
                 np.where(f<.84,m+(o-m)*(f-.5)/.34,o+(t-o)*np.maximum(0,(f-.84)/.16)**1.85))
    d += (r-b)*np.exp(-(x/np.interp(y,[320,340,377,390,398],[12,7,10,8,18]))**2)
    d -= 6*np.exp(-((x-12)/6)**2-((y-386)/5)**2)
    # Hold the orbital wall nearly vertical through the eye and brow.
    # The nasal ridge and cheek still turn independently above and below.
    orbit = np.interp(x,[0,6,12,20,29,39,48,58,67,76,83,89,96,100],
                         [119,122,128,139,145,150,156,164,173,183,194,210,237,245])
    mix = np.interp(y,[260,285,303,345,369,385],[0,.55,1,1,.15,0])
    d += (orbit-d)*mix*np.clip(x/12,0,1)
    # Round the muzzle out to the mouth corners and turn the cheek
    # toward the ear early enough to carry the scar into the front view.
    d += np.exp(-((y-414)/20)**2)*np.interp(f,[0,.16,.43,.7,1],[0,5,13,8,0])
    d += np.exp(-((y-401)/50)**4)*np.interp(f,[0,.43,.64,.8,.93,1],[0,0,9,16,10,0])
    a = np.linspace(0,np.pi/2,5)[1:]
    X = np.c_[x,w*np.cos(a)]
    D = np.c_[d,t+(h-t)*np.sin(a)]
    mirror = lambda q,s: np.c_[s*q[:,1:][:,::-1],q]
    grid = np.stack([mirror(X,-1),np.broadcast_to(y,mirror(X,1).shape),mirror(D,1)],-1)
    # A continuous chart with extra texels around the cheek, where front
    # projection alone would reduce the burn to a sliver.
    u = np.linspace(12,820,grid.shape[1])
    v = 40+(y[:,0]-158)*2.18
    uv = np.stack(np.meshgrid(u,v),-1)
    p.add('portrait',grid_tris(p.world(grid),True),grid_tris(uv,True)/1024)
    yy,xx = np.mgrid[30:755,0:832]
    X,Y,D = pick(grid,np.interp(yy,v,np.arange(len(v))),
                 (xx-12)/(u[1]-u[0])).transpose(2,0,1)
    A = abs(X)
    fade = lambda z: np.clip(z,0,1)[...,None]
    side = np.asarray(Image.open(HERE/'drawn/profile_captain_vael.png').convert('RGB'),float)
    sample = lambda y,d: pick(side,y*1024/650,d*1024/650)
    burn = sample(Y,D+7*fade((228-D)/42)[...,0])
    skin = np.array(p.skin)*(1-.19*fade((Y-390)/80))*(1-.14*fade((D-180)/90))
    edge = np.interp(Y,[218,235,265,302,332,355,385,410,430,450,470,473],
                     [14,57,86,91,90,88,85,80,67,46,21,9])
    weight = fade((edge-A)/11)*fade((230-D)/40)*fade((u[-5]-abs(xx-416)-416)/25)
    scar = fade((D-138)/23)*fade((Y-333)/10)*fade((275-D)/18)*fade(X/13)
    scar *= fade((D-142)/18)*fade((np.interp(Y,[336,380,413,443,469,474],[240,261,253,219,159,148])-D)/10)
    for i,tile in enumerate(p.atlas):
        cell = p.sheet.crop((384*i,0,384*(i+1),768))
        top = cell.crop((0,0,384,370))
        if not i: first = top
        dx,dy = _shift(first,top) if i else (0,0)
        front = pick(np.asarray(cell,float),449+Y-330+dy,205+X+dx)
        # Exclude stray hair, the front scar and the outline of the jaw.
        use = weight.copy()
        use *= 1-fade((Y-342)/14)*fade((X-49)/16)
        use *= 1-fade((Y-343)/10)*fade((A-55)/15)
        use *= fade((Y-257)/20)*fade((Y-268-(A-60)*.65)/13)
        use *= 1-fade((Y-393)/20)*fade((A-edge+20)/15)
        color = skin+(front-skin)*use
        if i == 1:
            color += (skin-color)*fade((16-A)/9)*fade((Y-328)/8)*fade((359-Y)/8)
        if i == 0:
            # Register the profile lash and iris on both orbital walls.
            mask = fade((Y-305)/9)*fade((351-Y)/8)*fade((D-132)/11)*fade((201-D)/10)
            color += (sample(Y,D)-color)*mask
        color += (burn-color)*scar*fade((burn[...,0]-burn[...,2])/52)
        # Keep the skin continuous on the far side of the jaw.
        color += (skin-color)*fade((abs(xx-416)-295)/45)
        tile.paste(Image.fromarray(np.uint8(np.clip(color,0,255))),(0,30))
        ey,ed = np.mgrid[300:410,245:330]
        ear = sample(ey,ed)
        ear = np.where((ear[...,0]>ear[...,2]*1.23)[...,None],ear,[177,85,57])
        tile.paste(Image.fromarray(np.uint8(ear)),(465,745))
        tile.paste((90,63,89),(880,880,920,920))
    p.ears([(310,101,3,284,296),(315,105,8,274,304),(327,108,12,267,311),
            (340,108,13,264,314),(355,106,13,261,311),(368,103,12,258,302),
            (382,97,10,258,289),(392,91,6,262,277)],12)
    p.neck(.046,.046,-.034,.854,.97)

    # Comb the highlights along each swept section. The swatch repeats
    # around the circumference so the backs of the locks have their own light.
    V,U = np.mgrid[:1024,:512]/np.array([1023,512])[:,None,None]
    phase = U*2*np.pi
    q = np.sin(phase+.12*np.sin(7*V))
    light = .97-.48*q*q+.22*np.exp(-((q+.26)/.26)**2)
    light += .046*np.cos(phase*8+3*np.sin(6*V))+.017*np.cos(phase*16+6*V)
    light += .40*np.exp(-((np.cos(phase)-.1-.19*np.sin(8*V))/.36)**2)
    light += .33*np.exp(-((V-.32-.055*q)/.09)**2)*(1-q*q)
    light *= np.interp(V,[0,.18,.4,.7,1],[.68,1,1,.83,.55])
    pigment = light[...,None]*[182,150,177]+[0,0,6]
    Image.fromarray(np.uint8(np.clip(pigment,0,255))).save(F.picture('knight_boss_hair.png'))

    def strand(name, path, normal, tone=1, steps=13, sides=8, tail=False):
        # Control points carry both half-width and relief.
        ts = np.linspace(0,1,steps)
        data = spline(path,ts)
        c = p.world(data[:,:3])
        _,n,b = frames(c,normal)
        ang = np.linspace(0,2*np.pi,sides+1)
        radius = np.maximum(.1,data[:,3:])*scale
        ring = c[:,None]+(b*radius[:,:1])[:,None]*np.sin(ang)[:,None]+(n*radius[:,1:])[:,None]*np.cos(ang)[:,None]
        uv = np.stack(np.meshgrid(ang/(2*np.pi),.01+.98*ts),-1)
        P = grid_tris(ring)
        ref = grid_tris(np.broadcast_to(c[:,None],ring.shape))
        flip = np.sum(np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0])*(P.mean(1)-ref.mean(1)))<0
        P = grid_tris(ring,flip)
        extra = {}
        if tail:
            extra['share'] = .95*np.clip((grid_tris(uv,flip)[...,1]-.04)/.38,0,1)
        F.M.add(name,'dyn:tail0' if tail else 'head','Hair',P,corner_normals(P,95),
                grid_tris(uv,flip),np.full_like(P,tone),ao=.36,**extra)

    # Crown base under the swept ridges.
    p.volume('cap',[(141,-25,25,210,290),(155,-63,63,168,339),(181,-95,95,136,376),
             (210,-112,112,126,401),(234,-121,121,139,412,45),
             (260,-126,126,173,419,69),(284,-125,125,202,423,70),
             (309,-118,118,241,422,60),(338,-105,105,276,414,47),
             (368,-94,94,282,405,40),(395,-78,78,290,381,23),
             (419,-53,53,305,363,14),(439,-24,24,324,351),(453,-2,2,342,346)],
             24,mode=(900,900))
    p.finish()
    front = (0,0,1)
    # Widow's peak and the swept fringe on his right.
    strand('part',[(0,257,125,1,1),(12,211,138,31,28),(18,173,183,33,30),
           (19,157,249,27,24),(4,193,345,16,11)],(1,0,0),1.14,16,10)
    strand('quiff',[(0,256,127,1,1),(-15,202,117,31,30),(-55,164,126,36,34),
           (-89,151,152,27,25),(-99,124,187,14,13),(-74,104,222,.2,.2)],front,1.22,18,10)
    strand('quiff',[(-2,252,130,2,2),(-43,207,118,29,25),(-100,187,128,33,28),
           (-142,175,160,20,18),(-116,153,199,.2,.2)],front,1.04,16)
    strand('fringe',[(0,257,126,.3,.3),(-50,215,107,30,26),(-110,215,133,32,26),
           (-162,243,122,22,18),(-190,281,145,.2,.2)],front,1.09,16)
    strand('fringe',[(-8,245,129,6,8),(-62,227,108,26,26),(-125,257,87,31,30),
           (-158,300,78,21,18),(-181,342,101,.2,.2)],front,1.06,17,10)
    strand('fringe',[(-30,228,136,7,8),(-98,244,137,27,23),(-128,303,201,23,19),
           (-135,354,211,15,14),(-116,389,229,.2,.2)],front,.87,15)
    strand('temple',[(84,277,202,3,4),(106,253,242,19,16),
           (118,257,283,22,18),(100,271,337,17,17),(85,266,384,.2,.2)],(1,0,0),1.26,14)
    for s in (1,-1):
        def side(points,tone=1,steps=13):
            strand('sweep',[(s*x,*q) for x,*q in points],(s,0,.13),tone,steps-2)
        side([(9,251,129,.2,.2),(46,208,159,35,35),(70,167,222,38,35),
              (57,164,286,28,26),(12,182,352,9,9)],1.02,16)
        side([(29,246,144,.2,.2),(78,213,202,32,34),(99,205,266,33,30),
              (72,209,332,25,22),(26,183,368,8,7)],1.08,15)
        side([(57,240,167,.3,.3),(97,240,231,24,19),(113,248,302,31,23),
              (84,238,365,24,20),(27,184,375,5,5)],.77)
        side([(85,269,186,.2,.2),(112,262,240,31,26),(119,268,302,31,27),
              (99,273,357,17,16),(73,259,390,.3,.3)],1.03,15)
        side([(84,284,206,.2,.2),(103,298,252,17,17),(108,287,297,18,16),
              (85,280,345,12,13),(68,254,372,.3,.3)],.68,11)
        side([(88,267,239,9,9),(98,305,246,20,14),(99,345,244,15,10),
              (84,378,230,.2,.2)],.75,11)
        side([(92,305,264,10,8),(104,315,324,25,20),(86,303,378,25,19),
              (58,253,398,20,15),(27,180,379,7,7)],.63)
        side([(91,331,288,5,4),(98,347,344,24,17),(78,324,388,25,18),
              (48,264,402,21,15),(23,181,378,7,6)],.55)
        side([(62,275,386,10,9),(81,343,365,30,24),(91,386,319,25,20),
              (130,433,308,.3,.3)],.5)
        side([(44,256,397,8,7),(63,335,386,27,24),(72,396,338,24,20),
              (102,450,329,.2,.2)],.46)
    # The band lies on a rising axis, normal to the bundle at the tie.
    axis = unit(np.array([0,.74,-.67]))
    up = unit(np.array([0,.67,.74]))
    center = p.world((0,160,354))
    ang = np.arange(24)*np.pi/12
    radial = np.cos(ang[:,None])*up+np.sin(ang[:,None])*[1,0,0]
    def band(mat, section):
        G = np.array([center+scale*(axis*(h+24*np.sin(ang[:,None])**2-10)+radial*r) for h,r in section])
        P = grid_tris(G,wrap_u=True)
        P = facing(P,grid_tris(np.broadcast_to(radial,G.shape),wrap_u=True))
        F.add('tail_band','head',mat,P,corner_normals(P,55))
    band('Dark',[(-24,58),(24,58)])
    for s in [-22,22]:
        band('Gold',[(s-5,52),(s-5,60),(s-3,62),(s+3,62),(s+5,60),(s+5,52)])
    F.gem('tail_gem','head','Ruby',center+(up*59-axis*9)*scale,up,axis,.012,.010,.005,
          setting='Gold',setting_w=.003)
    for sign in (-1,1):
        # Enamel triangle inset in a raised bezel on each flank of the band.
        corners = np.array([[0,19],[-21,-13],[21,-13]])+np.array([10,12])
        def plaque(factor, height):
            a,b = corners.T*factor
            pts = center+scale*(up*a[:,None]+axis*b[:,None]+(height-a*a/110)[:,None]*[sign,0,0])
            return pts
        rim = plaque(1,63)
        base = plaque(1,44)
        face = plaque(.74,64)
        normal = np.array([sign,0,0])
        lip = grid_tris(np.array([rim,base]),wrap_u=True)
        lip = facing(lip,lip-center-normal*52*scale)
        gold = np.concatenate([lip,facing(rim[None],normal+np.zeros_like(rim[None]))])
        F.add('bezel','head','Gold',gold,corner_normals(gold,40))
        apex = center+(normal*68+up*10+axis*12)*scale
        tri = np.array([[a,b,apex] for a,b in zip(face,np.roll(face,1,axis=0))])
        tri = facing(tri,tri*0+normal)
        F.add('enamel','head','Ruby',tri,corner_normals(tri,5))

    def tail(path,tone,steps=20):
        strand('ponytail',path,(1,0,0),tone,steps-3,10,True)
    # Interlace the locks in rear projection while keeping their side arcs.
    tail([(0,160,357,55,56),(4,99,419,46,61),(23,85,479,36,63),
          (28,136,547,35,57),(3,210,590,23,31),(-26,281,596,.2,.2)],1.09,24)
    tail([(0,158,356,42,50),(19,126,439,42,58),(15,152,510,46,59),
          (0,221,546,40,50),(-36,296,570,26,30),(-44,365,566,.2,.2)],1.02,25)
    tail([(0,160,361,37,44),(-38,161,446,53,52),(-68,245,518,54,48),
          (-60,340,514,38,44),(-35,411,508,25,31),(-33,455,543,18,21),
          (-18,474,589,.2,.2)],.82,24)
    tail([(0,161,361,32,32),(0,211,418,36,42),(21,300,441,50,51),
          (43,413,445,36,47),(50,482,452,29,35),(24,535,463,.2,.2)],.54)
    tail([(0,161,358,31,36),(4,207,443,42,52),(16,301,488,50,60),
          (30,410,482,52,54),(-5,518,499,47,49),(-12,580,482,27,31),
          (12,627,459,.2,.2)],.83,27)
    tail([(6,161,363,32,36),(38,180,450,45,41),(48,251,525,42,39),
          (24,342,541,41,43),(-26,411,541,34,37),(-57,466,513,21,24),
          (-62,509,504,.2,.2)],1.04,26)
    tail([(18,158,368,29,24),(62,186,444,37,35),(83,266,499,43,37),
          (84,343,495,41,34),(75,425,478,26,26),(46,508,492,.3,.3)],.87,22)
