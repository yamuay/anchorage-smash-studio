"""TOWN-018 段階 J: 博多の運河のまち・五重の塔・空港のターミナルと管制塔を、公開されている数字をもとに作り直す。1/13 で、1 つずつの部品。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/real_hakata_kit.py -- <出力フォルダ> [size]
    （クラウドでは pip の bpy 5.3.0 で python3 からも動く: python3 assets/blender/real_hakata_kit.py -- <出力フォルダ>）
出力: canal_b.fbx・pagoda_b.fbx・terminal_b.fbx・ctower_b.fbx・hakata_color/_normal/_roughness/_metalness.png・hakata_kit.json・preview_*.png。
size = 0 なら形だけを調べる。

数字のもと（2026-12-01 に、文章だけを調べる担当の Claude が読んだ。写真は使わない）:
- 運河のまち（福岡市のページ「キャナルシティ博多」・福岡市の観光サイト・Wikipedia 英語版）:
  中央に約 180 m の運河・敷地 約 34,500 m²・地上 13 階（いちばん高い所）・ホテル 2 つ・常設の劇場・曲がった形の多い建物・音楽で動く噴水
- 五重の塔（福岡市のページ 2011-06-28・ウォーカープラス 2017-10-17）: 相輪まで入れて高さ 25.9 m（市は約 26 m）・総ひのき造り・
  くぎを使わない木の組み・まん中の柱と各階の屋根がはなれた形・2011 年に建った
- 管制塔（国土交通省の発表 2024-11-27・Aviation Wire・日刊工業新聞の記事）: 上のレーダードームを除いた高さ 90.9 m・
  2024-12-05 に使いはじめた・国際線のターミナルの近く（今のゲームの空港とは場所の考え方がちがうが、試作ではターミナルのとなりに置く）
- ターミナル: 長さ・階・高さ・屋根の形は、読んだページに書かれていなかった（全部、設計値）
書かれていないので、自分で決めた数（設計値）: 運河のはば 12 m・左右の建物の曲がり方と段と色の帯・ホテルの形・橋と舞台・
  五重の塔の 1 階のはば 6.0 m と、上へ細くなる割合・屋根の出とそり・朱の色（「総ひのき」とだけ書かれていて、色は書かれていない）・
  ターミナルの全部（長さは 1/13 にすると長すぎるので、まん中の 150 m だけ・3 階・高さ 22 m）・
  管制塔の柱の形・窓の部屋（82〜88 m）・レーダードームの大きさ・下の建物
運河のまちの敷地は 1/13 の通りに入らないので、運河の向きに細い 100 × 200 m だけを作る（運河の長さ 180 m は実物どおり）
写真・文字・ロゴ・外の素材なし（面のもようは、全部このスクリプトの計算）。形を使ってよいかは確かめていない（一般に公開する前に見直す）
向き: どれも正面（大通りの側）= -Y。基準点 = 正面のまん中の下（管制塔と五重の塔は、まん中の下）
"""
import json
import math
import os
import sys

import bpy  # noqa: I001（pip の bpy は、bmesh より先に読む）
import bmesh
import numpy as np
from mathutils import Matrix, Vector

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(ARGS[0] if ARGS else "hakata_out")
SIZE = int(ARGS[1]) if len(ARGS) > 1 else 1024
os.makedirs(OUT, exist_ok=True)
K = (1 / 13) / 0.28  # m → 1/13 の studs

for ob in list(bpy.data.objects):  # pip の bpy は、はじめの箱などがあるので消す
    bpy.data.objects.remove(ob)
scene = bpy.context.scene  # 何も入っていない、はじめの場面を使う（保存しない）

# ---- 画像の置き場所（1024 のときの画素・左下が 0）。4 × 4 の格子・まわりを 32 画素のばす（計画の 25 章） ----
GUTTER = 32
NAMES = [
    ["band_red", "band_ochre", "band_purple", "band_teal"],  # 運河のまちの段（1 枚 = はば 12 m × 1 段 5.5 m）
    ["shop", "water", "paving", "white"],
    ["tera", "tile", "eave", "gold"],  # 五重の塔
    ["metal", "steel"],
]
CELLS = {n: (32 + 256 * c, 32 + 256 * r, 192, 192) for r, row in enumerate(NAMES) for c, n in enumerate(row)}
TILED = {"band_red", "band_ochre", "band_purple", "band_teal", "shop", "water", "paving", "tera", "tile", "metal"}
# 空港のターミナルと管制塔は、新しい画像を作らず、上げてある海のタワーの組（tower・real_tower_kit.py）を使う。
# 置き場所は real_tower_kit.py の CELLS と同じ（下で、ファイルの文字とくらべて確かめる）
TOWER_CELLS = {
    "mirror": (32, 32, 440, 440), "deck": (536, 32, 440, 180), "hall": (536, 276, 440, 180),
    "white": (32, 536, 100, 100), "steel": (196, 536, 100, 100), "stone": (360, 536, 100, 100), "red": (524, 536, 100, 100),
    "roof": (688, 536, 200, 200), "louver": (32, 700, 300, 140),
}
_tower_src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "real_tower_kit.py"), encoding="utf-8").read()
assert all(('"%s": %s' % (k, v)) in _tower_src for k, v in TOWER_CELLS.items()), "real_tower_kit.py の置き場所が変わった"
# 空港で使う名前 → tower の組の置き場所
AIRPORT = {"termglass": "hall", "cab": "deck", "metal": "roof", "steel": "steel", "white": "white", "paving": "stone"}
for n, (x, y, w, h) in CELLS.items():
    assert x >= GUTTER and y >= GUTTER and x + w + GUTTER <= 1024 and y + h + GUTTER <= 1024, n
names = list(CELLS)
for i, a in enumerate(names):
    for b in names[i + 1:]:
        (ax, ay, aw, ah), (bx, by, bw, bh) = CELLS[a], CELLS[b]
        g = 2 * GUTTER
        assert ax + aw + g <= bx or bx + bw + g <= ax or ay + ah + g <= by or by + bh + g <= ay, (a, b)
QUAD = [(0, 0), (1, 0), (1, 1), (0, 1)]


class Mesh:
    def __init__(self, name, table=None):
        self.name, self.bm, self.cache = name, bmesh.new(), {}
        self.table = table  # None = hakata の組・AIRPORT = tower の組
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def vert(self, p):
        key = tuple(round(v, 5) for v in p)
        if key not in self.cache:
            self.cache[key] = self.bm.verts.new(p)
        return self.cache[key]

    def poly(self, pts, cell, uvs=None):
        """外から見て左まわり。uvs は置き場所の中の位置（なければ、上から見た形に合わせる）"""
        f = self.bm.faces.new([self.vert(p) for p in pts])
        x, y, w, h = TOWER_CELLS[self.table[cell]] if self.table else CELLS[cell]
        if uvs is None:
            xs, ys = [p[0] for p in pts], [p[1] for p in pts]
            uvs = [((p[0] - min(xs)) / max(max(xs) - min(xs), 1e-6), (p[1] - min(ys)) / max(max(ys) - min(ys), 1e-6)) for p in pts]
        for lp, (u, v) in zip(f.loops, uvs):
            lp[self.uv].uv = ((x + min(max(u, 0), 1) * w) / 1024, (y + min(max(v, 0), 1) * h) / 1024)

    def loft(self, rings, cells, caps=("paving", "paving"), tile=None):
        """rings = 下から上への輪（同じ数の 3D の点・上から見て左まわり）。cells[k] = k 番目の帯の絵。
        tile = 横に 1 枚の絵をはる長さ（m）。なければ 1 面に 1 枚"""
        self.cache = {}
        n = len(rings[0])
        for k in range(len(rings) - 1):
            lo, hi = rings[k], rings[k + 1]
            for i in range(n):
                j = (i + 1) % n
                u = 1.0
                if tile:
                    u = min(1.0, max(0.15, math.dist(lo[i][:2], lo[j][:2]) / tile))
                self.poly([lo[i], lo[j], hi[j], hi[i]], cells[k], [(0, 0), (u, 0), (u, 1), (0, 1)])
        if caps[1]:
            self.poly(list(rings[-1]), caps[1])
        if caps[0]:
            self.poly(list(reversed(rings[0])), caps[0])

    def prism(self, pts, z0, z1, side, top="metal", under="paving", tile=None):
        self.loft([[(x, y, z0) for x, y in pts], [(x, y, z1) for x, y in pts]], [side], (under, top), tile)

    def box(self, x0, x1, y0, y1, z0, z1, side, top=None, tile=None):
        pts = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
        if tile:  # 長い面は、tile ごとに分ける
            pts = []
            for a, b in (((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0))):
                n = max(1, round(math.dist(a, b) / tile))
                pts += [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n)]
        self.prism(pts, z0, z1, side, top or side, side, tile)

    def bar(self, a, b, w, hgt, cell):
        """a → b の四角い棒（w = 横のはば・hgt = 高さ。両はしを閉じる）"""
        self.cache = {}
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        s = d.cross(Vector((0, 0, 1)))
        s = (s.normalized() if s.length > 1e-4 else Vector((1, 0, 0))) * (w / 2)
        t = s.normalized().cross(d) * (hgt / 2)
        q0 = [tuple(a + k) for k in (s + t, -s + t, -s - t, s - t)]
        q1 = [tuple(b + k) for k in (s + t, -s + t, -s - t, s - t)]
        middle = (a + b) / 2
        for pts in [[q0[k], q0[(k + 1) % 4], q1[(k + 1) % 4], q1[k]] for k in range(4)] + [list(reversed(q0)), q1]:
            c = sum((Vector(p) for p in pts), Vector()) / 4
            if (Vector(pts[1]) - Vector(pts[0])).cross(Vector(pts[2]) - Vector(pts[1])).dot(c - middle) < 0:
                pts = list(reversed(pts))
            self.poly(pts, cell, [(0.1, 0.1), (0.9, 0.1), (0.9, 0.9), (0.1, 0.9)])

    def cyl(self, cx, cy, r0, r1, z0, z1, side, top=None, seg=12, under=None):
        ring = lambda r, z: [(cx + r * math.cos(2 * math.pi * k / seg), cy + r * math.sin(2 * math.pi * k / seg), z) for k in range(seg)]
        self.loft([ring(r0, z0), ring(r1, z1)], [side], (under or top or side, top or side))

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


def ngon(r, n, spin=0.0, cx=0.0, cy=0.0):
    return [(cx + r * math.cos(math.radians(360.0 * k / n + spin)), cy + r * math.sin(math.radians(360.0 * k / n + spin))) for k in range(n)]


# ======================= 運河のまち canal_b =======================
CANAL_LEN, CANAL_W, SITE_W, SITE_D = 180.0, 12.0, 100.0, 216.0
HOTEL_X, HOTEL_Y0, HOTEL_DIP = 52.0, 196.0, 8.0  # ホテルの正面: はし y = 196 m・まん中は 8 m おく（運河をかこむ、へこんだ面）
LAYER = 5.5  # 1 段の高さ（設計値）
CANAL_Y0 = 10.0  # 正面から運河のはじまりまで


def inner_x(y, side, k):
    """運河ぞいの、曲がった面の x。y = 正面からの長さ・side = -1（西）/ 1（東）・k = 何段目（上ほど、うしろへ下がる）"""
    t = min(1.0, max(0.0, (y - CANAL_Y0) / CANAL_LEN))
    bulge = 9.0 * math.sin(math.pi * t) * (1 if side < 0 else 0.7) + 3.0 * math.sin(3 * math.pi * t + (0 if side < 0 else 1.2))
    return side * (CANAL_W / 2 + 3.0 + bulge + 2.2 * k)


def hotel_front(x):
    return HOTEL_Y0 + HOTEL_DIP * (1 - (x / HOTEL_X) ** 2)


def make_canal():
    m = Mesh("canal_b")
    # 運河の水（地面より少し高い板）と、ふちの低いかべ
    # 水の上の面は、12 m ごとに絵を 1 枚（1 枚の大きな面にすると、絵がのびる）
    m.cache = {}
    wy = [CANAL_Y0 + CANAL_LEN * q / 15 for q in range(16)]
    wx = (-CANAL_W / 2, CANAL_W / 2)
    for a, b in zip(wy, wy[1:]):
        m.poly([(wx[0], a, 0.25), (wx[1], a, 0.25), (wx[1], b, 0.25), (wx[0], b, 0.25)], "water", QUAD)
        m.poly([(wx[0], b, 0.0), (wx[1], b, 0.0), (wx[1], a, 0.0), (wx[0], a, 0.0)], "paving", QUAD)
        m.poly([(wx[0], b, 0.0), (wx[0], a, 0.0), (wx[0], a, 0.25), (wx[0], b, 0.25)], "white", QUAD)
        m.poly([(wx[1], a, 0.0), (wx[1], b, 0.0), (wx[1], b, 0.25), (wx[1], a, 0.25)], "white", QUAD)
    m.poly([(wx[0], wy[0], 0.0), (wx[1], wy[0], 0.0), (wx[1], wy[0], 0.25), (wx[0], wy[0], 0.25)], "white", QUAD)
    m.poly([(wx[1], wy[-1], 0.0), (wx[0], wy[-1], 0.0), (wx[0], wy[-1], 0.25), (wx[1], wy[-1], 0.25)], "white", QUAD)
    for s in (-1, 1):
        x = s * (CANAL_W / 2 + 0.35)
        m.box(min(x - 0.35, x + 0.35), max(x - 0.35, x + 0.35), CANAL_Y0, CANAL_Y0 + CANAL_LEN, 0.0, 0.9, "white", "white", tile=12.0)
    # 左右の曲がった建物: 段ごとに色の帯（下は店のガラス）。上の段ほど運河から下がり、段の上がテラスになる
    colors = {-1: ["shop", "band_red", "band_ochre", "band_purple", "band_red"], 1: ["shop", "band_teal", "band_purple", "band_ochre", "band_teal"]}
    heights = {-1: 5, 1: 4}
    ys = [CANAL_Y0 - 6.0 + (CANAL_LEN + 12.0) * q / 16 for q in range(17)]
    for s in (-1, 1):
        outer = s * SITE_W / 2
        for k in range(heights[s]):
            z0, z1 = k * LAYER, (k + 1) * LAYER
            inner = [(inner_x(y, s, k), y) for y in ys]
            back = [(outer, ys[-1]), (outer, ys[0])]
            pts = inner + back
            if s > 0:  # 左まわりにする
                pts = list(reversed(pts))
            # 段の上の白い手すりは、形にすると三角形が多いので、絵の下の白い帯で表す
            m.prism(pts, z0 if k == 0 else z0 - 0.02 * k, z1, colors[s][k], "white", "paving", tile=12.0)
        # 屋上の機械（低い箱 3 つ・設計値）
        for y in (60.0, 110.0, 160.0):
            x = s * (SITE_W / 2 - 12.0)
            m.box(x - 5, x + 5, y - 4, y + 4, heights[s] * LAYER, heights[s] * LAYER + 2.2, "metal", "white")
    # 奥のホテル（13 階・設計値 48 m）: 運河の終わりを、曲がった面でかこむ
    # 前の版は、弧が裏の辺（200 m）より後ろまで出て、外形が自分と交差していた（PR #161 の Codex P2）。
    # 正面は、はしからまん中へ、おくへ下がる 1 本の線（x が左から右へ・どの点も裏の辺より前）
    front = [(x, hotel_front(x)) for x in (-HOTEL_X + 2 * HOTEL_X * q / 14 for q in range(15))]
    assert all(y < SITE_D - 8.0 for _, y in front)
    hotel = front + [(HOTEL_X, SITE_D), (-HOTEL_X, SITE_D)]  # 上から見て左まわり
    rings, cells = [], []
    for k, (z, cell) in enumerate(((0.0, "shop"), (5.5, "band_ochre"), (16.5, "band_ochre"), (27.5, "band_ochre"), (38.5, "band_ochre"), (48.0, None))):
        rings.append([(x, y, z) for x, y in hotel])
        if cell:
            cells.append(cell)
    m.loft(rings, cells, ("paving", "metal"), tile=12.0)
    m.box(-20, 20, HOTEL_Y0 + HOTEL_DIP + 1.0, SITE_D - 1.0, 48.0, 51.0, "white", "metal")
    # まん中の円い舞台（運河の中・設計値）と、2 本の橋
    sy = CANAL_Y0 + CANAL_LEN * 0.48
    m.cyl(0, sy, 8.0, 8.0, 0.0, 0.8, "white", "paving", 20)
    m.cyl(0, sy, 6.5, 6.5, 0.8, 1.4, "white", "paving", 20)
    for t, z in ((0.25, 5.5), (0.72, 11.0)):
        y = CANAL_Y0 + CANAL_LEN * t
        xa, xb = inner_x(y, -1, 0), inner_x(y, 1, 0)
        m.box(xa - 0.5, xb + 0.5, y - 2.0, y + 2.0, z - 0.6, z, "white", "paving")
        m.bar((xa, y - 1.9, z + 0.6), (xb, y - 1.9, z + 0.6), 0.2, 1.2, "steel")
        m.bar((xa, y + 1.9, z + 0.6), (xb, y + 1.9, z + 0.6), 0.2, 1.2, "steel")
    # 噴水の白い柱（音楽で動く噴水を、水の柱 5 本で表す。見た目だけ）
    for k in range(5):
        y = CANAL_Y0 + 30.0 + 8.0 * k
        m.cyl(0, y, 0.35, 0.12, 0.25, 3.0 + 1.5 * (k % 2), "white", None, 6)
    # 正面の入口の門（大通りの側・設計値）
    for x in (-14.0, 14.0):
        m.box(x - 1.2, x + 1.2, -1.0, 1.4, 0.0, 9.0, "band_red", "metal")
    m.box(-15.5, 15.5, -1.4, 1.8, 9.0, 10.4, "white", "metal")
    return m.done()


# ======================= 五重の塔 pagoda_b =======================
PAGODA_TOP, PAGODA_W0, PAGODA_W4 = 25.9, 6.0, 4.2
BASE_H = 1.2
STORY = [3.2, 2.6, 2.5, 2.4, 2.3]  # 各階の壁の高さ（設計値）
ROOF_T = 1.25  # 屋根の厚み（ふちから上まで）


def roof_ring(half, z, lift, n=3):
    """四角の屋根のふち。各辺を n 点に分け、角ほど高くする（そり）。左まわり・12 点"""
    pts = []
    corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for c in range(4):
        (ax, ay), (bx, by) = corners[c], corners[(c + 1) % 4]
        for q in range(n):
            t = q / n
            x, y = half * (ax + (bx - ax) * t), half * (ay + (by - ay) * t)
            edge = abs(2 * t - 1) if q else 1.0  # 角 = 1・まん中 = 0
            pts.append((x, y, z + lift * edge ** 2))
    return pts


def make_pagoda():
    m = Mesh("pagoda_b")
    # 石の基壇と、3 段の石段（正面）
    m.box(-5.0, 5.0, -5.0, 5.0, 0.0, BASE_H, "paving", "paving")
    for k in range(3):
        m.box(-1.6, 1.6, -5.0 - 0.45 * (k + 1), -5.0 - 0.45 * k + 0.02, 0.0, BASE_H * (3 - k) / 3, "paving", "paving")
    z = BASE_H
    for k in range(5):
        w = PAGODA_W0 + (PAGODA_W4 - PAGODA_W0) * k / 4
        h = w / 2
        # 縁（えん）と、かべ（朱の柱・白いしっくい・格子の戸）
        if k == 0:
            m.box(-h - 0.8, h + 0.8, -h - 0.8, h + 0.8, z, z + 0.35, "eave", "eave")
            z += 0.35
        m.box(-h, h, -h, h, z, z + STORY[k], "tera", "eave")
        z += STORY[k]
        # 組物（くみもの）の帯: 壁より外へ出る
        m.box(-h - 0.45, h + 0.45, -h - 0.45, h + 0.45, z, z + 0.55, "eave", "eave")
        z += 0.45
        # 屋根: 下の面（垂木の絵）→ ふちの帯 → 瓦の面。角がそりあがる
        out = h + 2.3 - 0.15 * k
        lift = 0.55
        top = h * 0.72
        rings = [roof_ring(h + 0.3, z, 0.0), roof_ring(out, z - 0.1, lift), roof_ring(out, z + 0.32, lift), roof_ring(top, z + ROOF_T, 0.12)]
        m.loft(rings, ["eave", "eave", "tile"], ("eave", "tile"))
        z += ROOF_T - 0.05
        if k < 4:
            z += 0.0
    roof_top = z
    # 相輪（金）: 露盤・伏鉢・九輪・水煙・宝珠。高さを 25.9 m にそろえる
    m.box(-0.9, 0.9, -0.9, 0.9, roof_top - 0.05, roof_top + 0.5, "gold", "gold")
    m.cyl(0, 0, 0.75, 0.55, roof_top + 0.5, roof_top + 1.1, "gold", "gold", 10)
    shaft_top = PAGODA_TOP - 0.6
    m.cyl(0, 0, 0.12, 0.12, roof_top + 1.1, shaft_top, "gold", "gold", 8)
    ring_z0, ring_z1 = roof_top + 1.6, roof_top + 1.6 + (shaft_top - roof_top - 3.2)
    for q in range(9):
        zz = ring_z0 + (ring_z1 - ring_z0) * q / 8
        m.cyl(0, 0, 0.55 - 0.012 * q, 0.55 - 0.012 * q, zz, zz + 0.16, "gold", "gold", 10)
    for a in range(4):  # 水煙（すいえん）: 4 枚の板
        ang = math.radians(45 + 90 * a)
        cx, cy = 0.28 * math.cos(ang), 0.28 * math.sin(ang)
        m.bar((cx, cy, ring_z1 + 0.5), (cx * 1.8, cy * 1.8, ring_z1 + 1.4), 0.32, 0.06, "gold")
    m.cyl(0, 0, 0.28, 0.02, shaft_top, PAGODA_TOP, "gold", "gold", 8)
    # 風鐸（ふうたく）は小さいので作らない
    return m.done()


# ======================= 空港のターミナル terminal_b =======================
TERM_L, TERM_D, TERM_H = 150.0, 48.0, 22.0
FL = [0.0, 6.0, 12.5, 18.0]  # 1 階（着く）・2 階（出発）・3 階・屋上の下（設計値）
DECK_Z = 6.0  # 出発の車の道（高架）


def make_terminal():
    m = Mesh("terminal_b", AIRPORT)
    hx = TERM_L / 2
    # 本体: 1〜3 階のガラス（2 階は少しおくに引く）
    m.box(-hx, hx, 0, TERM_D, FL[0], FL[1], "termglass", "metal", tile=12.0)
    m.box(-hx + 1, hx - 1, 2.5, TERM_D, FL[1], FL[3], "termglass", "metal", tile=12.0)
    # 屋根: ゆるいアーチ（前から見た形）が、正面と空の側へ大きく出る
    seg = 10
    prof = [(-hx - 4 + (TERM_L + 8) * q / seg) for q in range(seg + 1)]
    arch = lambda x: FL[3] + 1.0 + (TERM_H - FL[3] - 1.0) * (1 - (x / (hx + 4)) ** 2)
    y0, y1 = -10.0, TERM_D + 6.0
    m.cache = {}  # 屋根は 1 つの閉じた形（となりの区切りと点を共有する）
    for a, b in zip(prof, prof[1:]):
        za, zb = arch(a), arch(b)
        t = 0.9
        pts_b = [(a, y0, za), (b, y0, zb), (b, y1, zb), (a, y1, za)]
        pts_t = [(a, y0, za + t), (b, y0, zb + t), (b, y1, zb + t), (a, y1, za + t)]
        m.poly(pts_t, "metal", QUAD)
        m.poly(list(reversed(pts_b)), "white", QUAD)
        m.poly([pts_b[0], pts_b[1], pts_t[1], pts_t[0]], "white", QUAD)
        m.poly([pts_b[2], pts_b[3], pts_t[3], pts_t[2]], "white", QUAD)
    for x, flip in ((prof[0], False), (prof[-1], True)):
        z = arch(x)
        pts = [(x, y1, z), (x, y0, z), (x, y0, z + 0.9), (x, y1, z + 0.9)]
        m.poly(list(reversed(pts)) if flip else pts, "white", QUAD)
    # 屋根と本体のすき間をうめる、うすい壁（屋根の下の面より少し上まで）
    m.box(-hx + 1, hx - 1, 2.5, TERM_D, FL[3], arch(hx - 1) + 0.3, "metal", "metal", tile=12.0)
    # 屋根を受ける柱（正面）
    for x in range(-60, 61, 20):
        m.bar((x, -9.0, 0.0), (x, -9.0, arch(x) + 0.2), 0.9, 0.9, "steel")
    # 出発の車の道（高架・正面）と、その柱
    m.box(-hx + 6, hx - 6, -9.5, -1.0, DECK_Z - 0.9, DECK_Z, "paving", "paving", tile=12.0)
    for x in range(-60, 61, 20):
        m.bar((x + 10, -5.0, 0.0), (x + 10, -5.0, DECK_Z - 0.9), 1.2, 1.2, "white")
    m.bar((-hx + 6, -9.4, DECK_Z + 0.5), (hx - 6, -9.4, DECK_Z + 0.5), 0.3, 1.0, "white")
    # 空の側: 搭乗橋 3 本（設計値）
    for x in (-45.0, 0.0, 45.0):
        m.box(x - 2.0, x + 2.0, TERM_D, TERM_D + 22.0, 4.0, 7.2, "steel", "metal")
        m.box(x - 3.0, x + 3.0, TERM_D + 20.0, TERM_D + 26.0, 3.6, 7.6, "steel", "metal")
        m.bar((x, TERM_D + 18.0, 0.0), (x, TERM_D + 18.0, 4.0), 1.0, 1.0, "steel")
    return m.done()


# ======================= 管制塔 ctower_b =======================
CT_TOP = 90.9  # レーダードームを除いた高さ（公開されている数字）
CAB0, CAB1 = 82.0, 88.0  # 窓の部屋（設計値）


def make_ctower():
    m = Mesh("ctower_b", AIRPORT)
    # 下の建物（設計値）
    m.box(-14, 14, -10, 10, 0.0, 9.0, "termglass", "metal", tile=12.0)
    m.box(-15, 15, -11, 11, 9.0, 10.0, "white", "metal")
    # 柱: 8 角で、上へ少し細くなる。白いかべにたての窓の帯（ガラスの絵）
    sides = 8
    rings, cells = [], []
    for k, z in enumerate((9.5, 30.0, 52.0, 72.0, CAB0 - 5.0)):
        r = 6.4 - 1.6 * (z - 9.5) / (CAB0 - 14.5)
        rings.append([(x, y, z) for x, y in ngon(r, sides, 22.5)])
        if k:
            cells.append("white" if k % 2 else "white")
    m.loft(rings, cells, ("white", "white"))
    # 柱のたての窓の帯（前と横、少し外に出す）
    for a in (270.0, 0.0, 180.0):
        ang = math.radians(a)
        m.bar((6.0 * math.cos(ang), 6.0 * math.sin(ang), 12.0), (5.0 * math.cos(ang), 5.0 * math.sin(ang), CAB0 - 7.0), 1.6, 0.5, "cab")
    # 窓の部屋の下のひさしと受け
    m.loft([[(x, y, CAB0 - 5.0) for x, y in ngon(4.8, sides, 22.5)], [(x, y, CAB0 - 1.0) for x, y in ngon(8.4, sides, 22.5)]], ["white"], ("white", "white"))
    m.cyl(0, 0, 8.8, 8.8, CAB0 - 1.0, CAB0, "white", "white", sides)
    # 窓の部屋: 外へひらく 8 角のガラス
    m.loft([[(x, y, CAB0) for x, y in ngon(8.0, sides, 22.5)], [(x, y, CAB1) for x, y in ngon(8.9, sides, 22.5)]], ["cab"], ("white", "white"))
    m.cyl(0, 0, 9.4, 9.4, CAB1, CAB1 + 1.0, "white", "metal", sides)
    m.cyl(0, 0, 7.0, 5.0, CAB1 + 1.0, CT_TOP, "metal", "metal", sides)
    # レーダードーム（上・設計値の大きさ）と、アンテナ
    m.cyl(0, 0, 1.2, 1.2, CT_TOP, CT_TOP + 1.5, "steel", "steel", 8)
    dome = []
    for q in range(5):
        a = math.radians(-60 + 140 * q / 4)
        dome.append([(x, y, CT_TOP + 1.5 + 2.6 + 2.6 * math.sin(a)) for x, y in ngon(max(0.15, 2.6 * math.cos(a)), 10)])
    m.loft(dome, ["white"] * 4, ("white", "white"))
    m.bar((4.0, 0, CT_TOP), (4.0, 0, CT_TOP + 4.0), 0.3, 0.3, "steel")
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


parts = []
for fn in (make_canal, make_pagoda, make_terminal, make_ctower):
    ob = fn()
    facts = check_solid(ob)
    ob.data.calc_loop_triangles()
    print("TRI", ob.name, len(ob.data.loop_triangles), "top %.2f m" % max(v.co.z for v in ob.data.vertices))
    parts.append((ob, facts))
if SIZE == 0:
    print("SHAPES OK")
    sys.exit(0)

# ---- 画像（全部、計算のもよう） ----
PX = SIZE / 1024
rng = np.random.default_rng(1996)
FLAT = np.array((0.5, 0.5, 1.0), dtype=np.float32)


def base(name, rgb, rough, metal=0.0, amount=0.05, grain=24):
    _, _, w, h = CELLS[name]
    w, h = round(w * PX), round(h * PX)
    g = rng.random((max(2, h // grain) + 2, max(2, w // grain) + 2)).astype(np.float32)
    yy, xx = np.linspace(0, g.shape[0] - 1.001, h), np.linspace(0, g.shape[1] - 1.001, w)
    y0, x0 = yy.astype(int), xx.astype(int)
    fy, fx = (yy - y0)[:, None], (xx - x0)[None, :]
    v = g[y0][:, x0] * (1 - fy) * (1 - fx) + g[y0 + 1][:, x0] * fy * (1 - fx) + g[y0][:, x0 + 1] * (1 - fy) * fx + g[y0 + 1][:, x0 + 1] * fy * fx
    shade = 1 + (v - 0.5) * 2 * amount + (rng.random((h, w)) - 0.5) * amount * 0.5
    return {"color": np.clip(np.array(rgb, dtype=np.float32)[None, None] / 255 * shade[..., None], 0, 1).astype(np.float32),
            "normal": np.tile(FLAT, (h, w, 1)), "roughness": np.full((h, w, 3), rough, dtype=np.float32),
            "metalness": np.full((h, w, 3), metal, dtype=np.float32), "height": np.zeros((h, w), dtype=np.float32)}


def rect(c, x0, x1, y0, y1, rgb, rough=None, metal=None, height=None):
    """割合（0〜1）の四角をぬる（y は下が 0）"""
    h, w = c["color"].shape[:2]
    s = (slice(round(y0 * h), max(round(y0 * h) + 1, round(y1 * h))), slice(round(x0 * w), max(round(x0 * w) + 1, round(x1 * w))))
    c["color"][s] = np.array(rgb, dtype=np.float32) / 255
    if rough is not None:
        c["roughness"][s] = rough
    if metal is not None:
        c["metalness"][s] = metal
    if height is not None:
        c["height"][s] = height


GLASS = ((52, 78, 96), (66, 96, 114), (84, 112, 126), (60, 88, 104))
cells = {
    "band_red": base("band_red", (178, 82, 62), 0.8, 0, 0.06, 12), "band_ochre": base("band_ochre", (206, 158, 92), 0.8, 0, 0.06, 12),
    "band_purple": base("band_purple", (118, 84, 120), 0.8, 0, 0.06, 12), "band_teal": base("band_teal", (64, 128, 128), 0.8, 0, 0.06, 12),
    "shop": base("shop", (196, 186, 170), 0.6, 0, 0.05), "water": base("water", (46, 96, 112), 0.05, 0.1, 0.08, 40),
    "paving": base("paving", (176, 170, 158), 0.85, 0, 0.06, 10), "white": base("white", (228, 228, 222), 0.5, 0, 0.03),
    "tera": base("tera", (232, 228, 214), 0.7, 0, 0.03), "tile": base("tile", (72, 74, 78), 0.6, 0.15, 0.05),
    "eave": base("eave", (188, 62, 40), 0.6, 0, 0.04), "gold": base("gold", (196, 160, 72), 0.3, 0.9, 0.04),
    "metal": base("metal", (168, 172, 176), 0.45, 0.6, 0.03), "steel": base("steel", (120, 126, 132), 0.4, 0.5, 0.03),
}
# 運河のまちの段: 下に白い手すりの帯・まん中に横長の窓 4 つ（くぼむ）・上にうすい帯
for name in ("band_red", "band_ochre", "band_purple", "band_teal"):
    c = cells[name]
    rect(c, 0, 1, 0.0, 0.10, (232, 230, 222), 0.5, 0, 1.0)
    for k in range(4):
        a = k / 4 + 0.03
        rect(c, a, a + 0.19, 0.30, 0.72, (70, 66, 62), 0.45, 0.3, -1.0)
        rect(c, a + 0.01, a + 0.18, 0.32, 0.70, GLASS[rng.integers(len(GLASS))], 0.1, 0.3, -2.0)
        rect(c, a + 0.09, a + 0.10, 0.32, 0.70, (70, 66, 62), 0.45, 0.3, -1.0)
    rect(c, 0, 1, 0.90, 0.94, tuple(int(v * 0.8) for v in (np.array(c["color"][0, 0]) * 255)), None, None, 0.5)
# 1 階の店: 大きなガラスと、上の帯（字なし）
c = cells["shop"]
for k in range(3):
    a, b = k / 3 + 0.02, (k + 1) / 3 - 0.02
    rect(c, a, b, 0.04, 0.78, (70, 84, 90), 0.12, 0.2, -3.0)
    hh, ww = c["color"].shape[:2]
    ya, yb, xa, xb = round(0.04 * hh), round(0.78 * hh), round(a * ww), round(b * ww)
    t = ((np.arange(ya, yb) - ya) / max(1, yb - ya))[:, None, None] ** 1.4
    c["color"][ya:yb, xa:xb] = np.array((58, 70, 78), np.float32) / 255 * (1 - t) + np.array((226, 196, 140), np.float32) / 255 * t
rect(c, 0, 1, 0.82, 1, (214, 206, 190), 0.5, 0, 1.0)
# 水: ゆれる明るいすじ
c = cells["water"]
hh, ww = c["color"].shape[:2]
yy, xx = np.mgrid[0:hh, 0:ww]
wave = np.sin(xx / ww * 2 * math.pi * 3 + np.sin(yy / hh * 2 * math.pi * 2) * 1.5) * np.sin(yy / hh * 2 * math.pi * 4)
c["color"] *= (1 + 0.12 * wave)[..., None]
c["height"] = (wave * 0.6).astype(np.float32)
# 石だたみ
c = cells["paving"]
for k in range(6):
    rect(c, 0, 1, k / 6, k / 6 + 0.012, (140, 134, 124), None, None, -1.0)
    for q in range(4):
        x = (q + 0.5 * (k % 2)) / 4
        rect(c, x % 1, x % 1 + 0.012, k / 6, (k + 1) / 6, (140, 134, 124), None, None, -1.0)
# 五重の塔の壁: 朱の柱 4 本（3 間）・白いしっくい・まん中は格子の戸・横は連子窓・上下の朱の帯
c = cells["tera"]
VERM, DARK = (190, 64, 42), (120, 40, 30)
for k in range(4):
    a = k / 3
    rect(c, max(0, a - 0.035), min(1, a + 0.035), 0, 1, VERM, 0.55, 0, 1.0)
rect(c, 0, 1, 0, 0.08, VERM, 0.55, 0, 0.5)
rect(c, 0, 1, 0.78, 0.86, VERM, 0.55, 0, 0.5)
rect(c, 0.40, 0.60, 0.08, 0.70, VERM, 0.55, 0, -0.5)  # まん中の戸
for q in range(6):
    rect(c, 0.40, 0.60, 0.08 + 0.62 * q / 6, 0.08 + 0.62 * q / 6 + 0.012, DARK, 0.6, 0, -1.0)
for q in range(5):
    rect(c, 0.40 + 0.2 * q / 4, 0.40 + 0.2 * q / 4 + 0.008, 0.08, 0.70, DARK, 0.6, 0, -1.0)
for a in (0.08, 0.74):  # 連子窓（たての細い棒）
    rect(c, a, a + 0.18, 0.30, 0.62, (60, 40, 32), 0.7, 0, -1.5)
    for q in range(8):
        rect(c, a + 0.18 * q / 8, a + 0.18 * q / 8 + 0.01, 0.30, 0.62, VERM, 0.55, 0, 0.5)
# 瓦: たての筋（丸瓦）と、横の段
c = cells["tile"]
hh, ww = c["color"].shape[:2]
ridge = 0.5 + 0.5 * np.cos(np.arange(ww) / ww * 2 * math.pi * 16)
c["color"] *= (0.8 + 0.3 * ridge)[None, :, None]
c["height"] += (ridge * 1.5)[None, :].astype(np.float32)
for k in range(8):
    rect(c, 0, 1, k / 8, k / 8 + 0.02, (44, 46, 50), None, None, -1.0)
# 屋根の下・組物: 朱の地に、白い垂木の先がならぶ
c = cells["eave"]
for q in range(12):
    rect(c, q / 12 + 0.02, q / 12 + 0.05, 0.0, 1.0, (150, 48, 34), None, None, -0.8)
rect(c, 0, 1, 0.44, 0.56, (226, 216, 188), 0.6, 0, 0.6)
for q in range(12):
    rect(c, q / 12 + 0.03, q / 12 + 0.05, 0.47, 0.53, (210, 170, 70), 0.3, 0.8, 1.0)
c = cells["metal"]
for k in range(8):
    rect(c, k / 8, k / 8 + 0.01, 0, 1, (140, 144, 148), None, None, 0.8)

for key, c in cells.items():  # でこぼこ: 高さの差から作る（くり返す絵は、はしもつなぐ）
    t = c.pop("height")
    if np.any(t):
        dx = (np.roll(t, -1, 1) - np.roll(t, 1, 1)) * 0.22
        dy = (np.roll(t, -1, 0) - np.roll(t, 1, 0)) * 0.22
        v = np.stack([-dx, -dy, np.ones_like(t)], axis=-1)
        c["normal"] = (v / np.linalg.norm(v, axis=-1, keepdims=True) * 0.5 + 0.5).astype(np.float32)
    np.clip(c["color"], 0, 1, out=c["color"])

atlas = {}
for kind, fill in (("color", 0.6), ("normal", None), ("roughness", 0.8), ("metalness", 0.0)):
    a = np.ones((SIZE, SIZE, 4), dtype=np.float32)
    a[..., :3] = FLAT if fill is None else fill
    for name, (x, y, _, _) in CELLS.items():
        g = round(GUTTER * PX)
        src = np.pad(cells[name][kind], ((g, g), (g, g), (0, 0)), mode="wrap" if name in TILED else "edge")
        x0, y0 = round(x * PX) - g, round(y * PX) - g
        a[y0:y0 + src.shape[0], x0:x0 + src.shape[1], :3] = src
    img = bpy.data.images.new("hakata_" + kind, SIZE, SIZE, alpha=False)
    img.colorspace_settings.name = "sRGB" if kind == "color" else "Non-Color"
    img.pixels.foreach_set(a.reshape(-1))
    img.update()
    img.filepath_raw = os.path.join(OUT, "hakata_%s.png" % kind)
    img.file_format = "PNG"
    img.save()
    atlas[kind] = img

pbr = bpy.data.materials.new("pbr_hakata")
pbr.use_nodes = True
nt = pbr.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")


def tex(kind):
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = atlas[kind]
    return t.outputs["Color"]


for kind, sock in (("color", "Base Color"), ("roughness", "Roughness"), ("metalness", "Metallic")):
    nt.links.new(tex(kind), bsdf.inputs[sock])
nm = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(tex("normal"), nm.inputs["Color"])
nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])

# ---- 書き出し（1/13 の studs・正面 -Y） ----
report = {}
plain_tower = bpy.data.materials.new("pbr_tower")  # 空港の 2 つは、上げてある tower の画像を Studio ではる（FBX に画像の場所を書かない）
for ob, facts in parts:
    me = ob.data
    me.materials.append(plain_tower if ob.name in ("terminal_b", "ctower_b") else pbr)
    me.transform(Matrix.Scale(K, 4))
    me.update()
    me.calc_loop_triangles()
    lo = [round(min(v.co[k] for v in me.vertices), 3) for k in range(3)]
    hi = [round(max(v.co[k] for v in me.vertices), 3) for k in range(3)]
    uvs = [tuple(q.uv) for q in me.uv_layers["UVMap"].data]
    report[ob.name] = {"set": "tower" if ob.name in ("terminal_b", "ctower_b") else "hakata", "triangles": len(me.loop_triangles), "min_studs": lo, "max_studs": hi,
                       "bounds_studs": [round(hi[k] - lo[k], 3) for k in range(3)], "top_m": round(hi[2] / K, 2),
                       "uv_in_0_1": all(0 <= a <= 1 and 0 <= b <= 1 for a, b in uvs), **facts}
    for o in scene.objects:
        o.select_set(False)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, ob.name + ".fbx"), use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_tspace=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
# ---- 当たりの案（studs・部品の中の座標: x = 右・y = 正面からおく・z = 上。置く数をへらすため、箱と円柱を少しだけ） ----
# 見た目より少し内がわにする所（曲がった面）は、体が少しめりこむが、見えない壁や見えない床はできない
def bx(x0, x1, y0, y1, z0, z1):
    return {"k": "box", "x": [round(x0 * K, 3), round(x1 * K, 3)], "y": [round(y0 * K, 3), round(y1 * K, 3)], "z": [round(z0 * K, 3), round(z1 * K, 3)]}


ysamp = [CANAL_Y0 + CANAL_LEN * q / 40 for q in range(41)]
col_canal = []
for s_ in (-1, 1):
    for k0, k1 in ((0, 3), (3, {-1: 5, 1: 4}[s_])):
        near = max(abs(inner_x(y, s_, k1 - 1)) for y in ysamp)  # いちばん下がった所に合わせる
        x0, x1 = sorted((s_ * near, s_ * SITE_W / 2))
        col_canal.append(bx(x0, x1, CANAL_Y0 - 6.0, CANAL_Y0 + CANAL_LEN + 6.0, 0.0, k1 * LAYER))
col_canal.append(bx(-HOTEL_X, HOTEL_X, HOTEL_Y0 + HOTEL_DIP, SITE_D, 0.0, 48.0))  # 正面のいちばんおくから後ろだけ（外にはみ出さない）
report["canal_b"]["colliders"] = col_canal
report["pagoda_b"]["colliders"] = [bx(-5.0, 5.0, -5.0, 5.0, 0.0, BASE_H)]  # お寺なので足場にしない（今と同じ考え）
report["terminal_b"]["colliders"] = [bx(-TERM_L / 2, TERM_L / 2, 0.0, TERM_D, 0.0, FL[3]),
                                     bx(-TERM_L / 2 - 4, TERM_L / 2 + 4, -10.0, TERM_D + 6.0, FL[3], TERM_H - 0.5),
                                     bx(-TERM_L / 2 + 6, TERM_L / 2 - 6, -9.5, -1.0, DECK_Z - 0.9, DECK_Z)]
report["ctower_b"]["colliders"] = [bx(-14, 14, -10, 10, 0, 10.0),
                                   {"k": "cyl", "at": [0, 0], "d": round(2 * 6.0 * K, 3), "z": [round(10.0 * K, 3), round((CAB0 - 5.0) * K, 3)]},
                                   {"k": "cyl", "at": [0, 0], "d": round(2 * 9.4 * K, 3), "z": [round((CAB0 - 1.0) * K, 3), round((CAB1 + 1.0) * K, 3)]}]
json.dump(report, open(os.path.join(OUT, "hakata_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("PART", json.dumps(report, ensure_ascii=False))


# ---- 確かめる絵（書き出した後に置く。部品の場所は絵のためだけ） ----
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


def kid(x, y, z=0.0):
    """5 studs の子（大きさの目安）"""
    for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, -0.04, 0, 2, (38, 52, 92)), (0.04, 1, 0, 2, (38, 52, 92)),
                                (-2, -1.04, 2, 4, (234, 190, 150)), (1.04, 2, 2, 4, (234, 190, 150)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
        block(x + a, x + b, y - 0.5, y + 0.5, z + c0, z + d0, col)


# 空港の 2 つには、上げてある tower の画像（リポジトリの控え）をはる
TEX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures", "real_block", "stage_j")
tw = bpy.data.materials.new("pbr_tower")
tw.use_nodes = True
tn = tw.node_tree
tb = next(n for n in tn.nodes if n.type == "BSDF_PRINCIPLED")
for kind, sock in (("color", "Base Color"), ("roughness", "Roughness"), ("metalness", "Metallic"), ("normal", None)):
    t = tn.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(os.path.abspath(os.path.join(TEX, "tower_%s.png" % kind)))
    if kind != "color":
        t.image.colorspace_settings.name = "Non-Color"
    if sock:
        tn.links.new(t.outputs["Color"], tb.inputs[sock])
    else:
        nm2 = tn.nodes.new("ShaderNodeNormalMap")
        tn.links.new(t.outputs["Color"], nm2.inputs["Color"])
        tn.links.new(nm2.outputs[0], tb.inputs["Normal"])
place = {"canal_b": (0, 0), "pagoda_b": (34, 8), "terminal_b": (95, 0), "ctower_b": (132, 14)}
for ob, _ in parts:
    if ob.name in ("terminal_b", "ctower_b"):
        ob.data.materials[0] = tw
    ob.location = (*place[ob.name], 0.0)
block(-60, 180, -60, 120, -1, 0, (150, 152, 150))
kid(4.5, -3.0)
kid(34 + 6.0, 4.0)
kid(95 - 10, -6.0)
kid(132 + 6, 6.0)
kid(2.5, 30.0, 0.07)
world = bpy.data.worlds.new("W")
scene.world = world
world.use_nodes = True
wn = world.node_tree
bg = next(n for n in wn.nodes if n.type == "BACKGROUND")
tc, sp, mr, rp = (wn.nodes.new(k) for k in ("ShaderNodeTexCoord", "ShaderNodeSeparateXYZ", "ShaderNodeMapRange", "ShaderNodeValToRGB"))
mr.inputs["From Min"].default_value, mr.inputs["From Max"].default_value = -1, 1
rp.color_ramp.elements[0].position, rp.color_ramp.elements[0].color = 0.47, (0.30, 0.29, 0.27, 1)
rp.color_ramp.elements[1].position, rp.color_ramp.elements[1].color = 0.95, (0.16, 0.34, 0.66, 1)
el = rp.color_ramp.elements.new(0.52)
el.color = (0.82, 0.88, 0.94, 1)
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
scene.cycles.samples = int(os.environ.get("HAKATA_SAMPLES", "48"))
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "AgX"
SHOTS = (
    ("preview_canal.png", (-34, -30, 34), (0, 24, 4), 55, (1300, 900)),
    ("preview_canal_in.png", (0, -6, 9), (0, 30, 3), 70, (1300, 900)),
    ("preview_pagoda.png", (34 - 7, 8 - 12, 3.5), (34, 8, 3.6), 45, (900, 1200)),
    ("preview_terminal.png", (95 - 22, -30, 14), (100, 4, 4), 55, (1300, 850)),
    ("preview_ctower.png", (132 + 14, -16, 8), (132, 14, 13), 62, (900, 1300)),
)
only = os.environ.get("HAKATA_SHOTS")
for fn, loc, look, fov, size in SHOTS:
    if only and fn not in only.split(","):
        continue
    scene.render.resolution_x, scene.render.resolution_y = size
    cam.angle = math.radians(fov)
    co.location = loc
    co.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, fn)
    bpy.ops.render.render(write_still=True, scene=scene.name)
    print("saved", fn)
