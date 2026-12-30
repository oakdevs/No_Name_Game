"""Leg sections and low walking heels in millimetres."""
import numpy as np
from parts import TAG, v3, facing, unit, corner_normals, sweep, bar, surface_normals, at


def leg(F,s):
    tag = TAG[s]
    # Height, distance from centre, half width, front and back coordinates.
    # The knee leads the shin. The calf peaks well above the ankle.
    def loft(name,region,mat,rows,count=16,power=1,close=False):
        a = np.arange(count)*2*np.pi/count
        x,z = [np.sign(q)*abs(q)**power for q in (np.sin(a),np.cos(a))]
        G = []
        for y,c,w,f,b in rows:
            G.append(np.stack([s*(c+w*x),y+0*x,(f+b+(f-b)*z)/2],-1))
        G = np.array(G)*.001
        if name == "shaft":
            G[:,:,0] = s*(G[:,:,0]*s - np.interp(G[:,:,1],[.15,.28,.395],[0,.018,.019]))
            G[:,:,0] += s*(.79-1)*x*np.array([r[2] for r in rows])[:,None]*.001
            G[:,:,2] = (G[:,:,2]+.009)*.76-.009
        if region in ("boot", "foot"):
            dx = s*G[:,:,0]-.083
            dz = G[:,:,2]+.012
            if s < 0:
                # In guard the trailing foot turns outwards. Set its heel
                # further inside the swept hem without moving the joint.
                inset = np.clip((.275-G[:,:,1])/.14,0,1)
                dx -= .016*inset
                dz += .021*inset
            dz -= .245*np.maximum(dz-.032,0)
            angle = .105*np.clip((.15-G[:,:,1])/.07,0,1)
            G[:,:,0] = s*(.083+dx*np.cos(angle)+dz*np.sin(angle))
            G[:,:,2] = dz*np.cos(angle)-dx*np.sin(angle)-.012
        # Bring the lower shin in under the robe and roll the toe.
        G[:,:,0] -= s*np.interp(G[:,:,1], [.1,.20,.33],[.033,.022,.003])
        if name in ("vamp","welt","sole","tread"):
            z = G[:,:,2]
            lift = .010*np.clip((z-.055)/.033,0,1)**2
            arch = .013*np.exp(-((z+.003)/.030)**2)
            G[:,:,1] += (lift+arch)*np.clip((.058-G[:,:,1])/.034,0,1)
            if name == "tread":
                G[-1,:,1] -= G[-1,:,1].min()
        F.tube(name,region,mat,G,48,side=tag)
        if close:
            for ring,d in [(G[0],1),(G[-1],-1)]:
                P = np.stack([ring,np.roll(ring,1,0),np.broadcast_to(ring.mean(0),ring.shape)],1)
                N = np.broadcast_to(v3(0,d,0),P.shape)
                F.add(name+"_cap",region,mat,facing(P,N),N,side=tag)

    # Cover the extended shin in the dodge. Taper inside the lining
    # below the knee, which would cut through the panel during a cast.
    loft("shaft","boot","Glove",[
        (275,70,22,5,-43),(226,73,28,14,-46),(166,79,26,18,-42),(101,83,25,16,-42),
        (78,83,27,21,-43)],12,close=True)
    loft("vamp","boot","Glove",[
        (108,83,24,14,-39),(87,83,27,22,-43),(62,83,30,43,-45),
        (51,83,32,75,-46),(45,83,34,91,-46),(35,83,35,98,-45),
        (15,83,35,99,-45)],16,.87)
    loft("welt","foot","Gold",[
        (18,83,34,98,-44),(16,83,35,101,-46),(12,83,35,101,-46)],32,.85)
    loft("sole","foot","Glove",[
        (13,83,35,101,-46),(7,83,35,101,-46)],32,.85,True)
    loft("heel","foot","Glove",[
        (21,83,27,2,-44),(10,83,24,-5,-44),(0,83,23,-7,-42)],16,.84,True)
    loft("tread","foot","Glove",[
        (10,83,34,100,8),(3,83,33,99,18),(0,83,31,96,24)],24,.86,True)


def reshape(part):
    part["N"] = corner_normals(part["P"], 85)


def drape_head(F):
    from PIL import Image
    # The exporter supports cutout alpha. A fine open weave leaves the
    # border opaque and shows the colour of the locks between threads.
    path = F.picture("veil_queen_silk.png")
    silk = Image.open(path).convert("RGBA")
    y,x = np.indices((silk.height,silk.width))
    edge = (x<10)|(x>=silk.width-10)|(y>=silk.height-9)
    silk.putalpha(Image.fromarray(np.where(edge|((x+2*y)%5<2),255,0).astype('uint8')))
    silk.save(path)
    F.M.materials["Silk"]["alpha_mask"] = True
    core = next(p for p in F.M.parts if p["name"]=="roll")
    for p in F.M.parts:
        x,y,z = p["P"].transpose(2,0,1)
        if p["name"] == "roll" and p["region"] in ("dyn:hair0","dyn:hair1","dyn:hair2"):
            t = np.clip((.815-y)/.190,0,1)
            z += np.interp(t,[0,.2,.45,.67,.87,1],[0,.012,.051,.074,.088,.091])
            if p is core:
                # Fill the inside of the turn below the shoulder.
                z += np.interp(y,[.65,.71,.78,.84],[.006,.025,.023,0])
                y -= .044*t
            elif p["region"]=="dyn:hair1":
                z += .014*np.clip((.76-y)/.09,0,1)
            z += np.interp(y,[.60,.66,.725,.78,.84,.91],[0,.012,.034,.022,.009,0])
            y -= .047*t
            # Round the return and bury the ends in the roll against the back.
            z -= .025*np.exp(-((y-.633)/.038)**2)
            z += .026*np.clip((.614-y)/.037,0,1)
            y += .008*np.clip((.602-y)/.028,0,1)
            reshape(p)
        if p["name"] == "veil":
            u,t = p["uv"].transpose(2,0,1)
            # Follow a narrow bias fold, then turn the trailing corner under.
            w = np.clip(t/.19,0,1)
            tx = np.interp(t,[0,.24,.52,.70,.91,1],[.074,.117,.164,.186,.172,.141])
            tz = np.interp(t,[0,.26,.51,.72,.87,1],[.018,-.030,-.072,-.108,-.146,-.111])
            width = np.interp(t,[0,.32,.55,.72,1],[.01,.038,.055,.066,.008])
            x += w*(np.sign(x)*(tx+.012*np.sin(7*u+5*t)*np.sin(3*t))-x)
            z += w*(tz+width*(.5-u)+.010*np.sin(t*13+u*4)-z)
            y += w*(1.014-.39*t+.030*u*np.sin(np.pi*t)+.022*u*t**3-y)
            reshape(p)


def relaxed_hand(F):
    from parts_magic import open_hand
    wrist,axis = F.forearm_frame(1)[1:3]
    palm = v3(-.80,0,-.62)
    palm = unit(palm-axis*(palm@axis))
    old = F.bones["weapon"]
    F.bones["weapon"] = (wrist,np.stack([np.cross(palm,axis),palm,axis],1))
    open_hand(F,1,"Glove",.62,curl=.32,tris=1050,tint=(.62,.58,.66))
    F.bones["weapon"] = old
    glove = F.M.parts[-1]
    P = glove["P"]
    span = np.cross(palm,axis)
    reach = (P-wrist)@axis
    fan = np.clip((reach-.026)/.046,0,1)
    P += (.52*fan*((P-wrist)@span))[...,None]*span
    reshape(glove)


def gown(F):
    from parts import grid_tris
    region = "gown:robe"
    # All layers share one flared profile. Offsets taper into the sash.
    rows = np.array([
        [96,185,173],[150,174,163],[210,162,152],[280,148,140],
        [350,135,128],[420,120,114],[490,104,98],[550,88,82],
        [590,78,72],[625,67,61],[660,54,50],[693,44,44]])*.001

    def point(a,y,off=0):
        r,d = (np.interp(y,rows[:,0],q) for q in rows.T[1:])
        fold = .006*np.cos(10*a)*np.clip((.50-y)/.38,0,1)
        extra = off*np.clip((.698-y)/.21,0,1)+fold
        # The back foot plants behind the body during recoil. Cut a
        # longer sweep into the back half without widening the front.
        back = np.clip((.48-y)/.38,0,1)*np.maximum(-np.cos(a),0)
        return np.stack([(r+extra)*np.sin(a),y+0*a,(d+extra)*np.cos(a)-.006-(.057+.025*np.sin(2*a)**2)*back],-1)

    def face(name,mat,G,tint=None):
        G = np.array(G)
        T = facing(grid_tris(G),grid_tris(surface_normals(G,(0,.4,0))))
        F.add(name,region,mat,T,corner_normals(T,60))
        if tint is not None:
            F.M.parts[-1]["col"] = np.broadcast_to(tint,T.shape).copy()

    a = np.linspace(0,2*np.pi,81)
    # Keep the seam away from the centre front.
    base = [point(a+np.pi,y) for y in rows[::-1,0]]
    F.cloth("robe",region,"Robe",base,.004,75,(0,.4,0),("Gold","b",.019,.004))

    for side in [-1,1]:
        # Join the lilac insets at the side, beneath the two swags.
        for name,off,start,low,trim in [
            ("robe_long",.006,67,[.221,.202,.194,.202,.221],"Gold"),
            ("drape_low",.014,16,[.676,.297],"Violet"),
            ("drape",.021,16,[.685,.446],"Gold")]:
            end = 113 if name=="robe_long" else 180
            angle = np.linspace(start,end,31)
            a = np.radians(side*angle)
            if name=="robe_long":
                knots = np.linspace(start,end,len(low))
                low = np.interp(angle,knots,low)
            else:
                # Ease the hanging edges into the centre back.
                t = (angle-start)/(end-start)
                low = low[0]+(low[-1]-low[0])*np.sin(t**.69*np.pi/2)
            face(name,"Robe",[point(a,.693+(low-.693)*t,off) for t in np.linspace(0,1,10)])
            width = np.minimum(.692-low,.022 if trim=="Violet" else .016)
            face(name+"_trim",trim,[point(a,low+width*t,off+.002) for t in [1,.5,0]])

        for rear in (False, True):
            def inset(u,t,off):
                a = side*np.radians(31+37*u)
                if rear:
                    a = side*np.pi-a
                low = .182+.039*np.minimum(u*1.35,1)
                return point(a,.565+(low-.565)*t,off)

            u = np.linspace(0,1,11)
            t = np.linspace(0,1,13)
            Q = np.array([inset(u,v,.008) for v in t])
            # The pale material accepts a lilac tint without changing the sash.
            face("gauze","Paper",Q,[.62,.37,.76])
            P = F.M.parts[-1]["P"]
            angle = np.arctan2(abs(P[...,0]),abs(P[...,2]+.006))
            sheen = .84+.16*np.cos(9*(angle-.80))
            F.M.parts[-1]["col"] *= sheen[...,None]
            face("gauze_trim","Gold",[inset(u,v,.011) for v in [.953,1]])
            face("gauze_edge","Gold",[inset(np.array([0,.13]),v,.011) for v in t])
            n = surface_normals(Q,(0,.4,0))
            F.gem("gauze_diamond",region,"Gold",at(Q,.56,.82),at(n,.56,.82),v3(0,1,0),.016,.024,.009)

    for side in [1,-1]:
        G = []
        for y in np.linspace(.694,.288,14):
            u = np.linspace(-1,1,7)
            x = u*np.interp(y,[.288,.45,.57,.694],[.058,.048,.032,.014])
            h = y-.066*(1-abs(u))*np.clip((.39-y)/.102,0,1)
            a = np.arcsin(x/np.interp(h,rows[:,0],rows[:,1]))
            # Let the rear tab settle onto the skirt below the swags.
            off = .009 if side>0 else np.interp(h,[.22,.31,.44],[.008,.021,.033])
            Q = point(a if side>0 else np.pi-a,h,off)
            Q[:,0] = x
            G.append(Q)
        Q = np.array(G)
        F.cloth("panel",region,"Panel",Q,.003,60,(0,.4,0),("Gold","blr",.013,.003))
        N = surface_normals(Q,(0,.4,0))
        def spot(y):
            t = np.interp(-y,-Q[:,3,1],np.linspace(0,1,len(Q)))
            n = unit(at(N,.5,t))
            return at(Q,.5,t)+n*.001,n
        q = np.array([spot(y) for y in np.linspace(.686,.500,8)])
        F.add("panel_line",region,"Gold",*sweep(q[:,0],bar(.008,.004,.3),q[:,1],scale=[1]*7+[.15]))
        for y,w,h,mat in ((.466,.012,.0215,"Gold"),(.3825,.029,.047,"Amethyst"),(.296,.0115,.0205,"Gold")):
            p,n = spot(y)
            F.gem("panel_gem",region,mat,p,n,v3(0,1,0),w,h,.006,"Gold" if mat=="Amethyst" else None,.006)
