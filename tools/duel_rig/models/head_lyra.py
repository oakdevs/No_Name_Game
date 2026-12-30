"""Lyra. Sections and locks use the 430 px side survey, x positive to her left."""
import numpy as np
from PIL import Image
from parts_profile import Profile, HERE, pick
from kit import frames, spline, grid_tris, round_profile, corner_normals
from parts_finery import hoops
from parts_hair import plait
from hair_paint import ribbons


def build_head(F, H):
    start = len(F.M.parts)
    scale = H.s*.00130
    reg = [(0, 0), (429, 429)]
    p = Profile(F.M, 'lyra', (215, 335, .67), (177, 223), H.place((0, .879, 0)) - [0,0,.017], scale,
              (251, 180, 133), (125, 51, 22), (reg, reg))
    p.face([
        (94, 26, 181, 181, 187, 204, 220, 261),
        (104, 49, 160, 160, 166, 183, 211, 281),
        (120, 56, 146, 146, 152, 171, 209, 286),
        (143, 58, 143, 143, 149, 168, 210, 283),
        (154, 58, 142, 143, 150, 167, 208, 280),
        (162, 58, 143, 144, 151, 170, 208, 277),
        (168, 58, 145, 151, 159, 176, 208, 274),
        (177, 58, 146, 153, 162, 179, 209, 271),
        (184, 57, 144, 152, 159, 177, 209, 269),
        (190, 56, 140, 148, 154, 173, 209, 266),
        (196, 55, 135, 144, 150, 172, 208, 262),
        (201, 54, 130, 143, 150, 172, 207, 257),
        (204, 53, 130, 142, 149, 171, 206, 254),
        (208, 52, 133, 142, 148, 170, 205, 250),
        (211, 50, 138, 142, 148, 169, 204, 246),
        (215, 48, 139, 141, 147, 168, 202, 239),
        (221, 45, 136, 138, 145, 167, 199, 231),
        (224, 43, 137, 139, 146, 166, 197, 225),
        (226, 42, 140, 141, 147, 165, 196, 222),
        (229, 40, 139, 140, 146, 164, 193, 216),
        (232, 37, 140, 142, 147, 164, 191, 210),
        (236, 33, 144, 145, 149, 164, 187, 205),
        (240, 30, 145, 146, 151, 163, 182, 199),
        (246, 23, 144, 145, 150, 161, 175, 191),
        (251, 16, 145, 146, 150, 158, 166, 179),
        (255, 7, 148, 149, 151, 155, 160, 168),
        (256, 3, 152, 152, 153, 155, 157, 160),
        (256.4, .3, 155, 155, 155, 155, 156, 156)],
        [(240, 23), (285, 54), (300, 69), (316, 82), (332, 85), (352, 78), (378, 69), (400, 61), (420, 46), (432, 30), (444, 12), (451, 0)],
        (207, 7, 5, 3), [(140, 14), (180, 7), (203, 7), (215, 8), (230, 10)], (225, 19, 1),
        exceptions = [[(185, 240), (263, 240), (243, 275), (222, 303), (218, 330), (228, 353), (212, 349), (193, 329), (189, 307)],
                    [(115, 245), (216, 245), (181, 286), (151, 304), (130, 320), (110, 322)],
                    [(251, 235), (323, 235), (317, 341), (293, 317), (273, 293)]])
    # Share one painted face across all views. Keep the iris on a shallow
    # plane and turn the outer lid sharply back into the temple.
    face = F.M.parts[start]
    P = face['P']
    X, Y, D = ((P-p.origin)/[scale,-scale,-scale]+[0,177,223]).transpose(2,0,1)
    x = abs(X)
    brow = np.interp(x, [0, 9, 22, 34, 43, 50, 58], [143, 146, 151, 154, 166, 184, 208])
    lid = np.interp(x, [0, 9, 16, 27, 36, 43, 50, 58], [146, 151, 153, 156, 159, 168, 183, 209])
    target = brow+(lid-brow)*np.clip((Y-162)/8,0,1)
    strength = np.interp(Y,[120,143,162,170,184,196],[0,1,1,1,1,0])
    strength *= np.clip(x/8,0,1)*np.clip((209-D)/7,0,1)
    P[...,2] -= scale*(target-D)*strength
    # Round the cheeks and shorten the lower jaw below the mouth.
    P[...,0] += X*scale*np.interp(Y,[165,199,222,246,257],[0,.084,.033,-.025,0])
    P[...,1] += scale*np.interp(Y,[205,226,255],[0,0,3])
    face['N'] = corner_normals(P,100)
    # Lower the open pupil slightly, preserving the lash ends.
    yy, xx = np.mgrid[300:395, :384]
    radius = abs(xx-192)
    shift = 3*np.clip((23-abs(radius-41))/10,0,1)*np.clip((22-abs(yy-361))/10,0,1)
    p.atlas[0].paste(Image.fromarray(pick(np.asarray(p.atlas[0],float), yy-shift, xx).astype('uint8')), (0,300))
    # Continue the painted arch beyond the hair mask at the outer temple.
    rows, cols = np.mgrid[310:350, :384]
    u = abs(cols-192)
    center = 323.8 + .016*(u-58)**2
    width = np.interp(u,[46,56,61,75],[5.1,4.6,4,0])
    mix = np.clip((u-43)/6,0,1)*np.clip((75-u)/2,0,1)
    edge = abs(rows-center)-width
    tone = np.array([65,28,15])+np.clip(-edge/2,0,1)[...,None]*[48,25,9]
    layer = np.asarray(p.atlas[0],float)[310:350,:384]
    # Fade out fragments of the original arch above the new outer curve.
    erase = np.clip((u-49)/5,0,1)*np.clip((337-rows)/5,0,1)
    layer = layer+(p.skin-layer)*erase[...,None]
    arch = layer+(tone-layer)*(mix*np.clip(.65-edge,0,1))[...,None]
    p.atlas[0].paste(Image.fromarray(arch.astype('uint8')), (0,310))
    # The fringe in the front sheet covers one eyebrow. Recover that area
    # from the exposed brow in the same expression, fading before the lid.
    rows, cols = np.mgrid[265:355, 100:192]
    blend = np.clip((357-rows)/7,0,1)*np.clip((189-cols)/9,0,1)
    for tile in p.atlas:
        data = np.array(tile, float)
        patch = data[rows,cols]+(data[rows,384-cols]-data[rows,cols])*blend[...,None]
        tile.paste(Image.fromarray(patch.astype('uint8')), (100,265))
    # The relaxed expression on the body sheet has a raised corner and
    # visible upper teeth. Paint in face UV space before saving all four fields.
    rows,cols = np.mgrid[398:459,142:243]
    lip = np.array(p.atlas[0],float)[398:459,142:243]
    u = (cols-192)/43
    t = np.clip(1-u*u,0,1)
    seam = 423-8*u*u-1.5*u
    erase = np.clip((48-abs(cols-192))/6,0,1)*np.clip((rows-409)/6,0,1)
    lip += (p.skin-lip)*erase[...,None]
    def stroke(layer,top,bottom,tone):
        a = np.clip(np.minimum(rows-top,bottom-rows)+.5,0,1)*np.clip(t*13,0,1)
        return layer+(np.asarray(tone)-layer)*a[...,None]
    lip = stroke(lip,seam-5*t,seam+20*t,[212,105,66])
    lip = stroke(lip,seam-2*t**.3,seam+15*t**.82,[77,29,20])
    lip = stroke(lip,seam+.7,seam+12*t,[255,247,222])
    p.atlas[0].paste(Image.fromarray(lip.astype('uint8')),(142,398))
    p.neck(.033, .037, .004, .848, .948)
    p.paint(lambda r, g, b:(r>g*1.44)&(g>b*1.32),
            lambda r, g, b:(r>112)&(r>g*1.14)&(g>b*1.2)&(g<r*.8))
    # Keep the rim skin-coloured where the painting meets the hair.
    for tile in p.atlas:
        ear = np.array(tile.crop((400, 545, 620, 745)), float)
        Y, X = np.mgrid[100:300, 180:400]
        alpha = np.clip((X-220+(Y-190)*.23)/6, 0, 1)*np.clip((215-Y)/5, 0, 1)
        ear = p.skin+(ear-p.skin)*alpha[..., None]
        tile.paste(Image.fromarray(ear.astype('uint8')), (400, 545))
    p.ears([(177, 54, 3, 229, 242), (180, 59, 7, 222, 250), (186, 62, 10, 217, 254),
            (193, 62, 11, 215, 254), (203, 61, 11, 212, 249), (211, 59, 10, 211, 240),
            (217, 58, 7, 214, 232), (220, 57, 3, 218, 226)])
    hoops(H, r=.0145, w=.0033, at_=H.local(p.world((68, 214, 226))), turn=.63)

    # Continuous crown. Lay the seam under the bangs, carry the back painting
    # around the occiput and feather into the temple before the ear.
    rows = [(49, 0, 215, 215), (59, 45, 203, 267), (76, 69, 199, 297), (98, 79, 160, 318),
          (116, 86, 151, 327), (135, 88, 164, 332), (153, 89, 194, 332),
          (172, 88, 215, 330), (190, 84, 237, 323), (211, 85, 237, 311),
          (231, 74, 232, 299), (247, 62, 226, 282), (258, 48, 223, 267), (264, 25, 230, 253), (266, 0, 240, 240)]
    a = np.linspace(0, 2*np.pi, 29)
    y, w, b, h = np.array(rows).T[:, :, None]
    x = w*np.sin(a)-np.clip((y-215)*.7, 0, 36)
    d = b+(h-b)*(.5-.5*np.cos(a))
    # Limit the underside at the collar in the pitched head pose.
    # The clip plane rises towards the face and blends into the nape.
    def nape(y, d):
        limit = 237+.56*(d-223)
        return y-np.logaddexp(0, (y-limit)/4)*4

    G = np.stack([x, nape(y, d), d], -1)
    u, v = np.meshgrid(np.linspace(8, 1016, len(a)), np.linspace(772, 1018, len(G)))
    Y, X = np.mgrid[768:1024, :1024]
    x, y, d = pick(G, (Y-772)*(len(G)-1)/246, (X-8)*28/1008).transpose(2, 0, 1)
    back = np.asarray(Image.open(HERE/'drawn/back_lyra.png'), float)
    r, g, b = back.transpose(2, 0, 1)
    back = np.where(((r>1.38*g)&(g>1.16*b))[..., None], back, p.hair)
    rear = pick(back, 115+(y-134)*.747, 153-x*.78)
    side = pick(p.clean, y, d)
    # Fade to warm underpaint beneath the lifted roots.
    shade = np.clip((237-d)/32, 0, 1)[..., None]
    side = side+(np.array([119, 46, 17])-side)*shade
    mix = np.clip((np.cos((X-8)*2*np.pi/1008)+.85)/.55, 0, 1)[..., None]
    patch = Image.fromarray(np.uint8(rear+(side-rear)*mix))
    for atlas in p.atlas:
        atlas.paste(patch, (0, 768))
    p.add('crown', grid_tris(p.world(G), True), grid_tris(np.stack((u, v), -1), True)/1024)

    red = ('#69250e', '#a13c12', '#ed914d', '#a04018')
    dark = ('#451509', '#813210', '#c05d26', '#61200b')
    gold = ('#762710', '#b94e1e', '#ffa652', '#ffbb62')
    ribbons(F.picture('lyra_hair.png'), [red, dark, red, dark, red, red, gold, gold], shine=.78, dark=.76)

    def lock(points, normal=(0, 0, 1), strip=0, depth=.8, n=13, k=7, hanging=False):
        # Radius is traced at each control point. Keep the pigment following
        # the local binormal even where the ends double back.
        t = np.linspace(0, 1, n)
        q = spline(np.array(points, float), t)
        c = p.world(q[:, :3])
        _, N, B = frames(c, normal)
        u, v = round_profile(k).T
        r = np.maximum(q[:, 3], .24)*scale
        D = B[:, None]*u[None, :, None]+N[:, None]*v[None, :, None]*depth
        P = c[:, None]+D*r[:, None, None]
        if not hanging and points[0][1] >= 190:
            low = 177+(p.origin[1]-P[..., 1])/scale
            rear = 223+(p.origin[2]-P[..., 2])/scale
            P[..., 1] += (low-nape(low, rear))*scale
        uv = np.stack(np.broadcast_arrays((strip+.5+.47*u)/8, .01+.98*t[:, None]), -1)
        tri = lambda z: grid_tris(z, wrap_u=True)
        T = tri(P)
        reverse = (np.cross(T[:, 1]-T[:, 0], T[:, 2]-T[:, 0])*tri(D).mean(1)).sum()<0
        order = slice(None, None, -1 if reverse else 1)
        T = T[:, order]
        region = 'dyn:hairbraid0' if hanging else 'head'
        share = np.full(T.shape[:2], .95) if hanging else None
        F.M.add('lock', region, 'Hair', T, corner_normals(T, 110), tri(uv)[:, order], share=share, ao=.32)

    # Cowlick, three flipped layers, long fringe, central hook.
    lock([(25, 91, 232, 6), (33, 68, 257, 15), (35, 45, 271, 15), (24, 24, 256, 11),
          (0, 20, 225, 8), (-29, 27, 202, 7), (-45, 40, 195, 5), (-38, 51, 199, .3)], (.67, 0, .74), 0, 1, 24, 8)
    lock([(31, 103, 214, 6), (16, 79, 188, 20), (-14, 72, 157, 19), (-53, 78, 135, 17),
          (-76, 82, 119, 13), (-98, 69, 108, 8), (-95, 43, 124, .2)], strip=6, n=21)
    lock([(29, 98, 190, 4), (1, 97, 159, 20), (-41, 117, 139, 23), (-87, 142, 108, 17),
          (-114, 145, 92, 10), (-131, 132, 90, 5), (-132, 119, 98, .2)], strip=7, n=20)
    lock([(-27,107,159,9), (-59,126,141,15), (-76,155,130,13),
          (-80,184,119,7), (-71,207,124,4), (-59,221,131,2.5),
          (-54,230,121,.2)], strip=2, n=18)
    lock([(28, 103, 200, 14), (-5, 111, 165, 23), (-46, 103, 153, 17), (-80, 123, 198, 17),
          (-95, 152, 244, 16), (-99, 179, 275, 9), (-86, 211, 287, .2)], strip=0, n=21)
    lock([(29, 96, 171, 11), (13, 110, 154, 16), (-2, 128, 141, 14), (-7, 148, 137, 10),
          (-4, 162, 141, 6), (7, 172, 150, .2)], strip=2, n=17)
    lock([(26,91,211,3), (43,111,173,21), (68,138,193,21), (90,150,232,19),
          (98,168,261,14), (96,192,284,8), (81,215,285,.3)], (1,0,0),0,.84,21)
    lock([(29, 101, 230, 8), (21, 73, 215, 22), (-12, 65, 191, 20), (-53, 86, 162, 17),
          (-71, 109, 174, 14), (-74, 145, 217, .4)], (.1, .85, .51), 2, 1.23, 17)
    lock([(32, 108, 222, 2), (28, 78, 226, 19), (14, 54, 205, 21), (-17, 50, 174, 19),
          (-49, 66, 148, 13), (-74, 82, 132, .2)], (1, .15, 0), 0, 1, 15)
    lock([(19, 87, 215, 2), (-34, 80, 196, 14), (-70, 95, 194, 18),
          (-90, 119, 216, 18), (-93, 149, 246, 11), (-92, 175, 272, .3)], (-1,.65,.38), 2, .95, 20)
    lock([(27, 91, 208, 1), (44, 88, 190, 10), (64, 96, 177, 17),
          (82, 116, 197, 20), (98, 133, 234, 13), (105, 150, 267, 7), (102, 165, 282, .3)], (1,.45,.36), 0, .98, 20)
    # Fan away from a common root beneath the high curl.
    for s in (1, -1):
        lock([(24, 93, 201, 1), (45*s, 88, 214, 14), (65*s, 81, 245, 19),
              (78*s, 96, 276, 17), (80*s, 122, 296, 9), (83*s, 149, 300, .3)], (s,0,0), 2, .89, 13, 6)
        side = (s, 0, 0)
        lock([(53*s, 151, 214, 8), (57*s, 175, 209, 11), (56*s, 192, 199, 10), (49*s, 207, 189, 7),
              (46*s, 224, 191, 4), (48*s, 233, 201, .3)], side, 2, .83, 15)
        lock([(40*s, 97, 223, 6), (63*s, 120, 219, 22), (81*s, 145, 244, 20), (88*s, 171, 277, 16),
              (84*s, 207, 291, 10), (73*s, 231, 288, .2)], side, 0, .88, 18)
        lock([(24*s, 96, 227, 6), (66*s, 99, 238, 22), (85*s, 126, 272, 19), (83*s, 147, 312, 14),
              (73*s, 185, 328, 9), (58*s, 212, 316, .2)], side, 2, .9, 18)
        lock([(23*s, 97, 230, 5), (42*s, 81, 258, 17), (53*s, 99, 302, 18), (53*s, 127, 331, 13),
              (51*s, 151, 336, 7), (47*s, 168, 328, .3)], side, 4, .9, 17)
        lock([(74*s, 172, 266, 14), (82*s, 201, 278, 17), (68*s, 229, 279, 14), (59*s, 250, 267, 9), (65*s, 260, 249, .2)], side, 1, .9)
    lock([(61, 193, 298, 11), (36, 228, 289, 17), (-8, 246, 271, 14), (-49, 242, 253, 12), (-72, 236, 226, 2)], (0, 0, -1), 1)
    lock([(-48, 203, 293, 10), (-68, 227, 268, 18), (-77, 233, 248, 16), (-81, 239, 232, 12), (-84, 240, 214, 1)], (-1, 0, 0), 1)
    B = lambda *q: H.local(np.array(q))
    plait(H, [B(-.084, .912, -.014), B(-.099, .874, .031), B(-.103, .837, .085), B(-.101, .789, .109)],
          .040, count = 2, region='dyn:hairbraid0', fall=(B(0, .900, 0)[1], B(0, .845, 0)[1]),
          taper = .86, tie=('Gold', .030), tail=0, strip=(0, 2, 4, 5), steps=7, sides=7)

    # Centre the brush on the ferrule axis in world space.
    core = np.array([[-92,890,9,12],[-101,842,77,20],[-102,816,99,19],
                     [-101,792,108,17],[-101,780,113,14]])
    path = (core[:,:3]*.001-p.origin)/[scale,-scale,-scale]+[0,177,223]
    lock(np.column_stack((path,core[:,3])),strip=1,n=9,k=7,hanging=True)
    tuft = np.array([[-101,783,112,13],[-101,768,119,18],[-102,748,127,25],
                     [-100,724,128,21],[-93,704,120,14],[-83,694,106,6],
                     [-75,698,95,.2]])
    path = (tuft[:,:3]*.001-p.origin)/[scale,-scale,-scale]+[0,177,223]
    lock(np.column_stack((path,tuft[:,3])),strip=2,depth=.94,n=20,k=10,hanging=True)

    # Repeat the ribbon island unchanged in all four tiles. The shared
    # material keeps the expression transform on a single draw surface.
    strip = Image.open(F.picture('lyra_hair.png')).resize((608, 512), Image.Resampling.LANCZOS)
    for tile in p.atlas:
        tile.paste(strip, (400, 12))
    for part in F.M.parts[start:]:
        if part['mat'] == 'Hair':
            part['mat'] = 'Skin'
            part['uv'] = (part['uv']*[608, 512]+[400, 12])/1024
    # Compensate for the face material's emission in the copper midtones.
    for tile in p.atlas:
        rgb = np.array(tile, float)
        rgb[12:524, 400:1008] *= [.97, .92, .89]
        rgb[50:515, :384] = np.clip((rgb[50:515, :384]-165)*1.06+161, 0, 255)
        tile.paste(Image.fromarray(rgb.astype('uint8')))
    p.finish()
