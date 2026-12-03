"""TOWN-037 の見本の絵（糸島と宗像の名所）。town13_coast_kit.py を流して形を作り、地面・海・砂・池・JR ふうの高架・子ども（5 studs）を
絵のためだけに足して、Cycles の CPU でかく（FBX には入らない）。座標 = Blender の (x, y, z) = 新しい街の (x, z, 高さ)。

使い方: python docs/proposals/town13_coast/render_preview.py   （COAST_SAMPLES=24・COAST_SHOTS=futami,keya で一部だけ）
出力: docs/proposals/town13_coast/<COAST_TAG>_<名前>.jpg（前 = before・後 = after）。FBX は一時フォルダへ書く（assets/ は変えない）。
"""
import math
import os
import runpy
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
sys.argv = [sys.argv[0], "--", tempfile.mkdtemp()]
KIT = os.environ.get("COAST_KIT") or os.path.join(REPO, "assets", "blender", "town13_coast_kit.py")  # 前の絵は、前の台本の写しを assets/blender/ に置いて指す
TAG = os.environ.get("COAST_TAG", "preview")  # 出力の名前の頭（before / after）
os.environ.setdefault("COAST_LIMIT", "99999")
runpy.run_path(KIT, run_name="__coast__")

import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

scene = bpy.context.scene
SHOTS = (  # (名前, カメラ, 見る所, 画角, 大きさ)
    ("itoshima_far", (240, 70, 46), (318, 30, 0), 58, (1400, 860)),  # 遠く: 二見ヶ浦と芥屋の大門
    ("futami", (300, 9, 3.2), (300, -16, 3.2), 60, (1300, 860)),  # 浜から: 白い鳥居ごしの夫婦岩
    ("keya", (322, -34, 7), (326, 0, 6), 60, (1300, 860)),  # 海から: 柱状節理とほら穴
    ("keya_climb", (300, 34, 12), (330, 10, 6), 60, (1300, 860)),  # 陸から: 登れる柱の段
    ("shiraito", (298, 184, 6), (326, 190, 5), 60, (1300, 860)),  # 白糸の滝
    ("miyajidake_top", (-262, 70, 17), (-262, 0, 0.5), 48, (1300, 860)),  # 石段の上から海までまっすぐの参道
    ("miyajidake_up", (-262, 22, 4), (-262, 64, 7), 62, (1300, 860)),  # 参道から 123 段の石段
    ("munakata", (-246, 165, 12), (-262, 211, 2), 60, (1300, 860)),  # 宗像大社の辺津宮
    ("munakata_honden", (-254, 30 + 175, 4), (-262, 46 + 175, 3), 62, (1300, 860)),  # 拝殿と流造の本殿
    ("east_far", (-190, 60, 70), (-262, 120, 0), 58, (1400, 860)),  # 遠く: 宗像・福津と JR ふうの高架
    ("phone_futami", (300, 15, 6.5), (300, -10, 2.5), 70, (844, 390)),  # スマホの横画面の大きさ（遊ぶときのカメラに近い高さ）
    ("phone_miyajidake", (-262, 30, 7), (-262, 60, 5), 70, (844, 390)),
)
BASE = {"t13c_futami": (300.0, -4.0), "t13c_keya": (326.0, 0.0), "t13c_shiraito": (330.0, 190.0), "t13c_shiraito_Water": (330.0, 190.0),
        "t13c_miyajidake": (-262.0, 0.0), "t13c_munakata": (-262.0, 175.0)}


def mat(name, rgb, rough=0.85, alpha=1.0):
    mt = bpy.data.materials.new(name)
    mt.use_nodes = True
    b = next(n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in rgb) + (1.0,)
    b.inputs["Roughness"].default_value = rough
    if alpha < 1.0:
        b.inputs["Alpha"].default_value = alpha
    return mt


def box(x0, x1, y0, y1, z0, z1, mt):
    q = bpy.data.meshes.new("show")
    v = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    q.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    q.materials.append(mt)
    ob = bpy.data.objects.new("show", q)
    scene.collection.objects.link(ob)


def kid(x, y, z=0.0):
    for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, -0.04, 0, 2, (38, 52, 92)), (0.04, 1, 0, 2, (38, 52, 92)),
                                (-2, -1.04, 2, 4, (234, 190, 150)), (1.04, 2, 2, 4, (234, 190, 150)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
        box(x + a * 0.5, x + b * 0.5, y - 0.5, y + 0.5, z + c0, z + d0, mat("kid", col, 0.7))


# 形を基準点へ動かし、dazaifu の画像（色・でこぼこ・つや）をはる。滝の水は色だけ
tex = os.path.join(REPO, "assets", "meshes", "town13", "town13_dazaifu_")
pbr = bpy.data.materials.get("pbr_dazaifu")
pbr.use_nodes = True
nt = pbr.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
for key, socket, colour in (("color", "Base Color", True), ("roughness", "Roughness", False), ("metalness", "Metallic", False)):
    im = nt.nodes.new("ShaderNodeTexImage")
    im.image = bpy.data.images.load(tex + key + ".png")
    if not colour:
        im.image.colorspace_settings.name = "Non-Color"
    nt.links.new(im.outputs["Color"], bsdf.inputs[socket])
nim = nt.nodes.new("ShaderNodeTexImage")
nim.image = bpy.data.images.load(tex + "normal.png")
nim.image.colorspace_settings.name = "Non-Color"
nm = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(nim.outputs["Color"], nm.inputs["Color"])
nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
falls = mat("falls", (226, 240, 248), 0.3, 0.75)
for name, (bx, bz) in BASE.items():
    ob = bpy.data.objects[name]
    ob.location = (bx, bz, 0.0)
    if name.endswith("_Water"):
        ob.data.materials.clear()
        ob.data.materials.append(falls)

# 地面（今の陸と、広げる陸）・海・砂・池・JR ふうの高架
land, sand = mat("land", (126, 168, 96), 0.95), mat("sand", (238, 222, 172), 0.95)
sea, seabed = mat("sea", (58, 120, 150), 0.06, 0.82), mat("seabed", (70, 150, 196), 0.9)
pond = mat("pond", (52, 92, 104), 0.08)
box(240, 340, 0, 292, -3.0, 0.0, land)
box(-285, -180, 0, 292, -3.0, 0.0, land)
box(-430, 450, -230, 0, -3.2, -2.2, seabed)
box(-430, 450, -230, 0, -2.2, -0.8, sea)
box(287, 312, 0, 12, 0.0, 0.07, sand)  # 二見ヶ浦の浜
box(-285, -237, 0, 6, 0.0, 0.07, sand)  # 宮地嶽の浜
box(315, 324, 184, 196, 0.0, 0.05, pond)  # 白糸の滝つぼ
box(-272, -252, 187, 193, 0.0, 0.05, pond)  # 心字池（太鼓橋の下）
viaduct = mat("viaduct", (196, 196, 190), 0.8)
box(-236, -230, 4, 140, 2.6, 3.4, viaduct)
for z in range(10, 140, 12):
    box(-233.6, -232.4, z - 0.6, z + 0.6, 0.0, 2.6, viaduct)
for (x, y, z) in ((304.5, 1.5, 0), (331, 24, 0), (326, 13.6, 11.0), (316, 181, 0), (-264.5, 36, 0), (-258.5, 58, 6), (-259, 199, 0), (-267, 208, 0)):
    kid(x, y, z)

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
scene.cycles.samples = int(os.environ.get("COAST_SAMPLES", "24"))
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "AgX"
scene.render.image_settings.file_format = "JPEG"
scene.render.image_settings.quality = 86
only = os.environ.get("COAST_SHOTS")
for name, loc, look, fov, size in SHOTS:
    if only and name not in only.split(","):
        continue
    scene.render.resolution_x, scene.render.resolution_y = size
    cam.angle = math.radians(fov)
    co.location = loc
    co.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(HERE, "%s_%s.jpg" % (TAG, name))
    bpy.ops.render.render(write_still=True, scene=scene.name)
    print("saved", scene.render.filepath)
