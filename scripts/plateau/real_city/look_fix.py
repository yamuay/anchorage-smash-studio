import pickle,shapely
from shapely.ops import unary_union
from shapely.geometry import Point,box
D=[pickle.load(open(f'look/{i}_{j}.pkl','rb')) for i in(1,2) for j in(2,)]
U=lambda k:unary_union([d[k].buffer(.02) for d in D])
c=[p for p in U('block').geoms if p.intersects(box(-2850,235,-2840,245)) or p.contains(Point(-2700,290))]
for p in c:print(round(p.area),[round(x) for x in p.bounds])
s=(unary_union(c)-U('wp')).buffer(-9).buffer(9)-U('BU').buffer(.8)
R=pickle.load(open('look/cls.pkl','rb'));s=s-R['grass'].buffer(.5);R['sand']=unary_union([R['sand'],s]).simplify(.5);R['lot']=R['lot']-s.buffer(.5)
pickle.dump(R,open('look/cls.pkl','wb'))
