"""TOWN-032: 1/13 の新しい街の「博多駅・キャナルシティ・中洲の屋台・柳橋の市場」を実物らしく磨く（2026-12-02）。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    クラウドでは pip の bpy 5.3.0 で:
    python3 -c "import bpy, runpy, sys; sys.argv = ['x', '--', '<出力>', 'preview']; runpy.run_path('assets/blender/town13_river_kit.py', run_name='__main__')"
出力: canal_b.fbx（運河のまちの 2 回目・名前と基準点と向きと外わくは前のまま）・Night_canal_b.fbx・Night_station_b.fbx・
      t13y_market.fbx（柳橋の市場・新しい）・t13n_walk.fbx（中洲の川ぞいの道・新しい）・town13_river_kit.json・preview の絵（preview を付けたとき）

画像は新しく作らない:
- canal_b・t13y_market・t13n_walk = 上げてある「hakata」の組（assets/textures/real_block/stage_j/hakata_*.png）。置き場所は town13_hakata_kit.py の
  CELLS / SUB（そのファイルが real_hakata_kit.py の文字とくらべて確かめている）
- Night_* = 画像なし（夜だけ光る板。Studio で白く光らせる。Town13.luau の putNight と同じ考え）
- 博多駅の形（station_b.fbx）と station の画像の組は変えない（車・天神の大きなビル・2 つならんだ塔も同じ画像を使うので、上げ直しになる）

数字のもと（2026-12-02 に読んだ。文章だけ・写真は使わない）:
- 運河のまち: 中央に約 180 m の運河・噴水のショー・ホテル 2 つ・劇場・映画館（福岡市の観光サイト）。敷地 約 34,500 m2・地上 13 階・
  運河をまねた池がまん中（福岡市の再開発のページ）。前の版（real_hakata_kit.py）と同じ数を使い、形の大きさは変えない
- 柳橋の市場: 那珂川にかかる柳橋のたもと・はば 1 m ほどの細い通りに、魚の店がならぶ・ほかに肉・乾物・八百屋・漬物・お菓子・食堂（福岡市の観光サイト・旅の雑誌）
- 中洲の屋台: 那珂川ぞいと清流公園に屋台がならぶ（ウォーカープラス 2017 年）
自分で決めた数（設計値）:
- 運河のまち: 段ごとのテラスの白い手すり（高さ 1.1 m）・円い舞台をかこむ 3 段の客席（半円）・屋上の明かりとりのガラス・夜の 1 階の店の灯り
- 柳橋の市場: 長さ 22 studs（約 80 m）・はば 8.5 studs・通りのはば 4 studs（実物は 1 m ほど。ゲームで歩けるように広げた）・
  店は両側に 8 けんずつ・低いアーケードの屋根（下は 5.6 studs。走る体が通れる）・両はしの門（字は付けない）
- 中洲の川ぞいの道: 石だたみの道・古い形の街灯 6 本（夜に光る）・川を向いたベンチ 4 つ
名前・ロゴ・字・写真・外の素材なし（もようは上げてある画像の計算のもよう）。キャナルシティは設計した人がいる建物なので、
前の版と同じく「曲がった段の建物・運河・円い舞台」という一般の特ちょうまでにした。一般に公開する前に見直す
"""
import importlib.util
import json
import math
import os
import sys

import bpy  # noqa: I001（pip の bpy は、bmesh より先に読む）
import bmesh
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location("town13_hakata_kit", os.path.join(HERE, "town13_hakata_kit.py"))
H = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(H)  # __main__ ではないので、博多の部品は書き出さない
QUAD = H.QUAD
K = (1 / 13) / 0.28  # m → 1/13 の studs（real_hakata_kit.py と同じ）


class Mesh(H.Mesh):
    """town13_hakata_kit.py の Mesh に、横にのばした形（loft）を足す"""

    def loft(self, rings, cells, caps=("paving", "paving"), tile=None):
        """rings = 下から上への輪（同じ数の点・上から見て左まわり）。tile = 横に 1 枚の絵をはる長さ（m）"""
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

    def prism(self, pts, z0, z1, side, top="steel", under="paving", tile=None):
        self.loft([[(x, y, z0) for x, y in pts], [(x, y, z1) for x, y in pts]], [side], (under, top), tile)

    def ribbon(self, a, b, z0, z1, side, top, under=None):
        """a・b = 同じ数の点の 2 本の線（上から見て）。a → b の間を z0〜z1 の閉じた帯にする（曲がった手すり・客席の段）。
        ふたは向かい合う点を 4 角でつなぐ（へこんだ形を 1 枚にしない）"""
        self.cache = {}
        n = len(a)
        A0, A1 = [(x, y, z0) for x, y in a], [(x, y, z1) for x, y in a]
        B0, B1 = [(x, y, z0) for x, y in b], [(x, y, z1) for x, y in b]
        for i in range(n - 1):
            self.poly([A0[i], A0[i + 1], A1[i + 1], A1[i]], side, QUAD)
            self.poly([B0[i + 1], B0[i], B1[i], B1[i + 1]], side, QUAD)
            self.poly([A1[i], A1[i + 1], B1[i + 1], B1[i]], top, QUAD)
            self.poly([A0[i + 1], A0[i], B0[i], B0[i + 1]], under or top, QUAD)
        self.poly([B0[0], A0[0], A1[0], B1[0]], side, QUAD)
        self.poly([A0[-1], B0[-1], B1[-1], A1[-1]], side, QUAD)


# ======================= 運河のまち canal_b（2 回目・m で作って、最後に studs へ） =======================
CANAL_LEN, CANAL_W, SITE_W, SITE_D = 180.0, 12.0, 100.0, 216.0
HOTEL_X, HOTEL_Y0, HOTEL_DIP = 52.0, 196.0, 8.0
LAYER = 5.5
CANAL_Y0 = 10.0
TIERS = {-1: 5, 1: 4}  # 段の数（前の版と同じ・当たりの高さ 7.555 / 6.044 studs に合う）
COLORS = {-1: ["shop", "band_red", "band_ochre", "band_purple", "band_red"], 1: ["shop", "band_teal", "band_purple", "band_ochre", "band_teal"]}
SUN_T = 0.48  # 円い舞台の場所（運河の長さの割合）


def inner_x(y, side, k):
    """運河ぞいの、曲がった面の x（前の版と同じ式）"""
    t = min(1.0, max(0.0, (y - CANAL_Y0) / CANAL_LEN))
    bulge = 9.0 * math.sin(math.pi * t) * (1 if side < 0 else 0.7) + 3.0 * math.sin(3 * math.pi * t + (0 if side < 0 else 1.2))
    return side * (CANAL_W / 2 + 3.0 + bulge + 2.2 * k)


def hotel_front(x):
    return HOTEL_Y0 + HOTEL_DIP * (1 - (x / HOTEL_X) ** 2)


def make_canal():
    m = Mesh("canal_b")
    # 運河の水とふち（前の版と同じ）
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
        H.Mesh.box(m, min(x - 0.35, x + 0.35), max(x - 0.35, x + 0.35), CANAL_Y0, CANAL_Y0 + CANAL_LEN, 0.0, 0.9, "white", "white")
    # 左右の曲がった段の建物。段の上はテラス（石だたみ）、いちばん上は屋上（灰色）。
    # 2 回目: 段ごとのふちに白い手すり（実物の、運河を見おろすバルコニーの手すりの形）
    ys = [CANAL_Y0 - 6.0 + (CANAL_LEN + 12.0) * q / 16 for q in range(17)]
    yr = ys[::2]  # 手すりは 2 つおきの点（三角形をへらす）
    for s in (-1, 1):
        outer = s * SITE_W / 2
        n = TIERS[s]
        for k in range(n):
            z0, z1 = k * LAYER, (k + 1) * LAYER
            inner = [(inner_x(y, s, k), y) for y in ys]
            pts = inner + [(outer, ys[-1]), (outer, ys[0])]
            if s > 0:
                pts = list(reversed(pts))
            m.prism(pts, z0 if k == 0 else z0 - 0.02 * k, z1, COLORS[s][k], "steel" if k == n - 1 else "paving", "paving", tile=12.0)
            # 段のふちの手すり（はば 0.3 m・高さ 1.1 m。テラスの外のふちに沿う）
            a = [(inner_x(y, s, k) + s * 0.05, y) for y in yr]
            b = [(x + s * 0.3, y) for x, y in a]
            m.ribbon(a, b, z1, z1 + 1.1, "white", "white")
        # 屋上: 明かりとりのガラスの屋根（長い 1 本）と、機械の箱 2 つ
        x = s * (SITE_W / 2 - 16.0)
        H.Mesh.box(m, x - 3.0, x + 3.0, 40.0, 150.0, n * LAYER, n * LAYER + 1.4, "glass", "glass")
        for y in (24.0, 172.0):
            H.Mesh.box(m, x - 5, x + 5, y - 4, y + 4, n * LAYER, n * LAYER + 2.2, "metal", "white")
    # 奥のホテル（前の版と同じ）
    front = [(x, hotel_front(x)) for x in (-HOTEL_X + 2 * HOTEL_X * q / 14 for q in range(15))]
    assert all(y < SITE_D - 8.0 for _, y in front)
    hotel = front + [(HOTEL_X, SITE_D), (-HOTEL_X, SITE_D)]
    rings, cells = [], []
    for z, cell in ((0.0, "shop"), (5.5, "band_ochre"), (16.5, "band_ochre"), (27.5, "band_ochre"), (38.5, "band_ochre"), (48.0, None)):
        rings.append([(x, y, z) for x, y in hotel])
        if cell:
            cells.append(cell)
    m.loft(rings, cells, ("paving", "metal"), tile=12.0)
    H.Mesh.box(m, -20, 20, HOTEL_Y0 + HOTEL_DIP + 1.0, SITE_D - 1.0, 48.0, 51.0, "white", "metal")
    # まん中の円い舞台（運河の中）と、2 回目: 西の岸の 3 段の客席（半円・舞台を向く）
    sy = CANAL_Y0 + CANAL_LEN * SUN_T
    m.cyl(0, sy, 8.0, 0.0, 0.8, "white", "paving", 20)
    m.cyl(0, sy, 6.5, 0.8, 1.4, "white", "paving", 20)
    for r0, r1, h in ((8.8, 10.0, 0.45), (10.0, 11.2, 0.9), (11.2, 12.4, 1.35)):
        angs = [math.radians(145 + 70 * q / 6) for q in range(7)]  # 西がわ（運河の水とふちの外・建物の手前）
        a = [(r0 * math.cos(t), sy + r0 * math.sin(t)) for t in angs]
        b = [(r1 * math.cos(t), sy + r1 * math.sin(t)) for t in angs]
        m.ribbon(a, b, 0.0, h, "white", "paving")
    # 2 本の橋（前の版と同じ）
    for t, z in ((0.25, 5.5), (0.72, 11.0)):
        y = CANAL_Y0 + CANAL_LEN * t
        xa, xb = inner_x(y, -1, 0), inner_x(y, 1, 0)
        H.Mesh.box(m, xa - 0.5, xb + 0.5, y - 2.0, y + 2.0, z - 0.6, z, "white", "paving")
        m.bar((xa, y - 1.9, z + 0.6), (xb, y - 1.9, z + 0.6), 0.2, 1.2, "steel")
        m.bar((xa, y + 1.9, z + 0.6), (xb, y + 1.9, z + 0.6), 0.2, 1.2, "steel")
    # 噴水の水の柱（前の版より少し高く・7 本）
    for k in range(7):
        y = CANAL_Y0 + 24.0 + 8.0 * k
        if abs(y - sy) < 9.0:
            continue
        m.cyl(0, y, 0.35, 0.25, 3.5 + 2.0 * (k % 2), "white", None, 6, r1=0.1)
    # 正面の入口の門（前の版と同じ）
    for x in (-14.0, 14.0):
        H.Mesh.box(m, x - 1.2, x + 1.2, -1.0, 1.4, 0.0, 9.0, "band_red", "metal")
    H.Mesh.box(m, -15.5, 15.5, -1.4, 1.8, 9.0, 10.4, "white", "metal")
    return m.done()


# ======================= 夜の灯り（画像なしの、外向きの開いた板） =======================
def night_from(src, name, keep, offset, min_area=0.0):
    """src の面のうち、keep(面の UV のまん中 u, v・法線) が真の面を、外へ offset だけ出した板にする（夜だけ光る）"""
    me = src.data
    uv = me.uv_layers[0].data
    b = bmesh.new()
    cache = {}
    for p in me.polygons:
        u = sum(uv[i].uv[0] for i in p.loop_indices) / p.loop_total
        v = sum(uv[i].uv[1] for i in p.loop_indices) / p.loop_total
        if p.area < min_area or not keep(u * 1024, v * 1024, p.normal):
            continue
        vs = []
        for vi in p.vertices:
            co = tuple(round(c, 5) for c in (me.vertices[vi].co + p.normal * offset))
            key = (co, tuple(round(c, 3) for c in p.normal))
            if key not in cache:
                cache[key] = b.verts.new(co)
            vs.append(cache[key])
        try:
            b.faces.new(vs)
        except ValueError:
            pass
    bmesh.ops.triangulate(b, faces=[f for f in b.faces if len(f.verts) > 4])
    out = bpy.data.meshes.new(name)
    b.to_mesh(out)
    b.free()
    out.uv_layers.new(name="UVMap")
    ob = bpy.data.objects.new(name, out)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def in_cell(cells, names, u, v, pad=2):
    return any(cells[n][0] - pad <= u <= cells[n][0] + cells[n][2] + pad and cells[n][1] - pad <= v <= cells[n][1] + cells[n][3] + pad for n in names)


# 博多駅の station の組の置き場所（real_station_kit.py と同じ。下で、ファイルの文字とくらべて確かめる）
STATION_CELLS = {"glass": (700, 32, 290, 250), "shop": (32, 346, 270, 250), "bay": (366, 346, 270, 150), "clock": (700, 346, 250, 250)}
_st = open(os.path.join(HERE, "real_station_kit.py"), encoding="utf-8").read()
assert all(('"%s": %s' % (k, v)) in _st for k, v in STATION_CELLS.items()), "real_station_kit.py の置き場所が変わった"


def make_station_night():
    """博多駅の夜: まん中の大きなガラス・1〜2 階の店のガラス・南のはしの出窓のガラス・大時計の面だけを光らせる（形は station_b.fbx のまま）"""
    path = os.path.join(HERE, "..", "meshes", "real_block", "station_b.fbx")
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.abspath(path), axis_forward="-Y", axis_up="Z")
    src = next(o for o in bpy.data.objects if o not in before and o.type == "MESH")
    names = ("glass", "shop", "bay", "clock")
    ob = night_from(src, "Night_station_b", lambda u, v, nrm: abs(nrm.z) < 0.3 and in_cell(STATION_CELLS, names, u, v), 0.03)
    bpy.data.objects.remove(src)
    return ob


def make_canal_night(canal_m):
    """運河のまちの夜: 1 階の店のガラス（運河の側・外の道の側・ホテルの下）を光らせる。canal_m = m のままの canal_b"""
    return night_from(canal_m, "Night_canal_b", lambda u, v, nrm: abs(nrm.z) < 0.3 and in_cell(H.CELLS, ("shop",), u, v), 0.12)


# ======================= 柳橋の市場 t13y_market（studs で作る・新しい） =======================
# 置く所（街の座標）: まん中 x -20・z 59.25・turn 0（外わく x -31〜-9・z 55〜63.5）。長い向き = 街の x。両はしに門（同じ形）
MK_L, MK_W, MK_ALLEY = 22.0, 8.5, 4.0
MK_SHOP_H, MK_EAVE, MK_RIDGE = 3.6, 5.6, 6.1
MK_POSTS = [-11.0 + 22.0 * k / 4 for k in range(5)]
SHOP_LOOKS = [("red_win", "red", "water"), ("ochre_win", "teal_plain", "gold"), ("teal_win", "red", "white"), ("purple_win", "ochre_plain", "red_plain")]


def make_market():
    m = Mesh("t13y_market")
    hx, hy, ha = MK_L / 2, MK_W / 2, MK_ALLEY / 2
    # 通りの床（石だたみ・少しだけ高い）
    H.Mesh.box(m, -hx, hx, -ha, ha, 0.0, 0.04, "paving", "paving")
    nshop = 8
    sw = MK_L / nshop
    for s in (-1, 1):
        y_in, y_out = s * ha, s * (hy - 0.15)
        # 店の列（1 つの閉じた形）: 通りの面だけ、店ごとに 1 階 = 店先・2 階 = 色の窓に分ける
        m.cache = {}
        lo, hi = sorted((y_in, y_out))
        xs = [-hx + sw * k for k in range(nshop + 1)]
        P = lambda x, y, z: (x, y, z)
        # 通りの面（店ごとに 2 つ）
        for k in range(nshop):
            win = SHOP_LOOKS[(k + (1 if s > 0 else 0)) % 4][0]
            a, b = xs[k], xs[k + 1]
            q1 = [P(a, y_in, 0.0), P(b, y_in, 0.0), P(b, y_in, 2.5), P(a, y_in, 2.5)]
            q2 = [P(a, y_in, 2.5), P(b, y_in, 2.5), P(b, y_in, MK_SHOP_H), P(a, y_in, MK_SHOP_H)]
            if s < 0:
                q1, q2 = [q1[1], q1[0], q1[3], q1[2]], [q2[1], q2[0], q2[3], q2[2]]
            m.poly(q1, "shop", QUAD)
            m.poly(q2, win, QUAD)
        # 残りの面（外・両はし・屋根・底）。点は通りの面と共有して閉じる
        out_pts = [P(x, y_out, z) for x in xs for z in (0.0, 2.5, MK_SHOP_H)]
        for k in range(nshop):
            a, b = xs[k], xs[k + 1]
            for z0, z1, cell in ((0.0, 2.5, "white"), (2.5, MK_SHOP_H, "metal")):
                q = [P(b, y_out, z0), P(a, y_out, z0), P(a, y_out, z1), P(b, y_out, z1)]
                if s < 0:
                    q = [q[1], q[0], q[3], q[2]]
                m.poly(q, cell, QUAD)
            # 屋根（店ごと）と底
            top = [P(a, y_in, MK_SHOP_H), P(b, y_in, MK_SHOP_H), P(b, y_out, MK_SHOP_H), P(a, y_out, MK_SHOP_H)]
            bot = [P(a, y_out, 0.0), P(b, y_out, 0.0), P(b, y_in, 0.0), P(a, y_in, 0.0)]
            if s < 0:
                top, bot = [top[1], top[0], top[3], top[2]], [bot[1], bot[0], bot[3], bot[2]]
            m.poly(top, "tile", QUAD)
            m.poly(bot, "paving", QUAD)
        for x, sg in ((-hx, -1), (hx, 1)):
            for z0, z1 in ((0.0, 2.5), (2.5, MK_SHOP_H)):
                q = [P(x, y_in, z0), P(x, y_out, z0), P(x, y_out, z1), P(x, y_in, z1)]
                if (sg > 0) != (s > 0):
                    q = [q[1], q[0], q[3], q[2]]
                m.poly(q, "white", QUAD)
        del out_pts
        # 店ごとの、ひさし・魚や野菜の台・上の看板の板（字なし）
        for k in range(nshop):
            _, awn, goods = SHOP_LOOKS[(k + (1 if s > 0 else 0)) % 4]
            a, b = xs[k] + 0.12, xs[k + 1] - 0.12
            f = y_in
            p = [(a, f, 2.75), (b, f, 2.75), (b, f - s * 0.75, 2.45), (a, f - s * 0.75, 2.45)]
            m.hexa(p + [(x, y, z + 0.08) for x, y, z in p], awn)
            # 台（白い発泡の箱の列 = 台の上の面の色で見せる）: 通りへ 0.55 出る・高さ 0.85
            y0, y1 = sorted((f, f - s * 0.55))
            H.Mesh.box(m, a + 0.1, b - 0.1, y0, y1, 0.0, 0.85, "steel", goods)
            # 上の看板の板（2 階の窓の前・字なし）
            y0, y1 = sorted((f, f - s * 0.06))
            H.Mesh.box(m, a + 0.25, b - 0.25, y0, y1, 2.85, 3.3, "white")
    # 低いアーケードの屋根（ゆるい山形・まん中の帯はすけた明かりとり）と柱
    prof = [(hy, MK_EAVE), (ha, MK_EAVE + 0.3), (0.0, MK_RIDGE), (-ha, MK_EAVE + 0.3), (-hy, MK_EAVE)]
    loop = prof + [(y, z - 0.12) for y, z in reversed(prof)]
    area = sum(loop[i][0] * loop[(i + 1) % len(loop)][1] - loop[(i + 1) % len(loop)][0] * loop[i][1] for i in range(len(loop)))
    m.extrude_x(loop if area > 0 else list(reversed(loop)), -hx - 0.2, hx + 0.2, "metal", "steel")
    H.Mesh.box(m, -hx + 0.6, hx - 0.6, -0.7, 0.7, MK_RIDGE - 0.02, MK_RIDGE + 0.12, "glass", "glass")
    for x in MK_POSTS:
        for s in (-1, 1):
            y = s * (ha + 0.08)
            H.Mesh.box(m, x - 0.1, x + 0.1, y - 0.08, y + 0.08, MK_SHOP_H, MK_EAVE + 0.3, "steel")
    # 両はしの門: 太い梁（看板のわく・字なし）と、下がる赤ちょうちん 2 つ（下 4.2。走る体の頭より上）
    for gx in (-hx - 0.05, hx + 0.05):
        H.Mesh.box(m, gx - 0.25, gx + 0.25, -ha - 0.2, ha + 0.2, 4.95, 5.6, "red_plain", "steel")
        for y in (-ha + 0.35, ha - 0.35):
            m.lathe(gx, y, [(0.0, 4.2), (0.24, 4.35), (0.24, 4.7), (0.0, 4.85)], "red_plain", None, 6)
            H.Mesh.box(m, gx - 0.03, gx + 0.03, y - 0.03, y + 0.03, 4.85, 4.95, "steel")
    ob = m.done()
    # 夜の灯り（画像なし・閉じた形）: 屋根の下の明かりの帯 2 本と、門のちょうちんの中の光（ちょうちんより少し大きい）
    g = Mesh("Night_t13y_market")
    for y0, y1 in ((-0.35, -0.25), (0.25, 0.35)):
        H.Mesh.box(g, -hx + 0.4, hx - 0.4, y0, y1, MK_EAVE + 0.1, MK_EAVE + 0.16, "white")
    for gx in (-hx - 0.05, hx + 0.05):
        for y in (-ha + 0.35, ha - 0.35):
            g.lathe(gx, y, [(0.0, 4.18), (0.26, 4.34), (0.26, 4.71), (0.0, 4.87)], "white", None, 6)
    return [ob, g.done()]


class NightMesh:
    """夜だけ光る、外向きの開いた板（画像なし）"""

    def __init__(self, name):
        self.name, self.bm = name, bmesh.new()

    def face(self, pts):
        self.bm.faces.new([self.bm.verts.new(p) for p in pts])

    def plate_down(self, x0, x1, y0, y1, z):  # 下を向く板
        self.face([(x0, y0, z), (x0, y1, z), (x1, y1, z), (x1, y0, z)])

    def plate_x(self, x, y0, y1, z0, z1, sg):  # ±x を向く板
        q = [(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)]
        self.face(q if sg > 0 else list(reversed(q)))

    def plate_y(self, y, x0, x1, z0, z1, sg):  # ±y を向く板
        q = [(x1, y, z0), (x0, y, z0), (x0, y, z1), (x1, y, z1)]
        self.face(q if sg > 0 else list(reversed(q)))

    def done(self):
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        me.uv_layers.new(name="UVMap")
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


# ======================= 中洲の川ぞいの道 t13n_walk（studs・新しい） =======================
# 置く所（街の座標）: 基準点 x -46.75・z 56・turn 0。部品の中の座標: x = 街の x + 46.75・y = 街の z - 56。
#   turn 0 のとき、FBX の -Y（正面）= Roblox の +Z = 街の -z、FBX の +X = Roblox の +X = 街の +x（Town13Hakata.luau の
#   placeMesh と BUILD.yatai の「前」の式、神社の turn 90 の注意書き「Blender の x = 街の z - 26」と同じ向き）
# 区画 nakasu（x -50〜-43.5・z 4〜108）の中だけ。屋台（x -46.6・z 8〜103.5 の 10 台）・柳（x -44.6）・手すり（x -43.75）・橋（z 22〜30）はよける
WALK_X0, WALK_Z0 = -46.75, 56.0
WALK_LAMPS = [(-49.45, 19.0), (-49.45, 32.0), (-49.45, 62.0), (-49.45, 70.0), (-49.45, 78.0), (-49.45, 107.0)]
WALK_BENCHES = [(-45.2, 62.5), (-45.2, 67.0), (-45.2, 73.5), (-45.2, 77.5)]  # 柳（z 59・81）と屋台のない長いあき


def wl(x, z):
    return (x - WALK_X0, z - WALK_Z0)


def make_walk():
    m = Mesh("t13n_walk")
    # 石だたみの道（橋の所はあける・厚さ 0.035。道の板 0.04〜0.06 より低い）
    for z0, z1 in ((4.0, 21.6), (30.4, 108.0)):
        n = max(1, round((z1 - z0) / 6.5))
        for k in range(n):
            a, b = z0 + (z1 - z0) * k / n, z0 + (z1 - z0) * (k + 1) / n
            (xa, ya), (xb, yb) = wl(-43.9, a), wl(-50.0, b)
            H.Mesh.box(m, min(xa, xb), max(xa, xb), ya, yb, 0.0, 0.035, "paving", "paving")
    # 古い形の街灯（黒い柱・台・ガラスのあかり・上のかさ）
    for x, z in WALK_LAMPS:
        lx, ly = wl(x, z)
        H.Mesh.box(m, lx - 0.22, lx + 0.22, ly - 0.22, ly + 0.22, 0.0, 0.5, "steel")
        m.cyl(lx, ly, 0.09, 0.5, 4.9, "steel", None, 6)
        H.Mesh.box(m, lx - 0.26, lx + 0.26, ly - 0.26, ly + 0.26, 4.9, 5.55, "glass", "steel")
        m.lathe(lx, ly, [(0.0, 5.5), (0.42, 5.55), (0.0, 5.95)], "steel", None, 6)
    # 川を向いたベンチ（木の座面と石の脚）
    for x, z in WALK_BENCHES:
        bx, by = wl(x, z)
        H.Mesh.box(m, bx - 0.35, bx + 0.35, by - 1.0, by + 1.0, 0.45, 0.6, "ochre_plain")
        for dy in (-0.75, 0.75):
            H.Mesh.box(m, bx - 0.3, bx + 0.3, by + dy - 0.12, by + dy + 0.12, 0.0, 0.45, "paving")
    ob = m.done()
    g = NightMesh("Night_t13n_walk")
    for x, z in WALK_LAMPS:  # あかりの 4 面
        lx, ly = wl(x, z)
        for sg in (-1, 1):
            g.plate_x(lx + sg * 0.28, ly - 0.2, ly + 0.2, 5.0, 5.45, sg)
            g.plate_y(ly + sg * 0.28, lx - 0.2, lx + 0.2, 5.0, 5.45, sg)
    return [ob, g.done()]


# ======================= 書き出しと記録 =======================
GROUPS = {"canal_b": ["canal_b"], "Night_canal_b": ["Night_canal_b"], "Night_station_b": ["Night_station_b"],
          "t13y_market": ["t13y_market", "Night_t13y_market"], "t13n_walk": ["t13n_walk", "Night_t13n_walk"]}
SETS = {"canal_b": "hakata", "t13y_market": "hakata", "t13n_walk": "hakata"}  # Night_* は画像なし
LIMITS = {"canal_b": 2600, "Night_canal_b": 260, "Night_station_b": 360, "t13y_market": 1500, "Night_t13y_market": 120, "t13n_walk": 700, "Night_t13n_walk": 60}


def check_solid(ob):
    """閉じた形か（つながった形ごとに、開いた辺 0・向きのちがう辺 0・裏返し 0）。夜の板は数えない"""
    b = bmesh.new()
    b.from_mesh(ob.data)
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
    return {"shells": shells, "open_edges": opened, "mixed_edges": mixed, "inside_out_shells": inside}


def report(parts):
    plain = bpy.data.materials.new("pbr_hakata")
    glow = bpy.data.materials.new("night_plain")
    out = {}
    for ob in parts:
        me = ob.data
        night = ob.name.startswith("Night_")
        me.materials.clear()
        me.materials.append(glow if night else plain)
        me.calc_loop_triangles()
        lo = [round(min(v.co[k] for v in me.vertices), 3) for k in range(3)]
        hi = [round(max(v.co[k] for v in me.vertices), 3) for k in range(3)]
        uvs = [tuple(q.uv) for q in me.uv_layers["UVMap"].data]
        facts = {} if night else check_solid(ob)
        tri = len(me.loop_triangles)
        out[ob.name] = {"set": SETS.get(ob.name, "なし（夜の板・画像なし）"), "triangles": tri, "limit": LIMITS[ob.name],
                        "min_studs": lo, "max_studs": hi, "bounds_studs": [round(hi[k] - lo[k], 3) for k in range(3)],
                        "pivot": "足もとのまん中（0, 0, 0）", "front": "-Y", "uv_in_0_1": all(0 <= a <= 1 and 0 <= b <= 1 for a, b in uvs), **facts}
        print("TRI", ob.name, tri, out[ob.name]["bounds_studs"], facts)
        assert tri <= LIMITS[ob.name], (ob.name, tri)
        if not night:
            assert facts["open_edges"] == 0 and facts["mixed_edges"] == 0 and facts["inside_out_shells"] == 0, ob.name + " が閉じた形でない"
    return out


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = os.path.abspath(args[0] if args else "town13_river_out")
    preview = len(args) > 1 and args[1] == "preview"
    os.makedirs(out, exist_ok=True)
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    canal = make_canal()
    canal_night = make_canal_night(canal)
    for ob in (canal, canal_night):  # m → studs
        ob.data.transform(Matrix.Scale(K, 4))
        ob.data.update()
    parts = [canal, canal_night, make_station_night()] + make_market() + make_walk()
    rep = report(parts)
    # 前の版（今の街にある物）と、ふえた三角形
    old = {"canal_b": 1664}
    rep["_total"] = {"triangles_new": sum(v["triangles"] for k, v in rep.items() if not k.startswith("_")),
                     "triangles_replaced": sum(old.values()),
                     "net_added": sum(v["triangles"] for k, v in rep.items() if not k.startswith("_")) - sum(old.values())}
    print("TOTAL", rep["_total"])
    rep["colliders"] = COLLIDERS
    rep["placement"] = PLACEMENT
    H.export_groups(out, GROUPS)
    json.dump(rep, open(os.path.join(out, "town13_river_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("WROTE", out)
    if preview:
        import town13_river_preview  # noqa: E402（絵だけ。同じフォルダの台本）
        town13_river_preview.run(out, parts)


# 当たり（街の座標・studs。Town13River.luau と同じ数。市場だけ。道・街灯・ベンチは当たりなし）
COLLIDERS = {
    "t13y_market": [
        {"name": "Market_RowN", "x0": -31.0, "x1": -9.0, "y0": 0.0, "y1": 3.6, "z0": 55.0 + 0.15, "z1": 59.25 - 2.0},
        {"name": "Market_RowS", "x0": -31.0, "x1": -9.0, "y0": 0.0, "y1": 3.6, "z0": 59.25 + 2.0, "z1": 63.5 - 0.15},
        {"name": "Market_Roof", "x0": -31.2, "x1": -8.8, "y0": 5.6, "y1": 5.9, "z0": 55.0, "z1": 63.5},
    ],
}
PLACEMENT = {
    "canal_b": "今の Town13Town.json の canal（x -64.7・z 108.5・turn 180）のまま。FBX を入れかえるだけ",
    "Night_canal_b": "canal_b と同じ場所・向き（Town13.luau のランドマークの所で putNight を呼ぶ）",
    "Night_station_b": "station_b と同じ場所・向き（Town13Town.json の station: x -115.4・z 103.3・turn 180）",
    "t13y_market": "x -20・z 59.25・turn 0（Town13River.luau）",
    "t13n_walk": "x -46.75・z 56・turn 0（Town13River.luau）",
}

if __name__ == "__main__":
    sys.path.insert(0, HERE)
    main()
