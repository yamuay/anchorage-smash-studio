# 140 m のマスごとの建物の一覧（id|中心x,z|半径の四角 hx,hz|向き|下|上|種）。こわす判定と、遠い形の作り直しに使う（studs）
import json,os,shutil,numpy as np
from shapely.geometry import Polygon
HS=1/.28;SK=set(json.load(open('skip.json')));full=json.load(open('full_b.json'));C={};n=0
def put(id,x,y,w,l,ang,g,h,k=None):
    k=k or (int((x+4400)//140),int((y+2000)//140));C.setdefault(k,[]).append(f"{id}|{(x+400)*HS:.1f},{-(y+400)*HS:.1f},{w*HS/2:.1f},{l*HS/2:.1f},{ang:.1f},{g*HS:.1f},{(g+h)*HS:.1f}");return k
for b in full['mesh']:
    if b['id'] in SK:continue
    r=Polygon(b['p']).minimum_rotated_rectangle;c=np.array(r.exterior.coords);u=c[1]-c[0];v=c[2]-c[1];ce=r.centroid
    put(b['id'],ce.x,ce.y,np.hypot(*u),np.hypot(*v),float(np.degrees(np.arctan2(u[1],u[0]))),b['g'],b['h']);n+=1
for b in full['box']:
    if b['id'] in SK:continue
    k=None
    for q in b['b']:k=put(b['id'],q[0],q[1],q[2],q[3],b['ang'],b['g'],b['h'],k)
    n+=1
shutil.rmtree('../kit3/C',ignore_errors=True);os.makedirs('../kit3/C')
for i in range(-1,58):
    L=[f'#{a}_{b}\n'+'\n'.join(v) for (a,b),v in sorted(C.items()) if a==i]
    if L:open(f'../kit3/C/c{i}.txt','w',newline='\n').write('\n'.join(L))
m=json.load(open('one_manifest.json'));L=[f"{k}|{','.join(map(str,v[:3]))}" for k,v in m.items()];os.makedirs('../kit3/M',exist_ok=True)
for i in range(0,len(L),4000):open(f'../kit3/M/m{i//4000}.txt','w',newline='\n').write('\n'.join(L[i:i+4000]))
print(n,len(C),max(os.path.getsize(f'../kit3/C/{f}') for f in os.listdir('../kit3/C')),[os.path.getsize(f'../kit3/M/{f}') for f in os.listdir('../kit3/M')])
