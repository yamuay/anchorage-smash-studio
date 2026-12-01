"""TOWN-018 段階 J: 百道のドームを、公開されている数字をもとに作り直す。1/13 の 1 つの部品。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/real_dome_kit.py -- <出力フォルダ> [size]
出力: dome_b.fbx・dome_color/_normal/_roughness/_metalness.png・dome_kit.json・preview_*.png。size = 0 なら形だけを調べる。

数字のもと（Wikipedia 日本語版・英語版・2026-12-01 に読んだ。文章だけ。屋根の 3 枚と 4 m は、長いページの要約で読んだ）:
- 高さ 83.96 m・直径 212 m（突き出た所をのぞく）・屋根は 3 枚で、1 枚の厚さ 4 m・表面はチタン
- 外のまわりに、立体駐車場をかねた大きなデッキ・正面に大階段（どちらも大きさは書かれていない）
書かれていないので、自分で決めた数と見た目（設計値）: デッキの直径 248 m と高さ 8 m・軒の高さ 45 m・屋根の丸みと、つなぎ目の曲がり方・
  屋根と壁の色・窓・柱・正面のガラス・階段の大きさ。つなぎ目の曲がり方と色は、前に作った部品（TOWN-014）に合わせた
写真・文字・ロゴ・外の素材なし。屋根は開かない。形を使ってよいかは確かめていない（一般に公開する前に見直す）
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
R, TOP = 106.0, 83.96
DECK_R, DECK_H, EAVE, PANEL = 124.0, 8.0, 45.0, 4.0
WALL_R, SEG = R - 2.5, 48
FRONT = -90.0  # 正面の向き（度）= -Y

scene = bpy.data.scenes.new("RealDomeKit")
bpy.context.window.scene = scene

# ---- 画像の置き場所（1024 のときの画素・左下が 0）。まわりを GUTTER だけのばす ----
# 2 回目の版まで、まわりは 8 画素だけだった。Studio では、小さく見えるとき、となりの色がまざったような線が面のさかい目に出た
# （2026-12-01・計画の 25 章）。32 画素にして、くり返してはる絵（TILED）は、反対がわの続きでうめる
GUTTER = 32
TILED = {"wall", "front", "deckside", "paving"}
CELLS = {
    "titan": (32, 32, 352, 352), "wall": (448, 32, 230, 440), "front": (742, 32, 250, 190), "deckside": (742, 286, 250, 130),
    "paving": (32, 448, 352, 260), "ledge": (742, 480, 100, 100), "fin": (906, 480, 86, 100), "seam": (448, 536, 100, 100), "step": (448, 700, 200, 100),
}
for n, (x, y, w, h) in CELLS.items():
    assert x >= GUTTER and y >= GUTTER and x + w + GUTTER <= 1024 and y + h + GUTTER <= 1024, n
names = list(CELLS)
for i, a in enumerate(names):
    for b in names[i + 1:]:
        (ax, ay, aw, ah), (bx, by, bw, bh) = CELLS[a], CELLS[b]
        g = 2 * GUTTER
        assert ax + aw + g <= bx or bx + bw + g <= ax or ay + ah + g <= by or by + bh + g <= ay, (a, b)


def polar(r, deg):
    return r * math.cos(math.radians(deg)), r * math.sin(math.radians(deg))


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

    def drum(self, r0, r1, z0, z1, side, cap, seg=SEG, per=1):
        """まるい台（下の半径 r0・上の半径 r1）。per = 1 枚の絵を何面ではるか。上の面は、中心からの 2 重の輪に分ける"""
        self.cache = {}
        a = [360.0 * i / seg + FRONT for i in range(seg)] + [FRONT + 360.0]
        lo = [(*polar(r0, q), z0) for q in a[:-1]]
        hi = [(*polar(r1, q), z1) for q in a[:-1]]
        for i in range(seg):
            j = (i + 1) % seg
            u0, u1 = (i % per) / per, (i % per + 1) / per
            self.poly([lo[i], lo[j], hi[j], hi[i]], side, [(u0, 0), (u1, 0), (u1, 1), (u0, 1)])
        rings = (1.0, 0.82, 0.64)
        for k in range(2):
            for i in range(seg):
                j = (i + 1) % seg
                p, q = rings[k], rings[k + 1]
                at = lambda t, n: (hi[n][0] * t, hi[n][1] * t, z1)
                self.poly([at(p, i), at(p, j), at(q, j), at(q, i)], cap, self.QUAD)
        self.poly([(hi[i][0] * rings[2], hi[i][1] * rings[2], z1) for i in range(seg)], cap)
        self.poly(list(reversed(lo)), cap)

    def block(self, deg, r, dr, width, z0, z1, side, top=None, cols=1, shift=0.0):
        """中心から deg の向き・距離 r 〜 r + dr・はば width の箱（外の面を向く）"""
        self.cache = {}
        ux, uy = math.cos(math.radians(deg)), math.sin(math.radians(deg))
        p = lambda a, s, z: (ux * a - uy * (s + shift), uy * a + ux * (s + shift), z)
        h = width / 2
        for k in range(cols):  # 外の面（外から見て左 = +s ではなく -s）
            s0, s1 = -h + width * k / cols, -h + width * (k + 1) / cols
            self.poly([p(r + dr, s0, z0), p(r + dr, s1, z0), p(r + dr, s1, z1), p(r + dr, s0, z1)], side, self.QUAD)
        steps = [-h + width * k / cols for k in range(cols + 1)]
        self.poly([p(r + dr, h, z0), p(r, h, z0), p(r, h, z1), p(r + dr, h, z1)], side, self.QUAD)
        self.poly([p(r, h, z0), p(r, -h, z0), p(r, -h, z1), p(r, h, z1)], side, self.QUAD)
        self.poly([p(r, -h, z0), p(r + dr, -h, z0), p(r + dr, -h, z1), p(r, -h, z1)], side, self.QUAD)
        self.poly([p(r, -h, z1)] + [p(r + dr, s, z1) for s in steps] + [p(r, h, z1)], top or side)
        self.poly([p(r, h, z0)] + [p(r + dr, s, z0) for s in reversed(steps)] + [p(r, -h, z0)], top or side)

    def arc(self, r0, r1, deg0, deg1, n, z0, z1, cell):
        """弓なりの板（r0〜r1・deg0〜deg1 を n 個に分ける。閉じた形）"""
        self.cache = {}
        a = [deg0 + (deg1 - deg0) * k / n for k in range(n + 1)]
        p = lambda r, k, z: (*polar(r, a[k]), z)
        for k in range(n):
            j = k + 1
            self.poly([p(r1, k, z0), p(r1, j, z0), p(r1, j, z1), p(r1, k, z1)], cell, self.QUAD)
            self.poly([p(r0, j, z0), p(r0, k, z0), p(r0, k, z1), p(r0, j, z1)], cell, self.QUAD)
            self.poly([p(r0, k, z1), p(r1, k, z1), p(r1, j, z1), p(r0, j, z1)], cell, self.QUAD)
            self.poly([p(r0, j, z0), p(r1, j, z0), p(r1, k, z0), p(r0, k, z0)], cell, self.QUAD)
        self.poly([p(r0, 0, z0), p(r1, 0, z0), p(r1, 0, z1), p(r0, 0, z1)], cell, self.QUAD)
        self.poly([p(r1, n, z0), p(r0, n, z0), p(r0, n, z1), p(r1, n, z1)], cell, self.QUAD)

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


# 屋根の丸み: いちばん高い板のまん中が TOP、はしが EAVE + 1.5 + 板 2 枚分。3 枚は PANEL ずつ高さがちがう
RISE = TOP - 0.7 - (EAVE + 1.5 + 2 * PANEL)  # 0.7 = つなぎ目の帯の高さ
BALL = (R * R + RISE * RISE) / (2 * RISE)


ROWS = 14


def roof_at(t, deg, level):
    """t = 中心からの割合・deg = つなぎ目からの向き・level = 0〜2（下から何枚目か）"""
    r = R * t
    z = EAVE + 1.5 + level * PANEL + RISE - (BALL - math.sqrt(BALL * BALL - r * r))
    return (*polar(r, deg + 30.0 * math.sin(math.pi * t)), z)


def roof_panel(m, start, level):
    """120 度分の 1 枚（閉じた形）。つなぎ目は、上から見て弓なり"""
    NA, NR, low = 16, ROWS, EAVE + 0.5
    m.cache = {}
    ang = [start + 120.0 * i / NA for i in range(NA + 1)]
    P = [[roof_at(j / NR, a, level) for a in ang] for j in range(NR + 1)]
    # 1 枚の絵を、板 1 枚（120 度）の全体につなげてはる。前は小さな面ごとに絵を 1 枚ずつはっていたので、面のさかい目が
    # どれも絵のはしになり、余白を 32 画素にしても、遠くで細い線が残った（2026-12-01・計画の 28 章）。はしの 6% は使わない
    uv = lambda i, j: (0.06 + 0.88 * i / NA, 0.06 + 0.88 * (1 - j / NR))
    for j in range(NR):
        for i in range(NA):
            if j == 0:
                m.poly([P[0][0], P[1][i], P[1][i + 1]], "titan", [uv(i + 0.5, 0), uv(i, 1), uv(i + 1, 1)])
            else:
                m.poly([P[j + 1][i], P[j + 1][i + 1], P[j][i + 1], P[j][i]], "titan", [uv(i, j + 1), uv(i + 1, j + 1), uv(i + 1, j), uv(i, j)])
    edge = [P[0][0]] + [P[j][0] for j in range(1, NR + 1)] + [P[NR][i] for i in range(1, NA + 1)] + [P[j][NA] for j in range(NR - 1, 0, -1)]
    down = [(p[0], p[1], low) for p in edge]
    n = len(edge)
    for k in range(n):
        j = (k + 1) % n
        m.poly([down[k], down[j], edge[j], edge[k]], "seam", m.QUAD)
    m.poly(list(reversed(down)), "seam")


def make_dome():
    m = Mesh("dome_b")
    # デッキ（横に駐車場のすき間）・白いふち・手すり
    m.drum(DECK_R, DECK_R, 0.0, DECK_H - 1.0, "deckside", "paving", SEG, 1)
    m.drum(DECK_R + 0.8, DECK_R + 0.8, DECK_H - 1.1, DECK_H, "ledge", "paving", SEG, 1)
    for i in range(SEG):
        a, b = FRONT + 360.0 * i / SEG, FRONT + 360.0 * (i + 1) / SEG
        if abs((a + b) / 2 - FRONT) < 9 or abs((a + b) / 2 - FRONT - 360) < 9:
            continue  # 大階段の上は、あける
        m.bar((*polar(DECK_R + 0.2, a), DECK_H + 1.2), (*polar(DECK_R + 0.2, b), DECK_H + 1.2), 0.45, 0.45, "ledge")
        m.bar((*polar(DECK_R + 0.2, a), DECK_H - 0.2), (*polar(DECK_R + 0.2, a), DECK_H + 1.3), 0.5, 0.5, "ledge")
    # 壁と、外に出た柱（48 本）・軒の輪
    m.drum(WALL_R, WALL_R, DECK_H - 0.2, EAVE - 2.0, "wall", "ledge", SEG, 1)
    for i in range(SEG):
        a = FRONT + 360.0 * i / SEG
        if abs(((a - FRONT + 180) % 360) - 180) > 33:  # 正面のガラスの所は、あける
            m.block(a, WALL_R - 0.3, 1.7, 1.5, DECK_H - 0.2, EAVE - 2.4, "fin")
    m.drum(WALL_R + 0.5, R + 2.2, EAVE - 4.5, EAVE - 2.0, "ledge", "ledge")
    m.drum(R + 2.2, R + 2.2, EAVE - 2.1, EAVE + 0.8, "ledge", "ledge")
    m.drum(R + 2.2, R + 0.3, EAVE + 0.7, EAVE + 2.0, "ledge", "ledge")
    # 屋根 3 枚と、つなぎ目の細い帯（高いほうの板のふちに、のせる）
    starts = [FRONT + 60.0 + 120.0 * k for k in range(3)]
    for k in range(3):
        roof_panel(m, starts[k], k)
    for k in range(3):
        level = max(k, (k + 2) % 3)
        for j in range(ROWS):
            p, q = roof_at(j / ROWS, starts[k], level), roof_at((j + 1) / ROWS, starts[k], level)
            m.bar((p[0], p[1], p[2] + 0.2), (q[0], q[1], q[2] + 0.2), 1.8, 1.0, "ledge")
    # 正面: 3 階のガラス（±30 度）と、階ごとの白い床・柱
    bays, fh = 10, 7.0
    for b in range(bays):
        mid = FRONT - 30 + 60.0 * (b + 0.5) / bays
        width = 2 * (WALL_R + 4.2) * math.tan(math.radians(3.0))
        for f in range(3):
            z = DECK_H + fh * f
            m.block(mid, WALL_R - 1.0, 5.2, width, z - 0.1, z + fh - 1.0, "front", "ledge")
    for f in range(3):
        z = DECK_H + fh * (f + 1)
        m.arc(WALL_R - 1.0, WALL_R + 7.0, FRONT - 30.8, FRONT + 30.8, 20, z - 1.1, z, "ledge")
    for b in range(bays + 1):
        m.block(FRONT - 30 + 60.0 * b / bays, WALL_R + 4.0, 2.2, 1.0, DECK_H - 0.1, DECK_H + fh * 3 - 0.9, "fin")
    # 大階段（はば 34 m・10 段）と、両わきの低い壁
    n, run = 10, 1.9
    for k in range(n):
        m.block(FRONT, DECK_R - 3.0, 3.5 + run * (k + 1), 34.0, 0.0, DECK_H - 0.2 - (DECK_H - 0.4) * (k + 0.5) / n, "step", "step")
    for s in (-1, 1):
        m.block(FRONT, DECK_R - 4.0, 12.0, 1.4, 0.0, DECK_H + 1.0, "ledge", shift=s * 17.6)
        m.block(FRONT, DECK_R + 7.9, 11.8, 1.4, 0.0, DECK_H * 0.5 + 0.6, "ledge", shift=s * 17.6)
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


dome = make_dome()
solid = check_solid(dome)
dome.data.calc_loop_triangles()
zmax = max(v.co.z for v in dome.data.vertices)
print("TRI", len(dome.data.loop_triangles), "top %.2f m" % zmax)
if SIZE == 0:
    print("SHAPES OK")
    sys.exit(0)

# ---- 画像（全部、計算のもよう） ----
PX = SIZE / 1024
rng = np.random.default_rng(212)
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
            "metalness": np.full((h, w, 3), metal, dtype=np.float32)}


def rect(c, x0, x1, y0, y1, rgb, rough=None, metal=None):
    """割合（0〜1）の四角をぬる"""
    h, w = c["color"].shape[:2]
    s = (slice(round(y0 * h), max(round(y0 * h) + 1, round(y1 * h))), slice(round(x0 * w), max(round(x0 * w) + 1, round(x1 * w))))
    c["color"][s] = np.array(rgb, dtype=np.float32) / 255
    if rough is not None:
        c["roughness"][s] = rough
    if metal is not None:
        c["metalness"][s] = metal


cells = {
    "titan": base("titan", (146, 130, 120), 0.36, 0.55, 0.025, 90), "wall": base("wall", (186, 164, 142), 0.8, 0, 0.05),
    "front": base("front", (58, 92, 116), 0.12, 0.25, 0.06), "deckside": base("deckside", (190, 186, 176), 0.82, 0, 0.06),
    "paving": base("paving", (176, 172, 162), 0.85, 0, 0.05), "ledge": base("ledge", (222, 216, 204), 0.6, 0, 0.04),
    "fin": base("fin", (206, 194, 176), 0.7, 0, 0.05), "seam": base("seam", (74, 58, 50), 0.6, 0.2, 0.05), "step": base("step", (198, 194, 184), 0.85, 0, 0.06),
}
# 屋根: 120 度分の 1 枚。中心へ向かう、うすいつぎ目を 15 本（絵のはしには引かない）。板ごとの色は変えない（変えると、しま模様に見えた）
c = cells["titan"]
h, w = c["color"].shape[:2]
for i in range(1, 16):
    x0 = round((0.06 + 0.88 * i / 16) * w)
    c["color"][:, x0:x0 + max(1, round(PX))] *= 0.93
# 壁（1 面 = 1 枚）: 大きな板のつぎ目と、上の窓の列
c = cells["wall"]
for k in range(1, 6):
    rect(c, 0, 1, k / 6 - 0.002, k / 6 + 0.002, (140, 122, 104))
for k in range(1, 3):
    rect(c, k / 3 - 0.004, k / 3 + 0.004, 0, 1, (150, 132, 114))
for k in range(3):
    a = k / 3 + 0.06
    rect(c, a - 0.016, a + 0.226, 0.70, 0.90, (222, 214, 200))
    rect(c, a, a + 0.21, 0.708, 0.892, (40, 54, 66), 0.12, 0.2)
# 正面のガラス: 6 枚の窓わくと、横の線
c = cells["front"]
for i in range(6):
    c["color"][:, round(i * c["color"].shape[1] / 6):round((i + 1) * c["color"].shape[1] / 6)] *= 1 + (rng.random() - 0.5) * 0.2
for i in range(7):
    a = min(0.982, max(0.0, i / 6 - 0.009))
    rect(c, a, a + 0.018, 0, 1, (226, 226, 220), 0.45, 0)
rect(c, 0, 1, 0.60, 0.625, (226, 226, 220), 0.45, 0)
rect(c, 0, 1, 0, 0.03, (226, 226, 220), 0.45, 0)
# デッキの横: 2 段の、駐車場の暗いすき間
c = cells["deckside"]
for y0 in (0.14, 0.58):
    for i in range(3):
        rect(c, i / 3 + 0.03, (i + 1) / 3 - 0.03, y0, y0 + 0.28, (44, 46, 50), 0.9)
c = cells["paving"]
for k in range(8):
    rect(c, k / 8, k / 8 + 0.005, 0, 1, (146, 142, 134))
for k in range(6):
    rect(c, 0, 1, k / 6, k / 6 + 0.006, (146, 142, 134))
for key in cells:
    np.clip(cells[key]["color"], 0, 1, out=cells[key]["color"])

atlas = {}
for kind, fill in (("color", 0.6), ("normal", None), ("roughness", 0.8), ("metalness", 0.0)):
    a = np.ones((SIZE, SIZE, 4), dtype=np.float32)
    a[..., :3] = FLAT if fill is None else fill
    for name, (x, y, _, _) in CELLS.items():
        g = round(GUTTER * PX)
        src = np.pad(cells[name][kind], ((g, g), (g, g), (0, 0)), mode="wrap" if name in TILED else "edge")
        x0, y0 = round(x * PX) - g, round(y * PX) - g
        a[y0:y0 + src.shape[0], x0:x0 + src.shape[1], :3] = src
    img = bpy.data.images.new("dome_" + kind, SIZE, SIZE, alpha=False)
    img.colorspace_settings.name = "sRGB" if kind == "color" else "Non-Color"
    img.pixels.foreach_set(a.reshape(-1))
    img.update()
    img.filepath_raw = os.path.join(OUT, "dome_%s.png" % kind)
    img.file_format = "PNG"
    img.save()
    atlas[kind] = img

pbr = bpy.data.materials.new("pbr_dome")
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

# ---- 書き出し（1/13 の studs・基準点 = ドームのまん中の底・正面 -Y） ----
me = dome.data
me.materials.append(pbr)
me.transform(Matrix.Scale(K, 4))
me.update()
me.calc_loop_triangles()
lo = [round(min(v.co[k] for v in me.vertices), 3) for k in range(3)]
hi = [round(max(v.co[k] for v in me.vertices), 3) for k in range(3)]
uvs = [tuple(q.uv) for q in me.uv_layers["UVMap"].data]
report = {"dome_b": {"set": "dome", "triangles": len(me.loop_triangles), "min_studs": lo, "max_studs": hi,
                     "bounds_studs": [round(hi[k] - lo[k], 3) for k in range(3)], "roof_diameter_studs": round(2 * R * K, 2),
                     "uv_in_0_1": all(0 <= a <= 1 and 0 <= b <= 1 for a, b in uvs), **solid}}
bpy.ops.object.select_all(action="DESELECT")
dome.select_set(True)
bpy.context.view_layer.objects.active = dome
bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, "dome_b.fbx"), use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                         global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                         use_tspace=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
json.dump(report, open(os.path.join(OUT, "dome_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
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


block(-150, 150, -150, 150, -1, 0, (150, 152, 150))
kid(8.0, -42.0, 0.0)
kid(-17.0, -31.6, DECK_H * K)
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
    ("preview_dome.png", (42, -82, 40), (0, 0, 8), 52),
    ("preview_front.png", (14, -56, 9), (-1, -20, 7.5), 62),
    ("preview_roof.png", (-30, -48, 62), (0, 0, 16), 50),
):
    cam.angle = math.radians(fov)
    co.location = loc
    co.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, fn)
    bpy.ops.render.render(write_still=True, scene=scene.name)
    print("saved", fn)
