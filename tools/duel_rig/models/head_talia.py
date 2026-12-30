"""Talia's head. Survey units are pixels on the 430 square side portrait."""
import numpy as np
from face_drawn import pick
from PIL import Image
from parts_profile import Profile
from kit import grid_tris, corner_normals, sweep, spline, unit, round_profile, smoothstep
from parts_hair import plait
from hair_paint import ribbons


def build_head(F, H):
    identity = [(0, 0), (429, 429)]
    p = Profile(F.M, 'talia', (192, 358, .77), (165, 202),
                H.place((0, .893, .030)), H.s*.0011375,
                (227, 139, 85), (58, 30, 21), (identity, identity))
    rows = [
        (66,26,154,154,158,170,199,253),
        (89,52,128,128,134,151,196,267),
        (116,66,120,120,125,146,192,274),
        (133,69,120,120,126,150,190,276),
        (147,70,122,123,130,157,189,276),
        (153,70,124,132,144,162,189,273),
        (160,70,126,139,145,161,189,270),
        (166,70,126,139,145,161,189,267),
        (172,70,125,139,145,161,188,264),
        (180,69,121,134,144,161,188,260),
        (190,67,114,128,136,159,189,254),
        (195,65,109,126,135,158,190,250),
        (198,64,108,125,135,158,191,247),
        (202,63,111,124,135,158,192,243),
        (206,62,117,124,136,159,193,238),
        (209,61,121,124,136,160,193,234),
        (215,59,121,123,135,161,193,228),
        (219,57,119,121,134,161,192,222),
        (222,55,121,123,134,160,191,217),
        (224,54,127,128,135,160,190,214),
        (227,52,128,129,136,159,189,210),
        (232,48,126,127,137,159,186,203),
        (238,42,127,130,140,157,180,192),
        (244,35,127,129,138,152,170,179),
        (251,26,127,129,135,145,158,165),
        (257,18,129,131,135,140,148,154),
        (261,10,135,135,137,140,143,147),
        (262,2,139,139,140,141,142,143)]
    p.face(rows, [(250,0),(303,34),(319,62),(330,79),(344,84),(367,83),
                  (389,75),(404,72),(431,65),(460,40),(482,10)],
           (202,10,5,4), [(140,18),(165,9),(195,8),(205,10),(220,18)], (223,22,1),
           exceptions=[[(75,268),(249,252),(220,302),(196,327),(179,339),
                        (179,317),(142,317),(115,334),(90,343)],
                       [(231,270),(311,270),(300,357),(273,338)]])
    # Anchor the nose to the ridge on every tile. Compress the taller
    # mouths between the philtrum and the underside of the jaw.
    yy,xx=np.mgrid[:520,:384]
    for i,src in enumerate(([360,400,416,428,448,482],
                            [360,394,410,418,454,482],
                            [360,378,394,401,464,482])):
        tile=p.atlas[i]
        pixels=np.asarray(tile,float)
        target=[[360,400,416,428,448,482],
                [360,400,416,424,456,482],
                [360,400,415,421,468,482]][i]
        weight=np.clip((63-abs(xx-192))/24,0,1)
        v=yy+weight*(np.interp(yy,target,src)-yy)*((yy>=360)&(yy<=482))
        tile.paste(Image.fromarray(pick(pixels,v,xx).astype('uint8')))
    # Ease the neck back into the existing cowl below the chin.
    a = np.arange(20)*np.pi/10
    rings = [
        (.958,.034,.035,.012),(.915,.034,.034,.010),
        (.886,.033,.032,.002),(.856,.036,.031,-.014),(.832,.039,.033,-.021)]
    neck = np.array([np.stack((rx*np.sin(a),y+0*a,z+rz*np.cos(a)),1)
                     for y,rx,rz,z in rings])
    q = grid_tris(neck,True,wrap_u=True)
    F.add('neck','neck','Skin',q,corner_normals(q),np.full((*q.shape[:2],2),.004),ao=.5)
    p.paint(lambda r,g,b: (r>g*1.22)&(r<106),
            lambda r,g,b: (r>80)&(r>g*1.42))
    p.ears([(157,65,4,226,237),(163,68,9,219,248),(173,74,14,215,252),
            (187,73,13,212,249),(198,70,11,213,240),(204,68,8,215,234),
            (207,67,5,219,230),(208,66,2,222,227)])
    p.volume('cap',[(48,-19,19,153,217),(61,-53,53,128,246),
                     (89,-77,77,113,270),(121,-88,88,114,280,21),
                     (155,-78,78,153,283,59),(180,-64,64,198,278,39),
                     (218,-55,55,221,263,10),(249,-48,52,209,241)],
             mode=(908,630))
    # Swept fringe and shorter hooks in front of the ear.
    def strand(path,w,h,n=(0,0,1),shade=1):
        p.lock(path,w,h,n,strip=4,steps=10,sides=8,tint=shade)
    strand([(19,63,156),(3,75,128),(-31,103,104),(-60,122,85)],18,13,shade=1.48)
    strand([(24,65,148),(12,88,120),(-15,111,109),(-46,139,108)],14,11,shade=1.25)
    strand([(24,69,141),(24,99,115),(13,123,115),(-8,144,122)],11,9,shade=1.35)
    strand([(24,59,183),(-24,79,157),(-57,110,145),(-87,150,175)],23,17)
    for s in (-1,1):
        n=(s,0,.55)
        strand([(s*48,100,179),(s*69,147,190),(s*68,174,194),(s*54,191,171)],14,11,n,1.35)
        strand([(s*56,110,211),(s*76,155,213),(s*74,184,208),(s*62,205,190)],14,11,n,1.17)
        strand([(s*25,76,161),(s*46,108,148),(s*73,130,173),(s*99,151,223)],20,14,(s*.65,0,1),1.12)
        strand([(s*44,89,185),(s*74,117,178),(s*91,138,187),(s*98,154,214)],18,13,n)
        strand([(s*61,138,247),(s*75,183,269),(s*79,228,246),(s*69,250,228)],19,15,n)
        strand([(s*53,167,248),(s*61,212,258),(s*58,244,226),(s*36,265,206)],18,14,n)
    strand([(20,71,164),(39,92,151),(57,117,156),(83,139,180)],18,12,(.5,0,1),1.32)
    strand([(-24,89,151),(-53,118,128),(-71,128,145),(-80,142,168)],14,12,(-.75,0,1))
    p.finish()

    dark = ('#21100b','#49291d','#85553f','#533022')
    light = ('#2a150e','#593324','#926550','#603c2d')
    ribbons(F.picture('talia_hair.png'), [light,dark]*4, shine=.45)
    path=p.world([(55,206,260),(72,243,242),(83,271,211),
                  (78,311,152),(61,350,111)])
    # A dark central bundle joins the alternating outer crossings.
    axis=spline(path,np.linspace(0,1,14))
    core,normals=sweep(axis,round_profile(9),scale=np.linspace(.017,.012,len(axis)))
    F.add('braid_core','dyn:hairbraid0','Skin',core,normals,
          np.broadcast_to(np.array([908,630])/1024,(*core.shape[:2],2)),
          share=.95*smoothstep(.86,.794,core[...,1]),ao=.8)
    plait(H,H.local(path),.031,count=5,
          region='dyn:hairbraid0',fall=(.86,.794),taper=.79,tie=('Gold',.025),
          tail=.076,tail_w=1.12,curl=(.002,0,-.048),steps=7,sides=8)

    # Keep the ferrule outside the last crossing of the plait.
    tie = next(part for part in F.M.parts if part['name']=='braid_tie')
    center = tie['P'].mean(axis=(0,1))
    tie['P'][:] = center + (tie['P']-center)*1.16

    # Each horizontal entry follows the cloth from the opening to the back.
    # The first line runs along the centre of the crown.
    stations = [
        [(0,59,115),(0,39,139),(0,19,187),(0,12,231),(0,22,274),(0,48,310),(0,89,336),(0,142,346)],
        [(28,65,124),(30,45,148),(35,26,190),(38,19,232),(38,30,274),(32,54,310),(22,94,336),(0,150,346)],
        [(52,81,146),(57,63,170),(65,46,202),(69,40,236),(68,50,275),(57,73,310),(37,110,337),(0,163,346)],
        [(76,110,178),(82,95,200),(92,80,222),(98,74,250),(95,85,283),(79,106,314),(49,136,339),(0,180,348)],
        [(96,147,210),(103,136,228),(112,122,246),(117,119,268),(112,126,295),(91,148,322),(56,171,343),(0,201,352)],
        [(114,188,238),(122,179,256),(130,168,273),(133,165,290),(123,171,312),(98,188,332),(56,206,349),(0,222,355)],
        [(126,222,263),(134,218,284),(140,212,301),(136,211,319),(118,215,331),(90,223,343),(51,233,351),(0,241,353)],
        [(125,243,263),(135,247,284),(135,250,305),(124,253,319),(107,255,330),(79,258,339),(46,260,343),(0,261,345)],
        [(110,264,246),(118,275,264),(113,283,280),(102,286,297),(86,286,309),(61,285,319),(34,283,325),(0,282,328)],
        [(80,283,209),(84,300,222),(80,310,241),(71,314,262),(58,314,280),(42,310,293),(23,304,301),(0,301,305)],
        [(42,300,164),(43,319,174),(41,330,197),(38,335,222),(30,333,246),(21,327,262),(12,320,275),(0,316,280)]]
    half=np.array(stations,float)
    half[-3:, :, 2]+=np.array([6,16,22])[:,None]
    half[-2:, :, 1]+=np.array([8,13])[:,None]
    # Let the visor project clear of the fringe and round the two corners.
    half[:6,:3,0]+=np.outer([0,5,10,10,7,3],[1,.85,.5])
    half[:6,:3,1]-=np.outer([5,7,9,10,7,4],[1,.8,.4])
    half[:6,:3,2]-=np.outer([5,9,12,10,3,-5],[1,.6,.25])
    half[6:9,:3,0]+=6
    half[6:10,:2,2]+=np.outer([6,4,-6,-13],[1,.55])
    half[6:10,:2,1]-=np.outer([0,0,3,9],[1,.55])
    cloth=np.concatenate((half[:0:-1]*[-1,1,1],half))
    def refine(g):
        result=np.empty((2*len(g)-1,*g.shape[1:]))
        result[::2]=g
        result[1::2]=(g[1:]+g[:-1])/2
        result[2:-1:2]=.75*g[1:-1]+.125*(g[2:]+g[:-2])
        return result
    G=p.world(refine(refine(cloth).transpose(1,0,2)).transpose(1,0,2))
    # Fold under the back of the skull. Keep both halves welded at the seam.
    fold=(G[...,1]-.956-.52*np.abs(G[...,0]))/.022
    G[...,2]+=.006*np.exp(-fold**2)*np.clip((-G[...,2]-.055)/.04,0,1)
    Q=grid_tris(G,True)
    lining=G.copy()
    lining[:,:,0]*=.975
    lining[:,:,1]=.95+(lining[:,:,1]-.95)*.973
    lining[:,:,2]*=.98
    inside=grid_tris(lining)
    F.add('hood_lining','head','Cloak',inside,corner_normals(inside,110),
          col=np.full_like(inside,.38),ao=.8)
    shade=1-.56*np.exp(-((fold+.65)/1.25)**2)*np.clip((-G[...,2]-.04)/.05,0,1)
    shade[:,-1]*=.66
    F.add('hood','head','Cloak',Q,corner_normals(Q,110),
          col=grid_tris(np.repeat(shade[...,None],3,axis=-1),True),ao=.55)
    path=G[:,0]*.60+G[:,2]*.40
    normal=unit(np.cross(np.gradient(path,axis=0),G[:,2]-G[:,0]))
    profile=np.array([(-14,-6),(-15,1),(-13,5),(-9,6),(10,6),(13,4),(14,-5)])
    F.add('hood_trim','head','Gold',*sweep(path,profile*p.scale,normal,crease=65))
