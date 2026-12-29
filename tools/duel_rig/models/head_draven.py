"""Draven's portrait, in pixels of the 560-square left-facing study."""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from parts_profile import Profile, HERE, pick
from kit import grid_tris, spline, sweep, round_profile


def build_head(F, H):
    F.M.materials.pop('Hair', None)
    knots = [(0, 0), (560, 430)]
    p = Profile(F.M, 'draven', (210, 402, 1.04), (280, 295),
                np.array(H.place((0, .879, 0))) + [0,.030,0], H.s*.103/158,
                (244, 167, 113), (65, 32, 20), (knots, knots))
    p.neck(.047, .047, -.020, .823, 1.003)
    p.face([
        (111,46,205,205,213,241,293,370),
        (152,87,178,178,187,221,289,398),
        (179,98,169,169,177,211,283,409),
        (205,102,157,157,168,205,277,416),
        (231,102,150,150,161,196,275,414),
        (248,101,145,145,155,192,275,409),
        (258,100,144,145,156,194,274,406),
        (266,99,147,154,170,207,274,405),
        (273,98,152,166,185,222,275,405),
        (280,98,152,168,188,224,276,404),
        (290,98,146,166,184,218,277,400),
        (301,98,138,162,178,209,278,396),
        (313,96,130,160,176,208,280,390),
        (324,94,121,158,176,209,282,382),
        (331,92,118,156,176,210,283,373),
        (337,91,120,154,176,211,284,367),
        (343,90,130,150,175,213,285,358),
        (347,89,141,148,175,214,285,351),
        (353,88,135,141,174,216,285,342),
        (361,86,134,140,174,218,284,326),
        (367,85,139,143,175,219,283,313),
        (370,85,147,148,178,220,283,308),
        (376,84,144,146,177,221,282,302),
        (382,83,145,149,178,224,280,296),
        (389,81,152,154,180,226,276,290),
        (396,75,150,153,180,225,266,282),
        (405,64,147,151,174,218,246,259),
        (417,50,148,151,169,203,218,229),
        (429,35,154,156,165,184,191,201),
        (437,19,162,163,168,176,181,187),
        (440,4,169,169,170,172,174,177)],
        [(294,0),(306,39),(330,59),(365,79),(383,87),(405,88),
         (424,85),(450,80),(475,78),(496,76),(510,68),(535,44),(559,22)],
        (336,17,8,9), [(240,17),(279,10),(315,13),(332,16),(346,11),(354,30)],
        (370,33,2), exceptions=[[(251,313),(284,312),(278,347),(247,355),(267,334)]])
    # Flatten the iris station and carry the outer lid around the orbit.
    face = F.M.parts[-1]['P']
    x,y,d = ((face-p.origin)/[p.scale,-p.scale,-p.scale]+[0,280,p.zero]).transpose(2,0,1)
    depth = np.interp(abs(x),[0,8,16,24,32,42,53,64,74,82,90],
                      [152,162,175,179,181,183,186,196,211,226,245])
    weight = np.interp(y,[258,266,273,280,290,301],[0,.43,.94,1,.9,0])
    weight *= np.clip((92-abs(x))/12,0,1)*np.clip((265-d)/20,0,1)
    face[...,2] -= p.scale*weight*(depth-d)
    # Fit raised lips to the fixed nose and ease the effort brow over the socket.
    yy,xx = np.mgrid[295:494,108:277]
    for i,tile in enumerate(p.atlas):
        src = np.asarray(tile,float)
        shift = np.zeros_like(yy,float)
        if i in (1,2):
            shift -= (11 if i==1 else 19)*np.interp(yy,[376,413,429,459],[0,1,1,0])*np.clip((81-abs(xx-192))/35,0,1)
        paint = pick(src,yy+shift,xx)
        if i==1:
            # A single sloping arch above the narrowed eyelid.
            inward = np.clip((64-abs(xx-192))/52,0,1)
            arch = pick(np.asarray(p.atlas[0],float),yy-7*inward,xx)
            fade = np.interp(yy,[306,318,353,359],[0,1,1,0])
            paint += (arch-paint)*fade[...,None]
        if i in (1,2):
            nose = np.interp(yy,[380,394,421,426],[0,1,1,0])*np.clip((34-abs(xx-192))/12,0,1)
            paint += (np.asarray(p.atlas[0])[yy,xx]-paint)*nose[...,None]
        tile.paste(Image.fromarray(np.uint8(paint)),(108,295))
    # Isolate the brown curls. Fill occluded regions with low-frequency
    # pigment, leaving the silver streaks for their own sweeps.
    def brown(r,g,b):
        return (r>g*1.17) & (g<107) & (r<184) & (b<g*1.12)
    p.paint(brown)
    back = Image.open(HERE/'drawn/back_draven.png').convert('RGB').resize((520,480))
    def reserve(img, polygon=None):
        a = np.asarray(img,float)
        mask = Image.new('L',img.size)
        if polygon:
            ImageDraw.Draw(mask).polygon(polygon,255)
        else:
            mask = Image.fromarray(brown(*a.transpose(2,0,1)).astype('uint8')*255)
        base = Image.new('RGB',img.size,p.hair)
        base.paste(img,mask=mask.filter(ImageFilter.GaussianBlur(.8)))
        return base
    front = p.sheet.crop((0,0,384,768))
    front_hair = reserve(front)
    back_hair = reserve(back)
    side = reserve(p.side,[(244,220),(256,225),(248,204),(261,210),(252,182),
                          (283,204),(328,226),(374,232),(365,239),(415,262),
                          (423,280),(433,303),(427,327),(406,297),(373,288),
                          (311,280),(285,346),(260,340),(263,321),(241,325),
                          (261,308),(270,280)])
    ear = p.side.crop((180,240,400,440))
    for tile in p.atlas:
        tile.paste(ear,(400,545))
        tile.paste(front_hair.crop((0,140,384,390)).resize((384,200)))
        tile.paste(back_hair.resize((375,204)),(0,558))
        tile.paste(side.crop((232,176,442,354)),(777,553))
    p.ears([(268,99,7,310,334),(279,105,15,295,350),(293,106,20,288,356),
            (309,105,19,287,357),(329,102,16,287,346),(348,97,13,290,325),
            (357,94,8,296,312)],12)
    # Ear chart begins at row 240 of the study.
    for part in F.M.parts[-2:]:
        part['uv'][...,1] -= 140/1024

    def hair_world(points):
        # Draw the ends inwards to clear the inside lip of the high collar.
        q = p.world(points)
        k = np.clip((.958-q[...,1])/.042,0,1)
        q[...,0] *= 1-.23*k
        q[...,2] += .014*k
        q[...,1] += .009*k
        return q

    # The lower rim drops from the parting to behind the ear and
    # turns in under the occiput. One continuous chart around the skull.
    angle = np.linspace(-np.pi,np.pi,33)
    c = np.cos(angle)
    rings = []
    for y,w,near,far,drop in [
            (80,0,260,260,0),(86,65,208,321,0),(109,110,165,403,0),
            (137,123,164,436,0),(161,137,153,451,5),
            (174,144,160,460,31),(179,147,188,466,67),
            (177,146,196,459,107),(174,137,212,441,152),
            (172,122,231,412,196),(169,101,254,389,230),
            (166,85,276,377,259),(166,65,289,363,270),
            (179,0,320,320,0)]:
        rings.append(np.stack((w*np.sin(angle), y+drop*np.interp(c,[-1,-.45,0,.45,.75,1],[1,.86,.51,.18,.03,0]),
                               (near+far)/2-(far-near)*c/2),-1))
    rings = np.array(rings)
    uv = np.stack(np.meshgrid(512+angle*161,np.linspace(771,1020,len(rings))),-1)
    p.add('crown',grid_tris(hair_world(rings),True),grid_tris(uv,True)/1024)
    Y,X = np.mgrid[768:1024,:1024]
    a = (X-512)/161
    x,y,d = pick(rings,(Y-771)*(len(rings)-1)/249,(a/np.pi+1)*16).transpose(2,0,1)
    hair = pick(p.clean,y,d)
    for img,iy,ix,direction in [(front_hair,402+(y-280)/1.04,210+x/1.04,1),
                                (back_hair,y*.94,251-x,-1)]:
        blend = np.clip((direction*np.cos(a)-.32)/.44,0,1)
        hair += (pick(np.asarray(img,float),iy,ix)-hair)*blend[...,None]
    for tile in p.atlas:
        tile.paste(Image.fromarray(np.uint8(hair)),(0,768))

    # Swept elliptical locks. Width is in the plane of the chosen
    # drawing, thickness extends towards the viewer.
    def curl(path,w,h,view='side',s=1,steps=10,shape=None):
        t = np.linspace(0,1,steps)
        env = np.interp(t,[0,.21,.44,.68,.83,1],[.45,.95,1,.78,.46,.012])
        if shape is not None: env = np.interp(t,np.linspace(0,1,len(shape)),shape)
        center = spline(path,t)
        center[:,0] *= s
        normal = {'front':(0,0,-1),'back':(0,0,1)}.get(view,(s,0,0))
        q,_ = sweep(center,round_profile(6),normal,scale=env[:,None]*[w,h])
        x,y,d = q.transpose(2,0,1)
        if view=='front':
            u,v = np.clip(210+x/1.04,4,380),np.clip((262+(y-280)/1.04)*.8,3,197)
        elif view=='back':
            u,v = (251-x)*375/520,558+y*.94*204/480
        elif view=='silver':
            u,v = 545+np.clip(d,235,439),377+np.clip(y,179,351)
        else:
            u,v = 400+d,y
        p.add('curl',hair_world(q),np.stack((u,v),-1)/1024)
    # Parted forelock and the two open hooks at the crown.
    curl([(15,163,191),(-24,143,166),(-57,161,141),(-63,205,137),(-42,249,151)],24,22,'front',steps=15)
    curl([(16,177,180),(45,156,177),(64,172,172),(65,204,171),(45,232,157)],14,16,'front',steps=13)
    curl([(61,134,310),(35,96,290),(-8,96,244),(-56,103,190),(-69,96,148),
          (-81,56,161),(-64,35,194),(-31,37,227)],29,26,steps=23,
          shape=[.42,1,1,.88,.78,.48,.21,.008])
    curl([(33,123,273),(65,94,332),(78,70,364),(62,43,347),(31,35,316),(2,45,290)],20,17,steps=17,shape=[.55,1,.87,.58,.31,.01])
    curl([(-52,108,202),(-7,83,229),(33,78,273),(59,95,308),(76,131,327)],21,24,steps=12)
    curl([(32,157,339),(-6,99,352),(-63,83,353),(-93,103,381),(-105,83,419)],24,22)
    curl([(58,140,269),(18,109,225),(-37,133,177),(-90,162,130),(-139,157,96),(-130,118,105)],27,24,'side',steps=19)
    curl([(10,159,188),(-53,135,178),(-100,163,168),(-145,190,178),(-177,168,182)],19,18,'front',steps=13)
    curl([(-57,154,190),(-89,175,158),(-109,209,130),(-115,249,111),(-99,274,128)],12,13,steps=12)
    for s in (-1,1):
        curl([(69,156,236),(113,166,262),(143,202,303),(168,216,357),(181,203,400)],17,17,'side',s)
        curl([(75,154,205),(123,144,272),(154,169,353),(154,179,383),(143,166,399)],26,20,s=s)
        curl([(84,133,233),(124,158,303),(151,210,372),(139,223,422),(119,205,451)],29,22,s=s)
        curl([(60,117,279),(99,138,390),(91,179,455),(77,177,474),(66,144,476)],25,21,s=s)
        curl([(103,172,333),(134,216,401),(117,234,473),(93,224,503),(80,202,511)],25,22,s=s)
        curl([(108,227,349),(135,264,409),(111,303,451),(95,311,474),(83,301,487)],22,21,s=s)
        curl([(117,256,334),(125,303,365),(109,355,365),(89,389,341),(81,396,323)],24,19,s=s)
        curl([(95,264,382),(105,316,410),(85,363,400),(72,392,412),(57,405,433)],22,20,s=s)
        curl([(85,301,402),(86,341,428),(79,368,435),(70,376,447),(62,368,458)],17,15,s=s,steps=9)
        curl([(71,320,368),(72,378,377),(58,411,390),(49,437,402)],19,18,s=s,steps=9)
        curl([(92,207,244),(104,254,284),(110,293,287),(101,319,262),(89,324,241)],19,11,'silver',s)
        curl([(99,186,253),(138,231,277),(155,260,340),(161,277,400),(162,304,424),(152,328,427)],25,15,'silver',s,14)
        curl([(104,179,251),(143,212,275),(159,233,333),(160,234,369)],13,10,'silver',s,9)
    curl([(71,103,376),(22,98,378),(-43,111,378),(-110,154,361),(-147,148,344),(-146,111,337)],22,20,'back')
    curl([(75,123,359),(17,162,443),(-47,213,459),(-114,225,413),(-140,276,380)],29,20,'back')
    curl([(66,139,375),(79,199,424),(51,261,454),(4,285,456),(-11,284,451)],30,20,'back')
    curl([(0,298,420),(-32,348,416),(-19,392,398),(0,460,384)],23,18,'back')
    # Chin tuft and fine points along the outside of the beard.
    p.volume('goatee',[(384,-8,8,148,161),(395,-17,17,144,171),
                        (416,-31,31,135,180),(433,-37,37,131,184),
                        (446,-28,28,134,177),(459,-14,14,143,162),
                        (471,-1,1,149,151)],18,mode='front')
    # Map every section into the painted tuft, including its narrow root.
    beard = F.M.parts[-1]
    bx,by,_ = ((beard['P']-p.origin)/[p.scale,-p.scale,-p.scale]+[0,280,p.zero]).transpose(2,0,1)
    by = np.clip(by,385,471)
    bw = np.interp(by,[385,395,416,433,446,459,471],[8,17,31,37,28,14,1])
    painted = np.interp(by,[385,395,416,433,446,459,471],[7,10,20,33,28,13,1])
    beard['uv'][:] = np.stack([695+bx/bw*painted,580+(by-385)*.82],-1)/1024
    tuft = reserve(front.crop((154,502,266,593)))
    for tile in p.atlas:
        tile.paste(tuft,(639,577))
        ImageDraw.Draw(tile).rectangle((0,0,22,22),p.skin)
    for s in (-1,1):
        p.lock([(s*24,436,163),(s*35,430,177),(s*39,413,184)],8,6,(s,0,1),pixel=(703,612),steps=6)
    # Ease the tip back above the mantle. Keep the root under the lip.
    for part in F.M.parts[-3:]:
        q = part['P']
        q[...,1] += np.maximum(0,.907-q[...,1])*.12
        q[...,2] -= .003*np.clip((.910-q[...,1])/.036,0,1)
    # Bright painted strands at the top and sides have a warm rim.
    for part in F.M.parts:
        if part["region"]=="head" and part['name'] in ('curl','crown'):
            part['col'] *= 1.16
    p.finish()
