# TOWN-GODS-001: 「アンカレッジの神々のキック」（オーナーの別のゲーム）の神さま（Mixamo の骨つき FBX）から、街を歩く神さま用の 15 部品の R15（骨つき）を作る。
# coach/make_coach_r15.py（ガネーシャ）と同じ作り方。ちがいは: 名前・三角形の数・高さを引数で決める／色の画像は BSDF の Base Color につながった 1 枚をえらぶ。
# 使い方: blender -b --factory-startup --python make_god_r15.py -- <うでの開き（度）> <元の FBX> <書き出し先のフォルダ> <名前> <三角形の数> <高さ studs>
# 書き出し先は C:/tmp などユーザー名の入らない場所にする（FBX に書き出し先のパスが入るため）。
import bpy, bmesh, math, json, mathutils, sys
ARGS=sys.argv[sys.argv.index("--")+1:]
OUT=ARGS[2] if len(ARGS)>2 else "C:/tmp/gan_export"
NAME=ARGS[3]
TARGET=int(ARGS[4])
HEIGHT=float(ARGS[5])
OUTWARD=math.radians(float(ARGS[0]))
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=ARGS[1])
arm=bpy.data.objects["Armature"]; me=bpy.data.objects["Mesh_0"]
arm.animation_data_clear()
for pb in arm.pose.bones:
    pb.rotation_mode='QUATERNION'; pb.rotation_quaternion=(1,0,0,0); pb.location=(0,0,0); pb.scale=(1,1,1)
arm.data.pose_position='POSE'
bpy.context.view_layer.update()
AW=arm.matrix_world
# 武器を外す（2026-12-07・凍結仕様 SPEC §NG「武器」・Codex #280 P1）。T ポーズのまま、高さ H に対する割合で選ぶ。
# 環境変数 GOD_REMOVE に「color:<彩度の上限>:<明るさの下限>:<|x| の下限>」「box:<x0>:<x1>:<z0>:<z1>」
# 「seg:<x>:<y>:<z>:<半径>:<x>:<y>:<z>:<半径>:...」（折れ線のまわり）を ; で並べる（x は右が +・y は前が -・z は足もとが 0）。
# 外したあとの穴は、外した所のふちだけふさぐ
import os, colorsys
REMOVE=os.environ.get("GOD_REMOVE","").strip()
if REMOVE:
    dg=bpy.context.evaluated_depsgraph_get(); ev=me.evaluated_get(dg); em=ev.to_mesh()
    pos=[me.matrix_world@v.co for v in em.vertices]
    zmin=min(v.z for v in pos); Hh=max(v.z for v in pos)-zmin
    img0=None
    for mat in bpy.data.materials:
        if not mat.node_tree: continue
        for n in mat.node_tree.nodes:
            if n.type=='BSDF_PRINCIPLED':
                for l in n.inputs[0].links:
                    if l.from_node.type=='TEX_IMAGE': img0=l.from_node.image
    W0,H0=img0.size; px0=img0.pixels[:]
    uvd=me.data.uv_layers.active.data
    rules=[r.split(":") for r in REMOVE.split(";") if r]
    kill=set()
    for p in me.data.polygons:
        c=sum((pos[i] for i in p.vertices),mathutils.Vector())/len(p.vertices)
        x=c.x/Hh; z=(c.z-zmin)/Hh
        for r in rules:
            if r[0]=="box" and float(r[1])<=x<=float(r[2]) and float(r[3])<=z<=float(r[4]): kill.add(p.index)
            elif r[0]=="seg":
                q=mathutils.Vector((x,c.y/Hh,z)); nums=[float(t) for t in r[1:]]
                P=[(mathutils.Vector(nums[i:i+3]),nums[i+3]) for i in range(0,len(nums),4)]
                for k in range(len(P)-1):
                    (A,ra),(Bv,rb)=P[k],P[k+1]
                    t=max(0,min(1,(q-A).dot(Bv-A)/(Bv-A).length_squared))
                    if (q-(A+(Bv-A)*t)).length<=ra+(rb-ra)*t: kill.add(p.index); break
            elif r[0]=="color" and abs(x)>=float(r[3]):
                u=sum(uvd[l].uv.x for l in p.loop_indices)/p.loop_total; v=sum(uvd[l].uv.y for l in p.loop_indices)/p.loop_total
                k=(int((v%1)*H0)*W0+int((u%1)*W0))*4; h,sat,val=colorsys.rgb_to_hsv(*px0[k:k+3])
                if sat<=float(r[1]) and val>=float(r[2]): kill.add(p.index)
    ev.to_mesh_clear()
    bm=bmesh.new(); bm.from_mesh(me.data); bm.faces.ensure_lookup_table()
    edge_v=set(v for i in kill for v in bm.faces[i].verts)
    bmesh.ops.delete(bm,geom=[bm.faces[i] for i in kill],context='FACES')
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
    rim=[e for e in bm.edges if e.is_boundary and all(v in edge_v for v in e.verts)]
    if rim: bmesh.ops.holes_fill(bm,edges=rim,sides=0)
    bm.to_mesh(me.data); bm.free(); me.data.update()
    print("REMOVED",len(kill))
# lower arms: hang straight down, slightly outward
for side,sx in (("Left",1),("Right",-1)):
    pb=arm.pose.bones["mixamorig:%sArm"%side]
    hand=arm.pose.bones["mixamorig:%sHand"%side]
    head=AW@pb.head; tip=AW@hand.head
    cur=(tip-head).normalized()
    tgt=mathutils.Vector((sx*math.sin(OUTWARD),0,-math.cos(OUTWARD)))
    rot=cur.rotation_difference(tgt).to_matrix().to_4x4()
    Mw=AW@pb.matrix
    T=mathutils.Matrix.Translation(head)
    newMw=T@rot@T.inverted()@Mw
    pb.matrix=AW.inverted()@newMw
    bpy.context.view_layer.update()
    # straighten elbow too
    fa=arm.pose.bones["mixamorig:%sForeArm"%side]
    head2=AW@fa.head; tip2=AW@hand.head
    cur2=(tip2-head2).normalized()
    rot2=cur2.rotation_difference(tgt).to_matrix().to_4x4()
    T2=mathutils.Matrix.Translation(head2)
    fa.matrix=AW.inverted()@(T2@rot2@T2.inverted()@(AW@fa.matrix))
    bpy.context.view_layer.update()
joints={}
JMAP={"Root":"mixamorig:Hips","Waist":"mixamorig:Spine1","Neck":"mixamorig:Neck",
 "LeftShoulder":"mixamorig:LeftArm","LeftElbow":"mixamorig:LeftForeArm","LeftWrist":"mixamorig:LeftHand",
 "RightShoulder":"mixamorig:RightArm","RightElbow":"mixamorig:RightForeArm","RightWrist":"mixamorig:RightHand",
 "LeftHip":"mixamorig:LeftUpLeg","LeftKnee":"mixamorig:LeftLeg","LeftAnkle":"mixamorig:LeftFoot",
 "RightHip":"mixamorig:RightUpLeg","RightKnee":"mixamorig:RightLeg","RightAnkle":"mixamorig:RightFoot"}
for j,b in JMAP.items(): joints[j]=AW@arm.pose.bones[b].head
bpy.context.view_layer.objects.active=me
for m in list(me.modifiers):
    if m.type=='ARMATURE': bpy.ops.object.modifier_apply(modifier=m.name)
mwm=me.matrix_world.copy(); me.parent=None; me.matrix_world=mwm
bpy.data.objects.remove(arm)
bpy.ops.object.select_all(action='DESELECT'); me.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
me.data.calc_loop_triangles(); n=len(me.data.loop_triangles)
d=me.modifiers.new("dec","DECIMATE"); d.ratio=TARGET/n; bpy.ops.object.modifier_apply(modifier="dec")
# ground & center & scale
bb=[mathutils.Vector(c) for c in me.bound_box]
minz=min(v.z for v in bb); cx=(min(v.x for v in bb)+max(v.x for v in bb))/2; cy=(min(v.y for v in bb)+max(v.y for v in bb))/2
SCALE=HEIGHT/(max(v.z for v in bb)-minz)
X=mathutils.Matrix.Scale(SCALE,4)@mathutils.Matrix.Translation((-cx,-cy,-minz))
me.data.transform(X)
for k in joints: joints[k]=X@joints[k]
# part map
PART={"Hips":"LowerTorso","Spine":"LowerTorso","Spine1":"UpperTorso","Spine2":"UpperTorso","LeftShoulder":"UpperTorso","RightShoulder":"UpperTorso",
 "Neck":"Head","Head":"Head","HeadTop_End":"Head",
 "LeftArm":"LeftUpperArm","LeftForeArm":"LeftLowerArm","RightArm":"RightUpperArm","RightForeArm":"RightLowerArm",
 "LeftUpLeg":"LeftUpperLeg","LeftLeg":"LeftLowerLeg","LeftFoot":"LeftFoot","LeftToeBase":"LeftFoot","LeftToe_End":"LeftFoot",
 "RightUpLeg":"RightUpperLeg","RightLeg":"RightLowerLeg","RightFoot":"RightFoot","RightToeBase":"RightFoot","RightToe_End":"RightFoot"}
def part_of(bname):
    s=bname.replace("mixamorig:","")
    if s in PART: return PART[s]
    if s.startswith("LeftHand"): return "LeftHand"
    if s.startswith("RightHand"): return "RightHand"
    return "UpperTorso"
names={g.index:part_of(g.name) for g in me.vertex_groups}
R15=["LowerTorso","UpperTorso","Head","LeftUpperArm","LeftLowerArm","LeftHand","RightUpperArm","RightLowerArm","RightHand","LeftUpperLeg","LeftLowerLeg","LeftFoot","RightUpperLeg","RightLowerLeg","RightFoot"]
vw={}
for v in me.data.vertices:
    acc={}
    for g in v.groups: acc[names[g.group]]=acc.get(names[g.group],0)+g.weight
    s=sum(acc.values())
    vw[v.index]={k:w/s for k,w in acc.items()} if s>0 else {"UpperTorso":1.0}
me.vertex_groups.clear()
grp={n:me.vertex_groups.new(name=n) for n in R15}
for i,acc in vw.items():
    for k,w in acc.items():
        if w>0.001: grp[k].add([i],w,'REPLACE')
vpart={i:max(acc,key=acc.get) for i,acc in vw.items()}
import collections
fpart={}
for p in me.data.polygons:
    c=collections.Counter(vpart[i] for i in p.vertices); fpart[p.index]=c.most_common(1)[0][0]
# 面が 1 枚もない部品（そでの中にうでがかくれる・うでが多い神さま）は、Roblox が部品をなくして人形が作れない。
# その関節の間の真ん中にいちばん近い面を 4 枚だけ、その部品に回す（2026-12-07・アマテラスとカーリー）
SEG={"LeftUpperArm":("LeftShoulder","LeftElbow"),"LeftLowerArm":("LeftElbow","LeftWrist"),"RightUpperArm":("RightShoulder","RightElbow"),"RightLowerArm":("RightElbow","RightWrist"),
 "LeftUpperLeg":("LeftHip","LeftKnee"),"LeftLowerLeg":("LeftKnee","LeftAnkle"),"RightUpperLeg":("RightHip","RightKnee"),"RightLowerLeg":("RightKnee","RightAnkle")}
counts=collections.Counter(fpart.values())
for pn in R15:
    if counts.get(pn,0)>0: continue
    a_,b_=SEG.get(pn,(None,None))
    mid=(joints[a_]+joints[b_])/2 if a_ else joints[{"LeftHand":"LeftWrist","RightHand":"RightWrist","LeftFoot":"LeftAnkle","RightFoot":"RightAnkle","Head":"Neck"}.get(pn,"Root")]
    moved=0
    for p in sorted(me.data.polygons,key=lambda p:(p.center-mid).length):
        if moved>=4: break
        donor=fpart[p.index]
        if donor==pn or counts[donor]<=8: continue  # 回す側の部品を空にしない（受け入れるたびに数え直す・Codex #280 P2）
        counts[donor]-=1; fpart[p.index]=pn; counts[pn]+=1; moved+=1
    print("FILL",pn,moved)
    if moved==0: raise SystemExit("FILL できない部品: "+pn)
# armature
JP={"LowerTorso":"Root","UpperTorso":"Waist","Head":"Neck","LeftUpperArm":"LeftShoulder","LeftLowerArm":"LeftElbow","LeftHand":"LeftWrist","RightUpperArm":"RightShoulder","RightLowerArm":"RightElbow","RightHand":"RightWrist","LeftUpperLeg":"LeftHip","LeftLowerLeg":"LeftKnee","LeftFoot":"LeftAnkle","RightUpperLeg":"RightHip","RightLowerLeg":"RightKnee","RightFoot":"RightAnkle"}
PARENT={"LowerTorso":"HumanoidRootNode","UpperTorso":"LowerTorso","Head":"UpperTorso","LeftUpperArm":"UpperTorso","LeftLowerArm":"LeftUpperArm","LeftHand":"LeftLowerArm","RightUpperArm":"UpperTorso","RightLowerArm":"RightUpperArm","RightHand":"RightLowerArm","LeftUpperLeg":"LowerTorso","LeftLowerLeg":"LeftUpperLeg","LeftFoot":"LeftLowerLeg","RightUpperLeg":"LowerTorso","RightLowerLeg":"RightUpperLeg","RightFoot":"RightLowerLeg"}
ad=bpy.data.armatures.new("Rig"); ao=bpy.data.objects.new("Rig",ad); bpy.context.scene.collection.objects.link(ao)
bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode='EDIT')
eb={}
r=ad.edit_bones.new("Root"); r.head=(0,0,0); r.tail=(0,0,0.3); eb["Root"]=r
hr=ad.edit_bones.new("HumanoidRootNode"); hr.head=joints["Root"]; hr.tail=joints["Root"]+mathutils.Vector((0,0,0.3)); hr.parent=r; eb["HumanoidRootNode"]=hr
for n in R15:
    b=ad.edit_bones.new(n); b.head=joints[JP[n]]; b.tail=joints[JP[n]]+mathutils.Vector((0,0,0.3)); eb[n]=b
for n in R15: eb[n].parent=eb[PARENT[n]]
bpy.ops.object.mode_set(mode='OBJECT')
parts=R15; print("PARTS",len(parts))
objs=[]
for pn in parts:
    o=me.copy(); o.data=me.data.copy(); o.name=pn; o.data.name=pn
    bpy.context.scene.collection.objects.link(o)
    bm=bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if fpart[f.index]!=pn], context='FACES')
    loose=[v for v in bm.verts if not v.link_faces]; bmesh.ops.delete(bm, geom=loose, context='VERTS')
    bm.to_mesh(o.data); bm.free()
    o.data.calc_loop_triangles(); print("P",pn,len(o.data.loop_triangles))
    o.parent=ao; md=o.modifiers.new("Armature","ARMATURE"); md.object=ao
    objs.append(o)
bpy.data.objects.remove(me)
img=None
for mat in bpy.data.materials:
    if not mat.node_tree: continue
    for n in mat.node_tree.nodes:
        if n.type=='BSDF_PRINCIPLED':
            for l in n.inputs[0].links:
                if l.from_node.type=='TEX_IMAGE': img=l.from_node.image
img=img or bpy.data.images[0]
img.scale(1024,1024); img.filepath_raw=OUT+"/"+NAME+"_1024.png"; img.file_format='PNG'; img.save()
bpy.ops.object.select_all(action='DESELECT')
for o in objs: o.select_set(True)
ao.select_set(True)
bpy.ops.export_scene.fbx(filepath=OUT+"/"+NAME+"_r15_skin.fbx", use_selection=True, path_mode='COPY', embed_textures=False, bake_anim=False, add_leaf_bones=False, axis_forward='-Z', axis_up='Y', apply_scale_options='FBX_SCALE_ALL', object_types={'MESH','ARMATURE'}, use_armature_deform_only=True, armature_nodetype='NULL', primary_bone_axis='Y', secondary_bone_axis='X')
centers={}
for o in objs:
    bbw=[o.matrix_world@mathutils.Vector(c) for c in o.bound_box]
    centers[o.name]=[(min(v[i] for v in bbw)+max(v[i] for v in bbw))/2 for i in range(3)]
json.dump({"joints":{k:list(v) for k,v in joints.items()},"centers":centers},open(OUT+"/"+NAME+"_r15_skin.json","w"),indent=1)
# preview
scn=bpy.context.scene; scn.render.engine='BLENDER_WORKBENCH'; scn.display.shading.color_type='TEXTURE'; scn.display.shading.light='FLAT'
scn.render.resolution_x=600; scn.render.resolution_y=800
cam=bpy.data.cameras.new("c"); co=bpy.data.objects.new("c",cam); scn.collection.objects.link(co); scn.camera=co
h=HEIGHT
co.location=(0,-h*2.2,h*0.55); co.rotation_euler=(math.radians(90),0,0)
scn.render.filepath=OUT+"/"+NAME+"_front.png"; bpy.ops.render.render(write_still=True)
scn.display.shading.color_type='RANDOM'
scn.render.filepath=OUT+"/"+NAME+"_parts.png"; bpy.ops.render.render(write_still=True)
