"""地面・道・歩道・川岸・水・複雑な建物のメッシュ。出力 geo.json: {名前:{v:[studs×100 整数],t:[..]}}。Roblox X=東 Y=標高 Z=-北、原点=窓の中心"""
import json,pickle,sys,numpy as np,time
import shapely
from shapely.geometry import Polygon,box
from shapely.ops import unary_union,polygonize
from scipy.interpolate import NearestNDInterpolator,RegularGridInterpolator
from scipy.ndimage import gaussian_filter
import dem
import shapely.ops,shapely.affinity
t0=time.time()
I,J=int(sys.argv[1]),int(sys.argv[2]);A0,B0=-4400.,-2000.;W=(A0+I*800,A0+I*800+800,B0+J*800,B0+J*800+800);OUT=f'full/geo_{I}_{J}.json'
import os,pickle as _p
os.makedirs('full',exist_ok=True)
_a=json.load(open('full_b.json'));inW=lambda x,y,m=0:W[0]-m<=x<W[1]+m and W[2]-m<=y<W[3]+m
def cen(b):
    q=b['b'][0] if 'b' in b else np.mean(b['p'],axis=0);return q[0],q[1]
near=[b for b in _a['box']+_a['mesh'] if inW(*cen(b),160)]
src={'box':[b for b in _a['box'] if inW(*cen(b))],'mesh':[b for b in _a['mesh'] if inW(*cen(b))]}
S=1/.28;CX,CY=-400.,-400.;D=40.;T=200.
win=box(W[0]-80,W[2]-80,W[1]+80,W[3]+80);road=unary_union([p for p in (Polygon(q).buffer(0) for q in pickle.load(open('road.pkl','rb')) if W[0]-600<q[0][0]<W[1]+600 and W[2]-600<q[0][1]<W[3]+600) if p.intersects(win)])
import contourpy
_x=np.arange(W[0]-120,W[1]+121,5.);_y=np.arange(W[2]-120,W[3]+121,5.)
_m=gaussian_filter(np.array([[float(np.isnan(dem.h(x,y))) for x in _x] for y in _y]),1.6)
_c=contourpy.contour_generator(_x,_y,_m,fill_type='OuterOffset').filled(.5,9)
wp=unary_union([Polygon(p[o[0]:o[1]],[p[a:b] for a,b in zip(o[1:],o[2:])]).buffer(0) for p,o in zip(*_c)])
wp=unary_union([g for g in getattr(wp,'geoms',[wp]) if g.area>2000]).simplify(1.2)&win
# 標高 10 m ます（欠けは近い所の値）
gx=np.arange(W[0]-160,W[1]+161,10);gy=np.arange(W[2]-160,W[3]+161,10)
Z=np.array([[dem.h(x,y) for x in gx] for y in gy]);ok=~np.isnan(Z);XX,YY=np.meshgrid(gx,gy)
Z[~ok]=2. if not ok.any() else NearestNDInterpolator(np.c_[XX[ok],YY[ok]],Z[ok])(XX[~ok],YY[~ok]);Z=gaussian_filter(Z,1.2)
hz=RegularGridInterpolator((gy,gx),Z)
import functools
@functools.lru_cache(None)
def H(x,y):
    u=(x-gx[0])/10;v=(y-gy[0])/10;i=min(max(int(u),0),len(gx)-2);j=min(max(int(v),0),len(gy)-2);u-=i;v-=j
    return float((Z[j,i]*(1-u)+Z[j,i+1]*u)*(1-v)+(Z[j+1,i]*(1-u)+Z[j+1,i+1]*u)*v)
road=(road&win).buffer(.05).buffer(-.05).simplify(.4)
core=road.buffer(-5).buffer(5.2)&road            # 幅 10 m より広い所
car=unary_union([road-core,core.buffer(-3.2)])    # 車道
car=car.buffer(.3).buffer(-.3).simplify(.6)&road
walk=(road-car).buffer(-.6,join_style=2).buffer(.6,join_style=2).simplify(.4)&road
car=road-walk
block=(win-road)-wp
deck_water=wp
print('車道',round(car.area),'歩道',round(walk.area),'街区',round(block.area),'川',round(wp.area),'%.1fs'%(time.time()-t0))
M={}
def add(name,P,z):
    m=M.setdefault(name,{'v':[],'t':[],'i':{}});ids=[]
    for (x,y),h in zip(P,z):
        k=(round((x-CX)*S*100),round(h*S*100),round((CY-y)*S*100));i=m['i'].get(k)
        if i is None:i=m['i'][k]=len(m['v'])//3;m['v']+=k
        ids.append(i)
    if len(set(ids))==3:m['t']+=ids
def polys(g):
    if g.is_empty:return []
    return [p for p in getattr(g,'geoms',[g]) if p.geom_type=='Polygon' and p.area>.05]
def up(P):  # 上向き（X=東, Z=-北 で反時計回り）
    a=(P[1][0]-P[0][0])*(P[2][1]-P[0][1])-(P[1][1]-P[0][1])*(P[2][0]-P[0][0]);return P if a>0 else [P[0],P[2],P[1]]
L=[('road',car,0.),('walk',walk,.15),('block',block,.17)]
for l,g,_ in L:shapely.prepare(g)
def tile(x,y):return f'{int((x-A0)//T)}_{int((y-B0)//T)}'
x=W[0]
while x<W[1]:
    y=W[2]
    while y<W[3]:
        q=[(x,y),(x+D,y),(x+D,y+D),(x,y+D)];hh=[H(*p) for p in q];tn=tile(x,y)
        for a in((0,1,2),(0,2,3)):
            p=[q[i] for i in a];A=np.array([[*c,1] for c in p]);k=np.linalg.solve(A,[hh[i] for i in a]);tri=Polygon(p)
            for l,g,o in L:
                if not g.intersects(tri):continue
                for pg in polys(g&tri):
                    for t in shapely.constrained_delaunay_triangles(pg).geoms:
                        P=up(list(t.exterior.coords)[:3]);add(f'{l}_{tn}',P,[k[0]*c[0]+k[1]*c[1]+k[2]+o for c in P])
        y+=D
    x+=D
def wall(name,ring,f0,f1,out=True):
    c=list(ring.coords)
    if Polygon(ring).exterior.is_ccw!=out:c=c[::-1]
    for a,b in zip(c,c[1:]):
        n=max(1,int(np.hypot(b[0]-a[0],b[1]-a[1])//20))
        for i in range(n):
            p=[a[j]+(b[j]-a[j])*i/n for j in(0,1)];q=[a[j]+(b[j]-a[j])*(i+1)/n for j in(0,1)]
            if name[:3]!='bld' and not inW((p[0]+q[0])/2,(p[1]+q[1])/2):continue
            A,B=f0(*p),f0(*q);C,E=f1(*q),f1(*p);nm=name if name[:3]=='bld' else name+'_'+tile((p[0]+q[0])/2,(p[1]+q[1])/2)
            add(nm,[p,q,q],[A,B,C]);add(nm,[p,q,p],[A,C,E])
# 川岸の壁（水の側を向く）・水面・橋のけた
for pg in polys(wp):
    for r in(pg.exterior,*pg.interiors):wall('bank',r,lambda x,y:-1.5,lambda x,y:H(x,y)+.17,out=(r is not pg.exterior))
TB=[box(W[0]+i*T,W[2]+j*T,W[0]+i*T+T,W[2]+j*T+T) for i in range(int((W[1]-W[0])/T)) for j in range(int((W[3]-W[2])/T))]
for b in TB:
  for pg in polys(wp&b):
    for t in shapely.constrained_delaunay_triangles(pg).geoms:add('water_'+tile(*b.centroid.coords[0]),up(list(t.exterior.coords)[:3]),[.6]*3)
for pg in polys((road&wp).buffer(-.05)):
    if pg.area<20:continue
    wall('bridge',pg.exterior,lambda x,y:H(x,y)-1.1,lambda x,y:H(x,y)+.16)
    for t in [t for b in TB for q in polys(pg&b) for t in shapely.constrained_delaunay_triangles(q).geoms]:
        P=up(list(t.exterior.coords)[:3]);P=[P[0],P[2],P[1]];add('bridge_'+tile(*t.centroid.coords[0]),P,[H(*c)-1.1 for c in P])
# 縁石（歩道の車道側の立ち上がり）
for pg in polys(walk):
    for r in(pg.exterior,*pg.interiors):
        wall('curb',r,lambda x,y:H(x,y)-.1,lambda x,y:H(x,y)+.15,out=(r is pg.exterior))
BP=[Polygon(b['p']).buffer(0) for b in near if 'p' in b]+[__import__('shapely').affinity.rotate(box(q[0]-q[2]/2,q[1]-q[3]/2,q[0]+q[2]/2,q[1]+q[3]/2),b['ang']) for b in near if 'b' in b for q in b['b']]
BU=unary_union(BP);opn=(block-BU.buffer(5)).buffer(-7).buffer(7)
0 and print('広い空き地',[(round(g.area),round(g.centroid.x),round(g.centroid.y)) for g in polys(opn) if g.area>2500])
ll=lambda a,o,q:((o-dem.LO0)*dem.KX,(a-dem.LA0)*dem.KY,q)
PARK=[(900,-700,140),(1230,-480,190),ll(33.5862,130.3764,560),ll(33.5845,130.3835,430),ll(33.5977,130.3745,360),ll(33.5940,130.4087,75),ll(33.5893,130.4085,60),ll(33.5805,130.4245,180),ll(33.5955,130.3995,110)]   # 警固公園・天神中央公園（中心と半径）
park=unary_union([opn&shapely.Point(x,y).buffer(r) for x,y,r in PARK]).buffer(-1.5).simplify(.8)
def flat(name,g,o,seg=None):
    for i in range(int((W[1]-W[0])/D)):
        for j in range(int((W[3]-W[2])/D)):
            c=box(W[0]+i*D,W[2]+j*D,W[0]+i*D+D,W[2]+j*D+D)
            if not g.intersects(c):continue
            for q in polys(g&c):
                for t in shapely.constrained_delaunay_triangles(q).geoms:
                    P=up(list(t.exterior.coords)[:3]);add(name+'_'+tile(*c.centroid.coords[0]),P,[Hg(*p)+o for p in P])
def Hg(x,y): # 地面のます目と同じ三角形の上の高さ
    i=min(int((x-W[0])/D),int((W[1]-W[0])/D)-1);j=min(int((y-W[2])/D),int((W[3]-W[2])/D)-1);x0=W[0]+i*D;y0=W[2]+j*D;u=(x-x0)/D;v=(y-y0)/D
    a,b,c,d=H(x0,y0),H(x0+D,y0),H(x0+D,y0+D),H(x0,y0+D)
    return a+(b-a)*u+(c-b)*v if u>=v else a+(c-d)*u+(d-a)*v
flat('park',park,.21)
# 車線: 縁石からの距離が同じ線（広い道だけ）
wide=(car&core.buffer(-3.2)).buffer(-.2);mk=[]
for d,dash in((.5,0),(3.8,1),(7.1,1),(10.4,1)):
    for pg in polys(wide.buffer(-d,join_style=1).simplify(.25)):
        if pg.area<250:continue
        for r in(pg.exterior,*pg.interiors):
            if not dash:mk.append(r.buffer(.08,cap_style=2))
            else:
                pt=lambda k:np.array(r.interpolate(k%r.length).coords[0])
                for k in range(0,int(r.length)-5,10):
                    a,b_,c_=pt(k-12+r.length),pt(k+2.5),pt(k+17);u,v=b_-a,c_-b_
                    if u@v/(np.hypot(*u)*np.hypot(*v)+1e-6)>.985:mk.append(shapely.LineString([pt(k),pt(k+5)]).buffer(.08,cap_style=2))
mk=unary_union(mk)&car if mk else shapely.Polygon();flat('mark',mk,.03)
# 街路樹: 広い歩道の車道ぎわ・公園
import random;random.seed(5);tree=[]
for pg in polys(core.buffer(-1.9)):
    for r in(pg.exterior,*pg.interiors):
        for k in range(6,int(r.length),14):
            p=r.interpolate(k)
            if walk.contains(p) and inW(p.x,p.y):tree.append([round(p.x,1),round(p.y,1),round(Hg(p.x,p.y)+.15,2),round(random.uniform(.8,1.1),2)])
for pg in polys(park):
    a=pg.bounds
    for _ in range(int(pg.area/(130 if pg.area<4e4 else 260))):
        p=shapely.Point(random.uniform(a[0],a[2]),random.uniform(a[1],a[3]))
        if inW(p.x,p.y) and pg.buffer(-2).contains(p) and all(abs(p.x-t[0])+abs(p.y-t[1])>6 for t in tree[-200:]):tree.append([round(p.x,1),round(p.y,1),round(Hg(p.x,p.y)+.2,2),round(random.uniform(.9,1.5),2)])
print('木',len(tree));src['tree']=tree
for b in src['box']+src['mesh']:
    qs=b.get('b') or [[np.mean([p[0] for p in b['p']]),np.mean([p[1] for p in b['p']])]]
    b['g']=round(min(Hg(min(max(q[0],W[0]),W[1]),min(max(q[1],W[2]),W[3])) for q in qs)+.17,2)
FL=[];rw_=road.buffer(.5);shapely.prepare(rw_);shapely.prepare(wp)
def cell(x,y,d):
    c=box(x,y,x+d,y+d);m=c.centroid
    if wp.intersects(c) and not rw_.covers(c):
        if d>5:
            for a in(0,d/2):
                for b in(0,d/2):cell(x+a,y+b,d/2)
            return
        if wp.contains(m) and not rw_.contains(m):return
    a,b,e,f=Hg(x+.01,y+d/2),Hg(x+d-.01,y+d/2),Hg(x+d/2,y+.01),Hg(x+d/2,y+d-.01)
    FL.append([round(x+d/2,2),round(y+d/2,2),d,round((a+b+e+f)/4,3),round((b-a)/d,5),round((f-e)/d,5)])
for i in range(int((W[1]-W[0])/D)):
    for j in range(int((W[3]-W[2])/D)):cell(W[0]+i*D,W[2]+j*D,D)
print('見えない床',len(FL));src['floor']=FL
json.dump(src,open(f'full/b_{I}_{J}.json','w'),separators=(',',':'))
def style(b):
    h=int(b['id'][:4],16);u=b['use'];H_=b['h']
    if u in('412','414','415'):return 'apart'
    if u in('411','413'):return 'house' if H_<12 else 'apart'
    if H_>45:return ('curtain','office','punched')[h%3]
    if u in('401','421','422'):return ('office','curtain','office','punched')[h%4]
    if u in('402','403','404'):return ('punched','office','curtain','office')[h%4]
    return 'house' if H_<9 else ('punched','office','house')[h%3]
UNIT={'office':4,'curtain':4,'apart':3,'punched':3,'house':3}
def quad(n,p,q,y0,y1,fl):
    m=M.setdefault(n,{'v':[],'t':[],'i':{},'uv':[]});k=len(m['v'])//3
    L=np.hypot(q[0]-p[0],q[1]-p[1]);nb=max(1,round(L/3))*3/12
    for (x,y),z,u,v in((p,y0,0,1),(q,y0,nb,1),(q,y1,nb,1-fl/12),(p,y1,0,1-fl/12)):
        m['v']+=[round((x-CX)*S*100),round(z*S*100),round((CY-y)*S*100)];m['uv']+=[round(u,3),round(v,3)]
    m['t']+=[k,k+1,k+2,k,k+2,k+3]
for b in src['mesh']:
  st=style(b);f=UNIT[st];sh=4 if b['h']>7 and st!='house' else 0;up_=max(1,round((b['h']-sh)/f))*f;top=b['g']+sh+up_
  for pg in polys(Polygon(b['p']).buffer(0).simplify(.6)):
    c=list(pg.exterior.coords);c=c if pg.exterior.is_ccw else c[::-1]
    for p,q in zip(c,c[1:]):
        if sh:quad(f"bld_{b['id']}_shop",p,q,b['g'],b['g']+sh,4)
        quad(f"bld_{b['id']}_{st}",p,q,b['g']+sh,top,up_)
    for t in shapely.constrained_delaunay_triangles(pg).geoms:add(f"bld_{b['id']}_roof",up(list(t.exterior.coords)[:3]),[top]*3)
for b in []:
    p=Polygon(b['p']).buffer(0)
    for pg in polys(p):
        n='bld_'+b['id'];wall(n,pg.exterior,lambda x,y:b['g']-1.5,lambda x,y:b['g']+b['h'])
        for t in shapely.constrained_delaunay_triangles(pg).geoms:add(n+'_roof',up(list(t.exterior.coords)[:3]),[b['g']+b['h']]*3)
for m in M.values():del m['i']
import collections
c=collections.Counter()
for n,m in M.items():c[n.split('_')[0]]+=len(m['t'])//3
print('三角形',dict(c),'最大',max(((len(m['t'])//3,n) for n,m in M.items()),default=0),'%.1fs'%(time.time()-t0))
json.dump(M,open(OUT,'w'),separators=(',',':'))
