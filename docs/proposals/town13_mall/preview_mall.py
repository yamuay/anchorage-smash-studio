"""TOWN-MALL-001 の確かめる絵（town13_mall_kit.py が MALL_PREVIEW=1 のとき読む）。Cycles・CPU。
地面・南の道・広場の敷石・ロボの台・子ども（5 studs・大きさの目安）・ロボの大きさの目安（10 studs の箱の人形）は、絵のためだけ（FBX には入らない）。
座標 = Blender の (x, y, z) = 新しい街の (x, z, 高さ)。"""
import math
import os

import bpy
from mathutils import Vector

SHOTS = (  # (名前, カメラ, 見る所, 画角, 大きさ)
    ("mall_far", (-60, 140, 30), (-93, 205, 3), 58, (1400, 900)),  # 遠く: 南の道から広場・店の棟・駐車場
    ("mall_front", (-92, 160, 6.5), (-92.5, 190, 5.0), 66, (1300, 900)),  # 近く: 広場のロボと入口
    ("mall_roof", (-120, 180, 26), (-92, 215, 8), 60, (1300, 900)),  # 上から: 屋上の駐車場と立体駐車場
    ("phone_mall", (-92.5, 158, 14), (-92.5, 186, 3), 70, (844, 390)),  # スマホの横画面（戦うときのカメラに近い高さ）
)
def _mat(name, rgb, rough=0.85):
    mt = bpy.data.materials.new(name)
    mt.use_nodes = True
    b = next(n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in rgb) + (1.0,)
    b.inputs["Roughness"].default_value = rough
    return mt


def _box(scene, x0, x1, y0, y1, z0, z1, mt, name="show"):
    q = bpy.data.meshes.new(name)
    v = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    q.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    q.materials.append(mt)
    ob = bpy.data.objects.new(name, q)
    scene.collection.objects.link(ob)
    return ob


def _kid(scene, x, y, z=0.0):
    """5 studs の子（大きさの目安）"""
    cols = {}
    for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, -0.04, 0, 2, (38, 52, 92)), (0.04, 1, 0, 2, (38, 52, 92)),
                                (-2, -1.04, 2, 4, (234, 190, 150)), (1.04, 2, 2, 4, (234, 190, 150)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
        mt = cols.get(col) or _mat("kid", col, 0.7)
        cols[col] = mt
        _box(scene, x + a * 0.5, x + b * 0.5, y - 0.5, y + 0.5, z + c0, z + d0, mt)


def _pbr(tex_dir):
    pbr = bpy.data.materials.new("pbr_dazaifu")
    pbr.use_nodes = True
    nt = pbr.node_tree
    bsdf = next(nd for nd in nt.nodes if nd.type == "BSDF_PRINCIPLED")
    imgs = {}
    for kind in ("color", "normal", "roughness", "metalness"):
        img = bpy.data.images.load(os.path.join(tex_dir, "town13_dazaifu_%s.png" % kind))
        img.colorspace_settings.name = "sRGB" if kind == "color" else "Non-Color"
        imgs[kind] = img
    for kind, sock in (("color", "Base Color"), ("roughness", "Roughness"), ("metalness", "Metallic")):
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = imgs[kind]
        nt.links.new(tn.outputs["Color"], bsdf.inputs[sock])
    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = imgs["normal"]
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
    return pbr


def _robot_standin(scene):
    """ロボの大きさの目安（台の上・10 studs）。本物の形は TownRobotService / town13_robot_kit.py"""
    org = _mat("robot_orange", (240, 130, 40), 0.5)
    gry = _mat("robot_gray", (58, 62, 70), 0.6)
    x, y, z = -92.5, 175.0, 0.35
    _box(scene, x - 1.2, x - 0.3, y - 0.5, y + 0.5, z, z + 3.9, gry)
    _box(scene, x + 0.3, x + 1.2, y - 0.5, y + 0.5, z, z + 3.9, gry)
    _box(scene, x - 2.0, x + 2.0, y - 1.1, y + 1.1, z + 3.9, z + 7.2, org)
    _box(scene, x - 2.8, x - 2.0, y - 0.5, y + 0.5, z + 3.6, z + 7.0, gry)
    _box(scene, x + 2.0, x + 2.8, y - 0.5, y + 0.5, z + 3.6, z + 7.0, gry)
    _box(scene, x - 1.0, x + 1.0, y - 1.0, y + 1.0, z + 7.3, z + 9.4, org)


def _setup(scene):
    ground = _mat("ground", (132, 138, 112), 0.95)
    road = _mat("road", (72, 74, 80), 0.9)
    pave = _mat("pave", (196, 188, 174), 0.9)
    pad = _mat("pad", (72, 76, 84), 0.5)
    _box(scene, -200, 20, 100, 300, -1.0, -0.01, ground)
    _box(scene, -110, 20, 156, 163, -0.02, 0.0, road)
    _box(scene, -111, -74, 164, 186.9, 0.0, 0.06, pave)
    _box(scene, -96.2, -88.8, 171.3, 178.7, 0.0, 0.35, pad)
    _robot_standin(scene)
    _kid(scene, -88.0, 172.0, 0.06)
    _kid(scene, -96.0, 181.0, 0.06)
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.55, 0.68, 0.85, 1)
    bg.inputs[1].default_value = 0.8
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy, sun.angle, sun.color = 3.8, math.radians(0.8), (1.0, 0.94, 0.84)
    so = bpy.data.objects.new("Sun", sun)
    so.rotation_euler = (math.radians(50), 0, math.radians(-34))
    scene.collection.objects.link(so)


def shoot(scene, plain, tex_dir, out):
    os.makedirs(out, exist_ok=True)
    pbr = _pbr(tex_dir)
    for o in scene.objects:
        if o.type == "MESH" and o.data.materials and o.data.materials[0] == plain:
            o.data.materials[0] = pbr
        if o.name.startswith("Origin_Marker"):
            o.hide_render = True
    _setup(scene)
    cam = bpy.data.cameras.new("C")
    cam.clip_end = 2000
    co = bpy.data.objects.new("C", cam)
    scene.collection.objects.link(co)
    scene.camera = co
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = int(os.environ.get("MALL_SAMPLES", "24"))
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.quality = 88
    for name, loc, look, fov, size in SHOTS:
        scene.render.resolution_x, scene.render.resolution_y = size
        cam.angle = math.radians(fov)
        co.location = loc
        co.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(out, "preview_%s.jpg" % name)
        bpy.ops.render.render(write_still=True, scene=scene.name)
        print("saved", scene.render.filepath)
