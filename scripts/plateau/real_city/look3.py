import sys,pickle,json
I,J=int(sys.argv[1]),int(sys.argv[2])
s=open('geo2.py',encoding='utf8').read()
a=s[:s.index("L=[('road',car")];b=s[s.index("BP=[Polygon"):s.index("0 and print('広い")];c=s[s.index("ll=lambda"):s.index("flat('park'")]
exec(a.replace("open('full_b.json')","open('full_b.json')")+b+c)
R=pickle.load(open('look/cls.pkl','rb'));clip=box(W[0],W[2],W[1],W[3]);M={}
def tile(x,y):return f'{int((x+4400)//400)}_{int((y+2000)//400)}'
def flat2(name,g,o):
    for i in range(int(800/D)):
        for j in range(int(800/D)):
            x0=W[0]+i*D;y0=W[2]+j*D
            if not g.intersects(box(x0,y0,x0+D,y0+D)):continue
            for tr in(Polygon([(x0,y0),(x0+D,y0),(x0+D,y0+D)]),Polygon([(x0,y0),(x0+D,y0+D),(x0,y0+D)])):
                hh=[Hg(*p) for p in list(tr.exterior.coords)[:3]];A=np.array([[*p,1] for p in list(tr.exterior.coords)[:3]]);kk=np.linalg.solve(A,hh)
                for q in polys(g&tr):
                    for t in shapely.constrained_delaunay_triangles(q).geoms:
                        P=up(list(t.exterior.coords)[:3]);add(name+'_'+tile(*tr.centroid.coords[0]),P,[kk[0]*p[0]+kk[1]*p[1]+kk[2]+o for p in P])
for k,g in R.items():
    g=(g&clip) if k=='grass' else (g&clip)-park.buffer(.3)
    if not g.is_empty:flat2(k,g,.27 if k=='grass' else .225)
json.dump({n:{'v':m['v'],'t':m['t']} for n,m in M.items()},open(f'look/o_{I}_{J}.json','w'));print(I,J,sum(len(m['t'])//3 for m in M.values()))
