"""TOWN-019: 1/13 の街の、道のはしに置くくり返し部品（並木・ガードレール・自転車・自販機・バス停・マンホール）の表を作る。

使い方:
    python scripts/gen-town13-props.py          # src/shared/Town13Props.json を書く
    python scripts/gen-town13-props.py --check  # 書かずに、今のファイルと同じか・ぶつからないかを確かめる（CI）

- 1 行 = [種類, x, z, 向き（度）, 大きさ（倍）]（今の TownPropsLayout.json と同じ形・街の座標）。種類と形は今の Assets.TownProps のまま
- 置く所: 大通りの両はしと、広場の前の道（bay）の両はし。南の道には、まだ置かない
- よける物: 建物・家・ほかの ID の区画・横の道の口・横断歩道・那珂川・車の道すじ・高架の柱・低い高架・駅の坂
- 太宰府・宝満山・大濠・中洲などの行は、それぞれのモジュールの props() が返す（TownProps がいっしょに置く）
"""
import json
import math
import os
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), os.pardir))
SHARED = os.path.join(ROOT, "src", "shared")
OUT = os.path.join(SHARED, "Town13Props.json")
town = json.load(open(os.path.join(SHARED, "Town13Town.json"), encoding="utf-8"))
traffic = json.load(open(os.path.join(SHARED, "Town13TrafficLayout.json"), encoding="utf-8"))
layout = open(os.path.join(SHARED, "Town13Layout.luau"), encoding="utf-8").read()

# 種類 → (倍率, 道にそった長さの半分, 横の半分, 置く数, 1 つの三角形〔town_props.fbx で数えた〕, ぶつかるか〔Config の PROPS.SOLID〕)
KINDS = {
    "tree_a": (0.5, 0.62, 0.62, 14, 403, True), "tree_b": (0.5, 0.46, 0.46, 14, 299, True), "tree_c": (0.5, 0.73, 0.73, 12, 333, True),
    "guardrail": (0.5, 0.5, 0.05, 35, 40, False), "bicycle": (0.45, 0.4, 0.4, 21, 320, False), "vending": (0.45, 0.22, 0.22, 9, 24, True),
    "busstop": (0.5, 0.62, 0.2, 5, 145, True), "manhole": (0.5, 0.21, 0.21, 16, 86, False),
}
# 道のはしの列に、この順で置いていく（数を使いきった種類はとばす）
ORDER = ["tree_a", "guardrail", "bicycle", "tree_b", "guardrail", "manhole", "tree_c", "guardrail", "vending", "tree_b", "bicycle", "guardrail", "tree_a", "busstop", "manhole", "tree_c"]
STEP = 3.6
MAX_TRIANGLES = 30000  # ここで置く分の上限。020・021 などの行と合わせて、全部で 60,000 まで（計画の 5 章）


def r3(v):
    return round(v + 0.0, 3) + 0.0


def area(name):
    """Town13Layout の { x0, x1, z0, z1 } を名前で読む"""
    m = re.search(r"\b%s = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+) \}" % name, layout)
    assert m, name
    return tuple(float(v) for v in m.groups())


LOTS = [tuple(float(v) for v in m.groups()) for m in re.finditer(r"owner = \"TOWN-0(?:2[0-9]|[3-9][0-9])\", rect = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+) \}", layout)]
assert len(LOTS) >= 9, "ほかの ID の区画が読めない: %d" % len(LOTS)
avenue, bay, river = area("avenue"), area("bay"), area("river")
# 大通りの歩道の上の面（Town13Layout.SIDEWALK.top）。大通りの列の部品は、この高さに足もとを置く（6 番目の値・TownProps.luau の row[6]）
WALK_W, WALK_TOP = (float(v) for v in re.search(r"SIDEWALK = \{ w = ([\d.]+), top = ([\d.]+),", layout).groups())
solid_rects = [q["rect"] for k in ("landmarks", "fillers", "houses") for q in town[k]]


def along(points, step=0.5):
    for (ax, az), (bx, bz) in zip(points, points[1:]):
        n = max(1, int(math.hypot(bx - ax, bz - az) / step))
        for k in range(n + 1):
            yield ax + (bx - ax) * k / n, az + (bz - az) * k / n


cars = [p for q in traffic["roads"] if not q.get("y") for p in along(list(q["loop"]) + [q["loop"][0]])]  # TOWN-040: 高架の上の都市高速の車はのぞく
pillars = [tuple(p[:2]) for q in traffic["rails"] for p in (q.get("pillars") or [])]
low, stations = [], []
for q in traffic["rails"]:
    pts = list(along(q["center"]))
    if q["deckTop"] < 6:  # 低い高架は、下に物を置かない
        low += [(p, q["deckW"] / 2 + 0.8) for p in pts]
    if q.get("stations"):  # 駅の坂は、床の外がわに付く。駅のある線は、線路にそって広めによける
        stations += [(p, q["deckW"] / 2 + 3.0) for p in pts]
assert len(cars) > 500 and len(pillars) > 20


def gap(rect, p):
    return math.hypot(max(rect[0] - p[0], 0, p[0] - rect[1]), max(rect[2] - p[1], 0, p[1] - rect[3]))


def overlap(a, b, g=0.0):
    return a[0] < b[1] + g and b[0] < a[1] + g and a[2] < b[3] + g and b[2] < a[3] + g


def why_not(kind, rect):
    """置けない理由（置けるなら None）"""
    solid = KINDS[kind][5]
    if any(overlap(rect, r, 0.25) for r in solid_rects):
        return "建物"
    if any(overlap(rect, r, 0.2) for r in LOTS):
        return "区画"
    if overlap(rect, river, 0.5):
        return "川"
    for s in town["streets"]:
        if overlap(rect, (s["x"] - s["w"] / 2, s["x"] + s["w"] / 2, s["z0"] - 2.5, s["z1"] + 2.5), 0.5):
            return "横の道"
    if any(overlap(rect, (c - 0.55, c + 0.55, avenue[2], avenue[3]), 0.5) for c in town["crossings"]):
        return "横断歩道"
    if any(gap(rect, p) < (1.5 if solid else 1.1) for p in cars):
        return "車"
    if any(gap(rect, p) < 1.2 for p in pillars):
        return "柱"
    if any(gap(rect, p) < g for p, g in low + stations):
        return "高架"
    return None


rows, skipped, left = [], {}, {k: v[3] for k, v in KINDS.items()}
turn = 0
lines = [(avenue, 0.75, 1), (avenue, 0.75, -1), (bay, -0.35, 1), (bay, -0.35, -1)]
# 4 つの列を少しずつ進める（片がわだけに集まらないように）
slots = []
for li, (road, inset, side) in enumerate(lines):
    z = road[2] + inset if side > 0 else road[3] - inset
    n = int((road[1] - road[0] - 6) / STEP)
    for k in range(n):
        slots.append(((k + 0.5) / n, li, road[0] + 3 + (k + 0.25 * li) * STEP, z, 0 if side > 0 else 180))
# 道の全体に広がるように、5 つおきに回って置く
slots.sort()
slots = [s for start in range(3) for s in slots[start::3]]
for _, li, x, z, yaw in slots:
    for _ in range(len(ORDER)):
        kind = ORDER[turn % len(ORDER)]
        turn += 1
        if left[kind] > 0:
            break
    else:
        break
    scale, hx, hz, _, _, _ = KINDS[kind]
    rect = (x - hx, x + hx, z - hz, z + hz)
    why = why_not(kind, rect)
    if why:
        skipped[why] = skipped.get(why, 0) + 1
        turn -= 1  # 同じ種類を、次の場所で試す
        continue
    left[kind] -= 1
    on_walk = lines[li][0] is avenue and (z - avenue[2] < WALK_W or avenue[3] - z < WALK_W)
    rows.append((kind, rect, [kind, r3(x), r3(z), yaw, scale] + ([WALK_TOP] if on_walk else [])))

problems = []
for i, (a, ra, _) in enumerate(rows):
    for b, rb, _ in rows[i + 1:]:
        if overlap(ra, rb, 0.1):
            problems.append("%s と %s が重なる %s" % (a, b, ra))
if any(left.values()):
    problems.append("置けなかった部品がある: %s" % {k: v for k, v in left.items() if v})
tris = sum(KINDS[k][4] for k, _, _ in rows)
if tris > MAX_TRIANGLES:
    problems.append("三角形が多い: %d" % tris)
if problems:
    print("\n".join("NG: " + p for p in problems[:20]), skipped)
    sys.exit(1)

data = {"_comment": "TOWN-019: 1/13 の街の道のはしのくり返し部品。[種類, x, z, 向き（度）, 大きさ（倍）, 足もとの高さ（大通りの歩道の上だけ）]・街の座標。scripts/gen-town13-props.py が書く。手で直さない",
        "tenjin": [r for _, _, r in rows if r[1] > river[1]], "hakata": [r for _, _, r in rows if r[1] <= river[1]]}
if "--check" in sys.argv:
    if not os.path.exists(OUT) or json.load(open(OUT, encoding="utf-8")) != data:
        print("NG: src/shared/Town13Props.json が古い。python scripts/gen-town13-props.py を流す")
        sys.exit(1)
else:
    open(OUT, "w", encoding="utf-8", newline="\n").write(json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace('],["', '],\n["') + "\n")
print("OK: くり返し部品 %d（天神の側 %d・博多の側 %d）・三角形 %d・よけた場所 %s" % (len(rows), len(data["tenjin"]), len(data["hakata"]), tris, skipped))
