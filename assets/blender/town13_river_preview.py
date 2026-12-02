"""TOWN-032: town13_river_kit.py の確かめる絵（前と後・昼と夜・PC とスマホの目線）。town13_river_kit.py の main から呼ぶ。
絵のためだけに、上げてある部品（assets/meshes の FBX）とリポジトリの画像の控えを読む。何も書き出さない（絵だけ）。
並べる場所は街の表と同じ（この絵では Blender の x = 街の x・y = 街の z・向きは turn 度。Roblox の placeMesh と同じ、左右が反対にならない置き方。
town13_hakata_kit.py の put / block は y = -街の z なので、左右が反対の絵になる。ここでは使わない）。HAKATA_SAMPLES で光の計算の回数をかえる（ふつう 24）。RIVER_SHOTS で絵をしぼる
"""
import math
import os

import bpy
from mathutils import Vector

import importlib.util

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location("town13_hakata_kit", os.path.join(HERE, "town13_hakata_kit.py"))
H = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(H)
MESH = os.path.join(HERE, "..", "meshes")


def load_fbx(path, name):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.abspath(path), axis_forward="-Y", axis_up="Z")
    new = [o for o in bpy.data.objects if o not in before]
    ob = next(o for o in new if o.type == "MESH")
    for o in new:
        if o is not ob:
            bpy.data.objects.remove(o)
    ob.name = name
    ob.parent = None
    ob.scale = (1, 1, 1)  # FBX の 0.01 をもどす（中の点は studs）
    ob.rotation_euler = (0, 0, 0)
    return ob


def place(ob, x, z, turn):
    ob.location = (x, z, 0.0)
    ob.rotation_euler = (0, 0, math.radians(turn))


def block(x0, x1, z0, z1, y0, y1, col):
    """街の座標の箱（絵のためだけ・y0〜y1 = 高さ）"""
    q = bpy.data.meshes.new("show")
    v = [(x, z, y) for y in (y0, y1) for z in (z0, z1) for x in (x0, x1)]
    q.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    q.materials.append(H.flat_material(col))
    bpy.context.scene.collection.objects.link(bpy.data.objects.new("show", q))


def kid(x, z):
    for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, 1, 0, 2, (38, 52, 92)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
        block(x + a, x + b, z - 0.5, z + 0.5, c0, d0, col)


def copy(ob, x, z, turn):
    c = ob.copy()
    bpy.context.scene.collection.objects.link(c)
    place(c, x, z, turn)
    return c


def night_world(on):
    scene = bpy.context.scene
    bg = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    sun = bpy.data.objects["Sun"]
    if on:
        bg.inputs[0].default_value, bg.inputs[1].default_value = (0.03, 0.05, 0.12, 1), 0.35
        sun.data.energy, sun.data.color = 0.25, (0.6, 0.7, 1.0)
    else:
        bg.inputs[0].default_value, bg.inputs[1].default_value = (0.62, 0.74, 0.9, 1), 0.8
        sun.data.energy, sun.data.color = 3.6, (1.0, 0.96, 0.9)
    for o in scene.objects:
        if o.name.startswith("Night_"):
            o.hide_render = not on


def run(out, parts):
    scene = bpy.context.scene
    hk = H.show_material("show_hakata", "hakata")
    st = H.show_material("show_station", "station")
    glow = H.flat_material((255, 214, 150), 0.5, 2.5)
    by = {o.name: o for o in parts}
    for o in parts:
        o.data.materials.clear()
        o.data.materials.append(glow if o.name.startswith("Night_") else hk)
    # 今の街の部品（前の運河のまち・博多駅・屋台）
    old_canal = load_fbx(os.path.join(MESH, "real_block", "canal_b.fbx"), "old_canal")
    station = load_fbx(os.path.join(MESH, "real_block", "station_b.fbx"), "station_show")
    ya = load_fbx(os.path.join(MESH, "town13", "t13h_yatai_a.fbx"), "yatai_a_show")
    yb = load_fbx(os.path.join(MESH, "town13", "t13h_yatai_b.fbx"), "yatai_b_show")
    for o in (old_canal, ya, yb):
        o.data.materials.clear()
        o.data.materials.append(hk)
    station.data.materials.clear()
    station.data.materials.append(st)
    place(old_canal, -64.7, 108.5, 180)
    place(by["canal_b"], -64.7, 108.5, 180)
    place(by["Night_canal_b"], -64.7, 108.5, 180)
    place(station, -115.4, 103.3, 180)
    place(by["Night_station_b"], -115.4, 103.3, 180)
    place(by["t13y_market"], -20.0, 59.25, 0)
    place(by["Night_t13y_market"], -20.0, 59.25, 0)
    place(by["t13n_walk"], -46.75, 56.0, 0)
    place(by["Night_t13n_walk"], -46.75, 56.0, 0)
    yatai_z = (8.0, 14.5, 36.0, 42.5, 49.0, 55.5, 84.0, 90.5, 97.0, 103.5)
    for i, z in enumerate(yatai_z):
        copy(ya if i % 2 == 0 else yb, -46.6, z, -90)
    place(ya, 0, -900, 0)
    place(yb, 0, -900, 0)
    # 地面・川・道（絵だけ）
    block(-185, 30, 0, 160, -0.1, 0.0, (196, 192, 182))
    block(-43.5, -31.5, 0, 156, -0.6, 0.02, (70, 130, 160))
    block(-185, 190, 109, 121, 0.0, 0.05, (90, 92, 96))
    block(-44.5, -30.5, 22, 30, 0.0, 0.06, (196, 190, 176))
    for z in (21.8, 30.2):
        block(-44.5, -30.5, z - 0.2, z + 0.2, 0.9, 1.3, (214, 70, 60))
    block(-43.9, -43.6, 30.5, 107.5, 0.0, 1.0, (200, 196, 186))  # 手すり（Luau の箱）
    for x, z in ((-44.6, 59.0), (-44.6, 81.0), (-44.6, 93.75), (-44.6, 106.0), (-44.6, 33.0), (-44.6, 45.75)):  # 柳（目安の箱）
        block(x - 0.35, x + 0.35, z - 0.35, z + 0.35, 0.0, 3.0, (122, 92, 66))
        block(x - 1.2, x + 1.2, z - 1.2, z + 1.2, 3.0, 4.6, (140, 200, 100))
    for x0, x1, z0, z1, top in ((-29.2, -22.8, 64.5, 71.7, 9.56), (-21.8, -15.3, 64.5, 71.7, 5.82), (-14.3, -8.6, 64.5, 71.7, 3.96)):
        block(x0, x1, z0, z1, 0, top, (170, 176, 184))  # まわりのビル（目安）
    for x0 in (-29.1, -25.2, -21.0, -16.5, -12.3):
        block(x0, x0 + 2.4, 50.6, 53.4, 0, 3.1, (200, 180, 160))  # まわりの家（目安）
    for x, z in ((-52.5, 18.0), (-20.0, 53.5), (-36.0, 62.0), (-52.0, 64.0), (-20.0, 59.25)):
        kid(x, z)
    H.setup_render(int(os.environ.get("HAKATA_SAMPLES", "24")))
    for o in scene.objects:
        o.hide_render = o.name.startswith("Night_")
    cx, cz = -64.7, 108.5  # 運河のまちの基準点（街）。部品の中の (x, y) studs → 街の (cx - x, cz - y)
    cw = lambda x, y, h: (cx - x, cz - y, h)  # turn 180（部品の中の studs）
    shots_day = [
        ("canal_overview", cw(-34, -30, 34), cw(0, 24, 4), 55, (1300, 900)),
        ("canal_in", cw(0, -2, 4.5), cw(0, 20, 1.5), 70, (1300, 900)),
        ("canal_sun", cw(-2, 14, 3.2), cw(-3, 31, 0.8), 65, (1300, 900)),
        ("canal_nakasu_side", (-36.0, 40.0, 4.5), (-52.0, 64.0, 3.0), 62, (1300, 900)),
        ("nakasu_walk", (-48.5, 55.0, 4.8), (-47.0, 75.0, 2.5), 62, (1300, 900)),
        ("market_overview", (-40.0, 44.0, 15.0), (-20.0, 59.25, 2.0), 50, (1300, 900)),
        ("market_alley_phone", (-34.0, 59.25, 3.6), (-20.0, 59.25, 2.6), 72, (1688, 780)),
        ("station_far", (-70.0, 150.0, 26.0), (-110.0, 95.0, 6.0), 50, (1300, 900)),
        ("area_far_phone", (-5.0, 150.0, 42.0), (-62.0, 70.0, 2.0), 52, (1688, 780)),
    ]
    shots_night = [
        ("night_nakasu", (-36.0, 40.0, 4.5), (-52.0, 64.0, 3.0), 62, (1300, 900)),
        ("night_market", (-34.0, 59.25, 3.6), (-20.0, 59.25, 2.6), 72, (1688, 780)),
        ("night_station", (-100.0, 132.0, 14.0), (-115.0, 103.0, 7.0), 60, (1300, 900)),
        ("night_canal_in", cw(0, -2, 4.5), cw(0, 20, 1.5), 70, (1300, 900)),
    ]
    only = os.environ.get("RIVER_SHOTS")
    pick = lambda lst: [s for s in lst if not only or s[0] in only.split(",")]
    # 前（今の運河のまち）と後
    before = [s for s in pick(shots_day) if s[0].startswith("canal")]
    new = [by[n] for n in ("canal_b", "t13y_market", "t13n_walk")]
    for o in new:
        o.hide_render = True
    old_canal.hide_render = False
    H.shoot(out, [("before_" + n + ".png", *rest) for n, *rest in before])
    for o in new:
        o.hide_render = False
    old_canal.hide_render = True
    H.shoot(out, [("after_" + n + ".png", *rest) for n, *rest in pick(shots_day)])
    night_world(True)
    H.shoot(out, [("after_" + n + ".png", *rest) for n, *rest in pick(shots_night)])
