import json,struct,re,glob,os,numpy as np,shapely,sys,time
from shapely.geometry import Polygon
from shapely import affinity
from PIL import Image,ImageDraw
from scipy.ndimage import minimum_filter
t0=time.time();HS=1/.28;A0,B0=-4400,-2000;PX=4;W,H=2000,800
os.makedirs('../upload/far3',exist_ok=True);SK=set(json.load(open('skip.json')));C=140;B={};full=json.load(open('full_b.json'));nb=0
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
    mesh(f'fc_{i}_{j}',p,n,u,np.array([(A0+(i+.5)*C+400)*HS,120,-(B0+(j+.5)*C+400)*HS]),E)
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
    o=struct.pack('<III',0x46546C67,2,28+len(j)+len(b))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(b),0x4E4942)+b;open(f'../upload/far3/far_{gi}.glb','wb').write(o);tot+=len(o);print(gi,len(L),round(len(o)/1e6,1),end=' | ')
json.dump(man,open('far3_manifest.json','w'));print('\nメッシュ',len(M),'三角形',sum(v[4] for v in man.values()),'最大',max(v[4] for v in man.values()),'MB',round(tot/1e6),round(time.time()-t0),'秒')
