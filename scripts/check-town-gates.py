#!/usr/bin/env python3
"""街の中なのに「街の外」と判定される場所が無いかの確かめ（CI・FIX-TOWN-GATES-001）。
オーナー 2026-12-28「海の水族館の辺りで、たたかう、や、大きく が出なくなりました」→ 直したあと「似たような事象がないか確認してください」。
水族館の原因: Arena.inTown の「ジムの下は街ではない」の帯に奥のはしが無く、ジムのまっすぐ沖の名所（とワープの着地点）が街の外になっていた（PR #468）。
「たたかう！」「大きく」のボタン・街のモンコン・大きさの切りかえ・神さまの出る所は、どれも Arena.inTown で決まるので、
ここで Arena.inTown と同じ計算をして、次の場所がぜんぶ街の中かを確かめる（実寸の街 S 倍と、1 倍の両方で）。
道と橋は実物と同じ「線にそった長方形」で調べる。FukuokaTown が Workspace に書く式が変わったら止まる（Luau とずれないように）:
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
(gym_max,) = num(town, r'SetAttribute\("GymMaxX", ox \+ ([\d.]+)\)', "GymMaxX")
(scale,) = num(config, r"REAL1X = \{\s*ENABLED = true,\s*SCALE = ([\d.]+)", "REAL1X.SCALE")
(front,) = num(config, r"ZONE_FRONT = ([\d.]+)", "ZONE_FRONT")
for need in ('GetAttribute("GymFarZ")', "pos.Z <= farZ", 'GetAttribute("HallMinX")', 'GetAttribute("HallFarZ")', "pos.Z <= hallFar"):
    if need not in arena:
        sys.exit("NG: Arena.inTown の形が変わった（%s が無い）。check-town-gates.py を合わせて直す" % need)
# FukuokaTown が Workspace に書く式は、下の out_of_town と同じ形でなければならない（Luau だけを変えると、ここで止まる・Codex P2）
EXPECT = [
    'Workspace:SetAttribute("TownMinX", ox + o[1] * S)',
    'Workspace:SetAttribute("TownMaxX", ox + o[2] * S)',
    'Workspace:SetAttribute("TownMinZ", oz - o[4] * S)',
    'Workspace:SetAttribute("TownMaxZ", oz - o[3] * S)',
    'Workspace:SetAttribute("TownSeaZ", oz + (FukuokaTown.SEA_FRONT + 1) * S)',
    'Workspace:SetAttribute("HallMinX", ox + hall.x0 - 1)',
    'Workspace:SetAttribute("HallMaxX", ox + math.max(hall.x1, gymEast) + 1)',
    'Workspace:SetAttribute("TownHallZ", oz - front)',
    'Workspace:SetAttribute("HallFarZ", oz + FukuokaTown.GYM_FAR)',
    "x0 = origin.X + GymPlan.planVector(HS.x0, 0, 0).X - ox,",
    "x1 = origin.X + GymPlan.planVector(HS.x1, 0, 0).X - ox,",
    "local door = F.glass[1]",
    "local ox = origin.X + GymPlan.planVector((door[1] + door[2]) / 2, 0, 0).X",
]
for e in EXPECT:
    if e not in town:
        sys.exit("NG: FukuokaTown の街の範囲の式が変わった（%s が無い）。check-town-gates.py の out_of_town も同じに直す" % e.split("\n")[0])
# ジムの下の帯の 3 つの属性は、if S == 1 then 〜 end のひとまとまりの中だけで書く（外へ出す・else で S 倍を足す、を止める・Codex 2 回目 P2）
GYM_BLOCK = re.compile(
    r'if S == 1 then\n'
    r'\t\t\tWorkspace:SetAttribute\("GymMinX", ox \+ \(hall\.x0 - 3\)\)\n'
    r'\t\t\tWorkspace:SetAttribute\("GymMaxX", ox \+ [\d.]+\)\n'
    r'(?:\t\t\t--[^\n]*\n)*'
    r'\t\t\tWorkspace:SetAttribute\("GymFarZ", oz \+ FukuokaTown\.GYM_FAR\)\n'
    r'\t\tend\n'
)
if not GYM_BLOCK.search(town) or len(re.findall(r'"Gym(?:MinX|MaxX|FarZ)"', town)) != 3:
    sys.exit("NG: FukuokaTown のジムの下の帯（GymMinX・GymMaxX・GymFarZ）は、if S == 1 then 〜 end の中で 1 回ずつだけ書く。check-town-gates.py も合わせて直す")
# TOWN-REALMAP-001: 地図どおりの街（REALMAP.ENABLED = true の時だけ）は、範囲の 5 行を RealCity の本当の範囲で書き直す。形が変わったら止める
REAL_BLOCK = (
    'if RealCity.enabled() then\n'
    '\t\tlocal city = RealCity.build(Vector3.new(ox, LAND_TOP, oz))\n'
    '\t\tif city then\n'
    '\t\t\tlocal lo, hi = RealCity.bounds()\n'
    '\t\t\tWorkspace:SetAttribute("TownMinX", lo.X)\n'
    '\t\t\tWorkspace:SetAttribute("TownMaxX", hi.X)\n'
    '\t\t\tWorkspace:SetAttribute("TownMinZ", lo.Z)\n'
    '\t\t\tWorkspace:SetAttribute("TownMaxZ", hi.Z)\n'
    '\t\t\tWorkspace:SetAttribute("TownSeaZ", nil)\n'
)
if town.count(REAL_BLOCK) != 1:
    sys.exit("NG: FukuokaTown の地図どおりの街の範囲の書き方が変わった。check-town-gates.py を合わせて直す")
if len(re.findall(r'SetAttribute\("(?:Town(?:Min|Max)[XZ]|TownSeaZ|TownHallZ|Gym\w+|Hall\w+)"', town)) != 21:
    sys.exit("NG: FukuokaTown が街の範囲の属性を書く行の数が変わった。check-town-gates.py を合わせて直す")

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
    if s == 1 and z < -(sea_front + 1) and hall_x0 - 3 <= x <= gym_max and z >= -gym_far:
        return "ジムの下の帯"  # 街が 1 倍のときだけ（実寸の街では、ジムもホールの帯に入る）
    if hall_x0 - 1 <= x * s <= max(hall_x1, gym_east) + 1 and -front < -z * s <= gym_far:
        return "ホールの帯"
    return None


def in_strip(b, x, z):
    """道・橋の実物の形（FukuokaTown.buildBayLand の strip）: a → b の線にそった長方形（はば w・両はしは丸くない）"""
    ax, az, bx, bz = b["a"][0], b["a"][1], b["b"][0], b["b"][1]
    vx, vz = bx - ax, bz - az
    length = (vx * vx + vz * vz) ** 0.5
    if length < 1e-6:
        return False
    ux, uz = vx / length, vz / length
    along = (x - ax) * ux + (z - az) * uz
    across = -(x - ax) * uz + (z - az) * ux
    return 0 <= along <= length and abs(across) <= b["w"] / 2


def strip_points(b):
    """道・橋の上の点（線にそって STEP きざみ・両はしと両ふちをふくむ）"""
    ax, az, bx, bz = b["a"][0], b["a"][1], b["b"][0], b["b"][1]
    vx, vz = bx - ax, bz - az
    length = (vx * vx + vz * vz) ** 0.5
    if length < 1e-6:
        return
    ux, uz = vx / length, vz / length
    for along in steps(0, length):
        for across in steps(-b["w"] / 2, b["w"] / 2):
            yield ax + ux * along - uz * across, az + uz * along + ux * across


def steps(lo, hi):
    """lo から hi まで STEP きざみ。hi（右はし・奥のはし）もかならず入れる"""
    v = lo
    while v < hi:
        yield v
        v += STEP
    yield hi


def rect_points(r):
    for x in steps(r[0], r[1]):
        for z in steps(r[2], r[3]):
            yield x, z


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
        if in_strip(b, x, z):
            return True
    return False


areas = [("動かさない陸", rect_points(r), True) for r in districts["keep"]]
for d in districts["districts"]:
    for r in d["land"]:
        areas.append(("地区 %s の陸" % d["key"], rect_points([r[0] + d["dx"], r[1] + d["dx"], r[2] + d["dz"], r[3] + d["dz"]]), False))
for i, r in enumerate(land["land"]):
    areas.append(("足した陸 %d" % (i + 1), rect_points(r), False))
for key in ("paths", "bridges"):
    for b in land.get(key, []):
        areas.append(("%s %s" % ("道" if key == "paths" else "橋", b.get("id", "")), strip_points(b), False))
for p in places:
    areas.append(("名所 %s（%s）" % (p["label"], p["id"]), rect_points(p["rect"]), False))

errors = []
points = 0
for name, pts, has_gym in areas:
    bad = {}
    for x, z in pts:
        points += 1
        for s in (scale, 1.0):
            why = out_of_town(x, z, s)
            # 動かさない陸の上のホール（扉の前の床）だけは街の外でよい
            if why and not (has_gym and why == "ホールの帯" and z < 6):
                bad.setdefault((why, s), [0, (x, z)])[0] += 1
    for (why, s), (n, at) in bad.items():
        errors.append("%s: %d 点が街の外（%s・例 x %.1f z %.1f・大きさ %g 倍）" % (name, n, why, at[0], at[1], s))

by_id = {p["id"]: p for p in places}
warps = re.findall(r'kind\s*=\s*"warp"\s*,\s*id\s*=\s*"(\w+)"\s*,\s*lm\s*=\s*"(\w+)"', config)
# 行の書き方が変わって読めないワープがあれば止める（1 行だけ検査からもれないように・項目の順を変えた行も数える・Codex P3）。門のジム（lm なし）は RankBook が足す
if not warps or len(warps) != sum(1 for line in config.splitlines() if '"warp"' in line and re.search(r"\blm\s*=", line)):
    sys.exit("NG: Config のワープの表に、読めない行がある（kind = \"warp\", id = …, lm = … の形で書く）")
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
print("OK: 陸・道・橋・名所 %d か所・ワープ %d か所は、どこも街の中（%d 点 × 大きさ %g 倍と 1 倍）。" % (len(places), len(warps), points, scale))
