"""TOWN-LIGHT-001: HDRI（Poly Haven・CC0）2 つを、Roblox の空の 6 枚の画像にする。街の光のすじの画像（TownShaft.png）も作る。

使い方: python scripts/make_town_sky.py <.hdr のあるフォルダ> <書き出すフォルダ>
.hdr は大きいのでリポジトリに入れない（出どころと md5 は assets/manifest.json の AST-TOWN-LIGHT-001-*）。
"""
import sys
import cv2
import numpy as np
SRC, OUT = sys.argv[1], sys.argv[2]
S={'day':('kloofendal_48d_partly_cloudy_puresky_4k',(-0.5248,-0.5519)),'eve':('belfast_sunset_puresky_4k',(-0.8157,-0.5519))}
# 上の 2 つの数 = ゲームの太陽の向き（x, z）。写真の太陽をその方角へ回す
N=1024
a,b=np.meshgrid((np.arange(N)+.5)/N*2-1,(np.arange(N)+.5)/N*2-1); o=np.ones_like(a)
F={'ft':(a,-b,-o),'bk':(-a,-b,o),'lf':(o,-b,a),'rt':(-o,-b,-a),'up':(-b,o,-a),'dn':(b,-o,-a)}
for k,(f,az) in S.items():
    im=cv2.imread('%s/%s.hdr'%(SRC,f),cv2.IMREAD_UNCHANGED).astype(np.float32); H,W,_=im.shape
    lum=im.mean(2); y,x=np.unravel_index(cv2.GaussianBlur(lum,(0,0),4).argmax(),lum.shape)
    el=90-(y+.5)/H*180
    print(k,im.shape,'sun px',x,y,'elev',round(el,1),'max',lum.max(),'median upper',np.median(lum[:H//2]))
    # 写真の横の位置 = 方角 atan2(z, x)
    tgt=np.arctan2(az[1],az[0]); 
    cap=np.percentile(lum[:H//2],99.3); s=np.minimum(1,cap/np.maximum(lum,1e-6)); im=im*s[...,None]
    ex=(0.42 if k=='day' else 0.33)/np.median(lum[:H//2])
    row=im[H//2-6:H//2-5]; g=cv2.GaussianBlur(np.hstack([row]*3),(0,0),120)[:,W:2*W]; im[H//2+30:]=g
    for q in range(-6,30):
        w=(q+6)/36; im[H//2+q]=(row*(1-w)+g*w)[0]
    for n,(dx,dy,dz) in F.items():
        r=np.sqrt(dx*dx+dy*dy+dz*dz); t=np.arctan2(dz,dx)
        u=((t-tgt)/(2*np.pi)*W + x)%W; v=np.arccos(np.clip(dy/r,-1,1))/np.pi*H-.5
        # 地平線の下は、地平線のすぐ上の色をつづける
        pad=cv2.copyMakeBorder(im,0,0,0,4,cv2.BORDER_WRAP)
        c=cv2.remap(pad,u.astype(np.float32),v.astype(np.float32),cv2.INTER_LINEAR)*ex
        c=1-np.exp(-c*1.25)  # 明るすぎる所をなめらかに 0〜1 へ
        c=np.where(c<=.0031308,12.92*c,1.055*np.power(np.maximum(c,1e-8),1/2.4)-.055)
        cv2.imwrite('%s/TownSky_%s_%s.png'%(OUT,k,n),(np.clip(c,0,1)*255+.5).astype(np.uint8))
t=np.linspace(-1,1,128); x,y=np.meshgrid(t,t)
f=lambda v: np.clip(1-v*v,0,1)**1.6
im=np.full((128,128,4),255,np.uint8); im[...,3]=(f(x)*f(y)*255).astype(np.uint8)
cv2.imwrite('%s/TownShaft.png'%OUT,im)
