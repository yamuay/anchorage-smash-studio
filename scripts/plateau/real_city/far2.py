import json,struct,re,glob,os,numpy as np,shapely,sys,time
from shapely.geometry import Polygon
from shapely import affinity
from PIL import Image,ImageDraw
from scipy.ndimage import minimum_filter
t0=time.time();HS=1/.28;A0,B0=-4400,-2000;PX=4;W,H=2000,800
ORD=['block','park','walk','road','bridge','bank','water'];COL=dict(block=(134,130,121),road=(70,71,74),walk=(150,144,134),bank=(150,146,138),water=(46,78,84),bridge=(160,160,156),park=(92,122,62))
im=Image.new('RGB',(W,H),(46,78,84));dr=ImageDraw.Draw(im);Y=np.full((H,W),np.inf);tr={k:[] for k in ORD}
for f in glob.glob('full/geo_*.json'):
    for n,m in json.load(open(f)).items():
        k=re.match('[a-z]+',n)[0]
        if k in tr:
            v=np.array(m['v'],float).reshape(-1,3)/100;tr[k].append(v[np.array(m['t']).reshape(-1,3)])
for k in ORD:
    if not tr[k]:continue
    T=np.concatenate(tr[k]);x=(T[...,0]/HS-400-A0)/PX;y=(-T[...,2]/HS-400-B0)/PX;z=T[...,1]
    nz=np.abs((x[:,1]-x[:,0])*(y[:,2]-y[:,0])-(x[:,2]-x[:,0])*(y[:,1]-y[:,0]))>1e-4
    for a,b,c in zip(x[nz],y[nz],z[nz]):
        dr.polygon([(p,H-q) for p,q in zip(a,b)],fill=COL[k])
        i0,i1,j0,j1=max(0,int(a.min())),min(W-1,int(a.max())+1),max(0,int(b.min())),min(H-1,int(b.max())+1)
        if i1<i0 or j1<j0:continue
        # 小さい三角形はそのまま最小の高さ、大きい三角形は面の高さ
        if (i1-i0)*(j1-j0)<=9:s=Y[j0:j1+1,i0:i1+1];np.minimum(s,c.min(),out=s);continue
        gx,gy=np.meshgrid(np.arange(i0,i1+1)+.5,np.arange(j0,j1+1)+.5);d=(b[1]-b[2])*(a[0]-a[2])+(a[2]-a[1])*(b[0]-b[2])
        u=((b[1]-b[2])*(gx-a[2])+(a[2]-a[1])*(gy-b[2]))/d;w=((b[2]-b[0])*(gx-a[2])+(a[0]-a[2])*(gy-b[2]))/d;q=1-u-w;ins=(u>-.1)&(w>-.1)&(q>-.1)
        zz=np.clip(u*c[0]+w*c[1]+q*c[2],c.min(),c.max());s=Y[j0:j1+1,i0:i1+1];s[ins]=np.minimum(s[ins],zz[ins])
print('raster',round(time.time()-t0),'空',np.isinf(Y).mean())
Y[np.isinf(Y)]=0;Yb=minimum_filter(Y,11);os.makedirs('../upload/far',exist_ok=True)
im.resize((1024,1024),Image.LANCZOS).save('../upload/far/far_ground.png')
# 建物の色の表: 左 8 列は壁（8 階で 1 周）、右 8 列は屋上
TI=[(206,192,172),(188,192,196),(196,170,146),(170,168,162),(218,206,190),(160,170,180),(182,150,128),(150,142,134)];RO=[(142,143,141),(126,134,126),(156,151,143),(112,116,118),(136,146,138),(98,88,82),(86,92,100),(150,150,147)]
a=np.zeros((512,512,3),np.uint8)
for c in range(8):
    a[:,c*32:c*32+32]=np.array(TI[c])*.86;a[:,256+c*32:288+c*32]=RO[c]
    for f in range(8):a[f*64+18:f*64+46,c*32:c*32+32]=np.array(TI[c])*.42+np.array([16,20,24])
Image.fromarray(a).save('../upload/far/far_wall.png')
SK=set(json.load(open('skip.json')));C=280;B={};full=json.load(open('full_b.json'));nb=0
def add(P,g,h,seed):
    global nb
    P=P.buffer(-.12,join_style=2)
    if P.geom_type!='Polygon' or P.area<23 or h<4:return
    P=shapely.geometry.polygon.orient(P.simplify(.3));e=np.array(P.exterior.coords)[:-1];cx,cy=P.centroid.coords[0]
    k=(int((cx-A0)//C),int((cy-B0)//C));L=B.setdefault(k,[]);nb+=1;c=seed%8;u=(c+.5)/16;ur=(8.5+(seed//8)%8)/16;lo,hi=g-1.5,g+h-.12
    for p,q in zip(e,np.roll(e,-1,0)):
        n=np.array([q[1]-p[1],0,(q[0]-p[0])]);n/=np.linalg.norm(n)+1e-9;V=[(p[0],lo,p[1]),(q[0],lo,q[1]),(q[0],hi,q[1]),(p[0],hi,p[1])]
        L.append((V[0],V[1],V[2],n,u));L.append((V[0],V[2],V[3],n,u))
    for t in shapely.constrained_delaunay_triangles(Polygon(e)).geoms:
        t=np.array(shapely.geometry.polygon.orient(t).exterior.coords)[:3];L.append((*[(x,hi,y) for x,y in t],np.array([0,1,0]),ur))
for b in full['mesh']:
    if b['id'] not in SK:
        p=Polygon(b['p']).buffer(0)
        for q in getattr(p,'geoms',[p]):add(q,b['g'],b['h'],int(b['id'][:6],16))
for b in full['box']:
    if b['id'] not in SK:
        for q in b['b']:add(affinity.rotate(shapely.box(q[0]-q[2]/2,q[1]-q[3]/2,q[0]+q[2]/2,q[1]+q[3]/2),b['ang']),b['g'],b['h'],int(b['id'][:6],16))
print('建物',nb,'マス',len(B),round(time.time()-t0))
M=[];E=1020
def mesh(name,p,n,u,c,E):
    p=p-c
    for s in(-1,1):
        o=np.array([E*s]*3,float);p=np.concatenate([p,[o,o-[.05*s,0,0],o-[0,0,.05*s]]]);n=np.concatenate([n,[[0,1,0]]*3]);u=np.concatenate([u,[[0,0]]*3])
    q=np.unique(np.concatenate([p.round(3),n.round(3),u.round(5)],1),axis=0,return_index=True,return_inverse=True);i=q[1]
    M.append((name,p[i].astype('f4'),n[i].astype('f4'),u[i].astype('f4'),q[2].reshape(-1).astype('u4'),c))
S=lambda x,y,z:np.array([(x+400)*HS,y*HS,-(z+400)*HS])
for (i,j),L in sorted(B.items()):
    p=np.array([S(*v) for t in L for v in t[:3]]);n=np.repeat(np.array([t[3] for t in L],float),3,0);u=np.array([(t[4],-v[1]/25.6) for t in L for v in t[:3]]);u[:,1]-=np.floor(np.median(u[:,1]))
    mesh(f'fb_{i}_{j}',p,n,u,np.array([(A0+(i+.5)*C+400)*HS,120,-(B0+(j+.5)*C+400)*HS]),E)
N=14
for i in range(29):
  for j in range(12):
    X=[min(A0+i*C+k*20,3600) for k in range(N+1)];Z=[min(B0+j*C+k*20,1200) for k in range(N+1)]
    if X[0]>=3600 or Z[0]>=1200:continue
    y=[[Yb[min(H-1,int((z-B0)/PX)),min(W-1,int((x-A0)/PX))]-1.8 for x in X] for z in Z];p=[];u=[]
    for a in range(N):
        for b in range(N):
            if X[b+1]==X[b] or Z[a+1]==Z[a]:continue
            Q=[(b,a),(b+1,a),(b+1,a+1),(b,a+1)]
            for k in(0,1,2,0,2,3):
                bb,aa=Q[k];s=S(X[bb],0,Z[aa]);p.append((s[0],y[aa][bb],s[2]));u.append(((X[bb]-A0)/8000,1-(Z[aa]-B0)/3200))
    p=np.array(p);n=np.tile([0.,1,0],(len(p),1));mesh(f'fg_{i}_{j}',p,n,np.array(u),np.array([(A0+(i+.5)*C+400)*HS,10,-(B0+(j+.5)*C+400)*HS]),E)
G=[M[k::12] for k in range(12)];man={};tot=0
for gi,L in enumerate(G):
    b=b'';acc=[];bv=[];me=[];no=[]
    def ad(a,ty,ct,tg,mm=False):
        global b
        bv.append({'buffer':0,'byteOffset':len(b),'byteLength':a.nbytes,'target':tg});d={'bufferView':len(bv)-1,'componentType':ct,'count':len(a),'type':ty}
        if mm:d['min']=a.min(0).tolist();d['max']=a.max(0).tolist()
        acc.append(d);b+=a.tobytes();return len(acc)-1
    for n,p,nn,u,i,c in L:
        me.append({'name':n,'primitives':[{'attributes':{'POSITION':ad(p,'VEC3',5126,34962,True),'NORMAL':ad(nn,'VEC3',5126,34962),'TEXCOORD_0':ad(u,'VEC2',5126,34962)},'indices':ad(i,'SCALAR',5125,34963),'material':0}]});no.append({'name':n,'mesh':len(me)-1});man[n]=[gi,*[round(float(x),2) for x in c],len(i)//3]
    j=json.dumps({'asset':{'version':'2.0'},'scene':0,'scenes':[{'nodes':list(range(len(no)))}],'nodes':no,'meshes':me,'materials':[{'name':'m','pbrMetallicRoughness':{'metallicFactor':0}}],'accessors':acc,'bufferViews':bv,'buffers':[{'byteLength':len(b)}]}).encode();j+=b' '*(-len(j)%4)
    o=struct.pack('<III',0x46546C67,2,28+len(j)+len(b))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(b),0x4E4942)+b;open(f'../upload/far/far_{gi}.glb','wb').write(o);tot+=len(o);print(gi,len(L),round(len(o)/1e6,1),end=' | ')
json.dump(man,open('far_manifest.json','w'));print('\nメッシュ',len(M),'三角形',sum(v[4] for v in man.values()),'最大',max(v[4] for v in man.values()),'MB',round(tot/1e6),round(time.time()-t0),'秒')
