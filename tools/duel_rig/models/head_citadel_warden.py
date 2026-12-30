"""Dori. Drawing coordinates in the 430px profile, depth increases towards the nape."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter
from parts_profile import Profile, pick
from kit import grid_tris, spline, v3, unit, sweep, round_profile, smoothstep
from parts_curls import curl
from kit import frames, corner_normals
from surfaces import even
from parts_finery import hoops
from hair_paint import ribbons


def build_head(F, H):
    scale = .000945
    identity = [(0,0),(429,429)]
    p = Profile(F.M, 'citadel_warden', (211,329,.70), (157,228),
                F.j('head')+[0,.096,.033], scale, (236,151,101), (130,105,133),
                (identity,identity))
    p.face([
        (44,25,166,166,169,179,209,256),
        (69,58,152,152,153,168,201,282),
        (86,68,132,132,134,150,193,287),
        (95,70,120,121,126,144,190,289),
        (106,70,117,117,122,142,188,289),
        (121,69,112,112,117,137,186,287),
        (134,68,107,112,127,150,184,285),
        (141,67,106,114,128,151,183,283),
        (146,67,108,115,128,151,182,282),
        (151,67,110,121,129,150,181,281),
        (157,67,112,121,129,150,181,280),
        (162,67,111,121,129,150,181,279),
        (167,68,107,119,129,148,181,278),
        (173,68,102,112,121,141,181,275),
        (179,67,97,111,117,136,181,272),
        (184,66,91,110,117,136,181,268),
        (188,65,89,109,117,136,181,263),
        (192,64,90,109,118,137,181,258),
        (195,63,94,109,118,138,181,252),
        (198,62,102,109,118,139,181,244),
        (201,61,106,109,122,139,180,237),
        (206,60,106,108,122,138,178,230),
        (211,59,104,106,122,137,175,221),
        (214,58,106,107,121,137,173,214),
        (217,57,109,109,121,137,171,208),
        (220,56,108,108,121,137,169,202),
        (223,55,108,109,122,137,166,197),
        (228,52,112,113,120,137,162,194),
        (233,48,112,113,120,136,160,191),
        (238,43,110,111,118,134,157,187),
        (244,36,110,111,117,132,154,181),
        (249,28,112,113,118,130,150,172),
        (253,18,116,117,120,129,142,158),
        (255,3,123,123,124,128,131,136)],
        [(205,0),(236,24),(260,64),(293,79),(306,85),(328,86),(348,81),(365,83),
         (390,80),(413,77),(432,70),(442,47),(455,24),(466,0)],
        (192,12,5,4),[(139,9),(159,7),(184,8),(195,8),(202,13)],(214,23,1))
    # Register each painted nose to the physical tip and keep the upper
    # teeth below the philtrum. The last two anchors reserve the chin.
    y,x=np.mgrid[280:503,90:295]
    r=np.abs(x-192)
    for i,tile in enumerate(p.atlas):
        face=np.asarray(tile,float)
        row=y.astype(float)
        if i in (1,2):
            source=([370,399,409,420,451,463,502] if i==1 else
                    [370,383,395,405,463,474,502])
            row=np.interp(y,[370,407,419,425,461 if i==1 else 472,482,502],source)
            row=y+np.where(y<370,0,row-y)*np.clip((79-r)/30,0,1)
        if i==0:
            row+=10*np.exp(-((y-438)/15)**2-((r-36)/14)**2)
        # Lift inner brows and open a sliver of skin above the wing.
        if i==1:
            row+=np.interp(y,[290,325,341,359],[0,12,13,0])*np.exp(-((r-23)/32)**2)
        else:
            row+=5*np.exp(-((y-338)/16)**2-((r-23)/26)**2)
        rgb=pick(face,row,x)
        if i==1:
            # Keep the lower edge of the frowning brow clear of the lash.
            brow=pick(np.asarray(p.atlas[0],float),y-3,x)
            mask=np.clip((r-4)/8,0,1)*np.clip((48-r)/15,0,1)
            mask*=np.clip((y-310)/12,0,1)*np.clip((362-y)/10,0,1)
            rgb+=(brow-rgb)*mask[...,None]
        if i==2:
            # Match the tip highlight to the shared ridge, retaining the
            # shout creases either side of the nose.
            tip=pick(np.asarray(p.atlas[0],float),y,x)
            mask=np.clip((26-r)/9,0,1)*np.clip((y-373)/18,0,1)*np.clip((421-y)/10,0,1)
            rgb+=(tip-rgb)*mask[...,None]
        # Continue cheek tone across the return of the jaw, outside the lips.
        blend=np.clip((y-417)/26,0,1)*np.clip((r-42)/18,0,1)*np.clip((90-r)/20,0,1)
        cheek=pick(face,np.minimum(y,414),192+np.sign(x-192)*np.minimum(r,54))
        cheek*=1-.19*np.clip((y-420)/70,0,1)[...,None]
        rgb+=(cheek-rgb)*blend[...,None]
        tile.paste(Image.fromarray(np.uint8(rgb)),(90,280))
    p.neck(.045,.051,-.012,.84,.973)
    p.paint(lambda r,g,b:(b>g+6)&(b>r-18), lambda r,g,b:(r>g+30)&(b<g+5))
    # Compress the hidden forward return of the helix into the warm rim.
    # The lower lobe ends above the hoop in the source painting.
    y,d=np.mgrid[100:300,180:400]
    near=np.interp(y,[150,155,165,175,184,195,202],[215,210,205,203,201,200,204])
    far=np.interp(y,[150,155,165,175,184,195,202],[221,228,233,231,226,214,207])
    ear=pick(np.asarray(p.side,float),np.clip(y,152,199),
             np.clip(d+np.maximum(0,(215-d)*.22),near,far))
    for tile in p.atlas:
        tile.paste(Image.fromarray(np.uint8(ear)),(400,545))
    p.ears([(150,72,3,208,223),(154,76,8,201,229),(163,80,12,197,235),
            (172,81,13,195,234),(184,79,12,193,228),(195,75,10,193,218),
            (203,72,5,198,210)])
    hoops(H,r=.0125,w=.0036,at_=H.local(p.world((77,201,208))),turn=.69)

    # Stations on each half ring: part, hairline, widest twist and back.
    sections = [
        # y   mid  edge-x edge-d   breadth depth  rear
        (10,190,8,192,14,202,218),
        (14,169,19,174,24,206,230),
        (22,154,29,160,44,209,245),
        (33,144,38,151,56,209,253),
        (39,141,42,148,61,211,277),
        (50,138,46,144,78,222,295),
        (62,139,48,140,88,227,308),
        (70,139,47,134,90,231,315),
        (78,126,45,129,94,231,318),
        (85,122,46,125,100,228,324),
        (90,122,49,134,104,223,330),
        (94,129,52,147,105,220,333),
        (99,162,55,155,107,218,335),
        (109,171,62,158,109,222,339),
        (122,178,65,162,119,231,338),
        (134,186,66,174,124,241,335),
        (144,197,68,181,126,249,347),
        (151,208,73,193,126,256,351),
        (161,222,79,226,123,267,355),
        (176,231,79,235,116,275,356),
        (190,223,73,229,120,274,353),
        (205,218,67,219,123,266,339),
        (215,217,64,222,123,263,335),
        (226,219,60,225,117,262,333),
        (236,223,57,229,109,260,324),
        (243,230,50,235,98,262,302),
        (252,240,41,243,85,265,300),
        (262,232,33,240,67,264,293),
        (272,237,23,240,48,256,279),
        (280,245,9,246,17,253,265)]
    rings=[]
    for y,mid,x,d,w,c,h in sections:
        pts=[(0,mid),(.55*x,mid*.62+d*.38),(x,d),
             (x+.52*(w-x),d+.13*(c-d)),(x+.87*(w-x),d+.5*(c-d)),(w,c),
             (.93*w,c+.42*(h-c)),(.70*w,c+.78*(h-c)),(.38*w,c+.95*(h-c)),(0,h)]
        X,D=spline(pts,np.linspace(0,1,24)).T
        rings.append(np.stack((np.r_[-X[:0:-1],X],np.full(47,y),np.r_[D[:0:-1],D]),-1))
    rings=np.array(rings)
    rings=np.concatenate([np.broadcast_to([0,9,202],(1,47,3)),rings,
                          np.broadcast_to([0,282,252],(1,47,3))])

    # Extend the silver pigments into covered areas without borrowing any skin or sky.
    def silver(img):
        rgb=np.asarray(img.convert('RGB'),float)
        r,g,b=rgb.transpose(2,0,1)
        valid=((b>g+9)|(r>g+10))&(r<b+17)&(r>g+1)
        mask=Image.fromarray(np.uint8(valid)*255)
        result=np.full_like(rgb,p.hair)
        for radius in (32,12,4,1):
            blur=ImageFilter.GaussianBlur(radius)
            a=np.array(mask.filter(blur),float)[...,None]/255
            src=np.array(Image.fromarray(np.uint8(rgb*valid[...,None])).filter(blur),float)
            result=np.where(a>.16,src/np.maximum(a,.16),result)
        return np.where(valid[...,None],rgb,result)
    drawn=Path(__file__).parent/'drawn'
    side=silver(Image.open(drawn/'profile_citadel_warden.png'))
    front=silver(p.sheet.crop((0,0,384,480)))
    back=silver(Image.open(drawn/'back_citadel_warden.png'))
    def pigment(x,y,d,u):
        # Keep the painted face-framing wisp off the wider twist behind it.
        border=np.interp(y,[62,77,90,110,133,148,162,196],[140,153,169,177,190,206,231,231])
        fade=np.clip((u-.23)/.16,0,1)*np.clip((y-61)/22,0,1)
        sample=d+np.maximum(0,border-d)*fade
        s=pick(side,y*1024/430,sample*1024/430)
        f=pick(front,329+(y-157)/.72,211+x/.72)
        b=pick(back,16+(y-9)*.71,112-x*.64)
        a=np.clip((.375-u)/.115,0,1)[...,None]
        k=np.clip((u-.68)/.155,0,1)[...,None]
        pigment=s+(f-s)*a+(b-s)*k
        return 134+(pigment-134)*1.10

    # Low relief follows the broad lit ridges of the weave.
    u=np.abs(np.linspace(-1,1,47))
    color=pigment(*rings.transpose(2,0,1),u)
    lift=np.clip((color[...,1]-137)*.067,-4,5)
    rings[...,2]-=lift*np.cos(np.pi*u)*np.clip((u-.08)*5,0,1)
    lift*=np.sin(np.pi*u)*.63
    rings[...,0]+=lift*np.sign(rings[...,0])
    hair=F.picture('citadel_warden_hair.png')
    ribbons(hair,[('#68516c','#b09ab4','#f1e0ec','#77647e'),
                  ('#594660','#a28ca7','#e5d1e3','#725976')]*4,dark=.65)
    tex=Image.new('RGB',(1536,1280))
    tex.paste(Image.open(hair),(0,768))
    for start in range(0,768,64):
        Y,X=np.mgrid[start:start+64,:1536]
        U=(X-768)/760
        q=pick(rings,(Y-6)/755*(len(rings)-1),(U+1)*23)
        rgb=pigment(*q.transpose(2,0,1),np.abs(U))
        tex.paste(Image.fromarray(np.uint8(np.clip(rgb,0,255))),(0,start))
    # Braid chart from the left plait. Extend its edge under the turns.
    braid=silver(p.sheet.crop((56,410,150,661)))
    tex.paste(Image.fromarray(np.uint8(np.clip(braid,0,255))),(1100,800))
    tex.save(hair)
    uv=np.stack(np.meshgrid(np.linspace(8,1528,47),np.linspace(6,761,len(rings))),-1)
    p.add('weave',grid_tris(p.world(rings),True),grid_tris(uv,True)/[1536,1280],'Hair')

    # Remap longitudinal braid and curl strips below the continuous crown chart.
    class Strands:
        def add(self,name,mat,P,N,uv=None,**kwargs):
            if mat=='Hair':
                uv=(uv*[1024,512]+[0,768])/[1536,1280]
            H.add(name,mat,P,N,uv,**kwargs)
    strands=Strands()
    for s in (-1,1):
        path=[(31,83,135),(47,81,138),(57,92,150),(61,109,154),
              (66,128,162),(70,143,177),(71,154,185),(70,167,185),
              (65,181,178),(59,193,168),(57,204,165),(58,213,167),
              (64,226,176),(65,235,177),(62,243,173),(55,250,161)]
        P,N,uv,_=curl(H.local(p.world(np.array(path)*[s,1,1])),.0092,.0077,
                      normals=v3(s,0,.7),strip=0,steps=29,sides=6,root=.68,belly=.44,point=3.3)
        strands.add('temple','Hair',P,N,uv,col=np.full_like(P,1.22))
    for i, s in ((0, 1), (1, -1)):
        path = H.local(np.array([(0.061 * s, 0.909, 0.002), (0.062 * s, 0.885, 0.074), (0.071 * s, 0.858, 0.124), (0.084 * s, 0.817, 0.148), (0.085 * s, 0.752, 0.160)]))
        region=f"dyn:hairbraid{i}"
        # Carry the weave continuously round the neck, with a broad outer
        # loop and a recessed crossing at the centre of each turn.
        t=np.linspace(0,1,27)
        spine=even(path,t)
        _,n,b=frames(spine,v3(1,0,0))
        a=np.arange(14)[None,:]*np.pi/7-.34*s
        across=np.cos(a+.34*s)
        normal=n[:,None]*np.cos(a)[...,None]+b[:,None]*np.sin(a)[...,None]
        repeat=np.maximum(.0,(t-.36)/.64)
        row=18+repeat*140
        # Repeat the middle turn under the collar without crossing the tie.
        row=np.where(t<.36,18+(.36-t)*219,row)
        col=47+34*across*s
        lum=pick(braid,row[:,None],col)[...,1]
        phase=2*np.pi*((row[:,None]-40)/44+.33*np.abs(across)+.08*s*across)
        radius=np.interp(t,[0,.18,.34,.5,.88,.96,1],[.013,.021,.026,.031,.030,.025,.017])
        relief=np.clip((lum-135)*.00125,-.10,.095)+.075*np.cos(phase)
        rings=spine[:,None]+normal*(radius[:,None]*(1+relief))[...,None]
        uv=np.stack(np.broadcast_arrays(1100+col,800+row[:,None]),-1)
        P=grid_tris(rings,wrap_u=True)
        uv=grid_tris(uv,wrap_u=True)/[1536,1280]
        outward=grid_tris(normal,wrap_u=True)
        if (np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0])*outward.mean(1)).sum()<0:
            P,uv=P[:,::-1],uv[:,::-1]
        share=.95*smoothstep(.88,.80,H.place(P)[...,1])
        H.add("braid","Hair",P,corner_normals(P,95),uv,region=region,share=share,ao=.8)
        end,d=path[-1],unit(path[-1]-path[-2])
        band=[(-.008,.022),(-.006,.025),(-.001,.025),(.001,.022),
              (.026,.022),(.028,.025),(.033,.025),(.035,.021)]
        P,N=sweep([end+d*h for h,r in band],round_profile(12),v3(1,0,0),
                  scale=[r for h,r in band],crease=45)
        H.add("braid_tie","Gold",P,N,region=region,share=np.full(P.shape[:2],.95),ao=.8)
        P,N,uv,_=curl([end+d*h for h in (.029,.041,.053,.064)],.023,.023,
                      normals=v3(0,.2,1),strip=0,steps=8,sides=9,
                      root=.74,belly=.44,point=2.8,flat=.95)
        strands.add("braid_end","Hair",P,N,uv,region=region,
                    share=np.full(P.shape[:2],.95),ao=.8)

    # The gloves share the original plain skin swatch.
    for tile in p.atlas:
        tile.paste((254,166,110),(0,0,23,23))
    p.finish()
