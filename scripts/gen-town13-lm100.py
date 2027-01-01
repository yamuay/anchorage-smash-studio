"""TOWN-LM100 段階 1: 福岡市のランドマーク 100 の新しい 74 か所（＋ららぽーと風は場所だけ）の置き場所と、広げた陸の表を作る。
docs/proposals/town_lm100/PLAN.md・warp.py（案C compact ＋ 今の街の中心はそのまま・なめらかなずらし）。
オーナー 2026-12-10「プレースが広すぎるので空き地を限りなく減らして、ランドマークを福岡市内のマップ通りに再配置して、全体的にプレースをコンパクトに」。

使い方:
    python scripts/gen-town13-lm100.py          # src/shared/Town13LM100.json と src/shared/Town13Land.json を書く
    python scripts/gen-town13-lm100.py --check  # 書かずに、今のファイルと同じか・重ならないかを確かめる

- 座標は「街の座標」（x = 扉を出て右が＋・z = 扉から前へが＋）
- 置き場所: warp.py の場所（2.5 km より遠い名所が今の街の四角の中に入るときは、扉からの向きのまま四角のすぐ外へ出す）から、陸の上で、今の区画（Town13Layout.LOTS）・道・水・Town13Town.json の建物と家・電車と都市高速の柱・
  車の道すじ・ほかの名所と重ならない、いちばん近い所をさがす（4 studs きざみのうずまき）。見つからなければ止まる
- 外わく: その組の kit.json（assets/meshes/lm100/lm100_<組>_kit.json）があれば、lm_<id> と lm_<id>_g の外わくを合わせた大きさ。
  まだ無い組は SIZE の目安（作った組の kit.json が来たら、流し直す）
- 向き: 正面（Blender の −Y）をジムの扉の方へ向ける（turn = 度・Town13 と同じ: 0 = 正面が街の北〔−z〕）。90 度きざみ
- 陸: 今の陸（Town13Layout.LAND）はそのまま。その外の名所には台（外わく＋PAD）を作り、台どうしと今の陸を、いちばん短い道（最小全域木）でつなぐ。島へは橋
  （能古島・志賀島・玄界島・アイランドシティ）。空き地の陸は作らない。海の見えない壁は、陸から 1 ます（40）より遠い海のます目に置く
- TOWN-RELAYOUT（オーナー 2026-12-10「都市高速や既存の街並みの配置も見直してすべてのランドマークを再配置してください」）:
  前からある地区のうち、百道・太宰府と宝満山・春日・糸島・宗像を地区ごと地図どおりの場所へ動かす（src/shared/Town13Districts.json・
  docs/proposals/town_relayout/districts.py）。このスクリプトの座標は、ぜんぶ「動かしたあと」（Town13LM100.json・Town13Land.json もそう。
  ゲームは TownKit の K.wr で置く）。今の陸 = 動かさない陸（keep）＋地区ごとに動かした陸（land）。前からある物（区画・建物・柱・道すじ）は
  地区のずれを足してから重なりを見る
"""
import json
import math
import os
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), os.pardir))
sys.path.insert(0, os.path.join(ROOT, "docs", "proposals", "town_lm100"))
import landmarks100 as L  # noqa: E402
import warp as W  # noqa: E402
import coast as D  # noqa: E402（海岸線の点）
import ring_real as RR  # noqa: E402（本物の環状線の内と外）

OUT = os.path.join(ROOT, "src", "shared", "Town13LM100.json")
OUT_LAND = os.path.join(ROOT, "src", "shared", "Town13Land.json")
DISTRICTS = os.path.join(ROOT, "src", "shared", "Town13Districts.json")
LAYOUT = os.path.join(ROOT, "src", "shared", "Town13Layout.luau")
TOWN = os.path.join(ROOT, "src", "shared", "Town13Town.json")
HWY = os.path.join(ROOT, "src", "shared", "Town13HighwayLayout.json")
TRAFFIC = os.path.join(ROOT, "src", "shared", "Town13TrafficLayout.json")
KITDIR = os.path.join(ROOT, "assets", "meshes", "lm100")

GROUP = {}  # id → 組（PLAN.md 4 章）
for i, n, a, la, lo, st in L.L:
    if st != "new":
        continue
    GROUP[i] = "tenjin" if a in ("天神", "中央") else ("port" if a == "博多" else ("east" if a == "東" else "west"))
# まだ kit.json の無い組の外わくの目安（はば x, 奥行き z）。名場面の広さ（PLAN.md 8 章の目安）
SIZE = {
    "lm_bayside": (22, 14), "lm_marinemesse": (26, 18), "lm_kokusai": (18, 14), "lm_sunpalace": (18, 14), "lm_cruise": (30, 14),
    "lm_stadium": (40, 28), "lm_itazuke": (22, 18), "lm_lalaport": (37, 78),
    "lm_marineworld": (26, 20), "lm_uminakapark": (30, 24), "lm_islandpark": (28, 22), "lm_minato100": (22, 18), "lm_ganosu": (30, 22),
    "lm_wajiro": (26, 18), "lm_tachibana": (30, 30), "lm_kashiigu": (16, 18), "lm_najima": (18, 16),
    "lm_aburayama": (34, 30), "lm_bokujo": (26, 20), "lm_hanahata": (24, 20), "lm_seinanmori": (26, 20), "lm_sefuri": (36, 32),
    "lm_magaribuchi": (30, 18), "lm_nokonoshima": (26, 20), "lm_outlet": (26, 18), "lm_odo": (26, 20), "lm_umizuri": (24, 14),
    "lm_kyudai": (28, 22), "lm_genkaijima": (20, 18), "lm_yoshitake": (20, 16), "lm_ikinomatsubara": (24, 14), "lm_nagatare": (22, 12),
    "lm_imazu": (24, 16), "lm_sawaralib": (16, 12), "lm_marizon": (14, 10), "lm_genko": (18, 8), "lm_nishijin": (24, 10),
}
DEFAULT_SIZE = (14, 14)
GRID = 40.0
PAD = 4.0  # 名所の台のふち（外わくのまわりの歩ける所）
PATH_W, BRIDGE_W = 8.0, 6.0  # 台をつなぐ陸の道・島への橋のはば
PUSH_KM = 2.5  # これより遠い名所は、今の街の四角の外に置く
GYM_SEA = (-100.0, 100.0, -140.0, 0.0)  # ジムのうしろの海（名所の台を出さない）
# 島の名所（島どうし・島と本土は橋でつなぐ）
ISLAND_GROUP = {"lm_shikaumi": "shika", "lm_shiomi": "shika", "lm_kinin": "shika", "lm_nokonoshima": "noko",
                "lm_genkaijima": "genkai", "lm_islandpark": "ic", "lm_minato100": "ic"}
RIVER_X = -77.5  # 那珂川のまん中（Town13Layout.WATER.river）
MARGIN = 1.5  # 名所のまわりのあき（歩ける）
STEP, MAX_R = 4.0, 260.0


K_M = (1 / 13) / 0.28  # studs / m（Blender の台本と同じ）
# 場所を決めて置く名所: 中洲の出会い橋は那珂川（x −83.5〜−71.5）の上。橋 z 26 と z 115 の間で、右岸の家〔z 〜81.4〕の先。長さ（Blender の x）を川の横へ
FIXED = {"lm_deaibashi": (-77.5, 92.0, 0)}
FIXED_SKIP = {"lm_deaibashi": ("lot_river", "water_river", "lot_nakasu")}  # 中洲の岸の区画のふちに 1.4 だけ乗る（橋のたもと）
# 部品ごとのずれ（部品の基準点を名所の基準点から動かす・[x, 高さ, おく〔Roblox の −Blender y〕] studs）。
# 船 lm_cruise_b: 見本どおり、岸壁の海側 36 m の外（船のまん中を正面から 56 m おく）・岸より 2.5 m 下の水面（SOURCES_port.md の最後の章）
OFFSETS = {"lm_cruise_b": [0.0, round(-2.5 * K_M, 3), round(56 * K_M, 3)]}
SEA_PARTS = {"lm_cruise_b"}  # 海の上に置く部品（陸ではなく海にかかるところをさがす）
# 1 つのメッシュが岸と海にまたがる名所（西組）: Blender の y がこの値より +Y（海の側）を海の上に置き、それより −Y（岸）を陸に置く。
# 小学 5 年生が思いうかべる形（海づり公園と海の上の白い館は海の上・わたし場は岸と桟橋）。コーディネーター経由 2026-12-10（オーナーの「おすすめがあるなら承認なしで進めて」）
SEA_SPLIT = {"lm_umizuri": -21.0, "lm_marizon": -16.0, "lm_meinohama": -2.0}


def load_kits():
    """assets/meshes/lm100/ の下の kit.json を読む。2 つの形がある:
    - 天神組（lm100_tenjin_kit.json）: { "lm_<id>": {min_studs, max_studs}, "lm_<id>_g": ..., "_colliders": {"lm_<id>": [...]} }
    - 東区と島組（east/lm100_east_kit.json）: { "landmarks": { "lm_<id>": { "meshes": {...}, "colliders": [...] } } }（丘の山はだは tri）
    - 港と博多組（port/lm100_port_kit.json）: { "sites": { "lm_<id>": { "parts": [{meshpart, bounds}], "colliders": {meshpart: [...]} } } }
    - 西組（lm100_west_kit.json）: { "places": { "lm_<id>": { "parts": {名前: {min_studs, max_studs}} } } }＋lm100_west_colliders.json"""
    out = {}
    if not os.path.isdir(KITDIR):
        return out
    for root, _, files in sorted(os.walk(KITDIR)):
        for f in sorted(files):
            if not f.endswith("_kit.json"):
                continue
            d = json.load(open(os.path.join(root, f), encoding="utf-8"))
            if "landmarks" in d:  # 東区と島組: { "landmarks": { "lm_<id>": { "meshes": {名前: {min_studs, max_studs}}, "colliders": [...] } } }
                for lid, site in d["landmarks"].items():
                    parts = [(k, (v["min_studs"][0], v["max_studs"][0], v["min_studs"][1], v["max_studs"][1], v["max_studs"][2])) for k, v in site["meshes"].items()]
                    out[lid] = combine(lid, parts, {lid: site.get("colliders", [])})
            elif "places" in d:  # 西組（lm100_west_kit.json）: { "places": { "lm_<id>": { "parts": {名前: {min_studs, max_studs}} } } }・当たりは lm100_west_colliders.json
                cpath = os.path.join(root, f.replace("_kit.json", "_colliders.json"))
                allcols = json.load(open(cpath, encoding="utf-8")) if os.path.exists(cpath) else {}
                for lid, site in d["places"].items():
                    parts = [(k, (v["min_studs"][0], v["max_studs"][0], v["min_studs"][1], v["max_studs"][1], v["max_studs"][2])) for k, v in site["parts"].items()]
                    out[lid] = combine(lid, parts, {lid: allcols.get(lid, [])})
            elif "sites" in d:
                for lid, site in d["sites"].items():
                    parts = [(p["meshpart"], (p["bounds"]["x0"], p["bounds"]["x1"], p["bounds"]["y0"], p["bounds"]["y1"], p["bounds"]["z1"])) for p in site["parts"]]
                    cols = site.get("colliders", {})
                    if isinstance(cols, list):
                        cols = {lid: cols}
                    out[lid] = combine(lid, parts, cols)
            else:
                ids = sorted({k.rsplit("_", 1)[0] if k.endswith(("_g", "_s")) else k for k in d if not k.startswith("_")})
                for lid in ids:
                    parts = [(k, (d[k]["min_studs"][0], d[k]["max_studs"][0], d[k]["min_studs"][1], d[k]["max_studs"][1], d[k]["max_studs"][2]))
                             for k in (lid, lid + "_g", lid + "_s") if k in d]
                    out[lid] = combine(lid, parts, {lid: d.get("_colliders", {}).get(lid, [])})
    return out


def combine(lid, parts, cols):
    """部品ごとの外わく → 陸に置く外わく・海の上の外わく。当たりは部品のずれを足して 1 つの表に"""
    land, sea, offsets, colliders = [], [], {}, []
    for name, (x0, x1, y0, y1, top) in parts:
        o = OFFSETS.get(name)
        if o:
            offsets[name] = o
            x0, x1, top = x0 + o[0], x1 + o[0], top + o[1]
            y0, y1 = y0 - o[2], y1 - o[2]  # おく（Roblox の Z）+ = Blender の −y
        if name in SEA_SPLIT:
            cut = SEA_SPLIT[name]
            land.append((x0, x1, y0, cut - MARGIN, top))  # 陸の四角はまわりのあき MARGIN をとって調べるので、その分をひく
            sea.append((x0, x1, cut + 2.5, y1, top))      # 岸の線が入る 4 studs ほどのすきま（浜・橋のたもと）
            continue
        (sea if name in SEA_PARTS else land).append((x0, x1, y0, y1, top))
    for name, boxes in cols.items():
        o = OFFSETS.get(name)
        for b in boxes:
            if not o:  # ずれなし: そのまま（box・cyl・ramp・tri）
                colliders.append(b)
                continue
            assert b["k"] in ("box", "cyl"), "ずれのある部品の当たりは box と cyl だけ: %s" % name
            q = dict(b)
            q["y"] = [round(b["y"][0] + o[1], 4), round(b["y"][1] + o[1], 4)]
            if b["k"] == "cyl":  # 立った円柱: at = [x, おく]
                q["at"] = [round(b["at"][0] + o[0], 4), round(b["at"][1] - o[2], 4)]
            else:
                q["x"] = [round(b["x"][0] + o[0], 4), round(b["x"][1] + o[0], 4)]
                q["z"] = [round(b["z"][0] - o[2], 4), round(b["z"][1] - o[2], 4)]
            colliders.append(q)
    def box(rs):
        return (min(r[0] for r in rs), max(r[1] for r in rs), min(r[2] for r in rs), max(r[3] for r in rs), max(r[4] for r in rs))
    return {"meshes": [n for n, _ in parts], "land": box(land), "sea": box(sea)[:4] if sea else None, "offsets": offsets, "colliders": colliders}


def read(path):
    return open(path, encoding="utf-8").read()


def districts():
    """Town13Districts.json → (地区の表, 動かさない陸, 拡張エリアの陸)。地区の表 = [(key, dx, dz, part, land)]"""
    d = json.load(open(DISTRICTS, encoding="utf-8"))
    expanded = [tuple(r) for r in d.get("expanded", [])]
    keep = [tuple(r) for r in d["keep"] if tuple(r) not in expanded]
    return [(r["key"], r["dx"], r["dz"], r["part"], r["land"]) for r in d["districts"]], keep, expanded


DIST, KEEP, EXPANDED = districts()
NO_PATH = {(-103.0, -66.0, 256.0, 334.0)}  # 動かさない陸のうち、つなぐ道の口にしない四角（Town13Mall の区画・MALL-MOVE-SE-001 で南へ動かした）


def offset(x, z):
    """動かす前の点 (x, z) のずれ（Shared/Town13Map.offset と同じ: part の中なら x0 <= x < x1）"""
    for key, dx, dz, part, land in DIST:
        for r in part:
            if r[0] <= x < r[1] and r[2] <= z < r[3]:
                return dx, dz
    return 0, 0


def shift_pt(x, z):
    dx, dz = offset(x, z)
    return x + dx, z + dz


def shift_rect(r):
    """四角を、まん中の点の地区のずれで動かす（区画・建物は 1 つの地区の中にある）"""
    dx, dz = offset((r[0] + r[1]) / 2, (r[2] + r[3]) / 2)
    return (r[0] + dx, r[1] + dx, r[2] + dz, r[3] + dz) + tuple(r[4:])


def base_land():
    """今の陸（動かしたあと）: [(group, [x0, x1, z0, z1])]。group = "town"（動かさない陸）か地区の key"""
    out = [("town", list(r)) for r in KEEP]
    for key, dx, dz, part, land in DIST:
        for r in land:
            out.append((key, [r[0] + dx, r[1] + dx, r[2] + dz, r[3] + dz]))
    return out


def lots_rects():
    t = read(LAYOUT)
    out = {}
    for m in re.finditer(r"(\w+) = \{ owner = \"([\w-]+)\", rect = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+) \} \}", t):
        out["lot_" + m.group(1)] = tuple(float(v) for v in m.groups()[2:])
    for block in ("WATER", "ROADS"):
        body = t[t.index("Town13Layout.%s = {" % block):]
        body = body[:body.index("} ::")]
        for m in re.finditer(r"(\w+) = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+) \}", body):
            out[block.lower() + "_" + m.group(1)] = tuple(float(v) for v in m.groups()[1:])
    land = re.search(r"LAND = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+) \}", t)
    return out, tuple(float(v) for v in land.groups())


def ccw(poly):
    a = sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1] for i in range(len(poly)))
    return poly if a > 0 else list(reversed(poly))


def inside(poly, x, z):
    c = False
    n = len(poly)
    for i in range(n):
        x1, z1 = poly[i]
        x2, z2 = poly[(i + 1) % n]
        if (z1 > z) != (z2 > z) and x < (x2 - x1) * (z - z1) / (z2 - z1) + x1:
            c = not c
    return c


def wp(pts):
    return [tuple(round(v, 1) for v in W.place(a, b)[:2]) for a, b in pts]


# ---- 陸の形（街の座標の多角形） ----
FAR = 900.0
COAST_W = wp(D.COAST[:7])  # 西のはし（今津の先）→ 室見川の口（今の陸の右のはし x 340 の先）
COAST_E = wp(D.COAST[11:18])  # 博多港のふ頭 → 和白（今の陸の左うしろ）
SPIT = wp(D.COAST[17:23])  # 海の中道（和白 → 志賀島）
PORT_X = -90.0  # 那珂川の口〔x −83.5〕より左だけ、港のふ頭の陸を今の海岸〔z 0〕のうしろへ出す


def build_polys(LAND):
    """本土 = 西の海岸線 → 今の陸の海の側（z = 0）→ 港のふ頭と東の海岸線 → まわりの遠い所で閉じる（点の順番は海岸線どおり）"""
    poly = [(FAR, COAST_W[0][1])] + COAST_W + [(LAND[1], 0.0), (PORT_X, 0.0)] + COAST_E + [(-FAR, COAST_E[-1][1]), (-FAR, FAR), (FAR, FAR)]
    islands = {"shika": wp(D.SHIKA[:-1]), "noko": wp(D.NOKO[:-1]), "genkai": wp(D.GENKAI[:-1]), "island": wp(D.ISLAND[:-1])}
    return ccw(poly), SPIT, {k: ccw(v) for k, v in islands.items()}


def seg_dist(px, pz, a, b):
    ax, az = a
    bx, bz = b
    vx, vz = bx - ax, bz - az
    t = max(0.0, min(1.0, ((px - ax) * vx + (pz - az) * vz) / max(vx * vx + vz * vz, 1e-9)))
    return math.hypot(px - (ax + vx * t), pz - (az + vz * t))


def land_cells(LAND, poly, spit, islands, bridges, box):
    """40 studs のます目で、陸のます（今の陸の四角の外だけ）。box = 名所と市の外の地区を囲む四角（その外の陸は作らない）"""
    cells = set()
    xs = range(int(-FAR // GRID), int(FAR // GRID) + 1)
    for i in xs:
        for j in range(int(-800 // GRID), int(FAR // GRID) + 1):
            cx, cz = (i + 0.5) * GRID, (j + 0.5) * GRID
            if LAND[0] <= i * GRID and (i + 1) * GRID <= LAND[1] and LAND[2] <= j * GRID and (j + 1) * GRID <= LAND[3]:
                continue  # 今の陸の中（はみ出すますは、あとで今の陸の分を切る）
            if not (box[0] <= cx <= box[1] and box[2] <= cz <= box[3]):
                continue  # 今の陸（と、その前の海の 11）は今のまま
            on = inside(poly, cx, cz) or any(inside(p, cx, cz) for p in islands.values())
            # 小さな島（玄界島など）はます目の中心が入らないことがあるので、岸から 20 以内のますも陸に
            on = on or any(seg_dist(cx, cz, p[k], p[(k + 1) % len(p)]) < 20 for p in islands.values() for k in range(len(p)))
            on = on or any(seg_dist(cx, cz, spit[k], spit[k + 1]) < GRID * 1.3 for k in range(len(spit) - 1))  # 海の中道の帯（はば 2〜3 ます・東区組の公園 64×50 が乗る）
            if on:
                cells.add((i, j))
    return cells


def runs(cells):
    """ます目を、行ごとに横へつないだ四角 [x0, x1, z0, z1] にする（部品の数を減らす）"""
    out = []
    for j in sorted({c[1] for c in cells}):
        row = sorted(c[0] for c in cells if c[1] == j)
        start = prev = None
        for i in row + [None]:
            if start is None:
                start = prev = i
            elif i is not None and i == prev + 1:
                prev = i
            else:
                out.append([start * GRID, (prev + 1) * GRID, j * GRID, (j + 1) * GRID])
                start = prev = i
    return out


def push_out(x, z, extra, rects):
    """扉（0, 0）から (x, z) への向きのまま、今の陸の四角（rects・動かしたあと）の外へ extra だけ出した点（1 studs きざみ）"""
    d = math.hypot(x, z)
    ux, uz = x / d, z / d
    t = d
    while any(r[0] - extra < ux * t < r[1] + extra and r[2] - extra < uz * t < r[3] + extra for r in rects):
        t += 1.0
    return round(ux * t, 1), round(uz * t, 1)


def minus(r, c):
    """四角 r から四角 c を引いた残り（0〜4 個）"""
    x0, x1, z0, z1 = r
    if not (x0 < c[1] and c[0] < x1 and z0 < c[3] and c[2] < z1):
        return [r]
    out = []
    if z0 < c[2]:
        out.append([x0, x1, z0, c[2]])
    if c[3] < z1:
        out.append([x0, x1, c[3], z1])
    mz0, mz1 = max(z0, c[2]), min(z1, c[3])
    if x0 < c[0]:
        out.append([x0, c[0], mz0, mz1])
    if c[1] < x1:
        out.append([c[1], x1, mz0, mz1])
    return out


def main():
    check = "--check" in sys.argv
    lots0, _ = lots_rects()
    # EXPAND-AREAS-001: 前からある名所の場所は変えない。拡張エリアの陸・道・壁は、名所を置いたあとで足す
    expanded_lots = {"lot_" + k for k in ("kasugaCity", "nakagawaCity", "itoshimaCity", "kasuyaDistrict")}
    lots = {k: shift_rect(r) for k, r in lots0.items() if k not in expanded_lots}  # TOWN-RELAYOUT: 動かしたあと
    BASE = base_land()
    BASE_R = [r for _, r in BASE]
    town = json.load(open(TOWN, encoding="utf-8"))
    hwy = json.load(open(HWY, encoding="utf-8"))
    traffic = json.load(open(TRAFFIC, encoding="utf-8"))
    obstacles = dict(lots)
    for key in ("landmarks", "fillers", "houses"):
        for b in town[key]:
            obstacles["%s_%s" % (key, b["id"])] = shift_rect(tuple(b["rect"]))
    for s in town["streets"]:
        obstacles["street_%s_%s" % (s["x"], s["z0"])] = shift_rect((s["x"] - s["w"] / 2, s["x"] + s["w"] / 2, s["z0"], s["z1"]))
    # ららぽーと風のモール（PR #310・TOWN-MALL-001 の LOTS.mall。main にまだ入っていなくても、重ねないように）
    obstacles.setdefault("lot_mall", (-103.0, -66.0, 256.0, 334.0))
    points = []  # 柱（中心と半径・動かしたあと）
    # 都市高速（Town13HighwayLayout.json）は、もう動かしたあとの座標（地区のずれを足さない）
    for p in hwy["pillars"]:
        points.append((p["x"], p["z"], 2.0))
    for r in hwy.get("ramps", []) + hwy.get("spurs", []):
        for p in r.get("pillars", []):
            points.append((p["x"], p["z"], 2.0))
    for r in traffic["rails"]:
        for p in r.get("pillars", []):
            points.append(shift_pt(p[0], p[1]) + (2.0,))
    paths = []  # 車の道すじ（線と半はば・動かしたあと）
    for r in traffic["roads"]:
        if r.get("y"):
            continue  # 高架の上の道（都市高速の車線）は、もう動かしたあとの座標。下で橋げたの線としてよける（Codex PR #323 P2）
        pts = r.get("loop") or r.get("pts") or []
        for k in range(len(pts) - 1):
            paths.append((shift_pt(*pts[k][:2]), shift_pt(*pts[k + 1][:2]), 2.5))
    # 都市高速の橋げたの下には名所を置かない（高い名所が橋げたにささらないように・橋げたの半はば + 1.5）
    ring = [tuple(p[:2]) for p in hwy["ring"]]
    for k in range(len(ring)):
        paths.append((ring[k], ring[(k + 1) % len(ring)], hwy["deckW"] / 2 + 1.5))
    for r in hwy.get("ramps", []) + hwy.get("spurs", []):
        pts = [tuple(p[:2]) for p in (r.get("pts") or [r[k] for k in ("a", "b", "c") if k in r])]
        for k in range(len(pts) - 1):
            paths.append((pts[k], pts[k + 1], hwy["deckW"] / 2 + 1.5))
    for r in traffic["rails"]:
        c = r.get("center") or []
        for k in range(len(c) - 1):
            paths.append((shift_pt(*c[k][:2]), shift_pt(*c[k + 1][:2]), r.get("deckW", 6.0) / 2 + 0.5))

    data = json.load(open(os.path.join(ROOT, "docs", "proposals", "town_lm100", "placement_a.json"), encoding="utf-8"))

    def in_land(x, z):
        return any(r[0] <= x <= r[1] and r[2] <= z <= r[3] for r in BASE_R)

    def rect_in_land(r):
        """四角がどれか 1 枚の今の陸の中にすっぽり入るか"""
        return any(r[0] >= q[0] and r[1] <= q[1] and r[2] >= q[2] and r[3] <= q[3] for q in BASE_R)

    def touches_land(r):
        return any(r[0] < q[1] and q[0] < r[1] and r[2] < q[3] and q[2] < r[3] for q in BASE_R)

    def in_gym_sea(x, z):
        """ジムのうしろの海（扉から見て海の見えるところ）。ここには名所の台を出さない"""
        return GYM_SEA[0] <= x <= GYM_SEA[1] and GYM_SEA[2] <= z <= GYM_SEA[3]

    def on_land(x0, x1, z0, z1):
        """今の陸の中なら水の穴にかからない。今の陸の外は、名所のまわりに台（陸）を作るので、ジムのうしろの海でなければよい"""
        for x, z in ((x0, z0), (x1, z0), (x0, z1), (x1, z1), ((x0 + x1) / 2, (z0 + z1) / 2)):
            if in_land(x, z):
                if any(k.startswith("water_") and r[0] < x < r[1] and r[2] < z < r[3] for k, r in lots.items()):
                    return False
                continue
            if in_gym_sea(x, z):
                return False
        return True

    def on_sea(x0, x1, z0, z1):
        """四角がぜんぶ今の陸の外（台は陸の部分だけに作るので、海の上の部品のまわりは海のまま）"""
        n = 4
        for a in range(n + 1):
            for b in range(n + 1):
                x, z = x0 + (x1 - x0) * a / n, z0 + (z1 - z0) * b / n
                if in_land(x, z) or in_land(x, z + 1):
                    return False
                if in_gym_sea(x, z):
                    return False
        return True

    def free(x0, x1, z0, z1, placed, skip=()):
        for key, r in list(obstacles.items()) + [("placed", q) for q in placed]:
            if key in skip:
                continue
            if x0 < r[1] and r[0] < x1 and z0 < r[3] and r[2] < z1:
                return False
        if skip:
            return True  # 決めた場所（川の上の橋）は、道すじと柱は見ない（橋そのものが道）
        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        hw, hd = (x1 - x0) / 2, (z1 - z0) / 2
        for px, pz, rr in points:
            if abs(px - cx) < hw + rr and abs(pz - cz) < hd + rr:
                return False
        for a, b, hwid in paths:
            # 四角の 4 辺の点と中心で、道すじに近すぎないか（細かい名所は 2 studs きざみで見る）
            n = max(2, int(max(x1 - x0, z1 - z0) / 2))
            for k in range(n + 1):
                t = k / n
                for qx, qz in ((x0 + (x1 - x0) * t, z0), (x0 + (x1 - x0) * t, z1), (x0, z0 + (z1 - z0) * t), (x1, z0 + (z1 - z0) * t), (cx, z0 + (z1 - z0) * t)):
                    if seg_dist(qx, qz, a, b) < hwid:
                        return False
        return True

    kits = load_kits()

    def footprint(lid):
        """(land の外わく x0, x1, y0, y1, 高さ), 部品の名前, 当たり, 部品ごとのずれ, 海の上に出す部品の外わく"""
        k = kits.get(lid)
        if k:
            return k["land"], k["meshes"], k["colliders"], k["offsets"], k["sea"]
        w, d = SIZE.get(lid, DEFAULT_SIZE)
        return (-w / 2, w / 2, -d / 2, d / 2, 6.0), [], [], {}, None

    def rot_rect(fp, turn, x, z):
        """Blender の外わく（x, y）を、向き turn で街の座標の四角に（正面 −Y → turn 0 で北〔−z〕）"""
        bx0, bx1, by0, by1 = fp[:4]
        pts = [(bx0, by0), (bx1, by0), (bx1, by1), (bx0, by1)]
        out = []
        for px, py in pts:
            # Blender の y = 街の −z（turn 0）。turn は上から見て時計まわり
            tx, tz = px, py
            a = math.radians(turn)
            rx, rz = tx * math.cos(a) - tz * math.sin(a), tx * math.sin(a) + tz * math.cos(a)
            out.append((x + rx, z + rz))
        # 小数 3 けたにそろえる（Windows と Linux の cos・sin の最後のけたのずれで、重なりの判定が変わらないように）
        return tuple(round(v, 3) for v in (min(p[0] for p in out), max(p[0] for p in out), min(p[1] for p in out), max(p[1] for p in out)))

    # 都市高速の環状線（Town13HighwayLayout.json の ring・動かしたあとの座標）の内か外かを、本物の地図とそろえる
    # （オーナー 2026-12-10「例えば、アクロスは環状線の中にあります」。本物の線に近い名所〔RR.SIDE_KM〕は決めない）
    RINGP = [tuple(p[:2]) for p in hwy["ring"]]
    LATLON = {i: (la, lo) for i, n, a, la, lo, st in L.L}

    targets = {r["id"]: r for r in data["landmarks"]}
    order = sorted((i for i, n, a, la, lo, st in L.L if st == "new"), key=lambda i: targets[i]["km"])
    placed_rects, rows, report, sea_keep = [], [], [], []  # sea_keep = 海のままにする四角（船・桟橋の下）
    for lid in order:
        t = dict(targets[lid])
        fp, meshes, colliders, offsets, sea = footprint(lid)
        # 遠い名所（PUSH_KM より遠い）の目安が今の街の四角の中に入ったら、扉からの向きはそのまま、街の四角のすぐ外へ出す（地図どおりの並び・空き地なし）
        if t["km"] > PUSH_KM and in_land(t["x"], t["z"]):
            t["x"], t["z"] = push_out(t["x"], t["z"], max(fp[1] - fp[0], fp[3] - fp[2]) / 2 + MARGIN + 2.0, BASE_R)
        if lid in FIXED:
            x, z, turn = FIXED[lid]
            rr = rot_rect(fp, turn, x, z)
            g = (rr[0] - MARGIN, rr[1] + MARGIN, rr[2] - MARGIN, rr[3] + MARGIN)
            hit = [k for k, q in list(obstacles.items()) + [("placed", q) for q in placed_rects] if k not in FIXED_SKIP[lid] and g[0] < q[1] and q[0] < g[1] and g[2] < q[3] and q[2] < g[3]]
            assert not hit, "決めた場所がほかと重なる: %s %s" % (lid, hit)
            best = (0.0, x, z, rr, turn)
        else:
            # 正面を扉（0, 0）へ: 名所から扉への向き。turn 0 = 正面が −z。海の上に出す部品がある名所（船）は、4 つの向きをためす
            ang = math.degrees(math.atan2(-t["x"], -t["z"]))  # 扉の方角（x 右・z 前）
            face = (round(((180 - ang) % 360) / 90) * 90) % 360
            turns = [face] if sea is None else [0, 90, 180, 270]
            side = RR.want(*LATLON[lid])
            best = pending = None
            r = 0.0
            while r <= MAX_R and best is None:
                n = max(1, int(2 * math.pi * r / STEP)) if r > 0 else 1
                cands = []
                for k in range(n):
                    a = 2 * math.pi * k / n
                    x, z = round(t["x"] + r * math.cos(a), 3), round(t["z"] + r * math.sin(a), 3)  # OS ごとのずれをなくす
                    if side is not None and inside(RINGP, x, z) != side:
                        continue
                    for turn in turns:
                        rr = rot_rect(fp, turn, x, z)
                        g = (rr[0] - MARGIN, rr[1] + MARGIN, rr[2] - MARGIN, rr[3] + MARGIN)
                        if not (on_land(*g) and free(*g, placed_rects)):
                            continue
                        if sea is not None:
                            sr = rot_rect(sea, turn, x, z)
                            if not (on_sea(*sr) and free(*sr, placed_rects)):
                                continue
                        # 今の街の中の名所は、なるべく今の陸の中に（港のふ頭や海のむこうへ飛ばさない）
                        out_pen = 60.0 if (in_land(t["x"], t["z"]) and not in_land(x, z)) else 0.0
                        # 外に出した名所は、今の街の中へもどさない（台が街の外にあるように）
                        if not in_land(t["x"], t["z"]) and touches_land(rr):
                            out_pen += 200.0
                        # 那珂川（x −77.5）の反対の岸へは渡らない（天神の名所が博多の側へ行かないように）
                        if in_land(t["x"], t["z"]) and (t["x"] < RIVER_X) != (x < RIVER_X):
                            out_pen += 80.0
                        cands.append((round(math.hypot(x - t["x"], z - t["z"]) + out_pen, 6), x, z, rr, turn))
                if cands and min(cands)[0] <= r + STEP:
                    best = min(cands)
                elif cands:
                    pending = min(cands) if pending is None or min(cands) < pending else pending
                    if pending[0] <= r + STEP:
                        best = pending
                r += STEP
            best = best or pending
        assert best is not None, "置ける所が見つからない: %s %s" % (lid, t["name"])
        _, x, z, rr, turn = best
        placed_rects.append((rr[0] - MARGIN, rr[1] + MARGIN, rr[2] - MARGIN, rr[3] + MARGIN))
        if sea is not None:
            sr = rot_rect(sea, turn, x, z)
            placed_rects.append(sr)
            rr = (min(rr[0], sr[0]), max(rr[1], sr[1]), min(rr[2], sr[2]), max(rr[3], sr[3]))
        pad = None if sea is None else rot_rect(fp, turn, x, z)
        row = {"id": lid, "label": t["name"], "group": GROUP.get(lid, "other"), "x": round(x, 1), "z": round(z, 1), "turn": turn,
               "rect": [round(v, 2) for v in rr], "top": round(fp[4], 2), "meshes": meshes, "colliders": colliders,
               "build": True, "km": t["km"], "moved": round(math.hypot(x - t["x"], z - t["z"]), 1)}
        if offsets:
            row["offsets"] = offsets
        row["_pad"] = pad or rr  # 台を作る四角（海の上の部品はのぞく）
        if sea is not None:
            sea_keep.append(rot_rect(sea, turn, x, z))
        rows.append(row)
        report.append((lid, t["name"], round(math.hypot(x - t["x"], z - t["z"]), 1)))

    # ---- 陸: 今の陸の外の名所に台（外わく＋PAD）を作り、台どうしと今の陸を、いちばん短い道（最小全域木）でつなぐ ----
    pads = {}
    for row in rows:
        r = row.pop("_pad")
        if rect_in_land(r):
            continue  # 今の陸の中
        pads[row["id"]] = [round(r[0] - PAD, 1), round(r[1] + PAD, 1), round(r[2] - PAD, 1), round(r[3] + PAD, 1)]
    # 点（node）= 今の陸のかたまり（動かさない陸・地区ごと）と名所の台。かたまりは四角の一覧
    groups = {}
    for g, r in BASE:
        if tuple(r) in NO_PATH:
            continue  # 道の口にしない陸（ショッピングモールのまわりは駐車場などの当たりで、道の口がふさがる・PC 確認 2026-12-10）
        groups.setdefault(g, []).append(r)
    nodes = [(g, groups[g]) for g in ["town"] + [d[0] for d in DIST]] + [(k, [v]) for k, v in sorted(pads.items())]
    def rect_gap1(p, q):
        """2 つの四角のいちばん近い点どうし（a, b）と、その間の長さ"""
        ax = min(max(p[0], q[0]), p[1]); bx = min(max(ax, q[0]), q[1])
        if p[1] < q[0]:
            ax, bx = p[1], q[0]
        elif q[1] < p[0]:
            ax, bx = p[0], q[1]
        else:
            ax = bx = (max(p[0], q[0]) + min(p[1], q[1])) / 2
        if p[3] < q[2]:
            az, bz = p[3], q[2]
        elif q[3] < p[2]:
            az, bz = p[2], q[3]
        else:
            az = bz = (max(p[2], q[2]) + min(p[3], q[3])) / 2
        return (ax, az), (bx, bz), math.hypot(bx - ax, bz - az)
    def rect_gap(P, Q):
        """2 つのかたまり（四角の一覧）のいちばん近い所"""
        return min((rect_gap1(p, q) for p in P for q in Q), key=lambda v: (v[2], v[0], v[1]))
    edges = []
    for i in range(len(nodes)):
        for j in range(i + 1, len(nodes)):
            a, b, d = rect_gap(nodes[i][1], nodes[j][1])
            edges.append((d, i, j, a, b))
    edges.sort()
    parent = list(range(len(nodes)))
    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    paths, bridges = [], []
    for d, i, j, a, b in edges:
        ri, rj = root(i), root(j)
        if ri == rj:
            continue
        parent[ri] = rj
        if d < 0.5:
            continue  # くっついている
        gi, gj = ISLAND_GROUP.get(nodes[i][0], ""), ISLAND_GROUP.get(nodes[j][0], "")
        kind = "bridge" if gi != gj else "land"  # 島と島・島と本土は橋、同じ島・本土どうしは陸の道
        # 道は両はしの台に PAD だけ入る（すき間が出ないように）
        seg = math.hypot(b[0] - a[0], b[1] - a[1])
        ux, uz = (b[0] - a[0]) / seg, (b[1] - a[1]) / seg
        a2 = [round(a[0] - ux * PAD, 1), round(a[1] - uz * PAD, 1)]
        b2 = [round(b[0] + ux * PAD, 1), round(b[1] + uz * PAD, 1)]
        item = {"id": "%s__%s" % (nodes[i][0], nodes[j][0]), "a": a2, "b": b2, "w": BRIDGE_W if kind == "bridge" else PATH_W}
        (bridges if kind == "bridge" else paths).append(item)
        # MALL-MOVE-SE-001（Codex 指摘）: 道・橋は、道はばも入れてモールの区画（広場と建物）を横切らない
        # 区画の四角と、道の中心線の近さ（線分と四角の 4 辺・4 つのかど）で見る（点を取って見ると、かどを横切るのを見落とすため）
        mr = obstacles["lot_mall"]
        hw = item["w"] / 2
        inside_r = lambda x, z: mr[0] < x < mr[1] and mr[2] < z < mr[3]
        corners = [(mr[0], mr[2]), (mr[1], mr[2]), (mr[1], mr[3]), (mr[0], mr[3])]
        near = inside_r(*a2) or inside_r(*b2) or any(seg_dist(cx, cz, a2, b2) < hw for cx, cz in corners)
        for e in range(4):
            pp, qq = corners[e], corners[(e + 1) % 4]
            near = near or seg_dist(a2[0], a2[1], pp, qq) < hw or seg_dist(b2[0], b2[1], pp, qq) < hw
            d1 = (b2[0] - a2[0]) * (pp[1] - a2[1]) - (b2[1] - a2[1]) * (pp[0] - a2[0])
            d2 = (b2[0] - a2[0]) * (qq[1] - a2[1]) - (b2[1] - a2[1]) * (qq[0] - a2[0])
            d3 = (qq[0] - pp[0]) * (a2[1] - pp[1]) - (qq[1] - pp[1]) * (a2[0] - pp[0])
            d4 = (qq[0] - pp[0]) * (b2[1] - pp[1]) - (qq[1] - pp[1]) * (b2[0] - pp[0])
            near = near or (d1 * d2 < 0 and d3 * d4 < 0)
        assert not near, "道がモールの区画を横切る: %s" % item["id"]
    # 台どうしの重なりと今の陸との重なりを切る（同じ高さの面が重なると、ちらつく）
    land_rects = []
    for lid, r in sorted(pads.items()):
        pieces = [r]
        for c in BASE_R + land_rects + [list(q) for q in sea_keep]:
            pieces = [q for p in pieces for q in minus(p, c)]
        land_rects.extend([[round(v, 1) for v in q] for q in pieces if q[1] - q[0] > 0.3 and q[3] - q[2] > 0.3])
    # 拡張エリアの陸と名所の台が同じ高さで重ならないように、台の重なる所を切る。名所そのものは動かさない
    if EXPANDED:
        trimmed = []
        for r in land_rects:
            pieces = [r]
            for c in EXPANDED:
                pieces = [q for p in pieces for q in minus(p, c)]
            trimmed.extend([round(v, 1) for v in q] for q in pieces)
        land_rects = trimmed
        for c in EXPANDED:
            assert not any(c[0] < r[1] and r[0] < c[1] and c[2] < r[3] and r[2] < c[3] for r in BASE_R), c
    allx = [v for r in BASE_R + [list(c) for c in EXPANDED] for v in r[:2]] + [v for r in land_rects for v in r[:2]] + [p[k][0] for p in paths + bridges for k in ("a", "b")]
    allz = [v for r in BASE_R + [list(c) for c in EXPANDED] for v in r[2:]] + [v for r in land_rects for v in r[2:]] + [p[k][1] for p in paths + bridges for k in ("a", "b")]
    bounds = [min(allx), max(allx), min(allz), max(allz)]
    gi0, gi1 = int(math.floor(bounds[0] / GRID)) - 2, int(math.floor(bounds[1] / GRID)) + 2
    gj0, gj1 = int(math.floor(bounds[2] / GRID)) - 2, int(math.floor(bounds[3] / GRID)) + 2
    outer = [gi0 * GRID, (gi1 + 1) * GRID, gj0 * GRID, (gj1 + 1) * GRID]
    def land_dist(x, z):
        best = 1e9
        for r in BASE_R + land_rects + list(EXPANDED):
            dx = max(r[0] - x, 0, x - r[1]); dz = max(r[2] - z, 0, z - r[3])
            best = min(best, math.hypot(dx, dz))
        for p in paths + bridges:
            best = min(best, seg_dist(x, z, p["a"], p["b"]) - p["w"] / 2)
        return best
    walls = set()
    for i in range(gi0, gi1 + 1):
        for j in range(gj0, gj1 + 1):
            x0, x1, z0, z1 = i * GRID, (i + 1) * GRID, j * GRID, (j + 1) * GRID
            if rect_in_land((x0, x1, z0, z1)):
                continue
            # 陸から 1 ます（40）より遠い海だけ壁（ますの 4 すみと中心が、どれも陸から 40 より遠い）
            if min(land_dist(x, z) for x, z in ((x0, z0), (x1, z0), (x0, z1), (x1, z1), ((x0 + x1) / 2, (z0 + z1) / 2))) > GRID:
                walls.add((i, j))
    wall_rects = runs(walls)

    # ---- 確かめ: 名所（新しい 74 か所と LandmarkBook の今の名所）が、環状線の内か外か本物とそろっているか ----
    pos = {r["id"]: (r["x"], r["z"]) for r in rows}
    book = read(os.path.join(ROOT, "src", "shared", "LandmarkBook.luau"))
    for m in re.finditer(r'id = "(lm_\w+)", name = "[^"]+", at = \{ \{ (-?[\d.]+), (-?[\d.]+) \}', book):
        pos.setdefault(m.group(1), shift_pt(float(m.group(2)), float(m.group(3))))
    side_bad = []
    for lid, (x, z) in sorted(pos.items()):
        if lid not in LATLON or lid in RR.EXCEPT:
            continue
        w = RR.want(*LATLON[lid])
        if w is not None and inside(RINGP, x, z) != w:
            side_bad.append("%s（本物は環状線の%s）" % (lid, "内" if w else "外"))
    if side_bad:
        print("環状線の内と外が本物とちがう名所:", "、".join(side_bad))
        sys.exit(1)

    out = {"_comment": "TOWN-LM100 段階 1（scripts/gen-town13-lm100.py が作る・手で直さない）。新しい名所の置き場所。x, z = 街の座標（TOWN-RELAYOUT の地区を動かしたあと）・turn = 度（0 = 正面が北 −z）・rect = 外わく。"
                       "meshes = Assets.Town13 の MeshPart の名前（基準点 = 底のまん中）。colliders = Town13Colliders.json と同じ形（部品の基準点から）。build = false はほかの ID が作る（場所だけ）",
           "landmarks": rows}
    land = {"_comment": "TOWN-LM100（scripts/gen-town13-lm100.py が作る）。座標はぜんぶ地区を動かしたあと（TOWN-RELAYOUT・ゲームは K.wr / raw で置く）。"
                        "land = 今の陸（Town13Districts.json の keep と地区ごとの land を動かした所）の外の名所の台（[x0, x1, z0, z1]）・"
                        "paths = 台と台・今の陸のかたまりをつなぐ陸の道（a → b・はば w・上の面は陸より 0.02 低い）・bridges = 島へわたる橋（上の面 0.35）・"
                        "walls = 見えない壁の四角（陸から 1 ます〔%d studs〕より遠い海。ジムの下は FukuokaTown が切りぬく）・outer = いちばん外の壁の内がわ・bounds = 陸の広さ" % GRID,
            "grid": GRID, "land": land_rects, "paths": paths, "bridges": bridges, "walls": wall_rects, "outer": outer, "bounds": bounds}
    text = json.dumps(out, ensure_ascii=False, indent=1) + "\n"
    text_land = json.dumps(land, ensure_ascii=False, indent=1) + "\n"
    if check:
        ok = os.path.exists(OUT) and read(OUT) == text and os.path.exists(OUT_LAND) and read(OUT_LAND) == text_land
        print("同じ" if ok else "ちがう（python scripts/gen-town13-lm100.py で書き直す）")
        if not ok:  # どこがちがうかを少しだけ出す（OS ごとの小数のずれをさがすため）
            import difflib
            for path, want in ((OUT, text), (OUT_LAND, text_land)):
                have = read(path) if os.path.exists(path) else ""
                if have != want:
                    d = list(difflib.unified_diff(have.splitlines(), want.splitlines(), path, "generated", n=1, lineterm=""))
                    print("\n".join(d[:40]))
        sys.exit(0 if ok else 1)
    open(OUT, "w", encoding="utf-8").write(text)
    open(OUT_LAND, "w", encoding="utf-8").write(text_land)
    far = sorted(report, key=lambda r: -r[2])[:8]
    print("名所 %d・台 %d・道 %d・橋 %d・壁の四角 %d・広さ %s・外わく %s" % (len(rows), len(land_rects), len(paths), len(bridges), len(wall_rects), bounds, outer))
    print("さがして動いた量が大きい所:", far)


if __name__ == "__main__":
    main()
