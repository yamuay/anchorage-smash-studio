"""GYM-004 — ジムの設備プロップの生成スクリプト（Blender 5.x の Python）。

使い方: Blender（Scripting タブ、または Blender MCP の execute_blender_code）で
    exec(open(r"<このファイルの絶対パス>", encoding="utf-8").read())
同じフォルダに <prop>.fbx を書き出す。同名の専用コレクションは作り直す（既存のオブジェクトには触れない）。

正本: assets/design/gym_props.json（展開図 A-25 の寸法）・gym_plan.json（平面）。Vault 52。
座標（プロップの局所）: 図面の軸 = X 東・Y 南・h 高さ（メートル）。原点 = プロップの底の中心（床の上）。
  Blender の位置 = (-X, Y, h)。Roblox が FBX を取り込むと Blender (x, y, z) -> Roblox (-x, z, y) になるので、
  Roblox の局所は (X, h, Y)（x=東・z=南。鏡像なし）。プロップは Roblox で CFrame.new(図面位置) に置けばよい。
スケール: global_scale = 1/28 で 1m = 3.571 studs（Roblox は FBX を cm 単位として読むため。Vault 52・assets/meshes/st_a と同じ）。
見た目専用。コライダーは Luau の Part（manifest の collision: separate）。色は Blender のマテリアル名で Roblox 側が割り当てる。
"""
import os

import bmesh
import bpy
from mathutils import Vector

try:
    OUT_DIR = os.path.dirname(os.path.abspath(__file__))
except NameError:  # exec() 経由
    OUT_DIR = r"C:\Users\aston\cursor\anchorage-smash-studio\assets\meshes\gym"

GLOBAL_SCALE = 1.0 / 28.0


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


def material(name, rgb, rough=0.6, metal=0.0):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")  # 型で探す（名前はローカライズされる）
    b.inputs["Base Color"].default_value = (*rgb, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    m.diffuse_color = (*rgb, 1.0)
    return m


def uv_box(me, tile=1.0):
    uv = me.uv_layers[0] if me.uv_layers else me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        n = poly.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for li in poly.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            u, w = (v.y, v.z) if ax == 0 else ((v.x, v.z) if ax == 1 else (v.x, v.y))
            uv.data[li].uv = (u / tile, w / tile)


def box(coll, name, size, center, mat, rot_z_deg=0.0):
    """size=(sx, sy, sh) / center=(cx, cy, ch) は図面の軸（X 東・Y 南・h 高さ）。"""
    sx, sy, sh = size
    cx, cy, ch = center
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= sx
        v.co.y *= sy
        v.co.z *= sh
    bm.to_mesh(me)
    bm.free()
    uv_box(me)
    ob = bpy.data.objects.new(name, me)
    ob.location = (-cx, cy, ch)
    ob.rotation_euler = (0, 0, -rot_z_deg * 3.14159265 / 180.0)  # X を反転しているので回転も逆向き
    ob.data.materials.append(mat)
    coll.objects.link(ob)
    return ob


def cylinder(coll, name, radius, height, center, mat, axis="h", sides=12):
    """axis: 'h'=縦、'x'=東西、'y'=南北。center は図面の軸。"""
    cx, cy, ch = center
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=sides, radius1=radius, radius2=radius, depth=height)
    bm.to_mesh(me)
    bm.free()
    uv_box(me)
    ob = bpy.data.objects.new(name, me)
    ob.location = (-cx, cy, ch)
    if axis == "x":
        ob.rotation_euler = (0, 3.14159265 / 2, 0)  # 円柱の軸（Blender の Z）を Blender の X へ（= 図面の東西）
    elif axis == "y":
        ob.rotation_euler = (3.14159265 / 2, 0, 0)  # 軸を Blender の Y へ（= 図面の南北）
    ob.data.materials.append(mat)
    coll.objects.link(ob)
    return ob


def stats(coll):
    bpy.context.view_layer.update()
    mins = Vector((1e9,) * 3)
    maxs = Vector((-1e9,) * 3)
    for o in coll.objects:
        for k in o.bound_box:
            w = o.matrix_world @ Vector(k)
            mins = Vector(min(a, b) for a, b in zip(mins, w))
            maxs = Vector(max(a, b) for a, b in zip(maxs, w))
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in coll.objects)
    # Blender (x, y, z) -> 図面 (X=-x, Y=y, h=z)。寸法は (X, h, Y) の順で返す
    size = (round(maxs.x - mins.x, 3), round(maxs.z - mins.z, 3), round(maxs.y - mins.y, 3))
    return {"meshes": len(coll.objects), "tris": tris, "size_m(X,h,Y)": size}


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


# ---------------------------------------------------------------- 色（Roblox 側はマテリアル名で割り当てる）
def M():
    return {
        "white": material("Gym_White", (0.88, 0.88, 0.87), 0.55),
        "ropewhite": material("Gym_RopeWhite", (0.9, 0.9, 0.9), 0.5),
        "red": material("Gym_Red", (0.85, 0.07, 0.08), 0.5),
        "blue": material("Gym_Blue", (0.06, 0.18, 0.85), 0.5),
        "black": material("Gym_Black", (0.02, 0.02, 0.025), 0.6),
        "steel": material("Gym_Steel", (0.35, 0.37, 0.4), 0.35, 0.8),
        "frame": material("Gym_FrameGrey", (0.7, 0.72, 0.74), 0.5, 0.5),
        "wood": material("Gym_WoodBrown", (0.32, 0.18, 0.09), 0.7),
        "mirror": material("Gym_Mirror", (0.82, 0.9, 0.85), 0.08, 0.2),
        "screen": material("Gym_Screen", (0.04, 0.08, 0.2), 0.2),
        "locker": material("Gym_LockerBlue", (0.08, 0.2, 0.7), 0.45, 0.2),
        "counter": material("Gym_CounterTop", (0.78, 0.78, 0.77), 0.4),
    }


# ---------------------------------------------------------------- プロップ
def build_ring(mats):
    c = fresh_collection("GYM_ring")
    S = 4.5  # 図面のリング（4.5m 角）
    box(c, "Ring_Platform", (S, S, 0.47), (0, 0, 0.235), mats["white"])
    box(c, "Ring_Mat", (S - 0.2, S - 0.2, 0.03), (0, 0, 0.47 + 0.015), mats["white"])
    half = S / 2 - 0.12
    posts = {"NW": (-1, -1), "NE": (1, -1), "SW": (-1, 1), "SE": (1, 1)}  # (±東, ±南)
    for name, (sx, sy) in posts.items():
        box(c, f"Ring_Post_{name}", (0.14, 0.14, 1.5 - 0.47), (sx * half, sy * half, 0.47 + (1.5 - 0.47) / 2), mats["white"])
    # コーナーパッド: 北西=赤・南東=青（対角。図面に指定なし＝仮定）
    for name, mat in (("NW", mats["red"]), ("SE", mats["blue"])):
        sx, sy = posts[name]
        box(c, f"Ring_Pad_{name}", (0.24, 0.24, 0.55), (sx * (half - 0.03), sy * (half - 0.03), 1.0), mat)
    for t, h in enumerate((0.82, 1.13, 1.45)):
        for side, (ax, p0, p1) in {
            "N": ("x", (-half, -half), (half, -half)),
            "S": ("x", (-half, half), (half, half)),
            "W": ("y", (-half, -half), (-half, half)),
            "E": ("y", (half, -half), (half, half)),
        }.items():
            mid = ((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2, h)
            cylinder(c, f"Ring_Rope_{side}_{t}", 0.02, 2 * half, mid, mats["ropewhite"], axis=ax, sides=8)
    return c, "ring.fbx"


def build_sandbag(mats):
    c = fresh_collection("GYM_sandbag")
    box_h = 1.55
    cylinder(c, "Bag", 0.19, box_h, (0, 0, 0.38 + box_h / 2), mats["black"], sides=14)
    cylinder(c, "Chain", 0.012, 2.55 - (0.38 + box_h), (0, 0, 0.38 + box_h + (2.55 - (0.38 + box_h)) / 2), mats["steel"], sides=6)
    return c, "sandbag.fbx"


def build_sandbag_frame(mats):
    c = fresh_collection("GYM_sandbag_frame")
    # 柱の間 2.5m。1 つのフレームに 2 本のバッグを吊る（バッグの間隔は図面で約 1.9m・直径 0.38m。柱の間隔 1.8m だとバッグが柱に重なる）
    span = 2.5
    for i, sx in enumerate((-span / 2, span / 2)):
        box(c, f"Frame_Post_{i}", (0.15, 0.15, 2.7), (sx, 0, 1.35), mats["frame"])
        box(c, f"Frame_Foot_{i}", (0.45, 0.45, 0.02), (sx, 0, 0.01), mats["steel"])
    box(c, "Frame_Beam", (span + 0.15, 0.15, 0.15), (0, 0, 2.625), mats["frame"])
    return c, "sandbag_frame.fbx"


def build_wall_rack(mats):
    c = fresh_collection("GYM_wall_rack")
    # 西壁に掛けた鉄の棚（展開図 [4]）。リングの台座（高さ 0.47m）の真上・リングと壁の間は 0.31m しかないので奥行き 0.25m。
    # 展開図の白い台に見えたのはリングの台座で、ベンチではない。原点 = 壁の面に接する底（床）の中心
    L, D = 4.6, 0.25  # 南北 4.6m・奥行き 0.25m
    bottom, top = 0.47, 1.54
    cols, levels = 6, 3
    for i in range(cols + 1):
        y = -L / 2 + 0.04 + i * (L - 0.08) / cols
        box(c, f"Rack_Upright_{i}", (D - 0.02, 0.04, top - bottom), (0, y, bottom + (top - bottom) / 2), mats["steel"])
    for j in range(levels + 1):
        h = bottom + j * (top - bottom) / levels
        box(c, f"Rack_Shelf_{j}", (D - 0.02, L - 0.04, 0.03), (0, 0, h), mats["wood"])
    return c, "wall_rack.fbx"


def build_mirror_panel(mats):
    c = fresh_collection("GYM_mirror_panel")
    box(c, "Mirror_Glass", (0.02, 0.96, 2.5), (0, 0, 1.25), mats["mirror"])
    box(c, "Mirror_Frame", (0.03, 1.0, 0.04), (0, 0, 2.52), mats["steel"])
    box(c, "Mirror_FrameBottom", (0.03, 1.0, 0.04), (0, 0, 0.02), mats["steel"])
    return c, "mirror_panel.fbx"


def build_leg_press(mats):
    c = fresh_collection("GYM_leg_press")
    # 全体 1.7(南北)×0.85(東西)×1.45(高さ)。レッグプレス系（展開図 [3][4]）の簡略形
    box(c, "Base", (0.85, 1.7, 0.1), (0, 0, 0.05), mats["black"])
    box(c, "Seat", (0.5, 0.7, 0.12), (0, -0.2, 0.45), mats["black"])
    box(c, "Back", (0.5, 0.12, 0.8), (0, 0.18, 0.85), mats["black"], rot_z_deg=0)
    box(c, "Rail_L", (0.06, 1.5, 0.06), (-0.3, -0.05, 0.9), mats["frame"])
    box(c, "Rail_R", (0.06, 1.5, 0.06), (0.3, -0.05, 0.9), mats["frame"])
    box(c, "FootPlate", (0.6, 0.06, 0.5), (0, -0.7, 1.05), mats["steel"])
    for i, h in enumerate((0.45, 0.85, 1.25)):
        cylinder(c, f"Plate_{i}", 0.2, 0.06, (0, -0.2, h), mats["black"], axis="y", sides=16)
    return c, "leg_press.fbx"


def build_monitor(mats):
    c = fresh_collection("GYM_monitor")
    box(c, "Monitor_Bezel", (1.0, 0.05, 0.6), (0, 0, 0.3), mats["black"])
    box(c, "Monitor_Screen", (0.94, 0.01, 0.54), (0, 0.03, 0.3), mats["screen"])
    return c, "monitor.fbx"


def build_reception_counter(mats):
    c = fresh_collection("GYM_reception_counter")
    L, D, Hc = 2.0, 0.6, 1.06  # 高さは展開図 [3] の寸法線（1,060）
    box(c, "Counter_Body", (L, D, Hc - 0.04), (0, 0, (Hc - 0.04) / 2), mats["white"])
    box(c, "Counter_Top", (L + 0.08, D + 0.08, 0.04), (0, 0, Hc - 0.02), mats["counter"])
    return c, "reception_counter.fbx"


def build_locker_block(mats):
    c = fresh_collection("GYM_locker_block")
    cols, tiers = 3, 2
    w, d, h = 0.3, 0.45, 0.9
    for i in range(cols):
        for j in range(tiers):
            box(c, f"Locker_{i}_{j}", (d, w - 0.01, h - 0.01), (0, (i - (cols - 1) / 2) * w, h / 2 + j * h + 0.0), mats["locker"])
    return c, "locker_block.fbx"


def build_bench(mats):
    c = fresh_collection("GYM_bench")
    box(c, "Bench_Top", (0.35, 1.2, 0.05), (0, 0, 0.425), mats["wood"])
    for i, y in enumerate((-0.5, 0.5)):
        box(c, f"Bench_Leg_{i}", (0.3, 0.05, 0.4), (0, y, 0.2), mats["steel"])
    return c, "bench.fbx"


BUILDERS = (
    build_ring,
    build_sandbag,
    build_sandbag_frame,
    build_wall_rack,
    build_mirror_panel,
    build_leg_press,
    build_monitor,
    build_reception_counter,
    build_locker_block,
    build_bench,
)


def main():
    mats = M()
    result = {}
    for build in BUILDERS:
        coll, fbx = build(mats)
        s = stats(coll)
        s["fbx"] = export_fbx(coll, fbx)
        result[fbx] = s
    return result


if __name__ == "__main__" or "bpy" in globals():
    for _k, _v in main().items():
        print(_k, _v)
