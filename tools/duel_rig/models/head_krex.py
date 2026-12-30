"""Krex. Survey units are pixels of the 700-wide side portrait, x out, y down, d aft."""
from pathlib import Path
import numpy as np
from PIL import Image
from kit import grid_tris, corner_normals, spline, unit
from face_drawn import pick


def build_head(F, H):
    refs = Path(__file__).parent / 'drawn'
    side = np.asarray(Image.open(refs/'profile_krex.png').convert('RGB'), float)
    faces = np.asarray(Image.open(refs/'faces_krex.png').convert('RGB'), float)
    origin = H.place((0, .879, 0))
    def world(g):
        return origin + (g-[0,300,300])*[.001,-.001,-.001]

    def loft(name, g, uv, mat='Skin', tint=None,ends=(True,True)):
        # Collapse the end rings to poles inside the adjoining volume.
        def close(a):
            return np.concatenate((np.broadcast_to(a[:1].mean(1,keepdims=True),a[:1].shape)[:int(ends[0])],
                                   a,np.broadcast_to(a[-1:].mean(1,keepdims=True),a[-1:].shape)[:int(ends[1])]))
        g=close(g)
        if uv is not None:
            uv=close(uv)
        if tint is not None:
            tint=close(tint)
        p = grid_tris(world(g), wrap_u=True)
        mid = grid_tris(world(np.broadcast_to(g.mean(1, keepdims=True),g.shape)), wrap_u=True)
        reverse = (np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0])*(p-mid).mean(1)).sum()<0
        def tris(a):
            return grid_tris(a,flip=reverse,wrap_u=True)
        p = tris(world(g))
        F.add(name,'neck' if name=='neck' else 'head',mat,p,corner_normals(p,58 if mat=='Hair' else 105),
              tris(uv) if uv is not None else None,
              tris(tint) if tint is not None else None,ao=.23)

    # Curves through the nasal ridge, eye corners, zygoma and occiput.
    # Each transverse control is a (half width, depth) pair.
    rows = np.array([
        [196,0,302, 4,303, 7,305, 9,308, 10,311, 9,315, 7,317, 4,319, 0,320],
        [205,0,266, 15,268, 31,277, 42,290, 47,307, 44,328, 35,344, 20,353, 0,355],
        [222,0,243, 20,245, 45,253, 61,269, 72,294, 71,324, 58,352, 33,369, 0,374],
        [240,0,222, 23,225, 50,233, 75,249, 79,279, 83,320, 73,355, 41,378, 0,387],
        [251,0,209, 28,211, 58,216, 82,236, 87,270, 90,317, 80,362, 47,386, 0,393],
        [264,0,192, 29,199, 58,211, 84,233, 92,267, 94,317, 83,365, 48,390, 0,398],
        [276,0,184, 25,194, 50,211, 74,241, 91,273, 98,317, 82,369, 48,394, 0,401],
        [288,0,178, 24,192, 37,217, 67,255, 88,284, 97,319, 81,370, 47,394, 0,402],
        [297,0,162, 21,180, 33,214, 67,255, 87,282, 96,320, 82,370, 47,395, 0,403],
        [302,0,139, 17,163, 33,212, 67,255, 88,282, 98,320, 83,370, 47,395, 0,403],
        [305,0,107, 15,135, 33,211, 67,255, 89,278, 100,319, 84,370, 47,395, 0,403],
        [311,0,94, 19,111, 34,205, 66,255, 91,270, 104,315, 84,370, 47,395, 0,403],
        [321,0,81, 25,95, 37,190, 66,253, 94,263, 108,314, 86,368, 47,393, 0,401],
        [335,0,72, 30,85, 49,142, 74,220, 96,253, 107,310, 86,364, 47,389, 0,397],
        [350,0,68, 30,75, 56,108, 77,181, 95,257, 101,311, 85,360, 47,384, 0,392],
        [367,0,70, 30,78, 54,111, 74,182, 90,251, 99,307, 83,355, 46,378, 0,387],
        [383,0,77, 28,84, 50,112, 67,178, 82,246, 93,303, 78,350, 44,371, 0,381],
        [396,0,88, 24,96, 43,121, 60,174, 75,242, 85,301, 71,340, 40,362, 0,373],
        [403,0,101, 21,107, 39,124, 56,175, 71,242, 79,296, 66,331, 37,350, 0,363],
        [411,0,105, 21,111, 37,130, 51,177, 64,236, 70,285, 56,320, 32,340, 0,350],
        [422,0,114, 19,121, 32,137, 44,175, 50,221, 45,263, 35,287, 20,299, 0,304],
        [433,0,123, 15,128, 25,142, 31,163, 30,186, 25,204, 17,215, 9,221, 0,223],
        [441,0,133, 10,135, 16,142, 20,152, 17,123, 15,172, 11,178, 6,181, 0,182],
        [445,0,146, 2,147, 3,148, 4,149, 4,151, 3,153, 2,154, 1,155, 0,156]
    ],float)
    ys=rows[:,0]
    curves=np.array([spline(r.reshape(-1,2),np.linspace(0,1,33)) for r in rows[:,1:]])
    curves[:,0,0]=curves[:,-1,0]=0
    x,d=curves.transpose(2,0,1)
    def both(a,sign=1):
        return np.column_stack((a,sign*a[:,-2:0:-1]))
    g=np.stack((both(x,-1),np.broadcast_to(ys[:,None],(len(ys),64)),both(d)),-1)
    uv=np.stack((both(np.broadcast_to(np.arange(33)*28+46,x.shape)),(g[...,1]-190)*2.5+30),-1)
    # work/pack.py enables glTF MASK on Skin_faces4 after export.
    # Two lower contours use disjoint alpha islands in each expression.
    # Both start at the identical ring just below the nostril.
    split=list(ys).index(350)
    scale=[1024,2048]
    loft('head',g[:split+1],uv[:split+1]/scale,ends=(True,False))
    loft('jaw',g[split:],(uv[split:]+[0,580])/scale,ends=(False,True))
    clamp=lambda x:np.clip(x,0,1)
    def jaw(x,d,t):
        # The parameter runs between gum lines. A short return tucks
        # the front of the oral cavity behind both rows of incisors.
        f=clamp((282-d)/205)
        q=clamp((t+.9)/.9)
        a=clamp(t)
        b=clamp((t-1)/.6)
        inset=clamp((a-.26)*5)*clamp((.78-a)*5)
        xx=x*(1-.06*q-.04*a*f-.1*inset*f-.55*b)
        yy=350+q*np.interp(d,[68,100,180,250,282,310,392],[47,42,30,16,3,12,18])
        yy-=q*6*clamp((d-70)/38)*clamp((243-d)/65)
        yy+=a*np.interp(d,[68,100,180,245,282,310,392],[60,58,44,24,0,20,26])
        yy+=b*np.interp(d,[68,100,180,245,282,310,392],[31,30,24,33,56,42,21])
        dd=d+f*(25*q+28*a+17*inset)+b*np.interp(d,[68,100,180,245,282,310,392],[24,14,8,-3,-14,-29,-65])
        return xx,yy,dd
    ts=np.array([-.9,-.45,0,.16,.32,.55,.73,.86,1,1.24,1.6])[:,None]
    opened=np.stack(jaw(g[split,:,0],g[split,:,2],ts),-1)
    opened[-1,:,1]=np.interp(opened[-1,:,2],[135,158,185,220,260,315,340],[479,487,476,459,438,418,404])
    opened[-2,:,2]-=6*clamp((180-opened[-2,:,2])/42)
    ouv=np.stack((np.broadcast_to(uv[split,:,0],opened.shape[:2]),np.broadcast_to(1530+ts*270,opened.shape[:2])),-1)
    loft('roar',opened,ouv/scale,ends=(False,True))

    # Sample the two portraits in the same surface chart, including the hidden
    # cheek return. Exclude the crest, collar and backdrop from the skin.
    v,u=np.mgrid[:700,:976]
    y=(v-30)/2.5+190
    def field(q):
        a=np.array([np.interp(y[:,0],ys,c) for c in q.T]).T
        return pick(a,v,(u-46)/28)
    x,d=field(x),field(d)
    clamp=lambda x:np.clip(x,0,1)
    def mix(a,b,w):
        return a+(b-a)*clamp(w)[...,None]
    def pigment(y,d):
        c=pick(side,y*1024/700,d*1024/700)
        r,g,b=c.transpose(2,0,1)
        return mix(np.array([22,126,124]),c,(g-r-3)/19)
    base=pigment(y,d)
    # Keep the amber iris and the dark socket together.
    eye=clamp((d-199)/11)*clamp((300-d)/11)*clamp((y-261)/14)*clamp((331-y)/9)
    base=mix(base,[22,119,120],(d-350)/42)
    # Neck, with a pale segmented throat down to the inside of the collar.
    a=np.linspace(0,2*np.pi,40,endpoint=False)
    ny,w,center,depth=np.array([(345,61,318,57),(389,79,316,80),(420,78,310,96),
        (443,75,320,91),(465,74,326,85),(490,73,331,84),(512,72,337,80),(586,61,356,64)]).T[:,:,None]
    neck=np.stack((w*np.sin(a),ny+0*a,center-depth*np.cos(a)-np.interp(ny,[415,460,510,530],[0,5,10,0])*np.maximum(0,np.cos(a))),-1)
    loft('neck',neck,np.stack((40+(neck[...,2]-210)*4,720+(neck[...,1]-345)),-1)/scale)
    j,k=np.mgrid[:300,:1000]
    neckpaint=pigment(np.minimum(j+325,515),np.maximum(254,200+k/4))
    neckpaint=mix(neckpaint,pigment(np.minimum(j+325,515),np.maximum(260,200+k/4-12)),(j-119)/48)
    # Continue the chevrons through the throat at the front.
    atlas_y=j+325
    nx=np.interp(atlas_y,ny.ravel(),center.ravel())
    nz=np.interp(atlas_y,ny.ravel(),depth.ravel())
    radius=np.interp(atlas_y,ny.ravel(),w.ravel())
    offset=radius*np.sqrt(clamp(1-((nx-200-k/4)/nz)**2))
    neckpaint=mix(neckpaint,pick(faces,np.maximum(491,362+(atlas_y-300)/1.12),195+offset/1.12),
                  clamp((nx-200-k/4-9)/23)*clamp((atlas_y-428)/18))
    neckpaint=mix(neckpaint,[19,117,120],(k/4-171)/33)
    # Build the mouth texture in gum-line coordinates. Depth supplies
    # spacing along the cheek, width supplies spacing over the nose.
    t=np.arange(-280,500)[:,None]/270
    X,D=field(curves[:,:,0])[430],field(curves[:,:,1])[430]
    X,Y,Z=jaw(X,D,t)
    line=np.interp(D,[68,100,180,250,282,310],[403,399,391,375,350,360])
    skin=pigment(np.minimum(350+(line-354)*clamp((t+.9)/.9),line-5),Z)
    lower=pigment(line+6+clamp((t-1)/.66)*15,np.maximum(130,np.minimum(315,D+18)))
    mouthmask=clamp((282-D)/17)*clamp((t+.015)*65)*clamp((1.015-t)*65)
    arc=.88*X+1.05*(Z-94-14*clamp(t)-10*clamp((t-.26)*5)*clamp((.78-t)*5)*clamp((282-D)/205))
    tiles=[]
    for i,cx in enumerate((195,579,963,1347)):
        tile=np.full((1024,1024,3),[66,160,146],np.uint8)
        # Above the muzzle, use the front brow and map the lids around
        # the orbit. Protect the bridge where the near eye runs out.
        fx=x/1.12
        fy=362+(y-300)/1.12
        front=pick(faces,fy,cx+fx)
        mask=clamp((u-660)/-65)*clamp((308-d)/25)
        brow=clamp((y-236)/16)*clamp((322-y)/10)*mask
        brow*=clamp((d-156)/25)*clamp((front[...,1]-front[...,0])/16)
        if i in (0,1):
            brow*=1-eye
        else:
            brow=np.maximum(brow,eye*mask)
            front=mix(front,[39,153,144],(front[...,0]-front[...,1])/15)
        rgb=mix(base,front,brow)
        # Preserve the traced diagonal nostril and brow tip.
        # Move the hollow outward across the nose in front view.
        nose=pick(side,y*1024/700,np.maximum(76,d-2)*1024/700)
        rgb=mix(rgb,nose,clamp((133-d)/13)*clamp((y-310)/10)*clamp((360-y)/14))
        # The centre of the nose is edge-on in the painted profile.
        centre=pick(faces,np.minimum(423,np.maximum(386,fy+3)),195+fx)
        rgb=mix(rgb,centre,clamp((36-x)/14)*clamp((126-d)/21)*clamp((y-304)/18)*clamp((372-y)/17))
        if i<2:
            pupil=d-3*np.exp(-((d-235)/14)**2)
            rgb=mix(rgb,pick(side,y*1024/700,pupil*1024/700),clamp((d-183)/15)*clamp((307-d)/19)*clamp((y-245)/19)*clamp((333-y)/10))
            if i==1:
                rgb=mix(rgb,front,clamp((d-197)/11)*clamp((295-d)/16)*clamp((y-235)/12)*clamp((301-y)/13))
        seam=np.interp(d,[94,125,180,211,242,263,283],[403,398,391,386,378,368,350])
        lip=clamp((295-d)/20)*clamp((d-79)/22)*clamp((u-620)/-50)
        rgb*=1-.4*np.exp(-((y-seam)/2.3)**2)[...,None]*lip[...,None]
        tile[:700,:976]=np.clip(rgb,0,255)
        tile[700:1000,:1000]=neckpaint
        rgba=np.full((2048,1024,4),255,np.uint8)
        rgba[:1024,:,:3]=tile
        rgba[989:1250,:976,:3]=tile[409:670,:976]
        inside=mix(np.array([48,13,15]),[126,38,32],t+0*D)
        if i==2:
            tongue=np.hypot(arc/91,(t-.93)/.4)
            inside=mix(inside,[237,105,78],clamp((1-tongue)*12))
        for upper in [True,False]:
            h=t if upper else 1-t
            z=abs((arc/33+(.5 if upper else 0))%1-.5)*2
            height=(.39 if i==1 else .31)+.14*np.exp(-((arc-45)/17)**2)
            tooth=clamp((1-z*.97-h/height)*22)
            enamel=mix(np.array([255,235,196]),[155,83,53],.48*z**2+.62*np.exp(-h.clip(0)*18))
            inside=mix(inside,enamel,tooth)
        inside=mix(inside,[52,23,19],.75*clamp((.048-np.minimum(t,1-t))*32))
        # Feather through the split ring into the same nose colour.
        skin_join=mix(skin,rgb[430][None],clamp((-t-.64)/.26))
        opened_rgb=mix(mix(skin_join,lower,clamp(t)*clamp((300-D)/28)),inside,mouthmask)
        rgba[1250:2030,:976,:3]=np.clip(opened_rgb,0,255)
        if i in (1,2): rgba[1000:1249,:,3]=0
        else: rgba[1250:,:,3]=0
        tiles.append(rgba)
    Image.fromarray(np.hstack(tiles)).save(F.picture('krex_face.png'))

    # Each blade is a series of elliptical sections. The two vectors span
    # its broad face and its thickness, respectively.
    def blade(name,controls,axis,steps=11,n=8,horn=False):
        q=spline(controls,np.linspace(0,1,steps))
        c=q[:,:3]
        tangent=unit(np.gradient(c,axis=0))
        if not horn and axis[0]:
            # Follow the contour in the sagittal plane to keep the ridge
            # continuous through the swept ends.
            tangent=unit(tangent*[0,1,1])
            axis=(1,0,0)
        broad=unit(np.cross(tangent,axis))
        normal=np.cross(broad,tangent)
        angle=np.arange(n)*2*np.pi/n
        g=c[:,None]+(broad*q[:,3:4])[:,None]*np.cos(angle)[:,None]+(normal*q[:,4:5])[:,None]*np.sin(angle)[:,None]
        if not horn:
            # Fold the flanks toward a raised central rib.
            g=c[:,None]+(g-c[:,None])*(1-.23*np.abs(np.sin(2*angle))[:,None])
        if horn:
            shade=np.linspace(.62,1,steps)[:,None,None]
            loft(name,g,None,'Ivory',np.ones_like(g)*shade)
        else:
            uv=np.stack((np.broadcast_to(.5+.48*np.cos(angle+(-.45 if name=="forelock" else 0)),g.shape[:2]),np.broadcast_to(np.linspace(.99,.01,steps)[:,None],g.shape[:2])),-1)
            loft(name,g,uv,'Hair')
    v,u=np.mgrid[:512,:512]/511
    ribbon=np.stack([np.interp(u,[0,.23,.46,.53,.57,.78,1],c) for c in
         [(142,230,255,255,255,255,250),(29,72,123,148,190,143,95),(2,1,5,52,6,1,0)]],-1)
    Image.fromarray((ribbon*(1-.12*v[...,None])).astype('uint8')).save(F.picture('krex_hair.png'))
    blade('forelock',[(-1,271,187,1,1),(-22,222,230,23,32),(-35,176,286,33,32),(-35,146,319,32,31),(-28,109,316,24,23),(-45,78,269,.3,.3)],(1,0,0),17,12)
    blade('forelock',[(2,271,186,2,2),(21,232,235,22,39),(40,193,307,38,47),(43,171,360,43,44),(38,130,391,40,40),(38,101,382,27,29),(13,68,346,.3,.3)],(1,0,0),17,12)
    for s in (-1,1):
        def paired(points,axis,**kw):
            blade('horn' if kw.get('horn') else 'frill',[(s*x,*p) for x,*p in points],(s*axis[0],*axis[1:]),**kw)
        paired([(26,263,361,39,32),(43,177,447,46,35),(99,132,511,35,28),(146,106,584,17,12),(198,111,669,.25,.25)],(1,0,0),horn=True,steps=18,n=16)
        paired([(77,296,319,2,2),(96,256,364,33,26),(103,234,410,49,32),(114,194,453,26,18),(140,159,511,.2,.2)],(1,0,0))
        paired([(83,349,336,2,2),(101,318,389,28,25),(113,309,442,45,28),(140,284,491,23,15),(164,250,536,.2,.2)],(1,0,0))
        paired([(69,385,351,2,2),(95,381,406,24,21),(111,390,446,36,25),(138,388,490,20,15),(170,402,530,.2,.2)],(1,0,0))
        paired([(54,428,352,2,2),(78,437,398,17,14),(97,445,425,27,20),(117,459,453,16,12),(133,467,477,.2,.2)],(1,0,0))
        paired([(44,441,355,2,2),(77,466,389,10,9),(98,476,408,12,9),(110,491,435,.2,.2)],(1,0,0))
        for y,w,h,d in [(287,70,93,387),(358,88,94,397),(423,79,85,398),(477,52,70,396)]:
            paired([(0,y,d+18,1,1),(w*.24,y-h*.51,d+10,37,26),(w*.64,y-h*.79,d-4,30,19),(w,y-h*.7,d-26,.2,.2)],(0,0,1),steps=9)
