"""TOWN-003: 国土交通省 PLATEAU（3D 都市モデル・福岡市 2024 年度・CityGML）の天神の建物を、街の座標に変換する。

出典: 3D都市モデル（Project PLATEAU）福岡市（2024年度）／国土交通省（https://www.geospatial.jp/ckan/dataset/plateau-40130-fukuoka-shi-2024）
      PLATEAU Site Policy に従い、出典を示して加工・利用している。

使い方（ふつうの Python・Blender は使わない）:
    python -I assets/blender/plateau_tenjin.py <CityGML のフォルダ> [--analyze]
    → assets/design/tenjin_plateau.json（見た目用の面）・src/shared/TenjinLayout.json の plateau（当たり用の箱）

座標: 天神交差点（渡辺通り × 明治通り）を街の座標 (0, 104) に置く。東 = x の −・南 = z の ＋（街の座標の約束）。
縮尺は水平・高さとも SCALE（97 m ≒ 26 studs）。道の向きが街の軸にそろうよう、ROTATE 度まわす。
"""
import json
import math
import os
import sys
import xml.etree.ElementTree as ET

B = "{http://www.opengis.net/citygml/building/2.0}"
G = "{http://www.opengis.net/gml}"

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT_MESH = os.path.normpath(os.path.join(ROOT, "..", "design", "tenjin_plateau.json"))
LAYOUT = os.path.normpath(os.path.join(ROOT, "..", "..", "src", "shared", "TenjinLayout.json"))

FILES = ["50303301", "50303302", "50303311", "50303312"]
LAT0, LON0 = 33.590560, 130.399240  # まわすときの中心（天神交差点の近く）
SCALE = 26 / 97.0  # studs / m
ROTATE = -16.0  # 度。天神の通りは東から北へ約 15 度かたむいている（--analyze で求めた建物の辺の向きの山）
# まわしたあとの、天神交差点（渡辺通りと明治通りの中心が交わる所）の位置（m）。上から見た図で、
# 渡辺通り（南北の広い道）と明治通り（東西の道・天神ビジネスセンターの南）のすき間の中心を読んだ
CROSS_EN = (-1.0, -22.0)  # 道とぶつかる建物がいちばん少なくなる位置を探した値
CROSS = (0.0, 104.0)  # 街の座標での交差点
WINDOW = (-49.8, 62.0, 44.0, 140.0)  # 天神の範囲（x0, x1, z0, z1）。東は川の岸（x = -50）まで
# 建物を置かない場所（街の座標）: 自分で作る建物（段々の森のビル・赤れんがの館・公園・ワンビル・大名ガーデンシティ）。
# 天神の中の道は、自分の道ではなく PLATEAU の道路の面を使う（実物の建物と道の位置がそろう）
KEEP_OUT = [
    (24, 41, 127, 141),  # けごの公園
    (-29.5, -5.0, 75.5, 93.0),  # ワンビル（PLATEAU 2024 年度版は工事中の形なので、自分で作る形を使う。場所は工事中の外形）
    (43, 62, 109, 122),  # 大名ガーデンシティ（実物は天神の範囲より西。目印として自分で作る形を置く）
]

KX = 111320 * math.cos(math.radians(LAT0))
KY = 110940.0


def to_local(lat, lon, h, rot, lat0=LAT0, lon0=LON0):
    e = (lon - lon0) * KX  # 東へ m
    n = (lat - lat0) * KY  # 北へ m
    r = math.radians(rot)
    e, n = e * math.cos(r) - n * math.sin(r), e * math.sin(r) + n * math.cos(r)
    e -= CROSS_EN[0]
    n -= CROSS_EN[1]
    return (CROSS[0] - e * SCALE, h * SCALE, CROSS[1] - n * SCALE)


def polys_of(el):
    out = []
    for poly in el.iter(G + "Polygon"):
        ext = poly.find(G + "exterior")
        pl = ext.find(".//" + G + "posList") if ext is not None else None
        if pl is None:
            continue
        v = [float(t) for t in pl.text.split()]
        pts = [(v[i], v[i + 1], v[i + 2]) for i in range(0, len(v) - 2, 3)]
        if len(pts) >= 4 and pts[0] == pts[-1]:
            pts = pts[:-1]
        if len(pts) >= 3:
            out.append(pts)
    return out


def read_buildings(folder):
    res = []
    for code in FILES:
        path = os.path.join(folder, "%s_bldg_6697_op.gml" % code)
        if not os.path.exists(path):
            print("missing", path)
            continue
        for b in ET.parse(path).getroot().iter(B + "Building"):
            h = b.find(B + "measuredHeight")
            height = float(h.text) if h is not None else None
            surfaces = []
            lod2 = False
            for kind, tag in (("roof", "RoofSurface"), ("wall", "WallSurface"), ("ground", "GroundSurface")):
                for s in b.iter(B + tag):
                    for pts in polys_of(s):
                        surfaces.append((kind, pts))
                        lod2 = True
            if not lod2:
                solid = b.find(".//" + B + "lod1Solid")
                if solid is None:
                    continue
                for pts in polys_of(solid):
                    zs = [p[2] for p in pts]
                    kind = "roof" if max(zs) - min(zs) < 0.05 and min(zs) > 0.5 else ("ground" if max(zs) < 0.5 else "wall")
                    surfaces.append((kind, pts))
            if surfaces:
                res.append({"id": b.get(G + "id"), "h": height, "lod2": lod2, "surfaces": surfaces})
    return res


def analyze(blds):
    """道の向き: 壁の辺の向きを 90 度で折りたたんだ長さの重みつきの分布の山"""
    hist = [0.0] * 90
    for b in blds:
        for kind, pts in b["surfaces"]:
            if kind != "roof":
                continue
            for i in range(len(pts)):
                a, c = pts[i], pts[(i + 1) % len(pts)]
                de = (c[1] - a[1]) * KX
                dn = (c[0] - a[0]) * KY
                L = math.hypot(de, dn)
                if L < 3:
                    continue
                ang = math.degrees(math.atan2(dn, de)) % 90
                hist[int(ang) % 90] += L
    best = max(range(90), key=lambda i: hist[i])
    print("dominant edge angle (deg, mod 90):", best, "top:", sorted(range(90), key=lambda i: -hist[i])[:6])
    return best


def bbox_town(b, rot, lat0, lon0):
    xs, zs, ys = [], [], []
    for kind, pts in b["surfaces"]:
        for (la, lo, h) in pts:
            x, y, z = to_local(la, lo, h, rot, lat0, lon0)
            xs.append(x)
            zs.append(z)
            ys.append(y)
    return min(xs), max(xs), min(zs), max(zs), min(ys), max(ys)


T = "{http://www.opengis.net/citygml/transportation/2.0}"


def clip_rect(poly, x0, x1, z0, z1):
    """多角形（[(x, z)]）を長方形で切る（Sutherland–Hodgman）"""
    def cut(pts, inside, inter):
        out = []
        for i in range(len(pts)):
            a, b = pts[i - 1], pts[i]
            ia, ib = inside(a), inside(b)
            if ib:
                if not ia:
                    out.append(inter(a, b))
                out.append(b)
            elif ia:
                out.append(inter(a, b))
        return out

    def ix(xc):
        return lambda a, b: (xc, a[1] + (b[1] - a[1]) * (xc - a[0]) / ((b[0] - a[0]) or 1e-9))

    def iz(zc):
        return lambda a, b: (a[0] + (b[0] - a[0]) * (zc - a[1]) / ((b[1] - a[1]) or 1e-9), zc)

    pts = poly
    for inside, inter in ((lambda p: p[0] >= x0, ix(x0)), (lambda p: p[0] <= x1, ix(x1)), (lambda p: p[1] >= z0, iz(z0)), (lambda p: p[1] <= z1, iz(z1))):
        if not pts:
            break
        pts = cut(pts, inside, inter)
    return pts


def read_roads(folder, rot, lat0, lon0):
    """PLATEAU の道路の面（tran:Road の LOD1）を、街の座標の多角形にして、天神の範囲で切る"""
    out = []
    for code in FILES:
        path = os.path.join(folder, "%s_tran_6697_op.gml" % code)
        if not os.path.exists(path):
            continue
        for r in ET.parse(path).getroot().iter(T + "Road"):
            for pts in polys_of(r):
                q = []
                for (la, lo, h) in pts:
                    x, y, z = to_local(la, lo, 0, rot, lat0, lon0)
                    q.append((x, z))
                q = clip_rect(q, WINDOW[0], WINDOW[1], WINDOW[2], WINDOW[3])
                if len(q) >= 3:
                    out.append([[round(x, 2), round(z, 2)] for x, z in q])
    return out


def overlaps(r, k):
    return r[0] < k[1] and k[0] < r[1] and r[2] < k[3] and k[2] < r[3]


def main():
    folder = sys.argv[1]
    blds = read_buildings(folder)
    print("buildings", len(blds), "lod2", sum(1 for b in blds if b["lod2"]))
    rot = ROTATE
    lat0, lon0 = LAT0, LON0
    if "--analyze" in sys.argv:
        a = analyze(blds)
        rot = -a if a < 45 else 90 - a
        print("suggest ROTATE", rot)
        return
    keep = []
    for b in blds:
        x0, x1, z0, z1, y0, y1 = bbox_town(b, rot, lat0, lon0)
        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        if not (WINDOW[0] <= cx <= WINDOW[1] and WINDOW[2] <= cz <= WINDOW[3]):
            continue
        if x0 < WINDOW[0] or x1 > WINDOW[1] or z0 < WINDOW[2] or z1 > WINDOW[3]:
            continue
        if any(overlaps((x0, x1, z0, z1), k) for k in KEEP_OUT):
            continue
        if y1 - y0 < 0.6:
            continue  # 2 m より低いもの（物置など）は省く
        keep.append((b, (x0, x1, z0, z1, y0, y1)))
    print("kept", len(keep), "lod2", sum(1 for b, _ in keep if b["lod2"]))
    mesh = []
    boxes = []
    for b, bb in keep:
        surf = []
        for kind, pts in b["surfaces"]:
            q = []
            for (la, lo, h) in pts:
                x, y, z = to_local(la, lo, h, rot, lat0, lon0)
                q.append([round(x, 2), round(y - bb[4], 2), round(z, 2)])  # 地面を 0 に
            surf.append([kind, q])
        hgt = round(bb[5] - bb[4], 2)
        mesh.append({"id": b["id"], "lod2": b["lod2"], "h": hgt, "surfaces": surf})
        boxes.append({"id": b["id"][-8:], "x0": round(bb[0], 2), "x1": round(bb[1], 2), "z0": round(bb[2], 2), "z1": round(bb[3], 2), "h": hgt})
    os.makedirs(os.path.dirname(OUT_MESH), exist_ok=True)
    with open(OUT_MESH, "w", encoding="utf-8", newline="\n") as f:
        roads = read_roads(folder, rot, lat0, lon0)
        print("roads", len(roads))
        json.dump({"source": "3D都市モデル（Project PLATEAU）福岡市（2024年度）／国土交通省・PLATEAU Site Policy に従い加工",
                   "scale_studs_per_m": SCALE, "rotate_deg": rot, "origin_latlon": [lat0, lon0], "cross_en": list(CROSS_EN),
                   "window": list(WINDOW), "buildings": mesh, "roads": roads}, f, ensure_ascii=False, separators=(",", ":"))
    print("wrote", OUT_MESH, os.path.getsize(OUT_MESH))
    with open(LAYOUT, encoding="utf-8") as f:
        layout = json.load(f)
    layout["plateau"] = boxes
    layout["plateau_source"] = "3D都市モデル（Project PLATEAU）福岡市（2024年度）／国土交通省"
    with open(LAYOUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(layout, ensure_ascii=False, indent=2) + "\n")
    print("boxes", len(boxes))


if __name__ == "__main__":
    main()
