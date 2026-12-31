import pickle,numpy as np,matplotlib;matplotlib.use('Agg');import matplotlib.pyplot as plt
from matplotlib.collections import PolyCollection
import dem
plt.rcParams['font.family']=['Yu Gothic']
bs=pickle.load(open('bldg.pkl','rb'));rs=pickle.load(open('road.pkl','rb'))
W=(450,1650,-900,100)
g=np.array([[dem.h(x,y) for x in range(W[0],W[1],20)] for y in range(W[2],W[3],20)]);print('地面の高さ m: 5/50/95%',np.nanpercentile(g,[5,50,95]),'欠け',np.isnan(g).mean())
z=[(b['z0'],dem.h(*np.mean(b['fp'][0],axis=0))) for b in bs if b['fp'] and W[0]<b['fp'][0][0][0]<W[1] and W[2]<b['fp'][0][0][1]<W[3]]
d=np.array([a-c for a,c in z]);print('建物の底−標高',np.nanpercentile(d,[5,50,95]))
fig,ax=plt.subplots(figsize=(15,12.6),dpi=100)
ax.add_collection(PolyCollection([r for r in rs if W[0]-50<r[0][0]<W[1]+50 and W[2]-50<r[0][1]<W[3]+50],fc='#bbb'))
P=[];C=[]
for b in bs:
    if b['fp'] and W[0]-50<b['fp'][0][0][0]<W[1]+50 and W[2]-50<b['fp'][0][0][1]<W[3]+50:
        for q in b['fp']:P.append(q);C.append(b['h'] or 0)
        a=np.array(b['fp'][0]);A=abs(np.dot(a[:,0],np.roll(a[:,1],1))-np.dot(a[:,1],np.roll(a[:,0],1)))/2
        if A>2500:c=a.mean(0);ax.text(*c,f"{b['h']:.0f}m\n{A/1000:.1f}k",fontsize=7,ha='center',va='center')
pc=PolyCollection(P,array=np.clip(C,0,70),cmap='viridis_r',ec='k',lw=.2,alpha=.8);ax.add_collection(pc)
import json
for m in json.load(open(__import__('os').environ['REPO']+'/src/shared/Town13Landmarks100.json',encoding='utf-8'))['list']:
    x=(m['lon']-dem.LO0)*dem.KX;y=(m['lat']-dem.LA0)*dem.KY
    if W[0]<x<W[1] and W[2]<y<W[3]:ax.plot(x,y,'r*');ax.text(x,y,m['name'],color='red',fontsize=9)
ax.set_xlim(W[0],W[1]);ax.set_ylim(W[2],W[3]);ax.set_aspect('equal');ax.set_xticks(range(450,1651,100));ax.set_yticks(range(-900,101,100));ax.grid(alpha=.3);plt.tight_layout();plt.savefig('../out/plan_tenjin.png')
