"""Winged sallet and portrait. Measurements in the 750 px side drawing."""
import numpy as np
from kit import grid_tris, sweep, round_profile, unit, spline, sheet, dome, corner_normals
from parts_profile import Profile


def build_head(F, H):
    # Convert the survey to the 430 px chart used by Profile.
    k = 430 / 750
    scale = H.s * .103 * .78 / 176
    identity = [(0, 0), (429, 429)]
    p = Profile(F.M, 'paladin', (193, 407, k*176/122), (417*k, 335*k),
                H.place((0, .879, 0)), scale/k, (255, 190, 136), (44, 29, 25),
                (identity, identity))
    def world(q):
        return p.world(np.asarray(q)*k)

    # Ridge, nasal wing, orbital shelf and jaw return.
    rows = [
        (261,74,242,242,251,277,340,466),
        (335,116,198,198,211,253,345,504),
        (372,116,191,194,226,281,341,510),
        (389,114,189,193,220,278,338,508),
        (399,113,194,209,225,272,335,506),
        (410,112,198,222,228,279,334,503),
        (418,112,198,222,228,279,334,500),
        (427,111,195,219,228,275,331,497),
        (437,110,189,201,214,258,330,493),
        (451,108,180,197,211,253,328,487),
        (465,106,169,194,210,251,326,480),
        (472,105,164,193,209,250,325,475),
        (478,104,163,192,208,249,324,470),
        (484,103,167,191,207,248,323,463),
        (490,102,178,190,206,247,322,455),
        (494,101,188,190,205,246,321,446),
        (501,99,190,190,203,244,319,434),
        (513,96,187,188,202,240,315,412),
        (518,94,191,191,204,240,313,401),
        (522,92,194,194,205,240,310,392),
        (527,90,192,193,205,240,308,382),
        (535,85,196,196,209,240,303,365),
        (545,76,200,200,212,239,296,348),
        (560,62,197,198,207,233,283,323),
        (573,49,197,198,204,224,261,301),
        (584,35,203,204,209,222,245,279),
        (590,23,211,212,215,223,239,261),
        (593,3,221,221,222,223,225,228)]
    p.face(np.array(rows)*k, [(360,0),(371,43),(378,62),(412,66),(430,63),
           (478,63),(490,58),(510,39),(520,28),(528,0)],
           np.array([482,14,8,5])*k, np.array([(390,21),(432,10),(472,11),(489,9),(500,17)])*k,
           np.array([518,31,2])*k, [[(149,351),(193,397),(235,351)]])
    # Keep the frontal landmarks. Narrow the iris along the depth axis
    # by flattening the socket under it and opening the outer corner.
    from PIL import Image
    for i,atlas in enumerate(p.atlas):
        src=np.asarray(atlas)
        y,x=np.mgrid[310:390,112:273]
        u=np.abs(x-192)
        if i>1:
            continue
        # Use the original eyelids, with extra space under the effort arch.
        shift=3*i
        rgb=src[y-shift,x].astype(float)
        inner=346+3*i
        center=np.interp(u,[9,16,47,62],[inner-3,inner,335,341])
        half=np.interp(u,[9,13,45,50,62],[0,5,6,5,0])
        cover=np.clip((u-6)/4,0,1)*np.clip((69-u)/7,0,1)
        seam=np.interp(u,[10,18,30,46,57,65],[359,357,351,347,348,351])+i*6
        fade=cover*np.clip((seam-y)/2,0,1)*np.clip((y-313)/13,0,1)
        skin=np.array([249,181,128])-np.clip((341-y)/22,0,1)[...,None]*[40,40,36]
        ink=(np.clip(half-abs(y-center)+.6,0,1)*(u<=62))[...,None]
        rgb+=fade[...,None]*(skin*(1-ink)+ink*[41,25,21]-rgb)
        mix=np.clip((378-y)/10,0,1)*np.clip((74-u)/6,0,1)
        rgb=src[y,x]+mix[...,None]*(rgb-src[y,x])
        atlas.paste(Image.fromarray(rgb.astype('uint8')),(112,310))
    p.neck(.042,.044,-.018,.837,.984)
    p.paint(lambda r,g,b:(r<86)&(r>g*1.17)&(b<g*1.06),
            lambda r,g,b:(r>104)&(g<r*.85)&(b<g))
    p.ears(np.array([(407,112,5,399,414),(414,120,15,385,425),
                     (430,129,21,375,433),(447,132,23,370,434),(466,129,21,366,426),
                     (487,115,16,366,406),(497,109,10,372,392),(499,106,4,379,387)])*k)
    # Centre of the dark brown strip covers the mass beneath the locks.
    p.volume('hair',np.array([(237,-70,70,255,480),(305,-122,122,178,515),
             (359,-122,122,219,524),(389,-121,121,280,524),
             (420,-115,115,318,518),(460,-109,109,397,513),(496,-94,94,420,504),
             (523,-79,79,431,492)])*k,16,mode=(908,655))
    def lock(path,w,h,n):
        p.lock(np.array(path)*k,w*k,h*k,n,strip=4,steps=8,sides=5)
    lock([(0,303,211),(0,353,175),(0,373,174),(0,393,194)],32,18,(0,0,1))
    for s in (-1,1):
        lock([(32*s,306,206),(40*s,351,168),(13*s,381,153),(5*s,399,163)],14,11,(0,0,1))
        lock([(86*s,313,239),(105*s,365,290),(111*s,405,314),(109*s,435,322)],27,18,(s,0,0))
        lock([(108*s,344,383),(132*s,404,380),(137*s,452,365),(126*s,482,351)],19,15,(s,0,0))
        for x,y,d,end,w in [(103,405,430,550,31),(91,410,479,564,34),
                            (68,403,510,556,35),(41,400,525,527,33),
                            (111,389,473,515,31)]:
            tip = d+ (63 if end==515 else 0 if end==550 else 46)
            lock([(x*s,y,414),(x*s,y+44,d-23),(x*s,end-21,d-4),(s*(x-8),end,tip)],
                 w,22,(s,0,-.42))
    for x in (-49,0,49):
        lock([(x,411,459),(x,478,488),(x,539,477),(x-9,568-abs(x)*.37,503)],37,26,(0,0,-1))
    p.finish()

    def metal(name,mat,mesh):
        P,N = mesh
        col = None
        if mat == 'Gold':
            # Cool reflected light along the upper arcs, amber in the hollows.
            v = np.clip(.48 + .65*N[...,1] + .24*N[...,2],0,1)[...,None]
            col = np.array([.49,.28,.18]) + v*[.62,.94,1.08] + v**6*[.10,.37,1.25]
        elif name=='bevel':
            col=np.ones_like(P)*1.65
        F.add(name,'head',mat,P,N,col=col,ao=.64)

    def plate(name,q,thick,inside,mat='Steel',back=True):
        metal(name,mat,sheet(world(q),thick*scale,center=world(inside),back=back))

    def rail(name,path,normal,w,h,mat='Gold',sides=6):
        metal(name,mat,sweep(world(path),round_profile(sides)*[w*scale,h*scale],normal,crease=75))

    # Bell and flared neck guard.
    a = np.arange(24)*np.pi/12
    bell = np.array([np.stack((w*np.sin(a),y-drop*np.cos(a),c-r*np.cos(a)),1)
                     for w,y,drop,c,r in [(0,149,0,408,0),(55,159,2,402,63),
                     (89,183,6,391,113),(116,226,10,379,155),(133,283,15,374,181),
                     (144,343,24,374,187),(144,391,39,375,180),(133,402,43,379,159)]])
    front = np.maximum(0,np.cos(a))
    bell[:,:,2] += np.array([0,0,9,37,37,40,20,0])[:,None]*front
    bell[:,:,0] *= 1-.18*front
    P = grid_tris(world(bell),True,wrap_u=True)
    metal('bell','Steel',(P,corner_normals(P)))
    a = np.linspace(1.55,np.pi*2-1.55,17)
    guard = np.array([np.stack((w*np.sin(a),y-drop*np.cos(a),382-r*np.cos(a)),1)
                      for w,y,drop,r in [(147,341,42,166),(151,361,68,176),(149,384,62,173),(151,386,84,176)]])
    guard[1,:,1] -= 18*np.sin(np.linspace(0,2*np.pi,17))**2
    plate('guard',guard,10,(0,365,401))
    rail('rear_trim',guard[1,1:-1],unit(np.stack((np.sin(a),0*a,np.cos(a)),1))[1:-1],7,4)
    # Raised central fin and ridge.
    # Each ring spans the fin from the gilded leading ridge to the bell.
    sections=[]
    for y,w,d,e in [(108,0,322,322),(137,25,284,329),(160,26,263,346),
                    (184,20,238,312),(201,17,218,297),(229,12,231,280)]:
        sections.append([(0,y,d),(w,y,d+min(14,e-d)),(w*.55,y,e),(-w*.55,y,e),(-w,y,d+min(14,e-d))])
    fin=world(sections)
    for i in range(5):
        P=grid_tris(fin[:,[i,(i+1)%5]])
        if np.sum(np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0])*(P.mean(1)-world([0,170,283])))<0:
            P=P[:,::-1]
        metal('fin','Gold' if i in (0,4) else 'Steel',(P,corner_normals(P,60)))
    rail('spine',[(0,163,342),(0,151,379),(0,149,416),(0,161,470),(0,190,516),
                  (0,235,545),(0,288,557),(0,340,562),(0,398,558),(0,432,548)],(1,0,0),7,10)

    # Corresponding stations along the lower and upper edges of the visor.
    low = np.array([(0,334,130),(28,334,143),(54,335,159),(80,339,184),(102,346,213),
                    (121,354,246),(137,364,285),(148,376,327),(152,348,390)])
    high = np.array([(0,187,209),(28,200,220),(54,216,234),(80,235,254),(102,255,278),
                     (121,276,305),(137,298,333),(148,321,357),(152,344,390)])
    for s in (-1,1):
        sign = [s,1,1]
        def visor(t,v):
            x,y,d = np.array([np.interp(t,np.arange(9),q) for q in ((1-v)*low+v*high).T])
            return np.array([s*x,y,d])
        plate('visor',[low*sign,high*sign],12,(0,316,352))
        rail('visor_trim',high*sign,(0,1,.45),9,11)
        for t,width,start,end in [(1.12,.36,.18,.85),(2.99,.39,.18,.84),
                                  (4.81,.38,.19,.81),(6.32,.24,.22,.74)]:
            # Raised bevel around the dark floor, with a steep inner return.
            rim=[]
            for extra,height in [(.16,-2),(.055,7),(0,4)]:
                a,b=start-extra*.22,end+extra*.22
                rim.append([visor(t+u*(width+extra),v)+np.array([s,0,-1])*height
                            for u,v in [(-.68,a),(.68,a),(1,a+.035),(1,b-.04),
                                        (.68,b),(-.68,b),(-1,b-.04),(-1,a+.035)]])
            P=grid_tris(world(rim),wrap_u=True)
            if np.cross(P[0,1]-P[0,0],P[0,2]-P[0,0]) @ [s,0,1] < 0:
                P=P[:,::-1]
            metal('bevel','Steel',(P,corner_normals(P,48)))
            slot=[]
            for v,f in [(start,.68),(start+.035,1),(end-.04,1),(end,.68)]:
                slot.append([visor(t+u*width*f,v)+[s*4,0,-4] for u in (-1,0,1)])
            P = grid_tris(world(slot))
            if np.cross(P[0,1]-P[0,0],P[0,2]-P[0,0]) @ [s,0,1] < 0:
                P = P[:,::-1]
            metal('slot','Slot',(P,corner_normals(P)))
        cheek = np.array([[(119,323,307),(145,322,359),(153,343,413)],
                          [(117,379,320),(141,366,356),(151,383,409)],
                          [(113,424,320),(129,413,336),(144,397,366)],
                          [(107,446,311),(120,436,329),(135,421,352)],
                          [(99,468,290),(112,455,319),(126,450,349)],
                          [(95,560,290),(107,545,319),(119,530,349)]])
        plate('cheek',cheek*sign,12,(0,410,338))
        rail('cheek_edge',cheek[1:,0]*sign,(s,0,0),5,5,'Steel')
        n = unit(np.array([s,0,.21]))
        o = world([s*163,351,393])
        metal('boss','Gold',dome(o,n,27*scale,22*scale,12,3))
        a = np.arange(12)[:,None]*np.pi/6
        ring = o+scale*34*(np.cos(a)*np.cross(n,[0,1,0])+np.sin(a)*[0,1,0])
        metal('boss_ring','Gold',sweep(ring,round_profile(6)*scale*6,n,closed=True,crease=80))
        # Each plume has its own camber, from hinge to swept point.
        for path,w in [
            ([(162,342,398),(166,304,438),(168,232,451),(186,164,522),(219,111,582),(216,19,603)],22),
            ([(142,312,432),(153,252,489),(180,212,554),(212,155,594),(224,76,617),(216,19,603)],39),
            ([(144,323,424),(163,267,488),(208,229,582),(244,182,625),(253,123,649)],36),
            ([(146,330,421),(174,290,501),(222,281,578),(247,272,622),(254,228,647)],32),
            ([(147,344,421),(175,329,489),(206,332,538),(224,334,583),(231,312,611)],26),
            ([(147,347,413),(170,353,455),(188,366,499),(201,365,548)],20)]:
            t=np.linspace(0,1,14 if w==22 else 12)
            path=spline(np.array(path)*sign,t)
            path[:,1]+=t**2*{22:26,39:26,36:6,32:-9,26:-10,20:-6}[w]
            path[:,0]+=s*t**2*{22:-5,39:-5,36:10,32:7,26:4,20:3}[w]
            env=np.interp(t,[0,.22,.49,.72,.9,1],[.36,.84,1,.78,.30,.005])
            metal('wing','Gold',sweep(world(path),round_profile(6),[s,0,.42],
                  scale=env[:,None]*scale*[w,w*.48],crease=80))
