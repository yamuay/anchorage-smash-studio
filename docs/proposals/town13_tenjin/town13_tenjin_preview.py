"""TOWN-034 の見本の絵（前と後）。assets/blender/town13_tenjin_kit.py が preview のときに読む（絵だけ。FBX は変えない）。
座標は新しい街の座標（Blender の x = 街の x・y = 街の z・z = 高さ）。今の部品（yagura_b・redbrick_b・one_b・twin_b・大濠）は
リポジトリの FBX を読んで、上げてある画像の組（リポジトリの控え）をはる。前 = 今の街（このスレッドの部品なし）、後 = このスレッドの部品あり。
クラウドの pip の bpy（Cycles CPU）でかける。サンプル数は TENJIN_SAMPLES（ふつう 16）。
"""
import math
import os

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))

CONTEXT = [  # (FBX, 画像の組, x, z, turn)。Town13Town.json の landmarks と同じ置き方（turn 0 = 正面が街の -z）
    ("assets/meshes/real_block/yagura_b.fbx", "station", 62.5, 131.0, 0),
    ("assets/meshes/real_block/redbrick_b.fbx", "station", -53.2, 124.0, 0),
    ("assets/meshes/real_block/one_b.fbx", "station", 9.55, 108.0, 180),
    ("assets/meshes/real_block/twin_b.fbx", "station", 7.5, 121.9, 0),
    ("assets/meshes/real_block/pagoda_b.fbx", "hakata", -59.8, 129.0, 0),
    ("assets/meshes/town13/town13_ohori.fbx", "station", 0, 0, None),
    ("assets/meshes/town13/town13_ohori_breakables.fbx", "lite", 0, 0, None),
]


def flat(col, rough=0.85):
    mt = bpy.data.materials.new("flat")
    mt.use_nodes = True
    b = next(n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in col) + (1.0,)
    b.inputs["Roughness"].default_value = rough
    return mt


def block(x0, x1, z0, z1, y0, y1, col, tag):
    q = bpy.data.meshes.new(tag)
    v = [(x, z, y) for y in (y0, y1) for z in (z0, z1) for x in (x0, x1)]
    q.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    q.materials.append(flat(col))
    ob = bpy.data.objects.new(tag, q)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def ground():
    block(-80, 285, 0, 210, -0.2, 0.0, (196, 192, 180), "ctx")
    block(-80, 285, 109, 121, 0.0, 0.01, (96, 99, 106), "ctx")  # 大通り
    block(-80, 285, 156, 163, 0.0, 0.01, (96, 99, 106), "ctx")  # 南の道
    for (x0, x1) in ((51.7, 54.8), (70.4, 73.5), (-8.18, -5.06), (-82.1, -79.2)):
        block(x0, x1, 121, 156, 0.0, 0.012, (112, 115, 121), "ctx")
    block(-43.5, -31.5, 0, 155.5, -0.1, 0.005, (80, 150, 190), "ctx")  # 那珂川
    block(198, 270, 75, 131, -0.1, 0.004, (70, 140, 175), "ctx")  # 大濠の池の水（TOWN-019 が作る物の代わり）
    # 西鉄ふうの高架（TOWN-022。デッキの高さ 10 の目安だけ）
    block(41, 160, 151.9, 157.9, 9.2, 10.0, (200, 200, 196), "ctx")
    for x in (56.9 + 0.6, 68.5):
        block(x - 0.6, x + 0.6, 154.3, 155.5, 0.0, 9.2, (190, 190, 186), "ctx")
    block(160, 217, 156.3, 167.2, 9.2, 10.0, (200, 200, 196), "ctx")


def kid(x, z):
    for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, 1, 0, 2, (38, 52, 92)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
        block(x + a, x + b, z - 0.5, z + 0.5, c0, d0, col, "ctx")


def load_context(hk):
    for path, setname, x, z, turn in CONTEXT:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.fbx(filepath=os.path.join(REPO, path))
        mat = hk.show_material("ctx_" + setname, setname)
        for ob in set(bpy.data.objects) - before:
            if ob.type != "MESH" or ob.name.startswith("Origin_Marker"):
                bpy.data.objects.remove(ob)
                continue
            ob.scale = (1, 1, 1)  # 読みこむと 0.01 倍になる（中の数は studs のまま）
            if turn is not None:
                ob.location = (x, z, 0)
                ob.rotation_euler = (0, 0, math.radians(turn))
            ob.data.materials.clear()
            ob.data.materials.append(mat)
            ob["ctx"] = path


def setup(samples):
    scene = bpy.context.scene
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.62, 0.74, 0.9, 1)
    bg.inputs[1].default_value = 0.8
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy, sun.angle = 3.4, math.radians(1.0)
    so = bpy.data.objects.new("Sun", sun)
    so.rotation_euler = (math.radians(48), 0, math.radians(150))
    scene.collection.objects.link(so)
    cam = bpy.data.cameras.new("C")
    co = bpy.data.objects.new("C", cam)
    scene.collection.objects.link(co)
    scene.camera = co
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"


def shoot(out, fn, loc, look, fov, size):
    scene = bpy.context.scene
    cam, co = scene.camera.data, scene.camera
    scene.render.resolution_x, scene.render.resolution_y = size
    cam.angle = math.radians(fov)
    co.location = loc
    co.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(out, fn)
    bpy.ops.render.render(write_still=True, scene=scene.name)
    print("saved", fn)


# (名前, カメラ, 見る所, 画角, 大きさ)。前と後で同じ所から撮る。PC = 横長、phone = スマホの横向きの比（19.5:9）
SHOTS = [
    ("castle", (44, 118, 13), (63, 145, 2.5), 50, (1200, 760)),
    ("castle_near", (50, 140, 6.5), (63, 146, 3.5), 60, (1200, 760)),
    ("redbrick", (-60, 114.5, 4.2), (-53.2, 124, 2.4), 52, (1200, 760)),
    ("museum", (205, 150, 9), (205, 176, 1.5), 55, (1200, 760)),
    ("garden", (232, 160, 16), (240, 184, 0.5), 55, (1200, 760)),
    ("chika", (-17, 107, 3.2), (-7, 112, 0.8), 55, (1200, 760)),
    ("far", (20, 60, 70), (150, 165, 0), 50, (1400, 900)),
    ("phone_castle", (44, 118, 13), (63, 145, 2.5), 62, (1170, 540)),
]


def render(hk, objs_main, objs_green, objs_season, brick):
    """hk = town13_hakata_kit（show_material を使う）。絵は、このフォルダに書く"""
    docs = HERE
    samples = int(os.environ.get("TENJIN_SAMPLES", "16"))
    setup(samples)
    ground()
    load_context(hk)
    kid(51, 128)
    kid(201, 163.5)
    kid(-14.5, 114)
    mine = {"hakata": hk.show_material("show_hakata", "hakata"), "station": hk.show_material("show_station", "station")}
    for ob in objs_main:
        ob.data.materials.clear()
        ob.data.materials.append(mine["hakata"])
    for ob in objs_green:
        ob.data.materials.clear()
        ob.data.materials.append(mine["station"])
    for ob in objs_season:
        col = (250, 196, 214) if "Sakura" in ob.name else (226, 92, 52)  # 絵はさくら = 春・もみじ = 秋の色
        ob.data.materials.clear()
        ob.data.materials.append(flat(col))
    brick.data.materials.clear()
    brick.data.materials.append(mine["hakata"])
    brick.location = (-53.2, 124.0, 0)
    old_brick = next(o for o in bpy.data.objects if o.get("ctx") == "assets/meshes/real_block/redbrick_b.fbx")
    new = objs_main + objs_green + objs_season + [brick]
    only = os.environ.get("TENJIN_SHOTS")
    for name, loc, look, fov, size in SHOTS:
        if only and name not in only.split(","):
            continue
        for state in ("before", "after"):
            for o in new:
                o.hide_render = state == "before"
            old_brick.hide_render = state == "after"
            shoot(docs, "%s_%s.png" % (name, state), loc, look, fov, size)
