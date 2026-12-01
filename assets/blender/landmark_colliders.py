"""TOWN-018 段階 J: ランドマークの当たり（簡単な形だけ）を書き出し、見た目のメッシュとくらべる。

使い方（.blend は開かない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/landmark_colliders.py
出力: experiments/real_block/shared/LandmarkColliders.json（StageJ.luau が読む）
くらべ方: 1 stud ごとに、上から見た見た目の面の高さと、当たりの面の高さの差を出す（大きさを変える前の studs。作り直した部品は、はじめから 1/13）。

数字のもと: src/server/FukuokaAreas.luau（今の街の当たり）と、assets/blender/build_fukuoka_town.py（見た目の形）。
座標は街の座標（x = 扉を出て右・z = 扉から前・y = 高さ）。今の街の形を変えたら、ここも変える。
自動で作る当たり（PreciseConvexDecomposition）は使わない。ドームのデッキとタワーの台で、見えない坂ができた（2026-12-01）。
"""
import json
import math
import os

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), os.pardir, os.pardir))
MESHES = os.path.join(ROOT, "assets", "meshes", "town")
OUT = os.path.join(ROOT, "experiments", "real_block", "shared", "LandmarkColliders.json")


def box(x0, x1, y0, y1, z0, z1, yaw=0):
    return {"k": "box", "x": [x0, x1], "y": [y0, y1], "z": [z0, z1], "yaw": yaw}


def cyl(x, z, y0, y1, d):
    return {"k": "cyl", "at": [x, z], "y": [y0, y1], "d": d}


def prism(x, z, y0, y1, half, depth, yaw=0):
    """上から見て二等辺三角形。とがった先は z の小さい側（yaw = 180 なら大きい側）"""
    return {"k": "prism", "at": [x, z], "y": [y0, y1], "half": half, "depth": depth, "yaw": yaw}


def ramp(a, b, width, thick):
    """上の面が a → b を結ぶ板（a・b は x, y, z）"""
    return {"k": "ramp", "a": list(a), "b": list(b), "w": width, "t": thick}


def dome():
    cx, cz, r, deck, h, eave, top, front = 169, 34, 14, 19, 2.4, 9, 14.6, 212
    out = [cyl(cx, cz, 0, h, deck * 2), cyl(cx, cz, h, eave + 0.4, r * 2)]
    rr, base = r - 0.7, eave + 0.3
    rise = top - base - 0.84
    rad = (rr * rr + rise * rise) / (2 * rise)
    y0, rings = eave + 0.4, 10  # 今の街は 5 段。1.6 倍にするので、段を細かくする
    for i in range(rings):
        rm = rr * (1 - (i + 0.5) / rings)
        y1 = base + 0.42 + rise - (rad - math.sqrt(rad * rad - rm * rm))
        if y1 > y0:
            out.append(cyl(cx, cz, y0, y1, 2 * rr * (1 - i / rings)))
            y0 = y1
    for i in range(8):
        deg = front - 32 + 8 * (i + 0.5)
        a = math.radians(deg)
        x, z = cx + (r + 0.25) * math.cos(a), cz + (r + 0.25) * math.sin(a)
        out.append(box(x - 0.8, x + 0.8, h, h + 1.35 * 3, z - 1.07, z + 1.07, deg))
    ux, uz = math.cos(math.radians(front)), math.sin(math.radians(front))
    out.append(ramp((cx + ux * 25.4, 0, cz + uz * 25.4), (cx + ux * (deck - 0.5), h, cz + uz * (deck - 0.5)), 8, 0.6))
    for a, b, y in ((18.8, 21.2, 1.3), (21.2, 23.2, 0.6)):
        rm, half = (a + b) / 2, (b - a) / 2
        x, z = cx + ux * rm, cz + uz * rm
        out.append(box(x - half, x + half, 0, y, z - 4, z + 4, front))
    return out


def mall():
    x0, x1, z0, z1, corner, o, tx, tz, h, roof = 144, 170.5, 59, 65, 5.5, 0.6, 149.5, 54.4, 2.4, 7.4
    cx, cz = x0 + corner, z0 + corner
    out = [box(tx, x1, 0, roof, z0 - o, z1), box(x0 - o, tx, 0, roof, cz, z1), box(cx - 3.6, cx, 0, roof, cz - 3.6, cz)]
    for i in range(4):
        deg = 180 + 22.5 * (i + 0.5)
        a, r0, r1 = math.radians(deg), 3, corner + o
        rm, half = (r0 + r1) / 2, (r1 - r0) / 2
        x, z = cx + rm * math.cos(a), cz + rm * math.sin(a)
        out.append(box(x - half, x + half, 0, roof, z - 1.22, z + 1.22, deg))
    zm = (tz + z0 - 0.5) / 2
    out += [box(tx, x1, 0, h, tz - 0.08, z0 - o), box(160, x1, 0, h, 50.6, tz - 0.08),
            ramp((143.6, 0, zm), (tx, h, zm), z0 - 0.5 - tz, 0.6),
            box(147, 149.5, 0, 1.2, tz, z0 - 0.5), box(145.2, 147, 0, 0.5, tz, z0 - 0.5)]
    return out


def terminal():
    out = [box(-150, -112, 0, 5, 212, 222)]
    n = 8
    for i in range(n):  # まるい屋根を、細い箱にする
        a, b = 211 + 12 * i / n, 211 + 12 * (i + 1) / n
        out.append(box(-151, -111, 4.9, 5 + 2.2 * math.sin(math.pi * (i + 0.5) / n), a, b))
    return out


def market():
    out = [box(21, 35, 0, 4, 6, 14), box(20.2, 35.8, 4, 4.2, 5.2, 14.8)]
    n = 4  # 屋根（棟は x の向き）を、段の箱にする
    for i in range(n):
        half = 4.8 * (1 - (i + 0.5) / n)
        out.append(box(20.2, 35.8, 4 + 2.2 * i / n, 4 + 2.2 * (i + 1) / n, 10 - half, 10 + half))
    return out


# ---- 作り直した部品（real_tower_kit.py・real_dome_kit.py・real_station_kit.py）。m で書き、最後に 1/13 の studs にする。x・z は Blender の x・y ----
KIT = (1 / 13) / 0.28
KIT_FBX = {"seatower_b": "seatower_b.fbx", "dome_b": "dome_b.fbx", "station_b": "station_b.fbx", "porttower_b": "porttower_b.fbx", "one_b": "one_b.fbx",
           "twin_b": "twin_b.fbx", "mall_b": "mall_b.fbx",
           **{k: k + ".fbx" for k in ("museum_b", "market_b", "yagura_b", "canal_b", "pagoda_b", "terminal_b", "ctower_b", "ukimido_b", "redbrick_b")}}


def to_studs(shapes):
    def scale(v):
        return [scale(q) for q in v] if isinstance(v, list) else round(v * KIT, 4)

    return [{k: (v if k in ("k", "yaw") else scale(v)) for k, v in s.items()} for s in shapes]


def tower_b():
    def tri(side, y0, y1):  # 正三角形（とがった角の 1 つが z の大きい側）
        r = side / math.sqrt(3)
        return prism(0, r / 4, y0, y1, side / 2, r * 1.5, 180)

    return [box(-25, 25, 0, 1.2, -22, 22), box(-20, 20, 1.2, 8.6, -17, 17), box(-22, 22, 8.6, 10, -19, 19), box(-7, 7, 5, 5.6, -21.5, -16.9),
            tri(26.0, 9.8, 114), tri(31.0, 113.9, 126.6), tri(22.0, 126.5, 136), tri(20.0, 136, 146.7), tri(10.5, 146.6, 150.5)]


def dome_b():
    r, top, eave, panel, wall, front = 106.0, 83.96, 45.0, 4.0, 103.5, -90.0
    rise = top - 0.7 - (eave + 1.5 + 2 * panel)
    ball = (r * r + rise * rise) / (2 * rise)

    def height(t, level):  # real_dome_kit.py の roof_at と同じ高さ
        q = r * t
        return eave + 1.5 + level * panel + rise - (ball - math.sqrt(ball * ball - q * q))

    out = [cyl(0, 0, 0, 8, 249.6), cyl(0, 0, 8, eave - 2, 2 * wall), cyl(0, 0, eave - 2.1, eave + 0.8, 216.4), cyl(0, 0, eave + 0.8, eave + 2, 213.6),
           cyl(0, 0, 60, height(0, 1), 4)]  # 最後は、板が集まるまん中の小さなすき間をうめる
    # 屋根: 輪ごとに、中心から外へ向かうななめの板をならべる（上の面 = 見た目の面）。つなぎ目の曲がりは、輪ごとに板を回して合わせる
    # 置く部品をへらすために、8 つの輪（111 枚）→ 7 つの輪（90 枚）にした。22 通りをくらべて、見た目との差があまりふえない分け方を選んだ（計画の 32 章）
    edges, chunks = (0.0, 0.18, 0.35, 0.51, 0.66, 0.79, 0.9, 1.0), (3, 3, 4, 4, 5, 5, 6)
    for level in range(3):
        start = front + 60.0 + 120.0 * level
        for k, n in enumerate(chunks):
            t0, t1 = max(edges[k], 0.005), edges[k + 1]
            turn = 30.0 * math.sin(math.pi * (t0 + t1) / 2)
            for m in range(n):
                a = math.radians(start + turn + 120.0 * (m + 0.5) / n)
                # 板の内がわのはしはまっすぐなので、角が内がわの輪にとどくまで、同じかたむきでのばす（のばさないと、輪の間に穴があく）
                inner = t0 * math.cos(math.radians(60.0 / n))
                slope = (height(t1, level) - height(t0, level)) / (t1 - t0)
                q = lambda t: (r * t * math.cos(a), height(t1, level) - slope * (t1 - t), r * t * math.sin(a))
                out.append(ramp(q(inner), q(t1), 2 * r * t1 * math.tan(math.radians(60.0 / n)), 8.0))
    for b in range(5):  # 正面の 3 階のガラスと、いちばん上の床
        deg = front - 30 + 60.0 * (b + 0.5) / 5
        for r0, r1, y0, y1 in ((102.5, 107.7, 8, 28), (102.5, 110.5, 28, 29)):
            rm, half, side = (r0 + r1) / 2, (r1 - r0) / 2, r1 * math.tan(math.radians(6.1))
            x, z = rm * math.cos(math.radians(deg)), rm * math.sin(math.radians(deg))
            out.append(box(x - half, x + half, y0, y1, z - side, z + side, deg))
    out.append(ramp((0, 0, -143.5), (0, 7.8, -124.5), 34, 3.0))
    for s in (-1, 1):
        out += [box(s * 17.6 - 0.7, s * 17.6 + 0.7, 0, 9, -132, -120), box(s * 17.6 - 0.7, s * 17.6 + 0.7, 0, 4.6, -143.7, -131.9)]
    return out


def one_b():
    """作り直した天神の大きなビル。格子は、太い柱の面まで（0.85 m）。ロビーの白い柱・入口・緑には、当たりを作らない"""
    return [box(-50, 50, 0, 10.4, 0, 70), box(-50.85, 50.85, 10.4, 27.2, -0.85, 70.85), box(-48.4, 48.4, 27.2, 38.8, 7, 68.4),
            box(-50.85, 50.85, 38.8, 84.3, -0.85, 70.85), box(-45.5, 45.5, 84.3, 92, 4.5, 65.5), box(-51.6, 51.6, 92, 92.9, -1.6, 71.6),
            box(-24, 24, 92.8, 97, 20, 50)]


def museum_b():
    """作り直した博物館。柱・銅像・木・ピラミッドには、当たりを作らない。広場（高さ 0.25 studs）は、そのまま上がれる"""
    return [box(-60, 60, 0, 20.6, 0, 80), box(-30, 30, 20.6, 24.2, 12, 62), box(-9, 9, 24.2, 25.6, 30, 48), box(-20, 20, 0, 15, -12, 0),
            box(-22, 22, 15, 16.4, -20, 0.5), box(-32, 32, 9.6, 19.2, 79.5, 87), box(-24, 24, 0, 0.9, -20, -12)]


def market_b():
    """作り直した魚市場と市場会館。屋根（棟は x の向き）は 3 段の箱。柱・箱の山・トラック・アンテナには、当たりを作らない"""
    roof = [box(-56.5, 46.5, 9 + 4 * k / 3, 9 + 4 * (k + 1) / 3, 24 - 24 * (1 - (k + 0.5) / 3), 24 + 24 * (1 - (k + 0.5) / 3)) for k in range(3)]
    return [box(-55, 45, 0, 9, 0, 48), *roof, box(-55, 45, 5.6, 6.2, -9, 0.2), box(52, 74, 0, 51.8, 8, 30), box(58, 68, 51.8, 54.8, 15, 25), box(44.8, 52.2, 5, 8.6, 16, 22)]


def mall_b():
    """作り直した商業施設。大きな階段と車の坂は、坂の板にする（歩いて屋上まで上がれる）。屋上のふち・木・車・手すりには、当たりを作らない"""
    return [box(-75, 75, 0, 11, 0, 90), box(-75, 75, 11, 16.5, 14, 90), box(-59, 75, 16.5, 22, 28, 90),
            box(-12, 12, 0, 22, -2, 30), ramp((0, 22.6, -2), (0, 26, 30), 24, 1.0),
            ramp((-66, 0, -24), (-66, 11, 0), 18, 1.5), ramp((79, 0, 8), (79, 11, 49), 8, 1.5), ramp((79, 11, 49), (79, 22, 90), 8, 1.5),
            box(-97, -75, 5, 5.5, 30, 44)]


def twin_b():
    """作り直した 2 つならんだ塔。ななめの壁は、塔 1 つを 4 段の箱にする（壁との差は、計算で 0.21 studs まで）。柱・フィン・木・広場には、当たりを作らない"""
    low, eave, top, n, out = 14.0, 110.6, 110.8, 4, []
    for side, a0, b0, a1, b1 in ((-1, 4.0, 44.0, 1.0, 38.0), (1, 8.0, 48.0, 14.0, 51.0)):  # real_station_kit.py の TWINS と同じ
        x0, x1 = (3.0, 39.0) if side > 0 else (-39.0, -3.0)
        for k in range(n):
            f = (k + 0.5) / n
            z0, z1 = low + (eave - low) * k / n, low + (eave - low) * (k + 1) / n
            out.append(box(x0, x1, z0, z1, a0 + (a1 - a0) * f, b0 + (b1 - b0) * f))
        out += [box(x0, x1, 0, low, a0 + 4, b0 - 4), box(x0 - 0.6, x1 + 0.6, top - 0.9, top, a1 - 0.6, b1 + 0.6)]
    return out + [box(-3.4, 3.4, 0, 106, 18, 34), box(4.4, 37.6, 0, 9.2, -0.6, 13),
                  box(-36, -8, 0, 3.6, 40.5, 50), box(-36, -8, 0, 7.2, 40.4, 46), box(8, 36, 0, 3.6, 44.5, 54)]


def porttower_b():
    """作り直した港のタワー。鉄骨 1 本ずつではなく、太さに合わせた 4 段の円柱。アンテナと入口のひさしには、当たりを作らない"""
    out = [box(-14, 14, 0, 0.8, -13, 13), box(-11, 11, 0.8, 6.6, -10, 10), box(-12.4, 12.4, 6.6, 7.8, -11.4, 11.4)]
    z0, z1, n = 7.8, 65.4, 4
    for k in range(n):
        a = (k + 0.5) / n
        out.append(cyl(0, 0, z0 + (z1 - z0) * k / n, z0 + (z1 - z0) * (k + 1) / n, 2 * 0.95 * (4.1 + 5.1 * (1 - a) ** 1.5)))
    return out + [cyl(0, 0, 65.4, 69, 13), cyl(0, 0, 68.9, 75, 17.8), cyl(0, 0, 75, 78.7, 13.2), cyl(0, 0, 78.7, 80.2, 7.6)]


def station_b():
    """作り直した駅。柱・手すり・木・鳥居・屋上のふちには、当たりを作らない。数字は real_station_kit.py と同じ"""
    eave, row = 53.8, 53.8 / 5
    out = [box(-120, -22, 0, eave, 0, 50), box(-22, 22, 0, eave, 2, 50), box(22, 120, 0, eave, 0, 50), box(16, 119.4, 0, eave, 50, 110),
           box(-23.4, -20.8, 0, eave + 1.2, -2.6, 2.4), box(20.8, 23.4, 0, eave + 1.2, -2.6, 2.4), box(-21, 21, eave - 2.4, eave + 1.0, -2.4, 2.3),
           box(96.1, 107.9, row - 0.4, 4 * row + 0.8, -2.7, 0.3), box(-5.5, 5.5, 19.5, 30.5, 0.1, 2.2),
           box(-20, 20, eave - 0.1, eave + 1.2, 8, 42), box(36, 84, eave - 0.1, 60, 14, 40), box(92, 108, eave - 0.1, eave + 3.1, 16, 34)]
    # 波の大屋根: 低い所と高い所を結ぶ、片側 4 枚のななめの板（波とのちがいは、計算で 0.06 studs より小さい）
    top = lambda x: 20.5 + 1.0 - math.cos(2 * math.pi * (abs(x) - 12.0) / 50.0) + 0.9
    for side in (-1, 1):
        for k in range(4):
            a, b = side * (12.0 + 25.0 * k), side * (37.0 + 25.0 * k)
            out.append(ramp((a, top(a), -6.3), (b, top(b), -6.3), 13.4, 0.9))
    return out


def canal():
    out = []
    for x0, x1, z0, z1, h in ((-136, -126, 46, 56, 8), (-126, -114, 47, 55, 6), (-138, -128, 65, 74, 7), (-126, -114, 65, 73, 5)):
        out += [box(x0, x1, 0, h, z0, z1), cyl((x0 + x1) / 2, z1 if z1 < 60 else z0, 0, h, (x1 - x0) * 0.64)]  # 運河の側の、まるい所
    return out


SHAPES = {
    "seatower": [box(125, 139, 0, 1.5, 19.5, 32.5), box(127, 137, 1.5, 3.2, 21.5, 30.5), prism(132, 26, 3.2, 30, 3.25, 6.5),
                 prism(132, 26, 23, 25.6, 3.6, 7.2), prism(132, 26, 30, 33, 2, 4)],
    "dome": dome(),
    "mall": mall(),
    "museum": [box(92, 112, 0, 4.5, 20, 30), box(91.6, 112.4, 4.5, 5, 19.2, 30.4)],
    "porttower": [cyl(-32, 12, 0, 1, 6.4), cyl(-32, 12, 1, 6, 3.6), cyl(-32, 12, 6, 11, 3.0), cyl(-32, 12, 11, 16, 2.4),
                  cyl(-32, 12, 16.4, 18.2, 5.2), cyl(-32, 12, 18.2, 18.7, 4.4), cyl(-32, 12, 18.7, 19.2, 3.0)],
    "market": market(),
    "station": [],  # メッシュの外形から、下で作る（建物は L 字なのに、今の街の当たりは外わく 1 つの箱）
    "one": [box(-29, -5.5, 0, 26, 76, 92.5), box(-30.2, -4.3, 26.6, 27.2, 74.8, 93.7)],
    "twin": [box(44, 52, 0, 30, 110, 118), box(44.6, 51.4, 30, 31.6, 110.6, 117.4),
             box(53, 61, 0, 27, 113, 121), box(53.6, 60.4, 27, 28.6, 113.6, 120.4)],
    "canal": canal(),
    "yagura": [box(59, 65, 5, 7.4, 119.5, 126.5), box(58, 66, 7.4, 7.9, 118.5, 127.5), box(58.9, 65.1, 7.9, 8.4, 119.4, 126.6),
               box(59.9, 64.1, 8.3, 9.9, 120.4, 125.6), box(59, 65, 9.9, 10.5, 119.5, 126.5), box(60, 64, 10.5, 11.1, 120.2, 125.8),
               box(61, 63, 11.1, 11.7, 120.9, 125.1)],
    "terminal": terminal(),
    "ctower": [cyl(-104, 216, 0, 12, 2.6), cyl(-104, 216, 12, 14, 4.4), cyl(-104, 216, 14, 14.4, 5.2)],
    # お寺の塔は、戦いの足場にしない。今の街と同じで、下の箱だけぶつかる
    "pagoda": [box(-86.5, -81.5, 0, 2.2, 83.5, 88.5)],
    "seatower_b": to_studs(tower_b()),
    "dome_b": to_studs(dome_b()),
    "station_b": to_studs(station_b()),
    "porttower_b": to_studs(porttower_b()),
    "one_b": to_studs(one_b()),
    "twin_b": to_studs(twin_b()),
    "mall_b": to_studs(mall_b()),
    "museum_b": to_studs(museum_b()),
    "market_b": to_studs(market_b()),
    # ここから下は、はじめから studs の数（それぞれの PR の、当たりの案）
    # やぐら: 石垣・石段・1 階・2 階・上の屋根。土べいと松には、当たりを作らない
    "yagura_b": [box(-6.045, 6.045, 0, 1.92, -6.455, 6.455), ramp((1.645, 0, -9.64), (1.645, 1.92, -6.46), 1.65, 0.4),
                 box(-4.64, -1.4, 1.92, 2.94, 1.955, 4.645), box(-4.105, -1.935, 2.94, 3.93, 2.49, 4.11), box(-4.45, -1.59, 3.92, 4.29, 2.145, 4.455)],
    # 運河のまち: 西・東の上の段と、奥のホテル。運河に近い下の段・水・舞台・橋には、当たりを作らない（docs/proposals/real_hakata_2026-12-01）
    "canal_b": [box(-13.736, -7.221, 0, 7.555, 1.099, 53.846), box(6.551, 13.736, 0, 6.044, 1.099, 53.846), box(-14.286, 14.286, 0, 13.187, 56.044, 59.341)],
    # 浮見堂と橋: 島・お堂の床・屋根と上の箱・橋の坂 2 つ・向こう岸の台。柱・らんかん・柳には、当たりを作らない
    "ukimido_b": [cyl(0, 0, 0, 0.165, 7.4), box(-1.265, 1.265, 0, 0.415, -1.265, 1.265), box(-1.455, 1.455, 1.18, 1.28, -1.455, 1.455),
                  box(-0.6, 0.6, 1.28, 1.88, -0.6, 0.6), ramp((0, 0.165, -3.63), (0, 0.6, -7.03), 0.99, 0.1),
                  ramp((0, 0.6, -7.03), (0, 0.165, -10.44), 0.99, 0.1), box(-1.65, 1.65, 0, 0.165, -12.09, -10.22)],
    # 赤れんがの館: 本体・屋根 2 段・塔・ドーム。えんとつ・屋根窓・入口には、当たりを作らない
    "redbrick_b": [box(-3.02, 3.02, 0, 2.8, -1.785, 1.785), box(-3.02, 3.02, 2.8, 3.5, -1.785, 1.785), box(-1.95, 1.95, 3.5, 4.18, -0.8, 0.8),
                   box(-3.1, -1.59, 0, 3.57, -1.87, -0.36), cyl(-2.345, -1.115, 3.57, 4.7, 1.2)],
    "pagoda_b": [box(-1.374, 1.374, 0, 0.33, -1.374, 1.374)],  # お寺の塔は、戦いの足場にしない
    "terminal_b": [box(-20.604, 20.604, 0, 4.945, 0, 13.187), box(-21.703, 21.703, 4.945, 5.907, -2.747, 14.835)],  # 車の高架と搭乗橋には、当たりを作らない
    "ctower_b": [box(-3.846, 3.846, 0, 2.747, -2.747, 2.747), cyl(0, 0, 2.747, 21.154, 3.297), cyl(0, 0, 22.253, 24.451, 5.0)],
}
PARTS = {"porttower": ["tower"], "one": ["tl_OneBldg"], "twin": ["tl_DaimyoGC_A", "tl_DaimyoGC_B"], "canal": ["canal1", "canal2", "canal3", "canal4"]}


def top_of(shapes, x, z):
    """当たりの、上から見た面の高さ（なければ None）"""
    best = None
    for s in shapes:
        y = None
        if s["k"] == "box":
            cx, cz = sum(s["x"]) / 2, sum(s["z"]) / 2
            a = math.radians(s["yaw"])
            dx, dz = x - cx, z - cz
            u, v = dx * math.cos(a) + dz * math.sin(a), -dx * math.sin(a) + dz * math.cos(a)
            if abs(u) <= (s["x"][1] - s["x"][0]) / 2 and abs(v) <= (s["z"][1] - s["z"][0]) / 2:
                y = s["y"][1]
        elif s["k"] == "cyl":
            if math.hypot(x - s["at"][0], z - s["at"][1]) <= s["d"] / 2:
                y = s["y"][1]
        elif s["k"] == "prism":
            sign = -1 if s.get("yaw") == 180 else 1
            t = sign * (z - s["at"][1]) / s["depth"] + 0.5
            if 0 <= t <= 1 and abs(x - s["at"][0]) <= s["half"] * t:
                y = s["y"][1]
        else:
            a, b = s["a"], s["b"]
            lx, lz = b[0] - a[0], b[2] - a[2]
            n = math.hypot(lx, lz)
            t = ((x - a[0]) * lx + (z - a[2]) * lz) / (n * n)
            side = abs((x - a[0]) * -lz + (z - a[2]) * lx) / n
            if 0 <= t <= 1 and side <= s["w"] / 2:
                y = a[1] + (b[1] - a[1]) * t
        if y is not None and (best is None or y > best):
            best = y
    return best


groups = {}
for group in SHAPES:
    if group != "pagoda" and group not in KIT_FBX:
        for part in PARTS.get(group, [group]):
            groups["Brk_" + part] = group
triangles = {g: ([], []) for g in SHAPES}
for fbx in ("town_breakables.fbx", "town_breakablesbaked.fbx", "town_landmarks.fbx"):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(MESHES, fbx))
    new = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    marker = next(o for o in new if o.name.startswith("Origin_Marker"))
    corners = [marker.matrix_world @ v.co for v in marker.data.vertices]
    origin = sum(corners, Vector()) / len(corners)
    size = max(v.x for v in corners) - min(v.x for v in corners)
    scale = 0.2 / size  # 目印は 0.2 studs の箱
    for o in new:
        name = o.name.split(".")[0]
        key = name.rsplit("_", 1)[0]
        for tail in ("_Glass", "_Lk", "_Lm"):
            key = key[: -len(tail)] if key.endswith(tail) else key
        group = groups.get(key, "pagoda" if key == "Landmark_Plaza" else None)
        if not group:
            continue
        verts, faces = triangles[group]
        n = len(verts)
        verts += [(o.matrix_world @ v.co - origin) * scale for v in o.data.vertices]
        faces += [tuple(n + i for i in p.vertices) for p in o.data.polygons]
    print("FBX", fbx, "scale %.4f" % scale)

for group, fbx in KIT_FBX.items():  # 作り直した部品（基準点が原点・目印なし。座標は Blender のまま）
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(ROOT, "assets", "meshes", "real_block", fbx))
    o = next(q for q in bpy.data.objects if q not in before and q.type == "MESH")
    triangles[group] = ([(o.matrix_world @ v.co) * 100 for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons])

# Blender の向き → 街の座標。どの向きでも、当たりの外わくといちばん合うものを使う
SIGNS = [(sx, sy) for sx in (1, -1) for sy in (1, -1)]


def centre(shapes):
    xs, zs = [], []
    for s in shapes:
        if s["k"] == "box":
            xs += s["x"]
            zs += s["z"]
    return (min(xs) + max(xs)) / 2, (min(zs) + max(zs)) / 2


vs = triangles["museum"][0]
mx, mz = centre(SHAPES["museum"])
vx, vy = (min(v.x for v in vs) + max(v.x for v in vs)) / 2, (min(v.y for v in vs) + max(v.y for v in vs)) / 2
sx, sy = min(SIGNS, key=lambda q: abs(q[0] * vx - mx) + abs(q[1] * vy - mz))
print("AXES town x = %+d * X, town z = %+d * Y, error %.2f" % (sx, sy, abs(sx * vx - mx) + abs(sy * vy - mz)))
assert abs(sx * vx - mx) + abs(sy * vy - mz) < 0.5, "向きが分からない"



def station():
    """駅: 高さ 14 より上の面がある所を、z の 1 stud ごとの帯にして、はしが同じ帯をまとめる。屋上は 15.06"""
    verts, faces = triangles["station"]
    verts = [Vector((sx * v.x, sy * v.y, v.z)) for v in verts]
    tree = BVHTree.FromPolygons(verts, faces)
    strips = []
    for i in range(65):
        z, xs = 74.28 + i + 0.5, []
        for k in range(301):
            x = -162 + k * 0.1
            hit = tree.ray_cast(Vector((x, z, 100)), Vector((0, 0, -1)))[0]
            if hit is not None and hit.z > 14:
                xs.append(x)
        if not xs:
            continue
        a, b = round(min(xs), 2), round(max(xs), 2)
        z1 = min(z + 0.5, 139.01)
        if strips and abs(strips[-1][0] - a) <= 0.3 and abs(strips[-1][1] - b) <= 0.3 and abs(strips[-1][3] - (z - 0.5)) < 1e-6:
            strips[-1][3] = z1
        else:
            strips.append([a, b, z - 0.5, z1])
    out = [box(a, b, 0, 15.06, round(z0, 2), round(z1, 2)) for a, b, z0, z1 in strips]
    return out + [box(-132.09, -128.59, 5.6, 5.95, 80, 133)]  # 正面のひさし（下は歩ける）


SHAPES["station"] = station()
json.dump(SHAPES, open(OUT, "w", encoding="utf-8", newline="\n"), separators=(",", ":"))
for group, shapes in SHAPES.items():
    verts, faces = triangles[group]
    if group not in KIT_FBX:
        verts = [Vector((sx * v.x, sy * v.y, v.z)) for v in verts]
    tree = BVHTree.FromPolygons(verts, faces)
    x0, x1 = min(v.x for v in verts), max(v.x for v in verts)
    z0, z1 = min(v.y for v in verts), max(v.y for v in verts)
    diffs, only_look, only_hit, total = [], [], [], 0
    x = math.floor(x0) - 0.5
    while x < x1 + 1:
        z = math.floor(z0) - 0.5
        while z < z1 + 1:
            hit = tree.ray_cast(Vector((x, z, 100)), Vector((0, 0, -1)))[0]
            look, col = (hit.z if hit is not None else None), top_of(shapes, x, z)
            if look is not None or col is not None:
                total += 1
            if look is not None and col is not None:
                diffs.append((col - look, x, z, look, col))
            elif look is not None and look > 0.5:
                only_look.append((round(look, 1), x, z))
            elif col is not None:
                only_hit.append((round(col, 1), x, z))
            z += 1
        x += 1
    near = sum(1 for d in diffs if abs(d[0]) <= 0.6)
    high = sorted(d for d in diffs if d[0] > 0.6)[::-1]
    low = sorted(d for d in diffs if d[0] < -0.6)
    print("CHECK %-9s shapes %2d points %4d near %4d | 当たりが高い %3d | 当たりが低い %3d | 見た目だけ %3d | 当たりだけ %3d" % (
        group, len(shapes), total, near, len(high), len(low), len(only_look), len(only_hit)))
    fmt = lambda d: "(%.1f,%.1f look %.1f hit %.1f)" % (d[1], d[2], d[3], d[4])
    if group in KIT_FBX:
        print("   差の内わけ（当たり - 見た目・studs）:", {lab: sum(1 for d in diffs if lo_ <= d[0] < hi_) for lab, lo_, hi_ in (
            ("-3 より低い", -99, -3), ("-3〜-1", -3, -1), ("-1〜-0.6", -1, -0.6), ("0.6〜1.2", 0.6, 1.2), ("1.2〜3", 1.2, 3), ("3 より高い", 3, 99))})
    if high:
        print("   高い:", " ".join(fmt(d) for d in high[:4]))
    if low:
        print("   低い:", " ".join(fmt(d) for d in low[:4]))
    if only_look:
        print("   見た目だけ:", sorted(only_look, reverse=True)[:5])
    if only_hit:
        print("   当たりだけ:", sorted(only_hit, reverse=True)[:5])
print("WROTE", os.path.relpath(OUT, ROOT), os.path.getsize(OUT))
