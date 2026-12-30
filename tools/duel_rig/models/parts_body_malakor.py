"""Cut and folded garments for Malakor. Profile stations are in millimetres."""
import numpy as np
from parts import TAG, unit, v3, grid_tris, corner_normals, sweep, bar
from parts_bones import wrist_ring, turned_piece
from parts_shroud import on_grid, strokes_on
from parts_finery import open_diamonds

GOWN = "gown:coat"


def skin(F, name, region, mat, grid, tone=1, wrap=False, flip=True, **kw):
    """Oriented strips, with light and shadow painted into the folds."""
    g = np.array(grid)*.001
    p = grid_tris(g, flip, wrap)
    tint = np.ones_like(g)*np.asarray(tone)[...,None]
    F.add(name,region,mat,p,corner_normals(p,72),col=grid_tris(tint,flip,wrap),**kw)


def edge(F,name,reg,mat,line,n,w,h=4,closed=False,**kw):
    F.add(name,reg,mat,*sweep(np.array(line)*.001,bar(w*.001,h*.001,.25),
                              np.array(n),closed=closed,crease=42),**kw)


def mantle(F):
    # Each pleat fans from the clasp and drops to a V behind the spine.
    # Width, front and rear depths, clasp, shoulder and back heights, value.
    folds=[
        (58,48,74,770,792,768,.52),
        (96,79,92,751,809,768,1.1),
        (127,94,99,742,802,747,2.4),
        (137,96,102,738,794,740,1.55),
        (143,91,98,733,781,730,.42),
        (151,98,105,731,779,719,1.45),
        (158,102,109,728,773,708,2.5),
        (162,99,108,725,766,700,1.1),
        (165,94,102,721,754,685,.36),
        (172,98,112,719,751,668,1.15),
        (179,102,119,717,741,651,2.3),
        (181,101,120,715,733,641,1.4),
        (182,95,114,712,721,629,.25),
        (190,96,119,710,706,609,.68),
        (200,99,122,708,689,592,1.13),
        (207,102,123,705,674,573,1.82),
        (213,103,122,702,663,560,1.36),
        (216,103,120,699,655,553,.92)]
    a=np.arange(48)*np.pi/24
    x,z=np.sin(a),np.cos(a)
    r=np.arcsin(z)*2/np.pi
    Q=[]
    for w,f,b,h,t,k,value in folds:
        low=np.clip((770-t)/115,0,1)
        y=t+(h-t)*np.maximum(r,0)**1.255+(k-t)*np.maximum(-r,0)**1.35
        y-=low*17*np.sin(2*a)**2*(z>0)
        depth=np.where(z>0,f,b)*z-10*x*x
        depth+=z*x*x*(30+low*40)
        # Turn the lower edge down onto the shoulder.
        y+=low*(-11*x**6-44*np.minimum(z,0)**2*x**2)
        y-=3*low*np.sin(2*a)**2*(z>0)
        depth+=low*26*np.maximum(-z,0)**4
        # Pinch the folds behind the silver clasp and let the sides fall freely.
        depth-=7*np.maximum(0,z)**26
        y+=5*low*x**2*z
        Q.append(np.stack([w*x,y,depth],1))
    shade=np.array(folds)[:,-1,None]**2.2
    # The short layer sweeps over the sleeve. The upper one falls past it
    # at the spine, with each ridge taking a little more of the drop.
    Q=np.array(Q)
    back=np.maximum(-r,0)
    for i,row in enumerate(Q):
        t=np.clip((i-7)/10,0,1)
        row[:,1]+=t*(23*x*x+92*back+6*z.clip(0)+12*np.sin(2*a)**2)
        # Round the rear shoulder before the fall to the belt.
        row[:,1]+=t*11*np.sin(2*a)**2*(z<0)
        row[:,2]+=t*8*np.sin(2*a)**2*(z<0)
    for i,row in enumerate(Q):
        t=np.clip((i-10)/7,0,1)
        row[:,1]-=t*(5*x*x+70*np.maximum(-z,0)**2+22*np.sin(2*a)**2*(z<0))
        row[:,2]+=t*16*np.maximum(-z,0)*x*x
        row[:,0]+=t*5*x**5
        row[:,2]+=t*5*np.maximum(z,0)*x*x
    skin(F,'mantle','chest','Purple',Q[7:],shade[7:],True)
    outer=Q[:12].copy()
    for i,row in enumerate(outer):
        t=(i/11)**2
        row[:,1]+=t*(10*x*x-93*back**1.4-16*np.sin(2*a)**2*(z<0))
        row[:,2]-=t*(1*np.maximum(-z,0)**2+2*np.sin(2*a)**2*(z<0))
        row[:,0]+=t*6*x
        row[:,1]-=t*9*np.sin(2*a)**2*(z<0)
    skin(F,'mantle','chest','Purple',outer,shade[:12],True)
    skin(F,'fold_return','chest','Dark',[outer[-1],outer[-1]*[.965,1,.94]+[0,5,0]],1,True)
    # The upper fold shows its facing in profile and runs into the back point.
    lip = outer[-1].copy()
    lip[:,2] += 3*z-5*np.maximum(0,z)**18
    lip[:,0] += 3*x
    lip[:,1] += 3*x**2
    edge(F,'fold_facing','chest','Violet',lip,
         unit(np.stack([x,.38+0*x,z],1)),14,5,True,col=1.15)
    hem=Q[-1]
    inner=hem*[.953,1,.92]+[0,5,0]
    skin(F,'turned_hem','chest','Dark',[hem,inner,inner*[.83,1,.86]+[0,40,0]],1,True)
    band=hem*.78+Q[-2]*.22
    edge(F,'binding','chest','Violet',band,
         unit(np.stack([x,.3+x*x*.28,z],1)),16,6,True)


def sleeves(F):
    # Tilt the opening in both planes. The hanging corner is behind the ulna.
    a=np.arange(24)*np.pi/12
    u,v=np.cos(a),np.sin(a)
    for s in (-1,1):
        side=TAG[s]
        G=[]
        for x,y,z,w,d,tilt,sag in [
                (118,744,-12,19,19,4,0),(127,701,-9,30,32,8,0),
                (136,668,-7,33,36,5,2),(148,631,-9,41,45,9,4),
                (169,606,-10,49,51,14,7),(190,581,-9,51,54,21,10),
                (205,555,-7,52,58,29,16),(216,526,-5,54,61,42,25),
                (226,492,-6,55,65,53,38),(226,474,-6,57,68,56,55)]:
            pleat=(.035*np.sin(5*a+y*.012)+.024*np.cos(3*a))*(1 if y<710 else .4)
            G.append(np.stack([s*(x+w*u*(1+pleat)),y+tilt*u+sag*v,
                               z+d*v*(1+pleat)],1))
        # theta runs from outside to front around a downward axis.
        shade=(1.05+.58*np.cos(4*a+.6)+.29*np.cos(7*a))**2
        skin(F,'sleeve','sleeve','Purple',G,shade,True,s<0,side=side)
        cuff=G[-1]
        n=unit(np.stack([s*u,.5*u+.4*v,v],1))
        edge(F,'cuff','farm','Violet',cuff+np.array([0,6,0]),n,21,7,True,side=side)
        skin(F,'lining','farm','Dark',[cuff,cuff-5*n,G[-3]-6*n,G[-5]-17*n,
             G[-5]*[.4,1,.4]+[s*111,12,-6]],1,True,s<0,side=side)
        F.arm(s,"Dark",r=(.025,.024,.026,.025),wrinkles=0,tris=220,to=.90)
        F.M.parts[-1]["name"]="undersleeve"
        el,wr,axis=F.forearm_frame(s)[:3]
        turned_piece(F,"wrist","farm","Bone",[(.024,-.015),(.028,-.006),
                     (.027,.005),(.021,.014),(.012,.018)],wr,axis,16,side=side)
        wrist_ring(F,s,.935,r=.033,w=.017)


def coat(F,chevron):
    # The main panels fall straight over the knee and kick out behind the calf.
    # Rear yoke extends over the belt, underneath the pointed mantle.
    X=np.linspace(-1,1,15)
    yoke=[]
    for y,w,b in [(716,90,99),(658,91,100),(603,85,106),(563,89,111),(538,95,112),(504,104,118)]:
        yoke.append(np.stack([-w*X,y+0*X,-b+35*X**2+3*np.cos(9*X)],1))
    skin(F,'yoke','torso','Purple',yoke,(1-.48*np.cos(X*9))**2)
    for j in (0,-1):
        edge(F,'yoke_edge','torso','Violet',np.array(yoke)[:,j],[0,0,-1],13)
    for s in (-1,1):
        edge(F,'yoke_stripe','torso','Violet',
             [[s*31,640,-102],[s*32,601,-106],[s*33,562,-111],[s*34,535,-113],[s*36,502,-119]],
             [0,0,-1],12)
    for sign in (1,-1):
        # The narrow centre back hangs from the belt between the two moving gores.
        region=GOWN
        X=np.linspace(-1,1,11)
        panel=[]
        for y,w,f,b,point in [(553,46,89,84,0),(507,47,96,96,0),
                (460,49,101,110,0),(406,51,106,122,0),(329,55,110,136,0),
                (267,61,117,148,0),(245,64,121,154,39)]:
            if sign<0:w=40+12*(553-y)/308
            depth=(f if sign==1 else b+23)-7*X**2+1.5*np.cos(X*7)
            panel.append(np.stack([sign*w*X,y-point*(1-abs(X)),sign*depth],1))
        skin(F,'tabard',region,'Purple',panel,1+.27*np.cos(X*7))
        inner=np.array(panel)-[0,0,sign*5]
        skin(F,'tabard_back',region,'Purple',inner,.46,False,False)
        skin(F,'point_turn',region,'Purple',[panel[-1],inner[-1]],.65)
        edge(F,'point',region,'Silver',panel[-1],[0,0,sign],15)
        on=on_grid(np.array(panel)*.001,off=.002)
        if sign==1:
            for y in (.515,.468):chevron(on,y,.041,.030,region)
        for y,w,h in ([(.303,.019,.041)] if sign==1 else [(.263,.015,.037),(.338,.010,.024)]):
            c,n=on(0,y)
            open_diamonds(F,c+n*.003+v3(0,h,0),n,1,w,h,wire=.007,mat="Silver",region=region)
            F.gem("stone",region,"Violet",c+n*.003,n,v3(0,1,0),.007,.015,.004)
    for s in (-1,1):
        # Azimuth stations include repeated ridges either side of the wide side pleat.
        a=np.radians(np.linspace(0,180,33))
        u,v=np.sin(a),np.cos(a)
        G=[]
        for y,w,f,b,amp,drop in [(548,94,88,85,1,0),(501,116,94,99,4,0),
                (450,133,100,114,6,0),(397,150,104,125,9,0),
                (329,171,110,140,12,0),(262,193,119,156,15,.22),
                (218,205,127,168,17,.68),(187,218,133,177,18,1)]:
            fold=.92*amp*(.64*np.cos(10*a+y*.005)+.36*np.cos(6*a-.7))*u
            G.append(np.stack([s*(w*u+fold*u),y+drop*(49*u*u-10*v-30*np.clip((a-1.57)*2.3,0,1)),
                         np.where(v>0,f,b)*v+fold*v],1))
        shade=(1.0+.72*np.cos(10*a+1.4)+.26*np.cos(6*a-.7))**2
        # Dark underdress across the openings.
        under=np.array(G)*[.961,1,.91]
        under[-1,:,1]=184+2*u*u+15*np.maximum(-v,0)*u+13*np.maximum(v,0)**4
        skin(F,'undercoat',GOWN,'Dark',under,shade*.42+.8,False,s>0)

        # Continue both gores all the way to the centre back seam.
        main=np.array(G)[:,5:].copy()
        main[:,11:,0]+=s*np.linspace(1,10,len(G))[:,None]*u[16:]
        main[:,11:,2]-=np.linspace(1,28,len(G))[:,None]*u[16:]
        # Ease the front corners up into the vent as the back foot rolls.
        main[-1,:11,1]=[183,188,197,204,208,211,213,215,216,215,212]
        main[:,0,2]=[91,99,104,109,114,121,126,131]
        main[:,0,0]=s*np.linspace(46,71,len(G))
        main[:,-1,0]=0
        main[-1,11:,1]=np.interp(a[16:]*180/np.pi,[90,110,130,150,180],[207,188,168,164,171])
        main[:,11:,2]+=np.linspace(0,26,len(G))[:,None]*np.sin(2*a[16:])**2
        # Raised ridges frame the rear panel. Keep their seams on the
        # same vertex rows as the skirt, including the hem turn.
        main[:,-6:,0]=s*np.linspace(1,1.55,8)[:,None]*[61,45,34,27,14,0]
        main[:,-6:,2]=np.array([103,121,139,151,166,179,186,191])[:,None]*[-.92,-1,-1.015,-.87,-.87,-.87]
        main[-1,-6:,1]=[166,164,163,163,164,165]
        shade[-6:]=[1.25,2.1,1.2,.6,.6,.6]
        skin(F,'coat',GOWN,'Purple',main,shade[5:],False,s>0)
        n=unit(np.stack([s*u,np.zeros_like(u),v],1))
        edge(F,'back_border',GOWN,'Violet',main[:,-4],[0,0,-1],12)
        side=main[3:,11].copy()
        side[0]=.7*side[0]+.3*side[1]
        edge(F,'tail_edge',GOWN,'Violet',side+[s*3,0,0],n[16],30,6)
        edge(F,'hem',GOWN,'Violet',main[-1]+[0,6,0],n[5:],18,5)
        skin(F,'hem_inside',GOWN,'Purple',[main[-1],main[-1]-n[5:]*6,
             main[-2]-n[5:]*8],.55,False,s>0)
        edge(F,'facing',GOWN,'Silver',main[:,0],[s*.31,0,1],14,6)
        on=on_grid(main[:,:9]*.001,off=.003)
        paths=[[(60,334),(86,300),(80,277),(87,247)],
               [(84,271),(116,238),(91,222)]]
        strokes_on(F,on,[[(s*x*.001,y*.001) for x,y in path] for path in paths],
                   .011,.006,'Silver',GOWN,steps=7)
        for name,start,end,mat,binding,size in [
                ('hip',7,23,'Purple','Violet',.52),
                ('leather',6,23,'Belt','Band',.19)]:
            q=slice(start,end+1)
            p=u[q]
            flap=[]
            for t in np.linspace(0,1,7):
                y=548-(365*size)*t
                if name=='hip':y+=t**3*(100*(1-p)-3)-24*t**2*np.maximum(-v[q],0)
                if name=='leather':y+=t**2*(40*p-30)
                y=y+0*p
                x=np.interp(y,[160,325,450,548],[246,187,146,96])
                z=np.interp(y,[160,325,450,548],[198,156,131,101])
                bump=t*(6*np.cos(a[q]*10+1.5)+3*np.cos(a[q]*6))
                if name=='leather':bump+=6
                else:bump+=9*v[q]**2
                flap.append(np.stack([s*(x+bump)*p,y,(z+bump)*v[q]],1))
            skin(F,name,GOWN,mat,flap,shade[q],False,s>0)
            inner=np.array(flap)*[.974,1,.966]
            skin(F,name+'_return',GOWN,mat,inner,.48,False,s<0)
            skin(F,name+'_turn',GOWN,mat,[flap[-1],inner[-1]],.68,False,s>0)
            edge(F,name+'_edge',GOWN,binding,flap[-1]+[0,4,0],n[q],
                 8 if name=='leather' else 16,5)
            for i in (0,-1):
                edge(F,name+'_edge',GOWN,binding,np.array(flap)[:,i],n[q][i],
                     6 if name=='leather' else 12,4)


def legs(F):
    a=np.arange(24)*np.pi/12
    u,v=np.sin(a),np.cos(a)
    for s in (1,-1):
        side=TAG[s]
        # Trouser leg released into a wide folded cuff.
        pants=[]
        for y,x,z,w,d in [(495,72,0,28,32),(430,85,5,29,33),
                (350,101,9,30,35),(295,108,11,32,37),(250,112,4,35,40),
                (188,116,-6,47,53),(164,118,-10,64,74),
                (158,118,-10,62,72),(161,118,-10,43,47),(129,119,-14,42,44)]:
            f=1+.036*np.cos(5*a+y*.013)
            pants.append(np.stack([s*(x+w*u*f),y+2*u,z+d*v*f],1))
        skin(F,'thigh',GOWN,'Dark',pants[:5],1.5,True,s>0)
        pants[3]*=[1,1,.8]
        skin(F,'knee','leg','Dark',pants[3:5],1.5,True,s>0,side=side)
        skin(F,'pants','leg','Dark',pants[4:],1.45+.44*np.cos(5*a+2),True,s>0,side=side)
        # Last, instep and shaft. The toe flattens as it approaches the welt.
        shoe=[]
        for y,w,f,b,power in [(166,47,36,-63,1),(139,52,38,-68,1),
                (113,50,34,-67,1),(92,51,42,-71,1),(80,53,64,-73,.94),
                (75,54,92,-74,.87),(67,57,111,-75,.81),(53,60,124,-76,.77),
                (37,61,127,-76,.73),(27,61,127,-76,.72)]:
            x=w*np.sign(u)*abs(u)**power*(1+.07*v)
            z=(f+b)/2+(f-b)/2*np.sign(v)*abs(v)**power
            shoe.append(np.stack([s*(121+x),y+0*u,z],1))
        skin(F,'boot','boot','Boot',shoe,np.array([.6,.77,.6,.85,1,1.15,1.4,1.1,.78,.55])[:,None],True,s>0,side=side)
        for y,r,drop in [(142,54,16),(93,58,25)]:
            # Fit the straps around the instep before applying the bevel.
            band=np.stack([s*(121+r*u),y-drop*(1-abs(v))**1.25,
                           -16+(r+2)*v+8*np.maximum(v,0)*(y<100)],1)
            normal=np.stack([s*u,u*0,v],1)
            edge(F,'strap','shin','Band',band,normal,12,5,True,side=side)
            for k in (-1,1):
                rim=band+[0,k*5,0]
                skin(F,'strap_turn','shin','Band',[rim,rim-11*normal],.52,True,
                     s*k>0,side=side)
        sole=[]
        for y,w,f,b in [(35,61,127,-76),(32,66,132,-81),(5,67,133,-82),(0,64,131,-80)]:
            z=(f+b)/2+(f-b)/2*np.sign(v)*abs(v)**.72
            arch=np.maximum(0,1-abs(z+4)/26)*22 if y<6 else 0
            sole.append(np.stack([s*(121+w*np.sign(u)*abs(u)**.72*(1+.07*v)),y+0*u+arch,z],1))
        # Close the tread across the width, following the notch before the heel.
        bottom=sole[-1].copy()
        bottom[:,0]=s*121
        sole.append(bottom)
        edge(F,'welt','foot','Band',sole[1],np.stack([s*u,u*0,v],1),4,2,True,side=side,col=.45)
        skin(F,'sole','foot','Boot',sole,np.array([1.4,1,.64,.5,.36])[:,None],True,s>0,side=side)
