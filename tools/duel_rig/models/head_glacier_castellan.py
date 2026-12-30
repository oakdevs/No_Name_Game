"""Glacier castellan. Measurements in the 1024 square profile, x across, y down, d back."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter
from face_drawn import pick
from parts_profile import Profile
from kit import frames, grid_tris, spline, corner_normals


def build_head(F, H):
    key = 'glacier_castellan'
    origin = H.place((0, .879, 0))
    scale = H.s * .103 / 305
    skin = (239, 158, 100)
    p = Profile(F.M, key, (197, 325, 1.78), (372, 549), origin, scale, skin,
                (207, 188, 199), ([(0,0),(430,430)],)*2)
    side = np.asarray(Image.open(Path(__file__).parent/'drawn'/f'profile_{key}.png').convert('RGB'),float)
    # Centre the throat under the ear, leaving the collar end fixed.
    a = np.arange(16)*np.pi/8
    neck = np.array([np.stack((rx*np.sin(a),0*a+v,z+rz*np.cos(a)),1)
                     for v,z,rx,rz in [(.97,-.010,.047,.055),(.915,-.010,.046,.052),
                                        (.875,-.020,.048,.052),(.812,-.023,.052,.048)]])
    P = grid_tris(neck,True,wrap_u=True)
    F.add('neck','neck','Skin',P,corner_normals(P),np.full((*P.shape[:2],2),.004),ao=.5)

    # Survey stations: y, half width, midline, root, pupil, cheekbone, temple, rear.
    rows = [
        (95,0,550,550,550,550,550,550),
        (99,38,498,499,505,521,550,594),
        (111,79,443,445,456,491,548,636),
        (130,113,399,401,418,467,544,678),
        (158,141,358,361,381,440,536,714),
        (190,161,324,327,351,421,527,737),
        (225,174,304,307,331,404,514,752),
        (260,180,289,292,315,389,507,762),
        (297,182,274,277,301,377,500,766),
        (323,183,262,269,292,365,496,767),
        (341,183,257,266,298,366,494,764),
        (353,183,258,277,319,380,493,761),
        (364,182,264,292,337,393,492,758),
        (373,182,264,294,340,395,491,754),
        (386,182,251,294,336,391,491,751),
        (399,184,240,294,320,379,495,746),
        (415,187,225,290,312,366,500,740),
        (430,187,208,283,309,364,501,731),
        (442,185,199,274,307,368,501,720),
        (454,181,196,269,306,374,500,710),
        (464,177,200,271,303,380,500,698),
        (473,173,212,273,299,385,500,688),
        (480,170,241,269,296,389,501,676),
        (486,168,253,263,294,391,501,660),
        (504,165,250,255,295,394,503,632),
        (524,163,240,251,299,397,502,604),
        (541,161,230,246,301,398,501,575),
        (550,160,239,255,306,399,500,562),
        (559,159,234,247,304,398,499,553),
        (570,158,232,244,299,395,496,545),
        (581,156,240,249,296,390,489,536),
        (592,151,243,250,294,382,480,525),
        (604,143,241,247,288,370,462,515),
        (615,134,238,243,282,359,442,497),
        (632,119,234,238,273,344,397,446),
        (648,101,234,237,265,316,358,397),
        (661,86,240,242,261,298,326,356),
        (671,66,250,251,262,283,301,327),
        (677,41,266,267,271,278,288,307),
        (679,0,282,282,282,282,282,282)]
    y,w,r,b,m,o,t,h = np.array(rows,float).T[:,:,None]
    f = np.array([0,.065,.13,.19,.25,.31,.39,.48,.58,.68,.77,.84,.91,.96,.99,1])
    x = w*f
    d = np.where(f<.48,b+(m-b)*(f/.48)**1.55,
                 np.where(f<.84,m+(o-m)*((f-.48)/.36)**1,
                          o+(t-o)*(1-np.sqrt(np.maximum(0,1-f*f)/.2944))))
    radius = np.interp(y,[340,383,425,453,480],[32,20,24,32,24])
    d += (r-b)*np.exp(-(x/radius)**2)
    d -= 26*np.exp(-((x-37)/14)**2-((y-458)/17)**2)
    d[:,1:-1] = .72*d[:,1:-1]+.14*(d[:,:-2]+d[:,2:])
    a = np.linspace(0,np.pi/2,9)[1:]
    X = np.column_stack((x,w*np.cos(a)))
    D = np.column_stack((d,t+(h-t)*np.sin(a)))
    X = np.column_stack((-X[:,1:][:,::-1],X))
    G = np.stack((X,np.broadcast_to(y,X.shape),np.column_stack((D[:,1:][:,::-1],D))),-1)
    # Cylindrical chart with extra space for eyes and nose, continuous around the skull.
    u = np.r_[np.arange(16)*24,360+np.arange(1,9)*18]
    u = 512+np.r_[-u[:0:-1],u]
    uv = np.stack(np.broadcast_arrays(u,y-65),-1)
    p.add('head',grid_tris(p.world(G),True),grid_tris(uv,True)/1024)
    Y,U = np.mgrid[:640,:1024]
    Y += 65
    X,_,D = pick(G,np.interp(Y,y[:,0],np.arange(len(y))),np.interp(U,u,np.arange(len(u)))).transpose(2,0,1)
    clip = lambda v: np.clip(v,0,1)
    def blend(a,b,q):
        return a+(b-a)*q[...,None]
    def smooth(mask,k):
        return np.asarray(Image.fromarray(np.uint8(clip(mask)*255)).filter(ImageFilter.GaussianBlur(k)),float)/255
    fy = np.interp(Y,[95,372,480,550,679],[188,325,383,423,497])
    fx = X/1.78
    base = np.array(skin)*(1+.12*clip((360-Y)/240)-.18*clip((Y-480)/170))[...,None]
    profile = pick(side,Y,D)
    # Continue the cheek folds toward the ear. Keep the top and rear clear of hair paint.
    area = clip((D-330)/70)*clip((515-D)/55)*clip((Y-388)/32)*clip((642-Y)/70)
    area *= smooth((profile[...,0]-profile[...,2]>48).astype(float),5)
    base = blend(base,profile,area)
    for i,(tile,cx) in enumerate(zip(p.atlas,[197,578,959,1347])):
        row = fy - (14 if i==2 else 4 if i==1 else 0)*np.interp(fy,[327,379,415,493],[0,1,0,0])
        rgb = pick(np.asarray(p.sheet,float),row,fx+cx)
        edge = np.interp(fy,[187,200,220,260,307,331,350,385,440,474,497],
                           [5,46,74,92,93,96,90,78,72,60,32])
        mask = clip((edge-np.abs(fx))/13)*clip((875-np.abs(U-512)*2)/160)
        mask *= clip((Y-109)/62)
        mask *= clip((398-np.abs(U-512))/115)
        # Brows and moustache have their own relief. Retain lids, irises and mouth.
        hair = (rgb[...,0]-rgb[...,2]<38)&(((fy<(321-.35*(np.abs(fx)-40) if i==1 else 317))&(fy>240))|((fy>374)&((fy<406)|(np.abs(fx)>np.where(i in (1,2),44,21)))))
        # Keep the entire eye below the slant of the brow. Feather the
        # painted whisker boundary out before it reaches the cheek.
        if i == 1:
            hair &= (fy > 374) | (fy < 326-.36*(np.abs(fx)-30))
        mask *= 1-smooth(hair.astype(float),1.6)
        mask *= 1-clip((fy-366)/16)*clip((np.abs(fx)-16)/13)*clip((418-fy)/16)
        # Blend out the old upper edge of the painted brow under the sculpt.
        mask *= 1-clip((315-fy)/10)*clip((fy-248)/18)*clip((np.abs(fx)-12)/12)
        face = blend(base,rgb,mask)
        if i == 1:
            # Shadow under the lowered brow.
            face *= (1-.46*np.exp(-((fy-322)/6)**2-((np.abs(fx)-31)/19)**2))[...,None]
        tile.paste(Image.fromarray(np.uint8(np.clip(face,0,255))))
        tile.paste(skin,(0,0,32,32))
        ear = side[360:560,500:670]
        ear = blend(np.array(skin),ear,smooth((ear[...,0]-ear[...,2]>42).astype(float),2))
        ey,ed = np.mgrid[360:560,500:670]
        ear *= (1-.45*np.exp(-((ed-576)/29)**2-((ey-451)/41)**2))[...,None]
        tile.paste(Image.fromarray(np.uint8(ear)),(12,660))
        tile.paste((114,90,111),(210,830,295,910))
    p.finish()
    # The outward fold of the ear sits clear of the hair above the lobe.
    for s in (-1,1):
        ear = [(380,195,0,588,588),(390,204,21,546,625),(405,211,31,532,638),
               (427,212,37,523,645),(452,209,36,517,644),(475,204,32,517,635),
               (501,198,30,521,616),(525,191,26,529,585),(539,184,15,537,565),(542,181,0,550,550)]
        # Profile.ears uses the default crop origin. Move just the ear chart.
        # Turn the concha forward, projecting the same pigment onto its inner wall.
        v,c,rad,l,j = np.array(ear,float).T[:,:,None]
        a = np.arange(16)*np.pi/8
        outer = s*np.sin(a)
        x = c+rad*outer
        d = (l+j)/2-(j-l)/2*np.cos(a)
        recess = 35*np.exp(-((v-456)/37)**2)*np.maximum(0,outer)**4
        g = np.stack((s*(x-recess+.59*(d-571)),v+0*x,d-.87*(x-211-recess)),-1)
        uv = np.stack((220+d,445+v+0*x),-1)
        p.add('ear',grid_tris(p.world(g),s>0,wrap_u=True),grid_tris(uv,s>0,wrap_u=True)/1024)
        F.M.parts[-1]['uv'] += np.array([-708, -145])/1024

    # Each band is a full circumference. Darken valleys along the lower edge,
    # drawing finer filaments around broad, irregular ribbons of pearl.
    V,A = np.mgrid[:512,:512]
    angle = (A-256)*np.pi/250
    bands = []
    for j,colour in enumerate([(243,228,234),(224,204,215),(178,155,176),(130,108,134)]):
        z = V/512
        phase = angle+.10*np.sin(z*6+j)
        light = .79+.20*np.cos(angle)+.075*np.sin(phase*7+z*4)*np.sin(phase*4-1)
        light += .023*np.cos(phase*27)+.011*np.cos(phase*49+z*9)
        light -= .09*np.maximum(0,np.cos(phase*9+z*3))**8
        light *= .89+.13*np.sin(np.pi*z)+.035*np.sin(4*np.pi*z)
        bands.append(light[...,None]*colour)
    Image.fromarray(np.uint8(np.clip(np.vstack(bands),0,255))).save(F.picture(key+'_hair.png'))

    def lock(name,path,normal,band=0,steps=10,n=8):
        # Path rows: x,y,d and radii across and normal to the ribbon.
        v = np.linspace(0,1,steps)
        q = spline(path,v)
        c = p.world(q[:,:3])
        _,N,B = frames(c,normal)
        a = np.linspace(-np.pi,np.pi,n+1)
        R = c[:,None]+scale*(B[:,None]*np.sin(a)[None,:,None]*np.maximum(.1,q[:,3,None,None])
                            +N[:,None]*np.cos(a)[None,:,None]*np.maximum(.1,q[:,4,None,None]))
        uv = np.stack(np.broadcast_arrays(.5+a*250/(512*np.pi),(band+.02+.96*v[:,None])/4),-1)
        P,T = grid_tris(R),grid_tris(uv)
        ref = grid_tris(np.broadcast_to(c[:,None],R.shape))
        if (np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0])*(P-ref).mean(1)).sum()<0:
            P,T = P[:,::-1],T[:,::-1]
        for sign in (1,-1):
            points = P*[sign,1,1]
            # Offset the two flowing ends in depth so both read at 90 degrees.
            if name == 'moustache' and sign < 0:
                drop = (origin[1]-points[...,1])/scale
                points[...,2] += scale*np.interp(drop,[144,186,250,320,400,480],[0,57,94,92,79,66])
            F.add(name,'head','Hair',points[:,::sign],corner_normals(points[:,::sign],115),T[:,::sign],ao=.24)

    # Sweep over the ears, curl the high tips upwards and turn the lower tier inward.
    lateral = (1,0,0)
    lock('temple',[(173,272,500,1,1),(161,232,567,24,25),(166,232,676,42,45),
                   (192,277,783,28,28),(218,261,840,.1,.1)],lateral,0,13)
    lock('temple',[(158,315,463,1,1),(190,284,578,34,40),(205,299,664,45,48),
                   (230,324,760,46,45),(261,342,832,25,23),(289,307,877,.1,.1)],lateral,0,14)
    lock('temple',[(167,318,460,1,1),(201,337,533,29,30),(222,350,602,35,36),
                   (243,373,672,16,19),(253,384,723,.1,.1)],lateral,0,11)
    lock('temple',[(146,326,514,12,8),(185,377,529,34,20),(189,438,514,22,15),
                   (163,504,475,.1,.1)],lateral,1)
    lock('temple',[(174,352,562,3,3),(196,415,537,20,14),(171,493,503,.1,.1)],lateral,1,7)
    lock('mane',[(135,338,614,19,14),(185,357,705,49,52),(245,400,831,32,33),(305,410,887,.1,.1)],lateral,1)
    lock('mane',[(121,362,556,13,17),(161,403,659,47,56),(169,432,760,49,61),
                 (146,464,820,24,37),(116,544,807,.1,.1)],lateral,1,12)
    lock('mane',[(100,390,568,15,20),(181,461,659,51,52),(213,515,726,38,42),(219,571,721,.1,.1)],lateral,2)
    lock('mane',[(87,439,568,10,10),(156,520,636,52,56),(172,572,686,31,33),(151,618,670,.1,.1)],lateral,2)
    rear = (0,0,-1)
    lock('nape',[(135,205,613,1,1),(123,282,710,45,55),(60,340,755,61,54),(-9,452,792,.1,.1)],rear,0,13)
    lock('nape',[(193,308,645,3,4),(163,379,725,51,67),(66,436,770,54,64),(-10,551,773,.1,.1)],rear,1,12)
    lock('nape',[(177,400,679,5,5),(130,469,744,48,69),(58,531,742,54,62),(-10,618,708,.1,.1)],rear,2)
    lock('nape',[(118,463,629,3,3),(92,535,685,51,71),(35,593,678,47,59),(-5,646,642,.1,.1)],rear,3)
    p.volume('underhair',[(322,-41,41,700,768),(420,-134,134,582,788),
                          (520,-115,115,565,760),(604,-66,66,608,714),
                          (632,-13,13,644,669)],16,mode=(251,870))
    # Three swept points above each deep socket.
    brow = (.55,0,1)
    lock('brow',[(14,341,278,6,12),(42,329,281,28,32),(96,299,309,35,39),
                 (152,282,355,30,34),(194,250,411,.1,.1)],brow,0,13,10)
    lock('brow',[(17,347,272,1,1),(50,313,268,17,19),(100,274,306,21,23),(151,222,392,.1,.1)],brow)
    lock('brow',[(48,344,278,1,1),(99,313,304,18,26),(162,305,380,20,26),(199,250,487,.1,.1)],brow)
    lock('moustache',[(0,496,243,18,21),(42,507,242,29,32),(95,543,277,35,37),
                       (132,596,286,38,38),(146,660,269,39,37),(146,727,243,34,33),
                       (131,787,226,21,21),(102,840,231,.1,.1)],(.32,0,1),0,23,12)
