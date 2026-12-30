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
def skin(index,selected):
 v=arr(index);jn=arr(index+3);w=arr(index+4)
 chosen=np.where((np.isin(jn,selected)*w).sum(axis=1)>.55)[0]
 out=np.zeros((len(M),len(chosen)))
 for j in np.unique(jn[chosen]):
  a,c=np.where((jn[chosen]==j)&(w[chosen]>0))
  u=chosen[a];local=v[u]@ibm[j,:3,:3].T+ibm[j,:3,3]
  tf=M[:,j]
  out[:,a]+=(tf[:,:1,1]+tf[:,1:,1]@local.T)*w[u,c]
 return out.min(1)
def section(prefix):
 return [i for i,n in enumerate(names) if n.startswith(prefix)]
cloth=skin(16,list(range(len(names))))
hip=skin(8,section(("Hips","Thigh")))
hands=[skin(8,[i for i,n in enumerate(names) if n.endswith(side) and n.startswith(("Hand","Middle","Index","Thumb","Little"))]) for side in ['.L','.R']]
feet=[skin(8,[names.index(n+side) for n in ['Foot','Toe']]) for side in ['.L','.R']]
for mode in dict.fromkeys(modes):
 sel=modes==mode
 a=np.stack([cloth,hip,*hands,*feet],1)[sel]
 print(mode,"minimum",a.min(0).round(3),"end",a[-1].round(3))
 assert a.min()>-.003
 if mode.startswith("sit"):
  assert a[-1,0]<.009
  if "bagseat" not in sys.argv[1]:
   assert a[-1,3 if mode=="sit2" else 2]<.01
   if mode=="sit0":assert a[-1,3]<.01
  assert abs(a[:,4].argmax()-a[:,5].argmax())>=8
