"""Acolyte portrait. Sections in a 580px square, positive depth towards the hood."""
import numpy as np
from PIL import Image
from pathlib import Path
from face_drawn import pick
from kit import grid_tris, corner_normals, spline, sweep, bar, unit, frames
from parts_profile import Profile


def build_head(F, H):
    k = H.s * .103 / 141
    axis = [(0, 0), (580, 430)]
    p = Profile(F.M, 'armory_acolyte', (193.5,340,1.045), (245,290),
                H.place((0,.879,0)), k, (232,153,93), (50,31,44), (axis,axis))
    p.face([
        (114,25,205,205,209,220,246,306),
        (140,77,178,179,187,214,262,355),
        (171,87,166,166,174,207,260,371),
        (196,86,158,159,168,204,259,375),
        (217,84,154,155,162,201,256,373),
        (230,82,154,156,163,202,253,370),
        (237,81,157,166,178,211,250,367),
        (242,81,158,178,190,218,251,366),
        (250,81,152,178,190,218,250,362),
        (258,81,147,171,184,212,250,357),
        (270,79,142,160,171,202,248,352),
        (285,74,135,158,170,205,244,344),
        (296,69,130,157,173,208,242,339),
        (304,67,126,158,175,208,241,332),
        (310,66,125,159,175,207,240,325),
        (313,65,132,159,174,205,239,319),
        (316,65,157,160,173,203,238,311),
        (322,64,159,160,172,201,237,298),
        (331,63,156,158,176,201,235,282),
        (335,62,162,163,179,203,234,275),
        (339,61,161,163,178,203,232,270),
        (346,60,160,161,174,202,251,270),
        (354,54,166,167,176,204,244,264),
        (363,47,170,171,180,201,228,247),
        (376,36,176,177,184,201,213,223),
        (386,23,182,183,188,198,202,204),
        (388,2,195,195,196,197,198,199)],
        [(239,0),(276,47),(302,62),(320,74),(341,75),(362,74),
         (381,67),(406,62),(430,59),(451,43),(470,25),(479,0)],
        (304,15,7,9), [(222,18),(245,10),(286,9),(310,11),(316,7)], (335,33,1),
        [[(166,246),(220,246),(193,298)]])
    # Keep the iris vertical across the recessed socket.
    face=F.M.parts[-1]
    x,y,d=((face['P']-p.origin)/[k,-k,-k]+[0,245,290]).transpose(2,0,1)
    amount=np.clip((y-230)/7,0,1)*np.clip((270-y)/20,0,1)
    amount*=np.clip((abs(x)-6)/7,0,1)*np.clip((64-abs(x))/16,0,1)
    target=np.interp(abs(x),[0,13,29,44,60,81],[181,182,182,191,210,250])
    face['P'][...,2]-=k*amount*(target-d)*(d<236)
    face['N']=corner_normals(face['P'],100)
    # Split at the underside of the nose. Three independent lower sections
    # use disjoint atlas islands selected by the normal four-frame UV shift.
    low=y.mean(1)>316
    jaw={key:face[key][low] for key in ('P','uv','col')}
    for key in ('P','N','uv','col'):
        face[key]=face[key][~low]
    for state,drop in enumerate((0,9,24)):
        pos=jaw['P'].copy()
        uv=jaw['uv'].copy()
        x,y,d=((pos-p.origin)/[k,-k,-k]+[0,245,290]).transpose(2,0,1)
        hinge=np.clip((268-d)/60,0,1)
        if state:
            relief=np.interp(y,[316,322,331,335,339,346,354,363,376,388],
                              [0,0,4,-3,-2,1,1,0,0,0])
            pos[...,2]-=k*(relief*np.exp(-(x/25)**2)+drop*.18*np.clip((y-316)/30,0,1))*hinge
            pos[...,1]-=k*drop*np.clip((y-316)/29,0,1)*hinge
        uv[...,1]+=(269+116*state)/1024
        F.add('jaw','head','Skin',pos,corner_normals(pos,100),uv,jaw['col'],ao=.18)
    # Fade stray painted hair beneath the physical parting and deepen the
    # lower planes of the cheeks toward the jaw.
    y,x=np.mgrid[:710,:384]
    for i,atlas in enumerate(p.atlas):
        rgb=np.array(atlas,dtype=float)[:710,:384]
        fade=np.clip((317-y)/13,0,1)*np.clip((53-abs(x-192))/14,0,1)
        rgb+=(np.array(p.skin)-rgb)*fade[...,None]
        shade=np.clip((abs(x-192)-46)/34,0,1)*np.clip((y-377)/30,0,1)
        rgb*=1-.19*shade[...,None]
        # Keep the whites and dark lash distinct at duel scale.
        eye=np.exp(-((y-360)/14)**4)*np.clip((abs(x-192)-11)/9,0,1)
        rgb=np.clip(rgb+.25*eye[...,None]*(rgb-112),0,255)
        if i in (0,1):
            # Carry the inner edge of the pupil into the nasal corner.
            a=abs(x-192)
            zone=np.clip((16-abs(y-360))/5,0,1)*np.clip((a-12)/5,0,1)*np.clip((48-a)/10,0,1)
            sample=np.interp(a,[0,17,26,36,48],[0,21+i,29+i,36,48])
            rgb+=(pick(rgb,y,192+np.sign(x-192)*sample)-rgb)*zone[...,None]
        atlas.paste(Image.fromarray(np.uint8(rgb)))
    # The open mouth drawings shorten the nose. Register its lower edge to
    # the underside of the sculpted tip before compressing the open jaw.
    for index,tip in [(1,417),(2,403)]:
        tile=p.atlas[index]
        rows=np.arange(710)
        source=np.interp(rows,[0,365,426,466,481,709],[0,365,tip,469,481,709])
        patch=np.asarray(tile)[:710,:384].astype(float)
        f=(source%1)[:,None,None]
        tile.paste(Image.fromarray(np.uint8((1-f)*patch[source.astype(int)]+
                   f*patch[np.minimum(709,source.astype(int)+1)])))
    # Keep the throat inside the narrow split collar at its lower end.
    a=np.arange(20)*np.pi/10
    throat=np.array([np.stack((w*np.sin(a),a*0+y,z+r*np.cos(a)),1)
                     for y,w,r,z in [(.97,.035,.043,-.009),(.928,.037,.046,-.008),
                                     (.904,.040,.036,-.007),(.853,.039,.038,-.011)]])
    q=grid_tris(throat,True,wrap_u=True)
    F.add('neck','neck','Skin',q,corner_normals(q),np.full((*q.shape[:2],2),.004),ao=.5)
    p.ears([(238,76,5,277,298),(247,81,10,262,313),(271,80,12,259,308),
            (295,76,10,264,297),(303,73,6,269,282)])
    # Pigment along rather than across the waves. Periodic at the inner seam.
    v,u = np.mgrid[:232,:512]/np.array([231,511])[:,None,None]
    a = 2*np.pi*u
    light = (.87+.17*np.cos(3*a+.55*np.sin(v*6))+.055*np.sin(7*a+v*4)
             +.022*np.cos(19*a-v*8)+.04*np.sin(29*a+v*8))
    light *= .78+.35*np.sin(v*np.pi)+.21*np.sin(3*v*np.pi)
    for atlas in p.atlas:
        for offset,color in ((12,[106,68,90]),(280,[130,76,56])):
            atlas.paste(Image.fromarray(np.uint8(light[...,None]*color)),(440,offset))

    def wave(name, points, normal, tint=1, count=17, sides=10):
        # Each knot includes both radii. Let the section twist with the curl.
        t = np.linspace(0,1,count)
        q = spline(points,t)
        c = p.world(q[:,:3])
        _,n,b = frames(c,None if name=="curl" else normal)
        a = np.linspace(0,2*np.pi,sides+1)[None,:,None]
        w,h = np.maximum(.15,q[:,3:].T[:,:,None,None])*k
        g = c[:,None]+b[:,None]*w*np.cos(a)+n[:,None]*h*np.sin(a)
        uv = np.stack(np.meshgrid(np.linspace(442,949,sides+1),
                      (282 if name=='goatee' else 14)+227*t),-1)
        mesh=grid_tris(g,True)
        F.add(name,"neck" if name=="goatee" else "head",'Skin',mesh,corner_normals(mesh,100),
              grid_tris(uv,True)/1024,np.full_like(mesh,tint),ao=.28)

    p.volume('roots',[(98,-42,42,206,326),(130,-85,85,180,355),
        (176,-111,111,171,382,26),(225,-115,115,179,381,107),
        (282,-104,104,225,374,85),(330,-82,82,274,365,41),
        (359,-55,55,307,350)],mode=(550,85),tint=.49)
    for s in (-1,1):
        def curl(points,tint=1,count=17):
            wave('curl',np.array(points)*[s,1,1,1,1],(s,0,.68),tint,count)
        curl([(65,188,313,12,12),(97,257,331,42,29),(91,308,312,31,25),
              (92,339,306,23,24),(110,349,325,12,13),(117,327,337,.3,.3)],.64)
        curl([(66,200,270,17,12),(83,233,256,25,20),(84,262,258,15,16),
              (72,279,243,8,9),(69,281,227,.4,.4)],.76)
        curl([(52,162,213,15,19),(89,184,260,32,29),(106,222,302,36,35),
              (112,260,302,31,29),(101,290,289,22,22),(83,305,261,11,13),
              (72,303,246,.4,.4)],.91,21)
        curl([(10,173,176,5,6),(34,156,167,13,14),(54,158,182,17,17),
              (64,181,214,19,20),(80,205,237,22,22),(120,211,278,22,24),
              (139,223,319,27,28),(139,252,337,26,26),(127,280,318,20,19),
              (104,304,275,13,13),(76,303,246,.3,.3)],1.16,32)
        curl([(26,165,172,10,10),(43,174,151,16,15),(56,201,145,12,13),
              (67,232,160,.3,.3)],.85,14)
        curl([(47,151,183,10,11),(65,172,196,12,12),(66,204,201,8,8),
              (55,222,223,.2,.2)],1,13)
    for state,drop in enumerate((0,9,24)):
        def blade(points,tint):
            pts=np.array(points,float)
            pts[:,1]+=drop
            pts[:,2]+=drop*.18
            wave('goatee',pts,(0,0,1),tint,12,8)
            part=F.M.parts[-1]
            # Let the tip yield progressively as the chin approaches the scarf.
            part['share']=np.clip(1-8.3*(.918-part['P'][...,1]),0,1)
            uv=part['uv']
            uv[...,0]=(.45+state*.18)+(uv[...,0]-.43)*.29
        for s in (-1,1):
            blade(np.array([(30,369,197,.3,.3),(23,390,191,11,25),
                 (17,410,182,12,19),(6,443,161,3,5),(0,465,155,.2,.2)])*[s,1,1,1,1],.89)
        blade([(0,354,168,.5,.5),(0,384,175,17,20),(0,403,174,24,26),
             (0,432,163,15,16),(0,472,154,.2,.2)],1)

    # The hood rolls around the opening and falls into two folds at the back.
    # Height, opening half-width, lip, max width, back, interior depth.
    rows = [(43,0,320,1,322,321),(51,0,275,40,369,321),
            (66,0,231,61,406,320),(84,0,211,88,437,310),
            (112,8,199,115,469,295),(140,72,233,123,486,320),
            (166,96,280,129,483,327),(198,111,307,141,468,345),
            (236,124,330,149,459,372),(270,126,341,155,463,380),
            (311,133,347,168,482,395),(352,148,349,184,490,395),
            (380,157,342,191,483,390),(400,153,331,180,470,376),
            (421,128,307,163,482,353),(443,94,264,147,466,322),
            (464,62,218,128,444,307),(493,30,193,108,420,295),
            (529,0,199,98,391,284)]
    hood=[]
    for y,x,d,w,r,m in rows:
        a=np.linspace(0,np.pi/2,8)
        lip=[(x-9,d+23),(x-6,d+7),(x,d),(x+6,d+3)]
        front=list(zip(x+6+(w-x-6)*np.sin(a[1:]),d+3+(m-d-3)*(1-np.cos(a[1:]))))
        back=list(zip(w*np.cos(a[1:]),m+(r-m)*np.sin(a[1:])))
        half=np.array([(max(0,i),y,j) for i,j in lip+front+back])
        if y<=84:
            half[:4,0]=0
            half[:4,2]=d
            if y==43:
                half[:]=[0,43,320]
        hood.append(np.vstack([half,half[-2::-1]*[-1,1,1]]))
    hood=np.array(hood)
    x,y,d=hood.transpose(2,0,1)
    d-=np.clip((d-350)/70,0,1)*(22*np.exp(-((y-293+abs(x)*.85)/39)**2)
                           +17*np.exp(-((y-390+abs(x)*.24)/25)**2))
    g=p.world(spline(hood.reshape(len(rows),-1),np.linspace(0,1,29)).reshape(29,-1,3))
    # Darken the valleys of the two folds, continuous across the back.
    x,y,d=(g-p.origin).transpose(2,0,1)/k
    y=245-y
    back=np.clip((-d-50)/75,0,1)
    valley=np.exp(-((y-293+abs(x)*.85)/54)**2)+np.exp(-((y-390+abs(x)*.24)/30)**2)
    cloth=1-.46*back*valley+.19*np.exp(-((y-62)/49)**2)
    mesh=grid_tris(g,True)
    F.add('hood','head','Purple',mesh,corner_normals(mesh,100),
          col=grid_tris(np.repeat(cloth[...,None],3,axis=2),True),ao=.28)
    inner=g.copy()
    inner[:,:,1]-=.009*np.clip((g[:,:,1]-1.045)/.05,0,1)
    inner[:,:,0]*=.94
    inner[:,:,2]=inner[:,:,2]*.9-.003
    inner[:,[0,-1]]=g[:,[0,-1]]
    p.add('lining',grid_tris(inner),mat='Dark')
    for s in (-1,1):
        band=np.array([(0,121,173),(35,119,180),(60,127,197),(86,144,221),
                       (112,159,260),(126,154,296),(132,165,325),(139,174,363)])*[s,1,1]
        F.add('circlet','head','Gold',*sweep(p.world(band),bar(26*k,14*k,.28),
              unit(band*[1,0,-1]+[0,0,308]),crease=32),ao=.38)
        for pts,width in (([(74,139,215),(86,100,211),(70,61,244)],28),
                          ([(128,160,303),(132,131,305),(119,106,287)],23)):
            path=p.world(spline(np.array(pts)*[s,1,1],np.linspace(0,1,9)))
            F.add('thorn','head','Gold',*sweep(path,bar(width*k,22*k,.32),
                  (s,0,.5),scale=[1.1,1.09,1.02,.88,.71,.54,.39,.22,.02],crease=32),ao=.35)
    for sign,mat,depth in [(1,'Gem',20),(-1,'Gold',25)]:
        F.gem('forehead','head',mat,p.world((0,137,156))+[0,0,sign*.002],
              (0,-.14*sign,sign),(0,1,0),29*k,54*k,depth*k,ao=0)
        part=F.M.parts[-1]
        part['col']=np.broadcast_to(np.array([1,.7,.44,.92] if sign==1 else [.86,.65,.43,.77])[:,None,None],
                                    part['P'].shape).astype('f').copy()
    # Preserve the original hand material swatch on all expression tiles.
    for atlas in p.atlas:
        atlas.paste((226,153,99),(0,0,23,23))
    image=Image.new('RGBA',(4096,1024))
    for i,tile in enumerate(p.atlas):
        tile=tile.convert('RGBA')
        state=(0,1,2,0)[i]
        chin=tile.crop((0,411,384,514))
        tile.paste((0,0,0,0),(0,670,384,1024))

        tile.paste(chin,(0,680+116*state))
        hair=tile.crop((440,280,952,512)).resize((149,232))
        tile.paste((0,0,0,0),(410,265,1024,535))
        # Extend the colour past the island so mip filtering keeps the tips.
        u=round((.45+state*.18)*1024)
        tile.paste(Image.fromarray(np.pad(np.asarray(hair),((10,10),(11,11),(0,0)),mode='edge')),(u-11,270))
        image.paste(tile,(1024*i,0))
    image.save(Path(__file__).parent/p.path)
    F.M.materials['Skin']['alphaMode']='MASK'
