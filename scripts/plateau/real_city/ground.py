"""地面・道・川。20 m ます の標高 + 道の面（真上から切ってます目へ貼る）。欠け=水。出力 ground.json（m, x東 y北 z標高）"""
import json,pickle,sys,numpy as np
from shapely.geometry import Polygon,box,MultiPolygon
from shapely.ops import unary_union,triangulate
from shapely import STRtree
import dem
W=tuple(map(float,sys.argv[1].split(',')));C=50.;D=10.
rs=pickle.load(open('road.pkl','rb'))
R=[Polygon(q).buffer(0) for q in rs if W[0]-50<q[0][0]<W[1]+50 and W[2]-50<q[0][1]<W[3]+50]
nx=int((W[1]-W[0])/D)+1;ny=int((W[3]-W[2])/D)+1
# 水 = 標高の欠け（10 m ます）
wet=np.array([[np.isnan(dem.h(W[0]+i*D,W[2]+j*D)) for i in range(nx)] for j in range(ny)])
water=unary_union([box(W[0]+(i-.5)*D,W[2]+(j-.5)*D,W[0]+(i+.5)*D,W[2]+(j+.5)*D) for j in range(ny) for i in range(nx) if wet[j,i]])
road=unary_union(R)
wp=[g for g in getattr(water,'geoms',[water]) if g.area>4000]
print('水の面',[(round(g.area),[round(v) for v in g.bounds]) for g in wp],'小さい欠け',int(wet.sum()),'道の面積',round(road.area))
import matplotlib;matplotlib.use('Agg');import matplotlib.pyplot as plt
f,a=plt.subplots(figsize=(9,7.6))
a.imshow(np.where(wet,np.nan,[[dem.h(W[0]+i*D,W[2]+j*D) for i in range(nx)] for j in range(ny)]),origin='lower',extent=(W[0],W[1],W[2],W[3]),vmin=0,vmax=6,cmap='terrain');
for g in getattr(road,'geoms',[road]):a.plot(*g.exterior.xy,lw=.4,c='k')
plt.colorbar(a.images[0]);plt.savefig('../out/ground.png',dpi=90)
pickle.dump((road,water),open('rw.pkl','wb'))
