"""TOWN-018 段階 J: 1/13 の、ビルを飛び回る街に使う「1 棟 = 1 つの軽い部品」のビル 10 種類を作る。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/real_lite_kit.py -- <出力フォルダ> [size]
出力: lite_<種類>.fbx・lite_color/_normal/_roughness/_metalness.png・lite_kit.json（寸法と三角形）・preview_*.png
size = 0 なら、形だけを調べて終わる。

決まり（docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md の 20 章）:
- 絵のもとは、オーナーが見て上げた自作の部品（window_b・stone_a・balcony_a・office_a・shop_a・door_a）だけ。写真・文字・ロゴ・外の素材なし
- 窓 2 × 2 つ分（間口 5.2 m × 2 階分）を、平らな 1 枚の面にする（前は窓 1 つ = 1 枚。三角形をへらすため）。でこぼこは、部品から焼いた画像で見せる。
  ベランダ・ひさし・屋上のふち・屋上の機械だけを、本当の形にする
- 大きさは、書き出すときに 1/13 にする（1 stud = 0.28 m）。基準点 = 底のまん中・正面は -Y（Roblox では +Z）
- 屋上の面の高さ = 1 階 4.2 m + (階の数 - 1) × 3.4 m（StageJ.luau の当たりの箱と同じ）。種類は RealBlockSpec.STAGE_J.TYPES と同じにする
- 確かめる絵の並びは、ランドマークを入れる前のもの（計画の 20 章）
"""
import json
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(ARGS[0])
SIZE = int(ARGS[1]) if len(ARGS) > 1 else 1024
os.makedirs(OUT, exist_ok=True)
ASSETS = os.path.join(os.path.dirname(os.path.abspath(__file__)), os.pardir)
STUD, SCALE = 0.28, 1 / 13
W, H, GH = 2.6, 3.4, 4.2
DEPTH_BAYS = 10
K = SCALE / STUD  # m → 1/13 の studs

# 種類: 壁・間口（窓の数）・階の数（RealBlockSpec.STAGE_J.TYPES と同じ）
TYPES = {
    "a": ("brick", 8, 4), "b": ("stone", 9, 6), "c": ("balcony", 8, 8), "d": ("office", 9, 10), "e": ("stone", 14, 5),
    "f": ("brick", 9, 7), "g": ("office", 10, 14), "h": ("balcony", 12, 6), "i": ("office", 16, 8), "j": ("brick", 10, 4),
}
# 店の看板の色（字・ロゴなし。1 色と細い線だけ）と、種類ごとの割り当て
SIGNS = {"navy": (38, 56, 96), "brown": (104, 74, 52), "wine": (116, 40, 48), "gray": (66, 70, 74), "ochre": (176, 132, 60)}
SIGN_OF = {"a": "ochre", "b": "navy", "c": "brown", "d": "gray", "e": "wine", "f": "navy", "g": "gray", "h": "ochre", "i": "wine", "j": "brown"}
# もとの部品: FBX・画像の組・部品の外わくの下のはし（studs・読みこみのスクリプトと同じ）・高さ（m）・面の前から光を出す距離（m）
SOURCES = {
    "brick": ("window_b", "stage_b/window", (-4.643, -0.250, 0.0), H, 0.7),
    "stone": ("stone_a", "stage_c/block", (-4.643, -0.179, 0.0), H, 0.7),
    # ベランダは本当の形で作るので、手すりより奥（壁のすぐ前）から焼く
    "balcony": ("balcony_a", "stage_c/block", (-4.643, -4.179, -0.357), H, 0.02),
    "office": ("office_a", "stage_c/block", (-4.643, -0.214, 0.0), H, 0.7),
    "shop": ("shop_a", "stage_b/shop", (-4.643, -1.964, 0.0), GH, 0.7),
    "door": ("door_a", "stage_b/shop", (-4.643, -1.964, 0.0), GH, 0.7),
}

scene = bpy.data.scenes.new("RealLiteKit")
bpy.context.window.scene = scene

# ---- 1 枚の画像の中の置き場所（SIZE = 1024 のときの画素。左下が 0）。となりの色がまざらないよう、まわりを GUTTER だけのばす ----
# 壁の 1 枚 = 窓 2 × 2 つ・店の 1 枚 = 間口 2 つ × 1 階分。となりに続く絵（TILED）は、はしをのばさず、絵の反対のはしをつなげる
GUTTER = 24
CW, CH, CG = 208, 320, 220
CAP, SIGN_W = 98, 104
TILED = {"brick", "stone", "balcony", "office", "shop", "roof", "plaster"}
CELLS = {}
for k, name in enumerate(("brick", "stone", "balcony", "office")):
    CELLS[name] = (GUTTER + k * (CW + 2 * GUTTER), GUTTER, CW, CH)
row2 = CH + 3 * GUTTER
for k, name in enumerate(("shop", "door")):
    CELLS[name] = (GUTTER + k * (CW + 2 * GUTTER), row2, CW, CG)
CELLS["roof"] = (GUTTER + 2 * (CW + 2 * GUTTER), row2, CW, CW)
CELLS["plaster"] = (GUTTER + 3 * (CW + 2 * GUTTER), row2, CW, CG)
row3 = row2 + CG + 2 * GUTTER
for k, name in enumerate(("cap_brick", "cap_stone", "cap_balcony", "cap_office", "concrete", "metal", "unit")):
    CELLS[name] = (GUTTER + k * (CAP + 2 * GUTTER), row3, CAP, CAP)
row4 = row3 + CAP + 2 * GUTTER
CELLS["rail"] = (GUTTER, row4, CW, 80)
for k, name in enumerate(SIGNS):
    CELLS["sign_" + name] = (GUTTER + CW + 2 * GUTTER + k * (SIGN_W + 2 * GUTTER), row4, SIGN_W, 60)
for name, (x, y, w, h) in CELLS.items():
    assert x >= GUTTER and y >= GUTTER and x + w + GUTTER <= 1024 and y + h + GUTTER <= 1024, name
for name, (x, y, w, h) in CELLS.items():  # まわりのすき間もふくめて、重ならない
    for other, (x2, y2, w2, h2) in CELLS.items():
        g = 2 * GUTTER
        assert name == other or x + w + g <= x2 or x2 + w2 + g <= x or y + h + g <= y2 or y2 + h2 + g <= y, (name, other)
PX = SIZE / 1024 if SIZE else 1


def uv_of(name, a, b):
    """置き場所の中の位置（0〜1）→ 画像全体の UV"""
    x, y, w, h = CELLS[name]
    return (x + a * w) / 1024, (y + b * h) / 1024


# ---- 形 ----
class Mesh:
    def __init__(self, name):
        self.name, self.bm, self.cache = name, bmesh.new(), {}
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def vert(self, p):
        key = tuple(round(v, 5) for v in p)
        if key not in self.cache:
            self.cache[key] = self.bm.verts.new(p)
        return self.cache[key]

    def quad(self, pts, cell, rect=(0.0, 0.0, 1.0, 1.0)):
        """pts = 外から見て、左下・右下・右上・左上"""
        f = self.bm.faces.new([self.vert(p) for p in pts])
        u0, v0, u1, v1 = rect
        for lp, (a, b) in zip(f.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
            lp[self.uv].uv = uv_of(cell, a, b)

    def box(self, x0, x1, y0, y1, z0, z1, cell):
        self.cache = {}  # 前の立体とは点を共有しない
        p = lambda x, y, z: (x, y, z)
        for pts in (
            (p(x0, y0, z0), p(x1, y0, z0), p(x1, y0, z1), p(x0, y0, z1)),
            (p(x1, y0, z0), p(x1, y1, z0), p(x1, y1, z1), p(x1, y0, z1)),
            (p(x1, y1, z0), p(x0, y1, z0), p(x0, y1, z1), p(x1, y1, z1)),
            (p(x0, y1, z0), p(x0, y0, z0), p(x0, y0, z1), p(x0, y1, z1)),
            (p(x0, y0, z1), p(x1, y0, z1), p(x1, y1, z1), p(x0, y1, z1)),
            (p(x0, y1, z0), p(x1, y1, z0), p(x1, y0, z0), p(x0, y0, z0)),
        ):
            self.quad(pts, cell)

    def done(self):
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        ob = bpy.data.objects.new(self.name, me)
        scene.collection.objects.link(ob)
        return ob


def make_building(key):
    wall, bays, floors = TYPES[key]
    m = Mesh("lite_" + key)
    X, Y = bays * W / 2, DEPTH_BAYS * W / 2
    zs = [0.0, GH] + [GH + k * H for k in range(1, floors)]
    top = zs[-1]
    # 2 つずつまとめる（あまりは 1 つ。絵の半分を使う）。(始まり, 数) の並び
    pairs = lambda n: [(k, min(2, n - k)) for k in range(0, n, 2)]
    px, py, pf = pairs(bays), pairs(DEPTH_BAYS), pairs(floors - 1)
    # 4 つの面: 左下の角・右へ進む向き・窓のまとまり・正面か・横か（うしろは、屋上と点が合うように逆の順）
    flip = lambda parts, n: [(n - k - c, c) for k, c in reversed(parts)]
    sides = (
        ((-X, -Y), (1, 0), px, "front"), ((X, -Y), (0, 1), py, "side"),
        ((X, Y), (-1, 0), flip(px, bays), "back"), ((-X, Y), (0, -1), flip(py, DEPTH_BAYS), "side"),
    )
    for (sx, sy), (dx, dy), parts, kind in sides:
        for k, c in parts:
            a = (sx + dx * k * W, sy + dy * k * W)
            b = (sx + dx * (k + c) * W, sy + dy * (k + c) * W)
            cell = "door" if kind == "front" and c == 2 and k <= bays // 2 < k + 2 else "shop"
            m.quad(((*a, zs[0]), (*b, zs[0]), (*b, zs[1]), (*a, zs[1])), cell, (0.0, 0.0, c / 2, 1.0))
            cell = "plaster" if wall == "balcony" and kind == "side" else wall  # マンションの横は、窓のない壁
            for f, n in pf:
                z0, z1 = zs[1 + f], zs[1 + f + n]
                m.quad(((*a, z0), (*b, z0), (*b, z1), (*a, z1)), cell, (0.0, 0.0, c / 2, n / 2))
    # 屋上（1 枚 = 画像 1 枚分 = 2 × 2）
    for i, ci in px:
        for j, cj in py:
            x0, y0, x1, y1 = -X + i * W, -Y + j * W, -X + (i + ci) * W, -Y + (j + cj) * W
            m.quad(((x0, y0, top), (x1, y0, top), (x1, y1, top), (x0, y1, top)), "roof", (0.0, 0.0, ci / 2, cj / 2))
    # 底（見えない）は 1 枚。まわりの点を全部使って、閉じた形にする
    ring = [(-X + i * W, -Y, 0.0) for i, _ in px] + [(X, -Y + j * W, 0.0) for j, _ in py]
    ring += [(-X + (i + c) * W, Y, 0.0) for i, c in reversed(px)] + [(-X, -Y + (j + c) * W, 0.0) for j, c in reversed(py)]
    f = m.bm.faces.new([m.vert(p) for p in reversed(ring)])
    for lp in f.loops:
        lp[m.uv].uv = uv_of("concrete", 0.5, 0.5)
    # 屋上のふち（見た目だけの低い壁）
    cap, t, up = "cap_" + wall, 0.30, 1.05
    m.box(-X, X, -Y, -Y + t, top, top + up, cap)
    m.box(-X, X, Y - t, Y, top, top + up, cap)
    m.box(-X, -X + t, -Y + t, Y - t, top, top + up, cap)
    m.box(X - t, X, -Y + t, Y - t, top, top + up, cap)
    # 屋上の機械（うしろのふちのそば。低いので、立つじゃまにならない）
    for k in range(3 if bays >= 12 else 2):
        ux = -X + 1.6 + k * 2.1
        m.box(ux, ux + 1.5, Y - 1.8, Y - 0.8, top, top + 0.95, "unit")
    # 店のひさし
    m.box(-X + 0.05, X - 0.05, -Y - 0.75, -Y + 0.02, 3.02, 3.14, "metal")
    # 看板（4 つの面。焼いた看板の絵の上にかぶせる）
    sign, sy0, sz0, sz1 = "sign_" + SIGN_OF[key], 0.12, 3.14, 4.06
    m.box(-X - sy0, X + sy0, -Y - sy0, -Y + 0.02, sz0, sz1, sign)
    m.box(-X - sy0, X + sy0, Y - 0.02, Y + sy0, sz0, sz1, sign)
    m.box(-X - sy0, -X + 0.02, -Y + 0.02, Y - 0.02, sz0, sz1, sign)
    m.box(X - 0.02, X + sy0, -Y + 0.02, Y - 0.02, sz0, sz1, sign)
    if wall == "balcony":
        for k in range(1, floors):
            z = zs[k]
            m.box(-X, X, -Y - 1.15, -Y + 0.02, z - 0.10, z + 0.08, "concrete")
            m.box(-X, X, -Y - 1.15, -Y - 1.07, z + 0.08, z + 1.15, "rail")
            m.box(-X, -X + 0.08, -Y - 1.07, -Y + 0.02, z + 0.08, z + 1.15, "rail")
            m.box(X - 0.08, X, -Y - 1.07, -Y + 0.02, z + 0.08, z + 1.15, "rail")
    return m.done()


def triangulate(ob):
    b = bmesh.new()
    b.from_mesh(ob.data)
    big = [f for f in b.faces if len(f.verts) > 4]
    bmesh.ops.triangulate(b, faces=big)
    b.to_mesh(ob.data)
    b.free()


def check_solid(ob):
    """つながった形ごとに、閉じていること・面の向きがそろっていること・外を向いていることを確かめる（だめなら止める）"""
    b = bmesh.new()
    b.from_mesh(ob.data)
    b.faces.ensure_lookup_table()
    opened = sum(1 for e in b.edges if len(e.link_faces) != 2)
    mixed = sum(1 for e in b.edges if len(e.link_faces) == 2 and not e.is_contiguous)
    seen, shells, inside = set(), 0, 0
    for f0 in b.faces:
        if f0.index in seen:
            continue
        shells += 1
        seen.add(f0.index)
        todo, vol, org = [f0], 0.0, f0.verts[0].co.copy()
        while todo:
            f = todo.pop()
            q = [v.co - org for v in f.verts]
            for k in range(1, len(q) - 1):
                vol += q[0].dot(q[k].cross(q[k + 1])) / 6
            for e in f.edges:
                for g in e.link_faces:
                    if g.index not in seen:
                        seen.add(g.index)
                        todo.append(g)
        inside += vol <= 0
    b.free()
    print("SOLID", ob.name, "shells", shells, "open", opened, "mixed", mixed, "inside-out", inside)
    assert opened == 0 and mixed == 0 and inside == 0, ob.name + " に、開いた形か裏返しの面がある"
    return {"shells": shells, "open_edges": opened, "mixed_edges": mixed, "inside_out_shells": inside}


buildings = {}
solid = {}
for key in TYPES:
    ob = make_building(key)
    triangulate(ob)
    solid[ob.name] = check_solid(ob)
    ob.data.calc_loop_triangles()
    print("TRI", ob.name, len(ob.data.loop_triangles))
    buildings[key] = ob
if SIZE == 0:
    print("SHAPES OK")
    sys.exit(0)


# ---- もとの部品から、窓 1 つ分の画像を焼く ----
def load_image(name, srgb):
    img = bpy.data.images.load(os.path.join(ASSETS, "textures", "real_block", name + ".png"), check_existing=True)
    img.colorspace_settings.name = "sRGB" if srgb else "Non-Color"
    return img


def import_part(fbx, low):
    """FBX を読み、m の大きさにして、外わくの下のはしを low（studs）に合わせる"""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(ASSETS, "meshes", "real_block", fbx + ".fbx"))
    ob = next(o for o in bpy.data.objects if o not in before and o.type == "MESH")
    me = ob.data
    me.transform(ob.matrix_world)
    ob.matrix_world = Matrix.Identity(4)
    lo = Vector([min(v.co[k] for v in me.vertices) for k in range(3)])
    hi = Vector([max(v.co[k] for v in me.vertices) for k in range(3)])
    factor = (2 * -low[0]) / (hi.x - lo.x)  # どの壁の部品も、左右が同じ長さ
    me.transform(Matrix.Translation(Vector(low) * STUD) @ Matrix.Scale(factor * STUD, 4) @ Matrix.Translation(-lo))
    if ob.name not in scene.collection.objects:
        scene.collection.objects.link(ob)
    print("IMPORT", fbx, "factor %.4f" % factor, [round((hi - lo)[k] * factor, 3) for k in range(3)])
    return ob


def source_material(prefix):
    m = bpy.data.materials.new("src_" + prefix)
    m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    out = {}
    for kind, sock in (("color", "Base Color"), ("roughness", "Roughness"), ("metalness", "Metallic"), ("normal", None)):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = load_image(prefix + "_" + kind, kind == "color")
        out[kind] = t.outputs["Color"]
        if sock:
            nt.links.new(t.outputs["Color"], b.inputs[sock])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(out["normal"], nm.inputs["Color"])
    nt.links.new(nm.outputs[0], b.inputs["Normal"])
    return m, out


scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
bk = scene.render.bake
bk.margin = 0
bk.use_selected_to_active = True
bk.use_pass_direct = bk.use_pass_indirect = False
bk.use_pass_color = True
bk.normal_space = "TANGENT"
bk.normal_r, bk.normal_g, bk.normal_b = "POS_X", "POS_Y", "POS_Z"
KINDS = ("color", "normal", "roughness", "metalness")
baked = {}


def bake_cell(name):
    fbx, prefix, low, high, front = SOURCES[name]
    src = import_part(fbx, low)
    mtl, out = source_material(prefix)
    src.data.materials.clear()
    src.data.materials.append(mtl)
    src.data.polygons.foreach_set("material_index", [0] * len(src.data.polygons))
    me = bpy.data.meshes.new("plane")
    me.from_pydata([(-W / 2, 0, 0), (W / 2, 0, 0), (W / 2, 0, high), (-W / 2, 0, high)], [], [(0, 1, 2, 3)])
    uvl = me.uv_layers.new(name="UVMap")
    for k, q in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))):
        uvl.data[k].uv = q
    plane = bpy.data.objects.new("plane", me)
    scene.collection.objects.link(plane)
    pm = bpy.data.materials.new("plane")
    pm.use_nodes = True
    me.materials.append(pm)
    node = pm.node_tree.nodes.new("ShaderNodeTexImage")
    pm.node_tree.nodes.active = node
    w, h = round(CELLS[name][2] * PX), round(CELLS[name][3] * PX)
    nt = mtl.node_tree
    surface = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL").inputs["Surface"]
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    em = nt.nodes.new("ShaderNodeEmission")
    bk.cage_extrusion = front
    result = {}
    for kind in KINDS:
        img = bpy.data.images.new("cell", w, h, alpha=False)
        img.colorspace_settings.name = "sRGB" if kind == "color" else "Non-Color"
        node.image = img
        bpy.ops.object.select_all(action="DESELECT")
        src.select_set(True)
        plane.select_set(True)
        bpy.context.view_layer.objects.active = plane
        scene.cycles.samples = 32
        if kind == "normal":
            nt.links.new(bsdf.outputs[0], surface)
            bpy.ops.object.bake(type="NORMAL")
        else:
            nt.links.new(out[kind], em.inputs["Color"])
            nt.links.new(em.outputs[0], surface)
            bpy.ops.object.bake(type="EMIT")
        a = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(a)
        result[kind] = a.reshape(h, w, 4)[..., :3].copy()
    black = float((result["color"].max(axis=2) < 0.004).mean())
    print("CELL", name, (w, h), "black %.1f%%" % (100 * black), "mean", [round(float(v), 2) for v in result["color"].mean(axis=(0, 1))])
    bpy.data.objects.remove(plane)
    bpy.data.objects.remove(src)
    return result


def shrink(a, tall, normal):
    """横（tall なら、たても）を半分にする。normal は長さを 1 にもどす"""
    a = (a[:, 0::2] + a[:, 1::2]) / 2
    if tall:
        a = (a[0::2] + a[1::2]) / 2
    if normal:
        v = a * 2 - 1
        a = v / np.maximum(np.linalg.norm(v, axis=2, keepdims=True), 1e-6) * 0.5 + 0.5
    return a


# 窓 1 つ・店 1 つを、置き場所と同じ大きさに焼いてから半分にちぢめ、ならべて 1 枚にする
single = {name: bake_cell(name) for name in SOURCES}
for name in ("brick", "stone", "balcony", "office"):
    baked[name] = {k: np.tile(shrink(single[name][k], True, k == "normal"), (2, 2, 1)) for k in KINDS}
for name in ("shop", "door"):  # door = 入口 1 つと、店 1 つ
    baked[name] = {k: np.concatenate([shrink(single[q][k], False, k == "normal") for q in (name, "shop")], axis=1) for k in KINDS}

# ---- 平らな所（屋上・ふち・手すりなど）は、計算で作る。色は sRGB の 0〜255 ----
rng = np.random.default_rng(18)


def grain(h, w, size, amount):
    """ざらざらの明るさ（1 のまわり）。size = もようの大きさ（画素）"""
    gh, gw = max(2, int(h / size) + 2), max(2, int(w / size) + 2)
    g = rng.random((gh, gw)).astype(np.float32)
    yy, xx = np.linspace(0, gh - 1.001, h), np.linspace(0, gw - 1.001, w)
    y0, x0 = yy.astype(int), xx.astype(int)
    fy, fx = (yy - y0)[:, None], (xx - x0)[None, :]
    v = (g[y0][:, x0] * (1 - fy) * (1 - fx) + g[y0 + 1][:, x0] * fy * (1 - fx) + g[y0][:, x0 + 1] * (1 - fy) * fx + g[y0 + 1][:, x0 + 1] * fy * fx)
    return 1 + (v - 0.5) * 2 * amount


def flat(name, rgb, rough, metal=0.0, amount=0.06):
    _, _, w, h = CELLS[name]
    w, h = round(w * PX), round(h * PX)
    shade = grain(h, w, 40 * PX, amount) * grain(h, w, 3, amount * 0.6)
    col = np.clip(np.array(rgb, dtype=np.float32)[None, None] / 255 * shade[..., None], 0, 1)
    return {"color": col, "normal": np.tile(np.array((0.5, 0.5, 1.0), dtype=np.float32), (h, w, 1)),
            "roughness": np.full((h, w, 3), rough, dtype=np.float32), "metalness": np.full((h, w, 3), metal, dtype=np.float32)}


baked["roof"] = flat("roof", (150, 152, 148), 0.88, amount=0.08)
r = baked["roof"]["color"]
h, w = r.shape[:2]
line = max(1, round(1.5 * PX))
for k in (0, 1):  # 防水のシートの継ぎ目（2.6 m ごと）
    p = round(k * w / 2)
    r[:, p:p + line] *= 0.80
    r[round(k * h / 2):round(k * h / 2) + line, :] *= 0.80
baked["plaster"] = flat("plaster", (216, 214, 207), 0.85, amount=0.04)
p = baked["plaster"]["color"]
for k in (0, 1):  # 階の継ぎ目（1 枚に 2 階分）
    y0 = round(k * p.shape[0] / 2)
    p[y0:y0 + max(1, round(2 * PX)), :] *= 0.82
for name in ("brick", "stone", "office"):  # ふちは、壁の平均の色を少し明るくしたもの
    mean = baked[name]["color"].mean(axis=(0, 1)) * 255
    baked["cap_" + name] = flat("cap_" + name, [min(235, v * 1.15 + 8) for v in mean], 0.75)
baked["cap_balcony"] = flat("cap_balcony", (214, 212, 205), 0.85)
baked["concrete"] = flat("concrete", (168, 165, 158), 0.85)
baked["metal"] = flat("metal", (70, 74, 78), 0.42, 0.2, 0.03)
baked["unit"] = flat("unit", (198, 200, 198), 0.5, 0.0, 0.03)
u = baked["unit"]["color"]
h = u.shape[0]
for k in range(8):  # 機械の横の細いすき間
    y0 = round(h * (0.14 + k * 0.09))
    u[y0:y0 + max(1, round(4 * PX)), round(h * 0.12):round(h * 0.88)] *= 0.55
baked["rail"] = flat("rail", (150, 182, 194), 0.22, 0.0, 0.03)
q = baked["rail"]["color"]
h = q.shape[0]
q[-max(2, round(6 * PX)):, :] = 0.80  # 手すりの上のアルミ
for k in range(5):  # 支えの細い線
    x0 = round(q.shape[1] * k / 4) - (2 if k == 4 else 0)
    q[:, max(0, x0):x0 + max(1, round(2 * PX))] = 0.66

for name, rgb in SIGNS.items():
    baked["sign_" + name] = flat("sign_" + name, rgb, 0.45, 0.0, 0.03)
    q = baked["sign_" + name]["color"]
    h = q.shape[0]
    for a0 in (0.08, 0.86):  # 上と下の細い線
        q[round(h * a0):round(h * a0) + max(1, round(3 * PX)), :] = (0.90, 0.87, 0.78)

atlas = {}
for kind in KINDS:
    a = np.zeros((SIZE, SIZE, 4), dtype=np.float32)
    a[..., :3] = {"color": 0.6, "normal": 0.5, "roughness": 0.8, "metalness": 0.0}[kind]
    if kind == "normal":
        a[..., 2] = 1.0
    a[..., 3] = 1.0
    for name, (x, y, _, _) in CELLS.items():
        g = round(GUTTER * PX)
        src = np.pad(baked[name][kind], ((g, g), (g, g), (0, 0)), mode="wrap" if name in TILED and name != "shop" else "edge")
        if name == "shop":  # 店は、横だけ続く（上は看板・下は地面なので、はしをのばす）
            src = np.pad(np.pad(baked[name][kind], ((0, 0), (g, g), (0, 0)), mode="wrap"), ((g, g), (0, 0), (0, 0)), mode="edge")
        x0, y0 = round(x * PX) - g, round(y * PX) - g
        a[y0:y0 + src.shape[0], x0:x0 + src.shape[1], :3] = src
    img = bpy.data.images.new("lite_" + kind, SIZE, SIZE, alpha=False)
    img.colorspace_settings.name = "sRGB" if kind == "color" else "Non-Color"
    img.pixels.foreach_set(a.reshape(-1))
    img.update()
    img.filepath_raw = os.path.join(OUT, "lite_%s.png" % kind)
    img.file_format = "PNG"
    img.save()
    atlas[kind] = img
    if kind == "roughness":
        print("ROUGH min %.2f" % float(a[..., 0].min()))


def pbr_material(name, images):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")

    def tex(kind):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = images[kind]
        return t.outputs["Color"]

    nt.links.new(tex("color"), b.inputs["Base Color"])
    nt.links.new(tex("roughness"), b.inputs["Roughness"])
    nt.links.new(tex("metalness"), b.inputs["Metallic"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex("normal"), nm.inputs["Color"])
    nt.links.new(nm.outputs[0], b.inputs["Normal"])
    return m


# ---- 書き出し（ここから studs。1/13 の大きさ） ----
pbr = pbr_material("pbr_lite", atlas)
report = {}
for key, ob in buildings.items():
    me = ob.data
    me.materials.append(pbr)
    me.transform(Matrix.Scale(K, 4))
    me.update()
    me.calc_loop_triangles()
    uvs = [tuple(d.uv) for d in me.uv_layers["UVMap"].data]
    lo = [round(min(v.co[k] for v in me.vertices), 3) for k in range(3)]
    hi = [round(max(v.co[k] for v in me.vertices), 3) for k in range(3)]
    wall, bays, floors = TYPES[key]
    report[ob.name] = {"set": "lite", "wall": wall, "bays": bays, "floors": floors, "triangles": len(me.loop_triangles), "min_studs": lo, "max_studs": hi,
                       "bounds_studs": [round(hi[k] - lo[k], 3) for k in range(3)], "roof_studs": round((GH + (floors - 1) * H) * K, 3),
                       "uv_in_0_1": all(0 <= a <= 1 and 0 <= b <= 1 for a, b in uvs)}
    report[ob.name].update(solid[ob.name])
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, ob.name + ".fbx"), use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_tspace=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
    print("PART", ob.name, report[ob.name])
    ob.hide_render = True
json.dump(report, open(os.path.join(OUT, "lite_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)

# ---- 確かめる絵: RealBlockSpec.STAGE_J と同じ並び（Roblox の Z = -Y） ----
AVENUE, CROSS, LANE, GAP, EDGE, WALK = 12.0, 5.2, 3.2, 1.0, 8.0, 1.04
CURB = 0.16 * K
ROWS = ((("c", "b", "d"), ("g", "a", "c"), ("e", "h")), (("a", "f", "d"), ("e", "h"), ("a", "b", "f")),
        (("i", "j"), ("g", "a", "c"), ("c", "b", "f")), (("e", "h"), ("a", "b", "d"), ("j", "i")))
bay, depth = W * K, DEPTH_BAYS * W * K


def block(x0, x1, y0, y1, z0, z1, col, rough=0.85):
    m = bpy.data.materials.new("show")
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in col) + (1.0,)
    b.inputs["Roughness"].default_value = rough
    me = bpy.data.meshes.new("show")
    v = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    me.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    me.materials.append(m)
    scene.collection.objects.link(bpy.data.objects.new("show", me))


def span(blk):
    return (len(blk) - 1) * GAP + sum(TYPES[k][1] * bay for k in blk)


bw = max(span(blk) for row in ROWS for blk in row)
near, half = AVENUE / 2, 2 * depth + LANE
fx, fy = (3 * bw + 2 * CROSS) / 2 + EDGE, near + half + EDGE
block(-fx, fx, -fy, fy, -1.0, 0.0, (74, 76, 80))
for c in range(3):
    cx = (c - 1) * (bw + CROSS)
    for s in (-1, 1):
        cy = s * (near + half / 2)
        block(cx - bw / 2 - WALK, cx + bw / 2 + WALK, cy - half / 2 - WALK, cy + half / 2 + WALK, 0.0, CURB, (158, 156, 150))
walks = [sc * (bw + CROSS) / 2 + sd * (CROSS / 2 - WALK + 0.85) for sc in (-1, 1) for sd in (-1, 1)]  # 横断歩道のまん中
x = -fx + 1.4
while x < fx - 1.4:
    if all(abs(x - q) > 1.5 for q in walks):
        block(x - 0.7, x + 0.7, -0.06, 0.06, 0.0, 0.012, (236, 236, 230))
    x += 2.8
for q in walks:
    for k in range(16):
        yy = (k - 7.5) * 0.6
        block(q - 0.55, q + 0.55, yy - 0.15, yy + 0.15, 0.0, 0.012, (236, 236, 230))
row_z = (-(near + depth + LANE + depth / 2), -(near + depth / 2), near + depth / 2, near + depth + LANE + depth / 2)
count = triangles = 0
for r_, row in enumerate(ROWS):
    for c, blk in enumerate(row):
        left = (c - 1) * (bw + CROSS) - span(blk) / 2
        for key in blk:
            wide = TYPES[key][1] * bay
            o = bpy.data.objects.new("show", buildings[key].data)
            o.location = (left + wide / 2, -row_z[r_], CURB)
            o.rotation_euler = (0, 0, 0 if (-1, 1, -1, 1)[r_] > 0 else math.pi)  # 正面は -Y = Roblox の +Z
            scene.collection.objects.link(o)
            count += 1
            triangles += report["lite_" + key]["triangles"]
            left += wide + GAP
print("TOWN buildings", count, "triangles", triangles)
json.dump({"buildings": count, "triangles": triangles}, open(os.path.join(OUT, "town_j.json"), "w", encoding="utf-8"), indent=1)


def kid(x, y, z):
    """5 studs の子（大きさの目安）"""
    for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, -0.04, 0, 2, (38, 52, 92)), (0.04, 1, 0, 2, (38, 52, 92)),
                                (-2, -1.04, 2, 4, (234, 190, 150)), (1.04, 2, 2, 4, (234, 190, 150)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
        block(x + a, x + b, y - 0.5, y + 0.5, z + c0, z + d0, col)


kid(-18.0, 0.8, 0.0)  # 大通り
roof_e = (GH + 4 * H) * K + CURB
kid(0.0 - bw / 2 + 4.0, -row_z[1], roof_e)  # 大通りの北がわ、まん中の区画の e の屋上

world = bpy.data.worlds.new("W")
scene.world = world
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value, bg.inputs[1].default_value = (0.50, 0.68, 0.92, 1), 0.9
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
scene.render.resolution_x, scene.render.resolution_y = 1400, 880
scene.view_settings.view_transform = "AgX"
for fn, loc, look, fov in (
    ("preview_avenue.png", (-33.0, -1.0, 13.0), (0.0, 1.0, 5.5), 62),
    ("preview_roof.png", (-16.0, 0.0, 14.5), (-2.0, 10.0, 6.0), 62),
    ("preview_over.png", (-52.0, -38.0, 32.0), (0.0, 0.0, 3.0), 52),
    ("preview_close.png", (-21.0, -1.5, 4.2), (-29.0, 8.0, 3.2), 62),
):
    cam.angle = math.radians(fov)
    co.location = loc
    co.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, fn)
    bpy.ops.render.render(write_still=True, scene=scene.name)
    print("saved", fn)
