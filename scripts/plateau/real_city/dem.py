import math,os,numpy as np
from PIL import Image
from parse import KX,KY,LA0,LO0
Z=15;X0,X1,Y0,Y1=28248,28255,13132,13136
H=np.full(((Y1-Y0+1)*256,(X1-X0+1)*256),np.nan)
for x in range(X0,X1+1):
    for y in range(Y0,Y1+1):
        f=f'../data/dem5a/{x}_{y}.png'
        if os.path.exists(f):
            a=np.asarray(Image.open(f).convert('RGB')).astype(int);v=a[...,0]*65536+a[...,1]*256+a[...,2]
            h=np.where(v<2**23,v*.01,(v-2**24)*.01);h[v==2**23]=np.nan;H[(y-Y0)*256:(y-Y0+1)*256,(x-X0)*256:(x-X0+1)*256]=h
def px(x,y):
    lo=LO0+x/KX;la=LA0+y/KY;n=2**Z*256
    return (lo+180)/360*n-X0*256,(1-math.asinh(math.tan(math.radians(la)))/math.pi)/2*n-Y0*256
def h(x,y):
    i,j=px(x,y);i=int(i);j=int(j)
    return H[j,i] if 0<=j<H.shape[0] and 0<=i<H.shape[1] else np.nan
