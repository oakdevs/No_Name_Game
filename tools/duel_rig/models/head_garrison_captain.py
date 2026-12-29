"""Halen. Coordinates are lateral offset, height down and depth into the portrait."""
import numpy as np
from PIL import Image, ImageFilter, ImageDraw
from parts_profile import Profile, HERE
from kit import frames, grid_tris, spline, sweep, round_profile
from face_drawn import pick, _shift


def captain(F, H):
    ratio = 73/173

    class CaptainProfile(Profile):
        def add(self, name, vertices, uv=None, *args, **kwargs):
            if name == 'goatee':
                x,y,d = ((vertices-p.origin)/[p.scale,-p.scale,-p.scale]+[0,199,291]).transpose(2,0,1)
                uv = np.stack((720+x*2.25,484+(y-249)*3.1),-1)/1024
            if name == 'ear':
                uv = uv - np.array([0,145])/1024
            super().add(name, vertices, uv, *args, **kwargs)

    p = CaptainProfile(F.M, 'garrison_captain', (206,387,ratio), (199,291),
                (0,1.00098,.00606), .09579/73, (233,150,100), (90,46,30),
                ([(215,72.4),(395,382)], [(199,194),(273,321.3)]))
    p.neck(.048,.060,-.021,.818,.972)

    def ramp(x, a, b):
        t = np.clip((x-a)/(b-a),0,1)
        return t*t*(3-2*t)

    def mix(a,b,w):
        return a+(b-a)*w[...,None]

    def picture(a):
        return Image.fromarray(np.uint8(np.clip(a,0,255)))

    large = np.asarray(Image.open(HERE/'drawn/profile_garrison_captain.png').convert('RGB').resize((600,600)),float)
    # Muzzle sections include the relief of the moustache. Its boundary can
    # move with the upper lip on each expression without covering the teeth.
    sections = [
      (131,22,257,257,260,275,292,337),(147,44,242,242,247,258,293,359),
      (162,51,236,236,240,251,290,360),(175,53,230,230,235,246,287,360),
      (184,53,230,230,237,260,286,359),(189,53,227,227,238,265,284,356),
      (192,52,226,226,239,264,283,353),(195,52,227,229,243,261,283,351),
      (198,52,229,233,248,263,283,350),(202,52,227,233,248,263,283,348),
      (206,52,224,232,243,257,282,345),(211,52,220,229,237,251,282,341),
      (215,51,215.6,228,235,249,281,336),(218,51,215,228,235,249,281,331),
      (221,50,215.7,228,235,249,280,326),(224,50,219,228,235,249,279,321),
      (226,50,224,225,235,250,279,319),(229,49,222,222,235,251,278,317),
      (234,48,220,220,235,251,277,310),(238,47,220,220,236,252,276,304),
      (241,46,222,222,237,253,275,300),(243,46,225,225,238,253,275,298),
      (246,46,223,223,238,253,274,296),(249,45,224,224,238,253,274,294),
      (253,44,226,226,238,251,273,292),(258,41,227,227,237,249,269,287),
      (263,37,228,228,237,247,263,278),(269,29,229,229,236,244,254,270),
      (273,19,233,233,237,244,250,259),(276,1,243,243,243,243,244,245)]
    y,w,r,b,m,o,t,h = np.array(sections,float).T[:,:,None]
    f = np.array([0,.08,.16,.24,.32,.43,.54,.65,.75,.84,.91,.965,1])
    x = w*f
    d = np.where(f<.48,b+(m-b)*(f/.48)**1.55,
                 np.where(f<.84,m+(o-m)*((f-.48)/.36),
                          o+(t-o)*np.maximum(0,(f-.84)/.16)**1.65))
    d += (r-b)*np.exp(-(x/np.interp(y,[180,201,216,223,231],[8,6,10,9,18]))**2)
    d -= 7*np.exp(-((x-10)/5.6)**2-((y-220)/4.2)**2)
    # Turn the upper lip out to meet the descending ends of the handlebar.
    d += np.exp(-((y-241)/15)**2)*np.interp(f,[0,.15,.41,.64,1],[0,1,4,6,0])
    d += ramp(y,203,211)*ramp(y,248,220)*np.interp(f,[0,.23,.48,.7,.84,1],[0,0,9,14,10,0])
    d[:,1:-1] = .6*d[:,1:-1]+.2*(d[:,:-2]+d[:,2:])
    a = np.linspace(0,np.pi/2,7)[1:]
    x = np.column_stack((x,w*np.cos(a)))
    d = np.column_stack((d,t+(h-t)*np.sin(a)))
    u = np.array([0,10,20,30,40,54,68,82,95,107,120,133,147,162,175,180,182,184,186])
    both = lambda q,s: np.column_stack((s*q[:,1:][:,::-1],q))
    X,D = both(x,-1),both(d,1)
    G = np.stack((X,y+0*X,D),-1)
    uv = np.stack((192+both(u[None,:],-1)+0*X,360+(y-199)/ratio+0*X),-1)
    p.add('head',grid_tris(p.world(G),True),grid_tris(uv,True)/1024)

    # Unwrap through the temple, leaving room for the scar beyond the canthus.
    v,j = np.mgrid[:600,:384]
    Y = 199+(v-360)*ratio
    col = np.interp(abs(j-192),u,np.arange(len(u)))
    row = np.interp(Y,y[:,0],np.arange(len(y)))
    X,D = pick(x,row,col)*np.sign(j-192),pick(d,row,col)
    side = pick(large,271+(Y-199)*2.4,101+(D-215)*2.4)
    base = np.array([244,159,107])*(1-.22*ramp(Y,226,269))[...,None]
    temple = ramp(D,260,267)*ramp(D,277,270)*ramp(Y,181,192)*ramp(Y,211,205)
    for i,tile in enumerate(p.atlas):
        src = p.sheet.crop((384*i,0,384*i+384,768))
        top = src.crop((0,0,384,320))
        if not i:
            first = top
        dx,dy = _shift(first,top) if i else (0,0)
        # Keep the nose fixed as the lip seam opens on the expression sheet.
        source_y = v+27+dy-7*ramp(abs(X),12,29)*ramp(Y,220,237)*ramp(Y,260,251)
        if i in (1,2):
            lip = [445,469,489,501,510,542] if i==1 else [425,448,469,493,505,542]
            source_y = np.interp(Y,[226,241,246,252,256,269],lip)+dy
            source_y = np.where(Y<226,np.interp(Y,[199,226],[387,lip[0]])+dy,source_y)
            source_y = np.where(Y<199,v+27+dy,source_y)
        front = pick(np.asarray(src,float),source_y,206+X/ratio+dx)
        if not i:
            neutral = front
        if i in (1,2):
            nose = ramp(Y,201,209)*ramp(Y,227,224)*ramp(abs(X),21,12)
            front = mix(front,neutral,nose)
            front = mix(front,neutral,ramp(abs(X),21,28)*ramp(Y,206,211)*ramp(Y,237,230))
        edge = np.interp(Y,[145,158,175,183,200,215,244,255,264,274],[0,25,34,41,43,41,40,35,24,2])
        face = mix(base,front,ramp(abs(X),edge,edge-4)*ramp(abs(j-192),139,120))
        face = mix(face,side,temple)
        face = mix(face,base,ramp(abs(j-192),104,119))
        # Restrict the scar replacement to skin, clear stray temple hair.
        scar = ramp(abs(X),19,25)*ramp(Y,204,209)*ramp(Y,231,225)
        face = mix(face,base,scar*ramp(front[...,0],105,155))
        stray = ramp(abs(X),34,40)*ramp(Y,197,191)
        face = mix(face,base,stray)
        face = mix(face,base,ramp(abs(X),29,36)*ramp(Y,183,176))
        face = mix(face,base,ramp(abs(X),31,36)*ramp(Y,213,222)*ramp(Y,237,230))
        face = mix(face,base,ramp(abs(X),19,30)*ramp(Y,179,169))
        # Follow the painted arc of the cheek cuts from the outer eyelid.
        cuts = ramp(abs(X),20,24)*ramp(abs(X),39,35)*ramp(Y,205,210)*ramp(Y,231,225)
        face = mix(face,neutral,cuts)
        if i == 0:
            eye = ramp(abs(X),19,26)*ramp(D,266,258)*ramp(Y,191,196)*ramp(Y,207,204)
            face = mix(face,side,eye)
        # The nostril turns underneath the wing at the same height on all tiles.
        wing = ramp(abs(X),2,6)*ramp(abs(X),15,11)*ramp(Y,211,217)*ramp(Y,226,224)
        nostril = pick(large,271+(Y-199)*2.4,101+abs(X)*3.5)
        nostril *= (1-.31*ramp(Y,219,222)*ramp(Y,225,223))[...,None]
        face = mix(face,nostril,wing*.87)
        face = mix(face,base,ramp(Y,166,157)*ramp(abs(X),11,25))
        jaw = np.interp(Y,[246,254,261,269,273],[40,34,27,16,8])
        face = mix(face,base,ramp(abs(X),jaw-5,jaw)*ramp(Y,246,252))
        tile.paste(picture(face))
        tile.paste(p.skin,(0,0,24,24))

    # Extend colours a short distance outside each silhouette before sampling.
    def bleed(rgb, valid, fallback):
        mask = Image.fromarray(np.uint8(valid)*255)
        source = picture(rgb*valid[...,None])
        out = np.zeros_like(rgb)+fallback
        for radius in (14,5,2):
            alpha = np.asarray(mask.filter(ImageFilter.GaussianBlur(radius)),float)
            blur = np.asarray(source.filter(ImageFilter.GaussianBlur(radius)),float)
            out = mix(out,blur*255/np.maximum(1,alpha[...,None]),ramp(alpha,12,85))
        return np.where(valid[...,None],rgb,out)

    V,U = np.mgrid[:600,:600]
    R,G,B = large.transpose(2,0,1)
    brown = (R>G*1.26)&(G<111)&(B<G*.97)&(V<449)
    # Mask the silver by contour so the dark strand edges survive.
    mask = Image.new('L',(600,600))
    ImageDraw.Draw(mask).polygon([(243,182),(231,207),(226,206),(230,226),(254,258),
        (264,283),(260,317),(252,333),(263,330),(270,348),(283,334),(300,299),
        (316,278),(340,276),(354,292),(361,319),(351,340),(336,353),(333,399),
        (360,376),(375,350),(380,333),(385,354),(394,330),(389,306),(407,329),
        (401,301),(389,283),(369,270),(408,268),(380,252),(327,230),(363,224),
        (375,215),(320,210),(273,198)],255)
    silver = (np.asarray(mask)>0) & (B>R*.70)
    brown &= ((U>220)&(V<206))|((U<240)&(V<216))|((U>308)&(V<275))|((U>361)&(V<353))|((U>334)&(V>=350))
    hair = bleed(large,brown|silver,[70,34,22])
    skin = bleed(large,(R>G*1.28)&(G>75)&(B<G*.84),p.skin)
    beard = np.asarray(p.sheet.crop((146,500,266,614)),float)
    r,g,b = beard.transpose(2,0,1)
    beard = picture(bleed(beard,(g<69)&(r>g*1.24),[62,29,20]))
    for tile in p.atlas:
        tile.paste(picture(hair),(402,0))
        tile.paste(beard,(660,477))
    # Recessed ear rims, using the actual painted concha on each side.
    p.side = picture(pick(skin,271+(V-199)*2.4,101+(U-215)*2.4))
    for tile in p.atlas:
        tile.paste(p.side.crop((280,190,340,250)),(500,490))
    p.ears([(201,51,2,306,313),(204,54,6,300,319),(210,57,9,296,323),
            (218,57,10,294,322),(226,55,9,293,317),(235,50,7,292,307),(239,47,3,295,300)],14)

    # Crown is one continuous chart, including the grey swept temples.
    # Each meridian ends at a different height along the hairline.
    arcs = [
      [(0,98,286)]*9,
      [(0,106,259),(15,106,263),(25,106,269),(30,106,277),(31,106,290),(28,106,302),(22,106,312),(13,106,318),(0,106,321)],
      [(0,121,239),(24,120,241),(43,121,252),(52,122,271),(56,123,296),(53,124,325),(43,123,347),(24,121,358),(0,120,364)],
      [(0,139,230),(27,137,233),(48,138,248),(61,139,266),(68,140,299),(66,142,338),(51,144,365),(28,145,382),(0,145,387)],
      [(0,155,233),(26,153,235),(46,154,249),(61,157,265),(71,161,302),(70,164,342),(56,166,372),(32,169,388),(0,170,393)],
      [(0,158,250),(26,158,248),(45,164,255),(60,176,270),(70,183,300),(70,185,340),(56,190,372),(31,193,389),(0,194,393)],
      [(0,163,264),(26,165,262),(43,174,263),(56,190,278),(62,202,303),(66,207,333),(54,214,364),(31,218,379),(0,220,384)],
      [(0,170,279),(26,171,279),(41,181,277),(50,200,288),(53,216,309),(57,227,329),(48,235,353),(29,238,363),(0,236,365)],
      [(0,184,292),(24,185,292),(37,197,294),(43,216,302),(45,231,312),(47,241,326),(40,247,343),(23,249,351),(0,249,352)],
      [(0,202,308),(20,203,308),(30,211,309),(34,224,314),(36,238,317),(34,246,323),(28,250,332),(17,251,339),(0,254,344)],
      [(0,223,316)]*9]
    half = np.array([spline(a,np.linspace(0,1,21)) for a in arcs])
    # Round the apex and lower the last nape point behind the collar.
    cap = half[0]+.54*(half[1]-half[0])
    cap[:,1] = 100
    half = np.insert(half,1,cap,axis=0)
    rings = np.concatenate((half[:,:0:-1]*[-1,1,1],half),1)
    # Lower the central dome between the separating waves. Pull the
    # occipital contour in at the top and behind the silver streaks.
    xx,yy,dd = rings.transpose(2,0,1)
    yy += 10*ramp(yy,145,98)
    dd -= ramp(dd,350,392)*(5+6*ramp(yy,180,148))
    dd += ramp(dd,340,370)*ramp(yy,215,244)*5
    # Bilinear sampling into the unrolled chart keeps both ends in register.
    V,U = np.mgrid[600:1024,:1024]
    X,Y,D = pick(rings,(V-612)*(len(rings)-1)/400,(U-12)*40/1000).transpose(2,0,1)
    side = pick(hair,271+(Y-199)*2.4,101+(D-215)*2.4)
    front = np.asarray(p.sheet.crop((0,0,384,370)),float)
    r,g,b = front.transpose(2,0,1)
    fringe = bleed(front,(r>1.21*g)&(g<133)&(b<g*.95),[83,41,25])
    rear = np.asarray(Image.open(HERE/'drawn/turnaround_garrison_captain.png').convert('RGB').crop((1140,92,1340,270)),float)
    r,g,b = rear.transpose(2,0,1)
    rear = bleed(rear,(r>g*1.19)&(g<110)&(b<g*.97),[65,32,20])
    for tile in p.atlas:
        tile.paste(picture(rear),(403,278))
    back = pick(rear,5+(Y-100)*1.02,107-X*1.18)
    fore = pick(fringe,387+(Y-199)/ratio,206+X/ratio)
    chart = mix(side,back,ramp(abs(U-512),350,449))
    chart = mix(chart,fore,ramp(abs(U-512),173,89))
    for tile in p.atlas:
        tile.paste(picture(chart),(0,600))
    uv = np.stack(np.meshgrid(np.linspace(12,1012,41),np.linspace(612,1012,len(rings))),-1)
    p.add('crown',grid_tris(p.world(rings),True),grid_tris(uv,True)/1024)

    curl_charts = iter([783,842,901,960])
    def lock(path,width,depth,normal,projection='side',steps=9):
        t = np.linspace(0,1,steps)
        c = spline(path,t)
        radius = np.interp(t,[0,.25,.5,.72,.9,1],[.35,.93,1,.72,.29,.015])
        if projection == 'curl':
            # Unroll each tube. Carry highlights around the bend from
            # the front and use the recessed dark paint underneath it.
            start = next(curl_charts)
            _,n,b = frames(p.world(c),normal)
            angle = np.linspace(0,2*np.pi,9)[None,:,None]
            N = n[:,None]*np.sin(angle)
            B = b[:,None]*np.cos(angle)
            radius[[0,-1]] = 0
            surface = c[:,None]+(N*depth+B*width)*radius[:,None,None]*[1,-1,-1]
            wide = start == 783  # The largest curl uses the space above the face.
            length,around = (380,165) if wide else (128,59)
            V,U = np.mgrid[:length,:around]
            row,col = (V-4)*(steps-1)/(length-9),(U-4)*8/(around-9)
            xx,yy,dd = pick(surface,row,col).transpose(2,0,1)
            side = pick(hair,271+(yy-199)*2.4,101+(dd-215)*2.4)
            fore = pick(fringe,387+(yy-199)/ratio,206+xx/ratio)
            pigments = mix(side,fore,ramp(pick((N+B)[...,2],row,col),-.35,.35))
            for tile in p.atlas:
                if wide:
                    tile.paste(picture(pigments.transpose(1,0,2)),(0,25))
                else:
                    tile.paste(picture(pigments),(start,466))
            uv = np.stack(np.meshgrid(np.linspace(start+4,start+54,9),np.linspace(470,589,steps)),-1)
            if wide:
                uv = np.stack(np.meshgrid(np.linspace(29,185,9),np.linspace(4,375,steps)), -1)[...,::-1]
            tri = grid_tris(p.world(surface),False)
            ref = grid_tris(np.broadcast_to(p.world(c)[:,None],surface.shape),False)
            flip = np.sum(np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])*(tri.mean(1)-ref.mean(1)))<0
            tri = grid_tris(p.world(surface),flip)
            valid = np.linalg.norm(np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]),axis=1)>1e-12
            p.add('curl',tri[valid],grid_tris(uv,flip)[valid]/1024)
            return
        q,_ = sweep(p.world(c),round_profile(8),normal,
                    scale=radius[:,None]*[width*p.scale,depth*p.scale])
        x,y,d = ((q-p.origin)/[p.scale,-p.scale,-p.scale]+[0,199,291]).transpose(2,0,1)
        if projection == 'back':
            uv = np.stack((510-1.18*x,283+1.02*(y-100)),-1)
        else:
            uv = np.stack((503+(d-215)*2.4,271+(y-199)*2.4),-1)
        p.add('wave',q,uv/1024)

    for s in (-1,1):
        n = (s,0,.22)
        lock([(s*44,164,270),(s*53,188,283),(s*55,204,290),(s*52,219,289),(s*45,231,285)],11,5,n)
        lock([(s*56,186,316),(s*61,208,326),(s*56,232,324),(s*44,251,311)],10,5,n)
        lock([(s*43,213,341),(s*49,228,344),(s*43,244,337),(s*33,255,328)],11,6,n)
        lock([(s*28,189,366),(s*33,216,371),(s*26,238,362),(s*17,257,351)],12,6,(s*.5,0,-1),'back')
        lock([(s*40,140,260),(s*64,151,288),(s*73,166,319),(s*68,166,348)],13,6,n)
        # Short hooked tips break up the outline behind the ears.
        lock([(s*36,174,362),(s*38,195,373),(s*32,217,375),(s*29,235,372)],9,4,(s*.5,0,-1),'back')
        lock([(s*23,206,365),(s*26,225,366),(s*22,242,359),(s*14,251,360)],9,6,(s*.45,0,-1),'back')
        lock([(s*43,145,267),(s*63,151,288),(s*73,162,309),(s*75,165,339),(s*72,159,351)],9,5,n)
    # A continuous roll with a recessed return under the lower edge.
    lock([(30,145,277),(19,128,259),(-3,128,242),(-28,138,231),
          (-49,152,233),(-64,162,246),(-79,157,274)],19,10,(0,.15,1),'curl',16)
    lock([(22,144,270),(10,124,254),(-19,129,237),(-48,140,235),
          (-73,137,271)],12,8,(0,.25,1),'curl',12)
    lock([(24,141,269),(17,123,262),(-6,117,251),(-28,120,245),
          (-46,114,255)],8,6,(0,.2,1),'curl')
    lock([(-5,133,245),(-21,132,231),(-34,143,224),(-43,158,221),
          (-54,169,224),(-61,176,228)],8,5,(-1,0,0),'curl',12)
    lock([(3,128,277),(5,116,274),(1,114,289),(-3,132,319)],25,10,(0,1,0))
    lock([(2,131,284),(10,123,308),(24,119,331),(44,123,350)],17,9,(0,1,0),'back')
    lock([(24,144,319),(9,138,351),(-13,145,374),(-31,140,384)],17,9,(0,1,0),'back')
    lock([(0,148,363),(0,169,384),(0,189,389),(0,206,389)],22,8,(0,0,-1),'back')
    for s in (-1,1):
        lock([(s*25,184,368),(s*20,205,380),(s*16,222,375),(s*12,235,362)],11,7,(s*.4,0,-1),'back')
        lock([(s*18,215,361),(s*16,236,360),(s*12,252,350),(s*10,263,353)],10,6,(s*.4,0,-1),'back')
    lock([(0,225,342),(0,243,348),(0,257,345),(0,271,344)],17,8,(0,0,-1),'back')
    # Shaped beard with a pointed lower edge.
    p.volume('goatee',[(250,-2,2,227,232),(254,-10,10,224,237),(260,-17,17,220,241),
             (266,-20,20,217,245),(271,-18,18,217,248),(275,-13,13,218,244),(279,-6,6,220,232),(282,-1,1,223,224)],18,mode='front')
    # Increase strand contrast under the shared skin material's soft specular.
    for tile in p.atlas:
        for box in [(0,600,1024,1024),(0,25,380,190),(842,466,1019,594),(402,0,1002,465)]:
            region = np.asarray(tile.crop(box),float)
            tile.paste(picture(region*1.16-14),box)
    p.finish()
