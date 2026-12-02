"""TOWN-029: 1/13 の新しい街の、空港のターミナルビルを実物らしく作り直す（前の版 = real_hakata_kit.py の terminal_b・844 三角形）。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    python3 assets/blender/town13_airport_kit.py -- <出力フォルダ> [what]
    （クラウドでは pip の bpy 5.3.0。blender --background --factory-startup --python ... -- <出力フォルダ> でも動く）
    what = mesh（形と FBX と json だけ）/ all（それに見本の絵）/ check（形を調べるだけ）
出力: t13_terminal.fbx（中に t13_terminal と Night_t13_terminal の 2 つ）・town13_airport_kit.json・preview_*.png

画像: 新しい画像は作らない。上げてある海のタワーの組（tower・real_tower_kit.py）を使う。置き場所は real_tower_kit.py の CELLS とくらべて確かめる。

数字のもと（2026-12-02 に読んだ文章。写真は使わない）:
- 国内線ターミナルビル: 地下 2 階〜地上 5 階・約 12 万 8000 m²（Impress Watch トラベル 2025-03-05）
- 国際線ターミナルビル: 地上 4 階・S 造・建築面積 20,254 m²・延床面積 56,860 m²（福岡市の CASBEE の届け 2022-04）、
  西向きのアクセスホールは屋根を前へ出して日よけにしている（同じ届け）、飛行機のじゃまにならない高さ（同じ届け・数字なし）
- 国際線は 2025-12-20 に北へ増築して床を倍に（Aviation Wire 2025-12-21）
- 長さ・高さ・屋根の形の数字は、読んだページに書かれていなかった
自分で決めた数（設計値）:
- 本体の長さ 152 m（実物はもっと長いが、1/13 の区画〔はば約 45 studs〕に入る長さ）・奥行き 46 m・地上 4 階＋屋上（展望デッキ）・屋上 25.4 m・
  まん中の吹きぬけのホールの、ゆるいアーチの屋根（てっぺん 31.4 m）
- 正面: 出発の車の道（高さ 2 m の台・はば 8 m・両はしに坂）と、屋上のふちから前へのびる大きな日よけの屋根（前へ少し上がる）、1 階は着いた人の車寄せ
  （遊ぶ人は約 6 studs = 22 m の背なので、屋根の下を 23 m 以上空ける。実物の高架の高さより、遊べることを先にした）
- 空の側: 2 階建てのコンコース（奥行き 14 m）と、搭乗橋 4 本（つなぎの通路・回る台・のびる筒・先の部屋・足）
名前・ロゴ・文字・写真・外の素材なし。会社ならではの形はまねしない（公開されている階の数・広さと、空港によくある形の組み合わせ）。
向き: 正面（大通りの側）= -Y。基準点 = 本体の正面のまん中の下（前の terminal_b と同じ。置く場所 x -113・z 124.2 のままで入る）
"""
import json
import math
import os
import sys

import bpy  # noqa: I001（pip の bpy は、bmesh より先に読む）
import bmesh
from mathutils import Matrix, Vector

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(ARGS[0] if ARGS else "airport_out")
WHAT = ARGS[1] if len(ARGS) > 1 else "all"
os.makedirs(OUT, exist_ok=True)
K = (1 / 13) / 0.28  # m → 1/13 の studs
HERE = os.path.dirname(os.path.abspath(__file__))

for ob in list(bpy.data.objects):  # pip の bpy は、はじめの箱などがあるので消す
    bpy.data.objects.remove(ob)
scene = bpy.context.scene

# ---- 上げてある tower の組の置き場所（1024 のときの画素・左下が 0）。real_tower_kit.py の CELLS と同じ ----
TOWER_CELLS = {
    "mirror": (32, 32, 440, 440), "deck": (536, 32, 440, 180), "hall": (536, 276, 440, 180),
    "white": (32, 536, 100, 100), "steel": (196, 536, 100, 100), "stone": (360, 536, 100, 100), "red": (524, 536, 100, 100),
    "roof": (688, 536, 200, 200), "louver": (32, 700, 300, 140),
}
_tower_src = open(os.path.join(HERE, "real_tower_kit.py"), encoding="utf-8").read()
assert all(('"%s": %s' % (k, v)) in _tower_src for k, v in TOWER_CELLS.items()), "real_tower_kit.py の置き場所が変わった"
# 中身: hall = 青いガラス（横 6 枚 × たて 2 枚・白い枠）／deck = こい青のガラス（たての細い枠 14 本・下に白い帯）／
#       mirror = 明るい青のガラス（10 × 10）／louver = 横のルーバー／roof = 灰色の屋根／white・steel・stone・red = 1 色
QUAD = [(0, 0), (1, 0), (1, 1), (0, 1)]
# 区画の外に出ない約束（studs・前の terminal_b の置き場所から: 西は管制塔、東は車の道 hakata、前は大通り、おくは空港の区画）
LIMIT_X, LIMIT_Y0, LIMIT_Y1 = 22.0, -2.75, 25.3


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
        """uvs は置き場所の中の位置（なければ、上から見た形に合わせる）。面の向きは done() でそろえる"""
        f = self.bm.faces.new([self.vert(p) for p in pts])
        x, y, w, h = TOWER_CELLS[cell]
        if uvs is None:
            xs, ys = [p[0] for p in pts], [p[1] for p in pts]
            uvs = [((p[0] - min(xs)) / max(max(xs) - min(xs), 1e-6), (p[1] - min(ys)) / max(max(ys) - min(ys), 1e-6)) for p in pts]
        for lp, (u, v) in zip(f.loops, uvs):
            lp[self.uv].uv = ((x + min(max(u, 0), 1) * w) / 1024, (y + min(max(v, 0), 1) * h) / 1024)

    def loft(self, rings, cells, caps, tile=None):
        """rings = 下から上への輪（上から見て左まわり）。tile = 横に 1 枚の絵をはる長さ（m）"""
        self.cache = {}
        n = len(rings[0])
        for k in range(len(rings) - 1):
            lo, hi = rings[k], rings[k + 1]
            for i in range(n):
                j = (i + 1) % n
                u = min(1.0, max(0.15, math.dist(lo[i][:2], lo[j][:2]) / tile)) if tile else 1.0
                self.poly([lo[i], lo[j], hi[j], hi[i]], cells[k], [(0, 0), (u, 0), (u, 1), (0, 1)])
        self.poly(list(rings[-1]), caps[1])
        self.poly(list(reversed(rings[0])), caps[0])

    def box(self, x0, x1, y0, y1, z0, z1, side, top=None, tile=None, under=None):
        pts = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
        if tile:  # 長い面は、tile ごとに分ける（絵がのびない）
            pts = []
            for a, b in (((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0))):
                n = max(1, round(math.dist(a, b) / tile))
                pts += [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n)]
        self.loft([[(x, y, z0) for x, y in pts], [(x, y, z1) for x, y in pts]], [side], (under or top or side, top or side), tile)

    def hexa(self, p, cell, top=None):
        """8 点の六面体（p[0:4] = 下の 4 点・p[4:8] = 上の 4 点。上から見て同じまわり）"""
        self.cache = {}
        lo, hi = p[:4], p[4:]
        for i in range(4):
            j = (i + 1) % 4
            self.poly([lo[i], lo[j], hi[j], hi[i]], cell, QUAD)
        self.poly(list(hi), top or cell, QUAD)
        self.poly(list(reversed(lo)), cell, QUAD)

    def bar(self, a, b, w, hgt, cell):
        """a → b の四角い棒"""
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        s = d.cross(Vector((0, 0, 1)))
        s = (s.normalized() if s.length > 1e-4 else Vector((1, 0, 0))) * (w / 2)
        t = s.normalized().cross(d) * (hgt / 2)
        q0 = [tuple(a + k) for k in (s + t, -s + t, -s - t, s - t)]
        q1 = [tuple(b + k) for k in (s + t, -s + t, -s - t, s - t)]
        self.hexa(q0 + q1, cell)

    def cyl(self, cx, cy, r0, r1, z0, z1, side, top=None, seg=10):
        ring = lambda r, z: [(cx + r * math.cos(2 * math.pi * (k + 0.5) / seg), cy + r * math.sin(2 * math.pi * (k + 0.5) / seg), z) for k in range(seg)]
        self.loft([ring(r0, z0), ring(r1, z1)], [side], (top or side, top or side))

    def extrude_y(self, prof, y0, y1, cells, face, top_cell=None):
        """prof = 前から見た形（x, z）の点・cells[k] = k 番目の辺の絵・face = 前とうしろの面の絵。y0 → y1 に押し出す"""
        self.cache = {}
        n = len(prof)
        front = [(x, y0, z) for x, z in prof]
        back = [(x, y1, z) for x, z in prof]
        xs, zs = [p[0] for p in prof], [p[1] for p in prof]
        uv = [((x - min(xs)) / (max(xs) - min(xs)), (z - min(zs)) / (max(zs) - min(zs))) for x, z in prof]
        self.poly(front, face, uv)
        self.poly(list(reversed(back)), face, list(reversed(uv)))
        for i in range(n):
            j = (i + 1) % n
            self.poly([front[i], front[j], back[j], back[i]], cells[i], QUAD)

    def done(self):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)  # 形ごとに、外を向くようにそろえる
        for f in self.bm.faces:
            f.smooth = False
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        ob = bpy.data.objects.new(self.name, me)
        scene.collection.objects.link(ob)
        return ob


# ======================= 数（m・設計値） =======================
HX, D = 76.0, 46.0  # 本体の半分の長さ・奥行き（y = 0 が正面のガラス）
FL = [0.0, 6.0, 12.5, 19.0, 25.4]  # 1 階（着く）・2 階（出発）・3 階・4 階・屋上（日よけの屋根の下を遊ぶ人が通れる高さにするため、各階を高めにした）
HALL_X, HALL_Y0, HALL_Y1, HALL_WALL, HALL_TOP = 26.0, 3.0, 42.0, 27.4, 31.4  # まん中の吹きぬけのホール
ROAD_Y0, ROAD_Y1, ROAD_Z, ROAD_T, ROAD_X = -9.4, -1.2, 2.0, 1.0, 62.0  # 出発の車の道（低い台）と、坂の始まり
RAMP_X = 78.0  # 坂のおわり（地面）
CAN_Y0, CAN_Y1, CAN_Z_IN, CAN_Z_OUT, CAN_T, CAN_X = -9.7, -0.3, 26.0, 27.2, 0.6, 72.0  # 日よけの屋根（屋上のふちから前へのび、少し上がる）
PLAYER_H = 6.3 / K  # 遊ぶ人の背（約 6 studs）に少しゆとり。車の道の上で、日よけの屋根の下までこれだけ空ける（PR #211 の確認）
CON_Y0, CON_Y1, CON_X, CON_H = D, 60.0, 78.0, 11.0  # 空の側のコンコース
BRIDGES = (-58.0, -20.0, 20.0, 58.0)  # 搭乗橋の x
BR_Z0, BR_Z1 = 5.4, 8.4  # 搭乗橋の筒の下と上（2 階の高さ）

# 車の道の上の、日よけの屋根の下の高さ（いちばん低いのは建物の側のはし）
_under_in = CAN_Z_IN - CAN_T + (CAN_Z_OUT - CAN_Z_IN) * (CAN_Y1 - ROAD_Y1) / (CAN_Y1 - CAN_Y0)
assert _under_in - ROAD_Z >= PLAYER_H, "日よけの屋根が低くて、車の道を歩けない: %.1f m" % (_under_in - ROAD_Z)
assert CAN_Z_IN == FL[4] + 0.6, "日よけの屋根は、屋上のふちの上の面とそろえる"


def arch_z(x):
    return HALL_WALL + (HALL_TOP - HALL_WALL) * (1 - (x / HALL_X) ** 2)


def make_terminal():
    m = Mesh("t13_terminal")
    # ---- 本体（階ごとの帯）----
    m.box(-HX, HX, 2.0, D, FL[0], FL[1], "deck", "roof", tile=14.0)  # 1 階: 高架の下で少しおくに引いた、こいガラス
    m.box(-HX, HX, 0.0, D, FL[1], FL[2], "hall", "roof", tile=18.0)  # 2 階: 出発のロビー
    m.box(-HX, HX, 0.0, D, FL[2], FL[3], "hall", "roof", tile=18.0)  # 3 階
    m.box(-HX - 0.5, HX + 0.5, -0.5, D + 0.5, FL[3], FL[4], "louver", "roof", tile=16.0)  # 4 階: ルーバーの帯
    for z in (FL[1], FL[2]):  # 床の厚みの白い線
        m.box(-HX - 0.3, HX + 0.3, -0.3, D + 0.3, z - 0.3, z + 0.3, "white", tile=40.0)
    m.box(-HX - 0.7, HX + 0.7, -0.7, D + 0.7, FL[4], FL[4] + 0.6, "white", "roof", tile=40.0)  # 屋上のふち
    # 正面のたての白い柱（12 m ごと・2〜3 階）
    for k in range(13):
        x = -72.0 + 12.0 * k
        m.box(x - 0.35, x + 0.35, -0.6, 0.0, FL[1], FL[3], "white")
    # ---- まん中の吹きぬけのホール（前から見て、ゆるいアーチ）----
    seg = 8
    prof = [(-HALL_X, FL[4] + 0.6), (HALL_X, FL[4] + 0.6)] + [(HALL_X - 2 * HALL_X * q / seg, arch_z(HALL_X - 2 * HALL_X * q / seg)) for q in range(seg + 1)]
    cells = ["roof", "mirror"] + ["roof"] * seg + ["mirror"]  # 下（かくれる）・右のかべ・アーチ・左のかべ
    assert len(cells) == len(prof)
    m.extrude_y(prof, HALL_Y0, HALL_Y1, cells, "mirror")
    # アーチの屋根のふち（前へ 2 m 出る・白）
    for q in range(seg):
        xa, xb = HALL_X - 2 * HALL_X * q / seg, HALL_X - 2 * HALL_X * (q + 1) / seg
        za, zb = arch_z(xa), arch_z(xb)
        m.hexa([(xa, HALL_Y0 - 2.0, za), (xb, HALL_Y0 - 2.0, zb), (xb, HALL_Y0 + 0.3, zb), (xa, HALL_Y0 + 0.3, za),
                (xa, HALL_Y0 - 2.0, za + 0.6), (xb, HALL_Y0 - 2.0, zb + 0.6), (xb, HALL_Y0 + 0.3, zb + 0.6), (xa, HALL_Y0 + 0.3, za + 0.6)], "white")
    # ---- 屋上: 展望デッキのさく（ガラス）と、階段の小屋・機械 ----
    rail_y0 = HALL_Y1 + 0.5
    m.box(-HX + 1, HX - 1, D - 0.2, D + 0.2, FL[4] + 0.6, FL[4] + 1.9, "mirror", "white", tile=30.0)
    for s in (-1, 1):
        m.box(min(s * (HX - 1), s * (HX - 1.4)), max(s * (HX - 1), s * (HX - 1.4)), rail_y0, D, FL[4] + 0.6, FL[4] + 1.9, "mirror", "white")
    m.box(-HX + 1, -HALL_X - 1, rail_y0 - 0.2, rail_y0 + 0.2, FL[4] + 0.6, FL[4] + 1.9, "mirror", "white", tile=30.0)
    m.box(HALL_X + 1, HX - 1, rail_y0 - 0.2, rail_y0 + 0.2, FL[4] + 0.6, FL[4] + 1.9, "mirror", "white", tile=30.0)
    for x in (-50.0, 46.0):  # 階段とエレベーターの小屋
        m.box(x - 4.0, x + 4.0, 20.0, 28.0, FL[4] + 0.6, FL[4] + 4.0, "white", "roof")
    for x0, x1 in ((-HX + 6, -HALL_X - 4), (HALL_X + 4, HX - 6)):  # 天窓の帯（2 本ずつ）
        for y in (8.0, 32.0):
            m.box(x0, x1, y - 1.6, y + 1.6, FL[4] + 0.6, FL[4] + 1.2, "deck", "deck", tile=14.0)
    for x, y in ((-36.0, 20.0), (34.0, 16.0), (62.0, 22.0)):  # 機械（空調）
        m.box(x - 3.0, x + 3.0, y - 2.5, y + 2.5, FL[4] + 0.6, FL[4] + 2.4, "steel", "louver")
    # ---- 正面: 出発の車の道（高架）・坂・さく・柱 ----
    m.box(-ROAD_X, ROAD_X, ROAD_Y0, ROAD_Y1, ROAD_Z - ROAD_T, ROAD_Z, "white", "stone", tile=20.0)
    for s in (-1, 1):
        x0, x1 = s * ROAD_X, s * RAMP_X
        p = [(x0, ROAD_Y0, ROAD_Z - ROAD_T), (x1, ROAD_Y0, 0.0), (x1, ROAD_Y1, 0.0), (x0, ROAD_Y1, ROAD_Z - ROAD_T),
             (x0, ROAD_Y0, ROAD_Z), (x1, ROAD_Y0, 0.3), (x1, ROAD_Y1, 0.3), (x0, ROAD_Y1, ROAD_Z)]
        m.hexa(p, "white", "stone")
    m.box(-ROAD_X, ROAD_X, ROAD_Y0, ROAD_Y0 + 0.35, ROAD_Z, ROAD_Z + 1.1, "white", tile=31.0)  # 前のさく
    for k in range(6):  # 高架の柱（地面から）
        x = -50.0 + 20.0 * k
        m.box(x - 0.8, x + 0.8, -6.1, -4.5, 0.0, ROAD_Z - ROAD_T, "stone")
    # ---- 日よけの大きな屋根（ひさし）と、それを受ける柱 ----
    zi, zo = CAN_Z_IN, CAN_Z_OUT
    m.hexa([(-CAN_X, CAN_Y0, zo - CAN_T), (CAN_X, CAN_Y0, zo - CAN_T), (CAN_X, CAN_Y1, zi - CAN_T), (-CAN_X, CAN_Y1, zi - CAN_T),
            (-CAN_X, CAN_Y0, zo), (CAN_X, CAN_Y0, zo), (CAN_X, CAN_Y1, zi), (-CAN_X, CAN_Y1, zi)], "white", "roof")
    m.box(-CAN_X, CAN_X, CAN_Y0 - 0.1, CAN_Y0 + 0.5, zo - 1.1, zo + 0.1, "steel", tile=36.0)  # 前のふちの帯
    for k in range(6):
        x = -60.0 + 24.0 * k
        m.bar((x, -8.6, ROAD_Z), (x, -8.6, zo - CAN_T + 0.05), 0.7, 0.7, "white")
        m.bar((x, -8.6, zo - CAN_T - 2.2), (x - 3.0, -8.6, zo - CAN_T + 0.05), 0.3, 0.3, "white")  # 木の枝のような受け
        m.bar((x, -8.6, zo - CAN_T - 2.2), (x + 3.0, -8.6, zo - CAN_T + 0.05), 0.3, 0.3, "white")
    # ---- 空の側: コンコース ----
    m.box(-CON_X, CON_X, CON_Y0, CON_Y1, 0.0, 5.5, "deck", "roof", tile=14.0)
    m.box(-CON_X, CON_X, CON_Y0, CON_Y1, 5.5, CON_H, "hall", "roof", tile=18.0)
    m.box(-CON_X - 0.6, CON_X + 0.6, CON_Y0 - 0.6, CON_Y1 + 0.8, CON_H, CON_H + 0.8, "white", "roof", tile=40.0)
    # ---- 搭乗橋 4 本 ----
    for x in BRIDGES:
        m.box(x - 1.6, x + 1.6, CON_Y1, 66.0, BR_Z0, BR_Z1, "hall", "roof")  # つなぎの通路（ガラス）
        m.cyl(x, 68.2, 2.5, 2.5, BR_Z0 - 0.4, BR_Z1 + 0.4, "steel", "roof")  # 回る台
        m.cyl(x, 68.2, 0.8, 0.8, 0.0, BR_Z0 - 0.4, "steel", seg=8)
        m.box(x - 1.5, x + 1.5, 70.4, 78.6, BR_Z0, BR_Z1 - 0.2, "steel", "roof")  # のびる筒（2 段）
        m.box(x - 1.35, x + 1.35, 78.4, 85.4, BR_Z0 + 0.1, BR_Z1 - 0.4, "steel", "roof")
        m.box(x - 2.2, x + 2.2, 85.2, 88.4, BR_Z0 - 0.2, BR_Z1 + 0.2, "white", "roof")  # 先の部屋
        for s in (-1, 1):
            m.box(x + s * 1.1 - 0.25, x + s * 1.1 + 0.25, 81.8, 82.3, 0.9, BR_Z0 + 0.1, "steel")  # 足
        m.box(x - 2.0, x + 2.0, 81.2, 82.9, 0.0, 0.9, "steel")  # 車輪の台
    return m.done()


def make_night():
    """夜の窓（Night_）。画像なしの板。ガラスの面より少し外に置く（夕方と夜に WorldClockService が光らせる）"""
    m = Mesh("Night_t13_terminal")
    t, g = 0.04, 0.06  # 厚み・ガラスとのすき間
    m.box(-HX + 1, HX - 1, -g - t, -g, FL[1] + 0.9, FL[2] - 0.6, "white")  # 2 階の正面
    m.box(-HX + 1, HX - 1, -g - t, -g, FL[2] + 0.8, FL[3] - 0.6, "white")  # 3 階の正面
    m.box(-HX + 1, HX - 1, 2.0 - g - t, 2.0 - g, 0.8, FL[1] - 0.9, "white")  # 1 階（車寄せ）
    m.box(-HALL_X + 1, HALL_X - 1, HALL_Y0 - g - t, HALL_Y0 - g, FL[4] + 0.9, HALL_WALL - 0.2, "white")  # ホールの正面
    m.box(-CON_X + 1, CON_X - 1, CON_Y1 + g, CON_Y1 + g + t, 6.2, CON_H - 0.6, "white")  # コンコースの空の側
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
                for gg in e.link_faces:
                    if gg.index not in seen:
                        seen.add(gg.index)
                        todo.append(gg)
        inside += vol <= 0
    b.free()
    print("SOLID", ob.name, "shells", shells, "open", opened, "mixed", mixed, "inside-out", inside)
    assert opened == 0 and mixed == 0 and inside == 0, ob.name + " に、開いた形か裏返しの面がある"
    return {"shells": shells, "open_edges": opened, "mixed_edges": mixed, "inside_out_shells": inside}


parts = []
for fn in (make_terminal, make_night):
    ob = fn()
    facts = check_solid(ob)
    ob.data.calc_loop_triangles()
    print("TRI", ob.name, len(ob.data.loop_triangles), "top %.2f m" % max(v.co.z for v in ob.data.vertices))
    parts.append((ob, facts))
if WHAT == "check":
    print("SHAPES OK")
    sys.exit(0)

# ---- 書き出し（1/13 の studs・正面 -Y）。2 つを 1 つの FBX に入れる（build_town13.luau の mesh = で選ぶ） ----
report = {}
mat = bpy.data.materials.new("pbr_tower")  # 上げてある tower の画像を Studio ではる（FBX に画像の場所を書かない）
for ob, facts in parts:
    me = ob.data
    me.materials.append(mat)
    me.transform(Matrix.Scale(K, 4))
    me.update()
    me.calc_loop_triangles()
    lo = [round(min(v.co[k] for v in me.vertices), 3) for k in range(3)]
    hi = [round(max(v.co[k] for v in me.vertices), 3) for k in range(3)]
    uvs = [tuple(q.uv) for q in me.uv_layers["UVMap"].data]
    report[ob.name] = {"set": None if ob.name.startswith("Night_") else "tower", "plain": ob.name.startswith("Night_"),
                       "triangles": len(me.loop_triangles), "min_studs": lo, "max_studs": hi,
                       "bounds_studs": [round(hi[k] - lo[k], 3) for k in range(3)], "top_m": round(hi[2] / K, 2),
                       "uv_in_0_1": all(0 <= a <= 1 and 0 <= c <= 1 for a, c in uvs), **facts}
main = report["t13_terminal"]
assert main["min_studs"][0] >= -LIMIT_X and main["max_studs"][0] <= LIMIT_X, "はばが区画をこえる"
assert main["min_studs"][1] >= LIMIT_Y0 and main["max_studs"][1] <= LIMIT_Y1, "前かおくが区画をこえる"
for o in scene.objects:
    o.select_set(o in [p[0] for p in parts])
bpy.context.view_layer.objects.active = parts[0][0]
bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, "t13_terminal.fbx"), use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                         global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                         use_tspace=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")

# 書き出した FBX を読み直して、2 つのメッシュの外わくが同じかを確かめる
before = set(scene.objects)
bpy.ops.import_scene.fbx(filepath=os.path.join(OUT, "t13_terminal.fbx"))
for o in set(scene.objects) - before:
    name = o.name.split(".")[0]
    dims = [round(v * 100, 3) for v in o.dimensions]  # FBX は 0.01 倍で入る
    want = report[name]["bounds_studs"]
    assert all(abs(a - b) < 0.01 for a, b in zip(dims, want)), (name, dims, want)
    report[name]["fbx_reimport_bounds_ok"] = True
    bpy.data.objects.remove(o)
print("FBX REIMPORT OK")


# ---- 当たりの案（studs・LandmarkColliders.json と同じ形: x = 右・y = 上・z = 正面からおく） ----
def r(v):
    return round(v * K, 4)


def bx(x0, x1, z0, z1, y0, y1):
    """x0〜x1（m）・おく z0〜z1（m）・高さ y0〜y1（m）"""
    return {"k": "box", "x": [r(x0), r(x1)], "y": [r(y0), r(y1)], "z": [r(z0), r(z1)], "yaw": 0}


def ramp(a, b, w, t):
    """上の面が a → b（x, 高さ, おく）を結ぶ板"""
    return {"k": "ramp", "a": [r(v) for v in a], "b": [r(v) for v in b], "w": r(w), "t": r(t)}


colliders = [
    bx(-HX, HX, 0.0, D, 0.0, FL[4] + 0.6),  # 本体（屋上に立てる）
    # ホール: 両はしからてっぺんへの坂 2 つ（アーチの弦。どこでもアーチより下なので、見えない床はできない）
    ramp((-HALL_X, HALL_WALL, (HALL_Y0 + HALL_Y1) / 2), (0.0, HALL_TOP, (HALL_Y0 + HALL_Y1) / 2), HALL_Y1 - HALL_Y0, HALL_WALL - FL[4] - 0.6),
    ramp((HALL_X, HALL_WALL, (HALL_Y0 + HALL_Y1) / 2), (0.0, HALL_TOP, (HALL_Y0 + HALL_Y1) / 2), HALL_Y1 - HALL_Y0, HALL_WALL - FL[4] - 0.6),
    bx(-CON_X, CON_X, CON_Y0, CON_Y1, 0.0, CON_H + 0.8),  # コンコース
    bx(-ROAD_X, ROAD_X, ROAD_Y0, ROAD_Y1, ROAD_Z - ROAD_T, ROAD_Z),  # 出発の車の道（のぼれる）
    ramp((-RAMP_X, 0.3, (ROAD_Y0 + ROAD_Y1) / 2), (-ROAD_X, ROAD_Z, (ROAD_Y0 + ROAD_Y1) / 2), ROAD_Y1 - ROAD_Y0, 1.0),
    ramp((RAMP_X, 0.3, (ROAD_Y0 + ROAD_Y1) / 2), (ROAD_X, ROAD_Z, (ROAD_Y0 + ROAD_Y1) / 2), ROAD_Y1 - ROAD_Y0, 1.0),
    ramp((0.0, CAN_Z_IN, CAN_Y1), (0.0, CAN_Z_OUT, CAN_Y0), 2 * CAN_X, CAN_T),  # 日よけの屋根（3 段ジャンプでのれる）
]
main["colliders"] = colliders
main["colliders_note"] = "LandmarkColliders.json と同じ形（x・y = 上・z = おく）。搭乗橋・屋上のさく・柱は当たりなし（通りぬける）"
main["pivot"] = "本体の正面のまん中の下（前の terminal_b と同じ）。置く場所は今の x -113・z 124.2・turn 0 のままで、区画に入る"
main["published_facts"] = {"domestic": "地下2階〜地上5階・約12万8000 m²（Impress Watch トラベル 2025-03-05）",
                           "international": "地上4階・S造・建築面積 20,254 m²・延床面積 56,860 m²（福岡市 CASBEE 2022-04）・西向きのアクセスホールは屋根を前へ出して日よけ"}
json.dump(report, open(os.path.join(OUT, "town13_airport_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("PART", json.dumps({k: {q: v[q] for q in ("triangles", "min_studs", "max_studs", "top_m")} for k, v in report.items()}, ensure_ascii=False))
if WHAT != "all":
    sys.exit(0)


# ======================= 見本の絵（書き出した後。tower の画像の控えをはる） =======================
def flat(name, rgb, rough=0.85, emit=0.0):
    mt = bpy.data.materials.new(name)
    mt.use_nodes = True
    b = next(n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in rgb) + (1.0,)
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = tuple((v / 255) ** 2.2 for v in rgb) + (1.0,)
        b.inputs["Emission Strength"].default_value = emit
    return mt


def block(x0, x1, y0, y1, z0, z1, mt):
    q = bpy.data.meshes.new("show")
    v = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    q.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    q.materials.append(mt)
    o = bpy.data.objects.new("show", q)
    scene.collection.objects.link(o)
    return o


TEX = os.path.join(HERE, "..", "textures", "real_block", "stage_j")
tw = bpy.data.materials.new("pbr_tower_show")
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
glow = flat("night", (255, 214, 150), 0.5, 3.0)
terminal, night = parts[0][0], parts[1][0]
terminal.data.materials[0] = tw
night.data.materials[0] = glow
# 前の版（real_block の terminal_b.fbx）を、となりに置いてくらべる
OLD_X = -47.0  # studs
old = None
old_fbx = os.path.join(HERE, "..", "meshes", "real_block", "terminal_b.fbx")
if os.path.exists(old_fbx):
    before = set(scene.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.abspath(old_fbx))
    for o in set(scene.objects) - before:
        if o.type == "MESH":
            old = o
            o.data.materials.clear()
            o.data.materials.append(tw)
            o.location, o.scale = (OLD_X, 0, 0), (1, 1, 1)  # FBX は 0.01 倍で入るので、もどす
ground = flat("ground", (150, 152, 148))
asphalt = flat("asphalt", (84, 88, 94))
block(-110, 40, -40, 60, -1, 0, ground)
block(-110, 40, -6.2, -2.95, -0.98, 0.02, asphalt)  # 大通り（前）
block(-110, 40, 33, 58, -0.98, 0.02, asphalt)  # 空港のエプロン（おく）


def kid(x, y, z=0.0):
    """5 studs の子（大きさの目安）"""
    for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, -0.04, 0, 2, (38, 52, 92)), (0.04, 1, 0, 2, (38, 52, 92)),
                                (-2, -1.04, 2, 4, (234, 190, 150)), (1.04, 2, 2, 4, (234, 190, 150)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
        block(x + a, x + b, y - 0.5, y + 0.5, z + c0, z + d0, flat("kid", col))


kid(-8.0, -3.6, 0.0)
kid(6.0, -1.9, ROAD_Z * K)  # 出発の車の道の上
kid(OLD_X + 6.0, -4.0)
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
scene.cycles.samples = int(os.environ.get("AIRPORT_SAMPLES", "48"))
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "AgX"
SHOTS = (  # 名前・カメラ・見る所（studs）・画角・大きさ・夜か・前の版を見せるか
    ("preview_front.png", (-16, -34, 13), (0, 6, 3), 50, (1400, 860), False, False),
    ("preview_air.png", (20, 50, 16), (0, 10, 2), 55, (1400, 860), False, False),
    ("preview_compare.png", (-23.5, -60, 26), (-23.5, 8, 2), 62, (1600, 820), False, True),
    ("preview_phone.png", (-4, -24, 9), (0, 2, 4), 70, (844, 390), False, False),  # スマホの横持ち（844 × 390）で、遊ぶ人に近い高さ
    ("preview_night.png", (-16, -34, 13), (0, 6, 3), 50, (1400, 860), True, False),
)
only = os.environ.get("AIRPORT_SHOTS")
for fn, loc, look, fov, size, is_night, show_old in SHOTS:
    if only and fn not in only.split(","):
        continue
    night.hide_render = not is_night
    if old:
        old.hide_render = not show_old
    sun.energy = 0.15 if is_night else 3.8
    bg.inputs[1].default_value = 0.08 if is_night else 1.0
    scene.render.resolution_x, scene.render.resolution_y = size
    cam.angle = math.radians(fov)
    co.location = loc
    co.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, fn)
    bpy.ops.render.render(write_still=True, scene=scene.name)
    print("saved", fn)
