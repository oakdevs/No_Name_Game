"""Bram's jacket, pelt and boots. Section dimensions in millimetres."""
import math

import numpy as np

from parts import TAG, D, v3, unit, dome, sweep, round_profile, spline, corner_normals
from parts_quilt import round_arm
from parts_curls import curl


def skirt(F):
    # Share the pull of both legs near the split. Blend into the belt above the seat.
    for s in (1, -1):
        rows = []
        for y, w, front, back, gap, rise in [
                (640,111,129,94,2,0), (615,116,135,99,2,0),
                (572,137,139,111,4,0), (543,151,143,118,7,4),
                (500,163,145,122,12,9), (464,170,147,119,16,15),
                (439,173,137,113,20,21),(427,174,130,111,25,22),
                (421,174,128,109,34,24)]:
            a = np.r_[gap/w, (gap+11)/w, np.linspace((gap+27)/w, np.pi, 20)]
            x, z = np.sin(a), np.cos(a)
            r = (abs(x)**2.35+abs(z)**2.35)**(-1/2.35)
            r += .015*np.sin(8*a+y*.009)*rise/33
            # Ease the front into the fold underneath the belt.
            front = front - np.exp(-(a/.49)**2)*np.interp(y,
                        [427,456,500,543,578,615,640],[5,15,15,8,5,3,1])
            # Roll the corners back into the garment. The outer hem rises
            # over the hip and falls behind the leg.
            roll = np.clip((463-y)/42,0,1)
            front -= 18*roll**2*np.exp(-(a/.35)**2)
            h = y+rise*(x*x-.50*np.maximum(-z,0)**2)
            h += 22*roll*np.exp(-((a-np.pi)/.24)**2)
            h += 8*roll**2*np.exp(-((a-.19)/.14)**2)
            rows.append(np.stack([s*w*x*r,h,z*r*np.where(z>0,front,back)],-1))
        G = np.array(rows)*.001
        start = len(F.M.parts)
        F.plate("coat","leg",G,"Jacket",(0,.53,0),.006,
                trim=("Blue","lb",.018,.005),side=TAG[s],back=True)
        # Both weighting rules give the pelvis full influence from 570
        # to 575 mm. Keep both faces of the shared ring in that interval.
        for part in F.M.parts[start:]:
            h = part["P"][...,1]
            h[abs(h-.572)<.005] = .572
            upper = part["P"][:,:,1].mean(1) > .572
            if not upper.any():continue
            top = dict(part,region="torso")
            for k,val in part.items():
                if isinstance(val,np.ndarray) and val.shape[0]==len(upper):
                    top[k],part[k] = val[upper],val[~upper]
            F.M.parts.append(top)


def sleeve(F,s):
    t = TAG[s]
    sh, el, wr = (F.j(n+t) for n in ("uarm_","farm_","hand_"))
    ua, fa = unit(el-sh), unit(wr-el)
    a = np.arange(20)*np.pi/10
    def ring(c,axis,r,d,tilt=0,fold=0):
        o = unit(np.cross(axis,v3(0,0,1)))*-s
        f = unit(np.cross(o,axis)) * -s
        k = np.cos(a)[:,None]
        return c+.001*(o*k*r + f*np.sin(a)[:,None]*d +
                       axis*(tilt*k + fold*np.sin(2*a[:,None]+c[1]*21)))
    # Convex shoulder and a curved binding above the gathered elbow.
    G = [ring(sh+ua*h*.001,ua,r,d,tilt) for h,r,d,tilt in
         [(-68,12,17,0),(-52,52,58,0),(-25,72,81,0),(12,80,92,0),
          (48,80,94,-6),(76,77,89,-11),(89,75,87,-12),(91,66,78,-12)]]
    for h,r,d,fold in [(79,66,76,3),(104,69,75,4),(128,71,73,6),
                                      (141,66,69,9),(159,74,77,7),(181,76,76,7),
                                      (196,69,70,3),(211,61,62,0),(226,54,54,0)]:
        k = np.clip((h-120)/80,0,1)
        G.append(ring(sh+ua*h*.001 if h<160 else el+fa*(h-161)*.001,
                      unit(ua*(1-k)+fa*k),r,d,0,fold))
    F.tube("sleeve","sleeve","Jacket",G,68,side=t)
    round_arm(F,"sleeve","Quilt",s,around=9,pitch=.063)
    F.tube("binding","sleeve","Blue",[ring(sh+ua*h*.001,ua,r,d,-11)
           for h,r,d in [(71,75,87),(72,80,92),(75,81,93),(87,80,92),(90,78,90),(91,68,78)]],48,side=t)
    def cuff(name,mat,rows):
        F.tube(name,"farm",mat,[ring(el+fa*h*.001,fa,r,r) for h,r in rows],56,side=t)
    cuff("welt","Blue",[(42,60),(42,70),(49,71),(53,66)])
    cuff("bracer","Leather",[(47,61),(47,70),(54,71),(101,61),(121,55),(125,43),(125,28)])
    cuff("roll","Edge",[(47,68),(47,72),(50,75),(58,74),(61,69)])
    cuff("roll","Edge",[(97,60),(98,65),(102,68),(114,66),(117,56)])
    cuff("wrist","Leather",[(108,45),(129,53),(137,48),(153,43),(157,28)])
    _,_,_,out,side = F.forearm_frame(s)
    for angle in (27,117,207,297):
        d = out*math.cos(D(angle))+side*math.sin(D(angle))
        F.add("stud","farm","Gold",*dome(el+fa*.079+d*.064,d,.012,.009,10,3),side=t)


def legs(F,s):
    tag = TAG[s]
    def loft(name,region,mat,rows,n=20,power=1):
        a = np.arange(n)*2*np.pi/n
        x,z = [np.sign(q)*abs(q)**power for q in (np.sin(a),np.cos(a))]
        G = []
        for i,(y,c,w,f,b) in enumerate(rows):
            h = y+0*x
            r = w*x
            if name=="breeches":
                h += min(1,i/4)*np.sin(2*a+.53*i)*6
            if name=="turnover":
                h += 9*np.maximum(z,0)**2*np.clip((250-y)/50,0,1)
            if region in ("foot","boot"):
                r *= 1+.095*z
                if name=="upper" and i in (2,3,4,5):
                    h += 6*np.sin(2*a+.5*i)
            if name=="breeches":
                # The fabric doubles over at the knee and above the boot.
                fold = np.clip((390-y)/35,0,1)
                r += x*(2*np.sin(3*a+i)+fold*3*np.cos(a*2+i*.35))
                h += fold*(9*x*np.cos(i*.42)-5*z)
            G.append(np.stack([s*(c+r),h,(f+b+(f-b)*z)/2],-1))
        G = np.array(G)*.001
        F.tube(name,region,mat,G,68 if name in ('upper','breeches') else 52,side=tag)
        return G

    loft("breeches","leg","Jacket",[
        (499,76,9,13,-9),(482,79,62,69,-69),(461,81,72,91,-76),
        (428,84,77,101,-82),(393,89,82,109,-86),(371,94,81,103,-83),
        (359,97,78,99,-86),(348,99,76,96,-83),(338,101,68,88,-70),
        (329,103,71,87,-76),(319,105,76,89,-89),(310,106,76,85,-91),
        (300,108,70,73,-84),(291,109,76,76,-98),(280,111,81,76,-103),
        (272,112,77,70,-99),(263,113,68,58,-89),(238,115,66,54,-85)],20)
    loft("turnover","shin","Leather",[
        (256,115,61,50,-78),(264,115,71,58,-92),(265,115,84,66,-107),
        (260,115,88,69,-110),(202,119,79,57,-105),(195,120,78,54,-103),
        (194,120,65,43,-87),(199,120,55,36,-80)])
    a = np.radians(np.linspace(31,73,7))
    flap = np.array([np.stack([s*(c+r*np.sin(a)),h+0*a,-21+r*np.cos(a)],-1)
                     for c,r,h in [(115,83,266),(115,93,261),(119,86,202),(120,77,194)]])*.001
    F.plate("tab","shin",flap,"Edge",(s*.117,.23,-.021),.009,side=tag)
    d = v3(s*.766,0,.643)
    F.add("button","shin","Gold",*dome(v3(s*.117,.231,-.021)+d*.089,d,.015,.010,12,3),side=tag)
    boot_start = len(F.M.parts)
    upper = loft("upper","boot","Leather",[
        (235,117,70,43,-92),(191,121,66,46,-94),(156,127,60,41,-93),
        (147,129,60,40,-91),(137,131,66,49,-97),(125,133,62,45,-96),
        (113,134,63,58,-98),(109,134,69,81,-101),(105,134,72,111,-102),
        (97,134,75,136,-103),(84,134,79,154,-104),(65,134,82,164,-104),
        (38,134,83,166,-102),(27,134,80,163,-100)],24,.84)
    # Curved toe seam runs down to the welt.
    # Intersect the actual vamp with a sloped plane so the piping stays seated.
    path = []
    for ring in upper[6:13]:
        val = ring[:,2]-.019-(ring[:,1]-.035)*.86
        for i in range(12):
            if val[i]>=0 and val[i+1]<0:
                path.append(ring[i]+(ring[i+1]-ring[i])*val[i]/(val[i]-val[i+1]))
    path = np.array(path)
    path = np.vstack([path[::-1], [s*.134,.109,.081],
                      path*[-1,1,1]+[s*.268,0,0]])
    F.add("toe_seam","foot","Sole",*sweep(path,round_profile(6)*.0023,
          unit(path-v3(s*.134,.025,.01))),side=tag)
    # The reinforced heel curves down into the sole behind the ankle.
    a = np.linspace(-1.35,1.35,15)
    heel = []
    for y,w,z,rise in [(39,84,-105,0),(57,84,-106,12),(68,81,-104,28)]:
        h = y+rise*(np.cos(a)-.2)
        x = np.sign(a)*abs(np.sin(a))**.84
        heel.append(np.stack([s*(134+w*x*(1-.075*np.cos(a))),h,
                              z+(1-np.cos(a)**.84)*125],-1))
    F.plate("counter","foot",np.array(heel)*.001,"Leather",
            (s*.134,.056,-.004),.005,side=tag)
    loft("welt","foot","Leather",[(41,134,84,167,-104),(39,134,89,173,-109),
        (33,134,90,174,-110),(29,134,87,172,-108)],24,.81)
    loft("sole","foot","Sole",[(34,134,88,173,-109),(30,134,91,175,-111),
        (13,134,91,175,-111),(9,134,88,172,-108),(17,134,0,-14,-14)],24,.81)
    for name,c,w,f,b in [("tread",134,92,173,14),("heel",134,80,-43,-108)]:
        loft(name,"foot","Sole",[(15,c,w,f,b),(3,c,w,f,b),(0,c,w-3,f-3,b+3),
             (0,c,0,(f+b)/2,(f+b)/2)],20,.71)


    # Turn the complete shoe about the ankle, fading into the shaft.
    for part in F.M.parts[boot_start:]:
        p = part["P"]
        # Toe spring and a hollow between the tread and heel block.
        depth = p[...,2]
        spring = .013*np.clip((depth-.086)/.089,0,1)**2
        arch = .014*np.exp(-((depth+.021)/.040)**2)
        if part["name"] in ("heel","tread"):
            arch *= np.clip(p[...,1]/.014,0,1)
        p[...,1] += (arch+spring)*np.clip((.090-p[...,1])/.050,0,1)
        k = np.clip((.212-p[...,1])/.106,0,1)
        t = D(15)*k
        x,z = p[...,0]*s-.134,p[...,2]+.035
        p[...,0] = s*(.134+.012*k+x*np.cos(t)+z*np.sin(t))
        p[...,2] = -.035+z*np.cos(t)-x*np.sin(t)
        part["N"][:] = corner_normals(p,55)


def mantle(F):
    # Paths over the clavicle and scapula. The long tips bend back in under
    # the volume of the pelt. Shorter tufts sweep out along the shoulder.
    keys = np.array([
        [(74,938,69),(72,910,104),(63,873,133),(48,845,143),(35,829,141)],
        [(79,950,56),(100,911,106),(107,865,134),(103,826,142),(92,797,139)],
        [(83,963,28),(129,930,81),(158,882,110),(163,843,112),(156,812,106)],
        [(83,968,-3),(143,942,40),(196,911,64),(220,877,67),(224,842,60)],
        [(82,972,-36),(148,952,-23),(200,925,-24),(231,895,-34),(244,865,-52)],
        [(70,974,-61),(132,943,-83),(187,908,-106),(218,876,-115),(224,835,-109)],
        [(55,974,-72),(108,943,-121),(151,900,-148),(163,848,-155),(155,803,-144)],
        [(34,973,-76),(60,934,-135),(78,884,-167),(83,826,-170),(76,778,-152)],
        [(0,972,-78),(0,930,-138),(0,882,-176),(0,812,-170),(0,761,-143)]],float)*.001
    def at_pelt(u,v):
        if u>8:u=16-u
        path = spline(keys.reshape(9,-1),np.array([u/8]))[0].reshape(5,3)
        return spline(path,np.array([v]))[0]
    # Each lock has a root in the hide, a raised ridge and a free tip.
    # Lay out the chest and shoulder arcs separately so the tips can part.
    fans = [
        ((.3,.35,1), [
        (38,(93,918,80),(104,873,130),(86,840,154),(74,798,145)),
        (30,(104,910,78),(91,875,120),(52,865,149),(20,834,141)),
        (38,(123,930,60),(110,890,115),(124,847,140),(103,790,141)),
        (36,(136,929,42),(156,888,99),(160,849,121),(132,804,125)),
        (35,(147,941,35),(184,906,80),(194,867,98),(180,817,85)),
        (30,(116,924,78),(114,891,132),(89,882,155),(47,856,152)),
        (30,(109,936,64),(107,908,108),(144,885,137),(159,849,128)),
        (29,(127,938,40),(148,920,89),(192,907,98),(214,867,75))]),
        ((1,.46,0), [
        (39,(133,930,28),(198,906,60),(222,875,71),(221,828,70)),
        (40,(144,944,4),(210,917,25),(231,884,11),(239,866,-18)),
        (40,(142,950,-12),(199,929,-27),(226,896,-71),(230,841,-104)),
        (39,(135,953,-43),(194,919,-82),(217,870,-121),(202,802,-100)),
        (35,(106,947,25),(172,926,57),(214,898,51),(233,864,21)),
        (33,(110,961,-8),(170,945,12),(216,924,-28),(248,880,-72)),
        (32,(104,972,-36),(159,950,-65),(198,927,-111),(219,886,-155))]),
        ((.46,.28,-1), [
        (36,(106,925,-91),(148,877,-127),(146,824,-142),(141,790,-108)),
        (32,(58,941,-102),(75,873,-141),(67,814,-147),(54,764,-109)),
        (40,(99,947,-87),(162,911,-134),(184,853,-156),(168,797,-124)),
        (44,(80,942,-101),(132,891,-158),(137,828,-180),(133,778,-154)),
        (44,(47,947,-112),(83,884,-172),(83,815,-183),(86,770,-140)),
        (45,(19,942,-120),(33,884,-173),(29,810,-181),(4,751,-130)),
        (35,(92,966,-73),(149,937,-130),(173,899,-163),(176,861,-202)),
        (40,(60,966,-90),(97,920,-152),(119,878,-181),(96,810,-196)),
        (37,(27,953,-100),(49,912,-161),(70,872,-192),(36,838,-182)),
        (33,(5,957,-96),(10,916,-151),(20,875,-187),(7,838,-194))]),
        ((.38,1,-.15), [
        (30,(76,945,41),(108,950,9),(134,972,-55),(143,995,-115)),
        (33,(85,951,10),(135,966,-31),(172,962,-97),(200,961,-169)),
        (34,(91,959,-24),(147,961,-79),(176,948,-144),(220,923,-170)),
        (30,(51,963,-61),(88,976,-108),(111,974,-144),(171,952,-159)),
        (29,(8,959,-68),(34,977,-111),(73,976,-135),(123,970,-149)),
        (27,(2,959,-80),(15,969,-133),(37,955,-165),(55,923,-168))])]
    locks = []
    for s in (1,-1):
        mirror = np.array([s,1,1])
        G = np.array([[at_pelt(u,v)*mirror*[.965,1,.94] for u in np.linspace(0,8,19)]
                      for v in (0,.23,.44,.62,.74)])
        F.plate("hide","chest",G,"Fur",(0,.83,0),.009,back=False)
        p = F.M.parts[-1]
        p["uv"] = np.full(p["P"].shape[:2]+(2,),(.063,.12))
        for n,fan in fans:
            for i,(width,*path) in enumerate(fan):
                q = np.array(path)*mirror*.001
                if n[1]==1:
                    q[:3,1] += [.002,.009,.004]
                if n[2]==-1:
                    q[:,2] += [0,.002,.006,0]
                q[-1,1] += .005*s*math.sin(i*4)
                locks.append(curl(q,width*.001,width*.00064,
                             normals=np.array(n)*mirror,strip=(3*i+2)%8,
                             steps=8,sides=5,point=1.42,belly=.40,flat=.72))
        for path in [
            [(86,946,23),(134,951,-5),(186,946,-51),(221,914,-97)],
            [(115,932,-5),(164,934,-42),(198,905,-95),(224,849,-124)],
            [(105,924,40),(157,932,47),(201,913,22),(232,875,-29)]]:
            locks.append(curl(np.array(path)*mirror*.001,.035,.022,
                              normals=np.array([1,.85,0])*mirror,strip=2,steps=8))
    F.add("fur","chest","Fur",*[np.concatenate(q) for q in zip(*locks)][:3],ao=.7)


def glove(F):
    # Sections across palm and digits, from wrist to rounded fingertips.
    def leather(rows):
        a = np.arange(12)*np.pi/6
        G = np.array([np.stack([x+w*np.sin(a),y+0*a,z+d*np.cos(a)],-1)
                      for x,y,z,w,d in rows])
        F.tube("open_hand","hand","Glove",G*.001,72,side="l")
    leather([(260,585,-14,30,29),(268,551,-10,41,41),
             (272,525,-13,45,54),(274,507,-17,44,60),
             (278,489,-19,37,58),(277,482,-20,31,54),(277,477,-20,2,44)])
    for i,(z,length) in enumerate([(24,78),(-5,87),(-34,82),(-62,68)]):
        r = [15,15,14,13][i]
        leather([(x+i*3*t,502-length*t,z-4*t+(1.5-i)*t*2,w*r,d*r)
                 for t,x,w,d in [(0,277,2,1.1),(.21,280,2.05,1.07),
                     (.47,282,1.58,.91),(.69,279,1.38,.88),(.85,273,1.26,.87),
                     (.95,269,1,.71),(1,268,.56,.41),(1.015,268,.01,.01)]])
    leather([(258,542,6,20,20),(247,525,19,27,25),(233,508,32,25,22),
             (223,489,42,19,17),(219,472,47,17,15),(218,462,50,16,14),
             (219,456,51,12,10),(220,453,51,1,1)])
