"""TOWN-018 段階 A: 実物大の街の「窓の部品」1 種を作り、色・でこぼこ・つや・金属の画像（PBR）を焼き、FBX に書き出す。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/real_block_window.py -- <出力フォルダ> [size]
出力: window_a.fbx・window_a_color.png・_normal.png（接空間・OpenGL Y+）・_roughness.png・_metalness.png・preview_*.png・window_a.json（寸法と三角形）

決まり（docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md）:
- 1 stud = 0.28 m。部品の間口 2.6 m・高さ 3.4 m。タイル（目地の中心どうし）は 0.10 × 0.05 m で、縦横にまっすぐならべる。
  部品の大きさを割り切り、部品のはしが目地の上に来るので、となりと模様も色もつながる（半分ずらす並べ方だと、はしで 1 枚の色が変わる）
- 閉じた形（うらと横もある）・1 メッシュ 1 材質・UV 0〜1。基準点は、正面の下のまん中（街の側が -Y）
- 絵・写真・素材の取りこみなし（すべて Blender の計算もよう）。文字・ロゴなし
"""
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(ARGS[0])
SIZE = int(ARGS[1]) if len(ARGS) > 1 else 1024
os.makedirs(OUT, exist_ok=True)
STUD = 0.28
W, H, D = 2.6, 3.4, 0.40  # 間口・高さ・厚み（m）
WX, WZ0, WZ1 = 0.85, 0.85, 2.75  # 窓の半分の幅・下・上
R = 0.22  # くぼみの深さ
NAME = "window_a"

scene = bpy.data.scenes.new("WindowModule")
bpy.context.window.scene = scene


# ---- もとの材質（焼く前・計算もよう） ----
def base_mat(name, col, rough, metal=0.0, noise=0.0, scale=6.0, bump=0.0, dist=0.004):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    c = tuple((v / 255.0) ** 2.2 for v in col) + (1,)
    b.inputs["Base Color"].default_value = c
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    tc = nt.nodes.new("ShaderNodeTexCoord")
    if noise or bump:
        nz = nt.nodes.new("ShaderNodeTexNoise")
        nz.inputs["Scale"].default_value = scale
        nz.inputs["Detail"].default_value = 8
        nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
        if noise:
            rp = nt.nodes.new("ShaderNodeValToRGB")
            rp.color_ramp.elements[0].position, rp.color_ramp.elements[1].position = 0.3, 0.72
            rp.color_ramp.elements[0].color = tuple(v * (1 - noise) for v in c[:3]) + (1,)
            rp.color_ramp.elements[1].color = tuple(min(1, v * (1 + noise * 0.4)) for v in c[:3]) + (1,)
            nt.links.new(nz.outputs[0], rp.inputs[0])
            nt.links.new(rp.outputs[0], b.inputs["Base Color"])
        if bump:
            bp = nt.nodes.new("ShaderNodeBump")
            bp.inputs["Strength"].default_value = bump
            bp.inputs["Distance"].default_value = dist
            nt.links.new(nz.outputs[0], bp.inputs["Height"])
            nt.links.new(bp.outputs[0], b.inputs["Normal"])
    return m


def tile_mat():
    m = base_mat("tile", (190, 170, 142), 0.45)
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    uv = nt.nodes.new("ShaderNodeUVMap")
    uv.uv_map = "Metres"
    br = nt.nodes.new("ShaderNodeTexBrick")
    for k, c in (("Color1", (196, 178, 152)), ("Color2", (178, 158, 132)), ("Mortar", (146, 138, 126))):
        br.inputs[k].default_value = tuple((v / 255.0) ** 2.2 for v in c) + (1,)
    br.inputs["Scale"].default_value = 1.0
    br.inputs["Brick Width"].default_value = 0.10
    br.inputs["Row Height"].default_value = 0.05
    br.offset = 0.0
    br.squash = 1.0
    br.inputs["Mortar Size"].default_value = 0.0032
    br.inputs["Mortar Smooth"].default_value = 0.2
    nt.links.new(uv.outputs[0], br.inputs["Vector"])
    nt.links.new(br.outputs["Color"], b.inputs["Base Color"])
    rr = nt.nodes.new("ShaderNodeMapRange")  # 目地はつやなし・タイルは少しつや
    rr.inputs["To Min"].default_value, rr.inputs["To Max"].default_value = 0.42, 0.92
    nt.links.new(br.outputs["Fac"], rr.inputs["Value"])
    nt.links.new(rr.outputs[0], b.inputs["Roughness"])
    bp = nt.nodes.new("ShaderNodeBump")
    bp.invert = True
    bp.inputs["Strength"].default_value = 0.8
    bp.inputs["Distance"].default_value = 0.003
    nt.links.new(br.outputs["Fac"], bp.inputs["Height"])
    nt.links.new(bp.outputs[0], b.inputs["Normal"])
    return m


def glass_mat():
    """つやのある不透明な面。左右に寄せたレースのカーテンと、部屋の明るさの差を、色で焼く（半透明は使わない）"""
    m = base_mat("glass", (40, 52, 58), 0.07)
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")

    def math_node(op, a, b_=None, clamp=False):
        n = nt.nodes.new("ShaderNodeMath")
        n.operation, n.use_clamp = op, clamp
        for k, v in enumerate((a, b_)):
            if v is None:
                continue
            if isinstance(v, (int, float)):
                n.inputs[k].default_value = v
            else:
                nt.links.new(v, n.inputs[k])
        return n.outputs[0]

    def mix(fac, a, c):
        n = nt.nodes.new("ShaderNodeMix")
        n.data_type = "RGBA"
        nt.links.new(fac, n.inputs[0])
        for k, v in ((6, a), (7, c)):
            if isinstance(v, tuple):
                n.inputs[k].default_value = tuple((q / 255.0) ** 2.2 for q in v) + (1,)
            else:
                nt.links.new(v, n.inputs[k])
        return n.outputs[2]

    tc = nt.nodes.new("ShaderNodeTexCoord")
    sp = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sp.inputs[0])
    x, z = sp.outputs["X"], sp.outputs["Z"]
    up = math_node("DIVIDE", math_node("SUBTRACT", z, WZ0), WZ1 - WZ0, True)
    room = mix(up, (66, 70, 70), (24, 32, 38))
    # カーテンのひだ（細い波 2 つ）と、左右で少しちがう幅
    fold = math_node("MULTIPLY_ADD", math_node("SINE", math_node("MULTIPLY", x, 118.0)), 0.5)
    nt.nodes[-1].inputs[2].default_value = 0.5
    cloth = mix(fold, (150, 148, 140), (206, 203, 194))
    left = math_node("LESS_THAN", x, -0.42)
    right = math_node("GREATER_THAN", x, 0.56)
    cover = math_node("MULTIPLY", math_node("ADD", left, right, True), 0.80)
    nt.links.new(mix(cover, room, cloth), b.inputs["Base Color"])
    return m


MATS = {
    "tile": tile_mat(),
    "concrete": base_mat("concrete", (164, 160, 152), 0.88, noise=0.2, scale=5, bump=0.5),
    "alu": base_mat("alu", (92, 92, 94), 0.38, 0.85, noise=0.06, scale=20),
    "glass": glass_mat(),
    "seal": base_mat("seal", (26, 26, 27), 0.8),
}
ORDER = list(MATS)

# ---- 形（閉じた形 1 つ） ----
bm = bmesh.new()
metres = bm.loops.layers.uv.new("Metres")
bake_uv = bm.loops.layers.uv.new("Bake")


def face(pts, mat):
    f = bm.faces.new([bm.verts.new(p) for p in pts])
    f.material_index = ORDER.index(mat)
    n = f.normal
    f.normal_update()
    n = f.normal
    for lp in f.loops:
        c = lp.vert.co
        # 正面の模様は x を +W/2 して、部品の左のはしを 0 にする（となりとつながる）
        lp[metres].uv = (c.x + W / 2, c.z) if abs(n.y) > 0.5 else ((c.y + W / 2, c.z) if abs(n.x) > 0.5 else (c.x + W / 2, c.y))
    return f


def box(x0, x1, y0, y1, z0, z1, mat):
    """閉じた箱（本体とは別のつながっていない閉じた形）"""
    p = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    for q in ((0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7), (3, 2, 1, 0)):
        face([p[i] for i in q], mat)


X = W / 2
# 正面の壁（窓のまわりの 4 枚。T 字のつなぎ目ができないように、角で分ける）
xs, zs = (-X, -WX, WX, X), (0.0, WZ0, WZ1, H)
for i in range(3):
    for j in range(3):
        if i == 1 and j == 1:
            continue
        face([(xs[i], 0, zs[j]), (xs[i + 1], 0, zs[j]), (xs[i + 1], 0, zs[j + 1]), (xs[i], 0, zs[j + 1])], "tile")
# くぼみの内がわ
face([(-WX, 0, WZ0), (-WX, R, WZ0), (WX, R, WZ0), (WX, 0, WZ0)], "concrete")
face([(-WX, 0, WZ1), (WX, 0, WZ1), (WX, R, WZ1), (-WX, R, WZ1)], "tile")
face([(-WX, 0, WZ0), (-WX, 0, WZ1), (-WX, R, WZ1), (-WX, R, WZ0)], "tile")
face([(WX, 0, WZ0), (WX, R, WZ0), (WX, R, WZ1), (WX, 0, WZ1)], "tile")
face([(-WX, R, WZ0), (-WX, R, WZ1), (WX, R, WZ1), (WX, R, WZ0)], "glass")
# 横・上・下・うら（正面と同じ点で分けて、すき間の無い閉じた形にする）
for s in (-X, X):
    for j in range(3):
        face([(s, 0, zs[j]), (s, D, zs[j]), (s, D, zs[j + 1]), (s, 0, zs[j + 1])], "concrete")
for z in (0.0, H):
    for i in range(3):
        face([(xs[i], 0, z), (xs[i + 1], 0, z), (xs[i + 1], D, z), (xs[i], D, z)], "concrete")
for i in range(3):
    for j in range(3):
        face([(xs[i], D, zs[j]), (xs[i + 1], D, zs[j]), (xs[i + 1], D, zs[j + 1]), (xs[i], D, zs[j + 1])], "concrete")
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
open_edges_body = sum(1 for e in bm.edges if len(e.link_faces) != 2)

# アルミのわく（2 枚の引き違い窓・手前と奥に少しずらす）・窓の下の台・水切り
T = 0.05
fy0, fy1 = R - 0.09, R + 0.01
box(-WX, WX, fy0, fy1, WZ0, WZ0 + T, "alu")
box(-WX, WX, fy0, fy1, WZ1 - T, WZ1, "alu")
box(-WX, -WX + T, fy0, fy1, WZ0 + T, WZ1 - T, "alu")
box(WX - T, WX, fy0, fy1, WZ0 + T, WZ1 - T, "alu")
box(-0.03, 0.04, R - 0.075, R + 0.01, WZ0 + T, WZ1 - T, "alu")
box(-WX + T, -0.03, R - 0.05, R + 0.005, WZ0 + T, WZ0 + T + 0.045, "alu")
box(0.04, WX - T, R - 0.03, R + 0.005, WZ0 + T, WZ0 + T + 0.045, "alu")
box(-WX - 0.09, WX + 0.09, -0.07, 0.04, WZ0 - 0.10, WZ0 + 0.004, "concrete")  # くぼみの床より少し上まで（すき間から壁のタイルが見えないように）
box(-WX - 0.04, WX + 0.04, -0.04, 0.03, WZ1 + 0.01, WZ1 + 0.05, "alu")

me = bpy.data.meshes.new(NAME)
bm.to_mesh(me)
bm.free()
for k in ORDER:
    me.materials.append(MATS[k])
ob = bpy.data.objects.new(NAME, me)
scene.collection.objects.link(ob)
bpy.context.view_layer.objects.active = ob
ob.select_set(True)

# ---- 焼く UV（0〜1・重なりなし） ----
me.uv_layers.active = me.uv_layers["Bake"]
me.uv_layers["Bake"].active_render = True
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.006, correct_aspect=True, scale_to_bounds=False)
bpy.ops.object.mode_set(mode="OBJECT")


def shrink_hidden():
    """外から見えない面の島を 0.1 倍に縮める（正面に画素を回す）。つながった UV の島ごとに決める"""
    b2 = bmesh.new()
    b2.from_mesh(me)
    uvl = b2.loops.layers.uv["Bake"]
    hidden = {}
    for f in b2.faces:
        c = f.calc_center_median()
        back = f.normal.y > 0.9 and c.y > D - 1e-3
        edge = abs(abs(c.x) - W / 2) < 1e-3 and abs(f.normal.x) > 0.9
        cap = (c.z < 1e-3 or c.z > H - 1e-3) and abs(f.normal.z) > 0.9
        inner = f.normal.y > 0.9 and c.y > 0.02  # わくのうら（ガラスの側）
        hidden[f.index] = back or edge or cap or inner
    seen, shrunk = set(), 0
    b2.faces.ensure_lookup_table()
    for f0 in b2.faces:
        if f0.index in seen:
            continue
        isl, todo = [], [f0]
        seen.add(f0.index)
        while todo:
            f = todo.pop()
            isl.append(f)
            for lp in f.loops:
                for o in lp.edge.link_loops:
                    g = o.face
                    if g.index in seen:
                        continue
                    same = (lp[uvl].uv - o.link_loop_next[uvl].uv).length < 1e-5 and (lp.link_loop_next[uvl].uv - o[uvl].uv).length < 1e-5
                    if same:
                        seen.add(g.index)
                        todo.append(g)
        if all(hidden[f.index] for f in isl):
            pts = [lp[uvl] for f in isl for lp in f.loops]
            cen = sum((q.uv for q in pts), Vector((0, 0))) / len(pts)
            for q in pts:
                q.uv = cen + (q.uv - cen) * 0.1
            shrunk += 1
    b2.to_mesh(me)
    b2.free()
    return shrunk


print("shrunk islands", shrink_hidden())
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.select_all(action="SELECT") if bpy.ops.uv.select_all.poll() else None
bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=0.01)
bpy.ops.object.mode_set(mode="OBJECT")
front = [p for p in me.polygons if p.normal.y < -0.9 and abs(p.center.y) < 1e-4]
ul = me.uv_layers["Bake"].data
fa = max(abs((ul[p.loop_indices[0]].uv - ul[p.loop_indices[1]].uv).length) / (me.vertices[p.vertices[0]].co - me.vertices[p.vertices[1]].co).length for p in front)
px_per_m = round(fa * SIZE)
uvs = [tuple(d.uv) for d in me.uv_layers["Bake"].data]
uv_ok = all(-1e-4 <= u <= 1.0001 and -1e-4 <= v <= 1.0001 for u, v in uvs)

# ---- 焼く ----
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 16
bk = scene.render.bake
bk.margin = 4  # 島のすき間（下の 0.01 = 約 10 px）の半分より小さく（となりの島の色がにじまないように）
bk.use_pass_direct = bk.use_pass_indirect = False
bk.use_pass_color = True


def target(kind, srgb):
    img = bpy.data.images.new("%s_%s" % (NAME, kind), SIZE, SIZE, alpha=False)
    img.colorspace_settings.name = "sRGB" if srgb else "Non-Color"
    for mt in MATS.values():
        nt = mt.node_tree
        nd = nt.nodes.get("BakeTarget") or nt.nodes.new("ShaderNodeTexImage")
        nd.name = "BakeTarget"
        nd.image = img
        for n in nt.nodes:
            n.select = False
        nd.select = True
        nt.nodes.active = nd
    return img


def save(img):
    img.filepath_raw = os.path.join(OUT, img.name + ".png")
    img.file_format = "PNG"
    img.save()


def emit_bake(kind, socket):
    """Principled の入力（Base Color・Metallic）を光として焼く（金属の色も正しく焼ける）"""
    img = target(kind, socket == "Base Color")
    undo = []
    for mt in MATS.values():
        nt = mt.node_tree
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        em = nt.nodes.new("ShaderNodeEmission")
        inp = b.inputs[socket]
        if inp.is_linked:
            nt.links.new(inp.links[0].from_socket, em.inputs["Color"])
        else:
            v = inp.default_value
            em.inputs["Color"].default_value = tuple(v) if hasattr(v, "__len__") else (v, v, v, 1)
        nt.links.new(em.outputs[0], out.inputs["Surface"])
        undo.append((nt, out, b, em))
    bpy.ops.object.bake(type="EMIT")
    for nt, out, b, em in undo:
        nt.links.new(b.outputs[0], out.inputs["Surface"])
        nt.nodes.remove(em)
    return img


color = emit_bake("color", "Base Color")
metal = emit_bake("metalness", "Metallic")
rough = target("roughness", False)
bpy.ops.object.bake(type="ROUGHNESS")
normal = target("normal", False)
bk.normal_space = "TANGENT"
bk.normal_r, bk.normal_g, bk.normal_b = "POS_X", "POS_Y", "POS_Z"  # OpenGL（Y+）
bpy.ops.object.bake(type="NORMAL")
ao = target("ao", False)
scene.cycles.samples = 64
bpy.ops.object.bake(type="AO")
# くぼみや台の下の陰（AO）を、色に弱くかける
import numpy as np
n = SIZE * SIZE * 4
ca, aa = np.empty(n, dtype=np.float32), np.empty(n, dtype=np.float32)
color.pixels.foreach_get(ca)
ao.pixels.foreach_get(aa)
ca = ca.reshape(-1, 4)
aa = aa.reshape(-1, 4)
ca[:, :3] *= (0.45 + 0.55 * aa[:, :1])
color.pixels.foreach_set(ca.reshape(-1))
color.update()
for im in (color, normal, rough, metal):
    save(im)

# ---- 焼いた画像だけの材質（Roblox の SurfaceAppearance と同じ組み合わせ）に入れかえる ----
pbr = bpy.data.materials.new(NAME)
pbr.use_nodes = True
nt = pbr.node_tree
b = next(x for x in nt.nodes if x.type == "BSDF_PRINCIPLED")


def tex(img):
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = img
    return t


nt.links.new(tex(color).outputs["Color"], b.inputs["Base Color"])
nt.links.new(tex(rough).outputs["Color"], b.inputs["Roughness"])
nt.links.new(tex(metal).outputs["Color"], b.inputs["Metallic"])
nm = nt.nodes.new("ShaderNodeNormalMap")
nm.uv_map = "Bake"
nt.links.new(tex(normal).outputs["Color"], nm.inputs["Color"])
nt.links.new(nm.outputs[0], b.inputs["Normal"])
me.materials.clear()
me.materials.append(pbr)
me.polygons.foreach_set("material_index", [0] * len(me.polygons))
me.uv_layers.remove(me.uv_layers["Metres"])  # 書き出すのは焼いた UV だけ
me.update()
me.calc_loop_triangles()
tris = len(me.loop_triangles)

# ---- FBX（studs の大きさで。名前の入らない場所に書き出す） ----
ob.scale = (1 / STUD,) * 3
bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
dims = [round(v, 3) for v in ob.dimensions]
bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, NAME + ".fbx"), use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                         global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                         use_tspace=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
ob.scale = (STUD,) * 3
bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
json.dump({"name": NAME, "metres": [W, D, H], "bounds_studs": dims, "module_studs": [round(W / STUD, 3), round(H / STUD, 3)], "triangles": tris,
           "open_edges_body": open_edges_body, "uv_in_0_1": uv_ok, "front_px_per_metre": px_per_m, "texture_px": SIZE, "maps": ["color", "normal", "roughness", "metalness"]},
          open(os.path.join(OUT, NAME + ".json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("MODULE", tris, dims, "open", open_edges_body, "uv", uv_ok, "px/m", px_per_m)

# ---- 確かめる絵（同じメッシュを 4 × 3 ならべる。大きさの目安に、5 studs = 1.4 m の子） ----
for ix in range(4):
    for iz in range(3):
        if ix == 0 and iz == 0:
            continue
        c = bpy.data.objects.new("copy", me)
        c.location = (ix * W, 0, iz * H)
        scene.collection.objects.link(c)


def plain(name, col, rough=0.8):
    return base_mat(name, col, rough)


def cube(x0, x1, y0, y1, z0, z1, m):
    bme = bpy.data.meshes.new("p")
    v = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    bme.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    bme.materials.append(m)
    o = bpy.data.objects.new("p", bme)
    scene.collection.objects.link(o)


ground = plain("ground", (120, 116, 110))
cube(-12, 20, -14, 0, -0.1, 0, ground)
skin, shirt, pants, hair = plain("skin", (234, 190, 150)), plain("shirt", (214, 64, 56)), plain("pants", (38, 52, 92)), plain("hair", (40, 30, 26))
kx, ky = 2.4, -1.3
for (a, bb, c, d, m) in ((-1, 1, 2, 4, shirt), (-1, -0.04, 0, 2, pants), (0.04, 1, 0, 2, pants), (-2, -1.04, 2, 4, skin), (1.04, 2, 2, 4, skin), (-0.6, 0.6, 4.02, 5.0, skin)):
    cube(kx + a * STUD, kx + bb * STUD, ky - 0.5 * STUD, ky + 0.5 * STUD, c * STUD, d * STUD, m)

world = bpy.data.worlds.new("W")
scene.world = world
world.use_nodes = True
wn = world.node_tree
bg = next(x for x in wn.nodes if x.type == "BACKGROUND")
tc, sp, mr, rp = wn.nodes.new("ShaderNodeTexCoord"), wn.nodes.new("ShaderNodeSeparateXYZ"), wn.nodes.new("ShaderNodeMapRange"), wn.nodes.new("ShaderNodeValToRGB")
mr.inputs["From Min"].default_value, mr.inputs["From Max"].default_value = -1, 1
rp.color_ramp.elements[0].position, rp.color_ramp.elements[0].color = 0.47, (0.30, 0.29, 0.27, 1)
rp.color_ramp.elements[1].position, rp.color_ramp.elements[1].color = 0.95, (0.16, 0.34, 0.66, 1)
el = rp.color_ramp.elements.new(0.52)
el.color = (0.82, 0.88, 0.94, 1)
wn.links.new(tc.outputs["Generated"], sp.inputs[0])
wn.links.new(sp.outputs["Z"], mr.inputs["Value"])
wn.links.new(mr.outputs["Result"], rp.inputs[0])
wn.links.new(rp.outputs[0], bg.inputs[0])
bg.inputs[1].default_value = 0.9
sun = bpy.data.lights.new("Sun", "SUN")
sun.energy, sun.angle, sun.color = 3.8, math.radians(0.8), (1.0, 0.94, 0.84)
so = bpy.data.objects.new("Sun", sun)
so.rotation_euler = (math.radians(48), 0, math.radians(-34))
scene.collection.objects.link(so)
cam = bpy.data.cameras.new("C")
co = bpy.data.objects.new("C", cam)
scene.collection.objects.link(co)
scene.camera = co
scene.cycles.samples = 48
scene.cycles.use_denoising = True
scene.render.resolution_x, scene.render.resolution_y = 1400, 900
scene.view_settings.view_transform = "AgX"
for fn, loc, look, fov in (("preview_wall.png", (9.2, -9.5, 1.5), (3.4, 0, 4.3), 58), ("preview_close.png", (1.9, -2.7, 1.9), (0.1, 0.1, 1.75), 48)):
    cam.angle = math.radians(fov)
    co.location = loc
    co.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, fn)
    bpy.ops.render.render(write_still=True, scene=scene.name)
    print("saved", fn)
