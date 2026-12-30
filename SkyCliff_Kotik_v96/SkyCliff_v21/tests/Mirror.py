"""Supply right/left Arms JSONL files, then right/left Fingers JSONL files."""
import json,sys,numpy as np
def motion(path):
 with open(path) as f:
  names=json.loads(next(f))
  rows=[json.loads(line) for line in f]
 return names,np.array([r[0] for r in rows]),np.array([r[3:] for r in rows]).reshape(len(rows),-1,4,3)
names,states,r=motion(sys.argv[1])
order,other,l=motion(sys.argv[2])
assert names==order and np.array_equal(states,other)
def opposite(n):
 return n[:-1]+('L' if n[-1]=='R' else 'R') if n.endswith(('.L','.R')) else n
for armed in [False,True]:
 sel=np.char.endswith(states,'false')!=armed
 inds=[i for i,n in enumerate(names) if n.endswith(('.L','.R')) or n in ['Hips','Spine','Chest','Neck','Head']]
 dest=[names.index(opposite(names[i])) if armed else i for i in inds]
 errors=np.linalg.norm(r[sel][:,inds,0]*([-1,1,1] if armed else [1,1,1])-l[sel][:,dest,0],axis=2)
 print('armed',armed,'max joint position error',errors.max(),names[inds[errors.argmax()%len(inds)]])
 assert errors.max()<.006
for idx,path in enumerate(sys.argv[3:]):
 x=np.array([json.loads(r) for r in open(path)])
 m=x[:,2:].reshape(-1,28,4,3)
 hand=m[:,12 if idx else 26]
 arm=hand[:,0]-m[:,13 if idx else 27,0]
 arm/=np.linalg.norm(arm,axis=1)[:,None]
 d=hand[:,1]
 turn=np.degrees(np.arccos(np.clip((d[1:]*d[:-1]).sum(1),-1,1)))*(np.diff(x[:,0])==0)
 flex=np.degrees(np.arccos(np.clip((arm*hand[:,2]).sum(1),-1,1)))
 print('climb',idx,'max flex',flex.max(),'max turn',turn.max(),'at',x[turn.argmax(),:2])
 # Palm presses down onto the parked hilt during the climb.
 assert flex.max()<27 and turn.max()<31
