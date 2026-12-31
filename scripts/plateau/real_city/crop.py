import json,sys,numpy as np,matplotlib;matplotlib.use('Agg');import matplotlib.pyplot as plt
from matplotlib.collections import PolyCollection
import dem
plt.rcParams['font.family']=['Yu Gothic'];a=json.load(open('full_b.json'));B=[]
for b in a['mesh']:B.append((b['id'],b['h'],b['p']))
for b in a['box']:
    c,s=np.cos(np.radians(b['ang'])),np.sin(np.radians(b['ang']))
    for q in b['b']:B.append((b['id'],b['h'],[(q[0]+c*u-s*v,q[1]+s*u+c*v) for u,v in((-q[2]/2,-q[3]/2),(q[2]/2,-q[3]/2),(q[2]/2,q[3]/2),(-q[2]/2,q[3]/2))]))
import pickle;R=pickle.load(open('road.pkl','rb'))
L=json.load(open(__import__('os').environ['REPO']+'/src/shared/Town13Landmarks100.json',encoding='utf8'))['list']
V=eval(sys.argv[1]);n=len(V);f,ax=plt.subplots((n+2)//3,3,figsize=(21,7*((n+2)//3)),dpi=80);ax=np.array(ax).ravel()
for x,(cx,cy,r) in zip(ax,V):
    x.add_collection(PolyCollection([q for q in R if abs(q[0][0]-cx)<r*1.4 and abs(q[0][1]-cy)<r*1.4],fc='#ddd'))
    S=[(i,h,p) for i,h,p in B if abs(np.mean([q[0] for q in p])-cx)<r*1.2 and abs(np.mean([q[1] for q in p])-cy)<r*1.2]
    x.add_collection(PolyCollection([p for _,_,p in S],array=np.clip([h for _,h,_ in S],0,80),cmap='viridis_r',ec='k',lw=.3))
    for i,h,p in S:
        q=np.array(p);w=np.ptp(q[:,0])*np.ptp(q[:,1])
        if w>r*r/110:x.text(*q.mean(0),f'{i[:4]}\n{h:.0f}m',fontsize=8,ha='center',va='center',color='r',clip_on=True)
    for m in L:
        u=(m['lon']-dem.LO0)*dem.KX;v=(m['lat']-dem.LA0)*dem.KY
        if abs(u-cx)<r and abs(v-cy)<r:x.plot(u,v,'b*');x.text(u,v,m['name'],color='b',fontsize=9)
    x.set_xlim(cx-r,cx+r);x.set_ylim(cy-r,cy+r);x.set_aspect('equal');x.grid(alpha=.3)
a=np.radians(150)
for x in ax[:1]:x.arrow(0,0,40*np.sin(a),40*np.cos(a),color="m",head_width=6)
plt.tight_layout();plt.savefig(sys.argv[2])
