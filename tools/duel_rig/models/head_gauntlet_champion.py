"""Gauntlet champion, traced on a 600 pixel copy of the profile."""
import numpy as np
from PIL import Image
from parts_profile import Profile
from face_drawn import pick, _shift
from kit import grid_tris, unit, sweep, round_profile, sheet, corner_normals
from parts_props import turned_piece


def build_head(F, H):
    scale = H.s * .000472
    skin = (195,102,54)
    reg = [(0,0),(600,430)]
    p = Profile(F.M,'gauntlet_champion',(197,369,1.1),(264,343),
                H.place((0,.879,0)),scale,skin,(44,34,35),(reg,reg))
    # Tuck the upper nape under the occiput and flare it inside the collar.
    a = np.arange(20)*np.pi/10
    neck = np.array([np.stack([w*np.sin(a),y+0*a,d-r*np.cos(a)],-1)
                     for y,w,d,r in [(302,91,344,87),(367,102,340,103),
                                      (401,105,337,108),(456,111,337,118),
                                      (515,116,346,121),(560,117,358,120)]])
    q = grid_tris(p.world(neck),True,wrap_u=True)
    F.M.add('neck','neck','Skin',q,corner_normals(q),np.full((*q.shape[:2],2),.004),ao=.45)
    # y, radius, bridge, inner eye, pupil, outer eye, cheek, ear plane, back
    rows = np.array([
        (65,1,326,326,326,326,326,326,327),
        (72,48,278,279,284,294,305,326,374),
        (90,83,235,237,244,263,282,326,410),
        (120,111,204,208,218,239,267,325,446),
        (155,128,184,188,198,220,254,326,471),
        (186,134,175,179,190,213,248,326,485),
        (210,135,163,169,180,204,240,325,490),
        (228,135,155,159,169,196,236,323,491),
        (241,135,155,160,170,198,239,323,491),
        (252,135,161,179,189,217,248,322,490),
        (263,135,165,183,196,226,253,322,488),
        (273,135,155,179,191,219,249,322,485),
        (284,135,138,162,183,208,240,322,482),
        (292,135,125,151,177,202,235,321,480),
        (301,135,120,143,175,201,233,320,477),
        (310,134,119,134,173,199,232,318,473),
        (318,133,123,137,170,197,230,316,469),
        (325,132,134,154,166,194,228,314,466),
        (330,132,145,151,161,191,226,312,463),
        (340,132,138,143,155,186,225,310,458),
        (348,132,134,144,159,189,224,309,454),
        (356,132,135,145,161,190,224,308,450),
        (363,132,142,153,171,195,226,307,446),
        (371,133,136,143,159,188,225,306,441),
        (380,133,136,146,164,192,224,304,434),
        (385,133,142,149,166,191,225,302,428),
        (397,133,140,148,161,189,223,298,407),
        (412,133,131,137,153,182,217,288,358),
        (427,129,122,128,146,173,209,269,328),
        (441,120,117,123,139,163,194,247,300),
        (455,106,117,122,134,155,181,226,271),
        (470,82,121,124,133,148,168,204,237),
        (483,54,132,133,138,146,157,180,201),
        (492,16,151,151,152,153,155,160,169),
        (493,0,157,157,157,157,157,157,157)],float)
    f = np.array([0,.09,.18,.28,.42,.55,.68,.80,.91,.97,1])
    half = []
    for y,w,*depth in rows:
        a = np.arange(1,7)*np.pi/12
        d = np.interp(f,[0,.22,.42,.68,.91,1],depth[:-1])
        d[1] = .78*d[0]+.22*depth[1]
        # Keep the forward white nearly tangent to the frontal plane.
        # Turn outwards at the iris, then sweep back to the outer canthus.
        if 241 <= y <= 284:
            d[:7] = {
                241:[155,158,166,177,183,198,213],
                252:[161,170,189,190,196,209,231],
                263:[165,173,189,190,196,209,231],
                273:[155,165,188,190,196,209,231],
                284:[138,145,164,180,188,201,218]}[y]
        # Round the ala and carry the cheek behind the mouth corner.
        if 292 <= y <= 397:
            d[:7] = {
                292:[125,131,148,167,181,197,214],
                301:[120,125,139,160,182,199,216],
                310:[119,124,138,161,183,200,217],
                318:[123,128,145,165,183,200,217],
                325:[134,139,151,166,183,200,217],
                330:[141,145,155,167,183,200,217],
                340:[137,141,151,165,183,200,217],
                348:[134,139,150,164,183,200,217],
                356:[135,140,151,165,183,200,217],
                363:[138,142,152,165,183,200,217],
                371:[135,139,150,164,183,200,217],
                380:[136,140,151,165,183,200,217],
                385:[140,144,153,166,183,200,217],
                397:[139,143,152,165,182,199,216]}[y]
        d[-2] -= min(w*.12,12)
        # Seat the scalp behind the recessed visor, leaving the rear dome intact.
        d += np.interp(y,[65,90,120,155,186,210],[0,39,53,42,10,0]) * np.interp(f,[0,.8,1],[1,1,0])
        x = np.r_[f,np.cos(a)]*w
        if 252 <= y <= 273:
            x[3] = 44
            d[2:4] = [189.8,190]
        d = np.r_[d,depth[-2]+(depth[-1]-depth[-2])*np.sin(a)]
        half.append(np.stack([x,y+0*x,d],-1))
    G = np.concatenate([np.array(half)[:,1:][:,::-1]*[-1,1,1],half],1)
    # Continuous chart around the jaw. Allocate extra texels to the face.
    u = np.array([0,21,40,62,91,118,146,173,201,232,270,307,334,353,368,378,384])
    u = 512+np.r_[-u[:0:-1],u]
    v = rows[:,0]*1.94+15
    uv = np.stack(np.meshgrid(u,v),-1)
    p.add('head',grid_tris(p.world(G),True),grid_tris(uv,True)/1024)
    Y,X = np.mgrid[:990,112:912]
    x,y,d = pick(G,np.interp(Y,v,np.arange(len(v))),np.interp(X,u,np.arange(len(u)))).transpose(2,0,1)
    def ramp(t,a,b):
        k = np.clip((t-a)/(b-a),0,1)
        return k*k*(3-2*k)
    def mix(a,b,k):
        return a+(b-a)*k[...,None]
    fy = np.interp(y,[65,181,230,264,310,329,363,383,413,493],[184,296,338,369,410,430,460,479,508,579])
    fx = 197+x/1.1
    # Align the first notch with the end of the front moustache.
    shift = np.interp(d,[185,217,256],[0,13,0])*ramp(y,315,353)*ramp(y,418,390)
    side = pick(np.asarray(p.side,float),y,d+shift)
    plain = np.full_like(side,skin)
    # Keep the ear and the metal out of the face projection.
    valid = ramp(y,201,225)*ramp(d,337,308)*ramp(d,117,132)
    valid *= ramp(y,np.interp(d,[120,190,250,320],[209,192,204,242]),np.interp(d,[120,190,250,320],[224,209,222,255]))
    beard = ramp(y,397,435)*ramp(d,343,308)
    base = mix(plain,np.array([38,29,30]),beard)
    valid *= ramp(y,np.interp(d,[115,160,210,270,310,340],[441,493,480,453,427,400]),
                  np.interp(d,[115,160,210,270,310,340],[429,479,467,441,416,390]))
    valid *= ramp(y,266,299)*ramp(d,190,215)
    # The last two beard points belong to the side view.
    cheek = ramp(d,215,222)*ramp(y,300,329)*ramp(y,439,402)
    profile = mix(base,side,valid)
    front_weight = ramp(d,265,232)*ramp(abs(x),133,115)
    front_weight *= ramp(y,174,207)*(1-cheek)
    front_weight *= ramp(fy,np.interp(abs(x),[0,46,80,105,119],[277,311,312,326,356]),
                         np.interp(abs(x),[0,46,80,105,119],[288,322,323,337,367]))
    # Preserve the full arch and both lids on each tile.
    eye = ramp(y,201,219)*ramp(y,292,278)
    front_weight = np.maximum(front_weight,eye*ramp(abs(x),119,106)*ramp(d,278,247))
    for i,atlas in enumerate(p.atlas):
        src = p.sheet.crop((384*i,0,384*i+384,768))
        top = src.crop((0,0,384,300))
        if not i:
            first = top
        dx,dy = _shift(first,top) if i else (0,0)
        # Shift the visible iris a little toward the bridge on the curved lid.
        iris = ramp(y,248,260)*ramp(y,278,269)*ramp(abs(x),27,49)*ramp(abs(x),81,62)
        face = pick(np.asarray(src,float),fy+dy,fx+dx+np.sign(x)*2.2*iris)
        brow = np.interp(abs(x),[0,70,85,99,110,126],[272,313,315,321,337,365])
        face = mix(plain,face,ramp(fy,brow-2,brow+4))
        # Fade the lower edge before the painted silhouette reaches the background.
        border = np.interp(abs(x),[0,25,56,85,109,125,135],[576,572,564,553,540,525,502])
        color = mix(profile,face,front_weight*ramp(fy,border+2,border-10))
        # Register the outer nostril in profile while retaining the front
        # contour at the tip. The wing belongs above the moustache.
        # The strained portraits lift the nose along with the upper lip.
        ny = y + (0,13,17,0)[i]
        wing = ramp(ny,285,299)*ramp(ny,330,326)*ramp(d,126,141)*ramp(d,189,177)
        color = mix(color,pick(np.asarray(p.side,float),ny,d),wing)
        if i in (1,2):
            blend = ramp(d,210,217)*ramp(d,240,224)*ramp(y,316,334)*ramp(y,412,388)
            color = mix(color,side,blend)
        if i in (0,3):
            sweep_weight = ramp(d,173,202)*ramp(d,236,217)*ramp(y,325,337)*ramp(y,429,399)
            color = mix(color,side,sweep_weight)
        atlas.paste(Image.fromarray(np.uint8(np.clip(color,0,255))),(112,0))
        atlas.paste(p.side.crop((320,250,420,385)),(4,540))
    # Cupped ear with a turned helix.
    for s in (-1,1):
        a = np.arange(16)*np.pi/8
        rings=[]
        for r,h in [(0,115),(.72,119),(1,131),(.89,148),(.69,161),(.48,154),(.26,149),(0,148)]:
            y = 317+55*r*np.sin(a)
            d = 369+37*r*np.cos(a)-(y-317)*.23
            rings.append(np.stack([s*(h+(d-369)*.54),y,d],-1))
        q = grid_tris(np.array(rings),s>0,wrap_u=True)
        ear_uv = np.stack([q[...,2]-316,q[...,1]+290],-1)
        # Carry the concha around the leading edge seen from the front.
        ear_uv[...,0] += 6*ramp(q[...,2],373,336)
        ear_uv[np.abs(q[...,0]).mean(1)<130] = (12,12)
        p.add('ear',p.world(q),ear_uv/1024)
    p.finish()

    def gold(name,P,N):
        # Darken the valleys between ridges in the relief.
        tint = np.ones_like(P)
        if name == 'band':
            height = (P[...,1]-p.origin[1])/scale + 18 + (p.origin[2]-P[...,2])/scale*.38
            tint *= np.clip(.92+height[...,None]*.012,.52,1.08)
        if name == 'mask':
            tint *= .76
        F.add(name,'head','Gold',P,N,col=tint,ao=.65)
    # Lower and upper contours of the pushed-up mask, from keel to temple.
    bottom = np.array([(0,165,157),(26,180,165),(60,195,174),(87,187,188),
                       (108,186,207),(127,198,239),(139,219,278),(146,239,331),(146,249,370)])
    top = np.array([(0,47,265),(26,51,269),(60,61,278),(87,76,292),
                    (108,82,310),(127,110,330),(139,147,350),(146,187,365),(146,211,375)])
    def mask(t,v,off=0):
        def curve(r):
            i = min(int(abs(t)),7)
            k = abs(t)-i
            a,b = r[i],r[i+1]
            u = (b-r[i-1])*.5 if i else b-a
            w = (r[i+2]-a)*.5 if i<7 else b-a
            return a+(b-a)*k*k*(3-2*k)+k*(1-k)*((1-k)*u-k*w)
        b,c = curve(bottom),curve(top)
        m = b+(c-b)*v
        m[0] *= np.sign(t)
        n = unit(np.array([t*.15,.74,1.]))
        return p.world(m)+n*scale*(off+10*np.sin(np.pi*v)),n
    ts = np.arange(-8,9)
    # Build each half as concentric loops. The inner return surrounds
    # a recessed dark lining, with continuous gold out to the temple.
    def panel(name,G,s,dark=False,wrap=True):
        P = grid_tris(np.array(G),s<0,wrap_u=wrap)
        N = corner_normals(P,65)
        if dark:
            shade = np.clip(.64-(P[...,1:2]-1.08)*16,.13,.78)
            F.add(name,'head','Hole',P,N,col=np.ones_like(P)*shade,ao=.45)
        else:
            gold(name,P,N)
    for s in (-1,1):
        border = [(i,0) for i in range(6)]+[(6,i/6) for i in range(6)]
        border += [(6-i,1) for i in range(6)]+[(0,1-i/6) for i in range(6)]
        angle = np.arange(24)*np.pi/12-3*np.pi/4
        def socket(k,h):
            return np.array([mask(s*(2.58+1.99*k*np.cos(t)),
                                .53+k*(.268*np.sin(t)-.026*np.cos(t)),h)[0] for t in angle])
        edge = np.array([mask(s*t,v)[0] for t,v in border])
        panel('mask',[edge,socket(1.19,2),socket(1.08,5)],s)
        panel('rim',[socket(1.08,5),socket(1,7),socket(.95,4),socket(.91,-10)],s)
        panel('visor',[socket(.91,-10),socket(.57,-11),socket(0,-11)],s,True)
        panel('mask',[[mask(t*s,v)[0] for t in (6,7,8)] for v in np.linspace(0,1,7)],s,wrap=False)
        panel('return',[[mask(s*t,0,h)[0] for t in range(9)] for h in (-13,0)],s,wrap=False)
    # Close the back of the peaked mask against the bald dome.
    lining = np.array([[mask(t,1)[0] for t in ts],
                       [p.world((t*14,93+abs(t)*14,327)) for t in ts]])
    gold('lining',*sheet(lining,.003,center=p.world((0,255,310))))
    for v in (.065,.966):
        pts,ns = zip(*(mask(t,v,1) for t in ts))
        gold('edge',*sweep(np.array(pts),round_profile(6),np.array(ns),scale=np.full(len(pts),.0033)))
    a = np.linspace(-np.pi/2,np.pi/2,19)
    G = np.array([np.stack([149*np.sin(a),225+57*np.cos(a)+k,352+151*np.cos(a)],-1) for k in (-21,21)])
    gold('band',*sheet(p.world(G),.008,center=p.world((0,260,330))))
    for s in (-1,1):
        for root,tip,w in [
            ((147,167,346),(110,59,284),24),((153,200,364),(127,38,364),29),
            ((161,190,362),(139,107,284),22),((164,207,375),(159,96,410),24),
            ((172,208,369),(155,149,298),19),((166,220,373),(187,147,433),17)]:
            A,B = p.world(np.array([root,tip])*[s,1,1])
            n = unit(np.array([s,0,.94]))
            lateral = unit(np.cross(B-A,n))
            n = unit(np.cross(lateral,B-A))
            # Lenticular sections, with a raised midrib and shaded edges.
            section = np.array([(0,1),(.69,.42),(1,0),(0,-.55),(-1,0),(-.69,.42)])
            G = np.array([[A+(B-A)*t+scale*r*(lateral*w*u+n*18*v) for u,v in section]
                          for t,r in ((0,.12),(.29,.83),(.55,1),(.79,.72),(1,.01))])
            P = grid_tris(G,False,wrap_u=True)
            N = corner_normals(P,53)
            vein = (P-A)@n/scale
            shade = np.clip(.23+.086*vein+.21*N[...,1],.16,1.5)
            F.add('laurel','head','Gold',P,N,col=shade[...,None]*[1,.85,.62],ao=.75)
        turned_piece(F,'boss','head','Gold',np.array([(33,-20),(33,5),(29,11),(23,9),(20,6),(16,14),(8,19),(0,20)])*scale,
                     p.world((162*s,214,373)),(s,.04,.53),16)
