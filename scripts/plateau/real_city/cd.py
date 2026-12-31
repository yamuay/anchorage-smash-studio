import pickle
from PIL import Image,ImageDraw
R=pickle.load(open('look/cls.pkl','rb'));im=Image.open('look/all.png');s=.24
C=dict(sand=(255,235,170),grass=(80,200,70),rail=(230,60,230),plaza=(255,140,90),soil=(150,100,50),lot=(150,170,220))
for k,g in R.items():
    m=Image.new('1',im.size);d=ImageDraw.Draw(m);f=lambda r:[((x+4400)*s,(1200-y)*s) for x,y in r.coords]
    for p in getattr(g,'geoms',[g]):
        d.polygon(f(p.exterior),fill=1)
        for r in p.interiors:d.polygon(f(r),fill=0)
    im.paste(C[k],mask=m);print(k,round(g.area))
im.save('look/cls.png')
