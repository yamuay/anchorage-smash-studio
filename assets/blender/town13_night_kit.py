"""TOWN-023: 1/13 の新しい街の「ビルの夜の窓」（Night_*）の部品を作る。docs/proposals/TOWN_REPLACE_2026-12-01.md の 4 章・5 章。

使い方（街の .blend は使わない・保存しない・アップロードしない。アップロードと組みこみは TOWN-019 の PC のスレッド）:
    blender --background --factory-startup --python assets/blender/town13_night_kit.py -- <出力フォルダ>
    （クラウドでは pip の bpy でも同じ: python assets/blender/town13_night_kit.py -- <出力フォルダ>）
出力: town13_night.fbx（10 個の部品 Night_lite_a 〜 Night_lite_j）・town13_night.json（寸法・三角形・基準点・SHA-256 は PR に書く）

形:
- 間のビル（lite_<種類>・real_lite_kit.py）の、2 階から上の窓に重ねる、うすい光の板。窓のうち、決まった約 4 割だけ（毎回同じ）
- 1 階は、大通りの側（正面）だけ、店の窓の帯を 1 本
- 基準点・向き・大きさは lite_<種類> と同じ（底のまん中・正面は -Y = Roblox の +Z・1 stud = 0.28 m の 1/13）。
  だから組みこみは、その建物の lite と同じ CFrame に置いて、名前を Night_Brk_<id>（Town13Town.json の id）にするだけ
- 光の板は壁の面より 0.03 studs 外。当たりなし・影なし・レイに当たらない（組みこみで CanCollide・CanQuery・CastShadow を切る）
- 色と光り方は WorldClockService が決める（夕方と夜だけ Neon・Config.WORLD_CLOCK の NIGHT_WINDOWS の色。昼と朝は見せない）。
  吹っ飛んだ建物の窓は光らない（属性 Smashed）。だから素材は画像なしの 1 色だけ（画像のパスが FBX に入らない）
- 写真・文字・ロゴ・外の素材なし。PC や人の名前なし
"""
import hashlib
import json
import os
import sys

import bpy  # pip の bpy では、bmesh より先に読む
import bmesh  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(ARGS[0] if ARGS else "town13_night_out")
os.makedirs(OUT, exist_ok=True)

STUD, SCALE = 0.28, 1 / 13
K = SCALE / STUD  # m → 1/13 の studs
W, H, GH = 2.6, 3.4, 4.2  # 窓の間口・2 階から上の高さ・1 階の高さ（m。real_lite_kit.py と同じ）
DEPTH_BAYS = 10
# 種類: 間口（窓の数）・階の数（RealBlockSpec.STAGE_J.TYPES・real_lite_kit.py と同じ）
TYPES = {"a": (8, 4), "b": (9, 6), "c": (8, 8), "d": (9, 10), "e": (14, 5), "f": (9, 7), "g": (10, 14), "h": (12, 6), "i": (16, 8), "j": (10, 4)}
LIT = 0.42  # 光る窓の割合（約 4 割）
OUT_OF_WALL = 0.03  # 壁の面から外へ（studs）
WIN_W, WIN_B, WIN_T = 0.62, 0.25, 0.85  # 窓の板: 間口に対するはば・階の高さに対する下と上
SHOP_B, SHOP_T, SHOP_W = 0.15, 0.72, 0.84  # 1 階の店の帯


def lit(kind, face, floor, bay):
    """毎回同じになる「光る窓か」（乱数を使わない）"""
    h = hashlib.sha256(("%s/%s/%d/%d" % (kind, face, floor, bay)).encode()).digest()
    return h[0] / 255.0 < LIT


def build(kind):
    bays, floors = TYPES[kind]
    width, depth = bays * W * K, DEPTH_BAYS * W * K
    bm = bmesh.new()

    def quad(x0, x1, z0, z1, y):
        # 面は外を向く: 正面（y < 0）は -Y、うしろ（y > 0）は +Y
        if y < 0:
            pts = [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)]
        else:
            pts = [(x1, y, z0), (x0, y, z0), (x0, y, z1), (x1, y, z1)]
        bm.faces.new([bm.verts.new(p) for p in pts])

    count = 0
    for face, y in (("front", -depth / 2 - OUT_OF_WALL), ("back", depth / 2 + OUT_OF_WALL)):
        for floor in range(2, floors + 1):
            base = (GH + (floor - 2) * H) * K
            for bay in range(bays):
                if lit(kind, face, floor, bay):
                    cx = (-width / 2) + (bay + 0.5) * W * K
                    hw = WIN_W * W * K / 2
                    quad(cx - hw, cx + hw, base + WIN_B * H * K, base + WIN_T * H * K, y)
                    count += 1
        if face == "front":
            hw = SHOP_W * width / 2
            quad(-hw, hw, SHOP_B * GH * K, SHOP_T * GH * K, y)
            count += 1
    me = bpy.data.meshes.new("Night_lite_" + kind)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("Night_lite_" + kind, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob, count, width, depth, (GH + (floors - 1) * H) * K


def main():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    mat = bpy.data.materials.new("night_glow")  # 画像なしの 1 色（WorldClockService が色と Neon をかける）
    mat.diffuse_color = (1.0, 0.86, 0.59, 1.0)
    report = {}
    objects = []
    for kind in sorted(TYPES):
        ob, panels, width, depth, roof = build(kind)
        ob.data.materials.append(mat)
        ob.data.calc_loop_triangles()
        vs = [v.co for v in ob.data.vertices]
        lo = [round(min(v[i] for v in vs), 3) for i in range(3)]
        hi = [round(max(v[i] for v in vs), 3) for i in range(3)]
        report[ob.name] = {
            "for": "lite_" + kind, "panels": panels, "triangles": len(ob.data.loop_triangles), "min_studs": lo, "max_studs": hi,
            "building_studs": [round(width, 3), round(depth, 3), round(roof, 3)], "pivot": "底のまん中（lite_%s と同じ）" % kind, "front": "-Y（Roblox の +Z）",
        }
        objects.append(ob)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    path = os.path.join(OUT, "town13_night.fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
    total = sum(r["triangles"] for r in report.values())
    data = open(path, "rb").read()
    summary = {"fbx": "town13_night.fbx", "bytes": len(data), "triangles_total": total, "parts": report}
    json.dump(summary, open(os.path.join(OUT, "town13_night.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("NIGHT", json.dumps({"triangles_total": total, "bytes": len(data)}, ensure_ascii=False))


main()
