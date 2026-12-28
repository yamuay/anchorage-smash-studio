#!/usr/bin/env python3
"""街の中なのに「街の外」と判定される場所が無いかの確かめ（CI・FIX-TOWN-GATES-001）。
オーナー 2026-12-28「海の水族館の辺りで、たたかう、や、大きく が出なくなりました」→ 直したあと「似たような事象がないか確認してください」。
水族館の原因: Arena.inTown の「ジムの下は街ではない」の帯に奥のはしが無く、ジムのまっすぐ沖の名所（とワープの着地点）が街の外になっていた（PR #468）。
「たたかう！」「大きく」のボタン・街のモンコン・大きさの切りかえ・神さまの出る所は、どれも Arena.inTown で決まるので、
ここで Arena.inTown と同じ計算をして、次の場所がぜんぶ街の中かを確かめる（実寸の街 S 倍と、1 倍の両方で）:
  1) 陸: 動かさない陸（keep）・動かした地区の陸・湾の形に足した陸（台）・道・橋
  2) 名所 Town13LM100.json の外わく
  3) ランクのワープの着地点（RankService.warpTarget と同じ: 外わくの手前のまん中・z0 − 2）。陸の上にあることも見る
街の外でよいのは、ジムとホール（扉の前の床）だけ。ホールの帯（1 倍のまま）にも奥のはし HallFarZ を付けた（1 倍の街では水族館の東がわが入っていた）。数字は Luau の表から読む（GymPlan・FukuokaTown・Config）。
"""
import json
import os
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), os.pardir))
STEP = 0.5  # 調べる点の間かく（街の座標）


def read(*p):
    return open(os.path.join(ROOT, *p), encoding="utf-8").read()


def num(text, pattern, what):
    m = re.search(pattern, text)
    if not m:
        sys.exit("NG: %s が読めない（check-town-gates.py を Luau に合わせて直す）" % what)
    return [float(v) for v in m.groups()]


gym = read("src", "shared", "GymPlan.luau")
town = read("src", "server", "FukuokaTown.luau")
arena = read("src", "shared", "Arena.luau")
config = read("src", "shared", "Config.luau")
(MPS,) = num(gym, r"GymPlan\.METERS_PER_STUD = ([\d.]+)", "METERS_PER_STUD")
hsx0, hsx1 = num(gym, r"GymPlan\.HALL_STRIP = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+)", "HALL_STRIP")
d0, d1 = num(gym, r"glass = \{ \{ ([\d.]+), ([\d.]+) \}", "主扉")
(sea_front,) = num(town, r"FukuokaTown\.SEA_FRONT = ([\d.]+)", "SEA_FRONT")
(gym_far,) = num(town, r"FukuokaTown\.GYM_FAR = ([\d.]+)", "GYM_FAR")
(gym_east_m,) = num(town, r"GymPlan\.planVector\(([\d.]+), 0, 0\)\.X - ox -- ジムの東のはし", "ジムの東のはし")
(gym_max,) = num(town, r'SetAttribute\("GymMaxX", ox \+ ([\d.]+) \* S\)', "GymMaxX")
(scale,) = num(config, r"REAL1X = \{\s*ENABLED = true,\s*SCALE = ([\d.]+)", "REAL1X.SCALE")
(front,) = num(config, r"ZONE_FRONT = ([\d.]+)", "ZONE_FRONT")
for need in ('GetAttribute("GymFarZ")', "pos.Z <= farZ", 'GetAttribute("HallMinX")', 'GetAttribute("HallFarZ")', "pos.Z <= hallFar"):
    if need not in arena:
        sys.exit("NG: Arena.inTown の形が変わった（%s が無い）。check-town-gates.py を合わせて直す" % need)
if 'SetAttribute("GymFarZ", oz + FukuokaTown.GYM_FAR * S)' not in town:
    sys.exit("NG: FukuokaTown が GymFarZ を書いていない（ジムの下の帯の奥のはし・PR #468）")
if 'SetAttribute("HallFarZ", oz + FukuokaTown.GYM_FAR)' not in town:
    sys.exit("NG: FukuokaTown が HallFarZ を書いていない（ホールの帯の奥のはし・FIX-TOWN-GATES-001）")

door = (d0 + d1) / 2
hall_x0 = (hsx0 - door) / MPS  # 街の原点（主扉のまん中）から・studs
hall_x1 = (hsx1 - door) / MPS
gym_east = (gym_east_m - door) / MPS

districts = json.loads(read("src", "shared", "Town13Districts.json"))
land = json.loads(read("src", "shared", "Town13Land.json"))
places = json.loads(read("src", "shared", "Town13LM100.json"))["landmarks"]
outer = land["outer"]


def out_of_town(x, z, s):
    """Arena.inTown と同じ（街の座標・動かしたあと）。街の中なら None、外なら理由"""
    if not (outer[0] <= x <= outer[1] and outer[2] <= z <= outer[3]):
        return "外の壁の外"
    if z < -(sea_front + 1) and hall_x0 - 3 <= x <= gym_max and z >= -gym_far:
        return "ジムの下の帯"
    if hall_x0 - 1 <= x * s <= max(hall_x1, gym_east) + 1 and -front < -z * s <= gym_far:
        return "ホールの帯"
    return None


def strip_rect(b):
    h = b["w"] / 2
    return [min(b["a"][0], b["b"][0]) - h, max(b["a"][0], b["b"][0]) + h, min(b["a"][1], b["b"][1]) - h, max(b["a"][1], b["b"][1]) + h]


def on_land(x, z):
    for r in districts["keep"]:
        if r[0] <= x <= r[1] and r[2] <= z <= r[3]:
            return True
    for d in districts["districts"]:
        ux, uz = x - d["dx"], z - d["dz"]
        for r in d["land"]:
            if r[0] <= ux <= r[1] and r[2] <= uz <= r[3]:
                return True
    for r in land["land"]:
        if r[0] <= x <= r[1] and r[2] <= z <= r[3]:
            return True
    for b in land.get("bridges", []) + land.get("paths", []):
        ax, az, bx, bz = b["a"][0], b["a"][1], b["b"][0], b["b"][1]
        vx, vz = bx - ax, bz - az
        t = max(0.0, min(1.0, ((x - ax) * vx + (z - az) * vz) / max(vx * vx + vz * vz, 1e-6)))
        px, pz = ax + vx * t - x, az + vz * t - z
        if px * px + pz * pz <= (b["w"] / 2) ** 2:
            return True
    return False


rects = [("動かさない陸", r, True) for r in districts["keep"]]
for d in districts["districts"]:
    for r in d["land"]:
        rects.append(("地区 %s の陸" % d["key"], [r[0] + d["dx"], r[1] + d["dx"], r[2] + d["dz"], r[3] + d["dz"]], False))
for i, r in enumerate(land["land"]):
    rects.append(("足した陸 %d" % (i + 1), r, False))
for key in ("paths", "bridges"):
    for b in land.get(key, []):
        rects.append(("%s %s" % ("道" if key == "paths" else "橋", b.get("id", "")), strip_rect(b), False))
for p in places:
    rects.append(("名所 %s（%s）" % (p["label"], p["id"]), p["rect"], False))

errors = []
points = 0
for s in (scale, 1.0):
    for name, r, has_gym in rects:
        bad = {}
        x = r[0]
        while x <= r[1]:
            z = r[2]
            while z <= r[3]:
                points += 1
                why = out_of_town(x, z, s)
                # 動かさない陸の上のホール（扉の前の床）だけは街の外でよい
                if why and not (has_gym and why == "ホールの帯" and z < 6):
                    bad.setdefault(why, [0, (x, z)])[0] += 1
                z += STEP
            x += STEP
        for why, (n, at) in bad.items():
            errors.append("%s: %d 点が街の外（%s・例 x %.1f z %.1f・大きさ %g 倍）" % (name, n, why, at[0], at[1], s))

by_id = {p["id"]: p for p in places}
warps = re.findall(r'kind = "warp", id = "(\w+)", lm = "(\w+)"', config)
if not warps:
    sys.exit("NG: Config のワープの表が読めない")
for wid, lm in warps:
    p = by_id.get(lm)
    if not p:
        errors.append("ワープ %s: 名所 %s が Town13LM100.json に無い" % (wid, lm))
        continue
    r = p["rect"]
    x, z = (r[0] + r[1]) / 2, r[2] - 2
    for s in (scale, 1.0):
        why = out_of_town(x, z, s)
        if why:
            errors.append("ワープ %s（%s）: 着地点 x %.1f z %.1f が街の外（%s・%g 倍）。とんだ先でボタンが出ない" % (wid, p["label"], x, z, why, s))
    if not on_land(x, z):
        errors.append("ワープ %s（%s）: 着地点 x %.1f z %.1f が陸の上でない" % (wid, p["label"], x, z))

if errors:
    print("NG: 街の中なのに「街の外」と判定される場所がある（「たたかう！」「大きく」が出ない）:")
    for e in errors:
        print("  - " + e)
    sys.exit(1)
print("OK: 陸・道・橋・名所 %d か所・ワープ %d か所は、どこも街の中（%d 点・大きさ %g 倍と 1 倍）。" % (len(places), len(warps), points, scale))
