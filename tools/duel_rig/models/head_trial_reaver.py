"""Trial Reaver. Sections in 430-square profile coordinates."""
import numpy as np
from PIL import Image
from face_drawn import pick
from parts_profile import Profile
from kit import sweep, round_profile, grid_tris, corner_normals


def head(F):
    H = F.orc_head(up=.084, ahead=.070, scale=.86)
    identity = [(0,0),(429,429)]
    class Reaver(Profile):
        def add(self,name,points,*args,**kwargs):
            if name == 'head':
                self.surface = (points-self.origin)/[self.scale,-self.scale,-self.scale]+[0,0,self.zero]
            super().add(name,points,*args,**kwargs)

    p = Reaver(F.M, 'trial_reaver', (192,360,.5), (190,237),
                H.place((0,.9335,0)), .00081, (194,193,43), (51,31,25), (identity,identity))

    # Register the detail portrait. Keep the eyelids, creases and nose.
    # Sculpted brows and teeth need uninterrupted skin beneath them.
    v,u = np.mgrid[:768,:384]
    x,y = abs(u-192)*.5,(v-360)*.5
    base = np.array([194,193,43])*(1-.16*np.clip((y-35)/55,0,1))[...,None]
    front = pick(np.array(p.sheet,float),166+y*(.96-.15*np.exp(-(y/13)**2)),164+(u-192)*.48)
    def ramp(a):
        return np.clip(a,0,1)
    def mix(a,b,w):
        return a+(b-a)*ramp(w)[...,None]
    eye = ramp((x-6)/5)*ramp((65-x)/6)*ramp((y+11+.17*(x-34))/3)*ramp((14-y)/6)
    nose = .83*ramp((32-x)/6)*ramp((y-7)/5)*ramp((47-y)/6)
    cheeks = ramp((74-x)/5)*ramp((y-10)/5)*ramp((27-y)/6)
    forehead = ramp((37-x)/6)*ramp((y+45)/6)*ramp((-y-21)/8)*ramp((front[...,0]-front[...,1])/18)
    normal = mix(base,front,np.maximum.reduce([eye,nose,cheeks,forehead]))
    # Soften the transition from brow to temple.
    normal = mix(normal,[121,107,16],.22*np.exp(-((y+8)/12)**2)*ramp((x-14)/8))
    # The band narrows over each cheekbone.
    normal = mix(normal,base,ramp((x-25)/7)*ramp((y-10)/4))
    band = 9+.0044*x*x+.125*x
    # Paint the compressed brow folds and the two sweeping war marks.
    normal = mix(normal,base,ramp((x-8)/5)*ramp((70-x)/6)*ramp((y+23)/6)*ramp((13-y)/4))
    normal = mix(normal,[88,68,9],(2-abs(x-7-.014*(y+12)**2))*ramp((12-abs(y+13))/5))
    normal = mix(normal,[205,53,34],(2.5-abs(y+28+.60*(x-10)))*ramp((16-abs(x-24))/5))
    for x0,y0 in [(68,20),(71,25)]:
        normal = mix(normal,[94,75,15],(1.5-abs(y-y0+.72*(x-x0))-.04*(x-x0)**2))
    p.sheet = Image.new('RGB',(1536,768))
    for i in range(4):
        rgb = normal.copy()
        if i in (2,3):
            rgb = mix(rgb,base,ramp((x-9)/5)*ramp((68-x)/6)*ramp((y+18)/5)*ramp((band-5-y)/2))
            line = 1-.12*(x-35)+(1 if i==2 else -1)*.011*(x-36)**2
            rgb = mix(rgb,[48,30,9],(3.4-abs(y-line)-.004*(x-36)**2)*ramp((27-abs(x-36))/3))
        if i<2:
            # Lid wedge, iris and glint share the nearly planar socket.
            top = -5-.20*(x-32)+.012*(x-40)**2
            bottom = 10-.019*(x-37)**2
            lid = np.minimum(y-top,bottom-y)
            rgb = mix(rgb,[46,21,10],lid+2.6)
            white = mix(np.array([255,255,248]),[183,125,84],.6*ramp((4-lid)/4))
            iris = np.hypot((x-34)*.93,y+.6)
            white = mix(white,[75,6,3],10-iris)
            white = mix(white,[255,24,8],8.7-iris)
            white = mix(white,[26,5,2],5.4-iris)
            white = mix(white,[255,255,247],3.2-np.hypot(u*.5-96-np.sign(u-192)*34-3,y+2))
            rgb = mix(rgb,white,lid+.5)
        # Curved mouth and inner shadow. Widen into a snarl on effort.
        t = x/[64,61,59,61][i]
        arch = 63+18*t*t
        gap = [.55,9,17,.55][i]*ramp(1-t**3)
        h = y-arch
        rgb = mix(rgb,[88,77,9],.48*np.exp(-((abs(h)-gap)/4)**2)*ramp((1-t)*8))
        rgb = mix(rgb,[64,41,9],(gap+1-abs(h))*ramp((1-t)*8))
        if i==1:
            teeth = ramp((gap-1-abs(h)))*ramp(abs(h)-.4)*ramp((.95-t)*12)
            rgb = mix(rgb,[252,225,177],teeth*(1-.32*np.exp(-(np.cos(x*.25)*6)**2)))
        if i==2:
            rgb = mix(rgb,[163,60,47],ramp(h-7-.015*x*x)*ramp(gap-2-h))
        rgb = mix(rgb,[241,225,68],.39*np.exp(-((h-gap-6)/6)**2)*ramp((1-t)*6))
        p.sheet.paste(Image.fromarray(np.uint8(rgb)),(384*i,0))

    p.face([
        (85,35,168,168,171,184,207,255),
        (105,70,137,137,143,177,201,292),
        (130,82,116,116,124,159,200,309),
        (151,88,107,108,118,148,200,316),
        (166,89,98,102,114,146,200,318),
        (176,89,95,101,132,165,201,318),
        (183,90,98,103,140,169,202,318),
        (190,91,103,103,140,169,203,316),
        (198,92,98,103,140,169,204,314),
        (204,92,88,102,135,164,206,312),
        (212,91,80,99,126,155,210,308),
        (218,90,78,97,116,141,212,304),
        (225,88,80,94,115,142,213,298),
        (230,87,86,94,113,144,214,287),
        (233,87,89,93,111,144,214,278),
        (245,88,83,85,105,143,213,263),
        (251,89,81,83,104,143,213,253),
        (254,90,82,83,103,142,213,249),
        (257,90,80,82,102,139,212,246),
        (264,91,72,74,98,137,210,243),
        (277,91,76,78,99,138,204,234),
        (289,90,71,73,97,137,197,226),
        (299,85,71,73,96,135,185,214),
        (310,74,76,78,97,128,169,196),
        (319,59,84,85,99,120,148,174),
        (326,36,96,97,102,113,127,149),
        (329,2,111,111,111,112,113,114)],
        [(0,173),(403,178),(516,176),(635,175)],
        (220,19,10,11),[(170,8),(190,11),(214,17),(229,12),(240,25)],(254,43,0))
    # Sample the actual section depths so that the stripe follows a
    # smooth arc in profile even where the nasal wing turns sharply.
    surface = p.surface.reshape(-1,3)
    sections = []
    for row in np.unique(surface[:,1]):
        line = surface[surface[:,1]==row]
        line = line[line[:,2]<180]
        if len(line):
            line = line[line[:,0].argsort()]
            sections.append((row,np.interp(x[0],line[:,0],line[:,2])))
    rows,depths = zip(*sections)
    d = np.stack([np.interp(y[:,0],rows,column) for column in zip(*depths)],1)
    target = 8+.48*(d-87)+.0019*(d-87)**2
    distance = y-target
    # Find the centre crossing per column and soften the change of
    # curvature at the mesh stations before tapering to a fine point.
    centre = y[np.argmin(abs(distance[360:470]),axis=0)+360,0]
    kernel = np.exp(-.5*(np.arange(-15,16)/6)**2)
    centre = np.convolve(centre,kernel/kernel.sum(),mode='same')
    centre = .78*centre+.22*band
    paint = (5.6-.064*x-abs(y-centre))*ramp((78-x)/5)
    accent = (2.2-abs(y-19-.85*(x-23)))*ramp((9-abs(x-33))/4)*(u>192)
    for tile in p.atlas:
        rgb = np.asarray(tile.crop((0,0,384,768)),float)
        rgb = mix(rgb,[211,59,37],np.maximum(paint,accent))
        tile.paste(Image.fromarray(np.uint8(rgb)),(0,0))
    # The neck leans forward inside the collar. Its upper rings sit
    # inside the jaw so the head can pitch without exposing the throat.
    a = np.arange(18)*np.pi/9
    rings = np.array([np.stack((rx*np.sin(a), a*0+h, z+rz*np.cos(a)), -1)
                      for h,rx,rz,z in [(1.016,.060,.050,.062),(.967,.061,.054,.068),
                                       (.921,.072,.065,.045),(.882,.089,.085,.013),
                                       (.845,.094,.091,.008),(.793,.084,.074,.006)]])
    q = grid_tris(rings,True,wrap_u=True)
    F.add('neck','neck','Skin',q,corner_normals(q),np.full((*q.shape[:2],2),.004),ao=.5)
    p.paint(lambda r,g,b:(r<102)&(r>g*1.14)&(g>b*.9),
            lambda r,g,b:(g>b*2.2)&(r<1.3*g))
    # The pointed helix crosses a shadow in the painting. Keep the
    # recess, with solid skin over the top edge and behind the ear.
    for tile in p.atlas:
        ear = np.array(tile.crop((400,545,620,745)),float)
        row,col = np.mgrid[100:300,180:400]
        inset = ramp((row-164)/8)*ramp((286-col)/10)*ramp((col-218)/10)
        edge = np.interp(row,[159,163,175,191,207,224,240,250,254],[273,251,229,216,211,211,217,224,232])
        rim = np.interp(row,[159,163,175,191,207,224,240,250,254],[280,287,290,287,281,270,257,245,237])
        inset *= ramp((col-edge-6)/7)*ramp((rim-col-5)/7)*ramp((251-row)/7)
        tile.paste(Image.fromarray(np.uint8(mix(np.array(p.skin),ear,inset))),(400,545))
    # Turn the bowl toward the viewer by shearing along the helix.
    for s in (-1,1):
        a = np.arange(16)*np.pi/8
        ear = []
        for y,x,w,d,e in [(159,133,2,273,280),(163,121,7,251,287),(175,109,12,229,290),
                          (191,103,13,216,287),(207,101,14,211,281),(224,99,13,211,270),
                          (240,96,11,217,257),(250,92,8,224,245),(254,90,3,232,237)]:
            dz = -(e-d)/2*np.cos(a)
            bowl = 17*np.exp(-((y-203)/29)**2)*np.maximum(0,s*np.sin(a))**4
            ear.append(np.stack((s*(x+.59*dz-bowl)+w*np.sin(a),y+0*a,(d+e)/2+dz),-1))
        q = grid_tris(np.array(ear),True,wrap_u=True)
        p.add('ear',p.world(q),np.stack((220+q[...,2],445+q[...,1]),-1)/1024)
    for x0,y0,d in [(130,191,271),(120,218,261)]:
        H.hoop(H.local(p.world((-x0,y0,d))),.011,.0039,count=12,axis=(1,2.6,-.95),mat='Gold')

    def solid(name,path,radii,normal,mat):
        q,_=sweep(p.world(path),round_profile(10),normal,scale=np.array(radii)*p.scale)
        p.add(name,q,mat=mat)
    for s in (-1,1):
        # A slanted root follows the lip seam in both projections.
        theta = np.arange(12)*np.pi/6
        tooth = []
        for y,x,d,w,r,k in [(227,55,126,.6,.6,0),(229,55,126,3,3,0),
                             (237,55,125,6,7,1),(247,54,124,9,12,3),
                             (256,54,125,12,16,5),(265,53,126,14,20,6),
                             (269,51,128,13,20,6),(271,48,136,1,1,0)]:
            tooth.append(np.stack((s*x+w*np.sin(theta),y-k*np.cos(theta)+s*k*.32*np.sin(theta),
                                   d-r*np.cos(theta)),-1))
        p.add('tusk',grid_tris(p.world(tooth),True,wrap_u=True),mat='Ivory')
        solid('brow',[(s*x,y,d) for x,y,d in [(10,184,104),(14,183,104),(24,180,111),
              (45,170,125),(62,160,135),(68,163,141),(74,168,149)]],
              [(6,5),(8,7),(9,9),(11,11),(11,11),(9,9),(2,3)],(s*.55,0,1),'Dark')

    p.volume('cap',[(61,-32,32,185,259),(74,-63,63,142,300),(103,-94,94,111,333),
             (127,-98,98,114,345,22),(157,-97,97,160,350,47),(184,-94,94,191,350,61),
             (218,-77,77,234,341,38),(252,-56,56,264,327),(282,-38,38,277,315)],
             n=20, mode=(18,734))
    for a in p.atlas:
        a.paste((163,168,42),(0,0,23,23))
        a.paste((74,42,30),(708,638,739,664))
        a.paste((46,28,24),(0,720,36,750))
    def tuft(path,width,depth,normal,shade=1):
        # Transport a cross-section along the curve without reversing
        # its axis where the lock curls down across the forehead.
        from kit import spline
        t = np.linspace(0,1,7)
        c = p.world(spline(path,t))
        tangent = np.gradient(c,axis=0)
        axis = [np.asarray(normal,float)]
        for i in range(len(t)):
            v = tangent[i]/np.linalg.norm(tangent[i])
            b = axis[-1]-v*(axis[-1]@v)
            axis.append(b/np.linalg.norm(b))
        env = np.array([.20,.78,.98,1,.86,.56,.035])
        q,_ = sweep(c,round_profile(6),axis[1:],scale=env[:,None]*[width*p.scale,depth*p.scale])
        uv = np.broadcast_to([722,650],q.shape[:2]+(2,))
        p.add('lock',q,uv/1024,tint=shade*.47)
    # Swept fringe and ledges along each temple.
    for s in (-1,1):
        def side(path,w,h,t=1):
            tuft([(s*x,y,d) for x,y,d in path],w,h,(s,0,.14),t)
        side([(63,93,250),(82,97,204),(87,111,169),(72,132,142)],20,15)
        side([(62,89,286),(81,95,240),(86,108,195),(73,118,203)],18,13)
        side([(69,93,280),(85,112,241),(90,132,207),(83,148,182)],19,14)
        side([(76,114,276),(91,131,244),(94,151,222),(87,169,198)],17,12)
        side([(78,135,274),(91,148,249),(92,164,231),(85,184,215)],13,11,.8)
        for j in range(3):
            d=269+j*20
            side([(68,111,d-10),(88-j*6,161,d+5),(68-j*8,205,d+6),
                  (44-j*9,272-j*12,d+19)],22,16,.75)
        side([(66,88,286),(94,108,292),(101,143,294),(97,170,293)],16,13)
        side([(59,85,285),(80,96,307),(92,123,327),(94,166,344)],18,15)
        side([(42,90,284),(64,103,329),(73,133,356),(70,178,373)],20,16)
        side([(62,91,278),(86,100,274),(97,121,259),(98,143,232)],16,14)
        for j in range(3):
            a=s*(.23+j*.47)
            tuft([(0,88,277),(s*(24+j*21),139,326-j*10),(s*(21+j*18),210,349-j*14),
                  (s*(14+j*16),296-j*12,305+j*5)],23,17,(np.sin(a),0,-np.cos(a)),.76)
    # Radial layers overlap the rear of the cap.
    for j in range(-2,3):
        tuft([(26,87,276),(j*22,78,313-5*abs(j)),(j*33,111,359-9*abs(j)),
              (j*36,186-17*abs(j),367-11*abs(j))],31,21,(j*.4,.45,-1))
    # Each sweep grows from the part and opens toward its tip.
    for path,w,h in [
        ([(48,86,283),(8,65,244),(-46,66,195),(-93,104,163)],27,20),
        ([(45,83,285),(-12,64,262),(-62,80,234),(-99,131,207)],26,19),
        ([(52,88,285),(38,61,226),(14,63,177),(-39,83,126)],25,20),
        ([(59,89,287),(71,73,242),(70,77,187),(49,102,140)],25,18),
        ([(34,90,288),(-30,61,264),(-73,79,231),(-98,112,184)],24,18),
        ([(30,89,288),(-28,75,304),(-72,97,308),(-94,153,300)],23,19),
        ([(42,90,282),(22,63,253),(-4,45,222),(-34,34,191)],23,15),
        ([(46,87,285),(11,64,237),(-28,56,189),(-57,51,161)],23,17),
        ([(42,85,280),(-2,74,211),(-41,71,159),(-61,64,125)],24,17),
        ([(51,84,273),(-6,77,185),(-57,91,146),(-87,122,140)],22,17),
        ([(48,86,256),(-14,81,164),(-57,97,131),(-84,135,132)],20,16),
        ([(53,87,253),(1,82,167),(-53,98,117),(-69,130,108)],21,17),
        ([(55,90,242),(14,85,154),(-26,104,119),(-42,137,107)],21,18),
        ([(60,90,231),(32,85,155),(1,105,122),(-17,139,109)],19,18),
        ([(60,90,231),(55,90,168),(36,113,126),(12,143,113)],22,18),
        ([(63,92,243),(78,98,182),(72,119,149),(40,146,128)],21,17),
        ([(37,89,285),(38,65,299),(31,44,289),(12,31,267)],18,14),
        ([(46,96,280),(65,95,309),(74,83,324),(79,66,335)],15,13),
        ([(39,94,280),(53,91,324),(62,99,349),(70,117,365)],18,15)]:
        tuft(path,w,h,(0,1,.4))
    p.finish()
    return H
