"""Raider portrait, measured on the 430 pixel profile. Coordinates are lateral, down, back."""
import numpy as np
from PIL import Image, ImageDraw
from kit import grid_tris, spline, frames
from parts_profile import Profile


def head(F, H):
    scale = H.s * .105 / 111
    p = Profile(F.M, 'goblin_raider', (204,358,.96), (203,160),
                H.place((0,.879,0)), scale, (202,186,60), (57,32,23),
                [[(0,0),(429,429)]]*2)
    p.neck(.039,.038,-.036,.80,.968)
    p.face([
        (103,45,130,130,143,163,200,245),
        (135,71,98,99,110,139,188,264),
        (157,76,91,94,101,128,181,269),
        (171,77,91,93,99,127,179,269),
        (181,77,92,96,106,131,178,267),
        (189,76,95,103,116,141,179,266),
        (202,76,97,105,115,144,179,265),
        (211,76,96,103,115,139,178,263),
        (218,76,92,98,109,132,176,260),
        (224,76,86,95,105,128,173,257),
        (228,75,76,94,103,127,172,253),
        (231,75,70,93,102,126,171,250),
        (235,74,68,91,101,125,170,247),
        (240,73,69,90,100,124,169,244),
        (245,72,74,88,99,123,167,240),
        (250,71,83,86,98,122,164,235),
        (253,70,85,85,97,121,163,230),
        (261,68,82,83,98,123,161,218),
        (265,66,83,84,99,124,159,211),
        (269,64,89,89,100,126,157,203),
        (272,62,88,89,101,126,155,197),
        (276,59,87,88,102,127,152,189),
        (281,54,90,91,104,127,149,177),
        (287,47,93,94,106,126,145,163),
        (298,32,92,93,100,116,134,149),
        (306,23,93,94,98,109,122,139),
        (312,12,97,98,100,105,111,119),
        (314,1,103,103,104,105,106,107)],
        [(275,0),(307,40),(322,68),(344,74),(365,73),(380,69),
         (394,64),(405,70),(423,66),(445,50),(465,26),(474,5)],
        (241,11,6,5),[(204,8),(224,10),(235,13),(244,14),(251,8)],(269,33,1),
        exceptions=[[(120,305),(215,278),(155,326),(120,330)],
                    [(155,330),(209,274),(248,280),(218,305)],
                    [(246,280),(295,293),(291,339),(268,320)]])
    # Clear the painted fringe above the brows under the swept locks.
    for i,tile in enumerate(p.atlas):
        pigment=np.array(tile)
        Y,X=np.mgrid[:375,:384]
        border=np.interp(X,[110,136,152,168,188,208,234,268],[300,312,317,325,325,315,308,305])
        if i==1:
            border+=14*np.exp(-((X-166)/13)**2)
        weight=np.clip((border-Y+6)/12,0,1)[...,None]
        patch=pigment[:375,:384]
        patch[:]=patch*(1-weight)+[191,176,53]*weight
        # Strengthen the highlights of the cheek drop and the tooth.
        drop=pigment[400:421,246:258]
        glint=np.maximum(drop[:,:,2].astype(float)-68,0)
        drop[:]=np.clip(drop+glint[:,:,None]*.95,0,255)
        if i in (0,3):
            tooth=pigment[415:433,215:231]
            tooth[:]=np.clip(tooth.astype(float)*1.22-38,0,255)
        tile.paste(Image.fromarray(pigment))
    # Reserve the original swatch for the gloves.
    for tile in p.atlas:
        ImageDraw.Draw(tile).rectangle((0,0,22,22),(176,165,54))

    # Long hollow ears. The section rolls from upper rim through the
    # bowl and lower lip, returning along the convex rear surface.
    sections = [
        (53,180,214,245,5),(67,193,201,256,10),(79,207,194,261,14),
        (91,222,187,260,15),(104,240,181,254,14),(117,260,177,244,12),
        (132,281,174,229,10),(147,302,173,214,8),(162,324,174,200,6),
        (177,346,178,189,3),(181,353,181,186,1),(182,355,183,184,.2)]
    v = np.array([0,.04,.12,.19,.27,.44,.63,.77,.84,.93,1,.94,.72,.43,.17,.04,0])
    relief = np.array([0,.57,.78,.7,.25,-.28,-.38,.06,.45,.48,0,-.55,-1,-1.15,-.93,-.44,0])
    # Paint the cartilage in section coordinates, tapering the inner pink at both ends.
    y,x=np.mgrid[:244,:480]
    u=(x-10)/460
    t=(y-10)/220
    rim=np.interp(u,[0,.17,.3,.65,.9,1],[.6,.42,.27,.20,.32,.7])
    low=np.interp(u,[0,.17,.3,.55,.88,1],[.45,.72,.82,.89,.86,.4])
    inner=np.clip(np.minimum(t-rim,low-t)*55,0,1)*np.clip((u-.115)*30,0,1)
    shade=np.interp(t,[0,.08,.17,.32,.6,.84,1],[1,1.13,1,.78,.72,.94,.76])
    bowl=np.interp(u,[0,.18,.27,.45,.8,1],[.38,.38,.64,1,1,.8])*np.interp(t,[0,.25,.43,.8,1],[.38,.48,.86,1,.9])
    # Tragus and the shadow inside the opening near the ear root.
    inner*=np.clip(1.4-1.7*np.exp(-((u-.15)/.068)**2-((t-.58)/.125)**2),0,1)
    bowl*=1-.48*np.exp(-((u-.205)/.096)**2-((t-.55)/.17)**2)
    green=shade[...,None]*[209,193,62]
    pink=bowl[...,None]*[251,143,86]
    patch=Image.fromarray(np.uint8(green+(pink-green)*inner[...,None]))
    for tile in p.atlas:
        tile.paste(patch,(400,0))
    for s in (-1,1):
        X,D,A,B,R=np.array(sections).T[:,:,None]
        G=np.stack([s*(X+np.interp(D,[180,193,207,222,260,324,355],[10,21,23,24,24,11,1])+R*relief),A+(B-A)*v,D-.42*R*relief],-1)
        U=np.stack([410+(D-180)/175*460+0*v,10+220*v+0*D],-1)
        G[-1]=G[-1].mean(axis=0)
        U[:,11:-1,0]=405
        p.add('ear',grid_tris(p.world(G),s<0),grid_tris(U,s<0)/1024)

    # Chestnut grain running the length of each curved tuft.
    y,x=np.mgrid[:208,:60]
    a=(x-30)/29
    grain=.89+.21*np.cos(a*3)+.09*np.cos(13*a+.014*y)+.045*np.sin(29*a-.009*y)
    grain*=.76+.26*np.sin(y/66)
    for tile in p.atlas:
        tile.paste(Image.fromarray(np.uint8(grain[...,None]*[65,36,23])),(630,550))
    p.volume('mane',[(109,-58,58,101,248),(140,-85,85,95,283,40),
              (182,-83,83,126,307,64),(222,-80,80,168,308,45),
              (251,-69,69,189,292),(275,-65,65,205,274),(287,-29,29,219,256)],
              mode=(653,693),n=24,tint=.66)

    def tuft(path,w,h,n,tint=1):
        # Bezier centreline with continuous taper around the bend.
        t=np.linspace(0,1,12)[:,None,None]
        q=np.asarray(path,float)[None]
        while q.shape[1]>1:
            q=(1-t)*q[:,:-1]+t*q[:,1:]
        c=p.world(q[:,0])
        _,N,B=frames(c,n)
        angle=np.linspace(0,2*np.pi,9)
        u,v=np.cos(angle),np.sin(angle)
        env=np.interp(t,[0,.23,.44,.62,.8,.94,1],[0,.95,1,.76,.39,.09,0])
        G=c[:,None]+scale*env*(B[:,None]*u[:,None]*w+N[:,None]*v[:,None]*h)
        uv=np.stack([660+27*u+0*t[:,:,0],554+198*t[:,:,0]+0*u],-1)
        p.add('lock',grid_tris(G,True),grid_tris(uv,True)/1024,tint=tint)

    for s in (-1,1):
        for path,w,h in [
            ([(51,111,120),(89,149,161),(106,207,187),(89,231,163),(74,229,135)],22,16),
            ([(65,128,153),(94,160,191),(110,213,218),(92,245,182),(78,249,150)],24,15),
            ([(46,106,131),(60,148,120),(77,182,144),(90,184,174)],17,10)]:
            tuft(np.array(path)*[s,1,1],w,h,(s,0,.3))
        for X,Y,D,w in [(110,287,198,23),(101,305,256,25),(83,312,288,24),
                        (46,294,310,25),(21,315,262,24),(110,278,283,25),
                        (79,266,330,25),(49,245,345,24)]:
            root=min(72,X*.83)
            z=min(272,D-36) if D>210 else 211
            tuft(np.array([(root,164,z),(root,213,z-8),
                  (X*.82,Y-9,D-48 if D>210 else 231),(X*.78,Y+15,D-17 if D>210 else 224),(X,Y,D)])*[s,1,1],
                  w,18,(s*X/100,0,-(1-X/118)),.95)
    tuft([(0,183,267),(0,231,310),(0,294,303),(6,311,260)],26,18,(0,0,-1))
    tuft([(36,120,155),(-7,133,116),(-70,140,68),(-96,173,47),(-89,201,71)],19,13,(0,0,1))
    tuft([(27,118,145),(-25,143,114),(-77,151,85),(-92,191,74),(-79,214,95)],21,14,(-.55,0,1))
    tuft([(36,107,120),(17,132,95),(-7,155,87),(-33,169,97)],17,12,(0,0,1))

    # Sloping rolled cuff and crown. Rings follow the two edges of the fold.
    rings=[
        (113,216,107,293,89),(127,215,94,310,105),(134,216,82,318,113),
        (131,214,76,324,119),(121,207,76,326,121),(99,197,89,327,121),
        (81,185,104,326,121),(74,177,115,322,117),(71,174,124,315,111),
        (75,177,132,308,106),(68,170,135,317,110),(54,156,153,314,107),
        (48,144,175,310,99),(51,139,188,302,93),(43,129,199,304,90),
        (32,113,229,313,81),(34,94,267,311,62),(59,73,289,300,35),
        (69,70,294,295,1)]
    theta=np.linspace(-np.pi,np.pi,45)
    f=(1-np.cos(theta))/2
    A,B,D,E,W=np.array(rings).T[:,:,None]
    cap=np.stack([W*np.sin(theta),A+(B-A)*f+np.sin(theta)**2*(6-17*np.cos(theta))*np.clip((A-70)/50,0,1),D+(E-D)*f],-1)
    # Lift the centre of the brim and sink the edge over the temples.
    cap[:,:,1]+=np.clip((A-65)/53,0,1)*np.maximum(np.cos(theta),0)*(36*np.sin(theta)**2-9)
    cap=spline(cap.reshape(len(cap),-1),np.linspace(0,1,27)).reshape(27,-1,3)
    cap[-1]=cap[-1].mean(axis=0)
    # Continuous stitched seam drawn onto the cuff chart.
    y,_=np.mgrid[:470,:1024]
    shade=np.interp(y,10+np.arange(len(rings))*25,
                    [.54,.68,.82,.94,1,1,1,1,.9,.54,.85,.98,.96,.58,.85,1,1,.95,.9])
    cloth=Image.fromarray(np.uint8(shade[...,None]*[210,128,67]))
    ink=ImageDraw.Draw(cloth)
    ink.line([(751,60),(751,225),(750,314)],(91,44,22),4)
    for i in range(6):
        b=97+i*39
        c=751
        for off,width,color in [(0,8,(77,36,19)),(-1,4,(173,94,47)),(-3,2,(240,168,100))]:
            ink.line((c-9,b+off,c+9,b+off-1),color,width)
    for tile in p.atlas:
        tile.paste(cloth.resize((1024,250)),(0,770))
    uv=np.stack([512+theta*160+0*cap[:,:,0],770+(10+25*np.linspace(0,len(A)-1,27)[:,None]+0*theta)*250/470],-1)
    p.add('cap',grid_tris(p.world(cap),False),grid_tris(uv,False)/1024)
    # Soft end folds over toward the wearer's left.
    tail=[(12,76,188,23,4,14),(22,63,226,61,26,19),(32,61,281,73,42,13),
          (45,68,321,68,45,-5),(55,87,329,61,34,-26),(62,115,340,54,16,-33),
          (67,135,354,47,5,-37),(71,152,365,36,0,-29),(76,174,370,22,0,-17),
          (79,190,373,7,0,-7),(79,193,374,1,0,-1)]
    X,Y,D,W,V,T=np.array(tail).T[:,:,None]
    tail=np.stack([X+W*np.sin(theta),Y-V*np.cos(theta),D-T*np.cos(theta)],-1)
    tail=spline(tail.reshape(len(tail),-1),np.linspace(0,1,21)).reshape(21,-1,3)
    tail[-1]=tail[-1].mean(axis=0)
    tri=grid_tris(p.world(tail))
    p.add('fold',tri,np.broadcast_to([.35,.817],tri.shape[:2]+(2,)))
    p.finish()
