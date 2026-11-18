"""AST-MESH-101 / AST-MESH-102 — ST-A メッシュの生成スクリプト（Blender 5.x の Python）。

使い方: Blender の Scripting タブ、または Blender MCP の execute_blender_code で
    exec(open(r"<このファイルの絶対パス>", encoding="utf-8").read())
同じフォルダに st_a_ring.fbx / st_a_pillars.fbx / st_a_glass_shell.fbx を書き出す
（同名の専用コレクションは作り直す。Cube など既存オブジェクトには触れない）。

正本の寸法: Vault 48_Roblox_Cluster写経_全要素一覧（Unity/CCK メートル）。
座標: Unity (x, y, z) m -> Blender (x, z, y)。Blender は Z-up、1 unit = 1 m。
  Roblox が FBX を取り込むと Blender (x, y, z) -> Roblox (-x, z, y) になる（2026-11-18 に実測）。
  よって Unity (x, y, z) m -> Roblox (-x, y, z) / 0.28 studs。
  【人間の決定 2026-11-18】本物のジムと左右を合わせる。Unity は左手系・Roblox は右手系なので、
  x の符号だけ反転する（z は同じで、-Z がジム正面のまま）。48 の「数値そのまま」規則は採らない。
  Config.WORLD_CLUSTER など座標を入力するときは Roblox x = -(Unity x) / 0.28、z = (Unity z) / 0.28。
スケール: Roblox は FBX を cm 単位として読むため、apply_unit_scale だけだと 1m = 100 studs になる（実測 5.25m -> 525 studs）。
  GLOBAL_SCALE = 1/28 で 1m = 3.571 studs（5.25m = 18.75 studs）にする。
出力: FBX（Z-up・-Y forward・apply_unit_scale・global_scale=1/28）。
見た目専用。コライダーは Luau の Part（manifest の collision: separate）。
仮定した値は ASSUMED で印を付けてある（progress.md の「Cursor に見てほしい点」と対応）。
"""
import os

import bmesh
import bpy
from mathutils import Vector

try:
    OUT_DIR = os.path.dirname(os.path.abspath(__file__))
except NameError:  # exec() 経由で __file__ が無いとき
    OUT_DIR = r"C:\Users\aston\cursor\anchorage-smash-studio\assets\meshes\st_a"

GLOBAL_SCALE = 1.0 / 28.0  # Roblox: 1m = 3.571 studs（METERS_PER_STUD = 0.28）。上の「スケール」参照
SHELL_T = 0.56  # ASSUMED: 49 の「厚み >= 2 studs」(=0.56m)。48 の 0.18m と食い違う（要レビュー）


# ---------------------------------------------------------------- helpers
def fresh_collection(name):
    c = bpy.data.collections.get(name)
    if c:
        for o in list(c.objects):
            bpy.data.objects.remove(o, do_unlink=True)
    else:
        c = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(c)
    return c


def material(name, rgb, rough=0.6, metal=0.0, alpha=1.0):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")  # 型で探す（名前はローカライズされる）
    b.inputs["Base Color"].default_value = (*rgb, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Alpha"].default_value = alpha
    m.diffuse_color = (*rgb, alpha)
    return m


def uv_box(me, tile=1.0):
    """面の向きで平面投影する簡易 UV（1m = 1 UV 単位 / tile）。"""
    uv = me.uv_layers[0] if me.uv_layers else me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        n = poly.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for li in poly.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            u, w = (v.y, v.z) if ax == 0 else ((v.x, v.z) if ax == 1 else (v.x, v.y))
            uv.data[li].uv = (u / tile, w / tile)


def box(coll, name, size_u, center_u, mat):
    """size_u / center_u は Unity 軸 (x, y, z)。"""
    sx, sy, sz = size_u
    cx, cy, cz = center_u
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= sx
        v.co.y *= sz  # Blender Y = Unity z
        v.co.z *= sy  # Blender Z = Unity y
    bm.to_mesh(me)
    bm.free()
    uv_box(me)
    ob = bpy.data.objects.new(name, me)
    ob.location = (cx, cz, cy)  # 座標系は冒頭の docstring 参照（Roblox 取り込みで x が反転して本物と同じ左右になる）
    ob.data.materials.append(mat)
    coll.objects.link(ob)
    return ob


def rope(coll, name, p0_u, p1_u, radius, mat, sides=8):
    a = Vector((p0_u[0], p0_u[2], p0_u[1]))
    b = Vector((p1_u[0], p1_u[2], p1_u[1]))
    d = b - a
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=sides, radius1=radius, radius2=radius, depth=d.length
    )
    bm.to_mesh(me)
    bm.free()
    uv_box(me)
    ob = bpy.data.objects.new(name, me)
    ob.location = (a + b) / 2
    ob.rotation_mode = "QUATERNION"
    ob.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    ob.data.materials.append(mat)
    coll.objects.link(ob)
    return ob


def stats(coll):
    bpy.context.view_layer.update()  # 作成直後はワールド行列が古い
    mins = Vector((1e9,) * 3)
    maxs = Vector((-1e9,) * 3)
    for o in coll.objects:
        for k in o.bound_box:
            w = o.matrix_world @ Vector(k)
            mins = Vector(min(a, b) for a, b in zip(mins, w))
            maxs = Vector(max(a, b) for a, b in zip(maxs, w))
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in coll.objects)
    size = tuple(round(x, 3) for x in (maxs - mins))
    return {"meshes": len(coll.objects), "tris": tris, "size_xyz_blender": size}


def export_fbx(coll, filename):
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.object.select_all(action="DESELECT")
    for o in coll.objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = next(iter(coll.objects))
    bpy.ops.export_scene.fbx(
        filepath=path,
        use_selection=True,
        object_types={"MESH"},
        axis_forward="-Y",
        axis_up="Z",
        global_scale=GLOBAL_SCALE,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_NONE",
        mesh_smooth_type="FACE",
        use_mesh_modifiers=True,
        add_leaf_bones=False,
        bake_anim=False,
        path_mode="STRIP",
    )
    return path


# ---------------------------------------------------------------- AST-MESH-101: ring
def build_ring():
    c = fresh_collection("AST_MESH_101_Ring")
    black = material("Ring_Black", (0.015, 0.015, 0.018), 0.55)
    apron = material("Ring_DarkApron", (0.06, 0.06, 0.07), 0.8)
    fight = material("Ring_FightMat_Turquoise", (0.050, 0.600, 0.527), 0.85)  # #40CCC0 相当。スポンサー画像なし
    red = material("Ring_Red", (0.9, 0.05, 0.06), 0.5)
    blue = material("Ring_Blue", (0.05, 0.15, 0.9), 0.5)
    white = material("Ring_RopeWhite", (0.9, 0.9, 0.9), 0.5)

    # 48: 台座 6.25x0.54x6.25 / エプロン 5.6x0.12x5.6 / 対戦床 5.25x0.04x5.25（コライダー真実）
    # ASSUMED: 高さ指定がないので台座→エプロン→対戦床の積み上げ（床上面 0.70m）
    plat_h, apron_h, mat_h = 0.54, 0.12, 0.04
    box(c, "Ring_Raised_Black_Platform", (6.25, plat_h, 6.25), (0, plat_h / 2, 0), black)
    box(c, "Ring_Dark_Apron", (5.6, apron_h, 5.6), (0, plat_h + apron_h / 2, 0), apron)
    box(c, "Ring_Top_Real_Sponsor_Mat_Texture", (5.25, mat_h, 5.25), (0, plat_h + apron_h + mat_h / 2, 0), fight)
    top = plat_h + apron_h + mat_h

    half = 5.25 / 2 - 0.06  # ポストはマット縁から 6cm 内側
    post_h = 1.45
    # ASSUMED: 0=赤・3=青を対角に置く（配置は 48 に無い）
    posts = {0: (-1, -1, red), 1: (1, -1, black), 2: (-1, 1, black), 3: (1, 1, blue)}
    for i, (sx, sz, m) in posts.items():
        box(c, f"Ring_Post_{i}", (0.12, post_h, 0.12), (sx * half, top + post_h / 2, sz * half), m)

    # ASSUMED: ロープ 3 段（下・上=赤、中=白）。48 は「3 段ロープ（中段白）」のみ
    tiers = [(0.45, red), (0.80, white), (1.15, red)]
    sides = {
        "Front": ((-half, -half), (half, -half)),
        "Back": ((-half, half), (half, half)),
        "Left": ((-half, -half), (-half, half)),
        "Right": ((half, -half), (half, half)),
    }
    for sname, ((x0, z0), (x1, z1)) in sides.items():
        for t, (h, m) in enumerate(tiers):
            rope(c, f"Ring_{sname}_Rope_{t}", (x0, top + h, z0), (x1, top + h, z1), 0.022, m)
    return c


# ---------------------------------------------------------------- AST-MESH-101: pillars
def build_pillars():
    c = fresh_collection("AST_MESH_101_Pillars")
    brown = material("Pillar_Brown", (0.30, 0.16, 0.08), 0.8)
    # ASSUMED: 48 は Z-Pillar の XY を未定義（「リング左右に 3〜4 本で可」）。原点=リング中心。(x, z_unity, 高さ)
    for i, (x, z, h) in enumerate([(-4.6, -1.2, 0.45), (-4.6, 1.4, 0.90), (4.6, -1.2, 0.70), (4.6, 1.4, 1.10)]):
        box(c, f"Z_Pillar_{i}", (0.6, h, 0.6), (x, h / 2, z), brown)
    return c


# ---------------------------------------------------------------- AST-MESH-102: glass shell
def build_glass_shell():
    c = fresh_collection("AST_MESH_102_GlassShell")
    t = SHELL_T
    glass = material("Glass_Clear", (0.60, 0.85, 0.90), 0.05, 0.0, alpha=0.25)
    black_metal = material("BlackMetal", (0.02, 0.02, 0.025), 0.4, 0.8)
    yellow = material("YellowAccent", (1.0, 0.68, 0.0), 0.6)  # #FFD700 相当
    turquoise = material("TurquoiseWall", (0.05, 0.60, 0.527), 0.6)  # #40CCC0 相当
    warm_white = material("WarmWhite", (0.90, 0.85, 0.78), 0.7)

    def front_slab(name, w, h, cx, cy, mat):
        # 前面は外面 z=-9.12（48: 中心 -9.03・厚 0.18）。室内側（+z）へ SHELL_T 張り出す
        return box(c, name, (w, h, t), (cx, cy, -9.12 + t / 2), mat)

    # 正面ガラス 6 枚（48: x=-6.05..5.17・y=1.55・z=-9.09・1.78x2.55x0.05）
    step = (5.17 - (-6.05)) / 5
    for i in range(6):
        box(c, f"Front_Glass_Panel_{i}", (1.78, 2.55, 0.05), (-6.05 + i * step, 1.55, -9.09), glass)
    front_slab("Front_Glass_Header", 14.4, 0.8, 2.1, 3.05, black_metal)
    front_slab("Front_Right_Turquoise_Return", 3.0, 3.3, 9.7, 1.65, turquoise)
    # 48 の黄色壁 (x=-7.0, 幅 8.1) はガラス 0〜1 番と重なる → 左壁面 -11.25 からガラス手前までに切り詰め（要レビュー）
    yl, yr = -11.25, -6.05 - 1.78 / 2
    front_slab("Front_Yellow_Reception_Wall_Left", yr - yl, 3.5, (yl + yr) / 2, 1.75, yellow)
    box(c, "Glass_Double_Door_Left", (1.0, 2.4, 0.06), (0.15, 1.28, -9.18), glass)
    box(c, "Glass_Double_Door_Right", (1.0, 2.4, 0.06), (1.18, 1.28, -9.18), glass)

    # 左壁（48: x=-11.28・厚 0.18 → 外面 -11.37。室内側 +x へ張り出す）
    box(c, "Left_Matte_Wall", (t, 3.45, 18.0), (-11.37 + t / 2, 1.73, 0.0), warm_white)
    # 奥壁（48: z=9.03・厚 0.18 → 外面 9.12。室内側 -z へ張り出す）。白壁は右端 11.5m で部屋幅を 0.25m 超える（48 のまま）
    zc = 9.12 - t / 2
    box(c, "Back_Turquoise_Neon_Wall", (17.5, 3.45, t), (-2.5, 1.73, zc), turquoise)
    box(c, "Back_White_Ring_Wall", (4.5, 3.45, t), (9.25, 1.73, zc), warm_white)
    # 右ガラス壁 6 枚（Z-Window）は P1-SMASH-005 のため収録しない
    return c


# ---------------------------------------------------------------- main
def main():
    result = {}
    for build, fbx in (
        (build_ring, "st_a_ring.fbx"),
        (build_pillars, "st_a_pillars.fbx"),
        (build_glass_shell, "st_a_glass_shell.fbx"),
    ):
        coll = build()
        s = stats(coll)
        s["fbx"] = export_fbx(coll, fbx)
        result[fbx] = s
    return result


if __name__ == "__main__" or "bpy" in globals():
    for _k, _v in main().items():
        print(_k, _v)
