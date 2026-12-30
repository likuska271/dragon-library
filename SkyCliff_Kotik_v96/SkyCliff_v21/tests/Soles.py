"""Run after Motion.gd. Pass the printed CSV path as first argument."""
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
import csv
rows=list(csv.reader(open(sys.argv[1])))
a=np.array([[float(s) if s not in ['true','false'] else int(s=='true') for s in row[1:]] for row in rows]); tf=a[:,-72:].reshape(-1,6,4,3)
for side in [0,1]:
 ids=[names.index(n) for n in ['Foot.L','Toe.L','Foot.R','Toe.R','Shin.L','Shin.R']]
 chosen=np.where((np.isin(jn,ids[2*side:2*side+2])*w).sum(axis=1)>.55)[0]
 y=np.zeros((len(a),len(chosen)))
 for i,j in enumerate(ids):
  aa,c=np.where((jn[chosen]==j)&(w[chosen]>0))
  u=chosen[aa]
  local=v[u]@ibm[j,:3,:3].T+ibm[j,:3,3]
  y[:,aa]+=(tf[:,i,:1,1]+tf[:,i,1:,1]@local.T)*w[u,c]
 for sel,floor in [((a[:,5]>.9)&(np.arange(len(a))<290),a[:,2]),((a[:,3]==1)&(a[:,1]>(1.44 if side==0 else 1.81)),a[:,4])]:
  z=y[sel].min(axis=1)-floor[sel];print(side,z.min(),(z<-.003).sum())
  assert z.min()>=-.003
for n in ["Walk","Run"]:
 idx=np.where([q[0]==n for q in rows[:290]])[0][9:]
 blade=a[:,9:12]
 delta=np.degrees(np.arccos(np.clip((blade[idx]*blade[idx-1]).sum(1),-1,1)))
 print(n,"peak blade angle per frame",delta.max())
 assert delta.max()<6
