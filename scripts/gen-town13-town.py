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
import math
import os
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), os.pardir))
SPEC = os.path.join(ROOT, "experiments", "real_block", "shared", "RealBlockSpec.luau")
KITS = os.path.join(ROOT, "assets", "studio", "build_real_block.luau")
HITS = os.path.join(ROOT, "experiments", "real_block", "shared", "LandmarkColliders.json")
LAYOUT = os.path.join(ROOT, "src", "shared", "Town13Layout.luau")
TRAFFIC = os.path.join(ROOT, "src", "shared", "Town13TrafficLayout.json")  # TOWN-022（読むだけ。こちらは Town13Town.json の houses を読まない）
OUT_TOWN = os.path.join(ROOT, "src", "shared", "Town13Town.json")
OUT_HITS = os.path.join(ROOT, "src", "shared", "Town13Colliders.json")
# 作り直したランドマーク（TOWN-029〜）: 部品 → (台本の kit JSON, その中のメッシュの名前)。外わくと当たりは、build_real_block.luau と
# LandmarkColliders.json の代わりに、この JSON の min_studs・max_studs・colliders を使う（置く場所・向き・id は変えない）
REMADE = {
    "terminal_b": ("docs/proposals/town13_airport/town13_airport_kit.json", "t13_terminal"),  # TOWN-029（PR #204）
    "redbrick_b": ("assets/meshes/town13/hero_redbrick_kit.json", "hero_redbrick"),  # HERO-REDBRICK-001（入口の石段の当たりを足した）
}
# 別の名前の部品に入れかえる名所（id・場所・向き・外わくの x と z は同じ。高さと当たりは新しい部品から）
SWAP = {"dome_b": "t13m_dome"}  # TOWN-035（PR #212）。前の dome_b は build_town13.luau に残す
# STAGE_J に無い、あとから足した名所（街の座標）。rect = 建物の外わく（ezo はレールの先とすべり台が、高い所と建物のすぐ横で外に出る）
EXTRA = [
    # TOWN-035（PR #212）。TOWN-039: ドームといっしょに x +95（前は x 173.5・外わく x 164.2〜182.8）
    {"id": "ezo", "kit": "t13m_ezo", "label": "ドームのとなりの遊びのビル", "x": 268.5, "z": 58.0, "turn": 0, "rect": [259.2, 277.8, 50.0, 64.9]},
]
NEW_KIT, NEW_HITS = "assets/meshes/town13/t13m_kit.json", "assets/meshes/town13/t13m_colliders.json"  # SWAP と EXTRA の部品の外わく（min・max）と当たり（TOWN-035）

K = (1 / 13) / 0.28  # m → 1/13 の studs
BAY, GROUND_FLOOR, FLOOR, DEPTH_BAYS = 2.6 * K, 4.2 * K, 3.4 * K, 10
GAP, LANE = 1.0, 3.2
# 港へ移す 2 つ（街の座標の、部品の基準点。正面は北 = 海の側）。ほかは試作の場所から計算する
# TOWN-038: 扉を出て左（長浜の鮮魚市場は、実物でもジムの左の海ぞい）へ。魚市場は那珂川の西の岸と広場の屋台の間、港のタワーは魚市場の前の川の口
# （前は扉の右 x 24〜72 だった）。那珂川からの橋〔z 22〜30〕の着く所は、魚市場と川の間〔x −70.5〜−66〕をあけてある
# 博多駅まわりの区画（試作の x = 58）の間のビルを、実物の高さに寄せる（PLATEAU の博多駅 ±300 m: 中央 31.6 m・75% 41.1 m・90% 51.0 m。
# docs/proposals/LOOK_REAL_2026-12-03.md 3・5 章、オーナー 2026-12-04「博多駅まわりを直して」）。前は a・b・d / e・h（14〜35 m）。
# 今ある部品の型だけを使う（新しいアップロードなし）。1 行の間口は前と同じ窓 26 個分（d 9 + c 8 + d 9・g 10 + i 16）なので、区画の外わくは変わらない
BLOCK_KEYS = {(58.0, 6.0, 1): (["d", "c", "d"], ["g", "i"])}
HARBOR = {"market_b": (-50.5, 14.0), "porttower_b": (-62.0, 6.0)}
# TOWN-039: 扉の右は、ジムからの実際の距離の順（大濠公園 約 1.4 km → 百道 約 2.7〜3.5 km）。大濠の池を扉の側へ（Town13Layout.REALMAP.ohori）、
# 百道のドーム・博物館・商業施設は、池の先へ x +95（REALMAP.momochi と同じ）。海のタワーは百道の西のはし（ドームのとなりのビルの南・博物館の北）。
# 浮見堂（ukimido_b）とお城のやぐらは動かさない（池の東の岸と、そのとなりの城跡になる）
MOMOCHI = {"dome_b": (219.3, 69.0), "museum_b": (265.9, 130.6), "mall_b": (221.2, 127.8), "seatower_b": (269.0, 100.9)}
MOVED = dict(HARBOR, **MOMOCHI)
# こわせる小さな店と家（assets/blender/real_house_kit.py の house_kit.json と同じ数）: 部品 → (はば, 奥行き, 当たりの高さ, 呼び名)
HOUSE_KITS = {
    "house_a": (2.143, 2.857, 3.022, "店"), "house_b": (2.857, 2.857, 3.956, "店"), "house_c": (2.857, 2.857, 5.824, "店"),
    "house_d": (2.857, 2.143, 3.242, "家"), "house_e": (2.143, 2.857, 3.242, "家"),
}
# 置く所（x0, x1, z0, z1, 数の上限, 部品の並び）。この中の、空いた所だけに置く
HOUSE_ZONES = (
    ("天神と港の間", -30, 88, 36, 63.5, 46, "adbeaced"),
    ("大濠の北", 92, 183, 34.5, 54, 24, "dedeadeb"),  # TOWN-039: 前は「百道（ドームの西）」x 160〜283。池が扉の側へ来たので、池と海の道の間
    ("博多駅の西", -223, -191, 74, 148, 14, "adebde"),  # TOWN-038: 博多の側を 40 だけ左へ動かしたので、いっしょに動かす
    ("大濠の南", 164, 283, 152, 282, 24, "deadebde"),
    ("那珂川の西の岸", -70, -31, 64, 155, 20, "edabdcea"),  # TOWN-038: 那珂川を動かして空いた所（天神の東どなり）
)
HOUSE_PITCH_X, HOUSE_PITCH_Z = 4.2, 7.0  # 横どなりのすき間は体（2）より細い・前後の列の間は約 4（歩ける）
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
assert len(LOTS) >= 12, "Town13Layout.LOTS が読めない: %d" % len(LOTS)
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
remade = {}
for name, (path, mesh) in REMADE.items():
    info = json.load(open(os.path.join(ROOT, path), encoding="utf-8"))[mesh]
    assert name in kits and len(info["colliders"]) > 0, name
    kits[name] = (list(info["min_studs"]), list(info["max_studs"]))
    remade[name] = info["colliders"]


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
new_hits = json.load(open(os.path.join(ROOT, NEW_HITS), encoding="utf-8"))
kits.update({k: (v["min"], v["max"]) for k, v in json.load(open(os.path.join(ROOT, NEW_KIT), encoding="utf-8"))["parts"].items()})
for q in landmarks:
    if q["kit"] in SWAP:
        old, new = kits[q["kit"]], kits[SWAP[q["kit"]]]
        assert old[0][:2] == new[0][:2] and old[1][:2] == new[1][:2], "入れかえる部品の外わくがちがう: " + q["kit"]
        q["kit"], q["top"] = SWAP[q["kit"]], r3(new[1][2])
        remade[q["kit"]] = new_hits[q["kit"]]
for e in EXTRA:
    lo, hi = kits[e["kit"]]
    landmarks.append(dict(e, x=r3(e["x"]), z=r3(e["z"]), rect=[r3(v) for v in e["rect"]], top=r3(hi[2])))
    remade[e["kit"]] = new_hits[e["kit"]]

fillers = []
depth = DEPTH_BAYS * BAY
for m in re.finditer(r"\{ x = (-?[\d.]+), z = (-?[\d.]+), side = (-?1), front = \{([^}]*)\}, back = \{([^}]*)\} \}", stage):
    bx, bz, side = float(m.group(1)), float(m.group(2)), int(m.group(3))
    for keys, z, south in ((m.group(4), side * (bz + depth / 2), side < 0), (m.group(5), side * (bz + depth + LANE + depth / 2), side > 0)):
        keys = re.findall(r"\"(\w)\"", keys)
        if (bx, bz, side) in BLOCK_KEYS:
            keys = BLOCK_KEYS[(bx, bz, side)][0 if keys == re.findall(r"\"(\w)\"", m.group(4)) else 1]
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
    if q["kit"] in HARBOR and not (harbor[0] <= q["rect"][0] and q["rect"][1] <= harbor[1] and harbor[2] <= q["rect"][2] and q["rect"][3] <= harbor[3]):
        problems.append("%s が港の区画から出る: %s" % (q["id"], q["rect"]))
# 区画どうしは、地区ごとに動かしたあと（Town13Districts.json の part のずれ・まん中の点で決める）でくらべる。
# MALL-MOVE-SE-001: モール（動かない陸）を南へ動かし、春日神社の区画（動かす前の数字）と数字の上で重なるため
DIST = json.load(open(os.path.join(ROOT, "src", "shared", "Town13Districts.json"), encoding="utf-8"))["districts"]


def moved_lot(r):
    cx, cz = (r[0] + r[1]) / 2, (r[2] + r[3]) / 2
    for d in DIST:
        for q in d["part"]:
            if q[0] <= cx < q[1] and q[2] <= cz < q[3]:
                return (r[0] + d["dx"], r[1] + d["dx"], r[2] + d["dz"], r[3] + d["dz"])
    return r


# MALL-MOVE-SE-001（Codex 指摘）: Town13Mall は動かす前の場所に作ってから MALL_MOVE だけずらす。動かす前の場所が地区の part にかかると、
# K.w のずれで部品の一部だけ別の所へ行くので、かからないことを確かめる。動かしたあとの区画は、どの地区の陸（動かしたあと）とも重ならないこと
mm = re.search(r"MALL_MOVE = \{ dx = (-?[\d.]+), dz = (-?[\d.]+) \}", layout)
assert mm and "mall" in LOTS, "Town13Layout.MALL_MOVE と LOTS.mall が読めない"
if True:
    mdx, mdz = float(mm.group(1)), float(mm.group(2))
    m = LOTS["mall"]
    old_mall = (m[0] - mdx, m[1] - mdx, m[2] - mdz, m[3] - mdz)
    for d in DIST:
        for q in d["part"]:
            if hit(old_mall, q):
                problems.append("モールの動かす前の場所 %s が地区 %s の part にかかる" % (old_mall, d["key"]))
        for q in d["land"]:
            if hit(m, (q[0] + d["dx"], q[1] + d["dx"], q[2] + d["dz"], q[3] + d["dz"])):
                problems.append("モールの区画が地区 %s の陸（動かしたあと）と重なる" % d["key"])

names = list(LOTS)
for i, a in enumerate(names):
    for b in names[i + 1:]:
        if hit(moved_lot(LOTS[a]), moved_lot(LOTS[b])):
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
    if side < 0:  # TOWN-039: 大通りは大濠の池の区画の手前で終わる。浮見堂と池の間の横の道（西の通り）を作るため、池の区画の東のはしも、ならびに入れる
        row = sorted(row + [[LOTS["ohori"][0], LOTS["ohori"][1], LOTS["ohori"][2], edge]])
    for a, b in zip(row, row[1:]):
        gap = b[0] - a[1]
        if not 3.0 <= gap <= 16.0 or hit((a[1], b[0], edge - 1, edge + 1), LOTS["river"]) or not roads["avenue"][0] < (a[1] + b[0]) / 2 < roads["avenue"][1]:  # TOWN-039: 大通りのない所（池の先の百道）には作らない
            continue
        w = min(gap - 0.4, 3.12)
        x = (a[1] + b[0]) / 2
        stop = limit
        for _, r in things + [("airport", LOTS["airport"])]:  # TOWN-038: 滑走路の区画の手前でも止める（さくがターミナルのすぐうしろに来た）
            if r[0] < x + w / 2 and x - w / 2 < r[1]:
                if side < 0 and r[3] < edge - 0.5:
                    stop = max(stop, r[3] + 0.5)
                elif side > 0 and r[2] > edge + 0.5:
                    stop = min(stop, r[2] - 0.5)
        if abs(stop - edge) >= 8:
            streets.append({"x": r3(x), "w": r3(w), "z0": r3(min(stop, edge)), "z1": r3(max(stop, edge))})
# ---- こわせる小さな店と家（h001〜）。置く順番で id が決まるので、公開したあとは、上の表や間かくを変えない ----
def along(points, step=0.5):
    """折れ線の上の点を step ごとに"""
    for (ax, az), (bx, bz) in zip(points, points[1:]):
        n = max(1, int(math.hypot(bx - ax, bz - az) / step))
        for k in range(n + 1):
            yield ax + (bx - ax) * k / n, az + (bz - az) * k / n


def near(rect, p, gap):
    """点 p から四角までのきょりが gap より近い"""
    return math.hypot(max(rect[0] - p[0], 0, p[0] - rect[1]), max(rect[2] - p[1], 0, p[1] - rect[3])) < gap


# 車の道すじ・高架（床と駅の坂の分もふくめて広め）・柱。家と店は、この近くに置かない
traffic = json.load(open(TRAFFIC, encoding="utf-8"))
spots = []
for q in traffic["roads"]:
    if q.get("y"):
        continue  # TOWN-040: 都市高速の車（高架の上）は家と店の場所に関係ない（柱は gen-town13-highway.py が家をよけて立てる）
    spots += [(p, 2.2) for p in along(q["loop"])]
for q in traffic["rails"]:
    # 高架の床の半分 + 駅の坂（はば 2）と、ホームの出っぱりの分。低い高架（床 4 studs まで）も同じに数える
    side = q["deckW"] / 2 + (4.5 if q.get("stations") else 1.0)
    spots += [(p, side) for p in along(q["center"])]
    spots += [((p[0], p[1]) if isinstance(p, list) else (p["x"], p["z"]), 2.5) for p in (q.get("pillars") or [])]
assert len(spots) > 500, "Town13TrafficLayout.json が読めない"


def clear_of_traffic(rect):
    return not any(near(rect, p, g) for p, g in spots)


houses = []
blocked = [(r, 2.3) for _, r in things] + [(r, 0.6) for r in LOTS.values()] + [(r, 0.4) for r in roads.values()]
blocked += [((q["x"] - q["w"] / 2, q["x"] + q["w"] / 2, q["z0"], q["z1"]), 0.4) for q in streets]
for zone, x0, x1, z0, z1, most, order in HOUSE_ZONES:
    count, row = 0, 0
    z = z0 + 2.0
    while z <= z1 - 2.0 and count < most:
        x = x0 + 2.0
        col = 0
        while x <= x1 - 2.0 and count < most:
            kit = "house_" + order[(col + row * 3) % len(order)]
            w, d, top, label = HOUSE_KITS[kit]
            rect = (x - w / 2, x + w / 2, z - d / 2, z + d / 2)
            inside = LAND[0] + 2 <= rect[0] and rect[1] <= LAND[1] - 2 and rect[2] >= LAND[2] + 2 and rect[3] <= LAND[3] - 2
            if inside and not any(hit(rect, r, g) for r, g in blocked) and clear_of_traffic(rect):
                count += 1
                houses.append({"id": "h%03d" % (len(houses) + 1), "kit": kit, "label": label, "x": r3(x), "z": r3(z), "turn": 180 if row % 2 else 0,
                               "rect": [r3(v) for v in rect], "top": top})
            x += HOUSE_PITCH_X
            col += 1
        z += HOUSE_PITCH_Z
        row += 1
    print("家と店: %s %d" % (zone, count))
for i, a in enumerate(houses):
    for b in houses[i + 1:]:
        if hit(a["rect"], b["rect"], 0.9):
            problems.append("%s と %s が近すぎる" % (a["id"], b["id"]))
if len(houses) < 100:
    problems.append("家と店が 100 より少ない: %d" % len(houses))

crossings = []
for x in sorted({q["x"] for q in streets}):  # 近すぎる横断歩道は、1 つにする
    if not crossings or x - crossings[-1] > 8:
        crossings.append(x)
if problems:
    print("\n".join("NG: " + p for p in problems))
    sys.exit(1)

hits = json.load(open(HITS, encoding="utf-8"))
hits.update(remade)
town_json = {
    "_comment": "TOWN-019: 1/13 の街のランドマークと間のビルの置く場所（街の座標・studs）。scripts/gen-town13-town.py が書く。手で直さない。x・z = 部品の基準点、turn = 向き（度）、rect = 外わく { x0, x1, z0, z1 }、top = 高さ。streets = 横の道（x = まん中・w = はば・z0〜z1）、crossings = 大通りの横断歩道の x",
    "landmarks": landmarks, "fillers": fillers, "houses": houses, "rooftops": rooftops, "streets": streets, "crossings": crossings,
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
print("OK: ランドマーク %d・間のビル %d・家と店 %d・区画 %d・横の道 %d・横断歩道 %d。重なりなし" % (len(landmarks), len(fillers), len(houses), len(LOTS), len(streets), len(crossings)))
