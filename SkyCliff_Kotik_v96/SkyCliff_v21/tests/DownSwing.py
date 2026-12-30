"""Run after Arms.gd -- --down with optional --left at 60 physics frames/s."""
import json,sys
import numpy as np
with open(sys.argv[1]) as f:
    names=json.loads(next(f))
    rows=[json.loads(line) for line in f]
M=np.array([r[3:] for r in rows]).reshape(len(rows),-1,4,3)
for mode in ['SwordAttackRight','SwordAttackLeft','SwordAttack']:
    ids=[i for i,r in enumerate(rows) if r[0]==mode and r[1]<1.249]
    for side in ['L','R']:
        h=M[ids,names.index('Hand.'+side),0]
        v=np.linalg.norm(np.diff(h,axis=0),axis=1)
        recovery=max(d for i,d in zip(ids,v) if rows[i][1]>.8)
        print(mode,side,'max',v.max().round(4),'return',recovery.round(4))
        assert v.max()<.125 and recovery<.06
