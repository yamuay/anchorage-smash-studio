"""TOWN-009: 国土交通省 PLATEAU の道路の面から、車道・歩道・縁石・中央の線を計算して、Blender が読む表に書き出す。

使い方: python assets/blender/gen_streets.py tenjin
  → assets/design/streets_tenjin.json（三角形の表）と assets/design/streets_tenjin_preview.png（上から見た確かめ用）

考え方:
- PLATEAU の道路の面（assets/design/tenjin_plateau.json の roads）を 1 つにまとめ、ふちから SIDEWALK だけ内側を車道、外側を歩道にする。
- 細すぎる車道（幅 MIN_CARRIAGE 未満）は車道にしない（歩行者の通り＝ぜんぶ歩道）。
- 中央の線: 車道の中心の線（ボロノイの辺のうち、ふちから CENTER_MIN 以上はなれた所）を、点線にする。
- 横断歩道: 地区ごとに手で置いた点（CROSSWALKS）で、道をよこぎる車道の幅いっぱいに、しまを置く。
座標は街の座標（x = 扉を出て右が＋・z = 扉から前へが＋・studs）。shapely 2.1 以上が要る（Blender の Python には無いので、ふつうの Python で実行）。
"""
import json
import math
import os
import random
import sys

import shapely
from shapely.geometry import LineString, MultiLineString, Point, Polygon
from shapely.ops import linemerge, unary_union

ROOT = os.path.dirname(os.path.abspath(__file__))
DESIGN = os.path.normpath(os.path.join(ROOT, "..", "design"))
SOURCES = {"tenjin": "tenjin_plateau.json", "hakata": "plateau_hakata.json", "momochi": "plateau_momochi.json"}

SIDEWALK = 1.3  # 歩道の幅（studs）
MIN_CARRIAGE = 2.6  # これより細い車道は作らない
CENTER_MIN = 1.9  # 中央の線を引く車道の、ふちからの距離の下限（＝幅 3.8 以上の車道だけ）
DASH, GAP = 1.4, 1.1  # 中央の点線
LAMP_IN, LAMP_STEP = 0.7, 11.0  # 街灯: 車道のふちから歩道の側へ・間かく（studs）
CELL_ASPHALT, CELL_PAVING = 8.0, 4.0  # 質感の画像 1 枚ぶんの大きさ（studs）。アスファルトと、歩道のしき石
# 横断歩道（地区ごとに手で置く）: (x, z, 道の向き "ns" = z に沿う道・"ew" = x に沿う道)。その点をとおり、道をよこぎる車道の幅いっぱいに置く。
# 天神は、大通り（南北）と東西の通りの交差点の 4 つの方向（Studio と上からの画像で位置を合わせた）
CROSSWALKS = {
    "tenjin": [(1.5, 78.6, "ns"), (1.0, 66.6, "ns"), (-6.2, 72.8, "ew"), (9.2, 72.8, "ew")],
    # 博多: 大通り（南北・x ≒ -110）と東西の通り（z ≒ 118）の T 字路の 3 方向と、駅前の広い交差点の北の入口
    "hakata": [(-110.0, 122.0, "ns"), (-110.0, 113.8, "ns"), (-103.8, 117.8, "ew"), (-110.0, 100.5, "ns")],
}
# 中央の点線を引かない所（地区ごとの多角形）。博多の駅前の広い交差点（バスとタクシーが回る所）は、点線が放射状になって変なので引かない
NO_DASH = {
    "hakata": [(-134.0, 73.0), (-85.0, 73.0), (-85.0, 99.0), (-134.0, 99.0)],
}
CROSS_DEPTH = 1.8  # 横断歩道の、道の向きの長さ
STRIPE, STRIPE_GAP = 0.4, 0.4  # しまの幅とすき間


def tri_polys(geom):
    """多角形（穴あり・複数）を三角形の列に。各三角形は [(x, z), ...] の 3 点"""
    out = []
    if geom.is_empty:
        return out
    tris = shapely.constrained_delaunay_triangles(geom)
    for t in getattr(tris, "geoms", [tris]):
        if t.is_empty:
            continue
        if geom.buffer(1e-6).contains(t.representative_point()):
            out.append([tuple(round(c, 3) for c in p) for p in list(t.exterior.coords)[:3]])
    return out


def grid_tris(geom, cell):
    """多角形を cell × cell の升目で切り、升目ごとに三角形にする。各三角形 = [[x, z, s, t] × 3]（s・t = 升目の中の 0〜1 の位置。
    質感の画像は、升目 1 つに 1 枚ぴったり貼る＝画像をくり返さなくても、つなぎ目がそろう）"""
    out = []
    if geom.is_empty:
        return out
    x0, z0, x1, z1 = geom.bounds
    i0, i1 = int(math.floor(x0 / cell)), int(math.ceil(x1 / cell))
    k0, k1 = int(math.floor(z0 / cell)), int(math.ceil(z1 / cell))
    for i in range(i0, i1):
        for k in range(k0, k1):
            sq = shapely.box(i * cell, k * cell, (i + 1) * cell, (k + 1) * cell)
            piece = geom.intersection(sq)
            if piece.is_empty or piece.area < 1e-4:
                continue
            for poly in getattr(piece, "geoms", [piece]):
                if poly.geom_type != "Polygon":
                    continue
                for t in tri_polys(poly):
                    out.append([[x, z, round((x - i * cell) / cell, 4), round((z - k * cell) / cell, 4)] for x, z in t])
    return out


def center_lines(carriage):
    """車道の中心の線（おおよそ）。ふちを細かく点にして、ボロノイの辺のうち、中の深い所だけ残す"""
    pts = []
    for poly in getattr(carriage, "geoms", [carriage]):
        for ring in [poly.exterior] + list(poly.interiors):
            n = max(4, int(ring.length / 0.6))
            pts += [ring.interpolate(i / n, normalized=True) for i in range(n)]
    edges = shapely.voronoi_polygons(shapely.MultiPoint(pts), only_edges=True)
    deep = carriage.buffer(-CENTER_MIN)
    keep = [e for e in getattr(edges, "geoms", [edges]) if deep.contains(e)]
    merged = linemerge(keep) if keep else MultiLineString()
    lines = [g for g in getattr(merged, "geoms", [merged]) if not g.is_empty and g.length > 6.0]
    return [l.simplify(0.25) for l in lines]


def dashes(line):
    out = []
    d = 0.5
    while d + DASH < line.length:
        a, b = line.interpolate(d), line.interpolate(d + DASH)
        out.append(((round(a.x, 3), round(a.y, 3)), (round(b.x, 3), round(b.y, 3))))
        d += DASH + GAP
    return out


def crosswalks_manual(carriage, spots):
    """手で置いた点から、道をよこぎる車道の幅を求め、しまの四角を作る。戻り値 = [[(x, z) × 4], ...]（しま 1 本ずつ）"""
    out = []
    for x, z, along in spots:
        tx, tz = (0.0, 1.0) if along == "ns" else (1.0, 0.0)  # 道の向き
        nx, nz = -tz, tx  # 道をよこぎる向き
        line = LineString([(x - nx * 40, z - nz * 40), (x + nx * 40, z + nz * 40)])
        cut = line.intersection(carriage)
        segs = [g for g in getattr(cut, "geoms", [cut]) if g.geom_type == "LineString" and g.distance(Point(x, z)) < 0.01]
        if not segs:
            continue
        seg = segs[0]
        a, b = seg.coords[0], seg.coords[-1]
        length = math.hypot(b[0] - a[0], b[1] - a[1])
        n = int((length - 0.4) / (STRIPE + STRIPE_GAP))
        ux, uz = (b[0] - a[0]) / length, (b[1] - a[1]) / length
        start = (length - (n * (STRIPE + STRIPE_GAP) - STRIPE_GAP)) / 2
        for k in range(n):
            s0 = start + k * (STRIPE + STRIPE_GAP)
            s1 = s0 + STRIPE
            p0 = (a[0] + ux * s0, a[1] + uz * s0)
            p1 = (a[0] + ux * s1, a[1] + uz * s1)
            h = CROSS_DEPTH / 2
            out.append([(round(p0[0] - tx * h, 3), round(p0[1] - tz * h, 3)), (round(p1[0] - tx * h, 3), round(p1[1] - tz * h, 3)),
                        (round(p1[0] + tx * h, 3), round(p1[1] + tz * h, 3)), (round(p0[0] + tx * h, 3), round(p0[1] + tz * h, 3))])
    return out


def street_lamps(carriage, avoid):
    """車道のふちから LAMP_IN だけ歩道の側に、LAMP_STEP ごとに街灯を置く（交差点の近く＝avoid の中は置かない）。戻り値 = [(x, z)]"""
    out = []
    for poly in getattr(carriage, "geoms", [carriage]):
        for ring in [poly.exterior] + list(poly.interiors):
            outer = LineString(ring.coords).parallel_offset(LAMP_IN, "left", join_style=2)
            for side in (outer, LineString(ring.coords).parallel_offset(LAMP_IN, "right", join_style=2)):
                for line in getattr(side, "geoms", [side]):
                    if line.is_empty:
                        continue
                    d = LAMP_STEP / 2
                    while d < line.length:
                        q = line.interpolate(d)
                        if not carriage.buffer(0.05).contains(q) and carriage.distance(q) < LAMP_IN + 0.1 and (avoid is None or not avoid.contains(q)):
                            if all(math.hypot(q.x - a, q.y - b) > LAMP_STEP * 0.6 for a, b in out):
                                out.append((round(q.x, 3), round(q.y, 3)))
                        d += LAMP_STEP
    return out


def signals(cw_spots, carriage):
    """横断歩道のはし（歩道に上がった所）に信号の柱を置く。戻り値 = [(x, z, 柱から車道へ向く nx, nz)]"""
    out = []
    for x, z, along in cw_spots:
        tx, tz = (0.0, 1.0) if along == "ns" else (1.0, 0.0)
        nx, nz = -tz, tx
        line = LineString([(x - nx * 40, z - nz * 40), (x + nx * 40, z + nz * 40)])
        cut = line.intersection(carriage)
        segs = [g for g in getattr(cut, "geoms", [cut]) if g.geom_type == "LineString" and g.distance(Point(x, z)) < 0.01]
        if not segs:
            continue
        a, b = segs[0].coords[0], segs[0].coords[-1]
        ln = math.hypot(b[0] - a[0], b[1] - a[1])
        ux, uz = (b[0] - a[0]) / ln, (b[1] - a[1]) / ln
        # 横断歩道から、車の来る向き（交差点の外）へ少しずらす
        for (px, pz), (dx, dz) in (((a[0] - ux * 0.7, a[1] - uz * 0.7), (ux, uz)), ((b[0] + ux * 0.7, b[1] + uz * 0.7), (-ux, -uz))):
            if all(math.hypot(px - q[0], pz - q[1]) > 2.0 for q in out):
                out.append((round(px, 3), round(pz, 3), round(dx, 4), round(dz, 4)))
    return out


# 屋根のある商店街（地区ごとに手で置く中心の線）。天神は、大通りの東の、歩行者だけの通り（PLATEAU の道路の面のボロノイの中心の線から取った）
ARCADES = {
    "tenjin": [(17.2, 125.8), (18.7, 109.4), (19.8, 106.2), (19.1, 103.8), (20.4, 77.4)],
}
ARCADE_STEP = 3.0  # 屋根の骨の間かく
SIGN_AREAS = ("tenjin",)  # 1 階の看板の帯を置く地区


def arcade(roads, line_pts):
    """中心の線を ARCADE_STEP ごとに区切り、その点の道の半分の幅（ふちまでの近さ）をつける。戻り値 = [[x, z, 半分の幅], ...]"""
    if not line_pts:
        return []
    line = LineString(line_pts)
    out = []
    n = max(2, int(line.length / ARCADE_STEP))
    for i in range(n + 1):
        q = line.interpolate(i / n, normalized=True)
        hw = max(1.2, min(2.6, roads.boundary.distance(q)))
        out.append([round(q.x, 3), round(q.y, 3), round(hw, 3)])
    return out


def shop_signs(roads, carriage, cw, arcade_line, rnd):
    """1 階の看板の帯（文字なし）: 建物のかべ（道路の面のふち）のうち、車道か商店街に近い所に、色の板をならべる。
    戻り値 = [[x, z, 道へ向く nx, nz, 幅, 色の番号, 種類（0 = 1 階の帯・1 = たての看板）], ...]"""
    out = []
    near_line = LineString(arcade_line) if arcade_line else None
    box = junction_boxes(cw).buffer(1.0) if cw else None
    for ring in [roads.exterior] + list(roads.interiors):
        d = 1.0
        k = 0
        while d < ring.length - 1.0:
            q = ring.interpolate(d)
            close = carriage.distance(q) < 3.2 or (near_line is not None and near_line.distance(q) < 3.0)
            x0, z0, x1, z1 = roads.bounds
            on_edge = min(q.x - x0, x1 - q.x, q.y - z0, z1 - q.y) < 0.8  # 範囲の切り口（建物ではない）
            p0, p1 = ring.interpolate(max(0, d - 1.4)), ring.interpolate(min(ring.length, d + 1.4))
            straight = abs(q.distance(p0) + q.distance(p1) - p0.distance(p1)) < 0.05  # かどでない
            if close and straight and not on_edge and (box is None or not box.contains(q)):
                a, b = ring.interpolate(max(0, d - 0.4)), ring.interpolate(min(ring.length, d + 0.4))
                tx, tz = b.x - a.x, b.y - a.y
                tl = math.hypot(tx, tz) or 1
                nx, nz = -tz / tl, tx / tl
                if not roads.buffer(0.01).contains(Point(q.x + nx * 0.3, q.y + nz * 0.3)):
                    nx, nz = -nx, -nz
                w = rnd.choice((2.2, 2.6, 3.0))
                # たての看板は、頭の上（高さ 5.4 から）につき出す。商店街の屋根の下には置かない
                vertical = k % 4 == 3 and (near_line is None or near_line.distance(q) > 3.5)
                out.append([round(q.x, 3), round(q.y, 3), round(nx, 4), round(nz, 4), w, rnd.randrange(8), 1 if vertical else 0])
                k += 1
                d += w + 0.5
            else:
                d += 1.0
    return out


def junction_boxes(cw):
    """横断歩道のしまを、交差点ごとにまとめた多角形（近いしまどうしをまとめ、それぞれの外わく）。交差点が 2 つ以上あっても、間の道をふくめない"""
    if not cw:
        return None
    u = unary_union([Polygon(q).buffer(4.0) for q in cw])
    return unary_union([g.convex_hull.buffer(-3.7) for g in getattr(u, "geoms", [u])])


def keep_dashes(ds, carriage, cw, no_dash=None):
    """交差点の中（横断歩道でかこまれた所）と、車道のふちに近すぎる点線（道のはしの、枝分かれのくず）を外す"""
    box = junction_boxes(cw)
    if no_dash:
        nd = Polygon(no_dash)
        box = nd if box is None else box.union(nd)
    edge = carriage.boundary
    out = []
    for a, b in ds:
        mid = Point((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        if box is not None and box.buffer(0.3).contains(mid):
            continue
        if edge.distance(Point(a)) < 1.5 or edge.distance(Point(b)) < 1.5:
            continue
        out.append((a, b))
    return out


def main(area):
    src = json.load(open(os.path.join(DESIGN, SOURCES[area]), encoding="utf-8"))
    roads = unary_union([Polygon(r).buffer(0) for r in src["roads"]])
    carriage = roads.buffer(-SIDEWALK, join_style=2)
    carriage = carriage.buffer(-MIN_CARRIAGE / 2, join_style=2).buffer(MIN_CARRIAGE / 2, join_style=2).intersection(roads.buffer(-SIDEWALK + 0.01, join_style=2))
    carriage = unary_union([g for g in getattr(carriage, "geoms", [carriage]) if g.geom_type == "Polygon" and g.area > 15])
    sidewalk = roads.difference(carriage)
    lines = center_lines(carriage)
    cw = crosswalks_manual(carriage, CROSSWALKS.get(area, []))
    # 縁石: 車道のふちの線分ごとに、車道の内がわを向く向き (nx, nz) をつける
    curbs = []
    for poly in getattr(carriage, "geoms", [carriage]):
        for ring in [poly.exterior] + list(poly.interiors):
            cs = list(ring.simplify(0.05).coords)
            for (ax, az), (bx, bz) in zip(cs, cs[1:]):
                ln = math.hypot(bx - ax, bz - az)
                if ln < 1e-3:
                    continue
                nx, nz = -(bz - az) / ln, (bx - ax) / ln
                mx, mz = (ax + bx) / 2, (az + bz) / 2
                if not carriage.contains(Point(mx + nx * 0.05, mz + nz * 0.05)):
                    nx, nz = -nx, -nz
                curbs.append([round(ax, 3), round(az, 3), round(bx, 3), round(bz, 3), round(nx, 4), round(nz, 4)])
    data = {
        "_comment": "TOWN-009: assets/blender/gen_streets.py が PLATEAU の道路の面から計算した、車道・歩道（升目ごとの三角形 [x, z, s, t]）・縁石（車道のふちの線分 [ax, az, bx, bz, 車道の内がわの向き nx, nz]）・中央の点線・横断歩道のしま。街の座標（x, z）",
        "area": area,
        "params": {"sidewalk": SIDEWALK, "min_carriage": MIN_CARRIAGE, "center_min": CENTER_MIN},
        "carriage": grid_tris(carriage, CELL_ASPHALT),
        "sidewalk": grid_tris(sidewalk, CELL_PAVING),
        "curbs": curbs,
        "dashes": keep_dashes([d for l in lines for d in dashes(l)], carriage, cw, NO_DASH.get(area)),
        "crosswalks": cw,
        "lamps": street_lamps(carriage, junction_boxes(cw).buffer(2.5) if cw else None),
        "signals": signals(CROSSWALKS.get(area, []), carriage),
        "arcade": arcade(roads, ARCADES.get(area, [])),
        # 看板の帯は天神だけ（Grok の講評・仮説: 博多では「字の無い看板の列」をまねしない）
        "shop_signs": shop_signs(roads, carriage, cw, ARCADES.get(area, []), random.Random(20261126)) if area in SIGN_AREAS else [],
        "areas": {"roads": round(roads.area, 1), "carriage": round(carriage.area, 1), "sidewalk": round(sidewalk.area, 1)},
    }
    out = os.path.join(DESIGN, "streets_%s.json" % area)
    json.dump(data, open(out, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    preview(area, data, roads)
    print(area, data["areas"], "tris", len(data["carriage"]), len(data["sidewalk"]), "dashes", len(data["dashes"]), "crosswalks", len(cw), "curbs", len(curbs), "lamps", len(data["lamps"]), "signals", len(data["signals"]), "arcade", len(data["arcade"]), "shop_signs", len(data["shop_signs"]))


def preview(area, data, roads):
    from PIL import Image, ImageDraw
    x0, z0, x1, z1 = roads.bounds
    s = 8
    W, H = int((x1 - x0) * s) + 20, int((z1 - z0) * s) + 20
    img = Image.new("RGB", (W, H), (30, 30, 34))
    d = ImageDraw.Draw(img)

    def P(x, z):
        return (10 + (x - x0) * s, H - 10 - (z - z0) * s)
    for t in data["sidewalk"]:
        d.polygon([P(p[0], p[1]) for p in t], fill=(200, 196, 186), outline=(180, 176, 166))
    for t in data["carriage"]:
        d.polygon([P(p[0], p[1]) for p in t], fill=(90, 94, 102))
    for c in data["curbs"]:
        d.line([P(c[0], c[1]), P(c[2], c[3])], fill=(240, 240, 240), width=1)
    for a, b in data["dashes"]:
        d.line([P(*a), P(*b)], fill=(250, 250, 250), width=2)
    for q in data["crosswalks"]:
        d.polygon([P(*p) for p in q], fill=(250, 250, 250))
    for x, z in data["lamps"]:
        d.ellipse([P(x, z)[0] - 3, P(x, z)[1] - 3, P(x, z)[0] + 3, P(x, z)[1] + 3], fill=(255, 210, 80))
    for x, z, nx, nz, w, c, k in data["shop_signs"]:
        tx, tz = -nz, nx
        d.line([P(x - tx * w / 2, z - tz * w / 2), P(x + tx * w / 2, z + tz * w / 2)], fill=[(230, 60, 60), (250, 200, 50), (60, 140, 230), (60, 180, 100), (250, 140, 40), (240, 240, 240), (200, 80, 200), (40, 190, 200)][c], width=3)
    for x, z, hw in data["arcade"]:
        d.ellipse([P(x, z)[0] - hw * 8, P(x, z)[1] - hw * 8, P(x, z)[0] + hw * 8, P(x, z)[1] + hw * 8], outline=(120, 200, 255))
    for x, z, _, _ in data["signals"]:
        d.rectangle([P(x, z)[0] - 4, P(x, z)[1] - 4, P(x, z)[0] + 4, P(x, z)[1] + 4], fill=(60, 220, 120))
    img.save(os.path.join(DESIGN, "streets_%s_preview.png" % area))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "tenjin")
