"""外壁の PBR タイル（自作・写真なし）。1 タイル = 実物 12 m 四方。色/法線(OpenGL)/粗さ/金属"""
import numpy as np;from PIL import Image;from scipy.ndimage import gaussian_filter
N=1024;rng=np.random.default_rng(7);PX=N/12
def noise(s,a):
    k=max(2,N//s);n=rng.normal(size=(k,k));im=Image.fromarray(np.tile(n,(3,3)).astype('f4')).resize((3*N,3*N),3);z=np.asarray(im)[N:2*N,N:2*N];return z/z.std()*a
def mk(name,base,fn,bump=1.0,amt=6,ro=.85):
    c=np.ones((N,N,3))*np.array(base,float);h=np.zeros((N,N));r=np.full((N,N),ro);m=np.zeros((N,N))
    c+=noise(300,amt)[...,None]+noise(12,amt*.5)[...,None]
    def rect(x0,y0,x1,y1,col=None,z=None,rough=None,metal=None,add=False):
        a=slice(int(round(y0*PX)),int(round(y1*PX))),slice(int(round(x0*PX)),int(round(x1*PX)))
        if col is not None:c[a]=np.array(col,float)
        if z is not None:h[a]=z
        if rough is not None:r[a]=rough
        if metal is not None:m[a]=metal
    def glass(x0,y0,x1,y1,z=-.18):
        g=np.linspace(0,1,max(1,int(round(y1*PX))-int(round(y0*PX))))[:,None,None];t=rng.uniform(.75,1.2)
        rect(x0,y0,x1,y1,(48,58,60),z,.10,.0)
        a=slice(int(round(y0*PX)),int(round(y1*PX))),slice(int(round(x0*PX)),int(round(x1*PX)))
        c[a]=np.clip((np.array([54,64,66])*(1-g)+np.array([44,54,56])*g)*(.9+.2*(t-.75)/.45),35,68)
        if rng.random()<.45: # ブラインド
            d=y0+(y1-y0)*rng.uniform(.2,.7);rect(x0+.05,y0+.05,x1-.05,d,np.array([168,166,158])*rng.uniform(.72,1),None,.3)
    def tiles(w,hh,g=.012,dz=-.012):
        X=(np.arange(N)/PX)%w;Y=(np.arange(N)/PX)%hh;q=(X[None,:]<g)|(Y[:,None]<g);q&=(h==0);c[q]*=.8;h[q]=dz
        v=rng.uniform(.93,1.06,(int(round(12/hh)),int(round(12/w))));yi=np.minimum((np.arange(N)/PX/hh).astype(int),v.shape[0]-1);xi=np.minimum((np.arange(N)/PX/w).astype(int),v.shape[1]-1);s=(h==0)|q;c[s]*=v[np.ix_(yi,xi)][s][:,None]
    fn(rect,glass,tiles)
    H=gaussian_filter(h,1.2,mode="wrap")
    # くぼみの上と左に影（ごく弱い AO）
    ao=np.clip(np.roll(H,10,0)-H,0,.3)+np.clip(np.roll(H,6,1)-H,0,.3)*.6;c*=(1-np.clip(1.5*ao,0,.3))[...,None];c=np.clip(c,50*(c>=0)*0+36,240)
    gx=(np.roll(H,-1,1)-np.roll(H,1,1))/2*PX*bump;gy=(np.roll(H,-1,0)-np.roll(H,1,0))/2*PX*bump
    n=np.dstack([-gx,gy,np.ones_like(H)]);n/=np.linalg.norm(n,axis=2,keepdims=True)
    S=lambda a,s:Image.fromarray(np.clip(a,0,255).astype('u1')).save(f'../tex/{name}_{s}.png')
    S(c,'color');S((n+1)*127.5,'normal');S(r*255,'rough');S(m*255,'metal')
def office(R,G,T): # 横長の窓 4 m 階
    for f in range(3):
        y=f*4
        for b in range(4):
            G(b*3+.12,y+.9,b*3+1.47,y+2.9);G(b*3+1.53,y+.9,b*3+2.88,y+2.9)
        for b in range(4):R(b*3+1.47,y+.9,b*3+1.53,y+2.9,(150,152,154),-.1,.4,1)
        R(0,y+2.9,12,y+3.0,(205,204,200),.05)
    T(.6,.3)
def curtain(R,G,T):
    for f in range(3):
        for b in range(8):G(b*1.5+.04,f*4+.05,b*1.5+1.46,f*4+3.1,-.03)
        for b in range(8):R(b*1.5+.04,f*4+3.15,b*1.5+1.46,f*4+3.95,(58,68,72),-.03,.14)
    for b in range(8):R(b*1.5,0,b*1.5+.05,12,(176,180,184),.05,.35,1)
def apart(R,G,T): # バルコニー 3 m 階・2 戸
    for f in range(4):
        y=f*3
        for u in range(2):
            x=u*6;R(x+.15,y+.25,x+5.85,y+1.75,(120,116,110),-.5,.85)
            G(x+.5,y+.35,x+2.7,y+1.75,-.55);G(x+3.3,y+.35,x+5.5,y+1.75,-.55)
        R(0,y+1.75,12,y+2.95,(226,222,212),.06,.8);R(0,y+1.72,12,y+1.8,(150,150,150),.1,.4,1)
        for u in range(2):R(u*6-.0,y,u*6+.15,y+3,(212,208,198),.1)
def punched(R,G,T): # 小さめの窓とレンガ風タイル
    for f in range(4):
        for b in range(4):
            G(b*3+.8,f*3+.6,b*3+2.2,f*3+2.1);R(b*3+.7,f*3+2.1,b*3+2.3,f*3+2.2,(190,188,182),.06)
    T(.24,.075*2)
def house(R,G,T):
    for f in range(4):
        for b in range(3):G(b*4+1.2,f*3+.8,b*4+2.8,f*3+2.0,-.08);R(b*4+1.15,f*3+2.0,b*4+2.85,f*3+2.07,(170,170,168),.04)
    T(12,.25,.02,-.02)
def shop(R,G,T): # 1 階の店・字なし
    cs=[(178,72,58),(62,104,142),(214,170,84),(86,128,92),(230,226,218),(96,84,78),(196,120,70),(120,150,170)]
    for f in range(3):
        for b in range(4):
            x=b*3;y=f*4;R(x+.05,y+.15,x+2.95,y+1.0,cs[(b*3+f*5)%8],.12,.5);R(x+.1,y+1.0,x+2.9,y+3.9,(70,66,62),-.3,.5)
            G(x+.2,y+1.15,x+1.6,y+3.75,-.35);G(x+1.7,y+1.15,x+2.8,y+3.85,-.35)
            a=slice(int((y+1.2)*PX),int((y+1.7)*PX)),slice(int((x+.25)*PX),int((x+2.75)*PX))
def roof(R,G,T):T(3,3,.03,-.01)
mk('office',(186,182,174),office,ro=.5);mk('curtain',(120,134,146),curtain,amt=2,ro=.4);mk('apart',(212,208,198),apart,ro=.72);mk('punched',(158,146,136),punched,ro=.5);mk('house',(212,208,198),house,ro=.72);mk('shop',(150,146,140),shop);mk('roof',(150,152,150),roof,amt=9,ro=.9)
ns=['office','curtain','apart','punched','house','shop','roof'];im=Image.new('RGB',(7*400,800))
for i,n in enumerate(ns):
    im.paste(Image.open(f'../tex/{n}_color.png').resize((400,400)),(i*400,0));im.paste(Image.open(f'../tex/{n}_normal.png').resize((400,400)),(i*400,400))
im.save('../out/tex.png')
