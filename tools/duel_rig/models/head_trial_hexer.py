"""Hexer portrait. Survey units are pixels on a 650-wide copy of the profile."""
from pathlib import Path
import numpy as np
from PIL import Image
from face_drawn import pick
from kit import grid_tris, spline, frames
from parts_profile import Profile


def build_head(F, H):
    scale = H.s * .00043 / .785
    origin = H.origin + [0, .073, .026]
    reg = [(0, 0), (650, 430)]
    p = Profile(F.M, 'trial_hexer', (206, 431, 1.17), (355, 355), origin,
                scale, (227, 144, 97), (44, 22, 34), (reg, reg))
    # y, half width, profile, bridge foot, pupil, outer lash, temple, rear
    sections = [
        (145, 60, 240,240,250,280,325,425),
        (192, 114, 210,210,220,262,347,471),
        (230, 136, 198,199,214,265,354,495),
        (265, 140, 190,192,207,262,355,503),
        (290, 139, 182,183,199,255,354,506),
        (313, 136, 175,177,193,251,352,504),
        (332, 133, 168,172,189,249,351,501),
        (341, 130, 166,176,198,256,350,499),
        (348, 127, 169,183,208,263,349,497),
        (355, 125, 175,185,211,267,348,496),
        (362, 124, 175,183,208,268,347,494),
        (374, 122, 168,184,206,267,345,490),
        (390, 119, 157,184,204,263,343,483),
        (402, 116, 147,182,203,262,342,475),
        (411, 113, 138,181,202,261,340,468),
        (416, 111, 137,180,202,261,339,461),
        (422, 109, 143,179,201,260,338,447),
        (428, 107, 155,177,200,258,337,420),
        (433, 105, 166,175,199,257,335,390),
        (440, 102, 167,172,198,255,332,362),
        (451, 98, 165,169,197,252,331,355),
        (455, 96, 168,170,198,250,330,352),
        (458, 94, 174,174,200,248,329,349),
        (463, 91, 171,173,198,246,326,345),
        (469, 87, 171,174,198,241,322,338),
        (481, 77, 179,180,200,245,298,310),
        (490, 66, 180,181,198,234,278,292),
        (506, 46, 176,177,187,216,248,257),
        (516, 31, 177,178,184,202,225,234),
        (523, 19, 182,183,187,194,201,208),
        (526, 5, 190,190,191,192,194,198)]
    y,w,r,b,m,o,t,h = np.array(sections,float).T[:,:,None]
    f = np.array([0,.065,.13,.2,.28,.38,.48,.58,.68,.77,.84,.91,.967,1])
    x = w*f
    depth = np.where(f<.48,b+(m-b)*(f/.48)**1.55,
                     np.where(f<.84,m+(o-m)*(f-.48)/.36,
                              o+(t-o)*np.maximum(0,(f-.84)/.16)**1.6))
    # A shallow cornea facing forward, turning away beyond the iris.
    orbital = np.interp(f,[0,.2,.35,.48,.58,.68,.77,.84,.91,1],
                         [184,204,205,212,221,237,259,276,298,348])
    depth += (orbital-depth)*np.exp(-((y-355)/25)**4)
    ridge = np.interp(y,[340,360,401,417,432],[22,14,13,16,12])
    depth += (r-b)*np.exp(-(x/ridge)**2)
    depth -= 6*np.exp(-((x-16)/7)**2-((y-420)/7)**2)
    depth += np.exp(-((y-455)/20)**2)*np.interp(f,[0,.21,.45,.65,1],[0,10,26,9,0])
    depth[:,1:-1] = .7*depth[:,1:-1]+.15*(depth[:,:-2]+depth[:,2:])
    a = np.arange(1,7)*np.pi/12
    X = np.column_stack((x,w*np.cos(a)))
    D = np.column_stack((depth,t+(h-t)*np.sin(a)))
    X = np.column_stack((-X[:,1:][:,::-1],X))
    D = np.column_stack((D[:,1:][:,::-1],D))
    G = np.stack((X,y+0*X,D),-1)
    uv = np.stack((512+26*np.arange(-19,20)+0*y,40+(y-145)*1.8+0*X),-1)
    p.add('head',grid_tris(p.world(G),True),grid_tris(uv,True)/1024)
    # Bake both portraits onto a continuous chart around the skull. The
    # cheek stays in front registration until the last strokes of the scar.
    V,U = np.mgrid[24:748,:1024]
    Y = 145+(V-40)/1.8
    col = (U-512)/26
    X,_,D = pick(G,np.interp(Y,y[:,0],np.arange(len(y))),19+col).transpose(2,0,1)
    side = np.array(Image.open(Path(__file__).parent/'drawn/profile_trial_hexer.png').convert('RGB'),float)
    def profile(d,v):
        return pick(side,v*1024/650,d*1024/650)
    def fade(q):
        q = np.clip(q,0,1)
        return q*q*(3-2*q)
    temple = np.interp(Y,[230,248,257,259,268,270,276,278,318,358,398],
                       [307,290,279,290,274,285,273,277,314,318,313])
    temple += np.maximum(Y-398,0)*5 - 22*fade((335-Y)/42)
    temple = np.maximum(temple, 288 - 37*fade((319-Y)/47))
    shaved = fade((D-temple+2)/4)
    stubble = profile(np.minimum(np.maximum(D,temple+21*fade((335-Y)/42)),486-0.006*np.maximum(Y-355,0)**2),Y)
    # Fill the region hidden by the ear and by the upper curls.
    back = profile(444+24*np.sin((D-420)/31),np.clip(Y,307,397))
    stubble += (back-stubble)*fade((D-328)/11)[...,None]*fade((Y-321)/14)[...,None]*fade((438-D)/21)[...,None]
    stubble += (back-stubble)*fade((300-Y)/45)[...,None]*fade((D-320)/75)[...,None]
    for i,atlas in enumerate(p.atlas):
        front = np.asarray(p.sheet.crop((384*i,0,384*i+384,768)),float)
        fx = X/p.ratio
        fy = 431+(Y-355)/p.ratio
        fy += 3*fade((np.abs(fx)-42)/41)*fade((380-Y)/32)+4*fade((355-Y)/46)*fade((Y-266)/30)
        if i in (0,3):
            fy += 6*fade((np.abs(fx)-12)/30)*fade((Y-420)/25)*fade((490-Y)/25)
        rgb = pick(front,fy,206+fx*(1-.085*fade((np.abs(fx)-46)/40)*fade((391-Y)/25)))
        edge = np.interp(fy,[340,390,420,450,495,528,560,578],[69,87,98,91,79,68,36,15])
        alpha = fade((edge-np.abs(fx))/9)*fade((12.4-np.abs(col))/1.5)
        alpha *= fade((Y-278)/12)
        alpha *= fade((edge-12*fade((fy-430)/35)-np.abs(fx))/10) ** (fx>0)
        plain = np.array([246,166,116])*(1-.18*fade((Y-390)/100))[...,None]
        rgb = plain+(rgb-plain)*alpha[...,None]
        # Continue the brow to a fine point beyond the front canthus.
        # Keep its angular silhouette independent of socket depth.
        if i==0:
            u = np.abs(fx)
            brow = np.interp(u,[0,45,60,82,107],[0,45,59,76,92])
            v = 431+(Y-355)/p.ratio+fade((u-72)/26)*7
            sample = pick(front,v,206+np.sign(fx)*brow)
            end = np.interp(v,[380,389,405,412,419,430,445],[64,75,90,86,85,80,62])
            mask = fade((end-brow+1)/3)*fade((12.5-np.abs(col))/1.5)
            # Keep a dark pupil through the foreshortened iris at duel size.
            iris = fade((1-((brow-45.5)/11.6)**2-((Y-355)/13.7)**2)*6)
            amber = np.array([246,122,14])*fade((Y-343)/20)[...,None]
            sample += (amber-sample)*(.63*iris)[...,None]
            pupil = fade((1-((brow-45.5)/6.1)**2-((Y-354)/9.5)**2)*4)
            sample += (np.array([19,6,10])-sample)*pupil[...,None]
            eye = plain+(sample-plain)*mask[...,None]
            blend = fade((Y-277)/12)*fade((391-Y)/26)
            rgb += (eye-rgb)*blend[...,None]
        # The narrow shadow painted at the edge of the frontal jaw would
        # run down the middle of the cheek in profile.
        cheek = fade((fx-41)/16)*fade((Y-369)/19)*fade((505-Y)/24)
        rgb += (plain-rgb)*cheek[...,None]
        # Shade the underside as the jaw turns into the throat.
        edge_y = np.interp(D,[180,216,310,328,340],[531,519,481,469,430])
        rgb *= (1-.32*fade((Y-edge_y+12)/18)*fade((D-190)/45)*fade((351-D)/19))[...,None]
        rgb += (stubble-rgb)*shaved[...,None]
        atlas.paste(Image.fromarray(np.uint8(np.clip(rgb,0,255))),(0,24))
        atlas.paste(Image.fromarray(np.uint8(side)).crop((495,495,670,700)),(0,760))
    # The helix leans away from the skull towards the rear.
    ear = [(332,134,6,365,386),(338,136,12,352,397),(350,137,17,344,406),
           (365,137,18,338,410),(379,134,18,334,407),(392,130,17,330,400),
           (409,124,16,326,383),(424,115,13,332,367),(431,110,8,341,357)]
    for sign in [-1,1]:
        Y,C,R,B,E = np.array(ear).T[:,:,None]
        angle = np.arange(14)*np.pi/7
        D = B+(E-B)*(.5-.5*np.cos(angle))
        X = 8+C+1.15*R*np.sin(angle)+.17*(D-365)
        X -= 10*np.exp(-((Y-378)/24)**2)*np.maximum(0,np.sin(angle))**5
        ring = np.stack((sign*X,Y+0*X,D),-1)
        q = grid_tris(ring,sign==1,True)
        # Wrap the concha pigment partway round the forward rim.
        chart = D + 15*np.sin(2*angle)*np.maximum(0,np.cos(angle))
        uv = grid_tris(np.stack((chart*1024/650-495,265+ring[...,1]*1024/650),-1),sign==1,True)
        p.add('ear',p.world(q),uv/1024)
    p.neck(.037,.037,.009,.818,.925)
    # Shaved occiput narrows behind the ear, down to the collar.
    rows = [(320,119,277,490),(370,116,275,492),(400,110,275,478),
            (426,100,276,461),(450,89,277,442),(474,79,275,430),(505,67,275,425)]
    a = np.arange(24)*np.pi/12
    Y,W,B,E = np.array(rows).T[:,:,None]
    B = np.maximum(B, 299+1.02*(Y-386))
    E = E+7
    D = B+(E-B)*(.5-.5*np.cos(a))
    X = W*np.sin(a)
    G = np.stack((X,Y+0*X,D),-1)
    q = grid_tris(G,True,True)
    v,u = np.mgrid[0:245,0:420]
    patch = profile(449+23*np.sin(u/24+v/65),306+v*.4)
    for atlas in p.atlas:
        atlas.paste(Image.fromarray(np.uint8(patch)),(240,760))
    uv = np.stack((450+q[...,0]*1.6,770+(q[...,1]-320)*1.2),-1)
    p.add('nape',p.world(q),uv/1024,tint=.85)
    p.finish()
    # Longitudinal pigment follows each curl, including the underside.
    F.M.materials['Hair']['roughness'] = .86
    canvas = Image.new('RGB',(1024,1280),(36,17,29))
    crown = [(64,-1,1,310,312),(83,-76,84,242,386),(126,-128,130,178,439),
                     (185,-148,143,142,492),(220,-150,151,153,523),
                     (245,-147,148,197,536,42),(269,-136,133,250,537,97),
                     (303,-111,106,316,536,104),(355,-83,82,376,521,53),
                     (390,-41,40,435,486),(396,-1,1,455,457)]
    rings = []
    a = np.arange(20)*np.pi/10
    for y,l,r,b,h,*recess in crown:
        d = (b+h)/2-(h-b)/2*np.cos(a)+sum(recess)*np.maximum(0,np.cos(a))**5
        rings.append(np.stack([(l+r)/2+(r-l)*.46*np.sin(a),0*a+y,d],-1))
    G = np.array(rings)
    q = grid_tris(G,True,True)
    p.add('crown',p.world(q),np.stack((q[...,2]/660,q[...,1]/430),-1),'Crown')
    F.M.material("Crown",[1,1,1],0,.92,texture="trial_hexer_crown.png",glow=.05)
    yy,dd = np.mgrid[0:430,0:660]
    pigment = profile(dd,yy)
    red,green,blue = pigment.transpose(2,0,1)
    mask = fade((red-green-4)/14)*fade((blue-green-2)/9)*fade((135-red)/34)
    pigment = np.array([34,15,27])+(pigment-[34,15,27])*mask[...,None]
    Image.fromarray(np.uint8(pigment)).save(F.picture('trial_hexer_crown.png'))
    index = 0
    def curl(path,normal=(1,0,0),brightness=1,steps=10):
        nonlocal index
        # Catmull-Rom centreline and two independent radii, from root to tip.
        q = spline(path,np.linspace(0,1,steps))
        q[0,3:] *= .08
        line = p.world(q[:,:3])
        _,n,b = frames(line,normal)
        def surface(a):
            offset = n[:,None]*np.cos(a)*q[:,None,3:4]+b[:,None]*np.sin(a)*q[:,None,4:5]
            return line[:,None]+scale*offset
        angle = np.linspace(0,2*np.pi,9)[:,None]
        G = surface(angle)
        left,top = 128*(index%8),256*(index//8)
        uv = np.stack(np.meshgrid(left+np.linspace(4,124,9),top+np.linspace(4,252,steps)),-1)
        p.add('curl',grid_tris(G),grid_tris(uv)/[1024,1280],'Hair')
        v,u = np.mgrid[:256,:128]
        a = (u-4)*np.pi/60
        t = np.clip((v-4)/248,0,1)
        up = np.interp(t,np.linspace(0,1,steps),n[:,1])*np.cos(a)+np.interp(t,np.linspace(0,1,steps),b[:,1])*np.sin(a)
        phase = a+.28*np.sin(t*5+index)
        val = (.59+.67*up+.31*np.cos(phase*3)+.055*np.sin(phase*8)+.03*np.cos(phase*17))
        val *= .72+.47*np.sin(t*np.pi*.89)**2+.39*np.exp(-((t-.68)/.08)**2)
        val += .42*np.maximum(0,up)**6
        pix = val[...,None]*np.array([63,30,47])*brightness
        # Carry the painted highlights around the visible flank of each wave.
        xyz = pick(G,t*(steps-1),(u-4)/15)
        d = p.zero-(xyz[...,2]-origin[2])/scale
        y = p.sy-(xyz[...,1]-origin[1])/scale
        blend = .58*fade((np.abs(xyz[...,0])/scale-56)/68)
        blend *= .25+.75*fade((d-130)/110)
        pix += (pick(pigment,y,d)-pix)*blend[...,None]
        canvas.paste(Image.fromarray(np.uint8(np.clip(pix,0,255))),(left,top))
        index += 1

    # Crest and asymmetric forelock.
    curl([(46,149,376,24,22),(70,96,356,69,44),(33,60,305,65,33),
          (-24,51,241,49,21),(-75,70,189,28,14),(-99,99,161,1,1)],steps=20)
    curl([(42,181,363,35,34),(84,115,419,47,45),(111,75,441,33,28),(107,38,420,17,14),(79,21,392,1,1)])
    curl([(22,202,299,52,45),(4,134,267,64,45),(-44,113,195,53,30),(-87,131,141,28,16),(-105,181,125,1,1)],steps=15)

    curl([(-2,274,183,1,1),(-27,229,167,38,34),(-79,212,128,37,25),(-127,233,84,24,17),(-158,274,61,1,1)])
    for s in [-1,1]:
        def pair(points,light=1):
            curl([(s*x,y,d,r,w) for x,y,d,r,w in points],(s,0,0),light)
        pair([(82,179,266,36,35),(122,144,435,42,34),(145,150,504,26,23),(164,135,540,16,14),(170,111,551,1,1)])
        pair([(99,191,329,28,29),(137,193,466,43,43),(165,204,553,33,28),(184,189,592,20,17),(191,151,590,1,1)],.86)
        pair([(69,195,370,46,33),(112,228,482,55,40),(168,253,567,32,29),(194,240,606,16,14),(202,205,617,1,1)],.84)
        pair([(95,224,404,35,31),(137,258,494,42,40),(179,294,563,34,27),(204,341,586,19,18),(211,377,574,1,1)],.84)
        pair([(81,255,407,36,34),(131,291,489,43,41),(163,341,530,36,29),(168,375,532,17,14),(161,399,515,1,1)],.79)
        pair([(50,280,419,38,39),(85,316,495,40,38),(92,353,507,24,19),(54,382+10*s,491,1,1)],.72)
        pair([(45,201,261,38,34),(103,194,387,50,41),(138,209,467,42,37),(146,248,519,24,23),(133,257,569,1,1)])
        pair([(32,257,201,1,1),(113,204,263,44,32),(148,179,346,40,34),(159,192,408,26,23),(164,237,453,1,1)],1.14)
        pair([(60,247,225,1,1),(144,224,318,27,19),(155,251,392,32,25),(156,254,449,21,19),(169,218,481,1,1)])
        # Temple curls fan forward, clear of the eyebrow.
        pair([(57,199,251,19,21),(137,210,183,34,32),(163,260,117,27,30),(166,331,87,16,16),(145,378 if s<0 else 387,115,1,1)])
        pair([(87,218,274,31,24),(161,242,189,20,23),(171,298,148,18,20),(165,345,158,10,12),(154,363,176,1,1)],.77)
    # Rear-facing curls across the crown.
    curl([(91,150,409,28,28),(100,221,513,43,37),(69,268,550,41,32),
          (8,281,557,22,18),(-53,248,541,1,1)],(0,0,-1))
    curl([(-109,194,434,20,20),(-90,250,512,51,41),(-35,305,534,45,35),
          (7,355,511,26,21),(11,417,474,1,1)],(0,0,-1))
    curl([(111,242,436,21,22),(95,309,500,37,35),(50,346,505,29,24),
          (20,381,485,1,1)],(0,0,-1))
    curl([(2,276,185,1,1),(22,222,163,40,32),(30,176,159,43,38),
          (6,143,143,32,24),(-33,140,132,19,12),(-80,184,114,1,1)],
         (0,0,1),1.15,20)
    curl([(40,158,345,30,30),(33,101,309,43,38),(-14,86,230,47,27),
          (-77,102,188,37,29),(-111,87,214,23,17),(-94,39,278,1,1)],(0,0,1),1.05,14)
    curl([(-77,125,333,37,33),(-25,115,434,54,46),(17,158,495,51,42),(12,217,545,34,26),(-53,273,539,1,1)],(0,0,-1))
    for s in [-1,1]:
        curl([(0,238,202,15,14),(s*78,181,287,33,29),(s*122,165,311,34,29),
              (s*157,131,355,21,19),(s*135,89,393,1,1)],(s,0,0),1.05)
    for s in (-1,1):
        curl([(s*129,178,305,31,25),(s*121,199,245,32,30),
              (s*83,220,212,24,19),(s*42,243,190,11,9),(s*16,267,182,1,1)],
             (0,0,1),1.12)
    curl([(4,270,187,1,1),(-26,218,151,25,27),(-68,191,131,25,24),
          (-102,194,123,16,13),(-125,219,123,1,1)],(0,0,1),1.18,14)
    assert index <= 40
    canvas.save(F.picture('trial_hexer_hair.png'))
