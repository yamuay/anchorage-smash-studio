"""TOWN-026: 1/13 の新しい街の「太宰府・宝満山」を、作り直した 16 か所（博多駅・ドームなど）と同じ作り方で、実物らしく作り直す。

TOWN-020 の版（今の街の build_fukuoka_town.py を読みこんで動かしただけ・頂点カラー＋町の画像）を置きかえる。
今度は、このスクリプトだけで形と画像を作る（今の街のスクリプトは読まない）。新しい画像の組は 1 つ: dazaifu（1024 の 4 枚）。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    python3 assets/blender/town13_dazaifu_kit.py -- <出力フォルダ> [size]     （クラウドの pip の bpy 5.3.0）
    blender --background --factory-startup --python assets/blender/town13_dazaifu_kit.py -- <出力フォルダ> [size]
    size = 0 なら形だけを調べる（画像と FBX を書かない）。DAZAIFU_PREVIEW=1 なら、確かめる絵も書く（Cycles・CPU）。
出力（Model の名前・メッシュの名前は TOWN-020 の版と同じ。基準点 = 街の基準点の目印 Origin_Marker_<Model>）:
    town13_dazaifu.fbx            Town13Dazaifu            地面の上の物・宝満山・遠くの山（画像 dazaifu）
    town13_dazaifu_landmark.fbx   Town13DazaifuLandmark    楼門・本殿・回廊（画像 dazaifu）
    town13_dazaifu_season.fbx     Town13DazaifuSeason      季節で色が変わる葉 Season_Plum・Season_Maple（画像なし・色は WorldClockService）
    town13_dazaifu_breakables.fbx Town13DazaifuBreakables  こわせる家 Brk_dh01〜dh12・博物館 Brk_dzmuseum（＋_Glass）（画像 dazaifu）
    town13_dazaifu_color/_normal/_roughness/_metalness.png 画像の組 dazaifu（1024・5 × 4 の格子・まわり 32 画素）
    town13_dazaifu_kit.json       三角形・大きさ・SHA-256・使う画像・こわせる建物の一覧

数字のもと（2026-12-02 に文章だけを読んだ。写真はトレースしない）:
- 国土交通省 観光庁 多言語解説文 R5-00333（太宰府天満宮 本殿）: 本殿の屋根は ひのきの皮を重ねた 檜皮葺（ひわだぶき）・約 430 年前に建てた
- 同 R5-00327（宝満山）: 高さ 829 m・山頂に特ちょうのある岩・南から見ると三角に近い・石がきと石段が残る
- 形の大きさは、今の当たり（src/server/Town13Dazaifu.luau）に合わせる（当たりは変えない）。そのほかは、ふつうの神社・町家の形からの設計値
  （楼門は 2 階だての門で、正面だけ下の屋根がある形・本殿は前の屋根が長い形と、まん中の丸い屋根・回廊は朱の柱と白いかべ・
  宝満山は 花こう岩のような明るい灰色の岩はだ）
会社・神社・お店の名前・紋・ロゴ・写真なし（面のもようは全部このスクリプトの計算）。博物館は「ガラスの箱と、ゆるい波の屋根」という
ふつうの形にし、実物の屋根の形は写さない。形を使ってよいかは、公開の前に見直す。
座標: Blender の (x, y, z) = 新しい街の (x, z, 高さ)。数字は今の街の座標（Luau と同じ）で書き、y に MOVE.z（24）を足す。正面 = -Y（扉の側）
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
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", ".."))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(ARGS[0]) if ARGS else os.path.join(REPO, "assets", "meshes", "town13")
SIZE = int(ARGS[1]) if len(ARGS) > 1 else 1024
os.makedirs(OUT, exist_ok=True)

# 新しい街へのずれ（Town13Layout.MOVE.dazaifu と同じでないと止める）
DX, DZ = 0.0, 24.0
_layout = open(os.path.join(REPO, "src", "shared", "Town13Layout.luau"), encoding="utf-8").read()
_m = re.search(r"dazaifu\s*=\s*\{\s*x\s*=\s*(-?[\d.]+)\s*,\s*z\s*=\s*(-?[\d.]+)\s*\}", _layout)
assert _m and float(_m.group(1)) == DX and float(_m.group(2)) == DZ, "Town13Layout.MOVE.dazaifu とずれの数がちがう"
FAR_EXTRA = 42.0 - DZ  # 遠くの山なみだけ、奥の壁のずれ（250 → 292）に合わせてさらに動かす（Luau の FAR_EXTRA と同じ）
HS = json.load(open(os.path.join(REPO, "src", "shared", "HomanShape.json"), encoding="utf-8"))  # 読むだけ
PROPS = json.load(open(os.path.join(REPO, "src", "shared", "TownPropsLayout.json"), encoding="utf-8"))  # 読むだけ（参道の店の場所）

for ob in list(bpy.data.objects):  # pip の bpy の、はじめの箱などを消す
    bpy.data.objects.remove(ob)
scene = bpy.context.scene


def Y(z_old):
    """今の街の z → Blender の y（新しい街の z）"""
    return z_old + DZ


# ---- 画像の置き場所（1024 のときの画素・左下が 0）。5 × 4 の格子・1 マス 140・まわり 32 画素のばす ----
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


def rect_ring(cx, cy, hw, hd, z, lift=0.0, n=3):
    """四角の屋根のふち（角ほど lift だけ高い＝そり）。左まわり・4n 点"""
    pts = []
    corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for c in range(4):
        (ax, ay), (bx, by) = corners[c], corners[(c + 1) % 4]
        for q in range(n):
            t = q / n
            edge = abs(2 * t - 1) if q else 1.0
            pts.append((cx + hw * (ax + (bx - ax) * t), cy + hd * (ay + (by - ay) * t), z + lift * edge ** 2))
    return pts


def hip_roof(m, cx, cy, z, hw, hd, over, h, thw, thd, lift, thick, roof="hiwada", under="wood", edge="wood", n=4):
    """寄棟・入母屋のような屋根（下の面 → 軒のふち → 屋根の面 → 棟）。z = 軒の下の高さ（かべの上）"""
    rings = [rect_ring(cx, cy, hw, hd, z, 0.0, n), rect_ring(cx, cy, hw + over, hd + over, z - 0.2, lift, n),
             rect_ring(cx, cy, hw + over, hd + over, z - 0.2 + thick, lift, n),
             rect_ring(cx, cy, (hw + over) * 0.55 + thw * 0.45, (hd + over) * 0.55 + thd * 0.45, z + h * 0.42, lift * 0.35, n),
             rect_ring(cx, cy, thw, thd, z + h, lift * 0.1, n)]
    m.loft(rings, [under, edge, roof, roof], (under, roof), tile=None, vband=[(0, 1), (0, 0.25), (0, 0.6), (0.6, 1)])


def gable_x(m, x0, x1, yc, d_half, z_eave, h, over_y, thick, roof="hiwada", gable="wood", sag=0.25, segs=3):
    """切妻（棟が x 向き）。断面（y・z）を x へ押し出す。そり（sag）は屋根の面を少しへこませる"""
    ys = []
    for q in range(segs + 1):  # 前の軒 → 棟
        t = q / segs
        ys.append((yc - (d_half + over_y) * (1 - t), z_eave + h * t - sag * math.sin(math.pi * t)))
    for q in range(1, segs + 1):  # 棟 → うしろの軒
        t = q / segs
        ys.append((yc + (d_half + over_y) * t, z_eave + h * (1 - t) - sag * math.sin(math.pi * t)))
    top = ys
    bot = [(a, b - thick) for (a, b) in reversed(top)]
    profile = top + bot
    edges = [roof] * (len(top) - 1) + [gable] + [gable] * (len(bot) - 1) + [gable]
    m.extrude(profile, [x0, x1], "x", edges, gable)


def gable_y(m, y0, y1, xc, w_half, z_eave, h, over_x, thick, roof="kawara", gable="wood", sag=0.2, segs=3):
    """切妻（棟が y 向き）"""
    top = []
    for q in range(segs + 1):
        t = q / segs
        top.append((xc - (w_half + over_x) * (1 - t), z_eave + h * t - sag * math.sin(math.pi * t)))
    for q in range(1, segs + 1):
        t = q / segs
        top.append((xc + (w_half + over_x) * t, z_eave + h * (1 - t) - sag * math.sin(math.pi * t)))
    bot = [(a, b - thick) for (a, b) in reversed(top)]
    edges = [roof] * (len(top) - 1) + [gable] * (len(bot) + 1)
    m.extrude(top + bot, [y0, y1], "y", edges, gable)


def attic(m, a0, a1, b0, b1, z0, h, axis, cell="machiya", sub=(0.0, 1.0, 0.6, 1.0)):
    """切妻の下の三角のかべ（妻かべ）。axis = 棟の向き（"x" か "y"）。a0〜a1 = 棟の向きの長さ・b0〜b1 = はば"""
    prof = [(b0, z0), (b1, z0), ((b0 + b1) / 2, z0 + h)]
    m.extrude(prof, [a0, a1], axis, cell, cell, sub=sub)


# =============================== 太宰府（地面の上・Town13Dazaifu） ===============================
RNG = random.Random(2026)


def ground(m):
    """参道のしき石・境内の白い砂利・楼門から本殿への石だたみ・宝満山への道（どれも当たりなしの薄い板）"""
    m.slab(15, 25, Y(149.5), Y(172), 0.0, 0.06, "stone", 2.5)
    m.slab(0, 40, Y(188), Y(244), 0.0, 0.05, "gravel", 4.0)
    m.slab(16.5, 23.5, Y(188.8), Y(222), 0.05, 0.08, "stone", 2.33)
    m.slab(25, 58, Y(153.5), Y(159.5), 0.0, 0.05, "soil", 3.0)
    # 池のふちの石（池は TOWN-019 の水。ふちだけ）: Town13Layout.WATER.dazaifu = x 4〜36・z 172〜188（今の街）
    for (x0, x1, z0, z1) in ((3.4, 17.4, 171.4, 172.0), (22.6, 36.6, 171.4, 172.0), (3.4, 17.4, 188.0, 188.6), (22.6, 36.6, 188.0, 188.6),
                             (3.4, 4.0, 172.0, 188.0), (36.0, 36.6, 172.0, 188.0)):
        m.box(x0, x1, Y(z0), Y(z1), -0.4, 0.22, "white", "stone", tile=2.0)
    for (x, z, r) in ((6.0, 173.2, 0.8), (33.5, 186.8, 0.9), (9.5, 187.0, 0.6), (30.0, 173.0, 0.7), (4.8, 180.0, 0.7)):
        m.ell(x, Y(z), 0.1, r * 1.3, r, r * 0.8, "rock", 7, 3, 0.18, int(x * 10), flat=-0.3)


def stone_torii(m, x, z, w, h):
    """石の鳥居（柱の上の笠木は両はしがそり上がる）。柱の当たり = Luau の K.torii（はば w・高さ h・柱の太さ 0.69）"""
    t = max(0.5, h * 0.09)
    r = t * 1.1 / 2
    for s in (-1, 1):
        px = x + s * w / 2
        m.cyl(px, Y(z), r * 1.05, r * 0.92, 0.0, h, "white", seg=10)
        m.cyl(px, Y(z), r * 1.6, r * 1.15, 0.0, 0.45, "stone", seg=10)  # 亀腹（下の台）
    # 笠木（上の横木）: そりのある断面を x へ押し出す
    half = w / 2 * 1.35
    zs = h + 0.05
    top = []
    n = 8
    for q in range(n + 1):
        u = -1 + 2 * q / n
        top.append((x + half * u, zs + t * 0.95 + 0.42 * u ** 4))
    bot = [(a, b - t * 0.9) for (a, b) in reversed(top)]
    prof = top + bot
    m.new_solid()
    rings = [[(a, Y(z) + d, b) for (a, b) in prof] for d in (-t * 0.62, t * 0.62)]
    nn = len(prof)
    for i in range(nn):
        j = (i + 1) % nn
        m.poly([rings[0][i], rings[0][j], rings[1][j], rings[1][i]], "white")
    m.poly(rings[1], "white")
    m.poly(list(reversed(rings[0])), "white")
    m.box(x - w / 2 * 1.12, x + w / 2 * 1.12, Y(z) - t * 0.32, Y(z) + t * 0.32, h * 0.74, h * 0.74 + t * 0.7, "white")  # 貫
    m.box(x - 0.35, x + 0.35, Y(z) - t * 0.3, Y(z) + t * 0.3, h * 0.74 + t * 0.7, zs, "stone")  # 額束


def lantern(m, x, z, s=1.0, z0=0.0):
    """石の灯ろう（台・竿・火袋・笠・宝珠）。竿の当たり = Luau の K.lantern（0.5 角・高さ 1.6）"""
    yy = Y(z)
    m.box(x - 0.42 * s, x + 0.42 * s, yy - 0.42 * s, yy + 0.42 * s, z0, z0 + 0.25 * s, "stone")
    m.cyl(x, yy, 0.21 * s, 0.18 * s, z0 + 0.25 * s, z0 + 1.45 * s, "white", seg=6)
    m.box(x - 0.38 * s, x + 0.38 * s, yy - 0.38 * s, yy + 0.38 * s, z0 + 1.45 * s, z0 + 1.62 * s, "stone")
    m.box(x - 0.3 * s, x + 0.3 * s, yy - 0.3 * s, yy + 0.3 * s, z0 + 1.62 * s, z0 + 2.08 * s, "white", "stone")
    m.loft([rect_ring(x, yy, 0.56 * s, 0.56 * s, z0 + 2.06 * s, 0.05 * s, 1), rect_ring(x, yy, 0.56 * s, 0.56 * s, z0 + 2.16 * s, 0.05 * s, 1),
            rect_ring(x, yy, 0.12 * s, 0.12 * s, z0 + 2.42 * s, 0.0, 1)], ["stone", "stone"], ("stone", "stone"))
    m.cyl(x, yy, 0.13 * s, 0.0, z0 + 2.42 * s, z0 + 2.68 * s, "stone", seg=6)


def shop(m, x, z, yaw):
    """参道の店（平入りの町家・1 階は格子と、字のないのれん）。当たり = Luau の Shop_Body（はば 5・おく 4.55・高さ 3.2）"""
    fx = 1 if yaw > 0 else -1  # 正面の向き（+x か -x）
    bx = x + fx * 0.025
    x0, x1, y0, y1 = bx - 2.275, bx + 2.275, Y(z) - 2.5, Y(z) + 2.5
    front = x1 if fx > 0 else x0
    back = x0 if fx > 0 else x1
    # 1 階の正面（格子とのれん）と、ほかの面（町家のかべ）
    m.box(x0, x1, y0, y1, 0.0, 0.22, "stone")
    m.new_solid()
    corners = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    lo = [(a, b, 0.22) for a, b in corners]
    mid = [(a, b, 2.2) for a, b in corners]
    hi = [(a, b, 3.05) for a, b in corners]
    for k in range(4):
        j = (k + 1) % 4
        a, b = corners[k], corners[j]
        is_front = abs(a[0] - front) < 1e-6 and abs(b[0] - front) < 1e-6
        m.poly([lo[k], lo[j], mid[j], mid[k]], "shopfront" if is_front else "machiya", [(0, 0), (1, 0), (1, 1), (0, 1)],
               (0, 1, 0, 1) if is_front else (0, 1, 0, 0.55))
        m.poly([mid[k], mid[j], hi[j], hi[k]], "machiya", [(0, 0), (1, 0), (1, 1), (0, 1)], (0, 1, 0.55, 1.0))
    m.poly(hi, "wood")
    m.poly(list(reversed(lo)), "wood")
    # 1 階の上のひさし（正面だけ・瓦）
    ez = 2.25
    if fx > 0:
        prof = [(front, ez + 0.5), (front + 0.85, ez), (front + 0.85, ez - 0.1), (front, ez + 0.4)]
    else:
        prof = [(front, ez + 0.5), (front, ez + 0.4), (front - 0.85, ez - 0.1), (front - 0.85, ez)]
    m.new_solid()
    rr = [[(a, yy, b) for (a, b) in prof] for yy in (y0 - 0.15, y1 + 0.15)]
    for i in range(4):
        j = (i + 1) % 4
        m.poly([rr[0][i], rr[0][j], rr[1][j], rr[1][i]], "kawara")
    m.poly(rr[1], "wood")
    m.poly(list(reversed(rr[0])), "wood")
    # 2 階の屋根（切妻・棟は通りと平行＝ y 向き）
    gable_y(m, y0 - 0.35, y1 + 0.35, bx, 2.275, 3.0, 1.2, 0.55, 0.16, "kawara", "wood", 0.12, 3)
    attic(m, y0, y1, x0, x1, 3.04, 0.95, "y")
    m.box(bx - 0.14, bx + 0.14, y0 - 0.3, y1 + 0.3, 4.12, 4.36, "kawara")  # 棟瓦
    _ = back


def ox_statue(m, x, z):
    """うしの像（青銅・ねそべった形・頭はなでられて明るい）。台の当たり = Luau の Ox_Base"""
    yy = Y(z)
    m.box(x - 2.1, x + 2.1, yy - 1.2, yy + 1.2, 0.0, 0.6, "white", "stone")
    dark, worn = (0.0, 0.55, 0.0, 1.0), (0.62, 1.0, 0.0, 1.0)
    m.ell(x - 0.1, yy, 1.35, 1.6, 0.92, 0.82, "bronze", 10, 5, 0.04, 11, dark, flat=-0.55)
    m.ell(x - 1.35, yy, 1.4, 0.55, 0.78, 0.68, "bronze", 8, 4, 0.03, 12, dark)  # 腰
    m.ell(x + 1.25, yy, 1.62, 0.5, 0.5, 0.55, "bronze", 8, 4, 0.03, 13, dark)  # 首
    m.ell(x + 1.75, yy, 1.62, 0.55, 0.44, 0.42, "bronze", 8, 4, 0.03, 14, worn)  # 頭（明るい）
    m.ell(x + 2.18, yy, 1.5, 0.26, 0.3, 0.26, "bronze", 6, 3, 0.0, 15, worn)  # 鼻
    for s in (-1, 1):
        m.bar((x + 1.65, yy + s * 0.3, 1.95), (x + 1.85, yy + s * 0.72, 2.32), 0.12, 0.12, "bronze", worn)  # 角
        m.ell(x + 1.55, yy + s * 0.5, 1.75, 0.12, 0.22, 0.1, "bronze", 5, 2, 0.0, 16, dark)  # 耳
        m.ell(x + 0.9, yy + s * 0.7, 0.85, 0.55, 0.3, 0.26, "bronze", 6, 3, 0.0, 17, dark)  # 前足
        m.ell(x - 1.0, yy + s * 0.76, 0.86, 0.6, 0.28, 0.27, "bronze", 6, 3, 0.0, 18, dark)  # うしろ足
    m.bar((x - 1.85, yy, 1.5), (x - 2.0, yy + 0.4, 0.75), 0.1, 0.1, "bronze", dark)  # しっぽ


def arc_bridge(m, x, pts, width, flat=False):
    """池の橋（朱の手すり・木の床）。pts = [(今の z, 上の面の高さ)]。当たりの板と同じ折れ線の上に、細かい弧をのせる"""
    top = [(Y(z), h) for z, h in pts]
    bot = [(a, b - 0.42) for (a, b) in reversed(top)]
    m.extrude(top + bot, [x - width / 2, x + width / 2], "x", ["wood"] * (len(top) - 1) + ["verm"] * (len(bot) + 1), "verm")
    for s in (-1, 1):
        rx = x + s * (width / 2 - 0.15)
        for i in range(len(top) - 1):
            (ya, ha), (yb, hb) = top[i], top[i + 1]
            m.bar((rx, ya, ha + 0.95), (rx, yb, hb + 0.95), 0.18, 0.16, "verm")  # 上の手すり
            m.bar((rx, ya, ha + 0.42), (rx, yb, hb + 0.42), 0.12, 0.1, "verm")  # 下の横木
        for k in ([] if flat else range(0, len(top), 2)):  # 平らな橋の柱は、となりの丸い橋の柱と同じ所なので作らない（重なるとちらつく）
            ya, ha = top[k]
            m.box(rx - 0.13, rx + 0.13, ya - 0.13, ya + 0.13, ha - 0.05, ha + 1.05, "verm")
            m.cyl(rx, ya, 0.14, 0.0, ha + 1.05, ha + 1.35, "gold", seg=6)  # 擬宝珠


def build_dazaifu(m):
    ground(m)
    stone_torii(m, 20, 155, 7, 7)
    for z in (159, 164, 169):
        lantern(m, 14, z)
        lantern(m, 26, z)
    lantern(m, 13, 204, 1.2)
    lantern(m, 27, 204, 1.2)
    # 参道の店 6 けんは、TownProps のくり返し部品（shop_a・shop_b）が 1 けんずつ置き、こわせる店として登録される
    # （TownSmashService の PROP_BUILDINGS）。ここで動かない景色に焼きこまない（Codex PR #195 P2）。shop() は使わないが、形の案として残す
    ox_statue(m, 40.3, 166)

    def arc(z0, y0, z1, y1, peak, n=8):
        out = []
        for i in range(n + 1):
            t = i / n
            out.append((z0 + (z1 - z0) * t, y0 + (y1 - y0) * t + (peak - max(y0, y1)) * math.sin(math.pi * t)))
        return out
    arc_bridge(m, 20, arc(171.2, 0.0, 178.8, 0.5, 2.1), 5)
    arc_bridge(m, 20, [(178.8, 0.5), (181.2, 0.5)], 5, flat=True)
    arc_bridge(m, 20, arc(181.2, 0.5, 188.8, 0.0, 2.1), 5)
    m.box(18, 22, Y(178.8), Y(181.2), -2.2, 0.08, "white", "stone")  # 平らな橋の下の石の台
    # 飛梅のまわりの玉垣（朱の低いさく）
    for (x0, x1, z0, z1) in ((28.8, 33.2, 214.9, 215.1), (28.8, 33.2, 218.9, 219.1), (28.8, 29.0, 215.1, 218.9), (33.0, 33.2, 215.1, 218.9)):
        m.box(x0, x1, Y(z0), Y(z1), 0.5, 0.65, "verm")
    for xx in (28.9, 33.1):
        for zz in (215, 219):
            m.box(xx - 0.1, xx + 0.1, Y(zz) - 0.1, Y(zz) + 0.1, 0.0, 0.8, "verm")


# =============================== 楼門・本殿・回廊（Town13DazaifuLandmark） ===============================
def romon(m):
    """楼門: 2 階だての朱の門。当たり = 左右の箱（x 12.5〜16.5・23.5〜27.5・z 192.5〜195.5・高さ 5）、まん中はくぐれる（はば 7）。
    正面（池の側・-y）だけ下の屋根があり、うしろ（本殿の側）は上の屋根が 1 つに見える形にした"""
    y0, y1 = Y(192.5), Y(195.5)
    for (x0, x1) in ((12.5, 16.5), (23.5, 27.5)):
        m.box(x0 - 0.1, x1 + 0.1, y0 - 0.1, y1 + 0.1, 0.0, 0.5, "stone", tile=2.0)
        m.box(x0, x1, y0, y1, 0.5, 5.0, "honden", "verm")
    for xx in (16.9, 23.1):  # まん中の通り道の柱（当たりは左右の箱だけ。柱は箱のふちに合わせる）
        for yy in (y0 + 0.2, y1 - 0.2):
            m.cyl(xx - (0.4 if xx < 20 else -0.4), yy, 0.3, 0.3, 0.0, 5.0, "verm", seg=8)
    m.box(12.5, 27.5, y0, y1, 5.0, 6.0, "verm", "wood")  # 1 階の上のはり
    m.box(16.5, 23.5, y0 + 1.25, y1 - 1.25, 4.45, 5.0, "white")  # 通り道の上の板（額のかわり・字なし）
    # 正面の下の屋根（ひわだ・前へ 2.2 出る）
    prof = [(y0 + 0.2, 6.75), (y0 - 2.1, 5.85), (y0 - 2.1, 5.6), (y0 + 0.2, 6.4)]
    m.extrude(prof, [10.6, 29.4], "x", ["hiwada", "wood", "wood", "wood"], "wood")
    # 2 階（白いかべに朱の柱）と、まわりの縁
    m.box(13.6, 26.4, y0 - 0.1, y1 + 0.1, 6.0, 6.45, "wood")
    m.box(14.0, 26.0, y0 + 0.3, y1 - 0.3, 6.45, 9.2, "honden", "wood")
    # 上の屋根（入母屋に近い形・角がそり上がる）。うしろの軒は低く長く（うしろから見て 1 つの屋根に見える）
    hip_roof(m, 20, (y0 + y1) / 2, 9.15, 6.0, 1.2, 2.4, 2.6, 5.6, 0.25, 0.75, 0.3, "hiwada", "wood", "wood", 4)
    prof = [(y1 - 0.3, 9.2), (y1 + 2.6, 6.9), (y1 + 2.6, 6.6), (y1 - 0.3, 8.8)]
    m.extrude(prof, [12.0, 28.0], "x", ["hiwada", "wood", "wood", "wood"], "wood")
    m.box(14.0, 26.0, (y0 + y1) / 2 - 0.3, (y0 + y1) / 2 + 0.3, 11.72, 12.15, "hiwada")  # 棟
    for xx in (14.0, 26.0):
        m.box(xx - 0.18, xx + 0.18, (y0 + y1) / 2 - 0.28, (y0 + y1) / 2 + 0.28, 11.7, 12.35, "gold")  # 棟のはしの飾り（字・紋なし）


def honden(m):
    """本殿: 前の屋根が長くのびる形（ひのきの皮の屋根）と、正面まん中の丸い屋根。
    当たり = 台（x 9.4〜30.6・z 223.4〜234.6・高さ 0.6）・本体（x 10〜30・z 224〜234・高さ 0.6〜5.6）・石段（x 15〜25・z 220〜223.4・高さ 0.3）"""
    m.box(9.4, 30.6, Y(223.4), Y(234.6), 0.0, 0.6, "white", "stone", tile=2.6)
    m.box(15, 25, Y(220), Y(223.4), 0.0, 0.3, "stone", tile=2.5)
    m.box(15.5, 24.5, Y(221.2), Y(223.4), 0.3, 0.6, "stone", tile=2.25)
    # 本体（朱の柱と白いかべの絵・5 間 × 4 間）
    m.box(10, 30, Y(224), Y(234), 0.6, 5.6, "honden", "wood", tile=4.0)
    m.box(9.8, 30.2, Y(223.8), Y(234.2), 0.6, 1.1, "verm", tile=4.0)  # 縁の下の帯
    m.box(9.85, 30.15, Y(223.85), Y(234.15), 4.85, 5.6, "verm", tile=4.0)  # 上のはり（組物の帯）
    # 屋根: 前（-y）へ長くのびる切妻を x へ押し出す
    yb, yf = Y(234) + 1.6, Y(220.0)
    ridge_y, ridge_z = Y(229.6), 10.2
    top = []
    n = 4
    for q in range(n + 1):  # 前の軒 → 棟（そりで少しへこむ）
        t = q / n
        top.append((yf + (ridge_y - yf) * t, 4.25 + (ridge_z - 4.25) * t - 0.45 * math.sin(math.pi * t)))
    for q in range(1, n + 1):  # 棟 → うしろの軒
        t = q / n
        top.append((ridge_y + (yb - ridge_y) * t, ridge_z + (5.65 - ridge_z) * t - 0.3 * math.sin(math.pi * t)))
    bot = [(yb, 5.25), (Y(234), 5.55), (Y(224), 5.55), (yf, 3.9)]
    edges = ["hiwada"] * (len(top) - 1) + ["wood"] * (len(bot) + 1)
    m.extrude(top + bot, [7.25, 32.75], "x", edges, "wood")
    m.box(13.0, 27.0, ridge_y - 0.38, ridge_y + 0.38, ridge_z - 0.2, ridge_z + 0.35, "hiwada")  # 棟
    for xx in (13.2, 26.8):
        m.box(xx - 0.18, xx + 0.18, ridge_y - 0.4, ridge_y + 0.4, ridge_z, ridge_z + 0.75, "gold")
    for k in range(5):  # 棟の上の金の飾り（字・紋なし）
        xx = 15.5 + k * 2.25
        m.box(xx - 0.22, xx + 0.22, ridge_y - 0.6, ridge_y + 0.6, ridge_z + 0.3, ridge_z + 0.55, "gold")
    # 正面まん中の丸い屋根（向拝の上・まん中が高く、両はしが外へはねる）
    prof = []
    n = 10
    for q in range(n + 1):
        u = -1 + 2 * q / n
        bump = 0.5 * (1 + math.cos(math.pi * u))
        prof.append((20 + 4.9 * u, 4.35 + 1.35 * bump ** 1.3 - 0.18 * abs(u) ** 6))
    prof += [(a, b - 0.32) for (a, b) in reversed(prof)]
    m.extrude(prof, [Y(219.6), Y(222.8)], "y", ["hiwada"] * n + ["wood"] * (n + 2), "verm")
    for xx in (16.5, 23.5):  # 向拝の柱（当たりなし）
        m.cyl(xx, Y(220.6), 0.3, 0.3, 0.3, 4.3, "verm", seg=8)
    m.bar((16.5, Y(220.6), 3.95), (23.5, Y(220.6), 3.95), 0.3, 0.3, "verm")
    m.box(18.9, 21.1, Y(222.1), Y(223.1), 0.6, 1.4, "wood")  # さい銭箱（字なし）


def corridor(m, x0, x1, z0, z1, along):
    """回廊: 朱の柱・白いかべと連子窓の絵・ひのきの皮の屋根。当たり = Luau の箱（高さ 3.4）"""
    y0, y1 = Y(z0), Y(z1)
    m.box(x0 - 0.05, x1 + 0.05, y0 - 0.05, y1 + 0.05, 0.0, 0.35, "stone", tile=3.0)
    m.box(x0, x1, y0, y1, 0.35, 2.65, "renji", "wood", tile=3.0)
    if along == "y":
        gable_y(m, y0 - 0.2, y1 + 0.2, (x0 + x1) / 2, (x1 - x0) / 2, 2.6, 0.95, 0.7, 0.14, "hiwada", "wood", 0.18, 2)
        attic(m, y0, y1, x0, x1, 2.64, 0.7, "y", "white", FULL)
        m.box((x0 + x1) / 2 - 0.12, (x0 + x1) / 2 + 0.12, y0 - 0.2, y1 + 0.2, 3.38, 3.58, "hiwada")
    else:
        gable_x(m, x0 - 0.2, x1 + 0.2, (y0 + y1) / 2, (y1 - y0) / 2, 2.6, 0.95, 0.7, 0.14, "hiwada", "wood", 0.18, 2)
        attic(m, x0, x1, y0, y1, 2.64, 0.7, "x", "white", FULL)
        m.box(x0 - 0.2, x1 + 0.2, (y0 + y1) / 2 - 0.12, (y0 + y1) / 2 + 0.12, 3.38, 3.58, "hiwada")


def build_landmark(m):
    romon(m)
    honden(m)
    corridor(m, 1, 2.6, 196, 232, "y")
    corridor(m, 37.4, 39, 196, 232, "y")
    corridor(m, 1, 12.5, 193.2, 194.8, "x")
    corridor(m, 27.5, 39, 193.2, 194.8, "x")


# =============================== 宝満山（Town13Dazaifu の中・当たりは HomanShape.json の段） ===============================
CX, CZ, STEP, DIRS, TIERS = HS["cx"], HS["cz"], HS["step"], HS["dirs"], HS["tiers"]
BULGE = 0.85  # 岩はだが、当たりのかべより外へ出る最大の長さ（体がめりこんで見えにくいように 1 より小さく。TOWN-009 と同じ）


def polar(r, deg):
    a = math.radians(deg)
    return CX + r * math.cos(a), CZ + r * math.sin(a)


def r_at(k, deg):
    """段 k（0 から）の、角度 deg の半径（多角形の辺の上。Luau の rAt と同じ）"""
    row = TIERS[k]
    t = (deg % 360) / (360.0 / DIRS)
    i = int(t) % DIRS
    a0, a1 = math.radians(360.0 * i / DIRS), math.radians(360.0 * (i + 1) / DIRS)
    r0, r1 = row[i], row[(i + 1) % DIRS]
    p0 = (r0 * math.cos(a0), r0 * math.sin(a0))
    ex, ez = r1 * math.cos(a1) - p0[0], r1 * math.sin(a1) - p0[1]
    d = (math.cos(math.radians(deg)), math.sin(math.radians(deg)))
    den = d[0] * ez - d[1] * ex
    if abs(den) < 1e-9:
        return (r0 + r1) / 2
    return (p0[0] * ez - p0[1] * ex) / den


def build_homan(m):
    """山は 1 つのつながった形: 段 k の岩はだ → 段 k の上の草 → 段 k+1 の岩はだ …… → てっぺんの平ら。下は 1 枚の底でとじる。
    岩はだの上のふちは当たりのかべと同じ所、足もとほど外へ出る（最大 BULGE）。段の上の面は当たりの板の上の面と同じ高さ"""
    m.new_solid()
    nT = len(TIERS)
    rows_all = []  # 段ごとに、まわりの点の列（下から上への 4 段の点）
    for k in range(nT):
        cols = 3 if k < 3 else 2
        y0, y1 = k * STEP, (k + 1) * STEP
        pts_on = []
        for i in range(DIRS):
            a0, a1 = math.radians(360.0 * i / DIRS), math.radians(360.0 * (i + 1) / DIRS)
            p0 = (CX + TIERS[k][i] * math.cos(a0), CZ + TIERS[k][i] * math.sin(a0))
            p1 = (CX + TIERS[k][(i + 1) % DIRS] * math.cos(a1), CZ + TIERS[k][(i + 1) % DIRS] * math.sin(a1))
            for c in range(cols):
                pts_on.append((i, p0[0] + (p1[0] - p0[0]) * c / cols, p0[1] + (p1[1] - p0[1]) * c / cols))
        col_rows = []
        for j, (i, px, pz) in enumerate(pts_on):
            rr = random.Random(9000 + k * 500 + j)
            dx, dz = px - CX, pz - CZ
            dl = math.hypot(dx, dz)
            dx, dz = dx / dl, dz / dl
            foot = rr.uniform(0.45, BULGE)
            levels = ((y0, foot), (y0 + rr.uniform(1.0, 2.2), foot * rr.uniform(0.55, 0.95)), (y1 - rr.uniform(0.6, 1.5), rr.uniform(0.05, 0.25)), (y1, 0.0))
            col_rows.append((i, [(px + dx * o, Y(pz + dz * o), y) for (y, o) in levels]))
        rows_all.append(col_rows)
    # 岩はだ（v は高さに合わせる＝絵の上のふちの草が、段の上のふちに来る）
    for k, col_rows in enumerate(rows_all):
        y0 = k * STEP
        n = len(col_rows)
        for j in range(n):
            a, b = col_rows[j][1], col_rows[(j + 1) % n][1]
            for q in range(3):
                va, vb = (a[q][2] - y0) / STEP, (a[q + 1][2] - y0) / STEP
                m.poly([a[q], b[q], b[q + 1], a[q + 1]], "rock", [(0, va), (1, va), (1, vb), (0, vb)])
    # 段の上の草（段 k の上のふち → 段 k+1 の足もと）。方向 i ごとの多角形
    for k in range(nT - 1):
        outer, inner = rows_all[k], rows_all[k + 1]
        for i in range(DIRS):
            o = [r[3] for (d, r) in outer if d == i] + [next(r[3] for (d, r) in outer if d == (i + 1) % DIRS)]
            inn = [r[0] for (d, r) in inner if d == i] + [next(r[0] for (d, r) in inner if d == (i + 1) % DIRS)]
            pts = o + list(reversed(inn))
            m.poly([(p[0], p[1], (k + 1) * STEP) for p in pts], "grass")
    # てっぺんの平ら（岩の色に近い草）と、下の底
    m.poly([r[3] for (d, r) in rows_all[-1]], "grass")
    m.poly([r[0] for (d, r) in reversed(rows_all[0])], "soil")
    return rows_all


def stairs(m, a, b, width, n, base_z):
    """石段: 当たりの坂の板（a → b・上の面）をはさんで、段の上の面が上下に半分ずつ（TOWN-009 と同じ・ずれ最大 0.125）。
    1 つの階段 = 段の形の断面を、はばの向きへ押し出した 1 つの閉じた形"""
    A, B = Vector(a), Vector(b)
    d = B - A
    L = Vector((d.x, d.y, 0)).length
    prof = []  # (長さ, 高さ)
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n
        yt = A.z + d.z * (t0 + t1) / 2
        prof += [(L * t0, yt), (L * t1, yt)]
    prof += [(L, base_z), (0, base_z)]
    fwd = Vector((d.x, d.y, 0)).normalized()
    side = Vector((fwd.y, -fwd.x, 0)) * (width / 2)
    m.new_solid()
    rings = [[tuple(Vector((A.x, A.y, 0)) + fwd * s + sd + Vector((0, 0, h))) for (s, h) in prof] for sd in (-side, side)]
    k = len(prof)
    for i in range(k):
        j = (i + 1) % k
        m.poly([rings[0][i], rings[0][j], rings[1][j], rings[1][i]], "stone", [(0, 0), (0.25, 0), (0.25, 1), (0, 1)])
    m.poly(rings[1], "rock", None, (0, 1, 0, 0.7))
    m.poly(list(reversed(rings[0])), "rock", None, (0, 1, 0, 0.7))


def conifer(m, x, y, z0, s):
    """針葉樹（すぎ・ひのきのような、段の重なった円すい）。当たり = Luau の Homan_TreeTrunk（直径 0.7・高さ 2）"""
    m.cyl(x, y, 0.32, 0.22, z0 - 0.3, z0 + 2.2, "wood", seg=6)
    for q, (zz, rr, hh) in enumerate(((0.9, 0.52, 0.62), (1.45, 0.42, 0.55), (1.95, 0.3, 0.5))):
        m.cyl(x, y, rr * s, 0.0, z0 + zz * s * 0.55 + 0.6, z0 + (zz + hh) * s * 0.55 + 0.6 + 0.6, "foliage", seg=7, spin=q * 0.4)


def round_tree(trunks, crowns, x, y, z0, crown, trunk_h, seed, lumps=4, sx=1.0):
    """広葉樹（うめ・もみじ）: 幹と枝は trunks（画像 wood）、葉のかたまりは crowns（季節の色）"""
    rr = random.Random(seed)
    trunks.cyl(x, y, 0.33, 0.24, z0 - 0.2, z0 + trunk_h + 0.3, "wood", seg=6)
    for q in range(3):
        ang = 2 * math.pi * q / 3 + rr.random()
        trunks.bar((x, y, z0 + trunk_h * 0.8), (x + math.cos(ang) * crown * 0.3, y + math.sin(ang) * crown * 0.3, z0 + trunk_h + crown * 0.25), 0.16, 0.16, "wood")
    cz = z0 + trunk_h + crown * 0.32
    for q in range(lumps):
        ang = 2 * math.pi * q / lumps + rr.random() * 0.6
        off = crown * (0.22 if q else 0.0)
        r = crown * rr.uniform(0.3, 0.38) * (1.15 if q == 0 else 1.0)
        crowns.ell(x + math.cos(ang) * off * sx, y + math.sin(ang) * off, cz + rr.uniform(-0.1, 0.3) * crown * 0.3, r * sx, r, r * 0.8, "foliage", 7, 3,
                   0.18, seed * 10 + q)


def far_hills(m):
    """遠くの山なみ（奥の壁の外・見た目だけ・遠くの森の絵）。場所は Luau の FarHill と同じ"""
    for i, (x, z, sx, sy, sz) in enumerate(((-140, 285, 130, 62, 76), (-40, 292, 150, 72, 84), (45, 290, 110, 54, 70), (176, 282, 130, 66, 76))):
        m.ell(x, Y(z + FAR_EXTRA), -4.0, sx / 2, sz / 2, sy / 2, "forest", 16, 4, 0.06, 80 + i, (0.0, 0.25, 0.0, 1.0), flat=0.0)


def mini_shrine(m, x, y, z0, w, d, h, ridge, wall="wood", base=True):
    """お社（台・かべ・切妻の屋根・金の棟）。Luau の K.shrine と同じ大きさ"""
    if base:
        m.box(x - w / 2 - 0.6, x + w / 2 + 0.6, y - d / 2 - 0.6, y + d / 2 + 0.6, z0, z0 + 0.6, "white", "stone")
    m.box(x - w / 2, x + w / 2, y - d / 2, y + d / 2, z0 + 0.6, z0 + 0.6 + h, wall, "wood")
    rh = max(1.6, h * 0.6)
    if ridge == "z":  # 今の街の z 向き = Blender の y 向き
        gable_y(m, y - d / 2 - 1.2, y + d / 2 + 1.2, x, w / 2, z0 + 0.6 + h, rh, 1.2, 0.18, "hiwada", "wood", 0.2, 3)
        attic(m, y - d / 2, y + d / 2, x - w / 2, x + w / 2, z0 + 0.6 + h - 0.01, rh * 0.75, "y", "wood", FULL)
        m.box(x - 0.3, x + 0.3, y - d / 2 - 1.3, y + d / 2 + 1.3, z0 + 0.6 + h + rh - 0.25, z0 + 0.6 + h + rh + 0.15, "gold")
    else:
        gable_x(m, x - w / 2 - 1.2, x + w / 2 + 1.2, y, d / 2, z0 + 0.6 + h, rh, 1.2, 0.18, "hiwada", "wood", 0.2, 3)
        attic(m, x - w / 2, x + w / 2, y - d / 2, y + d / 2, z0 + 0.6 + h - 0.01, rh * 0.75, "x", "wood", FULL)
        m.box(x - w / 2 - 1.3, x + w / 2 + 1.3, y - 0.3, y + 0.3, z0 + 0.6 + h + rh - 0.25, z0 + 0.6 + h + rh + 0.15, "gold")


def red_torii(m, x, z, w, h, z0):
    """朱の鳥居（宝満山の登り口・てっぺん）。柱の当たり = Luau の K.torii"""
    t = max(0.5, h * 0.09)
    r = t * 1.1 / 2
    for s in (-1, 1):
        m.cyl(x + s * w / 2, Y(z), r, r * 0.9, z0, z0 + h, "verm", seg=8)
        m.cyl(x + s * w / 2, Y(z), r * 1.25, r * 1.25, z0, z0 + 0.35, "wood", seg=8)
    half = w / 2 * 1.35
    top = [(x + half * (-1 + 2 * q / 6), z0 + h + t * 0.9 + 0.3 * (-1 + 2 * q / 6) ** 4) for q in range(7)]
    bot = [(a, b - t * 0.85) for (a, b) in reversed(top)]
    prof = top + bot
    m.new_solid()
    rings = [[(a, Y(z) + dd, b) for (a, b) in prof] for dd in (-t * 0.6, t * 0.6)]
    nn = len(prof)
    for i in range(nn):
        j = (i + 1) % nn
        m.poly([rings[0][i], rings[0][j], rings[1][j], rings[1][i]], "verm" if i >= len(top) else "kawara")
    m.poly(rings[1], "verm")
    m.poly(list(reversed(rings[0])), "verm")
    m.box(x - w / 2 * 1.12, x + w / 2 * 1.12, Y(z) - t * 0.3, Y(z) + t * 0.3, z0 + h * 0.74, z0 + h * 0.74 + t * 0.7, "verm")


def boulder(m, x, z, z0, r, seed, k=1.0):
    m.ell(x, Y(z), z0 + r * 0.25, r * 1.2 * k, r, r * 0.85, "rock", 7, 3, 0.22, seed, (0.0, 1.0, 0.0, 0.6), flat=-0.35)


def build_homan_props(m, trunks, crowns):
    rows_all = build_homan(m)
    ENTRY, STAIR = HS["entry"], HS["stair"]
    r1e = r_at(0, ENTRY)
    ax, az = polar(r1e + 13, ENTRY)
    bx, bz = polar(r1e - 0.4, ENTRY)
    stairs(m, (ax, Y(az), 0.0), (bx, Y(bz), STEP), 6, 20, -0.5)  # 登り口の坂（当たり = Homan_EntryRamp）
    start_r = r_at(1, STAIR) + 4.2
    for k in range(1, len(TIERS)):  # てっぺんまでの石段（当たり = Homan_Stair1〜8）
        end_r = r_at(k, STAIR) - 0.1
        x0, z0 = polar(start_r, STAIR)
        x1, z1 = polar(end_r, STAIR)
        stairs(m, (x0, Y(z0), k * STEP), (x1, Y(z1), (k + 1) * STEP), 5, 20, k * STEP - 0.5)
        sa = math.radians(STAIR)
        for s in (-2.75, 2.75):  # 石段の両わきの木のくい
            px, pz = x0 - s * math.sin(sa), z0 + s * math.cos(sa)
            trunks.cyl(px, Y(pz), 0.14, 0.12, k * STEP - 0.2, k * STEP + 1.3, "wood", seg=5)
        start_r = end_r
    # 山道（1 段目の上・坂の上 → 鳥居 → 石段の始まり。区切った薄い板）
    trail_start = r_at(1, STAIR) + 4.2
    gate, turn, goal = polar(r1e - 5, ENTRY), polar(r1e - 9, ENTRY), polar(trail_start + 0.3, STAIR)
    edge = [polar(r1e - 0.4, ENTRY), polar(r1e - 2.7, ENTRY)]
    for i in range(9):
        u = i / 8
        edge.append(tuple((1 - u) ** 2 * gate[n] + 2 * u * (1 - u) * turn[n] + u * u * goal[n] for n in (0, 1)))
    for i in range(len(edge) - 1):
        (pa, pb) = edge[i], edge[i + 1]
        dx, dz = pb[0] - pa[0], pb[1] - pa[1]
        ln = math.hypot(dx, dz)
        nx, nz = -dz / ln * 2.0, dx / ln * 2.0
        quad = [(pa[0] - nx, Y(pa[1] - nz)), (pa[0] + nx, Y(pa[1] + nz)), (pb[0] + nx, Y(pb[1] + nz)), (pb[0] - nx, Y(pb[1] - nz))]
        m.prism(quad, STEP - 0.05, STEP + 0.05 + 0.002 * i, "soil")
    # 登り口の鳥居・ふもとのお社（当たり = Homan_Torii・MountainShrine）
    tx, tz = polar(r1e - 5, ENTRY)
    red_torii(m, tx, tz, 4.5, 4.5, STEP)
    sx, sz = polar(HS["shrine_r"], HS["shrine"])
    mini_shrine(m, sx, Y(sz), STEP, 6, 5, 2.6, "z", "wood")
    lantern(m, sx - 1.5, sz - 4.4, 0.8, STEP)
    lantern(m, sx + 2.5, sz - 4.0, 0.8, STEP)
    # ふもとのもみじ 5 本（当たり = Luau の K.tree の幹）
    for i, deg in enumerate((184, 190, 207, 213, 178)):
        ri, ro = r_at(1, deg), r_at(0, deg)
        mx, mz = polar(ri + (ro - ri) * (0.3 + ((i + 1) % 3) * 0.2), deg)
        size = 3.4 if (i + 1) % 2 == 0 else 3.6
        round_tree(trunks, crowns["Maple"], mx, Y(mz), STEP, size, 2.0, 60 + i)
    # 山の木（Luau の Homan_Tree と同じ場所。緑は針葉樹、もみじは季節の色）
    for i, t in enumerate(HS["trees"]):
        z0 = t["k"] * STEP
        if t["maple"]:
            round_tree(trunks, crowns["Maple"], t["x"], Y(t["z"]), z0, t["s"], 2.0, 70 + i)
        else:
            conifer(trunks, t["x"], Y(t["z"]), z0, t["s"])
    # 段の上の岩（花こう岩の大きな岩・低くして通り道をふさがない＝当たりなしでも、ひざより低い）
    rr = random.Random(77)
    placed = 0
    for k in range(1, len(TIERS) - 1):
        for q in range(2):
            deg = rr.uniform(0, 360)
            if abs(((deg - STAIR + 180) % 360) - 180) < 25 or abs(((deg - ENTRY + 180) % 360) - 180) < 25:
                continue
            ro, ri = r_at(k, deg), r_at(k + 1, deg)
            r = ri + (ro - ri) * rr.uniform(0.45, 0.7)
            x, z = polar(r, deg)
            boulder(m, x, z, (k + 1) * STEP, rr.uniform(0.45, 0.7), 300 + placed)
            placed += 1
    # 段の上の低いやぶ（ささ・こけのかたまり。ひざより低い 0.9 まで＝当たりがなくても、ぶつかって見えない高さ）。
    # 石段と登り口のまわりはあける。TownProps の bush（当たりなしのくり返し部品）とは別
    for k in range(0, len(TIERS) - 1):
        for q in range(5 if k < 4 else 3):
            deg = rr.uniform(0, 360)
            if abs(((deg - STAIR + 180) % 360) - 180) < 18 or abs(((deg - ENTRY + 180) % 360) - 180) < 30:
                continue
            ro, ri = r_at(k, deg), r_at(k + 1, deg)
            r = ri + 1.2 + (ro - ri - 1.8) * rr.uniform(0.0, 1.0)
            x, z = polar(r, deg)
            s_ = rr.uniform(0.9, 1.6)
            trunks.ell(x, Y(z), (k + 1) * STEP, s_ * 1.3, s_, rr.uniform(0.55, 0.85), "foliage", 6, 2, 0.25, 900 + k * 10 + q, flat=-0.2)
    # てっぺん（大きな岩・小さなお社・鳥居）。岩の当たり = Summit_Rock1（直径 3.2）・Summit_Rock2（直径 2.2）
    top = len(TIERS) * STEP
    m.ell(CX + 3, Y(CZ + 2.5), top + 0.5, 1.75, 1.6, 1.65, "rock", 9, 4, 0.16, 1, (0.0, 1.0, 0.0, 0.7))
    m.ell(CX + 3.9, Y(CZ + 1.4), top + 1.6, 1.0, 0.9, 0.9, "rock", 7, 3, 0.18, 4, (0.0, 1.0, 0.0, 0.7))
    m.ell(CX - 3.4, Y(CZ + 3), top + 0.3, 1.2, 1.1, 1.2, "rock", 8, 4, 0.16, 2, (0.0, 1.0, 0.0, 0.7))
    m.ell(CX - 4.4, Y(CZ - 2.2), top + 0.15, 0.9, 0.8, 0.7, "rock", 7, 3, 0.16, 3, (0.0, 1.0, 0.0, 0.7), flat=-0.4)
    mini_shrine(m, CX, Y(CZ + 4.2), top, 1.8, 1.6, 1.1, "x", "verm", base=False)
    m.box(CX - 1.4, CX + 1.4, Y(CZ + 4.2) - 1.3, Y(CZ + 4.2) + 1.3, top - 0.1, top + 0.6, "stone", "stone")
    red_torii(m, CX, CZ - 1.6, 2.4, 2.6, top)
    return rows_all


def build_season_dazaifu(trunks, crowns):
    """境内のうめ 2 本（飛梅のさくの中の 1 本と、左の 1 本）。当たり = Luau の K.tree（幹の高さ 2 × 大きさ）"""
    round_tree(trunks, crowns["Plum"], 31, Y(217), 0.0, 3.2 * 1.3, 2.0 * 1.3, 54, 6, 1.1)
    round_tree(trunks, crowns["Plum"], 9, Y(217), 0.0, 3.2 * 1.2, 2.0 * 1.2, 55, 6, 1.1)


# =============================== こわせる建物（Town13DazaifuBreakables） ===============================
HOUSES = [  # Luau の Town13Dazaifu.HOUSES と同じ（id, x, z, はば, 高さ, おく）
    ("dh01", -37.67, 163.5, 5.99, 4.15, 4.76), ("dh02", -37.67, 174.5, 4.81, 3.97, 4.71), ("dh03", -37.67, 185.5, 4.74, 4.16, 5.87),
    ("dh04", -37.67, 196.5, 5.70, 3.65, 5.83), ("dh05", -25.00, 163.5, 6.34, 3.15, 5.87), ("dh06", -25.00, 174.5, 4.72, 3.02, 4.73),
    ("dh07", -25.00, 185.5, 5.63, 4.48, 5.48), ("dh08", -25.00, 196.5, 6.33, 3.56, 4.79), ("dh09", -12.33, 163.5, 6.45, 3.79, 6.34),
    ("dh10", -12.33, 174.5, 4.75, 3.21, 6.49), ("dh11", -12.33, 185.5, 5.31, 3.94, 6.46), ("dh12", -12.33, 196.5, 5.56, 3.50, 5.65),
]
_luau = open(os.path.join(REPO, "src", "server", "Town13Dazaifu.luau"), encoding="utf-8").read()
_rows = {r[0]: tuple(float(v) for v in r[1:]) for r in re.findall(r'\{ "(dh\d\d)", (-?[\d.]+), (-?[\d.]+), ([\d.]+), ([\d.]+), ([\d.]+),', _luau)}
for (hid, hx, hz, hw, hh, hd) in HOUSES:  # Luau の表と同じでないと止める（当たりと見た目がずれないように）
    assert _rows.get(hid) == (hx, hz, hw, hh, hd), hid


def house(m, hid, x, z, w, h, d, seed):
    """古い町なみの家（町家・瓦の切妻・正面は格子）。当たり = 箱（はば w・おく d・高さ h）。屋根は箱の上のふちの近くにおさめる"""
    rr = random.Random(seed)
    x0, x1, y0, y1 = x - w / 2, x + w / 2, Y(z) - d / 2, Y(z) + d / 2
    wall_top = h - 1.05
    m.box(x0, x1, y0, y1, 0.0, 0.2, "stone")
    m.new_solid()
    corners = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    lo = [(a, b, 0.2) for a, b in corners]
    mid = [(a, b, min(2.2, wall_top - 0.4)) for a, b in corners]
    hi = [(a, b, wall_top) for a, b in corners]
    for k in range(4):
        j = (k + 1) % 4
        a, b = corners[k], corners[j]
        front = abs(a[0] - x1) < 1e-6 and abs(b[0] - x1) < 1e-6  # 東（参道の側）が正面
        m.poly([lo[k], lo[j], mid[j], mid[k]], "shopfront" if front else "machiya", [(0, 0), (1, 0), (1, 1), (0, 1)], (0, 1, 0, 1) if front else (0, 1, 0, 0.55))
        m.poly([mid[k], mid[j], hi[j], hi[k]], "machiya", [(0, 0), (1, 0), (1, 1), (0, 1)], (0, 1, 0.55, 1.0))
    m.poly(hi, "wood")
    m.poly(list(reversed(lo)), "wood")
    # 屋根: 棟は長い向き（ふつうは通りと平行）。軒はかべの上・棟は当たりの上のふち + 0.3
    if d >= w:
        gable_y(m, y0 - 0.35, y1 + 0.35, x, w / 2, wall_top, h + 0.3 - wall_top, 0.45, 0.14, "kawara", "wood", 0.12, 3)
        attic(m, y0, y1, x0, x1, wall_top - 0.01, h + 0.3 - wall_top - 0.3, "y")
        m.box(x - 0.13, x + 0.13, y0 - 0.3, y1 + 0.3, h + 0.15, h + 0.42, "kawara")
    else:
        gable_x(m, x0 - 0.35, x1 + 0.35, Y(z), d / 2, wall_top, h + 0.3 - wall_top, 0.45, 0.14, "kawara", "wood", 0.12, 3)
        attic(m, x0, x1, y0, y1, wall_top - 0.01, h + 0.3 - wall_top - 0.3, "x")
        m.box(x0 - 0.3, x1 + 0.3, Y(z) - 0.13, Y(z) + 0.13, h + 0.15, h + 0.42, "kawara")
    # 1 階の上のひさし（正面）
    ez = min(2.3, wall_top - 0.25)
    prof = [(x1, ez + 0.45), (x1, ez + 0.35), (x1 + 0.7, ez - 0.05), (x1 + 0.7, ez + 0.05)]
    m.extrude(prof, [y0 - 0.1, y1 + 0.1], "y", ["kawara", "wood", "wood", "kawara"], "wood")
    _ = rr


def museum(m, glass):
    """博物館（ガラスの箱と、ゆるい波の屋根）。当たり = 箱 x -42〜-10・z 214〜234・高さ 6。屋根は前の見た目と同じ範囲（x -45〜-7・z 211.5〜236.5）"""
    y0, y1 = Y(214), Y(234)
    m.box(-42.2, -9.8, y0 - 0.2, y1 + 0.2, 0.0, 0.5, "white", "stone", tile=4.0)
    glass.box(-42, -10, y0, y1, 0.5, 6.0, "glass", "white", tile=4.0)
    m.box(-41.6, -10.4, y0 + 0.4, y1 - 0.4, 6.0, 6.25, "white", "white", tile=4.0)
    for k in range(9):  # 屋根をささえる白い柱
        xx = -42 + 4 * k
        for yy in (y0 - 0.25, y1 + 0.25):
            m.cyl(xx, yy, 0.16, 0.16, 0.5, 6.6, "white", seg=6)
    # 屋根: 上の面と下の面を同じ格子で作り、ふちでつなぐ（閉じた形）
    NX, NY = 16, 8

    def wave(i, j):
        x = -45 + 38 * i / NX
        yy = Y(211.5 + 25 * j / NY)
        e = math.sin(math.pi * i / NX) * math.sin(math.pi * j / NY)
        return x, yy, 6.55 + 2.4 * (e ** 0.6) + 0.55 * math.sin(i * 0.8 + 0.6) * math.sin(math.pi * j / NY)
    m.new_solid()
    T = [[wave(i, j) for j in range(NY + 1)] for i in range(NX + 1)]
    B = [[(p[0], p[1], p[2] - 0.35) for p in col] for col in T]
    for i in range(NX):
        for j in range(NY):
            m.poly([T[i][j], T[i + 1][j], T[i + 1][j + 1], T[i][j + 1]], "metal", [(0, 0), (1, 0), (1, 1), (0, 1)])
            m.poly([B[i][j + 1], B[i + 1][j + 1], B[i + 1][j], B[i][j]], "wood", [(0, 0), (1, 0), (1, 1), (0, 1)])
    rim = [(i, 0) for i in range(NX)] + [(NX, j) for j in range(NY)] + [(i, NY) for i in range(NX, 0, -1)] + [(0, j) for j in range(NY, 0, -1)]
    for q in range(len(rim)):
        (ia, ja), (ib, jb) = rim[q], rim[(q + 1) % len(rim)]
        m.poly([B[ia][ja], B[ib][jb], T[ib][jb], T[ia][ja]], "white", [(0, 0), (1, 0), (1, 1), (0, 1)])


# =============================== 組み立て ===============================
main = Mesh("Town13_Dazaifu_Main_1")  # 太宰府の地面の上・木の幹
homan_m = Mesh("Town13_Dazaifu_Main_2")  # 宝満山の山・石段・岩・お社
far_m = Mesh("Town13_Dazaifu_Main_3")  # 遠くの山なみ
trees_m = Mesh("Town13_Dazaifu_Main_4")  # 木の幹と針葉樹
landmark = Mesh("Town13_DazaifuLandmark_1")
season = {"Plum": Mesh("Season_Plum_1"), "Maple": Mesh("Season_Maple_1")}
brk = {}
build_dazaifu(main)
build_landmark(landmark)
build_homan_props(homan_m, trees_m, season)
build_season_dazaifu(trees_m, season)
far_hills(far_m)
for i, (hid, hx, hz, hw, hh, hd) in enumerate(HOUSES):
    bm_ = Mesh("Brk_%s_1" % hid)
    house(bm_, hid, hx, hz, hw, hh, hd, 500 + i)
    brk[hid] = [bm_]
mus, mus_g = Mesh("Brk_dzmuseum_1"), Mesh("Brk_dzmuseum_Glass_1")
museum(mus, mus_g)
brk["dzmuseum"] = [mus, mus_g]
# こわせる建物の四角（x0, x1, z0, z1, y0, y1・新しい街の座標）。TOWN-023 の Town13SmashLayout.json がこの数を使うので、TOWN-020 の版と同じ数のまま
# 変えない（計画 7 章「こわせる数字・id は変えない」）。作り直した見た目は、この四角から 0.3 studs 以上はみ出さないことを下で確かめる
BRK_BOX = {
    "dh01": (-41.16, -34.18, 184.62, 190.38, 0.0, 4.65),
    "dh02": (-40.58, -34.77, 195.65, 201.35, 0.0, 4.47),
    "dh03": (-40.54, -34.8, 206.06, 212.94, 0.0, 4.66),
    "dh04": (-41.02, -34.32, 217.09, 223.91, 0.0, 4.15),
    "dh05": (-28.67, -21.33, 184.06, 190.94, 0.0, 3.65),
    "dh06": (-27.86, -22.14, 195.63, 201.37, 0.0, 3.52),
    "dh07": (-28.32, -21.68, 206.26, 212.74, 0.0, 4.98),
    "dh08": (-28.66, -21.34, 217.6, 223.4, 0.0, 4.06),
    "dh09": (-16.05, -8.61, 183.83, 191.17, 0.0, 4.29),
    "dh10": (-15.21, -9.46, 194.75, 202.25, 0.0, 3.71),
    "dh11": (-15.48, -9.18, 205.77, 213.23, 0.0, 4.44),
    "dh12": (-15.61, -9.05, 217.18, 223.82, 0.0, 4.0),
    "dzmuseum": (-45.0, -7.0, 235.5, 260.5, 0, 9.65),
}
BRK_LABEL = {h[0]: "家" for h in HOUSES}
BRK_LABEL["dzmuseum"] = "太宰府の博物館"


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


GROUPS = [
    ("Town13Dazaifu", [main, homan_m, far_m, trees_m], "town13_dazaifu.fbx", "dazaifu"),
    ("Town13DazaifuLandmark", [landmark], "town13_dazaifu_landmark.fbx", "dazaifu"),
    ("Town13DazaifuSeason", list(season.values()), "town13_dazaifu_season.fbx", "なし（季節の色は WorldClockService が MeshPart.Color で付ける）"),
    ("Town13DazaifuBreakables", [x for v in brk.values() for x in v], "town13_dazaifu_breakables.fbx", "dazaifu"),
]
built = {}
for (model, meshes, fname, tex) in GROUPS:
    obs = []
    for mm in meshes:
        ob = mm.done()
        facts = check_solid(ob)
        ob.data.calc_loop_triangles()
        obs.append((ob, facts, len(ob.data.loop_triangles)))
        print("TRI", ob.name, len(ob.data.loop_triangles))
    built[model] = obs
TOTAL = sum(t for obs in built.values() for (_, _, t) in obs)
print("TOTAL", TOTAL)
assert TOTAL <= 27000, "三角形が上限 27,000 をこえた: %d" % TOTAL
for obs in built.values():
    for (ob, _, t) in obs:
        assert t <= 10000, ob.name + " が 1 つのメッシュの上限（1 万）をこえた"
if SIZE == 0:
    print("SHAPES OK")
    sys.exit(0)

# =============================== 画像（全部、計算のもよう） ===============================
PX = SIZE / 1024
rng = np.random.default_rng(2026)
FLAT = np.array((0.5, 0.5, 1.0), dtype=np.float32)


def vnoise(h, w, grain, seed, tile=True):
    """なめらかなでこぼこ（0〜1）。tile = はしがつながる"""
    r = np.random.default_rng(seed)
    gy, gx = max(2, round(h / grain)), max(2, round(w / grain))
    g = r.random((gy, gx)).astype(np.float32)
    yy, xx = np.linspace(0, gy, h, endpoint=False), np.linspace(0, gx, w, endpoint=False)
    y0, x0 = yy.astype(int), xx.astype(int)
    fy, fx = (yy - y0)[:, None], (xx - x0)[None, :]
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    y1, x1 = (y0 + 1) % gy, (x0 + 1) % gx
    return (g[y0][:, x0] * (1 - fy) * (1 - fx) + g[y1][:, x0] * fy * (1 - fx) + g[y0][:, x1] * (1 - fy) * fx + g[y1][:, x1] * fy * fx)


def fbm(h, w, grain, seed, oct_=4):
    v, a, tot = np.zeros((h, w), np.float32), 1.0, 0.0
    for o in range(oct_):
        v += a * vnoise(h, w, max(2, grain / 2 ** o), seed + o)
        tot += a
        a *= 0.5
    return v / tot


def cell(rgb, rough, metal=0.0):
    w = h = round(CELL * PX)
    return {"color": np.tile(np.array(rgb, np.float32) / 255, (h, w, 1)), "roughness": np.full((h, w), rough, np.float32),
            "metalness": np.full((h, w), metal, np.float32), "height": np.zeros((h, w), np.float32)}


def rect(c, x0, x1, y0, y1, rgb=None, rough=None, metal=None, height=None, mul=None):
    """割合（0〜1）の四角をぬる（y は下が 0）"""
    h, w = c["roughness"].shape
    s = (slice(round(y0 * h), max(round(y0 * h) + 1, round(y1 * h))), slice(round(x0 * w), max(round(x0 * w) + 1, round(x1 * w))))
    if rgb is not None:
        c["color"][s] = np.array(rgb, np.float32) / 255
    if mul is not None:
        c["color"][s] *= mul
    if rough is not None:
        c["roughness"][s] = rough
    if metal is not None:
        c["metalness"][s] = metal
    if height is not None:
        c["height"][s] = height


def tint(c, n, amount):
    c["color"] *= (1 + (n - 0.5) * 2 * amount)[..., None]


H = round(CELL * PX)
cells = {}
# 岩はだ（花こう岩: 明るい灰の大きな岩のかたまり・横の層と、たての割れ目・かたまりごとに明るさがちがう・下に影・
# 黒と白のつぶ・こけ・雨のすじ。上のふち 20% は草がたれる）。左右ははしがつながる（となりの列とつながる）
c = cell((150, 146, 138), 0.85)
r_ = np.random.default_rng(4)
yy, xx = np.mgrid[0:H, 0:H] / H
warp = (vnoise(H, H, 26, 8) - 0.5) * 0.10
layer_y = np.array([0.0, 0.17, 0.36, 0.55, 0.72])
band = np.searchsorted(layer_y, (yy + warp) % 1.0, side="right") - 1
shade = np.ones((H, H), np.float32)
hgt = np.zeros((H, H), np.float32)
for k in range(len(layer_y)):
    nj = r_.integers(2, 4)
    cuts = np.sort(r_.random(nj))
    sel = band == k
    xs = (xx + 0.05 * np.sin(yy * 2 * math.pi * 3 + k)) % 1.0
    blk = np.searchsorted(cuts, xs, side="right") % nj
    for q in range(nj):
        m_ = sel & (blk == q)
        shade[m_] = r_.uniform(0.82, 1.12)
        hgt[m_] = r_.uniform(-0.6, 0.6)
    for cx_ in cuts:  # たての割れ目
        d = np.abs(((xs - cx_ + 0.5) % 1.0) - 0.5)
        crack = sel & (d < 0.012)
        shade[crack] *= 0.55
        hgt[crack] -= 1.6
top_of_band = (layer_y[np.clip(band + 1, 0, len(layer_y) - 1)] - ((yy + warp) % 1.0))
top_of_band[band == len(layer_y) - 1] = (1.0 - ((yy + warp) % 1.0))[band == len(layer_y) - 1]
under = (((yy + warp) % 1.0) - layer_y[band])  # 層の下のふちの近くは、上の岩の影
shade *= np.where(under < 0.025, 0.6, 1.0) * np.where(under < 0.05, 0.85, 1.0)
hgt += np.clip(under * 12, 0, 1.0)
nfine = fbm(H, H, 18, 9)
c["color"] *= (shade * (0.85 + 0.3 * nfine))[..., None]
spk = r_.random((H, H))
c["color"][spk > 0.94] *= 0.6
c["color"][spk < 0.04] = np.minimum(c["color"][spk < 0.04] * 1.3, 1)
moss = fbm(H, H, 14, 10) > 0.64
c["color"][moss] = c["color"][moss] * 0.55 + np.array((84, 104, 58), np.float32) / 255 * 0.45
streak = np.tile(vnoise(8, H, 3, 11)[0], (H, 1))  # たての雨のすじ
c["color"] *= (1 - 0.12 * (streak > 0.7) * (1 - yy))[..., None]
c["height"] = hgt + (nfine - 0.5) * 1.2
gy = yy
fringe = gy + 0.05 * (vnoise(H, H, 10, 5) - 0.5) + 0.035 * np.sin(xx * 2 * math.pi * 9)
gm = fringe > 0.82
grass_col = np.array((92, 128, 62), np.float32) / 255 * (0.85 + 0.3 * vnoise(H, H, 6, 6))[..., None]
c["color"][gm] = grass_col[gm]
c["roughness"][gm] = 0.95
c["height"][gm] = 0.5 + vnoise(H, H, 4, 7)[gm]
cells["rock"] = c
# 段の上の草（こい緑とうすい緑のむら・落ち葉）
c = cell((96, 132, 66), 0.95)
tint(c, fbm(H, H, 30, 11), 0.25)
leaf = np.random.default_rng(12).random((H, H)) > 0.985
c["color"][leaf] = np.array((150, 120, 70), np.float32) / 255
c["height"] = fbm(H, H, 6, 13) * 1.2
cells["grass"] = c
# 山道の土
c = cell((168, 140, 102), 0.9)
tint(c, fbm(H, H, 24, 21), 0.18)
peb = np.random.default_rng(22).random((H, H)) > 0.97
c["color"][peb] *= 1.25
c["height"] = fbm(H, H, 8, 23) * 0.8
cells["soil"] = c
# 石だたみ・石段（ずらした長方形のしき石・目地）
c = cell((182, 178, 168), 0.8)
tint(c, fbm(H, H, 20, 31), 0.12)
c["height"] = fbm(H, H, 10, 32) * 0.4
for k in range(4):
    rect(c, 0, 1, k / 4, k / 4 + 0.018, mul=0.6, height=-1.2)
    for q in range(3):
        xq = (q + 0.5 * (k % 2)) / 3 % 1
        rect(c, xq, xq + 0.018, k / 4, (k + 1) / 4, mul=0.6, height=-1.2)
cells["stone"] = c
# 白い砂利（小さなつぶ）
c = cell((222, 216, 202), 0.95)
g = np.random.default_rng(41).random((H, H))
c["color"] *= (0.86 + 0.24 * g)[..., None]
c["height"] = vnoise(H, H, 2.5, 42) * 1.5
cells["gravel"] = c
# ひのきの皮の屋根（こい茶色・細い横の筋・軒先は厚い）
c = cell((112, 72, 52), 0.85)
tint(c, fbm(H, H, 18, 51), 0.12)
yy = np.arange(H)[:, None] / H
c["color"] *= (0.92 + 0.12 * np.sin(yy * 2 * math.pi * 26))[..., None] * np.ones((1, H, 1))
c["height"] = (np.sin(yy * 2 * math.pi * 26) * 0.6 + vnoise(H, H, 3, 52) * 0.4) * np.ones((1, H))
cells["hiwada"] = c
# 瓦（いぶし銀の灰・たての丸瓦・横の段）
c = cell((92, 94, 98), 0.55, 0.1)
xx = np.arange(H)[None, :] / H
ridge = 0.5 + 0.5 * np.cos(xx * 2 * math.pi * 8)
c["color"] *= (0.75 + 0.35 * ridge)[..., None] * np.ones((H, 1, 1))
c["height"] = (ridge * 1.6) * np.ones((H, 1))
for k in range(6):
    rect(c, 0, 1, k / 6, k / 6 + 0.03, mul=0.6, height=-0.8)
tint(c, fbm(H, H, 30, 61), 0.08)
cells["kawara"] = c
# 朱（うるしのつや・少しのむら）
c = cell((196, 62, 40), 0.42)
tint(c, fbm(H, H, 30, 71), 0.06)
cells["verm"] = c
c = cell((214, 172, 74), 0.28, 0.95)
tint(c, fbm(H, H, 20, 81), 0.1)
cells["gold"] = c
# 青銅（左 55% = こい色・右 = なでられて明るい金色）
c = cell((70, 66, 52), 0.5, 0.75)
tint(c, fbm(H, H, 14, 91), 0.2)
patina = fbm(H, H, 10, 92) > 0.62
c["color"][patina] = c["color"][patina] * 0.6 + np.array((70, 110, 92), np.float32) / 255 * 0.4
rect(c, 0.6, 1.0, 0, 1, (196, 160, 92), 0.3, 0.95)
tint(c, fbm(H, H, 12, 93), 0.05)
cells["bronze"] = c
# 本殿・楼門のかべ（1 間: 両はしに朱の柱・白いしっくい・まん中に格子の戸・上下に朱の横木）
c = cell((236, 230, 214), 0.75)
VERM, DK = (190, 60, 40), (110, 40, 28)
rect(c, 0, 0.08, 0, 1, VERM, 0.45, 0, 1.0)
rect(c, 0.92, 1, 0, 1, VERM, 0.45, 0, 1.0)
rect(c, 0, 1, 0, 0.08, VERM, 0.45, 0, 0.6)
rect(c, 0, 1, 0.82, 0.9, VERM, 0.45, 0, 0.6)
rect(c, 0.26, 0.74, 0.08, 0.72, (150, 52, 36), 0.5, 0, -0.5)
for q in range(7):
    rect(c, 0.26, 0.74, 0.08 + 0.64 * q / 7, 0.08 + 0.64 * q / 7 + 0.014, DK, 0.6, 0, -1.0)
for q in range(6):
    rect(c, 0.26 + 0.48 * q / 5, 0.26 + 0.48 * q / 5 + 0.012, 0.08, 0.72, DK, 0.6, 0, -1.0)
rect(c, 0, 1, 0.9, 1, (226, 196, 120), 0.4, 0.3, 0.4)  # 組物の金の帯
cells["honden"] = c
# 回廊のかべ（下 = 白・まん中 = 朱の連子窓・上 = 白・はしに朱の柱）
c = cell((238, 232, 218), 0.8)
rect(c, 0, 0.07, 0, 1, VERM, 0.45, 0, 1.0)
rect(c, 0.93, 1, 0, 1, VERM, 0.45, 0, 1.0)
rect(c, 0, 1, 0, 0.12, (150, 60, 50), 0.6, 0, 0.3)
rect(c, 0.12, 0.88, 0.42, 0.78, (40, 30, 26), 0.8, 0, -1.5)
for q in range(14):
    xq = 0.12 + 0.76 * q / 13
    rect(c, xq - 0.012, xq + 0.012, 0.42, 0.78, VERM, 0.45, 0, 0.5)
rect(c, 0, 1, 0.88, 1, VERM, 0.45, 0, 0.6)
cells["renji"] = c
# 店の正面（こい木の柱・格子の戸・字のない紺ののれん・ガラス）
c = cell((84, 58, 40), 0.7)
for q in range(3):
    a = q / 3
    rect(c, a + 0.02, a + 0.31, 0.04, 0.8, (52, 46, 40), 0.3, 0.2, -1.5)
    rect(c, a + 0.03, a + 0.30, 0.06, 0.6, (226, 196, 140), 0.6, 0, -1.8)  # 店の中の明かり
    for k in range(9):
        xk = a + 0.03 + 0.27 * k / 8
        rect(c, xk - 0.006, xk + 0.006, 0.04, 0.8, (90, 62, 42), 0.7, 0, 0.3)
rect(c, 0.36, 0.64, 0.55, 0.82, (40, 54, 92), 0.9, 0, 0.4)  # のれん（字なし）
for k in range(1, 4):
    rect(c, 0.36 + 0.28 * k / 4 - 0.004, 0.36 + 0.28 * k / 4 + 0.004, 0.55, 0.82, (28, 36, 60), 0.9, 0, -0.2)
rect(c, 0, 1, 0.82, 1, (96, 66, 46), 0.7, 0, 0.6)
cells["shopfront"] = c
# 町家のかべ（下 55% = こい木の板・上 = 白いしっくいと木のわく・小さな虫籠窓）
c = cell((240, 234, 220), 0.8)
tint(c, fbm(H, H, 20, 101), 0.06)
rect(c, 0, 1, 0, 0.55, (78, 56, 40), 0.75, 0, 0.0)
for k in range(10):
    rect(c, k / 10, k / 10 + 0.01, 0, 0.55, mul=0.7, height=-0.6)
rect(c, 0, 0.05, 0, 1, (70, 50, 36), 0.7, 0, 0.8)
rect(c, 0.95, 1, 0, 1, (70, 50, 36), 0.7, 0, 0.8)
rect(c, 0, 1, 0.55, 0.6, (70, 50, 36), 0.7, 0, 0.8)
rect(c, 0.3, 0.7, 0.68, 0.88, (60, 44, 34), 0.8, 0, -1.0)
for k in range(8):
    rect(c, 0.3 + 0.4 * k / 7 - 0.008, 0.3 + 0.4 * k / 7 + 0.008, 0.68, 0.88, (230, 222, 206), 0.8, 0, 0.3)
cells["machiya"] = c
# こい色の木（たての木目）
c = cell((104, 72, 48), 0.7)
xx = np.arange(H)[None, :] / H
c["color"] *= (0.9 + 0.1 * np.sin(xx * 2 * math.pi * 14 + 3 * vnoise(H, H, 20, 111)))[..., None]
c["height"] = vnoise(H, H, 4, 112) * 0.5
cells["wood"] = c
# 博物館のガラス（青い空のうつり・白いたての枠・横の枠）
c = cell((96, 132, 156), 0.08, 0.3)
yy = np.arange(H)[:, None] / H
c["color"] *= (0.8 + 0.35 * yy)[..., None] * np.ones((1, H, 1))
for k in range(5):
    rect(c, k / 4 - 0.015, k / 4 + 0.015, 0, 1, (226, 230, 232), 0.4, 0.2, 1.0)
rect(c, 0, 1, 0.5, 0.52, (226, 230, 232), 0.4, 0.2, 1.0)
cells["glass"] = c
# 屋根の金属（青い板・たてのはぜ）
c = cell((74, 116, 170), 0.35, 0.6)
for k in range(8):
    rect(c, k / 8, k / 8 + 0.02, 0, 1, mul=1.25, height=1.0)
tint(c, fbm(H, H, 30, 121), 0.05)
cells["metal"] = c
# 針葉樹の葉（こい緑・つぶ）
c = cell((52, 92, 56), 0.9)
tint(c, fbm(H, H, 6, 131), 0.35)
c["height"] = vnoise(H, H, 3, 132) * 1.5
cells["foliage"] = c
# 遠くの森（緑のかたまりのむら）
c = cell((84, 122, 92), 0.95)
blob = fbm(H, H, 7, 141)
c["color"] *= (0.7 + 0.6 * blob)[..., None]
c["color"] = c["color"] * 0.85 + np.array((150, 170, 180), np.float32) / 255 * 0.15  # 遠くは少し青く白い
c["height"] = blob * 1.5
cells["forest"] = c
# 白い石・しっくい
c = cell((206, 202, 192), 0.8)
tint(c, fbm(H, H, 16, 151), 0.1)
c["height"] = fbm(H, H, 6, 152) * 0.4
cells["white"] = c

for key, c in cells.items():  # でこぼこ: 高さの差から作る（くり返す絵は、はしもつなぐ）
    t = c.pop("height")
    v = np.stack([np.zeros_like(t), np.zeros_like(t), np.ones_like(t)], axis=-1)
    if np.any(t):
        dx = (np.roll(t, -1, 1) - np.roll(t, 1, 1)) * 0.25
        dy = (np.roll(t, -1, 0) - np.roll(t, 1, 0)) * 0.25
        v = np.stack([-dx, -dy, np.ones_like(t)], axis=-1)
    c["normal"] = (v / np.linalg.norm(v, axis=-1, keepdims=True) * 0.5 + 0.5).astype(np.float32)
    np.clip(c["color"], 0, 1, out=c["color"])
    c["roughness"] = np.repeat(c["roughness"][..., None], 3, axis=-1)
    c["metalness"] = np.repeat(c["metalness"][..., None], 3, axis=-1)

atlas = {}
for kind, fill in (("color", None), ("normal", FLAT), ("roughness", 0.8), ("metalness", 0.0)):
    a = np.ones((SIZE, SIZE, 4), dtype=np.float32)
    if fill is None:  # 使わない所は、近くの色でうめる（黒いままだと、つやの画像で鏡になる）
        a[..., :3] = np.array((150, 146, 138), np.float32) / 255
    else:
        a[..., :3] = fill
    for name, (x, y, _, _) in CELLS.items():
        gg = round(GUTTER * PX)
        src = np.pad(cells[name][kind], ((gg, gg), (gg, gg), (0, 0)), mode="wrap" if name in TILED else "edge")
        x0, y0 = round(x * PX) - gg, round(y * PX) - gg
        a[y0:y0 + src.shape[0], x0:x0 + src.shape[1], :3] = src
    img = bpy.data.images.new("dazaifu_" + kind, SIZE, SIZE, alpha=False)
    img.colorspace_settings.name = "sRGB" if kind == "color" else "Non-Color"
    img.pixels.foreach_set(a.reshape(-1))
    img.update()
    img.filepath_raw = os.path.join(OUT, "town13_dazaifu_%s.png" % kind)
    img.file_format = "PNG"
    img.save()
    atlas[kind] = img

pbr = bpy.data.materials.new("pbr_dazaifu")
pbr.use_nodes = True
nt = pbr.node_tree
bsdf = next(nd for nd in nt.nodes if nd.type == "BSDF_PRINCIPLED")
for kind, sock in (("color", "Base Color"), ("roughness", "Roughness"), ("metalness", "Metallic")):
    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = atlas[kind]
    nt.links.new(tn.outputs["Color"], bsdf.inputs[sock])
tn = nt.nodes.new("ShaderNodeTexImage")
tn.image = atlas["normal"]
nm = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
plain = bpy.data.materials.new("TownSeasonPlain")
flat_pbr = bpy.data.materials.new("TownDazaifuPBR")  # 書き出しは画像をつながない材質（FBX に画像の場所を入れない）。Studio で dazaifu の 4 枚をはる

# =============================== 書き出し ===============================
report = {"_comment": "TOWN-026 太宰府・宝満山（town13_dazaifu_kit.py が書く）。座標 = 新しい街の座標（studs・x と z と高さ）。基準点 = 街の基準点（Origin_Marker）。"
                      "正面 = -Y（FBX）＝街の -z（扉の側）。当たりは src/server/Town13Dazaifu.luau のまま（変えていない）",
          "move": {"x": DX, "z": DZ}, "texture_set": "dazaifu", "cells": {k: list(v) for k, v in CELLS.items()}, "files": [], "breakables": [], "total_tris": TOTAL}


def bounds_of(obs):
    xs = [v.co.x for ob in obs for v in ob.data.vertices]
    ys = [v.co.y for ob in obs for v in ob.data.vertices]
    zs = [v.co.z for ob in obs for v in ob.data.vertices]
    return {"x0": round(min(xs), 2), "x1": round(max(xs), 2), "z0": round(min(ys), 2), "z1": round(max(ys), 2), "y0": round(min(zs), 2), "y1": round(max(zs), 2)}


for (model, meshes, fname, tex) in GROUPS:
    obs = built[model]
    coll = bpy.data.collections.new(model)
    scene.collection.children.link(coll)
    for (ob, _, _) in obs:
        scene.collection.objects.unlink(ob)
        coll.objects.link(ob)
        ob.data.materials.clear()
        ob.data.materials.append(plain if model.endswith("Season") else flat_pbr)
    mk = bpy.data.meshes.new("Origin_Marker_" + model)
    q = 0.1
    mk.from_pydata([(x, y, z) for z in (-q, q) for y in (-q, q) for x in (-q, q)], [],
                   [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    mk.materials.append(plain if model.endswith("Season") else flat_pbr)
    mko = bpy.data.objects.new("Origin_Marker_" + model, mk)
    coll.objects.link(mko)
    path = os.path.join(OUT, fname)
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
    report["files"].append({"file": fname, "model": model, "meshes": [ob.name for (ob, _, _) in obs], "tris": sum(t for (_, _, t) in obs),
                            "tris_each": {ob.name: t for (ob, _, t) in obs}, "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest(),
                            "bounds": bounds_of([ob for (ob, _, _) in obs]), "texture": tex,
                            "solid": {ob.name: f for (ob, f, _) in obs}})
    print(model, report["files"][-1]["tris"], "tris", report["files"][-1]["sha256"][:12])
report["breakables_visual"] = []
for bid in sorted(brk):
    vb = bounds_of([mm_ob for mm_ob in bpy.data.objects if re.match(r"^Brk_%s(_Glass)?_1$" % bid, mm_ob.name)])
    bb = dict(zip(("x0", "x1", "z0", "z1", "y0", "y1"), BRK_BOX[bid]))
    for k in ("x0", "z0", "y0"):
        assert vb[k] >= bb[k] - 0.3, (bid, k, vb[k], bb[k])
    for k in ("x1", "z1", "y1"):
        assert vb[k] <= bb[k] + 0.3, (bid, k, vb[k], bb[k])
    report["breakables"].append(dict({"id": bid, "label": BRK_LABEL[bid]}, **bb))
    report["breakables_visual"].append(dict({"id": bid}, **vb))
for kind in ("color", "normal", "roughness", "metalness"):
    p = os.path.join(OUT, "town13_dazaifu_%s.png" % kind)
    report.setdefault("images", {})["town13_dazaifu_%s.png" % kind] = {"sha256": hashlib.sha256(open(p, "rb").read()).hexdigest(), "size": SIZE}
with open(os.path.join(OUT, "town13_dazaifu_kit.json"), "w", encoding="utf-8", newline="\n") as fh:
    json.dump(report, fh, ensure_ascii=False, indent=1)
print("TOTAL", TOTAL, "breakables", len(report["breakables"]))

# =============================== 確かめる絵（DAZAIFU_PREVIEW=1 のときだけ・書き出した後） ===============================
if os.environ.get("DAZAIFU_PREVIEW") != "1":
    sys.exit(0)
sys.path.insert(0, os.path.join(REPO, "docs", "proposals", "town13_dazaifu_v2"))
import preview_scene  # noqa: E402

for ob in bpy.data.objects:
    if ob.type == "MESH" and ob.data.materials and ob.data.materials[0] == flat_pbr:
        ob.data.materials[0] = pbr
TINTS = {"Plum": (176, 160, 96), "Maple": (226, 92, 52)}  # 秋（Config.WORLD_CLOCK.SEASON_TINTS.autumn と同じ）
for name, mm in season.items():
    ob = bpy.data.objects[mm.name]
    mt = bpy.data.materials.new("season_" + name)
    mt.use_nodes = True
    b = next(nd for nd in mt.node_tree.nodes if nd.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in TINTS[name]) + (1.0,)
    b.inputs["Roughness"].default_value = 0.9
    ob.data.materials[0] = mt
preview_scene.shoot(scene, os.environ.get("DAZAIFU_PREVIEW_DIR", os.path.join(REPO, "docs", "proposals", "town13_dazaifu_v2")), "after")
