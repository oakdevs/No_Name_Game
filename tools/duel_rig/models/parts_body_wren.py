"""Wren's split skirt and boots. Section coordinates in millimetres."""
import numpy as np
from parts import TAG, v3, unit, facing, at


def coat(F,s):
    # Split behind the teal centre strip, with the rear seam under the cape.
    rows = []
    for y,w,front,rear,rise in [
            (644,64,61,50,0),(615,75,66,59,0),(578,95,74,72,1),
            (544,110,80,81,3),(505,119,86,86,8),(453,127,94,90,24)]:
        a = np.radians(np.linspace(10,180,14))
        x,z = np.abs(np.sin(a)),np.cos(a)
        rows.append(np.stack([s*w*x**.83,y+rise*x*x,
                              np.where(z>0,front,rear)*np.sign(z)*abs(z)**.78],-1))
    G = np.array(rows)*.001
    F.plate("coat","tasset",G,"Ivory",(0,.56,0),.004,
            trim=("Gold","b",.012,.004),side=TAG[s],back=True)
    flap = np.array([[at(G,u,v) for u in np.linspace(.09,.59,8)] for v in (.015,.21,.40,.64)])
    flap += unit(flap*[1,0,1]) * np.array([.001,.005,.007,.007])[:,None,None]
    F.plate("flap","tasset",flap,"Ivory",(0,.56,0),.004,
            trim=("Ivory","blr",.009,.003),side=TAG[s])


def leg(F,s):
    tag = TAG[s]
    # Height, distance from centre, half width, front and back coordinates.
    # The knee leads the shin. The calf peaks well above the ankle.
    def loft(name,region,mat,rows,count=18,power=1,close=False):
        a = np.arange(count)*2*np.pi/count
        x,z = [np.sign(q)*abs(q)**power for q in (np.sin(a),np.cos(a))]
        G = []
        for h,c,w,f,b in rows:
            # The pointed gold bands cross the front of the shin. Fade the
            # dip out below them so the bottom rings follow the anklet.
            y = h + np.zeros_like(x)
            if name.startswith("greave"):
                dip = np.clip((h-160)/80,0,1)
                y -= 27*dip*np.maximum(0,1-np.abs(np.arctan2(x,z))/1.3)
                y += 8*(1-dip)*z
            elif name == "anklet":
                y += 9*z
            G.append(np.stack([s*(c+w*x),y,(f+b+(f-b)*z)/2],-1))
        G = np.array(G)*.001
        if name == "breeches":
            G[8:11,:,1] += .004*np.sin(2*a+.6)
            for j in range(11,len(G)):
                G[j,:,1] += .005*np.sin(2*a+.8*j)
        if region in ("boot","foot"):
            # Turn from the ankle, leaving the shaft centred over the heel.
            dx = s*G[:,:,0]-.100
            dz = G[:,:,2]+.012
            angle = .125*np.clip((.15-G[:,:,1])/.07,0,1)
            G[:,:,0] = s*(.100+dx*np.cos(angle)+dz*np.sin(angle))
            G[:,:,2] = dz*np.cos(angle)-dx*np.sin(angle)-.012

        F.tube(name,region,mat,G,48,side=tag)
        if close:
            for ring,d in [(G[0],1),(G[-1],-1)]:
                P = np.stack([ring,np.roll(ring,1,0),np.broadcast_to(ring.mean(0),ring.shape)],1)
                N = np.broadcast_to(v3(0,d,0),P.shape)
                F.add(name+"_cap",region,mat,facing(P,N),N,side=tag)

    loft("breeches","leg","Ivory",[
        (573,44,32,32,-39),(546,48,39,42,-42),(524,55,42,48,-45),(506,59,46,54,-46),
        (484,62,49,65,-49),(450,66,46,62,-42),(406,72,39,53,-29),
        (380,76,35,48,-24),(365,78,36,49,-28),(352,79,35,46,-29),
        (342,80,34,40,-29),(331,82,39,40,-40),(322,82,36,33,-39),(310,84,35,31,-42),
        (282,86,32,26,-46),(255,88,30,24,-43)])
    loft("greave","shin","Ivory",[
        (318,84,37,38,-53),(289,86,40,38,-59),(262,87,39,36,-60),
        (218,91,35,30,-54),(178,94,31,25,-48),(139,97,30,22,-45),
        (130,99,29,21,-42)])
    loft("greave_rim","shin","Gold",[
        (313,84,31,28,-46),(322,84,38,39,-56),(318,84,42,43,-59),
        (306,85,42,43,-60),(304,85,37,37,-54)])
    loft("greave_band","shin","Gold",[
        (258,88,37,32,-57),(257,88,42,39,-63),(248,89,41,38,-62),(247,89,36,30,-55)])
    loft("anklet","shin","Gold",[
        (138,97,28,20,-42),(136,98,36,28,-51),(118,99,39,33,-54),(115,99,29,22,-42)])
    loft("vamp","boot","Boot",[
        (142,100,25,16,-39),(112,100,32,25,-47),(94,100,34,33,-48),(80,100,41,58,-51),
        (76,100,44,79,-52),(73,100,49,103,-52),(68,100,52,119,-52),
        (62,100,52,128,-52),(49,100,53,133,-51),
        (28,100,52,132,-50)],20,.87)
    loft("welt","foot","Belt",[
        (35,100,54,131,-51),(32,100,55,136,-54),(18,100,55,136,-54)],20,.85,True)
    for name,f,b,w in [("heel",5,-54,42),("tread",136,30,54)]:
        loft(name,"foot","Belt",[(20,100,w,f,b),(3,100,w,f,b),
                                      (0,100,w-2,f-2,b+2)],18,.79,True)
