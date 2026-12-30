"""Armory Reaver, measured on a 430 px profile. Coordinates run left, down, back."""
from pathlib import Path
import numpy as np
from PIL import Image
from kit import grid_tris, corner_normals, sweep, round_profile, spline, frames
from face_drawn import pick
from hair_paint import columns


def head(F, H):
    # Keep the original collar swatches and body skin sample unchanged.
    T1, T2, T3 = ("#7a5b40", "#b8926c", "#d9b890", "#c9a47c"), ("#6e5038", "#ad8762", "#d0ad86", "#bd9770"), ("#80624a", "#c29c76", "#e0c29c", "#d2ae88")
    columns(F.picture("armory_reaver_fur.png"), [T1, T2, T3, T1, T2, T3, T2, T1], contrast=0.20, lines=7)
    refs = Path(__file__).parent / 'drawn'
    front = np.array(Image.open(refs/'front_armory_reaver.png').convert('RGB'),float)
    side = np.array(Image.open(refs/'profile_armory_reaver.png').convert('RGB'),float)
    scale = H.s*.00090
    origin = H.place((0,.946,.027))

    def world(points):
        return origin+(np.asarray(points)-[0,185,225])*[scale,-scale,-scale]

    def mesh(name, q, mat='Skin', uv=None, tint=1., crease=100, region='head'):
        p=world(q)
        F.add(name,region,mat,p,corner_normals(p,crease),uv,tint,ao=.28)

    def clip(v):
        return np.clip(v,0,1)

    def mix(a,b,t):
        return a+(b-a)*t[...,None]

    def rgb(a):
        return Image.fromarray(np.uint8(np.clip(a,0,255)))

    # y, breadth, depths at fixed fractions from ridge to temple, back.
    sections=np.array([
        [111,70,135,135,136,137,140,146,154,167,184,210,289],
        [145,96,111,111,112,113,115,120,131,146,166,207,304],
        [160,98,107,107,108,109,111,115,123,137,162,205,306],
        [168,96,105,106,107,109,111,114,122,139,163,204,306],
        [176,94,106,107,110,114,118,123,130,144,166,205,304],
        [181,94,112,115,119,126,135,146,157,168,177,204,302],
        [185,95,113,118,118,125,134,145,156,167,178,205,302],
        [191,97,107,111,116,123,132,143,154,165,175,204,301],
        [196,99,96,98,113,120,129,140,151,162,174,204,300],
        [201,99,88,90,96,104,119,131,142,156,174,204,299],
        [208,98,85,87,92,99,114,132,145,158,177,205,298],
        [215,94,87,90,97,106,119,132,149,163,181,207,295],
        [221,91,93,103,110,114,120,133,151,170,185,208,293],
        [225,90,101,106,109,112,119,134,155,173,187,208,291],
        [233,91,96,97,100,104,113,132,154,174,188,209,287],
        [244,95,90,91,94,100,110,126,153,173,189,209,282],
        [252,100,87,88,91,96,108,124,151,174,190,210,276],
        [255,102,86,87,90,96,106,124,155,172,189,209,272],
        [257,103,76,77,81,89,100,116,144,166,187,207,269],
        [261,105,67,69,73,81,92,108,131,155,183,206,264],
        [269,110,63,64,68,75,85,101,124,148,178,203,257],
        [277,114,64,65,69,76,86,101,122,145,172,199,251],
        [283,116,66,66,69,75,84,98,119,141,168,194,245],
        [290,117,61,61,64,70,80,95,113,136,162,190,241],
        [302,115,55,55,58,64,74,89,109,132,157,184,234],
        [314,110,53,54,57,63,73,87,105,127,151,176,222],
        [325,101,55,56,59,64,74,87,102,121,144,163,202],
        [336,86,62,63,65,69,77,88,101,115,133,149,181],
        [345,67,73,74,76,79,84,92,101,112,125,137,160],
        [351,43,88,89,91,93,96,100,105,112,120,129,146],
        [354,5,104,104,105,105,106,106,107,108,109,110,114]
    ],float)
    f=np.array([0,.10,.20,.30,.42,.56,.70,.82,.93,1])
    y,w=sections[:,:2].T[:,:,None]
    d=sections[:,2:-1]
    # Carry the jaw under the ear before rounding off into the neck.
    d[:,7:]+=np.interp(y,[216,253,290,314,342,354],[0,4,19,22,9,0])*[.28,.65,1]
    sections[:,-1]+=np.interp(y[:,0],[235,279,305,327,354],[0,0,9,11,0])
    x=w*f
    # The seam falls towards each tusk. Let the mouth turn under the
    # cheeks while the jaw rises towards the ear.
    drop=np.interp(y,[220,235,255,270,290,325,354],[0,.50,1,1,.68,.16,0])
    Y=y+drop*np.interp(f,[0,.2,.4,.55,.7,.82,1],[0,2,9,18,24,19,0])
    # Keep the outer edge of the lower lip in front of the tusk root.
    d[:,5:8]-=np.exp(-((y-263)/7)**2)*[1,1,-6]
    Y[:,6:9]-=np.exp(-((y-255)/24)**2)*[0,8,10]
    a=np.linspace(0,np.pi/2,7)[1:]
    X=np.c_[x,w*np.cos(a)]
    D=np.c_[d,d[:, -1:]+(sections[:,-1:]-d[:,-1:])*np.sin(a)]
    Y=np.c_[Y,y+0*a]
    G=np.stack([X,Y,D],-1)
    # One continuous half-chart. Interpolate both portraits on the same
    # surface so there is no UV seam at the temple or cheek.
    u=np.linspace(32,990,X.shape[1])
    v=44+(y[:,0]-111)*2.78
    UV=np.stack(np.meshgrid(u,v),-1)
    # Keep the skull inside the band at the upper bevel.
    G[0,:,1]+=8
    Q=grid_tris(G,True)
    T=grid_tris(UV,True)/1024
    mesh('head',np.concatenate((Q,Q[:,::-1]*[-1,1,1])),uv=np.concatenate((T,T[:,::-1])))
    V,U=np.mgrid[24:745,:1024]
    row=np.interp(V,v,np.arange(len(v)))
    col=np.interp(U,u,np.arange(len(u)))
    x,y,d=pick(G,row,col).transpose(2,0,1)
    sy=pick(side,y*1024/430,d*1024/430)
    fx=358+x/.64
    fy=242+(y-185)/.64
    fr=pick(front,fy/2,fx/2)
    base=np.array([157,157,46])*(1-.22*clip((y-264)/82))[...,None]
    # Keep painted contours inside the skin. Hide the illustrated teeth,
    # hoop and ear beneath the independently modelled parts.
    edge=np.interp(y,[150,184,203,218,242,268,300,330,355],[79,85,96,91,87,96,108,90,46])
    fr=mix(base,fr,clip((edge-x)/10)*clip((y-155)/9)*clip((348-y)/12))
    sy=mix(base,sy,clip((238-d)/26)*clip((y-158)/8)*clip((349-y)/10))
    weight=clip((col-5.2)/2.5)
    paint=mix(fr,sy,weight)
    # Single continuous socket with a sharply sloped upper lid.
    t=(x-49)/29
    upper=181-6*t
    lower=upper+14*clip(1-t*t)**.65
    eyezone=clip((y-158)/9)*clip((205-y)/8)*clip((x-8)/9)*clip((90-x)/9)
    socket=base*(1.16-.52*np.exp(-((y-upper)/10)**2))[...,None]
    aperture=np.minimum(y-upper,lower-y)
    socket=mix(socket,np.array([53,26,6]),clip((aperture+2)/1.3)*clip((1.09-abs(t))/.1))
    white=np.array([255,236,193])*(.86+.18*clip(aperture/4))[...,None]
    iris=np.hypot((x-44)/8.3,(y-186)/7.6)
    brown=mix(np.array([38,14,4]),np.array([147,71,15]),clip((iris-.4)*4)*clip((1-iris)*5))
    brown=mix(brown,np.array([255,245,199]),clip((2.3-np.hypot(x-46,y-185))/1.2))
    socket=mix(socket,mix(white,brown,clip((1.09-iris)*8)),clip(aperture))
    brow=clip((upper-y+1)/2)*clip((y-upper+12+3*t)/3)*clip((1.27-abs(t))/.23)
    socket=mix(socket,np.array([57,30,8])*(.85+.72*clip((upper-y)/9))[...,None],brow)
    paint=mix(paint,socket,eyezone)
    # Round highlight and a nostril under the projecting bulb.
    nose=clip((y-192)/7)*clip((232-y)/8)*clip((55-x)/10)
    bulb=np.exp(-(x/17)**2-((y-205)/10)**2)
    wing=np.exp(-((x-34)/10)**2-((y-208)/7)**2)
    tone=1.05+.37*bulb+.21*wing-.48*clip((y-210)/10)*clip((232-y)/9)
    nares=np.hypot((x-35)/10,(y-216+.17*(x-35))/4.2)
    paint=mix(paint,mix(base*tone[...,None],np.array([45,26,4]),clip((1.28-nares)*3)),nose)
    # Extend the underside of the chin without the portrait's cast shadow.
    paint=mix(paint,base*.93,clip((y-316)/22))
    paint=mix(paint,base,clip((x-47)/7)*clip((y-203)/11)*clip((238-y)/12)*clip((78-x)/8))
    # A clean muzzle under the ivory, including the dark sockets.
    seam=255+np.interp(x,[0,20,41,56,72,84],[0,2,9,18,24,12])
    gap=y-seam
    socket=clip((x-25)/7)*clip((83-x)/6)*clip((y-209)/17)*clip((3-gap)/4)
    muzzle=base*(1.14-.24*clip((x-30)/42)-.66*clip((gap+25)/23)*clip((x-32)/29))[...,None]
    paint=mix(paint,muzzle,socket)
    paint=mix(paint,np.array([48,29,8]),clip((1.7-np.abs(gap))/1.5)*clip((91-x)/9))
    # Solid lower lip with a light-catching upper edge.
    lip=base*(1.15+.14*np.exp(-((gap-6)/6)**2)-.19*clip((gap-12)/12))[...,None]
    paint=mix(paint,lip,clip((gap-1)/2)*clip((42-gap)/12)*clip((98-x)/12))
    # Roll shadow below the lip and a shallow cleft on the chin.
    shadow=np.exp(-((gap-25)/7)**2)*clip((92-x)/12)
    cleft=np.exp(-(x/2.4)**2-((y-314)/12)**2)
    paint*= (1-.35*shadow-.19*cleft)[...,None]
    # Fade the painted roll through the mental crease.
    paint=mix(paint,base*.94,clip((gap-18)/10)*clip((54-gap)/15)*clip((88-x)/15)*.62)
    # Deep return under the curled outer lip, fading towards the chin.
    curl=np.hypot((d-143)/36,(y-276)/23)
    roll=clip((x-51)/10)*clip((94-x)/7)*clip((y-255)/15)
    paint=mix(paint,base*(1.21-.43*clip((curl-.68)/.45))[...,None],roll*clip((1.44-curl)/.28))
    paint*= (1-.58*clip((y-294+(d-200)*.33)/23)*clip((d-113)/54))[...,None]
    paint=mix(base,paint,clip((10.5-col)/1.4))
    atlas=Image.new('RGB',(4096,1024),(141,146,45))
    for i in range(4):
        cell=paint.copy()
        if i:
            # Close the lids along the inclined lower edge.
            t=(x-48)/31
            lid=190-6*t-3*t*t
            mask=clip((1.15-abs(t))/.22)*clip((y-174+5*t)/6)*clip((200-4*t-y)/5)
            closed=base*(.84+.31*clip((y-lid+9)/8))[...,None]
            closed=mix(closed,np.array([44,28,9]),clip((3.3-abs(y-lid))/1.6))
            if i==1:
                mask*=clip((189-y-4*t)/5)
            cell=mix(cell,closed,mask)
        if i in (1,2):
            h=(15 if i==1 else 17)*clip(1-(x/74)**2)**.62
            mouth=clip((h+gap+1)/2)*clip((2-gap)/2)*clip((73-x)/5)
            inside=np.full_like(base,[54,18,13])
            if i==1:
                # A continuous enamel arc with short uneven notches.
                notch=np.minimum(abs(x-16),np.minimum(abs(x-32),abs(x-45)))
                edge=1.8+3*clip(1-notch/2.7)
                enamel=clip((gap+h-edge)/1.2)*clip((-gap-1.5)/1.4)
                inside=mix(inside,np.array([246,219,167]),enamel)
            else:
                inside=mix(inside,np.array([169,58,43]),clip((gap+6-x*x/330)/3))
                inside=mix(inside,np.array([246,221,174]),clip((4-gap-h)/2)*clip((gap+h-.5)/1.5))
            cell=mix(cell,inside,mouth)
        atlas.paste(rgb(cell),(1024*i,24))
    # Neck follows the original neck weights, with a slope under the jaw.
    a=np.arange(20)*np.pi/10
    neck=[np.stack([r*np.sin(a),0*a+h,z-rz*np.cos(a)],-1)
          for h,r,z,rz in [(206,79,218,77),(270,84,221,79),(325,92,228,86),(400,102,246,92)]]
    q=grid_tris(np.array(neck),True,True)
    mesh('neck',q,uv=np.full((*q.shape[:2],2),.004),region='neck',tint=.40)
    # Ear rim, inset bowl, and solid back. The tip sweeps both out and back.
    rim=np.array([(226,197),(235,184),(249,176),(268,170),(289,167),(305,167),
                  (311,170),(309,180),(301,198),(290,217),(275,234),(257,246),
                  (244,248),(234,241),(229,226)])
    rings=[]
    for k,r in [(0,-9),(.47,-4),(.7,8),(.85,13),(.96,9),(1,2),(.89,-11),(.56,-19),(0,-21)]:
        d,y=([262,208]+(rim-[262,208])*k).T
        rings.append(np.stack([86+.76*(d-231)+r,y,d],-1))
    ear=grid_tris(np.array(rings),False,True)
    yy,xx=np.mgrid[151:263:.5,211:323:.5]
    earpaint=pick(side,yy*1024/430,xx*1024/430)
    earpaint=mix(np.array([140,138,39]),earpaint,clip((earpaint[...,1]-earpaint[...,2]*1.35)/16))
    for i in range(4):
        atlas.paste(rgb(earpaint),(1024*i+40,768))
    atlas.save(F.picture('armory_reaver_face.png'))
    for s in (-1,1):
        q=ear[::,::s]*[s,1,1]
        uv=np.stack([40+2*(q[...,2]-211),768+2*(q[...,1]-151)],-1)/1024
        uv[np.arange(len(q))%120>=75]=.004
        mesh('ear',q,uv=uv)
        H.hoop(H.local(world((s*114,248,259))),15*scale,6.3*scale,axis=(-s*.98,0,1))
        H.tusk(H.local(world([(s*58,288,146),(s*63,272,140),(s*64,249,134),(s*59,218,132)])),18*scale,sides=12,steps=10)
        H.tusk(H.local(world([(s*38,279,111 if s>0 else 98),(s*38,260,109 if s>0 else 90),(s*37,240,115 if s>0 else 86)])),9*scale,sides=8,steps=6,name='tooth')

    # Bevels on both rims, wrapped around the forehead under the crest.
    a=np.arange(36)*np.pi/18
    band=[]
    for h,r in [(110,-16),(109,-4),(111,0),(115,1),(155,1),(160,-1),(162,-6),(161,-18),(110,-16)]:
        band.append(np.stack([(109+r)*np.sin(a),h+10*np.sin(a)**2+3*(1-np.cos(a))**2+max(0,h-118)*.52*np.maximum(0,-np.cos(a))-3*np.cos(a),206-(107+r)*np.cos(a)],-1))
    mesh('band',grid_tris(np.array(band),True,True),'Iron',tint=.64,crease=52)
    for az in (0,-49,49,-98,98):
        a=np.radians(az)
        n=np.array([np.sin(a),0,np.cos(a)])
        c=world([110*n[0],134+10*n[0]**2+3*(1-n[2])**2-3*n[2],206-108*n[2]])
        F.pyramid('band_stud','head','Steel',c,n,18*scale,18*scale,(6 if abs(az)>80 else 11)*scale)

    # Copper strip with long, curved streaks. Follow each lock's frame.
    v,u=np.mgrid[:512,:256]
    v=v/511
    u=(u-128)/128
    m=u+.085*np.sin(6*v)
    light=(.79+.23*np.sin(v*3.14)-.34*u*u+.24*np.exp(-((m+.35)/.18)**2)
           -.14*np.exp(-((m-.26)/.08)**2)+.026*np.sin(m*38+v*7))
    rgb(light[...,None]*[194,64,30]).save(F.picture('armory_reaver_hair.png'))
    core=[]
    a=np.arange(22)*np.pi/11
    for y,r,b,h in [(68,10,211,243),(85,43,187,277),(102,73,148,305),(119,90,131,316),
                    (130,87,140,312),(150,67,229,306)]:
        core.append(np.stack([r*np.sin(a),0*a+y,(h+b-(h-b)*np.cos(a))/2],-1))
    q=grid_tris(np.array(core),True,True)
    mesh('roots',q,'Hair',np.full((*q.shape[:2],2),.45),.55)

    def lock(path,width,thick,tint=1):
        path=[(x*1.22 if x>55 else x,y+max(0,(105-y)*.14),d) for x,y,d in path]
        t=np.linspace(0,1,10)
        c=world(spline(np.array(path,float),t))
        env=np.interp(t,[0,.23,.46,.72,1],[.62,.98,1,.65,.025])
        p,_=sweep(c,round_profile(9),[1,0,0],scale=env[:,None]*[width*scale,thick*scale])
        j=np.linalg.norm(p[...,None,:]-c,axis=-1).argmin(-1)
        b=frames(c,[1,0,0])[2]
        u=((p-c[j])*b[j]).sum(-1)/(width*scale*env[j])
        uv=np.stack([.5+.47*np.clip(u,-1,1),.02+.96*t[j]],-1)
        F.add('lock','head','Hair',p,corner_normals(p,95),uv,tint,ao=.20)

    lock([(-49,127,166),(-59,97,151),(-59,77,145),(-67,46,155)],13,18)
    lock([(-22,130,177),(-32,91,166),(-18,55,179),(9,28,207)],18,24)
    lock([(0,129,179),(4,83,187),(28,47,225),(69,17,283)],22,31)
    lock([(21,132,184),(42,90,207),(64,69,246),(107,66,289)],18,24)
    lock([(5,108,215),(20,78,252),(45,59,289),(104,50,332)],19,28)
    lock([(0,117,244),(20,86,282),(33,81,323),(62,83,354)],17,27)
    lock([(-51,130,175),(-67,104,186),(-74,84,219),(-81,80,246)],19,22,.90)
    lock([(36,126,168),(54,99,178),(75,84,210),(96,86,244)],17,21)
    lock([(-3,128,146),(9,91,158),(31,58,199),(71,43,238)],17,24)
    lock([(42,126,200),(66,104,220),(85,94,245),(104,103,288)],15,19,.87)
    lock([(-55,128,158),(-76,106,164),(-91,97,179),(-100,84,192)],12,15,.85)
    lock([(-46,105,240),(-35,79,273),(9,69,292),(57,65,292)],19,20,.92)
    for s in (-1,1):
        lock([(s*45,130,205),(s*60,97,228),(s*74,78,250),(s*91,71,276)],14,17)
        lock([(s*53,132,219),(s*72,102,267),(s*76,102,323),(s*103,135,372)],21,22)
        lock([(s*54,128,252),(s*69,127,304),(s*70,153,346),(s*68,193,370)],21,22,.91)
        lock([(s*58,127,281),(s*73,147,316),(s*73,185,332),(s*69,240,350)],24,15,.85)
        lock([(s*56,146,284),(s*68,180,310),(s*69,224,320),(s*65,264,330)],24,11,.84)
        lock([(s*64,163,279),(s*66,208,294),(s*65,240,295),(s*65,275,304)],21,9,.77)
    lock([(-34,89,271),(-17,80,310),(18,98,332),(65,123,346)],16,19,.81)
    for i in (-1,0,1):
        lock([(i*29,79,239),(i*34,86,311),(i*35-7,103,338),(i*33-31,144+6*i,326)],22,24,.91)
