"""TOWN-026 の確かめる絵（作り直す前と後を、同じ光・同じカメラでかく）。town13_dazaifu_kit.py と render_before.py が読む。
地面・池の水・子ども（5 studs・大きさの目安）は、絵のためだけ（FBX には入らない）。Cycles・CPU。
座標 = Blender の (x, y, z) = 新しい街の (x, z, 高さ)。"""
import math
import os

import bpy
from mathutils import Vector

DZ = 24.0
SHOTS = (  # (名前, カメラ, 見る所, 画角, 大きさ)
    ("dazaifu_far", (20, 132, 46), (20, 222, 0), 58, (1400, 900)),  # 遠く: 参道・池・楼門・本殿・回廊
    ("dazaifu_romon", (9, 196, 4.2), (20, 218, 5.0), 62, (1300, 900)),  # 近く: 橋と楼門
    ("dazaifu_honden", (13, 233, 3.2), (20, 252, 5.0), 64, (1300, 900)),  # 近く: 本殿
    ("dazaifu_sando", (20, 171, 2.6), (20, 192, 3.0), 66, (1300, 900)),  # 近く: 参道の店・鳥居・灯ろう・うしの像
    ("dazaifu_town", (2, 176, 10), (-26, 226, 1.5), 60, (1300, 900)),  # 古い町なみと博物館
    ("homan_far", (100, 118, 62), (100, 226, 14), 60, (1400, 900)),  # 遠く: 宝満山
    ("homan_stair", (72, 168, 24), (92, 196, 32), 62, (1300, 900)),  # 近く: 石段と岩はだ
    ("homan_top", (90, 206, 50), (100, 226, 45), 60, (1300, 900)),  # 近く: てっぺん
    # TOWN-030 で足した絵（宝満山の山はだ）
    ("homan_from_dazaifu", (14, 214, 9), (100, 226, 22), 56, (1400, 900)),  # 太宰府の境内から見た宝満山（実物も、この向きの顔）
    ("homan_shimogu", (40, 168, 14), (56, 208, 9), 62, (1300, 900)),  # 下宮の台・鳥居・石段の始まり
    ("homan_side", (196, 196, 40), (100, 226, 20), 52, (1400, 900)),  # 奥（仏頂山の尾根の側）から
    ("homan_phone", (60, 150, 30), (100, 222, 22), 70, (1560, 720)),  # スマホのよこ画面（19.5:9）のつもりの画角
)


def _mat(name, rgb, rough=0.85):
    mt = bpy.data.materials.new(name)
    mt.use_nodes = True
    b = next(n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in rgb) + (1.0,)
    b.inputs["Roughness"].default_value = rough
    return mt


def _box(scene, x0, x1, y0, y1, z0, z1, mt):
    q = bpy.data.meshes.new("show")
    v = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    q.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    q.materials.append(mt)
    ob = bpy.data.objects.new("show", q)
    scene.collection.objects.link(ob)


def _kid(scene, x, y, z=0.0):
    """5 studs の子（大きさの目安）"""
    cols = {}
    for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, -0.04, 0, 2, (38, 52, 92)), (0.04, 1, 0, 2, (38, 52, 92)),
                                (-2, -1.04, 2, 4, (234, 190, 150)), (1.04, 2, 2, 4, (234, 190, 150)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
        mt = cols.get(col) or _mat("kid", col, 0.7)
        cols[col] = mt
        _box(scene, x + a * 0.5, x + b * 0.5, y - 0.5, y + 0.5, z + c0, z + d0, mt)


def setup(scene):
    ground = _mat("ground", (132, 138, 112), 0.95)
    water = _mat("water", (52, 92, 104), 0.08)
    # 地面（池 x 4〜36・z 196〜212 だけあける）と池の水
    for (x0, x1, y0, y1) in ((-220, 260, 120, 196), (-220, 260, 212, 400), (-220, 4, 196, 212), (36, 260, 196, 212)):
        _box(scene, x0, x1, y0, y1, -1.0, -0.01, ground)
    _box(scene, 4, 36, 196, 212, -2.0, -0.35, water)
    _box(scene, -220, 260, 120, 400, -3.0, -2.0, ground)
    _kid(scene, 20, 186)  # 参道
    _kid(scene, 22.5, 230)  # 楼門の先
    _kid(scene, -4, 210)  # 町なみ
    _kid(scene, 17.0, 199.5, 0.0)
    _kid(scene, 50.6, 203.0, 5.0)  # 宝満山の下宮の台（TOWN-030）
    _kid(scene, 99.0, 220.0, 45.0)  # 宝満山のてっぺん
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    wn = world.node_tree
    bg = next(n for n in wn.nodes if n.type == "BACKGROUND")
    tc, sp, mr, rp = (wn.nodes.new(k) for k in ("ShaderNodeTexCoord", "ShaderNodeSeparateXYZ", "ShaderNodeMapRange", "ShaderNodeValToRGB"))
    mr.inputs["From Min"].default_value, mr.inputs["From Max"].default_value = -1, 1
    rp.color_ramp.elements[0].position, rp.color_ramp.elements[0].color = 0.47, (0.30, 0.29, 0.27, 1)
    rp.color_ramp.elements[1].position, rp.color_ramp.elements[1].color = 0.95, (0.16, 0.34, 0.66, 1)
    el = rp.color_ramp.elements.new(0.52)
    el.color = (0.82, 0.88, 0.94, 1)
    wn.links.new(tc.outputs["Generated"], sp.inputs[0])
    wn.links.new(sp.outputs["Z"], mr.inputs["Value"])
    wn.links.new(mr.outputs["Result"], rp.inputs[0])
    wn.links.new(rp.outputs[0], bg.inputs[0])
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy, sun.angle, sun.color = 3.8, math.radians(0.8), (1.0, 0.94, 0.84)
    so = bpy.data.objects.new("Sun", sun)
    so.rotation_euler = (math.radians(50), 0, math.radians(-34))
    scene.collection.objects.link(so)


def shoot(scene, out, tag):
    setup(scene)
    cam = bpy.data.cameras.new("C")
    cam.clip_end = 2000
    co = bpy.data.objects.new("C", cam)
    scene.collection.objects.link(co)
    scene.camera = co
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = int(os.environ.get("DAZAIFU_SAMPLES", "32"))
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.quality = 88
    only = os.environ.get("DAZAIFU_SHOTS")
    for name, loc, look, fov, size in SHOTS:
        if only and name not in only.split(","):
            continue
        scene.render.resolution_x, scene.render.resolution_y = size
        cam.angle = math.radians(fov)
        co.location = loc
        co.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(out, "%s_%s.jpg" % (tag, name))
        bpy.ops.render.render(write_still=True, scene=scene.name)
        print("saved", scene.render.filepath)
