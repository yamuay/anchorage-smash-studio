import pickle,glob,shapely,time
from shapely.ops import unary_union
from shapely.geometry import Polygon,box
t=time.time()
def P(*a):print(round(time.time()-t,1),*a,flush=True)
D=[pickle.load(open(f,'rb')) for f in glob.glob('look/[0-9]*_[0-9]*.pkl')]
P({k:(v.geom_type,round(v.area),shapely.get_num_coordinates(v)) for k,v in D[len(D)//2].items()})
car=unary_union([d['car'].simplify(.15).buffer(.04,quad_segs=1) for d in D]);P('union',shapely.get_num_coordinates(car))
C=shapely.simplify(car,.2).buffer(-2.9,quad_segs=2);P('inner')
C=C.buffer(-1.5,quad_segs=2).buffer(1.5,quad_segs=2);P('open',C.geom_type)
pickle.dump((car,C),open('look/carway.pkl','wb'))
L=[]
S=shapely.prepared.prep(car.buffer(-1.0,quad_segs=1));P('prep')
for p in getattr(C,'geoms',[C]):
    for r in p.interiors:
        h=Polygon(r).buffer(0)
        if h.area<5000 or h.geom_type!='Polygon':continue
        q=Polygon(h.exterior).buffer(4,quad_segs=3).buffer(-8,quad_segs=3).buffer(4,quad_segs=4)
        if q.geom_type!='Polygon':continue
        q=q.simplify(.2).exterior
        L.append((q,h.area,S.contains(q)))
P(len(L),sum(l[2] for l in L))
pickle.dump(L,open('look/loops.pkl','wb'))
