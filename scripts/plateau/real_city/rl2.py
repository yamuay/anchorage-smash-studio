"""線路の高架: 中心線（帯の真ん中）→ 建物とのぶつかりを調べ、gen で使う center を保存"""
import pickle,json,glob,math,numpy as np,shapely
from scipy.interpolate import CubicSpline
from shapely.geometry import LineString,Polygon
R=pickle.load(open('look/cls.pkl','rb'))['rail']
P=[(1185,3096),(1100,3083),(1000,3056),(900,3020),(800,2996),(700,2977),(600,2963),(500,2955),(400,2949),(300,2945),(200,2944),(100,2938),(0,2929),(-100,2924),(-200,2919),(-300,2918),(-400,2918),(-500,2918),(-600,2918),(-700,2914),(-800,2900),(-900,2884),(-1000,2872),(-1100,2867),(-1200,2867),(-1300,2874),(-1400,2888),(-1500,2911),(-1600,2947),(-1700,2999),(-1800,3074),(-1880,3143)]
from scipy.interpolate import UnivariateSpline
t=[-p[0] for p in P];cs=UnivariateSpline(t,[p[1] for p in P],k=4,s=120)
Y=np.arange(-1185,1881,2.);L=LineString([(float(cs(y)),-y) for y in Y]);n=round(L.length/20)
C=[L.interpolate(i*L.length/n).coords[0] for i in range(n+1)];line=LineString(C)
B=[]
for f in glob.glob('../run/serve/rows/*.txt'):
    for l in open(f,encoding='utf8'):
        if '|' not in l or l[0]=='#':continue
        i,r=l.strip().split('|',1);v=list(map(float,r.split(',')));a=math.radians(v[4]);c,s=math.cos(a),math.sin(a)
        q=Polygon([((v[0]+c*u*v[2]+s*w*v[3])/3.571429-400,-(v[1]-s*u*v[2]+c*w*v[3])/3.571429-400) for u,w in((1,1),(1,-1),(-1,-1),(-1,1))])
        if abs(q.centroid.x-3000)<300:B.append((i,q,v[5]/3.5714,v[6]/3.5714))
for w in(5.2,7.4):
    k=line.buffer(w,cap_style=2);h=[(i,[round(z) for z in q.centroid.coords[0]],round((q&k).area),round(b,1),round(t,1)) for i,q,b,t in B if q.intersects(k)]
    print(w,len(h),h)
d=[math.degrees(abs(math.atan2(C[i+1][1]-C[i][1],C[i+1][0]-C[i][0])-math.atan2(C[i][1]-C[i-1][1],C[i][0]-C[i-1][0]))) for i in range(1,n)]
print('長さ',round(L.length),'節',n,'曲がり最大',round(max(d),1),'帯の外',round(line.buffer(5.2).difference(R.buffer(3)).area))
pickle.dump(C,open('look/railc.pkl','wb'))
