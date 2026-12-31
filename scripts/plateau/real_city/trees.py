# 木 4 種（広葉樹 3 色・松）。幹と葉を 1 つのメッシュに、色と陰は 1 枚の画像に焼く
import numpy as np,json,struct
from PIL import Image,ImageFilter
rng=np.random.default_rng(4)
def ico(n=1):
    t=(1+5**.5)/2;v=[(-1,t,0),(1,t,0),(-1,-t,0),(1,-t,0),(0,-1,t),(0,1,t),(0,-1,-t),(0,1,-t),(t,0,-1),(t,0,1),(-t,0,-1),(-t,0,1)];v=[np.array(q)/np.linalg.norm(q) for q in v]
    f=[(0,11,5),(0,5,1),(0,1,7),(0,7,10),(0,10,11),(1,5,9),(5,11,4),(11,10,2),(10,7,6),(7,1,8),(3,9,4),(3,4,2),(3,2,6),(3,6,8),(3,8,9),(4,9,5),(2,4,11),(6,2,10),(8,6,7),(9,8,1)]
    for _ in range(n):
        c={};g=[]
        def m(a,b):
            k=(min(a,b),max(a,b))
            if k not in c:q=v[a]+v[b];v.append(q/np.linalg.norm(q));c[k]=len(v)-1
            return c[k]
        for a,b,d in f:x,y,z=m(a,b),m(b,d),m(d,a);g+=[(a,x,z),(b,y,x),(d,z,y),(x,y,z)]
        f=g
    return np.array(v),np.array(f)
S=512;im=np.zeros((S,S,3))
base=[(74,104,48),(92,116,56),(66,92,58),(52,78,50)]
for i,b in enumerate(base):
    y0,x0=(i//2)*256,(i%2)*256;n=np.zeros((256,256))
    for k,a in((64,.5),(32,.9),(16,.6)):n+=a*np.asarray(Image.fromarray((rng.random((k,k))*255).astype('u1')).resize((256,256),Image.BICUBIC))/255
    n=(n-n.mean())/n.std();v=np.linspace(1.28,.52,256)[:,None]     # 上が明るく、下は陰
    im[y0:y0+256,x0:x0+256]=np.array(b)*(v*(1+.17*n))[...,None]
    bk=1+.18*np.repeat(rng.normal(size=(1,20)),256,0);im[y0:y0+256,x0+236:x0+256]=np.array((104,86,68) if i<3 else (112,78,58))*(bk*np.linspace(.7,1.05,256)[:,None])[...,None]
Image.fromarray(np.clip(im,0,255).astype('u1')).save('../upload/look/trees.png')
SPEC=[[((0,5.3,0),(2.3,1.9,2.2)),((1.25,4.5,.7),(1.6,1.3,1.5)),((-1.2,4.6,-.6),(1.7,1.4,1.6))],[((0,5.0,0),(2.0,2.4,2.0)),((.9,3.9,-.9),(1.5,1.2,1.5)),((-.8,4.2,1.0),(1.5,1.3,1.5))],[((.2,5.6,0),(2.5,1.6,2.4)),((-1.3,4.7,.8),(1.7,1.2,1.7)),((1.1,4.5,-.9),(1.7,1.2,1.6))],[((.5,6.4,.1),(2.1,.95,1.9)),((-.9,5.3,.7),(1.7,.75,1.5)),((.9,4.6,-.9),(1.5,.65,1.4))]]
out=[]
for i,sp in enumerate(SPEC):
    V=[];N=[];UV=[];F=[];x0,y0=(i%2)*.5,(i//2)*.5;lo=min(c[1]-r[1] for c,r in sp);hi=max(c[1]+r[1] for c,r in sp);cc=np.mean([c for c,r in sp],0)
    for c,r in sp:
        v,f=ico(1);d=1+.16*rng.normal(size=len(v)).clip(-1.5,1.5);p=v*d[:,None]*np.array(r)+np.array(c);b0=len(V)
        nn=p-(cc-np.array([0,1.2,0]));nn/=np.linalg.norm(nn,axis=1)[:,None];nn=nn*.6+v*.6;nn/=np.linalg.norm(nn,axis=1)[:,None]
        for q,m,w in zip(p,nn,v):V.append(q);N.append(m);UV.append((x0+.01+.44*(.5+.5*(w[0]*.7+w[2]*.7)),y0+.01+.48*np.clip(1-(q[1]-lo)/(hi-lo),0,1)))
        F+=(f+b0).tolist()
    lean=np.array([.0,0,0]) if i<3 else np.array([.5,0,.1]);R=[(0,.24),(2.2,.17),(sp[0][0][1]-.6,.1)];b0=len(V);K=6
    for y,r in R:
        for k in range(K+1):
            a=2*np.pi*k/K;V.append(np.array([r*np.cos(a),y,r*np.sin(a)])+lean*(y/6));N.append(np.array([np.cos(a),0,np.sin(a)]));UV.append((x0+.465+.03*k/K,y0+.01+.48*(1-y/7)))
    for j in range(2):
        for k in range(K):a=b0+j*(K+1)+k;c=a+K+1;F+=[(a,c,c+1),(a,c+1,a+1)]
    V=np.array(V,'f4');N=np.array(N,'f4');UV=np.array(UV,'f4');F=np.array(F,'u4')
    e=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]);bad=(e*N[F].sum(1)).sum(1)<0;F[bad]=F[bad][:,[0,2,1]]
    V/=.28;c=(V.min(0)+V.max(0))/2;out.append((f'tree{i+1}',V-c,N,UV,F));print(f'tree{i+1}',len(F),'中心',c.round(3),'大きさ',(V.max(0)-V.min(0)).round(2))
def glb(path,L):
    b=bytearray();acc=[];bv=[];me=[];no=[]
    def ad(a,ty,ct,tg,mm=False):
        bv.append({'buffer':0,'byteOffset':len(b),'byteLength':a.nbytes,'target':tg});d={'bufferView':len(bv)-1,'componentType':ct,'count':len(a),'type':ty}
        if mm:d['min']=a.min(0).tolist();d['max']=a.max(0).tolist()
        acc.append(d);b.extend(a.tobytes());return len(acc)-1
    for n,p,nn,u,i in L:
        me.append({'name':n,'primitives':[{'attributes':{'POSITION':ad(p.astype('f4'),'VEC3',5126,34962,True),'NORMAL':ad(nn.astype('f4'),'VEC3',5126,34962),'TEXCOORD_0':ad(u.astype('f4'),'VEC2',5126,34962)},'indices':ad(i.astype('u4').reshape(-1),'SCALAR',5125,34963),'material':0}]});no.append({'name':n,'mesh':len(me)-1})
    j=json.dumps({'asset':{'version':'2.0'},'scene':0,'scenes':[{'nodes':list(range(len(no)))}],'nodes':no,'meshes':me,'materials':[{'name':'m','pbrMetallicRoughness':{'metallicFactor':0}}],'accessors':acc,'bufferViews':bv,'buffers':[{'byteLength':len(b)}]},separators=(',',':')).encode();j+=b' '*(-len(j)%4)
    open(path,'wb').write(struct.pack('<III',0x46546C67,2,28+len(j)+len(b))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(b),0x4E4942)+bytes(b))
if __name__=='__main__':glb('../upload/look/trees.glb',out)
