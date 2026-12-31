"""HERO-ROBOT（3/3）: 前（今の FBX・ゲームの色）と後（新しい形と 4 枚の画像）を、同じ光・同じカメラで描く。
blender -b --factory-startup --python render.py -- before|after <画像のフォルダ> <出力> <front|q|back|near|foot,...> [幅]"""
import bpy, math, os, sys
from mathutils import Vector
A = sys.argv[sys.argv.index("--") + 1:]; MODE, TEX, OUT, VIEWS = A[0], A[1], A[2], A[3].split(","); WID = int(A[4]) if len(A) > 4 else 700
os.makedirs(OUT, exist_ok=True)
S = lambda c: tuple((v / 255) ** 2.2 for v in c) + (1.0,)
bpy.ops.wm.read_factory_settings(use_empty=True)
if MODE == "after": bpy.ops.wm.open_mainfile(filepath=TEX + "/robot_low.blend")
SC = bpy.context.scene


def mat(name, c, r, m=0.0, e=0.0):
    k = bpy.data.materials.new(name); k.use_nodes = True; b = next(n for n in k.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = S(c); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    if e: b.inputs["Emission Color"].default_value = S(c); b.inputs["Emission Strength"].default_value = e
    return k, b


eye = mat("eye", (110, 230, 205), 0.3, 0, 1.6)[0]
if MODE == "before":
    bpy.ops.import_scene.fbx(filepath="C:/tmp/hero-chars/fbx/robot.fbx")
    C = dict(orange=((240, 130, 40), .45, 0), charcoal=((58, 62, 70), .45, 0), steel=((150, 156, 164), .35, 1), cream=((238, 234, 222), .45, 0), amber=((255, 200, 90), .45, 0))
    M = {k: mat(k, *v)[0] for k, v in C.items()}; M["eye"] = eye
    obs = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in obs:
        if "Marker" in o.name: o.hide_render = True; continue
        o.data.materials.clear(); o.data.materials.append(M[o.name.split("__")[1].split(".")[0]])
    bpy.context.view_layer.update()
    vis = [o for o in obs if not o.hide_render]; zs = [(o.matrix_world @ v.co).z for o in vis for v in o.data.vertices]
    k = 5.15 / (max(zs) - min(zs)); print("SCALE", k)
    for o in obs:
        if o.parent is None: o.matrix_world = __import__("mathutils").Matrix.Scale(k, 4) @ o.matrix_world
else:
    h, b = mat("hero", (200, 200, 200), .5); t = h.node_tree
    def img(n, cs):
        q = t.nodes.new("ShaderNodeTexImage"); q.image = bpy.data.images.load("%s/hero_robot_%s.png" % (TEX, n)); q.image.colorspace_settings.name = cs; return q.outputs["Color"]
    t.links.new(img("color", "sRGB"), b.inputs["Base Color"]); t.links.new(img("roughness", "Non-Color"), b.inputs["Roughness"]); t.links.new(img("metalness", "Non-Color"), b.inputs["Metallic"])
    nm = t.nodes.new("ShaderNodeNormalMap"); t.links.new(img("normal", "Non-Color"), nm.inputs["Color"]); t.links.new(nm.outputs[0], b.inputs["Normal"])
    for o in bpy.data.objects:
        if o.type == "MESH": o.data.materials.clear(); o.data.materials.append(eye if "eye" in o.name else h); o.hide_render = False
g = bpy.data.meshes.new("g"); g.from_pydata([(-40, -40, 0), (40, -40, 0), (40, 40, 0), (-40, 40, 0)], [], [(0, 1, 2, 3)]); g.materials.append(mat("ground", (150, 146, 138), .85)[0]); SC.collection.objects.link(bpy.data.objects.new("g", g))
w = bpy.data.worlds.new("W"); SC.world = w; w.use_nodes = True; bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
# 空のグラデーション（鉄にうつりこむ物がいる）
tc = w.node_tree.nodes.new("ShaderNodeTexCoord"); sp = w.node_tree.nodes.new("ShaderNodeSeparateXYZ"); cr = w.node_tree.nodes.new("ShaderNodeValToRGB")
w.node_tree.links.new(tc.outputs["Generated"], sp.inputs[0]); w.node_tree.links.new(sp.outputs["Z"], cr.inputs[0]); w.node_tree.links.new(cr.outputs[0], bg.inputs[0])
e = cr.color_ramp.elements; e[0].position, e[0].color = 0.0, (0.62, 0.68, 0.74, 1); e[1].position, e[1].color = 0.6, (0.20, 0.38, 0.68, 1)
bg.inputs[1].default_value = 0.9
l = bpy.data.lights.new("Sun", "SUN"); l.energy = 3.6; l.angle = 0.02; l.color = (1, 0.95, 0.87); so = bpy.data.objects.new("Sun", l); so.rotation_euler = (math.radians(-48), 0, math.radians(-32)); SC.collection.objects.link(so)
cam = bpy.data.cameras.new("C"); co = bpy.data.objects.new("C", cam); SC.collection.objects.link(co); SC.camera = co
SC.render.engine = "CYCLES"; SC.cycles.device = "CPU"; SC.cycles.samples = 32; SC.cycles.use_denoising = True; SC.render.threads_mode = "FIXED"; SC.render.threads = 8
SC.view_settings.view_transform = "AgX"; SC.view_settings.look = "AgX - Medium High Contrast"; SC.render.image_settings.file_format = "PNG"
V = dict(front=((0, 9.4, 3.1), (0, 0, 2.6), 36, 1.25), q=((-5.6, 7.4, 3.6), (0, 0, 2.6), 36, 1.25), back=((5.4, -7.6, 3.6), (0, 0, 2.6), 36, 1.25), near=((-2.6, 4.2, 4.3), (-0.45, 0, 3.55), 36, 0.8), foot=((-2.8, 3.2, 1.6), (-0.4, 0.1, 0.85), 36, 0.8))
for n in VIEWS:
    p, a, f, asp = V[n]; co.location = p; co.rotation_euler = (Vector(a) - Vector(p)).to_track_quat("-Z", "Y").to_euler(); cam.angle = math.radians(f)
    SC.render.resolution_x, SC.render.resolution_y = WID, int(WID * asp); SC.render.filepath = "%s/%s_%s.png" % (OUT, MODE, n); bpy.ops.render.render(write_still=True); print("SAVED", n)
