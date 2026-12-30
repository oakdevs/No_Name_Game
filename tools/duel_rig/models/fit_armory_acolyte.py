"""Local adjustments to the acolyte's existing costume sections."""
import numpy as np
from kit import corner_normals, grid_tris, outward


def fit_costume(F):
    for part in F.M.parts:
        name=part['name']
        if name not in ('shoulder_tab','boot','toe_cap','toe_seam','sole','open_hand'):
            continue
        q=part['P']
        x,y,z=q.transpose(2,0,1)
        crease=55
        if name=='shoulder_tab':
            x+=np.sign(x)*.015
            z[:]=1.12*z+.009
            y-=.002
            crease=40
        elif name=='open_hand':
            if part['extra']['side']!='l':
                continue
            # Turn the palm enough to show the finger fan from the front.
            turn=np.clip((.577-y)/.05,0,1)*(-.38)
            dx=x-.228
            dz=z-.024
            x[:]=.228+dx*np.cos(turn)+dz*np.sin(turn)
            z[:]=.024+dz*np.cos(turn)-dx*np.sin(turn)
            crease=78
        else:
            if name=='sole':
                # Use transverse stations so the underside follows the arch.
                side=np.sign(x.mean())
                stations=[(-.100,.002,0),(-.094,.031,0),(-.082,.043,0),
                          (-.051,.046,0),(-.048,.046,.014),(-.032,.046,.014),
                          (-.005,.049,.005),(.018,.052,0),(.043,.055,0),
                          (.064,.051,.002),(.080,.038,.005),(.089,.018,.009),(.091,.001,.011)]
                rows=[]
                for depth,w,bottom in stations:
                    section=[(-.91,bottom),(-1,bottom+.005),(-1,.028),(-.92,.033),
                             (.92,.033),(1,.028),(1,bottom+.005),(.91,bottom)]
                    rows.append([(side*(.102+.15*depth)+u*w,h,depth) for u,h in section])
                # Cap the two narrow ends with a fan in each end plane.
                rows=np.array(rows)
                pieces=[grid_tris(rows,wrap_u=True)]
                for row in (rows[0],rows[-1]):
                    hub=np.broadcast_to(row.mean(0),row.shape)
                    pieces.append(np.stack((row,np.roll(row,1,axis=0),hub),axis=1))
                center=np.array([side*.10,.02,0])
                q=np.concatenate([outward(mesh,center) for mesh in pieces])
                part['P']=q.astype('f')
                part['col']=np.full_like(part['P'],.78)
                x,y,z=part['P'].transpose(2,0,1)
                crease=42
            z+=np.interp(z,[-.105,-.05,-.018,.035,.09],[0,0,.006,.044,.070])
        part['N']=corner_normals(part['P'],crease)

def drape(F):
    from parts_robe import mantle
    # Each raised roll turns under before the cloth flares out again.
    rows=[
        (.074,.068,.078,.876,-.022,0,0,-.012),
        (.133,.098,.119,.870,-.021,.025,0,-.014),
        (.169,.114,.144,.853,-.034,.053,0,-.016),
        (.173,.115,.146,.842,-.042,.062,0,-.016),
        (.157,.099,.122,.831,-.049,.068,0,-.016),
        (.169,.115,.142,.823,-.056,.077,0,-.016),
        (.187,.128,.153,.811,-.068,.086,0,-.016),
        (.190,.126,.149,.802,-.075,.091,0,-.016),
        (.176,.111,.129,.797,-.078,.096,0,-.016),
        (.172,.116,.129,.790,-.087,.103,0,-.016)]
    return mantle(F,rows,'Purple',None,depth=0,nu=45,fine=18,name='scarf')
