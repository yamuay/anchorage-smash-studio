import pickle,glob
from PIL import Image,ImageDraw
import shapely
def show(box_,out,s,extra=()):
    x0,y0,x1,y1=box_;im=Image.new('RGB',(int((x1-x0)*s),int((y1-y0)*s)),(150,150,150));d=ImageDraw.Draw(im)
    def dr(g,c):
        for p in getattr(g,'geoms',[g]):
            if p.geom_type!='Polygon' or p.is_empty:continue
            f=lambda r:[((x-x0)*s,(y1-y)*s) for x,y in r.coords]
            m=Image.new('1',im.size);q=ImageDraw.Draw(m);q.polygon(f(p.exterior),fill=1)
            for r in p.interiors:q.polygon(f(r),fill=0)
            im.paste(c,mask=m)
    w=shapely.box(*box_)
    for f in glob.glob('look/*_*.pkl'):
        D=pickle.load(open(f,'rb'))
        if not D['block'].intersects(w) and not D['wp'].intersects(w):continue
        for k,c in(('wp',(60,110,150)),('opn',(210,190,120)),('road',(70,70,75)),('BU',(120,60,60))):dr(D[k]&w,c)
    for g,c in extra:dr(g&w,c)
    for gx in range(int(x0//500+1)*500,int(x1),500):d.line([((gx-x0)*s,0),((gx-x0)*s,im.size[1])],fill=(255,0,0));d.text(((gx-x0)*s+2,2),str(gx),fill=(255,0,0))
    for gy in range(int(y0//500+1)*500,int(y1),500):d.line([(0,(y1-gy)*s),(im.size[0],(y1-gy)*s)],fill=(255,0,0));d.text((2,(y1-gy)*s+2),str(gy),fill=(255,0,0))
    im.save(out)
if __name__=='__main__':
    show((-4400,-2000,3600,1200),'look/all.png',.24)
    show((-4200,-900,-2300,400),'look/momo.png',.9)
