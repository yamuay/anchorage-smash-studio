"""TOWN-LM100 port 組の見本の絵（1 か所 1 枚）。assets/blender/lm100_port_kit.py が preview のときに読む（絵だけ。FBX は変えない）。
上げてある画像の組（リポジトリの控え assets/textures/real_block/stage_j/）をはる。赤い服の人の形 = 遊ぶ人の大きさ（高さ 5 studs）。
絵は preview/<id>.jpg。カメラは正面（-Y）の右ななめ上から。クラウドの pip の bpy（Cycles CPU）。サンプル数は LM100_SAMPLES（ふつう 16）。
"""
import math
import os

import bpy
from mathutils import Vector

K = (1 / 13) / 0.28


def flat(col):
    mt = bpy.data.materials.new("flat")
    mt.use_nodes = True
    b = next(n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in col) + (1.0,)
    b.inputs["Roughness"].default_value = 0.85
    return mt


def block(x0, x1, y0, y1, z0, z1, col):
    q = bpy.data.meshes.new("ctx")
    v = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    q.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    q.materials.append(flat(col))
    ob = bpy.data.objects.new("ctx", q)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def kid(x, y):
    return [block(x - 1, x + 1, y - 0.5, y + 0.5, 2, 4, (214, 64, 56)), block(x - 1, x + 1, y - 0.5, y + 0.5, 0, 2, (38, 52, 92)),
            block(x - 0.6, x + 0.6, y - 0.5, y + 0.5, 4.02, 5.0, (234, 190, 150))]


def render(hk, built, outdir):
    os.makedirs(outdir, exist_ok=True)
    os.environ.setdefault("HAKATA_SAMPLES", os.environ.get("LM100_SAMPLES", "16"))
    hk.setup_render(16)
    scene = bpy.context.scene
    scene.render.image_settings.file_format = "JPEG"  # リポジトリを軽くするため JPEG（1 枚 100 KB ほど）
    scene.render.image_settings.quality = 88
    mats = {s: hk.show_material("show_" + s, s) for s in ("hakata", "station")}
    for objs in built.values():
        for _, setname, ob in objs:
            ob.data.materials.clear()
            ob.data.materials.append(mats[setname])
    for sid, objs in built.items():
        for others in built.values():
            for _, _, ob in others:
                ob.hide_render = True
        xs, ys, zs = [], [], []
        for name, _, ob in objs:
            ob.hide_render = False
            if name == "lm_cruise_b":  # 船は岸壁（海側 36 m）の外に、水面（岸より 2.5 m 下）で置く
                ob.location = (0, 56 * K, -2.5 * K)
            for v in ob.data.vertices:
                xs.append(v.co.x + ob.location.x)
                ys.append(v.co.y + ob.location.y)
                zs.append(v.co.z + ob.location.z)
        x0, x1, y0, y1, z1 = min(xs), max(xs), min(ys), max(ys), max(zs)
        pad = max(x1 - x0, y1 - y0) * 0.25 + 6
        water = (70, 140, 175)
        if sid == "cruise":
            ctx = [block(x0 - pad, x1 + pad, y0 - pad, 36 * K, -0.3, -0.17, (196, 192, 180)),
                   block(x0 - pad, x1 + pad, 36 * K, y1 + pad, -1.2, -2.5 * K, water)]
        elif sid == "deaibashi":
            ctx = [block(x0 - pad, x0 + 2 * K, y0 - pad, y1 + pad, -0.3, 0.0, (196, 192, 180)),
                   block(x1 - 2 * K, x1 + pad, y0 - pad, y1 + pad, -0.3, 0.0, (196, 192, 180)),
                   block(x0 - pad, x1 + pad, y0 - pad, y1 + pad, -1.2, -0.75, water)]
        else:
            ctx = [block(x0 - pad, x1 + pad, y0 - pad, y1 + pad, min(min(zs), 0) - 0.3, min(min(zs), 0) - 0.02, (196, 192, 180))]
        ctx += kid(x0 - 3.0, y0 - 3.0)
        c = Vector(((x0 + x1) / 2, (y0 + y1) / 2, z1 * 0.35))
        span = max(x1 - x0, y1 - y0, z1 * 1.6, 8)
        loc = c + Vector((0.62, -1.0, 0.62)).normalized() * span * 1.5
        hk.shoot(outdir, [("%s.jpg" % sid, tuple(loc), tuple(c), 42, (960, 640))])
        for ob in ctx:
            bpy.data.objects.remove(ob)
