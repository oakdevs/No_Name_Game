"""Warlord's layered shoulder pelt and split coat."""
from parts_orc import *
from parts_tufts import tufts


def mantle(F):
    keys = [(0,(0,.686,.168),(0,.601,.193)),
            (34,(.096,.710,.132),(.139,.633,.167)),
            (63,(.137,.786,.076),(.236,.685,.104)),
            (88,(.110,.846,.012),(.278,.706,-.003)),
            (116,(.097,.852,-.061),(.251,.702,-.138)),
            (145,(.065,.851,-.100),(.169,.658,-.184)),
            (180,(0,.865,-.107),(0,.626,-.194))]
    keys.extend([(360-a,(-x,y,z),(-u,v,w)) for a,(x,y,z),(u,v,w) in keys[-2::-1]])
    tufts(F,'shawl',keys,((.07,.52,12),(-.12,.48,9)),w=.059,
          bulge=.069,thick=.44,lift=.018,lean=29,longest=(180,1.18,20),
          base=.74,steps=6,point=1.25,hook=.05,jitter=.105,seed=9,region='capelet')


def panels(F,s):
    # Both layers use the same boundary and gradual leg influence.
    a = np.radians(np.r_[10,16,np.linspace(23,109,11)])
    rise = .025*np.sin(a)**2
    seam = .361+rise
    def row(y, fluting=0):
        fold = fluting*.004*np.cos(7*a)
        x = (.195+.155*(.462-y)+fold)*np.sin(a)**.79
        z = (.207+.10*(.45-y)+fold-.008*np.exp(-((a-.26)/.24)**2))*np.sign(np.cos(a))*abs(np.cos(a))**.85
        return np.stack([s*x,y,z],-1)

    def layer(name, grid, mat, trim=None):
        F.plate(name,'robe',grid,mat,(0,.38,0),.006,trim=trim,side=TAG[s])

    top = .456+.025*np.sin(a)**2
    upper = np.array([row(top+t*(seam-top)) for t in np.linspace(0,1,3)])
    layer('hip',upper[:,2:],'Plate',('Gold','lbr',.016,.005))
    layer('inset',upper[:,:3],'Cloth')
    layer('skirt',[row(seam-.092*t,t) for t in np.linspace(0,1,3)],
          'Cloth',('Gold','b',.016,.005))

    # A second panel wraps each thigh inside the outer coat. A high
    # inside corner keeps it out of the gap between the knees.
    b,v=np.meshgrid(np.radians(np.linspace(136,321,10)),[0,.55,1])
    height=.375-v*(.086-.059*np.cos(b)**2)
    radius=.084+.011*v+.002*np.cos(5*b)*v
    lining=np.stack([s*(.101+.009*v+radius*np.sin(b)),height,
                     .002+.008*v+radius*np.cos(b)],-1)
    F.plate('undercoat','tasset',lining,'Cloth',
            (s*.105,.34,0),.005,trim=('Gold','b',.010,.003),side=TAG[s])


def loose_hand(F, wr):
    """Broad palm, fingers bent inwards from the second knuckle."""
    def pad(path,radii,normal=(1,0,0),n=9):
        twist = rot(UP,-24)
        P,N = sweep(wr+(np.array(path) @ twist.T)*.001,round_profile(n),twist @ normal,
                    scale=np.array(radii)*.001,crease=84)
        F.add('loose_hand','hand','Skin',P,N,np.full(P.shape[:2]+(2,),.004),side='l')
    pad([(-2,76,-12),(-1,53,-7),(3,25,-6),(8,3,0),(12,-16,1),(10,-26,2),(7,-32,2)],
        [(44,43),(49,48),(61,54),(67,45),(67,39),(57,32),(42,21)],n=12)
    for i,(z,length,r) in enumerate([(55,102,20),(18,118,21),(-20,111,20),(-53,91,17)]):
        x=22-3*i
        path=[(14,13,z*.71),(32,0,z*.87),(39,-25,z*.95),
              (38,-length*.52,z),(32,-length*.72,z+2),
              (x,-length*.92,z+5),(x-10,-length,z+8),(x-16,-length+1,z+10)]
        pad(path,r*np.array([.74,.88,1.1,.91,1,.85,.64,.23]),(0,0,1))
    pad([(-7,33,29),(-21,19,48),(-31,-2,63),(-32,-23,72),(-31,-42,78),
         (-27,-54,81),(-23,-59,82)], [28,29,26,23,21,16,7],(0,0,1))


def shoulder_locks(F):
    from parts_curls import curl
    # Each row sweeps across the side or down over the sleeve.
    for s in (1,-1):
        for i,(normal,path,w,h) in enumerate([
            ((1,.1,.4),[(224,726,106),(292,727,95),(323,709,37),(324,662,-21)],45,32),
            ((1,.2,-.1),[(206,755,93),(284,758,61),(327,739,-20),(326,665,-110)],48,37),
            ((1,.2,-.6),[(164,782,69),(261,798,4),(304,760,-108),(280,653,-165)],52,38),
            ((1,.3,.1),[(137,810,38),(228,845,-9),(279,810,-99),(287,747,-164)],48,32),
            ((1,.4,0),[(112,807,5),(157,882,-44),(193,868,-105),(191,817,-152)],44,26),
            ((.4,.1,1),[(130,710,105),(213,712,129),(271,699,108),(301,658,44)],48,34),
            ((.4,.3,1),[(126,777,48),(187,793,118),(249,770,97),(298,718,51)],47,30),
            ((.25,.3,-1),[(30,829,-110),(87,839,-188),(159,795,-193),(184,710,-169)],51,31),
            ((.1,.2,-1),[(8,835,-123),(30,825,-198),(83,788,-227),(124,732,-211)],50,29),
            ((0,.1,-1),[(11,788,-165),(9,759,-226),(43,709,-226),(47,636,-211)],54,31),
            ((1,.1,-.3),[(228,691,99),(282,685,101),(315,673,76),(322,645,40)],33,22),
            ((.1,.1,1),[(10,677,164),(49,655,194),(39,626,214),(-14,605,210)],41,25),
            ((.3,.1,1),[(65,711,137),(98,686,182),(102,650,194),(74,609,211)],42,26),
            ((.45,.1,1),[(108,741,101),(154,712,146),(166,676,166),(131,629,180)],44,30),
            ((.5,.2,1),[(128,763,88),(180,751,138),(218,722,145),(203,669,149)],43,25),
        ]):
            p,n,uv,t=curl(np.array(path)*[s*.001,.001,.001],w*.001,h*.001,
                          normals=np.array(normal)*[s,1,1],strip=i%8,steps=7 if i in (7,8,9,4) else 8,sides=5,
                          root=.4,belly=.39,point=1.96)
            F.add('mantle_lock','uarm' if i in (0,10) else 'capelet',
                  'Fur',p,n,uv,ao=.72,side=TAG[s])


def hands(F,s,wr,fa):
    if s>0:
        loose_hand(F,wr)
    else:
        # Roll the fingers around the actual weapon frame. Leave a bore
        # along the whole grip, including where the heel of the hand blends in.
        axis, edge = F.bones['weapon'][1][:,1:].T
        frame = np.stack([np.cross(axis,edge),axis,edge],1)
        wrist = unit((-fa @ frame)*[1,.35,1])*.046

        def field(p):
            q = (p-wr) @ frame
            # Space the fingers along the haft. Round each metacarpal
            # into its knuckle and carry the thumb over the index.
            skin = 1.26*big_fist(q/[1.26,1.46,1.26],wrist,.023/1.26)
            for y,r in ((.058,.021),(.019,.022),(-.020,.021),(-.057,.019)):
                knuckle = bone(q,(-.054,y*.82,.004),(-.048,y,.035),r,r*1.13)
                skin = join(skin,knuckle,.005)
            thumb = chain(q, [(-.029,.034,-.049),(.006,.054,-.057),
                              (.039,.060,-.042),(.058,.047,-.016),(.060,.035,.002)],
                          [.026,.025,.023,.022,.016],.006)
            skin = join(skin,thumb,.004)
            return np.maximum(skin,.0242-np.hypot(q[...,0],q[...,2]))

        P,N = field_mesh(field,wr-.145,wr+.145,.0043,1780)
        F.add('fist','hand','Skin',P,N,np.full(P.shape[:2]+(2,),.004),
              crease(field,P,N,.0065,.75),side='r',ao=.9)
        # Narrow the wrist under the guard without disturbing the grip.
        part = F.M.parts[-1]
        q = part['P'] - wr
        length = -(q@fa)
        radial = q + length[...,None]*fa
        r = np.linalg.norm(radial,axis=-1)
        limit = .058 + .043*smoothstep(.057,.029,length)
        part['P'] -= radial*np.maximum(0,1-limit/np.maximum(.001,r))[...,None]
        part['N'] = corner_normals(part['P'],65)


def cloak(F):
    """Gather the back at the neck and open into five flutes at the hem."""
    u,t=np.meshgrid(np.linspace(-1,1,33),np.linspace(0,1,7))
    a=u*np.radians(62+52*t)
    wave=np.cos(4.5*np.pi*u+.15*np.sin(4*u+2*t))
    f=(.013+.021*t)*wave
    x=(.166+.068*t+.029*np.sin(np.pi*t)-f*.32)*np.sin(a)/np.sin(np.radians(62+52*t))
    z=-.102+(.023*t**4-.028*np.sin(np.pi*t))*u**6-(.083+.021*t)*np.cos(a)-f*(1-.67*u**4)
    y=.777-.641*t+t**3*(.009*(1-wave)-.010*np.cos(a*2))
    grid=np.stack([x,y,z],-1)
    F.cloth_on_chain('cape','Cloth',grid,smoothstep(.0,.34,t),.005,
                     ('Gold','b',.028,.005),tone=.86+.14*wave)
