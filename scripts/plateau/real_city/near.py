import json,glob,re,os,struct,numpy as np
os.makedirs('../upload/near',exist_ok=True);R=[];seen={}
for f in sorted(glob.glob('../place3/d/*/g*.txt')):
    ch=os.path.basename(os.path.dirname(f))
    for n,m in json.load(open(f)).items():
        nm=f'{ch}-{n}';assert nm not in seen;seen[nm]=1
        v=np.array(m['v'],np.float64).reshape(-1,3)/100;t=np.array(m['t']).reshape(-1,3);uv=np.array(m['uv'],float).reshape(-1,2) if 'uv' in m else v[:,[0,2]]/30
        p=v[t].reshape(-1,3);u=uv[t].reshape(-1,2);a=np.cross(p[1::3]-p[0::3],p[2::3]-p[0::3]);l=np.linalg.norm(a,axis=1);k=l>1e-6
        if not k.any():continue
        a=a[k]/l[k,None];p=p.reshape(-1,3,3)[k].reshape(-1,3);u=u.reshape(-1,3,2)[k].reshape(-1,2);lo,hi=p.min(0),p.max(0);c=(lo+hi)/2;p=p-c;nn=np.repeat(a,3,0)
        q=np.unique(np.concatenate([p.round(3),nn.round(3),u.round(4)],1),axis=0,return_index=True,return_inverse=True);i=q[1]
        R.append((nm,p[i].astype('f4'),nn[i].astype('f4'),u[i].astype('f4'),q[2].reshape(-1).astype('u4'),c,hi-lo))
G=8;man={};big=max(float(r[6].max()) for r in R)
for gi in range(G):
    b=bytearray();acc=[];bv=[];me=[];no=[]
    def ad(a,ty,ct,tg,mm=False):
        bv.append({'buffer':0,'byteOffset':len(b),'byteLength':a.nbytes,'target':tg});d={'bufferView':len(bv)-1,'componentType':ct,'count':len(a),'type':ty}
        if mm:d['min']=a.min(0).tolist();d['max']=a.max(0).tolist()
        acc.append(d);b.extend(a.tobytes());return len(acc)-1
    for n,p,nn,u,i,c,s in R[gi::G]:
        me.append({'name':n,'primitives':[{'attributes':{'POSITION':ad(p,'VEC3',5126,34962,True),'NORMAL':ad(nn,'VEC3',5126,34962),'TEXCOORD_0':ad(u,'VEC2',5126,34962)},'indices':ad(i,'SCALAR',5125,34963),'material':0}]});no.append({'name':n,'mesh':len(me)-1})
        man[n]=[*[round(float(x),2) for x in c],*[round(float(x),2) for x in s]]
    j=json.dumps({'asset':{'version':'2.0'},'scene':0,'scenes':[{'nodes':list(range(len(no)))}],'nodes':no,'meshes':me,'materials':[{'name':'m','pbrMetallicRoughness':{'metallicFactor':0}}],'accessors':acc,'bufferViews':bv,'buffers':[{'byteLength':len(b)}]},separators=(',',':')).encode();j+=b' '*(-len(j)%4)
    o=struct.pack('<III',0x46546C67,2,28+len(j)+len(b))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(b),0x4E4942)+bytes(b);open(f'../upload/near/near_{gi}.glb','wb').write(o);print(gi,len(no),round(len(o)/1e6,1))
json.dump(man,open('near_manifest.json','w'),separators=(',',':'));print('最大の辺',big,len(man))
