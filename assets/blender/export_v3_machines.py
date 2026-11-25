"""TOWN-007 段階 4（3 つ目）: マシン・ロッカー・ベンチ・棚を、角を丸めて Roblox 用の FBX に書き出す。

使い方（anchorage_gym.blend を開いた Blender の Python / Blender MCP）:
    ROOT = r"<リポジトリ>\\assets\\blender"; exec(open(ROOT + r"\\export_v3_machines.py", encoding="utf-8").read())
    → assets/meshes/gym/leg_press_v2.fbx・locker_block_v2.fbx・bench_v2.fbx・wall_rack_v2.fbx

元のオブジェクト（GYM_leg_press などのコレクション。generate_gym_props.py が作った箱と円柱）は変えない。
書き出し用の写しにだけ、次をする:
  - 角を丸める（RECIPES の幅と段の数）。外形の大きさ（箱の外わく）は変わらない
  - 面をなめらかにつなぐ（急な角は角のまま）
  - ロッカーとシートには、質感の画像（assets/textures/gym/MachinesV3・gen_gym_textures.py の machines()）の区画に収まる UV を付ける
部品の名前は v1 と同じ（Luau の build_gym_props.luau と GymDecor が名前で探すため）。レッグプレスにだけ、柱と支え 6 本を足す（EXTRA）。
書き出しの設定は generate_gym_props.py・export_v2_props.py と同じ（Z-up・-Y forward・global_scale 1/28）。
"""
import os
import re

import bmesh
import bpy
from mathutils import Vector

try:
    ROOT
except NameError:
    ROOT = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.normpath(os.path.join(ROOT, "..", "meshes", "gym"))

FILES = {
    "GYM_leg_press": "leg_press_v2.fbx",
    "GYM_locker_block": "locker_block_v2.fbx",
    "GYM_bench": "bench_v2.fbx",
    "GYM_wall_rack": "wall_rack_v2.fbx",
}

# 名前のパターン → (丸める幅 m, 段の数)
RECIPES = [
    (r"^Base$", (0.02, 2)),
    (r"^(Seat|Back)$", (0.03, 3)),
    (r"^Rail_", (0.012, 2)),
    (r"^FootPlate$", (0.01, 2)),
    (r"^Plate_", (0.008, 2)),
    (r"^Locker_", (0.012, 2)),
    (r"^Bench_Top$", (0.012, 2)),
    (r"^Bench_Leg", (0.008, 1)),
    (r"^Rack_Upright", (0.006, 1)),
    (r"^Rack_Shelf", (0.008, 1)),
]
SHARP_ANGLE = 0.9  # ラジアン（約 52 度）。これより急な角は、なめらかにつながない

# 書き出すときにだけ足す部品（図面の軸: X 東・Y 南・h 高さ。m）。(名前, 大きさ, まん中)。色は名前で決まる（Rail_ = フレームの灰色）。
# レッグプレスのレールとシートが宙に浮いて見えたので、柱と支えを足した（外わく 0.85 × 1.7 × 1.45 の中。当たりは別の箱なので変わらない）
EXTRA = {
    "GYM_leg_press": [
        ("Rail_Post_FL", (0.06, 0.06, 0.77), (-0.3, -0.72, 0.485)),
        ("Rail_Post_FR", (0.06, 0.06, 0.77), (0.3, -0.72, 0.485)),
        ("Rail_Post_BL", (0.06, 0.06, 0.77), (-0.3, 0.62, 0.485)),
        ("Rail_Post_BR", (0.06, 0.06, 0.77), (0.3, 0.62, 0.485)),
        ("Rail_SeatPost", (0.12, 0.12, 0.29), (0.0, -0.2, 0.245)),
        ("Rail_BackStay", (0.08, 0.08, 0.75), (0.0, 0.28, 0.475)),
    ],
}


def extra_box(name, size, center):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
        v.co.z *= size[2]
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.uv_layers.new(name="UVMap")
    ob = bpy.data.objects.new(name, me)
    ob.location = (-center[0], center[1], center[2])  # Blender の位置 = (-X, Y, h)
    return ob


# 画像の区画（u0, v0, u1, v1。v は下が 0）。ふちのにじみをさけるため、4px ぶん内がわに入れる
M = 4.0 / 512.0
REGION_DOOR = (0.0 + M, 0.0 + M, 0.5 - M, 1.0 - M)
REGION_LEATHER = (0.5 + M, 0.5 + M, 1.0 - M, 1.0 - M)
REGION_PLAIN = (0.5 + M, 0.0 + M, 1.0 - M, 0.5 - M)
LEATHER_BAND = (0.42, 0.58)  # うすい面（シートの横）は、ぬい目の無い帯だけを使う
THIN = 0.25  # m。面のみじかい辺がこれより小さければ「うすい面」


def base_name(name):
    return re.sub(r"\.\d+$", "", name)


def recipe_for(name):
    for pattern, r in RECIPES:
        if re.search(pattern, base_name(name)):
            return r
    return None


def put(region, s, t):
    return (region[0] + (region[2] - region[0]) * s, region[1] + (region[3] - region[1]) * t)


def atlas_uv(ob):
    """ロッカー（戸 = 東西の面・ほかは無地）と、シート・背もたれ（革）に、区画の中の UV を付ける。座標は世界（写しは原点に置いてある）"""
    name = base_name(ob.name)
    kind = "locker" if name.startswith("Locker_") else ("leather" if name in ("Seat", "Back") else None)
    if not kind:
        return False
    me = ob.data
    lo = Vector((min(v.co[i] for v in me.vertices) for i in range(3)))
    hi = Vector((max(v.co[i] for v in me.vertices) for i in range(3)))
    size = hi - lo
    uv = me.uv_layers[0] if me.uv_layers else me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        n = poly.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        a, b = ((1, 2) if ax == 0 else ((0, 2) if ax == 1 else (0, 1)))  # 横・縦に使う軸
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            s = (co[a] - lo[a]) / max(1e-9, size[a])
            t = (co[b] - lo[b]) / max(1e-9, size[b])
            if kind == "locker":
                if ax == 0:  # 戸（前と後ろ）。後ろは左右を逆にして、取っ手が同じ側に来るようにする
                    uv.data[li].uv = put(REGION_DOOR, s if n[0] > 0 else 1.0 - s, t)
                else:
                    uv.data[li].uv = put(REGION_PLAIN, s, t)
            else:
                if min(size[a], size[b]) < THIN:  # うすい面: 長い辺を横に、みじかい辺を帯の中に
                    if size[a] < size[b]:
                        s, t = t, s
                    uv.data[li].uv = put(REGION_LEATHER, s, LEATHER_BAND[0] + (LEATHER_BAND[1] - LEATHER_BAND[0]) * t)
                else:
                    uv.data[li].uv = put(REGION_LEATHER, s, t)
    me.update()
    return True


def copy_rounded(src):
    """元のオブジェクトの写しを作り、角を丸め、世界の位置に焼きこむ（写しは原点・回転なし）"""
    r = recipe_for(src.name)
    bm = bmesh.new()
    bm.from_mesh(src.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    if r:
        edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > 0.5]
        if edges:
            bmesh.ops.bevel(bm, geom=edges, offset=r[0], offset_type="OFFSET", segments=r[1], profile=0.5, affect="EDGES", clamp_overlap=True)
    bm.transform(src.matrix_basis)  # コレクションはビューレイヤーから外してあることがあるので、matrix_world でなく自分の値を使う（親なし）
    bm.normal_update()
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e.smooth = not (len(e.link_faces) == 2 and e.calc_face_angle(0.0) > SHARP_ANGLE)
    me = bpy.data.meshes.new(base_name(src.name))
    bm.to_mesh(me)
    bm.free()
    if src.data.materials:
        me.materials.append(src.data.materials[0])
    ob = bpy.data.objects.new(base_name(src.name), me)
    return ob


def bounds(me, matrix=None):
    pts = [(matrix @ v.co) if matrix else v.co for v in me.vertices]
    return tuple(round(min(p[i] for p in pts), 4) for i in range(3)) + tuple(round(max(p[i] for p in pts), 4) for i in range(3))


def export(coll_name):
    src = bpy.data.collections[coll_name]
    tmp = bpy.data.collections.new(coll_name + "_export")
    bpy.context.scene.collection.children.link(tmp)
    made, info = [], {"tris": 0, "atlas": 0, "moved": []}
    extras = [extra_box(*e) for e in EXTRA.get(coll_name, [])]
    for o in list(src.objects) + extras:
        assert o.parent is None, o.name
        ob = copy_rounded(o)
        tmp.objects.link(ob)
        if atlas_uv(ob):
            info["atlas"] += 1
        if bounds(ob.data) != bounds(o.data, o.matrix_basis):  # 外わくが変わっていないこと
            info["moved"].append(o.name)
        info["tris"] += sum(len(p.vertices) - 2 for p in ob.data.polygons)
        made.append(ob)
    bpy.context.view_layer.update()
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
    info["parts"] = len(made)
    for o in extras:  # 足した部品の元（写しを作ったあとは要らない）
        me = o.data
        bpy.data.objects.remove(o, do_unlink=True)
        bpy.data.meshes.remove(me)
    if not globals().get("KEEP"):  # KEEP = True のとき、写しを残す（Blender の中で見るため）
        for o in made:
            me = o.data
            bpy.data.objects.remove(o, do_unlink=True)
            bpy.data.meshes.remove(me)
        bpy.data.collections.remove(tmp)
    return path, info


RESULT = {name: export(name) for name in FILES}
for k, v in RESULT.items():
    print(k, os.path.getsize(v[0]), v[1])
