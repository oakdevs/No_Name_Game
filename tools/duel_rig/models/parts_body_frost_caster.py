"""Fitted gown and blue walking boots. Section dimensions in millimetres."""
import numpy as np


def finish_skin(detail, glb):
    """Apply local skin weights to the standard export, keeping the shared binder intact."""
    import json
    import struct
    from pathlib import Path
    path = Path(glb)
    data = bytearray(path.read_bytes())
    size = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20+size])
    bones = [doc["nodes"][i]["name"] for i in doc["skins"][0]["joints"]]

    def array(key):
        a = doc["accessors"][attrs[key]]
        v = doc["bufferViews"][a["bufferView"]]
        dt = {5121:np.uint8, 5126:np.float32}[a["componentType"]]
        return np.ndarray((a["count"],int(a["type"][-1])), dt, data,
                          28+size+v["byteOffset"]+a.get("byteOffset",0))

    # Each diamond takes one set of weights at its pin, so opposite
    # corners cannot be carried off by different folds of the gown.
    with np.load(detail) as source:
        parts = json.loads(source["meta"].tobytes())["parts"]
        for prim in doc["meshes"][0]["primitives"]:
            attrs = prim["attributes"]
            mat = doc["materials"][prim["material"]]["name"]
            # Under the knees keep the near shin's contribution on its
            # own side. Blending both legs all the way to the boot path
            # draws the inside quarter across the ankle in a split stance.
            if "WEIGHTS_1" in attrs:
                x,h,_ = array("POSITION").T
                u = np.clip(.5+x/.100,0,1)
                left = u*u*(3-2*u)
                t = np.clip((.38-h)/.16,0,1)
                t = t*t*(3-2*t)
                j = np.hstack([array("JOINTS_0"),array("JOINTS_1")])
                w = np.hstack([array("WEIGHTS_0"),array("WEIGHTS_1")])
                gown = ((j>=bones.index("dyn_robe0_0")) & (w>0)).any(1)
                for limb in ("thigh","shin"):
                    l,r = (j==bones.index(limb+"_"+side) for side in "lr")
                    both = gown & l.any(1) & r.any(1)
                    share = (w*(l|r)).sum(1)
                    for mask,part in [(l,left),(r,1-left)]:
                        ii,jj = np.where(mask & both[:,None])
                        w[ii,jj] += t[ii]*(share[ii]*part[ii]-w[ii,jj])
                # Keep part of the travel at the calf even when the
                # chains lag the step. Retain the two adjacent chains.
                dynamic = j>=bones.index("dyn_robe0_0")
                shin = (j==bones.index("shin_l")) | (j==bones.index("shin_r"))
                take = .60*t*gown*((w*shin).sum(1)>0)
                delta = w*dynamic*take[:,None]
                w -= delta
                share = (w*shin).sum(1)
                w += w*shin*(delta.sum(1)/np.maximum(share,1e-8))[:,None]
                array("WEIGHTS_0")[:] = w[:,:4]
                array("WEIGHTS_1")[:] = w[:,4:]
            if mat not in ("Pearl","White","Sky","Ice"):
                continue
            xyz = array("POSITION")
            index = {}
            for i,point in enumerate(xyz.round(5)):
                index.setdefault(tuple(point),[]).append(i)
            for k,part in enumerate(parts):
                if part["mat"] != mat:
                    continue
                name = part["name"]
                if name not in ("robe_gem","tabard_gem","mantle","mantle_trim","mantle_gem"):
                    continue
                pts,counts = np.unique(source[f"P{k}"].reshape(-1,3),axis=0,return_counts=True)
                ids = np.array([i for p in pts.round(5) for i in index[tuple(p)]])
                if name in ("robe_gem","tabard_gem"):
                    # The outer apex faces away from the skirt axis.
                    apex = np.argmax(np.linalg.norm(pts[:,[0,2]],axis=1)) if name=="robe_gem" else counts.argmax()
                    pin = index[tuple(pts[apex].round(5))][0]
                    for key in ("JOINTS_0","JOINTS_1","WEIGHTS_0","WEIGHTS_1"):
                        array(key)[ids] = array(key)[pin]
                else:
                    # Let the shoulder bone lift the opening, fading to the
                    # fixed collar and centre back with no hard weight seam.
                    x,y,z = xyz[ids].T
                    t = np.clip((abs(x)-.023)/.087,0,1)
                    rear = np.clip((z+.090)/.101,0,1)
                    f = t*t*(3-2*t)*rear*rear*(3-2*rear)
                    j,w = array("JOINTS_0"),array("WEIGHTS_0")
                    j[ids,0] = bones.index("chest")
                    j[ids,1] = np.where(x>0,bones.index("pauldron_l"),bones.index("pauldron_r"))
                    w[ids,0],w[ids,1] = 1-f,f
    path.write_bytes(data)


if __name__ == "__main__":
    import sys
    finish_skin(*sys.argv[1:])
    sys.exit()


from parts import TAG, v3, facing, unit, grid_tris, corner_normals, box, ball, bone, chain, join, field_mesh, smoothstep, carve


# Height, half width, front and back, fold depth.
SECTIONS = [
    (655,60,56,-45,0),(630,66,60,-50,0),(605,80,65,-63,1),
    (574,95,70,-76,2),(540,103,73,-83,3),(504,109,79,-89,4),
    (453,116,86,-98,5),(382,130,96,-111,6),(304,146,106,-124,7),
    (228,161,116,-137,8),(165,175,122,-148,9),(104,188,128,-159,10)]


def skirt(F,s,outer=False):
    rows = SECTIONS
    a = np.linspace(0,np.pi,25)
    if outer:
        rows = [(652,67,65,-53,0),(628,76,68,-59,0),(605,88,73,-70,0),
                (570,104,79,-83,0),(542,115,84,-92,0)]
        a = np.linspace(.34,np.pi,15)
    G = []
    for h,w,f,b,fold in rows:
        # Round the quarters out over the two boot paths.
        power = 1 - .29*np.clip((540-h)/230,0,1)
        t = fold*.54*np.sin(4*a)**2
        G.append(np.stack([s*(w-t)*np.sin(a)**power, h+0*a,
                           (f+b)/2+((f-b)/2-t)*np.sign(np.cos(a))*abs(np.cos(a))**power],-1))
    G = np.array(G)*.001
    F.cloth("peplum" if outer else "coat", "gown:robe", "Sky" if outer else "Navy",
            G,.005,60,(0,.42,0),None)
    return G


def leg(F,s):
    tag = TAG[s]
    # Height, distance from centre, half width, front and back coordinates.
    # The calf peaks well above the ankle.
    def loft(name,region,mat,rows,count=16,power=1,close=False):
        a = np.arange(count)*2*np.pi/count
        x,z = [np.sign(q)*abs(q)**power for q in (np.sin(a),np.cos(a))]
        G = []
        for h,c,w,f,b in rows:
            G.append(np.stack([s*(c-14+w*x),h+0*x,(f+b+(f-b)*z)/2],-1))
        G = np.array(G)*.001
        if name == "welt":
            # Arch rises out of the forefoot and meets the heel.
            z = G[-1,:,2]
            G[-1,:,1] = .002 + .012*smoothstep(.061,.004,z) + .004*smoothstep(.109,.138,z)
        if region in ("boot","foot"):
            # Turn from the ankle, leaving the shaft centred over the heel.
            dx = s*G[:,:,0]-.086
            dz = G[:,:,2]+.012
            angle = .14*np.clip((.15-G[:,:,1])/.07,0,1)
            G[:,:,0] = s*(.086+dx*np.cos(angle)+dz*np.sin(angle))
            G[:,:,2] = dz*np.cos(angle)-dx*np.sin(angle)-.012

        F.tube(name,region,mat,G,48,side=tag)
        if close:
            for ring,d in [(G[0],1),(G[-1],-1)]:
                P = np.stack([ring,np.roll(ring,1,0),np.broadcast_to(ring.mean(0),ring.shape)],1)
                N = np.broadcast_to(v3(0,d,0),P.shape)
                F.add(name+"_cap",region,mat,facing(P,N),N,side=tag)

    # The gown replaces the covered leg above the calf.
    loft("shaft","boot","Boot",[
        (266,87,16,9,-26),(235,89,20,12,-32),(202,92,24,16,-38),
        (154,96,29,19,-44),(116,99,30,21,-44),(84,100,33,29,-46)],close=True)
    loft("vamp","boot","Boot",[
        (116,100,30,23,-44),(94,100,34,33,-48),(80,100,41,58,-51),
        (76,100,44,79,-52),(73,100,48,101,-52),(68,100,51,117,-52),
        (60,100,53,128,-52),(50,100,54,134,-51),
        (39,100,55,136,-51),(26,100,54,134,-50)],20,.87)
    loft("welt","foot","Boot",[
        (31,100,55,134,-51),(27,100,57,138,-54),(17,100,57,138,-54),
        (2,100,56,136,-53)],24,.85,True)
    loft("heel","foot","Boot",[(18,100,44,7,-53),(3,100,43,5,-52),
                              (0,100,41,3,-50)],16,.79,True)
    loft("tread","foot","Boot",[(8,100,54,134,48),(0,100,52,130,54)],16,.82,True)


def sleeve(F,s):
    tag=TAG[s]
    a,b,c=[F.j(k+"_"+tag) for k in ("uarm","farm","hand")]
    u,v=unit(b-a),unit(c-b)
    end=b+.72*(c-b)
    t=np.arange(20)*np.pi/10
    def ring(o,d,r):
        x=unit(np.cross(d,[0,0,1]))
        return o+r*(np.outer(np.cos(t),x)+np.outer(np.sin(t),np.cross(d,x)))
    rows=[ring(a-.01*u,u,.032),ring(a+.05*u,u,.035),
          ring(b-.036*u,unit(3*u+v),.036),ring(b,unit(u+v),.038),
          ring(b+.033*v,unit(u+3*v),.041),ring(end-.044*v,v,.043),
          ring(end-.026*v,v,.047),ring(end,v,.052)]
    F.tube("sleeve","sleeve","Navy",rows,side=tag)
    for name,mat,profile in [
        ("band","Sky",[(-48,36),(-46,38),(-27,41),(-25,39)]),
        ("cuff","White",[(-30,39),(-28,43),(-22,45),(-4,48),(1,47),(3,43),(2,39)]),
        ("lining","Dark",[(2,39),(-18,36),(-42,24)])]:
        G=np.array([ring(end+v*z*.001,v,r*.00121) for z,r in profile])
        if name=="lining":
            P=grid_tris(G,wrap_u=True)
            P=facing(P,grid_tris(G.mean(1,keepdims=True)-G,wrap_u=True))
            F.add(name,"farm",mat,P,corner_normals(P,70),side=tag)
        else:
            F.tube(name,"farm",mat,G,side=tag)
    F.limb_wrap(s,b,c,.38,1.03,(.027,.024),"White","farm",folds=0,h=0,name="glove_cuff")


def glove(F, s, scale=1.055):
    mat, uv, tint = "White", .004, (.74,.72,.81)
    tris = 940
    curl = .08 if s==1 else .65
    t = TAG[s]
    el, wr, fa = F.forearm_frame(s)[:3]
    W = F.bones["weapon"][1]
    y, z = W[:, 1], W[:, 2]
    if s==1:
        z=unit(v3(.25,-1,.10))
        y=unit(np.cross(z,v3(-.16,0,1)))
    M = np.stack([np.cross(y, z) * s, y, z], 1)  # x: to the thumb
    b = unit((-fa) @ M) * 0.050

    # Knuckle, two bends and tip of the four fingers, first to little; then the thumb.
    fingers = []
    for x, z0, ln, r, bow in ((0.0225, 0.050, 0.94, 0.0098, 0.80), (0.0075, 0.054, 1.04, 0.0102, 0.95), (-0.0075, 0.052, 0.98, 0.0098, 1.15), (-0.0215, 0.046, 0.82, 0.0088, 1.45)):
        g = bow * curl
        fan = x * 0.16
        fingers.append(([v3(x * 0.92, 0.000, z0 - 0.018), v3(x, 0.001, z0 + 0.004), v3(x + fan * 0.6, 0.004 + 0.010 * g, z0 + 0.030 * ln), v3(x + fan, 0.012 + 0.024 * g, z0 + 0.050 * ln), v3(x + fan * 1.2, 0.020 + 0.036 * g, z0 + 0.062 * ln)], [r * 1.12, r * 1.08, r, r * .99, r * .88]))
    thumb = ([v3(0.012, 0.000, -0.004), v3(0.032, 0.010, 0.014), v3(0.043, 0.022, 0.034), v3(0.046, 0.034, 0.050)], [0.0150, 0.0130, 0.0108, 0.0092])

    def f(p):
        q = (p - wr) @ M / scale
        d = box(q, (0, -0.002, 0.026), (0.0300, 0.0120, 0.0290), 0.0110)
        d = join(d, bone(q, b, (0, -0.001, 0.004), 0.0230, 0.0235), 0.018)
        d = join(d, ball(q, (0.018, 0.005, 0.014), (0.0140, 0.0100, 0.0200)), 0.008)  # ball of the thumb
        d = join(d, ball(q, (-0.018, 0.004, 0.018), (0.0110, 0.0080, 0.0220)), 0.008)
        d = carve(d, ball(q, (0, 0.017, 0.030), (0.0160, 0.0085, 0.0200)), 0.010)
        near = np.stack([chain(q, *g, 0.004) for g in fingers], -1)
        e = near[..., 0]
        for i in range(1, 4):
            e = join(e, near[..., i], 0.0022)
        two = np.sort(near, -1)
        furrow = np.clip(1 - (two[..., 1] - two[..., 0]) / 0.0045, 0, 1) * smoothstep(0.044, 0.058, q[..., 2])
        d = join(d, e, 0.006)
        return join(d, chain(q, *thumb, 0.005), 0.008) * scale, furrow

    P, N = field_mesh(lambda p: f(p)[0], wr - v3(.07,.143,.05) * scale, wr + v3(.07,.085,.09) * scale, 0.0022 * scale, tris)
    col = 1 - f(P)[1][..., None] * (1 - np.array(tint))
    F.add("open_hand", "hand", mat, P, N, np.full(P.shape[:2] + (2,), uv), col, side=t, ao=0.8)
