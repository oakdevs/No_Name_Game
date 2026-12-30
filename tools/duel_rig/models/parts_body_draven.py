"""Draven's harness. Coordinates in the mantle study are in millimetres."""
import numpy as np
from parts import TAG, v3, unit, sweep, bar, spline
from parts_props import stand_collar, fist_across


def mantle(F):
    # From the brooch, over the acromion and down to the centre of the hood.
    # Each section gives the neck, rolled ridge and free edge.
    sections = np.array([
        [(0,865,62),(0,856,106),(0,834,121)],
        [(47,876,51),(54,862,101),(54,797,126)],
        [(78,889,24),(99,873,83),(107,781,106)],
        [(84,896,-8),(140,887,51),(161,786,81)],
        [(77,897,-47),(164,884,16),(217,811,51)],
        [(60,894,-68),(171,886,-29),(250,829,-22)],
        [(36,892,-83),(161,881,-73),(225,809,-88)],
        [(18,890,-89),(136,869,-107),(175,773,-119)],
        [(10,890,-92),(95,850,-143),(109,741,-149)],
        [(5,890,-93),(48,838,-156),(55,715,-164)],
        [(0,890,-94),(0,834,-160),(0,701,-170)]
    ])/1000
    half = spline(sections.reshape(-1,9),np.sort(np.r_[np.linspace(0,1,19),8.5/18,9.5/18,10.5/18])).reshape(-1,3,3)
    top, ridge, edge = np.concatenate([half[:0:-1]*[-1,1,1],half]).transpose(1,0,2)
    # Curved cross sections with two valleys behind the shoulders.
    normal = unit(ridge - [0,.77,-.008])
    G=[]
    for v,d in [(0,0),(.13,.010),(.25,.004),(.36,-.007),(.48,.002),
                (.58,.008),(.68,.002),(.76,-.005),(.88,.005),(1,0)]:
        p=(1-v)**2*top+2*v*(1-v)*(2*ridge-.5*(top+edge))+v*v*edge
        G.append(p+normal*d)
    # Darken the turned-under folds. Carry the binding around both shoulder caps.
    from parts import sheet, rim, surface_normals
    G=np.array(G)
    P,N=sheet(G,.007,crease=77,center=(0,.77,0))
    idx=np.linalg.norm(P.reshape(-1,1,3)-G.reshape(1,-1,3),axis=-1).argmin(1)
    tone=np.array([.55,1,.76,.29,.71,1,.69,.41,.91,.78])[idx//G.shape[1]]
    F.add('mantle','chest','Cloak',P,N,col=np.repeat(tone.reshape(*P.shape[:2],1),3,2))
    edge=slice(5,-5)
    nn=surface_normals(G,(0,.77,0))
    F.add('mantle_trim','chest','Gold',*rim(G[-1,edge],unit(G[-2,edge]-G[-1,edge]),
                                            nn[-1,edge],.012,.004,sink=.007))
    stand_collar(F,.842,.927,(.080,.076),(.086,.081),-.021,
                 open_=3,open_top=15,notch=.023,back_up=.004)
    F.disc('clasp','chest','Gold',(0,.844,.123),(0,.28,1),.027,.014,boss='Sapphire')


def body(F):
    F.trunk([(.54,.118,.100,.114),(.59,.109,.099,.105),
             (.63,.096,.102,.088),(.67,.098,.112,.085),
             (.717,.111,.122,.094),(.755,.125,.120,.106),
             (.795,.135,.101,.112),(.835,.115,.072,.099),(.866,.076,.049,.076)])
    F.cuirass(.558,.854,rows=10,count=24)
    def line(a):
        return .689+.042*np.cos(np.radians(a*1.75))
    F.trunk_plate('breast',line,.831,-74,74,off=.006,keel=.007,
                  trim=('Gold','b',.012,.005))
    F.trunk_plate('belly',.628,lambda a:line(a)-.006,-54,54,off=.004,keel=.003,nv=4)
    F.trunk_band('breast_v',lambda a:.762+.049*abs(a)/35,-35,35,'Gold',.012,.005,.010,15)
    a=np.linspace(-49,45,25)
    lift=np.interp(a,[-49,-38,-16,0,27,38,45],[-.003,.004,.006,.011,.009,.004,-.005])
    path,norm=F.T.on(.723+.00212*a,np.radians(a),lift)
    F.add('bandolier','torso','Leather',*sweep(path,bar(.035,.010,.28,1.1),norm,crease=42))
    p,n=F.T.on(np.array([.704]),np.radians([-9]),.018)
    y=unit(v3(.68,.73,0))
    x=unit(np.cross(y,n[0]))
    ring=np.array([p[0]+.019*(x*a+y*b) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))])
    F.add('strap_buckle','torso','Gold',*sweep(ring,bar(.008,.008,.3),n[0],closed=True,crease=38))
    F.belt(.629,w=.044,off=.012,size=(.035,.026))


def arms(F,s):
    F.shoulder_plate('lame',s,[(.052,-.018),(.063,-.042),(.067,-.066)],
                     (-108,113),region='pauldron',center=(.043,-.004,-.006),lean=(.28,.96,0),
                     squash=.97,dip=lambda a:.019*np.cos(np.radians(1.55*a)),nu=17,nv=4,trim=('Gold','lbr',.012,.005),
                     rivets=[(.88,.61,.0065)])
    F.shoulder_plate('pauldron',s,[(.002,.052),(.045,.041),(.073,.013),(.078,-.026)],
                     (-134,134),center=(.024,-.007,-.004),lean=(.34,.94,0),closed=True,
                     dip=lambda a:.019*np.cos(np.radians(1.55*a)),
                     nu=17,trim=('Gold','b',.012,.005))
    F.arm(s,r=(.043,.041,.035,.030),wrinkles=.0035,tris=440,to=.72)
    F.vambrace(s,r=(.054,.048,.038,.041),crest=.039,end=.78,count=18,
               trims=(('Gold',.021,.006),('Gold',.014,.005)))


def greave(F,s):
    tag=TAG[s]
    knee=F.j('shin_'+tag)
    ankle=F.j('foot_'+tag)
    a=np.linspace(-np.pi,np.pi,20,endpoint=False)
    high=.321-.072*np.maximum(0,1-abs(a)/1.45)
    low=.128+.016*np.cos(a+.45*s)+.006*np.cos(2*a)
    G=[]
    for v in np.linspace(0,1,8):
        y=high*(1-v)+low*v
        t=(.318-y)/.202
        r=spline(np.array([.061,.065,.055,.049,.060]),t.clip(0,1))
        c=knee+(ankle-knee)*t[:,None]
        G.append(np.stack([c[:,0]+r*np.sin(a),y,c[:,2]-.009*np.sin(np.pi*t)
                           +(r+.007)*np.cos(a)],1))
    F.tube('greave','shin','Steel',np.array(G),inside=2,side=tag,
           trims=[(0,'Gold',.018,.006),(-1,'Gold',.018,.006)])


def dress(F):
    body(F)
    cloak(F)
    mantle(F)
    F.trousers('Shirt',hip_r=(.110,.064,.096),r=(.057,.062,.050,.036),
               tris=1120,puff=.001,folds=.004)
    for s in (1,-1):
        arms(F,s)
        F.tasset('tasset_low',s,.597,lambda u:.479+.061*np.exp(-u*9)+.031*u**2,
                 24,127,r=(.105,.099),off=.009,flare=.30,nu=10,nv=4,back=True,
                 trim=('Gold','lb',.012,.005))
        F.tasset('tasset',s,.615,lambda u:.526+.051*np.exp(-u*9)+.016*u**2,
                 25,125,r=(.104,.095),off=.017,flare=.30,nu=10,nv=4,back=True,
                 rivets=[(.16,.37,.010),(.20,.79,.010)])
        greave(F,s)
        poleyn(F,s)
        boot(F,s)
    lance_hand(F)
    fist_across(F,1,(-1,0,0),'Glove',1.04,grip=.009)
    F.tabard(.608,.377,point=.044,half=(.042,.054),
             z=([.33,.45,.54,.608],[.192,.188,.164,.119]),
             mat='Cloak',gem=('Gold',.431,.028,.045),nv=8)


def cloak(F):
    # Swing the side folds in near the calf. Turn the last two rows
    # underneath, with the centre hanging below the corners.
    u,v=np.meshgrid(np.r_[-1.,np.linspace(-.944,.944,31),1.],
                    [0,.10,.20,.30,.40,.50,.60,.70,.8,.89,.966,1])
    a=u*1.34
    width=.119+.131*v+.029*v**3
    ripple=np.cos(5*np.pi*u+.41*np.sin(4*u+v*3))
    fall=(1-u*u)**.6
    x=width*np.sin(a)/np.sin(1.34)
    y=.828-.638*v+(.013*(1-u*u)-.035*(1-u*u)**3)*v**3
    side=spline(np.array([.103,.105,.108,.106,.099,.093]),v.ravel()).reshape(v.shape)
    back=.139+.145*v**1.55-.005*v**12
    z=-side-(back-side)*fall-.012*ripple*fall*(.32+.68*v)
    G=np.stack([x,y,z],-1)
    # Bind both faces and the rolled edge with the same triangles as
    # the cloth, so the folds cannot emerge through a separate gold strip.
    from parts import sheet
    P,N=sheet(G,.006,crease=75,center=(0,.45,.10))
    nearest=np.linalg.norm(P.reshape(-1,1,3)-G.reshape(1,-1,3),axis=-1).argmin(1)
    row,col=np.unravel_index(nearest.reshape(P.shape[:2]),v.shape)
    bound=((row==v.shape[0]-1)|(col==0)|(col==v.shape[1]-1)).any(axis=1)
    share=np.clip((.805-P[...,1])/.16,0,1)
    share=share**2*(3-2*share)
    tone=np.repeat((.81+.19*ripple[row,col])[...,None],3,2)
    F.add('cape','cape','Cloak',P[~bound],N[~bound],col=tone[~bound],share=share[~bound])
    F.add('cape_trim','cape','Gold',P[bound],N[bound],share=share[bound])


def boot(F,s):
    from parts import rot, sheet
    F.boot(s,(1.09,1.14,1.0),turn=23,toe=None,shaft=-.008)
    origin=F.j('foot_'+TAG[s])*[1,0,1]
    g=np.linspace(0,np.pi,15)
    cap=[]
    # Width, crown height and reach along the foot, in mm.
    for w,h,z,skew in [(70,105,34,20),(73,102,57,14),(71,96,87,6),
                       (62,86,114,1),(44,70,134,0),(22,51,144,0),(2,35,147,0)]:
        cap.append(np.stack([-w*np.cos(g),32+(h-32)*np.sin(g)**.83,
                             z+skew*np.sin(g)],1))
    G=origin+np.array(cap)/1000@rot((0,1,0),23*s).T
    F.add('toe_cap','foot','Steel',*sheet(G,.005,crease=60,back=False,
          center=origin+[0,.018,.05]),side=TAG[s])


def poleyn(F,s):
    # Sweep the sloping sides of the diamond back around the joint.
    t=TAG[s]
    kn=F.j('shin_'+t)
    a=np.linspace(0,2*np.pi,24,endpoint=False)
    x=np.sin(a)
    y=np.cos(a)
    edge=np.stack([.059*x*(1-.11*abs(y)),.065*y*(1-.22*abs(x)),
                   .069-.035*x*x+.007*y],1)
    rings=[]
    for r in [1,.8,.5,.23,.001]:
        row=r*edge
        row[:,2]+=(1-r)*.087+.009*np.sin(r*np.pi)
        rings.append(row+kn)
    from parts import grid_tris, facing, corner_normals, rim
    G=np.array(rings)
    shell=np.concatenate([kn+(G[:1]-kn)*[.74,.76,.65],G])
    P=facing(grid_tris(shell,wrap_u=True),grid_tris(shell-kn,wrap_u=True))
    F.add('knee_cap','kneecap','Steel',P,corner_normals(P,30),side=t)
    tangent=unit(np.roll(edge,-1,0)-np.roll(edge,1,0))
    n=unit(np.cross(tangent,G[1]-G[0]))
    n=np.where((n*edge).sum(1,keepdims=True)<0,-n,n)
    F.add('knee_cap_trim','kneecap','Gold',*rim(G[0],unit(G[1]-G[0]),n,.013,.006,
                                               closed=True,sink=.009),side=t)


def lance_hand(F):
    """Curl the fingers in the weapon frame and leave a continuous grip channel."""
    from parts import closed_fist, common, field_mesh

    _, hand, arm = F.forearm_frame(-1)[:3]
    frame = F.bones['weapon'][1]
    wrist = .052 * unit((-arm @ frame) * [.6, .45, 1])
    scale = 1.04

    def glove(p):
        q = (p - hand) @ frame
        d, creases = closed_fist(q / scale, wrist, .0145 / scale)
        bore = .0146 - np.hypot(q[..., 0], q[..., 2])
        return common(scale * d, bore, .0018), creases

    P, N = field_mesh(lambda p: glove(p)[0], hand - .086, hand + .086, .0021, 1360)
    tint = 1 - glove(P)[1][..., None] * [.34, .48, .52]
    F.add('fist', 'hand', 'Glove', P, N, col=tint, side='r', ao=.9)
