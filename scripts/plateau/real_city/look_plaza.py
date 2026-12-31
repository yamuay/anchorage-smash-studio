import pickle,glob,shapely
from shapely.ops import unary_union
from shapely.geometry import Point,box
import look2
D=[pickle.load(open(f,'rb')) for f in glob.glob('look/*_*.pkl')]
U=lambda k:unary_union([d[k].buffer(.02) for d in D])
R=pickle.load(open('look/clsv1.bak','rb'));block=U('block')
comp=[p for p in block.geoms if p.area>4];s=[p for p in comp if any(p.intersects(Point(q)) for q in((-2830,30),(-2340,60)))]
pl=unary_union(s)&box(-2880,-60,-2330,330)
for k in('sand','grass','rail','soil','lot'):
    if k=='lot':continue
    pl=pl-R[k].buffer(.1)
pl=pl.buffer(.05).simplify(.5)
print('前',R['plaza'].area,'後',pl.area,pl.bounds)
look2.show((-3000,-150,-2250,420),'look/plaza_b.png',1.2,((R['plaza'],(190,110,90)),(R['lot'],(90,90,90))))
R['plaza']=pl;R['lot']=R['lot']-pl.buffer(.1)
look2.show((-3000,-150,-2250,420),'look/plaza_a.png',1.2,((R['plaza'],(190,110,90)),(R['lot'],(90,90,90))))
pickle.dump(R,open('look/cls.pkl','wb'))
