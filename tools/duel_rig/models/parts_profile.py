"""Loft in registered drawing coordinates. x is lateral, y down, d back.
All three distances use side pixels. Front pixels are registered at the pupils.
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from kit import frames, grid_tris, corner_normals, sweep, round_profile, spline
from face_drawn import pick, _shift

HERE = Path(__file__).resolve().parent


class Profile:
    def __init__(self, model, key, front, side, origin, scale, skin, hair, registration):
        self.model, self.key = model, key
        self.origin, self.scale = np.array(origin), scale
        self.cx, self.ey, self.ratio = front
        self.sy, self.zero = side
        self.skin, self.hair = skin, hair
        refs = HERE / 'drawn'
        self.sheet = Image.open(refs / f'faces_{key}.png').convert('RGB')
        high = Image.open(HERE/'drawn'/f'profile_{key}.png').convert('RGB')
        # Registration knots (survey pixel, large painting at 430px).
        xk,yk=registration
        x,y=np.meshgrid(np.interp(np.arange(600),*zip(*xk)),np.interp(np.arange(540),*zip(*yk)))
        self.side=Image.fromarray(pick(np.asarray(high,float),y*high.height/430,x*high.width/430).astype('uint8'))
        self.atlas = [Image.new('RGB', (1024, 1024), skin) for i in range(4)]
        self.path = model.materials['Skin']['texture']

    def world(self, xyz):
        return self.origin + (np.asarray(xyz) - [0,self.sy,self.zero])*[self.scale,-self.scale,-self.scale]

    def add(self, name, p, uv=None, mat='Skin', tint=1, chain=None, crease=100):
        args = {}
        if chain:
            args['share'] = np.clip((self.origin[1]-p[...,1]+.025)/.115,0,1)
        self.model.add(name, 'dyn:'+chain if chain else 'head', mat, p, corner_normals(p,crease),
                       uv, np.full_like(p,tint), ao=.28, **args)

    def face(self, rows, outline, wing, socket, lip, exceptions=(), remove_teeth=False):
        """row = y, half width, ridge, root, pupil, canthus, temple, occiput.
        Front texture stays orthographic to the canthus. The lateral UV
        extension goes into a feathered patch of featureless skin."""
        y,w,r,b,m,o,t,h = np.array(rows,float).T[:,:,None]
        f = np.array([0,.08,.16,.24,.32,.43,.54,.65,.75,.84,.91,.965,1])
        x = w*f
        d = np.where(f<.48,b+(m-b)*(f/.48)**1.55,
                     np.where(f<.84,m+(o-m)*((f-.48)/.36),
                              o+(t-o)*np.maximum(0,(f-.84)/.16)**1.65))
        wy,wx,wr,depth = wing
        d += (r-b)*np.exp(-(x/np.interp(y,*zip(*socket)))**2)
        d -= depth*np.exp(-((x-wx)/wr)**2-((y-wy)/(wr*.78))**2)
        ly,wide,relief = lip
        d += relief*np.exp(-((y-ly)/2.3)**2)*(1-np.exp(-(x/5)**2))*np.exp(-(x/wide)**4)
        # Curve the muzzle away from the lip seam before the cheek.
        d += np.exp(-((y-ly)/15)**2)*np.interp(f,[0,.15,.41,.64,1],[0,3,10,9,0])
        # One fairing pass through lateral stations removes a sharp cheek
        # plane without moving the cross-section endpoints or nose.
        d[:,1:-1] = .6*d[:,1:-1]+.2*(d[:,:-2]+d[:,2:])
        # The rear returns to the centre along an ellipse.
        a = np.linspace(0,np.pi/2,7)[1:]
        X = np.column_stack((x,w*np.cos(a)))
        D = np.column_stack((d,t+(h-t)*np.sin(a)))
        U = np.column_stack((x, w*(1+a)))
        both = lambda q: np.column_stack((q[:,1:][:,::-1],q))
        X = np.column_stack((-X[:,1:][:,::-1],X))
        G = np.stack((X,np.broadcast_to(y,X.shape),both(D)),-1)
        u = np.column_stack((-U[:,1:][:,::-1],U))
        uv = np.stack((np.clip(192+u/self.ratio,3,380), 360+(G[...,1]-self.sy)/self.ratio),-1)
        self.add('head',grid_tris(self.world(G),True),grid_tris(uv,True)/[1024,1024])
        # A separate UV island protects plain skin (hands, neck and ears).
        yy,xx = np.mgrid[:710,:384]
        ox,oy = xx-192,yy-360
        edge = np.interp(oy+self.ey,*zip(*outline))
        feather = np.interp(oy,[-45,-20,9,34,78,140],[17,7,7,24,21,12])
        alpha = np.clip((edge-np.abs(ox))/feather,0,1)
        # Build a correspondence from front pixels to the side portrait
        # through the mesh, not a second view-dependent decal.
        screen_y = self.sy+oy*self.ratio
        station=np.column_stack([np.interp(screen_y[:,0],y[:,0],q) for q in d.T])
        fraction=np.abs(ox)*self.ratio/np.interp(screen_y,y[:,0],w[:,0])
        side_x=np.array([np.interp(u,f,depths) for u,depths in zip(fraction,station)])
        portrait=pick(np.asarray(self.side,float),screen_y,side_x)
        lateral=np.clip((fraction-.56)/.31,0,1)
        eye_band=np.clip((14-np.abs(screen_y-self.sy))/6,0,1)
        side_weight=lateral*eye_band*np.clip((1.04-fraction)/.15,0,1)
        for poly in exceptions:
            mask = Image.new('L',(384,710))
            ImageDraw.Draw(mask).polygon([(x-self.cx+192,y-self.ey+360) for x,y in poly],255)
            alpha *= 1-np.array(mask.filter(ImageFilter.GaussianBlur(2)))/255
        cell = self.sheet.width//4
        for i,atlas in enumerate(self.atlas):
            src = self.sheet.crop((cell*i,0,cell*(i+1),self.sheet.height))
            top = src.crop((0,0,cell,int(self.ey-60)))
            if not i: first = top
            dx,dy = _shift(first,top) if i else (0,0)
            rgb = pick(np.asarray(src,float),oy+self.ey+dy,ox+self.cx+dx)
            plain = np.array(self.skin)*(1-.16*np.clip((oy-70)/110,0,1))[...,None]
            # A projecting tooth must not also be painted on the cheek.
            if remove_teeth:
                ivory=(rgb[...,0]>rgb[...,1])&(rgb[...,2]>62)&(oy>24)&(np.abs(ox)>42)
                rgb[ivory]=plain[ivory]
            pixels = plain+(rgb-plain)*alpha[...,None]
            if i==0:
                # A little of the far lash and lower lid, never the open
                # eye on other tiles. The pupil stays in front registration.
                pixels += (portrait-pixels)*(.33*side_weight[...,None])
            patch = Image.fromarray(np.uint8(np.clip(pixels,0,255)))
            atlas.paste(patch)
            ImageDraw.Draw(atlas).rectangle((0,0,22,22),self.skin)

    def paint(self, select, ear_mask=None):
        """Extend the hair pigment through occluders before projecting it."""
        source = self.side.crop((0,0,600,540))
        rgb = np.asarray(source,float)
        mask = select(*rgb.transpose(2,0,1))
        mask = Image.fromarray(np.uint8(mask)*255).filter(ImageFilter.MinFilter(3))
        clean = Image.new('RGB',source.size,self.hair)
        # Bleed nearest broad colour into the gap left by jewellery or sky.
        for size in (17,7,3):
            blurred=mask.filter(ImageFilter.GaussianBlur(size))
            cut=Image.new('RGB',source.size)
            cut.paste(source,mask=mask)
            g=np.array(cut.filter(ImageFilter.GaussianBlur(size)),float)
            a=np.asarray(blurred,float)
            mix=np.clip((a-8)/50,0,1)[...,None]
            clean=Image.fromarray(np.uint8(np.clip(np.array(clean)*(1-mix)+g*255/np.maximum(a[...,None],1)*mix,0,255)))
        clean.paste(source,mask=mask.filter(ImageFilter.GaussianBlur(.6)))
        self.clean=np.asarray(clean,float)
        front=np.asarray(self.sheet.crop((0,0,384,768)),float)
        valid=select(*front.transpose(2,0,1))
        self.front=np.where(valid[...,None],front,self.hair)
        # Six small longitudinal swatches for ridges that lift clear of
        # the painted contour. Coordinates follow the moving sweep frame.
        v,u=np.mgrid[0:208,0:60]
        v,u=v/207,(u-30)/30
        for i,c in enumerate([(168,159,161),(76,39,26),(142,72,42),(76,24,96),(51,23,16),(104,54,34)]):
            light=.62+.42*(1-u*u)+.25*np.exp(-((u+.3)/.28)**2)
            light*=1-.23*np.exp(-((u-.16*np.sin(v*5))/.09)**2)+.13*np.exp(-((u+.3)/.16)**2)
            light*=.8+.27*np.sin(np.pi*v)+.14*np.sin(3*np.pi*v)
            patch=Image.fromarray(np.uint8(np.clip(light[...,None]*c,0,255)))
            for atlas in self.atlas:atlas.paste(patch,(630+62*i,550))
        ear=source.crop((180,100,400,300))
        if ear_mask is not None:
            pigment=np.array(ear,float)
            valid=ear_mask(*pigment.transpose(2,0,1))
            ear=Image.fromarray(np.uint8(np.where(valid[...,None],pigment,self.skin)))
        for a in self.atlas:
            a.paste(clean,(400,0))
            a.paste(ear,(400,545))

    def finish(self):
        img = Image.new('RGB',(4096,1024))
        for i,a in enumerate(self.atlas):
            img.paste(a,(1024*i,0))
        img.save(HERE/self.path)

    def volume(self, name, rows, n=24, chain=None, tint=1, mode='hair', ripple=0):
        """Closed horizontal sections (y, left, right, near, far) with
        optional recess at the centre front. Both ends close to a pole."""
        a = np.arange(n)*2*np.pi/n
        y,l,r,b,h,recess = np.array([(*row,0) if len(row)==5 else row for row in rows]).T[:,:,None]
        x = (l+r)/2+(r-l)/2*np.sin(a)
        d = (b+h)/2-(h-b)/2*np.cos(a)+recess*np.maximum(0,np.cos(a))**5
        if mode=='ear':
            # Inset the concha on the lateral surface, keep a raised rim.
            v=(y-y.min())/(y.max()-y.min())
            x -= np.sign(x)*.58*(r-l)*np.exp(-((v-.57)/.21)**2)*np.maximum(0,np.sign(x)*np.sin(a))**6
        x *= 1+ripple*np.sin(6*a+y*.038)
        G = np.stack((x,y+0*x,d),-1)
        rings = np.concatenate([G[e:e+1].mean(1,keepdims=True).repeat(n,1) if e==0 else
                                G[-1:].mean(1,keepdims=True).repeat(n,1) if e==-1 else G for e in (0,1,-1)])
        q = grid_tris(rings,True,wrap_u=True)
        if name=='crown':
            # Cylindrical UV chart. Blend the registered front across the
            # parting, then hand off to the side beyond the temples.
            angle=np.linspace(-np.pi,np.pi,n+1)
            k=(np.arange(n+1)+n//2)%n
            R=rings[:,k]
            v=np.linspace(770,1020,len(R))
            A,V=np.meshgrid(angle,v)
            uv=np.stack([512+A*161,V],-1)
            Y,X=np.mgrid[768:1024,:1024]
            col=(X-512)/161*n/(2*np.pi)+n/2
            row=np.interp(Y,v,np.arange(len(v)))
            x,y,d=pick(R,row,col).transpose(2,0,1)
            side=pick(self.clean,y,d)
            fx=self.cx+x/self.ratio
            fy=self.ey+(y-self.sy)/self.ratio
            blend=np.clip((1.48-np.abs((X-512)/161))/.55,0,1)
            paint=pick(self.front,fy,fx)
            tex=Image.fromarray(np.uint8(np.clip(side+(paint-side)*blend[...,None],0,255)))
            for atlas in self.atlas:atlas.paste(tex,(0,768))
            self.add(name,grid_tris(self.world(R),True),grid_tris(uv,True)/[1024,1024],chain=chain,tint=tint)
            return
        if mode=='hair':
            uv = np.stack((400+q[...,2],q[...,1]),-1)
        elif mode=='front':
            uv = np.stack((192+q[...,0]/self.ratio,360+(q[...,1]-self.sy)/self.ratio),-1)
        elif mode=='ear':
            uv = np.stack((220+q[...,2],445+q[...,1]),-1)
        else:
            uv = np.broadcast_to(mode,q.shape[:2]+(2,))
        self.add(name,self.world(q),uv/[1024,1024],chain=chain,tint=tint)

    def lock(self, path, width, thick, normal, tint=1, chain=None, steps=10, sides=7, mat='Skin', pixel=None, strip=None):
        t = np.linspace(0,1,steps)
        c = spline(np.array(path,float),t)
        env = np.interp(t,[0,.25,.52,.78,1],[.38,.95,1,.67,.025])
        p,_ = sweep(self.world(c),round_profile(sides),np.array(normal,float),
                    scale=env[:,None]*[width*self.scale,thick*self.scale],crease=90)
        if mat=='Skin':
            d = self.zero-(p[...,2]-self.origin[2])/self.scale
            y = self.sy-(p[...,1]-self.origin[1])/self.scale
            uv = np.stack([400+d,y],-1) if pixel is None else np.broadcast_to(pixel,p.shape[:2]+(2,))
            if strip is not None:
                center=self.world(c)
                _,_,b=frames(center,normal)
                j=np.linalg.norm(p[...,None,:]-center,axis=-1).argmin(-1)
                u=((p-center[j])*b[j]).sum(-1)/(env[j]*self.scale*width)
                uv=np.stack((660+strip*62+np.clip(u,-1,1)*27,554+t[j]*198),-1)
            uv = uv/[1024,1024]
        else:
            uv = None
        self.add('lock',p,uv,mat,tint,chain)

    def ears(self, rows, n=12):
        for s in (-1,1):
            self.volume('ear',[(y,x*s-w,x*s+w,d,e) for y,x,w,d,e in rows],n,mode='ear')

    def neck(self, rx, rz, z, bottom, top):
        a = np.arange(16)*np.pi/8
        G = np.array([self.origin+[0,y-self.origin[1],z]+np.stack((rx*k*np.sin(a),0*a,rz*k*np.cos(a)),1)
                      for y,k in ((top,.95),(top-.05,1),(bottom,1.12))])
        p = grid_tris(G,True,wrap_u=True)
        self.model.add('neck','neck','Skin',p,corner_normals(p),np.full((*p.shape[:2],2),.004),ao=.5)
