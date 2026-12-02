"""TOWN-028（重さ）: 1/13 の新しい街で使う、軽い玉のメッシュ t13_ball（直径 1・なめらかな法線・閉じた形・80 三角形・画像なし）。

Roblox の Ball の Part は 1 こ 約 430 三角形ある。走る舁き山の人の頭など、小さな玉をこの写しに替えると、見た目はほぼ同じで約 5 分の 1 になる。
使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/town13_ball_kit.py -- <出力フォルダ> [preview]
    （クラウドでは pip の bpy 5.3.0 で: python3 -c "import bpy, runpy, sys; sys.argv = ['x', '--', '<出力>']; runpy.run_path('assets/blender/town13_ball_kit.py', run_name='__main__')"）
出力: t13_ball.fbx・town13_ball_kit.json（三角形・大きさ・閉じた形か）・preview の絵。

- 形: 経線 8・緯線 6 の玉（極に 1 点ずつ）。赤道と、x・y の向きに点があるので、外わくがちょうど 1 × 1 × 1 になる
  （Roblox で Size を付けると、その大きさの玉になる。外わくが 1 でないと、Size で形がつぶれる）
- 基準点 = 玉のまん中（原点）。名前・ロゴ・画像なし。色と材質は Luau が付ける
"""
import json
import math
import os
import sys

import bpy  # noqa: I001（pip の bpy は、bmesh より先に読む）
import bmesh

SEG, RINGS = 8, 6


def make_ball():
    bm = bmesh.new()
    top = bm.verts.new((0, 0, 0.5))
    bottom = bm.verts.new((0, 0, -0.5))
    rings = []
    for i in range(1, RINGS):
        a = -math.pi / 2 + math.pi * i / RINGS
        z, r = 0.5 * math.sin(a), 0.5 * math.cos(a)
        rings.append([bm.verts.new((r * math.cos(2 * math.pi * k / SEG), r * math.sin(2 * math.pi * k / SEG), z)) for k in range(SEG)])
    for k in range(SEG):
        j = (k + 1) % SEG
        bm.faces.new([bottom, rings[0][j], rings[0][k]])
        bm.faces.new([top, rings[-1][k], rings[-1][j]])
        for lo, hi in zip(rings, rings[1:]):
            bm.faces.new([lo[k], lo[j], hi[j], hi[k]])
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    opened = sum(1 for e in bm.edges if len(e.link_faces) != 2)
    mixed = sum(1 for e in bm.edges if len(e.link_faces) == 2 and not e.is_contiguous)
    me = bpy.data.meshes.new("t13_ball")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True  # なめらかな法線（角を見せない）
    ob = bpy.data.objects.new("t13_ball", me)
    bpy.context.scene.collection.objects.link(ob)
    return ob, {"open_edges": opened, "mixed_edges": mixed}


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = os.path.abspath(args[0] if args else "town13_ball_out")
    preview = len(args) > 1 and args[1] == "preview"
    os.makedirs(out, exist_ok=True)
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    ob, facts = make_ball()
    me = ob.data
    me.materials.append(bpy.data.materials.new("plain"))
    me.calc_loop_triangles()
    lo = [round(min(v.co[k] for v in me.vertices), 4) for k in range(3)]
    hi = [round(max(v.co[k] for v in me.vertices), 4) for k in range(3)]
    report = {"t13_ball": {"set": None, "triangles": len(me.loop_triangles), "min_studs": lo, "max_studs": hi,
                           "bounds_studs": [round(hi[k] - lo[k], 4) for k in range(3)], "pivot": "玉のまん中（0, 0, 0）", "smooth": True, **facts}}
    print("TRI", report)
    for o in bpy.context.scene.objects:
        o.select_set(o is ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.fbx(filepath=os.path.join(out, "t13_ball.fbx"), use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_tspace=False, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
    json.dump(report, open(os.path.join(out, "town13_ball_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    if not preview:
        return
    # 近くで見た絵: 左 = Roblox の Ball に近い細かい玉（くらべる用・32 × 16）、右 = t13_ball。人の頭の色と、ちょうちんの色
    scene = bpy.context.scene

    def mat(col, emit=0.0):
        m = bpy.data.materials.new("m")
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in col) + (1,)
        b.inputs["Roughness"].default_value = 0.5
        if emit:
            b.inputs["Emission Color"].default_value = tuple((v / 255) ** 2.2 for v in col) + (1,)
            b.inputs["Emission Strength"].default_value = emit
        return m

    skin, red = mat((232, 190, 150)), mat((206, 62, 50), 1.5)
    ob.location = (0.75, 0, 0)
    me.materials[0] = skin
    o2 = ob.copy()
    o2.data = ob.data.copy()
    o2.data.materials[0] = red
    o2.location = (0.75, 0, -1.3)
    scene.collection.objects.link(o2)
    for z, m in ((0, skin), (-1.3, red)):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=0.5, location=(-0.75, 0, z))
        s = bpy.context.active_object
        bpy.ops.object.shade_smooth()
        s.data.materials.append(m)
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.62, 0.74, 0.9, 1)
    sun = bpy.data.lights.new("S", "SUN")
    sun.energy = 3.5
    so = bpy.data.objects.new("S", sun)
    so.rotation_euler = (math.radians(50), 0, math.radians(-30))
    scene.collection.objects.link(so)
    cam = bpy.data.cameras.new("C")
    co = bpy.data.objects.new("C", cam)
    co.location = (0, -6, -0.65)
    co.rotation_euler = (math.radians(90), 0, 0)
    cam.angle = math.radians(30)
    scene.collection.objects.link(co)
    scene.camera = co
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"
    scene.render.resolution_x, scene.render.resolution_y = 1000, 800
    scene.render.filepath = os.path.join(out, "t13_ball_close.png")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
