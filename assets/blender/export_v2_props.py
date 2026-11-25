"""v2 のプロップ（リング・サンドバッグ・フレーム）を、Roblox 用の FBX に書き出す。

使い方（anchorage_gym.blend を開いた Blender の Python / Blender MCP）:
    ROOT = r"<リポジトリ>\\assets\\blender"; exec(open(ROOT + r"\\export_v2_props.py", encoding="utf-8").read())
    → assets/meshes/gym/ring_v2.fbx・sandbag_v2.fbx・sandbag_frame_v2.fbx

細かいメッシュ（リングは 60 個）をそのまま持ち込むと Roblox の MeshPart が増えるので、役割ごとにまとめてから書き出す。
名前は Luau が探すもの（Ring_Mat・Ring_Platform・Bag・Chain・Frame_Post_0/1 など）をそのまま使う。
書き出しの設定は generate_gym_props.py と同じ（Z-up・-Y forward・global_scale 1/28）。
"""
import os
import re

import bmesh
import bpy

try:
    ROOT
except NameError:
    ROOT = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.normpath(os.path.join(ROOT, "..", "meshes", "gym"))

# コレクション → [(まとめたあとの名前, 元の名前のパターン)]（上から先に当たったものへ入る）
GROUPS = {
    "GYM_ring_v2": [
        ("Ring_Mat", r"^Ring_Mat$"),
        ("Ring_Platform", r"^Ring_Platform$"),
        ("Ring_Trim", r"^Ring_(BaseTrim|EdgeBand)$"),
        ("Ring_Posts", r"^Ring_Post"),
        ("Ring_Pad_Red", r"^Ring_(Pad|Buckle)_NW"),
        ("Ring_Pad_Blue", r"^Ring_(Pad|Buckle)_SE"),
        ("Ring_Pad_White", r"^Ring_(Pad|Buckle)_(NE|SW)"),
        ("Ring_Ropes", r"^Ring_(Rope|Tie)_"),
    ],
    "GYM_sandbag_v2": [
        ("Bag", r"^Bag(_Cap\w+)?$"),
        ("Bag_Straps", r"^Bag_(Band|Strap)_"),
        ("Chain", r"^(Chain|Bag_Swivel)$"),
    ],
    "GYM_sandbag_frame_v2": [
        ("Frame_Post_0", r"^Frame_Post_0$"),
        ("Frame_Post_1", r"^Frame_Post_1$"),
        ("Frame_Plates", r"^Frame_(Plate|Hanger|Eye)_"),
        ("Frame_Rest", r"^Frame_"),
    ],
}
FILES = {"GYM_ring_v2": "ring_v2.fbx", "GYM_sandbag_v2": "sandbag_v2.fbx", "GYM_sandbag_frame_v2": "sandbag_frame_v2.fbx"}

# TOWN-007 段階 2（オーナーの指示 2026-11-25 19:38 JST「丸みをだしてポリゴン感を減らして」）: 書き出すときにだけ、角を丸め、面をなめらかにつなぐ。
# 元のオブジェクト（anchorage_gym.blend の中）は変えない。まとめたあとの名前 → やり方:
#   ("bevel", 幅 m, 段の数) = 角を丸める／("smooth",) = 面をなめらかにつなぐだけ／("subsurf", 回数) = 細かく分けて丸くする（今は使っていない）／None = 形を変えない
# Ring_Mat は試合の床（当たりあり）なので、形を変えない。Ring_Platform は角を 3cm 丸めるだけ（外形の大きさは同じ）
ROUND = True
RECIPES = [
    (r"^Ring_Mat$", None),
    (r"^Ring_Platform$", ("bevel", 0.03, 2)),
    (r"^Ring_Trim$", ("bevel", 0.012, 2)),
    (r"^Ring_Posts$", ("bevel", 0.008, 2)),
    (r"^Ring_Pad_", ("bevel", 0.04, 1)),
    (r"^Ring_Ropes$", ("smooth",)),
    (r"^Bag$", ("bevel", 0.03, 3)),  # 上下のふちを丸める。細かく分ける（subsurf）と、つつの形がやせて先がとがったので使わない（2026-11-25 に Blender で確認）
    (r"^Bag_Straps$", ("bevel", 0.004, 1)),
    (r"^Chain$", ("smooth",)),
    (r"^Frame_Plates$", ("bevel", 0.006, 1)),
    (r"^Frame_", ("bevel", 0.012, 2)),
]
SHARP_ANGLE = 0.9  # ラジアン（約 52 度）。これより急な角は、なめらかにつながない


def recipe_for(name):
    name = re.sub(r"\.\d+$", "", name)  # Blender が付けた ".001" などを外してから比べる
    for pattern, r in RECIPES:
        if re.search(pattern, name):
            return r
    return None


def round_mesh(ob):
    """まとめたメッシュの角を丸め、面をなめらかにする（書き出し用の一時オブジェクトだけ）"""
    r = recipe_for(ob.name) if ROUND else None
    me = ob.data
    if r and r[0] == "bevel":
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > 0.5]
        if edges:
            bmesh.ops.bevel(bm, geom=edges, offset=r[1], offset_type="OFFSET", segments=r[2], profile=0.5, affect="EDGES", clamp_overlap=True)
        bm.to_mesh(me)
        bm.free()
    elif r and r[0] == "subsurf":
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        if len(r) > 2 and bm.verts:
            cx = sum(v.co.x for v in bm.verts) / len(bm.verts)
            cy = sum(v.co.y for v in bm.verts) / len(bm.verts)
            for v in bm.verts:
                v.co.x = cx + (v.co.x - cx) * r[2]
                v.co.y = cy + (v.co.y - cy) * r[2]
        bm.to_mesh(me)
        bm.free()
        mod = ob.modifiers.new("Round", "SUBSURF")
        mod.levels = r[1]
        mod.render_levels = r[1]
    if r:
        # 面をなめらかに。急な角（SHARP_ANGLE より大きい）は、角のまま残す
        bm = bmesh.new()
        bm.from_mesh(me)
        for f in bm.faces:
            f.smooth = True
        if r[0] in ("bevel", "smooth"):
            for e in bm.edges:
                e.smooth = not (len(e.link_faces) == 2 and e.calc_face_angle(0.0) > SHARP_ANGLE)
        bm.to_mesh(me)
        bm.free()
    me.update()


# TOWN-007 段階 4: つつの形の UV（横 = まわり 1 周・縦 = 高さ）を付ける物。質感の画像（assets/textures/gym/SandbagV3・gen_gym_textures.py）を当てるため
CYL_UV = [r"^Bag$"]


def add_cyl_uv(ob):
    """つつの軸（Z）のまわりに UV を付ける。面ごとに、面のまん中の角度に近い側へそろえる（つなぎ目で絵が逆もどりしないように）"""
    import math
    me = ob.data
    if not any(re.search(pt, re.sub(r"\.\d+$", "", ob.name)) for pt in CYL_UV):
        return
    xs = [v.co.x for v in me.vertices]
    ys = [v.co.y for v in me.vertices]
    zs = [v.co.z for v in me.vertices]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    z0, z1 = min(zs), max(zs)
    uv = me.uv_layers.new(name="UVMap") if not me.uv_layers else me.uv_layers[0]
    for poly in me.polygons:
        ca = math.atan2(poly.center.y - cy, poly.center.x - cx)
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            a = math.atan2(co.y - cy, co.x - cx)
            while a - ca > math.pi:
                a -= 2 * math.pi
            while a - ca < -math.pi:
                a += 2 * math.pi
            uv.data[li].uv = (a / (2 * math.pi) + 0.5, (co.z - z0) / max(1e-9, z1 - z0))
    me.update()


# 箱の形の UV（面の向きごとに、まっすぐ投げる）を付ける物。BOX_UV_SCALE = 画像 1 枚ぶんの大きさ（m）
BOX_UV = [r"^Ring_Pad_"]
BOX_UV_SCALE = 0.8


def add_box_uv(ob):
    me = ob.data
    if not any(re.search(pt, re.sub(r"\.\d+$", "", ob.name)) for pt in BOX_UV):
        return
    uv = me.uv_layers.new(name="UVMap") if not me.uv_layers else me.uv_layers[0]
    for poly in me.polygons:
        n = poly.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if ax == 2:  # 上・下の面
                u, v = co.x, co.y
            elif ax == 0:  # 東・西の面: 横 = y・縦 = 高さ
                u, v = co.y, co.z
            else:  # 南・北の面: 横 = x・縦 = 高さ
                u, v = co.x, co.z
            uv.data[li].uv = (u / BOX_UV_SCALE, v / BOX_UV_SCALE)
    me.update()


def merged(name, objects):
    bm = bmesh.new()
    for o in objects:
        tmp = bmesh.new()
        tmp.from_mesh(o.data)
        tmp.transform(o.matrix_world)
        me = bpy.data.meshes.new("tmp")
        tmp.to_mesh(me)
        tmp.free()
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    out = bpy.data.meshes.new(name)
    bm.to_mesh(out)
    bm.free()
    out.materials.append(objects[0].data.materials[0])
    return bpy.data.objects.new(name, out)


def export(coll_name):
    src = bpy.data.collections[coll_name]
    bpy.context.view_layer.update()
    tmp = bpy.data.collections.new(coll_name + "_export")
    bpy.context.scene.collection.children.link(tmp)
    left = list(src.objects)
    made = []
    for new_name, pattern in GROUPS[coll_name]:
        # 旧プロップと同じ名前のものは Blender が ".001" を付けるので、外してから比べる
        hit = [o for o in left if re.search(pattern, re.sub(r"\.\d+$", "", o.name))]
        left = [o for o in left if o not in hit]
        if hit:
            ob = merged(new_name, hit)
            tmp.objects.link(ob)
            round_mesh(ob)
            add_cyl_uv(ob)
            add_box_uv(ob)
            made.append(ob)
    assert not left, [o.name for o in left]
    # 元のコレクションは原点に置いてあるが、ビューレイヤーから外してあるので matrix_world を自分で使った（merged）
    bpy.ops.object.select_all(action="DESELECT")
    for o in made:
        o.select_set(True)
    bpy.context.view_layer.objects.active = made[0]
    path = os.path.join(OUT_DIR, FILES[coll_name])
    bpy.ops.export_scene.fbx(
        filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
        global_scale=1.0 / 28.0, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
        mesh_smooth_type="EDGE", use_mesh_modifiers=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP",
    )
    dg = bpy.context.evaluated_depsgraph_get()
    info = {}
    for o in made:  # 細かく分けたあと（書き出される形）の三角形の数
        em = o.evaluated_get(dg).to_mesh()
        em.calc_loop_triangles()
        info[o.name] = len(em.loop_triangles)
        o.evaluated_get(dg).to_mesh_clear()
    for o in made:
        me = o.data
        bpy.data.objects.remove(o, do_unlink=True)
        bpy.data.meshes.remove(me)
    bpy.data.collections.remove(tmp)
    return path, info


RESULT = {name: export(name) for name in GROUPS}
for k, v in RESULT.items():
    print(k, os.path.getsize(v[0]), v[1])
