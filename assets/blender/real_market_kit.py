"""TOWN-018 段階 J: 長浜の港の魚市場と、となりの市場会館を作り直す。1/13 の 1 つの部品（market_b）。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/real_market_kit.py -- <出力フォルダ> [size]
    （クラウドでは: python3 assets/blender/real_market_kit.py -- <出力フォルダ>。pip の bpy 5.3.0）
出力: market_b.fbx・market_b_kit.json・preview_market*.png。size = 0 なら形だけを調べる。

数字のもと（2026-12-01 に読んだ。文章だけ）:
- 市場会館: 地上 13 階・1 階に食堂街・2 階に市場の PR のひろば・13 階に天神や博多湾を見る展望のひろば・
  鮮魚市場のとなり（旅の情報サイト tabi-mag「福岡市鮮魚市場 市場会館」）
- 鮮魚市場: 1955 年開場・再整備は 1995〜2007 年（Wikipedia 日本語版「福岡市中央卸売市場」。建物の大きさは書かれていない）
書かれていないので、自分で決めた数と見た目（設計値）: 市場の建物の大きさ（100 m × 48 m・軒 9 m・棟 13 m）・切妻の屋根と風ぬけの小屋根・
  荷おろしのシャッター・正面の大きなひさしと柱・魚の箱の山・会社のないトラック 2 台・
  会館の平面（22 m × 22 m）と階の高さ（1 階 5 m・ほか 3.8 m → 屋上 50.6 m）・白い帯・機械室とアンテナ・入口のひさし・2 階のわたり廊下・色
向き: 正面（海・荷さばきの側）= -Y、東 = +X。基準点は、市場の建物の正面の壁の x = 0 の下（会館は東にある）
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

SCENE_NAME = "RealMarketKit"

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


HX0, HX1, HD, HE, HR = -55.0, 45.0, 48.0, 9.0, 13.0  # 市場の建物の西と東のはし・奥行き・軒・棟（どれも設計値）
TX0, TX1, TY0, TY1 = 52.0, 74.0, 8.0, 30.0  # 市場会館の平面（設計値）
TZ = [0.0, 5.0] + [5.0 + 3.8 * k for k in range(2, 13, 2)]  # 1 階 5 m・2〜13 階 3.8 m（2 階分ずつ・設計値）→ 屋上 50.6 m


def truck(m, x, y, turn=False):
    """会社のない小さなトラック（はば 2.2・長さ 7.5 m・正面 +X。turn なら正面 -X）"""
    s = -1 if turn else 1
    cab = sorted((x + s * 2.2, x + s * 3.75))
    load = sorted((x - s * 3.75, x + s * 2.0))
    box(m, cab[0], cab[1], y - 1.1, y + 1.1, 0.5, 3.0, "paint", "paint")
    box(m, load[0], load[1], y - 1.15, y + 1.15, 0.6, 3.6, "ledge")
    for xx in (x - s * 2.4, x + s * 2.9):
        box(m, xx - 0.5, xx + 0.5, y - 1.2, y + 1.2, 0, 0.9, "tyre", "tyre")


def make_market():
    m = Mesh("market_b")
    # 市場の建物: 1 階は荷おろしのシャッター（正面・海の側）、上は明かりとりの窓。屋根は切妻（棟は東西）
    building(m, HX0, HX1, 0, HD, [0, 5.0, HE], {"f": ["bay", "panel"], "r": ["bay", "panel"], "b": ["bay", "panel"], "l": ["bay", "panel"]}, step=12.5)
    prism_x(m, HX0 - 1.5, HX1 + 1.5, -2.0, HD + 2.0, HE - 0.4, HE + 0.3, HR, "ledge", "roof")
    box(m, HX0 + 4, HX1 - 4, HD / 2 - 1.2, HD / 2 + 1.2, HR - 0.6, HR + 0.9, "fin", "glass", 12.5)  # 棟の上の、風ぬけの小屋根
    # 正面の大きなひさし（荷さばきの場所）と柱
    box(m, HX0, HX1, -9.0, 0.2, 5.6, 6.2, "ledge", "roof", 12.5)
    for x in split(HX0 + 0.5, HX1 - 0.5, 12.5):
        box(m, x - 0.35, x + 0.35, -8.6, -7.9, 0, 5.6, "fin")
    # ひさしの下: 魚の箱の山（白と赤）と、トラック 2 台
    for k, x in enumerate((-46.0, -38.0, -24.0, -10.0, 4.0, 22.0)):
        box(m, x - 1.0, x + 1.0, -4.6, -2.6, 0, 1.2 + 0.4 * (k % 3), "ledge", "ledge")
        box(m, x + 1.3, x + 2.5, -4.4, -3.0, 0, 0.8, "red", "red")
    truck(m, -30.0, -14.0)
    truck(m, 12.0, -14.5, True)
    # 市場会館（地上 13 階）: 1 階は食堂街（店の窓）、12〜13 階は展望（ガラス）、上に機械室
    cells = ["shop"] + ["panel"] * (len(TZ) - 3) + ["glass"]
    building(m, TX0, TX1, TY0, TY1, TZ, {k: cells for k in "frbl"}, step=7.4)
    for z in TZ[1:-1]:  # 階ごとの白い帯
        box(m, TX0 - 0.4, TX1 + 0.4, TY0 - 0.4, TY1 + 0.4, z - 0.25, z + 0.25, "ledge")
    box(m, TX0 - 0.6, TX1 + 0.6, TY0 - 0.6, TY1 + 0.6, TZ[-1], TZ[-1] + 1.2, "ledge", "roof", 11.0)
    box(m, TX0 + 6, TX1 - 6, TY0 + 7, TY1 - 5, TZ[-1] + 1.2, TZ[-1] + 4.2, "panel", "roof")
    box(m, TX1 - 7.6, TX1 - 7.2, TY1 - 7.6, TY1 - 7.2, TZ[-1] + 4.2, TZ[-1] + 9.0, "fin")  # 無線のアンテナ（機械室の屋根の上に立てる）
    # 会館の入口のひさしと、市場とつなぐ 2 階のわたり廊下（設計値）
    box(m, TX0 + 4, TX1 - 4, TY0 - 4.0, TY0 + 0.2, 4.2, 4.8, "ledge")
    box(m, HX1 - 0.2, TX0 + 0.2, 16, 22, 5.0, 8.6, "glass", "roof")
    return m.done()


market = make_market()
facts = check_solid(market)
market.data.calc_loop_triangles()
print("MARKET TRI", len(market.data.loop_triangles), "top %.2f m" % max(v.co.z for v in market.data.vertices))
if SIZE == 0:
    print("SHAPES OK")
    sys.exit(0)
report = export(market, facts, {"hall_eave_m": HE, "hall_ridge_m": HR, "tower_floors": 13, "tower_roof_m": TZ[-1]})
k = K
kid(-20 * k, -20 * k, 0)
kid(-30 * k, 24 * k, HR * k)
kid(62 * k, 20 * k, (TZ[-1] + 1.2) * k)
render([
    ("preview_market.png", (-34, -40, 22), (0, 6, 4), 54),
    ("preview_market_front.png", (-4, -22, 3.0), (-4, -1, 2.4), 70),
    ("preview_market_tower.png", (40, -22, 9), (17, 5, 7), 60),
])
