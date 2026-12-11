"""TOWN-ROBOT-001: モールの広場に立つオリジナルのロボ「ナカマル」の見た目の部品を Blender で作る。
Ryota 2026-12-09「…ガンダムも配置してください。1発攻撃したら動いてプレイヤーと対戦できるようにして」
「すべてのランドマークは本物のようにクオリティの高いものを Blender で再現して取り込むようにして」。
実在のロボット作品の形・名前・色はまねない（権利と Roblox の規約）。オリジナルのデザイン:
  オレンジと濃い灰色の体・クリーム色の板・丸いヘルメットに横 1 本のミント色の目・耳のまる・頭の上に短いアンテナ 1 本（角やひれはない）・
  胸の板と丸いランプ・背中の箱と 2 本のつつ・大きな前うでとうでのガード・大きなすね。

体は人の大きさ（足のうらが 0・高さ 約 5.05）で作り、ゲームでは TownRobotService が R15 の関節の箱に付けてから Model:ScaleTo（Config.TOWN_ROBOT.SCALE）で大きくする。
部品の名前 = 「<R15 の部品の名前>__<色>」（色 = orange / charcoal / steel / cream / eye / amber）。同じ部品・同じ色の形は 1 つのメッシュにまとめる。
画像は使わない（色は Roblox の MeshPart.Color と材質。新しい画像のアップロードなし）。

使い方（保存しない・アップロードしない）:
    python3 assets/blender/town13_robot_kit.py -- <出力フォルダ>        （クラウドの pip の bpy 5.3.0）
    ROBOT_PREVIEW=1 なら、確かめる絵も書く（Cycles・CPU・docs/proposals/town13_robot/）。
出力: t13r_robot.fbx（部品と目印 Origin_Marker_TownRobot = 足もと）・t13r_kit.json（三角形・SHA-256・部品の一覧）
座標: ロボの体の座標（Roblox の向き: X = ロボの左が -X・Y = 上・Z = うしろが +Z、前は -Z）を、Blender の (X, -Z, Y) に置く
  （取りこむと Roblox の (x, z, -y) にもどる。assets/studio/build_town13.luau と同じ向きの決まり）。
"""
import hashlib
import json
import math
import os
import sys

import bpy  # noqa: I001（pip の bpy は、bmesh より先に読む）
import bmesh
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", ".."))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(ARGS[0]) if ARGS else os.path.join(REPO, "assets", "meshes", "town13")
os.makedirs(OUT, exist_ok=True)

for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob)
scene = bpy.context.scene

R15 = ["Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
       "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]
COLORS = {"orange": (240, 130, 40), "charcoal": (58, 62, 70), "steel": (150, 156, 164), "cream": (238, 234, 222), "eye": (110, 230, 205),
          "amber": (255, 200, 90)}

groups = {}  # (部品, 色) → bmesh


def bm_of(owner, color):
    assert owner in R15 and color in COLORS, (owner, color)
    key = (owner, color)
    if key not in groups:
        groups[key] = bmesh.new()
    return groups[key]


def to_bl(p):
    """ロボの体の座標（Roblox の向き）→ Blender"""
    return Vector((p[0], -p[2], p[1]))


def add(owner, color, make, center, rot=None):
    """make(bm) で原点に作った形を、rot（ロボの体の座標での回し方・Matrix 3x3）で回して center に置き、その部品の bmesh に足す"""
    tmp = bmesh.new()
    make(tmp)
    m = Matrix.Identity(4)
    if rot is not None:
        m = rot.to_4x4()
    # ロボの体の座標で作った形を Blender の向きへ（(x, y, z) → (x, -z, y)）
    conv = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    c = to_bl(center)
    bmesh.ops.transform(tmp, matrix=Matrix.Translation(c) @ conv @ m, verts=tmp.verts)
    me = bpy.data.meshes.new("tmp")
    tmp.to_mesh(me)
    tmp.free()
    bm_of(owner, color).from_mesh(me)
    bpy.data.meshes.remove(me)


def rbox(size, bevel=0.06, seg=2):
    """角を丸めた箱（ロボの体の座標の大きさ x, y = 上下, z）"""
    def make(bm):
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
        b = min(bevel, min(size) * 0.45)
        if b > 0:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=b, segments=seg, profile=0.5, affect="EDGES", clamp_overlap=True)
    return make


def cyl(r, length, axis="y", seg=16, r2=None):
    """円柱（axis = ロボの体の座標の向き）。r2 があれば先が細いつつ"""
    def make(bm):
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=length)
        # create_cone は z の向き。体の座標の y（上下）・x・z へ回す
        if axis == "y":
            bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(-90), 3, "X"), verts=bm.verts)
        elif axis == "x":
            bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, "Y"), verts=bm.verts)
    return make


def ball(rx, ry=None, rz=None, seg=18, rings=10):
    def make(bm):
        bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
        bmesh.ops.scale(bm, vec=Vector((rx, ry or rx, rz or rx)), verts=bm.verts)
    return make


# ---- 頭（丸いヘルメット・顔の板・横 1 本の目・耳・アンテナ 1 本・首）----
add("Head", "orange", ball(0.56, 0.5, 0.57), (0, 4.2, 0.03))
add("Head", "charcoal", rbox((0.8, 0.44, 0.22), 0.08), (0, 4.02, -0.42))
add("Head", "eye", rbox((0.68, 0.13, 0.08), 0.03), (0, 4.08, -0.54))
for s in (-1, 1):
    add("Head", "cream", cyl(0.2, 0.16, "x"), (s * 0.57, 4.1, 0.0))
    add("Head", "steel", cyl(0.1, 0.06, "x", seg=12), (s * 0.67, 4.1, 0.0))
add("Head", "steel", cyl(0.032, 0.42, "y", seg=8), (0.24, 4.84, 0.06))
add("Head", "amber", ball(0.08, seg=12, rings=6), (0.24, 5.07, 0.06))
add("Head", "charcoal", cyl(0.23, 0.3, "y"), (0, 3.7, 0))
add("Head", "cream", rbox((0.5, 0.08, 0.06), 0.02), (0, 4.36, -0.5))  # 目の上のひさし

# ---- 上の体（胸・胸の板・丸いランプ・すき間・えり・背中の箱とつつ）----
add("UpperTorso", "orange", rbox((2.0, 1.12, 1.15), 0.16, 3), (0, 3.07, 0))
add("UpperTorso", "cream", rbox((1.5, 0.56, 0.16), 0.06), (0, 3.26, -0.6))
add("UpperTorso", "eye", cyl(0.2, 0.08, "z"), (0, 3.24, -0.7))
add("UpperTorso", "steel", cyl(0.26, 0.05, "z"), (0, 3.24, -0.67))
for k in range(3):
    add("UpperTorso", "charcoal", rbox((0.9, 0.06, 0.08), 0.02), (0, 2.82 - k * 0.1, -0.58))
add("UpperTorso", "charcoal", rbox((1.05, 0.16, 0.85), 0.05), (0, 3.64, 0))
add("UpperTorso", "charcoal", rbox((1.3, 0.95, 0.46), 0.1), (0, 3.12, 0.76))
for s in (-1, 1):
    add("UpperTorso", "steel", cyl(0.13, 0.5, "y", r2=0.1), (s * 0.38, 2.72, 0.86))
    add("UpperTorso", "cream", rbox((0.16, 0.5, 0.5), 0.04), (s * 0.98, 3.05, 0.0))  # わきの板

# ---- こし（こしの箱・オレンジの帯・前のかざり）----
add("LowerTorso", "charcoal", rbox((1.4, 0.56, 0.9), 0.1), (0, 2.25, 0))
add("LowerTorso", "orange", rbox((1.52, 0.14, 0.98), 0.05), (0, 2.46, 0))
add("LowerTorso", "cream", rbox((0.42, 0.26, 0.1), 0.04), (0, 2.27, -0.47))

# ---- うで（左 = -X。右は同じ形を反対に）----
for side, s in (("Left", -1), ("Right", 1)):
    x = s * 1.3
    add(side + "UpperArm", "orange", ball(0.46, 0.42, 0.46), (s * 1.33, 3.38, 0))
    add(side + "UpperArm", "charcoal", cyl(0.22, 0.6, "y"), (x, 2.98, 0))
    add(side + "LowerArm", "steel", cyl(0.2, 0.5, "x"), (x, 2.68, 0))
    add(side + "LowerArm", "orange", rbox((0.62, 0.72, 0.64), 0.12), (x, 2.3, 0))
    add(side + "LowerArm", "cream", rbox((0.12, 0.6, 0.52), 0.04), (s * 1.64, 2.32, 0))
    add(side + "Hand", "charcoal", rbox((0.56, 0.5, 0.58), 0.12), (x, 1.72, 0))
    add(side + "Hand", "steel", rbox((0.58, 0.14, 0.2), 0.04), (x, 1.84, -0.24))
    # 足
    lx = s * 0.45
    add(side + "UpperLeg", "steel", ball(0.3, seg=14, rings=8), (lx, 1.95, 0))
    add(side + "UpperLeg", "charcoal", cyl(0.27, 0.78, "y"), (lx, 1.55, 0))
    add(side + "LowerLeg", "orange", rbox((0.78, 0.84, 0.86), 0.14), (lx, 0.74, 0.02))
    add(side + "LowerLeg", "cream", rbox((0.5, 0.36, 0.14), 0.05), (lx, 1.02, -0.44))
    add(side + "LowerLeg", "charcoal", rbox((0.1, 0.4, 0.4), 0.03), (lx + s * 0.4, 0.72, 0.05))
    add(side + "Foot", "charcoal", rbox((0.84, 0.3, 1.2), 0.08), (lx, 0.15, -0.12))
    add(side + "Foot", "orange", rbox((0.86, 0.2, 0.34), 0.06), (lx, 0.12, -0.62))

# =============================== MALL-ROBOT-REAL-001: 本物の巨大ロボの像らしい細かい部品 ===============================
# Ryota 2026-12-11「ららぽーと福岡およびガンダムを本物と同じものにして」→ 実在の作品の形・色・名前はまねない（権利）ので、
# 「実物大の像らしい作りこみ」だけを足す: 板の合わせ目（すじ）・ボルト・関節のつつ・肩のよろい・こしのよろい・ひざの板・
# 背中とふくらはぎのノズル・くるぶしの関節・足のかかと。角（V 字のアンテナ）・顔の 2 つ目・胸の黄色い口などの、よく知られた形は入れない。
def seam(owner, center, size):
    """板の合わせ目（すじ）: 少しだけ出した細い濃い灰色の板"""
    add(owner, "charcoal", rbox(size, 0.0), center)


def bolt(owner, center, axis="z"):
    add(owner, "steel", cyl(0.045, 0.05, axis, seg=6), center)


# 頭: 目のまわりのわく・ほおの吸気口・うしろの板・耳のまるのライト
add("Head", "steel", rbox((0.78, 0.2, 0.05), 0.02, 1), (0, 4.08, -0.5))
for s in (-1, 1):
    for k in range(3):
        add("Head", "charcoal", rbox((0.05, 0.05, 0.16), 0.0), (s * 0.3, 3.9 - k * 0.07, -0.47))
    add("Head", "amber", cyl(0.05, 0.04, "x", seg=10), (s * 0.71, 4.1, 0.0))
add("Head", "charcoal", rbox((0.5, 0.32, 0.1), 0.04), (0, 4.2, 0.55))
seam("Head", (0, 4.6, 0.0), (0.06, 0.04, 1.0))

# 胸: 合わせ目・ボルト・わきの吸気口（たての板）・えりのわく・背中のノズル（中が光る）と取っ手
for s in (-1, 1):
    seam("UpperTorso", (s * 0.78, 3.08, -0.58), (0.04, 0.9, 0.04))
    for yy in (3.5, 2.7):
        bolt("UpperTorso", (s * 0.88, yy, -0.58))
    for k in range(4):
        add("UpperTorso", "steel", rbox((0.06, 0.3, 0.04), 0.0), (s * 1.07, 3.2 - k * 0.1, -0.1 + k * 0.0))
    add("UpperTorso", "charcoal", cyl(0.18, 0.12, "y"), (s * 0.38, 2.42, 0.86))
    add("UpperTorso", "amber", cyl(0.1, 0.03, "y", seg=12), (s * 0.38, 2.36, 0.86))
    add("UpperTorso", "steel", rbox((0.06, 0.5, 0.06), 0.0), (s * 0.55, 3.25, 1.02))
seam("UpperTorso", (0, 3.55, -0.59), (1.6, 0.04, 0.04))
add("UpperTorso", "steel", rbox((1.1, 0.06, 0.9), 0.02, 1), (0, 3.73, 0))
add("UpperTorso", "steel", rbox((0.7, 0.06, 0.06), 0.0), (0, 3.6, 1.0))

# こし: わきのよろい（オレンジとクリーム色の線）・うしろのよろい・前のボルト
for s in (-1, 1):
    add("LowerTorso", "orange", rbox((0.16, 0.6, 0.72), 0.05), (s * 0.8, 2.08, 0))
    add("LowerTorso", "cream", rbox((0.17, 0.1, 0.6), 0.02), (s * 0.8, 2.2, 0))
    bolt("LowerTorso", (s * 0.12, 2.27, -0.53))
add("LowerTorso", "orange", rbox((0.9, 0.5, 0.14), 0.05), (0, 2.08, 0.48))

for side, s in (("Left", -1), ("Right", 1)):
    x = s * 1.3
    # 肩のよろい（上と前の板）・ふちの線・小さなライト
    add(side + "UpperArm", "orange", rbox((0.82, 0.18, 0.86), 0.07), (s * 1.36, 3.86, 0))
    add(side + "UpperArm", "cream", rbox((0.84, 0.06, 0.3), 0.02), (s * 1.36, 3.96, -0.1))
    add(side + "UpperArm", "charcoal", rbox((0.12, 0.5, 0.88), 0.04), (s * 1.78, 3.5, 0))
    add(side + "UpperArm", "amber", cyl(0.06, 0.04, "x", seg=10), (s * 1.85, 3.55, -0.2))
    # ひじの関節のつつ・前うでの合わせ目と吸気口・こぶしのでっぱり
    add(side + "LowerArm", "charcoal", cyl(0.24, 0.32, "x"), (x, 2.68, 0))
    seam(side + "LowerArm", (x, 2.3, -0.33), (0.5, 0.04, 0.04))
    for k in range(3):
        add(side + "LowerArm", "charcoal", rbox((0.4, 0.05, 0.04), 0.0), (x, 2.15 - k * 0.08, 0.33))
    for k in range(4):
        add(side + "Hand", "steel", rbox((0.12, 0.12, 0.1), 0.02, 1), (x - 0.19 + k * 0.127, 1.62, -0.3))
    # 足: もものよろい・ひざの関節・ふくらはぎのノズル・すねの合わせ目・くるぶし・かかと
    lx = s * 0.45
    add(side + "UpperLeg", "orange", rbox((0.5, 0.5, 0.12), 0.04), (lx, 1.5, -0.3))
    add(side + "LowerLeg", "charcoal", cyl(0.2, 0.62, "x"), (lx, 1.22, 0.02))
    add(side + "LowerLeg", "steel", cyl(0.12, 0.2, "z", r2=0.16), (lx, 0.62, 0.52))
    add(side + "LowerLeg", "amber", cyl(0.07, 0.02, "z", seg=10), (lx, 0.62, 0.63))
    seam(side + "LowerLeg", (lx, 0.6, -0.44), (0.6, 0.04, 0.04))
    for yy in (0.82, 0.42):
        bolt(side + "LowerLeg", (lx + s * 0.3, yy, -0.44))
    add(side + "Foot", "steel", ball(0.2, seg=12, rings=6), (lx, 0.32, 0.0))
    add(side + "Foot", "orange", rbox((0.7, 0.22, 0.3), 0.05), (lx, 0.16, 0.42))
    seam(side + "Foot", (lx, 0.31, -0.3), (0.7, 0.03, 0.04))

# =============================== まとめて書き出す ===============================
missing = [p for p in R15 if not any(k[0] == p for k in groups)]
assert not missing, "形のない部品: %s" % missing
plain = bpy.data.materials.new("RobotPlain")  # 画像なし（色は Roblox で付ける）
coll = bpy.data.collections.new("TownRobot")
scene.collection.children.link(coll)
objs = []
for (owner, color), bm in sorted(groups.items()):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    me = bpy.data.meshes.new("%s__%s" % (owner, color))
    bm.to_mesh(me)
    bm.free()
    for e in me.edges:
        pass
    me.materials.append(plain)
    ob = bpy.data.objects.new("%s__%s" % (owner, color), me)
    coll.objects.link(ob)
    me.calc_loop_triangles()
    objs.append((ob, len(me.loop_triangles)))
mk = bpy.data.meshes.new("Origin_Marker_TownRobot")
q = 0.05
mk.from_pydata([(x, y, z) for z in (-q, q) for y in (-q, q) for x in (-q, q)], [],
               [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
mk.materials.append(plain)
coll.objects.link(bpy.data.objects.new("Origin_Marker_TownRobot", mk))
TOTAL = sum(t for (_, t) in objs)
print("PARTS", len(objs), "TOTAL", TOTAL)
assert TOTAL <= 10000, TOTAL
zs = [v.co.z for (ob, _) in objs for v in ob.data.vertices]
print("HEIGHT", round(min(zs), 3), round(max(zs), 3))
assert abs(min(zs)) < 0.01, "足のうらが 0 でない"

path = os.path.join(OUT, "t13r_robot.fbx")
bpy.ops.object.select_all(action="DESELECT")
for o in coll.objects:
    o.select_set(True)
bpy.context.view_layer.objects.active = coll.objects[0]
bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                         global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                         use_mesh_modifiers=False, use_tspace=False, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
data = open(path, "rb").read()
for bad in (b"/home/", b"/tmp/", b"/root", b"C:\\Users", b"/Users/", b".png"):
    assert bad not in data, "FBX に PC の場所が入った: %r" % bad
report = {"_comment": "TOWN-ROBOT-001 ロボ「ナカマル」の見た目の部品（town13_robot_kit.py が書く）。人の大きさ・足もと = Origin_Marker_TownRobot。"
                      "部品の名前 = <R15 の部品>__<色>。TownRobotService が R15 の箱に付けて ScaleTo する。画像なし",
          "file": "t13r_robot.fbx", "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest(), "tris": TOTAL,
          "parts": {ob.name: t for (ob, t) in objs}, "height": round(max(zs), 3)}
with open(os.path.join(OUT, "t13r_kit.json"), "w", encoding="utf-8", newline="\n") as fh:
    json.dump(report, fh, ensure_ascii=False, indent=1)
print("ROBOT", TOTAL, "tris", report["sha256"][:12])

if os.environ.get("ROBOT_PREVIEW") != "1":
    sys.exit(0)
# ---- 確かめる絵（色をつけて、前・ななめ・うしろ。子ども 5 studs と並べる）----
out = os.environ.get("ROBOT_PREVIEW_DIR", os.path.join(REPO, "docs", "proposals", "town13_robot"))
os.makedirs(out, exist_ok=True)
mats = {}
for name, rgb in COLORS.items():
    mt = bpy.data.materials.new("c_" + name)
    mt.use_nodes = True
    b = next(n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in rgb) + (1.0,)
    b.inputs["Roughness"].default_value = 0.45
    if name == "steel":
        b.inputs["Metallic"].default_value = 0.8
    if name == "eye":
        b.inputs["Emission Color"].default_value = b.inputs["Base Color"].default_value
        b.inputs["Emission Strength"].default_value = 3.0
    mats[name] = mt
for (ob, _) in objs:
    ob.data.materials[0] = mats[ob.name.split("__")[1]]
    ob.scale = (2, 2, 2)  # ゲームの大きさ（SCALE = 2）
coll.objects["Origin_Marker_TownRobot"].hide_render = True
gm = bpy.data.materials.new("ground")
gm.use_nodes = True
next(n for n in gm.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.5, 0.48, 0.44, 1)
g = bpy.data.meshes.new("g")
g.from_pydata([(-30, -30, 0), (30, -30, 0), (30, 30, 0), (-30, 30, 0)], [], [(0, 1, 2, 3)])
g.materials.append(gm)
scene.collection.objects.link(bpy.data.objects.new("g", g))
km = bpy.data.materials.new("kid")
km.use_nodes = True
next(n for n in km.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.7, 0.15, 0.12, 1)
k = bpy.data.meshes.new("k")
kb = bmesh.new()
bmesh.ops.create_cube(kb, size=1.0)
bmesh.ops.scale(kb, vec=Vector((2, 1, 5)), verts=kb.verts)
bmesh.ops.translate(kb, vec=Vector((4.5, 0, 2.5)), verts=kb.verts)
kb.to_mesh(k)
k.materials.append(km)
scene.collection.objects.link(bpy.data.objects.new("kid", k))
world = bpy.data.worlds.new("W")
scene.world = world
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (0.6, 0.72, 0.88, 1)
sun = bpy.data.lights.new("Sun", "SUN")
sun.energy = 3.5
so = bpy.data.objects.new("Sun", sun)
so.rotation_euler = (math.radians(50), 0, math.radians(30))
scene.collection.objects.link(so)
cam = bpy.data.cameras.new("C")
co = bpy.data.objects.new("C", cam)
scene.collection.objects.link(co)
scene.camera = co
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 24
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "AgX"
scene.render.image_settings.file_format = "JPEG"
scene.render.resolution_x, scene.render.resolution_y = 900, 1000
for name, loc in (("front", (0, 17, 6)), ("three_quarter", (11, 13, 7)), ("back", (-6, -16, 7))):
    co.location = loc
    co.rotation_euler = (Vector((0, 0, 5.2)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam.angle = math.radians(50)
    scene.render.filepath = os.path.join(out, "preview_robot_%s.jpg" % name)
    bpy.ops.render.render(write_still=True, scene=scene.name)
    print("saved", scene.render.filepath)
