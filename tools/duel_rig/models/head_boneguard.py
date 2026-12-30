"""Boneguard. Lateral offset, row and depth are in the 1024px profile."""
import numpy as np
from PIL import Image
from face_drawn import pick
from kit import grid_tris, corner_normals, outward, sheet, unit
from parts_props import turned_piece
from parts_profile import Profile


def build_head(F, H):
    scale = H.s * .00036122449
    reg = [(0, 0), (1024, 430)]
    p = Profile(F.M, 'boneguard', (192, 434, 1.65), (800, 660), H.origin,
                scale, (232, 212, 187), (34, 32, 38), (reg, reg))
    world = p.world
    turned_piece(F, "neck_core", "neck", "Cloth", [(0.040, 0), (0.040, 0.080), (0.037, 0.110), (0.037, 0.140), (0.0005, 0.155)], H.origin + [0, -0.075, 0.014], (0, 1, 0), 14)

    # Frontal half breadth and successive depths around the orbital rim,
    # zygomatic arch, dental arcade and mandible.
    rows = np.array([
        # y    w   mid   .16  .32  .48  .65  .8  .92  1   rear
        (375,165, 325,328,335,353,382,416,457,512,635),
        (445,184, 305,305,313,328,348,381,426,500,628),
        (466,183, 292,291,300,312,334,370,413,493,616),
        (484,181, 281,281,291,309,334,368,414,490,612),
        (500,179, 277,275,290,320,347,380,414,479,604),
        (515,175, 276,277,302,336,368,401,423,469,598),
        (530,173, 274,281,319,358,390,409,425,468,594),
        (544,172, 282,304,326,358,390,412,430,472,592),
        (553,174, 291,309,326,358,390,408,432,472,588),
        (567,181, 279,299,322,351,380,400,429,475,580),
        (580,185, 265,287,315,337,362,388,422,467,576),
        (588,184, 262,282,310,329,353,380,416,461,570),
        (600,176, 266,281,306,327,351,383,417,453,568),
        (615,151, 272,282,304,332,366,392,422,451,560),
        (630,122, 277,285,307,331,368,401,425,456,551),
        (648,110, 282,288,306,328,358,391,422,454,544),
        (663,105, 282,287,302,326,356,388,419,450,539),
        (679,104, 280,284,298,320,349,382,416,444,532),
        (697,104, 279,283,296,319,347,380,412,442,528),
        (709,105, 280,284,297,320,349,382,414,444,523),
        (715,106, 283,287,300,323,352,385,417,446,520),
        (725,109, 282,286,298,322,352,386,416,444,516),
        (743,115, 285,289,303,327,358,391,417,442,510),
        (762,119, 288,292,307,331,362,393,418,439,497),
        (781,117, 283,287,301,324,351,383,408,430,467),
        (798, 94, 278,280,288,304,329,354,384,407,430),
        (808, 76, 279,280,285,297,313,334,353,373,399),
        (818, 56, 286,287,291,299,310,322,337,351,365),
        (825, 34, 298,299,301,305,310,316,322,330,339),
        (827,  1, 309,309,309,309,310,310,310,311,312)], float)
    heights, widths = rows[:, :2].T
    stations = [0,.16,.32,.48,.65,.8,.92,1]
    f = np.linspace(0, 1, 16)
    depths = np.array([np.interp(f, stations, r[2:-1]) for r in rows])
    a = np.arange(1, 6)*np.pi/10
    x = widths[:,None]*np.r_[f,np.cos(a)]
    d = np.column_stack((depths, rows[:, -2,None]+np.diff(rows[:, -2:],axis=1)*np.sin(a)))
    both = lambda q: np.column_stack((q[:, :0:-1],q))
    X = np.column_stack((-x[:, :0:-1],x))
    G = np.stack((X,np.broadcast_to(heights[:,None],X.shape),both(d)), -1)
    U = 512+np.arange(-20,21)*24
    uv = np.stack(np.broadcast_arrays(U, (heights[:,None]-340)*2), -1)
    # Fold the underside back inside the last ring of the chin.
    G = np.concatenate([G,np.broadcast_to([0,826,310],G[-1:].shape)])
    uv = np.concatenate([uv,uv[-1:]])
    # The same atlas offset that selects the eyes selects one of two
    # mandibles. Separate islands keep the bite edge opaque at all angles.
    cut = list(heights).index(715)
    def skull(name, g, chart):
        p.add(name,grid_tris(world(g),True),grid_tris(chart,True)/1024)
    skull('head',G[:cut+1],uv[:cut+1])
    hinge = np.array([0,705,480])
    c,s = np.cos(.32),np.sin(.32)
    for opened in (False,True):
        jaw = G[cut:].copy()
        chart = uv[cut:].copy()
        chart[...,0] = 8 + chart[...,0]*.48 + 512*opened
        chart[...,1] += 16
        if opened:
            jaw = (jaw-hinge)@np.array([[1,0,0],[0,c,s],[0,-s,c]])+hinge
        skull('mandible',jaw,chart)
        # Close the biting surfaces back to the centre of the dental arch.
        for sign,ring in [(1,jaw[0]),(-1,G[cut])]:
            if sign<0 and not opened: continue
            rim = np.stack([ring,np.roll(ring,-1,0),np.broadcast_to(ring.mean(0),ring.shape)],1)
            if sign<0: rim=rim[:,::-1]
            tex = np.broadcast_to([256+512*opened,1007],rim.shape[:-1]+(2,))
            p.add('bite',world(rim),tex/1024,crease=25)
    F.M.materials['Skin'].update(alpha_mask=True,roughness=1.,glow=.22)
    atlas = Image.new('RGBA',(4096,1024))

    # Interpolate the same cross sections into a continuous unwrapped chart.
    yy,xx = np.mgrid[:1024,:1024]
    y = 340+(yy+.5)/2
    fraction = np.abs(xx+.5-512)/360
    dx = fraction*np.interp(y, heights, widths)
    depth = np.array([np.interp(u, f, [np.interp(h, heights, col) for col in depths.T])
                      for u,h in zip(fraction,y[:,0])])
    row = np.interp(y,[375,450,500,546,580,615,650,675,712,750,800,827],
                     [333,377,405,434,455,476,496,510,535,558,590,604])
    def ramp(t):
        return np.clip(t,0,1)
    side = np.asarray(Image.open(F.picture('drawn/profile_boneguard.png')).convert('RGB'),float)
    # Stay inside the painted cheek even where the cheek guard covers it.
    limit = np.interp(y,[450,567,622,820],[466,466,391,391])
    pigment = pick(side,y,np.minimum(limit,depth+2))
    for i,tile in enumerate(p.atlas):
        src = np.asarray(p.sheet.crop((i*384,0,i*384+384,768)),float)
        col = 192+np.sign(xx-512)*dx/1.65
        front = pick(src,row,col)
        weight = ramp((fraction-.5)/.32)
        # Keep moving lids, pupils and teeth in the frontal registration.
        moving = ramp((y-458)/30)*ramp((596-y)/25)
        if i:
            weight *= 1-moving*ramp((1-fraction)/.16)
        else:
            weight = np.maximum(weight,moving*ramp((fraction-.19)/.18))
        if i in (1,2):
            weight *= 1-ramp((y-624)/30)*ramp((795-y)/30)*ramp((.99-fraction)/.21)
        rgb = front+(pigment-front)*weight[...,None]
        if i==0:
            # A single circular glint, centred on the curved socket wall.
            mask = ramp((30-np.hypot(dx-84,y-546))/6)
            glint = ramp((13-np.hypot((dx-84)*1.05,(y-546)*.98))/2)
            rgb += (np.array([7,5,9])+glint[...,None]*[13,241,236]-rgb)*mask[...,None]
        # Avoid sampling the grey border below the jaw or the helmet
        # painted above the upper orbital ridge.
        jaw = ramp((y-790)/24)
        rgb += (np.array([180,148,118])-rgb)*jaw[...,None]*.83
        cap = ramp((458-y)/16)
        rgb += (np.array([148,122,101])-rgb)*cap[...,None]
        # Terminate the tooth row inside the shadow of the guard.
        jaw_side = ramp((y-621)/38)*ramp((814-y)/28)
        shade = ramp((fraction-1+.14*jaw_side)/.13)
        rgb += (np.array([47,37,34])-rgb)*shade[...,None]
        if i==2:
            rgb += (neutral-rgb)*ramp((y-573)/23)[...,None]
        if i==0:
            neutral=rgb.copy()
        # Darken the orbital hollow while preserving the painted rim.
        orbit = ramp((y-472)/24)*ramp((600-y)/20)*ramp((dx-17)/12)
        cyan = ramp((rgb[...,1]-rgb[...,0]-38)/65)
        dark = ramp((102-rgb[...,0])/65)*orbit
        rgb *= (1-.84*dark)[...,None]
        rgb += (np.array([16,255,251])-rgb)*cyan[...,None]
        tile.paste(Image.fromarray(np.uint8(np.clip(rgb,0,255))))
        x0=i*1024
        atlas.paste(tile.crop((0,0,1024,758)),(x0,0))
        offset=x0+512*(i==2)
        atlas.paste(tile.crop((0,742,1024,984)).resize((492,242)),(offset+8,758))
        atlas.paste((59,42,36,255),(offset,992,offset+512,1024))
    atlas.save(F.picture(p.path))

    # Linear vertex colours on the polished planes, darker at the roots
    # and on the underside of a bevel. Separate from body armour.
    F.M.material('Enamel',[1,1,1],.55,.43)
    teal = np.array([.045,.31,.29])
    def enamel(name,G,col,center,closed=False,crease=35):
        tris = grid_tris(world(G),wrap_u=True,wrap_v=closed)
        colors = grid_tris(np.broadcast_to(col,G.shape),wrap_u=True,wrap_v=closed)
        if not closed and name in ('neck_rim','guard_rim'):
            for index,reverse in [(0,True),(-1,False)]:
                ring = world(G[index])
                row = np.broadcast_to(col,G.shape)[index]
                cap = np.stack((ring,np.roll(ring,-1,0),np.broadcast_to(ring.mean(0),ring.shape)),1)
                rgb = np.stack((row,np.roll(row,-1,0),np.broadcast_to(row.mean(0),row.shape)),1)
                tris = np.concatenate((tris,cap[:,::-1] if reverse else cap))
                colors = np.concatenate((colors,rgb[:,::-1] if reverse else rgb))
        P = outward(tris,world(center))
        if P.strides[1]<0:
            colors = colors[:,::-1]
        F.add(name,'head','Enamel',P,corner_normals(P,crease),col=colors,ao=.38)

    def metal(name, mat, tris, center, crease=45, tint=1):
        P = outward(world(tris), world(center))
        F.add(name,'head',mat,P,corner_normals(P,crease),col=np.ones_like(P)*tint,ao=.45)

    # Swept ellipse. The lower edge of the helmet descends towards the nape.
    angle = np.arange(36)*np.pi/18
    def rings(name,mat,sections,center,closed=False,crease=50):
        G = []
        for w,near,far,top,bottom in sections:
            t = (1-np.cos(angle))/2
            G.append(np.stack((w*np.sin(angle),top+(bottom-top)*t-(22 if mat=="Teal" else 0)*np.sin(angle)**2,near+(far-near)*t),-1))
        if mat=='Teal':
            # Recess the centre of the band behind the sloping stone seat.
            for section in G:
                section[:,2] += 18*np.maximum(0,1-np.abs(section[:,0])/85)*(section[:,2]<420)
            light = .34+.83*np.cos(2*angle-.15)**6+.26*np.sin(angle)**2
            tone = np.array([.28,3.1,1.58,.71,.12,.12,.2,.24])
            enamel(name,np.array(G),teal*(tone[:,None]*light)[...,None],center,closed,crease)
        else:
            metal(name,mat,grid_tris(np.array(G),wrap_u=True,wrap_v=closed),center,crease,.61)

    # The dark liner closes the space behind the angles of the mandible.
    rings('liner','Cloth',[
        (0,552,552,465,465),(188,412,692,509,538),(181,415,689,596,619),
        (151,403,702,676,685),(144,403,701,769,722),(122,422,674,810,742),
        (0,550,550,803,758)],(0,665,550))
    rings('dome','Dark',[
        (0,550,550,201,201),(65,483,617,207,209),(124,427,674,227,235),
        (179,385,720,255,276),(218,348,759,291,334),(240,324,787,337,401),
        (250,309,798,383,465),(253,304,800,414,552),(0,550,550,416,551)],
        (0,385,550))
    rings('brow_band','Teal',[
        (244,318,790,367,512),(260,299,807,365,511),(266,293,813,372,518),
        (266,293,813,438,583),(260,298,808,448,593),(235,323,783,451,596),
        (230,328,778,442,587),(230,328,778,380,525)],
        (0,480,551),True,38)

    # Rolled comb along the centre of the crown, behind the main thorn.
    arc = np.array([[220,488],[206,524],[203,555],[210,607],
                    [231,665],[268,721],[336,768],[415,795],[510,799]])
    cross = np.arange(12)*np.pi/6
    normal = unit(np.gradient(arc,axis=0)[:,::-1]*[-1,1])
    ridge = np.stack([np.broadcast_to(35*np.sin(cross),(len(arc),12)),
        *(arc[:,None,:]+normal[:,None,:]*(np.cos(cross)*19-8)[None,:,None]).transpose(2,0,1)],-1)
    metal('comb','Dark',grid_tris(ridge,wrap_u=True),[0,365,580],58,.44)

    # Cheek plates turn back round the head. First two columns describe
    # the raised metal edging, including the step beneath the orbit.
    guard = [
        (423,204,477, 223,524, 247,558,795),
        (535,204,477, 223,524, 244,566,788),
        (575,204,477, 223,524, 241,565,779),
        (594,185,448, 222,524, 240,565,773),
        (627,143,396, 195,472, 237,567,758),
        (649,143,396, 172,439, 234,569,748),
        (710,143,396, 172,439, 229,579,747),
        (786,143,396, 172,439, 229,584,742),
        (832,143,396, 172,439, 236,585,749)]
    panels, trim = [], []
    for y,x0,d0,x1,d1,w,c,back in guard:
        t = np.linspace(0,np.pi/2,13)
        drop = max(0,(y-649)/183)
        at = lambda d: y-drop*np.interp(d,[396,440,570,650,740],[0,18,78,92,94])
        edge = np.array([[x0,y,d0],[x1,at(d1),d1]])
        trim.append(edge)
        panels.append(np.vstack((edge-[12,0,-7],
            np.stack((w*np.cos(t),at(c+(back-c)*np.sin(t)),c+(back-c)*np.sin(t)),-1))))
    for s in (-1,1):
        P,N = sheet(world(np.array(panels)*[s,1,1]),16*scale,crease=38,center=world([0,625,535]))
        F.add('guard','head','Dark',P,N,col=np.ones_like(P)*.42,ao=.6)
        # Return the lip behind the face of the cheek piece.
        loops = []
        for A,B in trim:
            O = np.array([.76,0,-.65])
            loops.append([A-22*O,A-4*O,A+.07*(B-A),A+.16*(B-A),B-.08*(B-A),B-4*O,B-22*O])
        tones = np.array([.11,.37,2.68,.98,.74,.23,.11])
        enamel('guard_rim',np.array(loops)*[s,1,1],teal*tones[None,:,None],[0,620,525])
    # Continuous hem over both halves of the neck defence.
    hem = np.array(panels)[-2:,1:]
    hem = np.concatenate([hem,hem[:,-2::-1]*[-1,1,1]],axis=1)
    lip = unit((hem[-1]-[0,0,575])*[1,0,1])
    A,B = hem
    loops = np.stack([A-5*lip,A+8*lip,A+11*lip+[0,4,0],B+12*lip,B+6*lip+[0,5,0],B-9*lip],axis=1)
    tone = np.interp(np.abs(B[:,0]),[0,190,215],[.095,.19,.67])
    enamel('neck_rim',loops,teal*(tone[:,None]*[.25,1.7,1.1,.82,.34,.18])[...,None],[0,610,557])

    # Diamond bezel set into the front of the band, with a pyramidal stone.
    corners = np.array([[0,-113,23],[88,0,0],[0,113,-44],[-88,0,0]])
    def jewel(name,mat,sections):
        G = np.array([corners*r+[0,388,d] for r,d in sections])
        if mat=='Silver':
            P = outward(world(grid_tris(G,wrap_u=True)),world([0,388,308]))
            C = P.mean(1)-world([0,388,296])
            tone = np.where(C[:,1]>0,np.where(C[:,0]<0,.96,.62),np.where(C[:,0]<0,.19,.062))
            F.add(name,'head','Enamel',P,corner_normals(P,15),col=tone[:,None,None]*np.ones_like(P)*[1,.92,.91])
        else:
            tone = np.array([.1,.25,.3,1.95,.97,.58,.09,.11])
            enamel(name,G,teal*tone[:,None,None],[0,388,308])
    jewel('bezel','Teal',[(0,341),(.95,341),(1,334),(1,303),(.94,295),(.72,293),(.61,304),(0,308)])
    jewel('brow_stone','Silver',[(.66,312),(.65,289),(0,248)])

    def thorn(base,tip,r,normal):
        axis = unit(np.subtract(tip,base))
        u = unit(np.cross(axis,normal))
        v = np.cross(u,axis)
        # Narrow arrises run from a sunk socket to the point.
        dirs = np.array([v,u,-v,-u])
        dirs = np.array([d*(1-k)+e*k for d,e in zip(dirs,np.roll(dirs,-1,0))
                         for k in (0,.045,.955)])
        levels = [(-85,.48),(-14,.85),(0,1),(8,.96)]
        G = np.array([base+dirs*r*k+axis*h for h,k in levels]+[np.broadcast_to(tip,dirs.shape)])
        if base[0]==0:
            # Seat the front edge against the sloping dome.
            G[:-1,:,1] -= .32*(G[:-1,:,2]-base[2])
        brightness = np.array([2.5,1.18,1.32,2.5,.32,.24,1.5,.28,.34,2.5,1.18,1.32])
        if base[0]:
            brightness = np.array([3.5,1.74,1.38,2.9,.8,.46,1.6,.49,.4,2.8,.87,.54])
            if base[0]<0:
                brightness = np.roll(brightness[::-1],1)
        col = teal*(brightness[None,:]*np.array([.10,.16,.29,1.04,1.76])[:,None])[...,None]
        if base[2] < 400: col *= .42
        enamel('helmet_spike',G,col,base)
    thorn([0,242,465],[0,22,475],90,[0,0,-1])
    thorn([0,306,363],[0,205,373],50,[0,0,-1])
    for s in (-1,1):
        thorn([s*151,293,635],[s*221,181,744],79,[s,0,.28])
        thorn([s*184,407,735],[s*311,321,888],70,[s,0,-1.6])
