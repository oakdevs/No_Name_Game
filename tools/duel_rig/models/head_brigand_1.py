"""Raider portrait in side-survey coordinates, with registered expression tiles."""
import numpy as np
from PIL import Image, ImageFilter
from kit import corner_normals, frames, grid_tris, round_profile, sheet, spline, sweep, v3
from parts_profile import Profile


def build_head(M, horn):
    registration = ([(206,66),(227,84),(258,127),(309,201),(360,270),(425,373)],
                    [(35,10),(97,117),(139,180),(164,212),(205,273),(262,350)])
    p = Profile(M, 'brigand_1', (192,422,.50), (164,309), (0,.938,.023),
                .00132, (130,163,32), (65,32,20), registration)
    p.face([(112,38,268,268,273,281,310,352),(128,53,257,257,261,275,303,366),
       (140,53,248,248,249,265,299,366),(148,57,239,235,240,258,296,364),
       (155,56,236,231,239,259,295,363),(159,56,238,236,248,264,295,363),
       (164,56,237,243,253,267,295,363),(169,56,229,239,251,265,294,362),
       (172,57,225,233,248,265,293,361),(175,57,223,232,247,265,293,360),(180,57,224,230,245,263,292,356),
       (185,57,227,231,243,263,291,350),(189,57,229,228,240,264,289,344),
       (195,58,226,225,237,263,288,338),(201,60,224,223,235,257,287,330),
       (203,61,224,224,234,256,286,326),(205,61,217,218,230,255,286,322),(209,63,212,213,226,250,285,316),
       (215,64,211,212,219,243,284,311),(221,65,213,213,219,239,287,313),
       (228,65,211,212,219,238,286,309),(236,63,211,211,219,237,281,301),
       (244,58,214,214,220,236,274,291),(251,48,219,219,224,237,264,280),
       (257,35,226,226,230,239,254,269),(261,17,235,235,237,242,250,259),(262,1,245,245,246,247,248,249)],
       [(358,0),(373,91),(394,102),(424,106),(447,106),(462,81),(472,74),(493,60),(512,58),(530,57),(548,89),(578,104),(605,66),(619,0)],
       (179,13,8,5),[(140,12),(164,7),(175,13),(188,7),(200,18)],(204,28,0),remove_teeth=True)
    # Seat the tusks in a recessed gum. Keep the lip intact below them.
    face = M.parts[-1]
    pos = face['P']
    x,y,d = ((pos-p.origin)/[p.scale,-p.scale,-p.scale]+[0,164,309]).transpose(2,0,1)
    # Registered transverse sections across the muzzle. The seam rises
    # centrally and drops under the large tusk before reaching the cheek.
    u = abs(x)
    stations = [0,10,20,30,40,48,56]
    sections = [
        (185,[227,229,235,244,256,265,287]),
        (189,[230,230,233,241,252,265,287]),
        (195,[227,227,231,240,252,266,287]),
        (201,[224,225,229,239,253,267,287]),
        (203,[225,226,230,238,253,266,285]),
        (205,[217,219,226,237,253,265,282]),
        (209,[213,214,219,231,251,262,278]),
        (215,[211,212,216,223,239,250,263]),
        (221,[213,214,216,222,231,240,254]),
        (228,[211,212,215,221,230,239,254])]
    for h,depths in sections:
        mask = (abs(y-h)<.01)&(d<288)
        blend = np.clip((56-u[mask])/7,0,1)
        pos[...,2][mask] += p.scale*blend*(d[mask]-np.interp(u[mask],stations,depths))
    face['N'] = corner_normals(pos,100)

    # Continue the chin shadow round the jaw, outside the painted lip.
    # Use a broad transition where the front projection becomes tangent.
    yy,xx = np.mgrid[:710,:384]
    x = abs(xx-192)*.5
    y = (yy-360)*.5+164
    def fade(a):
        a = np.clip(a,0,1)
        return a*a*(3-2*a)
    jaw = fade((y-208)/14)*fade((x-18)/27)
    jaw = np.maximum(jaw,fade((y-248)/12))
    shade = 1-.29*fade((y-214)/37)+.10*np.exp(-((y-204)/18)**2)
    for i,tile in enumerate(p.atlas):
        pixels = np.asarray(tile.crop((0,0,384,710)),float)
        if i in (1,2):
            # Fit both mouths above the rolled lower lip on the fixed mesh.
            source = np.interp(y,[0,180,190,202,205,227,400],[0,180,192,206 if i==1 else 219,215 if i==1 else 222,227,400])
            v = yy+2*(source-y)*fade((28-x)/7)
            j = v.astype(int)
            pixels = pixels[j,xx]*(1-(v-j)[...,None])+pixels[np.minimum(j+1,709),xx]*(v-j)[...,None]
        if i==1:
            # Continue the clenched brow across the bridge end of the arch.
            shadow = fade((x-5)/4)*fade((32-x)/10)*fade((7-abs(y-155))/3)
            pixels += (np.array([65,33,21])-pixels)*shadow[...,None]
        if i==0:
            # Bias the visible iris toward the bridge under the heavy lid.
            pull = fade((x-16)/7)*fade((41-x)/8)*fade((12-abs(y-164))/6)
            pixels = pixels[yy,np.rint(xx+np.sign(xx-192)*pull*2).astype(int)]
        skin = np.array(p.skin)*shade[...,None]
        pixels += (skin-pixels)*jaw[...,None]
        feather = fade((x-32)/20)*fade((y-170)/11)
        soft = Image.fromarray(np.uint8(pixels)).filter(ImageFilter.GaussianBlur(5))
        pixels += (np.array(soft)-pixels)*feather[...,None]
        seam = 204+11*fade((x-17)/28)-4*fade((x-47)/10)
        roll = fade((x-15)/11)*fade((58-x)/9)
        pixels *= (1+roll*(.16*np.exp(-((y-seam-4)/4)**2)
                         -.28*np.exp(-((y-seam)/1.7)**2)))[...,None]
        tile.paste(Image.fromarray(np.uint8(np.clip(pixels,0,255))))
    p.paint(lambda r,g,b:(r>g*1.23)&(g<92)&(r<151)&(b<g)&(r<g*2.8),
            ear_mask=lambda r,g,b:(g>r*1.06)&(g>b*1.3))
    # The portrait includes a narrow cast shadow on the far side of the
    # ear outline. Extend the lit rim over that shadow and around the edge.
    y,d = np.mgrid[116:196,293:365]
    front = np.interp(y,[128,132,137,143,150,157,168,176,183,190],
                        [354,343,331,321,315,311,311,309,312,318])
    rear = np.interp(y,[129,143,160,176,186,191],[359,354,348,339,330,318])
    inside = fade((d-front)/5)*fade((rear-d)/5)*fade((190-y)/6)
    rim = (1+.27*fade((169-y)/37)-.21*fade((y-166)/23))[...,None]*p.skin
    for tile in p.atlas:
        ear = np.asarray(tile.crop((513,561,585,641)),float)
        rgb = rim+(ear-rim)*inside[...,None]
        tile.paste(Image.fromarray(np.uint8(rgb)).filter(ImageFilter.GaussianBlur(.65)),(513,561))
    p.ears([(129,89,1,349,356),(132,85,7,331,355),(140,78,12,317,352),
            (151,70,17,307,348),(163,67,15,305,344),(177,61,14,306,335),
            (187,56,8,309,327),(190,54,2,316,322)],12)
    for s in (-1,1):
        # Horizontal sections let the lip swallow the broad roots and
        # keep the inside and outside arcs independent near each tip.
        for name, sides, sections in [
            ('tusk',11,[(223,42,251,5,7),(217,43,254,9,11),(211,44,255,13,14),
                        (204,44,255,12,13),(196,45,254,10,11),(188,44,254,7,8),
                        (181,41,254,4,4),(178,37,254,.3,.3)]),
            ('tooth',8,[(215,28,232,4,4),(210,31,234,6,6),(205,31,235,6,6),
                        (200,30,236,4,5),(195,29,236,.3,.3)])]:
            a = np.linspace(0,2*np.pi,sides+1)
            g = np.array([np.stack([s*cx+rx*np.sin(a),h+0*a,d-rd*np.cos(a)],1)
                          for h,cx,d,rx,rd in sections[::-1]])
            teeth = grid_tris(p.world(g),True)
            height = (p.origin[1]-teeth[...,1])/p.scale+164
            color = (1-.48*fade((height-194)/23))[...,None]*np.array([1.16,1.06,.92])
            M.add(name,'head','Ivory',teeth,corner_normals(teeth,100),col=color,ao=.45)

    # Continuous periodic pigment around each tuft. Dark grooves follow
    # the curve from root to point, including the underside of the crest.
    def grain(top, count, color):
        v,u = np.mgrid[:248,:1024]
        v = (v-4)/240
        a = (u-12)*2*np.pi/1000*count + .38*np.sin(5*v)
        light = .88+.12*np.cos(a)-.17*np.maximum(0,-np.cos(a))**8
        light += .045*np.sin(4*a+v*3)+.023*np.sin(11*a-v*6)+.02*np.cos(17*a)
        light *= .66+.41*np.sin(v*2.95)+.14*np.exp(-((v-.62)/.09)**2)
        tex = Image.fromarray(np.uint8(light[...,None]*color))
        for tile in p.atlas:
            tile.paste(tex,(0,top))
    grain(768,16,[102,55,35])
    # A lock uses exactly four repeats of the crown grain.
    def tuft(path, radii, normal, tint=1, sides=9, steps=10):
        t = np.linspace(0,1,steps)
        c = p.world(spline(np.array(path,float),t))
        _,n,b = frames(c,normal)
        r = spline(radii,t)*p.scale
        r[-1] = 0
        a = np.linspace(0,2*np.pi,sides+1)
        g = c[:,None]+b[:,None]*(r[:,0,None]*np.cos(a))[...,None]+n[:,None]*(r[:,1,None]*np.sin(a))[...,None]
        uv = np.stack(np.meshgrid(np.linspace(12,1012,sides+1),772+240*t),-1)
        uv[...,0] = 12+(uv[...,0]-12)*.25
        # Close the buried root with a fan. Both charts meet at the pole.
        g = np.concatenate([np.broadcast_to(c[0],g[:1].shape),g])
        uv = np.concatenate([uv[:1],uv])
        p.add("tuft",grid_tris(g,True),grid_tris(uv,True)/1024,tint=tint)

    # Project the inner brow above the bridge and sweep back to the temple.
    for s in (-1,1):
        tuft([(s*8,155,241),(s*12,156,237),(s*22,152,245),
              (s*35,145,258),(s*46,150,272)],
             [(1,1),(5,5),(6,7),(7,8),(0,0)],(0,1,0),.72,7,9)

    # Broad converging crown sections below the cord.
    a = np.linspace(0,2*np.pi,29)
    cap = np.array([np.stack([r*np.sin(a),y+0*a,d-h*np.cos(a)],1)
                    for y,r,d,h in [(92,0,328,0),(94,22,323,23),(98,36,316,38),
                                    (104,49,312,52),(115,58,312,62),(129,58,312,60),(135,0,312,0)]])
    uv = np.stack(np.meshgrid(np.linspace(12,1012,len(a)),[772,800,850,900,960,990,1012]),-1)
    p.add('crown',grid_tris(p.world(cap),True),grid_tris(uv,True)/1024)
    # Four hooked silhouettes share a pinched root under the winding.
    tuft([(1,94,343),(-12,65,365),(-31,53,391),(-43,57,413),(-51,68,422),(-56,84,428)],
         [(10,11),(16,17),(17,18),(10,10),(.3,.3)],(.80,0,-.60),1.04,12,14)
    tuft([(0,92,340),(4,54,351),(1,39,372),(-14,30,393),(-31,32,408)],
         [(10,10),(17,18),(15,15),(8,9),(.3,.3)],(.92,0,-.38),1.16,10,12)
    tuft([(4,94,347),(-8,79,373),(-24,76,393),(-33,81,404),(-40,91,409),(-43,105,410)],
         [(9,9),(13,14),(12,14),(9,8),(.3,.3)],(.82,0,-.57),.84)
    tuft([(3,92,342),(14,73,333),(23,53,334),(23,25,348)],
         [(9,9),(11,12),(8,9),(.3,.3)],(.2,0,1),1.1)
    for y in (85,92,99):
        a = np.arange(16)*np.pi/8
        ring = p.world(np.stack([21*np.sin(a),y-7*np.cos(a),343-23*np.cos(a)],1))
        cord, normals = sweep(ring,round_profile(6)*.0064,(0,1,0),closed=True)
        M.add("tie","head","Ochre",cord,normals,
              col=np.array([1.65,1.72,1.55])*np.ones_like(cord))

    # Each side of the mane breaks into pointed ends above the fur.
    p.volume('mane',[(129,-48,48,285,369),(151,-60,60,298,379),
        (176,-61,61,322,382),(199,-48,48,336,379),(210,-26,26,349,369)],16)
    for s in (-1,1):
        tuft([(s*49,131,303),(s*55,148,301),(s*57,169,300),(s*55,182,291)],
             [(6,5),(11,7),(7,6),(.25,.25)],(s,0,0),1.06,8,8)
        tuft([(s*46,151,343),(s*57,181,343),(s*62,205,347),(s*56,224,333)],
             [(9,8),(16,12),(12,10),(.4,.4)],(s,0,.1),.87)
        tuft([(s*40,151,349),(s*32,181,351),(s*39,210,358),(s*30,247,368)],
             [(12,9),(17,15),(17,13),(.3,.3)],(s,0,0),.95)
        tuft([(s*27,149,357),(s*27,181,366),(s*24,213,382),(s*21,247,384)],
             [(9,9),(18,15),(18,14),(.3,.3)],(s,0,0),.79)
        tuft([(s*9,148,368),(s*10,173,376),(s*12,198,382),(s*15,231,374)],
             [(8,7),(16,10),(13,10),(.3,.3)],(0,0,-1),.82,8,8)
        tuft([(s*47,149,350),(s*64,170,344),(s*86,192,347)],
             [(7,6),(11,9),(.2,.2)],(0,0,-1),.91,7,7)

    # Folds gather at a compact knot at the rear of the band.
    a = np.arange(30)*2*np.pi/30
    G = []
    for y,r in [(116,-7),(114,0),(117,4),(124,2),(129,5),(136,2),(141,5),(144,1),(143,-6)]:
        G.append(np.stack([(61+r)*np.sin(a),y+10*(1-np.cos(a))-5+2*np.cos(a)**2-2*np.sin(a)**2+1.6*np.sin(a*2+y*.12),311-(68+r)*np.cos(a)],1))
    shade=np.array([.46,.80,1,.49,1,.54,1,.76,.47])
    tint=grid_tris(np.broadcast_to(shade[:,None,None],np.shape(G)),True,wrap_u=True)
    p.add('headband',grid_tris(p.world(G),True,wrap_u=True),mat='Red',tint=tint,crease=68)
    for offset in (-5,4):
        c=p.world([(offset-5,128,375),(offset-2,139,385),(offset+2,151,386),(offset+4,160,375)])
        c=spline(c,np.linspace(0,1,7))
        M.add('knot','head','Red',*sweep(c,round_profile(10),(0,0,-1),
              scale=np.array([[4,4],[10,10],[12,13],[12,14],[12,13],[9,9],[4,4]])*p.scale,crease=85))
    # Keep the chain guide positions fixed in bind space.
    KNOT = v3(0, 0.990, -0.124)
    for i, s in enumerate((1, -1)):
        line = np.array([KNOT + v3(0.006 * s, -0.004, -0.006), v3(0.028 * s, 0.930, -0.166), v3(0.046 * s, 0.862, -0.206), v3(0.058 * s, 0.792, -0.226)])
        M.guides[f"bandana{i}"] = line
        t = np.linspace(0,1,9)
        mid = spline(np.array([(8*s,142,388),(37*s,163,396-6*s),
                    (51*s,196,398-10*s),(43*s,225+3*s,406-12*s)]),t)
        u = np.linspace(-1,1,5)
        G = []
        for k,(x,y,d) in zip(t,mid):
            w = np.interp(k,[0,.3,1],[6,14,19])
            G.append(np.stack([x+u*w*.94,y-u*s*8*k**4-3*u*u*k**5,d-u*s*w+4*np.cos(u*3+k)],1))
        cloth,normals = sheet(p.world(G),.006,crease=70,center=v3(0,.90,0))
        along = (.982-cloth[...,1])/.12
        fold = .57+.42*fade(along*2)+.12*np.sin(90*cloth[...,0])
        M.add('headband_tail',f'dyn:bandana{i}','Red',cloth,normals,
              col=np.repeat(fold[...,None],3,axis=-1))
    p.finish()
