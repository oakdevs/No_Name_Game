"""The Rime Lord: lavender skin with engraved lines, crown of ice, white mane, indigo plate with silver borders, cape in two tails, greatsword of ice."""
from face_drawn import _shift
from hair_paint import ribbons
from parts import *
from parts_body_ice_king import mantle, sabaton, shoulders, king_fist
from parts_hair import Mane
from parts_ice import crystal_on, ice_blade, ice_picture, stone, prismatic_ice
from parts_poles import outline_blade
from parts_props import stand_collar
from PIL import Image, ImageDraw

NECK = (0, 0.940, -0.004)
SKELETON = {
    "hip": (0.105, 0.565, -0.014), "knee": (0.146, 0.322, 0.038), "ankle": (0.165, 0.125, -0.016),
    "shoulder": (0.208, 0.832, -0.008), "neck": NECK, "waist": 0.610,
    "elbow": (0.266, 0.651, -0.036), "hand": (0.316, 0.496, 0.071),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.620, "base": 0.130},
    "cape": [(0.151, 0.847, -0.105), (0.252, 0.542, -0.155), (0.350, 0.175, -0.198)],
    "skirt": {"follow": 0.9, "swing": 0.3},
    "chains": {"tabard0": ("hips", 4, [(0, 0.590, 0.144), (0, 0.45, 0.143), (0, 0.330, 0.142)]),
               "tabard1": ("hips", 4, [(0, 0.590, -0.120), (0, 0.45, -0.132), (0, 0.330, -0.136)]),
               "hair0": ("head", 5, [(0, 0.985, -0.150), (0, 0.82, -0.205), (0, 0.620, -0.180)]),
               "hair1": ("head", 5, [(0.095, 0.985, -0.090), (0.130, 0.86, -0.140), (0.120, 0.720, -0.150)]),
               "hair2": ("head", 5, [(-0.095, 0.985, -0.090), (-0.130, 0.86, -0.140), (-0.120, 0.720, -0.150)]),
               "hairfront0": ("head", 4, [(0.080, 0.950, 0.032), (0.106, 0.850, 0.050), (0.088, 0.750, 0.120)]),
               "hairfront1": ("head", 4, [(-0.080, 0.950, 0.032), (-0.106, 0.850, 0.050), (-0.088, 0.750, 0.120)])},
}
F = Fighter("ice_king", SKELETON, {
    "Skin": painted("ice_king_face.png", 0.62, 0.16, faces=4), "Hair": painted("ice_king_hair.png", 0.55, 0.06), "Ice": painted("ice_king_ice.png", 0.29, 0.26),
    "Plate": metal("#4a467a", 0.44, 0.30), "Suit": matte("#2e2d50", 0.74), "Silver": metal("#c9c4d0", 0.37, 0.48),
    "Cloak": matte("#393660", 0.80), "Grip": matte("#392d40", 0.66), "Sole": matte("#37365c", 0.62),
})
BLADE = [(10.5, 0), (30, 9.2), (90, 36), (150, 64), (160, 63.4), (240, 58.5), (330, 53.5), (455, 49), (540, 48), (560, 50), (580, 54), (582, 53), (597, 48), (615, 44.5), (630, 46), (650, 50)]
ice_picture(F, "ice_king_ice.png", "drawn/blade_ice_king.png", BLADE, middle=(73.0, 75.8))

# ---------------------------------------------------------------- head
# The front drawing supplies lateral distances in pixels from the midline.
# Each section lists the corresponding columns in the side drawing.
# Build at the original anchor for the world-space mane fitting below.
H = F.head(scale=1.10)
H.origin = v3(0,.9175,-.030)
def complexion():
    sheet = Image.open(F.picture("drawn/faces_ice_king.png")).convert("RGB")
    cell = sheet.width//4
    atlas = Image.new("RGB",(4096,682))
    X,Y = np.meshgrid((np.arange(1024)+.5)/4-128, (np.arange(682)+.5)/4+328)
    a = abs(X)
    for i in range(4):
        face = sheet.crop((i*cell,0,(i+1)*cell,sheet.height))
        dx,dy = _shift(sheet.crop((0,0,cell,372)),face.crop((0,0,cell,372)))
        rgb = np.asarray(face.transform((1024,682), Image.AFFINE,
                         (.25,0,66+dx,0,.25,328+dy),Image.BICUBIC),float)
        # Keep the pore-free lavender ground clear of the hair and circlet.
        weight = smoothstep(330,342,Y)*smoothstep(73,70,a)
        weight *= smoothstep(386,381,Y)+smoothstep(381,386,Y)*smoothstep(48,39,a)
        weight = np.maximum(weight,smoothstep(19,14,a)*smoothstep(451,465,Y))
        weight *= 1-smoothstep(457,485,Y)*smoothstep(17,24,a)
        weight *= 1-smoothstep(378,389,Y)*smoothstep(50,63,a)
        weight *= 1-smoothstep(351,340,Y)*smoothstep(49,58,a)
        weight *= 1-smoothstep(345,331,Y)*smoothstep(24,6,a)
        base = np.array([169,160,195])
        rgb = base+(rgb-[175,166,202])*weight[...,None]
        rgb += 8*(smoothstep(28,8,a)*smoothstep(378,402,Y)*smoothstep(416,404,Y))[...,None]
        tile = Image.fromarray(np.clip(rgb,0,255).astype('uint8'))
        pen = ImageDraw.Draw(tile)
        for s in (-1,1):
            for path in ([(74,383),(61,391),(65,405),(49,419),(49,454),(43,464),(43,499)], 
                         [(73,408),(56,423),(56,454),(45,463)]):
                pts = [((128+s*x)*4,(y-328)*4) for x,y in path]
                pen.line([(u+s*4,v+2) for u,v in pts],(205,196,225),5)
                pen.line(pts,(72,61,96),5,joint="curve")
        atlas.paste(tile,(1024*i,0))
    atlas.save(F.picture("ice_king_face.png"))
complexion()

# Nose bridge, projecting lip rolls, labiomental fold and the shelf below it.
columns = [0,5,10,15,20,26,32,38,43,49,56,62,68,72]
sections = [
(305, [310,311,312,314,316,320,325,332,338,348,361,380,411,458]),
(333, [284,285,287,290,294,300,306,313,320,332,348,367,393,433]),
(345, [278,278,279,280,282,287,294,302,311,324,339,355,383,424]),
(353, [268,268,269,270,272,278,286,297,307,322,340,359,387,424]),
(360, [265,265,265,268,273,282,294,307,318,333,350,367,392,426]),
(365, [261,264,273,287,297,303,310,320,332,347,362,377,397,426]),
(372, [251,256,277,296,303,308,314,324,337,352,367,382,399,426]),
(379, [238,243,273,291,299,305,311,321,333,347,363,380,399,426]),
(387, [225,230,257,281,292,299,306,316,327,340,355,372,394,425]),
(393, [217,220,239,262,284,294,303,313,323,337,353,371,394,425]),
(398, [221,223,234,249,273,290,301,311,322,337,353,371,394,425]),
(402, [230,233,239,255,278,290,301,311,322,337,353,371,394,425]),
(407, [244,246,251,262,275,288,299,310,321,336,352,371,394,425]),
(414, [241,244,249,256,266,281,295,307,320,334,351,370,394,425]),
(420, [236,238,243,251,262,278,292,306,319,334,351,370,394,425]),
(424, [235,236,241,250,261,277,292,306,319,334,351,370,394,425]),
(428, [239,240,244,251,263,278,292,306,319,334,351,370,394,425]),
(431, [246,247,250,255,266,279,292,306,319,334,351,370,394,425]),
(435, [240,242,247,254,266,279,292,306,319,334,351,370,394,425]),
(439, [238,240,245,254,267,281,294,307,320,335,352,371,395,425]),
(445, [241,243,249,258,270,284,297,310,322,336,353,373,397,425]),
(451, [244,246,252,261,272,285,298,310,322,337,354,374,398,425]),
(457, [240,243,249,258,270,283,297,310,323,338,355,375,399,425]),
(467, [234,236,242,252,265,281,296,310,323,339,357,378,402,426]),
(477, [230,232,238,248,263,280,296,311,325,343,365,391,414,431]),
(486, [231,233,239,249,265,282,300,318,338,361,388,405,420,433]),
(493, [235,237,243,253,270,290,314,343,370,392,410,421,430,439]),
(499, [245,247,254,266,285,310,340,368,394,415,424,431,436,440]),
(503, [265,268,277,296,324,351,375,395,412,424,430,435,439,442])]
rows=[]
for row, depth in sections:
    half = np.interp(row,[305,345,452],[64,73,74])
    # Space the columns evenly within the measured outline.
    x = np.array(columns)*half/72
    u = np.interp(x,columns,depth)
    u += max(0,425-u[-1])*(x/half)**14 * smoothstep(504,491,row)
    u += np.exp(-((row-357)/8)**2)*smoothstep(17,55,x)*4
    u += np.exp(-((row-372)/9)**2)*smoothstep(31,66,x)*3
    # Lengthen the near edge of the bridge and angle the eye into the temple.
    v = 450+(row-372)*240/131
    v += 13*np.exp(-((row-395)/11)**2)*smoothstep(26,6,x)
    v += (39-x)*.42*np.exp(-((row-366)/15)**2)
    v += 6*np.exp(-((row-428)/12)**2)*smoothstep(32,0,x)
    # Run the eyelid from a shallow inner corner into a swept temple.
    u -= 12*np.exp(-((row-373)/8)**2)*np.exp(-((x-39)/12)**2)
    u += 7*np.exp(-((row-371)/8)**2)*np.exp(-((x-22)/9)**2)
    v -= 7*np.exp(-((row-350)/10)**2)*np.exp(-((x-53)/16)**2)
    v += 4*np.exp(-((row-358)/7)**2)*np.exp(-((x-16)/12)**2)
    v += (44-x)*.23*np.exp(-((row-367)/12)**2)
    # Straight dorsum and a rolled inner brow above a shallower socket.
    bridge = smoothstep(431,447,v)*smoothstep(514,495,v)
    u += (271-.91*(v-448)+.029*x*x-u)*bridge*smoothstep(17,8,x)
    u -= 5*np.exp(-((v-439)/9)**2)*np.exp(-((x-12)/13)**2)
    u -= 6*np.exp(-((v-454)/12)**2)*np.exp(-((x-37)/17)**2)
    u -= 10*np.exp(-((v-439)/13)**2)*np.exp(-((x-61)/11)**2)
    # Incline the mandibular plane from the chin to the hinge.
    if row > 451:
        t = (row-451)/52
        x = np.array(columns)*(1+.025*(1-t))
        end = np.array([263,265,268,272,278,287,297,309,321,337,357,377,403,428])
        v -= t*np.maximum(end-263,0)*.39
        u = np.interp(x,columns,depth)
        u += (end-u)*smoothstep(5,37,x)*t
        u = np.minimum(u,end)
    rows.append(np.stack([x*103/131,879+(450-v)/2.33,(493-u)/2.33],-1))
G = np.array(rows)*.001
G = np.concatenate([G[:,:0:-1]*[-1,1,1],G],1)
P = grid_tris(G,flip=True)
N = corner_normals(P,115)
uv = np.stack([.5+P[...,0]*131/.103/256,(44+(.879-P[...,1])*131/.103)/170.5],-1)
# Tilt the printed lids around each pupil. Keep the canthus clear of the brow.
px = abs(P[...,0])*131/.103
py = 328+170.5*uv[...,1]
lid = smoothstep(350,365,py)*smoothstep(388,377,py)*smoothstep(11,23,px)
uv[...,1] += (np.clip((px-40)*.23,-3.2,6.5)*lid
              +5*np.exp(-((py-351)/10)**2)*np.exp(-((px-48)/14)**2)
              -3*np.exp(-((py-357)/9)**2)*np.exp(-((px-13)/9)**2))/170.5
# Keep the bridge and lips registered to the portrait.
uv[...,1] -= (.012*np.exp(-((P[...,1]-.856)/.010)**2)*smoothstep(.021,.005,abs(P[...,0]))
             +.007*np.exp(-((P[...,1]-.833)/.009)**2)*smoothstep(.023,0,abs(P[...,0])))
H.add("head","Skin",P,N,np.clip(uv,.002,.997),ao=.15)
# Underside and neck
# Continue the cheeks under the mane and turn them into the neck.
for sign in (1,-1):
    seam = G[:, -1 if sign==1 else 0]
    turn = seam*[.91,1,0]+[0,.003,.006]
    inner = seam*[.57,1,0]+[0,.011,-.021]
    P = grid_tris(np.stack([seam,turn,inner],1),flip=sign>0)
    H.add("jaw_return","Skin",P,corner_normals(P,95),np.full((*P.shape[:2],2),.004))
edge=G[-1]
P=grid_tris(np.array([edge,edge*[.70,1,0]+[0,.010,.008]]),flip=True)
H.add("jaw","Skin",P,corner_normals(P,90),np.full((*P.shape[:2],2),.004))
a=np.linspace(0,2*np.pi,20,endpoint=False)
throat=[]
for y,r,z,reach in [(.850,.052,-.009,.010),(.801,.050,-.007,.032),
                    (.779,.044,-.014,.034),(.767,.044,-.015,.027),
                    (.750,.043,-.019,.016),(.702,.044,-.026,0)]:
    throat.append(np.stack([r*np.sin(a),0*a+y,r*np.cos(a)+z+reach*np.maximum(0,np.cos(a))**2],-1))
P=grid_tris(np.array(throat),wrap_u=True,flip=True)
H.add("neck","Skin",P,corner_normals(P,90),np.full((*P.shape[:2],2),.004),
      np.broadcast_to([.39,.37,.49],P.shape),region="neck")

# A continuous undercoat from the hairline to the upper back.
light = ("#847388", "#c7b7c3", "#fff5fc", "#d0bfcc")
shade = ("#665672", "#ae9cb3", "#f5e4eb", "#bbaaba")
ribbons(F.picture("ice_king_hair.png"), [light, shade]*4, dark=.86, shine=.78)
M = Mane(H, fall=(.845,.71))
a = np.linspace(0,2*np.pi,18,endpoint=False)
mass = []
# Height, half width, front and back in local mm.
for y,w,f,b in [(964,17,4,-57),(956,53,44,-87),(938,73,66,-102),
                (912,80,66,-113),(879,84,23,-126),(835,95,15,-135),
                (790,108,3,-147),(756,112,-19,-156),(736,98,-96,-154),
                (680,77,-142,-186),(621,28,-162,-177)]:
    mass.append(np.stack([w*np.sin(a), 0*a+y, (f+b)*.5+(f-b)*.5*np.cos(a)],-1)*.001)
P = grid_tris(np.array(mass), wrap_u=True, flip=True)
M.add("hair_ground", P, corner_normals(P,85), np.broadcast_to((.18,.42), P.shape[:2]+(2,)), "hair0", M.fall)

# Back view, traced from the whorl towards individual turned ends.
# Each row gives the half-width and control points in local millimetres.
waves = [
(42, [(-43,934,-66),(-64,864,-118),(-106,821,-135),(-129,764,-138),(-111,701,-175),(-84,658,-180),(-91,600,-157)]),
(46, [(45,928,-67),(62,860,-111),(107,819,-132),(131,759,-142),(113,695,-170),(93,664,-180),(91,619,-153),(107,594,-139)]),
(47, [(-21,929,-83),(-19,856,-148),(-53,803,-173),(-95,756,-174),(-92,705,-183),(-52,649,-189),(-37,589,-176),(-20,556,-150)]),
(48, [(32,926,-81),(45,864,-137),(72,814,-161),(86,755,-179),(55,696,-198),(31,633,-195),(34,574,-164),(12,548,-149)]),
(46, [(0,929,-84),(9,867,-145),(4,812,-182),(-48,746,-204),(-50,681,-214),(-18,613,-222),(-2,557,-187),(-18,517,-157)]),
(41, [(25,930,-78),(28,862,-147),(59,798,-192),(39,742,-225),(9,701,-240),(4,648,-232),(25,601,-214),(25,563,-193),(8,545,-178)]),
(38, [(-34,928,-80),(-42,864,-143),(-35,818,-193),(-21,783,-222),(-19,749,-242),(-30,716,-257),(-54,693,-248),(-69,662,-238)])]
for i,(width,path) in enumerate(waves):
    M.raw(np.array(path)*.001,width*.001,.032,normals=unit((path[0][0]*.011,0,-1)),
          chain="hair0",strip=int(i in (0,2,4)),steps=25,sides=5,flat=.73,root=.47,belly=.61,point=1.9)

for s in (1,-1):
    side = "hair1" if s>0 else "hair2"
    front = "hairfront0" if s>0 else "hairfront1"
    # (column, row) from side_large and transverse offset in mm.
    def flow(path, w, d, ch=side, strip=0, steps=17, root=.7, belly=.59, az=90):
        p = [(s*x,879+(450-v)/2.33,(493-u)/2.33) for u,v,x in path]
        M.raw(np.array(p)*.001,w*.001,d*.001,chain=ch,strip=strip,steps=steps,
              sides=5,flat=.78,root=root,belly=belly,point=2.15,
              normals=(s*math.sin(D(az)),0,math.cos(D(az))))
    # Rolls arching over the skull and spilling over the rear of the band.
    for j in range(3):
        x = 6+22*j
        flow([(402,327,x),(474,300+12*j,x),(569,278+12*j,x),
              (675,322+14*j,x+8),(747,387+14*j,x+16),(766,484+15*j,x+24),
              (795,577+14*j,x+35)],24,18,None,j%2,14,root=.42)
    flow([(515,389,64),(609,435,99),(684,469,124),(763,506,145),
          (839,504,157),(901,460,167)],22,20,None,steps=16)
    # The far ridge turns up at the nape. The lower folds curl back towards the cape.
    flow([(581,382,63),(672,436,82),(730,497,97),(781,555,105),
          (806,642,109),(786,700,114)],32,23,strip=1)
    flow([(519,411,74),(605,483,94),(706,546,121),(781,575,143),
          (832,634,151),(835,708,149),(789,788,140)],34,27,steps=20)
    flow([(548,470,80),(594,555,94),(673,620,104),(752,681,114),
          (839,753,127),(907,827,143),(910,941,137),(831,1054,113)],
          42,33,strip=1,steps=21)
    flow([(489,465,74),(544,566,96),(602,630,114),(714,688,128),
          (762,749,140),(815,818,151),(834,889,152),(827,946,141),
          (786,998,117)],38,30,steps=23)
    flow([(515,554,71),(566,672,84),(664,762,95),(712,842,98),
          (809,926,98),(814,1041,79),(792,1130,64)],44,30,strip=1,steps=21)
    flow([(670,436,61),(752,504,87),(826,551,104),(868,618,118),
          (879,700,116),(861,765,103),(802,824,95)],
          35,25,steps=17,belly=.48,az=113)
    # Temple, cheek and the two returns which frame the collar.
    flow([(451,358,62),(447,502,69),(465,586,78),(456,692,88),
          (388,764,82),(332,838,67),(342,928,77)],26,22,front,steps=22,belly=.66,az=56)
    flow([(433,389,64),(465,480,79),(437,562,87),(463,614,99),
          (518,672,115),(523,730,111),(464,785,101),(437,849,95)],
          26,22,front,steps=21)
    flow([(426,350,63),(499,433,105),(586,468,132),(701,512,150),
          (778,602,170)],24,22,None,steps=15)
    flow([(388,339,56),(427,415,85),(485,470,123),(591,508,153),
          (655,575,165)],21,19,None,steps=15,root=.42)
    # The undercurl comes out below the last shoulder wave.
    flow([(705,711,86),(854,806,120),(872,884,132),(836,989,120),
          (796,1063,102),(809,1140,81)],42,30,steps=15)
M.done(hide=False)

# Ease the inside surface onto the cape. Leave the outer waves free.
def seat(p):
    x,y,z = np.moveaxis(p,-1,0)
    edge = -.159 + .009*smoothstep(.085,.155,np.abs(x)) - .012*smoothstep(.810,.690,y) + .010*smoothstep(.729,.620,y)
    return (smoothstep(.896,.832,y)*smoothstep(-.004,-.034,z)
            * .475 * (z-edge + np.sqrt((z-edge)**2 + .018**2)))
for part in F.M.parts:
    if part["mat"] == "Hair":
        P,N = part["P"],part["N"]
        grad = np.stack([(seat(P+e)-seat(P-e))/.0002 for e in np.eye(3)*.0001],-1)
        N[:] = unit(N + grad*N[...,2:]/(1-grad[...,2:]))
        P[...,2] -= seat(P)
        # Bring the high rear wave in towards the nape.
        P[...,2] += .031*smoothstep(-.145,-.270,P[...,2])*smoothstep(.680,.930,P[...,1])

# A raked circlet with the sockets behind the top lip.
def crown(az, up=0, out=0):
    a = D(az)
    sn, cs = math.sin(a), math.cos(a)
    back = max(0, -cs)
    width = .087 + out + .009*sn**4 + .044*back*sn**2
    return v3(sn*width, .910+.023*cs+.006*back+up, cs*(.092+out+.038*back)-.014-.023*sn**2)

ring = np.array([crown(a) for a in np.linspace(0,360,32,endpoint=False)])
# Draw the hair into the circlet. Interpolate its radius and height
# together, since the rear arc sits lower than the front one.
def polar(p):
    x,y,z = np.moveaxis(p,-1,0)
    return np.arctan2(x,z+.030),np.hypot(x,z+.030)
angles,radii = polar(ring)
def tuck(P):
    p = H.local(P)
    a,r = polar(p)
    limit = np.interp(a,angles,radii,period=2*np.pi)
    delta = abs(p[...,1]-np.interp(a,angles,ring[:,1],period=2*np.pi))
    pull = np.maximum(0,r-limit+.001)*smoothstep(.039,.013,delta)
    return P-(pull*H.s)[...,None]*np.stack([np.sin(a),0*a,np.cos(a)],-1)
for part in F.M.parts:
    if part["mat"] == "Hair":
        part["P"][:] = tuck(part["P"])
up = unit(v3(0,1,-.21))
radial = unit((ring-ring.mean(0))*[1,0,1])
for name,mat,w,h,y,r in (("band","Plate",.024,.014,0,0),("edge","Silver",.004,.009,.011,.003)):
    F.add("crown_"+name,"head",mat,*sweep(H.place(ring+up*y+radial*r),bar(w*H.s,h*H.s,.32,.7),radial,closed=True,crease=35))
for i in range(12):
    az = 30*i
    k = min(i,12-i)
    x,y,z,w,d = [(0,1066,46,34,29),(48,1016,17,31,30),(83,982,-18,29,27),
                 (109,960,-48,26,24),(110,947,-91,24,23),(64,936,-137,23,21),(0,930,-154,21,19)][k]
    # Keep the stepped points over their sockets.
    az_base = [0,32,64,92,120,150,180][k]*(1 if i<=6 else -1)
    n = unit(v3(math.sin(D(az_base)),0,math.cos(D(az_base))))
    prismatic_ice(F,"crown_spike","head",crown(az_base,.005,-.004),
                  v3(x if i<=6 else -x,y,z)*.001,n,w*.001,d*.001,place=H.place)
    n = unit(v3(math.sin(D(az)),0,math.cos(D(az))))
    w,h = (.016,.026) if k in (0,6) else (.011,.020)
    for normal,depth in ((n,.011),(-n,.013)):
        crystal_on(F,"crown_crystal","head",crown(az,0,.016),normal,up,w,h,depth,place=H.place)

# ---------------------------------------------------------------- trunk
# Move all finished head pieces together after the original mane fit.
for part in F.M.parts:
    part["P"][:] = (part["P"] - H.origin) * (.99/H.s) + NECK

F.trunk([
    (.530,.156,.116,.121), (.600,.149,.122,.119),
    (.653,.142,.130,.116), (.702,.167,.157,.125),
    (.762,.193,.181,.133), (.806,.201,.169,.137),
    (.850,.183,.126,.119), (.891,.115,.080,.092),
    (.904,.080,.065,.062)])
F.cuirass(0.533, 0.904, "Suit", rows=10, count=24)
F.trunk_plate("breast", lambda a: np.interp(np.abs(a), [0, 32, 80], [0.690, 0.714, 0.700]), 0.866, -89, 89, mat="Plate", off=0.007, keel=0.006, nv=8, nu=23)
F.trunk_plate("back", 0.690, 0.862, 91, 269, mat="Plate", off=0.006, nu=11,nv=3)
F.trunk_plate("belly", 0.606, lambda a: np.interp(np.abs(a), [0, 32, 80], [0.690, 0.714, 0.700]), -84, 84, mat="Suit", off=0.003, keel=0.002)
for s in (1, -1):
    def band(name, ang, hh, w=0.0150, h=0.0080, off=0.0115, n=8):
        a = np.array(ang, float) * s
        o = np.argsort(a)
        F.trunk_band(name, lambda q: np.interp(q, a[o], np.array(hh, float)[o]), a.min(), a.max(), "Silver", w, h, off, n)
    band("rib", (0, 14, 30, 44), (0.817, 0.837, 0.851, 0.860), 0.0120, off=0.0100)
    band("rib", (5, 24, 55), (0.780, 0.798, 0.804))
    band("rib", (5, 22, 36, 52, 70), (0.729, 0.750, 0.761, 0.757, 0.743), 0.0135)
F.trunk_band("breast_line", lambda a: np.interp(np.abs(a), [0, 10, 22, 34, 50, 82], [0.6960, 0.7010, 0.7090, 0.7140, 0.7070, 0.6940]), -82, 82, "Silver", 0.0185, 0.0095, 0.0105, 29)
# Sink the ends of the open bands into the breastplate under the arms.
for part in F.M.parts:
    if part["name"] in ("rib","breast_line"):
        P = part["P"]
        radial = P*[1,0,1]
        turn = np.abs(np.arctan2(radial[...,0],radial[...,2]))
        inset = smoothstep(turn.max()-.23,turn.max(),turn)
        P -= unit(radial)*(.016*inset)[...,None]
F.trunk_band("belt_top", lambda a: 0.615 + 0.006 * np.minimum(np.abs(a) / 60, 1), -178, 182, "Silver", 0.020, 0.009, 0.0100, 24, closed=True)
F.trunk_plate("waist", lambda a: np.interp(np.abs(a), [0, 30, 70, 180], [0.566, 0.580, 0.596, 0.598]), 0.618, -180, 180, mat="Plate", off=0.0090, nu=25, nv=3)
F.trunk_band("belt_low", lambda a: np.interp(np.abs(a), [0, 30, 70, 180], [0.560, 0.578, 0.596, 0.598]), -178, 182, "Silver", 0.022, 0.010, 0.0150, 28, closed=True)
# A recessed seat, a broad sloped shoulder and a raised silver lip.
for y,z,slope,h in ((.763,.209,.175,.064),(.598,.164,.075,.056)):
    n = unit(v3(0,slope,1))
    up = v3(0,n[2],-n[1])
    c = v3(0,y,z)
    cross = np.array([up*h,v3(.047,0,0),-up*h,v3(-.047,0,0)])
    rings = [c+cross*r+n*dz for r,dz in
             ((.87,-.062),(1,-.017),(.97,-.008),(.80,.002),(.68,-.002))]
    for patch,mat in [(rings[:2],"Plate"),(rings[1:],"Silver")]:
        Q = grid_tris(np.array(patch),wrap_u=True,flip=True)
        F.add("diamond_mount","torso",mat,Q,corner_normals(Q,25))
    crystal_on(F,"diamond_ice","torso",c,n,up,.034,h*.74,.016)
a = np.linspace(0, 2 * np.pi, 20, endpoint=False)
F.tube("neck_cloth", "neck", "Suit", [np.stack([np.sin(a) * r, 0 * a + y, np.cos(a) * r - 0.013], -1) for y, r in ((0.932, 0.059), (0.917, 0.074), (0.880, 0.085), (0.844, 0.106))])
stand_collar(F, 0.850, 0.917, (0.122, 0.123), (0.094, 0.091), -0.005, open_=3.0, open_top=11, mat="Plate", trim=("Silver", 0.0110, 0.0060), notch=0.008)

# ---------------------------------------------------------------- cape in two tails, spine plates between them
mantle(F)
F.tabard(0.600, 0.402, half=(0.052, 0.040), nv=8, z=([0.30, 0.50, 0.60], [0.121, 0.135, 0.124]), point=0.026, mat="Plate", trim=None, chain="tabard1", front=-1)
for y in (0.582, 0.491, 0.403):  # a chevron on each of the spine plates
    z = -np.interp(y, [0.30, 0.50, 0.60], [0.121, 0.135, 0.124]) - 0.004
    F.add("spine_chevron", "dyn:tabard1", "Silver", *sweep(np.array([(.041, y, z + .006), (0.030, y - 0.011, z + .002), (0, y - 0.027, z), (-0.030, y - 0.011, z + .002), (-.041, y, z + .006)]), bar(0.0165, 0.0080, 0.3), v3(0, 0, -1), crease=30))

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    shoulders(F, s)
    F.arm(s, "Suit", r=(0.062, 0.064, 0.060, 0.039), to=0.63,tris=380)
    V = F.vambrace(s, r=(0.085, 0.082, 0.060, 0.055), start=0.14, end=0.705, crest=0.044, notch=0.0, mat="Plate", trims=(("Silver", 0.033, 0.010), ("Silver", 0.021, 0.009)), rows=5, count=18)
    el, wr, fa, out, side = F.forearm_frame(s)
    # Turn the lip inward to meet the wrist under the silver cuff.
    F.tube("gauntlet_lining", "farm", "Suit", [V[-1], V[-1].mean(0) + (V[-1]-V[-1].mean(0))*.54 - fa*.009], side=t)
    W = np.concatenate([V, V[:, :1]], 1)
    for q in (1, -1):  # strips that run from the crest to the wrist
        pts = np.array([at(W, ((b * q) % 360) / 360, k) for b, k in ((96, 0.10), (66, 0.34), (52, 0.66), (50, 0.96))])
        nn = unit(pts - el - fa * ((pts - el) @ fa)[:, None])
        F.add("arm_strip", "farm", "Silver", *sweep(spline(pts, np.linspace(0, 1, 7)), bar(0.020, 0.007, 0.3), spline(nn, np.linspace(0, 1, 7)), crease=40), side=t)
    # A smaller version of the breast setting on the outside of each arm.
    socket = at(W, (s*24 % 360)/360, .51)
    normal = unit(socket-el-fa*((socket-el) @ fa))
    stone(F, "bracer_ice", "farm", socket+normal*.003, normal, -fa, .018, .032, .009, setting_w=.006, side=t)
    king_fist(F,s)

# ---------------------------------------------------------------- hips and legs
F.trousers("Suit", hip_r=(0.136, 0.057, 0.102), r=(0.054, 0.079, 0.066, 0.047), tris=800, to=0.42)
# Tuck the upper thigh into the waist where the hip pivots under the belt.
for part in F.M.parts:
    if part["name"] == "trousers":
        points = part["P"]
        tuck = smoothstep(.470, .557, points[...,1])
        points[...,0] *= 1-.07*tuck
        points[...,2] *= 1-.11*tuck
for s in (1, -1):
    t = TAG[s]
    F.tasset("tasset_low", s, 0.550, lambda u: np.interp(u, [0, 0.30, 0.60, 1], [0.462, 0.440, 0.424, 0.432]), 19, 143, r=(0.178, 0.125), off=0.014, flare=0.39, nu=12, mat="Plate", trim=("Silver", "b", 0.024, 0.009))
    F.tasset("tasset", s, 0.586, lambda u: np.interp(u, [0, 0.10, 0.45, 0.60, 1], [0.545, 0.520, 0.498, 0.508, 0.510]), 24, 145, r=(0.161, 0.126), off=0.018, flare=0.48, nu=12, mat="Plate", trim=("Silver", "lbr", 0.026, 0.010))
    F.greave(s, r=(0.078, 0.081, 0.073, 0.061, 0.067), dip=0.050, wide=78, count=16, top=-0.026, mat="Plate", trims=(("Silver", 0.0270, 0.0090), None))
    kn = F.j("shin_" + t)
    # Rolled dark lining under the V where the knee rides over the greave.
    angle = np.linspace(0, 2*np.pi, 16, endpoint=False)
    lining = [kn + np.stack([r*np.sin(angle), 0*angle+h, r*np.cos(angle)+z], -1)
              for h,r,z in ((.018,.060,0),(-.028,.070,-.004),
                            (-.060,.069,-.012),(-.091,.060,-.020))]
    F.tube("knee_lining", "shin", "Suit", lining, side=t)
    q = np.linspace(-84, 84, 15)
    hi = np.interp(np.abs(q), [0, 34, 62, 84], [0.053, 0.032, 0.030, 0.036])
    lo = -0.038 - 0.050 * np.clip(1 - np.abs(q) / 78, 0, 1)
    G = [np.stack([kn[0] + np.sin(np.radians(q)) * r, kn[1] + hi + (lo - hi) * v, kn[2] + np.cos(np.radians(q)) * r + 0.010 * np.exp(-(q / 16) ** 2) * math.sin(math.pi * (.12 + .8 * v)) + 0.004], -1) for v, r in ((0, .074), (.3, .080), (.65, .076), (1, .0520))]
    F.plate("knee_plate", "kneecap", np.array(G), "Plate", kn, 0.005, trim=("Silver", "t", 0.0235, 0.0095), side=t)
    sabaton(F, s)
F.tabard(0.576, 0.346, half=(0.052, 0.053), nv=9, z=([0.26, 0.40, 0.50, 0.555, 0.60], [0.139, 0.145, 0.149, 0.131, 0.120]), point=0.044, mat="Plate", trim=("Silver", 0.017, 0.006))
crystal_on(F, "tabard_crystal", "dyn:tabard0", (0, 0.384, 0.147), (0, 0.05, 1), (0, 1, 0), 0.0220, 0.0400, 0.0150, low=1.05)

# ---------------------------------------------------------------- greatsword
SC, HAND = 0.00086, 745
ice_blade(F, BLADE, SC, HAND, 0.0125)
yw = lambda r: (HAND - r) * SC
right = lambda *q: [(yw(r), x * SC) for x, r in q]
outer = right((0, 605), (22, 622), (45, 637), (75, 635), (92, 620), (99, 603), (106, 632), (120, 662), (139, 698), (112, 678), (80, 667), (50, 673), (22, 690), (0, 697))
inner = right((0, 632), (22, 640), (46, 650), (76, 648), (90, 638), (97, 626), (98, 640), (106, 655), (116, 670), (104, 664), (80, 654), (50, 659), (22, 674), (0, 682))
mid = right((0, 650), (22, 655), (46, 655), (76, 652), (88, 650), (95, 648), (97, 648), (99, 650), (100, 652), (95, 654), (80, 652), (48, 655), (22, 657), (0, 650))
outline_blade(F, "guard", outer, inner, mid, ("Silver", "Plate"), (0.0140, 0.0125), crease=28)
wx, wy = F.bones["weapon"][1][:, 0], F.bones["weapon"][1][:, 1]
F.lathe("guard_foot", "Silver", [(0.0120, yw(716)), (0.0195, yw(713)), (0.0205, yw(704)), (0.0165, yw(698)), (0.0150, yw(690))], 14)
F.grip(yw(912), yw(712), 0.0155, "Grip", pitch=0.026, sides=10, groove=0.0022, rows=24)
F.lathe("pommel", "Silver", [(0.0005, yw(1008)), (0.0150, yw(972)), (0.0275, yw(938)), (0.0215, yw(924)), (0.0165, yw(916)), (0.0120, yw(910))], 4, crease=20)
for q in (1, -1):
    stone(F, "guard_stone", "weapon", F.wp((0.0130 * q, yw(650), 0)), wx * q, wy, 0.0150, 0.0250, 0.0100, setting_w=0.0085)
    crystal_on(F, "pommel_crystal", "weapon", F.wp((0.0165 * q, yw(944), 0)), wx * q, wy, 0.0165, 0.0190, 0.0110, low=1.7)
F.save()
