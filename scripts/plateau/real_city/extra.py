# 境目で抜けた建物・仮の運河のために消した隣の建物だけの追加分。メッシュ 5 棟は GLB、箱の建物は extra.json（Studio で Part にする）
import json,struct,numpy as np,shapely
from shapely.geometry import Polygon
import dem
HS=1/.28;R='068bad21 3249e53f 385bc89f 5c9c346e 613484eb 62062fa7 6dec9870 b76eaafa ca15e9a9 da6a99ba e091dfb1'.split()
M='23857fef d55ccb37 df23b42e 5bd30565 4a5d8ffd 8116b618 336a03c2 7e402e20 75f77c00 326d51c7 9b7da309 f3d291dc 2b712dd0 2976c2e4 3965d6bc 27d32a6e 77465809 3e412bba 51ace15b 31629901'.split()
sk=[i for i in json.load(open('skip_old.json')) if i not in R];json.dump(sk,open('skip.json','w'))
f=json.load(open('full_b.json'));W=set(R+M);T={b['id']:b for k in('mesh','box') for b in f[k] if b['id'] in W};assert len(T)==31
def style(b):
    h=int(b['id'][:4],16);u=b['use'];H_=b['h']
    if u in('412','414','415'):return 'apart'
    if u in('411','413'):return 'house' if H_<12 else 'apart'
    if H_>45:return ('curtain','office','punched')[h%3]
    if u in('401','421','422'):return ('office','curtain','office','punched')[h%4]
    if u in('402','403','404'):return ('punched','office','curtain','office')[h%4]
    return 'house' if H_<9 else ('punched','office','house')[h%3]
UN={'office':4,'curtain':4,'apart':3,'punched':3,'house':3};P={}
w=lambda x,y,z:((x+400)*HS,z*HS,-(y+400)*HS)
for b in T.values():
    if 'p' not in b:continue
    st=style(b);fl=UN[st];sh=4 if b['h']>7 and st!='house' else 0;up=max(1,round((b['h']-sh)/fl))*fl;g=b['g'];top=g+sh+up
    pg=Polygon(b['p']).buffer(0).simplify(.6);c=list(pg.exterior.coords);c=c if pg.exterior.is_ccw else c[::-1]
    def quad(n,p,q,y0,y1,k):
        nb=max(1,round(np.hypot(q[0]-p[0],q[1]-p[1])/3))*3/12;v=[(w(*p,y0),(0,1)),(w(*q,y0),(nb,1)),(w(*q,y1),(nb,1-k/12)),(w(*p,y1),(0,1-k/12))]
        P.setdefault(n,[]).extend([v[i] for i in(0,1,2,0,2,3)])
    for p,q in zip(c,c[1:]):
        if sh:quad(b['id']+'_shop',p,q,g,g+4,4)
        quad(b['id']+'_'+st,p,q,g+sh,top,up)
    for t in shapely.constrained_delaunay_triangles(pg).geoms:
        t=list(t.exterior.coords)[:3];a=(t[1][0]-t[0][0])*(t[2][1]-t[0][1])-(t[1][1]-t[0][1])*(t[2][0]-t[0][0])
        if a<0:t=[t[0],t[2],t[1]]
        P.setdefault(b['id']+'_roof',[]).extend([(w(*p,top),(p[0]*HS/30,p[1]*HS/30)) for p in t])
b=bytearray();acc=[];bv=[];me=[];no=[];man={}
def ad(a,ty,ct,tg,mm=False):
    bv.append({'buffer':0,'byteOffset':len(b),'byteLength':a.nbytes,'target':tg});d={'bufferView':len(bv)-1,'componentType':ct,'count':len(a),'type':ty}
    if mm:d['min']=a.min(0).tolist();d['max']=a.max(0).tolist()
    acc.append(d);b.extend(a.tobytes());return len(acc)-1
for n,V in P.items():
    p=np.array([v[0] for v in V]);u=np.array([v[1] for v in V],'f4');a=np.cross(p[1::3]-p[0::3],p[2::3]-p[0::3]);a/=np.linalg.norm(a,axis=1)[:,None]
    lo,hi=p.min(0),p.max(0);c=(lo+hi)/2;man[n]=[round(float(x),2) for x in(*c,*(hi-lo))]
    me.append({'name':n,'primitives':[{'attributes':{'POSITION':ad((p-c).astype('f4'),'VEC3',5126,34962,True),'NORMAL':ad(np.repeat(a,3,0).astype('f4'),'VEC3',5126,34962),'TEXCOORD_0':ad(u,'VEC2',5126,34962)},'indices':ad(np.arange(len(p),dtype='u4'),'SCALAR',5125,34963),'material':0}]});no.append({'name':n,'mesh':len(me)-1})
    if n.endswith('roof'):assert (a[:,1]>0).all()
j=json.dumps({'asset':{'version':'2.0'},'scene':0,'scenes':[{'nodes':list(range(len(no)))}],'nodes':no,'meshes':me,'materials':[{'name':'m','pbrMetallicRoughness':{'metallicFactor':0}}],'accessors':acc,'bufferViews':bv,'buffers':[{'byteLength':len(b)}]},separators=(',',':')).encode();j+=b' '*(-len(j)%4)
open('../upload/one/one_extra.glb','wb').write(struct.pack('<III',0x46546C67,2,28+len(j)+len(b))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(b),0x4E4942)+bytes(b))
cell=lambda x,y:f"{int((x+4400)//140)}_{int((y+2000)//140)}"
out={'mesh':[[n,cell(*Polygon(T[n[:8]]['p']).minimum_rotated_rectangle.centroid.coords[0])]+v for n,v in man.items()],'box':[{'id':b['id'],'h':b['h'],'g':b['g'],'ang':b['ang'],'use':b['use'],'b':b['b'],'k':cell(*b['b'][0][:2])} for b in T.values() if 'b' in b]}
json.dump(out,open('extra.json','w'),separators=(',',':'));print(len(out['mesh']),len(out['box']),list(man.items())[:3])
