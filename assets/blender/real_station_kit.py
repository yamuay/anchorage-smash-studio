"""TOWN-018 段階 J: 博多駅の駅ビルを、公開されている数字をもとに作り直す。1/13 の 1 つの部品。軽い車・バスと、天神の大きなビル、2 つならんだ塔も、同じ画像で作る。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/real_station_kit.py -- <出力フォルダ> [size]
出力: station_b.fbx・car_b.fbx・one_b.fbx・bus_b.fbx・twin_b.fbx・station_color/_normal/_roughness/_metalness.png・station_kit.json・preview_*.png。size = 0 なら形だけを調べる。

数字のもと（Wikipedia 日本語版「JR博多シティ」・2026-12-01 に読んだ。文章だけ）:
- 高さ約 60 m・軒の高さ 53.8 m・地上 10 階と塔屋 1 階・南北の長さ 約 240 m
- 南の部分が、東の在来線ホームの上へ約 60 m せり出す L 字形・1〜3 階はホームの空間をとりこむ
- 駅ビル中央の地上 25 m（5 階の外の壁）に、直径約 6 m の大時計・駅前に波の形の大屋根・屋上に庭、展望テラス、鉄道神社
奥行き（ビル 50 m・南の部分 110 m）と、せり出す所の長さ 104 m は、書かれていないので、今の街の駅の形から読んだおよその数:
  出典: 3D都市モデル（Project PLATEAU）福岡市（2024年度）／国土交通省（加工して利用）
書かれていないので、自分で決めた数と見た目（設計値）: 壁の分け方・窓・柱・色・大屋根の大きさと高さ（下を歩けるように 20.5 m から）・
  時計のまわりの板・屋上の庭と塔屋の置き方。ミニ SL は運転が終わったと書かれているので、作らない
向き: 正面（博多口・西）= -Y、南 = +X、東（線路）= +Y。今の街の座標は左右が反対（plateau_town.py）だが、この部品は実物と同じ向き
軽い車 car_b: 長さ 4.0・はば 1.68（ミラーをのぞく）・高さ 1.48 m の、会社のない形（正面 +X）。1 台 5,112 三角形の car_a のかわり。
  画像を駅と同じ組にして、組の数をふやさない
軽いバス bus_b: 長さ 10.5・はば 2.5・高さ 3.05 m の、会社のない形（白と赤だけ・正面 +X・乗り口は左がわ = +Y）。1 台 2,544 三角形の bus_a のかわり。
  画像を駅と同じ組にするので、段階 J では、バスだけの画像の組（bus）がいらなくなる
天神の大きなビル one_b（2026-12-01 に、公式サイトの「About」・スカイロビーのページと、Wikipedia 日本語版を読んだ。文章だけ）:
- 高さ約 97 m・幅約 100 m・奥行約 70 m・地上 19 階と塔屋 1 階（公式）・1〜5 階は店、6〜7 階はスカイロビー、8〜17 階はオフィス、18〜19 階はホテル
- 外の壁は、日本の格子をもとにした格子のわくと、金属のような材料（公式。色は書かれていない）・6 階に緑のあるテラス
書かれていないので、自分で決めた数（設計値）: 階の高さ・格子の間隔と太さと色・へこみとテラスの大きさ・緑の置き方・上の張り出した屋根（前の部品に合わせた）・塔屋
  画像は駅と同じ組（station）を使い、新しい画像を作らない。正面 = -Y（基準点は、正面の壁のまん中の下）
2 つならんだ塔 twin_b（2026-12-01 に、設計した会社・日本建築家協会・CFT の賞・工事の新聞・資料のページなどを読んだ。文章だけ）:
- 高さ 110.8 m・軒の高さ 110.6 m・地上 25 階。1 つの高い建物を、大通りと南の広場を結ぶ通路の所で 2 つに分け、前後にずらした形
- 全面ガラスのかたまり。壁がななめで、まん中のすきまをはさんで、北西の面と南東の面は、上へ行くほど引く。低い所の柱もななめ
- まん中は、左右よりすきとおった外の壁・階ごとのたてと横のフィン・低い階の緑のテラス（どれも 2019 年の設計競技のときの説明）
- 北に低い建物・南に約 3,000 m2 の広場・いちばん上のまわりにフィン
書かれていないので、自分で決めた数（設計値）: はば 78 m（塔 36 m ずつ・すきま 6 m）・奥行き・ずれの大きさと、どちらが前か・ななめの角度・
  反対の面を少しせり出すこと・2 つを同じ高さにすること・階の高さ・柱とフィンの数と太さと色・低い建物とテラスと木の置き方
  画像は駅と同じ組（station）を使い、新しい画像を作らない。正面 = -Y（大通り・北の側）、+X = 西。広場は +Y
写真・文字・ロゴ・外の素材なし。駅・天神のビル・2 つならんだ塔の形を使ってよいかは確かめていない（一般に公開する前に見直す）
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
K = (1 / 13) / 0.28  # m → 1/13 の studs
HALF, EAVE, TOP, DEEP, WING = 120.0, 53.8, 60.0, 50.0, 110.0
FLOOR = EAVE / 10
ROWS = [FLOOR * 2 * k for k in range(6)]  # 壁の 1 段 = 2 階分
MID = 22.0  # まん中のガラスの所（片側）
WING_X = HALF - 104.0
CLOCK_Z, CLOCK_R = 25.0, 3.0
CAN_Z, CAN_WAVE, CAN_T, CAN_OUT = 20.5, 2.0, 0.9, 13.0

scene = bpy.data.scenes.new("RealStationKit")
bpy.context.window.scene = scene

# ---- 画像の置き場所（1024 のときの画素・左下が 0）。まわりを 32 画素のばす（計画の 25 章）。1 枚 = 壁のはば約 12 m × 2 階分 ----
GUTTER = 32
TILED = {"panel", "stone", "glass", "shop", "bay", "roof", "wood", "grass", "soffit"}
CELLS = {
    "panel": (32, 32, 270, 250), "stone": (366, 32, 270, 250), "glass": (700, 32, 290, 250),
    "shop": (32, 346, 270, 250), "bay": (366, 346, 270, 150), "clock": (700, 346, 250, 250),
    "soffit": (366, 560, 270, 36), "roof": (32, 660, 200, 200), "wood": (296, 660, 160, 160), "grass": (520, 660, 120, 120),
    "ledge": (704, 660, 90, 90), "fin": (858, 660, 90, 90), "red": (296, 884, 60, 60), "leaf": (420, 884, 80, 80),
    "carfront": (32, 924, 68, 68), "carrear": (164, 924, 68, 68), "paint": (564, 844, 60, 60), "tyre": (564, 968, 60, 24), "carside": (704, 824, 288, 110),
}
for n, (x, y, w, h) in CELLS.items():
    assert x >= GUTTER and y >= GUTTER and x + w + GUTTER <= 1024 and y + h + GUTTER <= 1024, n
names = list(CELLS)
for i, a in enumerate(names):
    for b in names[i + 1:]:
        (ax, ay, aw, ah), (bx, by, bw, bh) = CELLS[a], CELLS[b]
        g = 2 * GUTTER
        assert ax + aw + g <= bx or bx + bw + g <= ax or ay + ah + g <= by or by + bh + g <= ay, (a, b)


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


def canopy_z(x):
    """大屋根の下の面の高さ（まん中から見て左右が同じ波）"""
    return CAN_Z + CAN_WAVE * 0.5 * (1 - math.cos(2 * math.pi * (abs(x) - 12.0) / 50.0))


def canopy(m, x0, x1):
    m.cache = {}
    xs = split(x0, x1, 6.25)
    ya, yb = -CAN_OUT, 0.4
    for a, b in zip(xs, xs[1:]):
        p, q = canopy_z(a), canopy_z(b)
        m.poly([(a, ya, p), (b, ya, q), (b, ya, q + CAN_T), (a, ya, p + CAN_T)], "ledge", m.QUAD)
        m.poly([(b, yb, q), (a, yb, p), (a, yb, p + CAN_T), (b, yb, q + CAN_T)], "ledge", m.QUAD)
        m.poly([(a, ya, p + CAN_T), (b, ya, q + CAN_T), (b, yb, q + CAN_T), (a, yb, p + CAN_T)], "ledge", m.QUAD)
        m.poly([(a, yb, p), (b, yb, q), (b, ya, q), (a, ya, p)], "soffit", m.QUAD)
    for x, flip in ((xs[0], False), (xs[-1], True)):
        z = canopy_z(x)
        pts = [(x, yb, z), (x, ya, z), (x, ya, z + CAN_T), (x, yb, z + CAN_T)]
        m.poly(list(reversed(pts)) if flip else pts, "ledge", m.QUAD)


def disc(m, r, y0, y1, face, seg=32):
    """正面を向いた円い板（y0 = 前・y1 = うしろ）"""
    m.cache = {}
    ring = [(r * math.cos(2 * math.pi * k / seg), CLOCK_Z + r * math.sin(2 * math.pi * k / seg)) for k in range(seg)]
    front = [(x, y0, z) for x, z in ring]
    back = [(x, y1, z) for x, z in ring]
    m.poly(front, face, [(0.5 + 0.5 * x / r, 0.5 + 0.5 * (z - CLOCK_Z) / r) for x, z in ring])
    m.poly(list(reversed(back)), "fin", [(0.5, 0.5)] * seg)
    for k in range(seg):
        j = (k + 1) % seg
        m.poly([front[j], front[k], back[k], back[j]], "fin", m.QUAD)


def hoop(m, r0, r1, y0, y1, cell, seg=32):
    """正面を向いた輪（内がわの半径 r0・外がわの半径 r1・y0 = 前・y1 = うしろ）"""
    m.cache = {}
    p = lambda r, y, k: (r * math.cos(2 * math.pi * k / seg), y, CLOCK_Z + r * math.sin(2 * math.pi * k / seg))
    for k in range(seg):
        j = (k + 1) % seg
        m.poly([p(r0, y0, k), p(r1, y0, k), p(r1, y0, j), p(r0, y0, j)], cell, m.QUAD)
        m.poly([p(r1, y0, k), p(r1, y1, k), p(r1, y1, j), p(r1, y0, j)], cell, m.QUAD)
        m.poly([p(r1, y1, k), p(r0, y1, k), p(r0, y1, j), p(r1, y1, j)], cell, m.QUAD)
        m.poly([p(r0, y1, k), p(r0, y0, k), p(r0, y0, j), p(r0, y1, j)], cell, m.QUAD)


def gem(m, x, y, z0, r, h):
    """葉のかたまり（6 角の双すい・12 面）"""
    m.cache = {}
    ring = [(x + r * math.cos(math.pi * k / 3), y + r * math.sin(math.pi * k / 3), z0 + h * 0.4) for k in range(6)]
    for k in range(6):
        j = (k + 1) % 6
        m.poly([ring[k], ring[j], (x, y, z0 + h)], "leaf", [(0, 0), (1, 0), (0.5, 1)])
        m.poly([ring[j], ring[k], (x, y, z0)], "leaf", [(0, 0), (1, 0), (0.5, 1)])


def fence(m, pts, z):
    for a, b in zip(pts, pts[1:]):
        m.bar((*a, z + 1.3), (*b, z + 1.3), 0.35, 0.35, "fin")
        m.bar((*a, z - 0.1), (*a, z + 1.4), 0.35, 0.35, "fin")


def make_station():
    m = Mesh("station_b")
    up = lambda name: ["shop"] + [name] * 4
    back = lambda name: ["bay"] + [name] * 4
    # 北のビル・まん中のガラス（2 m おくに引く）・南のビル・線路の上にせり出す所
    building(m, -HALF, -MID, 0, DEEP, ROWS, {"f": up("panel"), "r": up("panel"), "b": back("panel"), "l": up("panel")})
    building(m, -MID, MID, 2.0, DEEP, ROWS, {"f": up("glass"), "r": up("glass"), "b": back("panel"), "l": up("glass")}, step=11.0)
    building(m, MID, HALF, 0, DEEP, ROWS, {"f": up("stone"), "r": up("stone"), "b": back("stone"), "l": up("stone")})
    building(m, WING_X, HALF - 0.6, DEEP, WING, ROWS, {"f": back("stone"), "r": back("stone"), "b": back("stone"), "l": back("stone")})
    # 正面: 2 階の上の帯・たての細い柱・上の帯
    for x0, x1 in ((-HALF, -MID), (MID, HALF)):
        box(m, x0 - 0.3, x1 + 0.3, -1.1, 0.3, ROWS[1] - 0.6, ROWS[1] + 0.6, "ledge")
        box(m, x0 - 0.3, x1 + 0.3, -0.9, 0.3, ROWS[4] - 0.4, ROWS[4] + 0.4, "ledge")
        for x in split(x0, x1, 12.0):
            box(m, x - 0.4, x + 0.4, -0.8, 0.2, ROWS[1] + 0.5, EAVE - 0.6, "fin")
    for x in split(-MID + 4.4, MID - 4.4, 4.4):
        box(m, x - 0.2, x + 0.2, 1.2, 2.2, ROWS[1], EAVE - 0.6, "fin")
    for k in range(2, 10):
        box(m, -MID + 0.1, MID - 0.1, 1.5, 2.2, FLOOR * k - 0.25, FLOOR * k + 0.25, "ledge")
    # まん中の大きな門の形のわく・南のはしの出窓のようなガラス（どちらも設計値）
    for q in (-1, 1):
        box(m, *sorted((q * (MID - 1.2), q * (MID + 1.4))), -2.6, 2.4, 0.0, EAVE + 1.2, "ledge")
    box(m, -MID + 1.0, MID - 1.0, -2.4, 2.3, EAVE - 2.4, EAVE + 1.0, "ledge")  # 柱と面が重ならないように、少し小さく
    building(m, 96.6, 107.4, -2.2, 0.3, ROWS[1:5], {k: ["glass"] * 3 for k in "frbl"}, "ledge")
    for x in (96.6, 107.4):
        box(m, x - 0.5, x + 0.5, -2.7, 0.3, ROWS[1] - 0.4, ROWS[4] + 0.8, "ledge")
    box(m, 96.9, 107.1, -2.5, 0.2, ROWS[4] - 0.2, ROWS[4] + 0.6, "ledge")
    # 大時計（白い板の上・黒いふち）
    box(m, -5.5, 5.5, 0.7, 2.2, CLOCK_Z - 5.5, CLOCK_Z + 5.5, "ledge")
    # ふちは面より前に出す。前は、白い面がふちより前に出ていたので、ななめから見ると、ふちの片側がかくれて「C」に見えた（計画の 28 章）
    disc(m, CLOCK_R, 0.4, 0.9, "clock")
    hoop(m, CLOCK_R - 0.1, CLOCK_R + 0.4, 0.15, 0.8, "fin")
    # 波の大屋根（時計の前はあける）と、その柱
    for s in (-1, 1):
        a, b = (12.0, 112.0) if s > 0 else (-112.0, -12.0)
        canopy(m, a, b)
        for x in (12.0, 37.0, 62.0, 87.0, 112.0):
            q = s * (x + (1.0 if x == 12.0 else -1.0 if x == 112.0 else 0.0))
            m.bar((q, -CAN_OUT + 1.6, 0.0), (q, -CAN_OUT + 1.6, canopy_z(q) + 0.2), 0.8, 0.8, "fin")
    # 屋上のふち（L 字のまわり）
    edge = [(-HALF, 0), (-MID, 0), (-MID, 2), (MID, 2), (MID, 0), (HALF, 0), (HALF, DEEP), (HALF - 0.6, DEEP), (HALF - 0.6, WING),
            (WING_X, WING), (WING_X, DEEP), (-HALF, DEEP), (-HALF, 0)]
    for a, b in zip(edge, edge[1:]):
        if math.dist(a, b) > 1 and not (abs(a[0]) == MID and abs(b[0]) == MID):  # まん中は、門の形のわくがある
            t = 1.4 if a[1] == b[1] else 1.2  # 角で面が重ならないように、向きで太さを変える
            m.bar((*a, EAVE + 0.1), (*b, EAVE + 0.1), t, t, "ledge")
    # 屋上: 庭・木の床・展望テラス・塔屋・木・小さな鳥居（名前なし）
    z = EAVE - 0.1
    for x0, x1 in ((-108, -76), (-72, -34)):  # 間は小道
        box(m, x0, x1, 10, 40, z, z + 0.4, "ledge", "grass", 14.0)
    for x0, x1 in ((30, 63), (75, 108)):  # 間は、鳥居への小道
        box(m, x0, x1, 58, 102, z, z + 0.4, "ledge", "grass", 14.0)
    box(m, -20, 20, 8, 42, z, z + 1.3, "ledge", "wood", 12.0)
    fence(m, [(-19, 41), (-19, 9), (0, 9), (19, 9), (19, 41)], z + 1.3)
    building(m, 36, 84, 14, 40, [z, TOP], {k: ["panel"] for k in "frbl"}, "roof", 12.0)
    box(m, 92, 108, 16, 34, z, z + 3.2, "fin")
    for x, y in ((-102, 16), (-84, 34), (-66, 16), (-46, 34), (38, 64), (58, 96), (80, 64), (102, 96)):
        m.bar((x, y, z + 0.3), (x, y, z + 2.2), 0.6, 0.6, "wood")
        gem(m, x, y, z + 1.6, 2.4, 4.2)
    tx, ty = 69.0, 80.0
    for s in (-1, 1):
        m.bar((tx + s * 1.8, ty, z + 0.3), (tx + s * 1.8, ty, z + 4.4), 0.45, 0.45, "red")
    m.bar((tx - 2.9, ty, z + 4.5), (tx + 2.9, ty, z + 4.5), 0.6, 0.5, "red")
    m.bar((tx - 2.2, ty, z + 3.4), (tx + 2.2, ty, z + 3.4), 0.4, 0.4, "red")
    return m.done()


CAR_L, CAR_W, CAR_H = 4.0, 1.68, 1.48


def make_car():
    """軽い車。横・前・うしろは、形をまっすぐ見た絵をはる（窓・ドア・ライトは絵、車体・屋根・タイヤは形）"""
    m = Mesh("car_b")
    side = lambda q: (0.5 + q[0] / CAR_L, q[2] / CAR_H)
    front = lambda q: (0.5 + q[1] / CAR_W, q[2] / CAR_H)
    flat = lambda q: (0.5 + q[0] / CAR_L, 0.5 + q[1] / CAR_W)

    def hull(low, w0, w1, steep):
        """横から見た形（x, z・左まわり）に、左右のはばをつける。w0・w1 = 下と上の、まん中からのはば"""
        m.cache = {}
        z0, z1 = min(q[1] for q in low), max(q[1] for q in low)
        wide = lambda z: w0 + (w1 - w0) * (z - z0) / (z1 - z0)
        a = [(x, -wide(z), z) for x, z in low]
        b = [(x, wide(z), z) for x, z in low]
        m.poly(a, "carside", [side(q) for q in a])
        m.poly(list(reversed(b)), "carside", [side(q) for q in reversed(b)])
        for k in range(len(low)):
            j = (k + 1) % len(low)
            pts = [a[j], a[k], b[k], b[j]]
            dx, dz = low[j][0] - low[k][0], low[j][1] - low[k][1]
            if abs(dz) > abs(dx) * steep:
                cell, uv = ("carfront" if dz > 0 else "carrear"), front
            else:
                cell, uv = "paint", flat
            m.poly(pts, cell, [uv(q) for q in pts])

    hull([(-1.97, 0.24), (1.95, 0.24), (2.0, 0.40), (1.96, 0.66), (1.80, 0.76), (1.0, 0.92), (-1.86, 0.97), (-2.0, 0.80), (-2.0, 0.40)], 0.82, 0.82, 0.8)
    hull([(-1.88, 0.90), (1.06, 0.90), (0.36, 1.42), (0.0, 1.48), (-1.1, 1.47), (-1.62, 1.40)], 0.79, 0.62, 0.5)
    for x in (-1.24, 1.22):
        for y0, y1 in ((-0.84, -0.60), (0.60, 0.84)):
            m.cache = {}
            ring = [(x + 0.31 * math.cos(math.pi * k / 5), 0.31 + 0.31 * math.sin(math.pi * k / 5)) for k in range(10)]
            a, b = [(u, y0, max(v, 0.0)) for u, v in ring], [(u, y1, max(v, 0.0)) for u, v in ring]
            m.poly(a, "carside", [side(q) for q in a])
            m.poly(list(reversed(b)), "carside", [side(q) for q in reversed(b)])
            for k in range(10):
                j = (k + 1) % 10
                m.poly([a[j], a[k], b[k], b[j]], "tyre", m.QUAD)
    for y in (-0.86, 0.86):
        box(m, 0.62, 0.80, y - 0.09, y + 0.09, 0.92, 1.06, "paint")
    return m.done()


BUS_L, BUS_W = 5.25, 1.25  # 長さとはばの半分


def make_bus():
    """軽いバス。窓は 1 枚の暗いガラスの帯に、白い柱を通す。ホイールは、車の横の絵の、タイヤの所をはる"""
    m = Mesh("bus_b")
    pane = [(0.05, 0.06), (0.17, 0.06), (0.17, 0.2), (0.05, 0.2)]  # ガラスの絵の、1 枚の中だけ（白いわくを入れない）

    def solid_box(x0, x1, y0, y1, z0, z1, cell, uv=None):
        m.cache = {}
        c = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
        for f in ((0, 1, 5, 4), (1, 3, 7, 5), (3, 2, 6, 7), (2, 0, 4, 6), (4, 5, 7, 6), (2, 3, 1, 0)):
            m.poly([c[k] for k in f], cell, uv or m.QUAD)

    solid_box(-BUS_L, BUS_L, -BUS_W, BUS_W, 0.38, 1.02, "ledge")
    solid_box(-BUS_L - 0.03, BUS_L + 0.03, -BUS_W - 0.03, BUS_W + 0.03, 1.0, 1.28, "red")
    solid_box(-BUS_L + 0.04, BUS_L - 0.04, -BUS_W + 0.05, BUS_W - 0.05, 1.26, 2.46, "glass", pane)
    solid_box(-BUS_L, BUS_L, -BUS_W, BUS_W, 2.44, 2.86, "ledge")
    solid_box(-2.6, 0.8, -0.8, 0.8, 2.84, 3.05, "ledge")
    for x in (-5.0, -3.5, -2.0, -0.5, 1.0, 2.5, 4.0):  # 窓の間の柱（左右まで 1 本で通す）
        solid_box(x - 0.09, x + 0.09, -BUS_W + 0.01, BUS_W - 0.01, 1.27, 2.45, "ledge")
    solid_box(BUS_L - 0.1, BUS_L + 0.03, -0.85, 0.85, 2.52, 2.78, "tyre")  # 前の、何も書いていない板
    solid_box(-BUS_L - 0.06, BUS_L + 0.06, -BUS_W + 0.1, BUS_W - 0.1, 0.3, 0.52, "fin")
    for y in (-0.95, 0.95):
        solid_box(-BUS_L - 0.04, -BUS_L + 0.05, y - 0.16, y + 0.16, 0.66, 0.92, "red")
        solid_box(BUS_L - 0.05, BUS_L + 0.04, y - 0.2, y + 0.2, 0.62, 0.8, "fin")
    for x0, x1 in ((4.2, 5.0), (-0.3, 0.8)):  # 左がわの乗り口
        solid_box(x0, x1, BUS_W - 0.1, BUS_W + 0.05, 0.5, 2.4, "glass", pane)
    for x in (-3.1, 3.2):
        for y0, y1 in ((-BUS_W - 0.02, -0.9), (0.9, BUS_W + 0.02)):
            m.cache = {}
            r, n = 0.48, 10
            ring = [(x + r * math.cos(2 * math.pi * k / n), r + r * math.sin(2 * math.pi * k / n)) for k in range(n)]
            uv = [(0.5 + (-1.24 + (u - x) / r * 0.31) / CAR_L, (0.31 + (v - r) / r * 0.31) / CAR_H) for u, v in ring]
            a, b = [(u, y0, v) for u, v in ring], [(u, y1, v) for u, v in ring]
            m.poly(a, "carside", uv)
            m.poly(list(reversed(b)), "carside", list(reversed(uv)))
            for k in range(n):
                j = (k + 1) % n
                m.poly([a[j], a[k], b[k], b[j]], "tyre", m.QUAD)
    return m.done()


ONE_W, ONE_D, ONE_TOP = 50.0, 70.0, 97.0
ONE_LOW, ONE_LOBBY, ONE_OFFICE, ONE_HOTEL = 27.0, 39.0, 84.0, 92.0


def lattice(m, z0, z1, nx, ny, levels):
    """外の壁の格子: たての細い柱（1 本おきに太い）と、ぐるっと回る横の帯"""
    def post(x, y, wide):
        box(m, x - wide, x + wide, y - wide, y + wide, z0, z1, "fin")

    for k, x in enumerate(split(-ONE_W, ONE_W, 2 * ONE_W / nx)):
        for y in (-0.2, ONE_D + 0.2):
            post(x, y, 0.65 if k % 2 == 0 else 0.35)
    for k, y in enumerate(split(0, ONE_D, ONE_D / ny)[1:-1]):
        for x in (-ONE_W - 0.2, ONE_W + 0.2):
            post(x, y, 0.65 if k % 2 else 0.35)
    for k, z in enumerate(levels):
        out = 0.72 if k % 2 == 0 else 0.46  # 柱の面（0.55・0.85）と重ならない深さ
        # 帯の上と下の面は、格子と同じ暗い絵。前は、上が明るい屋上・下が白い絵で、遠くから白い点線に見えた（計画の 35 章）。
        # いちばん上の帯の上（テラスの床）は屋上の絵、オフィスのいちばん下の帯の下（テラスの天井）は白い絵のまま
        floor = z == levels[-1]
        box(m, -ONE_W - out, ONE_W + out, -out, ONE_D + out, z - 0.35, z + 0.35, "fin", "roof" if floor else "fin", 12.0 if floor else 1e9,
            "ledge" if z == ONE_LOBBY else "fin")


def make_one():
    m = Mesh("one_b")
    same = lambda names: {k: names for k in "frbl"}
    # 1〜5 階（店）・6〜7 階（少しおくのスカイロビー。正面にテラス）・8〜17 階（オフィス）・18〜19 階（おくに引いたホテル）・塔屋
    low = [0.0, 10.8, 18.9, ONE_LOW]
    building(m, -ONE_W, ONE_W, 0, ONE_D, low, same(["shop", "glass", "glass"]), step=12.5)
    building(m, -ONE_W + 1.6, ONE_W - 1.6, 7.0, ONE_D - 1.6, [ONE_LOW - 0.1, ONE_LOBBY + 0.1], same(["glass"]), step=12.5)
    office = split(ONE_LOBBY, ONE_OFFICE, 9.0)
    building(m, -ONE_W, ONE_W, 0, ONE_D, office, same(["glass"] * (len(office) - 1)), step=12.5)
    building(m, -ONE_W + 4.5, ONE_W - 4.5, 4.5, ONE_D - 4.5, [ONE_OFFICE - 0.1, ONE_HOTEL + 0.1], same(["panel"]), step=12.5)
    box(m, -ONE_W - 1.6, ONE_W + 1.6, -1.6, ONE_D + 1.6, ONE_HOTEL, ONE_HOTEL + 0.9, "fin", "roof", 12.5)
    building(m, -24, 24, 20, 50, [ONE_HOTEL + 0.8, ONE_TOP], same(["panel"]), step=12.0)
    # 格子（上と下）と、正面のロビーの柱
    lattice(m, 10.4, ONE_LOW + 0.2, 12, 8, [10.8, 18.9, ONE_LOW])
    lattice(m, ONE_LOBBY - 0.2, ONE_OFFICE + 0.2, 12, 8, office)
    for x in split(-ONE_W + 2, ONE_W - 2, 16.0):
        box(m, x - 0.45, x + 0.45, 0.6, 1.5, ONE_LOW, ONE_LOBBY, "ledge")
    # 正面の入口: 白いわくと、小さなひさし
    for x in (-9.0, 9.0):
        box(m, x - 0.6, x + 0.6, -1.5, 0.4, 0.0, 10.2, "ledge")
    box(m, -9.8, 9.8, -2.2, 0.3, 9.4, 10.1, "ledge")
    # 緑: 6 階のテラスと、18 階のまわり
    for x0, x1 in ((-44.0, -18.0), (-12.0, 12.0), (18.0, 44.0)):
        box(m, x0, x1, 2.6, 4.6, ONE_LOW - 0.1, ONE_LOW + 1.3, "ledge", "grass", 13.0)
        box(m, x0, x1, 1.0, 3.0, ONE_OFFICE - 0.1, ONE_OFFICE + 1.2, "ledge", "grass", 13.0)
        for k in range(3):
            x = x0 + (x1 - x0) * (k + 0.5) / 3
            gem(m, x, 3.6, ONE_LOW + 1.0, 1.5, 3.2)
            gem(m, x, 2.0, ONE_OFFICE + 0.9, 1.1, 2.4)
    return m.done()


TWIN_W, TWIN_GAP, TWIN_LOW, TWIN_EAVE, TWIN_TOP = 39.0, 3.0, 14.0, 110.6, 110.8
# 2 つの塔: 左右の向き（-1 = 東・+1 = 西）・14 m の所の手前とおく・いちばん上の手前とおく。
# 実物の資料にあるのは「西の塔の北の面と、東の塔の南の面は、上へ行くほど引く」まで。反対の面は少しせり出させた（設計値）
TWINS = ((-1, 4.0, 44.0, 1.0, 38.0), (1, 8.0, 48.0, 14.0, 51.0))


def leaning(m, x0, x1, levels, cell, top, step=12.0):
    """前とおくの面がななめの塔。levels = (高さ, 手前の y, おくの y) の段。左右の面はまっすぐ"""
    m.cache = {}
    xs = split(x0, x1, step)
    n = max(1, round((levels[0][2] - levels[0][1]) / step))
    ys = [[a + (b - a) * k / n for k in range(n + 1)] for _, a, b in levels]
    for k in range(len(levels) - 1):
        z, w, p, q = levels[k][0], levels[k + 1][0], ys[k], ys[k + 1]
        for a, b in zip(xs, xs[1:]):
            m.poly([(a, p[0], z), (b, p[0], z), (b, q[0], w), (a, q[0], w)], cell, m.QUAD)
            m.poly([(b, p[-1], z), (a, p[-1], z), (a, q[-1], w), (b, q[-1], w)], cell, m.QUAD)
        for j in range(n):
            m.poly([(x1, p[j], z), (x1, p[j + 1], z), (x1, q[j + 1], w), (x1, q[j], w)], cell, m.QUAD)
            m.poly([(x0, p[j + 1], z), (x0, p[j], z), (x0, q[j], w), (x0, q[j + 1], w)], cell, m.QUAD)
    z, q = levels[-1][0], ys[-1]
    for a, b in zip(xs, xs[1:]):
        for j in range(n):
            m.poly([(a, q[j], z), (b, q[j], z), (b, q[j + 1], z), (a, q[j + 1], z)], top, m.QUAD)
    z, p = levels[0][0], ys[0]
    ring = [(x, p[0], z) for x in xs] + [(x1, y, z) for y in p[1:]] + [(x, p[-1], z) for x in reversed(xs[:-1])] + [(x0, y, z) for y in reversed(p[1:-1])]
    m.poly(list(reversed(ring)), "ledge")


def make_twin():
    m = Mesh("twin_b")
    same = lambda names: {k: names for k in "frbl"}
    zs = split(TWIN_LOW, TWIN_EAVE, 8.8)  # 1 段 = 2 階分
    for side, a0, b0, a1, b1 in TWINS:
        x0, x1 = (TWIN_GAP, TWIN_W) if side > 0 else (-TWIN_W, -TWIN_GAP)
        at = lambda z: (a0 + (a1 - a0) * (z - TWIN_LOW) / (TWIN_EAVE - TWIN_LOW), b0 + (b1 - b0) * (z - TWIN_LOW) / (TWIN_EAVE - TWIN_LOW))
        leaning(m, x0, x1, [(z, *at(z)) for z in zs], "glass", "roof")
        # 2 階分ごとの細い横の帯と、いちばん上のふち（屋上の床）。柱の面（0.45）と重ならない深さ
        for z in zs[1:-1]:
            a, b = at(z)
            box(m, x0 - 0.3, x1 + 0.3, a - 0.3, b + 0.3, z - 0.25, z + 0.25, "fin")
        box(m, x0 - 0.6, x1 + 0.6, a1 - 0.6, b1 + 0.6, TWIN_TOP - 0.9, TWIN_TOP, "fin", "roof", 12.0)
        # たての細いフィン（ななめの面にそわせる）。上の 2 段は、間にもう 1 本ずつ
        for k, x in enumerate(split(x0, x1, 3.0)[1:-1]):
            low = TWIN_LOW - 0.2 if k % 2 else zs[-3]
            for j in (0, 1):
                m.bar((x, at(low)[j], low), (x, at(TWIN_TOP - 0.5)[j], TWIN_TOP - 0.5), 0.35, 0.9, "fin")
        edge = x1 if side > 0 else x0
        for y in split(max(a0, a1) + 3, min(b0, b1) - 3, 7.0):
            box(m, edge - 0.45, edge + 0.45, y - 0.18, y + 0.18, TWIN_LOW - 0.2, TWIN_TOP - 0.5, "fin")
        # 下の 3 階分は、少し引いたガラス。ななめの白い柱が、上の塔をささえる
        out0, out1 = (x0, x1 - 1.0) if side > 0 else (x0 + 1.0, x1)
        building(m, out0, out1, a0 + 4, b0 - 4, [0.0, 8.0, TWIN_LOW + 0.3], same(["shop", "glass"]))
        for x in split(x0 + 2.0, x1 - 2.0, 8.0):
            if side < 0:
                m.bar((x, a0 + 3.0, -0.2), (x, a0 + 0.8, TWIN_LOW + 0.2), 0.9, 0.9, "ledge")
            m.bar((x, b0 - 3.0, -0.2), (x, b0 - 0.8, TWIN_LOW + 0.2), 0.9, 0.9, "ledge")
    # まん中の、すきとおった所（2 つの塔より引いて、少し低い）。下は、通りぬけ通路の入口の形（通れない）
    building(m, -TWIN_GAP - 0.4, TWIN_GAP + 0.4, 18.0, 34.0, [0.0, 10.0] + split(TWIN_LOW, 106.0, 8.8), same(["shop"] + ["glass"] * (len(split(TWIN_LOW, 106.0, 8.8)))), step=8.0)
    for y in (17.2, 34.8):
        box(m, -TWIN_GAP + 0.1, TWIN_GAP - 0.1, y - 0.6, y + 0.6, 9.6, 10.6, "ledge")
    # 大通りの側の、低い建物（屋上は緑のテラス）
    building(m, 5.0, 37.0, 0.0, 13.0, [0.0, 8.8], same(["shop"]), top="stone")
    box(m, 4.4, 37.6, -0.6, 11.4, 8.5, 9.2, "ledge", "stone", 12.0)
    # 緑: 低い建物の上と、広場の側の 2 段のテラス
    for x in (8.0, 22.0):
        box(m, x, x + 12.0, 1.0, 3.6, 9.1, 10.3, "ledge", "grass", 12.0)
        for k in range(3):
            gem(m, x + 2 + 4 * k, 2.3, 10.0, 1.2, 2.8)
    for x0, x1, y0, y1, z in ((-36.0, -8.0, 40.5, 50.0, 3.6), (-36.0, -8.0, 40.4, 46.0, 7.2), (8.0, 36.0, 44.5, 54.0, 3.6)):
        box(m, x0 + z / 10, x1 - z / 10, y0, y1, -0.1, z, "stone", "grass", 12.0)
        for k in range(4):
            gem(m, x0 + (x1 - x0) * (k + 0.5) / 4, y1 - 1.6, z - 0.3, 1.4, 3.4)
    # 南の広場（しばふ。72 × 41 m = 約 3,000 m2。街の床からはみ出さない形）と、まわりの木
    box(m, -36.0, 36.0, 56.0, 97.0, -0.3, 0.25, "stone", "grass", 11.0)
    for x in split(-32.0, 32.0, 12.0):
        for y in (58.5, 94.5):
            gem(m, x, y, 0.1, 1.8, 6.0)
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


station = make_station()
solid = check_solid(station)
station.data.calc_loop_triangles()
zmax = max(v.co.z for v in station.data.vertices)
print("TRI", len(station.data.loop_triangles), "top %.2f m" % zmax)
car = make_car()
car_solid = check_solid(car)
car.data.calc_loop_triangles()
print("CAR TRI", len(car.data.loop_triangles))
bus = make_bus()
bus_solid = check_solid(bus)
bus.data.calc_loop_triangles()
print("BUS TRI", len(bus.data.loop_triangles))
one = make_one()
one_solid = check_solid(one)
one.data.calc_loop_triangles()
print("ONE TRI", len(one.data.loop_triangles), "top %.2f m" % max(v.co.z for v in one.data.vertices))
towers = make_twin()
towers_solid = check_solid(towers)
towers.data.calc_loop_triangles()
print("TWIN TRI", len(towers.data.loop_triangles), "top %.2f m" % max(v.co.z for v in towers.data.vertices))
if SIZE == 0:
    print("SHAPES OK")
    sys.exit(0)

# ---- 画像（全部、計算のもよう） ----
PX = SIZE / 1024
rng = np.random.default_rng(1963)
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
    """割合（0〜1）の四角をぬる"""
    h, w = c["color"].shape[:2]
    s = (slice(round(y0 * h), max(round(y0 * h) + 1, round(y1 * h))), slice(round(x0 * w), max(round(x0 * w) + 1, round(x1 * w))))
    c["color"][s] = np.array(rgb, dtype=np.float32) / 255
    if rough is not None:
        c["roughness"][s] = rough
    if metal is not None:
        c["metalness"][s] = metal
    if height is not None:
        c["height"][s] = height


cells = {
    "panel": base("panel", (206, 208, 208), 0.5, 0.1, 0.03), "stone": base("stone", (196, 178, 152), 0.8, 0, 0.06, 10),
    "glass": base("glass", (70, 104, 124), 0.1, 0.3, 0.06, 60), "shop": base("shop", (168, 168, 162), 0.6, 0, 0.05),
    "bay": base("bay", (176, 174, 168), 0.85, 0, 0.06), "clock": base("clock", (246, 244, 236), 0.4, 0, 0.01),
    "soffit": base("soffit", (214, 206, 190), 0.6, 0, 0.03), "roof": base("roof", (168, 166, 160), 0.88, 0, 0.06),
    "wood": base("wood", (150, 112, 78), 0.75, 0, 0.08), "grass": base("grass", (98, 138, 66), 0.95, 0, 0.16, 6),
    "ledge": base("ledge", (226, 226, 220), 0.55, 0, 0.03), "fin": base("fin", (92, 98, 104), 0.4, 0.5, 0.03),
    "red": base("red", (186, 58, 40), 0.6, 0, 0.04), "leaf": base("leaf", (74, 116, 54), 0.95, 0, 0.2, 6),
}
GLASS = ((52, 78, 96), (66, 96, 114), (84, 112, 126), (60, 88, 104))


def window(c, x0, x1, y0, y1, frame=(84, 90, 96)):
    """くぼんだ窓（わく・ガラス）"""
    rect(c, x0, x1, y0, y1, frame, 0.45, 0.4, -1.0)
    tx, ty = 2.5 / c["color"].shape[1], 2.5 / c["color"].shape[0]
    rect(c, x0 + tx, x1 - tx, y0 + ty, y1 - ty, GLASS[rng.integers(len(GLASS))], 0.1, 0.3, -2.0)


# 北の壁（1 枚 = 2 階）: 横に長いガラスの帯・細いたての羽根・明るい板
c = cells["panel"]
for f in range(2):
    for k in range(4):
        rect(c, k / 4, k / 4 + 0.006, f / 2, f / 2 + 0.16, (158, 161, 162), 0.7, 0, -1.0)
    for k in range(12):
        rect(c, k / 12, (k + 1) / 12, f / 2 + 0.16, f / 2 + 0.48, GLASS[rng.integers(len(GLASS))], 0.1, 0.3, -2.0)
        if rng.random() < 0.3:
            rect(c, k / 12, (k + 1) / 12, f / 2 + 0.38, f / 2 + 0.48, (178, 172, 152), 0.4, 0, -2.0)
    rect(c, 0, 1, f / 2 + 0.16, f / 2 + 0.172, (110, 116, 120), 0.4, 0.4, 0.0)
    rect(c, 0, 1, f / 2 + 0.48, f / 2 + 0.5, (110, 116, 120), 0.4, 0.4, 0.0)
    for k in range(12):
        rect(c, k / 12, k / 12 + 0.013, f / 2 + 0.10, f / 2 + 0.5, (228, 230, 230), 0.5, 0.1, 2.0)
# 南の壁: 大きな石の板と、2 階分つながった細いガラス
c = cells["stone"]
for k in range(4):
    rect(c, 0, 1, k / 4, k / 4 + 0.008, (158, 142, 118), 0.9, 0, -1.0)
for k in range(5):
    a = k / 5
    c["color"][:, round(a * c["color"].shape[1]):round((k + 1) / 5 * c["color"].shape[1])] *= 1 + (rng.random() - 0.5) * 0.05
    rect(c, a, a + 0.007, 0, 1, (158, 142, 118), 0.9, 0, -1.0)
for a, wide in ((0.23, 0.05), (0.31, 0.05), (0.74, 0.13)):
    window(c, a, a + wide, 0.0, 1.0, (92, 84, 74))
    for k in range(4):
        rect(c, a, a + wide, k / 4, k / 4 + 0.012, (92, 84, 74), 0.5, 0.3, -1.0)
# まん中: ガラスの大きな面（1 枚ずつ少し色がちがう）
c = cells["glass"]
for i in range(5):
    for j in range(4):
        rect(c, i / 5, (i + 1) / 5, j / 4, (j + 1) / 4, GLASS[rng.integers(len(GLASS))], 0.1, 0.35, 0.0)
for i in range(5):
    rect(c, i / 5, i / 5 + 0.012, 0, 1, (206, 210, 212), 0.4, 0.4, 2.0)
for j in range(4):
    rect(c, 0, 1, j / 4, j / 4 + 0.012, (206, 210, 212), 0.4, 0.4, 2.0)
# 1〜2 階: 背の高いガラス。中は、上が明るく下が暗い（文字なし）
c = cells["shop"]
hh, ww = c["color"].shape[:2]
for k in range(3):
    a, b = k / 3 + 0.02, (k + 1) / 3 - 0.02
    rect(c, a, b, 0.03, 0.84, (70, 84, 90), 0.14, 0.2, -3.0)
    xa, xb = round(a * ww), round(b * ww)
    for lo, hi in ((0.03, 0.44), (0.47, 0.84)):
        ya, yb = round(lo * hh), round(hi * hh)
        t = ((np.arange(ya, yb) - ya) / (yb - ya))[:, None, None] ** 1.6
        warm = np.array((226, 190, 130), dtype=np.float32) / 255
        cool = np.array((58, 70, 78), dtype=np.float32) / 255
        c["color"][ya:yb, xa:xb] = cool * (1 - t) + warm * t
        for _ in range(3):  # 中の人や棚のような、ぼんやりした影
            u, v = a + (b - a) * rng.random() * 0.85, 0.16 + 0.2 * rng.random()
            xs, xe = round(u * ww), round((u + 0.035) * ww)
            c["color"][ya:ya + round((yb - ya) * v * 1.6), xs:xe] *= 0.62
    rect(c, a, b, 0.44, 0.47, (96, 100, 104), 0.4, 0.4, -1.0)
    for q in (1, 2):
        u = a + (b - a) * q / 3
        rect(c, u - 0.003, u + 0.003, 0.03, 0.84, (70, 74, 78), 0.4, 0.5, -1.0)
rect(c, 0, 1, 0.86, 1, (204, 204, 198), 0.5, 0, 1.0)
rect(c, 0, 1, 0.0, 0.025, (112, 110, 106), 0.85, 0)
# 線路の側の下: ホームへの暗い開き
c = cells["bay"]
for k in range(2):
    rect(c, k / 2 + 0.06, (k + 1) / 2 - 0.06, 0.0, 0.80, (40, 44, 50), 0.9, 0, -3.0)
    rect(c, k / 2 + 0.06, (k + 1) / 2 - 0.06, 0.12, 0.20, (190, 176, 70), 0.8, 0, -2.0)
# 車: 横（x -2〜2 m・高さ 0〜1.48 m）・前・うしろ
for key in ("paint", "carside", "carfront", "carrear"):
    cells[key] = base(key, (198, 202, 206), 0.25, 0.35, 0.01)
cells["tyre"] = base("tyre", (34, 35, 37), 0.9, 0, 0.04)
c = cells["carside"]
hh, ww = c["color"].shape[:2]
cy, cx = np.mgrid[0:hh, 0:ww]
cx, cy = ((cx + 0.5) / ww - 0.5) * CAR_L, (cy + 0.5) / hh * CAR_H


def fill(mask, rgb, rough, metal):
    c["color"][mask] = np.array(rgb, dtype=np.float32) / 255
    c["roughness"][mask] = rough
    c["metalness"][mask] = metal


roof_x0, roof_x1 = -1.78 + (cy - 0.98) * 0.42, 0.93 - (cy - 0.98) * 1.36
fill((cy > 0.98) & (cy < 1.36) & (cx > roof_x0) & (cx < roof_x1), (34, 44, 52), 0.1, 0.1)
for x0 in (-1.02, -0.06):
    fill((np.abs(cx - x0) < 0.035) & (cy > 0.97) & (cy < 1.38), (28, 30, 32), 0.5, 0)
for x0 in (-1.02, -0.06, 0.86):
    fill((np.abs(cx - x0) < 0.008) & (cy > 0.34) & (cy < 0.94), (110, 114, 118), 0.6, 0)
for x0 in (-0.84, 0.12):
    fill((np.abs(cx - x0) < 0.09) & (np.abs(cy - 0.82) < 0.016), (120, 124, 128), 0.3, 0.6)
fill((cy < 0.32) & (np.abs(cx) < 1.95), (52, 54, 57), 0.8, 0)
fill((cx > 1.72) & (np.abs(cy - 0.64) < 0.06), (236, 238, 232), 0.15, 0)
fill((cx < -1.80) & (np.abs(cy - 0.80) < 0.09), (176, 34, 30), 0.2, 0)
for x0 in (-1.24, 1.22):
    far = np.hypot(cx - x0, cy - 0.31)
    turn = np.arctan2(cy - 0.31, cx - x0)
    fill(far < 0.37, (28, 29, 31), 0.9, 0)
    fill((far < 0.215) & (np.cos(turn * 5) > -0.2), (176, 180, 184), 0.35, 0.8)
    fill(far < 0.05, (120, 124, 128), 0.35, 0.8)
for name, lamp, low, high in (("carfront", (238, 240, 234), 0.40, 0.50), ("carrear", (180, 34, 30), 0.48, 0.62)):
    c = cells[name]
    rect(c, 0.10, 0.90, 0.65, 0.93, (34, 44, 52), 0.1, 0.1)
    for a in (0.06, 0.72):
        rect(c, a, a + 0.22, low, high, lamp, 0.15, 0)
    rect(c, 0.0, 1.0, 0.0, 0.22, (52, 54, 57), 0.8, 0)
    rect(c, 0.36, 0.64, 0.28, 0.36, (228, 230, 226), 0.6, 0)  # 番号のない白い板
    if name == "carfront":
        rect(c, 0.30, 0.70, 0.40, 0.47, (44, 46, 50), 0.6, 0)
# 大時計: 目もりと針だけ（数字・文字なし・10 時 10 分）
c = cells["clock"]
hh, ww = c["color"].shape[:2]
gy, gx = np.mgrid[0:hh, 0:ww]
gx, gy = (gx + 0.5) / ww * 2 - 1, (gy + 0.5) / hh * 2 - 1


def hand(deg, r0, r1, wide):
    a = math.radians(deg)
    along, side = gx * math.sin(a) + gy * math.cos(a), gx * math.cos(a) - gy * math.sin(a)
    c["color"][(along > r0) & (along < r1) & (np.abs(side) < wide)] = (0.11, 0.12, 0.14)


for k in range(12):  # 分の目もりは、遠くではつぶれるので、描かない
    hand(30 * k, 0.70 if k % 3 == 0 else 0.76, 0.90, 0.060 if k % 3 == 0 else 0.040)
hand(305, -0.14, 0.52, 0.085)
hand(60, -0.16, 0.74, 0.060)
c["color"][gx * gx + gy * gy < 0.11 ** 2] = (0.11, 0.12, 0.14)
for name, n, rgb in (("soffit", 8, (170, 160, 142)), ("roof", 5, (140, 138, 132)), ("wood", 10, (104, 76, 52))):
    for k in range(n):
        rect(cells[name], k / n, k / n + 0.012, 0, 1, rgb, None, None, -1.0)
for k in range(5):
    rect(cells["roof"], 0, 1, k / 5, k / 5 + 0.012, (140, 138, 132), None, None, -1.0)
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
    img = bpy.data.images.new("station_" + kind, SIZE, SIZE, alpha=False)
    img.colorspace_settings.name = "sRGB" if kind == "color" else "Non-Color"
    img.pixels.foreach_set(a.reshape(-1))
    img.update()
    img.filepath_raw = os.path.join(OUT, "station_%s.png" % kind)
    img.file_format = "PNG"
    img.save()
    atlas[kind] = img

pbr = bpy.data.materials.new("pbr_station")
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

# ---- 書き出し（1/13 の studs・基準点 = 正面の壁のまん中の下・正面 -Y・南 +X） ----
report = {}
for ob, facts, extra in ((station, solid, {"eave_studs": round(EAVE * K, 3), "clock_studs": round(2 * CLOCK_R * K, 3)}), (car, car_solid, {}), (one, one_solid, {}), (bus, bus_solid, {}), (towers, towers_solid, {})):
    me = ob.data
    me.materials.append(pbr)
    me.transform(Matrix.Scale(K, 4))
    me.update()
    me.calc_loop_triangles()
    lo = [round(min(v.co[k] for v in me.vertices), 3) for k in range(3)]
    hi = [round(max(v.co[k] for v in me.vertices), 3) for k in range(3)]
    uvs = [tuple(q.uv) for q in me.uv_layers["UVMap"].data]
    report[ob.name] = {"set": "station", "triangles": len(me.loop_triangles), "min_studs": lo, "max_studs": hi,
                       "bounds_studs": [round(hi[k] - lo[k], 3) for k in range(3)],
                       "uv_in_0_1": all(0 <= a <= 1 and 0 <= b <= 1 for a, b in uvs), **extra, **facts}
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, ob.name + ".fbx"), use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_tspace=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
json.dump(report, open(os.path.join(OUT, "station_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("PART", report)


# ---- 確かめる絵 ----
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
    for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, -0.04, 0, 2, (38, 52, 92)), (0.04, 1, 0, 2, (38, 52, 92)),
                                (-2, -1.04, 2, 4, (234, 190, 150)), (1.04, 2, 2, 4, (234, 190, 150)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
        block(x + a, x + b, y - 0.5, y + 0.5, z + c0, z + d0, col)


block(-150, 250, -150, 150, -1, 0, (150, 152, 150))
car.location = (2.6, -7.2, 0.0)
bus.location = (16.0, -7.4, 0.0)
bus2 = bus.copy()  # 反対がわを見せる 1 台。絵のためだけ
bus2.location, bus2.rotation_euler = (19.0, -9.4, 0.0), (0, 0, math.radians(165))
scene.collection.objects.link(bus2)
one.location = (100, 0, 0)  # 絵のためだけ（書き出した後に置く）
towers.location = (160, 0, 0)
twin = car.copy()  # 同じ車をもう 1 台（うしろ向き）。絵のためだけ
twin.location, twin.rotation_euler = (4.4, -8.4, 0.0), (0, 0, math.radians(200))
scene.collection.objects.link(twin)
kid(6.0, -8.0, 0.0)
kid(108.0, -5.0, 0.0)
kid(154.0, -3.0, 0.0)
kid(166.0, 22.0, 0.0)
kid(-16.0, -2.0, 0.0)
kid(-12.0, 3.4, EAVE * K)
world = bpy.data.worlds.new("W")
scene.world = world
world.use_nodes = True
wn = world.node_tree
bg = next(n for n in wn.nodes if n.type == "BACKGROUND")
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
scene.cycles.samples = 48
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "AgX"
scene.render.resolution_x, scene.render.resolution_y = 1400, 850
for fn, loc, look, fov in (
    ("preview_station.png", (34, -58, 30), (2, 6, 6), 56),
    ("preview_clock.png", (5, -20, 6.5), (0, 0, 6.6), 62),
    ("preview_street.png", (-30, -13, 5.5), (-6, 0, 7), 68),
    ("preview_roof.png", (-34, -30, 44), (4, 14, 12), 56),
    ("preview_car.png", (4.6, -10.6, 1.3), (3.4, -7.8, 0.2), 42),
    ("preview_one.png", (126, -44, 24), (99, 4, 12), 56),
    ("preview_one_street.png", (84, -15, 4.5), (100, 0, 9), 72),
    ("preview_one_lobby.png", (110, -16, 13), (102, 0, 9.5), 52),
    ("preview_bus.png", (20.2, -12.6, 2.2), (17.6, -8.2, 0.3), 56),
    ("preview_bus_street.png", (12.6, -11.4, 1.8), (17.0, -7.9, 0.3), 56),
    ("preview_twin.png", (190, -38, 20), (160, 5, 14), 56),
    ("preview_twin_front.png", (160, -50, 14), (160, 5, 14.5), 52),
    ("preview_twin_street.png", (146, -14, 4.5), (162, 2, 11), 76),
    ("preview_twin_plaza.png", (138, 52, 18), (160, 10, 12), 56),
    ("preview_twin_roof.png", (184, -18, 42), (160, 7, 24), 56),
    ("preview_back.png", (58, 66, 30), (6, 14, 6), 56),
):
    cam.angle = math.radians(fov)
    co.location = loc
    co.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, fn)
    bpy.ops.render.render(write_still=True, scene=scene.name)
    print("saved", fn)
