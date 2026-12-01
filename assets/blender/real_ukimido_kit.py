"""TOWN-018 段階 J: 大濠公園の、池の島の朱色のお堂（浮見堂）と橋を、公開されている数字をもとに作る。1/13 の 1 つの部品（ukimido_b）。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/real_ukimido_kit.py -- <出力フォルダ> [preview]
出力: ukimido_b.fbx・ukimido_b_kit.json・preview_*.png（preview = 0 なら絵をかかない）。
画像は、上げてある博多駅の組（assets/textures/real_block/stage_j/station_*.png）をそのまま使う。新しい画像は作らない。

数字のもと（2026-12-01 に読んだ。文章だけ・写真は使わない）:
- 池のまわり約 2 km・中の島は北から柳島・松島・菖蒲島（tabi-mag「大濠公園」）
- 4 つの橋で結ばれた中の島に、朱色の浮見堂（福岡県観光の「大濠公園」のページ）。お堂は柳島にある（tabi-mag）
- 橋の名前は観月橋・松月橋・茶村橋・さつき橋（tabi-mag。福岡県のページは舞鶴橋も入れて 5 つ）。浮見堂は東公園のオットセイ園から移した（福岡県のページ）
書かれていないので、自分で決めた数（設計値）: お堂の大きさ（7.2 m 四方・柱 12 本）・床の高さ・屋根の形（宝形）と、のき・高さ・
  島の大きさと形・石のふち・柳・橋の長さ（24 m）とはば・反り・らんかん。お堂と橋の形は、実物の写しではない
水: この部品には入れない。基準点（z = 0）が水の面。置くときに、水の板（青い Part）を下に置く
向き: 正面 = -Y（橋の側）。基準点 = 島のまん中の水の面
写真・文字・ロゴ・外の素材なし。形を使ってよいかは確かめていない（一般に公開する前に見直す）
"""
import hashlib
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(ARGS[0])
PREVIEW = int(ARGS[1]) if len(ARGS) > 1 else 1
os.makedirs(OUT, exist_ok=True)
HERE = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.join(HERE, "..", "textures", "real_block", "stage_j")
K = (1 / 13) / 0.28  # m → 1/13 の studs
NAME = "ukimido_b"
ISLAND_R, ISLAND_Z = 14.0, 0.6  # 島の大きさ・水の面からの高さ
HALL, FLOOR_Z = 3.6, 1.5  # お堂の半分のはば・床の高さ（水の面から）
EAVE_Z, ROOF_TOP = 4.6, 8.4
BRIDGE_L, BRIDGE_W, BRIDGE_RISE = 24.0, 3.6, 1.6

scene = bpy.data.scenes.new("RealUkimidoKit")
bpy.context.window.scene = scene

# ---- 博多駅の組と同じ置き場所（real_station_kit.py の CELLS をそのまま写す。左下が 0） ----
CELLS = {
    "panel": (32, 32, 270, 250), "stone": (366, 32, 270, 250), "glass": (700, 32, 290, 250),
    "shop": (32, 346, 270, 250), "bay": (366, 346, 270, 150), "clock": (700, 346, 250, 250),
    "soffit": (366, 560, 270, 36), "roof": (32, 660, 200, 200), "wood": (296, 660, 160, 160), "grass": (520, 660, 120, 120),
    "ledge": (704, 660, 90, 90), "fin": (858, 660, 90, 90), "red": (296, 884, 60, 60), "leaf": (420, 884, 80, 80),
}
QUAD = [(0, 0), (1, 0), (1, 1), (0, 1)]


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
        f = self.bm.faces.new([self.vert(p) for p in pts])
        x, y, w, h = CELLS[cell]
        if uvs is None:
            xs, ys = [p[0] for p in pts], [p[1] for p in pts]
            uvs = [((p[0] - min(xs)) / max(max(xs) - min(xs), 1e-6), (p[1] - min(ys)) / max(max(ys) - min(ys), 1e-6)) for p in pts]
        for lp, (u, v) in zip(f.loops, uvs):
            lp[self.uv].uv = ((x + u * w) / 1024, (y + v * h) / 1024)

    def done(self):
        for f in self.bm.faces:
            f.smooth = True
        self.bm.normal_update()
        for e in self.bm.edges:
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


def loft(m, rings, cells, step=12.0, top="roof", under="ledge"):
    """上から見た四角（x0, x1, y0, y1, z）を下から順につなぐ。cells = 段ごとの絵。1 面に絵を 1 枚（横は step ごとに分ける）"""
    m.cache = {}
    cols = {"f": len(split(rings[0][0], rings[0][1], step)) - 1, "b": len(split(rings[0][0], rings[0][1], step)) - 1,
            "r": max(len(split(r[2], r[3], step)) for r in rings) - 1}
    cols["l"] = cols["r"]

    def edge(r, key):
        x0, x1, y0, y1, z = r
        a, b = {"f": ((x0, y0), (x1, y0)), "r": ((x1, y0), (x1, y1)), "b": ((x1, y1), (x0, y1)), "l": ((x0, y1), (x0, y0))}[key]
        n = cols[key]
        return [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n, z) for k in range(n + 1)]

    for k in range(len(rings) - 1):
        for key in "frbl":
            lo, hi = edge(rings[k], key), edge(rings[k + 1], key)
            for c in range(cols[key]):
                m.poly([lo[c], lo[c + 1], hi[c + 1], hi[c]], cells[k], QUAD)
    x0, x1, y0, y1, z = rings[-1]
    xs, ys = split(x0, x1, step), split(y0, y1, step)
    # 上の面: まわりの点が側面と同じになるように、格子で閉じる
    xr = [p[0] for p in edge(rings[-1], "f")]
    yr = [p[1] for p in edge(rings[-1], "r")]
    for i in range(len(xr) - 1):
        for j in range(len(yr) - 1):
            m.poly([(xr[i], yr[j], z), (xr[i + 1], yr[j], z), (xr[i + 1], yr[j + 1], z), (xr[i], yr[j + 1], z)], top, QUAD)
    x0, x1, y0, y1, z = rings[0]
    xr = [p[0] for p in edge(rings[0], "f")]
    yr = [p[1] for p in edge(rings[0], "r")]
    for i in range(len(xr) - 1):
        for j in range(len(yr) - 1):
            m.poly([(xr[i], yr[j + 1], z), (xr[i + 1], yr[j + 1], z), (xr[i + 1], yr[j], z), (xr[i], yr[j], z)], under, QUAD)


def box(m, x0, x1, y0, y1, z0, z1, side, top=None, step=1e9):
    loft(m, [(x0, x1, y0, y1, z0), (x0, x1, y0, y1, z1)], [side], step, top or side)


def gem(m, x, y, z0, r, h):
    """葉のかたまり（6 角の双すい・12 面）"""
    m.cache = {}
    ring = [(x + r * math.cos(math.pi * k / 3), y + r * math.sin(math.pi * k / 3), z0 + h * 0.4) for k in range(6)]
    for k in range(6):
        j = (k + 1) % 6
        m.poly([ring[k], ring[j], (x, y, z0 + h)], "leaf", [(0, 0), (1, 0), (0.5, 1)])
        m.poly([ring[j], ring[k], (x, y, z0)], "leaf", [(0, 0), (1, 0), (0.5, 1)])


def trunk(m, x, y, z0, z1):
    box(m, x - 0.35, x + 0.35, y - 0.35, y + 0.35, z0, z1, "wood")


def hexa(m, lo, hi, cell):
    """8 つの点の閉じた形。lo = 下の 4 点・hi = 上の 4 点（どちらも上から見て左まわり）"""
    m.cache = {}
    m.poly(list(reversed(lo)), cell, QUAD)
    m.poly(list(hi), cell, QUAD)
    for k in range(4):
        j = (k + 1) % 4
        m.poly([lo[k], lo[j], hi[j], hi[k]], cell, QUAD)


def bar(m, a, b, w, h, cell):
    """a → b の、上下がまっすぐな角材（らんかん）"""
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = math.hypot(dx, dy)
    sx, sy = -dy / n * w / 2, dx / n * w / 2
    lo = [(a[0] - sx, a[1] - sy, a[2]), (b[0] - sx, b[1] - sy, b[2]), (b[0] + sx, b[1] + sy, b[2]), (a[0] + sx, a[1] + sy, a[2])]
    hexa(m, lo, [(x, y, z + h) for x, y, z in lo], cell)


def ngon_ring(r, n, z, spin=0.0, cx=0.0, cy=0.0, wobble=()):
    return [(cx + r * (wobble[k] if wobble else 1) * math.cos(2 * math.pi * k / n + spin), cy + r * (wobble[k] if wobble else 1) * math.sin(2 * math.pi * k / n + spin), z) for k in range(n)]


def prism_rings(m, rings, cells, top, under):
    """同じ数の点の輪を下から順につなぐ（上から見て左まわり）"""
    m.cache = {}
    n = len(rings[0])
    for k in range(len(rings) - 1):
        for i in range(n):
            j = (i + 1) % n
            m.poly([rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]], cells[k], QUAD)
    m.poly(list(rings[-1]), top)
    m.poly(list(reversed(rings[0])), under)


def willow(m, x, y, z0):
    """しだれ柳: 細い幹と、上で広がって下へ長くたれる葉（8 角）"""
    trunk(m, x, y, z0, z0 + 4.6)
    m.cache = {}
    rings = [ngon_ring(1.7, 8, z0 + 0.9, 0.4, x, y), ngon_ring(2.4, 8, z0 + 3.0, 0.4, x, y), ngon_ring(2.6, 8, z0 + 5.2, 0.2, x, y),
             ngon_ring(1.6, 8, z0 + 6.3, 0.2, x, y), ngon_ring(0.5, 8, z0 + 6.7, 0.2, x, y)]
    prism_rings(m, rings, ["leaf"] * 4, "leaf", "leaf")


def make_part():
    m = Mesh(NAME)
    # 島: 石のふち（少しでこぼこの 10 角）と芝。橋の先の岸も、小さな石の台にする
    wob = (1.0, 0.92, 1.05, 0.96, 1.08, 0.9, 1.02, 0.95, 1.06, 0.93)
    prism_rings(m, [ngon_ring(ISLAND_R + 0.6, 10, -0.6, 0.1, wobble=wob), ngon_ring(ISLAND_R, 10, ISLAND_Z, 0.1, wobble=wob)], ["roof"], "grass", "roof")
    shore = -ISLAND_R - BRIDGE_L
    box(m, -6.0, 6.0, shore - 6.0, shore + 0.8, -0.6, ISLAND_Z, "roof", "roof")
    # お堂: 石の台・木の床・朱色の柱 12 本・上のはり・らんかん・宝形の屋根と、てっぺんのかざり
    box(m, -HALL - 1.0, HALL + 1.0, -HALL - 1.0, HALL + 1.0, ISLAND_Z - 0.1, FLOOR_Z - 0.35, "roof", "roof")
    box(m, -HALL - 0.6, HALL + 0.6, -HALL - 0.6, HALL + 0.6, FLOOR_Z - 0.35, FLOOR_Z, "red", "wood")
    posts = [(-HALL + 2 * HALL * i / 3, -HALL + 2 * HALL * j / 3) for i in range(4) for j in range(4) if i in (0, 3) or j in (0, 3)]
    for x, y in posts:
        box(m, x - 0.17, x + 0.17, y - 0.17, y + 0.17, FLOOR_Z, EAVE_Z, "red")
    box(m, -HALL - 0.2, HALL + 0.2, -HALL - 0.2, HALL + 0.2, EAVE_Z - 0.55, EAVE_Z, "red", "red")
    for (a, b) in (((-HALL, -HALL), (-1.2, -HALL)), ((1.2, -HALL), (HALL, -HALL)), ((HALL, -HALL), (HALL, HALL)), ((HALL, HALL), (-HALL, HALL)), ((-HALL, HALL), (-HALL, -HALL))):
        bar(m, (*a, FLOOR_Z + 0.75), (*b, FLOOR_Z + 0.75), 0.14, 0.14, "red")
    m.cache = {}
    eave = HALL + 1.7
    rings = [ngon_ring(eave * math.sqrt(2), 4, EAVE_Z - 0.3, math.pi / 4), ngon_ring(eave * math.sqrt(2), 4, EAVE_Z, math.pi / 4),
             ngon_ring((eave - 1.6) * math.sqrt(2), 4, EAVE_Z + 0.75, math.pi / 4), ngon_ring(0.5 * math.sqrt(2), 4, ROOF_TOP - 0.9, math.pi / 4)]
    prism_rings(m, rings, ["fin", "fin", "fin"], "fin", "red")
    box(m, -0.35, 0.35, -0.35, 0.35, ROOF_TOP - 0.95, ROOF_TOP - 0.55, "fin")
    prism_rings(m, [ngon_ring(0.22, 8, ROOF_TOP - 0.55), ngon_ring(0.22, 8, ROOF_TOP - 0.25), ngon_ring(0.05, 8, ROOF_TOP)], ["fin", "fin"], "fin", "fin")
    # 反った朱色の橋（島から -Y の岸へ）: 床・下のけた・らんかんと柱
    seg = 8
    y0 = -ISLAND_R + 0.8
    ys = [y0 - (BRIDGE_L + 0.8) * k / seg for k in range(seg + 1)]
    zs = [ISLAND_Z + BRIDGE_RISE * math.sin(math.pi * k / seg) for k in range(seg + 1)]
    for k in range(seg):
        ya, yb, za, zb = ys[k], ys[k + 1], zs[k], zs[k + 1]
        w = BRIDGE_W / 2
        hexa(m, [(-w, yb, zb - 0.35), (w, yb, zb - 0.35), (w, ya, za - 0.35), (-w, ya, za - 0.35)],
             [(-w, yb, zb), (w, yb, zb), (w, ya, za), (-w, ya, za)], "wood")
        for s in (-1, 1):
            x = s * (w - 0.1)
            bar(m, (x, ya, za + 0.75), (x, yb, zb + 0.75), 0.14, 0.14, "red")
            box(m, x - 0.11, x + 0.11, ya - 0.11, ya + 0.11, za - 0.05, za + 0.95, "red")
        if k in (2, 5):  # 橋のあし（水の中の柱）
            for s in (-1, 1):
                box(m, s * 1.3 - 0.2, s * 1.3 + 0.2, ya - 0.2, ya + 0.2, -0.6, za - 0.3, "red")
    for s in (-1, 1):
        box(m, s * (BRIDGE_W / 2 - 0.1) - 0.11, s * (BRIDGE_W / 2 - 0.1) + 0.11, ys[-1] - 0.11, ys[-1] + 0.11, zs[-1] - 0.05, zs[-1] + 0.95, "red")
    # 柳（柳島）と、岸の柳
    for x, y in ((-9.5, 3.0), (8.5, 7.0), (-2.5, 10.5)):
        willow(m, x, y, ISLAND_Z)
    willow(m, -4.2, shore - 2.8, ISLAND_Z)
    return m.done()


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


part = make_part()
solid = check_solid(part)
part.data.calc_loop_triangles()
print("TRI", len(part.data.loop_triangles), "top %.2f m" % max(v.co.z for v in part.data.vertices))

KID = (5.0, -17.0, 0.0)
CAMS = (
    ("preview_ukimido.png", (10.0, -14.0, 6.0), (0.0, -3.0, 0.8), 50, (1300, 900)),
    ("preview_ukimido_close.png", (3.0, -4.2, 2.2), (0.0, 0.0, 1.0), 55, (1300, 900)),
    ("preview_ukimido_bridge.png", (-6.0, -9.0, 1.6), (0.0, -6.0, 0.4), 60, (1300, 900)),
    ("preview_ukimido_kid.png", (9.0, -22.0, 5.5), (0.0, -6.0, 0.5), 52, (1300, 900)),
)
# ---- 画像（上げてある博多駅の組を読む） ----
pbr = bpy.data.materials.new("pbr_station")
pbr.use_nodes = True
nt = pbr.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")


# ---- 書き出し（1/13 の studs・基準点 = 底のまん中・正面 -Y） ----
me = part.data
me.materials.append(pbr)
me.transform(Matrix.Scale(K, 4))
me.update()
me.calc_loop_triangles()
lo = [round(min(v.co[k] for v in me.vertices), 3) for k in range(3)]
hi = [round(max(v.co[k] for v in me.vertices), 3) for k in range(3)]
uvs = [tuple(q.uv) for q in me.uv_layers["UVMap"].data]
bpy.ops.object.select_all(action="DESELECT")
part.select_set(True)
bpy.context.view_layer.objects.active = part
fbx = os.path.join(OUT, NAME + ".fbx")
bpy.ops.export_scene.fbx(filepath=fbx, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                         global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                         use_tspace=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
report = {NAME: {"set": "station", "triangles": len(me.loop_triangles), "min_studs": lo, "max_studs": hi,
                     "bounds_studs": [round(hi[k] - lo[k], 3) for k in range(3)], "top_m": round(hi[2] / K, 2),
                     "uv_in_0_1": all(0 <= a <= 1 and 0 <= b <= 1 for a, b in uvs),
                     "sha256": hashlib.sha256(open(fbx, "rb").read()).hexdigest(), **solid}}
json.dump(report, open(os.path.join(OUT, NAME + "_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("PART", report)
if not PREVIEW:
    sys.exit(0)

# 画像は、書き出した後につなぐ（FBX に、この PC の画像の場所が入らないように）
def tex(kind):
    img = bpy.data.images.load(os.path.join(TEX, "station_%s.png" % kind))
    img.colorspace_settings.name = "sRGB" if kind == "color" else "Non-Color"
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = img
    return t.outputs["Color"]


for kind, sock in (("color", "Base Color"), ("roughness", "Roughness"), ("metalness", "Metallic")):
    nt.links.new(tex(kind), bsdf.inputs[sock])
nm = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(tex("normal"), nm.inputs["Color"])
nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])



# ---- 確かめる絵（書き出した後。1/13 の studs で置く） ----
def block(x0, x1, y0, y1, z0, z1, col):
    mt = bpy.data.materials.new("show")
    mt.use_nodes = True
    b = next(n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in col) + (1.0,)
    b.inputs["Roughness"].default_value = 0.85
    q = bpy.data.meshes.new("show")
    v = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    q.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    q.materials.append(mt)
    scene.collection.objects.link(bpy.data.objects.new("show", q))


block(-60, 60, -60, 60, -0.1, 0, (150, 152, 150))
for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, -0.04, 0, 2, (38, 52, 92)), (0.04, 1, 0, 2, (38, 52, 92)),
                            (-2, -1.04, 2, 4, (234, 190, 150)), (1.04, 2, 2, 4, (234, 190, 150)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
    block(KID[0] + a, KID[0] + b, KID[1] - 0.5, KID[1] + 0.5, KID[2] + c0, KID[2] + d0, col)  # 5 studs の子（大きさの目安）
world = bpy.data.worlds.new("W")
scene.world = world
world.use_nodes = True
wn = world.node_tree
bg = next(n for n in wn.nodes if n.type == "BACKGROUND")
tc, sp, mr, rp = (wn.nodes.new(k) for k in ("ShaderNodeTexCoord", "ShaderNodeSeparateXYZ", "ShaderNodeMapRange", "ShaderNodeValToRGB"))
mr.inputs["From Min"].default_value, mr.inputs["From Max"].default_value = -1, 1
rp.color_ramp.elements[0].position, rp.color_ramp.elements[0].color = 0.47, (0.30, 0.29, 0.27, 1)
rp.color_ramp.elements[1].position, rp.color_ramp.elements[1].color = 0.95, (0.16, 0.34, 0.66, 1)
rp.color_ramp.elements.new(0.52).color = (0.82, 0.88, 0.94, 1)
wn.links.new(tc.outputs["Generated"], sp.inputs[0])
wn.links.new(sp.outputs["Z"], mr.inputs["Value"])
wn.links.new(mr.outputs["Result"], rp.inputs[0])
wn.links.new(rp.outputs[0], bg.inputs[0])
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
for fn, loc, look, fov, size in CAMS:
    scene.render.resolution_x, scene.render.resolution_y = size
    cam.angle = math.radians(fov)
    co.location = loc
    co.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, fn)
    bpy.ops.render.render(write_still=True, scene=scene.name)
    print("saved", fn)
