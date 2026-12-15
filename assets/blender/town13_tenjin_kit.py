"""TOWN-034: 1/13 の新しい街の「天神・大濠・城跡」のランドマーク（見た目のメッシュだけ）。
福岡城跡・舞鶴公園（天守台・小天守台・門・塀・さくら）、福岡市美術館ふうの建物、友泉亭公園ふうの庭（池・大広間・茶室・塀・門・灯ろう・もみじ）、
天神地下街の入口 3 つ、赤れんがの館の作り直し（redbrick_b と同じ大きさ・基準点・向き・当たり）。
大濠の池（TOWN-027・PR #194）・浮見堂（ukimido_b）・お城のやぐら（yagura_b）・天神の大きなビル（one_b）は作り直さない（そのまま使う）。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/town13_tenjin_kit.py -- <出力フォルダ> [preview]
    （クラウドでは pip の bpy 5.3.0 で: python3 -c "import bpy, runpy, sys; sys.argv = ['x', '--', '<出力>']; runpy.run_path('assets/blender/town13_tenjin_kit.py', run_name='__main__')"）
出力:
    town13_tenjin.fbx         Model Town13Tenjin（hakata の組）: 石垣・天守台・門・塀・美術館・庭の建物と池・地下街の入口
    town13_tenjin_green.fbx   Model Town13TenjinGreen（station の組）: 芝生・砂利の道・木の幹と葉・縁側の板
    town13_tenjin_season.fbx  Model Town13TenjinSeason（画像なし）: さくら Season_Sakura_*・もみじ Season_Maple_*（WorldClockService が季節の色をかける）
    t13t_redbrick.fbx         MeshPart t13t_redbrick（hakata の組）: 赤れんがの館。基準点 = 底のまん中・正面 -Y（redbrick_b と同じ）
    town13_tenjin_kit.json    三角形・大きさ・SHA-256・閉じた形か・当たりとの比べ
3 つの Model は、TOWN-027 の大濠と同じ「エリア」の形（基準点 = 街の基準点・目印 Origin_Marker_*・Blender の x = 街の x・y = 街の z・z = 高さ）。

決まり（docs/proposals/TOWN_REPLACE_2026-12-01.md 7 章と、2026-12-02 のコーディネーターの知らせ）:
- 形は、公開されている寸法と配置（文章）から自分で作る。写真をトレースしない。会社・お店・神社の名前・ロゴ・紋・看板の字は使わない
- 画像は新しく作らない。上げてある hakata の組（real_hakata_kit.py の CELLS）と station の組（real_station_kit.py の CELLS）を使う
- 閉じた形（開いた辺 0・向きのちがう辺 0）。FBX に PC の場所や画像の場所を入れない
- このスレッドで足してよい三角形は、正味で約 4,000（赤れんがは 1,248 → 新しい数との差で数える）
"""
import hashlib
import importlib.util
import json
import math
import os
import sys

import bpy  # noqa: I001（pip の bpy は、bmesh より先に読む）
import bmesh
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))

# 博多の町の台本の道具（Mesh・hip_roof・blob など）を読む。import しても何も書き出さない
_spec = importlib.util.spec_from_file_location("town13_hakata_kit", os.path.join(HERE, "town13_hakata_kit.py"))
hk = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(hk)

# ---- 上げてある station の組の置き場所（real_station_kit.py と同じ。1024 の画素・左下が 0） ----
STATION = {
    "panel": (32, 32, 270, 250), "stone": (366, 32, 270, 250), "glass": (700, 32, 290, 250),
    "shop": (32, 346, 270, 250), "bay": (366, 346, 270, 150), "clock": (700, 346, 250, 250),
    "soffit": (366, 560, 270, 36), "roof": (32, 660, 200, 200), "wood": (296, 660, 160, 160), "grass": (520, 660, 120, 120),
    "ledge": (704, 660, 90, 90), "fin": (858, 660, 90, 90), "red": (296, 884, 60, 60), "leaf": (420, 884, 80, 80),
    "paint": (564, 844, 60, 60),
}
_st_src = open(os.path.join(HERE, "real_station_kit.py"), encoding="utf-8").read()
assert all(('"%s": %s' % (k, v)) in _st_src for k, v in STATION.items()), "real_station_kit.py の置き場所が変わった"
SETS = {"hakata": (hk.CELLS, hk.SUB), "station": (STATION, {}), "plain": ({"plain": (0, 0, 1024, 1024)}, {})}
QUAD = hk.QUAD
K = (1 / 13) / 0.28  # m → 1/13 の studs（1 stud = 0.28 m）


class Mesh(hk.Mesh):
    """hk.Mesh と同じ道具で、画像の組（hakata・station・plain）をえらべる"""

    def __init__(self, name, setname):
        super().__init__(name)
        self.setname = setname
        self.cells, self.sub = SETS[setname]

    def poly(self, pts, cell, uvs=None):
        f = self.bm.faces.new([self.vert(p) for p in pts])
        sub = (0.0, 0.0, 1.0, 1.0)
        if cell in self.sub:
            cell, sub = self.sub[cell]
        x, y, w, h = self.cells[cell]
        if uvs is None:
            n = Vector((0, 0, 0))
            for i in range(len(pts)):
                n += Vector(pts[i]).cross(Vector(pts[(i + 1) % len(pts)]))
            ax = max(range(3), key=lambda k: abs(n[k]))
            a, b = [k for k in range(3) if k != ax]
            us, vs = [p[a] for p in pts], [p[b] for p in pts]
            uvs = [((p[a] - min(us)) / max(max(us) - min(us), 1e-6), (p[b] - min(vs)) / max(max(vs) - min(vs), 1e-6)) for p in pts]
        for lp, (u, v) in zip(f.loops, uvs):
            u = sub[0] + (sub[2] - sub[0]) * min(max(u, 0), 1)
            v = sub[1] + (sub[3] - sub[1]) * min(max(v, 0), 1)
            lp[self.uv].uv = ((x + u * w) / 1024, (y + v * h) / 1024)

    # ---- このファイルの道具 ----
    def frustum(self, x0, x1, y0, y1, z0, z1, ins, side, top, bottom=None, nx=1, ny=1, nz=1):
        """石垣のように、上ほど ins だけ内へ入る四角い台（閉じた形）。横の面を nx・ny・nz に分けて、石の模様が大きくなりすぎないようにする"""
        self.cache = {}

        def ring(z, d):
            X0, X1, Y0, Y1 = x0 + d, x1 - d, y0 + d, y1 - d
            pts = [(X0 + (X1 - X0) * i / nx, Y0, z) for i in range(nx)]
            pts += [(X1, Y0 + (Y1 - Y0) * j / ny, z) for j in range(ny)]
            pts += [(X1 - (X1 - X0) * i / nx, Y1, z) for i in range(nx)]
            pts += [(X0, Y1 - (Y1 - Y0) * j / ny, z) for j in range(ny)]
            return pts

        rs = [ring(z0 + (z1 - z0) * k / nz, ins * k / nz) for k in range(nz + 1)]
        n = len(rs[0])
        for k in range(nz):
            a, b = rs[k], rs[k + 1]
            for i in range(n):
                j = (i + 1) % n
                self.poly([a[i], a[j], b[j], b[i]], side, QUAD)
        # 上と下の面は、まん中の点からの扇（一直線にならぶ点で三角形がつぶれて、面の向きが乱れないように）
        for ring, cell, up in ((rs[-1], top, True), (rs[0], bottom or side, False)):
            c = (sum(p[0] for p in ring) / n, sum(p[1] for p in ring) / n, ring[0][2])
            for i in range(n):
                j = (i + 1) % n
                self.poly([c, ring[i], ring[j]] if up else [c, ring[j], ring[i]], cell)

    def prism(self, pts, z0, z1, side, top, bottom=None):
        """上から見た多角形（左まわり）を z0〜z1 にのばした閉じた形（池の水・池のふち）"""
        self.cache = {}
        a = [(x, y, z0) for x, y in pts]
        b = [(x, y, z1) for x, y in pts]
        n = len(pts)
        for i in range(n):
            j = (i + 1) % n
            self.poly([a[i], a[j], b[j], b[i]], side, QUAD)
        self.poly(b, top)
        self.poly(list(reversed(a)), bottom or side)

    def roof(self, x0, x1, y0, y1, z0, z1, rx, ry, cell, under=None):
        """寄棟（rx・ry = 棟の半分の長さ。どちらかを小さくすると切妻に近い形）。まん中は (x0+x1)/2, (y0+y1)/2"""
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        self.hexa([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                   (cx - rx, cy - ry, z1), (cx + rx, cy - ry, z1), (cx + rx, cy + ry, z1), (cx - rx, cy + ry, z1)], cell, cell, under or cell)


def ccw(pts):
    area = sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))
    return pts if area > 0 else list(reversed(pts))


def blob_poly(cx, cy, rx, ry, n, wob, seed):
    """池のような、少しでこぼこのだ円（同じ seed なら同じ形）"""
    out = []
    for k in range(n):
        a = 2 * math.pi * k / n
        r = 1 + wob * math.sin(3 * a + seed) * 0.6 + wob * math.cos(5 * a + 2 * seed) * 0.4
        out.append((cx + rx * r * math.cos(a), cy + ry * r * math.sin(a)))
    return ccw(out)


def grow(pts, d):
    """多角形を外へ d だけ広げる（中心から）"""
    cx = sum(p[0] for p in pts) / len(pts)
    cy = sum(p[1] for p in pts) / len(pts)
    out = []
    for x, y in pts:
        v = Vector((x - cx, y - cy))
        L = v.length
        out.append((x + v.x / L * d, y + v.y / L * d))
    return out


# =====================================================================================================
# 置く場所（新しい街の座標・studs）。ほかの区画・建物・道・高架の柱とぶつからないことは、docs/proposals/town13_tenjin/README.md の
# 表と check_places()（Town13Town.json・Town13Props.json・Town13TrafficLayout.json を読む）で確かめる
# =====================================================================================================
HON = (55.6, 69.4, 138.3, 153.4, 1.92)  # 城跡: 本丸の石垣（やぐらの部品の外わく z 138.17 のすぐうしろ。高さはやぐらの台と同じ 1.92）
TEN = (59.0, 66.0, 143.0, 150.0, 4.6)  # 天守台（実物はおよそ 25 m 四方・高さ 10 m ほど → 1/13 で大きく見えるよう少し大きめ）
MUSEUM = (192.0, 218.0, 166.0, 184.0)  # 美術館（大濠の池の区画の南東のかどの外。西鉄ふうの高架の南）
GARDEN = (225.0, 255.0, 170.0, 198.0)  # 友泉亭（大濠の南。実物はおよそ 1 ha → 1/13 で約 27 × 27 studs）
ENTRANCES = [(-10.3, 109.95, 1), (-2.9, 109.95, -1), (-10.3, 120.05, 1)]  # 地下街の入口（x・z・口の向き +1 = 口が +x）。大通りの歩道（z 109〜111・119〜121）
SITES = {  # 外わく（x0, x1, z0, z1）。check_places と README の表
    "castle": (HON[0], HON[1], HON[2], HON[3]),
    "museum": MUSEUM,
    "garden": GARDEN,
    **{"entrance%d" % (i + 1): (x - 1.3, x + 1.3, z - 0.65, z + 0.65) for i, (x, z, _s) in enumerate(ENTRANCES)},
}
SAKURA = [(57.6, 140.4), (59.6, 139.2), (65.8, 140.0), (67.6, 141.8), (60.6, 152.0), (64.6, 152.0), (57.4, 143.6)]


# ---------------------------------------- 福岡城跡・舞鶴公園 ----------------------------------------
def castle(main, green, season):
    x0, x1, z0, z1, h = HON
    # 本丸の石垣（上ほど内へ入る。石の模様が大きくなりすぎないよう、横を 5〜6 に分ける）
    main.frustum(x0, x1, z0, z1, 0.0, h, 0.4, "paving", "paving", nx=5, ny=6)
    # 上の芝生と砂利の道（station の組）
    green.box(x0 + 0.42, x1 - 0.42, z0 + 0.42, z1 - 0.42, h - 0.04, h + 0.03, "grass", "grass")
    green.box(x0 + 0.45, TEN[0], 147.6, 149.4, h + 0.02, h + 0.05, "roof", "roof")  # 門から天守台への道
    green.box(61.2, 63.8, 138.8, 140.3, h + 0.02, h + 0.05, "roof", "roof")  # やぐらの側から石段への道
    # 天守台（大きな石の台。てっぺんは見晴らしの台）と、東の小天守台
    tx0, tx1, tz0, tz1, th = TEN
    main.frustum(tx0, tx1, tz0, tz1, h, th, 0.35, "paving", "paving", nx=3, ny=3, nz=2)
    main.frustum(65.9, 68.6, 144.0, 148.0, h, 3.7, 0.2, "paving", "paving")
    # 石段（正面 = やぐらの側。3 段。当たりも同じ 3 つの箱）
    for i in range(3):
        main.box(61.6, 63.4, 140.2 + 0.93 * i, 140.2 + 0.93 * (i + 1) if i < 2 else tz0 + 0.05, h, h + (th - h - 0.02) * (i + 1) / 3, "paving", "paving")  # 段どうし・天守台の上の面と、同じ面で重ねない
    # 見晴らしの台の手すり（木の色はないので、こい灰色の柱と横木）
    a0, a1, b0, b1, y = tx0 + 0.45, tx1 - 0.45, tz0 + 0.45, tz1 - 0.45, th
    for (p, q) in (((a0, b0), (a1, b0)), ((a1, b0), (a1, b1)), ((a1, b1), (a0, b1)), ((a0, b1), (a0, b0))):
        xs, ys = sorted((p[0], q[0])), sorted((p[1], q[1]))
        main.box(xs[0] - 0.05, xs[1] + 0.05, ys[0] - 0.05, ys[1] + 0.05, y + 0.38, y + 0.46, "steel")
    for (px, py) in ((a0, b0), (a1, b0), (a1, b1), (a0, b1)):
        main.box(px - 0.07, px + 0.07, py - 0.07, py + 0.07, y, y + 0.46, "steel")
    # 門（西の石垣の上。2 階の門のやぐら: 白いかべ・こい色の扉・瓦の屋根）
    main.box(56.0, 57.6, 147.2, 150.8, h, 3.0, "white", "white")
    main.box(55.9, 56.05, 148.4, 149.6, h, 2.75, "steel")  # 扉
    main.box(55.75, 57.85, 147.0, 151.0, 2.95, 3.12, "tile", "tile")  # 1 階と 2 階のあいだの瓦のひさし
    main.box(56.15, 57.45, 147.4, 150.6, 3.12, 3.85, "white", "white")
    for zc in (148.0, 149.0, 150.0):  # 2 階の窓（格子の窓をこい色で）
        main.box(56.08, 56.18, zc - 0.22, zc + 0.22, 3.35, 3.62, "steel")
    main.roof(55.7, 57.9, 146.9, 151.1, 3.82, 4.55, 0.05, 1.15, "tile")
    main.box(56.73, 56.87, 147.7, 150.3, 4.5, 4.66, "steel")  # 棟
    # 塀（白いかべと瓦の笠）。東と南のはし
    for (wx0, wx1, wz0, wz1) in ((68.55, 68.85, 138.6, 152.6), (56.4, 68.85, 152.6, 152.9)):
        main.box(wx0, wx1, wz0, wz1, h, h + 0.6, "white", "white")
        cx0, cx1 = (wx0 - 0.15, wx1 + 0.15) if wx1 - wx0 < 1 else (wx0, wx1)
        cz0, cz1 = (wz0 - 0.15, wz1 + 0.15) if wz1 - wz0 < 1 else (wz0, wz1)
        main.roof(cx0, cx1, cz0, cz1, h + 0.58, h + 0.78, (cx1 - cx0) / 2 if wx1 - wx0 > 1 else 0.03, (cz1 - cz0) / 2 if wz1 - wz0 > 1 else 0.03, "tile")
    # さくら（舞鶴公園は、さくらで知られる）。幹 = green・花と葉 = Season_Sakura（季節の色）
    for (sx, sz) in SAKURA:
        green.cyl(sx, sz, 0.11, h, h + 1.0, "wood", "wood", 5)
        season.append(("Sakura", sx, sz, h + 1.35, 0.95, 0.7))


# ---------------------------------------- 福岡市美術館（ふう） ----------------------------------------
def museum(main, green, bld):
    """TOWN-SMASH-ALL-003: 棟・ロビー・ひさし（吹っ飛ぶ建物）は bld（Town13Tenjin_Museum）に、台・石段・広場・オブジェは main に"""
    x0, x1, z0, z1 = MUSEUM
    # 前の広場（池の側 = 北 = -z）・台と石段
    main.box(x0 + 0.5, x1 - 0.5, z0, 169.6, 0.0, 0.05, "paving", "paving")
    main.box(193.5, 216.5, 169.0, 183.5, 0.0, 0.55, "paving", "paving")
    for i in range(3):  # 3 段の石段（台の前）
        main.box(202.0, 208.0, 167.6 + 0.47 * i, 169.0, 0.0, 0.55 * (i + 1) / 3, "paving", "paving")
    # 西の棟 A（1 階はガラス・2 階はれんが色のタイルのかべが前に出る）と、東の棟 B、そのあいだのガラスのロビー
    for (ax0, ax1, az0, az1, top) in ((194.2, 204.5, 170.6, 183.0, 3.6), (207.5, 216.2, 172.0, 183.0, 3.0)):
        bld.box(ax0 + 0.4, ax1 - 0.4, az0 + 0.4, az1 - 0.4, 0.55, 1.5, "glass", "metal")
        bld.box(ax0, ax1, az0, az1, 1.5, top, "ochre_plain", "metal", "metal")
        bld.box(ax0 - 0.05, ax1 + 0.05, az0 - 0.05, az1 + 0.05, top, top + 0.15, "metal", "metal")  # 屋上のふち
        bld.box(ax0 + 0.6, ax1 - 0.6, az0 - 0.06, az0 + 0.02, top - 1.25, top - 0.95, "steel")  # 横に長い窓（北の面）
    bld.box(204.4, 207.6, 171.5, 181.5, 0.55, 2.4, "glass", "metal")
    bld.box(204.3, 207.7, 171.4, 181.6, 2.4, 2.55, "metal", "metal")
    # 入口のひさしと細い柱
    bld.box(203.6, 208.4, 169.4, 171.5, 2.0, 2.12, "metal", "metal")
    for px in (203.9, 208.1):
        bld.box(px - 0.06, px + 0.06, 169.5, 169.62, 0.55, 2.0, "steel")
    # 広場のオブジェ（自分で考えた形: 金色の 2 つの四角がずれて重なる）
    main.box(196.4, 197.4, 167.0, 168.0, 0.05, 1.4, "gold", "gold")
    main.box(196.9, 197.9, 167.4, 168.4, 1.0, 2.0, "gold", "gold")
    # 木（広場のわき）
    for (tx, tz) in ((193.6, 167.6), (199.8, 167.4), (210.4, 167.4), (216.4, 167.6)):
        green.cyl(tx, tz, 0.13, 0.05, 1.3, "wood", "wood", 5)
        green.blob(tx, tz, 1.95, 0.85, 0.85, 0.8, "leaf", 6, 3)


# ---------------------------------------- 友泉亭公園（ふう） ----------------------------------------
POND = blob_poly(243.5, 180.5, 8.0, 5.0, 14, 0.12, 1.3)
ISLAND = (245.6, 181.2)


def garden(main, green, season, bld):
    """TOWN-SMASH-ALL-003: 大広間と茶室（吹っ飛ぶ建物）は bld（Town13Tenjin_GardenHall）に。塀・門・池・庭は main"""
    x0, x1, z0, z1 = GARDEN
    t = 0.4
    green.box(x0 + t, x1 - t, z0 + t, z1 - t, 0.0, 0.03, "grass", "grass")  # 芝生
    # 白い塀と瓦の笠（北のまん中が門）
    walls = [(x0, x0 + t, z0, z1), (x1 - t, x1, z0, z1), (x0 + t, x1 - t, z1 - t, z1), (x0 + t, 238.6, z0, z0 + t), (241.4, x1 - t, z0, z0 + t)]
    for (wx0, wx1, wz0, wz1) in walls:
        main.box(wx0, wx1, wz0, wz1, 0.0, 0.85, "white", "white")
        long_x = (wx1 - wx0) > (wz1 - wz0)
        cx0, cx1 = (wx0, wx1) if long_x else (wx0 - 0.15, wx1 + 0.15)
        cz0, cz1 = (wz0 - 0.15, wz1 + 0.15) if long_x else (wz0, wz1)
        main.roof(cx0, cx1, cz0, cz1, 0.83, 1.05, (cx1 - cx0) / 2 if long_x else 0.03, 0.03 if long_x else (cz1 - cz0) / 2, "tile")
    # 門（柱 2 本・横木・切妻の瓦屋根）
    for px in (238.75, 241.25):
        main.box(px - 0.15, px + 0.15, z0 + 0.05, z0 + 0.35, 0.0, 1.25, "steel")
    main.box(238.6, 241.4, z0 + 0.05, z0 + 0.35, 1.1, 1.28, "steel")
    main.roof(238.1, 241.9, z0 - 0.45, z0 + 0.85, 1.25, 1.8, 1.9, 0.03, "tile")
    # 大広間（池を見る。石の基だん・白い障子のかべ・こい色の柱・瓦の寄棟）と、縁側の板（green）
    bld.box(227.0, 238.0, 187.0, 195.5, 0.0, 0.2, "paving", "paving")
    bld.box(227.6, 237.4, 188.4, 195.0, 0.2, 1.35, "white", "white")
    for px in (227.6, 230.9, 234.1, 237.4):
        bld.box(px - 0.09, px + 0.09, 187.1, 187.28, 0.2, 1.38, "steel")
    bld.box(227.2, 237.8, 187.0, 187.3, 1.25, 1.4, "steel")  # 縁側の上の梁
    bld.roof(226.6, 238.4, 186.6, 195.9, 1.35, 2.45, 3.0, 0.03, "tile")
    bld.box(229.4, 235.6, 191.17, 191.33, 2.4, 2.56, "steel")  # 棟
    green.box(227.2, 237.8, 187.05, 188.4, 0.2, 0.32, "wood", "wood")  # 縁側
    # 茶室（小さな建物）
    bld.box(240.0, 243.6, 191.6, 195.0, 0.0, 0.18, "paving", "paving")
    bld.box(240.3, 243.3, 191.9, 194.7, 0.18, 0.95, "white", "white")
    bld.roof(239.8, 243.8, 191.4, 195.2, 0.95, 1.6, 0.05, 0.05, "tile")
    # 池（石のふちと水）・島・石の橋・飛び石・岩・雪見灯ろう
    main.prism(grow(POND, 0.35), 0.0, 0.05, "paving", "paving")
    main.prism(POND, 0.0, 0.07, "water", "water")
    green.blob(ISLAND[0], ISLAND[1], 0.0, 1.6, 1.2, 0.35, "grass", 6, 3, flat=0.95)
    main.box(237.6, 239.0, 180.9, 181.9, 0.0, 0.16, "paving", "paving")  # 石の橋（池の西のくびれ）
    for (sx, sz) in ((235.2, 185.0), (236.4, 185.9), (243.0, 187.6), (244.4, 188.6), (245.6, 189.9)):  # 飛び石（池の外だけ）
        main.cyl(sx, sz, 0.38, 0.0, 0.07, "paving", "paving", 5)
    for (rx, rz, rr, rh) in ((251.2, 176.0, 0.7, 0.6), (252.0, 177.2, 0.5, 0.45), (249.6, 185.6, 0.6, 0.5), (236.4, 178.8, 0.5, 0.4)):
        main.blob(rx, rz, 0.0, rr, rr * 0.8, rh, "paving", 5, 2, flat=0.95)
    for (lx, lz) in ((236.6, 184.0), (248.8, 176.0)):
        main.cyl(lx, lz, 0.12, 0.0, 0.5, "paving", "paving", 5)
        main.tbox(lx, lz, 0.75, 0.75, 0.2, 0.2, 0.5, 0.78, "paving")  # 笠
        main.box(lx - 0.18, lx + 0.18, lz - 0.18, lz + 0.18, 0.36, 0.5, "steel")  # 火ぶくろ（こい色）
    # 砂利の道（門 → 池の西をまわって大広間の前へ）
    green.box(239.2, 240.8, z0 + t, 174.2, 0.02, 0.05, "roof", "roof")
    green.box(232.4, 239.2, 172.6, 174.2, 0.02, 0.05, "roof", "roof")
    green.box(232.4, 234.0, 174.2, 186.9, 0.02, 0.05, "roof", "roof")
    # 松（green）ともみじ（Season_Maple）
    for (px, pz, s) in ((ISLAND[0], ISLAND[1], 0.8), (228.0, 172.6, 1.0), (252.6, 194.6, 1.0)):
        y0 = 0.3 if (px, pz) == ISLAND else 0.03
        green.cyl(px, pz, 0.12 * s, y0, y0 + 1.5 * s, "wood", "wood", 5)
        green.blob(px, pz, y0 + 1.15 * s, 1.0 * s, 0.85 * s, 0.32 * s, "leaf", 6, 3)
        green.blob(px + 0.25, pz, y0 + 1.7 * s, 0.65 * s, 0.55 * s, 0.26 * s, "leaf", 6, 3)
    for (mx, mz) in ((231.0, 175.0), (234.0, 172.4), (252.0, 172.6), (253.0, 186.6), (226.8, 183.4)):
        green.cyl(mx, mz, 0.1, 0.03, 0.95, "wood", "wood", 5)
        season.append(("Maple", mx, mz, 1.3, 0.85, 0.6))


# ---------------------------------------- 天神地下街の入口 ----------------------------------------
def entrances(main):
    """TOWN-SMASH-ALL-003: 呼ぶ側が main に Town13Tenjin_Chika を渡す（3 つの入口で 1 けん）"""
    for (cx, cz, s) in ENTRANCES:
        L, D, H = 1.25, 0.6, 1.25  # 半分の長さ・半分の奥行き・高さ
        main.box(cx - L, cx + L, cz - D, cz + D, 0.0, 0.06, "paving", "paving")  # ふちの石
        main.box(cx - L + 0.15, cx + L - 0.15, cz - D + 0.12, cz + D - 0.12, 0.06, 0.075, "steel", "steel")  # 下へ行く階段の暗い所
        for k in range(3):  # 階段のふちの線（口に近いほど明るい）
            bx = cx + s * (L - 0.45 - 0.5 * k)
            main.box(bx - 0.04, bx + 0.04, cz - D + 0.14, cz + D - 0.14, 0.075, 0.085, "metal", "metal")
        back = cx - s * (L - 0.05)
        main.box(min(back, back - s * 0.1) , max(back, back - s * 0.1), cz - D, cz + D, 0.06, H, "metal", "metal")  # 口のうらのかべ
        for zz in (cz - D, cz + D - 0.06):  # 両がわのガラスのかべ
            main.box(cx - L + 0.1, cx + L - 0.05, zz, zz + 0.06, 0.15, H - 0.08, "glass")
        main.box(cx - L - 0.05, cx + L + 0.05, cz - D - 0.05, cz + D + 0.05, H - 0.1, H, "metal", "metal")  # 屋根
        main.box(cx + s * L - 0.06, cx + s * L + 0.06, cz - D, cz + D, H, H + 0.22, "water", "water")  # 口の上の案内の板（字なし）


# ---------------------------------------- 赤れんがの館（作り直し） ----------------------------------------
def redbrick():
    """redbrick_b と同じ: 平面 22 × 13 m・のき 10.2 m・正面の左の角に塔とドーム・基準点 = 底のまん中・正面 -Y。
    m で作って最後に 1/13 の studs にする。当たり（Town13Colliders.json の redbrick_b）の中に入ることを check_redbrick で確かめる"""
    m = Mesh("t13t_redbrick", "hakata")
    HX, HY = 11.0, 6.5

    def floor(x0, x1, y0, y1, z0, z1, cell):
        m.box(x0, x1, y0, y1, z0, z1, cell, cell)

    def win(cx, cy, nx, ny, z0, z1, w=1.1, frame=True):
        """縦長の窓。外向き (nx, ny) の壁の面 (cx, cy) に付ける。frame = 白い石のわく（正面だけ）＋こい色のガラス。わくなしは、ガラスの箱と白い横の面"""
        n, t = Vector((nx, ny, 0)), Vector((-ny, nx, 0))
        o = Vector((cx, cy, 0))
        for (pad, out, inn, cell, side) in (((0.18, 0.1, 0.1, "white", "white"),) if frame else ()) + ((0.0, 0.16, 0.1, "steel", "white"),):
            a = t * (w / 2 + pad)
            f, k = o + n * out, o - n * inn
            z_0, z_1 = z0 - pad, z1 + pad
            q = [f - a, f + a, k + a, k - a]
            m.hexa([(p.x, p.y, z_0) for p in q] + [(p.x, p.y, z_1) for p in q], side, side, side, cell)

    m.box(-HX - 0.15, HX + 0.15, -HY - 0.15, HY + 0.15, 0.0, 0.9, "white", "white")  # 石の土台
    floor(-HX, HX, -HY, HY, 0.9, 4.8, "red_plain")
    m.box(-HX - 0.12, HX + 0.12, -HY - 0.12, HY + 0.12, 4.8, 5.2, "white", "white")  # 白い花崗岩の帯
    floor(-HX, HX, -HY, HY, 5.2, 9.4, "red_plain")
    m.box(-HX - 0.3, HX + 0.3, -HY - 0.3, HY + 0.3, 9.4, 10.2, "white", "white")  # のきの白い帯
    m.roof(-HX - 0.4, HX + 0.4, -HY - 0.4, HY + 0.4, 10.2, 14.0, 6.6, 0.6, "tile")
    # 正面のまん中: 白い石の入口と、三角の破風（はふ）
    m.box(-1.7, 1.7, -HY - 0.5, -HY + 0.1, 0.0, 4.2, "white", "white")
    m.box(-1.0, 1.0, -HY - 0.56, -HY - 0.45, 0.9, 3.4, "steel")  # 扉
    m.box(-2.6, 2.6, -HY - 0.35, -HY + 0.2, 9.4, 10.6, "red_plain", "white")
    m.hexa([(-2.8, -HY - 0.4, 10.6), (2.8, -HY - 0.4, 10.6), (2.8, -HY + 1.6, 10.6), (-2.8, -HY + 1.6, 10.6),
            (-0.05, -HY - 0.4, 12.5), (0.05, -HY - 0.4, 12.5), (0.05, -HY + 1.6, 12.5), (-0.05, -HY + 1.6, 12.5)], "white", "white", "white", "red_plain")
    # 屋根の窓（前に 2 つ）
    for dx in (-5.4, 5.4):
        m.box(dx - 0.8, dx + 0.8, -4.6, -3.2, 11.0, 12.2, "white", "white", "white", "white")
        m.box(dx - 0.45, dx + 0.45, -4.66, -4.55, 11.2, 11.95, "steel")
        m.roof(dx - 0.95, dx + 0.95, -4.75, -3.05, 12.2, 12.75, 0.03, 0.85, "tile")
    # えんとつ 2 本（赤れんが）
    for dx in (-3.6, 3.6):
        m.box(dx - 0.35, dx + 0.35, 0.6, 1.4, 12.5, 14.6, "red_plain", "white")
    # 正面の左の角の塔（4 階ぶんの高さ）と、緑青（ろくしょう）色のドーム・てっぺんの飾り
    tx0, tx1, ty0, ty1 = -HX - 0.2, -HX + 5.0, -HY - 0.2, -HY + 5.0
    floor(tx0, tx1, ty0, ty1, 0.9, 4.8, "red_plain")
    m.box(tx0 - 0.12, tx1 + 0.12, ty0 - 0.12, ty1 + 0.12, 4.8, 5.2, "white", "white")
    floor(tx0, tx1, ty0, ty1, 5.2, 9.4, "red_plain")
    m.box(tx0 - 0.12, tx1 + 0.12, ty0 - 0.12, ty1 + 0.12, 9.4, 9.8, "white", "white")
    floor(tx0, tx1, ty0, ty1, 9.8, 12.4, "red_plain")
    m.box(tx0 - 0.15, tx1 + 0.15, ty0 - 0.15, ty1 + 0.15, 12.4, 13.0, "white", "white")
    # 窓（1 階 1.6〜4.0 m・2 階 6.0〜8.6 m）。正面は白い石のわくつき
    for (z0, z1, xs) in ((1.6, 4.0, (-4.4, -2.6, 2.6, 4.4, 6.6, 8.8)), (6.0, 8.6, (-4.4, -2.6, 0.0, 2.6, 4.4, 6.6, 8.8))):
        for x in xs:
            win(x, -HY, 0, -1, z0, z1)
        for x in (-8.0, -4.8, -1.6, 1.6, 4.8, 8.0):
            win(x, HY, 0, 1, z0, z1, frame=False)
        for y in (-4.0, 0.0, 4.0):
            win(HX, y, 1, 0, z0, z1, frame=False)
        for y in (0.6, 4.0):
            win(-HX, y, -1, 0, z0, z1, frame=False)
    cx, cy = (tx0 + tx1) / 2, (ty0 + ty1) / 2
    for (z0, z1) in ((1.6, 4.0), (6.0, 8.6), (10.3, 11.9)):  # 塔の窓（正面と左）
        win(cx, ty0, 0, -1, z0, z1, 1.0)
        win(tx0, cy, -1, 0, z0, z1, 1.0, frame=False)
    m.lathe(cx, cy, [(2.1, 13.0), (2.1, 13.5), (1.95, 14.6), (1.45, 15.6), (0.7, 16.4), (0.0, 16.7)], "teal_plain", "teal_plain", seg=8, phase=math.pi / 8)
    m.cyl(cx, cy, 0.12, 16.6, 18.5, "gold", "gold", 5)
    ob = m.done()
    for v in ob.data.vertices:
        v.co *= K
    return ob


def check_redbrick(ob):
    """新しい赤れんがの館が、今の当たり（redbrick_b）からどれだけ出るか。出る所は、てっぺんの細い飾りだけにする"""
    shapes = json.load(open(os.path.join(REPO, "src", "shared", "Town13Colliders.json"), encoding="utf-8"))["redbrick_b"]
    worst = 0.0
    for v in ob.data.vertices:
        x, y, z = v.co
        if z > 4.75:  # てっぺんの細い飾り（直径 0.07 studs）は数えない
            continue
        best = 1e9
        for s in shapes:
            if s["k"] == "box":
                dx = max(s["x"][0] - x, 0, x - s["x"][1])
                dy = max(s["z"][0] - y, 0, y - s["z"][1])
                dz = max(s["y"][0] - z, 0, z - s["y"][1])
            else:
                r = math.hypot(x - s["at"][0], y - s["at"][1])
                dx, dy = max(r - s["d"] / 2, 0), 0
                dz = max(s["y"][0] - z, 0, z - s["y"][1])
            best = min(best, math.sqrt(dx * dx + dy * dy + dz * dz))
        worst = max(worst, best)
    return round(worst, 3)


def check_places():
    """外わくが、ほかの建物・道・道のはしの部品・高架の柱・区画の水とぶつからないか（Town13Town.json などを読むだけ）"""
    town = json.load(open(os.path.join(REPO, "src", "shared", "Town13Town.json"), encoding="utf-8"))
    props = json.load(open(os.path.join(REPO, "src", "shared", "Town13Props.json"), encoding="utf-8"))
    traffic = json.load(open(os.path.join(REPO, "src", "shared", "Town13TrafficLayout.json"), encoding="utf-8"))
    obs = []
    for k in ("landmarks", "fillers", "houses"):
        for it in town[k]:
            obs.append((it["id"], *it["rect"]))
    for s in town["streets"]:
        obs.append(("street", s["x"] - s["w"] / 2, s["x"] + s["w"] / 2, s["z0"], s["z1"]))
    for area in ("tenjin", "hakata"):
        for it in props[area]:
            obs.append((it[0], it[1] - 0.5, it[1] + 0.5, it[2] - 0.5, it[2] + 0.5))
    for r in traffic["rails"]:
        for p in r.get("pillars", []):
            obs.append(("pillar:" + r["id"], p[0] - 0.6, p[0] + 0.6, p[1] - 0.6, p[1] + 0.6))
    lanes = []
    for r in traffic["roads"]:
        if "ys" in r or "y" in r:
            continue  # 都市高速（TOWN-040・高架の上の道）は、地面の入口とぶつからない（外わくの四角が街のほとんどをおおうため見ない）
        xs = [q[0] for q in r["loop"]]
        zs = [q[1] for q in r["loop"]]
        lanes.append((r["id"], min(xs) - 0.9, max(xs) + 0.9, min(zs) - 0.9, max(zs) + 0.9))
    out = {}
    for name, (x0, x1, z0, z1) in SITES.items():
        hit = [o[0] for o in obs if o[1] < x1 and o[2] > x0 and o[3] < z1 and o[4] > z0]
        lane = [o[0] for o in lanes if o[1] < x1 and o[2] > x0 and o[3] < z1 and o[4] > z0 and name.startswith("entrance")]
        out[name] = {"rect": [x0, x1, z0, z1], "hits": hit + ["lane:" + n for n in lane]}
    # 城跡は、やぐら（yagura）の台のすぐうしろ。外わくが少しでも重ならないこと
    return out


def solid_facts(ob):
    """開いた辺・向きのちがう辺（hk.check_solid）と、つながった形の数・裏返しの形の数（面の向きから求めた体積が 0 以下）"""
    f = hk.check_solid(ob)
    b = bmesh.new()
    b.from_mesh(ob.data)
    shells, inside_out, seen = 0, 0, set()
    for face in b.faces:
        if face.index in seen:
            continue
        shells += 1
        stack, vol = [face], 0.0
        while stack:
            q = stack.pop()
            if q.index in seen:
                continue
            seen.add(q.index)
            vol += q.calc_center_median().dot(q.normal) * q.calc_area() / 3
            for e in q.edges:
                stack.extend(e.link_faces)
        if vol <= 0:
            inside_out += 1
    b.free()
    f["shells"], f["inside_out_shells"] = shells, inside_out
    return f


def tris_of(ob):
    ob.data.calc_loop_triangles()
    return len(ob.data.loop_triangles)


def export(out, fname, objs, setname, marker=True):
    """選んだ物だけを FBX に書く（画像なしの素材・PC の場所を入れない）。エリアの Model には原点の目印を入れる"""
    scene = bpy.context.scene
    mat = bpy.data.materials.get("pbr_" + setname) or bpy.data.materials.new("pbr_" + setname)
    sel = list(objs)
    for ob in objs:
        ob.data.materials.clear()
        ob.data.materials.append(mat)
    if marker:
        mk = Mesh("Origin_Marker_" + os.path.splitext(fname)[0], "station")
        mk.box(-0.1, 0.1, -0.1, 0.1, -0.1, 0.1, "paint")
        mo = mk.done()
        mo.data.materials.append(mat)
        sel.append(mo)
    for o in scene.objects:
        o.select_set(o in sel)
    bpy.context.view_layer.objects.active = sel[0]
    path = os.path.join(out, fname)
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_tspace=True, use_mesh_modifiers=False, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
    data = open(path, "rb").read()
    for bad in (b"/home/", b"/root", b"/tmp/", b"C:\\Users", b"/Users/", b".png"):
        assert bad not in data, "FBX に PC の場所か画像が入った: %r" % bad
    if marker:
        bpy.data.objects.remove(mo)
    xs = [v.co.x for ob in objs for v in ob.data.vertices]
    ys = [v.co.y for ob in objs for v in ob.data.vertices]
    zs = [v.co.z for ob in objs for v in ob.data.vertices]
    uv_ok = all(0 <= q.uv[0] <= 1 and 0 <= q.uv[1] <= 1 for ob in objs for q in ob.data.uv_layers["UVMap"].data)
    meshes = []
    for ob in objs:
        facts = solid_facts(ob)
        meshes.append({"name": ob.name, "tris": tris_of(ob), **facts})
    return {"file": fname, "set": setname, "meshes": meshes, "tris": sum(m["tris"] for m in meshes), "bytes": len(data),
            "sha256": hashlib.sha256(data).hexdigest(), "uv_in_0_1": uv_ok,
            "bounds": {"x0": round(min(xs), 3), "x1": round(max(xs), 3), "y0": round(min(ys), 3), "y1": round(max(ys), 3),
                       "z0": round(min(zs), 3), "z1": round(max(zs), 3)}}


def build():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    main = Mesh("Town13Tenjin_Main", "hakata")
    green = Mesh("Town13Tenjin_Green", "station")
    # TOWN-SMASH-ALL-003（Ryota 2026-12-15「神社仏閣以外のすべての建物は吹っ飛ばせるようにしてください」）:
    # 吹っ飛ぶ建物は別の MeshPart にする（同じ FBX・同じ Model Town13Tenjin の中。Town13Tenjin.luau が TownId を付ける）
    museum_b = Mesh("Town13Tenjin_Museum", "hakata")
    hall_b = Mesh("Town13Tenjin_GardenHall", "hakata")
    chika_b = Mesh("Town13Tenjin_Chika", "hakata")
    trees = []
    castle(main, green, trees)
    museum(main, green, museum_b)
    garden(main, green, trees, hall_b)
    entrances(chika_b)
    objs_main, objs_green = [main.done(), museum_b.done(), hall_b.done(), chika_b.done()], [green.done()]
    objs_season = []
    for i, (kind, x, z, y, r, rh) in enumerate(trees):
        s = Mesh("Season_%s_t13t%02d" % (kind, i + 1), "plain")
        s.blob(x, z, y, r, r * 0.92, rh, "plain", 6, 3)
        objs_season.append(s.done())
    brick = redbrick()
    return objs_main, objs_green, objs_season, brick


OLD_REDBRICK_TRIS = 1248  # assets/manifest.json の AST-TOWN-018-redbrick-b


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = os.path.abspath(args[0] if args else "town13_tenjin_out")
    preview = len(args) > 1 and args[1] == "preview"
    os.makedirs(out, exist_ok=True)
    objs_main, objs_green, objs_season, brick = build()
    files = [export(out, "town13_tenjin.fbx", objs_main, "hakata"),
             export(out, "town13_tenjin_green.fbx", objs_green, "station"),
             export(out, "town13_tenjin_season.fbx", objs_season, "plain"),
             export(out, "t13t_redbrick.fbx", [brick], "hakata", marker=False)]
    for f in files:
        for mm in f["meshes"]:
            assert mm["open_edges"] == 0 and mm["mixed_edges"] == 0 and mm["inside_out_shells"] == 0, "閉じていない・裏返しの形: %s %s" % (f["file"], mm)
    added = sum(f["tris"] for f in files[:3])
    report = {
        "_comment": "TOWN-034 天神・大濠・城跡（town13_tenjin_kit.py が書く）。座標 = 新しい街の座標（studs）。Town13Tenjin* は基準点 = 街の基準点（Origin_Marker）・"
                    "Blender の x = 街の x・y = 街の z・z = 高さ。t13t_redbrick は redbrick_b と同じ（基準点 = 底のまん中・正面 -Y）",
        "files": files,
        "models": {"Town13Tenjin": "hakata", "Town13TenjinGreen": "station", "Town13TenjinSeason": "plain", "t13t_redbrick": "hakata"},
        "sites": check_places(),
        "redbrick": {"old_tris": OLD_REDBRICK_TRIS, "new_tris": files[3]["tris"], "outside_collider_studs": check_redbrick(brick),
                     "min": [files[3]["bounds"]["x0"], files[3]["bounds"]["y0"], files[3]["bounds"]["z0"]],
                     "max": [files[3]["bounds"]["x1"], files[3]["bounds"]["y1"], files[3]["bounds"]["z1"]]},
        "triangles": {"added_areas": added, "redbrick_delta": files[3]["tris"] - OLD_REDBRICK_TRIS,
                      "net": added + files[3]["tris"] - OLD_REDBRICK_TRIS, "limit_net": 4000},
    }
    assert report["triangles"]["net"] <= 4000, "三角形が上限（正味 4,000）をこえた: %d" % report["triangles"]["net"]
    for name, s in report["sites"].items():
        assert not s["hits"], "置き場所がほかの物とぶつかる: %s %s" % (name, s["hits"])
    json.dump(report, open(os.path.join(out, "town13_tenjin_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print(json.dumps(report["triangles"], ensure_ascii=False), json.dumps(report["redbrick"], ensure_ascii=False))
    for f in files:
        print("FBX", f["file"], f["tris"], f["sha256"][:12])
    if preview:
        sys.path.insert(0, os.path.join(REPO, "docs", "proposals", "town13_tenjin"))
        import town13_tenjin_preview  # noqa: E402（絵だけ。docs/proposals/town13_tenjin/ にある）
        town13_tenjin_preview.render(hk, objs_main, objs_green, objs_season, brick)


if __name__ == "__main__":
    main()
