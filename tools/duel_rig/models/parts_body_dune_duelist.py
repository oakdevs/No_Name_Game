"""Tailoring for the duelist. All patterns are in fighter coordinates."""
from parts import *


def breeches(F, s):
    # Height, centre, transverse and sagittal radii, bias of gathering seam.
    rows = [
        (.50,.082,0,.034,.049,0), (.466,.085,.006,.043,.057,0),
        (.428,.091,.009,.048,.064,0), (.373,.094,.010,.057,.069,0),
        (.339,.096,.009,.069,.078,.003), (.316,.099,.004,.078,.081,.009),
        (.304,.099,.002,.076,.078,.014), (.29,.101,.001,.062,.064,.015),
        (.275,.105,.000,.053,.056,.009), (.254,.108,-.003,.052,.057,0),
        (.235,.110,-.004,.062,.066,-.007), (.226,.111,-.004,.061,.065,-.006),
        (.214,.112,-.003,.049,.055,.001), (.196,.112,-.003,.041,.046,0)]
    a = np.arange(18)*np.pi/9
    G = []
    for y,x,z,w,r,b in rows:
        folds = .004*np.cos(5*a+28*y)+.002*np.sin(8*a-14*y)
        G.append(np.stack([s*(x+(w+folds)*np.sin(a)),
                           y+b*np.sin(a-.83)+.4*b*np.cos(3*a),
                           z+(r+folds)*np.cos(a)],-1))
    F.tube('breeches','leg','Cream',G,side=TAG[s])


def coat(F):
    # The front laps over the side seam. The outer hem tracks the knee,
    # while the two inner points blend across both thighs.
    for s in [1,-1]:
        angle = np.array([5,11,19,28,36,44,52,61,70,79,88,96,106,118,132,148,164,178])
        a = np.radians(angle)
        bottom=np.interp(angle,[5,52,80,106,142,178],[.338,.394,.419,.406,.377,.381])
        rows=[]
        for v in [0,.14,.29,.45,.62,.82,1]:
            y = .659*(1-v)+bottom*v
            x = .099*np.sin(a)
            z = .102*np.cos(a)
            # Shaped hem, with room at the back of each knee.
            hx = [.048,.066,.084,.105,.124,.141,.153,.164,.174,.18,.177,.177,.17,.15,.123,.088,.047,.002]
            hz = [.187,.18,.165,.148,.131,.117,.108,.102,.08,.055,.047,.032,-.021,-.067,-.095,-.11,-.114,-.115]
            rows.append(np.stack([s*(x+(hx-x)*v), y, z+(hz-z)*v+.022*np.maximum(np.cos(a),0)**4*np.sin(np.pi*v)],-1))
        G=np.array(rows)
        front=G[:,:11].copy()
        back=G[:,9:].copy()
        flare=np.array([0,.14,.29,.45,.62,.82,1])[:,None]
        front[:,7:,0]+=s*flare*[.002,.004,.006,.009]
        front[:,7:,1]-=flare*[.001,.003,.005,.009]
        front[:,10,2]-=flare[:,0]*.021
        for cloth,edges in [(back,'b'),(front,'lb')]:
            F.plate('coat','robe',cloth,mat='Cream',center=(s*.083,.5,0),back=True,
                    thick=.005,trim=('Gold',edges,.018,.004),side=TAG[s])
        # Hip guards cut on the same bias as the coat.
        a=np.radians([22,30,40,50,60,70,80,90,101,111,120])
        low=np.interp(np.degrees(a),[22,30,55,85,120],[.618,.579,.562,.54,.558])
        G=[]
        for v in np.linspace(0,1,5):
            y=.64*(1-v)+low*v
            r=.116+(.64-y)*.45
            G.append(np.stack([s*r*np.sin(a),y,(r+.012)*np.cos(a)+v*.019],-1))
        G=np.array(G)
        F.plate('tasset','tasset',G,mat='Leather',center=(0,.56,0),
                trim=('Gold','lbr',.014,.005),side=TAG[s])
        from parts_cloth import diamond
        n=unit(v3(s,.2,.35))
        diamond(F,'tasset_stud','tasset','Gold',G[2,6]+n*.004,n,v3(0,1,0),.015,.021,.012,side=TAG[s])
        # Two overlapping tongues slide away from the opening.
        a=np.radians(np.linspace(-6,23,5))
        G=[]
        for v in np.linspace(0,1,5):
            G.append(np.stack([s*(.088+.024*v)*np.sin(a),.646-v*(.16-.019*np.sin(a)),
                (.087+.038*v+.004*s)*np.cos(a)],-1))
        F.plate('under','tasset',G,mat='Teal',center=(0,.55,0),back=True,
                trim=('Gold','b',.014,.004),side=TAG[s])


def cloak(F):
    # The neckline disappears under the folded scarf. Roll the outside
    # pleats forward, then turn the lower edge back under itself.
    u,v=np.meshgrid(np.linspace(-1,1,33),[0,.12,.24,.34,.44,.54,.65,.76,.87,.95,1])
    t=abs(u)
    width=.131+.088*v**1.45
    x=width*np.sin(u*1.64)
    z=-.117-.118*v+.033*v*(1-v)+(.037+.163*v)*t**2.45
    fold=-np.cos(5*np.pi*t-.38*v)
    z+=.018*fold*(.35+.65*v)*(1-t**4)*(1-.84*v**6)
    x+=.005*fold*u*v-.015*u**15*v**3
    y=.903-.126*(1-t)**1.2*(1-v)**3-v*(.587-.071*np.sin(1.78*t)**3+.012*t**12)
    z+=.033*v**16*(1-t**2)-.019*t**16*v**4
    y+=.005*v**24
    G=np.stack([x,y,z],-1)
    F.cloth_on_chain("cape","Teal",G,smoothstep(-.14,.67,v)*(1-.27*v**3),.005,("Gold","lbr",.019,.005))


def mantle(F):
    # The folds turn down into a shallow V over the breast and a deeper
    # point down the spine. Build the return edges into the same surface.
    a = np.arange(36)*np.pi/18
    c, s = np.cos(a), np.sin(a)
    g=[]
    for w,d,y,drop in [
        (.075,.074,.913,.01),(.094,.094,.958,.028),
        (.125,.108,.966,.043),(.145,.123,.96,.049),
        (.151,.127,.948,.056),(.148,.123,.942,.059),
        (.158,.134,.946,.064),(.17,.144,.94,.068),
        (.172,.144,.93,.075),(.165,.135,.924,.08),
        (.174,.138,.921,.085),(.18,.14,.914,.089),
        (.174,.134,.905,.092),(.15,.11,.901,.095),
        (.109,.084,.904,.075)]:
        dip=drop*(1-np.abs(s)**1.38)+.074*np.minimum(c,0)**4
        g.append(np.stack([1.16*w*s,y-dip+.006*s+.028*np.maximum(c,0)**.5*abs(s),d*c-.004-.031*np.minimum(c,0)**2],-1))
    F.tube('shawl','chest','Teal',g)
    # Cream crossing at right.
    for j in range(2):
        a=np.linspace(-1.64,.14+j*.1,16)
        u=np.linspace(0,1,len(a))
        path=np.stack([(.159+.026*j)*np.sin(a),
                       .962-.019*j-.057*u**3,
                       (.131+.012*j)*np.cos(a)-.003],-1)
        scale=np.interp(u,[0,.21,.8,1],[.003,.019,.017,.001])
        F.add('turnback','chest','Cream',*sweep(path,round_profile(8),unit(path-v3(0,.897,0)),
              scale=np.stack([scale,scale*.79],1)))


def gathered_sleeve(F,s):
    t=TAG[s]
    sh,el,wr=[F.j(key+t) for key in ('uarm_','farm_','hand_')]
    u,f=unit(el-sh),unit(wr-el)
    a=np.arange(16)*np.pi/8
    G=[]
    for d,r,bias in [(-.164,.018,0),(-.135,.033,0),(-.1,.046,0),
                     (-.073,.051,.003),(-.052,.052,.009),(-.038,.061,.011),
                     (-.027,.062,.012),(-.018,.055,.009),(-.012,.053,.006),
                     (-.003,.061,.004),(.008,.061,.002),(.018,.055,0),(.034,.038,0)]:
        centre=el+min(d,0)*u+max(d,0)*f
        k=np.clip((d+.073)/.13,0,1)
        axis=unit(u*(1-k)+k*f)
        cross=unit(np.cross(axis,[0,0,1]))*s
        fore=unit(np.cross(cross,axis))*s
        radius=r+.002*np.sin(4*a+d*31)
        G.append(centre+(np.cos(a)*radius)[:,None]*cross+(np.sin(a)*radius)[:,None]*fore+
                 (bias*np.sin(a+.5))[:,None]*axis)
    F.tube('sleeve','sleeve','Cream',G,side=t)


def shoe(F,s):
    # Round toe and short heel. The ball projects forward of the ankle.
    t=TAG[s]
    an=F.j('foot_'+t)
    start=len(F.M.parts)
    F.boot(s,(.96,1.04,1.),turn=0,toe=None,tris=530,seams=False)
    for part in F.M.parts[start:]:
        p=part['P']
        z=p[...,2]-an[2]
        if part['name']=='boot':
            pinch=np.clip((p[...,1]-.069)/.049,0,1)
            p[...,0]-=.22*pinch*(p[...,0]-an[0])
            p[...,2]-=.26*pinch*z
            p[...,2]+=np.maximum(z-.038,0)*.22+np.maximum(-z-.04,0)*.29
        else:
            p[...,2]+=np.maximum(-z-.03,0)*.38
            p[...,1]*=.84
    # Project the strap onto the uppers along a fan of rays.
    leather=F.M.parts[start]['P'].astype(float)
    n=np.cross(leather[:,1]-leather[:,0],leather[:,2]-leather[:,0])
    strap=[]
    normals=[]
    for a in np.linspace(-1.81,1.81,19):
        origin=an*[1,0,1]+v3(0,.036,.080+.016*np.cos(a))
        direction=v3(np.sin(a),np.cos(a),0)
        distance=((leather[:,0]-origin)*n).sum(1)/(n@direction+1e-15)
        q=origin+distance[:,None]*direction
        hits=np.all([(n*np.cross(leather[:,i]-leather[:,i-1],q-leather[:,i-1])).sum(1)>=0
                     for i in range(3)],axis=0)
        strap.append(origin+(distance[hits].max()+.0006)*direction)
        normals.append(direction)
    F.add('toe_strap','foot','Gold',*sweep(np.array(strap),bar(.013,.007,.28),
          np.array(normals)),side=t)
