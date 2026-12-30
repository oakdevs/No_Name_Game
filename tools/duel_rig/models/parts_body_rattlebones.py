"""Sections in millimetres in the standing figure. +Z faces the opponent."""
import numpy as np
from parts import (TAG, at, corner_normals, dome, grid_tris, outward, rot,
                   sheet, smoothstep, unit, v3)
from parts_bones import bone_rod
from parts_props import v_roll
from parts_tattered import torn, valleys


def legs(F, s):
    t = TAG[s]

    def section(name, region, mat, rows, count=14, tilt=0):
        # height, distance from midline, half breadth, front and back limits
        a = np.arange(count)*2*np.pi/count
        grid = []
        for y,x,w,f,b in rows:
            z = (f+b)/2 + (f-b)/2*np.cos(a)
            h = y + tilt*(z-(f+b)/2)
            grid.append(np.stack([s*x+w*np.sin(a), h, z],1)*.001)
        F.tube(name,region,mat,grid,side=t)

    section('breeches','leg','Suit',[
        (550,60,35,41,-51),(517,71,41,46,-63),(477,81,49,55,-63),
        (434,92,54,67,-57),(398,101,53,77,-41),(364,104,50,80,-34),
        (350,105,47,77,-29),(342,106,47,65,-26),(329,108,43,59,-26),
        (318,109,42,54,-23),(308,110,41,50,-18),(294,112,44,45,-32),
        (272,115,49,46,-49),(249,119,49,37,-55),(224,122,44,34,-54),
        (206,125,40,31,-49),(177,129,32,21,-40),(143,130,25,14,-33)])
    section('patella','kneecap','Bone',[
        (378,108,1,77,76),(373,108,12,84,52),(357,108,30,90,24),
        (342,108,46,93,8),(332,108,49,95,4),(324,108,46,92,7),
        (318,108,30,86,21),(302,108,17,81,47),(299,108,6,75,65),
        (300,108,.1,71,70)],12)
    for k in (-1,1):
        section('tibia','shin','Bone',[
            (324,109+k*25,3,54,50),(319,110+k*25,14,64,27),
            (305,111+k*20,19,69,21),(284,114+k*14,15,60,21),
            (252,118+k*12,13,50,16),(226,122+k*13,14,44,10),
            (208,124+k*15,16,43,6),(165,128+k*15,11,24,1)],9)
    boot(F,s)
    section('boot_shaft','boot','Boot',[
        (178,128,49,42,-56),(159,129,56,46,-66),(144,130,58,49,-69),(128,130,57,48,-70),
        (101,132,56,46,-67),(75,132,54,46,-65)],16)
    section('anklet','shin','Rust:cuff',[
        (189,126,46,40,-51),(196,126,63,59,-71),(194,126,67,62,-75),
        (185,127,67,61,-75),(182,127,63,57,-71),(146,130,66,59,-77),
        (144,130,70,63,-81),(134,131,70,63,-81),(131,131,65,58,-76),
        (132,131,45,36,-54)],18,.075)
    for a in np.radians(np.arange(24,360,60)):
        d = v3(np.sin(a),0,np.cos(a))
        c = v3(s*.129,.164+.005*np.cos(a),-.008)+d*.065
        F.add('stud','shin','Steel',*dome(c,d,.014,.009,9,3),side=t)


def skirts(F):
    for s in (1,-1):
        # A separate sweep of pleats over each thigh.
        a = np.radians([9,11,14,18,22,26,30,36,42,49,56,64,72,80,90,99,108,117,126,135,144,153,161,169,177])
        hem = [410,387,400,419,382,412,435,423,410,430,416,392,421,
               410,389,426,416,439,434,467,473,486,493,501,505]
        grid = []
        for v in [0,.19,.46,.74,1]:
            y = .55+v*(np.array(hem)*.001-.55)
            u = (.55-y)/.15
            w = np.interp(y,[.35,.40,.432,.477,.517,.55],[.179,.17,.161,.146,.126,.108])
            r = .097+.009*u
            pleat = (.002+.005*v)*np.cos(12*a+.5*v)
            power = 2.1+1.7*np.minimum(u*2,1)
            scale = (np.sin(a)**power+abs(np.cos(a))**power)**(-1/power)
            x = (w+pleat)*np.sin(a)*scale
            z = (r+pleat)*np.cos(a)*scale+.005*u
            z -= .012*v**2*np.maximum(0,np.cos(a))**5
            z += .027*v*np.maximum(0,-np.cos(a))**3
            grid.append(np.stack([s*x,y,z],1))
        torn(F,'kilt','tasset','Cloak',grid,(0,.46,0),side=TAG[s],
             tone=valleys(np.array(grid),(0,.46,0)))
        u = np.linspace(0,1,15)
        end = np.interp(u,[0,.20,.56,1],[.533,.491,.462,.49])
        grid = []
        for v in np.linspace(0,1,6):
            y = .549 + v*(end-.549)
            angle = np.radians(22+u*100)
            power = 2.2+1.7*np.minimum((.55-y)/.075,1)
            scale = (np.sin(angle)**power+abs(np.cos(angle))**power)**(-1/power)
            w = np.interp(y,[.462,.477,.517,.549],[.169,.163,.141,.119])
            x = s*w*np.sin(angle)*scale
            z = (.110+(.55-y)*.17)*np.cos(angle)*scale+.004*v
            grid.append(np.stack([x,y,z],1))
        G = np.array(grid)
        F.plate('flap','tasset',G,'Leather',(0,.485,0),side=TAG[s],
                trim=('Leather','lbr',.012,.005))
        p = at(G,.46,.54)
        n = unit(v3(.92*s,.34,.32))
        F.add('flap_stud','tasset','Steel',*dome(p,n,.012,.009,9,3),side=TAG[s])
    a = np.linspace(-1,1,15)
    g = []
    for v in np.linspace(0,1,6):
        y = .548 - v*(.548-np.array([373,390,352,321,357,343,305,272,299,345,328,365,388,370,401])*.001)
        z = np.interp(y,[.27,.38,.47,.548],[.116,.141,.128,.101])+.007*np.cos(a*9+v)*v
        g.append(np.stack([a*(.037+.007*v),y,z],1))
    torn(F,'banner','dyn:tabard0','Cloak',g,(0,.44,0),tone=valleys(np.array(g),(0,.44,0)))


def mantle(F):
    u = np.linspace(-1,1,41)
    a = abs(u)
    rows = []
    tones = []
    hem = np.interp(np.arange(41),
        [0,2,3,5,7,9,11,13,14,16,18,20,23,24,26,28,30,32,35,36,38,40],
        [.201,.282,.251,.163,.249,.211,.18,.253,.227,.277,.226,.148,.255,.214,
         .185,.272,.233,.207,.158,.214,.279,.197])
    # Each trough sits forward of the lip above it.
    for y,w,sag,depth,shade in [
        (.825,.109,.027,.120,.7),(.808,.117,.048,.158,1),(.798,.121,.064,.129,.22),
        (.782,.126,.080,.162,1),(.772,.131,.105,.129,.18),(.750,.135,.130,.169,1),
        (.732,.14,.157,.128,.14),(.697,.145,.187,.178,1),(.654,.153,.208,.142,.17),
        (.555,.172,.164,.191,1),(.478,.19,.109,.204,1),(.420,.20,.075,.214,1),
        (.369,.214,.045,.226,1),(.315,.228,.019,.239,1),(.15,.25,0,.25,1)]:
        h = y-sag*(1-a**1.23) if y>.15 else hem
        wave = np.cos(u*4*np.pi+.35*y)
        f = (.003+.018*smoothstep(.68,.32,h))*wave
        edge = np.interp(h,[.15,.35,.51,.64,.74,.82],[.142,.102,.065,.054,.082,.095])
        z = -depth*(1-a**5)-edge*a**5 + f*(.22+.78*a)
        # A continuous sweep across the lower rows, independent of the
        # height of each torn tip. Keep the inner folds behind the heels.
        sweep = -.244+.20*(h-.16)+.117*a**3
        sweep += .013*np.sin(4*np.pi*a)*np.sin(np.pi*a)
        z += smoothstep(.50,.32,h)*(sweep-z)
        if y == .15:
            w = .228+(.32-h)*.16
        rows.append(np.stack([u*w,h,z],1))
        tones.append((shade+(1-shade)*a**3)*(1-.21*(1+wave)*a**.65))
    G = np.array(rows)
    mid = (0,.45,0)
    torn(F,'cape','cape','Cloak',G,mid,slits=[(2,11,13,.015),(16,10,13,.009),(27,9,12,.009),(38,11,13,.015)],
         tone=valleys(G,mid,.45,.009)*tones,thick=.008,crease=31,share=smoothstep(.73,.51,G[...,1]))
    F.cowl([
        v_roll(.113,.117,.836,front=.048,back=.019,z=-.026,r=.016,r_front=.009,wide=(78,80)),
        v_roll(.122,.115,.815,front=.039,back=.049,z=-.024,r=.016,r_front=.009,wide=(80,79))
    ],base=None,tris=880)

def boot(F,s):
    """Vaulted toe, sloping vamp and segmented tread under a continuous welt."""
    tag = TAG[s]
    ground = F.j("foot_"+tag)*[1,0,1]
    turn = rot((0,1,0),4*s)

    def place(rows):
        return np.array(rows)*.001 @ turn.T + ground

    # Transverse arches from the heel round to the toe. The steel turns
    # back over the instep and shares its last edge with the leather.
    a = np.linspace(0,np.pi,17)
    rows = []
    for z,w,h,rake in [
        (-78,2,55,1),(-76,23,76,6),(-70,40,105,10),(-57,55,139,16),
        (-36,66,152,12),(-10,70,154,0),(15,71,152,-7),(36,75,139,-11),
        (49,80,125,-4),(53,82,119,4),(56,84,121,4),(61,84,122,4),
        (93,83,122,-2),(116,77,115,-3),(136,63,101,-2),(149,43,82,0),
        (153,24,64,0),(155,2,43,0)]:
        rows.append(np.stack([w*np.cos(a),37+(h-37)*np.sin(a)**.84,z+rake*np.sin(a)],1))
    for name,region,mat,arches in [('vamp','foot','Boot',rows[:10]),('toe','foot','Rust:cuff',rows[9:])]:
        P,N = sheet(place(arches),.003,crease=55,back=False,center=place((0,45,40)))
        F.add(name,region,mat,P,N,side=tag)

    # Welt outline in plan, then smaller pads with open grooves between.
    def width(z):
        return np.interp(z,[-86,-80,-66,-40,0,60,90,118,140,151,159],
                         [13,39,61,72,75,87,89,83,69,50,18])
    def pad(name,zs,lo,hi,bevel):
        z = np.r_[zs,zs[::-1]]
        x = width(z)*np.repeat([1,-1],len(zs))
        mid = z.mean()
        G = []
        for y,k in [(lo,0),(lo,1-bevel),(lo+3,1),(hi-3,1),(hi,1-bevel),(hi,0)]:
            G.append(np.stack([x*k,y+0*z,mid+(z-mid)*k],1))
        P = outward(grid_tris(place(G),wrap_u=True),place((0,(lo+hi)/2,mid)))
        # The cap fans collapse one triangle per quad at the centre.
        P = P[np.linalg.norm(np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]),axis=1)>1e-10]
        F.add(name,'foot' ,'Boot',P,corner_normals(P,40),side=tag)
    pad('welt',[-86,-80,-66,-40,0,60,90,118,140,151,159],16,46,.05)
    for zs in [[-85,-80,-66,-56],[-51,-36,-18],[12,28,43],[48,65,78],[83,99,113],[118,140,151,158]]:
        pad('tread',zs,0,18,.045)


def gloved_bones(F, s, mat="Bone", core="Suit", scale=1.0, grip=0.0145, fat=1.0, core_scale=0.76, core_tris=300, sides=7):
    """Adapted from parts_skeleton with longer metacarpals reaching the bracer."""
    t = TAG[s]
    el, wr, fa = F.forearm_frame(s)[:3]
    F.fist(s, core, scale * core_scale, grip=grip, tris=core_tris)
    held = next(b for b in ("weapon", "shield") if b in F.table and F.table[b].get("hand", "r" if b == "weapon" else "l") == t)
    y, z = F.bones[held][1][:, 1], F.bones[held][1][:, 2]
    M = np.stack([np.cross(y, z) * -s, y, z], 1)
    put = lambda q: wr + M @ (np.asarray(q, float) * scale)
    back = unit((-fa @ M) * [0.6, 0.45, 1])  # where the arm comes from
    lay = lambda a, b, r, n: bone_rod(F, "hand_bone", "hand", mat, put(a - unit(b - a) * 0.0015), put(b + unit(b - a) * 0.0015), r * fat * scale / 1.16, n, 1.16, 0.22, side=t, ao=0.7)
    o = grip / scale + 0.0085
    for h, r, f in ((0.0290, 0.0106, 1.00), (0.0095, 0.0112, 1.07), (-0.0100, 0.0108, 1.03), (-0.0285, 0.0096, 0.92)):
        pts = [v3(-o * 1.28, h * 0.68, 0) + back * 0.049, v3(-o - 0.0070, h, 0.004), v3(-o * 0.62, h, o * 1.12 * f), v3(o * 0.74, h - 0.0005, o * 1.12 * f), v3(o * 1.16, h - 0.0008, 0.0010), v3(o * 0.66, h - 0.0008, -o * 0.58)]
        for j, q in enumerate((0.90, 1.0, 1.0, 0.95, 0.86)):
            lay(pts[j], pts[j + 1], r * q, sides if j < 4 else 5)
    o = grip / scale + 0.0095
    thumb = [v3(-0.002, 0.026, -0.036), v3(o * 0.85, 0.0440, -0.018), v3(o * 0.98, 0.0480, o * 0.62), v3(-o * 0.18, 0.0460, o * 1.24)]
    for a, b, r in zip(thumb[:-1], thumb[1:], (0.0122, 0.0114, 0.0106)):
        lay(a, b, r, sides)
