"""TOWN-MALL-001: 1/13 の新しい街の「ショッピングモール」（博多区那珂・竹下駅の近くの大きな商業施設のふんいき）を Blender で作る。
Ryota 2026-12-09「ららぽーと福岡をジオラマに追加して…」「すべてのランドマークは本物のようにクオリティの高いものを Blender で再現して取り込むようにして」。
プロジェクトの決まり（FUKUOKA LANDMARKS・2026-12-01）: 許可は取らない。公開された数字と配置からオリジナルの建物を作る。ロゴ・看板の名前・特徴的な形のコピーはしない。

数字のもと（2026-12-09 に文章だけを読んだ。写真はトレースしない）:
- 店のある棟は鉄骨の地上 5 階・地下 1 階、立体駐車場の棟は地上 7 階。敷地 約 86,600 m²・延床 約 206,400 m²・駐車 約 3,050 台
  （FASHIONSNAP 2021-07-13 の記事）。屋外の広場（だ円形の芝生の広場）がある。
- 1/13 の街の大きさにそろえる（ドームが 68 studs 幅）。5 階 = 1 階 1.8 studs で 9.0、駐車場 7 階 = 1.55 studs で 10.85。広さは区画に合わせて縮めた。
形: 白い 5 階の横長の箱・まん中の 2〜3 階分の大きなガラスの入口と大きなひさし・3 階から上の木の色のルーバー・西のかどのガラスの塔・
  屋上の駐車場と設備・うしろの立体駐車場（床と柱だけで、すき間から車の階が見える）・前の広場の木と街灯とベンチ・だ円の芝生。
名前・ロゴ・看板の字はない（「ショッピングモール」の看板は Luau の看板・Town13Mall.luau）。ロボの台と広場の敷石も Luau（当たりと見た目）。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    python3 assets/blender/town13_mall_kit.py -- <出力フォルダ>        （クラウドの pip の bpy 5.3.0）
    blender --background --factory-startup --python assets/blender/town13_mall_kit.py -- <出力フォルダ>
    MALL_PREVIEW=1 なら、確かめる絵も書く（Cycles・CPU・docs/proposals/town13_mall/）。
出力（基準点 = 街の基準点の目印 Origin_Marker_Town13Mall。Town13Kasuga と同じ置き方）:
    t13s_mall.fbx       Town13Mall   店の棟・立体駐車場・広場の木と街灯とベンチ（画像の組 dazaifu ＝上げ済み・新しい画像なし）
    t13s_kit.json       三角形・大きさ・SHA-256・当たりの箱（colliders。src/server/Town13Mall.luau の COLLIDERS と同じでないと止める）
座標: Blender の (x, y, z) = 新しい街の (x, z, 高さ)。正面 = -Y（扉の側・南の道の側）。
"""
import hashlib
import json
import math
import os
import random
import re
import sys

import bpy  # noqa: I001（pip の bpy は、bmesh より先に読む）
import bmesh
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", ".."))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(ARGS[0]) if ARGS else os.path.join(REPO, "assets", "meshes", "town13")
os.makedirs(OUT, exist_ok=True)

for ob in list(bpy.data.objects):  # pip の bpy の、はじめの箱などを消す
    bpy.data.objects.remove(ob)
scene = bpy.context.scene

# ---- 以下の画像の置き場所・Mesh は town13_tenmangu_kit.py（TOWN-036）の写し。画像の組 dazaifu の置き場所と同じでないといけない ----
GUTTER = 32
NAMES = [
    ["rock", "grass", "soil", "stone", "gravel"],  # 宝満山の岩はだ（上に草のふち）・段の上の草・山道の土・石だたみと石段・境内の白い砂利
    ["hiwada", "kawara", "verm", "gold", "bronze"],  # ひのきの皮の屋根・瓦・朱・金具・青銅（うしの像）
    ["honden", "renji", "shopfront", "machiya", "wood"],  # 本殿のかべ・回廊のかべ（連子窓）・店の正面・町家のかべ・こい色の木
    ["glass", "metal", "foliage", "forest", "white"],  # 博物館のガラス・屋根の金属・針葉樹の葉・遠くの森・白い石としっくい
]
CELL = 140
CELLS = {n: (32 + 204 * c, 32 + 204 * r, CELL, CELL) for r, row in enumerate(NAMES) for c, n in enumerate(row)}
TILED = {"rock", "grass", "soil", "stone", "gravel", "hiwada", "kawara", "verm", "wood", "metal", "foliage", "forest", "white", "bronze"}
for n, (x, y, w, h) in CELLS.items():
    assert x >= GUTTER and y >= GUTTER and x + w + GUTTER <= 1024 and y + h + GUTTER <= 1024, n
_names = list(CELLS)
for i, a in enumerate(_names):
    for b in _names[i + 1:]:
        (ax, ay, aw, ah), (bx, by, bw, bh) = CELLS[a], CELLS[b]
        g = 2 * GUTTER
        assert ax + aw + g <= bx or bx + bw + g <= ax or ay + ah + g <= by or by + bh + g <= ay, (a, b)
FULL = (0.0, 1.0, 0.0, 1.0)


class Mesh:
    """閉じた形を集めるメッシュ。面の向きは done() で外向きにそろえる"""

    def __init__(self, name):
        self.name, self.bm, self.cache = name, bmesh.new(), {}
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def new_solid(self):
        self.cache = {}  # 形ごとに頂点を分ける（となりの形と辺を共有しない＝閉じた形のまま）

    def vert(self, p):
        key = tuple(round(v, 5) for v in p)
        if key not in self.cache:
            self.cache[key] = self.bm.verts.new(p)
        return self.cache[key]

    def poly(self, pts, cell, uvs=None, sub=FULL):
        """pts = Blender の点。uvs = 置き場所の中の位置 0〜1（なければ、いちばん広い向きに投げる）。sub = 置き場所の一部だけを使う"""
        f = self.bm.faces.new([self.vert(p) for p in pts])
        x, y, w, h = CELLS[cell]
        if uvs is None:
            nrm = (Vector(pts[1]) - Vector(pts[0])).cross(Vector(pts[2]) - Vector(pts[0]))
            ax = max(range(3), key=lambda k: abs(nrm[k]))
            a, b = [(1, 2), (0, 2), (0, 1)][ax]
            us, vs = [p[a] for p in pts], [p[b] for p in pts]
            span = max(max(us) - min(us), max(vs) - min(vs), 1e-6)
            uvs = [((p[a] - min(us)) / span, (p[b] - min(vs)) / span) for p in pts]
        u0, u1, v0, v1 = sub
        for lp, (u, v) in zip(f.loops, uvs):
            uu = u0 + (u1 - u0) * min(max(u, 0.0), 1.0)
            vv = v0 + (v1 - v0) * min(max(v, 0.0), 1.0)
            lp[self.uv].uv = ((x + uu * w) / 1024, (y + vv * h) / 1024)
        return f

    def loft(self, rings, cells, caps=("stone", "stone"), tile=None, vband=None, sub=FULL):
        """rings = 下から上への輪（同じ数の点）。cells[k] = k 番目の帯の絵。tile = 横に 1 枚をはる長さ（なければ 1 面に 1 枚）。
        vband[k] = (v0, v1): k 番目の帯に、置き場所の縦のどこを使うか"""
        self.new_solid()
        n = len(rings[0])
        for k in range(len(rings) - 1):
            lo, hi = rings[k], rings[k + 1]
            va, vb = vband[k] if vband else (0.0, 1.0)
            for i in range(n):
                j = (i + 1) % n
                u = 1.0
                if tile:
                    u = min(1.0, max(0.12, math.dist(lo[i][:2], lo[j][:2]) / tile))
                if lo[i] == lo[j] and hi[i] == hi[j]:
                    continue
                pts, uvs = [lo[i], lo[j], hi[j], hi[i]], [(0, va), (u, va), (u, vb), (0, vb)]
                if hi[i] == hi[j]:
                    pts, uvs = pts[:3], uvs[:3]
                elif lo[i] == lo[j]:
                    pts, uvs = [lo[i], hi[j], hi[i]], [(0, va), (u, vb), (0, vb)]
                self.poly(pts, cells[k], uvs, sub)
        if caps[1]:
            self.poly(list(rings[-1]), caps[1], None, sub if caps[1] == cells[-1] else FULL)
        if caps[0]:
            self.poly(list(reversed(rings[0])), caps[0], None, sub if caps[0] == cells[0] else FULL)

    def prism(self, pts, z0, z1, side, top=None, under=None, tile=None, sub=FULL):
        self.loft([[(x, y, z0) for x, y in pts], [(x, y, z1) for x, y in pts]], [side], (under or side, top or side), tile, None, sub)

    def box(self, x0, x1, y0, y1, z0, z1, side, top=None, tile=None, under=None, sub=FULL):
        pts = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
        if tile:  # 長い面は tile ごとに分ける（上と下の面は、分けた点をぜんぶ持つ多角形＝閉じたまま）
            pts = []
            for a, b in (((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0))):
                n = max(1, round(math.dist(a, b) / tile))
                pts += [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n)]
        self.prism(pts, z0, z1, side, top, under, tile, sub)

    def cyl(self, cx, cy, r0, r1, z0, z1, side, top=None, seg=8, under=None, sub=FULL, spin=0.0):
        ring = lambda r, z: [(cx + r * math.cos(2 * math.pi * k / seg + spin), cy + r * math.sin(2 * math.pi * k / seg + spin), z) for k in range(seg)]
        if r1 <= 1e-4:
            self.new_solid()
            lo = ring(r0, z0)
            for i in range(seg):
                self.poly([lo[i], lo[(i + 1) % seg], (cx, cy, z1)], side, [(i / seg, 0), ((i + 1) / seg, 0), ((i + 0.5) / seg, 1)], sub)
            self.poly(list(reversed(lo)), under or side, None, sub)
            return
        self.loft([ring(r0, z0), ring(r1, z1)], [side], (under or top or side, top or side), None, None, sub)

    def bar(self, a, b, w, hgt, cell, sub=FULL):
        """a → b の四角い棒（w = 横のはば・hgt = 高さ）"""
        self.new_solid()
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        s = d.cross(Vector((0, 0, 1)))
        s = (s.normalized() if s.length > 1e-4 else Vector((1, 0, 0))) * (w / 2)
        t = s.normalized().cross(d) * (hgt / 2)
        q0 = [tuple(a + k) for k in (s + t, -s + t, -s - t, s - t)]
        q1 = [tuple(b + k) for k in (s + t, -s + t, -s - t, s - t)]
        for pts in [[q0[k], q0[(k + 1) % 4], q1[(k + 1) % 4], q1[k]] for k in range(4)] + [list(reversed(q0)), q1]:
            self.poly(pts, cell, [(0.05, 0.05), (0.95, 0.05), (0.95, 0.95), (0.05, 0.95)][:len(pts)], sub)

    def ell(self, cx, cy, cz, rx, ry, rz, cell, seg=8, rings=4, jitter=0.0, seed=0, sub=FULL, flat=None):
        """だ円の玉（上と下は小さな平らな面で閉じる）。flat（-0.95〜0）を渡すと、その高さから下を切る（0 = 半分の玉）"""
        rr = random.Random(seed)
        lat0 = math.asin(max(-0.95, min(0.0, flat))) if flat is not None else math.radians(-78)
        lats = [lat0 + (math.radians(78) - lat0) * q / rings for q in range(rings + 1)]
        noise = [[1 + jitter * (rr.random() - 0.5) * 2 for _ in range(seg)] for _ in lats]
        out = []
        for qi, lat in enumerate(lats):
            out.append([(cx + rx * math.cos(lat) * math.cos(2 * math.pi * k / seg) * noise[qi][k],
                         cy + ry * math.cos(lat) * math.sin(2 * math.pi * k / seg) * noise[qi][k],
                         cz + rz * math.sin(lat)) for k in range(seg)])
        self.loft(out, [cell] * rings, (cell, cell), None, [(q / rings, (q + 1) / rings) for q in range(rings)], sub)

    def extrude(self, profile, xs, axis, cells, cap, tile_cells=None, sub=FULL):
        """profile = 断面の点 [(a, b)]。axis = "x" なら (x, a=y, b=z)・"y" なら (a=x, y, b=z)。xs = 押し出す位置（2 つ以上）。
        cells[i] = 断面の i 番目の辺の絵（1 つなら全部同じ）"""
        self.new_solid()
        mk = (lambda x, a, b: (x, a, b)) if axis == "x" else (lambda x, a, b: (a, x, b))
        rings = [[mk(x, a, b) for (a, b) in profile] for x in xs]
        n = len(profile)
        for k in range(len(xs) - 1):
            lo, hi = rings[k], rings[k + 1]
            for i in range(n):
                j = (i + 1) % n
                c = cells[i] if isinstance(cells, list) else cells
                ln = math.dist(profile[i], profile[j])
                self.poly([lo[i], lo[j], hi[j], hi[i]], c, [(0, 0), (0, 1), (1, 1), (1, 0)] if ln > 0 else None, sub)
        self.poly(rings[-1], cap)
        self.poly(list(reversed(rings[0])), cap)

    def slab(self, x0, x1, y0, y1, z0, z1, cell, tile, side="stone"):
        """上の面だけを tile ごとの格子に分けた板（地面のしき石・砂利。閉じた形）"""
        self.new_solid()
        nx, ny = max(1, round((x1 - x0) / tile)), max(1, round((y1 - y0) / tile))
        X = [x0 + (x1 - x0) * i / nx for i in range(nx + 1)]
        Yv = [y0 + (y1 - y0) * j / ny for j in range(ny + 1)]
        for i in range(nx):
            for j in range(ny):
                self.poly([(X[i], Yv[j], z1), (X[i + 1], Yv[j], z1), (X[i + 1], Yv[j + 1], z1), (X[i], Yv[j + 1], z1)], cell,
                          [(0, 0), (1, 0), (1, 1), (0, 1)])
        rim = [(x, y0) for x in X[:-1]] + [(x1, y) for y in Yv[:-1]] + [(x, y1) for x in X[:0:-1]] + [(x0, y) for y in Yv[:0:-1]]
        for i in range(len(rim)):
            a, b = rim[i], rim[(i + 1) % len(rim)]
            self.poly([(a[0], a[1], z0), (b[0], b[1], z0), (b[0], b[1], z1), (a[0], a[1], z1)], side, [(0, 0), (1, 0), (1, 0.1), (0, 0.1)])
        self.poly([(x, y, z0) for (x, y) in reversed(rim)], side)

    def done(self):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        for f in self.bm.faces:
            f.smooth = True
        self.bm.normal_update()
        for e in self.bm.edges:  # 30 度より大きく折れる所は角にする
            e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(3.0) < math.radians(30)
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        ob = bpy.data.objects.new(self.name, me)
        scene.collection.objects.link(ob)
        return ob

def check_solid(ob):
    """つながった形ごとに、閉じていること・面の向きがそろっていること・外を向いていることを確かめる（だめなら止める）"""
    b = bmesh.new()
    b.from_mesh(ob.data)
    bmesh.ops.triangulate(b, faces=[f for f in b.faces if len(f.verts) > 3], quad_method="BEAUTY", ngon_method="EAR_CLIP")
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



# =============================== 置き場所と数（src/server/Town13Mall.luau・Town13Layout.LOTS.mall と同じでないと止める） ===============================
LOT = (-111.0, -74.0, 164.0, 242.0)  # x0, x1, z0, z1
_layout = open(os.path.join(REPO, "src", "shared", "Town13Layout.luau"), encoding="utf-8").read()
_m = re.search(r'mall = \{ owner = "TOWN-MALL-001", rect = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+) \}', _layout)
assert _m and tuple(float(v) for v in _m.groups()) == LOT, "Town13Layout.LOTS.mall と LOT がちがう"

X0, X1, Y0, Y1 = -110.0, -75.0, 187.0, 226.0  # 店の棟（Y0 = 正面＝広場の側）
FH = 1.8  # 1 階の高さ
TOP = 5 * FH  # 屋上 9.0
AX0, AX1 = -99.0, -86.0  # まん中のガラスの入口
TX0, TX1 = -78.5, -74.6  # 西のかどのガラスの塔
TTOP = 11.0
PX0, PX1, PY0, PY1 = -110.0, -88.0, 228.5, 241.0  # 立体駐車場
PH = 1.55  # 駐車場の 1 階の高さ（7 階）
PTOP = 7 * PH

bld = Mesh("Town13Mall_Building")
park = Mesh("Town13Mall_Parking")
yard = Mesh("Town13Mall_Plaza")


def glass_band(m, x0, x1, y_face, z0, z1, out=-1, depth=0.06):
    """正面（y = y_face）にはるガラスの帯（out = -1 で -Y 側へ出す）"""
    ya, yb = sorted((y_face, y_face + out * depth))
    m.box(x0, x1, ya, yb, z0, z1, "glass", tile=2.4)


def side_band(m, x_face, y0, y1, z0, z1, out, depth=0.06):
    xa, xb = sorted((x_face, x_face + out * depth))
    m.box(xa, xb, y0, y1, z0, z1, "glass", tile=2.4)


# ---- 店の棟 ----
bld.box(X0, X1, Y0, Y1, 0.0, TOP, "white", top="gravel", tile=5.0)
# 各階の床のふち（前と横に少し出る白い帯）
for k in range(1, 5):
    z = k * FH
    bld.box(X0 - 0.12, X1 + 0.12, Y0 - 0.22, Y0 + 0.2, z - 0.1, z + 0.08, "white", tile=6.0)
# 1 階の店のまど（白い柱のあいだのガラス）と、木の色の小さなひさし
bays = []
x = X0 + 0.6
while x + 3.2 <= AX0 - 0.6:
    bays.append((x, x + 3.0))
    x += 3.4
x = AX1 + 0.6
while x + 3.2 <= TX0 - 0.4:
    bays.append((x, x + 3.0))
    x += 3.4
for (a, b) in bays:
    glass_band(bld, a, b, Y0, 0.12, FH - 0.32)
    bld.box(a - 0.1, b + 0.1, Y0 - 0.7, Y0, FH - 0.38, FH - 0.26, "wood")
# 2 階の横長のまど
glass_band(bld, X0 + 0.4, AX0 - 0.3, Y0, FH + 0.35, 2 * FH - 0.35)
glass_band(bld, AX1 + 0.3, TX0 - 0.3, Y0, FH + 0.35, 2 * FH - 0.35)
# 3〜5 階: ガラスの帯の前に、たての木の色のルーバー
for (a, b) in ((X0 + 0.3, AX0 - 0.2), (AX1 + 0.2, TX0 - 0.2)):
    glass_band(bld, a, b, Y0, 2 * FH + 0.15, TOP - 0.25)
    n = int((b - a) / 0.75)
    for i in range(n + 1):
        fx = a + (b - a) * i / max(1, n)
        bld.box(fx - 0.07, fx + 0.07, Y0 - 0.5, Y0 - 0.06, 2 * FH + 0.05, TOP - 0.1, "wood")
# まん中の大きなガラスの入口（1〜4 階の高さ）・白い格子・入口の大きなひさしと細い柱
glass_band(bld, AX0, AX1, Y0, 0.05, 4 * FH, depth=0.3)
for i in range(9):
    fx = AX0 + (AX1 - AX0) * i / 8
    bld.box(fx - 0.06, fx + 0.06, Y0 - 0.42, Y0 - 0.3, 0.05, 4 * FH, "white")
for k in range(1, 4):
    bld.box(AX0, AX1, Y0 - 0.42, Y0 - 0.3, k * FH - 0.06, k * FH + 0.06, "white")
bld.box(AX0 - 2.0, AX1 + 2.0, Y0 - 3.6, Y0, 3.5, 3.8, "white", tile=4.0)
for cx in (AX0 - 1.5, AX1 + 1.5):
    bld.cyl(cx, Y0 - 3.2, 0.17, 0.17, 0.0, 3.5, "white", seg=10)
# 西のかどのガラスの塔（ほかより高い）と、上の白いふた
bld.box(TX0, TX1, Y0 - 0.6, Y0 + 5.0, 0.0, TTOP, "glass", top="white", tile=2.0)
bld.box(TX0 - 0.15, TX1 + 0.0, Y0 - 0.75, Y0 + 5.15, TTOP, TTOP + 0.3, "white")
# 横の面（東と西）の、2〜5 階のまどの帯
for k in range(1, 5):
    z0, z1 = k * FH + 0.4, (k + 1) * FH - 0.4
    side_band(bld, X0, Y0 + 2.0, Y1 - 2.0, z0, z1, -1)
    side_band(bld, X1, Y0 + 6.0, Y1 - 2.0, z0, z1, +1)
# 屋上: 低いかべ・駐車の白い線・止まっている車・設備の箱
for (a, b, c, d) in ((X0, X1, Y0, Y0 + 0.35), (X0, X1, Y1 - 0.35, Y1), (X0, X0 + 0.35, Y0 + 0.35, Y1 - 0.35), (X1 - 0.35, X1, Y0 + 0.35, Y1 - 0.35)):
    bld.box(a, b, c, d, TOP, TOP + 0.5, "white")
rng = random.Random(9)
car_cells = ["white", "white", "verm", "gold", "glass", "white", "stone"]
for row_y in (Y0 + 3.0, Y0 + 9.5, Y1 - 9.5, Y1 - 3.0):
    for i in range(12):
        lx = X0 + 1.5 + i * 2.1
        bld.box(lx - 0.04, lx + 0.04, row_y - 1.2, row_y + 1.2, TOP, TOP + 0.03, "white")
        if rng.random() < 0.55 and i < 11:
            cx = lx + 1.05
            cell = rng.choice(car_cells)
            bld.box(cx - 0.42, cx + 0.42, row_y - 0.95, row_y + 0.95, TOP + 0.08, TOP + 0.48, cell)
            bld.box(cx - 0.36, cx + 0.36, row_y - 0.45, row_y + 0.5, TOP + 0.48, TOP + 0.78, "glass")
for (a, b, c, d, h) in ((-88.0, -83.0, 214.0, 222.0, 1.2), (-86.0, -82.0, 205.0, 209.0, 0.9), (-108.0, -104.0, 218.0, 223.0, 1.4)):
    bld.box(a, b, c, d, TOP, TOP + h, "stone", top="gravel")

# ---- 立体駐車場（床と柱だけ。すき間から車の階が見える）----
for k in range(0, 8):
    z = k * PH
    park.box(PX0, PX1, PY0, PY1, z, z + 0.22, "stone", top="gravel", tile=4.0)  # 床
    if k >= 1:  # まわりの白い手すりのかべ
        for (a, b, c, d) in ((PX0, PX1, PY0, PY0 + 0.15), (PX0, PX1, PY1 - 0.15, PY1), (PX0, PX0 + 0.15, PY0 + 0.15, PY1 - 0.15), (PX1 - 0.15, PX1, PY0 + 0.15, PY1 - 0.15)):
            park.box(a, b, c, d, z + 0.22, z + 0.72, "white", tile=4.0)
for i in range(6):
    cx = PX0 + 0.3 + (PX1 - PX0 - 0.6) * i / 5
    for cy in (PY0 + 0.3, (PY0 + PY1) / 2, PY1 - 0.3):
        park.box(cx - 0.2, cx + 0.2, cy - 0.2, cy + 0.2, 0.0, PTOP, "white")
for k in range(0, 7):
    z = k * PH + 0.22
    for i in range(5):
        if rng.random() < 0.6:
            cx = PX0 + 2.2 + i * 4.3
            cy = PY0 + 2.0 if (i + k) % 2 else PY1 - 2.0
            cell = rng.choice(car_cells)
            park.box(cx - 0.42, cx + 0.42, cy - 0.95, cy + 0.95, z + 0.05, z + 0.45, cell)
            park.box(cx - 0.36, cx + 0.36, cy - 0.45, cy + 0.5, z + 0.45, z + 0.72, "glass")
# 店の棟と駐車場をつなぐ 3 階の通路
park.box(-101.0, -97.0, Y1, PY0, 2 * FH, 2 * FH + 0.9, "glass", top="white", under="white")

# ---- 広場（木・植えこみ・街灯・ベンチ・だ円の芝生。敷石とロボの台は Luau）----
def ellipse_disc(m, cx, cy, rx, ry, z0, z1, cell, seg=28):
    ring = lambda z: [(cx + rx * math.cos(2 * math.pi * k / seg), cy + ry * math.sin(2 * math.pi * k / seg), z) for k in range(seg)]
    m.loft([ring(z0), ring(z1)], ["stone"], ("stone", cell))


ellipse_disc(yard, -104.0, 176.0, 5.2, 8.0, 0.06, 0.16, "grass")
ellipse_disc(yard, -104.0, 176.0, 5.55, 8.35, 0.0, 0.1, "stone")
TREES = [(-109.0, 166.0), (-109.0, 185.0), (-98.5, 166.0), (-86.5, 166.0), (-76.4, 166.0), (-76.4, 176.0), (-76.4, 185.0), (-86.5, 185.0)]
for i, (tx, ty) in enumerate(TREES):
    yard.box(tx - 0.9, tx + 0.9, ty - 0.9, ty + 0.9, 0.0, 0.45, "stone", top="grass")
    yard.cyl(tx, ty, 0.17, 0.12, 0.45, 2.4, "wood", seg=7)
    yard.ell(tx, ty, 3.2, 1.45, 1.45, 1.25, "foliage", seg=9, rings=4, jitter=0.12, seed=i)
for (lx, ly) in ((-101.0, 168.0), (-84.0, 168.0), (-101.0, 183.0), (-84.0, 183.0)):
    yard.cyl(lx, ly, 0.09, 0.07, 0.0, 3.4, "white", seg=6)
    yard.box(lx - 0.32, lx + 0.32, ly - 0.14, ly + 0.14, 3.35, 3.5, "white")
for (bx, by) in ((-98.0, 184.6), (-87.0, 184.6), (-80.5, 171.0)):
    yard.box(bx - 1.1, bx + 1.1, by - 0.3, by + 0.3, 0.32, 0.42, "wood")
    for sx in (-0.85, 0.85):
        yard.box(bx + sx - 0.08, bx + sx + 0.08, by - 0.25, by + 0.25, 0.0, 0.32, "stone")

# =============================== MALL-ROBOT-REAL-001: 本物の大きなモールらしい作りこみ ===============================
# Ryota 2026-12-11「ららぽーと福岡…を本物と同じものにして」→ 名前・ロゴ・その建物だけの特ちょうのある形は写さない（FUKUOKA LANDMARKS の決まり）。
# どの大きなモールにもある作りだけを足す: まどのたての枠・横の面のたてのひれ・入口の回転ドアと植えこみ・屋上の庭と太陽光パネルと設備のファン・
# うらの荷物の入口・立体駐車場の階段の塔・広場の花だん・車止め・自転車置き場。当たりの箱（COLLIDERS）は変えない（足すのは当たりの中か、低い飾り）。
# 2 階の横長のまどのたての枠
for (a, b) in ((X0 + 0.4, AX0 - 0.3), (AX1 + 0.3, TX0 - 0.3)):
    n = int((b - a) / 1.2)
    for i in range(1, n):
        fx = a + (b - a) * i / n
        bld.box(fx - 0.05, fx + 0.05, Y0 - 0.12, Y0 - 0.06, FH + 0.35, 2 * FH - 0.35, "white")
# 横の面（東と西）のたてのひれ（2〜5 階・3 studs ごと）
for (xf, out, ya) in ((X0, -1, Y0 + 2.0), (X1, +1, Y0 + 6.0)):
    y = ya + 1.5
    while y < Y1 - 2.0:
        xa, xb = sorted((xf, xf + out * 0.35))
        bld.box(xa, xb, y - 0.08, y + 0.08, FH + 0.2, TOP - 0.1, "white")
        y += 3.0
# 入口: 回転ドアの丸いガラス（2 つ）・上のふた・入口の両わきの植えこみと低い木
for cx in (AX0 + 3.5, AX1 - 3.5):
    bld.cyl(cx, Y0 - 1.0, 0.95, 0.95, 0.0, 1.5, "glass", top="white", seg=14)
    bld.cyl(cx, Y0 - 1.0, 1.05, 1.05, 1.5, 1.68, "white", seg=14)
for i, cx in enumerate((AX0 - 1.0, AX1 + 1.0)):
    yard.box(cx - 0.8, cx + 0.8, Y0 - 2.4, Y0 - 0.9, 0.0, 0.5, "stone", top="grass")
    yard.ell(cx, Y0 - 1.65, 0.95, 0.75, 0.6, 0.5, "foliage", seg=7, rings=3, jitter=0.1, seed=40 + i)
# 屋上: まん中の帯に庭（植えこみと低い木）・東のはしに太陽光パネル・設備の箱の上のファン
for i in range(4):
    gx0 = X0 + 1.2 + i * 5.6
    bld.box(gx0, gx0 + 4.4, Y0 + 13.0, Y0 + 17.0, TOP, TOP + 0.4, "stone", top="grass")
    bld.ell(gx0 + 2.2, Y0 + 15.0, TOP + 1.0, 1.0, 1.0, 0.75, "foliage", seg=7, rings=3, jitter=0.12, seed=60 + i)
for j in range(5):
    py = Y0 + 12.5 + j * 1.6
    bld.box(-81.0, -76.0, py, py + 1.1, TOP + 0.35, TOP + 0.47, "glass")
    for sx in (-80.5, -76.5):
        bld.box(sx - 0.06, sx + 0.06, py + 0.4, py + 0.7, TOP, TOP + 0.35, "metal")
for (fx, fy, fz) in ((-86.0, 216.0, TOP + 1.2), (-84.5, 220.0, TOP + 1.2), (-106.0, 220.5, TOP + 1.4)):
    bld.cyl(fx, fy, 0.75, 0.75, fz, fz + 0.18, "metal", top="stone", seg=12)
# うら（北の面）: 荷物の入口の大きな戸（3 つ）とひさし
for dx in (-106.0, -96.0, -84.0):
    bld.box(dx - 1.6, dx + 1.6, Y1, Y1 + 0.08, 0.0, 1.5, "metal")
    bld.box(dx - 2.0, dx + 2.0, Y1, Y1 + 0.3, 1.62, 1.78, "white")  # 出しすぎると、うらを歩く子の頭がすりぬけるので短く（Codex 指摘）
# 立体駐車場: 西のかどの階段の塔（ガラスの帯）
park.box(PX1 - 2.4, PX1 - 0.2, PY0 + 0.2, PY0 + 2.6, 0.0, PTOP + 0.8, "white", top="metal")
park.box(PX1 - 2.46, PX1 - 0.14, PY0 + 0.9, PY0 + 1.9, 0.6, PTOP + 0.4, "glass")
# 広場: 花だん（前のふち）・車止め・自転車置き場
for i in range(5):
    fx = -97.0 + i * 3.0
    yard.box(fx - 1.0, fx + 1.0, 164.4, 165.4, 0.0, 0.32, "stone", top="grass")
    yard.ell(fx, 164.9, 0.42, 0.8, 0.35, 0.22, "foliage", seg=6, rings=2, jitter=0.15, seed=80 + i)
for i in range(6):
    yard.cyl(-107.5 + i * 0.9, 186.2, 0.1, 0.1, 0.0, 0.5, "metal", seg=6)
for i in range(5):
    bx = -82.0 + i * 0.8
    yard.bar((bx, 178.8, 0.0), (bx, 178.8, 0.45), 0.05, 0.05, "metal")
    yard.bar((bx, 178.3, 0.45), (bx, 179.3, 0.45), 0.05, 0.05, "metal")

# =============================== 当たりの箱（Luau の Town13Mall.COLLIDERS と同じ。y = 高さ） ===============================
COLLIDERS = [
    {"name": "Mall_Body", "x0": X0, "x1": X1, "y0": 0.0, "y1": TOP, "z0": Y0, "z1": Y1},
    {"name": "Mall_Tower", "x0": TX0, "x1": TX1, "y0": 0.0, "y1": TTOP + 0.3, "z0": Y0 - 0.6, "z1": Y0 + 5.0},
    {"name": "Mall_Canopy", "x0": AX0 - 2.0, "x1": AX1 + 2.0, "y0": 3.5, "y1": 3.8, "z0": Y0 - 3.6, "z1": Y0},
    {"name": "Mall_Parapet", "x0": X0, "x1": X1, "y0": TOP, "y1": TOP + 0.5, "z0": Y0, "z1": Y0 + 0.35},
    {"name": "Mall_Parapet", "x0": X0, "x1": X1, "y0": TOP, "y1": TOP + 0.5, "z0": Y1 - 0.35, "z1": Y1},
    {"name": "Mall_Parapet", "x0": X0, "x1": X0 + 0.35, "y0": TOP, "y1": TOP + 0.5, "z0": Y0 + 0.35, "z1": Y1 - 0.35},
    {"name": "Mall_Parapet", "x0": X1 - 0.35, "x1": X1, "y0": TOP, "y1": TOP + 0.5, "z0": Y0 + 0.35, "z1": Y1 - 0.35},
    {"name": "Mall_Parking", "x0": PX0, "x1": PX1, "y0": 0.0, "y1": PTOP + 0.94, "z0": PY0, "z1": PY1},
    # MALL-ROBOT-REAL-001: 入口の回転ドア（2 つ）。すりぬけないように当たりを足す
    {"name": "Mall_Door", "x0": AX0 + 3.5 - 1.05, "x1": AX0 + 3.5 + 1.05, "y0": 0.0, "y1": 1.68, "z0": Y0 - 2.05, "z1": Y0},
    {"name": "Mall_Door", "x0": AX1 - 3.5 - 1.05, "x1": AX1 - 3.5 + 1.05, "y0": 0.0, "y1": 1.68, "z0": Y0 - 2.05, "z1": Y0},
]

# =============================== 確かめと書き出し ===============================
built = []
for mm in (bld, park, yard):
    ob = mm.done()
    facts = check_solid(ob)
    ob.data.calc_loop_triangles()
    built.append((ob, facts, len(ob.data.loop_triangles)))
    print("TRI", ob.name, len(ob.data.loop_triangles))
TOTAL = sum(t for (_, _, t) in built)
print("TOTAL", TOTAL)
assert TOTAL <= 14000, "三角形が多すぎる: %d" % TOTAL  # MALL-ROBOT-REAL-001: 作りこみで 8000 → 14000


def bounds_of(obs):
    xs = [v.co.x for ob in obs for v in ob.data.vertices]
    ys = [v.co.y for ob in obs for v in ob.data.vertices]
    zs = [v.co.z for ob in obs for v in ob.data.vertices]
    return {"x0": round(min(xs), 3), "x1": round(max(xs), 3), "z0": round(min(ys), 3), "z1": round(max(ys), 3), "y0": round(min(zs), 3), "y1": round(max(zs), 3)}


BB = bounds_of([ob for (ob, _, _) in built])
print("BOUNDS", BB)
assert BB["x0"] >= LOT[0] and BB["x1"] <= LOT[1] and BB["z0"] >= LOT[2] and BB["z1"] <= LOT[3], ("区画から出る", BB)
for c in COLLIDERS:
    assert c["x0"] >= LOT[0] and c["x1"] <= LOT[1] and c["z0"] >= LOT[2] and c["z1"] <= LOT[3], c

plain = bpy.data.materials.new("TownDazaifuPBR")  # 画像をつながない材質（FBX に画像の場所を入れない）。Studio で dazaifu の 4 枚をはる
MODEL, FNAME = "Town13Mall", "t13s_mall.fbx"
coll = bpy.data.collections.new(MODEL)
scene.collection.children.link(coll)
for (ob, _, _) in built:
    scene.collection.objects.unlink(ob)
    coll.objects.link(ob)
    ob.data.materials.clear()
    ob.data.materials.append(plain)
mk = bpy.data.meshes.new("Origin_Marker_" + MODEL)
q = 0.1
mk.from_pydata([(x, y, z) for z in (-q, q) for y in (-q, q) for x in (-q, q)], [],
               [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
mk.materials.append(plain)
mko = bpy.data.objects.new("Origin_Marker_" + MODEL, mk)
coll.objects.link(mko)
path = os.path.join(OUT, FNAME)
bpy.ops.object.select_all(action="DESELECT")
for o in coll.objects:
    o.select_set(True)
bpy.context.view_layer.objects.active = coll.objects[0]
bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                         global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                         use_mesh_modifiers=False, use_tspace=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
data = open(path, "rb").read()
for bad in (b"/home/", b"/tmp/", b"/root", b"C:\\Users", b"/Users/", b".png"):
    assert bad not in data, "FBX に PC の場所が入った: %r" % bad
report = {"_comment": "TOWN-MALL-001 ショッピングモール（town13_mall_kit.py が書く）。座標 = 新しい街の座標（studs・x と z と高さ y）。"
                      "基準点 = 街の基準点（Origin_Marker_Town13Mall）。正面 = -Y（FBX）＝街の -z（扉の側）。画像の組 = dazaifu（上げ済み）。"
                      "colliders = 当たりの箱（Town13Mall.luau の COLLIDERS と同じ）",
          "texture_set": "dazaifu", "lot": dict(zip(("x0", "x1", "z0", "z1"), LOT)),
          "files": [{"file": FNAME, "model": MODEL, "meshes": [ob.name for (ob, _, _) in built], "tris": TOTAL,
                     "tris_each": {ob.name: t for (ob, _, t) in built}, "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest(),
                     "bounds": BB, "texture": "dazaifu", "solid": {ob.name: f for (ob, f, _) in built}}],
          "total_tris": TOTAL, "colliders": COLLIDERS}
with open(os.path.join(OUT, "t13s_kit.json"), "w", encoding="utf-8", newline="\n") as fh:
    json.dump(report, fh, ensure_ascii=False, indent=1)
print(MODEL, TOTAL, "tris", report["files"][0]["sha256"][:12])

# src/server/Town13Mall.luau の当たりの表が、この colliders と同じこと（ちがえば止める）
_lua_path = os.path.join(REPO, "src", "server", "Town13Mall.luau")
if os.path.exists(_lua_path):
    _lua = open(_lua_path, encoding="utf-8").read()
    _blk = re.search(r"Town13Mall\.COLLIDERS = \{\n(.*?)\n\}", _lua, re.S).group(1)
    _rows = [re.findall(r'"([^"]+)"|(-?[\d.]+)', ln) for ln in _blk.splitlines()]
    _got = [(r[0][0], *[round(float(v[1]), 3) for v in r[1:7]]) for r in _rows]
    _want = [(c["name"], *[round(c[k], 3) for k in ("x0", "x1", "y0", "y1", "z0", "z1")]) for c in COLLIDERS]
    assert _got == _want, "Town13Mall.luau の COLLIDERS が kit の colliders とちがう:\n%s\n%s" % (_got, _want)
    print("LUAU COLLIDERS OK")

if os.environ.get("MALL_PREVIEW") != "1":
    sys.exit(0)
sys.path.insert(0, os.path.join(REPO, "docs", "proposals", "town13_mall"))
import preview_mall  # noqa: E402

preview_mall.shoot(scene, plain, os.path.join(REPO, "assets", "meshes", "town13"),
                   os.environ.get("MALL_PREVIEW_DIR", os.path.join(REPO, "docs", "proposals", "town13_mall")))
