"""TOWN-029 の確かめる絵（作り直す前と後を、同じ光・同じカメラでかく）。town13_tenmangu_kit.py が読む。
まわりの景色は、上げ済みの town13_dazaifu.fbx（地面の上の物・橋・宝満山）を読みこむ。前（before）は town13_dazaifu_landmark.fbx。
地面・池の水・子ども（5 studs・大きさの目安）は、絵のためだけ（FBX には入らない）。Cycles・CPU。
座標 = Blender の (x, y, z) = 新しい街の (x, z, 高さ)。"""
import json
import math
import os

import bpy
from mathutils import Vector

SHOTS = (  # (名前, カメラ, 見る所, 画角, 大きさ)
    ("tenmangu_far", (20, 160, 40), (20, 230, 0), 58, (1400, 900)),  # 遠く: 池・楼門・本殿・回廊・楠
    ("tenmangu_romon", (6, 199, 4.5), (18, 218, 5.0), 64, (1300, 900)),  # 近く: 橋をわたった所・志賀社・手水舎・楼門
    ("tenmangu_honden", (13, 236, 3.4), (20, 252, 5.5), 64, (1300, 900)),  # 近く: 本殿
    ("tenmangu_emado", (30, 188, 4.0), (40, 201, 2.0), 62, (1300, 900)),  # 近く: 絵馬堂
    ("kasuga_far", (-40, 168, 26), (-59, 225, 2), 58, (1400, 900)),  # 遠く: 春日神社
    ("kasuga_pond", (-58, 178, 4.5), (-60, 197, 1.5), 66, (1300, 900)),  # 近く: 鳥居・御池・神楽殿
    ("kasuga_haiden", (-57, 213, 5.0), (-59, 232, 4.5), 64, (1300, 900)),  # 近く: 石段・拝殿・本殿
    ("phone_tenmangu", (20, 196, 14), (20, 228, 3), 70, (844, 390)),  # スマホの横画面（戦うときのカメラに近い高さ）
    ("phone_kasuga", (-59, 200, 14), (-59, 230, 3), 70, (844, 390)),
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


def _import(path, expect, pbr):
    """FBX を読み、kit.json の外わく（expect）に合うように大きさをそろえる。読んだメッシュの一覧を返す"""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    new = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    bpy.context.view_layer.update()
    xs = [(o.matrix_world @ v.co).x for o in new if not o.name.startswith("Origin_Marker") for v in o.data.vertices]
    s = (expect["x1"] - expect["x0"]) / (max(xs) - min(xs))
    for o in new:
        o.matrix_world = o.matrix_world.copy()
        o.location = o.location * s
        o.scale = o.scale * s
        o.data.materials.clear()
        o.data.materials.append(pbr)
        if o.name.startswith("Origin_Marker"):
            o.hide_render = True
    bpy.context.view_layer.update()
    xs = [(o.matrix_world @ v.co).x for o in new if not o.name.startswith("Origin_Marker") for v in o.data.vertices]
    assert abs(min(xs) - expect["x0"]) < 0.2, ("読みこんだ位置がずれた", path, min(xs), expect["x0"])
    return new


def setup(scene, tex_dir, pbr):
    kit = json.load(open(os.path.join(tex_dir, "town13_dazaifu_kit.json"), encoding="utf-8"))
    files = {f["file"]: f for f in kit["files"]}
    _import(os.path.join(tex_dir, "town13_dazaifu.fbx"), files["town13_dazaifu.fbx"]["bounds"], pbr)
    ground = _mat("ground", (132, 138, 112), 0.95)
    water = _mat("water", (52, 92, 104), 0.08)
    road = _mat("road", (96, 96, 98), 0.9)
    # 地面（心字池 x 4〜36・z 196〜212 だけあける）と池の水・南の道
    for (x0, x1, y0, y1) in ((-220, 260, 120, 196), (-220, 260, 212, 400), (-220, 4, 196, 212), (36, 260, 196, 212)):
        _box(scene, x0, x1, y0, y1, -1.0, -0.01, ground)
    _box(scene, 4, 36, 196, 212, -2.0, -0.35, water)
    _box(scene, -220, 260, 120, 400, -3.0, -2.0, ground)
    _box(scene, -72, 190, 156, 163, -0.02, 0.0, road)
    _kid(scene, 20, 214)  # 橋をわたった所
    _kid(scene, 22.5, 240)  # 楼門の先
    _kid(scene, -57.5, 185)  # 春日の参道
    _kid(scene, -60.5, 226, 1.5)  # 春日の拝殿の前（上の段）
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
    return files


def _render(scene, out, tag):
    cam = bpy.data.cameras.new("C")
    cam.clip_end = 2000
    co = bpy.data.objects.new("C", cam)
    scene.collection.objects.link(co)
    scene.camera = co
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = int(os.environ.get("TENMANGU_SAMPLES", "32"))
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.quality = 88
    only = os.environ.get("TENMANGU_SHOTS")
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


def shoot(scene, plain, tex_dir, out):
    os.makedirs(out, exist_ok=True)
    pbr = _pbr(tex_dir)
    new_obs = [o for o in scene.objects if o.type == "MESH" and o.data.materials and o.data.materials[0] == plain]
    for o in new_obs:
        o.data.materials[0] = pbr
    for o in scene.objects:
        if o.name.startswith("Origin_Marker"):
            o.hide_render = True
    files = setup(scene, tex_dir, pbr)
    _render(scene, out, "after")
    if os.environ.get("TENMANGU_BEFORE", "1") == "1":  # 前: 新しい物を消して、今の Town13DazaifuLandmark を読む
        for o in new_obs:
            o.hide_render = True
        _import(os.path.join(tex_dir, "town13_dazaifu_landmark.fbx"), files["town13_dazaifu_landmark.fbx"]["bounds"], pbr)
        _render(scene, out, "before")
