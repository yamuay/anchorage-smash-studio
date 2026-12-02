"""TOWN-036: 1/13 の新しい街の「太宰府天満宮」を実物らしく作り直し、春日市の「春日神社」を足す。

太宰府天満宮: 今の Town13DazaifuLandmark（楼門・本殿・回廊・1,868 三角形）を、新しい Town13Tenmangu で置きかえる。
  当たりの形（src/server/Town13Dazaifu.luau の楼門・本殿・回廊の箱）は変えない。見た目だけ、柱・縁と高欄・組物・軒の厚みなどを足す。
  境内に、志賀社（小さな古いお社）・手水舎・絵馬堂・本殿のうしろの楠 3 本を足す（当たりは kit.json の colliders）。
春日神社（春日市）: 新しい Town13Kasuga。太宰府の区画の西どなり（x -72〜-46.5・z 163〜268）。南の道から北へ参道。
  石の鳥居 → 灯ろう → 左に御池（春日の婿押しの「樽せり」の池）・右に神楽殿 → 石段 → 上の段（社殿は境内の上の段にある）に拝殿・本殿・若宮社・楠。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    python3 assets/blender/town13_tenmangu_kit.py -- <出力フォルダ>        （クラウドの pip の bpy 5.3.0）
    blender --background --factory-startup --python assets/blender/town13_tenmangu_kit.py -- <出力フォルダ>
    TENMANGU_PREVIEW=1 なら、確かめる絵も書く（Cycles・CPU・docs/proposals/town13_tenmangu/）。
出力（基準点 = 街の基準点の目印 Origin_Marker_<Model>。今の Town13DazaifuLandmark と同じ置き方）:
    t13d_tenmangu.fbx   Town13Tenmangu   楼門・本殿・回廊・志賀社・手水舎・絵馬堂・楠（画像の組 dazaifu ＝上げ済み・新しい画像なし）
    t13k_kasuga.fbx     Town13Kasuga     春日神社（画像の組 dazaifu）
    t13d_kit.json       三角形・大きさ・SHA-256・当たりの箱（colliders）

数字のもと（2026-12-02 に文章だけを読んだ。写真はトレースしない）:
- 太宰府天満宮: 本殿の屋根は 檜皮葺（観光庁 多言語解説文 R5-00333）。楼門は正面から見ると 2 重・うしろから見ると 1 重の屋根に見える。
  心字池の 3 つの橋（太鼓橋・平橋・太鼓橋）をわたると、左に志賀社と手水舎、正面に楼門、池の東に絵馬堂、本殿のまわりに楠の大木。
- 春日神社（春日市 春日 1 丁目・公式サイト kasugajinjya.jp「由緒」「春日の婿押し」）: 768 年に大和の春日大社から神を迎えた。
  1696 年に社殿を「境内上段に引き上げ」た。境内に若宮社（末社）・藩主が奉献した石灯ろう。
  1 月の「春日の婿押し」（国の重要無形民俗文化財）は、裸の男たちが「御池」で樽をうばい合い、拝殿にかけ上がる。
- 本殿の形（春日造: 正面が妻・前に庇の屋根・朱）と神楽殿（神楽をまう、まわりが開いた舞台）は、ふつうの神社の形からの設計値（実物の寸法は未確認）。
紋・お札・名前の看板・ロゴ・写真なし（面のもようは、上げ済みの画像の組 dazaifu だけ）。形を使ってよいかは、公開の前に見直す。
座標: Blender の (x, y, z) = 新しい街の (x, z, 高さ)。正面 = -Y（扉の側）。天満宮は今の当たりと同じく「今の街の z」で書き、Y() で +24 する。
春日神社は新しい街の z をそのまま書く。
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

# 新しい街へのずれ（Town13Layout.MOVE.dazaifu と同じでないと止める）
DX, DZ = 0.0, 24.0
_layout = open(os.path.join(REPO, "src", "shared", "Town13Layout.luau"), encoding="utf-8").read()
_m = re.search(r"dazaifu\s*=\s*\{\s*x\s*=\s*(-?[\d.]+)\s*,\s*z\s*=\s*(-?[\d.]+)\s*\}", _layout)
assert _m and float(_m.group(1)) == DX and float(_m.group(2)) == DZ, "Town13Layout.MOVE.dazaifu とずれの数がちがう"

for ob in list(bpy.data.objects):  # pip の bpy の、はじめの箱などを消す
    bpy.data.objects.remove(ob)
scene = bpy.context.scene


def Y(z_old):
    """今の街の z → Blender の y（新しい街の z）"""
    return z_old + DZ


# ---- 以下の画像の置き場所・Mesh・屋根の関数は town13_dazaifu_kit.py（TOWN-026）の写し。画像の組 dazaifu の置き場所と同じでないといけない ----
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


# ---- 石の鳥居・灯ろう（town13_dazaifu_kit.py の写し） ----
def stone_torii(m, x, z, w, h, seg=10):
    """石の鳥居（柱の上の笠木は両はしがそり上がる）。柱の当たり = Luau の K.torii（はば w・高さ h・柱の太さ 0.69）"""
    t = max(0.5, h * 0.09)
    r = t * 1.1 / 2
    for s in (-1, 1):
        px = x + s * w / 2
        m.cyl(px, Y(z), r * 1.05, r * 0.92, 0.0, h, "white", seg=seg)
        m.cyl(px, Y(z), r * 1.6, r * 1.15, 0.0, 0.45, "stone", seg=seg)  # 亀腹（下の台）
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




# =============================== 小さな部品 ===============================
_kit26 = json.load(open(os.path.join(REPO, "assets", "meshes", "town13", "town13_dazaifu_kit.json"), encoding="utf-8"))
for _n, _c in CELLS.items():  # 上げ済みの画像の組 dazaifu と、置き場所が同じこと
    assert list(_c) == _kit26["cells"][_n], "画像の組 dazaifu の置き場所がちがう: " + _n
COLLIDERS = []  # (model, 名前, x0, x1, z0, z1, y0, y1)  新しい街の座標・y = 高さ


def col(model, name, x0, x1, z0, z1, y0, y1):
    COLLIDERS.append({"model": model, "name": name, "x0": round(x0, 2), "x1": round(x1, 2), "z0": round(z0, 2), "z1": round(z1, 2),
                      "y0": round(y0, 2), "y1": round(y1, 2)})


HEAD_ROOM = 5.6  # 人（5 studs）が歩ける所の、床から屋根・はりの下までの高さ（Codex PR #209 P2: 神楽殿の舞台で頭がめりこんだ）


def mark(m):
    """今までに作った頂点の数（lift で、このあとに作った形だけを上げる）"""
    return len(m.bm.verts)


def lift(m, n0, dz):
    """n0 のあとに作った形（new_solid で頂点は別）を dz だけ上げる"""
    m.bm.verts.ensure_lookup_table()
    for v in m.bm.verts[n0:]:
        v.co.z += dz


def post(m, x, y, z0, z1, r=0.26, cell="verm", seg=4):
    """柱（seg = 4 は角柱・正面の目立つ柱だけ 6 か 8）"""
    m.cyl(x, y, r, r, z0, z1, cell, seg=seg, spin=math.pi / seg)


def rail(m, pts, z0, h=0.75, cell="verm", every=0.0):
    """高欄（上の手すりと下の横木・はしの柱）。pts = 折れ線の点 (x, y)"""
    for (a, b) in zip(pts, pts[1:]):
        m.bar((a[0], a[1], z0 + h), (b[0], b[1], z0 + h), 0.14, 0.14, cell)
    for i, p in enumerate(pts):
        m.box(p[0] - 0.09, p[0] + 0.09, p[1] - 0.09, p[1] + 0.09, z0, z0 + h + 0.12, cell)
        if i in (0, len(pts) - 1):
            m.cyl(p[0], p[1], 0.1, 0.0, z0 + h + 0.12, z0 + h + 0.3, "gold", seg=4)  # 擬宝珠（はしだけ）


def kusu(m, x, y, z0, s, seed):
    """楠の大木（太い幹・大きく広がる丸い葉のかたまり）"""
    rr = random.Random(seed)
    m.cyl(x, y, 0.8 * s, 0.38 * s, z0 - 0.2, z0 + 5.2 * s, "wood", seg=6)
    tips = []
    for q in range(2):
        ang = math.pi * q + rr.random() * 0.8
        tip = (x + math.cos(ang) * 1.9 * s, y + math.sin(ang) * 1.9 * s, z0 + 6.4 * s)
        m.bar((x, y, z0 + 4.2 * s), tip, 0.36 * s, 0.36 * s, "wood")  # 枝は頭より上から出す
        tips.append(tip)
    m.ell(x, y, z0 + 8.0 * s, 3.1 * s, 3.1 * s, 2.4 * s, "foliage", 6, 3, 0.18, seed)
    for q, (tx, ty, tz) in enumerate(tips):
        m.ell(tx + (tx - x) * 0.45, ty + (ty - y) * 0.45, tz + 0.7 * s, 2.4 * s, 2.4 * s, 1.7 * s, "foliage", 6, 2, 0.2, seed * 7 + q)


# =============================== 太宰府天満宮（Town13Tenmangu・今の街の z で書く） ===============================
R_LIFT = HEAD_ROOM - 4.6  # 楼門の 1 階のはりの下を、くぐる道の上 5.6 にする（当たりの箱は今のまま 5）


def romon(m):
    """楼門: 当たり = 左右の箱（x 12.5〜16.5・23.5〜27.5・z 192.5〜195.5・高さ 5）と、まん中のくぐれる道（はば 7）。
    1 階は朱の柱と白いかべ・2 階は縁と高欄のまわる白いかべ・正面だけ下の屋根（正面から 2 重・うしろから 1 重に見える）"""
    y0, y1 = Y(192.5), Y(195.5)
    for (x0, x1) in ((12.5, 16.5), (23.5, 27.5)):
        m.box(x0 - 0.15, x1 + 0.15, y0 - 0.15, y1 + 0.15, 0.0, 0.45, "stone", tile=2.0)
        m.box(x0 + 0.25, x1 - 0.25, y0 + 0.25, y1 - 0.25, 0.45, 4.6 + R_LIFT, "honden", "verm")
    for xx in (12.65, 16.35, 23.65, 27.35):  # 1 階の柱（かべの角と、通り道の両がわ）
        post(m, xx, y0 + 0.2, 0.45, 4.75 + R_LIFT, 0.24, seg=6)  # 正面だけ（うしろは上の屋根の軒がかくす）
    n0 = mark(m)  # ここから上（はり・2 階・屋根）は、くぐる道の上に頭の高さをあけるため R_LIFT だけ上げる
    m.box(12.4, 27.6, y0 + 0.05, y1 - 0.05, 4.6, 5.25, "verm", "wood")  # 頭貫と組物の帯
    m.box(12.2, 27.8, y0 - 0.15, y1 + 0.15, 5.25, 5.75, "wood")  # 組物
    m.box(17.6, 22.4, y0 - 0.1, y0 + 0.08, 4.7, 5.2, "white")  # 通り道の上の額のかわりの板（字なし）
    # 正面の下の屋根（ひわだ・前へ 2.2 出る・軒は厚い）
    prof = [(y0 + 0.2, 6.75), (y0 - 1.0, 6.2), (y0 - 2.2, 5.8), (y0 - 2.2, 5.45), (y0 + 0.2, 6.35)]
    m.extrude(prof, [10.6, 29.4], "x", ["hiwada", "hiwada", "wood", "wood", "wood"], "wood")
    # 2 階: 縁（板）・高欄・白いかべに朱の柱
    m.box(13.2, 26.8, y0 - 0.5, y1 + 0.5, 5.75, 6.1, "wood")
    rail(m, [(13.3, y0 - 0.4), (26.7, y0 - 0.4), (26.7, y1 + 0.4), (13.3, y1 + 0.4), (13.3, y0 - 0.4)], 6.1, 0.6)
    m.box(14.2, 25.8, y0 + 0.35, y1 - 0.35, 6.1, 8.75, "honden", "wood")
    for xx in (14.2, 18.07, 21.93, 25.8):
        post(m, xx, y0 + 0.35, 6.1, 8.8, 0.18)
    m.box(13.9, 26.1, y0 + 0.1, y1 - 0.1, 8.75, 9.2, "wood")  # 2 階の組物
    # 上の屋根（入母屋に近い形・角がそり上がる）。うしろの軒は低く長く（うしろから見て 1 つの屋根に見える）
    hip_roof(m, 20, (y0 + y1) / 2, 9.15, 6.0, 1.2, 2.4, 2.6, 5.6, 0.25, 0.75, 0.32, "hiwada", "wood", "wood", 4)
    prof = [(y1 - 0.3, 9.2), (y1 + 1.2, 8.1), (y1 + 2.6, 6.9), (y1 + 2.6, 6.6), (y1 - 0.3, 8.8)]
    m.extrude(prof, [12.0, 28.0], "x", ["hiwada", "hiwada", "wood", "wood", "wood"], "wood")
    m.box(14.0, 26.0, (y0 + y1) / 2 - 0.3, (y0 + y1) / 2 + 0.3, 11.72, 12.15, "hiwada")  # 棟
    for xx in (14.0, 26.0):
        m.box(xx - 0.18, xx + 0.18, (y0 + y1) / 2 - 0.28, (y0 + y1) / 2 + 0.28, 11.7, 12.35, "gold")  # 棟のはしの飾り（字・紋なし）
    lift(m, n0, R_LIFT)


def honden(m):
    """本殿: 前の屋根が長くのびる形（ひのきの皮の屋根）と、正面まん中の丸い屋根（向拝）。5 間 × 4 間・まわりに縁と高欄。
    当たり = 台（x 9.4〜30.6・z 223.4〜234.6・高さ 0.6）・本体（x 10〜30・z 224〜234・高さ 0.6〜5.6）・石段（x 15〜25・z 220〜223.4・高さ 0.3）"""
    m.box(9.4, 30.6, Y(223.4), Y(234.6), 0.0, 0.6, "white", "stone", tile=5.3)
    m.box(15, 25, Y(220), Y(223.4), 0.0, 0.3, "stone", tile=2.5)
    m.box(15.5, 24.5, Y(221.2), Y(223.4), 0.3, 0.6, "stone", tile=2.25)
    # 縁（床板）と高欄（正面のまん中は階段のためにあける）
    m.box(9.6, 30.4, Y(223.6), Y(234.4), 0.6, 1.05, "wood")
    yf, yb = Y(223.75), Y(234.25)
    rail(m, [(16.2, yf), (9.75, yf), (9.75, yb), (30.25, yb), (30.25, yf), (23.8, yf)], 1.05, 0.7)
    # 木の階段（向拝の下・縁まで）
    for k, (za, zb) in enumerate(((0.6, 0.8), (0.8, 1.0))):
        m.box(16.4, 23.6, Y(222.2 + 0.7 * k), Y(223.6), za, zb, "wood")
    # 本体: 白いかべと格子の戸の絵（柱の内がわ）
    m.box(10.7, 29.3, Y(224.7), Y(233.3), 1.05, 4.75, "honden", "wood", tile=4.6)
    xs = [10.5 + 19.0 * k / 5 for k in range(6)]
    ys = [Y(224.5) + (Y(233.5) - Y(224.5)) * k / 4 for k in range(5)]
    for xx in xs:  # 正面は丸い柱・うしろは角の柱（うしろの柱は回廊の外からしか見えない）
        post(m, xx, ys[0], 1.05, 4.8, 0.27, seg=6)
    for xx in (xs[0], xs[-1]):
        post(m, xx, ys[-1], 1.05, 4.8, 0.27)
    for yy in ys[1:-1:2]:
        for xx in (xs[0], xs[-1]):
            post(m, xx, yy, 1.05, 4.8, 0.27)
    m.box(10.2, 29.8, Y(224.2), Y(233.8), 4.75, 5.2, "verm", "wood")  # 頭貫
    m.box(9.95, 30.05, Y(223.95), Y(234.05), 5.2, 5.6, "wood")  # 組物の帯
    # 屋根: 前（-y）へ長くのびる切妻を x へ押し出す（軒は厚く、先がそり上がる）
    yb2, yf2 = Y(234) + 1.6, Y(220.0)
    ridge_y, ridge_z = Y(229.6), 10.2
    top = []
    n = 5
    for q in range(n + 1):  # 前の軒 → 棟（そりで少しへこむ）
        t = q / n
        top.append((yf2 + (ridge_y - yf2) * t, 4.25 + (ridge_z - 4.25) * t - 0.55 * math.sin(math.pi * t) + 0.25 * (1 - t) ** 6))
    for q in range(1, n + 1):  # 棟 → うしろの軒
        t = q / n
        top.append((ridge_y + (yb2 - ridge_y) * t, ridge_z + (5.65 - ridge_z) * t - 0.35 * math.sin(math.pi * t) + 0.15 * t ** 6))
    bot = [(yb2, 5.25), (Y(234), 5.55), (Y(224), 5.55), (yf2 + 0.4, 3.95), (yf2, 4.05)]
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
    prof += [(a, b - 0.34) for (a, b) in reversed(prof)]
    m.extrude(prof, [Y(219.6), Y(222.8)], "y", ["hiwada"] * n + ["wood"] * (n + 2), "verm")
    for xx in (16.5, 23.5):  # 向拝の柱（当たりなし）
        post(m, xx, Y(220.6), 0.3, 4.3, 0.28, seg=8)
    m.bar((16.5, Y(220.6), 3.95), (23.5, Y(220.6), 3.95), 0.3, 0.3, "verm")
    m.box(18.9, 21.1, Y(222.1), Y(223.1), 0.6, 1.4, "wood")  # さい銭箱（字なし）
    # 向拝と前の屋根の下（石段の上）は、屋根が低い（4〜5.5）ので入れない見えない箱（頭がめりこむため・Codex PR #209 P2 と同じ理由）
    col("Town13Tenmangu", "Honden_Front", 9.4, 30.6, Y(220.0), Y(224.0), 0.3, 5.6)


def corridor(m, x0, x1, z0, z1, along, inner):
    """回廊: 朱の柱・白いかべと連子窓の絵・ひのきの皮の屋根。当たり = Luau の箱（高さ 3.4）。inner = 境内の側（柱をならべる）"""
    y0, y1 = Y(z0), Y(z1)
    m.box(x0 - 0.05, x1 + 0.05, y0 - 0.05, y1 + 0.05, 0.0, 0.35, "stone")
    if along == "y":
        wx0, wx1 = (x0, x1 - 0.55) if inner > 0 else (x0 + 0.55, x1)
        m.box(wx0, wx1, y0, y1, 0.35, 2.65, "renji", "wood", tile=4.5)
        px = x1 - 0.2 if inner > 0 else x0 + 0.2
        n = max(1, round((y1 - y0) / 6.0))
        for k in range(n + 1):
            m.box(px - 0.13, px + 0.13, y0 + (y1 - y0) * k / n - 0.13, y0 + (y1 - y0) * k / n + 0.13, 0.35, 2.66, "verm")
        m.box(min(px, wx0) - 0.1, max(px, wx1) + 0.1, y0, y1, 2.55, 2.75, "verm")  # 頭貫
        gable_y(m, y0 - 0.2, y1 + 0.2, (x0 + x1) / 2, (x1 - x0) / 2, 2.62, 0.95, 0.7, 0.16, "hiwada", "wood", 0.18, 2)
        attic(m, y0, y1, x0, x1, 2.74, 0.62, "y", "white", FULL)
        m.box((x0 + x1) / 2 - 0.12, (x0 + x1) / 2 + 0.12, y0 - 0.2, y1 + 0.2, 3.4, 3.6, "hiwada")
    else:
        wy0, wy1 = (y0, y1 - 0.55) if inner > 0 else (y0 + 0.55, y1)
        m.box(x0, x1, wy0, wy1, 0.35, 2.65, "renji", "wood", tile=4.5)
        py = y1 - 0.2 if inner > 0 else y0 + 0.2
        n = max(1, round((x1 - x0) / 6.0))
        for k in range(n + 1):
            m.box(x0 + (x1 - x0) * k / n - 0.13, x0 + (x1 - x0) * k / n + 0.13, py - 0.13, py + 0.13, 0.35, 2.66, "verm")
        m.box(x0, x1, min(py, wy0) - 0.1, max(py, wy1) + 0.1, 2.55, 2.75, "verm")
        gable_x(m, x0 - 0.2, x1 + 0.2, (y0 + y1) / 2, (y1 - y0) / 2, 2.62, 0.95, 0.7, 0.16, "hiwada", "wood", 0.18, 2)
        attic(m, x0, x1, y0, y1, 2.74, 0.62, "x", "white", FULL)
        m.box(x0 - 0.2, x1 + 0.2, (y0 + y1) / 2 - 0.12, (y0 + y1) / 2 + 0.12, 3.4, 3.6, "hiwada")


def shigasha(m):
    """志賀社: 池をわたった左の、小さな古いお社（色をぬらない木・ひわだの屋根・正面に庇）。x -5〜-0.5・今の z 172.5〜177"""
    cx, y0, y1 = -2.75, Y(173.6), Y(176.6)
    m.box(-5.0, -0.5, Y(172.5), Y(177.0), 0.0, 0.5, "stone", "white", tile=2.0)
    m.box(cx - 1.4, cx + 1.4, y0 + 0.5, y1 - 0.2, 0.5, 0.85, "wood")  # 縁
    m.box(cx - 1.1, cx + 1.1, y0 + 0.8, y1 - 0.4, 0.85, 2.6, "wood", sub=(0.0, 1.0, 0.0, 1.0))
    for xx in (cx - 1.15, cx + 1.15):
        post(m, xx, y0 + 0.75, 0.85, 2.7, 0.14, "wood")
        post(m, xx, y0 - 0.1, 0.5, 2.2, 0.12, "wood")  # 庇の柱
    gable_x(m, cx - 1.75, cx + 1.75, (y0 + 0.8 + y1 - 0.4) / 2, (y1 - y0 - 1.2) / 2, 2.6, 1.15, 0.7, 0.16, "hiwada", "wood", 0.12, 3)
    prof = [(y0 + 0.9, 2.75), (y0 - 0.55, 2.15), (y0 - 0.55, 1.98), (y0 + 0.9, 2.55)]  # 前の庇（流れる屋根）
    m.extrude(prof, [cx - 1.6, cx + 1.6], "x", ["hiwada", "wood", "wood", "wood"], "wood")
    m.box(cx - 1.0, cx + 1.0, (y0 + y1) / 2 + 0.15, (y0 + y1) / 2 + 0.45, 3.65, 3.85, "hiwada")
    col("Town13Tenmangu", "Shigasha", -5.0, -0.5, Y(172.5), Y(177.0), 0.0, 2.6)


T_LIFT = HEAD_ROOM + 0.18 - 2.95  # 手水舎のはりの下 = 床（0.18）+ 5.6


def temizuya(m):
    """手水舎: 4 本の柱とひわだの屋根・まん中に大きな石の水ばち（水は白い石のくぼみで表す）。x -5.5〜0・今の z 182〜188"""
    cx, cy = -2.75, Y(185.0)
    m.box(cx - 2.6, cx + 2.6, cy - 2.8, cy + 2.8, 0.0, 0.18, "stone", tile=2.6)
    for sx in (-1, 1):
        for sy in (-1, 1):
            post(m, cx + sx * 2.1, cy + sy * 2.3, 0.18, 3.0 + T_LIFT, 0.2, "verm")
    m.box(cx - 1.25, cx + 1.25, cy - 0.75, cy + 0.75, 0.18, 1.0, "white", "stone")  # 水ばち（ひとつの石）
    m.box(cx - 1.05, cx + 1.05, cy - 0.55, cy + 0.55, 1.0, 1.06, "glass", sub=(0.3, 0.45, 0.6, 0.95))  # 水の面（ガラスの絵の、枠のない所）
    n0 = mark(m)  # はりと屋根は、水ばちのまわりを歩く人の頭より上へ上げる
    m.box(cx - 2.25, cx + 2.25, cy - 2.45, cy + 2.45, 2.95, 3.25, "verm", "wood")
    hip_roof(m, cx, cy, 3.2, 2.2, 2.4, 0.9, 1.7, 0.9, 0.12, 0.35, 0.22, "hiwada", "wood", "wood", 3)
    m.box(cx - 0.95, cx + 0.95, cy - 0.12, cy + 0.12, 4.85, 5.05, "hiwada")
    lift(m, n0, T_LIFT)
    col("Town13Tenmangu", "Temizu_Basin", cx - 1.25, cx + 1.25, cy - 0.75, cy + 0.75, 0.0, 1.0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            col("Town13Tenmangu", "Temizu_Post", cx + sx * 2.1 - 0.2, cx + sx * 2.1 + 0.2, cy + sy * 2.3 - 0.2, cy + sy * 2.3 + 0.2, 0.0, 3.0 + T_LIFT)


E_LIFT = HEAD_ROOM + 0.35 - 2.0  # 絵馬堂のいちばん低い板の下 = 床（0.35）+ 5.6


def emado(m):
    """絵馬堂: 池の東の、まわりが開いた長いお堂（太い柱・瓦の屋根・はりに大きな絵の板）。x 37.0〜41.3・今の z 172〜180"""
    x0, x1, z0, z1 = 37.0, 41.3, 172.0, 180.0
    y0, y1 = Y(z0), Y(z1)
    m.box(x0, x1, y0, y1, 0.0, 0.35, "stone", "white", tile=2.0)
    for xx in (x0 + 0.35, x1 - 0.35):
        for k in range(3):
            post(m, xx, y0 + 0.35 + (y1 - y0 - 0.7) * k / 2, 0.35, 3.1 + E_LIFT, 0.22, "wood")
    n0 = mark(m)  # はり・板・屋根は、床の上を歩く人の頭より上へ
    m.box(x0 + 0.15, x1 - 0.15, y0 + 0.15, y1 - 0.15, 3.05, 3.4, "wood")
    m.box(x0 + 0.5, x0 + 0.62, (y0 + y1) / 2 - 1.6, (y0 + y1) / 2 + 1.6, 2.0, 2.95, "wood")  # はりの上の大きな絵の板（字も絵もない、古い板の色）
    hip_roof(m, (x0 + x1) / 2, (y0 + y1) / 2, 3.35, (x1 - x0) / 2 - 0.15, (y1 - y0) / 2 - 0.15, 0.6, 1.6, 0.35, 2.4, 0.15, 0.26,
             "kawara", "wood", "wood", 3)
    lift(m, n0, E_LIFT)
    col("Town13Tenmangu", "Emado_Floor", x0, x1, y0, y1, 0.0, 0.35)
    for xx in (x0 + 0.35, x1 - 0.35):
        for k in range(3):
            yy = y0 + 0.35 + (y1 - y0 - 0.7) * k / 2
            col("Town13Tenmangu", "Emado_Post", xx - 0.22, xx + 0.22, yy - 0.22, yy + 0.22, 0.35, 3.1 + E_LIFT)


def build_tenmangu(m, trees):
    romon(m)
    honden(m)
    corridor(m, 1, 2.6, 196, 232, "y", 1)
    corridor(m, 37.4, 39, 196, 232, "y", -1)
    corridor(m, 1, 12.5, 193.2, 194.8, "x", 1)
    corridor(m, 27.5, 39, 193.2, 194.8, "x", 1)
    shigasha(m)
    temizuya(m)
    emado(m)
    for i, (x, z, s) in enumerate(((7.5, 240.5, 1.3), (20.5, 243.0, 1.4), (33.0, 240.5, 1.25))):  # 本殿のうしろの楠
        kusu(trees, x, Y(z), 0.0, s, 900 + i)
        col("Town13Tenmangu", "Kusu_Trunk", x - 0.6 * s, x + 0.6 * s, Y(z) - 0.6 * s, Y(z) + 0.6 * s, 0.0, 3.6 * s)


# =============================== 春日神社（Town13Kasuga・新しい街の z をそのまま書く） ===============================
KX = -59.0  # 参道のまん中
KASUGA_LOT = (-72.0, -46.5, 163.0, 268.0)
H_LIFT = 2.2  # 拝殿のかべ・屋根を上げる数（軒と向拝の庇の下を、上の段から 5.2 より上にする）
TERRACE = (-71.0, -47.5, 218.0, 266.0, 1.5)  # 上の段（石がき）x0, x1, z0, z1, 高さ


def k_torii(m, x, y, w, h):
    """石の鳥居（stone_torii と同じ形・新しい街の z で書く）"""
    stone_torii(m, x, y - DZ, w, h, seg=6)
    t = max(0.5, h * 0.09)
    for s in (-1, 1):
        col("Town13Kasuga", "Torii_Pillar", x + s * w / 2 - t * 0.6, x + s * w / 2 + t * 0.6, y - t * 0.6, y + t * 0.6, 0.0, h)


def k_lantern(m, x, y, s=1.0, z0=0.0):
    """かるい石の灯ろう（台・竿・火袋・笠）。天満宮の lantern より三角形が少ない"""
    m.box(x - 0.4 * s, x + 0.4 * s, y - 0.4 * s, y + 0.4 * s, z0, z0 + 0.25 * s, "stone")
    m.cyl(x, y, 0.2 * s, 0.17 * s, z0 + 0.25 * s, z0 + 1.45 * s, "white", seg=4, spin=math.pi / 4)
    m.box(x - 0.3 * s, x + 0.3 * s, y - 0.3 * s, y + 0.3 * s, z0 + 1.45 * s, z0 + 2.05 * s, "white", "stone")
    m.cyl(x, y, 0.62 * s, 0.0, z0 + 2.0 * s, z0 + 2.6 * s, "stone", seg=4, spin=math.pi / 4)
    col("Town13Kasuga", "Lantern", x - 0.3 * s, x + 0.3 * s, y - 0.3 * s, y + 0.3 * s, z0, z0 + 2.1 * s)


def kasuga_honden(m, cx, y0, z0, s=1.0, small=False):
    """春日造の本殿: 正面が妻（三角の面が前）・前に流れる庇・朱のかべと柱・棟に千木と鰹木。y0 = 庇の先（正面）・z0 = 床の高さ"""
    w, d = 2.0 * s, 3.2 * s
    ya, yb = y0 + 1.6 * s, y0 + 1.6 * s + d
    m.box(cx - w - 0.35 * s, cx + w + 0.35 * s, ya - 0.3 * s, yb + 0.3 * s, z0, z0 + 0.5 * s, "wood")  # 床と縁
    m.box(cx - w, cx + w, ya, yb, z0 + 0.5 * s, z0 + 2.8 * s, "honden", "verm", tile=2.0 * s)
    for xx in ([] if small else (cx - w, cx + w)):
        post(m, xx, ya, z0 + 0.5 * s, z0 + 2.9 * s, 0.17 * s)
    for xx in (cx - w * 0.75, cx + w * 0.75):  # 庇の柱
        post(m, xx, y0 + 0.25 * s, z0, z0 + 2.4 * s, 0.14 * s)
    for k in range(1 if small else 3):  # 正面の階段
        m.box(cx - 0.9 * s, cx + 0.9 * s, y0 + (0.2 + 0.45 * k) * s, ya - 0.3 * s, z0 + (0.15 * k - 0.15) * s, z0 + 0.15 * (k + 1) * s, "wood")
    gable_y(m, ya - 0.5 * s, yb + 0.5 * s, cx, w, z0 + 2.85 * s, 1.55 * s, 0.6 * s, 0.17 * s, "hiwada", "verm", 0.12 * s, 3)
    attic(m, ya - 0.05 * s, yb, cx - w, cx + w, z0 + 2.8 * s, 1.2 * s, "y", "verm", FULL)
    prof = [(ya + 0.1 * s, z0 + 3.2 * s), (ya - 0.9 * s, z0 + 2.75 * s), (y0 - 0.25 * s, z0 + 2.35 * s), (y0 - 0.25 * s, z0 + 2.15 * s),
            (ya + 0.1 * s, z0 + 2.95 * s)]  # 前の庇（そりのある流れ）
    m.extrude(prof, [cx - w - 0.55 * s, cx + w + 0.55 * s], "x", ["hiwada", "hiwada", "wood", "wood", "wood"], "verm")
    rz = z0 + 2.85 * s + 1.55 * s
    m.box(cx - 0.18 * s, cx + 0.18 * s, ya - 0.5 * s, yb + 0.5 * s, rz - 0.12 * s, rz + 0.12 * s, "hiwada")  # 棟
    if small:
        return
    for yy in (ya - 0.45 * s, yb + 0.45 * s):  # 千木（棟の両はしで交わる 2 本の板）
        for sx in (-1, 1):
            m.bar((cx - sx * 0.45 * s, yy, rz - 0.35 * s), (cx + sx * 0.55 * s, yy, rz + 0.75 * s), 0.12 * s, 0.1 * s, "gold")
    for k in range(2):  # 鰹木（棟の上に横にならぶ丸太）
        yy = ya + d * (k + 1) / 3
        m.bar((cx - 0.4 * s, yy, rz + 0.22 * s), (cx + 0.4 * s, yy, rz + 0.22 * s), 0.24 * s, 0.24 * s, "gold")


def build_kasuga(m, trees):
    x0, x1, z0, z1, th = TERRACE
    # 参道（石だたみ）と、南の道からの入口
    m.slab(KX - 2.0, KX + 2.0, 163.2, 213.0, -0.02, 0.06, "stone", 7.0)
    k_torii(m, KX, 167.0, 6.0, 6.6)
    for z in (174.0, 186.0):
        for sx in (-1, 1):
            k_lantern(m, KX + sx * 3.4, z)
    # 御池（春日の婿押しで、樽をうばい合う池）: 石のふちと水の面
    px0, px1, pz0, pz1 = -70.0, -63.2, 189.0, 204.0
    for (a0, a1, b0, b1) in ((px0, px1, pz0, pz0 + 0.6), (px0, px1, pz1 - 0.6, pz1), (px0, px0 + 0.6, pz0 + 0.6, pz1 - 0.6),
                             (px1 - 0.6, px1, pz0 + 0.6, pz1 - 0.6)):
        m.box(a0, a1, b0, b1, -0.6, 0.4, "white", "stone")
        col("Town13Kasuga", "Pond_Rim", a0, a1, b0, b1, 0.0, 0.4)
    m.box(px0 + 0.6, px1 - 0.6, pz0 + 0.6, pz1 - 0.6, -0.6, 0.1, "glass", sub=(0.3, 0.45, 0.6, 0.95))  # 水（あさい・歩ける）
    col("Town13Kasuga", "Pond_Water", px0 + 0.6, px1 - 0.6, pz0 + 0.6, pz1 - 0.6, -0.6, 0.1)
    # 神楽殿（神楽をまう、まわりが開いた舞台）
    gx0, gx1, gz0, gz1 = -55.2, -48.6, 191.5, 199.5
    gcx, gcy = (gx0 + gx1) / 2, (gz0 + gz1) / 2
    m.box(gx0, gx1, gz0, gz1, 0.0, 0.5, "stone", "white")
    m.box(gx0 + 0.3, gx1 - 0.3, gz0 + 0.3, gz1 - 0.3, 0.5, 1.4, "wood")  # 舞台の床（高い）
    for sx in (-1, 1):
        for k in range(2):
            post(m, gcx + sx * (gx1 - gx0 - 1.0) / 2, gz0 + 0.5 + (gz1 - gz0 - 1.0) * k, 1.4, 1.4 + HEAD_ROOM + 0.05, 0.18)
    kz = 1.4 + HEAD_ROOM  # 天井の板の下 = 舞台（1.4）+ 5.6（Codex PR #209 P2）
    m.box(gx0 + 0.3, gx1 - 0.3, gz0 + 0.3, gz1 - 0.3, kz, kz + 0.3, "verm", "wood")
    hip_roof(m, gcx, gcy, kz + 0.25, (gx1 - gx0) / 2 - 0.3, (gz1 - gz0) / 2 - 0.3, 0.9, 1.9, 0.5, 2.0, 0.3, 0.26, "hiwada", "wood", "wood", 3)
    col("Town13Kasuga", "Kagura_Stage", gx0, gx1, gz0, gz1, 0.0, 1.4)
    m.box(gx0 - 1.4, gx0 + 0.3, gcy - 1.0, gcy + 1.0, 0.0, 0.5, "stone")  # 参道の側の上り段
    m.box(gx0 - 0.7, gx0 + 0.3, gcy - 1.0, gcy + 1.0, 0.5, 0.95, "stone")
    col("Town13Kasuga", "Kagura_Step1", gx0 - 1.4, gx0, gcy - 1.0, gcy + 1.0, 0.0, 0.5)
    col("Town13Kasuga", "Kagura_Step2", gx0 - 0.7, gx0, gcy - 1.0, gcy + 1.0, 0.0, 0.95)
    # 上の段（石がき）と石段（5 段）
    m.slab(x0, x1, z0, z1, 0.0, th, "gravel", 8.0, side="stone")
    col("Town13Kasuga", "Terrace", x0, x1, z0, z1, 0.0, th)
    for k in range(5):
        za = z0 - 1.0 * (5 - k)
        m.box(KX - 2.6, KX + 2.6, za, z0 + 0.02, 0.0, th * (k + 1) / 5, "stone")
        col("Town13Kasuga", "Steps_%d" % (k + 1), KX - 2.6, KX + 2.6, za, z0, 0.0, th * (k + 1) / 5)
    m.slab(KX - 1.6, KX + 1.6, z0 + 0.02, 223.0, th - 0.02, th + 0.06, "stone", 5.0)  # 上の段の石だたみ
    k_lantern(m, KX - 4.2, 221.0, 1.1, th)
    k_lantern(m, KX + 4.2, 221.0, 1.1, th)
    # 拝殿（入母屋・瓦・朱の柱と白いかべ・正面に向拝）。庇のいちばん低い所 = 上の段 + 5.25
    hx0, hx1, hz0, hz1 = -65.0, -53.0, 224.0, 231.0
    hcx, hcy = (hx0 + hx1) / 2, (hz0 + hz1) / 2
    m.box(hx0, hx1, hz0, hz1, th, th + 0.45, "white", "stone", tile=6.0)
    m.box(hx0 + 0.6, hx1 - 0.6, hz0 + 0.8, hz1 - 0.6, th + 0.45, th + 3.4 + H_LIFT, "honden", "wood", tile=3.6)
    for k in range(4):
        xx = hx0 + 0.6 + (hx1 - hx0 - 1.2) * k / 3
        post(m, xx, hz0 + 0.8, th + 0.45, th + 3.5 + H_LIFT, 0.22)
    for sx in (-1, 1):  # 向拝の柱
        post(m, hcx + sx * 2.4, hz0 - 1.2, th, th + 3.2 + H_LIFT, 0.2)
    n0 = mark(m)  # はり・屋根・向拝の庇は、拝殿のまわりを歩く人の頭より上へ
    m.box(hx0 + 0.4, hx1 - 0.4, hz0 + 0.6, hz1 - 0.4, th + 3.35, th + 3.75, "verm", "wood")
    hip_roof(m, hcx, hcy + 0.1, th + 3.7, (hx1 - hx0) / 2 - 0.4, (hz1 - hz0) / 2 - 0.5, 1.3, 2.9, 3.6, 0.35, 0.45, 0.3, "kawara", "wood", "wood", 4)
    m.box(hcx - 3.7, hcx + 3.7, hcy - 0.25, hcy + 0.25, th + 6.55, th + 6.95, "kawara")  # 棟
    for sx in (-1, 1):
        m.box(hcx + sx * 3.7 - 0.3, hcx + sx * 3.7 + 0.3, hcy - 0.35, hcy + 0.35, th + 6.5, th + 7.25, "kawara")  # 鬼瓦のかわり（紋なし）
    # 向拝のそりのある庇（柱は上で作った）
    prof = [(hz0 + 0.9, th + 4.0), (hz0 - 0.4, th + 3.45), (hz0 - 1.75, th + 3.3), (hz0 - 1.75, th + 3.05), (hz0 + 0.9, th + 3.7)]
    m.extrude(prof, [hcx - 3.2, hcx + 3.2], "x", ["kawara", "kawara", "wood", "wood", "wood"], "wood")
    lift(m, n0, H_LIFT)
    m.box(hcx - 0.9, hcx + 0.9, hz0 - 0.2, hz0 + 0.6, th + 0.45, th + 1.15, "wood")  # さい銭箱（字なし）
    col("Town13Kasuga", "Haiden", hx0 + 0.6, hx1 - 0.6, hz0 + 0.8, hz1 - 0.6, th, th + 3.4 + H_LIFT)
    col("Town13Kasuga", "Haiden_Base", hx0, hx1, hz0, hz1, th, th + 0.45)
    # 本殿（春日造）と、まわりの朱の瑞垣（低いさく）
    fx0, fx1, fz0, fz1 = -64.0, -54.0, 234.5, 246.5
    for (a0, a1, b0, b1) in ((fx0, fx1, fz1 - 0.25, fz1), (fx0, fx0 + 0.25, fz0, fz1), (fx1 - 0.25, fx1, fz0, fz1),
                             (fx0, KX - 1.4, fz0, fz0 + 0.25), (KX + 1.4, fx1, fz0, fz0 + 0.25)):
        m.box(a0, a1, b0, b1, th + 0.95, th + 1.15, "verm")
        col("Town13Kasuga", "Mizugaki", a0, a1, b0, b1, th, th + 1.15)
    for (x, y) in ((KX - 1.4, fz0), (KX + 1.4, fz0)):
        m.box(x - 0.13, x + 0.13, y - 0.13, y + 0.13, th, th + 1.35, "verm")
    m.box(KX - 3.0, KX + 3.0, 237.0, 245.0, th, th + 0.6, "white", "stone", tile=2.0)  # 本殿の石の台
    kasuga_honden(m, KX, 237.6, th + 0.6, 1.0)
    col("Town13Kasuga", "Honden_Base", KX - 3.0, KX + 3.0, 237.0, 245.0, th, th + 0.6)
    col("Town13Kasuga", "Honden", KX - 2.0, KX + 2.0, 237.3, 242.4, th + 0.6, th + 3.4)  # 前の庇の下にも入れない（頭がめりこむため）
    # 若宮社（小さな春日造）
    m.box(-70.2, -66.4, 236.0, 241.6, th, th + 0.4, "white", "stone")
    kasuga_honden(m, -68.3, 236.4, th + 0.4, 0.62, small=True)
    col("Town13Kasuga", "Wakamiya", -70.2, -66.4, 236.0, 241.6, th, th + 2.4)
    # 楠（ご神木のような大木）
    for i, (x, z, s) in enumerate(((-65.6, 255.0, 1.1), (-52.4, 252.0, 1.0), (-59.0, 261.0, 0.95))):
        kusu(trees, x, z, th, s, 950 + i)
        col("Town13Kasuga", "Kusu_Trunk", x - 0.6 * s, x + 0.6 * s, z - 0.6 * s, z + 0.6 * s, th, th + 3.6 * s)


# =============================== 組み立て ===============================
ten_m = Mesh("Town13_Tenmangu_1")
ten_t = Mesh("Town13_Tenmangu_Trees_1")
kas_m = Mesh("Town13_Kasuga_1")
kas_t = Mesh("Town13_Kasuga_Trees_1")
build_tenmangu(ten_m, ten_t)
build_kasuga(kas_m, kas_t)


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
    ("Town13Tenmangu", [ten_m, ten_t], "t13d_tenmangu.fbx"),
    ("Town13Kasuga", [kas_m, kas_t], "t13k_kasuga.fbx"),
]
OLD_LANDMARK_TRIS = 1868  # 置きかえる Town13DazaifuLandmark（town13_dazaifu_kit.json）
NET_LIMIT = 4000  # このスレッドで足してよい正味の三角形
built = {}
for (model, meshes, fname) in GROUPS:
    obs = []
    for mm in meshes:
        ob = mm.done()
        facts = check_solid(ob)
        ob.data.calc_loop_triangles()
        obs.append((ob, facts, len(ob.data.loop_triangles)))
        print("TRI", ob.name, len(ob.data.loop_triangles))
    built[model] = obs
TOTAL = sum(t for obs in built.values() for (_, _, t) in obs)
NET = TOTAL - OLD_LANDMARK_TRIS
print("TOTAL", TOTAL, "NET", NET)
assert NET <= NET_LIMIT, "正味の三角形が %d をこえた: %d" % (NET_LIMIT, NET)


def bounds_of(obs):
    xs = [v.co.x for ob in obs for v in ob.data.vertices]
    ys = [v.co.y for ob in obs for v in ob.data.vertices]
    zs = [v.co.z for ob in obs for v in ob.data.vertices]
    return {"x0": round(min(xs), 2), "x1": round(max(xs), 2), "z0": round(min(ys), 2), "z1": round(max(ys), 2), "y0": round(min(zs), 2), "y1": round(max(zs), 2)}


# 区画の中に入っていること（天満宮 = LOTS.dazaifu・春日 = 予約した場所）
_lots = {"Town13Tenmangu": (-46.0, 42.0, 168.0, 272.0), "Town13Kasuga": KASUGA_LOT}
for model, obs in built.items():
    bb = bounds_of([ob for (ob, _, _) in obs])
    lx0, lx1, lz0, lz1 = _lots[model]
    print("BOUNDS", model, bb)
    assert bb["x0"] >= lx0 and bb["x1"] <= lx1 and bb["z0"] >= lz0 and bb["z1"] <= lz1, (model, bb)
for c in COLLIDERS:
    lx0, lx1, lz0, lz1 = _lots[c["model"]]
    assert c["x0"] >= lx0 and c["x1"] <= lx1 and c["z0"] >= lz0 and c["z1"] <= lz1, c

# =============================== 書き出し ===============================
plain = bpy.data.materials.new("TownDazaifuPBR")  # 画像をつながない材質（FBX に画像の場所を入れない）。Studio で dazaifu の 4 枚をはる
report = {"_comment": "TOWN-036 太宰府天満宮と春日神社（town13_tenmangu_kit.py が書く）。座標 = 新しい街の座標（studs・x と z と高さ）。"
                      "基準点 = 街の基準点（Origin_Marker）。正面 = -Y（FBX）＝街の -z（扉の側）。画像の組 = dazaifu（上げ済み・TOWN-026 と同じ）。"
                      "Town13Tenmangu は Town13DazaifuLandmark の代わり（楼門・本殿・回廊の当たりは Town13Dazaifu.luau のまま）。"
                      "colliders = 新しく足す当たりの箱（y = 高さ）",
          "texture_set": "dazaifu", "replaces": {"Town13DazaifuLandmark": OLD_LANDMARK_TRIS}, "files": [], "total_tris": TOTAL, "net_tris": NET,
          "kasuga_lot": dict(zip(("x0", "x1", "z0", "z1"), KASUGA_LOT)), "colliders": COLLIDERS}
for (model, meshes, fname) in GROUPS:
    obs = built[model]
    coll = bpy.data.collections.new(model)
    scene.collection.children.link(coll)
    for (ob, _, _) in obs:
        scene.collection.objects.unlink(ob)
        coll.objects.link(ob)
        ob.data.materials.clear()
        ob.data.materials.append(plain)
    mk = bpy.data.meshes.new("Origin_Marker_" + model)
    q = 0.1
    mk.from_pydata([(x, y, z) for z in (-q, q) for y in (-q, q) for x in (-q, q)], [],
                   [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    mk.materials.append(plain)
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
                            "bounds": bounds_of([ob for (ob, _, _) in obs]), "texture": "dazaifu",
                            "solid": {ob.name: f for (ob, f, _) in obs}})
    print(model, report["files"][-1]["tris"], "tris", report["files"][-1]["sha256"][:12])
with open(os.path.join(OUT, "t13d_kit.json"), "w", encoding="utf-8", newline="\n") as fh:
    json.dump(report, fh, ensure_ascii=False, indent=1)
print("TOTAL", TOTAL, "NET", NET, "colliders", len(COLLIDERS))

# src/server/Town13Kasuga.luau の当たりの表が、この colliders と同じこと（ちがえば止める。表を直すのは人か次のスレッド）
_lua_path = os.path.join(REPO, "src", "server", "Town13Kasuga.luau")
if os.path.exists(_lua_path):
    _lua = open(_lua_path, encoding="utf-8").read()
    for _model, _key in (("Town13Kasuga", "KASUGA"), ("Town13Tenmangu", "TENMANGU")):
        _blk = re.search(r"Town13Kasuga\.%s = \{\n(.*?)\n\}" % _key, _lua, re.S).group(1)
        _rows = [re.findall(r'"([^"]+)"|(-?[\d.]+)', ln) for ln in _blk.splitlines()]
        _got = [(r[0][0], *[float(v[1]) for v in r[1:7]]) for r in _rows]
        _want = [(c["name"], c["x0"], c["x1"], c["y0"], c["y1"], c["z0"], c["z1"]) for c in COLLIDERS if c["model"] == _model]
        assert _got == _want, "Town13Kasuga.luau の %s が kit の colliders とちがう" % _key
    print("LUAU COLLIDERS OK")

# =============================== 確かめる絵（TENMANGU_PREVIEW=1 のときだけ・書き出した後） ===============================
if os.environ.get("TENMANGU_PREVIEW") != "1":
    sys.exit(0)
sys.path.insert(0, os.path.join(REPO, "docs", "proposals", "town13_tenmangu"))
import preview_tenmangu  # noqa: E402

preview_tenmangu.shoot(scene, plain, os.path.join(REPO, "assets", "meshes", "town13"),
                       os.environ.get("TENMANGU_PREVIEW_DIR", os.path.join(REPO, "docs", "proposals", "town13_tenmangu")))
