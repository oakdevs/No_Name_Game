"""Torgal. Survey coordinates are pixels of the 740-wide side portrait."""
import numpy as np
from PIL import Image, ImageDraw
from face_drawn import pick, _shift
from parts_profile import Profile
from parts_dreads import Dreads
from hair_paint import ribbons
from kit import grid_tris


def build_head(F, H):
    scale = H.s * (.00077 / 1.05)
    ratio = 1.2
    origin = H.place((0, .893, 0))
    skin, brown = (201, 104, 58), (74, 34, 26)
    reg = [(0, 0), (740, 430)]
    p = Profile(F.M, 'torgal', (227, 349, ratio), (298, 366), origin,
                scale, skin, brown, (reg, reg))
    # Sections from crest to beard tie. Depth at the ridge, nose root,
    # pupil, outside lash, ear and back of head.
    rows = [
        (115,40,240,240,245,255,320,389),
        (171,87,205,206,216,253,327,440),
        (212,96,198,199,211,244,326,447),
        (248,98,183,186,200,236,328,445),
        (265,99,178,179,189,228,329,444),
        (280,100,173,176,188,230,330,440),
        (287,100,175,181,199,236,330,438),
        (296,100,182,196,211,248,330,436),
        (305,100,175,191,210,249,330,434),
        (312,101,170,187,204,244,330,432),
        (326,102,160,185,203,245,330,426),
        (338,102,151,182,202,244,330,418),
        (344,103,149,181,201,242,330,411),
        (352,104,156,180,200,241,330,402),
        (361,104,168,178,199,239,330,392),
        (366,105,166,175,198,238,330,384),
        (375,106,161,168,200,238,331,375),
        (383,106,165,171,202,238,332,367),
        (387,107,169,174,202,238,332,362),
        (393,108,162,169,201,238,333,354),
        (402,109,167,172,201,238,333,348),
        (414,110,161,170,203,237,332,337),
        (430,98,152,165,200,233,316,320),
        (450,79,145,156,185,222,296,299),
        (468,60,144,150,172,211,272,275),
        (488,40,149,152,163,191,246,249),
        (504,29,157,158,164,181,222,225),
        (517,19,166,166,168,175,193,197),
        (521,2,174,174,175,176,178,179)]
    y,w,r,b,m,o,t,h = np.array(rows,float).T[:,:,None]
    f = np.array([0,.08,.16,.24,.33,.43,.53,.63,.73,.82,.89,.95,.985,1])
    x = w*f
    d = np.where(f < .47, b+(m-b)*(f/.47)**1.4,
                 np.where(f < .82, m+(o-m)*(f-.47)/.35,
                          o+(t-o)*np.maximum(0,(f-.82)/.18)**1.55))
    d += (r-b)*np.exp(-(x/np.interp(y,[280,298,332,344,361,380],[20,9,16,21,14,18]))**2)
    d -= 11*np.exp(-((x-19)/7)**2-((y-350)/8)**2)
    d[:,1:-1] = .64*d[:,1:-1]+.18*(d[:,2:]+d[:,:-2])
    d += 19*np.clip((x-57)/32,0,1)*np.exp(-((y-353)/56)**2)
    d += 10*np.exp(-((x-23)/19)**2-((y-298)/12)**2)
    a = np.arange(1,7)*np.pi/12
    X = np.column_stack((x,w*np.cos(a)))
    D = np.column_stack((d,t+(h-t)*np.sin(a)))
    U = np.column_stack((x,w+85*a))

    def reflect(q, sign=1):
        return np.column_stack((sign*q[:,1:][:,::-1],q))
    G = np.stack((reflect(X,-1),np.broadcast_to(y,reflect(X).shape),reflect(D)),-1)
    G[...,2] -= np.clip((G[...,1]-416)/95,0,1)*21
    uv = np.stack((390+2*np.clip(reflect(U,-1),-180,180),2*(G[...,1]-80)),-1)
    p.add('head',grid_tris(p.world(G),True),grid_tris(uv,True)/1024)
    # Extend the paint past the temple in a single chart. The sawtooth
    # beard edge is part of the same surface as the cheek and jaw.
    v,u = np.mgrid[:920,:780]
    yy,xx = v/2+80,(u-390)/2
    # Spread the outer cheek paint across the turn toward the ear.
    spread = .17*np.clip((yy-302)/20,0,1)*np.clip((394-yy)/32,0,1)
    fx = (xx-np.sign(xx)*np.maximum(abs(xx)-66,0)*spread)/ratio
    fx += np.sign(xx)*3*np.exp(-((abs(xx)-41)/18)**2-((yy-298)/11)**2)
    fy = np.interp(yy,[80,212,298,343,360,384,402,434,520,540],
                   [170,278,349,381,395,421,433,457,524,540])
    ear = p.side.crop((303,270,400,395))
    for i, atlas in enumerate(p.atlas):
        src = p.sheet.crop((384*i,0,384*(i+1),768))
        top = src.crop((0,0,384,285))
        if not i:
            first = top
        dx,dy = _shift(first,top) if i else (0,0)
        rgb = pick(np.array(src,float),fy+dy,227+fx+dx)
        limit = np.interp(fy,[275,310,349,387,445,480,524],[60,72,76,76,80,57,21])
        alpha = np.clip((limit-np.abs(fx))/3,0,1)*np.clip((fy-279)/21,0,1)
        # Remove the painted hook beneath the sculpted temple curl.
        alpha *= np.clip((fy-306)/5,0,1)+np.clip((34-fx)/4,0,1)*(1-np.clip((fy-306)/5,0,1))
        under = np.clip((np.abs(fx)-np.interp(fy,[280,305,345,389,430,530],[52,66,77,73,62,17]))/1.2,0,1)
        base = skin+(np.array(brown)-skin)*under[...,None]
        rgb = base+(rgb-base)*alpha[...,None]
        atlas.paste(Image.fromarray(np.uint8(rgb)))
        atlas.paste(ear,(800,0))
        atlas.paste(skin,(0,0,24,24))

    # Place the ear chart beyond the front portrait in each tile.
    for s in [-1,1]:
        p.volume('ear',[(j,s*c-rad,s*c+rad,near,far) for j,c,rad,near,far in [
            (288,124,5,345,361),(295,125,14,331,372),(308,124,21,320,379),
            (322,122,25,317,381),(338,121,25,317,377),(354,118,22,318,365),
            (369,114,16,320,345),(375,110,7,324,335)]],16,mode='ear')
        part = F.M.parts[-1]
        q = (part['P']-origin)/scale
        depth = p.zero-q[...,2]
        # Wrap the inner fold onto the forward-facing surface of the rim.
        fold = (s*q[...,0]-103)*np.clip((350-depth)/25,0,1)
        ear_u = np.clip(depth-303+fold,16,75)
        part['uv'] = np.stack((800+ear_u,p.sy-q[...,1]-270),-1)/1024
    p.neck(.067,.075,-.018,.906,1.076)
    # Dark interior behind the parted locks, tucked inside their roots.
    p.volume('scalp',[(81,-35,35,295,430),(130,-103,103,238,479),
                      (200,-125,125,223,508),(267,-130,130,295,526),
                      (340,-124,124,373,528),(418,-95,95,414,520),
                      (478,-65,65,454,510)],mode=(900,970))
    # The scalp uses the same brown as the sideburn.
    for atlas in p.atlas:
        atlas.paste(brown,(850,930,950,1010))
    p.finish()
    dark = ('#371913','#56291f','#884738','#401c15')
    mid = ('#422019','#673126','#995343','#4b231b')
    light = ('#482119','#70362b','#a45a43','#50251c')
    ribbons(F.picture('torgal_hair.png'),[dark,mid,light,mid,dark,mid,light,mid],
            dark=.67, shine=.36, at_=(.31,.66))
    K = Dreads(H,center=p.world((0,263,362)))

    def lock(path, radius, strip, **opts):
        q = np.array(path,float)
        # Carry the mane around the existing hood and fleece.
        rear = np.clip((q[:,2]-330)/125,0,1)
        q[:,2] += rear*np.interp(q[:,1],[290,370,450,585,800],[0,32,92,99,90])
        K.body(p.world(q),radius*scale,strip=strip,**opts)

    # Loft the arched forelock with a continuous angular chart.
    y,c,w,b,h,lift = np.array([
        (68,-20,0,255,255,0),(73,-21,42,221,294,0),
        (83,-24,70,195,313,0),(101,-29,93,172,321,0),
        (125,-36,108,159,319,0),(153,-41,112,154,310,12),
        (181,-43,109,156,299,32),(201,-43,99,169,290,40),
        (207,-40,79,201,284,33),(193,-30,45,225,272,12),
        (180,-26,0,249,249,0)],float).T[:,:,None]
    a = np.linspace(-np.pi,np.pi,33)
    G = np.stack((c+w*np.sin(a), y-lift*np.maximum(0,np.cos(a+.12))**3,
                  (b+h)/2-(h-b)/2*np.cos(a)),-1)
    uv = np.stack(np.broadcast_arrays((960+60*a/np.pi)/1024,
                                      np.linspace(.05,.94,len(y))[:,None]),-1)
    p.add('hair',grid_tris(p.world(G),True),grid_tris(uv,True),mat='Hair')
    path = F.picture('torgal_hair.png')
    tex = Image.open(path).convert('RGB')
    paint = tex.crop((896,0,1024,512)).resize((512,2048))
    draw = ImageDraw.Draw(paint)
    for offset in (-29,0,29):
        bolt = [(-7,119),(6,119),(-1,158),(10,162),(-10,244),(-4,189),(-12,192)]
        draw.polygon([(4*(64+offset+x),4*v) for x,v in bolt],fill='#ffa75b')
    tex.paste(paint.resize((128,512),Image.Resampling.LANCZOS),(896,0))
    tex.save(path)
    lock([(6,206,211),(-12,181,190),(-55,184,180),(-87,217,179),(-104,260,205)],
         34,1,normals=(0,.3,1),steps=14,root=.82)
    lock([(7,202,241),(38,164,235),(68,151,249),(93,169,267),(90,201,264),(70,225,246),(43,241,220)],
         38,2,normals=(1,.3,.8),steps=21,belly=.53,point=1.7)
    lock([(-28,185,220),(-93,192,229),(-143,235,331),(-185,311,389),
          (-218,368,379),(-240,414,349),(-253,456,304),(-252,501,252),(-232,552,226)],
         39,1,h=.75,chain='hair0',start=.32,ties=(.29,.62),belly=.62,steps=23,point=2,normals=(0,.35,1))
    lock([(-91,230,341),(-142,316,403),(-179,372,389),(-186,411,339),(-181,452,289),
          (-164,512,239),(-142,576,216)],
         35,0,h=.73,chain='hair0',start=.2,ties=(.71,),band=(.027,1.3),belly=.63,steps=23,point=2)
    lock([(-25,140,288),(-93,99,280),(-153,93,327),(-199,121,328),(-211,168,317)],35,1,steps=16,belly=.49,point=1.5)
    lock([(-67,181,311),(-133,211,322),(-209,228,356),(-239,274,391),(-231,328,406)],39,1)
    lock([(13,176,246),(15,110,260),(-12,74,322),(-47,77,412),(-95,145,485)],
         54,2,steps=15,root=.78)
    lock([(30,163,265),(83,109,313),(99,112,400),(83,153,480),(70,210,528)],48,1)
    lock([(0,168,333),(-2,112,414),(8,132,506),(2,212,583),(-21,323,622),(-20,404,591)],59,0,steps=14)
    # Ridges above the ears, bound temple ropes, and lower mane.
    for s,ch in [(1,'hair1'),(-1,'hair3')]:
        def ridge(path,r,st,**kw):
            lock(np.asarray(path)*[s,1,1],r,st,**kw)
        ridge([(46,172,276),(90,129,353),(104,102,440),(104,115,527),(100,242,563)],
              46,2,normals=(s,.4,0))
        ridge([(68,189,270),(118,193,335),(137,181,427),(154,205,506),(143,261,560)],
              48,1,normals=(s,.3,0))
        ridge([(89,202,280),(131,244,354),(162,282,432),(174,351,496),
               (179,429,532),(166,505,533),(144,562,516)],
              47,1,chain=ch,band=(.033,1.17),ties=(.51,),start=.36,steps=17,belly=.57,point=2.5,normals=(s,0,0))
        ridge([(83,239,370),(122,340,406),(145,416,450),(156,483,486),(136,553,483)],
              47,0,chain=ch,start=.24,normals=(s,0,0))
        ridge([(55,144,383),(90,184,484),(115,222,559),(122,271,597),(111,382,602)],50,0)
        ridge([(79,208,391),(116,265,492),(132,312,566),(143,373,597),(179,465,600)],
              56,1,chain=ch,start=.48)
        ridge([(82,298,432),(103,363,514),(168,430,564),(189,507,578),(165,571,545)],
              58,1,chain=ch,start=.32,point=2.2)
        ridge([(48,310,481),(92,402,513),(132,487,544),(148,558,540),(106,612,497)],
              56,0,chain=ch)
        ridge([(24,127,375),(57,180,499),(70,302,558),(102,399,576),(122,478,577),(99,557,560),(55,618 if s<0 else 635,528)],
              65,1,chain=ch,ties=(.46,) if s==1 else (.55,),start=.35,steps=18,point=2.6,belly=.66)
    lock([(0,127,391),(0,230,522),(-13,362,594),(36,434,588),(4,514,584),
          (-31,578,571),(-12,648,512)],68,1,chain='hair2',ties=(.73,),start=.3,steps=19,point=2.4,belly=.65)
    lock([(5,492,159),(0,526,146),(0,560,134),(0,589,127),(0,615,130)],
         34,1,ties=(.24,),normals=(1,0,0),sides=10,belly=.61,point=1.65,band=(.031,1.18),root=.86)
    K.done(hide=False,ao=.65)
