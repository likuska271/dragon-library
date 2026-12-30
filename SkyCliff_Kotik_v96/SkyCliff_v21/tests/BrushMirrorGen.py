# Генератор карты зеркала магической кисти: canvas(512) -> canvas зеркальной
# точки тела (-x, y, z) по мешам Boy/Girl. Зеркало одной осью в canvas
# криво на шее/груди/плечах: UV там несимметрична и строки наклонны.
import json,struct,numpy as np
from scipy.spatial import cKDTree
def load(path):
    d=open(path,'rb').read(); ln=struct.unpack('<I',d[12:16])[0]
    gltf=json.loads(d[20:20+ln]); off=20+ln
    bln=struct.unpack('<I',d[off:off+4])[0]; buf=d[off+8:off+8+bln]
    def acc(i):
        a=gltf['accessors'][i]; bv=gltf['bufferViews'][a['bufferView']]
        dt={5126:np.float32,5123:np.uint16,5125:np.uint32,5121:np.uint8}[a['componentType']]
        n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
        return np.frombuffer(buf,dtype=dt,count=a['count']*n,
            offset=bv.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,n)
    return gltf,acc
W=np.full((512,512,3),np.nan)  # canvas -> world, передняя поверхность (max z)
for name in ['Boy','Girl']:
    gltf,acc=load(f'player/{name}.glb')
    prim=gltf['meshes'][1]['primitives'][0]
    pos=acc(prim['attributes']['POSITION']).astype(float)
    uv=acc(prim['attributes']['TEXCOORD_0']).astype(float)
    idx=acc(prim['indices']).ravel().astype(int).reshape(-1,3)
    cx=(uv[:,0]-0.110)/0.118*511; cy=(uv[:,1]-0.688)/0.104*511
    for tri in idx:
        pts=np.stack([cx[tri],cy[tri]],1)
        if pts.min()<-30 or pts.max()>542: continue
        x0,x1=int(max(0,np.floor(pts[:,0].min()))),int(min(511,np.ceil(pts[:,0].max())))
        y0,y1=int(max(0,np.floor(pts[:,1].min()))),int(min(511,np.ceil(pts[:,1].max())))
        if x1<x0 or y1<y0: continue
        gx,gy=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1))
        a,b,c=pts; den=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
        if abs(den)<1e-9: continue
        w0=((b[1]-c[1])*(gx-c[0])+(c[0]-b[0])*(gy-c[1]))/den
        w1=((c[1]-a[1])*(gx-c[0])+(a[0]-c[0])*(gy-c[1]))/den
        w2=1-w0-w1
        inside=(w0>=-0.01)&(w1>=-0.01)&(w2>=-0.01)
        if not inside.any(): continue
        wp=w0[...,None]*pos[tri[0]]+w1[...,None]*pos[tri[1]]+w2[...,None]*pos[tri[2]]
        sub=W[y0:y1+1,x0:x1+1]
        better=inside&(np.isnan(sub[...,2])|(wp[...,2]>sub[...,2]+1e-4))
        sub[better]=wp[better]
valid=~np.isnan(W[...,0])
print('valid canvas px',valid.sum())
ys,xs=np.where(valid)
tree=cKDTree(W[valid])
STEP=4; N=512//STEP+1
out=np.zeros((N,N,2),dtype=np.int16)
errs=[]
for gy in range(N):
    for gx in range(N):
        x,y=min(511,gx*STEP),min(511,gy*STEP)
        if valid[y,x]:
            t=W[y,x]*np.array([-1,1,1])
            d,i=tree.query(t)
            out[gy,gx]=[xs[i],ys[i]]; errs.append(d)
        else:
            out[gy,gx]=[x,y]
print('mirror world err m: mean %.4f p95 %.4f max %.4f'%(np.mean(errs),np.quantile(errs,.95),np.max(errs)))
out.tofile('assets/brush_mirror.bin')
print('written assets/brush_mirror.bin',out.nbytes)
