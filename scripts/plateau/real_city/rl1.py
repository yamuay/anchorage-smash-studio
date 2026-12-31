import pickle,json,shapely
from PIL import Image,ImageDraw
R=pickle.load(open('look/cls.pkl','rb'));car,_=pickle.load(open('look/carway.pkl','rb'))
W=(2650,3400,-2000,1200);s=.55
f=lambda c:[((1200-y)*s,(x-W[0])*s*2) for x,y,*_ in c]
im=Image.new('RGB',(int(3200*s),int(750*s*2)),(250,250,250));d=ImageDraw.Draw(im)
def dr(g,c):
    for p in getattr(g,'geoms',[g]):
        if p.geom_type!='Polygon':continue
        d.polygon(f(p.exterior.coords),fill=c)
        for r in p.interiors:d.polygon(f(r.coords),fill=(250,250,250))
B=shapely.box(W[0],W[2],W[1],W[3])
dr(car&B,(200,200,200));dr(R['rail']&B,(200,150,90))
a=json.load(open('full_b.json'))
import numpy as np
for b in a['box']+a['mesh']:
    q=b['b'][0][:2] if 'b' in b else np.mean(b['p'],axis=0)[:2]
    if B.contains(shapely.Point(q)):
        if 'p' in b:d.polygon(f(b['p']),fill=(110,130,190))
        else:
            x,y=f([q])[0];d.ellipse((x-1,y-1,x+1,y+1),fill=(110,130,190))
im.save('look/rail.png');print(im.size,list(a['box'][0].items())[:3])
