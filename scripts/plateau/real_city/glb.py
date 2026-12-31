# geo.json → 200 m マスごとの GLB（部品名 = メッシュ名、中心をそろえ、置き場所は manifest.json）
import json,struct,numpy as np,os,re
g=json.load(open('geo.json'));T={};man={}
W=5*0;S=714.29
for n,m in g.items():
    if not isinstance(m,dict) or 'v' not in m:continue
    v=np.array(m['v'],np.float32).reshape(-1,3)/100;t=np.array(m['t'],np.uint32).reshape(-1,3)
    lo,hi=v.min(0),v.max(0);c=(lo+hi)/2
    k=re.match(r'[a-z]+_(\d+)_(\d+)$',n);k=(int(k[1]),int(k[2])) if k and not n.startswith('bld') else (int((c[0]+2142.9)//S),int((c[2]+1785.7)//S))
    uv=np.array(m['uv'],np.float32).reshape(-1,2) if 'uv' in m else v[:,[0,2]]/30
    # 面ごとの法線（角をくっきり）
    p=(v-c)[t].reshape(-1,3);u=uv[t].reshape(-1,2);a=np.cross(p[1::3]-p[0::3],p[2::3]-p[0::3]);l=np.linalg.norm(a,axis=1,keepdims=True);keep=(l>1e-6)[:,0];a=(a/np.maximum(l,1e-9))
    p=p.reshape(-1,3,3)[keep].reshape(-1,3);u=u.reshape(-1,3,2)[keep].reshape(-1,2);nn=np.repeat(a[keep],3,0)
    q=np.unique(np.concatenate([p.round(3),nn.round(3),u.round(4)],1),axis=0,return_index=True,return_inverse=True)
    T.setdefault(k,[]).append((n,p[q[1]].astype('f4'),nn[q[1]].astype('f4'),u[q[1]].astype('f4'),q[2].reshape(-1).astype('u4')));man[n]=[*(round(float(x),3) for x in c),*(round(float(x),3) for x in hi-lo),len(p)//3]
os.makedirs('../upload/geo',exist_ok=True);tot=0
for k,L in sorted(T.items()):
    b=b'';acc=[];bv=[];me=[];no=[]
    def add(a,ty,ct,tg,mm=False):
        global b
        bv.append({'buffer':0,'byteOffset':len(b),'byteLength':a.nbytes,'target':tg});d={'bufferView':len(bv)-1,'componentType':ct,'count':len(a),'type':ty}
        if mm:d['min']=a.min(0).tolist();d['max']=a.max(0).tolist()
        acc.append(d);b+=a.tobytes();b+=b'\0'*(-len(b)%4);return len(acc)-1
    for n,p,nn,u,i in L:
        x={'POSITION':add(p,'VEC3',5126,34962,True),'NORMAL':add(nn,'VEC3',5126,34962),'TEXCOORD_0':add(u,'VEC2',5126,34962)}
        me.append({'name':n,'primitives':[{'attributes':x,'indices':add(i,'SCALAR',5125,34963),'material':0}]});no.append({'name':n,'mesh':len(me)-1,'translation':man[n][:3]})
    j=json.dumps({'asset':{'version':'2.0'},'scene':0,'scenes':[{'nodes':list(range(len(no)))}],'nodes':no,'meshes':me,'materials':[{'name':'m','pbrMetallicRoughness':{'baseColorFactor':[.7,.7,.7,1],'metallicFactor':0}}],'accessors':acc,'bufferViews':bv,'buffers':[{'byteLength':len(b)}]}).encode();j+=b' '*(-len(j)%4)
    o=struct.pack('<III',0x46546C67,2,28+len(j)+len(b))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(b),0x4E4942)+b
    open(f'../upload/geo/t_{k[0]}_{k[1]}.glb','wb').write(o);tot+=len(o)
json.dump(man,open('manifest.json','w'));print('マス',len(T),'部品',len(man),'最多',max(len(L) for L in T.values()),'合計MB',round(tot/1e6,1),sorted(T)[:3],sorted(T)[-1])
