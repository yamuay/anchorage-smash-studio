"""TOWN-LM100 east 組の見本の絵（1 か所 1 枚）。lm100_east_kit.py を流して形を作り、地面・子ども（5 studs）を
絵のためだけに足して、Cycles の CPU でかく（FBX には入らない）。上げてある画像（dazaifu・hakata・station の色・つや・金属・でこぼこ）をはる。

使い方: python docs/proposals/town_lm100/render_east.py   （EAST_SAMPLES=24・EAST_SHOTS=kinin,shiomi で一部だけ）
出力: docs/proposals/town_lm100/preview/<id>.jpg。FBX は一時フォルダへ書く（assets/ は変えない）。
"""
import math
import os
import runpy
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
OUTDIR = os.path.join(HERE, "preview")
os.makedirs(OUTDIR, exist_ok=True)
sys.argv = [sys.argv[0], "--", tempfile.mkdtemp()]
ns = runpy.run_path(os.path.join(REPO, "assets", "blender", "lm100_east_kit.py"), run_name="__east__")
LANDS = ns["LANDS"]
for fn in ns["BUILDERS"]:
    fn()

import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

scene = bpy.context.scene
TEX = {
    "dazaifu": os.path.join(REPO, "assets", "meshes", "town13", "town13_dazaifu_"),
    "hakata": os.path.join(REPO, "assets", "textures", "real_block", "stage_j", "hakata_"),
    "station": os.path.join(REPO, "assets", "textures", "real_block", "stage_j", "station_"),
}


def pbr(setname):
    mt = bpy.data.materials.get("show_" + setname)
    if mt:
        return mt
    mt = bpy.data.materials.new("show_" + setname)
    mt.use_nodes = True
    nt = mt.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    for key, socket, colour in (("color", "Base Color", True), ("roughness", "Roughness", False), ("metalness", "Metallic", False)):
        path = TEX[setname] + key + ".png"
        if not os.path.exists(path):
            continue
        im = nt.nodes.new("ShaderNodeTexImage")
        im.image = bpy.data.images.load(path)
        if not colour:
            im.image.colorspace_settings.name = "Non-Color"
        nt.links.new(im.outputs["Color"], bsdf.inputs[socket])
    path = TEX[setname] + "normal.png"
    if os.path.exists(path):
        nim = nt.nodes.new("ShaderNodeTexImage")
        nim.image = bpy.data.images.load(path)
        nim.image.colorspace_settings.name = "Non-Color"
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(nim.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mt


def mat(name, rgb, rough=0.85):
    mt = bpy.data.materials.new(name)
    mt.use_nodes = True
    b = next(n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in rgb) + (1.0,)
    b.inputs["Roughness"].default_value = rough
    return mt


def box(x0, x1, y0, y1, z0, z1, mt, coll):
    q = bpy.data.meshes.new("show")
    v = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    q.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    q.materials.append(mt)
    ob = bpy.data.objects.new("show", q)
    coll.objects.link(ob)


def kid(x, y, z, coll):
    for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, -0.04, 0, 2, (38, 52, 92)), (0.04, 1, 0, 2, (38, 52, 92)),
                                (-2, -1.04, 2, 4, (234, 190, 150)), (1.04, 2, 2, 4, (234, 190, 150)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
        box(x + a * 0.5, x + b * 0.5, y - 0.5, y + 0.5, z + c0, z + d0, mat("kid", col, 0.7), coll)


world = bpy.data.worlds.new("W")
scene.world = world
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (0.55, 0.7, 0.9, 1)
bg.inputs[1].default_value = 0.9
sun = bpy.data.lights.new("Sun", "SUN")
sun.energy, sun.angle, sun.color = 3.6, math.radians(0.8), (1.0, 0.95, 0.86)
so = bpy.data.objects.new("Sun", sun)
so.rotation_euler = (math.radians(48), 0, math.radians(-30))
scene.collection.objects.link(so)
cam = bpy.data.cameras.new("C")
cam.clip_end = 2000
co = bpy.data.objects.new("C", cam)
scene.collection.objects.link(co)
scene.camera = co
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = int(os.environ.get("EAST_SAMPLES", "24"))
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "AgX"
scene.render.image_settings.file_format = "JPEG"
scene.render.image_settings.quality = 86
scene.render.resolution_x, scene.render.resolution_y = 1200, 760
ground = mat("land", (126, 160, 100), 0.95)

# 1 か所ずつ、ほかを隠してかく。カメラ = 正面（−Y）の左ななめ上から、敷地の大きさに合わせる
# （見る所・カメラの向き・高さを 1 か所ずつ少し変える: 名所の目立つ物が見えるように）
VIEW = {  # id: (方角の度・0 = 正面・+ = 右から, 高さの割合, 見る所の高さ, 遠さの倍)
    "marineworld": (-30, 0.42, 2.0, 1.0), "uminakapark": (-25, 0.45, 4.0, 1.0), "kinin": (-30, 0.45, 2.5, 1.05),
    "shikaumi": (-28, 0.5, 4.0, 1.0), "shiomi": (-30, 0.5, 8.0, 1.1), "ganosu": (-20, 0.6, 1.0, 0.95),
    "wajiro": (-25, 0.45, 0.5, 0.95), "islandpark": (-30, 0.5, 2.0, 1.0), "minato100": (-30, 0.5, 4.0, 1.0),
    "kashiigu": (-25, 0.55, 3.0, 1.0), "najima": (-30, 0.45, 2.5, 1.05), "najimabashi": (-32, 0.38, 1.5, 0.85),
    "kaizuka": (-35, 0.42, 1.5, 0.75), "tachibana": (-30, 0.45, 6.0, 1.05),
}
only = os.environ.get("EAST_SHOTS")
for lid, L in LANDS.items():
    if only and lid not in only.split(","):
        continue
    coll = bpy.data.collections.new("show_" + lid)
    scene.collection.children.link(coll)
    for sname, mesh in L.meshes.items():
        ob = mesh.done(coll)
        ob.data.materials.clear()
        ob.data.materials.append(pbr(sname))
    x0, x1, y0, y1 = L.size
    box(x0 - 60, x1 + 60, y0 - 60, y1 + 60, -0.5, 0.0, ground, coll)
    kid((x0 + x1) / 2 + (x1 - x0) * 0.12, y0 + 3.0, 0.0, coll)
    for o in scene.objects:
        if o.type == "MESH":
            o.hide_render = o.name not in coll.objects
    ang, hr, lz, far = VIEW.get(lid, (-30, 0.45, 2.0, 1.0))
    r = max(x1 - x0, y1 - y0) * 1.05 * far
    a = math.radians(ang)
    loc = Vector((math.sin(a) * r, -math.cos(a) * r, r * hr))
    cam.angle = math.radians(50)
    co.location = loc
    co.rotation_euler = (Vector((0, 0, lz)) - loc).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUTDIR, "%s.jpg" % lid)
    bpy.ops.render.render(write_still=True, scene=scene.name)
    print("saved", scene.render.filepath)
