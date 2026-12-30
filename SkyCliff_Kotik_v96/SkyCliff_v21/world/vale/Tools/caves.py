import math,sys
def path(track):
 print(len(track))
 for x,z,r in track:print(x,4,-z,r)
for k in range(2):
 sys.stdout=open('cave%d.tmp'%k,'w')
 main=[]
 for t in range(0,346,3):
  x=0 if t<15 else (1 if k==0 else -1)*(14*math.sin((t-15)*.055)+8*math.sin((t-15)*.099))*min(1,(t-15)/25)
  r=7.6 if t<=15 else 6.7+1.3*math.sin(t*.21)+sum(11*math.exp(-((t-a)/16)**2) for a in [76,181,275,341])
  main.append((x,t,r))
 path([(0,-13,7.6)]+main)
 for i,t in enumerate([75,180,276]):
  x=main[t//3][0]
  s=(1 if (i+k)%2==0 else -1)
  path([(x,t,7),(x+s*24,t+6,6),(x+s*44,t-3,7),(x+s*67,t+12,12),(x+s*66,t+33,7),(x+s*53,t+56,6),(x+s*29,t+52,7),(main[(t+63)//3][0],t+63,7)])
 sys.stdout.close()
