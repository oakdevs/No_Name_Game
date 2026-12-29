"""Oswin's head. Survey coordinates refer to the profile at 600 pixels."""
import numpy as np
from PIL import Image
from parts_profile import Profile
from face_drawn import pick, _shift
from kit import grid_tris, corner_normals


def build_head(F, H):
    identity = [(0, 0), (429, 429)]
    skin = (255, 161, 108)
    p = Profile(F.M, 'oswin', (192.5, 332, 1.24), (220, 261),
                H.place((0, .879, 0)), .000635 * H.s, skin, skin, (identity, identity))
    p.origin += H.s * np.array([0,.016,.005])
    # y, radius, depths at midline, nose wing, pupil, outer eye,
    # cheek, maximum breadth, and back. The chin rolls under the neck.
    rows = [
        (57,0,310,310,310,310,310,310,310),
        (59,23,286,287,289,295,300,310,335),
        (65,45,259,261,265,277,287,309,360),
        (75,65,234,236,242,258,275,308,382),
        (90,85,211,214,221,241,264,307,404),
        (108,102,191,195,204,229,255,305,422),
        (121,111,181,185,194,221,250,303,431),
        (136,118,171,175,186,215,244,301,439),
        (150,123,166,170,181,212,241,300,445),
        (162,126,157,162,176,209,238,299,449),
        (174,129,148,151,166,201,235,298,452),
        (185,130,143,145,156,194,231,297,454),
        (194,131,142,145,157,196,232,296,455),
        (201,132,144,153,166,202,235,295,456),
        (208,132,148,166,183,215,243,294,456),
        (214,132,152,169,185,216,244,293,456),
        (220,132,146,167,184,215,243,292,456),
        (229,133,135,162,181,213,241,290,456),
        (239,134,122,156,176,208,236,288,455),
        (250,135,111,149,170,201,230,285,453),
        (261,136,103,143,168,198,227,281,452),
        (270,137,100,142,168,196,224,278,451),
        (277,138,101,145,167,194,222,275,450),
        (284,139,105,151,165,191,219,272,447),
        (290,140,113,149,164,190,217,269,441),
        (295,140,128,144,162,188,216,266,434),
        (303,141,124,138,159,186,214,263,421),
        (313,142,120,133,156,184,212,260,404),
        (318,142,122,135,157,184,211,258,393),
        (321,142,127,138,158,184,211,257,388),
        (324,142,122,136,156,183,210,256,382),
        (331,142,117,129,151,181,209,253,371),
        (338,142,117,127,149,179,207,250,362),
        (351,141,119,125,146,176,203,244,346),
        (364,139,110,118,138,170,197,237,329),
        (378,135,103,111,130,164,190,229,310),
        (391,128,99,106,123,156,179,217,293),
        (403,119,98,104,118,147,168,202,276),
        (414,109,100,105,116,138,157,190,261),
        (425,95,107,110,118,135,151,180,243),
        (436,78,119,121,126,138,151,174,223),
        (445,59,134,135,138,146,154,170,203),
        (452,35,149,150,152,156,161,166,184),
        (456,0,162,162,162,162,162,162,162)]
    y,w,*depths = np.array(rows,float).T
    f = np.array([0,.055,.11,.165,.22,.27,.33,.39,.45,.51,.57,.63,.69,.75,.81,.86,.90,.94,.971,.992,1])
    front = np.array([np.interp(f,[0,.25,.45,.75,.90,1],r) for r in zip(*depths[:-1])])
    front[:,1:-1] = .5*front[:,1:-1]+.25*(front[:,:-2]+front[:,2:])
    # Round the transition through the temples.
    front[:,-3:] = depths[-2][:,None] - (depths[-2]-depths[-3])[:,None]*[.55,.29,0]
    # Round the nose and recess the nasolabial groove beside the ala.
    front += np.exp(-((y[:,None]-267)/18)**2)*np.interp(f,[0,.10,.20,.29,.36,.43,.55,1],[0,-11,-10,-4,6,4,0,0])
    # A rounded muzzle makes the smile visible edge on.
    front += np.exp(-((y[:,None]-317)/35)**2)*np.interp(f,[0,.25,.56,.75,.90,1],[0,6,17,14,7,0])
    # Hold the depth across the iris constant from upper to lower lid.
    orbit = np.interp(y,[194,207,232,250],[0,1,1,0])[:,None]
    eye = np.interp(f,[0,.16,.29,.42,.54,.75,.9,1],[150,175,177,183,191,216,244,293])
    front += orbit*np.interp(f,[0,.2,.7,.9],[0,1,1,0])*(eye-front)
    front += orbit * np.clip((y[:,None]-220)*.10,-1.2,1.2)*np.interp(f,[0,.23,.55,.75],[0,1,1,0])
    a = np.linspace(0,np.pi/2,9)[1:]
    x = w[:,None]*np.r_[f,np.cos(a)]
    d = np.column_stack((front,depths[-2][:,None]+(depths[-1]-depths[-2])[:,None]*np.sin(a)))
    half = np.stack([x,np.broadcast_to(y[:,None],x.shape),d],-1)
    grid = np.concatenate([half[:,1:][:,::-1]*[-1,1,1],half],1)
    u = 512 + np.arange(-28,29)*17
    uv = np.stack(np.meshgrid(u,40+(y-57)*1.8),-1)
    P = grid_tris(p.world(grid),True)
    valid = np.linalg.norm(np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]),axis=-1)>1e-12
    p.add('head',P[valid],grid_tris(uv,True)[valid]/1024)

    # Invert the surface chart to sample both portraits on one continuous island.
    v,u = np.mgrid[:780,:1024]+.5
    j = np.interp((v-40)/1.8+57,y,np.arange(len(y)))
    X,Y,D = pick(grid,j,(u-512)/17+28).transpose(2,0,1)
    A = np.abs(X)
    def fade(a,b,t):
        k = np.clip((t-a)/(b-a),0,1)
        return k*k*(3-2*k)

    sy = np.interp(Y,[57,120,150,195,220,269,295,318,351,410,456],
                     [207,249,276,313,332,368,387,408,432,482,512])
    side = np.asarray(Image.open(F.picture('drawn/profile_oswin.png')).convert('RGB'),float)
    limit = np.interp(D,[95,109,135,160,190,225,255,280,300],[403,421,442,454,447,428,403,376,334])
    portrait = pick(side,np.minimum(Y,limit)*1024/600,np.maximum(D,np.interp(Y,y,depths[0])+4)*1024/600)
    plain = np.array([248,161,110]) - fade(300,460,Y)[...,None]*[40,48,42]
    for i,tile in enumerate(p.atlas):
        src = p.sheet.crop((384*i,0,384*(i+1),768))
        top = src.crop((0,0,384,270))
        if i==0:
            first = top
        dx,dy = _shift(first,top)
        face = pick(np.asarray(src,float),sy+dy,192.5+dx+X/1.24)
        edge = np.interp(sy,[207,218,240,270,300,340,390,430,460,490,512],
                            [0,43,76,94,103,104,109,114,107,83,12])
        alpha = fade(0,13,edge-A/1.24)*fade(20,17,np.abs(u-512)/17)
        rgb = plain+(face-plain)*alpha[...,None]
        # Keep the neutral eyebrow and lash off the other three expressions.
        weight = fade(249,272,D)
        if i==0:
            lid = fade(195,207,Y)*fade(249,237,Y)
            weight = fade(178,204,D)
            weight += lid*(fade(61,78,A)*fade(20,17,np.abs(u-512)/17)-weight)
            weight = weight + (1-weight)*fade(137,165,D)*fade(238,277,Y)*fade(370,350,Y)
        weight = np.maximum(weight,fade(116,160,D)*fade(347,378,Y))
        # Continue the two temple creases beyond the ear without importing the helix.
        temple = fade(146,169,Y)*fade(210,180,Y)*fade(290,326,D)*fade(415,380,D)
        weight = weight*fade(289,268,D)*fade(75,110,Y) + temple
        # Only carry the painted underside up to the edge of the jaw.
        weight *= 1 - fade(limit-7,limit+8,Y)*fade(181,228,D)
        rgb += (portrait-rgb)*weight[...,None]
        # Keep the chin terminator smooth across the two projections.
        chin = fade(354,399,Y)*fade(255,186,D)
        roll = np.interp(D,[98,121,155,198,230],[411,410,401,382,362])
        pigment = [253,166,114] - fade(roll-9,roll+8,Y)[...,None]*[43,51,42]
        rgb += (pigment-rgb)*chin[...,None]
        # Follow the fold up towards the lobe and soften it into the neck.
        fold = np.interp(D,[96,134,175,217,258,291,306],[416,414,405,393,377,356,325])
        shade = fade(fold-6,fold+9,Y)*fade(324,291,D)*fade(127,193,D)
        rgb *= 1 - shade[...,None]*[.05,.08,.10]
        tile.paste(Image.fromarray(np.uint8(np.clip(rgb,0,255))))
        tile.paste(skin,(0,0,24,24))

    # The pinna is a cupped disc with a raised helix and a full lobe.
    a = np.linspace(0,2*np.pi,25)
    r,lift = np.array([(0,-7),(.24,-6),(.42,-1),(.56,6),(.72,10),(.85,9),
                       (.96,5),(1,0),(.94,-10),(.68,-19),(0,-24)]).T[:,:,None]
    ey = 264+57*r*np.sin(a)
    ed = 336+46*r*np.cos(a)-.19*(ey-260)
    ex = 158+.61*(ed-336)+.20*lift + 4*np.exp(-((ey-302)/13)**2)*r
    ex[8:] += .8*lift[8:]
    ex -= .25*np.maximum(ey-292,0)*r
    ear = np.stack((ex,ey,ed),-1)
    ear_uv = np.stack((210+2*(ed-336-7*(1-r)),887+1.8*(ey-260)),-1)
    for sign in (-1,1):
        P = grid_tris(p.world(ear*[sign,1,1]),sign<0)
        uv = grid_tris(ear_uv,sign<0)
        rear = grid_tris(np.broadcast_to(np.arange(len(r))[:,None,None],ex.shape+(1,)),sign<0).mean((1,2)) > 7
        uv[rear, :, 0] += 500
        valid = np.linalg.norm(np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]),axis=-1)>1e-12
        p.add('ear',P[valid],uv[valid]/1024)
    v,u = np.mgrid[765:1024,:420]+.5
    patch = pick(side,(260+(v-887)/1.8*.97)*1024/600,(336+(u-210)*.48)*1024/600)
    # Shade the lower concha and the curved crease above the lobe.
    bowl = np.exp(-((u-189)/26)**2-((v-892)/33)**2)
    crease = np.exp(-((v-928+.004*(u-176)**2)/5)**2-((u-173)/45)**4)
    patch *= 1 - (.24*bowl+.31*crease)[...,None]
    for tile in p.atlas:
        tile.paste(Image.fromarray(np.uint8(patch)),(0,765))
        back = np.array([244,152,98])-fade(852,1000,v)[...,None]*[41,39,29]
        tile.paste(Image.fromarray(np.uint8(back)),(500,765))
    p.finish()

    # The neck flares behind the jaw, disappearing into the mail.
    ny,nw,nf,nb = np.array([(236,98,213,423),(270,122,193,441),(285,130,185,450),
        (308,131,190,465),(336,132,183,477),(346,133,181,478),(368,136,177,490),
        (383,139,174,496),(399,142,171,501),(415,147,164,504),(432,153,158,507),(456,162,155,509),(485,166,150,512),(526,170,148,516)]).T[:,:,None]
    a = np.linspace(0,2*np.pi,33)
    neck = np.stack((nw*np.sin(a),ny+0*a,(nb+nf-(nb-nf)*np.cos(a))/2),-1)
    P = grid_tris(p.world(neck),True)
    N = corner_normals(P,100)
    # The neck region already becomes rigid at the upper end of the blend.
    F.add('neck','neck','Skin',P,N,np.full(P.shape[:2]+(2,),.004),ao=.25)
