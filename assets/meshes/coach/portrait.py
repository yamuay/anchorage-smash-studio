# COACH-LOOK-001: 名所の話の板に出すコーチの顔（256 の PNG）を、make_coach_r15.py の書き出しから作る。
import bpy, math
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath="C:/tmp/gan_export/ganesha_r15_skin.fbx")
for o in bpy.data.objects:
    if o.type=='MESH':
        for m in o.data.materials:
            pass
img=bpy.data.images.load("C:/tmp/gan_export/ganesha_1024.png")
for o in bpy.data.objects:
    if o.type=='MESH':
        mat=bpy.data.materials.new("m"); mat.use_nodes=True
        t=mat.node_tree.nodes.new("ShaderNodeTexImage"); t.image=img
        mat.node_tree.links.new(t.outputs[0], mat.node_tree.nodes["Principled BSDF"].inputs[0])
        o.data.materials.clear(); o.data.materials.append(mat)
scn=bpy.context.scene
scn.render.engine='BLENDER_WORKBENCH'; scn.display.shading.color_type='TEXTURE'; scn.display.shading.light='FLAT'
scn.render.film_transparent=True
scn.render.resolution_x=256; scn.render.resolution_y=256
cam=bpy.data.cameras.new("c"); cam.type='ORTHO'; cam.ortho_scale=3.9
co=bpy.data.objects.new("c",cam); scn.collection.objects.link(co); scn.camera=co
# after import Y-up axes converted back: character height along Z, front -Y
co.location=(0,-10,3.55); co.rotation_euler=(math.radians(90),0,0)
scn.render.filepath="C:/tmp/gan_export/coach_portrait.png"; bpy.ops.render.render(write_still=True)
