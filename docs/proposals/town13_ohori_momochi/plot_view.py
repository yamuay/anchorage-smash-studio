# 扉からの見え方のざっくり絵（スマホの横長 19.5:9）。Town13Town.json の名所・ビル・家を箱で描く。TOWN-039: 大濠の池（水）と百道の浜（砂）も、うすい板で描く
import re
import json,sys,math,subprocess,matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import Polygon
plt.rcParams['font.family']=['IPAGothic']
R,ref,out,title=sys.argv[1],sys.argv[2],sys.argv[3],sys.argv[4]
yaw=math.radians(float(sys.argv[5]) if len(sys.argv)>5 else 0.0)
def rd(path):
    return json.load(open(R+'/'+path)) if ref=='WORK' else json.loads(subprocess.check_output(['git','-C',R,'show',ref+':'+path]))
t=rd('src/shared/Town13Town.json'); tr=rd('src/shared/Town13TrafficLayout.json')
eye=(0.0,4.0,1.0); fov=90; W,H=19.5,9
f=(W/H)/math.tan(math.radians(fov/2))  # 横の見える角度 90 度
def proj(x,y,z):
    # 前 = +z・右 = +x（画面の右）
    X,Z=x-eye[0],z-eye[2]
    cx=X*math.cos(yaw)-Z*math.sin(yaw); dz=X*math.sin(yaw)+Z*math.cos(yaw)
    if dz<0.5: return None
    return (cx/dz*f, (y-eye[1])/dz*f)
boxes=[]
names={'market':'魚市場','porttower':'港のタワー','one':'天神','twin':'天神の塔','station':'博多駅','terminal':'空港','ctower':'管制塔','dome':'ドーム','seatower':'海のタワー','canal':'運河のまち','mall':'商業施設','museum':'博物館','yagura':'お城','ezo':'遊びのビル','pagoda':'五重の塔','redbrick':'赤れんが','ukimido':'浮見堂'}
for q in t['landmarks']: boxes.append((q['rect'],q['top'],'#f0a040',names.get(q['id'],q['id'])))
for q in t['fillers']: boxes.append((q['rect'],q['top'],'#c8b090',None))
for q in t.get('houses',[]): boxes.append((q['rect'],q['top'],'#b07060',None))
lay=open(R+'/src/shared/Town13Layout.luau',encoding='utf-8').read() if ref=='WORK' else subprocess.check_output(['git','-C',R,'show',ref+':src/shared/Town13Layout.luau']).decode('utf-8')
w=re.search(r"\n\s*ohori = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+) \}",lay)
boxes.append((tuple(map(float,w.groups())),0.3,'#4a90c8','大濠の池'))
b=re.search(r"beach = \{ owner = \"[\w-]+\", rect = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+)",lay)
bx=tuple(map(float,b.groups())); boxes.append(((bx[0],bx[1],0.5,14),0.2,'#eedcae','百道の浜'))
f_=tr['airport']['fence']; boxes.append(((f_['x0'],f_['x1'],f_['z0'],f_['z1']),2.2,'#9ab',"滑走路"))
fig,ax=plt.subplots(figsize=(W/2,H/2))
ax.set_facecolor('#bfe3ff'); ax.add_patch(Polygon([(-9,0),(9,0),(9,-9),(-9,-9)],color='#d9d6c8'))
def dist(b):
    r=b[0]; cx=min(max(eye[0],r[0]),r[1]); cz=min(max(eye[2],r[2]),r[3]); return math.hypot(cx-eye[0],cz-eye[2])
labels=[]
for r,h,c,lab in sorted(boxes,key=dist,reverse=True):
    x0,x1,z0,z1=r
    faces=[[(x0,0,z0),(x1,0,z0),(x1,h,z0),(x0,h,z0)],[(x0,0,z0),(x0,0,z1),(x0,h,z1),(x0,h,z0)],[(x1,0,z0),(x1,0,z1),(x1,h,z1),(x1,h,z0)],[(x0,h,z0),(x1,h,z0),(x1,h,z1),(x0,h,z1)]]
    for k,fc in enumerate(faces):
        p=[proj(*v) for v in fc]
        if None in p: continue
        ax.add_patch(Polygon(p,closed=True,fc=c,ec='#555',lw=0.3,alpha=1 if k!=3 else .9))
    if lab:
        pts=[proj(*v) for fc in faces for v in fc]; pts=[p for p in pts if p]
        xs=[min(max(p[0],-W/H*0.97),W/H*0.97) for p in pts]; ys=[p[1] for p in pts]
        if pts and max(p[0] for p in pts)>-W/H and min(p[0] for p in pts)<W/H:
            labels.append(((min(xs)+max(xs))/2, max(ys)+0.03, lab))
for x,y,lab in labels: ax.text(x,min(y,0.95),lab,fontsize=7,ha='center',zorder=10,bbox=dict(fc='white',ec='none',alpha=.8,pad=1))
ax.text(-W/H*0.97,-0.7,'← 左',fontsize=8); ax.text(W/H*0.97,-0.7,'右 →',fontsize=8,ha='right')
ax.set_xlim(-W/H,W/H); ax.set_ylim(-0.75,1.0); ax.set_xticks([]); ax.set_yticks([])
ax.set_title(title,fontsize=9)
plt.savefig(out,dpi=110,bbox_inches='tight')
