"""TOWN-019: 1/13 の街の、ランドマークと間のビルの「置く場所の表」を作る（docs/proposals/TOWN_REPLACE_2026-12-01.md）。

使い方:
    python scripts/gen-town13-town.py          # src/shared/Town13Town.json と Town13Colliders.json を書く
    python scripts/gen-town13-town.py --check  # 書かずに、今のファイルと同じか・重ならないかを確かめる（CI）

- 座標は「街の座標」（x = 扉を出て右が＋・z = 扉から前へが＋）。Luau（Town13.luau）と、ほかの ID の計算（乗り物・舁き山・こわせる建物）が同じ表を読む
- もとは、試作の段階 J（experiments/real_block/shared/RealBlockSpec.luau）の並び。ずらし方は src/shared/Town13Layout.luau
- 部品の外わくは assets/studio/build_real_block.luau の min・max（FBX から測った値）、当たりは LandmarkColliders.json（landmark_colliders.py が書く）
- id は、こわせる建物（Brk_<id>）でも使う。**公開したあとは変えない**
"""
import json
import os
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), os.pardir))
SPEC = os.path.join(ROOT, "experiments", "real_block", "shared", "RealBlockSpec.luau")
KITS = os.path.join(ROOT, "assets", "studio", "build_real_block.luau")
HITS = os.path.join(ROOT, "experiments", "real_block", "shared", "LandmarkColliders.json")
LAYOUT = os.path.join(ROOT, "src", "shared", "Town13Layout.luau")
OUT_TOWN = os.path.join(ROOT, "src", "shared", "Town13Town.json")
OUT_HITS = os.path.join(ROOT, "src", "shared", "Town13Colliders.json")

K = (1 / 13) / 0.28  # m → 1/13 の studs
BAY, GROUND_FLOOR, FLOOR, DEPTH_BAYS = 2.6 * K, 4.2 * K, 3.4 * K, 10
GAP, LANE = 1.0, 3.2
# 港へ移す 2 つ（街の座標の、部品の基準点。正面は北 = 海の側）。ほかは試作の場所から計算する
MOVED = {"market_b": (39.6, 12.0), "porttower_b": (68.0, 18.0)}
LABELS = {
    "dome_b": "ドーム", "ukimido_b": "浮見堂", "seatower_b": "海のタワー", "one_b": "天神の大きなビル", "canal_b": "運河のまち", "station_b": "博多駅",
    "museum_b": "百道の博物館", "mall_b": "商業施設", "yagura_b": "お城のやぐら", "twin_b": "2 つならんだ塔", "redbrick_b": "赤れんがの館",
    "pagoda_b": "五重の塔", "terminal_b": "空港のターミナル", "ctower_b": "空港の管制塔", "porttower_b": "港のタワー", "market_b": "魚市場",
}


def read(path):
    return open(path, encoding="utf-8").read()


def num(text, name):
    m = re.search(r"Town13Layout\.%s = (-?[\d.]+)" % name, text)
    assert m, name
    return float(m.group(1))


def rects(text):
    out = {}
    for m in re.finditer(r"(\w+) = \{ owner = \"([\w-]+)\", rect = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+) \} \}", text):
        out[m.group(1)] = tuple(float(v) for v in m.groups()[2:])
    return out


layout = read(LAYOUT)
CENTER_Z, WEST, EAST = num(layout, "CENTER_Z"), num(layout, "WEST_SHIFT"), num(layout, "EAST_SHIFT")
LOTS = rects(layout)
assert len(LOTS) == 12, "Town13Layout.LOTS が読めない: %d" % len(LOTS)
land = re.search(r"LAND = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+) \}", layout)
LAND = tuple(float(v) for v in land.groups())


def shift(x):
    return -WEST if x < -24 else (EAST if x > 30 else 0.0)


def r3(v):
    return round(v + 0.0, 3) + 0.0  # -0.0 を 0.0 に


def town(x, z):
    """試作の (X, Z) → 街の (x, z)"""
    return -(x + shift(x)), z + CENTER_Z


spec = read(SPEC)
stage = spec[spec.index("STAGE_J = {"):]
TYPES = {m.group(1): (int(m.group(2)), int(m.group(3))) for m in re.finditer(r"^\t\t\t(\w) = \{ w = (\d+), floors = (\d+),", stage, re.M)}
assert len(TYPES) == 10
kits = {}
for m in re.finditer(r"^\t(\w+) = \{ model = (\d+), set = \"(\w+)\", min = Vector3\.new\(([^)]*)\), max = Vector3\.new\(([^)]*)\) \}", read(KITS), re.M):
    kits[m.group(1)] = tuple([float(q) for q in m.group(k).split(",")] for k in (4, 5))


def frame(x, z, turn, lo, hi):
    """試作の場所 (x, z)・向き turn（0 か 180）に置いた部品の、街の座標での外わく"""
    s = 1 if turn == 0 else -1
    xs, zs = sorted((s * lo[0], s * hi[0])), sorted((-s * lo[1], -s * hi[1]))
    cx, cz = town(x, z)
    return cx - xs[1], cx - xs[0], cz + zs[0], cz + zs[1]


landmarks = []
for m in re.finditer(r"\{ id = \"(\w+)\", x = (-?[\d.]+), z = (-?[\d.]+), turn = (\d+), scale = 1, kit = true(?:, water = \{ x = (-?[\d.]+), z = (-?[\d.]+), size = Vector3\.new\(([^)]*)\) \})? \}", stage):
    name, x, z, turn = m.group(1), float(m.group(2)), float(m.group(3)), int(m.group(4))
    lo, hi = kits[name]
    rect, at = frame(x, z, turn, lo, hi), town(x, z)
    if name in MOVED:
        dx, dz = MOVED[name][0] - at[0], MOVED[name][1] - at[1]
        rect, at = (rect[0] + dx, rect[1] + dx, rect[2] + dz, rect[3] + dz), MOVED[name]
    row = {"id": name[:-2], "kit": name, "label": LABELS[name], "x": r3(at[0]), "z": r3(at[1]), "turn": (turn + 180) % 360,
           "rect": [r3(v) for v in rect], "top": r3(hi[2])}
    if m.group(5):
        wx, wz = float(m.group(5)), float(m.group(6))
        size = [float(q) for q in m.group(7).split(",")]
        sx = shift(x)
        row["water"] = {"x": r3(-(wx + sx)), "z": r3(wz + CENTER_Z), "w": size[0], "d": size[2]}
    landmarks.append(row)
assert len(landmarks) == 16 and set(LABELS) == {q["kit"] for q in landmarks}, [q["kit"] for q in landmarks]

fillers = []
depth = DEPTH_BAYS * BAY
for m in re.finditer(r"\{ x = (-?[\d.]+), z = (-?[\d.]+), side = (-?1), front = \{([^}]*)\}, back = \{([^}]*)\} \}", stage):
    bx, bz, side = float(m.group(1)), float(m.group(2)), int(m.group(3))
    for keys, z, south in ((m.group(4), side * (bz + depth / 2), side < 0), (m.group(5), side * (bz + depth + LANE + depth / 2), side > 0)):
        keys = re.findall(r"\"(\w)\"", keys)
        left = bx - ((len(keys) - 1) * GAP + sum(TYPES[k][0] * BAY for k in keys)) / 2
        for k in keys:
            w, floors = TYPES[k][0] * BAY, TYPES[k][1]
            mid = left + w / 2
            cx, cz = -(mid + shift(bx)), z + CENTER_Z  # 区画ごと、同じだけずらす
            h = GROUND_FLOOR + (floors - 1) * FLOOR
            fillers.append({"id": "f%02d" % (len(fillers) + 1), "kit": "lite_" + k, "label": "ビル", "x": r3(cx), "z": r3(cz), "turn": 180 if south else 0,
                            "rect": [r3(cx - w / 2), r3(cx + w / 2), r3(cz - depth / 2), r3(cz + depth / 2)], "top": r3(h)})
            left += w + GAP
assert len(fillers) == 48, len(fillers)

roof = re.search(r"ROOFTOPS = \{ \{ x = (-?[\d.]+), z = (-?[\d.]+), floors = (\d+), size = Vector3\.new\(([^)]*)\) \} \}", stage)
rx, rz = town(float(roof.group(1)), float(roof.group(2)))
rs = [float(q) for q in roof.group(4).split(",")]
rooftops = [{"x": r3(rx), "z": r3(rz), "y": r3(GROUND_FLOOR + (int(roof.group(3)) - 1) * FLOOR), "w": rs[0], "h": rs[1], "d": rs[2]}]
host = [f for f in fillers if f["rect"][0] <= rx - rs[0] / 2 and rx + rs[0] / 2 <= f["rect"][1] and f["rect"][2] <= rz - rs[2] / 2 and rz + rs[2] / 2 <= f["rect"][3]]
assert len(host) == 1 and abs(host[0]["top"] - rooftops[0]["y"]) < 0.01, "屋上の台が、ビルの上にない"
rooftops[0]["on"] = host[0]["id"]


def hit(a, b, gap=0.0):
    return a[0] < b[1] + gap and b[0] < a[1] + gap and a[2] < b[3] + gap and b[2] < a[3] + gap


# ---- 重ならないか（四角で比べる） ----
problems = []
things = [(q["id"], q["rect"]) for q in landmarks + fillers]
assert len({n for n, _ in things}) == len(things)
for i, (a, ra) in enumerate(things):
    if not (LAND[0] < ra[0] and ra[1] < LAND[1] and LAND[2] < ra[2] and ra[3] < LAND[3]):
        problems.append("%s が陸の外に出る" % a)
    for b, rb in things[i + 1:]:
        if hit(ra, rb):
            problems.append("%s と %s が重なる" % (a, b))
    for lot, rect in LOTS.items():
        if hit(ra, rect) and not (lot == "harbor" and a in ("market", "porttower")):
            problems.append("%s が区画 %s に入る" % (a, lot))
harbor = LOTS["harbor"]
for q in landmarks:
    if q["kit"] in MOVED and not (harbor[0] <= q["rect"][0] and q["rect"][1] <= harbor[1] and harbor[2] <= q["rect"][2] and q["rect"][3] <= harbor[3]):
        problems.append("%s が港の区画から出る: %s" % (q["id"], q["rect"]))
names = list(LOTS)
for i, a in enumerate(names):
    for b in names[i + 1:]:
        if hit(LOTS[a], LOTS[b]):
            problems.append("区画 %s と %s が重なる" % (a, b))
half = num(layout, "AVENUE") / 2
road = (-1e9, 1e9, CENTER_Z - half + 0.05, CENTER_Z + half - 0.05)
for n, r in things:
    if hit(r, road):
        problems.append("%s が大通りに出る: %s" % (n, r))
# ---- 道の面・横の道・横断歩道（見た目だけ） ----
roads = {}
for m in re.finditer(r"^\t(\w+) = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+) \},",
                     layout[layout.index("Town13Layout.ROADS"):layout.index("Town13Layout.BRIDGES")], re.M):
    roads[m.group(1)] = tuple(float(v) for v in m.groups()[1:])
assert set(roads) == {"avenue", "bay", "south"}, roads
for n, r in roads.items():
    for a, ra in things:
        if hit(ra, r, -0.05):
            problems.append("%s が道 %s に出る" % (a, n))
# 横の道: 大通りに面した物のすき間（3〜16）のまん中を、bay か south の道まで。じゃまな物があれば、その手前で止める
streets = []
for side, limit in ((-1, roads["bay"][3]), (1, roads["south"][2])):
    edge = roads["avenue"][2] if side < 0 else roads["avenue"][3]
    row = sorted(r for _, r in things if (edge - 3.2 < r[3] <= edge + 0.01 if side < 0 else edge - 0.01 <= r[2] < edge + 3.2))
    for a, b in zip(row, row[1:]):
        gap = b[0] - a[1]
        if not 3.0 <= gap <= 16.0 or hit((a[1], b[0], edge - 1, edge + 1), LOTS["river"]):
            continue
        w = min(gap - 0.4, 3.12)
        x = (a[1] + b[0]) / 2
        stop = limit
        for _, r in things:
            if r[0] < x + w / 2 and x - w / 2 < r[1]:
                if side < 0 and r[3] < edge - 0.5:
                    stop = max(stop, r[3] + 0.5)
                elif side > 0 and r[2] > edge + 0.5:
                    stop = min(stop, r[2] - 0.5)
        if abs(stop - edge) >= 8:
            streets.append({"x": r3(x), "w": r3(w), "z0": r3(min(stop, edge)), "z1": r3(max(stop, edge))})
crossings = []
for x in sorted({q["x"] for q in streets}):  # 近すぎる横断歩道は、1 つにする
    if not crossings or x - crossings[-1] > 8:
        crossings.append(x)
if problems:
    print("\n".join("NG: " + p for p in problems))
    sys.exit(1)

hits = json.load(open(HITS, encoding="utf-8"))
town_json = {
    "_comment": "TOWN-019: 1/13 の街のランドマークと間のビルの置く場所（街の座標・studs）。scripts/gen-town13-town.py が書く。手で直さない。x・z = 部品の基準点、turn = 向き（度）、rect = 外わく { x0, x1, z0, z1 }、top = 高さ。streets = 横の道（x = まん中・w = はば・z0〜z1）、crossings = 大通りの横断歩道の x",
    "landmarks": landmarks, "fillers": fillers, "rooftops": rooftops, "streets": streets, "crossings": crossings,
}
text_town = json.dumps(town_json, ensure_ascii=False, indent=1) + "\n"
text_hits = json.dumps({q["kit"]: hits[q["kit"]] for q in landmarks}, separators=(",", ":")) + "\n"
if "--check" in sys.argv:
    for path, text in ((OUT_TOWN, text_town), (OUT_HITS, text_hits)):
        if not os.path.exists(path) or json.load(open(path, encoding="utf-8")) != json.loads(text):
            print("NG: %s が古い。python scripts/gen-town13-town.py を流す" % os.path.relpath(path, ROOT))
            sys.exit(1)
else:
    for path, text in ((OUT_TOWN, text_town), (OUT_HITS, text_hits)):
        open(path, "w", encoding="utf-8", newline="\n").write(text)
print("OK: ランドマーク %d・間のビル %d・区画 %d・横の道 %d・横断歩道 %d。重なりなし" % (len(landmarks), len(fillers), len(LOTS), len(streets), len(crossings)))
