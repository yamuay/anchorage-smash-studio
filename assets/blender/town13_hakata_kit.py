"""TOWN-021 → TOWN-028: 1/13 の新しい街の「博多の町」の見た目の部品（2 回目・実物らしく磨いた版）。
お祭りの神社・大きな鳥居・北の門・商店街のアーケード・町家 2 種・中洲の屋台 2 種・石の灯ろう。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/town13_hakata_kit.py -- <出力フォルダ> [preview]
    （クラウドでは pip の bpy 5.3.0 で: python3 -c "import bpy, runpy, sys; sys.argv = ['x', '--', '<出力>']; runpy.run_path('assets/blender/town13_hakata_kit.py', run_name='__main__')"）
出力: t13h_*.fbx・town13_hakata_kit.json（三角形・大きさ・基準点・閉じた形か）・preview の絵（preview を付けたとき）。
assets/blender/town13_yamakasa_kit.py（飾り山・舁き山）は、このファイルの Mesh などを読む（import するときは何も書き出さない）。

- 大きさは、src/shared/Town13YamakasaLayout.json の hakata（scripts/gen-town13-yamakasa.py）と同じ studs で作る（m ではない）。
  当たりは、その表の部品から Town13Hakata.luau が作る（メッシュは見た目だけ）。**見た目は当たりの外へ大きく出さない**（屋根の軒は前と同じくらいまで）
- 画像は新しく作らない。上げてある「hakata」の組（real_hakata_kit.py の運河のまち・五重の塔の画像。assets/textures/real_block/stage_j/hakata_*.png）の
  置き場所（CELLS）を使う。置き場所は real_hakata_kit.py の文字とくらべて確かめる。FBX には画像の場所を書かない（画像なしの素材で書き出す）
- 向き: どれも正面 = -Y・基準点 = 足もとのまん中（Town13Hakata.luau の MESHES と同じ）。Studio で置く向き（turn）: 0 = 正面が街の北（-z）
  神社は turn 90（正面 = 西 = 商店街の側）・大きな鳥居 turn 90・北の門 turn 0・アーケード turn 0・町家 turn 90・屋台は表の yaw（-90）・灯ろう 0
- 形は、本物の神社（入母屋の拝殿・向拝の唐破風・高欄のある本殿・明神鳥居）・アーケードの商店街・博多の町家（虫籠窓・格子・瓦の庇）・
  福岡の屋台（木の車・L のカウンター・テントの屋根・赤ちょうちん）の「よくある形」を、調べた特ちょうと大きさの比から自分で作ったもの。
  実在の神社・店の名前・紋・ロゴ・看板の字・写真は使わない（のれんと看板の字は Luau の一般の言葉）
- 子どもの目の高さで見て形がわかる大きさだけ作る（くぎ・風鈴などは作らない）。細かい所は画像（瓦・朱の格子・ガラス・石だたみ）で見せる
"""
import json
import math
import os
import sys

import bpy  # noqa: I001（pip の bpy は、bmesh より先に読む）
import bmesh
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))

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
# 1 つの置き場所の中で使う範囲（u0, v0, u1, v1）。
#   eave の絵は朱のたて板（下 4 割）とクリームの帯。band_* の絵は、下から 1〜2.5 割が無地の色（窓の帯の下）・4〜7 割が 2 階の窓の帯
SUB = {
    "red": ("eave", (0.05, 0.05, 0.95, 0.40)),
    "cream": ("eave", (0.1, 0.52, 0.9, 0.58)),
    "red_plain": ("band_red", (0.1, 0.14, 0.9, 0.24)),
    "ochre_plain": ("band_ochre", (0.1, 0.14, 0.9, 0.24)),
    "purple_plain": ("band_purple", (0.1, 0.14, 0.9, 0.24)),
    "teal_plain": ("band_teal", (0.1, 0.14, 0.9, 0.24)),
    "red_win": ("band_red", (0.0, 0.26, 1.0, 0.76)),
    "ochre_win": ("band_ochre", (0.0, 0.26, 1.0, 0.76)),
    "purple_win": ("band_purple", (0.0, 0.26, 1.0, 0.76)),
    "teal_win": ("band_teal", (0.0, 0.26, 1.0, 0.76)),
    "glass": ("shop", (0.05, 0.25, 0.95, 0.75)),
}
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

    def hexa(self, p, side, top=None, bottom=None, front=None):
        """8 点の閉じた形（p[0..3] = 下の面 -Y 左・-Y 右・+Y 右・+Y 左、p[4..7] = 上の面の同じ順）。台形の箱などに使う"""
        self.cache = {}
        top, bottom, front = top or side, bottom or side, front or side
        b0, b1, b2, b3, t0, t1, t2, t3 = p
        self.poly([b0, b1, t1, t0], front, QUAD)  # 正面 -Y
        self.poly([b2, b3, t3, t2], side, QUAD)
        self.poly([b1, b2, t2, t1], side, QUAD)
        self.poly([b3, b0, t0, t3], side, QUAD)
        self.poly([t0, t1, t2, t3], top, QUAD)
        self.poly([b3, b2, b1, b0], bottom, QUAD)

    def box(self, x0, x1, y0, y1, z0, z1, side, top=None, bottom=None, front=None):
        """閉じた箱（6 面・外向き）"""
        P = lambda x, y, z: (x, y, z)
        self.hexa([P(x0, y0, z0), P(x1, y0, z0), P(x1, y1, z0), P(x0, y1, z0), P(x0, y0, z1), P(x1, y0, z1), P(x1, y1, z1), P(x0, y1, z1)],
                  side, top, bottom, front)

    def tbox(self, cx, cy, w0, d0, w1, d1, z0, z1, side, top=None, bottom=None, front=None):
        """下 w0 × d0・上 w1 × d1 の台形の箱（まん中 cx, cy）"""
        P = lambda w, d, z: [(cx - w / 2, cy - d / 2, z), (cx + w / 2, cy - d / 2, z), (cx + w / 2, cy + d / 2, z), (cx - w / 2, cy + d / 2, z)]
        self.hexa(P(w0, d0, z0) + P(w1, d1, z1), side, top, bottom, front)

    def lathe(self, cx, cy, prof, side, top=None, seg=8, phase=0.0):
        """(半径, 高さ) の列を z のまわりに回した閉じた形。半径 0 の点は 1 点にまとめる（とがった先・底）"""
        self.cache = {}
        rings = []
        for r, z in prof:
            if r <= 1e-6:
                rings.append([(cx, cy, z)])
            else:
                rings.append([(cx + r * math.cos(phase + 2 * math.pi * k / seg), cy + r * math.sin(phase + 2 * math.pi * k / seg), z) for k in range(seg)])
        for a, b in zip(rings, rings[1:]):
            for i in range(seg):
                j = (i + 1) % seg
                uv = [(i / seg, 0), ((i + 1) / seg, 0), ((i + 1) / seg, 1), (i / seg, 1)]
                if len(a) == 1 and len(b) == 1:
                    continue
                if len(a) == 1:
                    self.poly([a[0], b[j], b[i]], side, uv[:3])
                elif len(b) == 1:
                    self.poly([a[i], a[j], b[0]], side, uv[:3])
                else:
                    self.poly([a[i], a[j], b[j], b[i]], side, uv)
        if len(rings[0]) > 1:
            self.poly(list(reversed(rings[0])), top or side)
        if len(rings[-1]) > 1:
            self.poly(rings[-1], top or side)

    def cyl(self, cx, cy, r, z0, z1, side, top=None, seg=8, r1=None):
        self.lathe(cx, cy, [(r, z0), (r if r1 is None else r1, z1)], side, top, seg)

    def blob(self, cx, cy, cz, rx, ry, rz, cell, seg=7, rings=4, flat=0.0):
        """だ円の玉（雲・波・松・頭）。flat > 0 で下を平らにする"""
        self.cache = {}
        pts = [[(cx, cy, cz - rz * (1 - flat))]]
        for i in range(1, rings):
            a = -math.pi / 2 + math.pi * i / rings
            z = cz + rz * math.sin(a)
            if flat and z < cz - rz * (1 - flat):
                z = cz - rz * (1 - flat)
            r = math.cos(a)
            pts.append([(cx + rx * r * math.cos(2 * math.pi * k / seg), cy + ry * r * math.sin(2 * math.pi * k / seg), z) for k in range(seg)])
        pts.append([(cx, cy, cz + rz)])
        for a, b in zip(pts, pts[1:]):
            for i in range(seg):
                j = (i + 1) % seg
                if len(a) == 1:
                    self.poly([a[0], b[j], b[i]], cell)
                elif len(b) == 1:
                    self.poly([a[i], a[j], b[0]], cell)
                else:
                    self.poly([a[i], a[j], b[j], b[i]], cell)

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

    def rope(self, a, b, sag, w, cell, n=4):
        """たるんだ綱（しめなわ・ちょうちんの線）。n 本の棒をつなぐ（棒ごとに閉じた形）"""
        a, b = Vector(a), Vector(b)
        pts = [a.lerp(b, k / n) - Vector((0, 0, sag * 4 * (k / n) * (1 - k / n))) for k in range(n + 1)]
        for p, q in zip(pts, pts[1:]):
            self.bar(tuple(p), tuple(q), w, w, cell)
        return pts

    def extrude_x(self, prof, x0, x1, side, cap):
        """y-z の断面（y が横・z が上）を x0〜x1 にのばした閉じた形。屋根に使う"""
        self.cache = {}
        n = len(prof)
        a = [(x0, y, z) for y, z in prof]
        b = [(x1, y, z) for y, z in prof]
        for i in range(n):
            j = (i + 1) % n
            self.poly([a[j], a[i], b[i], b[j]], side, QUAD)
        self._caps(a, b, cap)

    def _caps(self, a, b, cap):
        """両はしのふた。断面が「上の線 + 同じ点の数の下の線をもどる」形（屋根の板・アーチ）なら、向かい合う点を 4 角でつなぐ
        （へこんだ多角形を 1 枚にすると、三角に分けるときに形の外へはみ出すため）。それ以外（3 角など・ふくらんだ形）は 1 枚"""
        n = len(a)
        if n >= 6 and n % 2 == 0:
            for ring in (a, b):
                for i in range(n // 2 - 1):
                    self.poly([ring[i], ring[i + 1], ring[n - 2 - i], ring[n - 1 - i]], cap)
        else:
            self.poly(list(reversed(a)), cap)
            self.poly(b, cap)

    def extrude_y(self, prof, y0, y1, side, cap):
        """x-z の断面を y0〜y1 にのばした閉じた形（唐破風など、正面から見た形）"""
        self.cache = {}
        n = len(prof)
        a = [(x, y0, z) for x, z in prof]
        b = [(x, y1, z) for x, z in prof]
        for i in range(n):
            j = (i + 1) % n
            self.poly([a[i], a[j], b[j], b[i]], side, QUAD)
        self._caps(a, b, cap)

    def hip_roof(self, cx, cy, a, b, r, h0, h1, thick, top, under, edge, nx=(3, 2), ny=3, lift=0.0, curve=1.5):
        """そりのある寄棟の屋根（入母屋の下の部分にも使う）。a = 棟の向き（x）の半分・b = 横（y）の半分・r = 棟の長さの半分。
        上の面は高さの場: t = 軒からの近さ（0 = 軒・1 = 棟）、z = h0 + (h1 - h0) * t ** curve（軒の近くがゆるく、棟の近くが急 = そり）。
        lift = 四すみの軒の反り上がり。下の面は thick だけ下げた同じ場。まわりを閉じた 1 つの形"""
        self.cache = {}
        xs = ([-a + (a - r) * k / nx[0] for k in range(nx[0])] + [-r + 2 * r * k / nx[1] for k in range(nx[1])] +
              [r + (a - r) * k / nx[0] for k in range(nx[0] + 1)])
        ys = [-b + b * k / ny for k in range(ny)] + [b * k / ny for k in range(ny + 1)]

        def z_at(x, y):
            t = min((b - abs(y)) / b, (a - abs(x)) / max(a - r, 1e-6) if abs(x) > r else 1.0, 1.0)
            corner = max(0.0, (abs(x) / a + abs(y) / b) - 1.4) / 0.6
            return h0 + (h1 - h0) * max(t, 0.0) ** curve + lift * corner * corner

        T = [[(cx + x, cy + y, z_at(x, y)) for x in xs] for y in ys]
        B = [[(cx + x, cy + y, z_at(x, y) - thick) for x in xs] for y in ys]
        for j in range(len(ys) - 1):
            for i in range(len(xs) - 1):
                self.poly([T[j][i], T[j][i + 1], T[j + 1][i + 1], T[j + 1][i]], top)
                self.poly([B[j][i], B[j + 1][i], B[j + 1][i + 1], B[j][i + 1]], under)
        ring = [(0, i) for i in range(len(xs))] + [(j, len(xs) - 1) for j in range(1, len(ys))] + \
               [(len(ys) - 1, i) for i in range(len(xs) - 2, -1, -1)] + [(j, 0) for j in range(len(ys) - 2, 0, -1)]
        for k in range(len(ring)):
            (j0, i0), (j1, i1) = ring[k], ring[(k + 1) % len(ring)]
            self.poly([B[j0][i0], B[j1][i1], T[j1][i1], T[j0][i0]], edge)

    def done(self):
        bmesh.ops.triangulate(self.bm, faces=[f for f in self.bm.faces if len(f.verts) > 4])  # 5 角以上は三角に（タンジェントを書き出すため）
        bmesh.ops.recalc_face_normals(self.bm, faces=list(self.bm.faces))  # 閉じた形ごとに、面を外向きにそろえる
        self.bm.normal_update()
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def gable_prof(half, h0, h1, thick, n=4, sori=0.2):
    """y-z の切妻の断面（そりつき）。+y の軒 → 棟 → -y の軒 → 下の面を戻る（閉じた輪）"""
    upper = [(half - half * k / n, h0 + (h1 - h0) * k / n - sori * math.sin(math.pi * k / n)) for k in range(n + 1)]
    upper += [(-half * k / n, h0 + (h1 - h0) * (1 - k / n) - sori * math.sin(math.pi * (1 - k / n))) for k in range(1, n + 1)]
    lower = [(y, z - thick) for y, z in upper]
    loop = list(reversed(lower)) + upper
    area = sum(loop[i][0] * loop[(i + 1) % len(loop)][1] - loop[(i + 1) % len(loop)][0] * loop[i][1] for i in range(len(loop)))
    return loop if area > 0 else list(reversed(loop))


def check_solid(ob):
    """つながった形ごとに、閉じていること・面の向きがそろっていることを確かめる"""
    b = bmesh.new()
    b.from_mesh(ob.data)
    opened = sum(1 for e in b.edges if len(e.link_faces) != 2)
    mixed = sum(1 for e in b.edges if len(e.link_faces) == 2 and not e.is_contiguous)
    b.free()
    return {"open_edges": opened, "mixed_edges": mixed}


def shide(m, x, y, z, s=1.0):
    """紙垂（しで）: しめなわから下がる白い紙。ジグザグを 2 枚の板で"""
    m.box(x - 0.07 * s, x + 0.07 * s, y - 0.02, y + 0.02, z - 0.28 * s, z, "white")
    m.box(x - 0.02 * s, x + 0.12 * s, y - 0.02, y + 0.02, z - 0.55 * s, z - 0.28 * s, "white")


# ======================= 神社（拝殿と本殿）t13h_shrine =======================
# 街の表: 拝殿 w 5 × d 8 × h 3.0（中心 x -113.5）・本殿 w 7 × d 10 × h 4.2（中心 x -121.5）・基準点 x -117.5。
# 正面 -Y = 西。Blender の y = -(街の x - (-117.5))・Blender の x = 街の z - 26
def make_shrine():
    m = Mesh("t13h_shrine")
    hy0, hy1, hx = -6.5, -1.5, 4.0
    hc = (hy0 + hy1) / 2
    # 拝殿: 石の基だん・木の床・朱の柱の並び・白いかべ（朱のわく = tera）
    m.box(-hx - 0.6, hx + 0.6, hy0 - 0.6, hy1 + 0.6, 0.0, 0.5, "paving")
    m.box(-hx - 0.3, hx + 0.3, hy0 - 0.3, hy1 + 0.3, 0.5, 0.7, "red_plain", "ochre_plain")  # 縁（えん）
    m.box(-hx + 0.2, hx - 0.2, hy0 + 0.6, hy1 - 0.2, 0.7, 3.6, "tera", "white", "paving")
    m.box(-hx + 0.6, hx - 0.6, hy0 + 0.55, hy0 + 0.62, 0.8, 2.9, "steel")  # 正面の格子戸（こい色）
    for x in (-hx + 0.2, -1.4, 1.4, hx - 0.2):  # 正面の朱の柱 4 本
        m.cyl(x, hy0 + 0.3, 0.2, 0.7, 3.6, "red", "red", 6)
    for x in (-hx + 0.2, hx - 0.2):  # 横の柱（まん中）
        m.cyl(x, hc, 0.18, 0.7, 3.6, "red", "red", 6)
    m.box(-hx, hx, hy0 + 0.1, hy1, 3.3, 3.6, "red_plain")  # 柱の上の梁（はり）
    # 入母屋の屋根: そりのある寄棟 + 上の切妻（妻の三角の板）
    m.hip_roof(0, hc, hx + 1.3, 2.5 + 1.2, 1.6, 3.4, 5.1, 0.3, "tile", "eave", "steel", nx=(2, 1), lift=0.35)
    for x in (-1.6, 1.6):  # 妻の板（白と朱のふち）
        s = 1 if x > 0 else -1
        m.hexa([(x, hc - 1.05, 4.65), (x + s * 0.06, hc - 1.05, 4.65), (x + s * 0.06, hc + 1.05, 4.65), (x, hc + 1.05, 4.65),
                (x, hc - 0.05, 5.55), (x + s * 0.06, hc - 0.05, 5.55), (x + s * 0.06, hc + 0.05, 5.55), (x, hc + 0.05, 5.55)], "white")
        for d in (-1, 1):  # 破風板（はふいた・朱）
            m.bar((x + s * 0.1, hc + d * 1.25, 4.5), (x + s * 0.1, hc, 5.62), 0.12, 0.2, "red_plain")
    m.box(-1.9, 1.9, hc - 0.18, hc + 0.18, 5.05, 5.45, "steel")  # 棟
    for x in (-2.0, 2.0):  # 鬼瓦
        m.box(x - 0.18, x + 0.18, hc - 0.28, hc + 0.28, 5.0, 5.65, "steel")
    # 向拝（こうはい）: 正面の階段の上に出る、唐破風（からはふ）の小さな屋根と 2 本の朱の柱
    ky0, ky1 = hy0 - 1.5, hy0 + 0.4
    for x in (-1.5, 1.5):
        m.cyl(x, ky0 + 0.2, 0.16, 0.0, 3.25, "red", "red", 6)
        m.box(x - 0.24, x + 0.24, ky0 - 0.04, ky0 + 0.44, 0.0, 0.25, "paving")
    prof = []
    for k in range(9):  # 唐破風の正面の形（まん中が丸く上がり、両はしが反り上がる）
        u = -1 + 2 * k / 8
        prof.append((2.1 * u, 3.45 + 0.55 * math.cos(u * math.pi / 2) ** 2 + 0.12 * u ** 6))
    prof = prof + [(x, z - 0.25) for x, z in reversed(prof)]
    m.extrude_y(prof, ky0 - 0.1, ky1, "tile", "red_plain")
    m.box(-1.7, 1.7, ky0 + 0.1, ky0 + 0.3, 3.0, 3.25, "red_plain")  # 向拝の梁
    m.box(-0.18, 0.18, ky0 - 0.12, ky0 - 0.04, 3.55, 3.85, "gold")  # 唐破風の金の飾り（兎の毛通しふう・無地）
    # 鈴と鈴の緒・さいせん箱・石段・しめなわと紙垂
    m.blob(0, ky0 + 0.5, 2.85, 0.22, 0.22, 0.22, "gold", 6, 3)
    m.bar((0, ky0 + 0.5, 2.65), (0, ky0 + 0.5, 1.0), 0.09, 0.09, "red_plain")
    m.box(-1.0, 1.0, hy0 - 0.95, hy0 - 0.35, 0.5, 1.25, "ochre_plain", "steel")
    for k in range(3):
        m.box(-1.7, 1.7, hy0 - 0.6 - 0.41 * (k + 1), hy0 - 0.6 - 0.41 * k + 0.02, 0.0, 0.5 * (3 - k) / 3 + 0.02, "paving")
    pts = m.rope((-hx + 0.3, hy0 + 0.05, 3.1), (hx - 0.3, hy0 + 0.05, 3.1), 0.35, 0.26, "cream", 4)
    for p in pts[1:-1]:
        shide(m, p.x, p.y - 0.15, p.z - 0.1, 0.9)
    # 渡り廊下
    m.box(-1.3, 1.3, hy1, 0.6, 0.5, 2.9, "white", "steel", "paving")
    m.extrude_x([(y + (hy1 + 0.6) / 2, z) for y, z in gable_prof(1.6, 2.8, 3.5, 0.18, 2, 0.05)], -1.5, 1.5, "tile", "steel")
    # 本殿: 高い石の基だん・高欄のある縁・朱の柱・入母屋の大きな屋根
    by0, by1, bx = 0.5, 7.5, 5.0
    bc = (by0 + by1) / 2
    m.box(-bx - 0.6, bx + 0.6, by0 - 0.1, by1 + 0.6, 0.0, 0.7, "paving")
    m.box(-bx - 0.4, bx + 0.4, by0 - 0.3 + 0.2, by1 + 0.4, 0.7, 1.0, "red_plain", "ochre_plain")
    for y in (by0 + 0.0, by1 + 0.3):  # 高欄（こうらん・朱）
        m.bar((-bx - 0.35, y, 1.55), (bx + 0.35, y, 1.55), 0.1, 0.1, "red_plain")
    for x in (-bx - 0.3, bx + 0.3):
        m.bar((x, by0, 1.55), (x, by1 + 0.3, 1.55), 0.1, 0.1, "red_plain")
    for x, y in ((-bx - 0.3, by0), (bx + 0.3, by0), (-bx - 0.3, by1 + 0.3), (bx + 0.3, by1 + 0.3)):
        m.box(x - 0.08, x + 0.08, y - 0.08, y + 0.08, 1.0, 1.7, "red_plain")
    m.box(-bx + 0.3, bx - 0.3, by0 + 0.5, by1 - 0.3, 1.0, 4.8, "tera", "white", "paving")
    for x in (-bx + 0.3, -1.7, 1.7, bx - 0.3):
        m.cyl(x, by0 + 0.5, 0.22, 1.0, 4.8, "red", "red", 6)
    m.box(-bx + 0.1, bx - 0.1, by0 + 0.3, by1 - 0.1, 4.45, 4.8, "red_plain")
    m.hip_roof(0, bc, bx + 1.4, 3.5 + 1.3, 2.2, 4.6, 7.0, 0.35, "tile", "eave", "steel", nx=(2, 1), lift=0.45)
    for x in (-2.2, 2.2):
        s = 1 if x > 0 else -1
        m.hexa([(x, bc - 1.45, 6.4), (x + s * 0.06, bc - 1.45, 6.4), (x + s * 0.06, bc + 1.45, 6.4), (x, bc + 1.45, 6.4),
                (x, bc - 0.05, 7.6), (x + s * 0.06, bc - 0.05, 7.6), (x + s * 0.06, bc + 0.05, 7.6), (x, bc + 0.05, 7.6)], "white")
        for d in (-1, 1):
            m.bar((x + s * 0.1, bc + d * 1.7, 6.2), (x + s * 0.1, bc, 7.68), 0.14, 0.24, "red_plain")
    m.box(-2.6, 2.6, bc - 0.22, bc + 0.22, 6.95, 7.45, "steel")
    for x in (-2.7, 2.7):
        m.box(x - 0.22, x + 0.22, bc - 0.34, bc + 0.34, 6.9, 7.75, "steel")
    for x in (-1.2, 0.0, 1.2):  # 棟の上の金の飾り（無地）
        m.box(x - 0.12, x + 0.12, bc - 0.12, bc + 0.12, 7.45, 7.6, "gold")
    m.box(-0.9, 0.9, by0 - 0.15, by0 + 0.5, 1.0, 3.6, "steel", None, None, "gold")  # 本殿の正面のとびら（金のふち）
    return m.done()


# ======================= 大きな鳥居 t13h_torii_big・北の門 t13h_torii_gate =======================
def make_torii(name, w, h):
    """明神鳥居（両部ではない）: 少しすぼまった朱の柱 2 本・黒い亀腹の台・台輪・反りのある笠木（黒）と島木（朱）・
    柱をつらぬく貫と楔・額束（字なし）・しめなわと紙垂。くぐる向き = Y。基準点 = 足もとのまん中"""
    m = Mesh(name)
    t = max(0.5, h * 0.09)
    r = t * 1.1 / 2
    for x in (-w / 2, w / 2):
        m.lathe(x, 0, [(r * 1.55, 0.0), (r * 1.4, 0.3), (r * 1.06, 0.48)], "paving", None, 8)  # 亀腹（石の台）
        m.cyl(x, 0, r * 1.08, 0.4, h - t * 0.35, "red", "red", 8, r1=r * 0.94)  # 柱（上が少し細い）
        m.cyl(x, 0, r * 1.18, 0.42, 0.95, "steel", "steel", 8)  # 根巻き（黒）
        m.cyl(x, 0, r * 1.2, h - t * 0.35, h, "red_plain", "red_plain", 8)  # 台輪
    ext = w / 2 * 1.38
    n = 6
    lift = lambda x: 0.22 * (abs(x) / ext) ** 2.4 * h / 7
    for k in range(n):  # 笠木（かさぎ・黒）と島木（しまぎ・朱）。両はしが反り上がる
        x0, x1 = -ext + 2 * ext * k / n, -ext + 2 * ext * (k + 1) / n
        m.bar((x0, 0, h + t * 0.8 + lift(x0)), (x1, 0, h + t * 0.8 + lift(x1)), t * 1.35, t * 0.48, "steel")
        m.bar((x0 * 0.95, 0, h + t * 0.3 + lift(x0) * 0.8), (x1 * 0.95, 0, h + t * 0.3 + lift(x1) * 0.8), t * 1.1, t * 0.52, "red_plain")
    for x in (-ext, ext):  # 笠木の木口（はしを少し斜めに切った黒い板）
        m.bar((x, 0, h + t * 0.8 + lift(x)), (x * 1.025, 0, h + t * 1.05 + lift(x) * 1.15), t * 1.35, t * 0.3, "steel")
    ny = h * 0.72
    m.bar((-w / 2 * 1.2, 0, ny), (w / 2 * 1.2, 0, ny), t * 0.62, t * 0.7, "red_plain")  # 貫（ぬき）: 柱の外へ出る
    for x in (-w / 2, w / 2):  # 楔（くさび・黒）
        m.box(x - r * 1.2, x + r * 1.2, -t * 0.34, t * 0.34, ny - t * 0.42, ny - t * 0.32, "steel")
    m.box(-t * 0.3, t * 0.3, -t * 0.24, t * 0.24, ny + t * 0.35, h, "red_plain")  # 額束（字は入れない）
    m.box(-t * 0.55, t * 0.55, -t * 0.27, t * 0.27, ny + t * 0.75, h - t * 0.12, "steel", None, None, "gold")  # 額（金のふち・字なし）
    pts = m.rope((-w / 2 + r, -0.05, h * 0.6 + 0.1), (w / 2 - r, -0.05, h * 0.6 + 0.1), 0.3 + w * 0.02, 0.28, "cream", 4)
    for p in (pts[1], pts[3]):
        shide(m, p.x, p.y - 0.14, p.z - 0.08, 0.8)
    return m.done()


# ======================= 石の灯ろう t13h_toro（春日灯ろうふう） =======================
def make_toro():
    """当たり = 柱の箱 0.5 × 1.6・上 1.1 × 0.8（TownKit.lantern）。見た目は基礎・竿・中台・火袋・笠・宝珠"""
    m = Mesh("t13h_toro")
    m.tbox(0, 0, 1.0, 1.0, 0.8, 0.8, 0.0, 0.22, "paving")  # 基礎
    m.lathe(0, 0, [(0.2, 0.22), (0.17, 1.15), (0.2, 1.25)], "paving", None, 8)  # 竿
    m.tbox(0, 0, 0.5, 0.5, 0.8, 0.8, 1.2, 1.5, "paving")  # 中台
    m.box(-0.33, 0.33, -0.33, 0.33, 1.5, 2.05, "paving")  # 火袋（まわり）
    m.box(-0.18, 0.18, -0.35, 0.35, 1.64, 1.9, "steel")  # 火口（四方の窓・中は暗い）
    m.box(-0.35, 0.35, -0.18, 0.18, 1.64, 1.9, "steel")
    m.tbox(0, 0, 1.1, 1.1, 0.24, 0.24, 2.05, 2.42, "paving", None, "paving")  # 笠
    m.blob(0, 0, 2.52, 0.13, 0.13, 0.16, "paving", 6, 3)  # 宝珠
    return m.done()


# ======================= 商店街のアーケード t13h_arcade =======================
# 街の表: 通り x -84〜-58.4・z 23〜29・屋根 y 6.0、柱 x -84 -77.6 -71.2 -64.8 -58.4、店（北 z 18.5〜22.6・南 z 29.4〜33.5・高さ 4.6）。
# 基準点 x -71.2・z 26。Blender の x = 街の x + 71.2・y = 街の z - 26（北の店が -y）
SHOP_X = [(-84.0, -77.8), (-77.6, -71.4), (-71.2, -65.0), (-64.8, -59.6)]
POSTS = [-84.0, -77.6, -71.2, -64.8, -58.4]


def make_arcade():
    m = Mesh("t13h_arcade")
    X = lambda x: x + 71.2
    x0, x1 = X(-86.0), X(-56.4)
    # 屋根: 丸いアーチのすけた板（metal = 明るいなみ板）。まん中に、明かりとりの高い帯（ガラス）
    arch = [(3.4 * math.cos(math.pi * k / 6), 6.0 + 1.15 * math.sin(math.pi * k / 6)) for k in range(7)]
    loop = arch + [(y * 0.96, z - 0.12) for y, z in reversed(arch)]
    area = sum(loop[i][0] * loop[(i + 1) % len(loop)][1] - loop[(i + 1) % len(loop)][0] * loop[i][1] for i in range(len(loop)))
    m.extrude_x(loop if area > 0 else list(reversed(loop)), x0, x1, "metal", "steel")
    sky = [(-0.9, 7.12), (0.9, 7.12), (0.75, 7.45), (-0.75, 7.45)]
    m.extrude_x(sky, x0 + 0.4, x1 - 0.4, "glass", "steel")
    # 柱（台つき）と、柱の上のアーチの骨（6 本の棒の弓）・柱をつなぐ横の梁
    for px in POSTS:
        for y in (-3.2, 3.2):
            m.cyl(X(px), y, 0.18, 0.0, 6.0, "steel", "steel", 6, r1=0.15)
        for k in range(3):
            a0, a1 = math.pi * k / 3, math.pi * (k + 1) / 3
            m.bar((X(px), 3.32 * math.cos(a0), 5.9 + 1.12 * math.sin(a0)), (X(px), 3.32 * math.cos(a1), 5.9 + 1.12 * math.sin(a1)), 0.16, 0.2, "steel")
    for y in (-3.2, 3.2):
        m.bar((X(-84.0), y, 5.75), (X(-58.4), y, 5.75), 0.2, 0.3, "steel")
    # 入口の門（両はし）: 太い梁と看板のわく（字の看板は Luau の看板。ここは形だけ）・門の上の小さな屋根
    for gx in (X(-58.6), X(-83.8)):
        m.box(gx - 0.32, gx + 0.32, -3.45, 3.45, 4.75, 6.05, "red_plain", "steel")
        m.box(gx - 0.42, gx + 0.42, -3.6, 3.6, 6.05, 6.25, "steel")
    # 通りに下がる赤ちょうちん（柱のあいだ・両側に 1 列ずつ）
    for k in range(len(POSTS) - 1):
        cx = X((POSTS[k] + POSTS[k + 1]) / 2)
        for y in (-2.1, 2.1):
            m.bar((cx, y, 5.75), (cx, y, 5.25), 0.04, 0.04, "steel")
            m.lathe(cx, y, [(0.0, 4.55), (0.25, 4.72), (0.25, 5.08), (0.0, 5.25)], "red_plain", None, 6)
    # 店（北と南の 8 けん）: 当たりの箱（高さ 4.6）の中に収める。1 階 = ガラスの店先とシャッターのかまち、2 階 = 窓の帯（band の絵）、
    # 屋上のふち・ひさし（テントの色）・袖の看板のわく（字なし）。店ごとに 2 階の色を変える
    looks = [("red_win", "red_plain"), ("ochre_win", "ochre_plain"), ("teal_win", "teal_plain"), ("purple_win", "purple_plain")]
    n = 0
    for zy0, zy1, face in ((18.5 - 26, 22.6 - 26, -1), (29.4 - 26, 33.5 - 26, 1)):
        for sx0, sx1 in SHOP_X:
            win, plain = looks[(n + (1 if face > 0 else 0)) % 4]
            n += 1
            a, b = X(sx0), X(sx1)
            front = zy1 if face == -1 else zy0  # 通りの側の面
            inner = zy0 if face == -1 else zy1
            m.box(a, b, min(front, inner), max(front, inner), 0.0, 4.6, "white", "steel", "paving")
            sgn = -face  # 通りへ出る向き（北の店は +y・南の店は -y）
            f0 = front
            # 2 階の窓の帯（正面の板）
            m.box(a + 0.15, b - 0.15, min(f0, f0 + sgn * 0.06), max(f0, f0 + sgn * 0.06), 3.15, 4.3, win)
            m.box(a + 0.3, b - 0.3, min(inner, inner - sgn * 0.06), max(inner, inner - sgn * 0.06), 2.4, 4.0, win)  # うらの窓（外の道から見える）
            # 1 階: 店先のガラスと、両はしの柱
            m.box(a + 0.4, b - 0.4, min(f0, f0 + sgn * 0.05), max(f0, f0 + sgn * 0.05), 0.15, 2.6, "shop")
            m.box(a + 0.1, b - 0.1, min(f0, f0 + sgn * 0.14), max(f0, f0 + sgn * 0.14), 2.6, 3.1, "steel")  # シャッターのかまち
            # ひさし（テントの色の、少し下がった板）
            p = [(a + 0.25, f0, 3.05), (b - 0.25, f0, 3.05), (b - 0.25, f0 + sgn * 0.95, 2.72), (a + 0.25, f0 + sgn * 0.95, 2.72)]
            m.hexa(p + [(x, y, z + 0.1) for x, y, z in p], plain)  # 面の向きは done() でそろえる
            # 袖の看板のわく（通りに直角・字なし）
            sx = b - 0.35
            m.box(sx - 0.06, sx + 0.06, min(f0, f0 + sgn * 0.75), max(f0, f0 + sgn * 0.75), 3.3, 4.2, plain, "white")
    return m.done()


# ======================= 町家 t13h_machiya_a（2 階 3.8）・t13h_machiya_b（2 階 4.6） =======================
def make_machiya(name, h, kind):
    """8 × 8 の博多の町家。正面 -Y（街では西を向ける turn 90）。しっくいの白いかべ・こい瓦の切妻（棟は x）と棟・鬼瓦、
    1 階の瓦の庇（ひさし）・格子（こうし）・のれんの入口、2 階の虫籠窓（むしこまど）、夜の窓（Night_）は別の部品"""
    m = Mesh(name)
    m.box(-3.9, 3.9, -3.9, 3.9, 0.0, h, "white", "white", "paving")
    m.box(-3.95, 3.95, -3.95, -3.9, 0.0, 0.35, "paving")  # 正面の基礎の石（板）
    m.extrude_x([(-3.9, h - 0.01), (3.9, h - 0.01), (0.0, h + 1.62)], -3.9, 3.9, "white", "white")  # 妻のかべ（三角）
    roof = gable_prof(4.45, h, h + 1.8, 0.22, 3, 0.16)
    m.extrude_x(roof, -4.35, 4.35, "tile", "steel")
    m.box(-4.4, 4.4, -0.17, 0.17, h + 1.7, h + 2.0, "steel")  # 棟
    # 1 階の庇（瓦・そり）と、それをささえる腕木
    p = [(-4.2, -3.95, 2.75), (4.2, -3.95, 2.75), (4.2, -4.8, 2.3), (-4.2, -4.8, 2.3)]
    m.hexa([p[3], p[2], (4.2, -3.95, 2.75), (-4.2, -3.95, 2.75), (-4.2, -4.8, 2.48), (4.2, -4.8, 2.48), (4.2, -3.95, 2.93), (-4.2, -3.95, 2.93)],
           "tile", "tile", "eave", "steel")
    # 1 階の格子（たての細い桟を 3 つの面に）と入口ののれん
    for x0, x1 in ((-3.6, -1.5), (1.5, 3.6)):
        m.box(x0, x1, -4.02, -3.92, 0.95, 2.25, "steel")
        for k in range(1, 3):
            xx = x0 + (x1 - x0) * k / 3
            m.box(xx - 0.05, xx + 0.05, -4.1, -4.0, 0.95, 2.25, "ochre_plain")
    m.box(-1.2, 1.2, -3.98, -3.9, 0.35, 2.25, "steel")  # 入口の戸
    noren = "teal_plain" if kind == "a" else "purple_plain"
    m.box(-1.25, 1.25, -4.1, -4.03, 1.55, 2.25, noren)  # のれん（字なし・色だけ）
    # 2 階の虫籠窓（しっくいのかべに、たての桟）
    w0 = h - 1.3
    for cx in (-2.2, 2.2):
        m.box(cx - 0.9, cx + 0.9, -3.97, -3.9, w0, w0 + 0.7, "steel")
        for k in range(1, 3):
            xx = cx - 0.9 + 1.8 * k / 3
            m.box(xx - 0.05, xx + 0.05, -4.02, -3.95, w0, w0 + 0.7, "white")
    ob = m.done()
    # 夜の窓（2 階の正面の中のあかり）は、別の部品 Night_<name>（夕方と夜に光る。昼は見せない）
    w = Mesh("Night_" + name)
    # 虫籠窓の裏の板（y -3.97〜-3.9・不透明）のすぐ前、桟（y -4.02〜-3.95）の前の面よりは後ろ。裏の板のうしろに置くと光がかくれる（Codex PR #196 P2）
    w.box(-3.0, -1.4, -3.99, -3.975, w0 + 0.05, w0 + 0.65, "white")
    w.box(1.4, 3.0, -3.99, -3.975, w0 + 0.05, w0 + 0.65, "white")
    return [ob, w.done()]


# ======================= 中洲の屋台 t13h_yatai_a（赤いテント）・t13h_yatai_b（青いテント） =======================
def make_yatai(name, kind):
    """福岡の川ぞいの屋台の「よくある形」: 木の車（車輪）・L の形の木のカウンター・ガラスのネタケース・なべ・いす・
    鉄の柱とテントの屋根（前に、のれんのかかる下がり）・横のビニールの幕（すけた明るい板）・赤ちょうちん。
    前（-Y）= 客の側。当たり = 台の箱 4.2 × 1.8 × 1.4（Town13Hakata.luau の BUILD.yatai）。屋根の下は 4.1 より上（頭にかからない）。
    のれんの字は Luau の看板（前へ 1.32・高さ 4.15〜4.95）。夜の灯り Night_<name> = ちょうちんと台のおくの明かり（1 つの部品）"""
    m = Mesh(name)
    tent = "red_plain" if kind == "a" else "teal_plain"
    wood, dark = "ochre_plain", "steel"
    # 車の台と車輪（横）
    m.box(-2.0, 2.0, -0.35, 0.9, 0.25, 1.15, wood, dark)
    for x in (-1.3, 1.3):  # 車輪（横向きの円柱 = 棒をまわした形の代わりに、8 角の板）
        for yy in (-0.42, 0.97):
            pts = [(x + 0.42 * math.cos(2 * math.pi * k / 6), yy, 0.42 + 0.42 * math.sin(2 * math.pi * k / 6)) for k in range(6)]
            m.cache = {}
            back = [(px, yy + (0.08 if yy > 0 else -0.08), pz) for px, _, pz in pts]
            for k in range(6):
                j = (k + 1) % 6
                m.poly([pts[k], pts[j], back[j], back[k]], dark)
            m.poly(pts, dark)
            m.poly(list(reversed(back)), dark)
    # カウンター（前と両横の L・こい色のふち）
    m.box(-2.1, 2.1, -0.9, -0.45, 1.25, 1.4, wood, wood)
    for x0, x1 in ((-2.1, -1.75), (1.75, 2.1)):
        m.box(x0, x1, -0.9, 0.9, 1.25, 1.4, wood)
    m.box(-2.0, 2.0, -0.88, -0.8, 0.3, 1.25, "red_plain" if kind == "b" else "steel")  # カウンターの下の前板
    # ネタケース（ガラス）・なべ・おくの棚
    m.box(-1.5, 0.3, -0.75, -0.45, 1.4, 1.72, "glass", "metal")
    m.cyl(1.1, 0.0, 0.3, 1.15, 1.62, "metal", "steel", 6)  # なべ
    m.box(-1.9, 1.9, 0.55, 0.9, 1.4, 2.0, dark, wood)
    # 鉄の柱 4 本とテントの屋根（前が少し低い片流れ・ふちが下がる）
    for x in (-1.95, 1.95):
        for y in (-0.8, 0.85):
            m.box(x - 0.06, x + 0.06, y - 0.06, y + 0.06, 1.4, 4.75 if y > 0 else 4.3, "metal")
    p = [(-2.3, -1.3, 4.3), (2.3, -1.3, 4.3), (2.3, 1.15, 4.85), (-2.3, 1.15, 4.85)]
    m.hexa(p + [(x, y, z + 0.12) for x, y, z in p], tent, tent, tent, tent)
    m.box(-2.3, 2.3, -1.3, -1.22, 4.0, 4.32, tent)  # 前の下がり（のれんの看板のうしろ）
    for x in (-2.3, 2.22):  # 横の下がり
        m.hexa([(x, -1.3, 4.0), (x + 0.08, -1.3, 4.0), (x + 0.08, 1.15, 4.55), (x, 1.15, 4.55),
                (x, -1.3, 4.32), (x + 0.08, -1.3, 4.32), (x + 0.08, 1.15, 4.87), (x, 1.15, 4.87)], tent)
    # 横のビニールの幕は、上に巻き上げた形（客が見える）。うしろ（川の側）は幕を下ろす
    for x in (-2.12, 2.12):
        m.bar((x, -1.1, 4.02), (x, 1.0, 4.5), 0.16, 0.16, "metal")
    m.box(-1.95, 1.95, 0.9, 0.96, 2.0, 4.6, "metal")
    # 客のいす（長いすの代わりに丸いす 3 つ）
    for x in (-1.2, 0.0, 1.2):
        m.cyl(x, -1.45, 0.24, 0.0, 0.7, "steel", "red_plain", 6)
    # 赤ちょうちん（前の右の角・上のふた）
    m.box(2.12, 2.28, -1.31, -1.19, 3.6, 4.0, dark)
    m.lathe(2.2, -1.25, [(0.0, 2.92), (0.3, 3.08), (0.32, 3.45), (0.0, 3.64)], "red_plain", None, 6)
    ob = m.done()
    g = Mesh("Night_" + name)
    g.lathe(2.2, -1.25, [(0.0, 2.9), (0.32, 3.07), (0.34, 3.46), (0.0, 3.66)], "white", None, 6)
    g.box(-1.85, 1.85, 0.5, 0.54, 2.05, 2.9, "white")  # 台のおくのあかり
    return [ob, g.done()]


GROUPS = {"t13h_shrine": ["t13h_shrine"], "t13h_torii_big": ["t13h_torii_big"], "t13h_torii_gate": ["t13h_torii_gate"], "t13h_arcade": ["t13h_arcade"],
          "t13h_machiya_a": ["t13h_machiya_a", "Night_t13h_machiya_a"], "t13h_machiya_b": ["t13h_machiya_b", "Night_t13h_machiya_b"],
          "t13h_yatai_a": ["t13h_yatai_a", "Night_t13h_yatai_a"], "t13h_yatai_b": ["t13h_yatai_b", "Night_t13h_yatai_b"], "t13h_toro": ["t13h_toro"]}


def report_parts(parts, setname="hakata"):
    plain = bpy.data.materials.new("pbr_" + setname)  # 上げてある画像は Studio ではる（FBX に画像の場所を書かない）
    report = {}
    for ob in parts:
        me = ob.data
        facts = check_solid(ob)
        me.materials.append(plain)
        me.calc_loop_triangles()
        lo = [round(min(v.co[k] for v in me.vertices), 3) for k in range(3)]
        hi = [round(max(v.co[k] for v in me.vertices), 3) for k in range(3)]
        uvs = [tuple(q.uv) for q in me.uv_layers["UVMap"].data]
        report[ob.name] = {"set": setname, "triangles": len(me.loop_triangles), "min_studs": lo, "max_studs": hi,
                           "bounds_studs": [round(hi[k] - lo[k], 3) for k in range(3)], "pivot": "足もとのまん中（0, 0, 0）", "front": "-Y",
                           "uv_in_0_1": all(0 <= a <= 1 and 0 <= b <= 1 for a, b in uvs), **facts}
        print("TRI", ob.name, report[ob.name]["triangles"], report[ob.name]["bounds_studs"], facts)
    return report


def export_groups(out, groups):
    scene = bpy.context.scene
    for fbx, names in groups.items():
        for o in scene.objects:
            o.select_set(o.name in names)
        bpy.context.view_layer.objects.active = scene.objects[names[0]]
        bpy.ops.export_scene.fbx(filepath=os.path.join(out, fbx + ".fbx"), use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                                 global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                                 use_tspace=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")


def show_material(name="show_hakata", setname="hakata"):
    """確かめる絵だけの素材（上げてある画像のリポジトリの控えをはる）"""
    tex = os.path.join(HERE, "..", "textures", "real_block", "stage_j")
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    for kind, sock in (("color", "Base Color"), ("roughness", "Roughness"), ("metalness", "Metallic")):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(os.path.abspath(os.path.join(tex, "%s_%s.png" % (setname, kind))))
        if kind != "color":
            t.image.colorspace_settings.name = "Non-Color"
        nt.links.new(t.outputs["Color"], bsdf.inputs[sock])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(os.path.abspath(os.path.join(tex, "%s_normal.png" % setname)))
    t.image.colorspace_settings.name = "Non-Color"
    nt.links.new(t.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def flat_material(col, rough=0.85, emit=0.0):
    mt = bpy.data.materials.new("show")
    mt.use_nodes = True
    b = next(n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in col) + (1.0,)
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = tuple((v / 255) ** 2.2 for v in col) + (1.0,)
        b.inputs["Emission Strength"].default_value = emit
    return mt


def block(x0, x1, z0, z1, y0, y1, col):
    """街の座標の箱（絵のためだけ。Blender の x = 街の x・y = -街の z）"""
    q = bpy.data.meshes.new("show")
    v = [(x, -z, y) for y in (y0, y1) for z in (z0, z1) for x in (x0, x1)]
    q.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    q.materials.append(flat_material(col))
    bpy.context.scene.collection.objects.link(bpy.data.objects.new("show", q))


def put(name, x, z, turn, copy=False):
    """街の座標に並べる（Roblox の turn: 正面 -Y → 北。絵では y = -z なので北 = +y → 180 - turn 度まわす）"""
    scene = bpy.context.scene
    ob = scene.objects[name]
    if copy:
        ob = ob.copy()
        scene.collection.objects.link(ob)
    ob.location = (x, -z, 0.0)
    ob.rotation_euler = (0, 0, math.radians(180 - turn))
    return ob


def kid(x, z):
    """子どもの大きさの目安（高さ 5）"""
    for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, 1, 0, 2, (38, 52, 92)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
        block(x + a, x + b, z - 0.5, z + 0.5, c0, d0, col)


def setup_render(samples=32):
    scene = bpy.context.scene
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
    scene.cycles.samples = int(os.environ.get("HAKATA_SAMPLES", str(samples)))
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"
    return cam, co


def shoot(out, shots):
    scene = bpy.context.scene
    cam, co = scene.camera.data, scene.camera
    for fn, loc, look, fov, size in shots:
        scene.render.resolution_x, scene.render.resolution_y = size
        cam.angle = math.radians(fov)
        co.location = loc
        co.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(out, fn)
        bpy.ops.render.render(write_still=True, scene=scene.name)
        print("saved", fn)


# 絵のカメラ（前の版と同じ 4 枚 + 屋台・灯ろう）。前と後で同じ場所から撮る
SHOTS = (
    ("t13h_overview.png", (-50, 30, 62), (-98, -26, 0), 50, (1400, 900)),
    ("t13h_arcade.png", (-52, -26, 3.2), (-80, -26, 2.8), 70, (1200, 800)),
    ("t13h_shrine.png", (-86, -26, 3.5), (-115, -26, 4), 62, (1200, 800)),
    ("t13h_machiya.png", (-124, -2, 6), (-140, -20, 2), 55, (1200, 800)),
    ("t13h_yatai.png", (-56, -6, 4.8), (-46.5, -13, 2.4), 55, (1200, 800)),
    ("t13h_far.png", (-20, 60, 34), (-95, -30, 2), 40, (1400, 900)),
    ("t13h_shrine_near.png", (-99, -15, 5.5), (-116, -26, 3.2), 55, (1200, 800)),
    ("t13h_torii.png", (-86.6, -14.5, 3.4), (-89, -26, 4.4), 60, (1200, 800)),
)


def scene_ground(with_yatai_boxes=False):
    block(-152, -50, 2, 50, -0.05, 0.0, (206, 200, 186))  # 地面
    block(-50, -43.6, 2, 60, -0.05, 0.0, (206, 200, 186))  # 中洲の川ぞい
    block(-128, -90, 9, 44, 0.0, 0.05, (232, 226, 210))  # 神社の地面
    block(-43.5, -31.5, 0, 60, -0.3, 0.02, (90, 160, 200))  # 那珂川（絵だけ）
    for x0, x1, z0, z1 in ((-128, -100.6, 9, 9.4), (-93.4, -90, 9, 9.4), (-128, -90, 43.6, 44), (-128, -127.6, 9.4, 43.6), (-90.4, -90, 9.4, 20.6), (-90.4, -90, 31.4, 43.6)):
        block(x0, x1, z0, z1, 0, 0.9, (214, 62, 52))
    if with_yatai_boxes:
        for zc in (8.0, 14.5, 36.0, 42.5, 49.0, 55.5):
            block(-47.55, -45.65, zc - 2.1, zc + 2.1, 0, 1.4, (150, 110, 76))
            block(-48.2, -45.0, zc - 2.5, zc + 2.5, 3.6, 3.95, (206, 70, 60))
    kid(-62, 26)
    kid(-100, 36)
    kid(-52.0, 11.2)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = os.path.abspath(args[0] if args else "town13_hakata_out")
    preview = len(args) > 1 and args[1] == "preview"
    os.makedirs(out, exist_ok=True)
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    parts = [make_shrine(), make_torii("t13h_torii_big", 10.0, 7.0), make_torii("t13h_torii_gate", 6.4, 6.4), make_arcade(), make_toro()]
    parts += make_machiya("t13h_machiya_a", 3.8, "a") + make_machiya("t13h_machiya_b", 4.6, "b")
    parts += make_yatai("t13h_yatai_a", "a") + make_yatai("t13h_yatai_b", "b")
    report = report_parts(parts)
    export_groups(out, GROUPS)
    # こわせる町家の一覧（TOWN-023 が読む・TOWN-020 の kit.json と同じ形）。正本は src/shared/Town13YamakasaLayout.json（gen-town13-yamakasa.py）
    layout = json.load(open(os.path.join(HERE, "..", "..", "src", "shared", "Town13YamakasaLayout.json"), encoding="utf-8"))
    report["breakables"] = layout["breakables"]
    json.dump(report, open(os.path.join(out, "town13_hakata_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("WROTE", out)
    if not preview:
        return
    # ---- 確かめる絵（部品の場所は街の表と同じ・絵のためだけ） ----
    mat = show_material()
    glow = flat_material((40, 36, 32))
    for ob in parts:
        ob.data.materials[0] = glow if ob.name.startswith("Night_") else mat
    put("t13h_shrine", -117.5, 26, 90, copy=True)
    put("t13h_torii_big", -89, 26, 90, copy=True)
    put("t13h_torii_gate", -97, 9.2, 0, copy=True)
    put("t13h_arcade", -71.2, 26, 0, copy=True)
    for x, z in ((-93.0, 22.0), (-93.0, 30.0), (-116.0, 20.6), (-116.0, 31.4)):
        put("t13h_toro", x, z, 0, copy=True)
    k = 0
    for (x0, x1) in ((-149.0, -141.0), (-139.5, -131.5)):
        for (z0, z1) in ((5.0, 13.0), (15.0, 23.0), (29.0, 37.0), (39.0, 47.0)):
            k += 1
            kit = "t13h_machiya_a" if k % 2 else "t13h_machiya_b"
            for nm in (kit, "Night_" + kit):
                put(nm, (x0 + x1) / 2, (z0 + z1) / 2, 90, copy=True)
    for i, zc in enumerate((8.0, 14.5, 36.0, 42.5, 49.0, 55.5)):
        kit = "t13h_yatai_a" if i % 2 == 0 else "t13h_yatai_b"
        for nm in (kit, "Night_" + kit):
            put(nm, -46.6, zc, -90, copy=True)
    for nm in GROUPS:
        for o in GROUPS[nm]:
            bpy.context.scene.objects[o].location = (0, 400, 0)
    for o in bpy.context.scene.objects:
        o.hide_render = o.name.startswith("Night_")  # 夜の灯りは昼は見えない（ゲームと同じ）
    scene_ground()
    setup_render()
    shoot(out, SHOTS)


if __name__ == "__main__":
    main()
