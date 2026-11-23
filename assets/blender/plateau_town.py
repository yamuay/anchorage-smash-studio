"""TOWN-003: 国土交通省 PLATEAU（3D 都市モデル・福岡市 2024 年度・CityGML）の建物と道路を、街の座標に変換する。
地区ごとに「切り取る範囲」（PATCHES）を決め、実物の 1 点を街の 1 点に合わせて、同じ縮尺で置く。

出典: 3D都市モデル（Project PLATEAU）福岡市（2024年度）／国土交通省（https://www.geospatial.jp/ckan/dataset/plateau-40130-fukuoka-shi-2024）
      PLATEAU Site Policy に従い、出典を示して加工・利用している。

使い方（ふつうの Python・Blender は使わない）:
    python -I assets/blender/plateau_town.py <CityGML のフォルダ> [地区の名前 ...] [--analyze]
    → 天神: assets/design/tenjin_plateau.json（見た目用の面）・src/shared/TenjinLayout.json の plateau（当たり用の箱）
    → ほか: assets/design/plateau_<名前>.json・src/shared/PlateauLayout.json の <名前>（範囲と当たり用の箱）

座標: 東 = x の −・南 = z の ＋（街の座標の約束）。縮尺は水平・高さとも SCALE（97 m ≒ 26 studs）。
道の向きが街の軸にそろうよう、地区ごとに rotate 度まわす（--analyze で建物の辺の向きの山を見て決めた）。
変換は x = -東・z = -北 なので、左手と右手が入れかわる（面の頂点の順で外向きを求めるときは向きを逆にする）。
"""
import json
import math
import os
import sys
import xml.etree.ElementTree as ET

B = "{http://www.opengis.net/citygml/building/2.0}"
G = "{http://www.opengis.net/gml}"
T = "{http://www.opengis.net/citygml/transportation/2.0}"

ROOT = os.path.dirname(os.path.abspath(__file__))
DESIGN = os.path.normpath(os.path.join(ROOT, "..", "design"))
SHARED = os.path.normpath(os.path.join(ROOT, "..", "..", "src", "shared"))
SOURCE = "3D都市モデル（Project PLATEAU）福岡市（2024年度）／国土交通省"
SCALE = 26 / 97.0  # studs / m

# 地区ごとの切り取り。origin = まわす中心の緯度経度、rotate = 度、offset_en = まわしたあとに引く量（m）、
# anchor = その点を置く街の座標 (x, z)、window = 街の座標の範囲 (x0, x1, z0, z1)、keep_out = 建物を置かない所（自分で作る物）
PATCHES = {
    "tenjin": {
        "files": ["50303301", "50303302", "50303311", "50303312"],
        # 天神交差点（渡辺通りと明治通りの中心が交わる所）を (0, 104) に。道とぶつかる建物がいちばん少なくなる位置を探した
        "origin": (33.590560, 130.399240), "rotate": -16.0, "offset_en": (-1.0, -22.0), "anchor": (0.0, 104.0),
        "window": (-49.8, 62.0, 44.0, 140.0),  # 東は川の岸（x = -50）まで
        "keep_out": [
            (24, 41, 127, 141),  # けごの公園
            (-29.5, -5.0, 75.5, 93.0),  # ワンビル（2024 年度版は工事中の形なので自分で作る）
            (43, 62, 109, 122),  # 大名ガーデンシティ（実物は範囲より西。目印として自分で作る）
        ],
        "mesh": "tenjin_plateau.json", "layout": ("TenjinLayout.json", "plateau"),
    },
    "hakata": {
        "files": ["50303303", "50303313"],
        # 博多駅の駅ビルの中心を (-145.5, 108) に。東のはしは高架の線路（x = -162 より東・自分で作る）。
        # 西（x の ＋）に博多口の広場とビル。範囲の中の自分で作った建物（ふつうの建物）は置かない
        "origin": (33.589924, 130.420158), "rotate": 3.0, "offset_en": (0.0, 0.0), "anchor": (-145.5, 108.0),
        "window": (-163.0, -86.0, 74.0, 147.0),
        "keep_out": [
            (-88, -80, 82, 90),  # 五重の塔（自分で作る）
        ],
        "station": "dd94c92f",  # 駅ビル。西の面（博多口）に時計と駅の名前の看板を付ける
        "mesh": "plateau_hakata.json", "layout": ("PlateauLayout.json", "hakata"),
    },
    "momochi": {
        "files": ["50303208", "50303218", "50303219"],
        # 福岡タワーの根もとを (132, 26) に（タワーは PLATEAU の建物に無いので自分で作る）。
        # 範囲は、浜ぞいの大通り（z = 34〜42・自分の道）より南の、百道のオフィス街
        "origin": (33.593307, 130.351515), "rotate": -8.0, "offset_en": (0.0, 0.0), "anchor": (132.0, 26.0),
        "window": (84.0, 136.0, 43.0, 67.0),
        "keep_out": [
            (123, 141, 17, 35),  # 海のタワー（台座）
            (90, 114, 18, 32),  # 博物館
        ],
        "mesh": "plateau_momochi.json", "layout": ("PlateauLayout.json", "momochi"),
    },
}

KY = 110940.0


def make_tf(p):
    lat0, lon0 = p["origin"]
    kx = 111320 * math.cos(math.radians(lat0))
    r = math.radians(p["rotate"])
    oe, on = p["offset_en"]
    ax, az = p["anchor"]

    def tf(lat, lon, h):
        e = (lon - lon0) * kx  # 東へ m
        n = (lat - lat0) * KY  # 北へ m
        e, n = e * math.cos(r) - n * math.sin(r), e * math.sin(r) + n * math.cos(r)
        e -= oe
        n -= on
        return (ax - e * SCALE, h * SCALE, az - n * SCALE)

    return tf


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


def read_buildings(folder, files):
    res = []
    for code in files:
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
                polys = polys_of(solid)
                zmin = min(p[2] for pts in polys for p in pts)
                for pts in polys:
                    zs = [p[2] for p in pts]
                    if max(zs) - min(zs) < 0.05:  # 水平の面: いちばん低いものが地面、それ以外が屋根（標高は 0 からではない）
                        kind = "ground" if max(zs) < zmin + 0.05 else "roof"
                    else:
                        kind = "wall"
                    surfaces.append((kind, pts))
            if surfaces:
                res.append({"id": b.get(G + "id"), "h": height, "lod2": lod2, "surfaces": surfaces})
    return res


def analyze(blds):
    """道の向き: 屋根の辺の向きを 90 度で折りたたんだ、長さの重みつきの分布の山"""
    hist = [0.0] * 90
    for b in blds:
        for kind, pts in b["surfaces"]:
            if kind != "roof":
                continue
            for i in range(len(pts)):
                a, c = pts[i], pts[(i + 1) % len(pts)]
                kx = 111320 * math.cos(math.radians(a[0]))
                de = (c[1] - a[1]) * kx
                dn = (c[0] - a[0]) * KY
                L = math.hypot(de, dn)
                if L < 3:
                    continue
                hist[int(math.degrees(math.atan2(dn, de)) % 90) % 90] += L
    best = max(range(90), key=lambda i: hist[i])
    print("dominant edge angle (deg, mod 90):", best, "suggest rotate", -best if best < 45 else 90 - best)


def bbox_town(b, tf):
    xs, zs, ys = [], [], []
    for kind, pts in b["surfaces"]:
        for (la, lo, h) in pts:
            x, y, z = tf(la, lo, h)
            xs.append(x)
            zs.append(z)
            ys.append(y)
    return min(xs), max(xs), min(zs), max(zs), min(ys), max(ys)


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


def read_roads(folder, files, tf, win):
    """PLATEAU の道路の面（tran:Road の LOD1）を、街の座標の多角形にして、範囲で切る"""
    out = []
    for code in files:
        path = os.path.join(folder, "%s_tran_6697_op.gml" % code)
        if not os.path.exists(path):
            continue
        for r in ET.parse(path).getroot().iter(T + "Road"):
            for pts in polys_of(r):
                q = []
                for (la, lo, h) in pts:
                    x, y, z = tf(la, lo, 0)
                    q.append((x, z))
                q = clip_rect(q, win[0], win[1], win[2], win[3])
                if len(q) >= 3:
                    out.append([[round(x, 2), round(z, 2)] for x, z in q])
    return out


def overlaps(r, k):
    return r[0] < k[1] and k[0] < r[1] and r[2] < k[3] and k[2] < r[3]


def convert(folder, name, p):
    tf = make_tf(p)
    win = p["window"]
    blds = read_buildings(folder, p["files"])
    print(name, "buildings", len(blds), "lod2", sum(1 for b in blds if b["lod2"]))
    keep = []
    for b in blds:
        x0, x1, z0, z1, y0, y1 = bbox_town(b, tf)
        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        if not (win[0] <= cx <= win[1] and win[2] <= cz <= win[3]):
            continue
        if x0 < win[0] or x1 > win[1] or z0 < win[2] or z1 > win[3]:
            continue  # 範囲のふちにかかる建物は切らずに省く
        if any(overlaps((x0, x1, z0, z1), k) for k in p["keep_out"]):
            continue
        if y1 - y0 < 0.6:
            continue  # 2 m より低いもの（物置など）は省く
        keep.append((b, (x0, x1, z0, z1, y0, y1)))
    print(name, "kept", len(keep), "lod2", sum(1 for b, _ in keep if b["lod2"]))
    mesh, boxes = [], []
    for b, bb in keep:
        surf = []
        for kind, pts in b["surfaces"]:
            q = []
            for (la, lo, h) in pts:
                x, y, z = tf(la, lo, h)
                q.append([round(x, 2), round(y - bb[4], 2), round(z, 2)])  # 地面を 0 に
            surf.append([kind, q])
        hgt = round(bb[5] - bb[4], 2)
        mesh.append({"id": b["id"], "lod2": b["lod2"], "h": hgt, "surfaces": surf})
        boxes.append({"id": b["id"][-8:], "x0": round(bb[0], 2), "x1": round(bb[1], 2), "z0": round(bb[2], 2), "z1": round(bb[3], 2), "h": hgt})
    roads = read_roads(folder, p["files"], tf, win)
    print(name, "roads", len(roads))
    out_mesh = os.path.join(DESIGN, p["mesh"])
    with open(out_mesh, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"source": SOURCE + "・PLATEAU Site Policy に従い加工", "patch": name,
                   "scale_studs_per_m": SCALE, "rotate_deg": p["rotate"], "origin_latlon": list(p["origin"]), "cross_en": list(p["offset_en"]),
                   "anchor": list(p["anchor"]), "window": list(win), "buildings": mesh, "roads": roads}, f, ensure_ascii=False, separators=(",", ":"))
    print("wrote", out_mesh, os.path.getsize(out_mesh))
    fname, key = p["layout"]
    path = os.path.join(SHARED, fname)
    layout = {}
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            layout = json.load(f)
    if fname == "TenjinLayout.json":
        layout["plateau"] = boxes
        layout["plateau_source"] = SOURCE
    else:
        layout["source"] = SOURCE
        layout[key] = {"window": list(win), "boxes": boxes}
        if p.get("station"):
            sb = next(b for b in boxes if b["id"] == p["station"])
            layout[key]["station"] = {"x": sb["x1"], "z": round((sb["z0"] + sb["z1"]) / 2, 2), "h": sb["h"]}
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(layout, ensure_ascii=False, indent=2) + "\n")
    print(name, "boxes", len(boxes))


def main():
    folder = sys.argv[1]
    names = [a for a in sys.argv[2:] if not a.startswith("--")] or list(PATCHES)
    for name in names:
        p = PATCHES[name]
        if "--analyze" in sys.argv:
            analyze(read_buildings(folder, p["files"]))
        else:
            convert(folder, name, p)


if __name__ == "__main__":
    main()
