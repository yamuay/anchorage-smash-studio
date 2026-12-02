import json,re,sys,matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle
R=sys.argv[1]; out=sys.argv[2]
lay=open(R+'/src/shared/Town13Layout.luau').read()
lots={m.group(1):tuple(map(float,m.groups()[1:])) for m in re.finditer(r'(\w+) = \{ owner = "[\w-]+", rect = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+)',lay)}
t=json.load(open(R+'/src/shared/Town13Town.json'))
tr=json.load(open(R+'/src/shared/Town13TrafficLayout.json'))
fig,ax=plt.subplots(figsize=(18,10))
def rect(r,**k): ax.add_patch(Rectangle((r[0],r[2]),r[1]-r[0],r[3]-r[2],**k))
rect((-285,340,-11,0),color='#9cf')
for n,r in lots.items():
    rect(r,fill=False,ec='green',lw=1.5); ax.text((r[0]+r[1])/2,(r[2]+r[3])/2,n,color='green',fontsize=8,ha='center')
for m in re.finditer(r'(\w+) = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+) \}',lay[lay.index('ROADS'):lay.index('BRIDGES')]):
    rect(tuple(map(float,m.groups()[1:])),color='#bbb',alpha=.6)
for q in t['landmarks']:
    rect(q['rect'],color='orange',alpha=.7); ax.text(q['x'],q['z'],q['id'],fontsize=8)
for q in t['fillers']: rect(q['rect'],color='#c96',alpha=.5)
for q in t['houses']: rect(q['rect'],color='#a55',alpha=.5)
for q in tr['roads']:
    p=q['loop']; ax.plot([a[0] for a in p],[a[1] for a in p],'b-',lw=.8)
for q in tr['rails']:
    p=q['center']; ax.plot([a[0] for a in p],[a[1] for a in p],'m-',lw=1.5); ax.text(p[0][0],p[0][1],q['id'],color='m',fontsize=7)
f=tr['airport']['fence']; rect((f['x0'],f['x1'],f['z0'],f['z1']),fill=False,ec='k',lw=2)

y=json.load(open(R+'/src/shared/Town13YamakasaLayout.json'))
cx=[p[0] for p in y['course']]; cz=[p[1] for p in y['course']]; ax.plot(cx,cz,'r-',lw=1)
for it in y['hakata']:
    if 'x0' in it: rect((it['x0'],it['x1'],it['z0'],it['z1']),color='purple',alpha=.4)
    elif 'x' in it and 'z' in it: ax.plot(it['x'],it['z'],'.',color='purple',ms=3)
sh=open(R+'/src/server/Town13Shrines.luau').read()
for m in re.finditer(r'x = (-?[\d.]+), z = (-?[\d.]+), turn',sh): ax.plot(float(m.group(1)),float(m.group(2)),'ks',ms=4)
for m in re.finditer(r'^\t\{ (-?[\d.]+), (-?[\d.]+), (-?[\d.]+), (-?[\d.]+), ',sh,re.M): rect(tuple(map(float,m.groups())),color='y',alpha=.6)
co=open(R+'/src/server/Town13Coast.luau').read()
for m in re.finditer(r'box\("\w+", (-?[\d.]+), (-?[\d.]+), [^,]+, [^,]+, (-?[\d.]+), (-?[\d.]+)',co): rect(tuple(map(float,m.groups())),color='c',alpha=.6)
for m in re.finditer(r'x = (-?[\d.]+), z = (-?[\d.]+) \}',co): ax.plot(float(m.group(1)),float(m.group(2)),'c^',ms=6)

ax.plot(0,0,'r*',ms=15)
ax.set_xlim(-290,345); ax.set_ylim(-15,300); ax.set_aspect('equal'); ax.grid(alpha=.3)
ax.set_title('x(+ right/west)  z(+ front/south). viewed from above, door at red star facing up')
plt.savefig(out,dpi=80,bbox_inches='tight')
