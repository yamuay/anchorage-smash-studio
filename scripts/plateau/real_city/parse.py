"""PLATEAU 福岡市 2024 の CityGML → 真北そろえ・実寸 m の建物表。x=東 m, y=北 m（原点=ジム）。"""
import glob,math,os,pickle,sys,time
import xml.etree.ElementTree as ET
from multiprocessing import Pool
B="{http://www.opengis.net/citygml/building/2.0}";G="{http://www.opengis.net/gml}";T="{http://www.opengis.net/citygml/transportation/2.0}"
LA0,LO0=33.5945,130.3895
# 緯度33.59の楕円体の長さ（GRS80）
e2=0.00669438002290;a=6378137.0;s=math.sin(math.radians(LA0));N=a/math.sqrt(1-e2*s*s);M=a*(1-e2)/(1-e2*s*s)**1.5
KX=math.radians(1)*N*math.cos(math.radians(LA0));KY=math.radians(1)*M
def polys(el):
    out=[]
    for p in el.iter(G+"Polygon"):
        ex=p.find(G+"exterior");pl=ex.find(".//"+G+"posList") if ex is not None else None
        if pl is None: continue
        v=list(map(float,pl.text.split()));q=[((v[i+1]-LO0)*KX,(v[i]-LA0)*KY,v[i+2]) for i in range(0,len(v)-2,3)]
        if q[0]==q[-1]:q=q[:-1]
        if len(q)>=3:out.append(q)
    return out
def bldg(f):
    r=[]
    for _,b in ET.iterparse(f):
        if b.tag!=B+"Building":continue
        h=b.find(B+"measuredHeight");h=float(h.text) if h is not None else None
        st=b.find(B+"storeysAboveGround");us=b.find(B+"usage")
        surf=[]
        for k,t in(("roof","RoofSurface"),("wall","WallSurface"),("ground","GroundSurface")):
            for x in b.iter(B+t):surf+=[(k,q) for q in polys(x)]
        l1=b.find(".//"+B+"lod1Solid");l0=b.find(".//"+B+"lod0RoofEdge") 
        if l0 is None:l0=b.find(".//"+B+"lod0FootPrint")
        L1=polys(l1) if l1 is not None else [];z=[p[2] for q in L1 for p in q]
        fp=None
        if L1:
            flat=[q for q in L1 if max(p[2] for p in q)<min(z)+.05]
            fp=flat or None
        if not fp and l0 is not None:fp=polys(l0)
        r.append(dict(id=b.get(G+"id"),h=h,z0=min(z) if z else None,z1=max(z) if z else None,st=st.text if st is not None else None,use=us.text if us is not None else None,fp=[[(p[0],p[1]) for p in q] for q in fp or []],lod2=surf))
        b.clear()
    return r
def road(f):
    r=[]
    for _,b in ET.iterparse(f):
        if b.tag==T+"Road":
            r+= [[(p[0],p[1]) for p in q] for q in polys(b)];b.clear()
    return r
if __name__=="__main__":
    t=time.time()
    with Pool(8) as p:
        bs=sum(p.map(bldg,sorted(glob.glob("../data/bldg/*.gml")),chunksize=1),[]);rs=sum(p.map(road,sorted(glob.glob("../data/tran/*.gml")),chunksize=1),[])
    pickle.dump(bs,open("bldg.pkl","wb"));pickle.dump(rs,open("road.pkl","wb"));print(len(bs),len(rs),round(time.time()-t,1),"s")
