"""TOWN-018 段階 J: 大濠のとなり（舞鶴公園）の、お城のやぐらと石垣を、公開されている数字をもとに作り直す。1/13 の 1 つの部品（yagura_b）。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/real_yagura_kit.py -- <出力フォルダ> [preview]
出力: yagura_b.fbx・yagura_b_kit.json・preview_*.png（preview = 0 なら絵をかかない）。
画像は、上げてある博多駅の組（assets/textures/real_block/stage_j/station_*.png）をそのまま使う。新しい画像は作らない。

数字のもと（2026-12-01 に読んだ。文章だけ・写真は使わない）:
- 木造 2 階建て（福岡市の報道発表 2025-03-07「潮見櫓の復元工事が竣工」）
- 高さ 10 m ほど・7 m ほどの土塁と石垣の上に立つ・しっくいの壁・北西の角に石落とし・瓦の屋根（NetIB-News 2025-03-25）
- 場所は舞鶴公園の三の丸広場の北西のすみ（福岡市の報道発表・中央区のページ）。最寄りは大濠公園駅
書かれていないので、自分で決めた数（設計値）: 1 階 11.8 × 9.8 m・2 階 7.9 × 5.9 m・階の高さ・屋根の形（下の階に腰屋根、上は入母屋）と、のき・
  窓の数と形・壁の下の暗い帯・石垣の広さ（44 × 47 m・今の試作の台 12 × 13 studs に合わせた）と傾き・上の芝・土べい・石段・松
  （石垣と土塁は、まとめて 7 m の石垣にした。高さ 10 m は、石垣の上から屋根の棟まで）
向き: 正面 = -Y（石段の側）・北 = +Y。やぐらは北西（-X・+Y）のすみ。基準点 = 石垣の底のまん中
写真・文字・ロゴ・外の素材なし。形を使ってよいかは確かめていない（古い建物の復元だが、一般に公開する前に見直す）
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
NAME = "yagura_b"

WALL_H = 7.0  # 石垣（と土塁）の高さ（公開されている「7 m ほど」）
YAGURA_H = 10.0  # 石垣の上から棟まで（公開されている「10 m ほど」）
HX, HY, BATTER = 22.0, 23.5, 2.6  # 石垣の上の半分の大きさ・すそが外へ出る長さ（設計値）
CX, CY = -11.0, 12.0  # やぐらのまん中（北西のすみ）
L1, W1, H1 = 11.8, 9.8, 3.7  # 1 階の壁（設計値）
L2, W2 = 7.9, 5.9  # 2 階の壁（設計値）

scene = bpy.data.scenes.new("RealYaguraKit")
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


def rect(cx, cy, hx, hy, z):
    return (cx - hx, cx + hx, cy - hy, cy + hy, z)


def hip(m, cx, cy, hx, hy, z, out, rise, top_hx, top_hy, thick=0.35):
    """寄棟の屋根（のきは out だけ出る）。のきの近くはゆるく、上は急（反り）。下の面は白いしっくい"""
    ex, ey = hx + out, hy + out
    ring = lambda t, s: rect(cx, cy, ex + (top_hx - ex) * s, ey + (top_hy - ey) * s, z + rise * t)
    loft(m, [rect(cx, cy, ex, ey, z - thick), rect(cx, cy, ex, ey, z), ring(0.32, 0.52), ring(1.0, 1.0)], ["fin", "fin", "fin"],
         step=1e9, top="fin", under="ledge")


def gable(m, cx, cy, hx, hy, z, rise):
    """入母屋の上の三角（棟は X の向き）。ななめの面は瓦・両はしの三角は白い壁"""
    m.cache = {}
    a = (cx - hx, cy - hy, z)
    b = (cx + hx, cy - hy, z)
    c = (cx + hx, cy + hy, z)
    d = (cx - hx, cy + hy, z)
    e = (cx - hx, cy, z + rise)
    f = (cx + hx, cy, z + rise)
    m.poly([a, b, f, e], "fin", QUAD)
    m.poly([c, d, e, f], "fin", QUAD)
    m.poly([b, c, f], "ledge", [(0, 0), (1, 0), (0.5, 1)])
    m.poly([d, a, e], "ledge", [(0, 0), (1, 0), (0.5, 1)])
    m.poly([d, c, b, a], "fin", QUAD)


def windows(m, cx, cy, hx, hy, z0, z1, n_long, n_short, w=1.1, out=0.14):
    """格子窓（壁から少し出た暗い四角）。長い辺（±Y）に n_long・短い辺（±X）に n_short"""
    for k in range(n_long):
        x = cx - hx + 2 * hx * (k + 0.5) / n_long
        box(m, x - w / 2, x + w / 2, cy - hy - out, cy - hy + 0.05, z0, z1, "fin")
        box(m, x - w / 2, x + w / 2, cy + hy - 0.05, cy + hy + out, z0, z1, "fin")
    for k in range(n_short):
        y = cy - hy + 2 * hy * (k + 0.5) / n_short
        box(m, cx - hx - out, cx - hx + 0.05, y - w / 2, y + w / 2, z0, z1, "fin")
        box(m, cx + hx - 0.05, cx + hx + out, y - w / 2, y + w / 2, z0, z1, "fin")


def pine(m, x, y, z0):
    trunk(m, x, y, z0, z0 + 4.6)
    gem(m, x + 0.4, y, z0 + 3.0, 3.2, 1.9)
    gem(m, x - 0.6, y + 0.3, z0 + 4.3, 2.3, 1.6)


def stairs(m, x0, x1, y0, n, rise, run, y1):
    """石段を 1 つの閉じた形で作る（横の面は 1 枚の多角形。段の箱を重ねると、面が重なってちらつくため）"""
    m.cache = {}
    prof = [(y0, 0.0)]
    for k in range(n):
        prof += [(y0 + run * k, rise * (k + 1)), (y0 + run * (k + 1) if k < n - 1 else y1, rise * (k + 1))]
    prof.append((y1, 0.0))
    m.poly([(x0, y, z) for y, z in prof], "roof", [((y - y0) / (y1 - y0), z / (rise * n)) for y, z in prof])
    m.poly([(x1, y, z) for y, z in reversed(prof)], "roof", [((y - y0) / (y1 - y0), z / (rise * n)) for y, z in reversed(prof)])
    for (ya, za), (yb, zb) in zip(prof, prof[1:] + prof[:1]):
        m.poly([(x0, ya, za), (x1, ya, za), (x1, yb, zb), (x0, yb, zb)], "roof", QUAD)


def make_part():
    m = Mesh(NAME)
    # 石垣（すそが外へ出て、上が急になる・石は灰色のます目の絵）と、上の芝
    loft(m, [rect(0, 0, HX + BATTER, HY + BATTER, 0.0), rect(0, 0, HX + BATTER * 0.36, HY + BATTER * 0.36, WALL_H * 0.6),
             rect(0, 0, HX, HY, WALL_H)], ["roof", "roof"], step=7.0, top="grass")
    box(m, -HX - 0.15, HX + 0.15, -HY - 0.15, -HY + 0.6, WALL_H - 0.05, WALL_H + 0.25, "roof", "roof", 7.0)  # 正面の上のふち石
    # 正面の石段（1 段 1 m・ふみ面 1.5 m）
    stairs(m, 3.0, 9.0, -HY - BATTER - 9.0, 7, 1.0, 1.5, -HY + 0.4)
    z0 = WALL_H
    # やぐらの 1 階: しっくいの白い壁・下の暗い帯・格子窓・北西の角の石落とし
    box(m, CX - L1 / 2, CX + L1 / 2, CY - W1 / 2, CY + W1 / 2, z0, z0 + H1, "ledge")
    box(m, CX - L1 / 2 - 0.06, CX + L1 / 2 + 0.06, CY - W1 / 2 - 0.06, CY + W1 / 2 + 0.06, z0, z0 + 0.9, "fin")
    windows(m, CX, CY, L1 / 2, W1 / 2, z0 + 1.7, z0 + 2.6, 3, 2)
    sx = CX - L1 / 2
    box(m, sx - 0.8, sx + 0.05, CY + W1 / 2 - 3.0, CY + W1 / 2 - 0.5, z0 + 1.2, z0 + 3.2, "ledge")
    box(m, sx - 0.95, sx + 0.05, CY + W1 / 2 - 3.15, CY + W1 / 2 - 0.35, z0 + 3.15, z0 + 3.45, "fin")
    # 1 階の上の腰屋根と、2 階
    hip(m, CX, CY, L1 / 2, W1 / 2, z0 + H1, 1.1, 1.45, L2 / 2, W2 / 2)
    box(m, CX - L2 / 2, CX + L2 / 2, CY - W2 / 2, CY + W2 / 2, z0 + H1, z0 + 7.3, "ledge")
    windows(m, CX, CY, L2 / 2, W2 / 2, z0 + 5.6, z0 + 6.4, 2, 1)
    # 上の入母屋の屋根: 寄棟の下の段・三角の妻・棟・両はしの鬼瓦
    hip(m, CX, CY, L2 / 2, W2 / 2, z0 + 7.3, 1.25, 1.35, L2 / 2 * 0.78, W2 / 2 * 0.42)
    gable(m, CX, CY, L2 / 2 * 0.78, W2 / 2 * 0.42, z0 + 8.65, 1.15)
    ridge0, ridge1 = z0 + 9.72, z0 + YAGURA_H
    box(m, CX - L2 / 2 * 0.78 - 0.2, CX + L2 / 2 * 0.78 + 0.2, CY - 0.22, CY + 0.22, ridge0, ridge1, "fin")
    for s in (-1, 1):
        x = CX + s * (L2 / 2 * 0.78 + 0.1)
        box(m, x - 0.18, x + 0.18, CY - 0.26, CY + 0.26, ridge0, ridge1 + 0.18, "fin")
    # 石垣の上の土べい（白い壁と瓦のふた）。やぐらのところはあける
    walls = [(CX + L1 / 2 + 1.0, HX - 0.4, HY - 0.9, HY - 0.4), (HX - 0.9, HX - 0.4, -HY + 0.8, HY - 0.4), (-HX + 0.4, -HX + 0.9, -HY + 0.8, CY - W1 / 2 - 1.0)]
    for x0, x1, y0, y1 in walls:
        box(m, x0, x1, y0, y1, z0, z0 + 1.9, "ledge", "ledge", 11.0)
        box(m, x0 - 0.25, x1 + 0.25, y0 - 0.25, y1 + 0.25, z0 + 1.85, z0 + 2.25, "fin", "fin", 11.0)
    # 松
    for x, y in ((8.0, -4.0), (13.0, 8.0), (-6.0, -12.0), (-16.0, -6.0)):
        pine(m, x, y, z0)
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

KID = (2.0, -11.5, 0.0)
CAMS = (
    ("preview_yagura.png", (15.0, -19.0, 9.0), (-1.0, 1.0, 2.2), 48, (1300, 900)),
    ("preview_yagura_close.png", (3.2, -3.4, 4.6), (-3.0, 3.3, 3.2), 52, (1300, 900)),
    ("preview_yagura_kid.png", (6.5, -17.5, 5.2), (-0.5, 0.0, 2.0), 52, (1300, 900)),
    ("preview_yagura_nw.png", (-13.0, 15.0, 7.5), (-2.5, 3.0, 3.0), 48, (1300, 900)),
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
