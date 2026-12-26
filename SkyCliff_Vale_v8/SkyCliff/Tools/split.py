import numpy as np
from pathlib import Path
src=Path(__file__).parent
with (src/'surface.tmp').open('rb') as f:
 n,k=np.fromfile(f,'<i4',2)
 xyz=np.fromfile(f,'<f4',n*3).reshape(-1,3)
 nor=np.fromfile(f,'<f4',n*3).reshape(-1,3)
 ids=np.fromfile(f,'<i4',k).reshape(-1,3)
 key=(np.floor((xyz[:,0]+1200)/62)+np.floor(xyz[:,2]/62)*20+np.floor(xyz[:,1]/67)*200).astype('i')[ids[:,0]]
 order=np.argsort(key,kind='stable')
 blocks=np.split(order,np.flatnonzero(np.diff(key[order]))+1)
 with (src/'parts.tmp').open('wb') as out:
  np.array([len(blocks)],'i').tofile(out)
  for b in blocks:
   chosen,idx=np.unique(ids[b].ravel(),return_inverse=True)
   np.array([chosen.size,idx.size],'i').tofile(out)
   xyz[chosen].tofile(out);nor[chosen].tofile(out);idx.astype('i').tofile(out)
