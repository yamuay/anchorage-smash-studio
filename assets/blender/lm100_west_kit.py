"""TOWN-LM100 west 組: 早良区・西区・南区・城南区のランドマーク 25 か所の見た目のメッシュ（2026-12-09）。

計画: docs/proposals/town_lm100/PLAN.md の 4 章・8 章（PR #309）。一覧と id: docs/proposals/town_lm100/landmarks100.py。
オーナー 2026-12-09 21:46 JST「すべてのランドマークは本物のようにクオリティの高いものをBlenderで再現して取り込むようにして」。

使い方（pip の bpy 5.3.0 か blender --background）:
    python3 assets/blender/lm100_west_kit.py -- <出力フォルダ> [preview] [only=<id>,<id>]
出力:
    lm_<id>.fbx / lm_<id>_a.fbx・_b・_c   1 つの FBX = 1 つの MeshPart（名前も同じ）
    lm100_west_kit.json                   三角形・大きさ・SHA-256・閉じた形か・画像の組（set）・当たり
    lm100_west_colliders.json             当たり（Town13Colliders.json と同じ形: box・cyl・prism・ramp。1 か所 10 個まで）
    docs/proposals/town_lm100/preview/<id>.jpg  見本の絵（preview を付けたとき・Cycles・PIL が無ければ png）

約束（PLAN 8 章）:
- 名前 lm_<id>（大きい所は lm_<id>_a・_b・_c）。基準点 = 底のまん中（Blender の原点・高さ 0 = その場所の地面）。正面 = −Y。
  島・海の物は高さ 0 = 海の面。海の下へ −2 まで（海の底）。
- 大きさ: 建物は実物の寸法 × 1/13（K = (1/13)/0.28 studs/m）。広すぎる公園・山・島・大学などは、形と比をのこして縮めた（SOURCES_west.md の表）。
  山の高さは宝満山（829 m → 45 studs）と同じ割合 VK = 45/829 studs/m。山の横は標高の格子（dem_west.json）を縮めて使う。
- 画像は上げてある組だけ: dazaifu（岩・草・土・石だたみ・砂利・木の皮・瓦・朱・金・森・白…）・station（ビルのかべ・ガラス・芝・木の板）・
  hakata（水・石だたみ・白・瓦・鉄）・plain（画像なし。色は Luau。さくら・もみじ・花・牛のもようなど）。新しい画像は作らない。
- 写真のトレース・ロゴ・看板の字・紋・会社の名前・キャラクターの像は作らない。形は公開されている寸法と配置の文章から自分で作る。
- 閉じた形（開いた辺 0・向きのちがう辺 0）。FBX に PC の場所や画像の場所を入れない。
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
DOC = os.path.join(REPO, "docs", "proposals", "town_lm100")

_spec = importlib.util.spec_from_file_location("town13_hakata_kit", os.path.join(HERE, "town13_hakata_kit.py"))
hk = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(hk)

# ---- 上げてある画像の組の置き場所（1024 の画素・左下が 0）。もとの台本の文字とくらべて確かめる ----
STATION = {
    "panel": (32, 32, 270, 250), "stone": (366, 32, 270, 250), "glass": (700, 32, 290, 250),
    "shop": (32, 346, 270, 250), "bay": (366, 346, 270, 150), "clock": (700, 346, 250, 250),
    "soffit": (366, 560, 270, 36), "roof": (32, 660, 200, 200), "wood": (296, 660, 160, 160), "grass": (520, 660, 120, 120),
    "ledge": (704, 660, 90, 90), "fin": (858, 660, 90, 90), "red": (296, 884, 60, 60), "leaf": (420, 884, 80, 80),
    "paint": (564, 844, 60, 60),
}
_st = open(os.path.join(HERE, "real_station_kit.py"), encoding="utf-8").read()
assert all(('"%s": %s' % (k, v)) in _st for k, v in STATION.items()), "real_station_kit.py の置き場所が変わった"
DZ_NAMES = [
    ["rock", "grass", "soil", "stone", "gravel"],
    ["hiwada", "kawara", "verm", "gold", "bronze"],
    ["honden", "renji", "shopfront", "machiya", "wood"],
    ["glass", "metal", "foliage", "forest", "white"],
]
_dz = open(os.path.join(HERE, "town13_dazaifu_kit.py"), encoding="utf-8").read()
for _row in DZ_NAMES:
    assert ("[" + ", ".join('"%s"' % n for n in _row) + "]") in _dz, "dazaifu の組の並びが変わった"
assert "CELL = 140" in _dz and "CELLS = {n: (32 + 204 * c, 32 + 204 * r, CELL, CELL)" in _dz, "dazaifu の組の置き場所が変わった"
DAZ = {n: (32 + 204 * c, 32 + 204 * r, 140, 140) for r, row in enumerate(DZ_NAMES) for c, n in enumerate(row)}
# 岩はだ: rock の 1 つの石の中（目地の線のない灰色・town13_coast_kit.py v2 と同じ取り方）と、下の石の所（崖の地層）
DAZ["rockn"] = (DAZ["rock"][0] + 66, DAZ["rock"][1] + 63, 30, 14)
DAZ["basalt"] = (DAZ["rock"][0], DAZ["rock"][1], 140, 88)
SETS = {
    "dazaifu": (DAZ, {}),
    "station": (STATION, {}),
    "hakata": (hk.CELLS, hk.SUB),
    "plain": ({"plain": (0, 0, 1024, 1024)}, {}),
}
QUAD = hk.QUAD
K = (1 / 13) / 0.28  # m → 1/13 の studs
VK = 45.0 / 829.0    # 山の高さ（宝満山と同じ割合）
# 自然の物は、面の大きさに合わせた広さだけを置き場所の中からずらして取る（同じ絵が四角くならばない）。1 studs あたりの画素
DENSE = {"rockn": 7.0, "basalt": 8.0, "foliage": 9.0, "forest": 9.0, "grass": 9.0, "soil": 9.0, "gravel": 10.0, "white": 10.0}


class Mesh(hk.Mesh):
    """hk.Mesh（box・hexa・tbox・lathe・cyl・blob・bar・rope・extrude_x/y・hip_roof）に、画像の組と自然の物の貼り方を足す"""

    def __init__(self, name, setname):
        super().__init__(name)
        self.setname = setname
        self.cells, self.sub = SETS[setname]

    def poly(self, pts, cell, uvs=None):
        if self.setname == "plain":
            cell = "plain"
        assert cell in self.cells or cell in self.sub, "%s: 組 %s に %s がない" % (self.name, self.setname, cell)
        f = self.bm.faces.new([self.vert(p) for p in pts])
        sub = (0.0, 0.0, 1.0, 1.0)
        if cell in self.sub:
            cell, sub = self.sub[cell]
        x, y, w, h = self.cells[cell]
        dense = self.setname == "dazaifu" and cell in DENSE and uvs is None
        if uvs is None:
            n = Vector((0, 0, 0))
            for i in range(len(pts)):
                n += Vector(pts[i]).cross(Vector(pts[(i + 1) % len(pts)]))
            ax = max(range(3), key=lambda k: abs(n[k]))
            a, b = [k for k in range(3) if k != ax]
            us, vs = [p[a] for p in pts], [p[b] for p in pts]
            if dense:
                px = DENSE[cell]
                wu = min(w, max(2.0, (max(us) - min(us)) * px))
                wv = min(h, max(2.0, (max(vs) - min(vs)) * px))
                c = [sum(p[k] for p in pts) for k in range(3)]
                hsh = (math.sin(c[0] * 12.9898 + c[1] * 78.233 + c[2] * 37.719) * 43758.5453) % 1.0
                hs2 = (math.sin(c[0] * 39.346 + c[1] * 11.135 + c[2] * 83.155) * 24634.6345) % 1.0
                ou, ov = (w - wu) * hsh, (h - wv) * hs2
                sub = (ou / w, ov / h, (ou + wu) / w, (ov + wv) / h)
            uvs = [((p[a] - min(us)) / max(max(us) - min(us), 1e-6), (p[b] - min(vs)) / max(max(vs) - min(vs), 1e-6)) for p in pts]
        for lp, (u, v) in zip(f.loops, uvs):
            u = sub[0] + (sub[2] - sub[0]) * min(max(u, 0), 1)
            v = sub[1] + (sub[3] - sub[1]) * min(max(v, 0), 1)
            lp[self.uv].uv = ((x + u * w) / 1024, (y + v * h) / 1024)

    # ---------------- このファイルの道具（どれも閉じた形） ----------------
    def prism(self, pts, z0, z1, side, top, bottom=None):
        """上から見た多角形を z0〜z1 にのばす（左まわりにそろえる）"""
        self.cache = {}
        pts = ccw(pts)
        a = [(x, y, z0) for x, y in pts]
        b = [(x, y, z1) for x, y in pts]
        n = len(pts)
        for i in range(n):
            j = (i + 1) % n
            self.poly([a[i], a[j], b[j], b[i]], side, QUAD)
        fan(self, b, top, True)
        fan(self, a, bottom or side, False)

    def gable(self, x0, x1, y0, y1, z0, z1, thick, top, under=None, along="x", sori=0.0, n=4):
        """切妻の屋根の板（along = 棟の向き）"""
        if along == "x":
            half = (y1 - y0) / 2
            prof = [(y + (y0 + y1) / 2, z) for y, z in hk.gable_prof(half, z0, z1, thick, n, sori)]
            self.extrude_x(prof, x0, x1, top, under or top)
        else:
            half = (x1 - x0) / 2
            prof = [(-y + (x0 + x1) / 2, z) for y, z in hk.gable_prof(half, z0, z1, thick, n, sori)]
            prof = list(reversed(prof))
            self.extrude_y(prof, y0, y1, top, under or top)

    def hip(self, x0, x1, y0, y1, z0, z1, ridge, cell, under=None):
        """寄棟の屋根（ridge = 棟の長さの半分。長い向きに棟）"""
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        if (x1 - x0) >= (y1 - y0):
            rx, ry = ridge, 0.02
        else:
            rx, ry = 0.02, ridge
        self.hexa([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                   (cx - rx, cy - ry, z1), (cx + rx, cy - ry, z1), (cx + rx, cy + ry, z1), (cx - rx, cy + ry, z1)], cell, cell, under or cell)

    def dome(self, cx, cy, z0, r, cell, seg=16, rings=6, base=None):
        """半球（下は平ら）"""
        prof = [(r * math.cos(math.pi / 2 * k / rings), z0 + r * math.sin(math.pi / 2 * k / rings)) for k in range(rings)] + [(0.0, z0 + r)]
        self.lathe(cx, cy, [(0.0, z0)] + prof, cell, base or cell, seg)

    def heightfield(self, xs, ys, H, zbot, cell_of, side="soil", bottom="soil"):
        """xs × ys の格子の高さ H[j][i]（j = y の番号）。上の面・まわりのかべ・底の面の閉じた形。cell_of(i, j, z, slope) が上の面の絵"""
        self.cache = {}
        nx, ny = len(xs), len(ys)
        T = [[(xs[i], ys[j], H[j][i]) for i in range(nx)] for j in range(ny)]
        B = [[(xs[i], ys[j], zbot) for i in range(nx)] for j in range(ny)]
        for j in range(ny - 1):
            for i in range(nx - 1):
                zs = (H[j][i], H[j][i + 1], H[j + 1][i + 1], H[j + 1][i])
                dx = xs[i + 1] - xs[i]
                dy = ys[j + 1] - ys[j]
                slope = max(abs(zs[1] - zs[0]) / dx, abs(zs[3] - zs[0]) / dy, abs(zs[2] - zs[3]) / dx, abs(zs[2] - zs[1]) / dy)
                c = cell_of(i, j, sum(zs) / 4, slope)
                # 対角線は、高さの差が小さいほうで切る（尾根と谷がぎざぎざにならない）
                if abs(zs[0] - zs[2]) <= abs(zs[1] - zs[3]):
                    self.poly([T[j][i], T[j][i + 1], T[j + 1][i + 1]], c)
                    self.poly([T[j][i], T[j + 1][i + 1], T[j + 1][i]], c)
                else:
                    self.poly([T[j][i], T[j][i + 1], T[j + 1][i]], c)
                    self.poly([T[j][i + 1], T[j + 1][i + 1], T[j + 1][i]], c)
        ring = [(0, i) for i in range(nx)] + [(j, nx - 1) for j in range(1, ny)] + \
               [(ny - 1, i) for i in range(nx - 2, -1, -1)] + [(j, 0) for j in range(ny - 2, 0, -1)]
        for k in range(len(ring)):
            (j0, i0), (j1, i1) = ring[k], ring[(k + 1) % len(ring)]
            self.poly([B[j0][i0], B[j1][i1], T[j1][i1], T[j0][i0]], side, QUAD)
        # 底: まわりの点を扇でつなぐ（下向き）
        c = (sum(xs) / nx * 0 + (xs[0] + xs[-1]) / 2, (ys[0] + ys[-1]) / 2, zbot)
        pts = [B[j][i] for (j, i) in ring]
        for k in range(len(pts)):
            self.poly([c, pts[(k + 1) % len(pts)], pts[k]], bottom)


def ccw(pts):
    area = sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))
    return list(pts) if area > 0 else list(reversed(pts))


def fan(m, ring, cell, up):
    n = len(ring)
    c = (sum(p[0] for p in ring) / n, sum(p[1] for p in ring) / n, ring[0][2])
    for i in range(n):
        j = (i + 1) % n
        m.poly([c, ring[i], ring[j]] if up else [c, ring[j], ring[i]], cell)


def blob_poly(cx, cy, rx, ry, n, wob, seed):
    out = []
    for k in range(n):
        a = 2 * math.pi * k / n
        r = 1 + wob * math.sin(3 * a + seed) * 0.6 + wob * math.cos(5 * a + 2 * seed) * 0.4
        out.append((cx + rx * r * math.cos(a), cy + ry * r * math.sin(a)))
    return ccw(out)


def rnd(i, k=0):
    """決まった乱数（同じ i なら同じ 0〜1）"""
    return (math.sin(i * 127.1 + k * 311.7) * 43758.5453) % 1.0


# ---------------- 木・人の物（どの場所でも使う） ----------------
def pine(m, x, y, z, s=1.0, lean=0.0, seed=0):
    """松（くねった幹・平たい葉のかたまり 3 段）。m は dazaifu の組"""
    top = (x + lean * s, y + 0.3 * lean * s, z + 2.2 * s)
    m.bar((x, y, z - 0.05), (x + lean * 0.5 * s, y, z + 1.2 * s), 0.22 * s, 0.22 * s, "hiwada")
    m.bar((x + lean * 0.5 * s, y, z + 1.2 * s), top, 0.17 * s, 0.17 * s, "hiwada")
    for k, (dz, r) in enumerate(((1.35, 0.95), (1.85, 0.8), (2.3, 0.55))):
        ox = (rnd(seed, k) - 0.5) * 0.5 * s
        m.blob(x + lean * s * dz / 2.2 + ox, y + (rnd(seed, k + 5) - 0.5) * 0.4 * s, z + dz * s, r * s, r * 0.85 * s, 0.28 * s, "forest", 7, 3)


def tree(m, x, y, z, s=1.0, seed=0, cell="foliage"):
    """広葉樹（幹と葉のかたまり 2 つ）"""
    m.cyl(x, y, 0.13 * s, z - 0.05, z + 1.1 * s, "hiwada", "hiwada", 5)
    m.blob(x, y, z + 1.6 * s, 0.9 * s, 0.85 * s, 0.75 * s, cell, 7, 4)
    m.blob(x + (rnd(seed) - 0.5) * 0.7 * s, y + (rnd(seed, 1) - 0.5) * 0.7 * s, z + 2.1 * s, 0.6 * s, 0.6 * s, 0.5 * s, cell, 6, 3)


def bloom(m, x, y, z, s=1.0, seed=0):
    """さくら・もみじの花と葉のかたまり（plain の組。色は Luau）"""
    m.blob(x, y, z + 1.55 * s, 1.0 * s, 0.95 * s, 0.7 * s, "plain", 7, 4)
    m.blob(x + (rnd(seed) - 0.5) * 0.8 * s, y + (rnd(seed, 1) - 0.5) * 0.8 * s, z + 2.05 * s, 0.65 * s, 0.6 * s, 0.45 * s, "plain", 6, 3)


def trunk(m, x, y, z, s=1.0):
    m.cyl(x, y, 0.12 * s, z - 0.05, z + 1.2 * s, "hiwada", "hiwada", 5)
    m.bar((x, y, z + 0.9 * s), (x + 0.45 * s, y + 0.1 * s, z + 1.45 * s), 0.08 * s, 0.08 * s, "hiwada")
    m.bar((x, y, z + 0.9 * s), (x - 0.4 * s, y - 0.15 * s, z + 1.4 * s), 0.08 * s, 0.08 * s, "hiwada")


def torii(m, x, y, z, w, h, cell="verm", turn=0.0):
    """明神鳥居（正面 = −Y。turn = 90 で正面 +X）。w = 柱の間・h = 高さ"""
    def P(px, py):
        if turn:
            c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
            return (x + px * c - py * s, y + px * s + py * c)
        return (x + px, y + py)
    r = w * 0.07
    for sx in (-w / 2, w / 2):
        cx, cy = P(sx, 0)
        m.cyl(cx, cy, r, z, z + h * 0.9, cell, cell, 8)
        m.cyl(cx, cy, r * 1.5, z, z + h * 0.08, "white" if cell == "verm" else cell, cell, 8)  # 根巻き
    def beam(px0, px1, zz0, zz1, d):
        a, b = P(px0, 0), P(px1, 0)
        m.bar((a[0], a[1], (zz0 + zz1) / 2), (b[0], b[1], (zz0 + zz1) / 2), d, zz1 - zz0, cell)
    beam(-w / 2 - r * 1.5, w / 2 + r * 1.5, z + h * 0.68, z + h * 0.76, r * 1.6)           # 貫
    beam(-w / 2 - w * 0.22, w / 2 + w * 0.22, z + h * 0.88, z + h * 0.96, r * 2.2)          # 島木
    a, b = P(-w / 2 - w * 0.3, 0), P(w / 2 + w * 0.3, 0)
    m.bar((a[0], a[1], z + h * 1.02), (b[0], b[1], z + h * 1.02), r * 2.4, h * 0.07, "kawara" if cell == "verm" else cell)  # 笠木


def person_bench(m, x, y, z, along_x=True, cell="wood"):
    if along_x:
        m.box(x - 0.6, x + 0.6, y - 0.18, y + 0.18, z + 0.32, z + 0.4, cell)
        for px in (x - 0.5, x + 0.5):
            m.box(px - 0.05, px + 0.05, y - 0.15, y + 0.15, z, z + 0.32, "metal" if "metal" in SETS[m.setname][0] else cell)
    else:
        m.box(x - 0.18, x + 0.18, y - 0.6, y + 0.6, z + 0.32, z + 0.4, cell)


def fence(m, pts, z, h, cell, post_every=1.6, w=0.06):
    """柵（柱と横木 2 本）"""
    for a, b in zip(pts, pts[1:]):
        L = math.dist(a, b)
        n = max(1, int(L / post_every))
        for k in range(n + 1):
            t = k / n
            px, py = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            m.box(px - w, px + w, py - w, py + w, z, z + h, cell)
        for hz in (h * 0.45, h * 0.9):
            m.bar((a[0], a[1], z + hz), (b[0], b[1], z + hz), w * 0.9, w * 0.9, cell)


def shrine_hall(m, x, y, z, w, d, h, cell_wall="honden", roof="kawara", turn=False, posts="verm", deck="wood"):
    """神社の拝殿のよくある形（石の基だん・縁・柱・かべ・入母屋ふうの屋根・向拝の小屋根）。正面 −Y"""
    m.box(x - w / 2 - 0.35, x + w / 2 + 0.35, y - d / 2 - 0.35, y + d / 2 + 0.35, z, z + 0.3, "stone", "stone")
    m.box(x - w / 2 - 0.15, x + w / 2 + 0.15, y - d / 2 - 0.15, y + d / 2 + 0.15, z + 0.3, z + 0.42, deck, deck)
    m.box(x - w / 2 + 0.12, x + w / 2 - 0.12, y - d / 2 + 0.12, y + d / 2 - 0.12, z + 0.42, z + h, cell_wall, "white", front="renji")
    for k in range(5):
        px = x - w / 2 + 0.05 + (w - 0.1) * k / 4
        m.box(px - 0.08, px + 0.08, y - d / 2 - 0.02, y - d / 2 + 0.14, z + 0.42, z + h, posts)
    m.box(x - w / 2, x + w / 2, y - d / 2 - 0.05, y - d / 2 + 0.16, z + h - 0.2, z + h, posts)
    m.hip_roof(x, y, w / 2 + 0.75, d / 2 + 0.75, w * 0.18, z + h, z + h + h * 0.75, 0.12, roof, "wood", "wood", lift=0.18)
    # 向拝（正面の小屋根と柱 2 本）
    m.box(x - w * 0.22 - 0.07, x - w * 0.22 + 0.07, y - d / 2 - 1.1, y - d / 2 - 0.96, z + 0.3, z + h * 0.92, posts)
    m.box(x + w * 0.22 - 0.07, x + w * 0.22 + 0.07, y - d / 2 - 1.1, y - d / 2 - 0.96, z + 0.3, z + h * 0.92, posts)
    m.gable(x - w * 0.3, x + w * 0.3, y - d / 2 - 1.35, y - d / 2 + 0.2, z + h * 0.9, z + h * 1.2, 0.1, roof, "wood", along="y", sori=0.08)


def lantern(m, x, y, z, s=1.0):
    """石の灯ろう"""
    m.box(x - 0.2 * s, x + 0.2 * s, y - 0.2 * s, y + 0.2 * s, z, z + 0.12 * s, "stone")
    m.cyl(x, y, 0.08 * s, z + 0.12 * s, z + 0.55 * s, "stone", "stone", 6)
    m.box(x - 0.16 * s, x + 0.16 * s, y - 0.16 * s, y + 0.16 * s, z + 0.55 * s, z + 0.8 * s, "stone")
    m.tbox(x, y, 0.5 * s, 0.5 * s, 0.08 * s, 0.08 * s, z + 0.8 * s, z + 1.0 * s, "stone")


def steps(m, x0, x1, y0, y1, z0, z1, n, cell="stone", up="+y"):
    """石段（n 段。up = 上る向き）"""
    for k in range(n):
        t0, t1 = k / n, (k + 1) / n
        zz = z0 + (z1 - z0) * (k + 1) / n
        if up == "+y":
            m.box(x0, x1, y0 + (y1 - y0) * t0, y1, z0 if k == 0 else z0 + (z1 - z0) * k / n - 0.001, zz, cell, cell)
        else:
            m.box(x0 + (x1 - x0) * t0, x1, y0, y1, z0 if k == 0 else z0 + (z1 - z0) * k / n - 0.001, zz, cell, cell)


def boat(m, x, y, z, L, W, H, hull="white", cabin="glass", along="x"):
    """小さな船（船体はとがった前・平らなうしろ・上に操だい）"""
    if along == "x":
        pts = [(x - L / 2, y - W / 2), (x + L * 0.25, y - W / 2), (x + L / 2, y), (x + L * 0.25, y + W / 2), (x - L / 2, y + W / 2)]
    else:
        pts = [(x - W / 2, y - L / 2), (x + W / 2, y - L / 2), (x + W / 2, y + L * 0.25), (x, y + L / 2), (x - W / 2, y + L * 0.25)]
    m.prism(pts, z, z + H, hull, hull)
    if along == "x":
        m.box(x - L * 0.3, x + L * 0.05, y - W * 0.32, y + W * 0.32, z + H, z + H * 2.0, "white", "white", front=cabin)
    else:
        m.box(x - W * 0.32, x + W * 0.32, y - L * 0.3, y + L * 0.05, z + H, z + H * 2.0, "white", "white", front=cabin)


# ---------------- 標高の格子（dem_west.json） ----------------
DEM = json.load(open(os.path.join(DOC, "west", "dem_west.json"), encoding="utf-8"))["areas"]


def dem_sample(name, u, v):
    """u = 西 0 → 東 1・v = 南 0 → 北 1 の、なめらかな標高 m（線形）"""
    g = DEM[name]["grid"]
    ny, nx = len(g), len(g[0])
    fx = min(max(u, 0), 1) * (nx - 1)
    fy = (1 - min(max(v, 0), 1)) * (ny - 1)
    i, j = min(int(fx), nx - 2), min(int(fy), ny - 2)
    tx, ty = fx - i, fy - j
    a = g[j][i] * (1 - tx) + g[j][i + 1] * tx
    b = g[j + 1][i] * (1 - tx) + g[j + 1][i + 1] * tx
    return a * (1 - ty) + b * ty


def terrain_grid(name, W, D, nx, ny, zscale, edge=0.18, sea=False, base=None, crop=(0, 1, 0, 1), smooth=1):
    """標高の格子を W × D studs（基準点 = まん中）・nx × ny 点にする。
    山: base（m）を引いて、まわり edge の幅で 0 へなだらかに下げる。島: 海（0 m 以下）は −2（海の底）へ"""
    u0, u1, v0, v1 = crop
    xs = [-W / 2 + W * i / (nx - 1) for i in range(nx)]
    ys = [-D / 2 + D * j / (ny - 1) for j in range(ny)]
    H = []
    for j in range(ny):
        row = []
        for i in range(nx):
            u = u0 + (u1 - u0) * i / (nx - 1)
            v = v0 + (v1 - v0) * j / (ny - 1)
            # 小さな山ひだがぎざぎざに見えないよう、まわりの 5 点の平均
            du, dv = (u1 - u0) / (nx - 1) * 0.5 * smooth, (v1 - v0) / (ny - 1) * 0.5 * smooth
            hm = (dem_sample(name, u, v) * 2 + dem_sample(name, u - du, v) + dem_sample(name, u + du, v)
                  + dem_sample(name, u, v - dv) + dem_sample(name, u, v + dv)) / 6
            if sea:
                z = hm * zscale if hm > 0.5 else -2.0
                if hm > 0.5:
                    z = max(z, 0.25)
            else:
                z = max(hm - (base or 0.0), 0.0) * zscale
                e = min(i / (nx - 1), 1 - i / (nx - 1), j / (ny - 1), 1 - j / (ny - 1)) / edge
                e = min(max(e, 0.0), 1.0)
                z *= e * e * (3 - 2 * e)
            row.append(z)
        H.append(row)
    if sea:  # まわりのいちばん外は必ず海の底（島のふちがかべにならない）
        for j in range(ny):
            for i in range(nx):
                if i in (0, nx - 1) or j in (0, ny - 1):
                    H[j][i] = -2.0
    return xs, ys, H


def hf_z(xs, ys, H, x, y):
    """格子の高さ（線形）。物を地面に置くとき"""
    fx = (x - xs[0]) / (xs[-1] - xs[0]) * (len(xs) - 1)
    fy = (y - ys[0]) / (ys[-1] - ys[0]) * (len(ys) - 1)
    i, j = min(max(int(fx), 0), len(xs) - 2), min(max(int(fy), 0), len(ys) - 2)
    tx, ty = min(max(fx - i, 0), 1), min(max(fy - j, 0), 1)
    a = H[j][i] * (1 - tx) + H[j][i + 1] * tx
    b = H[j + 1][i] * (1 - tx) + H[j + 1][i + 1] * tx
    return a * (1 - ty) + b * ty


def flatten(xs, ys, H, cx, cy, r, z, soft=1.5):
    """(cx, cy) の半径 r を高さ z の平らに（建物の台・広場）"""
    for j, y in enumerate(ys):
        for i, x in enumerate(xs):
            d = math.hypot(x - cx, y - cy)
            if d <= r:
                H[j][i] = z
            elif d <= r + soft:
                t = (d - r) / soft
                H[j][i] = z * (1 - t) + H[j][i] * t


def grid_from(W, D, nx, ny, f):
    """式 f(x, y) の高さの格子（まん中が基準点）"""
    xs = [-W / 2 + W * i / (nx - 1) for i in range(nx)]
    ys = [-D / 2 + D * j / (ny - 1) for j in range(ny)]
    return xs, ys, [[f(x, y) for x in xs] for y in ys]


def edge_fade(xs, ys, H, edge=0.12, floor=0.0):
    nx, ny = len(xs), len(ys)
    for j in range(ny):
        for i in range(nx):
            e = min(i / (nx - 1), 1 - i / (nx - 1), j / (ny - 1), 1 - j / (ny - 1)) / edge
            e = min(max(e, 0.0), 1.0)
            H[j][i] = floor + (H[j][i] - floor) * e * e * (3 - 2 * e)


# ---------------- 当たり（Town13Colliders.json と同じ書き方。x = 横・y = 高さ・z = Blender の Y） ----------------
def cbox(x0, x1, y0, y1, h0, h1, yaw=0.0):
    d = {"k": "box", "x": [round(x0, 3), round(x1, 3)], "y": [round(h0, 3), round(h1, 3)], "z": [round(y0, 3), round(y1, 3)]}
    if yaw:
        d["yaw"] = yaw
    return d


def ccyl(x, y, h0, h1, d):
    return {"k": "cyl", "at": [round(x, 3), round(y, 3)], "y": [round(h0, 3), round(h1, 3)], "d": round(d, 3)}


def cramp(a, b, w, t=0.6):
    """a・b = (x, y, 高さ) の上の面（Blender の座標）"""
    return {"k": "ramp", "a": [round(a[0], 3), round(a[2], 3), round(a[1], 3)], "b": [round(b[0], 3), round(b[2], 3), round(b[1], 3)],
            "w": round(w, 3), "t": t}


def tier_colliders(xs, ys, H, fracs, zmin=0.0, inset=0.85):
    """山・島の当たり: 高さの割合ごとに、その高さより上の所と同じ広さ・同じまん中の円柱（ケーキの段）。上の面は見た目より少し内側"""
    top = max(max(r) for r in H)
    dx = (xs[-1] - xs[0]) / (len(xs) - 1)
    dy = (ys[-1] - ys[0]) / (len(ys) - 1)
    out, prev = [], zmin
    for f in fracs:
        lv = zmin + (top - zmin) * f
        pts = [(xs[i], ys[j]) for j in range(len(ys)) for i in range(len(xs)) if H[j][i] >= lv]
        if not pts:
            break
        cx = sum(p[0] for p in pts) / len(pts)
        cy = sum(p[1] for p in pts) / len(pts)
        r = math.sqrt(len(pts) * dx * dy / math.pi) * inset
        out.append(ccyl(cx, cy, prev, lv, 2 * r))
        prev = lv
    return out


# =====================================================================================================
#  25 か所。各関数は {"parts": {名前の後ろ: Mesh}, "col": [当たり], "size": (W, D), "note": 文}
# =====================================================================================================
REG = {}


def place(fn):
    REG["lm_" + fn.__name__] = fn
    return fn


def forest_cell(z, slope, hi):
    """山はだの絵: 急な所は岩・てっぺんの平らな所は草・高い所は明るい森・下は濃い森"""
    if slope > 9.0:  # 森の山なので、岩はほぼ出さない（縮めた山は急になるため）
        return "rockn"
    if z > hi * 0.94 and slope < 0.45:
        return "grass"
    return "forest" if (z / max(hi, 1e-6)) > 0.82 else "foliage"


def forest_clumps(m, xs, ys, H, n, seed, zmin=0.3, s=1.0, cells=("foliage", "forest")):
    """山はだの上の木のかたまり（低い玉）。尾根・谷に木がある感じ"""
    hi = max(max(r) for r in H)
    k, tries = 0, 0
    while k < n and tries < n * 20:
        tries += 1
        x = xs[0] + (xs[-1] - xs[0]) * (0.08 + 0.84 * rnd(seed + tries, 1))
        y = ys[0] + (ys[-1] - ys[0]) * (0.08 + 0.84 * rnd(seed + tries, 2))
        z = hf_z(xs, ys, H, x, y)
        if z < zmin or z > hi * 0.93:
            continue
        r = (1.3 + 1.0 * rnd(seed + tries, 3)) * s
        m.blob(x, y, z + 0.2, r, r * 0.85, r * 0.55, cells[k % len(cells)], 6, 3, flat=0.6)
        k += 1


# ======================================== 南区・城南区 ========================================
@place
def aburayama():
    """油山（597 m）。標高の格子をそのまま縮めた山はだ・北の尾根の展望台・山頂の広場・ふもとの森の家"""
    a = Mesh("lm_aburayama", "dazaifu")
    W, D = 88.0, 84.0
    xs, ys, H = terrain_grid("aburayama", W, D, 34, 32, VK, edge=0.16, base=45.0)
    hi = max(max(r) for r in H)
    # 山頂の広場と、北の尾根の展望台（実物は北の中腹の展望台から市の町と海が見える）
    pk = max(((x, y) for y in ys for x in xs), key=lambda p: hf_z(xs, ys, H, *p))
    deck = (pk[0] - 2.0, pk[1] + 14.0)
    dz = hf_z(xs, ys, H, *deck)
    flatten(xs, ys, H, deck[0], deck[1], 3.0, dz)
    flatten(xs, ys, H, pk[0], pk[1], 2.2, hf_z(xs, ys, H, *pk))
    a.heightfield(xs, ys, H, -0.5, lambda i, j, z, s: forest_cell(z, s, hi))
    forest_clumps(a, xs, ys, H, 34, 11)
    # 展望台（コンクリートの 2 階の台・手すり・屋根）
    x, y = deck
    a.box(x - 1.6, x + 1.6, y - 1.2, y + 1.2, dz - 0.6, dz + 0.15, "stone", "stone")
    for px in (x - 1.3, x + 1.3):
        for py in (y - 0.9, y + 0.9):
            a.box(px - 0.12, px + 0.12, py - 0.12, py + 0.12, dz + 0.15, dz + 1.25, "stone")
    a.box(x - 1.5, x + 1.5, y - 1.1, y + 1.1, dz + 1.25, dz + 1.4, "stone", "stone")
    a.box(x - 1.5, x + 1.5, y - 1.1, y - 1.02, dz + 1.4, dz + 1.75, "metal")
    a.gable(x - 1.8, x + 1.8, y - 1.4, y + 1.4, dz + 2.4, dz + 3.0, 0.1, "kawara", "wood")
    for px in (x - 1.4, x + 1.4):
        a.box(px - 0.08, px + 0.08, y - 0.08, y + 0.08, dz + 1.4, dz + 2.4, "hiwada")
    # 山頂の目じるしの石と小さな祠
    px, py = pk
    pz = hf_z(xs, ys, H, px, py)
    a.box(px - 0.25, px + 0.25, py - 0.25, py + 0.25, pz - 0.2, pz + 0.9, "stone")
    a.box(px + 0.8, px + 1.6, py - 0.4, py + 0.4, pz - 0.2, pz + 0.6, "wood", "wood")
    a.gable(px + 0.65, px + 1.75, py - 0.55, py + 0.55, pz + 0.6, pz + 1.0, 0.06, "kawara")
    # ふもと（北）の森の家と駐車場の広場
    fx, fy = 0.0, -D / 2 + 9.0
    fz = hf_z(xs, ys, H, fx, fy)
    a.box(fx - 3.0, fx + 3.0, fy - 2.0, fy + 2.0, fz - 0.6, fz + 1.2, "wood", "wood")
    a.gable(fx - 3.4, fx + 3.4, fy - 2.4, fy + 2.4, fz + 1.2, fz + 2.2, 0.1, "kawara", "wood")
    col = tier_colliders(xs, ys, H, (0.18, 0.4, 0.62, 0.82, 0.96))
    col.append(cbox(x - 1.6, x + 1.6, y - 1.2, y + 1.2, dz - 0.6, dz + 1.4))
    return {"parts": {"": a}, "col": col, "size": (W, D),
            "note": "標高 586 m（格子）→ %.1f studs。展望台 (%.1f, %.1f, %.1f)" % (hi, x, y, dz + 1.4)}


@place
def bokujo():
    """油山の牧場: なだらかな牧草の丘・赤い屋根の牛舎・白いサイロ・木の柵・牛と羊・ソフトクリームの売店"""
    a = Mesh("lm_bokujo", "dazaifu")
    W, D = 46.0, 36.0
    xs, ys, H = grid_from(W, D, 24, 19, lambda x, y: 2.6 + 1.8 * math.sin(x * 0.11 + 0.6) * math.cos(y * 0.13) + 1.2 * math.sin(y * 0.09 + x * 0.04))
    edge_fade(xs, ys, H, 0.14)
    flatten(xs, ys, H, -10.0, 6.0, 7.0, 2.4)  # 牛舎の台
    flatten(xs, ys, H, 12.0, -10.0, 4.0, 1.4)  # 売店の台
    a.heightfield(xs, ys, H, -0.5, lambda i, j, z, s: "soil" if s > 0.5 else "grass")
    # 牛舎（長い切妻・赤い屋根・白いかべ・こい色の板の腰）
    bx, by, bz = -10.0, 6.0, 2.4
    a.box(bx - 5.0, bx + 5.0, by - 2.2, by + 2.2, bz - 0.4, bz + 0.6, "wood", "wood")
    a.box(bx - 5.0, bx + 5.0, by - 2.2, by + 2.2, bz + 0.6, bz + 2.0, "white", "white")
    for k in range(6):
        px = bx - 4.2 + k * 1.68
        a.box(px - 0.35, px + 0.35, by - 2.25, by - 2.15, bz + 1.0, bz + 1.5, "glass")
    a.box(bx - 0.8, bx + 0.8, by - 2.28, by - 2.2, bz - 0.2, bz + 1.5, "wood")  # 入口の戸
    a.gable(bx - 5.4, bx + 5.4, by - 2.8, by + 2.8, bz + 2.0, bz + 3.6, 0.14, "verm", "wood", sori=0.0)
    # サイロ（白い円柱・丸い屋根）
    a.cyl(bx + 6.4, by + 1.0, 1.1, bz - 0.4, bz + 5.0, "white", "white", 12)
    a.dome(bx + 6.4, by + 1.0, bz + 5.0, 1.15, "verm", 12, 4)
    # 売店（小さな小屋・ひさし）
    sx, sy, sz = 12.0, -10.0, 1.4
    a.box(sx - 2.0, sx + 2.0, sy - 1.4, sy + 1.4, sz - 0.4, sz + 1.5, "white", "white", front="shopfront")
    a.gable(sx - 2.3, sx + 2.3, sy - 1.8, sy + 1.7, sz + 1.5, sz + 2.3, 0.1, "verm", "wood")
    # 柵（放牧場）
    pts = [(-2.0, -14.0), (8.0, -4.0), (16.0, 2.0), (18.0, 12.0), (4.0, 14.0), (-2.0, -2.0)]
    pts3 = [(p[0], p[1]) for p in pts] + [pts[0]]
    for a0, b0 in zip(pts3, pts3[1:]):
        za = hf_z(xs, ys, H, *a0)
        zb = hf_z(xs, ys, H, *b0)
        fence(a, [a0, b0], min(za, zb) - 0.1, 0.9 + abs(za - zb), "wood", 2.4)
    # 牛（白い体にこい色のもよう）と羊
    for k, (cx, cy, yaw) in enumerate(((4.0, 2.0, 0.3), (8.0, 6.0, 1.8), (11.0, 9.5, 0.9), (6.5, -4.0, 2.6), (13.0, 4.0, 1.2))):
        cz = hf_z(xs, ys, H, cx, cy)
        c, s = math.cos(yaw), math.sin(yaw)
        R = lambda u, v: (cx + u * c - v * s, cy + u * s + v * c)
        a.blob(cx, cy, cz + 0.75, 0.85 * abs(c) + 0.38 * abs(s), 0.85 * abs(s) + 0.38 * abs(c), 0.36, "white", 7, 3)
        hx, hy = R(0.95, 0)
        a.blob(hx, hy, cz + 0.85, 0.24, 0.24, 0.22, "white", 6, 3)
        sx_, sy_ = R(-0.2, 0.15)
        a.blob(sx_, sy_, cz + 0.98, 0.3, 0.3, 0.14, "kawara", 6, 2)  # 黒いもよう
        for u, v in ((0.55, 0.22), (0.55, -0.22), (-0.55, 0.22), (-0.55, -0.22)):
            lx, ly = R(u, v)
            a.box(lx - 0.07, lx + 0.07, ly - 0.07, ly + 0.07, cz - 0.1, cz + 0.5, "white")
    for k, (cx, cy) in enumerate(((-16.0, -8.0), (-14.5, -10.0), (-17.5, -11.5), (-12.5, -7.0))):
        cz = hf_z(xs, ys, H, cx, cy)
        a.blob(cx, cy, cz + 0.5, 0.5, 0.36, 0.3, "white", 6, 3)
        a.blob(cx + 0.5, cy, cz + 0.6, 0.16, 0.14, 0.15, "kawara", 5, 2)
    for k, (tx, ty) in enumerate(((-20.0, 12.0), (-16.0, 14.0), (20.0, -14.0), (-21.0, -3.0), (19.0, 14.0))):
        tree(a, tx, ty, hf_z(xs, ys, H, tx, ty), 1.3, k)
    col = [cbox(-W / 2 + 4, W / 2 - 4, -D / 2 + 4, D / 2 - 4, 0.0, 1.6),
           cbox(bx - 5.0, bx + 5.0, by - 2.2, by + 2.2, 0.0, bz + 2.0),
           {"k": "prism", "at": [bx, by], "y": [bz + 2.0, bz + 3.6], "half": 2.8, "depth": 10.8, "yaw": 90},
           ccyl(bx + 6.4, by + 1.0, 0.0, bz + 5.0, 2.2),
           cbox(sx - 2.0, sx + 2.0, sy - 1.4, sy + 1.4, 0.0, sz + 1.5)]
    return {"parts": {"": a}, "col": col, "size": (W, D), "note": "丘は 1.6 の板を歩く所にした（見た目は 0.8〜4.4）"}


@place
def hanahata():
    """花畑園芸公園: ゆるい坂の段々の花畑（色の帯）・ガラスの温室・丸太の家・芝生の広場"""
    a = Mesh("lm_hanahata_a", "dazaifu")
    b = Mesh("lm_hanahata_b", "plain")
    W, D = 40.0, 32.0
    # 南（奥 +Y）が少し高い坂
    xs, ys, H = grid_from(W, D, 21, 17, lambda x, y: max(0.0, (y + 6) * 0.12) + 0.3 * math.sin(x * 0.2))
    edge_fade(xs, ys, H, 0.1)
    a.heightfield(xs, ys, H, -0.5, lambda i, j, z, s: "grass")
    # 段々の花の帯（赤・黄・白は dazaifu・ピンク／むらさきは plain）
    cells = ["verm", "gold", "white", None, "verm", None, "gold", "white", None]
    for k in range(9):
        y0 = -2.0 + k * 1.7
        for xs0, xs1 in ((-17.0, -6.0), (-4.0, 8.0)):
            z0 = hf_z(xs, ys, H, (xs0 + xs1) / 2, y0 + 0.6)
            a.box(xs0, xs1, y0, y0 + 1.2, z0 - 0.3, z0 + 0.12, "soil", "soil")
            m = a if cells[k] else b
            m.box(xs0 + 0.1, xs1 - 0.1, y0 + 0.1, y0 + 1.1, z0 + 0.12, z0 + 0.42, cells[k] or "plain", cells[k] or "plain")
    # ガラスの温室（かまぼこの屋根を段で）
    gx, gy = 13.5, 4.0
    gz = hf_z(xs, ys, H, gx, gy)
    a.box(gx - 3.2, gx + 3.2, gy - 5.0, gy + 5.0, gz - 0.4, gz + 0.2, "stone", "stone")
    poly = [(-3.0, gz + 0.2)] + [(-3.0 * math.cos(math.pi * k / 6), gz + 1.6 + 1.8 * math.sin(math.pi * k / 6)) for k in range(7)] + [(3.0, gz + 0.2)]
    a.extrude_y([(gx + p[0], p[1]) for p in poly], gy - 4.8, gy + 4.8, "glass", "glass")
    for k in range(7):
        yy = gy - 4.8 + k * 1.6
        a.box(gx - 3.05, gx + 3.05, yy - 0.05, yy + 0.05, gz + 0.2, gz + 0.4, "metal")
    # 丸太の家（休けい所）
    lx, ly = -12.0, -11.0
    lz = hf_z(xs, ys, H, lx, ly)
    for k in range(6):
        zz = lz - 0.2 + k * 0.32
        a.box(lx - 2.6, lx + 2.6, ly - 1.9, ly - 1.6, zz, zz + 0.3, "hiwada")
        a.box(lx - 2.6, lx + 2.6, ly + 1.6, ly + 1.9, zz, zz + 0.3, "hiwada")
        a.box(lx - 2.6, lx - 2.3, ly - 1.6, ly + 1.6, zz + 0.16, zz + 0.46, "hiwada")
        a.box(lx + 2.3, lx + 2.6, ly - 1.6, ly + 1.6, zz + 0.16, zz + 0.46, "hiwada")
    a.gable(lx - 3.0, lx + 3.0, ly - 2.4, ly + 2.4, lz + 1.75, lz + 2.9, 0.12, "kawara", "wood")
    # 芝生の広場の木とベンチ
    for k, (tx, ty) in enumerate(((-17.0, -14.0), (0.0, -13.5), (6.0, -12.0), (17.0, -12.0), (-18.0, 12.0), (18.0, 13.0))):
        tree(a, tx, ty, hf_z(xs, ys, H, tx, ty), 1.2, k)
    for bx in (-4.0, 2.0):
        person_bench(a, bx, -9.0, hf_z(xs, ys, H, bx, -9.0) - 0.05)
    col = [cbox(-W / 2 + 3, W / 2 - 3, -D / 2 + 3, -3.0, 0.0, 0.3),
           cramp((0.0, -3.0, 0.3), (0.0, D / 2 - 3, 2.1), W - 6, 1.2),
           cbox(gx - 3.0, gx + 3.0, gy - 4.8, gy + 4.8, 0.0, gz + 3.4),
           cbox(lx - 2.6, lx + 2.6, ly - 1.9, ly + 1.9, 0.0, lz + 2.4)]
    return {"parts": {"_a": a, "_b": b}, "col": col, "size": (W, D), "note": "_b は花の色（ピンク・むらさき）。Luau で色を付ける"}


@place
def hibaru():
    """桧原桜: 池（桧原池）と、池のほとりの道にならぶさくらの木"""
    a = Mesh("lm_hibaru_a", "dazaifu")
    w = Mesh("lm_hibaru_b", "hakata")
    s = Mesh("lm_hibaru_c", "plain")
    W, D = 40.0, 28.0
    pond = blob_poly(2.0, 3.0, 14.0, 8.0, 18, 0.09, 1.3)
    # 地面（池の所は 0.6 下げた入れ物）
    xs, ys, H = grid_from(W, D, 25, 18, lambda x, y: 0.0)

    def inside(px, py):
        c = False
        for i in range(len(pond)):
            x1, y1 = pond[i]
            x2, y2 = pond[(i + 1) % len(pond)]
            if (y1 > py) != (y2 > py) and px < (x2 - x1) * (py - y1) / (y2 - y1) + x1:
                c = not c
        return c
    for j, y in enumerate(ys):
        for i, x in enumerate(xs):
            if inside(x, y):
                H[j][i] = -0.7
    a.heightfield(xs, ys, H, -1.0, lambda i, j, z, sl: "soil" if sl > 0.2 or z < -0.1 else "grass")
    w.prism(pond, -0.9, -0.25, "water", "water")
    # 池の北（手前）の道（土の道・石の縁）と、道ぞいのさくら
    a.box(-W / 2 + 1, W / 2 - 1, -12.6, -10.2, -0.02, 0.06, "gravel", "gravel")
    for k in range(9):
        tx = -16.0 + k * 4.0
        for ty in (-13.4, -9.4):
            if ty == -9.4 and abs(tx - 2) > 12:
                continue
            trunk(a, tx + (rnd(k, ty) - 0.5) * 0.6, ty, 0.0, 1.25)
            bloom(s, tx + (rnd(k, ty) - 0.5) * 0.6, ty, 0.0, 1.25, k)
    # 池の南のほとりにもさくらと松
    for k, tx in enumerate((-10.0, -4.0, 4.0, 10.0)):
        trunk(a, tx, 12.4, 0.0, 1.1)
        bloom(s, tx, 12.4, 0.0, 1.1, k + 20)
    pine(a, 16.5, 9.0, 0.0, 1.2, 0.3, 3)
    pine(a, -16.0, 8.0, 0.0, 1.1, -0.3, 4)
    # 歌の札を下げる木の台（字なし）と、ベンチ
    a.box(-1.0, 1.0, -9.9, -9.7, 0.0, 1.0, "wood")
    a.box(-1.1, 1.1, -9.95, -9.65, 1.0, 1.1, "kawara")
    for bx in (-8.0, 8.0):
        person_bench(a, bx, -9.2, 0.0)
    col = [cbox(-W / 2, W / 2, -D / 2, -8.6, -0.5, 0.0), cbox(-W / 2, W / 2, 11.6, D / 2, -0.5, 0.0),
           cbox(-W / 2, -13.0, -8.6, 11.6, -0.5, 0.0), cbox(17.0, W / 2, -8.6, 11.6, -0.5, 0.0)]
    return {"parts": {"_a": a, "_b": w, "_c": s}, "col": col, "size": (W, D),
            "note": "_b は池の水（hakata の water）。_c はさくらの花（plain・Season_Sakura と同じ色の付け方にするとよい）"}


@place
def seinanmori():
    """西南杜の湖畔公園: ため池の湖・木道・芝生の丘・大きな遊具（高い塔・すべり台・ネット）"""
    a = Mesh("lm_seinanmori_a", "dazaifu")
    w = Mesh("lm_seinanmori_b", "hakata")
    W, D = 46.0, 38.0
    lake = blob_poly(-8.0, 6.0, 12.0, 9.0, 18, 0.12, 0.4)
    xs, ys, H = grid_from(W, D, 25, 21, lambda x, y: 0.9 + 0.7 * math.sin(x * 0.15) * math.cos(y * 0.18) + 0.03 * y)
    edge_fade(xs, ys, H, 0.12)

    def inside(px, py, poly):
        c = False
        for i in range(len(poly)):
            x1, y1 = poly[i]
            x2, y2 = poly[(i + 1) % len(poly)]
            if (y1 > py) != (y2 > py) and px < (x2 - x1) * (py - y1) / (y2 - y1) + x1:
                c = not c
        return c
    for j, y in enumerate(ys):
        for i, x in enumerate(xs):
            if inside(x, y, hk_grow(lake, 1.2)):
                H[j][i] = -0.8
    flatten(xs, ys, H, 12.0, -4.0, 6.0, 1.2)  # 遊具の広場
    a.heightfield(xs, ys, H, -1.2, lambda i, j, z, s: "soil" if z < 0.0 or s > 0.6 else "grass")
    w.prism(lake, -1.0, -0.3, "water", "water")
    # 木道（湖の東のふちをまわる板の道）
    for k in range(7):
        t0, t1 = -0.9 + k * 0.32, -0.9 + (k + 1) * 0.32
        p0 = (-8.0 + 13.6 * math.cos(t0), 6.0 + 10.4 * math.sin(t0))
        p1 = (-8.0 + 13.6 * math.cos(t1), 6.0 + 10.4 * math.sin(t1))
        a.bar((p0[0], p0[1], 0.25), (p1[0], p1[1], 0.25), 1.2, 0.12, "wood")
        a.box(p0[0] - 0.08, p0[0] + 0.08, p0[1] - 0.08, p0[1] + 0.08, -1.0, 0.2, "hiwada")
    # 遊具（高い塔 2 つ・つなぐ橋・らせんのすべり台・まっすぐのすべり台・ネット）
    px, py, pz = 12.0, -4.0, 1.2
    for (tx, ty, th) in ((px - 3.0, py, 5.0), (px + 3.0, py + 1.0, 4.0)):
        for ox in (-0.9, 0.9):
            for oy in (-0.9, 0.9):
                a.box(tx + ox - 0.1, tx + ox + 0.1, ty + oy - 0.1, ty + oy + 0.1, pz, pz + th, "metal")
        a.box(tx - 1.0, tx + 1.0, ty - 1.0, ty + 1.0, pz + th - 1.6, pz + th - 1.4, "wood", "wood")
        a.tbox(tx, ty, 2.4, 2.4, 0.1, 0.1, pz + th, pz + th + 1.4, "verm")
    a.bar((px - 2.0, py, pz + 3.5), (px + 2.0, py + 1.0, pz + 2.5), 0.9, 0.15, "wood")
    for k in range(10):  # らせんのすべり台
        t0, t1 = k * 0.7, (k + 1) * 0.7
        z0, z1 = pz + 3.4 - k * 0.32, pz + 3.4 - (k + 1) * 0.32
        a.bar((px - 3.0 + 1.6 * math.cos(t0), py + 1.6 * math.sin(t0), z0), (px - 3.0 + 1.6 * math.cos(t1), py + 1.6 * math.sin(t1), z1), 0.7, 0.12, "gold")
    a.bar((px + 4.0, py + 1.0, pz + 2.5), (px + 8.5, py + 1.0, pz + 0.15), 0.8, 0.12, "verm")  # まっすぐのすべり台
    for k in range(5):  # ネット（ななめの綱）
        a.bar((px - 1.0 + k * 0.5, py - 4.0, pz), (px - 1.0 + k * 0.5, py - 1.0, pz + 3.4), 0.05, 0.05, "white")
        a.bar((px - 1.0, py - 4.0 + k * 0.75, pz + k * 0.85 * 0 + 0.0), (px + 1.0, py - 4.0 + k * 0.75, pz + k * 0.85), 0.05, 0.05, "white")
    for k, (tx, ty) in enumerate(((18.0, 12.0), (14.0, 15.0), (20.0, -15.0), (-20.0, -14.0), (6.0, 14.0), (-21.0, 15.0), (2.0, -15.0))):
        tree(a, tx, ty, hf_z(xs, ys, H, tx, ty), 1.4, k)
    col = [cbox(4.0, W / 2 - 2, -D / 2 + 2, D / 2 - 2, 0.0, 1.2), cbox(-W / 2 + 2, 4.0, -D / 2 + 2, -4.5, 0.0, 1.0),
           cbox(px - 4.0, px - 2.0, py - 1.0, py + 1.0, pz, pz + 3.6), cbox(px + 2.0, px + 4.0, py, py + 2.0, pz, pz + 2.6),
           cramp((px + 4.0, py + 1.0, pz + 2.5), (px + 8.5, py + 1.0, pz + 0.15), 0.8, 0.3)]
    return {"parts": {"_a": a, "_b": w}, "col": col, "size": (W, D), "note": "_b は湖の水"}


def hk_grow(pts, d):
    cx = sum(p[0] for p in pts) / len(pts)
    cy = sum(p[1] for p in pts) / len(pts)
    out = []
    for x, y in pts:
        v = Vector((x - cx, y - cy))
        L = v.length
        out.append((x + v.x / L * d, y + v.y / L * d))
    return out


# ======================================== 早良区 ========================================
def windows_band(m, x0, x1, y, z0, z1, n, cell="glass", face=-1, depth=0.06):
    """かべの面 y に、横にならぶ窓（face = −1 なら −Y を向く）"""
    w = (x1 - x0) / n
    for k in range(n):
        a = x0 + w * k + w * 0.12
        b = x0 + w * (k + 1) - w * 0.12
        if face < 0:
            m.box(a, b, y - depth, y + 0.01, z0, z1, cell)
        else:
            m.box(a, b, y - 0.01, y + depth, z0, z1, cell)


@place
def sawaralib():
    """総合図書館: 百道の大きな公共の建物（石のかべ・4 階・ガラスの入口の吹きぬけ・南のホールの棟）と前の広場。
    平面 およそ 130 × 80 m・高さ およそ 22 m（文章の資料から）→ 1/13"""
    a = Mesh("lm_sawaralib", "station")
    W, D = 40.0, 30.0
    a.box(-W / 2, W / 2, -D / 2, D / 2, -0.3, 0.05, "stone", "stone")  # 敷地の石だたみ
    x0, x1, y0, y1 = -17.5, 17.5, -6.0, 12.0
    H1 = 22 * K
    # 本の棟（石のかべ・横長の窓の帯 4 段・屋上のふち）
    a.box(x0, x1, y0, y1, 0.05, H1, "stone", "ledge", front="stone")
    for f in range(4):
        z = 0.4 + f * 1.45
        windows_band(a, x0 + 0.6, -4.0, y0, z + 0.25, z + 1.05, 6, "glass")
        windows_band(a, 4.0, x1 - 0.6, y0, z + 0.25, z + 1.05, 6, "glass")
    a.box(x0 - 0.15, x1 + 0.15, y0 - 0.15, y1 + 0.15, H1, H1 + 0.3, "ledge", "ledge")  # 屋上のふち
    a.box(x0 + 0.3, x1 - 0.3, y0 + 0.3, y1 - 0.3, H1, H1 + 0.08, "roof", "roof")
    # 入口の吹きぬけ（まん中・ガラスの大きな箱が手前へ出る）
    a.box(-4.0, 4.0, y0 - 3.0, y0 + 0.2, 0.05, H1 - 0.5, "glass", "ledge", front="glass")
    for k in range(5):
        px = -4.0 + k * 2.0
        a.box(px - 0.08, px + 0.08, y0 - 3.08, y0 - 2.95, 0.05, H1 - 0.5, "panel")
    a.box(-4.6, 4.6, y0 - 4.6, y0 - 2.8, 2.6, 2.85, "panel", "ledge")  # 入口のひさし
    for px in (-4.2, 4.2):
        a.cyl(px, y0 - 4.2, 0.12, 0.05, 2.6, "panel", "panel", 8)
    # 南西のホールの棟（低い・丸い角）
    a.lathe(-12.0, 9.0, [(0.0, 0.05), (5.0, 0.05), (5.0, 3.6), (4.6, 4.0), (0.0, 4.0)], "stone", "ledge", 16)
    # 広場: 木・ベンチ・池
    for k, (tx, ty) in enumerate(((-17.0, -13.0), (-11.0, -13.0), (11.0, -13.0), (17.0, -13.0), (-18.5, -8.5), (18.5, -8.5))):
        a.cyl(tx, ty, 0.14, 0.05, 1.4, "wood", "wood", 5)
        a.blob(tx, ty, 1.9, 0.9, 0.85, 0.8, "leaf", 7, 4)
    a.box(-8.0, 8.0, -14.0, -11.0, 0.05, 0.12, "grass", "grass")
    for bx in (-5.0, 0.0, 5.0):
        a.box(bx - 0.7, bx + 0.7, -10.6, -10.2, 0.05, 0.45, "wood", "wood")
    col = [cbox(x0, x1, y0, y1, 0.0, H1 + 0.3), cbox(-4.0, 4.0, y0 - 3.0, y0, 0.0, H1 - 0.5),
           cbox(-4.6, 4.6, y0 - 4.6, y0 - 2.8, 2.6, 2.85), ccyl(-12.0, 9.0, 0.0, 4.0, 10.0)]
    return {"parts": {"": a}, "col": col, "size": (W, D), "note": "屋上（%.2f）に乗れる" % (H1 + 0.3)}


@place
def marizon():
    """海の上の白い館: 浜から海へのびる橋と、その先の丸い台の上の白い建物（小さな礼拝堂のとがった屋根・レストランの棟・ガラス）。
    高さ 0 = 海の面。浜のはしは −Y"""
    a = Mesh("lm_marizon", "hakata")
    W, D = 30.0, 42.0
    deck = 1.2
    # 浜（−Y のはし・砂は paving）と、海の中の橋（柱つき）
    a.box(-6.0, 6.0, -D / 2, -D / 2 + 5.0, -2.0, 0.6, "paving", "paving")
    a.box(-1.6, 1.6, -D / 2 + 5.0, 2.0, deck - 0.3, deck, "paving", "paving")
    for k in range(6):
        y = -D / 2 + 7.0 + k * 3.6
        for x in (-1.3, 1.3):
            a.cyl(x, y, 0.22, -2.0, deck - 0.3, "steel", "steel", 6)
    for x in (-1.55, 1.45):
        a.box(x, x + 0.1, -D / 2 + 5.0, 2.0, deck, deck + 0.55, "steel")
    # 丸い台
    a.lathe(0.0, 10.0, [(0.0, -2.0), (10.5, -2.0), (10.5, deck), (0.0, deck)], "paving", "paving", 20)
    for k in range(10):
        t = 2 * math.pi * k / 10
        a.cyl(10.3 * math.cos(t), 10.0 + 10.3 * math.sin(t), 0.3, -2.0, deck - 0.1, "steel", "steel", 6)
    # 白い建物（レストランの棟: 2 階・ガラスの帯）
    a.box(-7.5, 3.5, 10.0, 17.0, deck, deck + 3.6, "white", "white", front="glass")
    a.box(-7.7, 3.7, 9.8, 17.2, deck + 3.6, deck + 3.85, "white", "white")
    windows_band(a, -7.3, 3.3, 10.0, deck + 0.4, deck + 1.5, 6, "glass")
    windows_band(a, -7.3, 3.3, 10.0, deck + 2.1, deck + 3.2, 6, "glass")
    # 礼拝堂（白いかべ・とがった屋根・小さな塔）
    a.box(3.0, 8.0, 4.0, 11.0, deck, deck + 3.2, "white", "white")
    a.gable(2.7, 8.3, 3.6, 11.4, deck + 3.2, deck + 6.4, 0.14, "steel", "white", along="y")
    a.box(4.6, 6.4, 2.6, 4.2, deck, deck + 5.6, "white", "white")
    a.tbox(5.5, 3.4, 1.9, 1.9, 0.05, 0.05, deck + 5.6, deck + 7.8, "steel")
    a.box(5.0, 6.0, 2.55, 2.62, deck + 0.0, deck + 2.0, "glass")
    # 海を見るテラスの手すりと、白いパラソル
    for k in range(14):
        t = math.pi * 0.95 + math.pi * 1.1 * k / 13
        x, y = 10.0 * math.cos(t), 10.0 + 10.0 * math.sin(t)
        a.box(x - 0.06, x + 0.06, y - 0.06, y + 0.06, deck, deck + 0.7, "steel")
    for (px, py) in ((-4.0, 4.5), (-1.0, 3.5), (-6.5, 6.0)):
        a.cyl(px, py, 0.06, deck, deck + 1.8, "steel", "steel", 5)
        a.tbox(px, py, 2.0, 2.0, 0.1, 0.1, deck + 1.6, deck + 2.1, "white")
    col = [cbox(-6.0, 6.0, -D / 2, -D / 2 + 5.0, -2.0, 0.6), cbox(-1.6, 1.6, -D / 2 + 5.0, 2.0, 0.0, deck),
           ccyl(0.0, 10.0, -2.0, deck, 21.0), cbox(-7.5, 3.5, 10.0, 17.0, deck, deck + 3.85),
           cbox(3.0, 8.0, 4.0, 11.0, deck, deck + 3.2),
           {"k": "prism", "at": [5.5, 7.5], "y": [deck + 3.2, deck + 6.4], "half": 2.8, "depth": 7.8, "yaw": 0},
           cbox(4.6, 6.4, 2.6, 4.2, deck, deck + 5.6)]
    return {"parts": {"": a}, "col": col, "size": (W, D), "note": "高さ 0 = 海の面。−Y のはしが浜"}


def stone_wall(m, x0, x1, y0, y1, h, seed, cell="rockn"):
    """丸い石を積んだ石の塁（元寇防塁）。芯の箱と、表の石の玉"""
    m.box(x0, x1, y0 + 0.08, y1 - 0.08, 0.0, h - 0.05, "stone", "gravel")
    L = x1 - x0
    n = max(3, int(L / 1.0))
    for row in range(2):
        for k in range(n):
            x = x0 + L * (k + 0.5 + 0.5 * (row % 2)) / (n + 0.5)
            r = 0.3 + 0.08 * rnd(seed + k, row)
            for y in (y0 + 0.1, y1 - 0.1):
                m.blob(x, y, 0.22 + row * 0.38, r * 1.3, 0.16, r * 0.8, cell, 5, 3)


@place
def genko():
    """元寇防塁（西新）: 発掘して見せている石の塁（高さ およそ 2.5 m・はば およそ 3 m）と、砂の地面・まわりの柵・松。
    見えるように 1/13 の 1.5 倍の高さ"""
    a = Mesh("lm_genko", "dazaifu")
    W, D = 28.0, 14.0
    a.box(-W / 2, W / 2, -D / 2, D / 2, -0.4, 0.02, "white", "white")  # 砂
    a.box(-W / 2, W / 2, D / 2 - 3.0, D / 2, 0.02, 0.06, "grass", "grass")
    h = 2.5 * K * 1.5
    stone_wall(a, -11.0, 11.0, -0.6, 0.6, h + 0.45, 7)
    # 海の側（−Y）の石の面は少しななめ
    a.tbox(0.0, -0.9, 22.0, 0.6, 22.0, 0.15, 0.0, h * 0.8, "stone", "gravel")
    # まわりの低い柵（石の柱と鎖）と、説明の台（字なし）
    pts = [(-12.5, -2.6), (12.5, -2.6), (12.5, 2.6), (-12.5, 2.6), (-12.5, -2.6)]
    fence(a, pts, 0.02, 0.6, "stone", 2.5, 0.08)
    a.box(-14.0 + 1.0, -14.0 + 2.6, -5.5, -5.3, 0.02, 1.1, "wood")
    a.box(-14.0 + 0.9, -14.0 + 2.7, -5.6, -5.2, 1.1, 1.2, "kawara")
    for k, (px, py) in enumerate(((-9.0, 4.5), (-4.0, 5.2), (1.5, 4.6), (7.0, 5.4), (11.5, 4.4), (-12.0, -5.0), (12.0, -5.2))):
        pine(a, px, py, 0.0, 1.25, 0.4 * (1 if k % 2 else -1), k)
    col = [cbox(-11.0, 11.0, -1.2, 0.6, 0.0, h + 0.45)]
    return {"parts": {"": a}, "col": col, "size": (W, D), "note": "石の塁の上 %.2f に乗れる" % (h + 0.45)}


def shop_row(m, x0, x1, y_front, depth, face, n, seed, hmin=1.8, hmax=3.4, pattern=None):
    """通りにならぶ店（face = −1 なら正面が −Y）。pattern（1 = 高い店・0 = 低い店）があれば高さは 2 つだけ（当たりを屋根にそろえるため）。色はばらばら・1 階は店・上は窓"""
    w = (x1 - x0) / n
    tops = []
    for k in range(n):
        a = x0 + w * k + 0.05
        b = x0 + w * (k + 1) - 0.05
        h = (hmax if pattern[k] else hmin) if pattern else hmin + (hmax - hmin) * rnd(seed + k)
        wall = ("panel", "bay", "stone")[int(rnd(seed + k, 2) * 3)]
        if face < 0:
            y0, y1 = y_front, y_front + depth
        else:
            y0, y1 = y_front - depth, y_front
        m.box(a, b, y0, y1, 0.0, h, wall, "roof", front="shop" if face < 0 else wall)
        if face > 0:
            m.box(a, b, y1 - 0.02, y1 + 0.03, 0.0, 1.0, "shop")
        # 店のひさし（色のちがう板）
        ay = y0 - 0.7 if face < 0 else y1
        m.box(a + 0.05, b - 0.05, ay, ay + 0.7, 1.0, 1.08, ("red", "paint", "soffit")[int(rnd(seed + k, 4) * 3)])
        tops.append((a, b, y0, y1, h))
    return tops


@place
def nishijin():
    """西新の商店街: 店がならぶ通り・通りのはしの門（字なし）・リヤカーの屋台（野菜・花）・街灯"""
    a = Mesh("lm_nishijin", "station")
    W, D = 46.0, 18.0
    a.box(-W / 2, W / 2, -D / 2, D / 2, -0.3, 0.02, "stone", "stone")
    a.box(-W / 2, W / 2, -2.2, 2.2, 0.02, 0.05, "roof", "roof")  # 通り（明るい舗装）
    # 店の高さは 2 つ（低い 2.0・高い 3.2）。当たり = 列の低い箱 1 つ＋高い店のつながりごとに 1 つ（北 3・南 4）で、どの店も屋根と当たりの上が同じ
    north = shop_row(a, -W / 2 + 0.5, W / 2 - 0.5, 3.0, 5.5, -1, 10, 3, 2.0, 3.2, (0, 1, 1, 0, 0, 1, 0, 1, 1, 0))
    south = shop_row(a, -W / 2 + 0.5, W / 2 - 0.5, -3.0, 5.5, 1, 10, 31, 2.0, 3.2, (1, 0, 0, 1, 1, 0, 1, 0, 0, 1))
    # 門（通りの両はし。柱 2 本と横のはり）
    for gx in (-W / 2 + 1.0, W / 2 - 1.0):
        for gy in (-2.4, 2.4):
            a.box(gx - 0.18, gx + 0.18, gy - 0.18, gy + 0.18, 0.0, 3.4, "panel")
        a.box(gx - 0.25, gx + 0.25, -2.6, 2.6, 3.0, 3.7, "red", "panel")
    # リヤカーの屋台（木の荷台・2 つの車・赤い日よけ・野菜の箱）
    for k, cx in enumerate((-14.0, -6.5, 1.0, 8.5, 15.0)):
        cy = -1.4 if k % 2 else 1.4
        a.box(cx - 0.9, cx + 0.9, cy - 0.45, cy + 0.45, 0.45, 0.6, "wood", "wood")
        for wx in (-0.5, 0.5):
            a.lathe(cx + wx, cy - 0.5 if cy < 0 else cy + 0.5, [(0.0, 0.05), (0.3, 0.05), (0.3, 0.1), (0.0, 0.1)], "panel", "panel", 8)
        a.bar((cx + 0.9, cy, 0.55), (cx + 1.6, cy, 0.5), 0.06, 0.06, "panel")
        for bx in (-0.5, 0.0, 0.5):
            a.box(cx + bx - 0.2, cx + bx + 0.2, cy - 0.3, cy + 0.3, 0.6, 0.8, ("leaf", "red", "grass")[(k + int(bx * 2)) % 3])
        a.cyl(cx, cy, 0.04, 0.6, 1.6, "panel", "panel", 4)
        a.tbox(cx, cy, 1.9, 1.3, 0.1, 0.1, 1.5, 1.85, "red")
    for lx in (-18.0, -9.0, 0.0, 9.0, 18.0):
        for ly in (-2.6, 2.6):
            a.cyl(lx, ly, 0.06, 0.0, 2.4, "panel", "panel", 5)
            a.box(lx - 0.15, lx + 0.15, ly - 0.15, ly + 0.15, 2.4, 2.6, "soffit")
    col = []
    for side in (north, south):
        y0 = min(t[2] for t in side)
        y1 = max(t[3] for t in side)
        hm = min(t[4] for t in side)
        col.append(cbox(-W / 2 + 0.5, W / 2 - 0.5, y0, y1, 0.0, hm))
        run = None
        for (x0, x1, yy0, yy1, h) in side + [(None, None, None, None, hm)]:  # 高い店のつながりごとに 1 つの箱
            if h > hm + 1e-6:
                run = (run[0], x1, h) if run else (x0, x1, h)
            elif run:
                col.append(cbox(run[0], run[1], y0, y1, 0.0, run[2]))
                run = None
    for side in (north, south):  # どの店も、屋根の高さに当たりの上がある
        for (x0, x1, yy0, yy1, h) in side:
            cx = (x0 + x1) / 2
            top = max(c["y"][1] for c in col if c["x"][0] <= cx <= c["x"][1] and c["z"][0] <= (yy0 + yy1) / 2 <= c["z"][1])
            assert abs(top - h) < 1e-3, ("西新の当たりと屋根がずれる", cx, top, h)
    return {"parts": {"": a}, "col": col, "size": (W, D), "note": "どの店の屋根にも乗れる（高さ 2.0 と 3.2 の 2 つ）"}


@place
def momiji():
    """紅葉八幡宮: 小さな丘の上の神社（朱の鳥居・石段・拝殿・本殿・灯ろう）ともみじの木"""
    a = Mesh("lm_momiji_a", "dazaifu")
    b = Mesh("lm_momiji_b", "plain")
    W, D = 34.0, 32.0
    top = 2.6
    xs, ys, H = grid_from(W, D, 22, 21, lambda x, y: top * min(1.0, max(0.0, (y + 6.0) / 6.0)) * (1 - max(0.0, abs(x) - 11) / 6) if abs(x) < 17 else 0.0)
    for j, y in enumerate(ys):
        for i, x in enumerate(xs):
            H[j][i] = max(0.0, min(H[j][i], top))
    edge_fade(xs, ys, H, 0.08)
    a.heightfield(xs, ys, H, -0.5, lambda i, j, z, s: "rock" if s > 0.6 else ("gravel" if z > top - 0.05 and abs(xs[i]) < 7 else "grass"))
    # 石段（正面のまん中）と、下の鳥居・上の鳥居
    steps(a, -1.4, 1.4, -6.5, 0.0, 0.0, top, 8, "stone")
    torii(a, 0.0, -9.0, 0.0, 3.0, 3.4, "verm")
    torii(a, 0.0, 0.8, top, 2.4, 2.8, "verm")
    a.box(-0.9, 0.9, -15.5, -6.5, 0.0, 0.05, "stone", "stone")  # 参道
    # 拝殿・本殿
    shrine_hall(a, 0.0, 7.0, top, 6.4, 4.2, 1.9)
    a.box(-2.0, 2.0, 11.0, 14.0, top, top + 0.5, "stone", "stone")
    a.box(-1.4, 1.4, 11.4, 13.6, top + 0.5, top + 2.0, "honden", "wood")
    a.gable(-1.9, 1.9, 10.8, 14.2, top + 2.0, top + 3.0, 0.1, "kawara", "wood", along="y", sori=0.08)
    a.box(-3.6, 3.6, 9.2, 15.0, top, top + 0.7, "verm")  # 玉垣（朱の低いかべ）
    for lx in (-2.0, 2.0):
        lantern(a, lx, 2.5, top, 1.2)
        lantern(a, lx * 1.6, -11.5, 0.0, 1.2)
    # もみじ（幹は dazaifu・葉は plain）と、くすの大木
    for k, (tx, ty) in enumerate(((-6.0, 3.0), (6.0, 3.5), (-7.5, 9.0), (7.0, 10.0), (-4.0, -9.0), (4.0, -10.5), (-9.0, -4.0), (9.0, -3.5))):
        z = hf_z(xs, ys, H, tx, ty)
        trunk(a, tx, ty, z, 1.15)
        bloom(b, tx, ty, z, 1.15, k)
    tree(a, -11.0, 12.0, top, 2.0, 5)
    tree(a, 11.0, 13.0, top, 1.8, 6)
    col = [cbox(-14.0, 14.0, 0.0, 14.0, 0.0, top), cramp((0.0, -6.5, 0.0), (0.0, 0.0, top), 2.8, 0.6),
           cbox(-3.2, 3.2, 4.9, 9.1, top, top + 1.9), cbox(-1.4, 1.4, 11.4, 13.6, top, top + 2.0)]
    return {"parts": {"_a": a, "_b": b}, "col": col, "size": (W, D), "note": "_b はもみじの葉（plain・Season_Maple と同じ色の付け方にするとよい）"}


@place
def muromi():
    """室見川のやな: 川をななめに横切る竹と杭の V の字のしかけ（しろうお漁）・川原の小屋・土手"""
    a = Mesh("lm_muromi_a", "dazaifu")
    w = Mesh("lm_muromi_b", "hakata")
    W, D = 32.0, 26.0
    # 土手（両がわ）と川の底
    xs, ys, H = grid_from(W, D, 20, 18, lambda x, y: min(1.4, max(-0.9, (abs(y) - 6.0) * 0.45)))
    a.heightfield(xs, ys, H, -1.2, lambda i, j, z, s: "gravel" if -0.85 < z < 0.2 else ("soil" if z <= -0.85 else "grass"))
    w.box(-W / 2, W / 2, -6.6, 6.6, -1.1, -0.45, "water", "water")
    # やな（上流 +X にひらく V の字。杭の列と竹のすだれ）
    tip = (-6.0, 0.0)
    for side in (-1, 1):
        end = (6.0, side * 6.0)
        n = 12
        for k in range(n + 1):
            t = k / n
            x = tip[0] + (end[0] - tip[0]) * t
            y = tip[1] + (end[1] - tip[1]) * t
            a.box(x - 0.06, x + 0.06, y - 0.06, y + 0.06, -1.0, 0.2, "hiwada")
        a.bar((tip[0], tip[1], -0.25), (end[0], end[1], -0.25), 0.08, 0.5, "gold")  # 竹のすだれ（水の上に少し出る）
    a.box(tip[0] - 1.4, tip[0] + 0.2, -0.7, 0.7, -0.45, -0.2, "wood", "wood")  # 先の受けの箱
    # 川原の小屋（しろうおの店のよくある形: 木の小屋・トタンの屋根）
    for k, hx in enumerate((-9.0, -4.5)):
        hy = 9.0
        z = 1.4
        a.box(hx - 1.8, hx + 1.8, hy - 1.3, hy + 1.3, z - 0.4, z + 1.4, "wood", "wood", front="machiya")
        a.gable(hx - 2.1, hx + 2.1, hy - 1.7, hy + 1.7, z + 1.4, z + 2.1, 0.08, "metal", "wood")
    # のぼりの竿（字なし・白）と土手の木
    for k, px in enumerate((-12.0, -2.0)):
        a.cyl(px, 7.4, 0.04, 1.2, 3.4, "hiwada", "hiwada", 4)
        a.box(px + 0.05, px + 0.55, 7.38, 7.42, 1.9, 3.3, "white")
    for k, tx in enumerate((-14.0, 4.0, 9.0, 14.0)):
        tree(a, tx, -10.5, 1.4, 1.1, k)
    col = [cbox(-W / 2, W / 2, 7.0, D / 2, 0.0, 1.4), cbox(-W / 2, W / 2, -D / 2, -7.0, 0.0, 1.4),
           cbox(-W / 2, W / 2, -7.0, 7.0, -1.2, -0.9)]
    return {"parts": {"_a": a, "_b": w}, "col": col, "size": (W, D), "note": "川は X の向き（上流 +X）。_b は水"}


@place
def magaribuchi():
    """曲渕ダム: 1923 年にできた重力式ダム（堤の高さ 45 m・長さ 160 m・表は御影石の布積み）・まん中の越流の口・ダム湖・両がわの山"""
    a = Mesh("lm_magaribuchi_a", "dazaifu")
    w = Mesh("lm_magaribuchi_b", "hakata")
    W, D = 64.0, 56.0
    Hd = 45 * K   # 12.4
    L = 160 * K   # 44.0
    yd = -6.0     # ダムの場所（下流 = −Y）
    # 谷の地形（両がわが高い V の谷・上流は湖の底）
    def f(x, y):
        hill = (abs(x) / (W / 2)) ** 1.3 * 22.0 + 2.0 * math.sin(y * 0.12 + x * 0.05)
        valley = Hd * 0.25 if y > yd + 1.4 else -1.0
        if y > D / 2 - 6.0:  # 湖のおくは山でとじる
            valley = Hd + 1.0
        return max(hill, valley if abs(x) < L / 2 else hill)
    xs, ys, H = grid_from(W, D, 28, 24, f)
    for j, y in enumerate(ys):  # 手前と奥のはしは、なだらかに低く（土のかべを見せない）
        for i in range(len(xs)):
            e = min(j / (len(ys) - 1) / 0.14, i / (len(xs) - 1) / 0.12, (1 - i / (len(xs) - 1)) / 0.12)
            e = min(max(e, 0.0), 1.0)
            H[j][i] = min(H[j][i], 0.6 + H[j][i] * e * e * (3 - 2 * e)) if H[j][i] > 0 else H[j][i]
    a.heightfield(xs, ys, H, -1.5, lambda i, j, z, s: "rockn" if s > 9.0 else ("foliage" if z > 4.0 else ("soil" if z < 3.3 and ys[j] > yd else "grass")))
    forest_clumps(a, xs, ys, H, 22, 5, zmin=6.0, s=1.1)
    # 堤（上流は直・下流は段のある石積みの坂。上は道と手すり）
    prof = [(-1.2, 0.0), (1.4, 0.0), (1.4, Hd), (-0.6, Hd), (-0.6, Hd * 0.8), (-3.2, Hd * 0.5), (-5.6, Hd * 0.2), (-7.4, 0.0)]
    # 上の断面は y-z（y = 下流 −）。extrude_x で長さ L の閉じた形
    a.extrude_x([(yd + y, z) for (y, z) in reversed(prof)], -L / 2, L / 2, "stone", "stone")
    a.box(-L / 2, L / 2, yd - 0.7, yd + 1.5, Hd, Hd + 0.15, "gravel", "gravel")  # 上の道
    for y in (yd - 0.65, yd + 1.4):
        a.box(-L / 2, L / 2, y, y + 0.12, Hd + 0.15, Hd + 0.75, "stone")
    for k in range(9):  # 手すりの親柱
        x = -L / 2 + L * k / 8
        a.box(x - 0.2, x + 0.2, yd - 0.75, yd - 0.45, Hd + 0.15, Hd + 1.0, "stone")
    # まん中の越流の口（水の通る段々）
    for k in range(6):
        a.box(-4.0, 4.0, yd - 0.6 - k * 1.1, yd - 0.6 - (k - 1) * 1.1, Hd * (1 - (k + 1) / 7) - 0.4, Hd * (1 - (k + 1) / 7) + 0.05, "white")
    # ダム湖と、下流の川
    w.box(-L / 2 + 1.0, L / 2 - 1.0, yd + 1.4, D / 2 - 6.5, Hd * 0.25 - 0.5, Hd - 0.9, "water", "water")
    w.box(-3.0, 3.0, -D / 2 + 1.0, yd - 7.6, -1.0, -0.4, "water", "water")
    col = [cbox(-L / 2, L / 2, yd - 1.2, yd + 1.5, 0.0, Hd + 0.15),
           cramp((0.0, yd - 7.4, 0.0), (0.0, yd - 1.2, Hd * 0.85), L, 1.0),
           cbox(-W / 2, -L / 2, -D / 2, D / 2, 0.0, 14.0), cbox(L / 2, W / 2, -D / 2, D / 2, 0.0, 14.0)]
    return {"parts": {"_a": a, "_b": w}, "col": col, "size": (W, D), "note": "堤の上の道（高さ %.2f）を歩ける。_b はダム湖と川" % (Hd + 0.15)}


@place
def sefuri():
    """背振山（1055 m）: 標高の格子の山はだ・山頂の白い丸いレーダーの建物・山頂の社と広場"""
    a = Mesh("lm_sefuri", "dazaifu")
    W, D = 96.0, 80.0
    xs, ys, H = terrain_grid("sefuri", W, D, 34, 28, VK, edge=0.15, base=120.0)
    hi = max(max(r) for r in H)
    pk = max(((x, y) for y in ys for x in xs), key=lambda p: hf_z(xs, ys, H, *p))
    pz = hf_z(xs, ys, H, *pk)
    flatten(xs, ys, H, pk[0], pk[1], 3.2, pz)
    a.heightfield(xs, ys, H, -0.5, lambda i, j, z, s: forest_cell(z, s, hi))
    forest_clumps(a, xs, ys, H, 40, 23)
    x, y = pk
    # レーダーの建物（四角い台・白い球の屋根）2 つ
    for (ox, oy, r) in ((-1.2, 0.6, 1.4), (1.6, -0.8, 1.0)):
        a.box(x + ox - r, x + ox + r, y + oy - r, y + oy + r, pz - 0.5, pz + 1.4, "white", "white")
        a.lathe(x + ox, y + oy, [(0.0, pz + 1.4)] + [(r * 1.05 * math.sin(math.pi * k / 8), pz + 1.4 + r * 1.05 * (1 - math.cos(math.pi * k / 8))) for k in range(1, 8)] + [(0.0, pz + 1.4 + 2.1 * r)], "white", "white", 14)
    # 山頂の小さな社と石の鳥居
    sx, sy = x + 0.5, y + 2.8
    a.box(sx - 0.6, sx + 0.6, sy - 0.45, sy + 0.45, pz - 0.2, pz + 0.75, "honden", "wood")
    a.gable(sx - 0.8, sx + 0.8, sy - 0.65, sy + 0.65, pz + 0.75, pz + 1.15, 0.06, "kawara")
    torii(a, sx, sy - 1.6, pz, 1.0, 1.2, "stone")
    col = tier_colliders(xs, ys, H, (0.15, 0.35, 0.55, 0.75, 0.92))
    col.append(cbox(x - 2.6, x + 2.6, y - 1.8, y + 2.0, pz - 0.5, pz + 1.4))
    return {"parts": {"": a}, "col": col, "size": (W, D), "note": "標高 1033 m（格子）→ %.1f studs" % hi}


@place
def yoshitake():
    """吉武高木遺跡（やよいの風公園）: 広い芝生・大きな建物の柱のあと（柱を立てて見せる）・甕棺（かめの棺）・高床の倉庫・小さな塚"""
    a = Mesh("lm_yoshitake", "dazaifu")
    W, D = 40.0, 30.0
    xs, ys, H = grid_from(W, D, 21, 16, lambda x, y: 0.15 * math.sin(x * 0.2) + 0.1 * math.cos(y * 0.25))
    edge_fade(xs, ys, H, 0.1)
    # 小さな塚（王の墓のあたりのしるし）
    for j, y in enumerate(ys):
        for i, x in enumerate(xs):
            d = math.hypot(x - 12.0, y - 6.0)
            if d < 5.0:
                H[j][i] = max(H[j][i], 1.2 * (1 - (d / 5.0) ** 2))
    a.heightfield(xs, ys, H, -0.5, lambda i, j, z, s: "grass")
    # 大きな建物の柱のあと（4 × 5 本の丸い柱の列と、床のしるしの砂利）
    a.box(-14.0, -2.0, -2.0, 7.0, 0.05, 0.12, "gravel", "gravel")
    for i in range(5):
        for j in range(4):
            px, py = -13.2 + i * 2.6, -1.2 + j * 2.6
            a.cyl(px, py, 0.22, 0.0, 1.2 if (i + j) % 3 else 2.2, "hiwada", "hiwada", 8)
    # 高床の倉庫（柱 6 本・ねずみ返しの板・木のかべ・かやぶきの屋根）
    gx, gy = 4.0, -8.0
    for px in (gx - 1.2, gx, gx + 1.2):
        for py in (gy - 0.9, gy + 0.9):
            a.cyl(px, py, 0.12, 0.0, 1.4, "hiwada", "hiwada", 6)
            a.cyl(px, py, 0.3, 1.0, 1.08, "wood", "wood", 8)
    a.box(gx - 1.5, gx + 1.5, gy - 1.1, gy + 1.1, 1.4, 1.55, "wood", "wood")
    a.box(gx - 1.3, gx + 1.3, gy - 0.95, gy + 0.95, 1.55, 2.5, "wood", "wood")
    a.gable(gx - 1.9, gx + 1.9, gy - 1.7, gy + 1.7, 2.2, 4.0, 0.25, "soil", "hiwada", sori=-0.15)
    a.bar((gx + 0.4, gy - 2.2, 0.0), (gx + 0.4, gy - 1.1, 1.4), 0.35, 0.12, "hiwada")  # はしご
    # 甕棺（2 つのかめを口で合わせた形。地面に半分うまる）を、塚のまわりに
    for k in range(7):
        t = k / 7 * 2 * math.pi
        cx, cy = 12.0 + 6.4 * math.cos(t), 6.0 + 6.4 * math.sin(t) * 0.8
        cz = hf_z(xs, ys, H, cx, cy)
        c, s = math.cos(t + 1.2), math.sin(t + 1.2)
        for sgn in (-1, 1):
            a.blob(cx + sgn * 0.45 * c, cy + sgn * 0.45 * s, cz + 0.15, 0.32 + 0.22 * abs(c), 0.32 + 0.22 * abs(s), 0.38, "soil", 7, 3)
    # 見る人の木の歩道と、木
    a.box(-18.0, 18.0, -12.6, -11.4, 0.0, 0.12, "wood", "wood")
    for k, (tx, ty) in enumerate(((-17.0, 12.0), (-12.0, 13.0), (17.0, -6.0), (18.0, 12.0), (-18.0, -8.0))):
        tree(a, tx, ty, hf_z(xs, ys, H, tx, ty), 1.5, k)
    col = [cbox(-W / 2 + 2, W / 2 - 2, -D / 2 + 2, D / 2 - 2, -0.3, 0.1), ccyl(12.0, 6.0, 0.0, 1.0, 7.0),
           cbox(gx - 1.5, gx + 1.5, gy - 1.1, gy + 1.1, 0.0, 2.5)]
    return {"parts": {"": a}, "col": col, "size": (W, D), "note": "建物のあとの柱は見た目だけ（当たりなし）"}


# ======================================== 西区 ========================================
@place
def atago():
    """愛宕神社: 海の近くの小山（愛宕山）のてっぺんの神社。まっすぐの長い石段・下の鳥居・上の拝殿と本殿・海を見る展望の広場"""
    a = Mesh("lm_atago", "dazaifu")
    W, D = 42.0, 40.0
    top = 9.0
    def f(x, y):
        r = math.hypot(x / 15.0, (y - 4.0) / 13.0)
        return top * max(0.0, 1 - r ** 1.6) + 0.5 * math.sin(x * 0.3 + y * 0.2) * max(0.0, 1 - r)
    xs, ys, H = grid_from(W, D, 26, 25, f)
    flatten(xs, ys, H, 0.0, 6.0, 6.5, top, soft=2.0)
    for j, y in enumerate(ys):  # 石段の切り通し
        for i, x in enumerate(xs):
            if abs(x) < 1.8 and -16.0 < y < 0.0:
                H[j][i] = min(H[j][i], max(0.0, (y + 16.0) / 16.0 * top) + 0.0)
    a.heightfield(xs, ys, H, -0.5, lambda i, j, z, s: "gravel" if z >= top - 0.01 else ("rock" if s > 1.6 else "foliage" if z > 1.5 else "grass"))
    forest_clumps(a, xs, ys, H, 18, 41, zmin=1.2, s=0.9)
    steps(a, -1.3, 1.3, -16.0, -0.4, 0.0, top, 18, "stone")
    for side in (-1.45, 1.35):
        a.bar((side, -16.0, 0.8), (side, -0.4, top + 0.8), 0.1, 0.1, "verm")  # 手すり
    torii(a, 0.0, -17.5, 0.0, 3.2, 3.6, "verm")
    torii(a, 0.0, 0.6, top, 2.6, 3.0, "verm")
    shrine_hall(a, 0.0, 6.0, top, 6.6, 4.4, 2.0)
    a.box(-1.8, 1.8, 10.0, 12.6, top, top + 0.5, "stone", "stone")
    a.box(-1.3, 1.3, 10.3, 12.3, top + 0.5, top + 2.1, "honden", "wood")
    a.hip_roof(0.0, 11.3, 1.9, 1.6, 0.6, top + 2.1, top + 3.0, 0.08, "kawara", "wood", "wood", lift=0.12)
    for lx in (-2.2, 2.2):
        lantern(a, lx, 2.0, top, 1.1)
        lantern(a, lx * 1.4, -19.0, 0.0, 1.1)
    # 海を見る広場（−Y が海。手すり）
    a.box(-6.2, -3.0, -1.2, 1.0, top - 0.2, top + 0.05, "stone", "stone")
    for k in range(6):
        x = -6.0 + k * 0.6
        a.box(x - 0.05, x + 0.05, -1.15, -1.05, top, top + 0.8, "verm")
    a.box(-6.2, -3.0, -1.18, -1.02, top + 0.7, top + 0.82, "verm")
    col = tier_colliders(xs, ys, H, (0.3, 0.6, 0.85))
    col += [ccyl(0.0, 6.0, 0.0, top, 13.0), cramp((0.0, -16.0, 0.0), (0.0, -0.4, top), 2.6, 0.6),
            cbox(-3.3, 3.3, 3.8, 8.2, top, top + 2.0), cbox(-1.3, 1.3, 10.3, 12.3, top, top + 2.1)]
    return {"parts": {"": a}, "col": col, "size": (W, D), "note": "てっぺん %.1f。石段は当たりの坂" % top}


@place
def meinohama():
    """能古島へのわたし場: 港の待合所（2 階・ガラス）・屋根つきの通路・うき桟橋・小さなフェリー（白い船体）。高さ 0 = 岸壁。海の面 −1"""
    a = Mesh("lm_meinohama", "station")
    W, D = 34.0, 32.0
    a.box(-W / 2, W / 2, -D / 2, -2.0, -2.0, 0.0, "stone", "stone")  # 岸壁と広場（−Y が陸）
    a.box(-W / 2, -6.0, -D / 2, -8.0, 0.0, 0.03, "roof", "roof")       # 駐車場
    for k in range(6):
        a.box(-W / 2 + 1.5 + k * 1.8, -W / 2 + 1.6 + k * 1.8, -15.5, -10.0, 0.03, 0.05, "soffit")
    # 待合所（白いかべ・2 階・ガラスの正面・屋上の時計なしの塔）
    bx0, bx1, by0, by1 = -3.0, 9.0, -11.0, -4.0
    a.box(bx0, bx1, by0, by1, 0.0, 2.4, "panel", "ledge", front="glass")
    a.box(bx0 + 1.0, bx1, by0 + 1.0, by1, 2.4, 4.4, "panel", "ledge", front="glass")
    a.box(bx0 - 0.5, bx1 + 0.5, by0 - 1.4, by0 + 0.2, 2.3, 2.5, "soffit", "ledge")
    for px in (bx0, bx0 + 4.0, bx0 + 8.0, bx1):
        a.cyl(px, by0 - 1.2, 0.1, 0.0, 2.3, "panel", "panel", 6)
    a.box(5.0, 7.0, -8.0, -6.0, 4.4, 6.2, "panel", "ledge")
    # 屋根つきの通路 → うき桟橋
    a.box(0.5, 2.5, -4.0, 4.0, 2.3, 2.45, "soffit", "ledge")
    for py in (-3.5, 0.0, 3.5):
        for px in (0.6, 2.4):
            a.cyl(px, py, 0.08, -1.0 if py > -2 else 0.0, 2.3, "panel", "panel", 5)
    a.box(0.5, 2.5, -2.0, 4.0, -0.2, 0.0, "wood", "wood")  # 渡り板
    a.box(-6.0, 8.0, 4.0, 7.0, -1.2, -0.5, "stone", "stone")  # うき桟橋
    for px in (-5.5, 7.5):
        a.cyl(px, 5.5, 0.3, -2.0, 1.0, "panel", "panel", 8)
    # フェリー（白い船体・こい青の線・2 階の客室・煙突）
    fy = 9.5
    hull = [(-7.0, fy - 1.6), (5.0, fy - 1.6), (8.0, fy), (5.0, fy + 1.6), (-7.0, fy + 1.6)]
    a.prism(hull, -1.6, -0.3, "panel", "ledge")
    a.box(-7.0, 5.0, fy - 1.6, fy + 1.6, -0.3, -0.05, "bay", "ledge")
    a.box(-5.5, 3.5, fy - 1.3, fy + 1.3, -0.05, 1.3, "panel", "ledge", front="glass")
    a.box(-4.5, 1.5, fy - 1.1, fy + 1.1, 1.3, 2.3, "panel", "ledge", front="glass")
    a.box(-6.6, -5.7, fy - 0.3, fy + 0.3, 1.3, 2.8, "red", "panel")
    for k in range(6):
        x = -5.2 + k * 1.6
        a.box(x, x + 1.0, fy - 1.32, fy - 1.28, 0.3, 0.9, "glass")
    col = [cbox(-W / 2, W / 2, -D / 2, -2.0, -2.0, 0.0), cbox(bx0, bx1, by0, by1, 0.0, 2.4), cbox(bx0 + 1.0, bx1, by0 + 1.0, by1, 2.4, 4.4),
           cbox(0.5, 2.5, -2.0, 4.0, -0.2, 0.0), cbox(-6.0, 8.0, 4.0, 7.0, -1.2, -0.5), cbox(-7.0, 5.0, fy - 1.6, fy + 1.6, -1.6, -0.05),
           cbox(-5.5, 3.5, fy - 1.3, fy + 1.3, -0.05, 1.3)]
    return {"parts": {"": a}, "col": col, "size": (W, D), "note": "高さ 0 = 岸壁（海の面 −1 のつもり）。−Y が陸・+Y が海"}


@place
def nokonoshima():
    """能古島の花畑: 島の形は標高の格子（186 m）。北のはしの花畑の丘（色の帯）と休けい所、南東の港"""
    a = Mesh("lm_nokonoshima_a", "dazaifu")
    b = Mesh("lm_nokonoshima_b", "plain")
    HS, VS = 0.022 * 1000, 0.07  # 1 km → 22 studs・1 m → 0.07 studs
    kmx, kmy = DEM["nokonoshima"]["km"]
    W, D = kmx * HS, kmy * HS
    xs, ys, H = terrain_grid("nokonoshima", W, D, 30, 36, VS, sea=True)
    hi = max(max(r) for r in H)
    # 花畑（北の台地）: 島の北の陸の上
    land = [(x, y) for j, y in enumerate(ys) for i, x in enumerate(xs) if H[j][i] > 0.5]
    ymax = max(p[1] for p in land)
    fx = sum(p[0] for p in land if p[1] > ymax - 12) / max(1, len([p for p in land if p[1] > ymax - 12]))
    fy = ymax - 9.0
    fz = hf_z(xs, ys, H, fx, fy)
    flatten(xs, ys, H, fx, fy, 6.5, fz, soft=3.0)
    a.heightfield(xs, ys, H, -2.5, lambda i, j, z, s: "soil" if z < 0.3 else ("white" if z < 0.9 else ("rockn" if s > 2.4 else ("foliage" if z > 2.5 else "grass"))))
    forest_clumps(a, xs, ys, H, 26, 61, zmin=2.0, s=1.0)
    cells = ["gold", None, "verm", "white", None, "gold", None]
    for k in range(7):
        y0 = fy - 5.5 + k * 1.6
        half = math.sqrt(max(0.0, 6.0 ** 2 - (y0 + 0.7 - fy) ** 2)) - 0.4
        if half < 1.0:
            continue
        m = a if cells[k] else b
        m.box(fx - half, fx + half, y0, y0 + 1.2, fz - 0.15, fz + 0.3, cells[k] or "plain", cells[k] or "plain")
    a.box(fx + 6.8, fx + 9.6, fy - 1.4, fy + 1.4, fz - 0.4, fz + 1.4, "wood", "wood", front="shopfront")
    a.gable(fx + 6.5, fx + 9.9, fy - 1.8, fy + 1.8, fz + 1.4, fz + 2.3, 0.1, "kawara", "wood")
    # 南東の港（岸壁と小さな船）
    sea_pts = [(x, y) for j, y in enumerate(ys) for i, x in enumerate(xs) if 0.3 < H[j][i] < 1.2 and x > 0 and y < 0]
    px, py = (sea_pts[len(sea_pts) // 2] if sea_pts else (W / 4, -D / 4))
    a.box(px, px + 5.0, py - 1.0, py + 1.0, -2.0, 0.35, "stone", "stone")
    boat(a, px + 3.0, py - 2.2, -0.2, 3.4, 1.2, 0.5, "white", "glass")
    col = tier_colliders(xs, ys, H, (0.03, 0.35, 0.7), zmin=0.0, inset=0.8)
    col.append(cbox(fx - 6.0, fx + 6.0, fy - 6.0, fy + 6.0, 0.0, fz))
    col.append(cbox(px, px + 5.0, py - 1.0, py + 1.0, -2.0, 0.35))
    return {"parts": {"_a": a, "_b": b}, "col": col, "size": (round(W, 2), round(D, 2)),
            "note": "島 %.0f × %.0f studs・高さ %.1f（1 km = 22 studs・1 m = 0.07 studs）。高さ 0 = 海の面。_b は花の色（ピンク）" % (W, D, hi)}


@place
def outlet():
    """海ぞいのアウトレット: 外を歩く形の店の棟（2 階・回廊）・屋内の大きな棟・つなぐ渡り橋・海を見る広場のデッキ。
    もとの商業施設のあとにできる新しいアウトレット（敷地 およそ 8.5 ha）の、ふつうの形。像・観覧車・看板は作らない"""
    a = Mesh("lm_outlet", "station")
    W, D = 58.0, 46.0
    a.box(-W / 2, W / 2, -D / 2, D / 2 - 6.0, -0.3, 0.03, "stone", "stone")
    a.box(-W / 2, W / 2, D / 2 - 6.0, D / 2, -2.0, 0.03, "wood", "wood")  # 海ぞいのデッキ（+Y が海）
    for k in range(12):
        x = -W / 2 + 2.0 + k * 4.9
        a.cyl(x, D / 2 - 0.2, 0.08, 0.03, 0.9, "panel", "panel", 5)
    a.box(-W / 2, W / 2, D / 2 - 0.3, D / 2 - 0.1, 0.8, 0.9, "panel")
    # 外を歩く店の棟（U の字。まん中が通り。2 階の回廊のひさし）
    blocks = [(-26.0, -6.0, -20.0, -12.0), (-26.0, -18.0, -12.0, 8.0), (-6.0, 6.0, -20.0, -14.0), (6.0, 26.0, -20.0, -12.0)]
    tops = []
    for k, (x0, x1, y0, y1) in enumerate(blocks):
        h = 3.0 if k % 2 == 0 else 2.6
        a.box(x0, x1, y0, y1, 0.03, h, ("panel", "stone")[k % 2], "roof", front="shop")
        a.box(x0, x1, y0, y1, h, h + 0.25, "ledge", "roof")
        a.box(x0 - 0.1, x1 + 0.1, y1, y1 + 1.4, 1.35, 1.5, "soffit", "ledge")  # 回廊のひさし（通り側 +Y）
        for t in range(int((x1 - x0) / 2.5) + 1):
            px = x0 + t * 2.5
            a.box(px - 0.07, px + 0.07, y1 + 1.25, y1 + 1.39, 0.03, 1.35, "panel")
        for t in range(int((x1 - x0) / 2.0)):
            px = x0 + 0.3 + t * 2.0
            a.box(px, px + 1.4, y1 - 0.02, y1 + 0.04, 0.2, 1.2, "shop")
        tops.append((x0, x1, y0, y1, h + 0.25))
    # 屋内の大きな棟（東・もとの建物をいかす: ガラスの帯）
    ix0, ix1, iy0, iy1 = 8.0, 27.0, -4.0, 14.0
    a.box(ix0, ix1, iy0, iy1, 0.03, 4.2, "stone", "roof", front="glass")
    a.box(ix0 - 0.3, ix1 + 0.3, iy0 - 0.3, iy1 + 0.3, 4.2, 4.5, "ledge", "roof")
    for f in range(2):
        windows_band(a, ix0 + 0.5, ix1 - 0.5, iy0, 0.4 + f * 2.0, 1.6 + f * 2.0, 8, "glass")
    # 渡り橋（西の棟の 2 階 → 屋内の棟）
    a.box(-6.0, ix0, 2.0, 4.0, 2.4, 2.6, "panel", "ledge")
    a.box(-6.0, ix0, 2.0, 2.15, 2.6, 3.6, "glass")
    a.box(-6.0, ix0, 3.85, 4.0, 2.6, 3.6, "glass")
    a.box(-6.0, ix0, 2.0, 4.0, 3.6, 3.75, "panel", "ledge")
    for px in (-2.0, 3.0):
        a.cyl(px, 3.0, 0.15, 0.03, 2.4, "panel", "panel", 8)
    # 海を見る広場（芝・木・ベンチ）
    a.box(-16.0, 6.0, 9.0, D / 2 - 6.5, 0.03, 0.08, "grass", "grass")
    for k, (tx, ty) in enumerate(((-14.0, 12.0), (-9.0, 15.0), (-4.0, 12.0), (1.0, 15.0), (5.0, 11.0), (-22.0, 14.0), (-22.0, 10.0))):
        a.cyl(tx, ty, 0.13, 0.05, 1.3, "wood", "wood", 5)
        a.blob(tx, ty, 1.8, 0.9, 0.85, 0.75, "leaf", 7, 4)
    for bx in (-11.0, -6.0, -1.0):
        a.box(bx - 0.7, bx + 0.7, 16.0, 16.4, 0.08, 0.45, "wood", "wood")
    col = [cbox(x0, x1, y0, y1, 0.0, h) for (x0, x1, y0, y1, h) in tops]
    col += [cbox(ix0, ix1, iy0, iy1, 0.0, 4.5), cbox(-6.0, ix0, 2.0, 4.0, 2.4, 2.6), cbox(-W / 2, W / 2, D / 2 - 6.0, D / 2, -2.0, 0.03)]
    return {"parts": {"": a}, "col": col, "size": (W, D), "note": "+Y が海。屋根に乗れる"}


@place
def odo():
    """小戸公園: 海につき出た岬の公園（芝生の丘・大きなすべり台の遊具・松林）と、となりのヨットの港（白い船と帆柱）"""
    a = Mesh("lm_odo", "dazaifu")
    W, D = 46.0, 38.0
    def f(x, y):
        land = 1.0 - max(0.0, (y - 2.0) / 14.0) ** 2 - max(0.0, (abs(x) - 14.0) / 8.0)
        return max(-2.0, 2.4 * land + 1.4 * math.exp(-((x + 6) ** 2 + (y - 2) ** 2) / 40.0))
    xs, ys, H = grid_from(W, D, 26, 22, f)
    for j, y in enumerate(ys):
        for i, x in enumerate(xs):
            if x > 8.0 and y > -6.0:
                H[j][i] = -2.0  # ヨットの港の水
            if j in (0,) and H[j][i] < 0:
                H[j][i] = -2.0
    a.heightfield(xs, ys, H, -2.5, lambda i, j, z, s: "soil" if z < 0.0 else ("white" if z < 0.7 else ("rock" if s > 2.0 else "grass")))
    # 大きなすべり台の遊具（丘の上の塔・長いすべり台 2 本・ネット）
    hx, hy = -6.0, 2.0
    hz = hf_z(xs, ys, H, hx, hy)
    for ox in (-1.0, 1.0):
        for oy in (-1.0, 1.0):
            a.box(hx + ox - 0.12, hx + ox + 0.12, hy + oy - 0.12, hy + oy + 0.12, hz - 0.2, hz + 4.0, "metal")
    a.box(hx - 1.2, hx + 1.2, hy - 1.2, hy + 1.2, hz + 2.4, hz + 2.6, "wood", "wood")
    a.tbox(hx, hy, 2.8, 2.8, 0.1, 0.1, hz + 4.0, hz + 5.4, "verm")
    a.bar((hx + 1.2, hy, hz + 2.5), (hx + 9.0, hy - 4.0, hf_z(xs, ys, H, hx + 9.0, hy - 4.0) + 0.2), 0.9, 0.15, "gold")
    a.bar((hx - 1.2, hy, hz + 2.5), (hx - 8.0, hy - 5.0, hf_z(xs, ys, H, hx - 8.0, hy - 5.0) + 0.2), 0.9, 0.15, "verm")
    for k in range(4):
        a.bar((hx - 1.0 + k * 0.66, hy + 4.0, hz), (hx - 1.0 + k * 0.66, hy + 1.2, hz + 2.5), 0.05, 0.05, "white")
    # 松林（海ぞい）
    for k in range(12):
        t = k / 11
        x = -20.0 + 26.0 * t
        y = 12.0 + 3.0 * math.sin(t * 4)
        z = hf_z(xs, ys, H, x, y)
        if z > 0.4:
            pine(a, x, y, z, 1.3, 0.5 * math.sin(k), k)
    # ヨットの港（桟橋と白いヨット）
    a.box(9.0, 22.0, -6.0, -4.6, -1.2, 0.3, "stone", "stone")
    for k in range(4):
        x = 11.0 + k * 3.0
        a.box(x - 0.3, x + 0.3, -4.6, 2.0, -0.6, 0.0, "wood", "wood")
        for sgn in (-1, 1):
            yx = x + sgn * 1.2
            boat(a, yx, -0.5, -0.6, 3.0, 0.9, 0.45, "white", "glass", along="y")
            a.cyl(yx, -0.8, 0.05, -0.15, 4.2, "white", "white", 4)
    col = tier_colliders(xs, ys, H, (0.25, 0.55, 0.85), zmin=-0.5)
    col += [cbox(hx - 1.2, hx + 1.2, hy - 1.2, hy + 1.2, hz - 0.5, hz + 2.6), cbox(9.0, 22.0, -6.0, -4.6, -1.2, 0.3)]
    return {"parts": {"": a}, "col": col, "size": (W, D), "note": "高さ 0 = 海の面のあたり。+Y と +X が海"}


@place
def ikinomatsubara():
    """生の松原: 海ぞいに長くつづく松林（黒松）と白い砂浜・林の中の元寇防塁のあと"""
    a = Mesh("lm_ikinomatsubara", "dazaifu")
    W, D = 62.0, 20.0
    # 林は高さ 0.9 のたいら（当たりの箱と同じ）・y −2.5 から海（−Y）へ、当たりの坂と同じ割合で −1.2 まで下がる
    xs, ys, H = grid_from(W, D, 32, 11, lambda x, y: 0.9 if y >= -2.5 else 0.9 + (y + 2.5) * (2.1 / (D / 2 - 2.5)))
    a.heightfield(xs, ys, H, -2.0, lambda i, j, z, s: "soil" if z < -0.2 else ("white" if ys[j] < -2.5 else "foliage"))
    # 松（くねった黒松を 2 列と少しずらして）
    k = 0
    for row, (y0, dy) in enumerate(((-0.5, 1.6), (3.6, 1.4), (7.2, 1.2))):
        for t in range(6 if row < 2 else 4):
            x = -W / 2 + 3.0 + (t + 0.5 * (row % 2)) * (W - 6) / (5.5 if row < 2 else 3.5) + (rnd(k) - 0.5) * 2.0
            y = y0 + (rnd(k, 1) - 0.5) * dy
            pine(a, x, y, hf_z(xs, ys, H, x, y), 1.25 + 0.4 * rnd(k, 2), (rnd(k, 3) - 0.5) * 1.6, k)
            k += 1
    stone_wall(a, -12.0, 4.0, -2.4, -1.4, 0.9, 13)
    a.box(-W / 2, W / 2, 8.6, 9.6, 0.6, 0.85, "gravel", "gravel")  # 林のうしろの道
    col = [cbox(-W / 2, W / 2, -2.5, D / 2, 0.0, 0.9), cramp((0.0, -2.5, 0.9), (0.0, -D / 2, -1.2), W, 0.8),
           cbox(-12.0, 4.0, -2.4, -1.4, 0.0, 1.35)]
    return {"parts": {"": a}, "col": col, "size": (W, D), "note": "−Y が海。松は見た目だけ（当たりなし）"}


@place
def nagatare():
    """長垂の浜: 白い砂浜と、浜の西のはしの岩の岬（長垂山の白っぽい石の崖・国の天然記念物の岩のすじ）・岬の上の林"""
    a = Mesh("lm_nagatare", "dazaifu")
    W, D = 46.0, 30.0
    def f(x, y):
        beach = -1.6 if y < -9.0 else (0.6 + (y + 9.0) * 0.05)
        cape = 9.0 * math.exp(-(((x + 13.0) / 9.0) ** 2 + ((y - 2.0) / 11.0) ** 2) * 1.2)
        return max(beach + (y + 9.0) * 0.12 if y < -9.0 else beach, cape + (0.0 if x < -4 else 0.0))
    xs, ys, H = grid_from(W, D, 26, 18, f)
    for j, y in enumerate(ys):
        for i, x in enumerate(xs):
            if x < -6.0 and y < -6.0:
                H[j][i] = max(H[j][i], 6.0 * math.exp(-(((x + 14) / 7.0) ** 2) - ((y + 6) / 6.0) ** 2))
    a.heightfield(xs, ys, H, -2.2, lambda i, j, z, s: "basalt" if s > 0.9 else ("soil" if z < -0.3 else ("white" if z < 1.4 else "foliage")))
    forest_clumps(a, xs, ys, H, 12, 77, zmin=3.0, s=0.9)
    # 岬の下の丸い岩（波うちぎわ）
    for k in range(9):
        x = -22.0 + k * 1.6
        y = -12.5 + (rnd(k) - 0.5) * 2.0
        a.blob(x, y, -0.6, 0.9 + 0.5 * rnd(k, 1), 0.8, 0.8, "rockn", 7, 4, flat=0.4)
    # 浜の松と、遊歩道
    for k, x in enumerate((-2.0, 4.0, 10.0, 16.0, 21.0)):
        pine(a, x, 6.0 + (rnd(k) - 0.5) * 2, hf_z(xs, ys, H, x, 6.0), 1.2, 0.5, k)
    a.box(-4.0, W / 2, -5.0, -3.8, 0.0, 1.0, "gravel", "gravel")
    col = [cbox(-4.0, W / 2, -9.0, D / 2, -0.5, 0.65), cramp((10.0, -9.0, 0.6), (10.0, -D / 2, -1.6), W / 2 + 4, 0.8)]
    col += tier_colliders(xs, ys, H, (0.3, 0.6, 0.85), zmin=0.6)
    return {"parts": {"": a}, "col": col, "size": (W, D), "note": "−Y が海・西（−X）が岩の岬"}


@place
def imazu():
    """今津の干潟: 引き潮で出る広い泥の干潟・すじの水みち・あしの原・白い鳥（へらのくちばしの冬の鳥）・観察小屋・堤防"""
    a = Mesh("lm_imazu_a", "dazaifu")
    w = Mesh("lm_imazu_b", "hakata")
    W, D = 48.0, 36.0
    xs, ys, H = grid_from(W, D, 27, 21, lambda x, y: (0.08 + 0.1 * math.sin(x * 0.5 + y * 0.3) if y > -10.0 else -1.0) if y < 8.0 else min(1.4, 0.1 + (y - 8.0) * 0.4))
    a.heightfield(xs, ys, H, -1.6, lambda i, j, z, s: "soil" if z < 0.3 else ("gold" if z < 1.2 else "grass"))
    # 水みち（うねる細い水と、手前の海）
    pts = [(-W / 2 + 1, -2.0), (-12.0, 1.0), (-4.0, -1.5), (4.0, 2.0), (12.0, -1.0), (W / 2 - 1, 1.5)]
    for p, q in zip(pts, pts[1:]):
        w.bar((p[0], p[1], 0.05), (q[0], q[1], 0.05), 2.0, 0.14, "water")
    w.box(-W / 2, W / 2, -D / 2, -10.0, -1.3, -0.2, "water", "water")
    # あしの原（堤防の前・こい黄土の細い束）
    for k in range(40):
        x = -W / 2 + 1.5 + (W - 3) * rnd(k, 1)
        y = 5.0 + 4.0 * rnd(k, 2)
        z = hf_z(xs, ys, H, x, y)
        a.tbox(x, y, 0.7, 0.7, 0.15, 0.15, z - 0.1, z + 0.9 + 0.4 * rnd(k, 3), "gold")
    # 鳥（白い体・黒いへらのくちばし）
    for k in range(9):
        x = -16.0 + k * 3.8 + (rnd(k) - 0.5) * 2
        y = -4.0 + (rnd(k, 5) - 0.5) * 6
        z = hf_z(xs, ys, H, x, y)
        a.box(x - 0.03, x + 0.03, y - 0.03, y + 0.03, z, z + 0.45, "kawara")
        a.blob(x, y, z + 0.6, 0.32, 0.18, 0.18, "white", 6, 3)
        a.bar((x + 0.25, y, z + 0.78), (x + 0.4, y, z + 0.92), 0.08, 0.08, "white")
        a.bar((x + 0.4, y, z + 0.92), (x + 0.75, y, z + 0.85), 0.1, 0.04, "kawara")
    # 堤防（奥 +Y）と、観察小屋（木・横長の見る窓）
    a.box(-W / 2, W / 2, 12.0, 15.0, 0.0, 1.6, "stone", "gravel")
    hx, hy = 8.0, 10.6
    a.box(hx - 2.2, hx + 2.2, hy - 1.2, hy + 1.2, 0.2, 2.0, "wood", "wood")
    a.box(hx - 1.8, hx + 1.8, hy - 1.25, hy - 1.18, 1.1, 1.4, "kawara")  # 見る窓（暗い）
    a.gable(hx - 2.5, hx + 2.5, hy - 1.6, hy + 1.6, 2.0, 2.7, 0.08, "kawara", "wood")
    for px in (hx - 2.0, hx + 2.0):
        a.box(px - 0.1, px + 0.1, hy - 1.1, hy + 1.1, -0.2, 0.2, "hiwada")
    col = [cbox(-W / 2, W / 2, -10.0, 8.0, -0.6, 0.05), cramp((0.0, 8.0, 0.1), (0.0, 12.0, 1.4), W, 0.8),
           cbox(-W / 2, W / 2, 12.0, 15.0, 0.0, 1.6), cbox(hx - 2.2, hx + 2.2, hy - 1.2, hy + 1.2, 0.0, 2.0)]
    return {"parts": {"_a": a, "_b": w}, "col": col, "size": (W, D), "note": "−Y が海。_b は水みちと海（引き潮のすがた）"}


@place
def umizuri():
    """海づり公園: 岸から沖へのびる長い橋と、先の T の字の釣りの桟橋（実物は沖 およそ 400 m・手すりつき）・岸の管理の建物。
    長さは縮めた（橋 34 studs）。高さ 0 = 海の面"""
    a = Mesh("lm_umizuri", "station")
    W, D = 36.0, 58.0
    deck = 2.0
    y0 = -D / 2
    # 岸（−Y）と管理の建物
    a.box(-10.0, 10.0, y0, y0 + 8.0, -2.0, 1.5, "stone", "stone")
    a.box(-6.0, 4.0, y0 + 1.0, y0 + 5.0, 1.5, 4.0, "panel", "ledge", front="glass")
    a.box(-6.4, 4.4, y0 + 0.6, y0 + 5.4, 4.0, 4.3, "ledge", "ledge")
    # 橋（柱つき・手すり）
    yb0, yb1 = y0 + 8.0, D / 2 - 6.0
    a.box(-1.2, 1.2, yb0, yb1, deck - 0.3, deck, "stone", "stone")
    n = 9
    for k in range(n + 1):
        y = yb0 + (yb1 - yb0) * k / n
        for x in (-1.0, 1.0):
            a.cyl(x, y, 0.22, -2.0, deck - 0.3, "panel", "panel", 6)
    for x in (-1.25, 1.15):
        a.box(x, x + 0.1, yb0, yb1, deck, deck + 0.6, "bay")
    a.box(-1.2, 1.2, y0 + 7.0, yb0, 1.5, 1.5 + (deck - 1.5) * 0.99, "stone", "stone")
    # T の字の桟橋
    tx0, tx1, ty0, ty1 = -16.0, 16.0, yb1, yb1 + 3.6
    a.box(tx0, tx1, ty0, ty1, deck - 0.3, deck, "stone", "stone")
    for k in range(9):
        x = tx0 + 1.0 + k * (tx1 - tx0 - 2.0) / 8
        for y in (ty0 + 0.6, ty1 - 0.6):
            a.cyl(x, y, 0.26, -2.0, deck - 0.3, "panel", "panel", 6)
    for (x0, x1, yy0, yy1) in ((tx0, tx1, ty1 - 0.1, ty1), (tx0, -1.2, ty0, ty0 + 0.1), (1.2, tx1, ty0, ty0 + 0.1),
                               (tx0, tx0 + 0.1, ty0, ty1), (tx1 - 0.1, tx1, ty0, ty1)):
        a.box(x0, x1, yy0, yy1, deck, deck + 0.6, "bay")
    # 桟橋の上の日よけ（2 つ）
    for cx in (-9.0, 9.0):
        for px in (cx - 2.0, cx + 2.0):
            a.cyl(px, ty0 + 1.8, 0.08, deck, deck + 2.0, "panel", "panel", 5)
        a.box(cx - 2.6, cx + 2.6, ty0 + 0.8, ty0 + 2.8, deck + 2.0, deck + 2.15, "soffit", "ledge")
    col = [cbox(-10.0, 10.0, y0, y0 + 8.0, -2.0, 1.5), cbox(-6.0, 4.0, y0 + 1.0, y0 + 5.0, 1.5, 4.3),
           cramp((0.0, y0 + 7.0, 1.5), (0.0, yb0, deck), 2.4, 0.4),
           cbox(-1.2, 1.2, yb0, yb1, 0.0, deck), cbox(tx0, tx1, ty0, ty1, 0.0, deck)]
    return {"parts": {"": a}, "col": col, "size": (W, D), "note": "高さ 0 = 海の面。−Y が岸。手すりの中を歩ける"}


@place
def genkaijima():
    """玄界島: 円すいの形の島（218 m）。南の坂にならぶ家（地震のあと建て直した、段々の町）・港の防波堤と漁船・てっぺんの社"""
    a = Mesh("lm_genkaijima", "dazaifu")
    HS, VS = 0.03 * 1000, 0.07
    kmx, kmy = DEM["genkaijima"]["km"]
    W, D = kmx * HS, kmy * HS
    xs, ys, H = terrain_grid("genkaijima", W, D, 26, 24, VS, sea=True)
    # 格子の西のはしの低い所（となりの陸のかけら）は消す: てっぺんからつながる陸だけ
    pk = max(((i, j) for j in range(len(ys)) for i in range(len(xs))), key=lambda p: H[p[1]][p[0]])
    keep, stack = set(), [pk]
    while stack:
        i, j = stack.pop()
        if (i, j) in keep or not (0 <= i < len(xs) and 0 <= j < len(ys)) or H[j][i] <= 0.0:
            continue
        keep.add((i, j))
        stack += [(i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)]
    for j in range(len(ys)):
        for i in range(len(xs)):
            if (i, j) not in keep:
                H[j][i] = -2.0
    hi = max(max(r) for r in H)
    px, py = xs[pk[0]], ys[pk[1]]
    a.heightfield(xs, ys, H, -2.5, lambda i, j, z, s: "soil" if z < 0.3 else ("rockn" if s > 2.6 else ("grass" if z > hi * 0.9 or (ys[j] < py - 3 and z < hi * 0.6) else "foliage")))
    # 南の坂の家（段ごとに横にならぶ・白いかべ・こい色の屋根）
    k = 0
    for row in range(4):
        yy = py - 6.0 - row * 2.6
        for t in range(9):
            xx = px - 9.0 + t * 2.2 + (row % 2) * 1.1
            z = hf_z(xs, ys, H, xx, yy)
            if z < 0.5 or z > hi * 0.6:
                continue
            a.box(xx - 0.7, xx + 0.7, yy - 0.55, yy + 0.55, z - 0.6, z + 0.9, "white", "white")
            a.gable(xx - 0.8, xx + 0.8, yy - 0.7, yy + 0.7, z + 0.9, z + 1.35, 0.05, "kawara" if (k % 3) else "metal")
            k += 1
    # 港（南の岸）: 防波堤と漁船
    shore = min(((x, y) for j, y in enumerate(ys) for i, x in enumerate(xs) if H[j][i] > 0.0 and y < py), key=lambda p: p[1])
    sx, sy = shore
    a.box(sx - 8.0, sx + 8.0, sy - 2.2, sy - 0.6, -2.0, 0.4, "stone", "stone")
    a.box(sx + 8.0, sx + 9.5, sy - 6.0, sy - 0.6, -2.0, 0.6, "stone", "stone")
    for t in range(3):
        boat(a, sx - 4.0 + t * 3.2, sy - 3.4, -0.25, 2.6, 1.0, 0.45, "white", "glass")
    # てっぺんの社と鳥居
    pz = H[pk[1]][pk[0]]
    a.box(px - 0.6, px + 0.6, py - 0.4, py + 0.6, pz - 0.4, pz + 0.7, "honden", "wood")
    a.gable(px - 0.8, px + 0.8, py - 0.6, py + 0.8, pz + 0.7, pz + 1.1, 0.06, "kawara")
    torii(a, px, py - 1.6, pz - 0.2, 1.0, 1.2, "stone")
    col = tier_colliders(xs, ys, H, (0.02, 0.3, 0.55, 0.8), zmin=0.0, inset=0.8)
    col.append(cbox(sx - 8.0, sx + 8.0, sy - 2.2, sy - 0.6, -2.0, 0.4))
    return {"parts": {"": a}, "col": col, "size": (round(W, 2), round(D, 2)),
            "note": "島 %.0f × %.0f studs・高さ %.1f（1 km = 30 studs・1 m = 0.07 studs）。高さ 0 = 海の面" % (W, D, hi)}


@place
def kyudai():
    """大学の新しいキャンパス: 丘の上の広いキャンパスの、まん中のあたりを縮めたもの（大きな図書館の棟・研究の棟がならぶ・ホールの大きな屋根・
    芝生の広場・並木）。特ちょうのある建物の形はまねない"""
    a = Mesh("lm_kyudai", "station")
    W, D = 62.0, 52.0
    a.box(-W / 2, W / 2, -D / 2, D / 2, -0.3, 0.03, "stone", "stone")
    a.box(-12.0, 12.0, -10.0, 8.0, 0.03, 0.08, "grass", "grass")  # まん中の芝生の広場
    # 研究の棟（長い 5〜6 階の棟が 3 つ・西と東）
    bars = [(-28.0, -16.0, -20.0, 20.0, 6), (16.0, 28.0, -20.0, -2.0, 5), (16.0, 28.0, 4.0, 22.0, 6)]
    tops = []
    for k, (x0, x1, y0, y1, fl) in enumerate(bars):
        h = fl * 4.0 * K
        a.box(x0, x1, y0, y1, 0.03, h, "panel", "roof", front="panel")
        a.box(x0 - 0.1, x1 + 0.1, y0 - 0.1, y1 + 0.1, h, h + 0.3, "ledge", "ledge")
        a.box(x0 + 1.0, x0 + 3.0, y0 + 2.0, y0 + 4.0, h + 0.3, h + 1.0, "panel", "ledge")  # 屋上の機械室
        tops.append((x0, x1, y0, y1, h + 0.3))
    # 図書館の棟（北のまん中・ガラスと石の大きな箱・せり出したひさし）
    lx0, lx1, ly0, ly1 = -12.0, 12.0, 12.0, 24.0
    hl = 5 * 4.0 * K
    a.box(lx0, lx1, ly0, ly1, 0.03, hl, "stone", "roof", front="glass")
    for k in range(9):
        x = lx0 + 0.5 + k * (lx1 - lx0 - 1.0) / 8
        a.box(x - 0.15, x + 0.15, ly0 - 0.3, ly0, 0.03, hl, "stone")
    a.box(lx0 - 1.5, lx1 + 1.5, ly0 - 2.5, ly1 + 0.5, hl, hl + 0.4, "ledge", "roof")
    tops.append((lx0 - 1.5, lx1 + 1.5, ly0 - 2.5, ly1 + 0.5, hl + 0.4))
    # ホール（南のまん中・ゆるいアーチの大きな屋根の、ふつうの形）
    hx0, hx1, hy0, hy1 = -10.0, 10.0, -24.0, -14.0
    a.box(hx0, hx1, hy0, hy1, 0.03, 3.0, "stone", "roof", front="glass")
    prof = [(hx0 - 1.0, 3.0)] + [(hx0 - 1.0 + (hx1 - hx0 + 2.0) * t / 8, 3.0 + 1.8 * math.sin(math.pi * t / 8)) for t in range(1, 8)] + [(hx1 + 1.0, 3.0)]
    roof = prof + [(x, z - 0.35) for (x, z) in reversed(prof)]
    a.extrude_y(roof, hy0 - 1.0, hy1 + 1.0, "panel", "ledge")
    # 並木と街灯（広場をかこむ）
    for k in range(10):
        x = -13.0 + k * 2.9
        for y in (-12.0, 10.0):
            a.cyl(x, y, 0.12, 0.05, 1.3, "wood", "wood", 5)
            a.blob(x, y, 1.8, 0.8, 0.75, 0.75, "leaf", 7, 4)
    for k in range(5):
        y = -10.0 + k * 4.5
        for x in (-14.0, 14.0):
            a.cyl(x, y, 0.12, 0.05, 1.3, "wood", "wood", 5)
            a.blob(x, y, 1.8, 0.8, 0.75, 0.75, "leaf", 7, 4)
    # 自転車置き場の屋根
    a.box(-8.0, 8.0, 9.4, 10.6, 1.2, 1.3, "soffit", "ledge")
    for x in (-7.5, -2.5, 2.5, 7.5):
        a.cyl(x, 10.0, 0.06, 0.03, 1.2, "panel", "panel", 5)
    col = [cbox(x0, x1, y0, y1, 0.0, h) for (x0, x1, y0, y1, h) in tops]
    col += [cbox(hx0, hx1, hy0, hy1, 0.0, 3.0), cbox(hx0 - 1.0, hx1 + 1.0, hy0 - 1.0, hy1 + 1.0, 3.0, 4.2)]
    return {"parts": {"": a}, "col": col, "size": (W, D), "note": "屋上に乗れる（研究の棟・図書館）"}


# =====================================================================================================
#  書き出し・確かめ・見本の絵
# =====================================================================================================
def solid_facts(ob):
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


def export_one(out, ob, setname):
    scene = bpy.context.scene
    mat = bpy.data.materials.get("pbr_" + setname) or bpy.data.materials.new("pbr_" + setname)
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    for o in scene.objects:
        o.select_set(o == ob)
    bpy.context.view_layer.objects.active = ob
    path = os.path.join(out, ob.name + ".fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_tspace=True, use_mesh_modifiers=False, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
    data = open(path, "rb").read()
    for bad in (b"/home/", b"/root", b"/tmp/", b"C:\\Users", b"/Users/", b".png"):
        assert bad not in data, "FBX に PC の場所か画像が入った: %r" % bad
    me = ob.data
    me.calc_loop_triangles()
    lo = [round(min(v.co[k] for v in me.vertices), 3) for k in range(3)]
    hi = [round(max(v.co[k] for v in me.vertices), 3) for k in range(3)]
    uv_ok = all(0 <= q.uv[0] <= 1 and 0 <= q.uv[1] <= 1 for q in me.uv_layers["UVMap"].data)
    return {"file": ob.name + ".fbx", "set": setname, "tris": len(me.loop_triangles), "bytes": len(data),
            "sha256": hashlib.sha256(data).hexdigest(), "uv_in_0_1": uv_ok, "min_studs": lo, "max_studs": hi,
            "bounds_studs": [round(hi[k] - lo[k], 3) for k in range(3)], **solid_facts(ob)}


PLAIN_COLORS = {  # plain の組の、Luau で付けるとよい色（RGB 0〜255）
    "lm_hanahata_b": (236, 120, 170), "lm_hibaru_c": (250, 190, 205), "lm_momiji_b": (214, 72, 40),
    "lm_nokonoshima_b": (240, 150, 190),
}


def material_for(setname, name):
    """見本の絵だけの素材（上げてある画像のリポジトリの控え）"""
    key = "show_" + (name if setname == "plain" else setname)
    if bpy.data.materials.get(key):
        return bpy.data.materials[key]
    mat = bpy.data.materials.new(key)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    if setname == "plain":
        c = PLAIN_COLORS.get(name, (220, 220, 220))
        bsdf.inputs["Base Color"].default_value = (c[0] / 255) ** 2.2, (c[1] / 255) ** 2.2, (c[2] / 255) ** 2.2, 1
        bsdf.inputs["Roughness"].default_value = 0.8
        return mat
    if setname == "dazaifu":
        base = os.path.join(REPO, "assets", "meshes", "town13", "town13_dazaifu_%s.png")
    else:
        base = os.path.join(REPO, "assets", "textures", "real_block", "stage_j", setname + "_%s.png")
    for kind, sock in (("color", "Base Color"), ("roughness", "Roughness"), ("metalness", "Metallic")):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(base % kind, check_existing=True)
        t.interpolation = "Closest"
        if kind != "color":
            t.image.colorspace_settings.name = "Non-Color"
        nt.links.new(t.outputs["Color"], bsdf.inputs[sock])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(base % "normal", check_existing=True)
    t.image.colorspace_settings.name = "Non-Color"
    nt.links.new(t.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def render_preview(out, lid, objs, size):
    scene = bpy.context.scene
    if not scene.camera:
        world = bpy.data.worlds.new("W")
        scene.world = world
        world.use_nodes = True
        bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
        bg.inputs[0].default_value = (0.62, 0.74, 0.9, 1)
        bg.inputs[1].default_value = 0.9
        sun = bpy.data.lights.new("Sun", "SUN")
        sun.energy, sun.angle = 3.4, math.radians(2.0)
        so = bpy.data.objects.new("Sun", sun)
        so.rotation_euler = (math.radians(48), 0, math.radians(-35))
        scene.collection.objects.link(so)
        cam = bpy.data.cameras.new("C")
        co = bpy.data.objects.new("C", cam)
        scene.collection.objects.link(co)
        scene.camera = co
        scene.render.engine = "CYCLES"
        scene.cycles.device = "CPU"
        scene.cycles.samples = int(os.environ.get("LM_SAMPLES", "24"))
        scene.cycles.use_denoising = True
        scene.view_settings.view_transform = "AgX"
        scene.render.resolution_x, scene.render.resolution_y = 960, 640
        sea = bpy.data.meshes.new("SeaMesh")
        bm = bmesh.new()
        bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=400)
        bm.to_mesh(sea)
        bm.free()
        so2 = bpy.data.objects.new("Sea", sea)
        so2.location = (0, 0, -0.35)
        scene.collection.objects.link(so2)
        sm = bpy.data.materials.new("sea")
        sm.use_nodes = True
        sb = next(n for n in sm.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        sb.inputs["Base Color"].default_value = (0.08, 0.22, 0.32, 1)
        sb.inputs["Roughness"].default_value = 0.25
        sea.materials.append(sm)
    for o in scene.objects:
        if o.type == "MESH" and o.name != "Sea":
            o.hide_render = o not in objs
    W, D = size
    hmax = max(max(v.co.z for v in o.data.vertices) for o in objs)
    R = max(W, D) * 0.95 + hmax * 0.6
    co = scene.camera
    co.data.angle = math.radians(42)
    look = Vector((0, 0, hmax * 0.25))
    loc = Vector((-R * 0.62, -R * 0.95, R * 0.55 + hmax * 0.4))
    co.location = loc
    co.rotation_euler = (look - loc).to_track_quat("-Z", "Y").to_euler()
    tmp = os.path.join(bpy.app.tempdir or "/tmp", "lm100_%s.png" % lid)
    scene.render.filepath = tmp
    bpy.ops.render.render(write_still=True, scene=scene.name)
    try:  # リポジトリが重くならないよう、JPEG（960 × 640・質 82）にする
        from PIL import Image
        Image.open(tmp).convert("RGB").save(os.path.join(out, "%s.jpg" % lid), quality=82, optimize=True)
        os.remove(tmp)
    except ImportError:
        os.replace(tmp, os.path.join(out, "%s.png" % lid))


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = os.path.abspath(args[0] if args else os.path.join(REPO, "assets", "meshes", "lm100"))
    preview = "preview" in args
    only = None
    for a_ in args:
        if a_.startswith("only="):
            only = set(a_[5:].split(","))
    pv_dir = os.path.join(DOC, "preview")
    os.makedirs(out, exist_ok=True)
    os.makedirs(pv_dir, exist_ok=True)
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    report_path = os.path.join(out, "lm100_west_kit.json")
    col_path = os.path.join(out, "lm100_west_colliders.json")
    report = json.load(open(report_path, encoding="utf-8")) if (only and os.path.exists(report_path)) else {}
    cols = json.load(open(col_path, encoding="utf-8")) if (only and os.path.exists(col_path)) else {}
    report["_comment"] = ("TOWN-LM100 west 組（assets/blender/lm100_west_kit.py が書く）。1 つの FBX = 1 つの MeshPart。基準点 = 底のまん中（原点）・"
                          "正面 −Y・高さ 0 = その場所の地面（島・海の物は海の面）。set = Studio ではる上げてある画像の組（plain は画像なし・color の色）。")
    report.setdefault("places", {})
    for lid, fn in REG.items():
        if only and lid not in only and lid[3:] not in only:
            continue
        r = fn()
        objs, parts = [], {}
        for suf, m in r["parts"].items():
            ob = m.done()
            info = export_one(out, ob, m.setname)
            if m.setname == "plain":
                info["color"] = list(PLAIN_COLORS.get(ob.name, (220, 220, 220)))
            parts[ob.name] = info
            objs.append(ob)
            assert info["open_edges"] == 0 and info["mixed_edges"] == 0 and info["inside_out_shells"] == 0, (ob.name, info)
            assert info["uv_in_0_1"], ob.name
        assert len(r["col"]) <= 10, (lid, len(r["col"]))
        tris = sum(p["tris"] for p in parts.values())
        report["places"][lid] = {"triangles": tris, "size_studs": list(r["size"]), "parts": parts, "colliders": len(r["col"]), "note": r.get("note", "")}
        cols[lid] = r["col"]
        print("PLACE %-22s tris %5d parts %d col %d  %s" % (lid, tris, len(parts), len(r["col"]), r.get("note", "")))
        if preview:
            for ob in objs:
                ob.data.materials.clear()
                ob.data.materials.append(material_for(parts[ob.name]["set"], ob.name))
            render_preview(pv_dir, lid, objs, r["size"])
        for ob in objs:
            ob.hide_render = True
    report["total_triangles"] = sum(p["triangles"] for p in report["places"].values())
    report["places"] = dict(sorted(report["places"].items()))
    json.dump(report, open(report_path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    cols = dict(sorted((k, v) for k, v in cols.items() if not k.startswith("_")))
    cols = {"_comment": "TOWN-LM100 west 組の当たり（Town13Colliders.json と同じ形。部品の基準点から見た studs・x = 横・y = 高さ・z = Blender の Y）", **cols}
    json.dump(cols, open(col_path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("TOTAL", report["total_triangles"], "places", len(report["places"]))


if __name__ == "__main__":
    main()
