"""高架の形（GLB）と、電車の道すじ・時刻表（RealTrafficLayout.json の rails）"""
import pickle,json,math,numpy as np,os,sys
from trees import glb
from tr3 import Hg
C=pickle.load(open('look/railc.pkl','rb'));C=np.array(C);N=len(C)-1;S=1/.28;TOP=11.
d=np.gradient(C,axis=0);d/=np.linalg.norm(d,axis=1)[:,None];nr=np.c_[d[:,1],-d[:,0]] # 右
def P(i,o,h):x,y=C[i]+nr[i]*o;return np.array([(x+400)*S,h*S,-(y+400)*S])
G={}
def quad(k,a,b,c,e,out):
    n=np.cross(b-a,c-a);l=np.linalg.norm(n)
    if l<1e-6:return
    n/=l
    if np.dot(n,out)<0:a,b,c,e=a,e,c,b;n=-n
    m=G.setdefault(k,[[],[],[],[]]);j=len(m[0]);u=np.array([a,b,c,e])
    ax=np.argsort(-np.abs(n))[1:];m[0]+=u.tolist();m[1]+=[n.tolist()]*4;m[2]+=(u[:,sorted(ax)]/14).tolist();m[3]+=[[j,j+1,j+2],[j,j+2,j+3]]
def sweep(k,i,o0,o1,h0,h1,bottom=True,ends=False):
    a=[P(i,o0,h0),P(i,o1,h0),P(i,o1,h1),P(i,o0,h1)];b=[P(i+1,o0,h0),P(i+1,o1,h0),P(i+1,o1,h1),P(i+1,o0,h1)]
    c=(sum(a)+sum(b))/8
    for q in((0,1),(1,2),(2,3),(3,0)):
        if q==(0,1) and not bottom:continue
        f=(a[q[0]],a[q[1]],b[q[1]],b[q[0]]);quad(k,*f,sum(f)/4-c)
    if ends:
        for f in(a,b):quad(k,*f,sum(f)/4-c)
def box(k,i,o0,o1,h0,h1,l): # 節 i に立つ箱（長さ l m）
    t=np.array([d[i][0],0,-d[i][1]])*l/2*S;a=[P(i,o0,h0),P(i,o1,h0),P(i,o1,h1),P(i,o0,h1)];b=[p+t for p in a];a=[p-t for p in a];c=(sum(a)+sum(b))/8
    for f in[(a[p],a[q],b[q],b[p]) for p,q in((0,1),(1,2),(2,3),(3,0))]+[a,b]:quad(k,*f,sum(f)/4-c)
import shapely;import shapely.prepared;CAR=shapely.prepared.prep(pickle.load(open('look/carway.pkl','rb'))[0].buffer(1.5));skip=0
T=(-4.5,0,4.5);col=[]
for i in range(N):
    k=f'{i//8:02d}';y=C[i][1];hall=-752<y<-250
    e=i in(0,N-1)
    sweep('conc_'+k,i,-7.4,7.4,TOP-.5,TOP,ends=e);sweep('conc_'+k,i,-3.4,3.4,TOP-1.6,TOP-.5,ends=e)
    for o in(-7.4,7.15):sweep('conc_'+k,i,o,o+.25,TOP,TOP+1.05,False,e)
    for t in T:
        sweep('ball_'+k,i,t-1.45,t+1.45,TOP,TOP+.25,False,e)
        for r in(-.55,.53-.05):sweep('steel_'+k,i,t+r,t+r+.09,TOP+.25,TOP+.42,False,e)
        if not hall:sweep('steel_'+k,i,t-.03,t+.03,TOP+5.35,TOP+5.41,True)
    g=Hg(*C[i])
    if CAR.intersects(shapely.box(C[i][0]-1.7,C[i][1]-1,C[i][0]+1.7,C[i][1]+1)):skip+=1;g=99
    else:box('conc_'+k,i,-1.7,1.7,g-1,TOP-2.5,1.6)
    box('conc_'+k,i,-4.6,4.6,TOP-2.5,TOP-1.55,1.9)
    if i%3==0 and not hall:
        for o in(-7,6.75):box('steel_'+k,i,o,o+.25,TOP,TOP+6.6,.25)
        box('steel_'+k,i,-7,7,TOP+6.2,TOP+6.45,.2)
    a,b=(P(i,0,TOP-.8),P(i+1,0,TOP-.8));m=(a+b)/2;L=np.linalg.norm(b-a);col.append([round(float(v),2) for v in(*m,math.degrees(math.atan2(-(b-a)[0],-(b-a)[2])),L+.6)]+[round((g-1)*S,2) if g<50 else 0])
out=[];man=[]
for n,(v,nn,uv,t) in sorted(G.items()):
    v=np.array(v);c=(v.min(0)+v.max(0))/2;out.append(('rail_'+n,v-c,np.array(nn),np.array(uv),np.array(t)));man.append('rail_'+n+'|'+','.join(f'{x:.3f}' for x in c))
os.makedirs('../upload/rail',exist_ok=True);glb('../upload/rail/rail.glb',out)
open('../run/serve/rail.txt','w').write('\n'.join(man));json.dump(col,open('../run/serve/railcol.json','w'))
print('道の上で柱なし',skip,len(out),max(len(o[4]) for o in out),sum(len(o[4]) for o in out),os.path.getsize('../upload/rail/rail.glb'))
# 時刻表（m・秒）
seg=np.linalg.norm(np.diff(C,axis=0),axis=1);cum=np.r_[0,np.cumsum(seg)];LEN=cum[-1];mid=np.interp(500,-C[:,1],cum)
def run(a,b,v,acc=.8):
    D=abs(b-a);ta=v/acc
    if v*ta>D:ta=math.sqrt(D/acc);v=acc*ta
    tt=D/v+ta;sg=np.sign(b-a)
    def f(t):
        if t<ta:x=.5*acc*t*t
        elif t<tt-ta:x=.5*acc*ta*ta+v*(t-ta)
        else:x=D-.5*acc*max(0,tt-t)**2
        return a+sg*x
    return tt,f
def table(v,L,wait):
    lo=L+1;hi=LEN-1;st=mid+L/2;leg=[];
    for a,b,w in((lo,st,wait),(st,hi,10),(hi,st,wait),(st,lo,10)):
        tt,f=run(a,b,v);leg.append((tt,f));leg.append((w,lambda t,b=b:b))
    per=sum(l[0] for l in leg);n=round(per/.5);dt=per/n;p=[]
    for i in range(n):
        t=i*dt
        for tt,f in leg:
            if t<tt:p.append(round(f(t)*10));break
            t-=tt
        else:p.append(round(lo*10))
    return dict(period=round(n*round(dt,6),5),dt=round(dt,6),p=p)
fit=.69*13/3.571429
rails=[]
for id,look,cars,cl,gap,v,w,tr in(('jr','jr',4,8.,.5,22,20,((-4.5,0),(0,.5))),('shinkansen','shinkansen',5,10.,.4,34,25,((4.5,.3),))):
    tb=table(v,(cars*cl+(cars-1)*gap)*fit,w)
    rails.append(dict(id=id,look=look,deckTop=TOP,cars=cars,carLen=cl,gap=gap,carW=2.4,carH=2.5,**tb,tracks=[dict(pts=[round(q*10) for i in range(N+1) for q in(C[i]+nr[i]*o)],phase=round(tb['period']*ph,2)) for o,ph in tr]))
    print(id,tb['period'],len(tb['p']),'ずれ最大 m/回',max(abs(a-b) for a,b in zip(tb['p'],tb['p'][1:]+tb['p'][:1]))/10)
f=__import__('os').environ['REPO']+'/src/shared/RealTrafficLayout.json'
J=json.load(open(f));J['rails']=rails;json.dump(J,open(f,'w'),separators=(',',':'));print(os.path.getsize(f))
