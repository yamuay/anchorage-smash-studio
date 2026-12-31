"""名所の輪郭を share/ に書く。北が +Y の形と、正面を −Y にそろえた形（aligned）の両方"""
import json,pickle,math,numpy as np,shapely
from shapely.geometry import Polygon,box
from shapely import affinity
from shapely.ops import unary_union
import matplotlib;matplotlib.use('Agg');import matplotlib.pyplot as plt
plt.rcParams['font.family']=['Yu Gothic'];K=1/.28/13
f=json.load(open('full_b.json'));M={b['id']:b for b in f['mesh']+f['box']}
R=[p for p in (Polygon(q).buffer(0) for q in pickle.load(open('road.pkl','rb'))) if not p.is_empty];RT=shapely.STRtree(R)
def G(b):return Polygon(b['p']).buffer(0) if 'p' in b else unary_union([affinity.rotate(box(r[0]-r[2]/2,r[1]-r[3]/2,r[0]+r[2]/2,r[1]+r[3]/2),b['ang']) for r in b['b']])
IDS=list(M);PP=[G(M[i]) for i in IDS];BT=shapely.STRtree(PP);g=dict(zip(IDS,PP));sk=set(json.load(open('skip.json')))
T={'hakata_station':('博多駅の駅ビル','station_b',['dd94c92f','3aae9af8'],-93,'線路の上の細長い建物（63ec・a6b1）は駅ビルに入れない。neighbors にある'),
'tenjin_one':('天神の大きなビル','one_b',['44661be4','cd9ad630'],-74.4,'地図のデータは工事中の形。敷地の輪郭として使い、高さは 97 m'),
'museum':('博物館','museum_b',['696165ba','d42c223d'],8,''),
'kokusai':('国際センター','lm_kokusai',['f21481b0'],40,''),
'dome':('ドーム','t13m_dome',['714d46f0'],27,''),
'kego':('警固神社','lm_kego',['a4ecbd85'],16.3,''),
'seatower':('海辺のタワー','seatower_b',['47074129','8ccba806'],8,'三角の 4707 がタワーの足もと。地図のデータは低い所だけで、タワーの高さ（234 m）は入っていない'),
'marizon':('海の上の白い館','lm_marizon',['c44a115a','2f2d9232'],104,''),
'shipgarden':('船の形の水上公園','lm_shipgarden',['136a906b'],-65,'')}
def ring(q,o,a=0,s=1.):
    q=affinity.translate(q,-o[0],-o[1])
    if a:q=affinity.rotate(q,-a,origin=(0,0))
    q=affinity.scale(q,K,K,origin=(0,0))
    out=[]
    for p in getattr(q,'geoms',[q]):
        if p.geom_type=='Polygon' and p.area>.01:out.append({'outer':[[round(x,3),round(y,3)] for x,y in p.exterior.coords],'holes':[[[round(x,3),round(y,3)] for x,y in h.coords] for h in p.interiors]})
    return out
def dome_split():
    p=np.array(g['714d46f0'].exterior.coords) if g['714d46f0'].geom_type=='Polygon' else None
    q=p[(p[:,0]>-2600)&(p[:,1]>60)];A=np.c_[2*q,np.ones(len(q))];c=np.linalg.lstsq(A,(q**2).sum(1),rcond=None)[0];r=math.sqrt(c[2]+c[0]**2+c[1]**2);e=np.abs(np.hypot(*(q-c[:2]).T)-r).max()
    circ=shapely.Point(c[0],c[1]).buffer(r,quad_segs=24);rest=g['714d46f0'].difference(circ.buffer(1));w=max((z for z in rest.geoms),key=lambda z:z.area)
    print('circle',c[:2],r,'err',e,[(round(z.area),[round(v) for v in z.bounds]) for z in rest.geoms if z.area>50]);return circ&g['714d46f0'],w
_c,_w=dome_split()
for i,q,h in(('dome_body',_c,84.8),('ezo_west',_w,None)):g[i]=q;M[i]={'h':h or 0,'g':M['714d46f0']['g']}
T['dome']=('ドーム','t13m_dome',['dome_body'],27,'地図では、となりのビルと1つの建物（高さ 84.8 m）。円を当てて分けた推定')
T['ezo']=('ドームのとなりのビル','t13m_ezo',['ezo_west'],-63,'地図ではドームと1つの建物で、分かれ目は推定。このビルだけの高さは地図に無い（height_m は 0 にしてある）')
if __name__=='__main__':
    fig,ax=plt.subplots(2,5,figsize=(35,14),dpi=75)
    for (k,(jp,part,ids,a0,note)),x in zip(T.items(),ax.ravel()):
        u=unary_union([g[i] for i in ids]);rr=u.minimum_rotated_rectangle;c=list(rr.exterior.coords);t=math.degrees(math.atan2(c[1][1]-c[0][1],c[1][0]-c[0][0]))
        a=min((t+90*n for n in range(-6,7)),key=lambda v:abs(v-a0));a=a if abs(a-a0)<12 else a0
        e=affinity.rotate(u,-a,origin=(0,0)).bounds;m=shapely.Point((e[0]+e[2])/2,(e[1]+e[3])/2);m=affinity.rotate(m,a,origin=(0,0));o=(m.x,m.y)
        W=u.envelope.buffer(45,join_style=2);road=unary_union([R[i] for i in RT.query(W)])&W
        nb=[IDS[i] for i in BT.query(u.buffer(30)) if IDS[i] not in ids and PP[i].distance(u)<30]
        B={i:{'height_m':M[i]['h'],'ground_m':M[i]['g'],'area_m2':round(g[i].area),'outline':ring(g[i],o),'aligned':ring(g[i],o,a)} for i in ids}
        d={'_note':'1/13 の studs（13 倍で実寸）。outline = 北が +Y・回転なし。aligned = 同じ形を yaw_deg だけもどして正面を −Y にそろえた形（作るのはこちらが楽）。基準点は aligned の外わくの中心。置く時に yaw_deg で回す','name':jp,'part':part,'note':note,'origin_m':[round(v,2) for v in o],'yaw_deg':round(a,2),'aligned_size_m':[round(e[2]-e[0],1),round(e[3]-e[1],1)],'buildings':B,
         'neighbors':{i:{'height_m':M[i]['h'],'outline':ring(g[i],o),'aligned':ring(g[i],o,a),'removed_now':i in sk} for i in nb},'roads':ring(road,o),'roads_aligned':ring(road,o,a)}
        json.dump(d,open(f'../share/{k}_footprint.json','w',encoding='utf8'),ensure_ascii=False)
        def dr(q,**kw):
            for p in getattr(q,'geoms',[q]):
                if p.geom_type=='Polygon':x.fill(*p.exterior.xy,**kw)
        dr(road,color='#ccc')
        for i in nb:dr(g[i],color='#e8c890' if i not in sk else '#f0a0a0',ec='k',lw=.4);x.text(*g[i].centroid.coords[0],f"{i[:4]} {M[i]['h']:.0f}m",fontsize=7,ha='center')
        for i in ids:dr(g[i],alpha=.7,ec='b');x.text(*g[i].centroid.coords[0],f"{i[:4]} {M[i]['h']:.0f}m",fontsize=9,color='r',ha='center')
        fx=math.radians(a-90);L=max(e[2]-e[0],e[3]-e[1])/2;x.arrow(o[0],o[1],L*math.cos(fx),L*math.sin(fx),color='m',head_width=L/10)
        x.set_aspect('equal');x.set_title(f"{jp} {k}  {d['aligned_size_m']} m  yaw {a:.1f}");x.set_xlim(W.bounds[0],W.bounds[2]);x.set_ylim(W.bounds[1],W.bounds[3])
        print(k,d['aligned_size_m'],round(a,1),[(i,M[i]['h'],round(g[i].area)) for i in ids],round(u.intersection(road).area),'nb',len(nb))
    plt.tight_layout();plt.savefig('../share/footprints.png')
