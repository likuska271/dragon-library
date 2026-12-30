import sys,pathlib
import json,struct,numpy as np
f=open(pathlib.Path(__file__).resolve().parents[1]/'player/Boy.glb','rb')
f.seek(12);size,tag=struct.unpack('<2I',f.read(8));g=json.loads(f.read(size));f.read(8);b=f.read()
def arr(i):
 a=g['accessors'][i];v=g['bufferViews'][a['bufferView']]
 dtype={5121:'B',5123:'H',5125:'I',5126:'f'}[a['componentType']]
 return np.ndarray((a['count'],16 if a['type']=='MAT4' else int(a['type'][-1])),dtype,buffer=b,offset=v.get('byteOffset',0)+a.get('byteOffset',0))
v=arr(8);jn=arr(11);w=arr(12);ibm=arr(7).reshape(-1,4,4).transpose(0,2,1)
names=[g['nodes'][i]['name'] for i in g['skins'][0]['joints']]
file=open(sys.argv[1])
order=json.loads(next(file))
rows=[json.loads(r) for r in file]
M=np.array([r[3:] for r in rows]).reshape(len(rows),-1,4,3)[:,[order.index(n) for n in names]]
modes=np.array([r[0] for r in rows])
def xyz(n):return M[:,names.index(n),0]
def unit(x):return x/np.linalg.norm(x,axis=-1,keepdims=True)
for side,sign in [('.L',1),('.R',-1)]:
 h=xyz('Hand'+side);e=xyz('Forearm'+side);s=xyz('UpperArm'+side)
 axis=unit(h-e)
 wrist=M[:,names.index('Hand'+side),1:]
 angles=np.rad2deg(np.arccos(np.clip((axis*wrist[:,1]).sum(1),-1,1)))
 elbow=np.rad2deg(np.arccos(np.clip((axis*unit(e-s)).sum(1),-1,1)))
 ids=[i for i,n in enumerate(names) if n.endswith(side) and n.split('.')[0] in ('Hand','Index','Middle','Little','Thumb')]
 chosen=np.where((np.isin(jn,ids)*w).sum(axis=1)>.55)[0]
 out=np.zeros((len(M),len(chosen),3))
 for j in ids+[names.index('Forearm'+side)]:
  a,c=np.where((jn[chosen]==j)&(w[chosen]>0))
  u=chosen[a];local=v[u]@ibm[j,:3,:3].T+ibm[j,:3,3]
  tf=M[:,j]
  out[:,a]+=(tf[:,:1,:]+local@tf[:,1:,:])*w[u,c,None]
 for mode in ['0','1','2']:
  if (mode=='2')!=(sign<0):continue
  mask=(modes==mode)&(np.arange(len(rows))%110<38)
  y=out[mask,:,1].min(1)
  print(mode,'support min', y.min().round(4),'heights', y[::3].round(3))
  assert y.min()>-.001 and max(y[16:27])<.009
