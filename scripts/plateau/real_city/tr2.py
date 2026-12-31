import pickle
from PIL import Image,ImageDraw
import colorsys
L=pickle.load(open('look/loops.pkl','rb'));car,C=pickle.load(open('look/carway.pkl','rb'))
s=.24
im=Image.new('RGB',(1930,770),(245,245,245));d=ImageDraw.Draw(im);f=lambda c:[((x+4400)*s,(1200-y)*s) for x,y in c]
for p in car.geoms:
    if p.area<200:continue
    d.polygon(f(p.exterior.coords),fill=(190,190,190))
    for r in p.interiors:d.polygon(f(r.coords),fill=(245,245,245))
for i,(q,a,o) in enumerate(L):
    d.line(f(q.coords),fill=tuple(int(230*c) for c in colorsys.hsv_to_rgb(i*.381%1,1,1)),width=2)
    x,y=f([q.centroid.coords[0]])[0];d.text((x,y),str(i),fill=(0,0,0))
im.save('look/loops.png')
for i,(q,a,o) in enumerate(L):print(i,round(q.length),[round(v) for v in q.bounds],len(q.coords),q.is_ccw,end='; ')
