import bpy,sys
from mathutils import Vector
def load(p):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=p)
    ao=next(o for o in bpy.data.objects if o.type=="ARMATURE"); r={}
    for o in bpy.data.objects:
        if o.type=="MESH":
            c=[o.matrix_world@v.co for v in o.data.vertices]; u=o.data.uv_layers[0].data
            r[o.name]=(len(o.data.polygons),[tuple(x) for x in c],[tuple(l.uv) for l in u],max(len([g for g in v.groups if g.weight>0]) for v in o.data.vertices),min(sum(g.weight for g in v.groups) for v in o.data.vertices))
    return r,{b.name:tuple(ao.matrix_world@b.head_local) for b in ao.data.bones}
for g in sys.argv[sys.argv.index("--")+1:]:
    a,ja=load("C:/tmp/hero-chars/gods/f/"+g+"_r15_skin.fbx"); b,jb=load("C:/tmp/hero-chars/gods/n/"+g+"_r15_skin.fbx")
    same=set(a)==set(b) and set(ja)==set(jb)
    dj=max((Vector(ja[k])-Vector(jb[k])).length for k in ja); dv=max((Vector(p)-Vector(q)).length for n in a for p,q in zip(a[n][1],b[n][1])); uv=max(abs(p[0]-q[0])+abs(p[1]-q[1]) for n in a for p,q in zip(a[n][2],b[n][2]))
    print("CMP",g,"names",same,"tris",sum(x[0] for x in a.values()),sum(x[0] for x in b.values()),"joint %.6f vert %.6f uv %.6f"%(dj,dv,uv),"maxinf",max(x[3] for x in b.values()),"minsum %.3f"%min(x[4] for x in b.values()))
