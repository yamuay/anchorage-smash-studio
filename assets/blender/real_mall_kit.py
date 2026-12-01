"""TOWN-018 段階 J: 百道のドームのとなりの商業施設を、公開されている数字をもとに作り直す。1/13 の 1 つの部品（mall_b）。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/real_mall_kit.py -- <出力フォルダ> [size]
    （クラウドでは: python3 assets/blender/real_mall_kit.py -- <出力フォルダ>。pip の bpy 5.3.0）
出力: mall_b.fbx・mall_b_kit.json・preview_mall*.png。size = 0 なら形だけを調べる。

数字のもと（Wikipedia 日本語版「MARK IS 福岡ももち」・2026-12-01 に読んだ。文章だけ）:
- 営業用のフロアは地上 4 階・商業用の面積 約 48,000 m2・2018 年 11 月開業
- 南西の入口に大きな階段・2〜3 階の吹きぬけ・屋上は駐車場など・「海辺の丘のまち」をイメージ
- ドームの入口の階へ、横断歩道橋から直接つながるデッキ（店の中の道をのぞいて、屋根はない）
書かれていないので、自分で決めた数と見た目（設計値）: 高さ（1 階 5.5 m × 4 = 22 m・屋上のふち 23.2 m）・正面のはば 150 m と奥行き 90 m
  （4 階分で、公開されている面積に近くなる数）・上の階ほど南へ下がる段々・木のデッキと植えこみ・車の坂・屋上の線と車・ガラスと柱・色。
  デッキの高さは 2 階の床（5.5 m）とし、先は道の上の橋につながる想定で切ってある。東の別棟は作らない
向き: 正面（海・南）= -Y、東 = +X。基準点は、正面の壁のまん中の下
画像: 上げてある博多駅の組（station）をそのまま使う。新しい画像は作らない
写真・文字・ロゴ・外の素材なし。形を使ってよいかは確かめていない（一般に公開する前に見直す）
"""
import json
import math
import os
import sys

import bpy  # 先に bpy（pip の bpy では、bmesh は bpy の後でないと読めない）
import bmesh
from mathutils import Matrix, Vector

SCENE_NAME = "RealMallKit"

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(ARGS[0])
SIZE = int(ARGS[1]) if len(ARGS) > 1 else 1024  # 0 なら形だけを調べる（絵を描かない）
os.makedirs(OUT, exist_ok=True)
HERE = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.normpath(os.path.join(HERE, "..", "textures", "real_block", "stage_j"))
K = (1 / 13) / 0.28  # m → 1/13 の studs

scene = bpy.data.scenes.new(SCENE_NAME)
bpy.context.window.scene = scene

# ---- 画像の置き場所: 上げてある博多駅の組（station）と同じ（real_station_kit.py の CELLS をそのまま写す。変えるときは両方を変える） ----
GUTTER = 32
CELLS = {
    "panel": (32, 32, 270, 250), "stone": (366, 32, 270, 250), "glass": (700, 32, 290, 250),
    "shop": (32, 346, 270, 250), "bay": (366, 346, 270, 150), "clock": (700, 346, 250, 250),
    "soffit": (366, 560, 270, 36), "roof": (32, 660, 200, 200), "wood": (296, 660, 160, 160), "grass": (520, 660, 120, 120),
    "ledge": (704, 660, 90, 90), "fin": (858, 660, 90, 90), "red": (296, 884, 60, 60), "leaf": (420, 884, 80, 80),
    "carfront": (32, 924, 68, 68), "carrear": (164, 924, 68, 68), "paint": (564, 844, 60, 60), "tyre": (564, 968, 60, 24), "carside": (704, 824, 288, 110),
}


class Mesh:
    def __init__(self, name):
        self.name, self.bm, self.cache = name, bmesh.new(), {}
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def vert(self, p):
        key = tuple(round(v, 5) for v in p)
        if key not in self.cache:
            self.cache[key] = self.bm.verts.new(p)
        return self.cache[key]

    def poly(self, pts, cell, uvs=None):
        """外から見て左まわり。uvs は置き場所の中の位置（なければ、上から見た形に合わせる）"""
        f = self.bm.faces.new([self.vert(p) for p in pts])
        x, y, w, h = CELLS[cell]
        if uvs is None:
            xs, ys = [p[0] for p in pts], [p[1] for p in pts]
            uvs = [((p[0] - min(xs)) / max(max(xs) - min(xs), 1e-6), (p[1] - min(ys)) / max(max(ys) - min(ys), 1e-6)) for p in pts]
        for lp, (u, v) in zip(f.loops, uvs):
            lp[self.uv].uv = ((x + u * w) / 1024, (y + v * h) / 1024)

    QUAD = [(0, 0), (1, 0), (1, 1), (0, 1)]

    def done(self):
        for f in self.bm.faces:
            f.smooth = True
        self.bm.normal_update()
        for e in self.bm.edges:  # 30 度より大きく折れる所は、角にする
            e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(3.0) < math.radians(30)
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        ob = bpy.data.objects.new(self.name, me)
        scene.collection.objects.link(ob)
        return ob


def split(a, b, step):
    n = max(1, round(abs(b - a) / step))
    return [a + (b - a) * k / n for k in range(n + 1)]


def building(m, x0, x1, y0, y1, zs, cells, top="roof", step=12.0, under="ledge"):
    """四角いビル。zs = 段の高さ・cells = {"f","r","b","l": 段ごとの絵の名前}（f = 正面 -Y・r = +X・b = +Y・l = -X）。1 面に絵を 1 枚"""
    m.cache = {}
    xs, ys = split(x0, x1, step), split(y0, y1, step)
    sides = {"f": [(x, y0) for x in xs], "r": [(x1, y) for y in ys], "b": [(x, y1) for x in reversed(xs)], "l": [(x0, y) for y in reversed(ys)]}
    ring = []
    for key in "frbl":
        line = sides[key]
        for a, b in zip(line, line[1:]):
            for k in range(len(zs) - 1):
                m.poly([(*a, zs[k]), (*b, zs[k]), (*b, zs[k + 1]), (*a, zs[k + 1])], cells[key][k], m.QUAD)
        ring += line[:-1]
    for i in range(len(xs) - 1):  # 上の面は格子（1 枚に大きくのばすと、絵がぼやける）
        for j in range(len(ys) - 1):
            m.poly([(xs[i], ys[j], zs[-1]), (xs[i + 1], ys[j], zs[-1]), (xs[i + 1], ys[j + 1], zs[-1]), (xs[i], ys[j + 1], zs[-1])], top, m.QUAD)
    m.poly([(*p, zs[0]) for p in reversed(ring)], under)


def box(m, x0, x1, y0, y1, z0, z1, side, top=None, step=1e9, under="ledge"):
    building(m, x0, x1, y0, y1, [z0, z1], {k: [side] for k in "frbl"}, top or side, step, under)


def prism_x(m, x0, x1, y0, y1, z0, z1, ridge, side, roof, under="ledge"):
    """棟が x の向きの切妻の屋根（下の面 z0・軒 z1・棟 ridge）。閉じた 1 つの形"""
    m.cache = {}
    ym = (y0 + y1) / 2
    a = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)]
    b = [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    r0, r1 = (x0, ym, ridge), (x1, ym, ridge)
    m.poly([a[0], a[1], b[1], b[0]], side, m.QUAD)  # 前の軒の帯
    m.poly([a[2], a[3], b[3], b[2]], side, m.QUAD)
    m.poly([a[1], a[2], b[2], b[1]], side, m.QUAD)
    m.poly([a[3], a[0], b[0], b[3]], side, m.QUAD)
    m.poly([b[0], b[1], r1, r0], roof, m.QUAD)  # 屋根の 2 枚
    m.poly([b[2], b[3], r0, r1], roof, m.QUAD)
    m.poly([b[1], b[2], r1], side, [(0, 0), (1, 0), (0.5, 1)])  # 妻の三角
    m.poly([b[3], b[0], r0], side, [(0, 0), (1, 0), (0.5, 1)])
    m.poly(list(reversed(a)), under)


def pyramid(m, cx, cy, half, z0, z1, cell):
    m.cache = {}
    q = [(cx - half, cy - half, z0), (cx + half, cy - half, z0), (cx + half, cy + half, z0), (cx - half, cy + half, z0)]
    for k in range(4):
        m.poly([q[k], q[(k + 1) % 4], (cx, cy, z1)], cell, [(0, 0), (1, 0), (0.5, 1)])
    m.poly(list(reversed(q)), "ledge")


def gem(m, x, y, z0, r, h):
    """葉のかたまり（6 角の双すい・12 面）"""
    m.cache = {}
    ring = [(x + r * math.cos(math.pi * k / 3), y + r * math.sin(math.pi * k / 3), z0 + h * 0.4) for k in range(6)]
    for k in range(6):
        j = (k + 1) % 6
        m.poly([ring[k], ring[j], (x, y, z0 + h)], "leaf", [(0, 0), (1, 0), (0.5, 1)])
        m.poly([ring[j], ring[k], (x, y, z0)], "leaf", [(0, 0), (1, 0), (0.5, 1)])


def tree(m, x, y, z, s=1.0):
    box(m, x - 0.25 * s, x + 0.25 * s, y - 0.25 * s, y + 0.25 * s, z, z + 2.2 * s, "wood")
    gem(m, x, y, z + 1.6 * s, 2.0 * s, 4.4 * s)


def stairs(m, x0, x1, y0, y1, z0, z1, n, axis="y", cell="ledge", top="stone"):
    """段（axis の向きに上る）。1 段 = 箱 1 つ。下の段から上の段まで、うしろまで続く箱にして、すき間をなくす"""
    for k in range(n):
        za = z0 + (z1 - z0) * (k + 1) / n
        if axis == "y":
            ya = y0 + (y1 - y0) * k / n
            box(m, x0, x1, ya, y1, z0, za, cell, top)
        else:
            xa = x0 + (x1 - x0) * k / n
            box(m, xa, x1, y0, y1, z0, za, cell, top)


def rail(m, pts, z, cell="fin"):
    """手すり（上の棒と、はしの柱）"""
    for a, b in zip(pts, pts[1:]):
        lo = (min(a[0], b[0]) - 0.08, max(a[0], b[0]) + 0.08, min(a[1], b[1]) - 0.08, max(a[1], b[1]) + 0.08)
        box(m, *lo, z + 1.0, z + 1.15, cell)
        for p in (a, b):
            box(m, p[0] - 0.08, p[0] + 0.08, p[1] - 0.08, p[1] + 0.08, z, z + 1.0, cell)


def check_solid(ob):
    """つながった形ごとに、閉じていること・面の向きがそろっていること・外を向いていることを確かめる（だめなら止める）"""
    b = bmesh.new()
    b.from_mesh(ob.data)
    bmesh.ops.triangulate(b, faces=[f for f in b.faces if len(f.verts) > 4])
    b.to_mesh(ob.data)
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


def station_material():
    """上げてある博多駅の画像 4 枚をそのまま読む（新しい画像は作らない）"""
    mat = bpy.data.materials.new("station")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")

    def tex(kind, colour):
        img = bpy.data.images.load(os.path.join(TEX, "station_%s.png" % kind))
        if not colour:
            img.colorspace_settings.name = "Non-Color"
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = img
        return t.outputs["Color"]

    nt.links.new(tex("color", True), bsdf.inputs["Base Color"])
    nt.links.new(tex("roughness", False), bsdf.inputs["Roughness"])
    nt.links.new(tex("metalness", False), bsdf.inputs["Metallic"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex("normal", False), nm.inputs["Color"])
    nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
    return mat


def export(ob, facts, extra):
    me = ob.data
    me.materials.append(bpy.data.materials.new("station"))  # 書き出しは画像なしの素材（FBX に PC のフォルダ名が入らないように）。画像は Roblox で station の組をはる
    me.transform(Matrix.Scale(K, 4))
    me.update()
    me.calc_loop_triangles()
    lo = [round(min(v.co[k] for v in me.vertices), 3) for k in range(3)]
    hi = [round(max(v.co[k] for v in me.vertices), 3) for k in range(3)]
    uvs = [tuple(q.uv) for q in me.uv_layers["UVMap"].data]
    report = {"set": "station", "triangles": len(me.loop_triangles), "min_studs": lo, "max_studs": hi,
              "bounds_studs": [round(hi[k] - lo[k], 3) for k in range(3)], "top_m": round(hi[2] / K, 2),
              "uv_in_0_1": all(0 <= a <= 1 and 0 <= b <= 1 for a, b in uvs), **extra, **facts}
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, ob.name + ".fbx"), use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_tspace=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
    json.dump({ob.name: report}, open(os.path.join(OUT, ob.name + "_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("PART", ob.name, report)
    me.materials[0] = station_material()  # 絵のためだけ（書き出しの後）
    return report


# ---- 確かめる絵（書き出しの後。1/13 の studs で置く） ----
def block(x0, x1, y0, y1, z0, z1, col):
    m = bpy.data.materials.new("show")
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in col) + (1.0,)
    b.inputs["Roughness"].default_value = 0.85
    q = bpy.data.meshes.new("show")
    v = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    q.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    q.materials.append(m)
    scene.collection.objects.link(bpy.data.objects.new("show", q))


def kid(x, y, z):
    """5 studs の子（大きさをくらべる）"""
    for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, -0.04, 0, 2, (38, 52, 92)), (0.04, 1, 0, 2, (38, 52, 92)),
                                (-2, -1.04, 2, 4, (234, 190, 150)), (1.04, 2, 2, 4, (234, 190, 150)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
        block(x + a, x + b, y - 0.5, y + 0.5, z + c0, z + d0, col)


def render(shots, ground=(-120, 120, -120, 120), ground_rgb=(150, 152, 150)):
    block(ground[0], ground[1], ground[2], ground[3], -1, 0, ground_rgb)
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (0.55, 0.70, 0.92, 1), 0.9
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy, sun.angle, sun.color = 3.8, math.radians(0.8), (1.0, 0.94, 0.84)
    so = bpy.data.objects.new("Sun", sun)
    so.rotation_euler = (math.radians(48), 0, math.radians(-34))
    scene.collection.objects.link(so)
    cam = bpy.data.cameras.new("C")
    co = bpy.data.objects.new("C", cam)
    scene.collection.objects.link(co)
    scene.camera = co
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 40
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"
    scene.render.resolution_x, scene.render.resolution_y = 1400, 850
    for fn, loc, look, fov in shots:
        cam.angle = math.radians(fov)
        co.location = loc
        co.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(OUT, fn)
        bpy.ops.render.render(write_still=True, scene=scene.name)
        print("saved", fn)


def hexa(m, c, side, top=None, under=None):
    """8 つの角（下の 4 つ・上の 4 つ。上から見て左まわり）の、閉じた形。坂や、ななめの板に使う"""
    m.cache = {}
    a, b = c[:4], c[4:]
    for k in range(4):
        j = (k + 1) % 4
        m.poly([a[k], a[j], b[j], b[k]], side, m.QUAD)
    m.poly(list(b), top or side, m.QUAD)
    m.poly(list(reversed(a)), under or side, m.QUAD)


def striped_deck(m, x0, x1, y0, y1, z0, z1, pitch, line=0.15):
    """駐車場の床（上の面に、白い線を pitch ごとに入れる）。線は面の絵の切りかえで、形はふやさない"""
    m.cache = {}
    xs = [x0]
    x = x0
    while x + pitch < x1 - 1e-6:
        x += pitch
        xs += [x - line / 2, x + line / 2]
    xs.append(x1)
    for i, (a, b) in enumerate(zip(xs, xs[1:])):
        m.poly([(a, y0, z1), (b, y0, z1), (b, y1, z1), (a, y1, z1)], "roof" if i % 2 == 0 else "ledge", m.QUAD)
    span = x1 - x0
    front = [(x0, y0, z0), (x1, y0, z0)] + [(x, y0, z1) for x in reversed(xs)]
    m.poly(front, "ledge", [(0, 0), (1, 0)] + [((x - x0) / span, 1) for x in reversed(xs)])
    back = [(x1, y1, z0), (x0, y1, z0)] + [(x, y1, z1) for x in xs]
    m.poly(back, "ledge", [(0, 0), (1, 0)] + [((x1 - x) / span, 1) for x in xs])
    m.poly([(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)], "ledge", m.QUAD)
    m.poly([(x0, y1, z0), (x0, y0, z0), (x0, y0, z1), (x0, y1, z1)], "ledge", m.QUAD)
    m.poly([(x0, y0, z0), (x0, y1, z0), (x1, y1, z0), (x1, y0, z0)], "ledge", m.QUAD)


W, D, F = 75.0, 90.0, 5.5  # 正面の半分のはば・奥行き・1 階の高さ（どれも設計値）
Z = [F * k for k in range(5)]  # 0・5.5・11・16.5・22（地上 4 階）
TOP = Z[4] + 1.2  # 屋上のふちの上


def make_mall():
    m = Mesh("mall_b")
    # 「海辺の丘のまち」: 海（正面・南）へ向かって、上の階ほどおくへ下がる段々（下がる長さは設計値）
    building(m, -W, W, 0, D, Z[:3], {"f": ["shop", "glass"], "r": ["shop", "panel"], "b": ["bay", "panel"], "l": ["shop", "panel"]}, step=15.0)
    building(m, -W, W, 14, D, Z[2:4], {"f": ["glass"], "r": ["panel"], "b": ["panel"], "l": ["glass"]}, step=15.0)
    building(m, -W + 16, W, 28, D, Z[3:5], {"f": ["glass"], "r": ["panel"], "b": ["panel"], "l": ["glass"]}, step=15.0)
    # 正面のたての柱（2 階）と、1 階の上の白い帯
    for x in split(-W, W, 15.0):
        box(m, x - 0.35, x + 0.35, -0.7, 0.1, Z[1], Z[2] - 0.2, "wood")  # 木の色の柱（あたたかい感じ・設計値）
    box(m, -W - 0.3, W + 0.3, -1.0, 0.2, Z[1] - 0.5, Z[1] + 0.3, "ledge")
    # まん中の入口: 前に出たガラスと、ひさし
    box(m, -12, 12, -3.0, 0.2, 0, Z[2] - 0.6, "glass", "ledge")
    box(m, -17, 17, -7.0, 0.2, 4.6, 5.2, "ledge")
    for x in (-15.5, 15.5):
        box(m, x - 0.3, x + 0.3, -6.6, -6.0, 0, 4.6, "fin")
    # 2〜3 階の吹きぬけ: 入口の上で、段々をつらぬいて屋上まで上がるガラスの館（ななめのガラスの屋根。大きさは設計値）
    building(m, -12, 12, -2.0, 30, [Z[2] - 0.6, Z[3], Z[4]], {k: ["glass", "glass"] for k in "frbl"}, "glass", 8.0)
    hexa(m, [(-12.6, -2.6, Z[4]), (12.6, -2.6, Z[4]), (12.6, 30.6, Z[4]), (-12.6, 30.6, Z[4]),
             (-12.6, -2.6, Z[4] + 0.6), (12.6, -2.6, Z[4] + 0.6), (12.6, 30.6, Z[4] + 4.0), (-12.6, 30.6, Z[4] + 4.0)], "ledge", "glass")
    for x in (-12.2, 12.2):
        box(m, x - 0.4, x + 0.4, -2.4, -1.6, 0, Z[4] + 0.6, "wood")
    # 段々の屋上: 木のデッキ・草の植えこみ・木・低い壁（子が落ちにくいように、ふちに 1.1 m）
    for z, y0, y1, x0 in ((Z[2], 0, 14, -W), (Z[3], 14, 28, -W)):
        box(m, x0, W, y0, y0 + 0.6, z, z + 1.1, "ledge")
        box(m, x0 + 2, W - 2, y0 + 2.5, y1 - 2.5, z, z + 0.15, "ledge", "wood", 15.0)
        for k, x in enumerate(split(x0 + 10, W - 10, 26.0)):
            box(m, x - 3.5, x + 3.5, y1 - 2.4, y1 - 0.2, z, z + 0.9, "ledge", "grass")
            tree(m, x, y1 - 1.3, z + 0.9, 0.9)
    box(m, -W, -W + 16, 28, D, Z[3], Z[3] + 0.15, "ledge", "grass", 16.0)  # 西の上の草の広場
    for y in (40, 60, 80):
        tree(m, -W + 8, y, Z[3] + 0.15, 1.0)
    # 屋上の駐車場（4 階の上）: 白い線の床・ふちの壁・車・階段とエレベーターの塔
    striped_deck(m, -W + 20, W - 6, 50, 66, Z[4], Z[4] + 0.06, 2.5)
    for x0, x1, y0, y1 in ((-W + 16, W, 28, 28.6), (-W + 16, W, D - 0.6, D), (-W + 16, -W + 16.6, 28, D), (W - 0.6, W, 28, D)):
        box(m, x0, x1, y0, y1, Z[4], TOP, "ledge")
    for k, x in enumerate((-40.0, -32.5, -12.5, 5.0, 12.5, 37.5, 50.0, 57.5)):
        y = 52.5 if k % 2 == 0 else 63.5
        box(m, x - 0.85, x + 0.85, y - 2.2, y + 2.2, Z[4] + 0.3, Z[4] + 1.5, "carside", "paint")
    box(m, -W + 22, -W + 34, D - 14, D - 2, Z[4], Z[4] + 4.2, "panel", "roof")
    box(m, 30, 44, 34, 42, Z[4], Z[4] + 2.0, "fin")
    # 車の坂（東のはし・地面から屋上まで 2 回にわけて上る。長さと形は設計値）
    hexa(m, [(W, 8, -0.4), (W + 8, 8, -0.4), (W + 8, 49, Z[2] - 0.4), (W, 49, Z[2] - 0.4),
             (W, 8, 0.2), (W + 8, 8, 0.2), (W + 8, 49, Z[2] + 0.2), (W, 49, Z[2] + 0.2)], "ledge", "roof")
    hexa(m, [(W, 49, Z[2] - 0.4), (W + 8, 49, Z[2] - 0.4), (W + 8, D, Z[4] - 0.4), (W, D, Z[4] - 0.4),
             (W, 49, Z[2] + 0.2), (W + 8, 49, Z[2] + 0.2), (W + 8, D, Z[4] + 0.2), (W, D, Z[4] + 0.2)], "ledge", "roof")
    for ya, yb, za, zb in ((8, 49, 0.2, Z[2] + 0.2), (49, D, Z[2] + 0.2, Z[4] + 0.2)):  # 坂の外の低いかべと、下の柱
        hexa(m, [(W + 7.6, ya, za - 0.1), (W + 8.2, ya, za - 0.1), (W + 8.2, yb, zb - 0.1), (W + 7.6, yb, zb - 0.1),
                 (W + 7.6, ya, za + 1.1), (W + 8.2, ya, za + 1.1), (W + 8.2, yb, zb + 1.1), (W + 7.6, yb, zb + 1.1)], "ledge")
        for y in split(ya, yb, 10.0)[1:-1]:
            z = za + (zb - za) * (y - ya) / (yb - ya) - 0.6
            box(m, W + 3.4, W + 4.6, y - 0.6, y + 0.6, 0, z, "ledge")
    # 大きな階段（南西の入口・地面から 3 階の段々まで）
    stairs(m, -W, -W + 18, -24, 0, 0, Z[2], 16, "y", "ledge", "stone")
    for x in (-W - 0.6, -W + 18):
        box(m, x, x + 0.6, -24, 0, 0, Z[2] + 1.1, "ledge")
    # ドームへのデッキ（2 階・屋根なし。西へ出る。先は道の上の橋につながる、という想定）
    box(m, -W - 22, -W, 30, 44, Z[1] - 0.5, Z[1], "ledge", "stone")
    for y in (30, 43.6):
        box(m, -W - 22, -W, y, y + 0.4, Z[1], Z[1] + 1.1, "glass")
    for x in (-W - 18, -W - 6):
        box(m, x - 0.5, x + 0.5, 36.5, 37.5, 0, Z[1] - 0.5, "ledge")
    return m.done()


mall = make_mall()
facts = check_solid(mall)
mall.data.calc_loop_triangles()
print("MALL TRI", len(mall.data.loop_triangles), "top %.2f m" % max(v.co.z for v in mall.data.vertices))
if SIZE == 0:
    print("SHAPES OK")
    sys.exit(0)
report = export(mall, facts, {"floors": 4, "floor_m": F, "front_m": 2 * W, "depth_m": D})
k = K
kid(-W * k + 3, -26 * k - 2, 0)
kid(-W * k + 4, 10 * k, Z[2] * k + 0.15 * k)
kid(10 * k, 58 * k, Z[4] * k + 0.06 * k)
render([
    ("preview_mall.png", (34, -46, 26), (2, 12, 4), 56),
    ("preview_mall_stairs.png", (-34, -24, 6), (-18, 2, 3.5), 64),
    ("preview_mall_roof.png", (-28, 2, 18), (4, 16, 5), 60),
    ("preview_mall_back.png", (40, 52, 22), (4, 12, 3), 58),
])
