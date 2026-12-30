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
data=np.array([json.loads(r) for r in open(sys.argv[1])])
samples=data[:,2:].reshape(len(data),28,4,3)
for k,s in enumerate(['.L','.R']):
 bones=[names.index(f+'.0'+str(n)+s) for f in ['Index','Little','Middle','Thumb'] for n in [1,2,3]]+[names.index('Hand'+s),names.index('Forearm'+s)]
 chosen=np.where((np.isin(jn,bones[:-1])*w).sum(axis=1)>.55)[0]
 out=np.zeros((len(data),len(chosen),3))
 for i,j in enumerate(bones):
  a,c=np.where((jn[chosen]==j)&(w[chosen]>0))
  u=chosen[a]
  local=v[u]@ibm[j,:3,:3].T+ibm[j,:3,3]
  tf=samples[:,14*k+i]
  out[:,a]+=(tf[:,:1,:]+local@tf[:,1:,:])*w[u,c,None]
 print(s,len(chosen),len(data),np.minimum(-out[:,:,1],out[:,:,2]).max())
