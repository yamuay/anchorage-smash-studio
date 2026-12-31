import json
from shapely.geometry import Polygon, box
from shapely.ops import unary_union
from shapely import affinity
import math
d=json.load(open('C:/tmp/hero-modern/canal_layout.json',encoding='utf8'))
P=lambda ts:unary_union([Polygon([(p[0],p[1]) for p in t]).buffer(0) for t in ts])
W=P(d['water']).buffer(.02);K=P(d['walk']);ok=unary_union([W,K]).buffer(.3)
print('water',W.area,W.bounds,'walk',K.area)
# 角度つきの箱を、残りをいちばん多くおおう順に選ぶ（歩道の下からはみ出さない物だけ）
rest=W;out=[]
pts=[]
x0,y0,x1,y1=W.bounds
while rest.area>W.area*.004 and len(out)<40:
    best=None
    g=max(rest.geoms,key=lambda q:q.area) if hasattr(rest,'geoms') else rest
    c=g.representative_point()
    cands=[c]+[g.exterior.interpolate(i/8,True) for i in range(8)]
    for p in cands:
        for a in range(0,180,10):
            for w in (4,6,8):
                for l in (6,10,16,24,36,50):
                    b=affinity.translate(affinity.rotate(box(-l/2,-w/2,l/2,w/2),a,origin=(0,0)),p.x,p.y)
                    if b.difference(ok).area>.15: continue
                    s=b.intersection(rest).area
                    if best is None or s-.02*b.area>best[0]: best=(s-.02*b.area,b,(p.x,p.y,l,w,a))
    if not best or best[0]<.05:break
    out.append(best[2]);rest=rest.difference(best[1])
print(len(out),'left',rest.area)
print(json.dumps([[round(v,2) for v in o] for o in out]))
