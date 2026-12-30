"""Lavender mane and portrait sections measured on a 430 px side view."""
import numpy as np
from PIL import Image, ImageFilter
from parts_profile import Profile
from kit import spline, frames, grid_tris


def build_head(F, H):
    unit = H.s * .103 / 108
    origin = np.array(H.place((0, .879, 0))) + [0, .032*H.s, .008*H.s]
    identity = [(0, 0), (429, 429)]
    p = Profile(F.M, F.key, (234, 375, 108/122), (182, 198), origin, unit,
                (251, 185, 135), (112, 84, 111), (identity, identity))
    # Use the unobstructed brow on both sides. Keep the original asymmetric
    # mouths and the small cheek marks below the eyes.
    sheet = np.array(p.sheet)
    for i in range(4):
        cell = sheet[:,384*i:384*(i+1)]
        cell[:390,146:234] = cell[:390,322:234:-1]
    p.sheet = Image.fromarray(sheet)
    p.face([
        (51,30,163,163,167,180,201,245),
        (78,64,122,122,136,155,205,287),
        (105,76,111,111,120,148,206,305),
        (126,79,106,107,116,145,207,311),
        (149,79,101,103,122,160,209,313),
        (164,78,100,104,121,156,210,311),
        (172,77,102,106,123,155,210,307),
        (181,76,106,108,126,155,209,304),
        (195,75,101,107,122,151,207,294),
        (206,73,93,107,116,143,205,283),
        (221,70,82,105,116,142,203,260),
        (224,69,84,104,116,142,203,255),
        (228,68,90,104,116,142,202,247),
        (232,67,98,103,115,142,201,238),
        (243,62,98,100,114,142,198,212),
        (247,60,103,105,115,143,197,208),
        (251,58,104,105,115,143,196,204),
        (254,55,103,104,116,145,194,200),
        (259,50,110,110,119,146,187,192),
        (265,44,109,110,119,144,171,177),
        (274,35,106,107,116,135,150,155),
        (282,26,106,107,113,122,133,137),
        (287,18,108,109,112,117,122,126),
        (290,8,112,112,113,115,117,119),
        (290.6,1,114,114,114,115,115,116)],
        [(290,0),(318,38),(338,67),(354,82),(381,79),(399,71),
         (425,67),(450,54),(480,26),(497,0)],
        (227,8,5,3), [(160,12),(184,6),(219,6),(228,7),(238,12)], (247,23,1),
        [[(212,314),(219,355),(239,358),(259,314)],[(252,280),(279,328),(330,322),(330,270)]])
    p.neck(.047*H.s,.045*H.s,origin[2]-.046*H.s,origin[1]-.215*H.s,origin[1]-.038*H.s)
    p.paint(lambda r,g,b:(b>g+6)&(r>g+5), lambda r,g,b:(g>b+12)&(r>g+25))
    p.ears([(177,79,3,218,228),(181,82,8,212,238),(192,83,11,206,245),
            (204,82,11,203,244),(216,79,10,201,236),(230,76,8,202,222),
            (235,75,4,208,216)], n=10)

    # Longitudinal brush bands follow each curl through the turn at its tip.
    y,x = np.mgrid[:512,:256]
    u,v = (x-128)/119, y/512
    q = u + .09*np.sin(7*v)*(1-u*u)
    light = .88-.60*q*q+.14*np.exp(-((q+.25)/.27)**2)
    light += .04*np.cos(17*q+v*4)+.018*np.sin(35*q-v*7)
    light *= .78+.22*np.sin(np.pi*v)+.09*np.sin(3*np.pi*v)
    rgb = (57,35,61)+np.clip(light,0,1)[...,None]*[195,191,170]
    Image.fromarray(rgb.astype('uint8')).save(F.picture(F.key+'_hair.png'))

    # Recess the painted crown under the roots, leaving the ears free.
    p.volume('crown', [(30,-30,30,147,245),(53,-74,74,105,286),
        (88,-99,99,104,316),(111,-104,104,96,327,15),
        (138,-102,102,103,333,52),(169,-94,94,169,338,50),
        (192,-86,86,229,343),(214,-73,73,250,341),
        (240,-52,52,278,333),(259,-29,29,297,324),(268,-10,10,305,314)],
        n=16, tint=.93, chain='hair0')
    # The slight lift at the outer corners of the smile is especially
    # visible edge on. Keep the effort and pain tiles in their own poses.
    for i, atlas in enumerate(p.atlas):
        patch = atlas.crop((0,0,384,710))
        if i==0:
            # Compress the eye toward the lash, lifting the outside corner.
            data = np.array(patch)
            yy,xx = np.mgrid[349:378,:384]
            f = np.clip((np.abs(xx-192)-17)/44,0,1)
            row = 359+(yy-359)*1.11+3*f-1
            low = np.floor(row).astype(int)
            t = (row-low)[...,None]
            data[349:378] = data[low,xx]*(1-t)+data[low+1,xx]*t
            patch = Image.fromarray(data)
        if i in (1,2):
            # Round the lower lip and deepen the shadow under the shouting mouth.
            data = np.array(patch)
            yy,xx = np.mgrid[408:470,:384]
            pull = (5 if i==2 else 2)*np.exp(-((yy-445)/13)**2-((xx-192)/33)**4)
            row = yy-pull
            low = np.floor(row).astype(int)
            mix = (row-low)[...,None]
            data[408:470] = data[low,xx]*(1-mix)+data[low+1,xx]*mix
            patch = Image.fromarray(data)
        if i in (0,3):
            data = np.array(patch)
            x = np.arange(384)
            offset = np.minimum(3., 2.8*((x-192)/28)**2)
            row = np.arange(418,443)[:,None]+offset.astype(int)
            f = (offset % 1)[:,None]
            data[418:443] = (1-f)*data[row,x]+f*data[row+1,x]
            patch = Image.fromarray(data)
        atlas.paste(patch.filter(ImageFilter.UnsharpMask(1.4,90,4)))
    p.finish()

    def wave(path, normal, width, depth, value=1, steps=13, fall=False):
        t = np.linspace(0,1,steps-3)
        c = p.world(spline(np.array(path,float),t))
        tangent,n,b = frames(c,normal)
        # Transport the initial frame through turns that point at the camera.
        for j in range(1,len(c) if fall else 1):
            v = n[j-1]-tangent[j]*np.dot(n[j-1],tangent[j])
            n[j] = v/np.linalg.norm(v)
        b = np.cross(tangent,n)
        radius = np.interp(t,[0,.16,.36,.59,.77,.9,1],[.02,.79,1,.94,.67,.36,.002])
        count = 5 if fall else 8 if normal==(0,0,1) else 6
        a = np.arange(count)*2*np.pi/count
        side = np.sin(a)
        offset = width*side[None,:,None]*b[:,None]+depth*np.cos(a)[None,:,None]*n[:,None]
        ring = c[:,None]+offset*(unit*radius[:,None,None])
        uv = np.stack(np.broadcast_arrays(.5+.485*side,.012+.976*t[:,None]),-1)
        tri = grid_tris(ring,False,wrap_u=True)
        tex = grid_tris(uv,False,wrap_u=True)
        # Carry the normal through the bend, even at tight inner turns.
        radial = np.sin(a)[None,:,None]*b[:,None]/width+np.cos(a)[None,:,None]*n[:,None]/depth
        radial /= np.linalg.norm(radial,axis=-1,keepdims=True)
        norm = grid_tris(radial,False,wrap_u=True)
        args = {}
        if fall:
            h = np.clip((H.place((0,.80,0))[1]-tri[...,1])/(.11*H.s),0,1)
            args['share'] = h*h*(3-2*h)
        F.add('wave','dyn:hair0' if fall else 'head','Hair',tri,norm,
              tex,np.full_like(tri,value),ao=.18,**args)
    # The side sweeps turn out above the ear, then curl back over the cape.
    for s in (-1,1):
        def side(path,w,h,value=1,steps=14,fall=False):
            wave([(s*x,y,d) for x,y,d in path],(s,0,0),w,h,value,steps,fall)
        side([(12,91,145),(32,54,167),(32,54,221),(24,64,280),(31,91,305)],28,35,1.08)
        side([(23,100,116),(56,78,169),(66,69,241),(68,80,299),(56,138,340)],30,31,1.02)
        side([(42,108,150),(85,86,186),(98,88,243),(103,115,299),(105,138,335),
              (115,150,359),(117,149,380),(116,130,390)],27,30,1.05,22)
        side([(65,121,179),(89,143,242),(93,163,288),(111,193,335),(120,211,371),
              (122,240,390),(121,272,381)],23,27,.95,18,True)
        side([(64,150,238),(78,197,269),(89,231,305),(108,253,350),
              (115,290,372),(113,302,397)],26,30,.86,17,True)
        side([(59,175,239),(89,219,268),(114,243,318),(108,277,354),
              (103,308,365),(110,347,335),(124,376,355)],24,25,1.02,20,True)
        side([(47,192,236),(76,236,247),(99,262,280),(108,283,308),
              (121,317,292),(116,329,255)],23,25,.96,17,True)
        side([(49,95,129),(84,85,176),(109,114,227),(115,139,285),
              (120,161,317)],23,23,1.06)
        side([(33,108,152),(85,118,178),(108,150,206),(115,170,262),
              (118,188,296),(115,218,319)],20,21,1.04,17)
        side([(57,122,164),(80,154,201),(85,191,203),(79,215,194),(68,229,182)],13,15,.97,13)
        side([(34,111,154),(60,87,179),(87,73,211),(101,86,263),
              (113,111,293),(118,129,314)],23,26,1.10,16)
    # Stagger the crests and turns along the nape.
    for i in range(-2,3):
        x = i*36
        k = abs(i)
        wave([(x*.32,50,194),(x*.85-14,70+9*k,291),(x+15,148+14*i,339),
              (x-17,220+17*i,352),(x+17-6*i,274+14*i,379),(x-11+9*i,323-12*k,394),
              (x+22-9*i,385-32*k,379+6*k)],(i*.35,0,-1),35,32,.79+.045*k,22,True)
    for s in (-1,1):
        wave([(35*s,48,202),(42*s-24,58,284),(53*s-31,108,335),(42*s-9,162,366),
              (46*s+23,207,382),(47*s+36,251,379),(42*s+24,290,355)],
             (s*.55,0,-1),35,28,.96,16,True)
    wave([(-26,57,217),(-34,46,271),(-22,72,323),(14,106,354),
          (61,125,349),(102,120,324),(117,101,305)],
         (.1,.45,-1),28,23,1.01,15,True)
    # Front paths in expression-sheet pixels, with profile depth as third coordinate.
    def fore(path,w,h,value=1,steps=14):
        wave([((x-234)*p.ratio,182+(y-375)*p.ratio,d) for x,y,d in path],
             (0,0,1),w,h,value,steps)

    fore([(265,294,144),(283,229,164),(262,199,213),(209,207,258),(166,237,289),(144,272,307)],27,34,1.1,21)
    fore([(265,301,129),(273,251,122),(254,221,147),(212,217,178),(157,248,194)],31,31,1.12,20)
    fore([(268,301,125),(252,248,108),(211,230,103),(163,243,100),(119,263,106),
          (86,253,108),(74,227,109)],26,22,1.15,22)
    fore([(269,300,122),(242,274,102),(207,285,84),(164,319,65),(116,338,62),
          (84,370,58),(81,400,59),(92,417,70)],26,21,1.12,23)
    fore([(268,300,117),(244,267,94),(209,279,78),(158,311,67),(112,322,66)],16,14,1.16,16)
    fore([(268,299,116),(245,278,101),(235,315,92),(210,355,109)],10,9,1.07,15)
    fore([(268,300,125),(300,257,132),(331,266,159),(352,311,211),(378,317,265)],21,24,1.17,19)
    fore([(218,261,149),(164,296,132),(106,322,156),(62,333,189),(35,353,219)],21,24,.96,15)
    fore([(171,309,175),(117,341,198),(75,368,224),(39,402,257),(30,447,286)],24,28,.91,15)
    for s in (-1,1):
        wave([(s*35,115,134),(s*51,104,157),(s*70,125,179),(s*79,165,183),
              (s*69,198,163)],(s,0,.36),14,13,1.07,17)
