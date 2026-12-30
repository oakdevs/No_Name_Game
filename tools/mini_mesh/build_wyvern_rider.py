"""Silver-haired lancer on the original two-legged wyvern.

Use the existing asset as the mount source. Subsequent builds can read their
own output: the new rider has a separate vertex-coloured primitive.
"""
from kit import *

NAME = 'mini_wyvern_rider'
PATH = os.path.join(UNITS, NAME + '.glb')


def read_mount(path):
    with open(path,'rb') as source:
        raw = source.read()
    size, = struct.unpack_from('<I',raw,12)
    doc, blob = json.loads(raw[20:20+size]), raw[28+size:]
    original = any(m['name']=='WSkin' for m in doc['materials'])

    def read(index):
        a = doc['accessors'][index]
        view = doc['bufferViews'][a['bufferView']]
        dtype = {5126:'<f4',5123:'<u2'}[a['componentType']]
        return np.frombuffer(blob,dtype,offset=view.get('byteOffset',0)+a.get('byteOffset',0),
                             count=view['byteLength']//np.dtype(dtype).itemsize).reshape(a['count'],-1)

    data, materials = {}, {}
    for part in doc['meshes'][0]['primitives']:
        mat = doc['materials'][part['material']]
        name = mat['name']
        if name in ('WSkin','Rider'):
            continue
        pbr = mat['pbrMetallicRoughness']
        rgb = np.array(pbr.get('baseColorFactor',[1]*3)[:3])
        if 'COLOR_0' in part['attributes']:
            rgb = read(part['attributes']['COLOR_0'])[0,:3]
        colour = '#%02x%02x%02x' % tuple(np.rint(255*(1.055*rgb**(1/2.4)-.055)).astype(int))
        materials[name] = colour,pbr['metallicFactor'],pbr['roughnessFactor'],0
        points, normals, uv = [read(part['attributes'][k]) for k in ('POSITION','NORMAL','TEXCOORD_0')]
        triangles = read(part['indices']).reshape(-1,3)
        if original and name in ('WLeather','WSteel','WOchre'):
            # Original tack and rider share materials. Identify whole triangle
            # islands by their bounding boxes, in thousandths of a unit.
            keep = np.zeros(len(triangles),bool)
            _, ids = np.unique(points.round(5),axis=0,return_inverse=True)
            corners = ids.ravel()[triangles]
            while len(todo := np.flatnonzero(corners[:,0]>=0)):
                group = np.zeros(len(triangles),bool)
                group[todo[0]] = True
                while True:
                    connected = np.isin(corners,corners[group]).any(axis=1)
                    if np.array_equal(group,connected):
                        break
                    group = connected
                corners[group] = -1
                v = points[triangles[group].ravel()]
                x,y,z = np.rint(v.min(0)*1000).astype(int)
                top = round(v[:,1].max()*1000)
                # Muzzle, breast harness, saddle, cantle and stirrup leathers.
                if ((z >= 210 and top < 850) or (name=='WLeather' and (top in (830,883) or z==-176))
                        or (name=='WOchre' and top in (784,793,862))):
                    keep[group] = True
            triangles = triangles[keep]
        used, indices = np.unique(triangles,return_inverse=True)
        data[name] = points[used],normals[used],uv[used],indices.ravel(),[colour]*len(used)
    return data, materials


mount, materials = read_mount(PATH)
floor = min(v[:,1].min() for v,*_ in mount.values())
for v,*_ in mount.values():
    v[:,1] -= floor


class Mounted(Figure):
    def write(self,path):
        # The board viewer wires COLOR_0 to every material if any one has it.
        # Give the mount constant vertex colours so that this and ordinary
        # glTF renderers both reproduce the original baseColorFactor.
        super().write(path)
        with open(path,'rb') as src:
            raw = src.read()
        size, = struct.unpack_from('<I',raw,12)
        doc = json.loads(raw[20:20+size])
        blob = bytearray(raw[28+size:])
        for p in doc['meshes'][0]['primitives']:
            attrs = p['attributes']
            if 'COLOR_0' in attrs:
                continue
            material = doc['materials'][p['material']]['pbrMetallicRoughness']
            rgba = material.pop('baseColorFactor')
            count = doc['accessors'][attrs['POSITION']]['count']
            attrs['COLOR_0'] = len(doc['accessors'])
            doc['accessors'].append(dict(bufferView=len(doc['bufferViews']),count=count,
                                         componentType=5126,type='VEC4'))
            doc['bufferViews'].append(dict(buffer=0,byteOffset=len(blob),byteLength=count*16,target=34962))
            blob.extend(struct.pack('<4f',*rgba)*count)
        doc['buffers'][0]['byteLength'] = len(blob)
        header = json.dumps(doc,separators=(',',':')).encode()
        header += b' '*(-len(header)%4)
        with open(path,'wb') as out:
            out.write(struct.pack('<4sIII4s',b'glTF',2,28+len(header)+len(blob),len(header),b'JSON'))
            out.write(header + struct.pack('<I4s',len(blob),b'BIN') + blob)

    def surfaces(self):
        return {**mount, **super().surfaces()}

materials['Rider'] = None,.10,.62,0
paints = {k:('Rider','#'+v) for k,v in dict(
    skin='f6b483', lip='793b33', dark='261c26', brow='573d43', white='fff8df', iris='b67222',
    hair='ead5de', shade='b89eb6', pearl='fff0df', fur='ffead2', under='cfb4a9',
    red='992138', wine='65182a', glove='302637', plate='484155', gold='fcb64b',
    bronze='be7225', blue='32bfff', ice='b8f4ff', blade='27273f').items()}
f = Mounted(NAME,materials,paints,source='tools/mini_mesh/build_wyvern_rider.py')

# The wyvern's spine runs between the knees, immediately behind the horns.
with f.at((0,.445,-.061),scale=.702):
    riding_legs(f,'glove','plate','gold','glove','plate',knee=(.248,.338,.109),ankle=(.26,.183,.045))
    f.rings('chest',['glove','gold','plate','plate'],[(.368,.143,.12),(.451,.13,.104),
            (.468,.13,.11),(.57,.168,.14),(.683,.135,.108)],n=8,hide='ab')
    cape(f,lambda band,side: 'gold' if band==2 else 'wine' if side%2 else 'red',[(.67,.17,-.06,0),(.52,.239,-.236,-.135),
         (.302,.278,-.402,-.253),(.276,.282,-.42,-.267)],cols=5,wave=.047)
    f.rings('collar',['plate','gold'],[(.625,.115,.101),(.726,.119,.106),(.744,.12,.107)],n=8,hide='ab')
    with f.both_sides():
        f.tube('mantle',['red','gold'],[(.098,.671,0),(.211,.586,0),(.222,.572,0)],
               [.091,.115,.116],n=6,hint=(0,0,1),hide='a')
    fur_mantle(f,'fur','under',y=.678,wide=.285,deep=.189,counts=(10,),drop=.083,width=.087,first=41,n=8)
    with f.both_sides():
        for i in range(2):
            lock(f,'gold',[(0,.604,.169),(.091,.615-i*.03,.174),(.159,.669-i*.055,.147)],
                 [.018,.023,0],.54,out=(0,0,1))
    star(f,'gold','bronze',(0,.606,.175),(0,0,1),2,.063,.046,.021)
    star(f,'ice','blue',(0,.606,.190),(0,0,1),2,.045,.031,.018)

grip = np.array([-.256,.861,.211])
axis = (-.201,1,.238)
for s,hand in [(-1,grip),(1,np.array([.168,.812,.145]))]:
    elbow = np.array([s*.19,.795,.012 if s<0 else -.046])
    arm(f,'glove',[(s*.114,.887,-.06),elbow,hand],[.054,.046,.027],n=6)
    f.tube('bracer',['gold','plate','gold'],[elbow+t*(hand-elbow) for t in (.02,.16,.69,.79)],
           [.054,.052,.036,.038],n=5,hint=(1,0,0),hide='ab')
    with f.at(hand,aimed(axis if s<0 else (0,1,0))):
        f.rings('fist','glove',[(-.036,.03,.033),(0,.047,.048),(.035,.032,.037)],n=5)
f.tube('rein','glove',[(.168,.816,.145),(.144,.742,.211),(.079,.673,.346)],[.009]*3,n=4,hide='ab')
with f.at(grip,aimed(axis,(.28,0,1))):
    pole(f,'blade','gold',-.318,.156,.014,n=4,bands=(.115,))
    spear_head(f,'plate','blade',.146,long=.214,wide=.043,thick=.016)
    with f.both_sides():
        lock(f,'gold',[(0,.149,0),(.046,.164,0),(.063,.212,0)],[.019,.022,0],.56,out=(0,0,1))
    for y,r in [(.164,.034),(.246,.022),(.292,.012)]:
        if y<.2:
            star(f,'gold','bronze',(0,y,.013),(0,0,1),2,.046,.032,.013)
        star(f,'blue','ice',(0,y,.023 if y<.2 else .012),(0,0,1),2,r,r*.59,.012)

with f.at((0,1.041,-.026),turned(x=-10,y=12),.762):
    f.loft('head','skin',[skull_ring(*row) for row in SKULL[:5]],'b')
    f.stud('nose','skin',(0,-.042,.134),(0,0,1),.016,.018,n=4)
    plain_face(f,'iris','brow',slant=.205,open=.023,round=.016,wide=.036,frown=.011)
    mouth_line(f,'lip',[(-.034,-.092),(.008,-.09),(.038,-.078)],.0045)
    f.loft('hair','shade',[skull_ring(y,w,z,b,.022,o) for y,w,z,b,o in (
        (-.119,.113,.1,.113,True),(.042,.15,.138,.15,True),
        (.103,.145,.13,.133,False),(.166,.054,.044,.057,False))])
    # Windswept bangs part over one brow.
    for x,y,z,paint in [(-.206,-.017,.135,'pearl'),(-.242,.049,.016,'hair'),
                        (-.199,.079,-.088,'pearl'),(.152,-.065,.094,'hair')]:
        lock(f,paint,[(.041,.13,.027),(.046+x*.22,.155,.104),
             (x*.56,.077,.15),(x,y,z)],[.037,.063,.053,0],.56,out=(0,.5,1))
    f.stud('crown','hair',(.012,.162,.001),(0,1,0),.079,.048,n=7)
    for i,a in enumerate(np.linspace(77,283,7)):
        x,z = np.sin(np.radians(a)),np.cos(np.radians(a))
        lock(f,['hair','pearl','hair','shade','hair','pearl','hair'][i],
            [(.018,.157,.015),(.099*x+.014,.16,.102*z),(.191*x-.014,.041,.181*z),
             (.154*x+.003,-.105,.245*z-.044),(.231*x-.081,-.178-.183*abs(z),.255*z-.117)],
            [.069,.094,.09,.086,0],.72,out=(x,.69,z))
f.run()
