"""TOWN-021: 1/13 の新しい街の「博多の町」の見た目の部品（お祭りの神社・大きな鳥居・北の門・商店街のアーケード・町家 2 種）。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/town13_hakata_kit.py -- <出力フォルダ> [preview]
    （クラウドでは pip の bpy 5.3.0 で python3 からも動く: python3 assets/blender/town13_hakata_kit.py -- <出力フォルダ>）
出力: t13h_*.fbx・town13_hakata_kit.json（三角形・大きさ・基準点・閉じた形か）・preview の絵（preview を付けたとき）。

- 大きさは、src/shared/Town13YamakasaLayout.json の hakata（scripts/gen-town13-yamakasa.py）と同じ studs で作る（m ではない）。
  当たりは、その表の部品から Town13Hakata.luau が作る（メッシュは見た目だけ）
- 画像は新しく作らない。上げてある「hakata」の組（real_hakata_kit.py の運河のまち・五重の塔の画像。assets/textures/real_block/stage_j/hakata_*.png）の
  置き場所（CELLS）を使う。置き場所は real_hakata_kit.py の文字とくらべて確かめる。FBX には画像の場所を書かない（画像なしの素材で書き出す）
- 向き: どれも正面 = -Y・基準点 = 足もとのまん中（Town13Hakata.luau の MESHES と同じ）。Studio で置く向き（turn）: 0 = 正面が街の北（-z）
  神社は turn 90（正面 = 西 = 商店街の側）・大きな鳥居 turn 90・北の門 turn 0・アーケード turn 0・町家 turn 90
- 形は、本物の神社・商店街・町家の「よくある形」を自分で簡単にしたもの。実在の神社・店の名前・紋・ロゴ・看板の字・写真は使わない
- 子どもの目の高さ（studs 5 の子）で見て形がわかるように、細かい物（くぎ・風鈴など）は作らない。三角形は少なく
"""
import json
import math
import os
import sys

import bpy  # noqa: I001（pip の bpy は、bmesh より先に読む）
import bmesh
from mathutils import Vector

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(ARGS[0] if ARGS else "town13_hakata_out")
PREVIEW = len(ARGS) > 1 and ARGS[1] == "preview"
os.makedirs(OUT, exist_ok=True)
HERE = os.path.dirname(os.path.abspath(__file__))

for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob)
scene = bpy.context.scene

# ---- 上げてある hakata の組の置き場所（real_hakata_kit.py と同じ。1024 の画素・左下が 0） ----
NAMES = [
    ["band_red", "band_ochre", "band_purple", "band_teal"],
    ["shop", "water", "paving", "white"],
    ["tera", "tile", "eave", "gold"],
    ["metal", "steel"],
]
CELLS = {n: (32 + 256 * c, 32 + 256 * r, 192, 192) for r, row in enumerate(NAMES) for c, n in enumerate(row)}
_src = open(os.path.join(HERE, "real_hakata_kit.py"), encoding="utf-8").read()
assert "CELLS = {n: (32 + 256 * c, 32 + 256 * r, 192, 192) for r, row in enumerate(NAMES) for c, n in enumerate(row)}" in _src, "real_hakata_kit.py の置き場所の式が変わった"
for row in NAMES:
    assert ("[%s]" % ", ".join('"%s"' % n for n in row)) in _src, "real_hakata_kit.py の NAMES が変わった: %s" % row
# 1 つの置き場所の中で使う範囲（u0, v0, u1, v1）。eave の絵は朱のたて板（下 4 割）とクリームの帯がある
SUB = {"red": ("eave", (0.05, 0.05, 0.95, 0.40)), "cream": ("eave", (0.1, 0.52, 0.9, 0.58))}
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
        sub = (0.0, 0.0, 1.0, 1.0)
        if cell in SUB:
            cell, sub = SUB[cell]
        x, y, w, h = CELLS[cell]
        if uvs is None:
            # 面の向きに合わせて、いちばん広く見える 2 つの軸で絵をはる
            n = (Vector(pts[1]) - Vector(pts[0])).cross(Vector(pts[2]) - Vector(pts[1]))
            ax = max(range(3), key=lambda k: abs(n[k]))
            a, b = [k for k in range(3) if k != ax]
            us, vs = [p[a] for p in pts], [p[b] for p in pts]
            uvs = [((p[a] - min(us)) / max(max(us) - min(us), 1e-6), (p[b] - min(vs)) / max(max(vs) - min(vs), 1e-6)) for p in pts]
        for lp, (u, v) in zip(f.loops, uvs):
            u = sub[0] + (sub[2] - sub[0]) * min(max(u, 0), 1)
            v = sub[1] + (sub[3] - sub[1]) * min(max(v, 0), 1)
            lp[self.uv].uv = ((x + u * w) / 1024, (y + v * h) / 1024)

    def box(self, x0, x1, y0, y1, z0, z1, side, top=None, bottom=None):
        """閉じた箱（6 面・外向き）"""
        self.cache = {}
        top, bottom = top or side, bottom or side
        P = lambda x, y, z: (x, y, z)
        self.poly([P(x0, y0, z0), P(x1, y0, z0), P(x1, y0, z1), P(x0, y0, z1)], side, QUAD)  # 正面 -Y
        self.poly([P(x1, y1, z0), P(x0, y1, z0), P(x0, y1, z1), P(x1, y1, z1)], side, QUAD)
        self.poly([P(x1, y0, z0), P(x1, y1, z0), P(x1, y1, z1), P(x1, y0, z1)], side, QUAD)
        self.poly([P(x0, y1, z0), P(x0, y0, z0), P(x0, y0, z1), P(x0, y1, z1)], side, QUAD)
        self.poly([P(x0, y0, z1), P(x1, y0, z1), P(x1, y1, z1), P(x0, y1, z1)], top, QUAD)
        self.poly([P(x0, y1, z0), P(x1, y1, z0), P(x1, y0, z0), P(x0, y0, z0)], bottom, QUAD)

    def cyl(self, cx, cy, r, z0, z1, side, top=None, seg=8):
        self.cache = {}
        ring = lambda z: [(cx + r * math.cos(2 * math.pi * k / seg), cy + r * math.sin(2 * math.pi * k / seg), z) for k in range(seg)]
        lo, hi = ring(z0), ring(z1)
        for i in range(seg):
            j = (i + 1) % seg
            self.poly([lo[i], lo[j], hi[j], hi[i]], side, [(i / seg, 0), ((i + 1) / seg, 0), ((i + 1) / seg, 1), (i / seg, 1)])
        self.poly(hi, top or side)
        self.poly(list(reversed(lo)), top or side)

    def bar(self, a, b, w, hgt, cell):
        """a → b の四角い棒（閉じた形）"""
        self.cache = {}
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        s = d.cross(Vector((0, 0, 1)))
        s = (s.normalized() if s.length > 1e-4 else Vector((1, 0, 0))) * (w / 2)
        t = s.normalized().cross(d) * (hgt / 2)
        q0 = [tuple(a + k) for k in (s + t, -s + t, -s - t, s - t)]
        q1 = [tuple(b + k) for k in (s + t, -s + t, -s - t, s - t)]
        mid = (a + b) / 2
        for pts in [[q0[k], q0[(k + 1) % 4], q1[(k + 1) % 4], q1[k]] for k in range(4)] + [list(reversed(q0)), q1]:
            c = sum((Vector(p) for p in pts), Vector()) / 4
            if (Vector(pts[1]) - Vector(pts[0])).cross(Vector(pts[2]) - Vector(pts[1])).dot(c - mid) < 0:
                pts = list(reversed(pts))
            self.poly(pts, cell, QUAD)

    def extrude_x(self, prof, x0, x1, side, cap):
        """y-z の断面（左まわり・y が横・z が上）を x0〜x1 にのばした閉じた形。屋根に使う"""
        self.cache = {}
        n = len(prof)
        a = [(x0, y, z) for y, z in prof]
        b = [(x1, y, z) for y, z in prof]
        for i in range(n):
            j = (i + 1) % n
            self.poly([a[j], a[i], b[i], b[j]], side, [(0, 0), (1, 0), (1, 1), (0, 1)])
        self.poly(list(reversed(a)), cap)
        self.poly(b, cap)

    def done(self):
        bmesh.ops.triangulate(self.bm, faces=[f for f in self.bm.faces if len(f.verts) > 4])  # 5 角以上は三角に（タンジェントを書き出すため）
        bmesh.ops.recalc_face_normals(self.bm, faces=list(self.bm.faces))  # 閉じた形ごとに、面を外向きにそろえる
        self.bm.normal_update()
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        ob = bpy.data.objects.new(self.name, me)
        scene.collection.objects.link(ob)
        return ob


def _roof_loop(upper, thick):
    # upper: +y の軒 → 棟 → -y の軒。下の面は同じ形を thick 下げて逆にたどる（左まわりにするため、下の面の後に上の面）
    lower = [(y, z - thick) for y, z in upper]
    loop = list(reversed(lower)) + upper  # -y の軒の下 → ... → +y の軒の下 → +y の軒の上 → ... → -y の軒の上
    # 左まわり（y-z 平面で x+ から見て）にそろえる
    area = sum(loop[i][0] * loop[(i + 1) % len(loop)][1] - loop[(i + 1) % len(loop)][0] * loop[i][1] for i in range(len(loop)))
    return loop if area > 0 else list(reversed(loop))


# ======================= 神社（拝殿と本殿）t13h_shrine =======================
# 街の表: 拝殿 w 5 × d 8 × h 3.0（中心 x -113.5）・本殿 w 7 × d 10 × h 4.2（中心 x -121.5）・基準点 x -117.5。
# 正面 -Y = 西。Blender の y = -(街の x - (-117.5))・Blender の x = 街の z - 26
def make_shrine():
    m = Mesh("t13h_shrine")
    # 拝殿（y -6.5〜-1.5・x ±4）。台（石）・体（朱の柱と白いかべ = tera）・屋根（そりのある切妻・棟は x 方向 = 街の z）
    hy0, hy1, hx = -6.5, -1.5, 4.0
    m.box(-hx - 0.6, hx + 0.6, hy0 - 0.6, hy1 + 0.6, 0.0, 0.6, "paving")
    m.box(-hx, hx, hy0, hy1, 0.6, 3.6, "tera", "white", "paving")
    # 屋根: 断面は y 方向（拝殿の奥行き 5 → 軒は ±3.7）。棟の向きは x（街の z）。ここでは、y-z の断面を x にのばす
    prof = _roof_loop([(3.7 - 3.7 * k / 4, 3.6 + 1.9 * k / 4 - 0.28 * math.sin(math.pi * k / 4)) for k in range(5)] +
                      [(-3.7 * k / 4, 3.6 + 1.9 * (1 - k / 4) - 0.28 * math.sin(math.pi * (1 - k / 4))) for k in range(1, 5)], 0.35)
    m.extrude_x([(y + (hy0 + hy1) / 2, z) for y, z in prof], -hx - 1.3, hx + 1.3, "tile", "eave")
    m.box(-hx - 1.4, hx + 1.4, (hy0 + hy1) / 2 - 0.2, (hy0 + hy1) / 2 + 0.2, 5.45, 5.75, "gold")  # 棟（金）
    # 正面の朱の柱 2 本・さいせん箱・石段・しめなわ（クリーム）
    for x in (-hx + 0.3, hx - 0.3):
        m.cyl(x, hy0 - 0.05, 0.22, 0.6, 3.6, "red", "red")
    m.box(-1.2, 1.2, hy0 - 1.0, hy0 - 0.3, 0.6, 1.4, "tera", "eave")  # さいせん箱（台の上）
    for k in range(3):  # 石段: 台の前へ 1.25 まで（街の表の steps と同じ）
        m.box(-1.6, 1.6, hy0 - 0.6 - 0.41 * (k + 1), hy0 - 0.6 - 0.41 * k + 0.02, 0.0, 0.6 * (3 - k) / 3, "paving")
    m.bar((-hx + 0.4, hy0 - 0.2, 3.25), (hx - 0.4, hy0 - 0.2, 3.25), 0.28, 0.28, "cream")
    # 渡り廊下（y -1.5〜0.5）
    m.box(-1.2, 1.2, hy1, 0.6, 0.6, 3.0, "white", "tile", "paving")
    # 本殿（y 0.5〜7.5・x ±5）。高い台・体・大きなそりのある屋根・千木と鰹木（金）
    by0, by1, bx = 0.5, 7.5, 5.0
    m.box(-bx - 0.6, bx + 0.6, by0 - 0.1, by1 + 0.6, 0.0, 0.6, "paving")
    m.box(-bx, bx, by0, by1, 0.6, 4.8, "tera", "white", "paving")
    cy = (by0 + by1) / 2
    prof2 = _roof_loop([(4.9 - 4.9 * k / 4, 4.8 + 2.6 * k / 4 - 0.4 * math.sin(math.pi * k / 4)) for k in range(5)] +
                       [(-4.9 * k / 4, 4.8 + 2.6 * (1 - k / 4) - 0.4 * math.sin(math.pi * (1 - k / 4))) for k in range(1, 5)], 0.4)
    m.extrude_x([(y + cy, z) for y, z in prof2], -bx - 1.4, bx + 1.4, "tile", "eave")
    m.box(-bx - 1.5, bx + 1.5, cy - 0.25, cy + 0.25, 7.35, 7.7, "gold")
    for x in (-bx - 1.3, bx + 1.3):  # 千木（ちぎ）: 棟の両はしで交わる 2 本の板
        for s in (-1, 1):
            m.bar((x, cy - s * 0.2, 7.3), (x, cy + s * 0.9, 8.6), 0.18, 0.12, "gold")
    for x in (-3.0, -1.0, 1.0, 3.0):  # 鰹木（かつおぎ）
        m.bar((x, cy - 0.6, 7.85), (x, cy + 0.6, 7.85), 0.32, 0.32, "gold")
    # 本殿のまわりの縁（えん）と朱の高欄
    m.box(-bx - 0.5, bx + 0.5, by0 - 0.5, by1 + 0.5, 0.6, 0.8, "eave", "paving")
    return m.done()


# ======================= 大きな鳥居 t13h_torii_big・北の門 t13h_torii_gate =======================
def make_torii(name, w, h):
    """明神鳥居（柱 2 本・上の笠木はそりがある・島木・貫・額束・しめなわ）。くぐる向き = Y。基準点 = 足もとのまん中"""
    m = Mesh(name)
    t = max(0.5, h * 0.09)
    r = t * 1.1 / 2
    for x in (-w / 2, w / 2):
        m.cyl(x, 0, r, 0, h, "red", "red", 10)
        m.cyl(x, 0, r * 1.25, 0, 0.5, "steel", "steel", 10)  # 根巻き（黒）
    # 笠木（かさぎ・黒）と島木（しまぎ・朱）。両はしが少し上がる
    ext = w / 2 * 1.35
    for k in range(4):
        x0, x1 = -ext + 2 * ext * k / 4, -ext + 2 * ext * (k + 1) / 4
        lift = lambda x: 0.18 * (abs(x) / ext) ** 2 * h / 7
        m.bar((x0, 0, h + t * 0.75 + lift(x0)), (x1, 0, h + t * 0.75 + lift(x1)), t * 1.3, t * 0.5, "steel")
        m.bar((x0 * 0.94, 0, h + t * 0.25 + lift(x0) * 0.8), (x1 * 0.94, 0, h + t * 0.25 + lift(x1) * 0.8), t * 1.1, t * 0.5, "red")
    m.bar((-w / 2 * 1.12, 0, h * 0.74 + t * 0.35), (w / 2 * 1.12, 0, h * 0.74 + t * 0.35), t * 0.6, t * 0.7, "red")  # 貫（ぬき）
    m.box(-t * 0.35, t * 0.35, -t * 0.25, t * 0.25, h * 0.74 + t * 0.7, h, "red")  # 額束（字は入れない）
    m.bar((-w / 2 + r, -0.05, h * 0.62 + 0.15), (w / 2 - r, -0.05, h * 0.62 + 0.15), 0.3, 0.3, "cream")  # しめなわ
    return m.done()


# ======================= 商店街のアーケード t13h_arcade =======================
# 街の表: 通り x -84〜-58.4・z 23〜29・屋根 y 6.0、柱 x -84 -77.6 -71.2 -64.8 -58.4、店（北 z 18.5〜22.6・南 z 29.4〜33.5）。基準点 x -71.2・z 26
# Blender の x = 街の x + 71.2・y = 街の z - 26（北の店が -y）
SHOP_X = [(-84.0, -77.8), (-77.6, -71.4), (-71.2, -65.0), (-64.8, -59.6)]
POSTS = [-84.0, -77.6, -71.2, -64.8, -58.4]


def make_arcade():
    m = Mesh("t13h_arcade")
    X = lambda x: x + 71.2
    # 屋根: 半円に近いアーチの、すけた板（metal）を 6 枚の帯で。厚み 0.15
    x0, x1 = X(-86.0), X(-56.4)
    arch = []
    for k in range(5):  # 軽くするため 4 枚の帯（2026-12-01 街の三角形が上限をこえたため）
        a = math.pi * k / 4
        arch.append((3.4 * math.cos(a), 6.0 + 1.1 * math.sin(a)))
    loop = arch + [(y * 0.95, z - 0.15) for y, z in reversed(arch)]
    area = sum(loop[i][0] * loop[(i + 1) % len(loop)][1] - loop[(i + 1) % len(loop)][0] * loop[i][1] for i in range(len(loop)))
    m.extrude_x(loop if area > 0 else list(reversed(loop)), x0, x1, "metal", "steel")
    # 柱と、アーチの骨（柱の上の弓の形は、棒 6 本）
    for px in POSTS:
        for y in (-3.2, 3.2):
            m.cyl(X(px), y, 0.2, 0.0, 6.0, "steel", "steel", 6)
        m.bar((X(px), -3.2, 5.9), (X(px), 3.2, 5.9), 0.22, 0.22, "steel")  # 柱の上の梁 1 本（アーチの骨は作らない・軽くする）
    # 入口の門（両はし）: 太い梁（字の看板は Luau の看板。ここは形だけ）
    for gx in (X(-58.6), X(-83.8)):
        m.box(gx - 0.35, gx + 0.35, -3.4, 3.4, 4.8, 6.0, "eave", "eave")
    # 店の正面（北と南の 8 けん）: ガラスの店先（shop）・2 階のかべ（白）・ひさし（色の帯）
    bands = ["band_red", "band_ochre", "band_purple", "band_teal"]
    n = 0
    for zy0, zy1, face in ((18.5 - 26, 22.6 - 26, -1), (29.4 - 26, 33.5 - 26, 1)):
        for sx0, sx1 in SHOP_X:
            n += 1
            a, b = X(sx0), X(sx1)
            m.box(a, b, zy0, zy1, 0.0, 4.6, "white", "tile", "paving")
            front = zy1 if face == -1 else zy0  # 通りの側の面
            # 店先のガラスの面（少し前へ出した薄い板）
            fy0, fy1 = (front, front + 0.08) if face == -1 else (front - 0.08, front)
            m.box(a + 0.4, b - 0.4, fy0, fy1, 0.2, 2.8, "shop")
            # ひさし（色の帯）
            hy0, hy1 = (front, front + 0.9) if face == -1 else (front - 0.9, front)
            m.box(a + 0.2, b - 0.2, hy0, hy1, 2.9, 3.1, bands[n % 4])
    return m.done()


# ======================= 町家 t13h_machiya_a（2 階 3.8）・t13h_machiya_b（2 階 4.6） =======================
def make_machiya(name, h):
    """8 × 8 の町家。正面 -Y（街では西を向ける turn 90）。白いかべ・こい色の瓦の切妻（棟は x）・1 階の小屋根・格子・夜の窓（Night_）"""
    m = Mesh(name)
    m.box(-4.0, 4.0, -4.0, 4.0, 0.0, h, "white", "white", "paving")
    prof = _roof_loop([(4.4 - 4.4 * k / 3, h + 1.8 * k / 3 - 0.15 * math.sin(math.pi * k / 3)) for k in range(4)] +
                      [(-4.4 * k / 3, h + 1.8 * (1 - k / 3) - 0.15 * math.sin(math.pi * (1 - k / 3))) for k in range(1, 4)], 0.25)
    m.extrude_x(prof, -4.4, 4.4, "tile", "eave")
    m.box(-4.1, 4.1, -4.75, -4.0, 2.4, 2.6, "tile", "tile")  # 1 階の小さな屋根（正面）
    m.box(-3.4, 3.4, -4.06, -4.0, 0.3, 2.2, "steel")  # 1 階の格子と戸口（1 枚の板・軽くする）
    ob = m.done()
    # 夜の窓（2 階の正面）は、別の部品 Night_<name>（夕方と夜に光る。昼は見せない）
    w = Mesh("Night_" + name)
    w.box(-1.6, 1.6, -4.07, -4.0, h - 1.3, h - 0.5, "white")
    return [ob, w.done()]


def check_solid(ob):
    """つながった形ごとに、閉じていること・面の向きがそろっていることを確かめる"""
    b = bmesh.new()
    b.from_mesh(ob.data)
    opened = sum(1 for e in b.edges if len(e.link_faces) != 2)
    mixed = sum(1 for e in b.edges if len(e.link_faces) == 2 and not e.is_contiguous)
    b.free()
    return {"open_edges": opened, "mixed_edges": mixed}


parts = [make_shrine(), make_torii("t13h_torii_big", 10.0, 7.0), make_torii("t13h_torii_gate", 6.4, 6.4), make_arcade()]
parts += make_machiya("t13h_machiya_a", 3.8) + make_machiya("t13h_machiya_b", 4.6)

plain = bpy.data.materials.new("pbr_hakata")  # 上げてある hakata の画像は Studio ではる（FBX に画像の場所を書かない）
report = {}
for ob in parts:
    me = ob.data
    facts = check_solid(ob)
    me.materials.append(plain)
    me.calc_loop_triangles()
    lo = [round(min(v.co[k] for v in me.vertices), 3) for k in range(3)]
    hi = [round(max(v.co[k] for v in me.vertices), 3) for k in range(3)]
    uvs = [tuple(q.uv) for q in me.uv_layers["UVMap"].data]
    report[ob.name] = {"set": "hakata", "triangles": len(me.loop_triangles), "min_studs": lo, "max_studs": hi,
                       "bounds_studs": [round(hi[k] - lo[k], 3) for k in range(3)], "pivot": "足もとのまん中（0, 0, 0）", "front": "-Y",
                       "uv_in_0_1": all(0 <= a <= 1 and 0 <= b <= 1 for a, b in uvs), **facts}
    print("TRI", ob.name, report[ob.name]["triangles"], report[ob.name]["bounds_studs"], facts)
# 町家は、本体と夜の窓を 1 つの FBX に（2 つの部品）。ほかは 1 つずつ
groups = {"t13h_shrine": ["t13h_shrine"], "t13h_torii_big": ["t13h_torii_big"], "t13h_torii_gate": ["t13h_torii_gate"], "t13h_arcade": ["t13h_arcade"],
          "t13h_machiya_a": ["t13h_machiya_a", "Night_t13h_machiya_a"], "t13h_machiya_b": ["t13h_machiya_b", "Night_t13h_machiya_b"]}
for fbx, names in groups.items():
    for o in scene.objects:
        o.select_set(o.name in names)
    bpy.context.view_layer.objects.active = scene.objects[names[0]]
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, fbx + ".fbx"), use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_tspace=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
# こわせる町家の一覧（TOWN-023 が読む・TOWN-020 の kit.json と同じ形）。正本は src/shared/Town13YamakasaLayout.json（gen-town13-yamakasa.py）
_layout = json.load(open(os.path.join(HERE, "..", "..", "src", "shared", "Town13YamakasaLayout.json"), encoding="utf-8"))
report["breakables"] = _layout["breakables"]
json.dump(report, open(os.path.join(OUT, "town13_hakata_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("WROTE", OUT)

if not PREVIEW:
    sys.exit(0)

# ---- 確かめる絵（上げてある hakata の画像のリポジトリの控えをはる。部品の場所は街の表と同じ・絵のためだけ） ----
TEX = os.path.join(HERE, "..", "textures", "real_block", "stage_j")
mat = bpy.data.materials.new("show_hakata")
mat.use_nodes = True
nt = mat.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
for kind, sock in (("color", "Base Color"), ("roughness", "Roughness"), ("metalness", "Metallic")):
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(os.path.abspath(os.path.join(TEX, "hakata_%s.png" % kind)))
    if kind != "color":
        t.image.colorspace_settings.name = "Non-Color"
    nt.links.new(t.outputs["Color"], bsdf.inputs[sock])
glow = bpy.data.materials.new("show_night")
glow.use_nodes = True
gb = next(n for n in glow.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
gb.inputs["Base Color"].default_value = (0.08, 0.07, 0.06, 1)
for ob in parts:
    ob.data.materials[0] = glow if ob.name.startswith("Night_") else mat


def place(name, x, z, turn):
    """街の座標 → Blender の絵の場所（Blender の x = 街の x・y = -街の z。turn は Studio と同じ向き）"""
    ob = scene.objects[name]
    ob.location = (x, -z, 0)
    ob.rotation_euler = (0, 0, math.radians(turn + 180) if False else math.radians(-turn))


def block(x0, x1, z0, z1, y0, y1, col):
    mt = bpy.data.materials.new("show")
    mt.use_nodes = True
    b = next(n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in col) + (1.0,)
    b.inputs["Roughness"].default_value = 0.85
    q = bpy.data.meshes.new("show")
    v = [(x, -z, y) for y in (y0, y1) for z in (z0, z1) for x in (x0, x1)]
    q.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    q.materials.append(mt)
    scene.collection.objects.link(bpy.data.objects.new("show", q))


# 街の座標で並べる（Roblox の turn: 正面 -Y → 北。Blender の絵では y = -z なので、北 = +y。turn 90 = 正面が西 = +x）
def put(name, x, z, turn):
    ob = scene.objects[name]
    ob.location = (x, -z, 0.0)
    # Blender の正面 -Y を北（絵の +y）へ向けるのが turn 0 → 180 度まわす。turn 90（西 = +x）は、そこから時計まわり 90 度
    ob.rotation_euler = (0, 0, math.radians(180 - turn))


put("t13h_shrine", -117.5, 26, 90)
put("t13h_torii_big", -89, 26, 90)
put("t13h_torii_gate", -97, 9.2, 0)
put("t13h_arcade", -71.2, 26, 0)
k = 0
for col, (x0, x1) in enumerate(((-149.0, -141.0), (-139.5, -131.5))):
    for row, (z0, z1) in enumerate(((5.0, 13.0), (15.0, 23.0), (29.0, 37.0), (39.0, 47.0))):
        k += 1
        kit = "t13h_machiya_a" if k % 2 else "t13h_machiya_b"
        src = scene.objects[kit]
        for nm in (kit, "Night_" + kit):
            o = scene.objects[nm].copy()
            scene.collection.objects.link(o)
            o.location = ((x0 + x1) / 2, -(z0 + z1) / 2, 0.0)
            o.rotation_euler = (0, 0, math.radians(180 - 90))
for nm in ("t13h_machiya_a", "Night_t13h_machiya_a", "t13h_machiya_b", "Night_t13h_machiya_b"):
    scene.objects[nm].location = (0, 400, 0)
block(-152, -50, 2, 50, -0.05, 0.0, (206, 200, 186))  # 地面
block(-128, -90, 9, 44, 0.0, 0.05, (232, 226, 210))  # 神社の地面
block(-43.5, -31.5, 0, 60, -0.3, 0.02, (90, 160, 200))  # 那珂川（絵だけ）
for x0, x1, z0, z1 in ((-128, -100.6, 9, 9.4), (-93.4, -90, 9, 9.4), (-128, -90, 43.6, 44), (-128, -127.6, 9.4, 43.6), (-90.4, -90, 9.4, 20.6), (-90.4, -90, 31.4, 43.6)):
    block(x0, x1, z0, z1, 0, 0.9, (214, 62, 52))
for zc in (8.0, 14.5, 36.0, 42.5, 49.0, 55.5):
    block(-47.55, -45.65, zc - 2.1, zc + 2.1, 0, 1.4, (150, 110, 76))
    block(-48.2, -45.0, zc - 2.5, zc + 2.5, 3.6, 3.95, (206, 70, 60))


def kid(x, z):
    for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, 1, 0, 2, (38, 52, 92)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
        block(x + a, x + b, z - 0.5, z + 0.5, c0, d0, col)


kid(-62, 26)
kid(-100, 36)
world = bpy.data.worlds.new("W")
scene.world = world
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (0.62, 0.74, 0.9, 1)
bg.inputs[1].default_value = 0.8
sun = bpy.data.lights.new("Sun", "SUN")
sun.energy, sun.angle = 3.6, math.radians(1.0)
so = bpy.data.objects.new("Sun", sun)
so.rotation_euler = (math.radians(50), 0, math.radians(-30))
scene.collection.objects.link(so)
cam = bpy.data.cameras.new("C")
co = bpy.data.objects.new("C", cam)
scene.collection.objects.link(co)
scene.camera = co
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = int(os.environ.get("HAKATA_SAMPLES", "32"))
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "AgX"
SHOTS = (
    ("t13h_overview.png", (-50, 30, 62), (-98, -26, 0), 50, (1400, 900)),
    ("t13h_arcade.png", (-52, -26, 3.2), (-80, -26, 2.8), 70, (1200, 800)),
    ("t13h_shrine.png", (-86, -26, 3.5), (-115, -26, 4), 62, (1200, 800)),
    ("t13h_machiya.png", (-124, -2, 6), (-140, -20, 2), 55, (1200, 800)),
)
for fn, loc, look, fov, size in SHOTS:
    scene.render.resolution_x, scene.render.resolution_y = size
    cam.angle = math.radians(fov)
    co.location = loc
    co.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, fn)
    bpy.ops.render.render(write_still=True, scene=scene.name)
    print("saved", fn)
