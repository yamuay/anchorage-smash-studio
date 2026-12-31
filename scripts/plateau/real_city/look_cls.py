import pickle,glob,shapely,json
from shapely.ops import unary_union
from shapely.geometry import Point,LineString,box
D=[pickle.load(open(f,'rb')) for f in glob.glob('look/*_*.pkl')]
U=lambda k:unary_union([d[k].buffer(.02) for d in D])
block,BU,opn,wp,road=U('block'),U('BU'),U('opn'),U('wp'),U('road')
P=lambda g:[p for p in getattr(g,'geoms',[g]) if p.geom_type=='Polygon' and p.area>4]
free=block-BU.buffer(.8)
comp=P(block);tr=shapely.STRtree(comp)
def pick(pts):
    s=set()
    for q in pts:
        for i in tr.query(Point(q),predicate='intersects'):s.add(int(i))
        if not len(tr.query(Point(q),predicate='intersects')):print('なし',q)
    return unary_union([comp[i] for i in s])
sand=(pick([(-3700,10),(-3400,50),(-2700,250)])-wp).buffer(-9).buffer(9)&free
fk=box(-2230,640,-1560,840)&block;sand=unary_union([sand,(fk.buffer(-9).buffer(9))&free])
grass=pick([(-3700,-45),(-3300,30),(-2760,165)])&free
hill=box(-1620,120,-1040,640)&opn
mz=box(-1500,-1420,-15,-520)&opn
rail=LineString([(3100,1200),(2954,658),(2892,-8),(2870,-258),(2892,-758),(2870,-1217),(2933,-1633),(3183,-1967)]).buffer(60)&opn.buffer(-6).buffer(6)
plaza=box(-2880,-60,-2330,330)&free&pick([(-2830,30),(-2340,60)]).buffer(.1)
used=unary_union([sand,grass,hill,mz,rail,plaza])
R={'sand':[sand],'grass':[grass,hill,mz],'rail':[rail],'plaza':[plaza],'soil':[],'lot':[]}
for p in P((opn-used.buffer(1)).buffer(-1)):
    if p.area<900:continue
    c=p.representative_point();n=len(P(p.buffer(-20)))
    if p.area>2600 and n and c.y<-560 and True :R['soil'].append(p)
    else:R['lot'].append(p)
R={k:unary_union(v).simplify(.5) for k,v in R.items()};pickle.dump(R,open('look/cls.pkl','wb'));print({k:round(v.area) for k,v in R.items()})
