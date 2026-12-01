"""TOWN-018 段階 J: 天神の赤れんがの館（明治の赤れんがの建物）を、公開されている数字をもとに作る。1/13 の 1 つの部品（redbrick_b）。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/real_redbrick_kit.py -- <出力フォルダ> [preview]
出力: redbrick_b.fbx・redbrick_b_kit.json・preview_*.png（preview = 0 なら絵をかかない）。
画像は、上げてある博多駅の組（assets/textures/real_block/stage_j/station_*.png）をそのまま使う。新しい画像は作らない。

数字のもと（2026-12-01 に読んだ。文章だけ・写真は使わない）:
- 明治 42 年（1909 年）に保険会社の九州支店として完成・煉瓦造・国の重要文化財（福岡県観光のページ・福岡市の文化財の冊子）
- 赤いレンガと白い花崗岩の帯・ドームの屋根・左右が同じでない形（tabi-mag・福岡市の文化財の冊子）
- 「規模：面積 281.8 平方 m」（福岡県観光のページ。建物の面積か、土地の面積かは書かれていない）
書かれていないので、自分で決めた数（設計値）: 平面 22 × 13 m（上の 281.8 m² に近い）・2 階建てと屋根裏・階の高さ・窓の数と形・
  白い帯の高さ・屋根の形（寄棟）と色・正面の左の角の塔とドームの形と高さ（18.5 m）・小さな屋根窓・えんとつ
  （塔は角に 1 つだけ。左右が同じでないことを、塔の場所で表した）
向き: 正面 = -Y・塔は正面の左（-X）の角。基準点 = 底のまん中
写真・文字・ロゴ・外の素材なし。形を使ってよいかは確かめていない（100 年以上前の建物だが、一般に公開する前に見直す）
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
NAME = "redbrick_b"
HX, HY = 11.0, 6.5  # 半分の大きさ（設計値）
F1, F2, EAVE = 4.8, 9.4, 10.2  # 2 階の床・2 階の窓の上・のき（設計値）
TOWER = (-HX, -HY, 5.2)  # 角の塔: 外の角と、1 辺の長さ

scene = bpy.data.scenes.new("RealRedbrickKit")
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


def ring(cx, cy, r, n, z, spin=0.0):
    return [(cx + r * math.cos(2 * math.pi * k / n + spin), cy + r * math.sin(2 * math.pi * k / n + spin), z) for k in range(n)]


def rings_solid(m, rings, cells, top, under):
    m.cache = {}
    n = len(rings[0])
    for k in range(len(rings) - 1):
        for i in range(n):
            j = (i + 1) % n
            m.poly([rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]], cells[k], QUAD)
    m.poly(list(rings[-1]), top)
    m.poly(list(reversed(rings[0])), under)


def window(m, x, y, z0, z1, w, axis, s):
    """白い石のわく（壁から出る）と、暗いガラス（もう少し前）。axis = "x" は ±Y の壁、"y" は ±X の壁。s = 外の向き"""
    if axis == "x":
        box(m, x - w / 2 - 0.25, x + w / 2 + 0.25, y - 0.12 if s < 0 else y - 0.02, y + 0.02 if s < 0 else y + 0.12, z0 - 0.3, z1 + 0.45, "ledge")
        box(m, x - w / 2, x + w / 2, y - 0.2 if s < 0 else y + 0.08, y - 0.08 if s < 0 else y + 0.2, z0, z1, "fin")
    else:
        box(m, x - 0.12 if s < 0 else x - 0.02, x + 0.02 if s < 0 else x + 0.12, y - w / 2 - 0.25, y + w / 2 + 0.25, z0 - 0.3, z1 + 0.45, "ledge")
        box(m, x - 0.2 if s < 0 else x + 0.08, x - 0.08 if s < 0 else x + 0.2, y - w / 2, y + w / 2, z0, z1, "fin")


def make_part():
    m = Mesh(NAME)
    # 本体: 赤いレンガの壁・下の白い石の台・白い帯（2 階の床・のき）
    box(m, -HX, HX, -HY, HY, 0.0, EAVE, "red", "red")
    box(m, -HX - 0.15, HX + 0.15, -HY - 0.15, HY + 0.15, 0.0, 1.0, "ledge")
    box(m, -HX - 0.1, HX + 0.1, -HY - 0.1, HY + 0.1, F1 - 0.2, F1 + 0.25, "ledge")
    box(m, -HX - 0.35, HX + 0.35, -HY - 0.35, HY + 0.35, EAVE - 0.5, EAVE, "ledge")
    # 白い石のしまの帯（窓の上の高さ）と、角の白い石
    for z in (4.15, F2 + 0.05):
        box(m, -HX - 0.06, HX + 0.06, -HY - 0.06, HY + 0.06, z, z + 0.3, "ledge")
    for sx, sy in ((1, -1), (1, 1), (-1, 1)):
        x, y = sx * HX, sy * HY
        box(m, x - 0.6 if sx > 0 else x - 0.08, x + 0.08 if sx > 0 else x + 0.6, y - 0.6 if sy > 0 else y - 0.08, y + 0.08 if sy > 0 else y + 0.6, 1.0, EAVE - 0.5, "ledge")
    # 窓（1 階・2 階）。塔のある角はあける
    tx0, ty0, ts = TOWER
    for fl, (z0, z1) in enumerate(((1.6, 3.9), (F1 + 0.9, F2 - 0.4))):
        for k in range(5):
            x = -HX + 2 * HX * (k + 0.5) / 5
            if x - 0.8 > tx0 + ts:
                window(m, x, -HY, z0, z1, 1.3, "x", -1)
            window(m, x, HY, z0, z1, 1.3, "x", 1)
        for k in range(3):
            y = -HY + 2 * HY * (k + 0.5) / 3
            if y - 0.8 > ty0 + ts:
                window(m, -HX, y, z0, z1, 1.3, "y", -1)
            window(m, HX, y, z0, z1, 1.3, "y", 1)
    # 正面の入口: 白い石の大きなわくと、上の小さな三角の飾り
    box(m, 2.0, 5.6, -HY - 0.45, -HY + 0.05, 0.0, 4.4, "ledge")
    box(m, 2.6, 5.0, -HY - 0.55, -HY - 0.3, 0.0, 3.6, "fin")
    # 寄棟の屋根（灰色のスレート）と、正面の屋根窓 2 つ・えんとつ 2 本
    loft(m, [(-HX - 0.4, HX + 0.4, -HY - 0.4, HY + 0.4, EAVE - 0.05), (-HX + 4.0, HX - 4.0, -1.0, 1.0, EAVE + 5.0)], ["fin"], step=1e9, top="fin", under="ledge")
    for x in (-1.5, 6.5):
        box(m, x - 1.0, x + 1.0, -HY + 1.6, -HY + 3.6, EAVE + 0.6, EAVE + 2.6, "ledge", "fin")
        box(m, x - 0.6, x + 0.6, -HY + 1.5, -HY + 1.7, EAVE + 0.9, EAVE + 2.2, "fin")
    for x, y in ((3.0, 2.5), (-6.0, 1.5)):
        box(m, x - 0.5, x + 0.5, y - 0.5, y + 0.5, EAVE + 2.0, EAVE + 6.6, "red", "fin")
        box(m, x - 0.65, x + 0.65, y - 0.65, y + 0.65, EAVE + 6.3, EAVE + 6.8, "ledge", "fin")
    # 正面の左の角の塔: 四角い塔（白い帯つき）→ 8 角の台 → ドーム → てっぺんの飾り
    cx, cy = tx0 + ts / 2, ty0 + ts / 2
    box(m, tx0 - 0.3, tx0 + ts, ty0 - 0.3, ty0 + ts, 0.0, 13.0, "red", "red")
    for z0, z1 in ((0.0, 1.0), (F1 - 0.2, F1 + 0.25), (EAVE - 0.5, EAVE), (12.6, 13.2)):
        box(m, tx0 - 0.45, tx0 + ts + 0.15, ty0 - 0.45, ty0 + ts + 0.15, z0, z1, "ledge")
    for z0, z1 in ((1.6, 3.9), (F1 + 0.9, F2 - 0.4), (EAVE + 0.6, 12.2)):
        window(m, cx - 0.3, ty0 - 0.3, z0, z1, 1.2, "x", -1)
        window(m, tx0 - 0.3, cy - 0.3, z0, z1, 1.2, "y", -1)
    spin = math.pi / 8
    r8 = (ts * 0.5) / math.cos(math.pi / 8)
    rings_solid(m, [ring(cx - 0.15, cy - 0.15, r8 * 0.92, 8, 13.15, spin), ring(cx - 0.15, cy - 0.15, r8 * 0.92, 8, 14.4, spin)], ["ledge"], "fin", "ledge")
    dome = [ring(cx - 0.15, cy - 0.15, r8 * 0.92 * math.cos(a), 8, 14.35 + 3.0 * math.sin(a), spin) for a in (0.0, 0.45, 0.9, 1.25)]
    rings_solid(m, dome, ["fin", "fin", "fin"], "fin", "fin")
    rings_solid(m, [ring(cx - 0.15, cy - 0.15, 0.3, 8, 17.2), ring(cx - 0.15, cy - 0.15, 0.3, 8, 17.7), ring(cx - 0.15, cy - 0.15, 0.06, 8, 18.5)],
                ["ledge", "fin"], "fin", "fin")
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

KID = (7.0, -6.0, 0.0)
CAMS = (
    ("preview_redbrick.png", (-6.5, -8.5, 4.2), (0.0, 0.0, 1.8), 50, (1300, 900)),
    ("preview_redbrick_front.png", (1.5, -7.5, 1.6), (0.0, 0.0, 1.8), 55, (1300, 900)),
    ("preview_redbrick_back.png", (6.5, 7.5, 4.0), (0.0, 0.0, 1.6), 50, (1300, 900)),
    ("preview_redbrick_kid.png", (11.0, -12.0, 5.5), (1.0, -2.0, 1.5), 50, (1300, 900)),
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
