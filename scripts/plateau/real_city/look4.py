import json,glob,numpy as np,math
from trees import glb
M={}
for f in glob.glob('look/o_*.json'):
    for n,m in json.load(open(f)).items():
        a=M.setdefault(n,[[],[]]);k=len(a[0]);v=np.array(m['v'],float).reshape(-1,3)/100;a[0]+=v.tolist();a[1]+=(np.array(m['t']).reshape(-1,3)+k).tolist()
L=[];man=[]
for n,(v,t) in sorted(M.items()):
    v=np.array(v);t=np.array(t);p=v[t];ar=np.linalg.norm(np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]),axis=1);t=t[ar>.05]
    if not len(t):continue
    u,i=np.unique(t.reshape(-1),return_inverse=True);v=v[u];t=i.reshape(-1,3);c=(v.min(0)+v.max(0))/2
    L.append((n,v-c,np.tile([0,1.,0],(len(v),1)),v[:,[0,2]]/30,t));man.append(n+'|'+','.join(f'{x:.3f}' for x in c))
glb('../upload/look/ground.glb',L);open('../run/serve/look.txt','w').write('\n'.join(man));print(len(L),max(len(q[4]) for q in L),sum(len(q[4]) for q in L))
import os
T=[]
for f in glob.glob('../kit2/d/*/tree*.txt'):T+=json.load(open(f))
print('木',len(T))
from shapely import STRtree,Point
import pickle;R=pickle.load(open('look/cls.pkl','rb'));import shapely
for k in R:shapely.prepare(R[k])
out=[]
import random;random.seed(9)
# 線路・名所の上の木は外す。海ぞいは松、西公園も一部は松
pine=shapely.box(-4100,-140,-2400,450)
for x,y,z,s in T:
    q=Point(x,y)
    if R['rail'].contains(q):continue
    out.append([round((x+400)*3.571429,1),round(z*3.571429,2),round(-(y+400)*3.571429,1),s,4 if pine.contains(q) else random.choice((1,1,2,3))])
# 海ぞいの松林と西公園の森
def fill(g,n,kind,gap):
    a=g.bounds;h=[]
    for _ in range(n*30):
        if len(h)>=n:break
        q=Point(random.uniform(a[0],a[2]),random.uniform(a[1],a[3]))
        if g.contains(q) and all(abs(q.x-p[0])+abs(q.y-p[1])>gap for p in h):h.append((q.x,q.y))
    return [(x,y,kind) for x,y in h]
import dem
g=R['grass'];old=STRtree([Point(t[0]/3.571429-400,-t[2]/3.571429-400) for t in out])
for gg,n,k0 in((g&pine,380,4),(g&shapely.box(-1620,120,-1040,640),650,0)):
    gg=gg.buffer(-2)
    for x,y,k in fill(gg,n,k0,7):
        z=dem.h(x,y)
        if z!=z or len(old.query(Point(x,y).buffer(5),predicate='intersects')):continue
        out.append([round((x+400)*3.571429,1),round((z+.15)*3.571429,2),round(-(y+400)*3.571429,1),round(random.uniform(.85,1.3),2),k or random.choice((1,1,2,3,4))])
json.dump(out,open('../run/serve/trees.json','w'),separators=(',',':'));print(len(out),os.path.getsize('../run/serve/trees.json'))
