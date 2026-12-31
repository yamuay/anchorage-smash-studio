"""車とバスの道すじ: 街区のまわりを左がわ通行で回る（曲がり角も車道の中）。出力 RealTrafficLayout.json（m・x東 y北 h標高。扉の向きはゲームの中で合わせる）"""
import pickle,json,numpy as np,shapely,shapely.prepared,dem,random
from shapely.geometry import Polygon
from scipy.interpolate import NearestNDInterpolator
from scipy.ndimage import gaussian_filter
gx=np.arange(-4560,3761,10);gy=np.arange(-2160,1361,10)
Z=np.array([[dem.h(x,y) for x in gx] for y in gy]);ok=~np.isnan(Z);XX,YY=np.meshgrid(gx,gy)
Z[~ok]=NearestNDInterpolator(np.c_[XX[ok],YY[ok]],Z[ok])(XX[~ok],YY[~ok]);Z=gaussian_filter(Z,1.2)
H=lambda x,y:float(Z[int(round((y+2160)/10)),int(round((x+4560)/10))])
def Hg(x,y):
    D=40;i=int((x+4400)//D);j=int((y+2000)//D);x0=-4400+i*D;y0=-2000+j*D;u=(x-x0)/D;v=(y-y0)/D
    a,b,c,d=H(x0,y0),H(x0+D,y0),H(x0+D,y0+D),H(x0,y0+D)
    return a+(b-a)*u+(c-b)*v if u>=v else a+(c-d)*u+(d-a)*v
if __name__=='__main__':
    L=pickle.load(open('look/loops.pkl','rb'));car,_=pickle.load(open('look/carway.pkl','rb'));ok1=shapely.prepared.prep(car.buffer(-1.35,quad_segs=1))
    roads=[];bad=0;tot=0
    for q,a,_ in L:
        p=Polygon(q);best=None
        for g in(18,10,5):
            r=p.buffer(g).buffer(-g-9).buffer(9)
            if r.geom_type=='Polygon':
                e=Polygon(r.exterior).simplify(.25)
                if ok1.contains(e.exterior):best=e;break
        if best is None:
            e=p.simplify(.25);best=e;bad+=1
            print('直せない',[round(v) for v in p.bounds],round(e.exterior.difference(car.buffer(-1.35)).length,1))
            if not ok1.contains(e.exterior):continue
        c=shapely.segmentize(shapely.geometry.polygon.orient(best,1).exterior,20).coords[:-1]
        cx,cy=best.centroid.coords[0];n=best.exterior.length
        near=min(((cx-x)**2+(cy-y)**2)**.5 for x,y in((0,0),(800,-500),(2700,-300)))
        k=max(2,round(n/(130 if near<900 else 260)))
        roads.append(dict(id=f'r{len(roads)+1}',when='always',speed=3.6,vehicles=['bus' if i%4==1 else 'car' for i in range(k)],loop=[v for x,y in c for v in(round(x*10),round(y*10),round(Hg(x,y)*100))]));tot+=n
    json.dump(dict(roads=roads,unit='x,y = 0.1 m / h = 0.01 m',rails=[]),open(__import__('os').environ['REPO']+'/src/shared/RealTrafficLayout.json','w'),separators=(',',':'))
    print('道',len(roads),'長さ km',round(tot/1000,1),'台',sum(len(r['vehicles']) for r in roads),'点',sum(len(r['loop'])//3 for r in roads),'直せない',bad)
