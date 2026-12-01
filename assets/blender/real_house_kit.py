"""TOWN-019: 1/13 の街に置く、小さな店 3 種類と三角屋根の家 2 種類（こわせる建物・1 けん = 1 つのとても軽い部品）。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/real_house_kit.py -- <出力フォルダ> [絵を作るなら preview]
出力: house_a.fbx〜house_e.fbx・house_kit.json（寸法と三角形）・preview_houses.png

- **新しい画像は作らない**。画像の置き場所（CELLS）・窓の大きさ・検査は real_lite_kit.py の初めの部分をそのまま使い、上げてある lite の組をはる。
  real_lite_kit.py の置き場所を変えたら、lite の FBX と画像といっしょに、この 5 個も作り直す
- 形は自分で決めた一般的な形（実在の店・家の写しではない）。名前・ロゴ・文字・写真・外の素材なし
- 基準点 = 底のまん中・正面は -Y（Roblox では +Z）。当たりは、平らな屋根は屋上まで、三角屋根は軒から屋根の半分の高さまでの箱 1 つ（hit_studs）
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
source = open(os.path.join(HERE, "real_lite_kit.py"), encoding="utf-8").read()
ARGV = sys.argv[sys.argv.index("--") + 1:]
PREVIEW = len(ARGV) > 1 and ARGV[1] == "preview"
sys.argv = sys.argv[:sys.argv.index("--") + 1] + [ARGV[0], "1024"]
__file__ = os.path.join(HERE, "real_lite_kit.py")
exec(compile(source[:source.index("buildings = {}\n")], __file__, "exec"))  # CELLS・Mesh・check_solid など（形を作る所と画像を焼く所の前まで）

# 種類: 壁・間口と奥行き（窓の数）・階の数・看板の色（None = 家）・屋根（flat / x = 棟が左右 / y = 棟が前後）
HOUSES = {
    "a": ("brick", 3, 4, 3, "ochre", "flat"), "b": ("stone", 4, 4, 4, "navy", "flat"), "c": ("office", 4, 4, 6, "gray", "flat"),
    "d": ("stone", 4, 3, 3, None, "x"), "e": ("brick", 3, 4, 3, None, "y"),
}
ROOF_H, EAVE = 3.2, 0.5


def make_house(key):
    wall, bays, deep, floors, sign, roof = HOUSES[key]
    m = Mesh("house_" + key)
    X, Y = bays * W / 2, deep * W / 2
    first = GH if sign else H
    zs = [0.0, first] + [first + k * H for k in range(1, floors)]
    top = zs[-1]
    pairs = lambda n: [(k, min(2, n - k)) for k in range(0, n, 2)]
    px, py, pf = pairs(bays), pairs(deep), pairs(floors - 1)
    flip = lambda parts, n: [(n - k - c, c) for k, c in reversed(parts)]
    for (sx, sy), (dx, dy), parts, front in (((-X, -Y), (1, 0), px, True), ((X, -Y), (0, 1), py, False),
                                             ((X, Y), (-1, 0), flip(px, bays), False), ((-X, Y), (0, -1), flip(py, deep), False)):
        for k, c in parts:
            a, b = (sx + dx * k * W, sy + dy * k * W), (sx + dx * (k + c) * W, sy + dy * (k + c) * W)
            if sign:
                cell = "door" if front and k == 0 else "shop"
                m.quad(((*a, 0.0), (*b, 0.0), (*b, zs[1]), (*a, zs[1])), cell, (0.0, 0.0, c / 2, 1.0))
            else:
                m.quad(((*a, 0.0), (*b, 0.0), (*b, zs[1]), (*a, zs[1])), wall, (0.0, 0.0, c / 2, 0.5))
            for f, n in pf:
                z0, z1 = zs[1 + f], zs[1 + f + n]
                m.quad(((*a, z0), (*b, z0), (*b, z1), (*a, z1)), wall, (0.0, 0.0, c / 2, n / 2))
    for i, ci in px:
        for j, cj in py:
            x0, y0, x1, y1 = -X + i * W, -Y + j * W, -X + (i + ci) * W, -Y + (j + cj) * W
            m.quad(((x0, y0, top), (x1, y0, top), (x1, y1, top), (x0, y1, top)), "roof", (0.0, 0.0, ci / 2, cj / 2))
    ring = [(-X + i * W, -Y, 0.0) for i, _ in px] + [(X, -Y + j * W, 0.0) for j, _ in py]
    ring += [(-X + (i + c) * W, Y, 0.0) for i, c in reversed(px)] + [(-X, -Y + (j + c) * W, 0.0) for j, c in reversed(py)]
    f = m.bm.faces.new([m.vert(p) for p in reversed(ring)])
    for lp in f.loops:
        lp[m.uv].uv = uv_of("concrete", 0.5, 0.5)
    if roof == "flat":
        m.box(-X + 0.2, X - 0.2, -Y + 0.2, Y - 0.2, top - 0.05, top + 0.35, "cap_" + wall)  # 屋上のふち（1 つの板）
        m.box(-X + 0.8, -X + 2.3, Y - 2.2, Y - 1.2, top + 0.3, top + 1.2, "unit")
        m.box(-X - 0.1, X + 0.1, -Y - 0.1, -Y + 0.02, 3.14, 4.06, "sign_" + sign)  # 正面の看板（文字なし。焼いた看板の絵の上にかぶせる）
        m.box(-X + 0.05, X - 0.05, -Y - 0.7, -Y + 0.02, 2.98, 3.12, "metal")
        hit = top
    else:
        # 三角屋根: 軒を少し出した三角柱（閉じた形）。棟が左右（x）か前後（y）
        m.cache = {}
        a, b = X + EAVE, Y + EAVE
        z0, z1 = top - 0.02, top + ROOF_H
        if roof == "x":
            p = [(-a, -b, z0), (a, -b, z0), (a, b, z0), (-a, b, z0), (-a, 0.0, z1), (a, 0.0, z1)]
            quads = ((0, 1, 5, 4), (2, 3, 4, 5))
            ends = ((1, 2, 5), (3, 0, 4))
        else:
            p = [(-a, -b, z0), (a, -b, z0), (a, b, z0), (-a, b, z0), (0.0, -b, z1), (0.0, b, z1)]
            quads = ((1, 2, 5, 4), (3, 0, 4, 5))
            ends = ((0, 1, 4), (2, 3, 5))
        for q in quads:
            m.quad([p[k] for k in q], "cap_office")
        m.quad([p[3], p[2], p[1], p[0]], "concrete")
        for tri in ends:
            face = m.bm.faces.new([m.vert(p[k]) for k in tri])
            for lp, uv in zip(face.loops, ((0.1, 0.1), (0.9, 0.1), (0.5, 0.9))):
                lp[m.uv].uv = uv_of("cap_" + wall, *uv)
        # 玄関の小さなひさしと、ドア
        m.box(-1.5, 1.5, -Y - 0.9, -Y + 0.02, 2.35, 2.5, "metal")
        m.box(-0.5, 0.5, -Y - 0.06, -Y + 0.02, 0.0, 2.1, "sign_brown")
        hit = top + ROOF_H / 2
    return m.done(), hit


report, parts = {}, {}
for key in HOUSES:
    ob, hit = make_house(key)
    triangulate(ob)
    facts = check_solid(ob)
    me = ob.data
    me.transform(Matrix.Scale(K, 4))
    me.update()
    me.calc_loop_triangles()
    lo = [round(min(v.co[k] for v in me.vertices), 3) for k in range(3)]
    hi = [round(max(v.co[k] for v in me.vertices), 3) for k in range(3)]
    uvs = [tuple(d.uv) for d in me.uv_layers["UVMap"].data]
    wall, bays, deep, floors, sign, roof = HOUSES[key]
    report[ob.name] = {"set": "lite", "triangles": len(me.loop_triangles), "min_studs": lo, "max_studs": hi, "bounds_studs": [round(hi[k] - lo[k], 3) for k in range(3)],
                       "body_studs": [round(bays * W * K, 3), round(deep * W * K, 3)], "hit_studs": round(hit * K, 3), "home": sign is None,
                       "uv_in_0_1": all(0 <= a <= 1 and 0 <= b <= 1 for a, b in uvs), **facts}
    me.materials.append(bpy.data.materials.new("lite"))  # 画像はつながない（FBX に PC のフォルダ名を入れない）
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, ob.name + ".fbx"), use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_tspace=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
    parts[key] = ob
    print("PART", ob.name, report[ob.name])
json.dump(report, open(os.path.join(OUT, "house_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)

if PREVIEW:
    mat = parts["a"].data.materials[0]
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tex = {}
    for kind, sock in (("color", "Base Color"), ("roughness", "Roughness"), ("metalness", "Metallic"), ("normal", None)):
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(os.path.join(ASSETS, "textures", "real_block", "stage_j", "lite_%s.png" % kind))
        node.image.colorspace_settings.name = "sRGB" if kind == "color" else "Non-Color"
        if sock:
            nt.links.new(node.outputs["Color"], bsdf.inputs[sock])
        else:
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nt.links.new(node.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
    for i, (key, ob) in enumerate(parts.items()):
        ob.data.materials[0] = mat
        ob.location = (i * 5.0 - 10.0, 0, 0)
    for name, size, loc, rgb in (("ground", (40, 30, 0.2), (0, 0, -0.1), (0.16, 0.16, 0.17)), ("kid", (2, 1, 5), (-12.6, -5.0, 2.5), (0.6, 0.08, 0.06))):
        me = bpy.data.meshes.new(name)
        x, y, z = (v / 2 for v in size)
        me.from_pydata([(sx * x, sy * y, sz * z) for sz in (-1, 1) for sy in (-1, 1) for sx in (-1, 1)], [],
                       [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
        mt = bpy.data.materials.new(name)
        mt.use_nodes = True
        next(n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (*rgb, 1)
        me.materials.append(mt)
        ob = bpy.data.objects.new(name, me)
        ob.location = loc
        scene.collection.objects.link(ob)
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (0.5, 0.68, 0.92, 1), 0.9
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy = 3.8
    so = bpy.data.objects.new("Sun", sun)
    so.rotation_euler = (math.radians(48), 0, math.radians(-34))
    scene.collection.objects.link(so)
    cam = bpy.data.cameras.new("C")
    cam.angle = math.radians(50)
    co = bpy.data.objects.new("C", cam)
    co.location = (-6, -24, 12)
    co.rotation_euler = (Vector((0, 0, 1.5)) - Vector(co.location)).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(co)
    scene.camera = co
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"
    scene.render.resolution_x, scene.render.resolution_y = 1400, 700
    scene.render.filepath = os.path.join(OUT, "preview_houses.png")
    bpy.ops.render.render(write_still=True, scene=scene.name)
    print("saved preview_houses.png")
