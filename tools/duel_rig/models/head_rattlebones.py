"""Rattlebones skull and folded hood. Survey in pixels of the 540px profile."""
from pathlib import Path
import numpy as np
from PIL import Image
from face_drawn import pick
from kit import grid_tris, corner_normals


def build_head(F, H):
    drawn = Path(__file__).parent / 'drawn'
    faces = np.asarray(Image.open(drawn/'faces_skeleton.png').convert('RGB'), float)
    side = np.asarray(Image.open(drawn/'profile_rattlebones.png').convert('RGB'), float)
    tiles = [Image.new('RGB', (1024, 1024), (230, 200, 162)) for _ in range(4)]
    scale = H.s * .103 / 153

    def add(name, g, uv, reverse=True):
        xyz = H.place((0, .879, .0)) + (g-[0,235,238])*[scale,-scale,-scale]
        p = grid_tris(xyz, reverse)
        F.add(name, 'head', 'Skin', p, corner_normals(p, 110),
              grid_tris(uv, reverse)/1024, ao=.18)

    def patch(tile, rgb, x, y):
        im = Image.fromarray(np.clip(rgb,0,255).astype('uint8'))
        tile.paste(im,(x,y))

    # Height, width, centre, nasal margin, pupil, orbit, side, back.
    rows = [
        (74,2,212,213,214,215,216,220),
        (86,33,173,179,197,218,242,275),
        (105,51,152,157,178,210,239,303),
        (130,71,134,138,161,206,239,316),
        (160,90,122,126,146,193,233,323),
        (190,104,115,119,143,182,223,322),
        (205,108,106,114,139,179,211,316),
        (216,106,100,111,144,183,212,310),
        (225,102,99,114,156,191,218,306),
        (232,100,102,121,162,195,219,304),
        (239,99,108,127,163,196,219,301),
        (244,100,120,134,162,194,214,298),
        (253,104,110,132,157,189,211,288),
        (260,111,111,133,154,184,202,275),
        (267,109,113,133,153,177,200,266),
        (276,101,116,132,156,187,203,253),
        (284,89,118,131,159,182,201,242),
        (290,78,118,125,147,185,210,235),
        (300,72,116,121,139,185,212,231),
        (308,69,114,117,137,184,211,228),
        (314,68,113,116,135,184,210,227),
        (324,67,113,116,135,183,209,226),
        (329,67,115,118,138,184,208,226),
        (333,67,114,117,136,183,207,227),
        (343,68,115,118,138,182,206,228),
        (348,68,117,121,142,184,204,226),
        (355,67,117,122,145,177,198,212),
        (365,61,114,119,140,157,169,181),
        (376,48,111,114,126,141,150,155),
        (383,36,115,117,123,131,137,141),
        (388,20,121,123,126,130,132,134),
        (389,0,126,126,126,126,126,126)]
    y,w,c,n,e,o,t,b = np.array(rows,float).T[:,:,None]
    a = np.linspace(0,np.pi/2,7)[1:]
    f = np.linspace(0,1,17)
    x = w*np.r_[f,np.cos(a)]
    d = np.column_stack([np.interp(f,[0,.18,.48,.84,.94,1],r)
                         for r in np.hstack((c,n,e,o,.63*o+.37*t,t))]).T
    d[:,1:-1] = .2*d[:,:-2]+.6*d[:,1:-1]+.2*d[:,2:]
    d = np.column_stack((d,t+(b-t)*np.sin(a)))
    # Continuous oblique orbital wall so both projections see the full socket.
    orbit = np.clip((y-178)/26,0,1)*np.clip((273-y)/18,0,1)*np.clip((.99-np.r_[f,np.cos(a)])/.14,0,1)
    orbit[:,17:] = 0
    target = np.interp(x,[0,9,18,50,81,100],[100,111,134,162,191,211])
    target += (c-100)*np.clip(1-x/34,0,1)
    d += orbit*(target-d)
    half = np.stack((x,y+0*x,d),-1)
    skull = np.concatenate((half[:, :0:-1]*[-1,1,1],half),1)
    v,u = np.indices(skull.shape[:2])
    add('head', skull, np.stack((256+10*(u-22),40+30*v),-1))

    # Bake the two projections through the very same cross sections.
    v,u = np.mgrid[-8:940,-230:231]
    x,y,d = pick(skull,v/30,22+u/10).transpose(2,0,1)
    edge = np.abs(u)/160
    clip = lambda q: np.clip(q,0,1)
    profile = pick(side,y*1024/540,d*1024/540)
    # Sample the profile outside the frontal features.
    for i,tile in enumerate(tiles):
        fy = np.interp(y,[75,160,235,277,328,389],
                       [222,284,354,397,445,[494,500,518,494][i]])
        if i==2:
            fy = np.interp(y,[75,160,235,277,328,389],[222,284,350,385,443,518])
        fx = 195.5 + 384*i + x*.917
        front = pick(faces,fy,fx)
        # Keep the side plane of the mandible, but let each expression
        # travel around the brow and through the full arch of the teeth.
        mix = clip((edge-.53)/.31)
        if not i:
            mix = np.maximum(mix,clip((edge-.35)/.23)*clip((y-176)/32)*clip((271-y)/16))
        mix = np.maximum(mix,clip((edge-.28)/.23)*clip((y-283)/21)*clip((365-y)/19))
        moving = clip((y-155)/30)*clip((275-y)/17)
        if i:
            mix *= 1-moving*clip((1.03-edge)/.18)
        if i==2:
            mix *= 1-clip((y-256)/18)*clip((385-y)/12)*clip((1.02-edge)/.16)
        mix = np.maximum(mix,clip((edge-.95)/.07))
        paint = front+(profile-front)*mix[...,None]
        ax = np.abs(x)
        socket = clip((y-170)/21)*clip((271-y)/15)*clip((.99-edge)/.12)
        if i==0:
            # Circular pupil on the diagonal wall.
            radius = np.hypot(ax-50,y-235)
            front += (pick(side,(235+(y-235)*1.04)*1024/540,
                           (162+(ax-50)*1.04)*1024/540)-front)*clip((16-radius)/6)[...,None]
        paint += (front-paint)*socket[...,None]
        nose = clip((y-243)/9)*clip((299-y)/11)*clip((34-ax)/10)
        # Keep the central septum light, including the profile silhouette.
        paint += (front-paint)*nose[...,None]
        rim = clip((np.interp(y,[253,260,278,288],[7.5,6,4,6])-ax)/2.2)*clip((y-248)/8)*clip((290-y)/7)
        paint += ([255,227,201]-paint)*rim[...,None]
        if i==0:
            # Use the profile on the outer wall only.
            blend = socket*clip((ax-68)/14)*.38
            paint += (profile-paint)*blend[...,None]
        # Keep the reflected red of the cloth out of the temporal bone.
        temple = clip((edge-.84)/.13)*clip((250-y)/25)*clip((y-114)/25)
        paint += (profile-paint)*temple[...,None]
        fade = clip((d-205)/31)*clip((y-275)/15)+clip((d-238)/30)
        paint *= (1-.89*clip(fade))[...,None]
        # The forehead sits in the shadow of the overhanging hem.
        shade = clip((126+.79*np.abs(x)-y)/32)
        paint *= (1-.48*shade)[...,None]
        paint *= (1-.30*clip((125-d)/10)*clip((y-249)/8)*clip((291-y)/8))[...,None]
        patch(tile,paint*1.07,26,32)

    # Dark inner collar extending from the occiput inside the metal ring.
    phi = np.linspace(0,2*np.pi,17)
    throat = np.array([np.column_stack((w*np.sin(phi),0*phi+y,d-r*np.cos(phi)))
                       for y,w,d,r in [(299,31,234,41),(348,47,238,57),(393,48,235,54),(423,44,228,49)]])
    add('throat',throat,np.full_like(throat[:,:,:2],505))
    for tile in tiles:
        tile.paste((22,15,19),(493,480,517,530))

    # Sections from the turned edge through the cheek fold to the dorsal
    # ridge. The last four columns turn under the overhanging peak.
    # rim x,y,d / fullest x,y,d / rear y,d / lateral reach at rear
    cloth = np.array([
        (0,96,114, 0,43,207, 25,295,0),
        (21,110,133, 34,61,209, 29,342,23),
        (50,133,171, 67,81,231, 45,388,50),
        (78,167,198, 96,113,257, 74,432,73),
        (99,200,218, 117,147,286, 112,463,81),
        (113,233,234, 129,185,307, 155,478,65),
        (125,263,247, 140,231,319, 167,461,66),
        (137,286,257, 153,262,323, 181,439,79),
        (151,310,264, 168,296,334, 214,434,96),
        (157,321,264, 177,316,338, 248,435,107),
        (152,341,260, 174,339,345, 284,439,112),
        (139,361,251, 159,355,343, 307,461,122),
        (117,382,238, 143,372,336, 338,468,121),
        (91,405,224, 125,390,325, 367,457,106),
        (63,428,209, 111,408,306, 401,428,85),
        (30,452,186, 91,427,282, 427,387,72),
        (0,471,151, 71,443,261, 449,359,55)],float)
    r,h,l,m,j,k,q,z,s = cloth.T
    def point(*cols):
        return np.stack(cols,-1)
    r *= 1.075
    m *= 1.11
    h += np.interp(h,[94,200,320,471],[0,8,8,0])
    rim = point(r,h+np.interp(h,[96,155,235],[12,6,0]),l)
    mid = point(m,j,k)
    back = point(r*0,q,z)
    outer = point(r*1.08,h-9,l-5)
    lift = np.interp(q,[25,70,142,171,218,330,450],[0,5,31,40,31,13,0])
    lift *= np.interp(q,[25,112,151,178,248,330],[.2,.25,.82,1.45,2.1,1.45])
    controls = np.stack([
        rim, point(r,h-3,l-5), outer,
        .72*outer+.28*mid+point(.024*r,-3+0*r,0*r),
        mid, point(.62*m+.46*s,.68*j+.32*q-.45*lift,.52*k+.48*z),
        point(.85*s,.18*j+.82*q-lift,.13*k+.87*z),back],1)
    # Round the transverse folds and the ridge using cubic interpolation.
    def smooth(g, steps):
        i = np.arange((len(g)-1)*steps+1)/steps
        f = (i%1)[:,None,None]
        p = np.pad(g,((1,1),(0,0),(0,0)),mode='edge')
        a,b,c,d = [p[np.minimum(i.astype(int)+n,len(p)-1)] for n in range(4)]
        return b+.5*f*(c-a+f*(2*a-5*b+4*c-d+f*(3*(b-c)+d-a)))
    hood = smooth(smooth(controls,2).swapaxes(0,1),2).swapaxes(0,1)
    lining = hood[:,::2].copy()
    lining[:,:,0] *= .90
    lining[:,:,1] += np.interp(lining[:,:,1],[100,200,400],[21,12,7])
    lining[:,:,2] = 275+(lining[:,:,2]-275)*.86
    lining[:,:,2] -= np.maximum(0,lining[:,:,2]-385)*.6
    lining[:,0] = hood[:,0]
    # Join both sides before calculating normals at the centre ridge.
    for name,g,outside in [('hood',hood,True),('velvet',lining,False)]:
        v,u = np.indices(g.shape[:2])
        uv = point(534+u*(33 if outside else 66),30+v*25 if outside else 870+v*4)
        both = np.concatenate((g,g[:,-2::-1]*[-1,1,1]),axis=1)
        add(name,both,np.concatenate((uv,uv[:,-2::-1]),axis=1),outside)
    # Close the hem where the two layers rest against the cowl.
    for sign in (1,-1):
        hem = np.stack((hood[-1,::2],lining[-1]))
        add('hem',hem*[sign,1,1],np.full_like(hem[:,:,:2],910),sign>0)

    # Extend the reds across the shadowed underside of the cloth.
    v,u = np.mgrid[-12:814,-12:475]
    x,y,d = pick(hood,v/25,u/33).transpose(2,0,1)
    red = pick(side,y*1024/540,d*1024/540)
    R,G,B = red.transpose(2,0,1)
    valid = clip((R-1.65*G)/35)*clip((R-1.42*B)/28)
    base = np.array([168,22,32])
    color = base+(red-base)*valid[...,None]
    # Replace grazing projections at the ridge with the continuous
    # value pattern of the rear folds. The hood edge has a turned lip.
    depth = np.interp(v,[0,180,240,300,341,386,443,490,534,590,700,800],
                       [1.27,1.12,1,.65,.16,.34,.54,.33,.7,1,.48,.5])
    # The low centre of the flap turns into shadow below the peak.
    fold = np.interp(y+.96*np.abs(x),[90,170,189,202,222,260,302,348],[1.17,1,.94,.28,.17,.60,.26,1])
    depth += (fold-depth)*clip((u-365)/60)*clip((540-v)/76)
    depth *= 1-.7*clip((d-426)/24)*clip((y-134)/24)*clip((204-y)/24)
    rear = depth[...,None]*[163,17,26]
    blend = np.maximum(clip((u-297)/89),clip((50-v)/47))
    color += (rear-color)*blend[...,None]
    trim = np.interp(u,[0,20,53,98,140,158,204],[.38,.84,1.20,1,.86,.76,.92])
    trim *= np.interp(v,[0,170,260,430,490,550,800],[1.12,1.02,.88,1.07,.89,.64,.58])
    color += (trim[...,None]*[181,21,32]-color)*clip((176-u)/48)[...,None]
    for tile in tiles:
        patch(tile,color*1.04,522,18)
        tile.paste((53,7,13),(519,852,1018,1024))
    atlas = Image.new('RGB',(4096,1024))
    for i,tile in enumerate(tiles):
        atlas.paste(tile,(i*1024,0))
    atlas.save(Path(__file__).parent/F.M.materials['Skin']['texture'])
