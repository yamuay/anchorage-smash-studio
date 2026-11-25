"""TOWN-001: 福岡の街を Blender で作るための部品（build_fukuoka_town.py が exec で読み込む）。

座標は「街の座標」（Luau の TownKit と同じ）: x = 扉を出て右、h = 高さ、z = 扉から前。単位は studs。
Blender では (X, Y, Z) = (x, z, h)。FBX は -Y forward・Z up で書き出すので、Roblox では (x, h, -z) になる（街の座標 → Roblox の規則と同じ）。

色は頂点カラーに焼く（Roblox の MeshPart は頂点カラーをそのまま表示する）。足もとを少し暗くして、置いた感じを出す。
面の向きは、面ごとに「外向きの目安」を渡して合わせる（裏返りを作らない）。
"""
import math
import os
import random

import bmesh
import bpy
from mathutils import Vector

TRI_LIMIT = 9500  # 1 つの MeshPart に入れる三角形の上限（Roblox の取り込みで間引かれないように小さめ）

# TOWN-003: 質感の画像（assets/textures/town/town_atlas.png・gen_town_atlas.py が描く）。1024×1024 に 256×256 の絵が 4×4 枚。
# 番号は gen_town_atlas.py の TILES と同じ。色のついた絵は頂点カラーを白にして貼る。白っぽい絵は頂点カラーで色をつける
ATLAS = 1024
TILE = {
    "glass": 0, "apartment": 1, "shop": 2, "brick": 3,
    "stone": 4, "kawara": 5, "darkgrid": 6, "plaster": 7,
    "asphalt": 8, "paving": 9, "grass": 10, "sand": 11,
    "concrete": 12, "mirror": 13, "leaves": 14, "rooftop": 15,
}
WHITE_UV = (896 / ATLAS, 1 - 350 / ATLAS)  # しっくいの絵のまんなか（ほぼ白）。質感を貼らない面はここを指す（頂点カラーの色のまま）
INSET = 3 / ATLAS  # となりの絵がにじまないように、絵のふちを少しだけ内側に


def tile_rect(name):
    """絵の範囲 (u0, v0, u1, v1)。v は下が 0（Blender の UV）"""
    i = TILE[name] if isinstance(name, str) else name
    r, c = divmod(i, 4)
    return (c / 4 + INSET, 1 - (r + 1) / 4 + INSET, (c + 1) / 4 - INSET, 1 - r / 4 - INSET)


def rgb(r, g, b):
    return (r, g, b)


def shade(c, k):
    return (min(255, c[0] * k), min(255, c[1] * k), min(255, c[2] * k))


def mix(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


class Acc:
    """1 エリア × 1 グループのメッシュをためる。三角形が TRI_LIMIT を超えたら次のかたまりへ"""

    def __init__(self, name):
        self.name = name
        self.chunks = []
        self.base = 0.0  # 足もとの高さ（ここから 2.5 studs の間を少し暗くする）
        self.ao = True
        self._new()

    def _new(self):
        self.v, self.f, self.col, self.smooth, self.uv, self.tris = [], [], [], [], [], 0
        self.chunks.append((self.v, self.f, self.col, self.smooth, self.uv))

    def mark(self):
        """ランドマークの切れ目。ここでだけ、かたまりを分ける"""
        if self.tris > TRI_LIMIT:
            self._new()

    def poly(self, pts, col, out, smooth=False, uv=None):
        """pts: 街の座標 (x, h, z) の列。out: 外向きの目安 (dx, dh, dz)。uv: 角ごとの (u, v)（無ければ質感なし＝白の点）"""
        uv = list(uv) if uv else [WHITE_UV] * len(pts)
        B = [Vector((p[0], p[2], p[1])) for p in pts]
        n = Vector((0, 0, 0))
        for i in range(len(B)):
            a, b = B[i], B[(i + 1) % len(B)]
            n += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
        if n.length < 1e-9:
            return
        o = Vector((out[0], out[2], out[1]))
        if n.dot(o) < 0:
            pts = list(reversed(pts))
            uv = list(reversed(uv))
            n = -n
        n.normalize()
        base = len(self.v)
        self.v.extend(pts)
        up = n.z > 0.7
        cols = []
        for p in pts:
            k = 1.0
            if self.ao and not up:
                k = 0.80 + 0.20 * max(0.0, min(1.0, (p[1] - self.base) / 2.5))
            cols.append(shade(col, k))
        self.f.append(tuple(range(base, base + len(pts))))
        self.col.append(cols)
        self.smooth.append(smooth)
        self.uv.append(uv)
        self.tris += len(pts) - 2


def _lerp3(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def tquad(m, a, b, c, d, tile, cw, ch, col=(255, 255, 255), out=None, smooth=False, fit=False):
    """質感つきの四角（a = 左下・b = 右下・c = 右上・d = 左上。外から見て）。
    a→b を cw、a→d を ch くらいの大きさのます目に分け、ます目ごとに絵を 1 枚ぴったり貼る（絵はくり返せないので形を分ける）。
    fit = True なら分けずに 1 枚を引きのばす"""
    u0, v0, u1, v1 = tile_rect(tile)
    la = (Vector(b) - Vector(a)).length
    lv = (Vector(d) - Vector(a)).length
    nu = 1 if fit else max(1, int(round(la / cw)))
    nv = 1 if fit else max(1, int(round(lv / ch)))
    if out is None:
        e1, e2 = Vector(b) - Vector(a), Vector(d) - Vector(a)
        nrm = e1.cross(e2)  # 街の座標 (x, h, z) のままの外積（向きは poly が合わせる目安だけ）
        out = (nrm.x, nrm.y, nrm.z)
    for i in range(nu):
        for j in range(nv):
            s0, s1, t0, t1 = i / nu, (i + 1) / nu, j / nv, (j + 1) / nv
            def P(s, t):
                return _lerp3(_lerp3(a, b, s), _lerp3(d, c, s), t)
            m.poly([P(s0, t0), P(s1, t0), P(s1, t1), P(s0, t1)], col, out, smooth,
                   uv=[(u0, v0), (u1, v0), (u1, v1), (u0, v1)])


def tbox(m, x0, x1, y0, y1, z0, z1, side, cw, ch, col=(255, 255, 255), top=None, tcw=8, tch=8, top_col=None, faces="xXzZ"):
    """質感つきの箱（軸に平行）。side = 側面の絵・top = 上の面の絵（None なら上の面は色だけ）。faces で側面を選べる"""
    if "z" in faces:
        tquad(m, (x1, y0, z0), (x0, y0, z0), (x0, y1, z0), (x1, y1, z0), side, cw, ch, col, (0, 0, -1))
    if "Z" in faces:
        tquad(m, (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1), side, cw, ch, col, (0, 0, 1))
    if "x" in faces:
        tquad(m, (x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0), side, cw, ch, col, (-1, 0, 0))
    if "X" in faces:
        tquad(m, (x1, y0, z1), (x1, y0, z0), (x1, y1, z0), (x1, y1, z1), side, cw, ch, col, (1, 0, 0))
    if top is not None:
        tquad(m, (x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1), top, tcw, tch, top_col or (255, 255, 255), (0, 1, 0))
    else:
        m.poly([(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], top_col or col, (0, 1, 0))


def tplane(m, x0, x1, z0, z1, y, tile, cell=8, col=(255, 255, 255)):
    """質感つきの水平な面（地面・芝・しき石）"""
    tquad(m, (x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1), tile, cell, cell, col, (0, 1, 0))


def rot(cx, cz, x, z, yaw):
    """(x, z) を (cx, cz) のまわりに yaw 度まわす"""
    a = math.radians(yaw)
    dx, dz = x - cx, z - cz
    return cx + dx * math.cos(a) - dz * math.sin(a), cz + dx * math.sin(a) + dz * math.cos(a)


def box(m, x0, x1, y0, y1, z0, z1, col, top=None, bottom=False, yaw=0, sides=None):
    """軸に平行な箱（yaw で中心のまわりに回せる）。top = 上の面の色・sides = 側面の色"""
    cx, cz, cy = (x0 + x1) / 2, (z0 + z1) / 2, (y0 + y1) / 2
    sc = sides or col

    def P(x, y, z):
        if yaw:
            x, z = rot(cx, cz, x, z, yaw)
        return (x, y, z)

    def O(dx, dz):
        if yaw:
            dx, dz = rot(0, 0, dx, dz, yaw)
        return (dx, 0, dz)

    m.poly([P(x0, y0, z0), P(x1, y0, z0), P(x1, y1, z0), P(x0, y1, z0)], sc, O(0, -1))
    m.poly([P(x0, y0, z1), P(x1, y0, z1), P(x1, y1, z1), P(x0, y1, z1)], sc, O(0, 1))
    m.poly([P(x0, y0, z0), P(x0, y0, z1), P(x0, y1, z1), P(x0, y1, z0)], sc, O(-1, 0))
    m.poly([P(x1, y0, z0), P(x1, y0, z1), P(x1, y1, z1), P(x1, y1, z0)], sc, O(1, 0))
    m.poly([P(x0, y1, z0), P(x1, y1, z0), P(x1, y1, z1), P(x0, y1, z1)], top or col, (0, 1, 0))
    if bottom:
        m.poly([P(x0, y0, z0), P(x1, y0, z0), P(x1, y0, z1), P(x0, y0, z1)], col, (0, -1, 0))


def cbox(m, cx, cz, w, d, y0, y1, col, **kw):
    box(m, cx - w / 2, cx + w / 2, y0, y1, cz - d / 2, cz + d / 2, col, **kw)


# TOWN-007（オーナーの指示 2026-11-25 19:38 JST「もっとリアルの質感と丸みをだしてポリゴン感を減らして」）: 丸い形の分け方を細かくし、
# 面をなめらかにつなぐ。ROUND = 丸い形（円柱・円すい・玉）の分け方にかける倍率（1.0 で今までどおり）。
# 大きい物（半径 ROUND_BIG 以上）だけ倍率いっぱい、小さい物（街灯の玉・くい・車輪など）はひかえめにして、三角形を増やしすぎない
ROUND = 1.6
ROUND_BIG = 0.8


def _rseg(seg, radius):
    """丸い形の分け方（角の数）。5 未満（四角・三角の柱）は形なので変えない"""
    if ROUND <= 1.0 or seg < 5:
        return seg
    k = ROUND if radius >= ROUND_BIG else 1.0 + (ROUND - 1.0) * 0.4
    return max(seg, int(math.ceil(seg * k)))


def frustum(m, cx, cz, y0, y1, r0, r1, col, seg=12, top=None, cap=True, bottom=False, smooth=True, start=0.0):
    """円すい台（r0 = 下の半径・r1 = 上の半径）。r1 = 0 でとがる"""
    if ROUND > 1.0 and seg >= 5:
        seg = _rseg(seg, max(r0, r1))
        smooth = True  # 角ばった見え方をやめる（わざと平らにしていた木の円すいも、なめらかに）
    ring = [(math.cos(start + 2 * math.pi * i / seg), math.sin(start + 2 * math.pi * i / seg)) for i in range(seg)]
    for i in range(seg):
        a, b = ring[i], ring[(i + 1) % seg]
        mid = ((a[0] + b[0]) / 2, 0.3 if r0 > r1 else 0, (a[1] + b[1]) / 2)
        p = [(cx + a[0] * r0, y0, cz + a[1] * r0), (cx + b[0] * r0, y0, cz + b[1] * r0)]
        if r1 > 1e-6:
            p += [(cx + b[0] * r1, y1, cz + b[1] * r1), (cx + a[0] * r1, y1, cz + a[1] * r1)]
        else:
            p += [(cx, y1, cz)]
        m.poly(p, col, mid, smooth)
    if cap and r1 > 1e-6:
        m.poly([(cx + a[0] * r1, y1, cz + a[1] * r1) for a in ring], top or col, (0, 1, 0))
    if bottom:
        m.poly([(cx + a[0] * r0, y0, cz + a[1] * r0) for a in ring], col, (0, -1, 0))


def cyl(m, cx, cz, y0, y1, r, col, seg=12, **kw):
    frustum(m, cx, cz, y0, y1, r, r, col, seg=seg, **kw)


def rod(m, a, b, r, col, seg=6):
    """a → b を結ぶ細い棒（a・b は (x, h, z)）"""
    A, B = Vector(a), Vector(b)
    d = (B - A).normalized()
    u = d.cross(Vector((0, 1, 0)))
    if u.length < 1e-4:
        u = d.cross(Vector((1, 0, 0)))
    u.normalize()
    w = d.cross(u)
    ring = [(u * math.cos(2 * math.pi * i / seg) + w * math.sin(2 * math.pi * i / seg)) for i in range(seg)]
    for i in range(seg):
        p, q = ring[i], ring[(i + 1) % seg]
        m.poly([tuple(A + p * r), tuple(A + q * r), tuple(B + q * r), tuple(B + p * r)], col, tuple(p + q), True)
    m.poly([tuple(B + p * r) for p in ring], col, tuple(d))
    m.poly([tuple(A + p * r) for p in ring], col, tuple(-d))


def sphere(m, cx, cy, cz, rx, ry, rz, col, seg=10, rings=6, smooth=True, lo=-1.0, hi=1.0, jitter=0.0, seed=0, top=None, tile=None):
    """だ円の玉。lo・hi（-1〜1）で上下を切れる（lo = 0 でドーム）。jitter で少しでこぼこにする（木の葉）。
    tile: 質感の絵（TOWN-003）。面ごとに絵の一部を貼る（1 周で絵を 2 回）"""
    tr = tile_rect(tile) if tile is not None else None
    if ROUND > 1.0:
        big = max(rx, ry, rz)
        seg = _rseg(seg, big)
        rings = max(rings, int(math.ceil(rings * (ROUND if big >= ROUND_BIG else 1.0 + (ROUND - 1.0) * 0.4))))
        smooth = True  # 木の葉も、面をなめらかにつなぐ（でこぼこ jitter はそのまま＝もこもこした形）

    def tuv(i, j):
        if not tr:
            return WHITE_UV
        su = ((i * 2) % seg) / seg if seg else 0
        return (tr[0] + (tr[2] - tr[0]) * su, tr[1] + (tr[3] - tr[1]) * (j / max(1, rings)))
    rnd = random.Random(seed)
    lat = [math.asin(lo) + (math.asin(hi) - math.asin(lo)) * j / rings for j in range(rings + 1)]
    grid = []
    for j, la in enumerate(lat):
        row = []
        for i in range(seg):
            lo_ = 2 * math.pi * i / seg
            k = 1.0 + (rnd.uniform(-jitter, jitter) if 0 < j < rings else 0)
            row.append((cx + rx * math.cos(la) * math.cos(lo_) * k, cy + ry * math.sin(la) * k, cz + rz * math.cos(la) * math.sin(lo_) * k))
        grid.append(row)
    for j in range(rings):
        t = (j + 0.5) / rings
        c = mix(col, top, t) if top else col
        for i in range(seg):
            a, b, c2, d = grid[j][i], grid[j][(i + 1) % seg], grid[j + 1][(i + 1) % seg], grid[j + 1][i]
            mid = ((a[0] + c2[0]) / 2 - cx, (a[1] + c2[1]) / 2 - cy + 1e-3, (a[2] + c2[2]) / 2 - cz)
            pts = [a, b, c2, d]
            if tr:
                ua = tuv(i, j)
                du = (tr[2] - tr[0]) * 2 / seg
                uvs = [ua, (min(tr[2], ua[0] + du), ua[1]), (min(tr[2], ua[0] + du), tuv(i, j + 1)[1]), (ua[0], tuv(i, j + 1)[1])]
            else:
                uvs = [WHITE_UV] * 4
            # 極ではつぶれた辺を外す
            uniq, uq = [pts[0]], [uvs[0]]
            for p, q in zip(pts[1:], uvs[1:]):
                if (Vector(p) - Vector(uniq[-1])).length > 1e-5 and (Vector(p) - Vector(uniq[0])).length > 1e-5:
                    uniq.append(p)
                    uq.append(q)
            if len(uniq) >= 3:
                m.poly(uniq, c, mid, smooth, uv=uq)
    if lo > -0.999:
        m.poly(grid[0], col, (0, -1, 0))
    if hi < 0.999:
        m.poly(grid[-1], top or col, (0, 1, 0))


def prism(m, pts, y0, y1, col, top=None, bottom=False, smooth=False):
    """上から見た多角形（(x, z) の列・とつ形）を高さ y0〜y1 に押し出す"""
    cx = sum(p[0] for p in pts) / len(pts)
    cz = sum(p[1] for p in pts) / len(pts)
    n = len(pts)
    for i in range(n):
        a, b = pts[i], pts[(i + 1) % n]
        m.poly([(a[0], y0, a[1]), (b[0], y0, b[1]), (b[0], y1, b[1]), (a[0], y1, a[1])], col, ((a[0] + b[0]) / 2 - cx, 0, (a[1] + b[1]) / 2 - cz), smooth)
    m.poly([(p[0], y1, p[1]) for p in pts], top or col, (0, 1, 0))
    if bottom:
        m.poly([(p[0], y0, p[1]) for p in pts], col, (0, -1, 0))


def plane(m, x0, x1, z0, z1, y, col):
    m.poly([(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], col, (0, 1, 0))


def slab_between(m, a, b, width, thick, col, top=None):
    """上の面が a → b を結ぶ板（坂・橋）。a・b は (x, h, z)"""
    A, B = Vector(a), Vector(b)
    d = (B - A)
    side = Vector((d.z, 0, -d.x))
    side.normalize()
    side *= width / 2
    dn = Vector((0, -thick, 0))
    p = [A - side, A + side, B + side, B - side]
    m.poly([tuple(q) for q in p], top or col, (0, 1, 0))
    m.poly([tuple(q + dn) for q in p], shade(col, 0.8), (0, -1, 0))
    m.poly([tuple(p[0]), tuple(p[3]), tuple(p[3] + dn), tuple(p[0] + dn)], col, tuple(-side))
    m.poly([tuple(p[1]), tuple(p[2]), tuple(p[2] + dn), tuple(p[1] + dn)], col, tuple(side))
    m.poly([tuple(p[0]), tuple(p[1]), tuple(p[1] + dn), tuple(p[0] + dn)], col, tuple(-d))
    m.poly([tuple(p[2]), tuple(p[3]), tuple(p[3] + dn), tuple(p[2] + dn)], col, tuple(d))


def gable(m, cx, cz, y0, w, d, h, col, ridge="x", wall=None, sag=0.0, thick=0.25, n=1, tile=None):
    """切妻の屋根。w = x の幅・d = z の奥行き・h = 高さ。sag > 0 で、軒がそる（和風）。妻の三角は wall の色。
    tile: 屋根の面に貼る質感（TOWN-003。瓦なら "kawara"。色は col と掛け合わせる）"""
    N = max(1, n if sag <= 0 else max(n, 4))

    def prof(t):  # t: 0 = 軒・1 = 棟。戻り値 = (外からの距離の割合, 高さ)
        return t, h * (t ** (1.0 + sag * 2.2))

    half_span = (d if ridge == "x" else w) / 2
    half_len = (w if ridge == "x" else d) / 2

    def P(along, across, y):
        return (cx + along, y, cz + across) if ridge == "x" else (cx + across, y, cz + along)

    def O(across):
        return (0, 0.6, across) if ridge == "x" else (across, 0.6, 0)

    for side in (-1, 1):
        for i in range(N):
            t0, y_0 = prof(i / N)
            t1, y_1 = prof((i + 1) / N)
            a0, a1 = side * half_span * (1 - t0), side * half_span * (1 - t1)
            quad = [P(-half_len, a0, y0 + y_0), P(half_len, a0, y0 + y_0), P(half_len, a1, y0 + y_1), P(-half_len, a1, y0 + y_1)]
            if tile:
                tquad(m, quad[0], quad[1], quad[2], quad[3], tile, 2.0, 1.6, col, O(side), sag > 0)
            else:
                m.poly(quad, col, O(side), sag > 0)
            # 屋根の厚み（軒の下の面）
            m.poly([P(-half_len, a0, y0 + y_0 - thick), P(half_len, a0, y0 + y_0 - thick), P(half_len, a1, y0 + y_1 - thick), P(-half_len, a1, y0 + y_1 - thick)], shade(col, 0.7), (0, -1, 0))
        # 軒先の小口
        m.poly([P(-half_len, side * half_span, y0), P(half_len, side * half_span, y0), P(half_len, side * half_span, y0 - thick), P(-half_len, side * half_span, y0 - thick)], shade(col, 0.85), O(side))
    for end in (-1, 1):
        pts = [P(end * half_len * 0.94, -half_span * 0.9, y0 - thick)]
        for i in range(N + 1):
            t, y = prof(i / N)
            pts.append(P(end * half_len * 0.94, -half_span * 0.9 * (1 - t), y0 + y * 0.96 - thick))
        for i in range(N - 1, -1, -1):
            t, y = prof(i / N)
            pts.append(P(end * half_len * 0.94, half_span * 0.9 * (1 - t), y0 + y * 0.96 - thick))
        m.poly(pts, wall or col, (end, 0, 0) if ridge == "x" else (0, 0, end))


def hip_roof(m, cx, cz, y0, w, d, h, col, top_w=0.0, top_d=0.0, sag=0.35, lift=0.0, n=4, thick=0.3, under=None):
    """寄棟・方形の屋根（軒がそり、角がはね上がる）。top_w・top_d = てっぺんの四角の大きさ（0 でとがる）"""
    rings = []
    for i in range(n + 1):
        t = i / n
        hw = (w / 2) * (1 - t) + (top_w / 2) * t
        hd = (d / 2) * (1 - t) + (top_d / 2) * t
        y = y0 + h * (t ** (1.0 + sag * 2.2))
        up = lift * (1 - t) ** 3
        rings.append([
            (cx - hw, y + up, cz - hd), (cx, y, cz - hd), (cx + hw, y + up, cz - hd), (cx + hw, y, cz),
            (cx + hw, y + up, cz + hd), (cx, y, cz + hd), (cx - hw, y + up, cz + hd), (cx - hw, y, cz),
        ])
    outs = [(0, 0.6, -1), (0, 0.6, -1), (1, 0.6, 0), (1, 0.6, 0), (0, 0.6, 1), (0, 0.6, 1), (-1, 0.6, 0), (-1, 0.6, 0)]
    for i in range(n):
        for k in range(8):
            a, b = rings[i][k], rings[i][(k + 1) % 8]
            c, e = rings[i + 1][(k + 1) % 8], rings[i + 1][k]
            pts = [a, b, c, e]
            uniq = []
            for p in pts:
                if all((Vector(p) - Vector(q)).length > 1e-5 for q in uniq):
                    uniq.append(p)
            if len(uniq) >= 3:
                m.poly(uniq, col, outs[k], True)
    if top_w > 1e-4 and top_d > 1e-4:
        m.poly(rings[-1], col, (0, 1, 0))
    # 軒の下の面と小口
    eave = rings[0]
    low = [(p[0], p[1] - thick, p[2]) for p in eave]
    for k in range(8):
        a, b = eave[k], eave[(k + 1) % 8]
        m.poly([a, b, low[(k + 1) % 8], low[k]], shade(col, 0.85), outs[k])
    m.poly(low, under or shade(col, 0.6), (0, -1, 0))


def torii(m, cx, cz, width, height, col, along="z", y0=0.0, stone=False):
    """鳥居（柱 2 本・そった上の横木・下の横木・まんなかの小さな柱）。along = くぐる向き"""
    t = max(0.22, height * 0.045)
    m.base = y0

    def P(a, b):  # a = 横木の向き・b = くぐる向き
        return (cx + a, cz + b) if along == "z" else (cx + b, cz + a)

    for s in (-1, 1):
        x, z = P(s * width / 2, 0)
        frustum(m, x, z, y0, y0 + height, t * 1.15, t * 0.95, col, seg=8)
        if not stone:
            cyl(m, x, z, y0, y0 + height * 0.08, t * 1.5, (40, 40, 44), seg=8)
    top = y0 + height
    segs = 6
    span = width * 0.72
    for layer, (dy, th, wd, c) in enumerate(((0.0, t * 1.1, t * 1.6, col), (t * 1.1, t * 0.7, t * 2.0, (44, 44, 48) if not stone else col))):
        for i in range(segs):
            u0, u1 = -1 + 2 * i / segs, -1 + 2 * (i + 1) / segs
            y_a, y_b = top + dy + (abs(u0) ** 2.2) * t * 1.6, top + dy + (abs(u1) ** 2.2) * t * 1.6
            a0, a1 = u0 * span, u1 * span
            corners = []
            for (a, y) in ((a0, y_a), (a1, y_b)):
                for b in (-wd / 2, wd / 2):
                    x, z = P(a, b)
                    corners.append((x, y, z))
            c0, c1, c2, c3 = corners  # a0-,a0+,a1-,a1+
            up = (0, th, 0)
            T = lambda p: (p[0], p[1] + th, p[2])
            m.poly([T(c0), T(c1), T(c3), T(c2)], c, (0, 1, 0))
            m.poly([c0, c1, c3, c2], shade(c, 0.7), (0, -1, 0))
            ox, oz = P(0, -1)
            m.poly([c0, c2, T(c2), T(c0)], c, (ox - cx, 0, oz - cz))
            m.poly([c1, c3, T(c3), T(c1)], c, (cx - ox, 0, cz - oz))
            if i == 0:
                ex, ez = P(-1, 0)
                m.poly([c0, c1, T(c1), T(c0)], c, (ex - cx, 0, ez - cz))
            if i == segs - 1:
                ex, ez = P(1, 0)
                m.poly([c2, c3, T(c3), T(c2)], c, (ex - cx, 0, ez - cz))
    # 下の横木（ぬき）とまんなかの小さな柱
    ny = y0 + height * 0.76
    x0, z0 = P(-width * 0.58, -t * 0.45)
    x1, z1 = P(width * 0.58, t * 0.45)
    box(m, min(x0, x1), max(x0, x1), ny, ny + t * 1.2, min(z0, z1), max(z0, z1), col)
    x0, z0 = P(-t * 0.5, -t * 0.4)
    x1, z1 = P(t * 0.5, t * 0.4)
    box(m, min(x0, x1), max(x0, x1), ny + t * 1.2, top, min(z0, z1), max(z0, z1), col)
    m.base = 0.0


def lantern(m, x, z, y0=0.0, s=1.0):
    """石の灯ろう"""
    stone, light = (176, 174, 166), (250, 226, 150)
    m.base = y0
    cbox(m, x, z, 0.9 * s, 0.9 * s, y0, y0 + 0.25 * s, stone)
    frustum(m, x, z, y0 + 0.25 * s, y0 + 1.4 * s, 0.22 * s, 0.18 * s, stone, seg=6)
    cbox(m, x, z, 0.8 * s, 0.8 * s, y0 + 1.4 * s, y0 + 1.55 * s, stone)
    cbox(m, x, z, 0.55 * s, 0.55 * s, y0 + 1.55 * s, y0 + 2.05 * s, light)
    hip_roof(m, x, z, y0 + 2.05 * s, 1.15 * s, 1.15 * s, 0.4 * s, stone, sag=0.2, lift=0.08 * s, n=2, thick=0.08 * s)
    sphere(m, x, y0 + 2.5 * s, z, 0.12 * s, 0.14 * s, 0.12 * s, stone, seg=6, rings=3)
    m.base = 0.0


# TOWN-006 段階 2: 季節で色が変わる木（さくら・もみじ・うめ）の葉は、エリアのメッシュに入れず、別のメッシュ（Season_*）にためる。
# 頂点カラーは白に近い色（下の SEASON_BASE）にしておき、Roblox で MeshPart.Color（季節の色）をかける。1 回のアップロードで 4 つの季節に使える。
# SEASON_ACC が None のとき（今までどおりの作り方）は、葉もエリアのメッシュに色つきで入る
SEASON_ACC = None  # {"Sakura": Acc, "Maple": Acc, "Plum": Acc}（build_fukuoka_town.py の run が入れる）
SEASON_GROUP = {"sakura": "Sakura", "maple": "Maple", "maple2": "Maple", "plum": "Plum", "white": "Plum"}
SEASON_BASE = {"sakura": (255, 255, 255), "maple": (255, 255, 255), "maple2": (255, 232, 196), "plum": (255, 206, 226), "white": (255, 255, 255)}


def tree(m, x, z, kind="round", s=1.0, y0=0.0, seed=0):
    """木。round = 広葉樹・conifer = 針葉樹・sakura / plum / white = 花の木・maple / maple2 = もみじ・pine = 松"""
    rnd = random.Random(seed * 7919 + int(x * 13) + int(z * 31))
    trunk = (124, 94, 68)
    m.base = y0
    if kind == "conifer":
        g = (52 + rnd.randint(0, 14), 112 + rnd.randint(0, 18), 66)
        frustum(m, x, z, y0, y0 + 1.0 * s, 0.22 * s, 0.18 * s, trunk, seg=5)
        m.ao = False
        for i, (yb, r, hh) in enumerate(((0.7, 1.7, 2.2), (1.9, 1.3, 2.0), (3.0, 0.9, 1.8))):
            frustum(m, x, z, y0 + yb * s, y0 + (yb + hh) * s, r * s, 0, shade(g, 0.9 + 0.1 * i), seg=7, smooth=False, bottom=True)
        m.ao = True
    else:
        cols = {
            "round": (92, 164, 84), "dark": (60, 126, 74), "sakura": (250, 198, 214), "plum": (242, 160, 190),
            "white": (250, 240, 244), "maple": (224, 92, 50), "maple2": (240, 160, 52), "pine": (58, 118, 78),
        }
        c = cols.get(kind, cols["round"])
        h = (2.0 if kind in ("plum", "white", "maple", "maple2") else 2.4) * s
        lean = 0.5 * s if kind == "pine" else 0.0
        frustum(m, x, z, y0, y0 + h * 0.6, 0.34 * s, 0.24 * s, trunk, seg=6)
        rod(m, (x, y0 + h * 0.55, z), (x + lean, y0 + h * 1.05, z + 0.2 * s), 0.2 * s, trunk, seg=5)
        m.ao = False
        blobs = ((0.0, 1.45, 0.0, 1.9), (0.9, 1.15, 0.3, 1.3), (-0.8, 1.2, -0.4, 1.35), (0.1, 1.2, 0.9, 1.2))
        if kind == "pine":
            blobs = ((0.5, 1.25, 0.2, 1.7), (-0.6, 1.05, 0.0, 1.2), (1.2, 1.0, -0.5, 1.0))
        # TOWN-006 段階 2: 季節で色が変わる木の葉は、季節のメッシュへ（白に近い色）
        leaves = m
        seasonal = SEASON_ACC is not None and kind in SEASON_GROUP
        if seasonal:
            leaves = SEASON_ACC[SEASON_GROUP[kind]]
            leaves.base = y0
            leaves.ao = False
            c = SEASON_BASE[kind]
        for i, (bx, by, bz, br) in enumerate(blobs):
            k = 0.92 + 0.16 * rnd.random()
            if seasonal:
                k = 0.86 + 0.14 * rnd.random()  # 白をこえない（頂点カラーは 255 まで）
            flat = 0.55 if kind == "pine" else 0.82
            green = kind in ("round", "dark", "pine")
            # TOWN-003: 緑の木は葉の絵を貼る（色は絵の緑。濃い木は少し暗く）。花の木・もみじは色のまま
            cc = shade((255, 255, 255), k * (0.78 if kind in ("dark", "pine") else 1.0)) if green else shade(c, k)
            sphere(leaves, x + lean + bx * s, y0 + h * by, z + bz * s, br * s, br * s * flat, br * s, cc, seg=7, rings=4, smooth=False,
                   jitter=0.1, seed=rnd.randint(0, 9999), top=None if green else shade(c, min(1.0, k * 1.1) if seasonal else k * 1.1), tile="leaves" if green else None)
        if seasonal:
            leaves.base = 0.0
        m.ao = True
    m.base = 0.0


def palm(m, x, z, h, seed=0):
    rnd = random.Random(seed + int(x))
    trunk, leaf = (170, 140, 100), (66, 156, 88)
    pts = [(x, 0, z)]
    for i in range(1, 5):
        t = i / 4
        pts.append((x + 0.6 * math.sin(t * 1.3), h * t, z + 0.15 * t))
    for i in range(4):
        rod(m, pts[i], pts[i + 1], 0.3 - 0.03 * i, trunk, seg=6)
    tx, ty, tz = pts[-1]
    m.ao = False
    for k in range(7):
        a = 2 * math.pi * k / 7 + rnd.random() * 0.3
        dx, dz = math.cos(a), math.sin(a)
        sx, sz = -dz * 0.45, dx * 0.45
        p0 = (tx, ty, tz)
        p1 = (tx + dx * 1.6, ty + 0.5, tz + dz * 1.6)
        p2 = (tx + dx * 3.0, ty - 0.5, tz + dz * 3.0)
        for (a_, b_, w0, w1) in ((p0, p1, 0.5, 1.0), (p1, p2, 1.0, 0.1)):
            quad = [(a_[0] - sx * w0, a_[1], a_[2] - sz * w0), (a_[0] + sx * w0, a_[1], a_[2] + sz * w0),
                    (b_[0] + sx * w1, b_[1], b_[2] + sz * w1), (b_[0] - sx * w1, b_[1], b_[2] - sz * w1)]
            m.poly(quad, leaf, (0, 1, 0))
            m.poly(quad, shade(leaf, 0.7), (0, -1, 0))
    m.ao = True
    sphere(m, tx, ty - 0.2, tz, 0.4, 0.4, 0.4, (150, 110, 70), seg=6, rings=3)


def windows(m, x0, x1, z0, z1, y0, y1, col=(92, 132, 172), floor=1.7, pitch=1.5, win=(1.0, 1.05), faces="xXzZ", lit=0.0, seed=0):
    """箱形の建物の 4 面に、窓の四角を並べる（壁から 0.04 だけ外）。floor = 階の高さ・pitch = 窓の間隔・win = 窓の（幅, 高さ）"""
    rnd = random.Random(seed)
    e = 0.04
    rows = max(1, int((y1 - y0) / floor))
    fh = (y1 - y0) / rows
    was = m.ao
    m.ao = False
    for face in faces:
        horizontal = (x1 - x0) if face in "zZ" else (z1 - z0)
        n = max(1, int((horizontal - 0.6) / pitch))
        step = horizontal / n
        for r in range(rows):
            yb = y0 + r * fh + (fh - win[1]) * 0.55
            for i in range(n):
                c = col
                if lit and rnd.random() < lit:
                    c = (250, 232, 170)
                else:
                    c = shade(col, 0.9 + 0.2 * rnd.random())
                u0 = (i + 0.5) * step - win[0] / 2
                u1 = u0 + win[0]
                if face == "z":
                    q, o = [(x0 + u0, yb, z0 - e), (x0 + u1, yb, z0 - e), (x0 + u1, yb + win[1], z0 - e), (x0 + u0, yb + win[1], z0 - e)], (0, 0, -1)
                elif face == "Z":
                    q, o = [(x0 + u0, yb, z1 + e), (x0 + u1, yb, z1 + e), (x0 + u1, yb + win[1], z1 + e), (x0 + u0, yb + win[1], z1 + e)], (0, 0, 1)
                elif face == "x":
                    q, o = [(x0 - e, yb, z0 + u0), (x0 - e, yb, z0 + u1), (x0 - e, yb + win[1], z0 + u1), (x0 - e, yb + win[1], z0 + u0)], (-1, 0, 0)
                else:
                    q, o = [(x1 + e, yb, z0 + u0), (x1 + e, yb, z0 + u1), (x1 + e, yb + win[1], z0 + u1), (x1 + e, yb + win[1], z0 + u0)], (1, 0, 0)
                m.poly(q, c, o)
    m.ao = was


def building(m, cx, cz, w, d, h, col, roof=(130, 136, 148), seed=0, style=None, glass=None):
    """ふつうの建物: 腰（下の帯）・壁・窓・屋上の手すり壁と設備・入口のひさし"""
    rnd = random.Random(seed * 131 + int(cx * 7) + int(cz * 3))
    g = glass or m
    x0, x1, z0, z1 = cx - w / 2, cx + w / 2, cz - d / 2, cz + d / 2
    box(m, x0, x1, 0, h, z0, z1, col, top=roof)
    base = shade(col, 0.72)
    e = 0.06
    box(m, x0 - e, x1 + e, 0, 0.9, z0 - e, z1 + e, base, top=base)
    # 屋上の手すり壁
    pw = 0.25
    pc = shade(col, 0.92)
    for (a0, a1, b0, b1) in ((x0, x1, z0, z0 + pw), (x0, x1, z1 - pw, z1), (x0, x0 + pw, z0, z1), (x1 - pw, x1, z0, z1)):
        box(m, a0, a1, h, h + 0.45, b0, b1, pc)
    # 屋上の設備
    if w > 4.6 and d > 4.2:
        ax, az = cx + rnd.uniform(-w * 0.2, w * 0.2), cz + rnd.uniform(-d * 0.2, d * 0.2)
        cbox(m, ax, az, 1.2, 0.9, h, h + 0.7, (196, 198, 202))
        if rnd.random() < 0.5:
            cyl(m, ax + 1.3, az + 0.6, h, h + 1.0, 0.45, (170, 180, 190), seg=8)
    floor = 1.7
    windows(g, x0, x1, z0, z1, 1.2, h - 0.25, floor=floor, pitch=1.45, lit=0.12, seed=rnd.randint(0, 9999))
    # 入口（道の側 = z の小さい側）とひさし
    door = (60, 70, 86)
    m.ao = False
    m.poly([(cx - 0.55, 0, z0 - 0.08), (cx + 0.55, 0, z0 - 0.08), (cx + 0.55, 1.05, z0 - 0.08), (cx - 0.55, 1.05, z0 - 0.08)], door, (0, 0, -1))
    m.ao = True
    aw = rnd.choice(((214, 80, 70), (70, 130, 190), (240, 180, 70), (90, 160, 120), (236, 236, 230)))
    box(m, cx - 1.1, cx + 1.1, 1.1, 1.25, z0 - 0.75, z0, aw)


def building_real(m, cx, cz, w, d, h, col=(255, 255, 255), kind="apartment", seed=0, shop=True, crown=True):
    """TOWN-003: 質感つきのビル（実物に近い見た目）。kind: apartment（窓とベランダ）・office（ガラス）・stone（石の壁＋窓）。
    1 階は店（ガラスとシャッター）・屋上は砂利と手すり壁・設備（室外機・給水タンク）・入口のひさし。col は壁の色（白っぽい絵に掛ける）"""
    rnd = random.Random(seed * 131 + int(cx * 7) + int(cz * 3))
    x0, x1, z0, z1 = cx - w / 2, cx + w / 2, cz - d / 2, cz + d / 2
    g = 2.3 if shop and h > 4 else 0.0  # 1 階（店）の高さ
    if g > 0:
        tbox(m, x0, x1, 0, g, z0, z1, "shop", 3.6, g, (255, 255, 255), top=None, top_col=(170, 170, 170))
        box(m, x0 - 0.12, x1 + 0.12, g - 0.05, g + 0.25, z0 - 0.12, z1 + 0.12, shade(col, 0.82))  # 1 階の上の帯
    if kind == "office":
        tbox(m, x0, x1, g, h, z0, z1, "glass", 4.0, 4.4, (255, 255, 255), top="rooftop", tcw=6, tch=6)
    elif kind == "stone":
        tbox(m, x0, x1, g, h, z0, z1, "paving", 3.0, 1.6, col, top="rooftop", tcw=6, tch=6)
        windows(m, x0, x1, z0, z1, g + 0.6, h - 0.4, col=(80, 104, 132), floor=1.8, pitch=1.6, win=(0.9, 1.0), lit=0.08, seed=seed)
    else:
        tbox(m, x0, x1, g, h, z0, z1, "apartment", 3.0, 3.3, col, top="rooftop", tcw=6, tch=6)
    # 屋上の手すり壁（コンクリート）
    pw = 0.22
    for (a0, a1, b0, b1) in ((x0, x1, z0, z0 + pw), (x0, x1, z1 - pw, z1), (x0, x0 + pw, z0, z1), (x1 - pw, x1, z0, z1)):
        tbox(m, a0, a1, h, h + 0.5, b0, b1, "concrete", 6, 0.5, (236, 234, 228), top=None, top_col=(220, 218, 212))
    if crown and w > 4.0 and d > 3.6:
        # 室外機（小さな箱が並ぶ）と給水タンク
        for k in range(rnd.randint(2, 4)):
            ax = cx + rnd.uniform(-w * 0.3, w * 0.3)
            az = cz + rnd.uniform(-d * 0.3, d * 0.3)
            cbox(m, ax, az, 0.8, 0.6, h, h + 0.55, (210, 212, 214))
        if rnd.random() < 0.6:
            tx, tz = cx + rnd.uniform(-w * 0.25, w * 0.25), cz + rnd.uniform(-d * 0.25, d * 0.25)
            for sx in (-0.35, 0.35):
                for sz in (-0.35, 0.35):
                    cbox(m, tx + sx, tz + sz, 0.12, 0.12, h, h + 0.6, (120, 124, 130))
            cyl(m, tx, tz, h + 0.6, h + 1.5, 0.55, (176, 190, 200), seg=10)
    # 入口（道の側 = z の小さい側）のひさし
    box(m, cx - 1.2, cx + 1.2, g - 0.15 if g else 1.1, (g if g else 1.25), z0 - 0.8, z0, (236, 236, 232))


def house(m, cx, cz, w, d, h, col, roof=(74, 72, 78), seed=0, old=False, real=False):
    """家（壁・瓦の屋根・戸と窓）。old = 古い町なみ（白い壁・木の腰板・そった屋根）。
    real = True（TOWN-003）: 壁に質感（古い町なみはしっくいと木の柱・ふつうの家はコンクリートの壁）・屋根に瓦の質感"""
    rnd = random.Random(seed * 17 + int(cx * 5) + int(cz * 11))
    wall_h = h * 0.62
    x0, x1, z0, z1 = cx - w / 2, cx + w / 2, cz - d / 2, cz + d / 2
    if real:
        tbox(m, x0, x1, 0, wall_h, z0, z1, "plaster" if old else "concrete", 3.2 if old else 4.0, wall_h, col, top=None)
    else:
        box(m, x0, x1, 0, wall_h, z0, z1, col)
    if old and not real:
        box(m, x0 - 0.05, x1 + 0.05, 0, 0.8, z0 - 0.05, z1 + 0.05, (110, 84, 64))
    ridge = "x" if w >= d else "z"
    # 瓦の質感は暗い灰色なので、色のついた屋根は明るめに掛け合わせる
    roof_col = tuple(min(255, c * 1.9) for c in roof) if real else roof
    gable(m, cx, cz, wall_h, w + 1.0, d + 1.0, h - wall_h + 0.5, roof_col, ridge=ridge, wall=col, sag=0.25 if old else 0.0,
          tile="kawara" if real else None)
    m.ao = False
    win = (240, 222, 160) if rnd.random() < 0.35 else (110, 150, 186)
    m.poly([(cx - 0.45, 0, z0 - 0.07), (cx + 0.45, 0, z0 - 0.07), (cx + 0.45, 1.3, z0 - 0.07), (cx - 0.45, 1.3, z0 - 0.07)], (96, 70, 54), (0, 0, -1))
    for sx in (-1, 1):
        ux = cx + sx * w * 0.3
        m.poly([(ux - 0.4, 0.9, z0 - 0.07), (ux + 0.4, 0.9, z0 - 0.07), (ux + 0.4, 1.6, z0 - 0.07), (ux - 0.4, 1.6, z0 - 0.07)], win, (0, 0, -1))
        m.poly([(ux - 0.4, 0.9, z1 + 0.07), (ux + 0.4, 0.9, z1 + 0.07), (ux + 0.4, 1.6, z1 + 0.07), (ux - 0.4, 1.6, z1 + 0.07)], win, (0, 0, 1))
    m.ao = True


def shrine(m, cx, cz, w, d, h, y0=0.0, wall=(246, 240, 228), roof=(70, 68, 74), ridge="x", posts=(206, 64, 52), gold=(222, 184, 80)):
    """社殿（石の台・柱と壁・そった屋根・金の棟かざり）"""
    m.base = y0
    stone = (190, 188, 180)
    box(m, cx - w / 2 - 0.6, cx + w / 2 + 0.6, y0, y0 + 0.6, cz - d / 2 - 0.6, cz + d / 2 + 0.6, stone)
    box(m, cx - w / 2, cx + w / 2, y0 + 0.6, y0 + 0.6 + h, cz - d / 2, cz + d / 2, wall)
    for sx in (-1, 1):
        for sz in (-1, 1):
            cbox(m, cx + sx * (w / 2 - 0.05), cz + sz * (d / 2 - 0.05), 0.4, 0.4, y0 + 0.6, y0 + 0.6 + h, posts)
    box(m, cx - w / 2 - 0.08, cx + w / 2 + 0.08, y0 + 0.6 + h - 0.35, y0 + 0.6 + h, cz - d / 2 - 0.08, cz + d / 2 + 0.08, posts)
    rh = max(1.6, h * 0.62)
    gable(m, cx, cz, y0 + 0.6 + h, w + 2.6, d + 2.6, rh, roof, ridge=ridge, wall=wall, sag=0.4, thick=0.3)
    top = y0 + 0.6 + h + rh
    if ridge == "x":
        box(m, cx - w / 2 - 1.3, cx + w / 2 + 1.3, top - 0.15, top + 0.3, cz - 0.28, cz + 0.28, roof)
        for sx in (-1, 1):
            cbox(m, cx + sx * (w / 2 + 1.2), cz, 0.3, 0.7, top - 0.1, top + 0.75, gold)
    else:
        box(m, cx - 0.28, cx + 0.28, top - 0.15, top + 0.3, cz - d / 2 - 1.3, cz + d / 2 + 1.3, roof)
        for sz in (-1, 1):
            cbox(m, cx, cz + sz * (d / 2 + 1.2), 0.7, 0.3, top - 0.1, top + 0.75, gold)
    m.base = 0.0


def car(m, x, z, yaw=0, col=(220, 80, 70), bus=False):
    """小さな車・バス（道の飾り）"""
    L, W, H = (4.4, 1.7, 1.9) if bus else (2.6, 1.4, 0.75)
    box(m, x - L / 2, x + L / 2, 0.3, 0.3 + H, z - W / 2, z + W / 2, col, yaw=yaw, bottom=True)
    if not bus:
        box(m, x - L * 0.28, x + L * 0.22, 0.3 + H, 0.3 + H + 0.6, z - W * 0.44, z + W * 0.44, (150, 190, 214), yaw=yaw, top=shade(col, 1.05))
    else:
        box(m, x - L / 2 - 0.02, x + L / 2 + 0.02, 1.2, 1.9, z - W / 2 - 0.02, z + W / 2 + 0.02, (150, 190, 214), yaw=yaw)
    for sx in (-1, 1):
        for sz in (-1, 1):
            wx, wz = rot(x, z, x + sx * L * 0.3, z + sz * W * 0.5, yaw)
            sphere(m, wx, 0.32, wz, 0.32, 0.32, 0.2, (40, 40, 44), seg=6, rings=3)


def lamp(m, x, z, h=4.2):
    """街灯"""
    pole = (96, 102, 112)
    frustum(m, x, z, 0, h, 0.14, 0.09, pole, seg=6)
    cbox(m, x, z, 0.7, 0.7, h, h + 0.12, pole)
    sphere(m, x, h - 0.15, z, 0.3, 0.3, 0.3, (252, 240, 196), seg=6, rings=3)


def bench(m, x, z, yaw=0):
    wood = (176, 130, 90)
    box(m, x - 1.0, x + 1.0, 0.45, 0.6, z - 0.3, z + 0.3, wood, yaw=yaw, bottom=True)
    box(m, x - 1.0, x + 1.0, 0.6, 1.1, z + 0.22, z + 0.32, wood, yaw=yaw)
    for sx in (-0.8, 0.8):
        px, pz = rot(x, z, x + sx, z, yaw)
        cbox(m, px, pz, 0.14, 0.5, 0, 0.45, (80, 84, 92))


def arc_bridge(m, x, pts, width, col, rail=True, post=(206, 64, 52), cap=(44, 44, 48)):
    """まるい橋。pts = (z, 高さ) の折れ線（上の面）。x = 中心・width = 幅。らんかんつき"""
    for i in range(len(pts) - 1):
        a, b = (x, pts[i][1], pts[i][0]), (x, pts[i + 1][1], pts[i + 1][0])
        slab_between(m, a, b, width, 0.5, col, top=shade(col, 0.92))
        if rail:
            for s in (-1, 1):
                ox = s * (width / 2 - 0.15)
                rod(m, (x + ox, a[1] + 1.0, a[2]), (x + ox, b[1] + 1.0, b[2]), 0.1, col, seg=5)
                rod(m, (x + ox, a[1] + 0.55, a[2]), (x + ox, b[1] + 0.55, b[2]), 0.07, col, seg=4)
    if rail:
        for i, (z, y) in enumerate(pts):
            for s in (-1, 1):
                ox = s * (width / 2 - 0.15)
                big = i in (0, len(pts) - 1)
                cyl(m, x + ox, z, y - 0.3, y + (1.35 if big else 1.05), 0.2 if big else 0.12, post, seg=6)
                if big:
                    sphere(m, x + ox, y + 1.5, z, 0.26, 0.3, 0.26, cap, seg=6, rings=3)


# ---- Blender へ書き出す -------------------------------------------------------------------------------

def town_material():
    mat = bpy.data.materials.get("TownVertexColor")
    if mat:
        return mat
    mat = bpy.data.materials.new("TownVertexColor")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Col"
    # TOWN-003: 質感の画像 × 頂点カラー（Blender の見本用。Roblox では MeshPart の TextureID に同じ画像を貼る）
    atlas_path = os.path.normpath(os.path.join(ROOT, "..", "textures", "town", "town_atlas.png")) if "ROOT" in globals() else None
    if atlas_path and os.path.exists(atlas_path):
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(atlas_path, check_existing=True)
        tex.interpolation = "Closest"
        mul = nt.nodes.new("ShaderNodeMix")
        mul.data_type = "RGBA"
        mul.blend_type = "MULTIPLY"
        mul.inputs[0].default_value = 1.0
        nt.links.new(attr.outputs["Color"], mul.inputs[6])
        nt.links.new(tex.outputs["Color"], mul.inputs[7])
        nt.links.new(mul.outputs[2], bsdf.inputs["Base Color"])
    else:
        nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.75
    return mat


def emit(acc, collection):
    """Acc → Blender のオブジェクト（かたまりごと）。戻り値 = [(名前, 三角形の数)]"""
    made = []
    index = 0
    for (v, f, col, smooth, uvs) in acc.chunks:
        if not f:
            continue
        index += 1
        name = "%s_%d" % (acc.name, index)
        me = bpy.data.meshes.new(name)
        me.from_pydata([(p[0], p[2], p[1]) for p in v], [], f)
        me.update()
        layer = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        flat = []
        for poly_cols in col:
            for c in poly_cols:
                flat.extend((c[0] / 255.0, c[1] / 255.0, c[2] / 255.0, 1.0))
        layer.data.foreach_set("color_srgb", flat)
        # TOWN-003: 質感の UV（角ごと・面の頂点の順と同じ並び）
        uvl = me.uv_layers.new(name="UVMap")
        flat_uv = []
        for poly_uv in uvs:
            for (u, vv) in poly_uv:
                flat_uv.extend((u, vv))
        uvl.data.foreach_set("uv", flat_uv)
        me.polygons.foreach_set("use_smooth", smooth)
        me.materials.append(town_material())
        me.update()
        # 面ごとに別の頂点で作ってあるので、同じ位置の頂点をつなぐ（なめらかな面がなめらかに見えるように。色は面の角ごとなので変わらない）
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
        bm.to_mesh(me)
        bm.free()
        me.update()
        ob = bpy.data.objects.new(name, me)
        collection.objects.link(ob)
        made.append((name, sum(len(p) - 2 for p in f)))
    return made
