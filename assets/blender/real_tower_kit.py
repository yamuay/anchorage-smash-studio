"""TOWN-018 段階 J: 海のタワー（百道）と港のタワー（博多ふ頭）を、公開されている数字をもとに作り直す。1/13 で、1 つずつの部品。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/real_tower_kit.py -- <出力フォルダ> [size]
出力: seatower_b.fbx・porttower_b.fbx・tower_color/_normal/_roughness/_metalness.png・tower_kit.json・preview_*.png。size = 0 なら形だけを調べる。

数字のもと（Wikipedia 日本語版・英語版・2026-12-01 に読んだ。文章だけ）:
- 高さ 234 m・正三角柱・ハーフミラー 8,000 枚・展望室 116 / 120 / 123 m・いちばん上の展望室からアンテナの先まで 111 m（英語版）
書かれていないので、自分で決めた数（設計値）: 三角形の 1 辺 26 m・鏡の面の上のはし 146 m・下の建物の大きさと形・アンテナの鉄骨の形
港のタワー porttower_b（2026-12-01 に、Wikipedia 日本語版・英語版と、福岡市のページを読んだ。文章だけ）:
- 高さ 100 m・展望室 70 m（日本語版と福岡市のページ）・鉄骨造。英語版は 103 m・73.5 m とちがうので、福岡市のページの数字を使う
- 展望室の上の階に、船との無線の部屋・1 階に展示室（どちらも大きさと見た目は書かれていない）
書かれていないので、自分で決めた数（設計値）: 6 本の柱の鉄骨の形と太さ・まん中の白い筒・展望室と上の階の形と大きさ・屋根・アンテナ・下の建物・
  赤と白の色（前に作った部品に合わせた）。画像は海のタワーと同じ組（tower）を使い、新しい画像を作らない
写真・文字・ロゴ・外の素材なし（面のもようは、全部このスクリプトの計算）。形を使ってよいかは確かめていない（一般に公開する前に見直す）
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
SIDE, BASE_TOP, DECK0, DECK1, GLASS_TOP, TOP = 26.0, 10.0, 114.0, 127.0, 146.0, 234.0

scene = bpy.data.scenes.new("RealTowerKit")
bpy.context.window.scene = scene

# ---- 画像の置き場所（1024 のときの画素・左下が 0）。まわりを GUTTER だけのばす ----
# 2 回目の版まで、まわりは 8 画素だけだった。Studio では、小さく見えるとき、となりの色がまざったような線が面のさかい目に出た
# （2026-12-01・計画の 25 章）。32 画素にして、くり返してはる絵（TILED）は、反対がわの続きでうめる
GUTTER = 32
TILED = {"mirror", "deck", "hall"}
CELLS = {
    "mirror": (32, 32, 440, 440), "deck": (536, 32, 440, 180), "hall": (536, 276, 440, 180),
    "white": (32, 536, 100, 100), "steel": (196, 536, 100, 100), "stone": (360, 536, 100, 100), "red": (524, 536, 100, 100),
    "roof": (688, 536, 200, 200), "louver": (32, 700, 300, 140),
}
for n, (x, y, w, h) in CELLS.items():
    assert x >= GUTTER and y >= GUTTER and x + w + GUTTER <= 1024 and y + h + GUTTER <= 1024, n
for a in CELLS:
    for b in CELLS:
        (ax, ay, aw, ah), (bx, by, bw, bh) = CELLS[a], CELLS[b]
        g = 2 * GUTTER
        assert a >= b or ax + aw + g <= bx or bx + bw + g <= ax or ay + ah + g <= by or by + bh + g <= ay, (a, b)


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
        """外から見て左まわり。uvs は置き場所の中の位置（なければ、形に合わせて 1 枚にはる）"""
        f = self.bm.faces.new([self.vert(p) for p in pts])
        x, y, w, h = CELLS[cell]
        if uvs is None:
            f.normal_update()
            n = f.normal
            right = Vector((0, 0, 1)).cross(n)
            right = right.normalized() if right.length > 1e-3 else Vector((1, 0, 0))
            up = n.cross(right)
            a = [Vector(p).dot(right) for p in pts]
            b = [Vector(p).dot(up) for p in pts]
            uvs = [((u - min(a)) / max(max(a) - min(a), 1e-6), (v - min(b)) / max(max(b) - min(b), 1e-6)) for u, v in zip(a, b)]
        for lp, (u, v) in zip(f.loops, uvs):
            lp[self.uv].uv = ((x + u * w) / 1024, (y + v * h) / 1024)

    def prism(self, low, high, z0, z1, cell, cap, rows=1, cols=1, fit=0):
        """low・high = 上から見て左まわりの点（同じ数）。側面を cols × rows に分け、1 枚ずつ cell をはる"""
        self.cache = {}
        n = len(low)

        def at(i, c, r):
            t, s = r / rows, c / cols
            p = [low[i][k] + (low[(i + 1) % n][k] - low[i][k]) * s for k in (0, 1)]
            q = [high[i][k] + (high[(i + 1) % n][k] - high[i][k]) * s for k in (0, 1)]
            return (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t, z0 + (z1 - z0) * t)

        # 窓の帯（fit = 1 枚の絵の窓の数）は、せまい面に、そのはばの分の窓だけをはる（全部はると、つぶれて見える）
        wide = [math.hypot(low[(i + 1) % n][0] - low[i][0], low[(i + 1) % n][1] - low[i][1]) for i in range(n)]
        for i in range(n):
            u = max(1, round(fit * wide[i] / max(wide))) / fit if fit else 1
            for c in range(cols):
                for r in range(rows):
                    self.poly([at(i, c, r), at(i, c + 1, r), at(i, c + 1, r + 1), at(i, c, r + 1)], cell, [(0, 0), (u, 0), (u, 1), (0, 1)])
        ring = lambda r: [at(i, c, r) for i in range(n) for c in range(cols)]
        self.poly(ring(rows), cap)
        self.poly(list(reversed(ring(0))), cap)

    def bar(self, a, b, w, cell):
        """a → b の四角い棒（両はしを閉じる）"""
        self.cache = {}
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        s = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.95 else Vector((1, 0, 0))).normalized() * (w / 2)
        t = d.cross(s.normalized()) * (w / 2)
        q0 = [tuple(a + k) for k in (s + t, -s + t, -s - t, s - t)]
        q1 = [tuple(b + k) for k in (s + t, -s + t, -s - t, s - t)]
        faces = [[q0[k], q0[(k + 1) % 4], q1[(k + 1) % 4], q1[k]] for k in range(4)] + [list(reversed(q0)), q1]
        middle = (a + b) / 2
        for pts in faces:
            c = sum((Vector(p) for p in pts), Vector()) / 4
            nrm = (Vector(pts[1]) - Vector(pts[0])).cross(Vector(pts[2]) - Vector(pts[1]))
            if nrm.dot(c - middle) < 0:
                pts = list(reversed(pts))
            self.poly(pts, cell, [(0.1, 0.1), (0.9, 0.1), (0.9, 0.9), (0.1, 0.9)])

    def box(self, x0, x1, y0, y1, z0, z1, side, top, cols=1):
        self.prism([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], z0, z1, side, top, 1, cols)

    def done(self):
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        ob = bpy.data.objects.new(self.name, me)
        scene.collection.objects.link(ob)
        return ob


def tri(side, spin=0.0, cut=0.0):
    """正三角形（まん中が 0・左まわり。とがった角の 1 つが +Y）。cut = 角を切る長さ（6 角形になる）"""
    r = side / math.sqrt(3)
    p = [(r * math.cos(math.radians(90 + 120 * k + spin)), r * math.sin(math.radians(90 + 120 * k + spin))) for k in range(3)]
    if not cut:
        return p
    out = []
    for k in range(3):
        a, b, c = Vector(p[k - 1]), Vector(p[k]), Vector(p[(k + 1) % 3])
        out += [tuple(b + (a - b).normalized() * cut), tuple(b + (c - b).normalized() * cut)]
    return out


def make_tower():
    m = Mesh("seatower_b")
    # 下の建物（設計値）: 石の段・ガラスのホール・うすい屋根・入口のひさし（正面 = -Y）
    m.box(-25, 25, -22, 22, 0, 1.2, "stone", "stone")
    m.box(-20, 20, -17, 17, 1.2, 8.6, "hall", "roof", 3)
    m.box(-22, 22, -19, 19, 8.6, BASE_TOP, "white", "roof")
    m.box(-7, 7, -21.5, -16.9, 5.0, 5.6, "white", "white")
    for x in (-6.2, 6.2):
        m.box(x - 0.3, x + 0.3, -21.0, -20.4, 1.2, 5.0, "steel", "steel")
    # 鏡の三角柱（面 2 列 × 8 段）と、角の白い柱
    body, inner = tri(SIDE), tri(SIDE - 0.02)
    m.prism(body, body, BASE_TOP - 0.2, DECK0, "mirror", "roof", 8, 2)
    for x, y in tri(SIDE + 0.5):
        m.bar((x, y, BASE_TOP), (x, y, DECK0), 0.9, "white")
    # 展望室（3 つの階）: 外へ 1.6 m ほど出た窓の帯と、上下の白いふち
    wide = tri(SIDE + 5.5, cut=2.2)
    under = tri(SIDE + 0.6, cut=0.4)
    m.prism(under, wide, DECK0 - 2.4, DECK0, "white", "white")
    m.prism(wide, wide, DECK0, DECK1 - 1.0, "deck", "roof", 3, 1, fit=14)
    rim = tri(SIDE + 6.3, cut=2.3)
    for z in (DECK0 - 0.1, DECK1 - 1.0):
        m.prism(rim, rim, z, z + 0.6, "white", "roof")
    # 上の鏡の部分（少し細くなる）と、その上の機械の段
    neck, crown = tri(SIDE - 3.0), tri(SIDE - 7.0)
    m.prism(neck, crown, DECK1 - 0.5, GLASS_TOP, "mirror", "roof", 2, 2)
    m.prism(tri(SIDE - 6.2, cut=1.0), tri(SIDE - 6.2, cut=1.0), GLASS_TOP - 0.2, GLASS_TOP + 0.7, "white", "roof")
    m.prism(tri(11, cut=1.0), tri(11, cut=1.0), GLASS_TOP + 0.6, GLASS_TOP + 4.5, "louver", "roof")
    # アンテナの鉄骨（3 本の柱・横の輪・すじかい）。上へ細くなる。先は細い棒
    z0, z1, levels = GLASS_TOP + 4.0, 214.0, 9
    for k in range(levels):
        a, b = k / levels, (k + 1) / levels
        za, zb = z0 + (z1 - z0) * a, z0 + (z1 - z0) * b
        pa, pb = tri(9.0 - 6.6 * a), tri(9.0 - 6.6 * b)
        paint = "red" if k % 3 == 2 else "white"
        for i in range(3):
            j = (i + 1) % 3
            m.bar((*pa[i], za), (*pb[i], zb), 0.62, paint)
            m.bar((*pb[i], zb), (*pb[j], zb), 0.40, "steel")
            m.bar((*pa[i], za), (*pb[j], zb), 0.30, "steel")
            m.bar((*pa[j], za), (*pb[i], zb), 0.30, "steel")
    for z, s in ((176.0, 9.4), (196.0, 7.0), (213.6, 4.6)):  # 点検の床
        m.prism(tri(s, cut=0.6), tri(s, cut=0.6), z, z + 0.5, "white", "roof")
    m.bar((0, 0, 213.8), (0, 0, 226.0), 0.9, "white")
    m.bar((0, 0, 226.0), (0, 0, TOP), 0.5, "red")
    return m.done()


def ngon(r, n=6, spin=30.0):
    """正 n 角形（まん中が 0・左まわり）"""
    return [(r * math.cos(math.radians(360.0 * k / n + spin)), r * math.sin(math.radians(360.0 * k / n + spin))) for k in range(n)]


PORT_TOP, PORT_DECK = 100.0, 70.0


def make_port():
    m = Mesh("porttower_b")
    # 下の建物（設計値）: 石の段・ガラスの 1 階・白い屋根・入口のひさし（正面 = -Y）
    m.box(-14, 14, -13, 13, 0, 0.8, "stone", "stone")
    m.box(-11, 11, -10, 10, 0.8, 6.6, "hall", "roof", 2)
    m.box(-12.4, 12.4, -11.4, 11.4, 6.6, 7.8, "white", "roof")
    m.box(-4, 4, -13.2, -9.9, 4.2, 4.7, "white", "white")
    for x in (-3.5, 3.5):
        m.box(x - 0.2, x + 0.2, -12.9, -12.5, 0.8, 4.2, "steel", "steel")
    # まん中の白い筒（エレベーターの通り道。設計値）
    m.prism(ngon(1.9), ngon(1.9), 7.6, PORT_DECK - 3.0, "white", "white")
    # 赤い鉄骨: 6 本の柱が、上へ細くなる。段ごとに横の輪と、1 面に 1 本ずつのすじかい（段ごとに向きを変える）
    z0, z1, levels = 7.6, PORT_DECK - 4.6, 8
    wide = lambda a: 4.1 + 5.1 * (1 - a) ** 1.5
    for k in range(levels):
        a, b = k / levels, (k + 1) / levels
        za, zb = z0 + (z1 - z0) * a, z0 + (z1 - z0) * b
        pa, pb = ngon(wide(a)), ngon(wide(b))
        for i in range(6):
            j = (i + 1) % 6
            m.bar((*pa[i], za), (*pb[i], zb), 0.75, "red")
            m.bar((*pb[i], zb), (*pb[j], zb), 0.45, "red")
            m.bar(*(((*pa[i], za), (*pb[j], zb)) if (i + k) % 2 else ((*pa[j], za), (*pb[i], zb))), 0.40, "red")
    # 展望室（床が 70 m）: 下の白い受け・窓の帯・白いふち。その上に、ひとまわり小さい階
    n, spin = 12, 15.0
    ring = lambda r: ngon(r, n, spin)
    m.prism(ring(4.4), ring(8.2), PORT_DECK - 5.0, PORT_DECK - 1.0, "white", "white")
    m.prism(ring(8.8), ring(8.8), PORT_DECK - 1.1, PORT_DECK + 0.2, "white", "roof")
    m.prism(ring(8.3), ring(8.7), PORT_DECK + 0.1, PORT_DECK + 4.2, "deck", "roof", 1, 1, fit=5)
    m.prism(ring(9.1), ring(9.1), PORT_DECK + 4.1, PORT_DECK + 5.0, "white", "roof")
    m.prism(ring(6.2), ring(6.2), PORT_DECK + 4.9, PORT_DECK + 8.0, "deck", "roof", 1, 1, fit=4)
    m.prism(ring(6.8), ring(6.8), PORT_DECK + 7.9, PORT_DECK + 8.7, "white", "roof")
    m.prism(ring(6.4), ring(1.2), PORT_DECK + 8.6, PORT_DECK + 11.4, "red", "red")
    # アンテナ（設計値）: 白と赤の段・点検の輪
    m.bar((0, 0, PORT_DECK + 11.2), (0, 0, 88.0), 1.1, "white")
    m.bar((0, 0, 88.0), (0, 0, 94.0), 0.8, "red")
    m.bar((0, 0, 94.0), (0, 0, PORT_TOP), 0.5, "white")
    for z in (84.5, 88.0):
        m.prism(ngon(1.5), ngon(1.5), z - 0.15, z + 0.15, "steel", "steel")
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


tower = make_tower()
solid = check_solid(tower)
tower.data.calc_loop_triangles()
print("TRI", len(tower.data.loop_triangles))
port = make_port()
port_solid = check_solid(port)
port.data.calc_loop_triangles()
print("PORT TRI", len(port.data.loop_triangles), "top %.2f m" % max(v.co.z for v in port.data.vertices))
if SIZE == 0:
    print("SHAPES OK")
    sys.exit(0)

# ---- 画像（全部、計算のもよう）。1 = 1024 画素のときの大きさで作り、SIZE に合わせる ----
PX = SIZE / 1024
rng = np.random.default_rng(234)
FLAT = np.array((0.5, 0.5, 1.0), dtype=np.float32)


def base(name, rgb, rough, metal=0.0, amount=0.05):
    _, _, w, h = CELLS[name]
    w, h = round(w * PX), round(h * PX)
    g = rng.random((max(2, h // 24) + 2, max(2, w // 24) + 2)).astype(np.float32)
    yy, xx = np.linspace(0, g.shape[0] - 1.001, h), np.linspace(0, g.shape[1] - 1.001, w)
    y0, x0 = yy.astype(int), xx.astype(int)
    fy, fx = (yy - y0)[:, None], (xx - x0)[None, :]
    v = g[y0][:, x0] * (1 - fy) * (1 - fx) + g[y0 + 1][:, x0] * fy * (1 - fx) + g[y0][:, x0 + 1] * (1 - fy) * fx + g[y0 + 1][:, x0 + 1] * fy * fx
    shade = 1 + (v - 0.5) * 2 * amount + (rng.random((h, w)) - 0.5) * amount * 0.5
    return {"color": np.clip(np.array(rgb, dtype=np.float32)[None, None] / 255 * shade[..., None], 0, 1).astype(np.float32),
            "normal": np.tile(FLAT, (h, w, 1)), "roughness": np.full((h, w, 3), rough, dtype=np.float32),
            "metalness": np.full((h, w, 3), metal, dtype=np.float32)}


def panels(c, cols, rows, frame, vary, tilt, frame_rgb, frame_rough=0.45):
    """窓や鏡を cols × rows に分ける。1 枚ずつ色と向きを少し変え、わくを描く"""
    h, w = c["color"].shape[:2]
    for i in range(cols):
        for j in range(rows):
            x0, x1 = round(i * w / cols), round((i + 1) * w / cols)
            y0, y1 = round(j * h / rows), round((j + 1) * h / rows)
            c["color"][y0:y1, x0:x1] *= 1 + (rng.random() - 0.5) * 2 * vary
            nx, ny = (rng.random(2) - 0.5) * 2 * tilt
            c["normal"][y0:y1, x0:x1] = (0.5 + nx / 2, 0.5 + ny / 2, 0.5 + math.sqrt(max(0, 1 - nx * nx - ny * ny)) / 2)
            f = max(1, round(frame * PX))
            for ys, xs in ((slice(y0, y0 + f), slice(x0, x1)), (slice(y0, y1), slice(x0, x0 + f))):
                c["color"][ys, xs] = np.array(frame_rgb, dtype=np.float32) / 255
                c["normal"][ys, xs] = FLAT
                c["roughness"][ys, xs] = frame_rough
                c["metalness"][ys, xs] = 0.3
    np.clip(c["color"], 0, 1, out=c["color"])
    return c


cells = {
    # 1 枚の絵 = 13 × 13 m に、鏡 10 × 10 枚（1 枚 1.3 m）。三角柱に 3 面 × 2 列 × 8 段 = 4,800 枚、上に 1,200 枚
    "mirror": panels(base("mirror", (136, 172, 198), 0.10, 0.85, 0.03), 10, 10, 2, 0.07, 0.035, (84, 104, 122)),
    "deck": panels(base("deck", (46, 72, 96), 0.08, 0.3, 0.04), 14, 1, 4, 0.10, 0.02, (214, 220, 224)),
    "hall": panels(base("hall", (86, 122, 142), 0.10, 0.25, 0.05), 6, 2, 5, 0.10, 0.02, (226, 230, 232)),
    "white": base("white", (226, 230, 232), 0.45), "steel": base("steel", (178, 184, 190), 0.4, 0.4),
    "stone": base("stone", (178, 174, 164), 0.8, 0, 0.08), "roof": base("roof", (164, 168, 170), 0.8, 0, 0.07),
    "red": base("red", (196, 58, 46), 0.5), "louver": base("louver", (150, 156, 162), 0.55, 0.2),
}
d = cells["deck"]["color"]
h = d.shape[0]
d[: round(h * 0.16)] = 0.86  # 各階の白い腰の帯
cells["deck"]["metalness"][: round(h * 0.16)] = 0
cells["deck"]["roughness"][: round(h * 0.16)] = 0.5
lv = cells["louver"]["color"]
for k in range(10):
    y0 = round(lv.shape[0] * (k + 0.5) / 10)
    lv[y0:y0 + max(1, round(5 * PX))] *= 0.5

atlas = {}
for kind, fill in (("color", 0.6), ("normal", None), ("roughness", 0.8), ("metalness", 0.0)):
    a = np.ones((SIZE, SIZE, 4), dtype=np.float32)
    a[..., :3] = FLAT if fill is None else fill
    for name, (x, y, _, _) in CELLS.items():
        g = round(GUTTER * PX)
        src = np.pad(cells[name][kind], ((g, g), (g, g), (0, 0)), mode="wrap" if name in TILED else "edge")
        x0, y0 = round(x * PX) - g, round(y * PX) - g
        a[y0:y0 + src.shape[0], x0:x0 + src.shape[1], :3] = src
    img = bpy.data.images.new("tower_" + kind, SIZE, SIZE, alpha=False)
    img.colorspace_settings.name = "sRGB" if kind == "color" else "Non-Color"
    img.pixels.foreach_set(a.reshape(-1))
    img.update()
    img.filepath_raw = os.path.join(OUT, "tower_%s.png" % kind)
    img.file_format = "PNG"
    img.save()
    atlas[kind] = img

pbr = bpy.data.materials.new("pbr_tower")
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

# ---- 書き出し（1/13 の studs・基準点 = 底のまん中・正面 -Y） ----
report = {}
for ob, facts in ((tower, solid), (port, port_solid)):
    me = ob.data
    me.materials.append(pbr)
    me.transform(Matrix.Scale(K, 4))
    me.update()
    me.calc_loop_triangles()
    lo = [round(min(v.co[k] for v in me.vertices), 3) for k in range(3)]
    hi = [round(max(v.co[k] for v in me.vertices), 3) for k in range(3)]
    uvs = [tuple(q.uv) for q in me.uv_layers["UVMap"].data]
    report[ob.name] = {"set": "tower", "triangles": len(me.loop_triangles), "min_studs": lo, "max_studs": hi,
                       "bounds_studs": [round(hi[k] - lo[k], 3) for k in range(3)], "uv_in_0_1": all(0 <= a <= 1 and 0 <= b <= 1 for a, b in uvs), **facts}
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, ob.name + ".fbx"), use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_tspace=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
json.dump(report, open(os.path.join(OUT, "tower_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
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


block(-120, 120, -90, 160, -1, 0, (150, 152, 150))
for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, -0.04, 0, 2, (38, 52, 92)), (0.04, 1, 0, 2, (38, 52, 92)),
                            (-2, -1.04, 2, 4, (234, 190, 150)), (1.04, 2, 2, 4, (234, 190, 150)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
    block(9 + a, 9 + b, -9.5, -8.5, c0, d0, col)  # 5 studs の子（大きさの目安）
    block(57 + a, 57 + b, -6.5, -5.5, c0, d0, col)
port.location = (50, 0, 0)  # 絵のためだけ（書き出した後に置く）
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
scene.cycles.samples = 48
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "AgX"
for fn, loc, look, fov, size in (
    ("preview_tower.png", (34, -66, 12), (0, 0, 31), 56, (900, 1300)),
    ("preview_deck.png", (17, -24, 38), (0, 0, 35.5), 50, (1300, 850)),
    ("preview_base.png", (17, -23, 6.5), (0, 0, 4.5), 60, (1300, 850)),
    ("preview_port.png", (66, -29, 7), (50.5, 0, 12.5), 56, (900, 1300)),
    ("preview_port_deck.png", (60, -13, 23), (50, 0, 20.3), 50, (1300, 850)),
    ("preview_port_base.png", (60, -13, 4), (50.5, 0, 4), 62, (1300, 850)),
):
    scene.render.resolution_x, scene.render.resolution_y = size
    cam.angle = math.radians(fov)
    co.location = loc
    co.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, fn)
    bpy.ops.render.render(write_still=True, scene=scene.name)
    print("saved", fn)
