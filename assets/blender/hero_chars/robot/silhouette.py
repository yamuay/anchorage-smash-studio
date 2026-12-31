"""多視点の照らし合わせ: 前と後の輪郭（前・横・うしろ・上）の重なり。blender -b ... -- <after のフォルダ>"""
import bpy, sys, numpy as np
F=sys.argv[-1]
def load(mode):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if mode=="before": bpy.ops.import_scene.fbx(filepath="C:/tmp/hero-chars/fbx/robot.fbx")
    else: bpy.ops.wm.open_mainfile(filepath=F+"/robot_low.blend")
    bpy.context.view_layer.update(); T=[]
    for o in bpy.data.objects:
        if o.type!="MESH" or "Marker" in o.name: continue
        o.data.calc_loop_triangles(); v=np.array([o.matrix_world@x.co for x in o.data.vertices]); T.append(v[np.array([t.vertices[:] for t in o.data.loop_triangles])])
    T=np.concatenate(T); T[...,2]-=T[...,2].min(); return T*5.15/T[...,2].max()
def ras(T,ax,n=500):
    im=np.zeros((n,n),bool); P=(T[...,ax]+np.array([2.6 if a<2 else .05 for a in ax]))/5.3*n
    for t in P:
        lo=np.maximum(np.floor(t.min(0)).astype(int),0); hi=np.minimum(np.ceil(t.max(0)).astype(int)+1,n); 
        x,y=np.meshgrid(np.arange(lo[0],hi[0])+.5,np.arange(lo[1],hi[1])+.5); s=[(t[(k+1)%3,0]-t[k,0])*(y-t[k,1])-(t[(k+1)%3,1]-t[k,1])*(x-t[k,0]) for k in range(3)]
        im[lo[1]:hi[1],lo[0]:hi[0]]|=(np.minimum.reduce(s)>=0)|(np.maximum.reduce(s)<=0)
    return im
a,b=load("before"),load("after")
for n,ax in (("front",(0,2)),("side",(1,2)),("top",(0,1))):
    p,q=ras(a,ax),ras(b,ax); print("IOU",n,round((p&q).sum()/(p|q).sum(),4))
