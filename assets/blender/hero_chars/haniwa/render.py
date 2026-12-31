"""HERO-ROBOT（3/3）: 前（今の FBX・ゲームの色）と後（新しい形と 4 枚の画像）を、同じ光・同じカメラで描く。
blender -b --factory-startup --python render.py -- before|after <画像のフォルダ> <出力> <front|q|back|near|foot,...> [幅]"""
import bpy, math, os, sys
from mathutils import Vector
A = sys.argv[sys.argv.index("--") + 1:]; MODE, TEX, OUT, VIEWS = A[0], A[1], A[2], A[3].split(","); WID = int(A[4]) if len(A) > 4 else 700
os.makedirs(OUT, exist_ok=True)
S = lambda c: tuple((v / 255) ** 2.2 for v in c) + (1.0,)
bpy.ops.wm.read_factory_settings(use_empty=True)
if MODE.startswith("after"): bpy.ops.wm.open_mainfile(filepath=TEX + "/haniwa_low.blend")
SC = bpy.context.scene


def mat(name, c, r, m=0.0, e=0.0):
    k = bpy.data.materials.new(name); k.use_nodes = True; b = next(n for n in k.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = S(c); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    if e: b.inputs["Emission Color"].default_value = S(c); b.inputs["Emission Strength"].default_value = e
    return k, b


K = MODE.split(":")[1]; MODE = MODE.split(":")[0]; U = 1 / 14
SHOW = dict(clay=(), stone=("stoneBody", "stoneHead"), thunder=("thunderBody",), boss=(), king=("kingBody", "kingHead"))[K]
DEF = dict(clay=((201, 132, 84), (150, 88, 54)), stone=((138, 142, 148), (92, 104, 96)), thunder=((236, 196, 64), (120, 92, 30)), boss=((226, 178, 70), (40, 70, 150)), king=((226, 178, 70), (150, 40, 40)))[K]
neon = mat("neon", (255, 240, 120), .4, 0, 2.0)[0]
def prim(t, size, c, m, rz=0):
    x, y, z = c; loc = (x * U, -z * U, y * U)
    if t == "ball": bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=0.5, location=loc); s_ = (size[0], size[2], size[1])
    elif t == "block": bpy.ops.mesh.primitive_cube_add(size=1, location=loc); s_ = (size[0], size[2], size[1])
    else: bpy.ops.mesh.primitive_cylinder_add(vertices=40, radius=0.5, depth=1, location=loc, rotation=(math.pi / 2, 0, 0) if t == "cylf" else (0, 0, 0)); s_ = (size[1], size[2], size[0])
    o = bpy.context.object; o.scale = [v * U for v in s_]; o.data.materials.append(m); o.rotation_euler.y += rz
    if t != "block":
        for p in o.data.polygons: p.use_smooth = len(p.vertices) < 5
if MODE == "before":
    M, T, BK, CR_, MS = mat("m", DEF[0], .9)[0], mat("t", DEF[1], .9)[0], mat("b", (34, 26, 22), .9)[0], mat("c", (250, 208, 70), .35, 1)[0], mat("mo", (96, 132, 72), .9)[0]
    for s in (-1, 1): prim("cyl", (16, 11, 11), (s * 7.5, 8, 0), T); prim("cyl", (20, 6.4, 6.4), (s * 18.5, 32, 0), M); prim("ball", (8, 8, 8), (s * 18.5, 21.5, 0), T); prim("cylf", (1.2, 5, 5), (s * 4.6, 56, -10.6), BK)
    prim("cyl", (7, 36, 36), (0, 18.5, 0), M); prim("cyl", (26, 30, 30), (0, 33, 0), M); prim("cyl", (2.6, 32, 32), (0, 30, 0), T); prim("cyl", (15, 22, 22), (0, 53.5, 0), M); prim("ball", (22, 18, 22), (0, 61, 0), M); prim("cylf", (1.2, 6.5, 6.5), (0, 49.6, -10.6), BK)
    if K == "stone":
        for s in (-1, 1): prim("block", (11, 7, 12), (s * 13, 45, 0), T)
        prim("ball", (15, 5, 15), (0, 68, 0), MS)
    if K == "thunder": prim("cyl", (1.4, 31, 31), (0, 38, 0), neon)
    if K == "king":
        prim("cyl", (4, 20, 20), (0, 69, 0), CR_); prim("cyl", (4, 32.5, 32.5), (0, 24, 0), T)
        for i in range(5): a = i / 5 * 2 * math.pi; prim("block", (3, 7, 3), (math.sin(a) * 8.5, 73.5, math.cos(a) * 8.5), CR_)
else:
    h, b = mat("hero", (200, 200, 200), .5); t = h.node_tree
    def img(n, cs):
        q = t.nodes.new("ShaderNodeTexImage"); q.image = bpy.data.images.load("%s/hero_haniwa_%s.png" % (TEX, n)); q.image.colorspace_settings.name = cs; return q.outputs["Color"]
    t.links.new(img("color_" + K, "sRGB"), b.inputs["Base Color"]); t.links.new(img("roughness", "Non-Color"), b.inputs["Roughness"]); t.links.new(img("metalness", "Non-Color"), b.inputs["Metallic"])
    nm = t.nodes.new("ShaderNodeNormalMap"); t.links.new(img("normal", "Non-Color"), nm.inputs["Color"]); t.links.new(nm.outputs[0], b.inputs["Normal"])
    for o in list(bpy.data.objects):
        nm_ = o.name.split("__")[0]
        if o.type != "MESH" or not (nm_ in SHOW or nm_ in ("legL", "legR", "armL", "armR", "body", "head")): bpy.data.objects.remove(o); continue
        o.data.materials.clear(); o.data.materials.append(h); o.hide_render = False
if K == "thunder":
    for s in (-1, 1): prim("block", (2.4, 13, 2.4), (s * 6, 73, 0), neon, s * math.radians(18))
g = bpy.data.meshes.new("g"); g.from_pydata([(-40, -40, 0), (40, -40, 0), (40, 40, 0), (-40, 40, 0)], [], [(0, 1, 2, 3)]); g.materials.append(mat("ground", (150, 146, 138), .85)[0]); SC.collection.objects.link(bpy.data.objects.new("g", g))
w = bpy.data.worlds.new("W"); SC.world = w; w.use_nodes = True; bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
# 空のグラデーション（鉄にうつりこむ物がいる）
tc = w.node_tree.nodes.new("ShaderNodeTexCoord"); sp = w.node_tree.nodes.new("ShaderNodeSeparateXYZ"); cr = w.node_tree.nodes.new("ShaderNodeValToRGB")
w.node_tree.links.new(tc.outputs["Generated"], sp.inputs[0]); w.node_tree.links.new(sp.outputs["Z"], cr.inputs[0]); w.node_tree.links.new(cr.outputs[0], bg.inputs[0])
e = cr.color_ramp.elements; e[0].position, e[0].color = 0.0, (0.62, 0.68, 0.74, 1); e[1].position, e[1].color = 0.6, (0.20, 0.38, 0.68, 1)
bg.inputs[1].default_value = 0.9
l = bpy.data.lights.new("Sun", "SUN"); l.energy = 3.6; l.angle = 0.02; l.color = (1, 0.95, 0.87); so = bpy.data.objects.new("Sun", l); so.rotation_euler = (math.radians(-48), 0, math.radians(-32)); SC.collection.objects.link(so)
cam = bpy.data.cameras.new("C"); co = bpy.data.objects.new("C", cam); SC.collection.objects.link(co); SC.camera = co
SC.render.engine = "CYCLES"; SC.cycles.device = "CPU"; SC.cycles.samples = 24; SC.cycles.use_denoising = True; SC.render.threads_mode = "FIXED"; SC.render.threads = 8
SC.view_settings.view_transform = "AgX"; SC.view_settings.look = "AgX - Medium High Contrast"; SC.render.image_settings.file_format = "PNG"
V = dict(front=((0, 9.4, 3.1), (0, 0, 2.6), 36, 1.25), q=((-5.2, 8.6, 3.9), (0, 0, 2.6), 36, 1.25), back=((5.4, -7.6, 3.6), (0, 0, 2.6), 36, 1.25), near=((-2.2, 4.6, 4.4), (-0.2, 0, 3.75), 36, 0.8), foot=((-2.8, 3.2, 1.6), (-0.4, 0.1, 0.85), 36, 0.8))
for n in VIEWS:
    p, a, f, asp = V[n]; co.location = p; co.rotation_euler = (Vector(a) - Vector(p)).to_track_quat("-Z", "Y").to_euler(); cam.angle = math.radians(f)
    SC.render.resolution_x, SC.render.resolution_y = WID, int(WID * asp); SC.render.filepath = "%s/%s_%s_%s.png" % (OUT, MODE, K, n); bpy.ops.render.render(write_still=True); print("SAVED", n)
