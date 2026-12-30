"""Kael. Survey in 430px profile coordinates, increasing toward the nape."""
import numpy as np
from PIL import Image
from kit import grid_tris, corner_normals, spline, frames, unit
from parts_profile import Profile


def build_head(F, H):
    ratio = 115/146
    skin = (216,127,67)
    reg = [(0,0),(429,429)]
    p = Profile(F.M,'trial_sentinel',(212,413,ratio),(233,209),
                np.array(H.place((0,.879,0)))+[0,.013,0], H.s*.103/115, skin,(40,28,33),(reg,reg))
    p.face([
        (92,40,156,156,162,188,226,308),
        (127,76,135,136,144,163,220,333),
        (161,84,131,131,139,162,218,350),
        (190,85,121,122,131,159,218,355),
        (206,84,116,117,124,151,221,355),
        (215,83,114,115,122,151,222,354),
        (222,82,117,121,133,160,223,353),
        (228,81,121,126,140,167,223,350),
        (233,81,120,126,141,167,223,348),
        (241,80,115,125,138,165,225,343),
        (248,79,110,123,134,162,226,338),
        (260,77,101,120,132,159,228,328),
        (267,76,96,119,131,159,228,317),
        (270,76,98,118,131,159,228,309),
        (276,75,105,117,130,158,226,296),
        (281,74,112,115,128,157,225,281),
        (286,73,112,113,126,155,224,265),
        (292,72,110,111,128,154,222,252),
        (295,71,112,113,130,155,221,246),
        (297,71,114,115,126,156,220,240),
        (300,70,115,116,130,155,219,236),
        (306,69,115,116,130,155,217,231),
        (312,67,119,120,128,154,210,222),
        (318,62,120,120,127,150,193,211),
        (328,48,118,119,125,148,188,213),
        (338,34,117,118,123,143,175,195),
        (344,24,120,121,125,144,161,179),
        (348,13,125,126,129,140,156,165),
        (349,1,132,134,140,147,151,155)],
        [(310,0),(338,60),(357,87),(379,101),(405,101),(425,99),(464,94),
         (507,84),(523,74),(550,32),(558,14),(561,0)],
        (271,10,6,3),[(213,15),(236,8),(265,8),(277,10),(285,18)],(296,26,1),
        [[(95,310),(249,310),(229,347),(169,371),(160,357),(105,389)]])
    # Mask the hair and ear shadows in the portrait before they wrap
    # around the temples. Retain the outside of each brow and eyelid.
    y,x=np.mgrid[:710,:384]
    x=np.abs(x-192)
    edge=np.interp(y,[295,315,333,352,375,392,430,477,504],[62,86,98,94,103,101,82,66,9])
    for i,a in enumerate(p.atlas):
        pix=np.array(a.crop((0,0,384,710)),float)
        top=np.interp(x,[0,30,52,73,100],[293,303,311,313,323])
        mask=np.clip((499-y)/10,0,1)*np.minimum(np.clip((y-top)/5,0,1),np.clip((edge-x)/7,0,1))
        if i==0:
            # Turn the corner of the smile up.
            dy=np.rint(4*np.clip((x-22)/18,0,1)**2*np.clip((14-abs(y-440))/6,0,1)).astype(int)
            pix=pix[y+dy,np.arange(384)]
            # The smile continues around the curve of the muzzle.
            corner=(y>430)&(y<449)&(x>26)&(x<65)
            src=np.rint(26+(x-26)*.64).astype(int)
            pix[corner]=pix[y[corner],(192+src[corner])]
        # Limit the stretch of the outer brow where the temple turns away.
        if i==0:
            # Carry the ink to a tapered point around the temple.
            outer=(x>=72)&(x<=101)&(y>305)&(y<346)
            high=np.interp(x,[72,79,86,95],[317,316,321,332])
            low=np.interp(x,[72,79,86,95],[335,333,331,332])
            ink=np.clip(np.minimum(y-high,low-y)+.6,0,1)
            pix[outer]=np.array(skin)+(np.array([33,21,25])-skin)*ink[outer,None]
            mask[outer]=1
            pix[(x>95)&(y>305)&(y<346)]=skin
        pix=np.array(skin)+(pix-skin)*mask[...,None]
        a.paste(Image.fromarray(np.uint8(np.clip(pix,0,255))))
    # Broad shading over the socket, retaining a sharp profile.
    part = F.M.parts[-1]
    q = (part['P']-p.origin)/p.scale
    X,Y,Z=q.transpose(2,0,1)
    row=233-Y
    # Shallow central eye plane, turning sharply behind the iris.
    depth=np.interp(abs(X),[0,12,22,34,44,52,61,68,74,81],
                    [121,128,137,141,144,147,159,170,186,223])
    blend=np.clip((18-abs(row-233))/8,0,1)*(209-Z<223)
    part['P'][...,2]+=p.scale*(209-Z-depth)*blend
    part['N']=corner_normals(part['P'],110)
    n = unit(q*[1,.4,1]+[0,4,12])
    part['N'] = unit(part['N']*.18+n*.72)
    p.paint(lambda r,g,b:(r<106)&(r>g)&(b>g)&(r> b*.98),
            lambda r,g,b:(r>g*1.32)&(r>67))
    # Turn the bowl of the ear slightly forwards, keeping the illustrated rim.
    p.ears([(226,95,3,249,260),(231,95,9,239,270),(240,93,14,233,277),
            (251,91,16,228,279),(264,89,17,225,276),(277,88,16,223,267),
            (289,84,13,228,254),(294,81,6,233,244)])
    for ear in F.M.parts[-2:]:
        xyz=ear['P']
        d=p.zero-(xyz[...,2]-p.origin[2])/p.scale
        xyz[...,0]+=np.sign(xyz[...,0])*(d-251)*.59*p.scale
        ear['N']=corner_normals(xyz,110)
        # Pull the top and bottom rim samples just inside the ink contour.
        uv=ear['uv']*1024
        uv[...,0]=472+(uv[...,0]-472)*.96
        uv[...,1]=705+(uv[...,1]-705)*.92
        ear['uv']=uv/1024
    # Neck passes inside both jaw and cropped hair.
    p.neck(.047,.051,-.027,.89,1.015)
    # Half rings running from a square sideburn to the occiput.
    rows=[
        (137,80,157,87,215,331),(162,80,185,91,225,352),
        (192,81,185,91,226,357),(211,86,209,90,234,357),
        (243,84,210,87,237,353),(258,82,207,86,239,346),
        (259,78,236,85,246,345),(283,72,248,78,259,325),
        (301,64,260,69,268,312),(319,54,276,56,278,314),
        (328,51,277,52,280,313),(329,42,270,44,274,303)]
    for sign in (-1,1):
        rings=[]
        for y,x,d,w,mid,rear in rows:
            a=np.linspace(0,np.pi/2,9)
            ring=[(x-10,y,d-1),(x,y,d),((w+x)*.5+1,y,(mid+d)/2)]
            ring.extend((w*np.cos(t),y,mid+(rear-mid)*np.sin(t)) for t in a)
            if y>=319:
                ring=[(u,v-(y-315)*.62*(u/w)**2,z) for u,v,z in ring]
            rings.append(ring)
        T=grid_tris(p.world(np.array(rings)*[sign,1,1]),sign>0)
        p.add('undercut',T,np.broadcast_to([835/1024,840/1024],(*T.shape[:2],2)))
    p.volume('base',[(51,-25,26,195,254),(68,-62,62,153,302),
        (85,-91,92,158,339),(111,-107,106,151,363),
        (139,-116,116,139,377),(159,-112,116,137,379,6),
        (171,-110,110,138,376,34),(192,-100,103,196,370,48),
        (216,-81,86,255,356,23),(230,-62,62,282,340)],18,mode=(745,840))
    # Longitudinal paint. The same strip wraps from ridge to underside.
    v,u=np.mgrid[:240,:120]
    t,u=v/239,(u-60)/56
    for i,col in enumerate([(56,37,43),(38,25,30),(69,46,55),(245,228,221)]):
        light=(.35+.60*np.sin(t*np.pi))*(1-.47*u*u)
        light+=.47*np.exp(-((u+.26+.1*np.sin(6*t))/.26)**2)
        light+=.09*np.exp(-((u-.55)/.08)**2)-.1*np.exp(-((u-.39)/.12)**2)
        if i==3: light=.52+.56*light
        patch=Image.fromarray(np.uint8(np.clip(light[...,None]*col,0,255)))
        for a in p.atlas:
            a.paste(patch, (10+126*i,770))
    for a in p.atlas:
        a.paste((30,19,24),(710,800,780,900))
        a.paste((58,39,41),(800,800,870,900))

    def tuft(path,w,h,normal,c=0,count=9,k=7):
        t=np.linspace(0,1,count)
        center=p.world(spline(np.array(path,float),t))
        tangent,n,b=frames(center,normal)
        for j in range(1,count):
            v=n[j-1]-tangent[j]*np.dot(tangent[j],n[j-1])
            n[j]=unit(v+.23*n[j])
        b=np.cross(tangent,n)
        r=np.sin(np.pi*t)**.79*(1.22-.54*t)
        angle=np.arange(k)*2*np.pi/k
        u,v=np.sin(angle),np.cos(angle)
        G=center[:,None]+p.scale*r[:,None,None]*(b[:,None]*u[None,:,None]*w+n[:,None]*v[None,:,None]*h)
        uv=np.stack(np.broadcast_arrays(70+126*c+55*u,775+228*t[:,None]),-1)
        T=grid_tris(G,wrap_u=True)
        U=grid_tris(uv,wrap_u=True)
        ref=grid_tris(np.broadcast_to(center[:,None],G.shape),wrap_u=True)
        if (np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])*(T-ref).mean(1)).sum()<0:
            T,U=T[:,::-1],U[:,::-1]
        valid=np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1)>1e-11
        p.add('lock',T[valid],U[valid]/1024,crease=145)

    # Whorl, swept back in overlapping fans.
    for s in (-1,1):
        def fan(path,w,h,c=0):
            tuft([(s*x,y,d) for x,y,d in path],w,h,(s,.32,-.18),c,11,6)
        fan([(42,159,149),(82,121,181),(103,96,245),(99,91,318),(69,121,363)],27,22,2)
        fan([(66,155,158),(101,132,213),(118,128,285),(106,139,351),(86,174,380)],24,18)
        fan([(70,143,185),(101,146,248),(113,168,297),(100,194,337),(91,200,364)],21,17,1)
        fan([(41,163,162),(82,148,198),(112,149,247),(119,170,281),(111,207,298)],23,22)
        if s>0: fan([(63,116,274),(83,141,324),(85,183,354),(75,231,369),(62,265,353)],23,18,1)
        tuft([(s*72,142,179),(s*82,163,187),(s*86,182,202),(s*87,193,239)],16,9,(s,0,.6),1,7)
    # Back projection of the off-centre part, fanning over the occiput.
    def sweep(path,w,h,c=0):
        tuft([(61,143,351)]+path,w,h,(0,.12,-1),c,13,7)
    sweep([(40,111,381),(0,88,387),(-56,102,365),(-100,111,352),(-133,87,325)],24,19,2)
    sweep([(31,126,393),(-10,119,400),(-68,143,371),(-114,156,354),(-151,130,324)],26,18)
    sweep([(33,138,392),(2,159,399),(-35,182,385),(-87,191,366),(-134,174,345)],25,17,2)
    sweep([(45,156,389),(24,187,389),(-6,213,371),(-38,234,346)],23,15,1)
    sweep([(64,163,374),(57,194,367),(37,222,354),(23,239,335)],18,15)
    sweep([(77,155,361),(91,173,344),(94,200,326),(81,226,317)],19,16,1)
    sweep([(39,99,367),(-4,68,343),(-55,66,315),(-62,57,292),(-70,36,276)],20,17)
    top=(0,.8,.6)
    tuft([(25,147,153),(54,97,229),(61,70,270),(43,42,265),(16,24,242),(-11,17,214)],30,25,(1,.2,1),0,14)
    tuft([(49,130,204),(83,99,322),(95,86,350),(94,60,334),(80,44,305)],21,17,(1,.1,0),0)
    tuft([(31,155,170),(5,98,166),(-58,94,139),(-105,107,145),(-121,80,126)],26,24,top,1,11)
    tuft([(41,151,144),(38,86,158),(7,68,132),(-41,76,116),(-81,86,99),(-104,66,88)],20,18,top,2,16)
    for i,(y,d) in enumerate([(111,133),(151,167),(198,207)]):
        tuft([(-22,117+i*12,167),(-76,123+i*12,155),(-113,139+i*15,174+i*16),
              (-134+i*6,137+i*24,171+i*24),(-156+i*8,y,d+65)],26-i*2,21,top,1+i%2,9)
    tuft([(-60,150,147),(-83,166,174),(-87,183,203),(-83,203,225)],15,10,(-1,0,1),1)
    tuft([(31,161,156),(61,133,161),(93,117,184),(125,126,227),(132,166,274)],20,18,(0,.3,1),0,10)
    tuft([(28,162,166),(66,142,183),(95,145,215),(112,173,250),(116,211,266)],20,16,(0,.3,1),1)
    tuft([(34,158,156),(19,140,139),(-15,130,131),(-55,146,143),(-98,153,151)],29,21,(0,0,1),1)
    # Overlapping arcs from the part across the crown.
    tuft([(34,151,165),(55,111,193),(49,76,191),(21,65,156),(-29,58,129),(-65,46,128),(-76,26,158)],26,23,(0,.9,.25),0,17,8)
    tuft([(32,144,167),(56,101,199),(30,57,212),(-4,48,207),(-39,62,165)],25,23,(0,.9,1),2,10,7)
    # White forelock grows from the offset part.
    def white(path,w,h):
        tuft(path,w,h,(0,.36,1),3,19,7)
    white([(27,158,165),(46,128,168),(39,104,159),(14,96,133),(-31,109,105),(-73,124,92),(-106,129,70),(-121,116,60)],29,23)
    white([(31,157,158),(44,129,154),(33,111,139),(5,114,112),(-35,146,92),(-72,161,81),(-102,166,57),(-117,144,45)],26,20)
    white([(39,148,158),(42,121,144),(22,120,119),(5,139,104),(-9,172,106),(-31,197,101)],16,13)
    white([(3,127,148),(-29,130,117),(-54,151,110),(-76,177,91),(-81,204,93),(-76,228,109)],20,17)
    p.finish()
