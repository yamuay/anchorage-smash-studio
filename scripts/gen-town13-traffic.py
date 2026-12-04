#!/usr/bin/env python3
"""TOWN-022: 1/13 の新しい街（Town13Layout.ENABLED = true のとき）の乗り物の道すじを作り、確かめる。

書き出すもの: src/shared/Town13TrafficLayout.json。JSON の形と、乗り物の番号（key）の作り方は、今の街の
src/shared/TownTrafficLayout.json（scripts/gen-town-traffic.py）と同じ。サーバーの TownTraffic・クライアントの TownTraffic は、
Town13Layout.ENABLED が true のときだけ、こちらを読む（false なら今の街の JSON のまま＝今と同じ動き）。
足した項目（今の街の JSON には無い・無ければ今と同じ動き）:
  airport.fence.west = true … さくの海側（x0）にも見えない壁を置く（今の街は、街の見えない壁 Barrier_Left がふさいでいた）
  rails[].mesh は使わない（新しい街には、高架の見た目のメッシュがまだ無いので、高架・柱・駅はサーバーが作る）

座標は街の座標（TownKit・Town13Layout と同じ）: x = 扉を出て右（西）が＋・z = 扉から前（南）が＋・y = 高さ（studs）。
新しい街の物の場所は、TOWN-019 の src/shared/Town13Town.json（ランドマーク・間のビル・屋上の台）と
src/shared/Town13Layout.luau（区画・水・橋・道の面 ROADS）を読む（このファイルは、その 2 つを直さない）。
車は TOWN-019 が置く道の面（Town13Layout.ROADS と Town13Town.json の streets）の上だけを走る。道の面は自分で足さない。
高架の柱は、道の上に立てられない所では、橋げたの横（道のわき）に立てて、上の横げたで橋げたをささえる（pillars の点が、まん中の線から外れる）。

確かめること（--check）:
  1) JSON が、この台本から作ったものと同じか（手で直していないか）
  2) 車とバス: TOWN-019 の道の面の上だけを走るか（大通りは歩道をのぞく車道）。ビル・ランドマーク・ほかの区画・水・宝満山・高架の柱とぶつからないか。
     ちがう道の車が近づかないか。同じ道の車の間が、止まって待つときもかさならない広さか
  3) 高架: 橋げた・電車・駅のホームと屋根が、ビル・ランドマーク・ほかの区画・宝満山とぶつからないか（高さもくらべる）。
     柱が道・水・ほかの区画に立っていないか。柱の間が広すぎないか。駅ののぼり坂を置けるか。高架どうしがかさならないか
  4) 飛行機: さくの中だけを地面で走り、2 機がいつでも十分はなれ、陸の上を低く飛ばないか。JR の高架の上を低く通らないか
  ※ 2)〜4) では、TOWN-019 のこわせる小さな店と家（Town13Town.json の houses）ともぶつからないかを見る（道すじを作る計算には使わない）
  5) 人がいたら止まる: サーバーの TownSmashService と同じ決まり（車 = 前 STOP_AHEAD studs・電車 = 前 5 studs・0.1 秒ごと）で、
     道と線路のいろいろな所に人を立たせて動かし、乗り物が人にかさならずに止まるかを計算する

使い方:
  python scripts/gen-town13-traffic.py          # JSON を書き出す
  python scripts/gen-town13-traffic.py --check  # 書き出さずに確かめる（問題があれば 1 で終わる）
外部のライブラリは使わない。形の計算（折れ線・時刻表・飛行機の 1 周）は、今の街の scripts/gen-town-traffic.py の関数を読みこんで使う
（同じ式でクライアントとサーバーが動くため。あちらを直したら、こちらも --check で確かめる）。
"""
import importlib.util
import json
import math
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "src/shared/Town13TrafficLayout.json"

_spec = importlib.util.spec_from_file_location("gen_town_traffic", ROOT / "scripts/gen-town-traffic.py")
base = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(base)

road_loop, fillet, offset_line, length, at_dist = base.road_loop, base.fillet, base.offset_line, base.length, base.at_dist
left_of, norm = base.left_of, base.norm
train_schedule, sample_schedule, build_plane = base.train_schedule, base.sample_schedule, base.build_plane

# ---- 新しい街のデータを読む（TOWN-019 のファイル。読むだけ）------------------------------------------------------------
LAYOUT_TEXT = (ROOT / "src/shared/Town13Layout.luau").read_text(encoding="utf-8")
TOWN = json.loads((ROOT / "src/shared/Town13Town.json").read_text(encoding="utf-8"))


def _num(name):
    m = re.search(r"Town13Layout\.%s = (-?[\d.]+)" % name, LAYOUT_TEXT)
    assert m, name
    return float(m.group(1))


def _rect_of(text):
    m = re.search(r"x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+)", text)
    return tuple(float(v) for v in m.groups())


CENTER_Z = _num("CENTER_Z")
AVENUE = _num("AVENUE")
LAND = _rect_of(re.search(r"Town13Layout\.LAND = \{[^}]*\}", LAYOUT_TEXT).group(0))
LOTS = {}
for _m in re.finditer(r"(\w+) = \{ owner = \"([\w-]+)\", rect = (\{[^}]*\}) \}", LAYOUT_TEXT):
    LOTS[_m.group(1)] = {"owner": _m.group(2), "rect": _rect_of(_m.group(3))}
assert len(LOTS) >= 12, "Town13Layout.LOTS が読めない: %d" % len(LOTS)
_water_block = re.search(r"Town13Layout\.WATER = \{(.*?)\n\}", LAYOUT_TEXT, re.S).group(1)
WATER = {m.group(1): _rect_of(m.group(2)) for m in re.finditer(r"(\w+) = (\{[^}]*\})", _water_block)}
_roads_block = re.search(r"Town13Layout\.ROADS = \{(.*?)\n\}", LAYOUT_TEXT, re.S)
assert _roads_block, "Town13Layout.ROADS が無い（TOWN-019 の PR #174 のあとに走らせる）"
ROAD_RECTS = {m.group(1): _rect_of(m.group(2)) for m in re.finditer(r"(\w+) = (\{[^}]*\})", _roads_block.group(1))}
assert "streets" in TOWN, "Town13Town.json に streets が無い（TOWN-019 の PR #174 のあとに走らせる）"
BRIDGES = [(float(a), float(b)) for a, b in re.findall(r"\{ z = (-?[\d.]+), w = (-?[\d.]+) \}", LAYOUT_TEXT)]
_move = re.search(r"dazaifu = \{ x = (-?[\d.]+), z = (-?[\d.]+) \}", LAYOUT_TEXT)
HOMAN_MOVE = (float(_move.group(1)), float(_move.group(2)))
MINE = {k for k, v in LOTS.items() if v["owner"] == "TOWN-022"}

WALK = 1.04  # 大通りの歩道のはば（試作の段階 J と同じ）。車道 = ビルの面から WALK 内がわまで
AVE_HALF = AVENUE / 2 - WALK  # 4.96
AVE = ROAD_RECTS["avenue"]  # 大通りの面（ビルの面から面まで）
AVE_X = (AVE[0], AVE[1])
# 車の走れる面: 大通りの車道（歩道をのぞく）・ほかの道の面・横の道（streets）
CARRIAGE = [("avenue", AVE[0], AVE[1], CENTER_Z - AVE_HALF, CENTER_Z + AVE_HALF)]
CARRIAGE += [(k, r[0], r[1], r[2], r[3]) for k, r in ROAD_RECTS.items() if k != "avenue"]
CARRIAGE += [("street%d" % i, st["x"] - st["w"] / 2, st["x"] + st["w"] / 2, st["z0"], st["z1"]) for i, st in enumerate(TOWN["streets"])]

# ---- 道すじの設計 -------------------------------------------------------------------------------------------------
# 今の街と同じ 5 本・同じ台数（21 台）。when はみんな always（新しい街の見た目には、駐車中の車も滑走路の飛行機もない）。
ROADS = [
    # 天神の大通り（博多 ↔ 天神 ↔ 大濠。陸の東のはしから大濠の池の手前まで・那珂川は大通りの橋。TOWN-039: 池が扉の側へ来たので x 95 の手前まで）
    {"id": "avenue", "lane": 2.4, "speed": 8.0,
     "vehicles": ["car", "bus", "car", "car", "car", "bus", "car", "car", "bus", "car"],
     "pts": [[AVE_X[0] + 5.0, CENTER_Z], [AVE_X[1] - 6.0, CENTER_Z]]},
    # 博多: 空港のターミナルの東の横の道（大通り → 空港の前）
    {"id": "hakata", "lane": 0.78, "speed": 5.0, "vehicles": ["car", "car"],
     "pts": [[-128.791, 123.3], [-128.791, 146.1]]},  # TOWN-038: 博多の側を 40 だけ左へ・滑走路のさく〔z 151〜〕の手前で止める
    # 昭和通りふう: 扉の前の広場の前の道（海の側。那珂川の西の岸から百道まで。今の街の showa と同じ、広場の先の道）
    {"id": "showa", "lane": 0.95, "speed": 7.0, "vehicles": ["car", "bus", "car", "car", "bus"],
     "pts": [[ROAD_RECTS["bay"][0] + 4.0, (ROAD_RECTS["bay"][2] + ROAD_RECTS["bay"][3]) / 2], [ROAD_RECTS["bay"][1] - 4.0, (ROAD_RECTS["bay"][2] + ROAD_RECTS["bay"][3]) / 2]]},
    # 西の通り: 浮見堂と大濠の池の間の横の道（広場の前の道 → 大通り。TOWN-039 の前は、浮見堂とドームの間）
    {"id": "west", "lane": 0.78, "speed": 5.0, "vehicles": ["car", "car"],
     "pts": [[89.821, 39.0], [89.821, 106.8]]},  # TOWN-039: 横の道が浮見堂と池の区画〔x 95〕の間に動いた（前は x 87.328）
    # 太宰府への道: 南の道（太宰府・宝満山・大濠へ行く道。那珂川の南のはしの先で、川の東と西をつなぐ）。上を大濠公園ふうの線の高架が通る
    {"id": "dazaifu", "lane": 2.0, "speed": 6.0, "vehicles": ["car", "car", "bus"],
     "pts": [[ROAD_RECTS["south"][0] + 4.0, (ROAD_RECTS["south"][2] + ROAD_RECTS["south"][3]) / 2], [ROAD_RECTS["south"][1] - 4.0, (ROAD_RECTS["south"][2] + ROAD_RECTS["south"][3]) / 2]]},
]
HIGHWAY_FILE = ROOT / "src/shared/Town13HighwayLayout.json"  # TOWN-040
HIGHWAY_SPEED = 10.0  # 都市高速の車は、大通り（8）より少し速い
HIGHWAY_VEHICLES = ["car", "car", "bus", "car", "car", "car", "bus", "car"]
CAR = base.CAR  # 長さ・はば（今の街と同じ大きさ。サーバーの TownSmashService も同じ数で当たりと止まるを決める）

# 電車。center = 高架のまん中の線。tracks = まん中から線路までのずれ。stations = 駅（start / end のはし）
END_PILLAR_GAP = 4.0  # FIX-NATURAL-001: 橋げたのはしから、いちばん近い柱までがこれより遠いと、はしに柱を足す（endPillars の線だけ）
END_PILLAR_MIN = 3.0  # 足す柱は、今までの柱からこれより近くには置かない
END_PILLAR_IN = 1.2  # はしの柱は、橋げたのはしからこれだけ内がわ（柱のはば 1.2・横げたのはば 1.4 が、はしからはみ出ないように）

RAILS = [
    # 海ぞいの JR ふう: 博多の西のはし。北のはし → 博多駅の横 → 南のはし（空港の手前）。
    # 前は陸の外の海の上（柱は海の底 -2.2 から）だったが、陸を宗像・福津まで広げた（TOWN-037）ので、陸の上の高架にした
    # （柱は地面 0 から・北のはしを陸の中の z 4 へ。博多駅の横の止まる所は前と同じ z 89.9）
    {"id": "jr", "look": "jr", "deckTop": 3.4, "deckW": 6.0, "pillarFrom": 0.0, "pillarStep": 12, "endPillars": True,
     "center": [[-233.0, 4.0], [-233.0, 140.0]],  # TOWN-038: 40 だけ左へ（博多の側といっしょ）
     "r": 0, "tracks": [-1.6, 1.6],
     "cars": 3, "carLen": 8.0, "gap": 0.5, "vmax": 14.0, "acc": 3.0, "wait": 6.0,
     "stops": ["start", 85.9, "end"]},
    # 大濠公園 → 天神ふうの線（銀色に紺と赤）。大濠の池の南の駅から、太宰府と宝満山の北を通って、二日市駅（大牟田線ふうの南のはし）で乗りかえ
    {"id": "nishitetsu", "look": "nishitetsu", "deckTop": 10.0, "deckW": 6.0, "pillarFrom": 0.0, "pillarStep": 11, "endPillars": True,
     "center": [[175.0, 159.3], [41.0, 159.3]], "r": 0, "tracks": [-1.6, 1.6],  # TOWN-039: 大濠の池が扉の側へ来たので、大濠の駅を x 217 → 175（駅のホームが池の南 x 149〜175。165 では坂が道のわきの柱と宝満山にぶつかる）
     "cars": 3, "carLen": 8.0, "gap": 0.5, "vmax": 12.0, "acc": 3.0, "wait": 6.0,
     "stops": ["start", "end"],
     "stations": [{"text": "ohori", "at": "start"}, {"text": "futsukaichi", "at": "end", "sign": False, "link": "omuta"}]},
    # 大牟田線ふう（薄いグリーン）: 天神の高架。広場の先の天神駅 → 大通りの上をこえて → 太宰府の前の二日市駅
    {"id": "omuta", "look": "omuta", "deckTop": 10.0, "deckW": 6.0, "pillarFrom": 0.0, "pillarStep": 11, "endPillars": True,
     "center": [[27.0, 37.5], [27.0, 159.9]], "r": 0, "tracks": [-1.6, 1.6],
     "cars": 3, "carLen": 8.0, "gap": 0.5, "vmax": 12.0, "acc": 3.0, "wait": 6.0,
     "stops": ["start", "end"],
     "stations": [{"text": "tenjin", "at": "start"}, {"text": "futsukaichi", "at": "end"}]},
    # 博多駅のうしろの JR ふう・新幹線ふう（区画 jr。今の街は Blender の高架だったので、新しい街ではサーバーが高架を作る）
    {"id": "hakata_jr", "look": "jr", "flag": "HAKATA_TRAINS", "deckTop": 3.0, "deckW": 7.0, "pillarFrom": 0.0, "pillarStep": 12, "endPillars": True,
     "center": [[-217.4, 66.0], [-124.6, 66.0]], "r": 0, "tracks": [-1.6], "phase0": 0.0,
     "cars": 3, "carLen": 8.0, "gap": 0.5, "vmax": 9.0, "acc": 2.5, "wait": 6.0,
     "stops": ["start", 62.0, "end"]},
    {"id": "shinkansen", "look": "shinkansen", "flag": "HAKATA_TRAINS", "deckTop": 3.0, "deckW": 7.0, "pillarFrom": 0.0, "pillarStep": 0,
     "center": [[-217.4, 66.0], [-124.6, 66.0]], "r": 0, "tracks": [1.6], "phase0": 9.0,
     "cars": 3, "carLen": 10.0, "gap": 0.4, "vmax": 11.0, "acc": 2.5, "wait": 8.0,
     "stops": ["start", 62.0, "end"]},
]
ROOF_GAP, RAMP_W, RAMP_LEN = base.ROOF_GAP, base.RAMP_W, base.RAMP_LEN
TRAIN_H, TRAIN_W = base.TRAIN_H, base.TRAIN_W

# 飛行機: 今の街と同じ滑走路（区画 airport の中）と、同じ 1 周（gen-town-traffic.py の build_plane("clear")）
# TOWN-038: 滑走路を、空港のターミナル〔z 121.5〜148.5〕のすぐうしろへ動かした（オーナー「ターミナルビルと滑走路が遠いので近づけて」）。
# 形と 1 周の動きは今の街と同じで、全部を (AIRPORT_DX, AIRPORT_DZ) だけずらす（さく x −208〜−113・z 151〜173・滑走路のまん中 z 162）
AIRPORT_DX, AIRPORT_DZ = -37.0, -33.0
FENCE = {"x0": base.FENCE["x0"] + AIRPORT_DX, "x1": base.FENCE["x1"] + AIRPORT_DX, "z0": base.FENCE["z0"] + AIRPORT_DZ, "z1": base.FENCE["z1"] + AIRPORT_DZ}
FENCE["west"] = True
RUNWAY_Z = base.RUNWAY_Z + AIRPORT_DZ


def build_plane_moved(mode):
    """今の街の build_plane の 1 周を、そのまま (AIRPORT_DX, AIRPORT_DZ) だけずらす（向き・高さ・時間は同じ）"""
    pl = build_plane(mode)
    for sm in pl["samples"]:
        sm[0] = round(sm[0] + AIRPORT_DX, 2)
        sm[2] = round(sm[2] + AIRPORT_DZ, 2)
    for k in ("touch", "stop", "lift"):  # 地面を走る所の x（クライアントが使う）
        pl["ground"][k] = round(pl["ground"][k] + AIRPORT_DX, 2)
    return pl

STOP_AHEAD = 4.0  # Config.FUKUOKA_TOWN.TRAFFIC.STOP_AHEAD（読むだけ）
TRAIN_AHEAD = 5.0  # TownSmashService の TRAIN_AHEAD

# ---- ぶつかってはいけない物 -----------------------------------------------------------------------------------------
TALL = 999.0


def obstacles():
    """[name, x0, x1, z0, z1, y0, y1]。ランドマーク・間のビル・屋上の台（高さあり）と、ほかの ID の区画（高さ無限・TOWN-019 の物は入る）"""
    out = []
    for l in TOWN["landmarks"]:
        r = l["rect"]
        out.append(["landmark:" + l["id"], r[0], r[1], r[2], r[3], 0.0, l["top"] + 0.5])
    for f in TOWN["fillers"]:
        r = f["rect"]
        out.append(["bldg:" + f["id"], r[0], r[1], r[2], r[3], 0.0, f["top"] + 0.3])
    for t in TOWN["rooftops"]:
        out.append(["rooftop:" + t["on"], t["x"] - t["w"] / 2, t["x"] + t["w"] / 2, t["z"] - t["d"] / 2, t["z"] + t["d"] / 2, 0.0, t["y"] + t["h"]])
    for name, lot in LOTS.items():
        if name in MINE or name == "river":
            continue  # 自分の区画・那珂川（川は WATER と橋で見る）
        r = lot["rect"]
        out.append(["lot:" + name, r[0], r[1], r[2], r[3], 0.0, TALL])
    return out


OBS = obstacles()
# こわせる小さな店と家（TOWN-019 の Town13Town.json の houses）。道すじを作る計算には使わず、確かめるときだけ使う
# （家の場所は、道すじを見て TOWN-019 が決めるため）
HOUSES = [["house:" + h["id"], h["rect"][0], h["rect"][1], h["rect"][2], h["rect"][3], 0.0, h["top"] + 0.3] for h in TOWN.get("houses", [])]


def homan_r(x, z):
    cx, cz = base.HOMAN["cx"] + HOMAN_MOVE[0], base.HOMAN["cz"] + HOMAN_MOVE[1]
    a = math.degrees(math.atan2(z - cz, x - cx)) % 360
    row, n = base.HOMAN["tiers"][0], base.HOMAN["dirs"]
    i = int(a // (360 / n)) % n
    return max(row[i], row[(i + 1) % n]), cx, cz


def in_homan(x, z, margin):
    r, cx, cz = homan_r(x, z)
    return math.hypot(x - cx, z - cz) < r + margin


def in_rect(x, z, r, m=0.0):
    return r[0] - m < x < r[1] + m and r[2] - m < z < r[3] + m


def on_bridge(z, m=0.0):
    return any(abs(z - bz) < bw / 2 - m for bz, bw in BRIDGES)


def in_water(x, z, m=0.0):
    for name, r in WATER.items():
        if in_rect(x, z, r, m):
            if name == "river" and on_bridge(z, -m):
                continue
            return True
    return False


def drivable(x, z):
    return any(c[1] <= x <= c[2] and c[3] <= z <= c[4] for c in CARRIAGE)


def pillar_problems(rail, x, z, obs=None):
    obs = OBS if obs is None else obs
    out = []
    if rail["pillarFrom"] >= 0:
        if any(drivable(x + dx, z + dz) for dx, dz in ((0, 0), (0.9, 0), (-0.9, 0), (0, 0.9), (0, -0.9))):
            out.append("が車道に立っている")
        if in_water(x, z, 0.9):
            out.append("が水の中に立っている")
        if in_homan(x, z, 1.0):
            out.append("が宝満山とぶつかる")
        if not in_rect(x, z, LAND, -0.9):
            out.append("が陸の外にある")
        for o in obs:
            if o[5] < rail["deckTop"] and o[1] - 0.9 < x < o[2] + 0.9 and o[3] - 0.9 < z < o[4] + 0.9:
                out.append("が %s とぶつかる" % o[0])
    elif in_rect(x, z, (LAND[0] - 1.5, LAND[1] + 1.5, -11.5, LAND[3] + 1.5)):
        out.append("が見えない壁の内がわ（陸）にある")
    return out


# ---- 組み立て ----------------------------------------------------------------------------------------------------


def ramp_rect(rail, center, s0, s1, side):
    return base.ramp_rect(rail, center, s0, s1, side)


def deck_boxes(exclude_id):
    """ほかの高架の橋げた（上から見た細い四角の列）。坂がもぐりこまないか見るため"""
    out = []
    for r in RAILS:
        if r["id"] == exclude_id or r["pillarFrom"] < 0:
            continue
        c = fillet(r["center"], r["r"])
        L = length(c)
        s = 0.0
        while s <= L:
            (x, z), _ = at_dist(c, s)
            h = r["deckW"] / 2 + 2.2  # ホームまで
            out.append(("deck:" + r["id"], x - h, x + h, z - h, z + h, r["deckTop"] - 0.8, r["deckTop"] + 8.0))
            s += 1.0
    return out


def ramp_problems(rail, pts, pillars=(), obs=None):
    obs = OBS if obs is None else obs
    xs, zs = [p[0] for p in pts], [p[1] for p in pts]
    out = []
    n = 12
    for i in range(n + 1):
        for j in range(5):
            u, v = i / n, j / 4
            a = (pts[0][0] + (pts[1][0] - pts[0][0]) * u, pts[0][1] + (pts[1][1] - pts[0][1]) * u)
            b = (pts[3][0] + (pts[2][0] - pts[3][0]) * u, pts[3][1] + (pts[2][1] - pts[3][1]) * u)
            x, z = a[0] + (b[0] - a[0]) * v, a[1] + (b[1] - a[1]) * v
            if drivable(x, z):
                out.append("車道")
            if in_homan(x, z, 0.5):
                out.append("宝満山")
            if in_water(x, z, 0.3):
                out.append("水")
            if not in_rect(x, z, LAND, -0.3):
                out.append("陸の外")
    pil = [("pillar", px - 0.6, px + 0.6, pz - 0.6, pz + 0.6, 0.0, rail["deckTop"]) for px, pz in pillars]
    for o in obs + deck_boxes(rail["id"]) + pil:
        if o[5] < rail["deckTop"] + 3 and o[6] - o[5] > 0.3 and o[1] < max(xs) + 0.4 and o[2] > min(xs) - 0.4 and o[3] < max(zs) + 0.4 and o[4] > min(zs) - 0.4:
            out.append(o[0])
    return sorted(set(out))


def find_ramp(rail, center, s0, s1, pillars=()):
    L = length(center)
    for side in (1, -1):
        hi = s0 + 0.5
        while hi <= s1 - 0.5 + 1e-6:
            for lo in (hi + RAMP_LEN, hi - RAMP_LEN):
                if 0.5 <= lo <= L - 0.5 and not ramp_problems(rail, ramp_rect(rail, center, lo, hi, side), pillars):
                    return {"side": side, "low": round(lo, 2), "high": round(hi, 2), "w": RAMP_W}
            hi += 1.0
    return None


LINK_W = 2.0  # のりかえの通路のはば


def link_walk(rail, center, st, other_id):
    """この駅（線のはし）のホームから、となりの線の駅のホームまでの、まっすぐな通路（上から見た四角・高さはホームと同じ）。
    この線のホーム（左右 2 本）のうち、相手の駅のホームの横に届くほうを使う。通路は、相手のホームの外のはし → この線の橋げたのはし"""
    other = next(r for r in RAILS if r["id"] == other_id)
    oc = fillet(other["center"], other["r"])
    otl = other["cars"] * other["carLen"] + (other["cars"] - 1) * other["gap"]
    oL = length(oc)
    # 相手の線の、こちらに近いほうのはしの駅（s0〜s1）
    (sx, sz), _ = at_dist(oc, 0.0)
    (tx, tz), _ = at_dist(oc, oL)
    (ex, ez), d = at_dist(center, st["s1"] if st["s1"] > length(center) / 2 else st["s0"])
    if math.hypot(sx - ex, sz - ez) < math.hypot(tx - ex, tz - ez):
        os0, os1 = 0.5, 0.5 + otl + 1.0
    else:
        os0, os1 = oL - otl - 1.5, oL - 0.5
    (ax, az), od = at_dist(oc, os0)
    (bx, bz), _ = at_dist(oc, os1)
    lx, lz = left_of(*d)
    end_x = ex - d[0] * 1.0  # この線のホームの中へ 1 studs（ホームにのせる）
    for side in (1, -1):
        pz = ez + lz * side * (rail["deckW"] / 2 + 0.7)
        if min(az, bz) + 1.5 < pz < max(az, bz) - 1.5:
            olx, olz = left_of(*od)
            oside = 1 if (ex - ax) * olx > 0 else -1
            ox = ax + olx * oside * (other["deckW"] / 2 + 0.7 - 0.7)  # 相手のホームの内のはし（ホームの上にのせる）
            x0, x1 = sorted((ox, end_x))
            return {"x0": round(x0, 2), "x1": round(x1, 2), "z0": round(pz - LINK_W / 2, 2), "z1": round(pz + LINK_W / 2, 2), "top": round(rail["deckTop"] + 0.35, 2)}
    return None


def build():
    roads = []
    for r in ROADS:
        loop = road_loop(r["pts"], r["lane"])
        item = {"id": r["id"], "when": "always", "speed": r["speed"], "vehicles": r["vehicles"],
                "loop": [list(p) for p in loop], "length": round(length(loop + [loop[0]]), 3)}
        roads.append(item)
    # TOWN-040: 都市高速（環状線ふう）の車。形は scripts/gen-town13-highway.py の Town13HighwayLayout.json（読むだけ）。
    # y = 車の下の高さ（橋げたの道の面の上）。今の 5 本のうしろに足すので、今の道の番号（TrafficDelay_1〜5・road_1_1 など）は変わらない
    if HIGHWAY_FILE.exists():
        hw = json.loads(HIGHWAY_FILE.read_text(encoding="utf-8"))
        for ln in hw["lanes"]:
            roads.append({"id": ln["id"], "when": "always", "speed": HIGHWAY_SPEED, "vehicles": HIGHWAY_VEHICLES,
                          "loop": [list(p) for p in ln["pts"]], "length": ln["length"], "y": round(hw["deckTop"] + 0.1, 3),
                          "ys": ln["ys"]})  # 点ごとの高さ（大牟田線ふうの高架をまたぐ所で高くなる）
    rails = []
    for r in RAILS:
        center = fillet(r["center"], r["r"])
        L = length(center)
        tracks = []
        for k, off in enumerate(r["tracks"]):
            pts = offset_line(center, off)
            legs = train_schedule(r, length(pts))
            period, dt, samples = sample_schedule(legs, 0.2)
            tracks.append({"pts": [[round(x, 3), round(z, 3)] for x, z in pts], "period": round(period, 4), "dt": round(dt, 6),
                           "phase": round(r.get("phase0", 0.0) + period * k / len(r["tracks"]) + period * 0.25 * k, 3), "p": samples})
        pillars = []
        s = r["pillarStep"] / 2
        sides = [0.0] + [sgn * (r["deckW"] / 2 + 0.9 + 0.5 * k) for k in range(0, 5) for sgn in (1, -1)]
        while r["pillarStep"] > 0 and s < L:
            found = False
            for side in sides:  # まず橋げたのまん中の下。だめなら道のわき（橋げたの横）
                for ds in [0.0] + [k * 0.5 * sgn for k in range(1, 14) for sgn in (1, -1)]:
                    if 0 < s + ds < L:
                        (x, z), d = at_dist(center, s + ds)
                        lx, lz = left_of(*d)
                        px, pz = x + lx * side, z + lz * side
                        if not pillar_problems(r, px, pz):
                            pillars.append([round(px, 2), round(pz, 2)])
                            found = True
                            break
                if found:
                    break
            s += r["pillarStep"]
        # FIX-NATURAL-001: 橋げたのはしが、いちばんはしの柱より END_PILLAR_GAP 以上先へ出ているときは、はしの近くに柱を足す
        # （前は JR ふうの南のはし〔空港の手前〕が柱から 10 先まで、柱なしで宙に出ていた）。endPillars = True の線だけ
        if r.get("endPillars") and r["pillarStep"] > 0:
            for s_end, inward in ((END_PILLAR_IN, 1), (L - END_PILLAR_IN, -1)):
                (ex, ez), _ = at_dist(center, 0.0 if inward == 1 else L)  # 橋げたのほんとうのはし
                gap0 = min(math.dist((ex, ez), p) for p in pillars) if pillars else 0.0
                if not pillars or gap0 <= END_PILLAR_GAP:
                    continue
                done = False
                for ds in [k * 0.5 * inward for k in range(0, 9)]:  # はしに近い所から。まん中の下がだめなら道のわき（橋げたの横・ほかの柱と同じ）
                    for side in sides:
                        (x, z), d = at_dist(center, s_end + ds)
                        lx, lz = left_of(*d)
                        px, pz = x + lx * side, z + lz * side
                        if min(math.dist((px, pz), q) for q in pillars) < END_PILLAR_MIN:
                            continue  # 今までの柱のすぐ横に足しても、はしは宙に出たまま
                        if math.dist((ex, ez), (px, pz)) > gap0 - 2.0:
                            continue  # はしが 2 以上近くならないなら足さない（大牟田線ふうの北のはしは車道の上で、柱を立てられない）
                        if not pillar_problems(r, px, pz):
                            p = [round(px, 2), round(pz, 2)]
                            if inward == 1:
                                pillars.insert(0, p)
                            else:
                                pillars.append(p)
                            done = True
                            break
                    if done:
                        break
        item = {"id": r["id"], "look": r["look"], "deckTop": r["deckTop"], "deckW": r["deckW"], "pillarFrom": r["pillarFrom"],
                "center": [list(p) for p in center], "pillars": pillars, "tracks": tracks,
                "cars": r["cars"], "carLen": r["carLen"], "gap": r["gap"], "carW": TRAIN_W, "carH": TRAIN_H}
        if r.get("flag"):
            item["flag"] = r["flag"]
        if r["pillarStep"] == 0:
            item["shared"] = True  # 同じ高架（hakata_jr）の上を走る線。橋げた・柱は作らない（線路の砂利だけ）
        if r.get("stations"):
            train_len = r["cars"] * r["carLen"] + (r["cars"] - 1) * r["gap"]
            sts = []
            for st in r["stations"]:
                s0 = 0.5 if st["at"] == "start" else L - train_len - 1.5
                item_st = {"text": st["text"], "s0": round(s0, 2), "s1": round(s0 + train_len + 1.0, 2), "sign": st.get("sign", True)}
                if st.get("link"):
                    # のりかえの通路: 坂のかわりに、となりの線の駅のホームと、ホームの高さの通路でつなぐ（二日市駅）
                    item_st["ramp"] = None
                    item_st["link"] = link_walk(r, center, item_st, st["link"])
                else:
                    item_st["ramp"] = find_ramp(r, center, item_st["s0"], item_st["s1"], [tuple(p) for p in pillars])
                sts.append(item_st)
            item["stations"] = sts
        rails.append(item)
    airport = {"fence": FENCE, "runwayZ": RUNWAY_Z, "plane": {"len": base.PLANE["len"], "span": base.PLANE["span"], "count": base.PLANE["count"]},
               "modes": {"clear": build_plane_moved("clear")}}
    return {
        "_comment": "TOWN-022: 1/13 の新しい街の乗り物の道すじ（scripts/gen-town13-traffic.py が書く・手で直さない）。Town13Layout.ENABLED = true のときだけ使う。"
                    "形と乗り物の番号の作り方は TownTrafficLayout.json と同じ（roads・rails・airport）。足した項目: rails[].pillars はまん中の線から外れてもよい（道のわきの柱）・"
                    "rails[].shared（同じ高架の上を走る線・橋げたは作らない）・airport.fence.west（さくの海側の見えない壁）",
        "roads": roads,
        "rails": rails,
        "airport": airport,
    }


# ---- 確かめる ----------------------------------------------------------------------------------------------------


def hit_box(x, z, r, b):
    return b[0] - r < x < b[1] + r and b[2] - r < z < b[3] + r


def check(data):
    errors = []
    CHK = OBS + HOUSES
    pillar_pts = [(p[0], p[1]) for rail in data["rails"] if rail["pillarFrom"] >= 0 for p in rail["pillars"]]

    # 1) 車とバス
    for road in data["roads"]:
        loop = [tuple(p) for p in road["loop"]]
        total = road["length"]
        half = max(CAR[v][1] for v in road["vehicles"]) / 2
        gap = total / len(road["vehicles"]) - max(CAR[v][0] for v in road["vehicles"])
        if gap < STOP_AHEAD + 2.0:
            errors.append("道 %s: 車の間がせまい（%.1f studs）" % (road["id"], gap))
        if road.get("y"):
            continue  # TOWN-040: 高架の上の道（都市高速）は、gen-town13-highway.py --check が橋げたの上を走るかを見る
        bad_drive, bad_obs = [], []
        s = 0.0
        while s < total:
            (x, z), (dx, dz) = at_dist(loop, s, closed=True)
            lx, lz = left_of(dx, dz)
            for k in (-half, 0.0, half):
                if not drivable(x + lx * k, z + lz * k):
                    bad_drive.append((round(x, 1), round(z, 1)))
                    break
                if in_water(x + lx * k, z + lz * k):
                    bad_obs.append(("water", round(x, 1), round(z, 1)))
            on_road = drivable(x, z)
            for o in CHK:
                # TOWN-019 の区画（港など）に道の面がかかっている所は、道の面のほうを使う（区画の物は道の面に置かない約束）
                if o[0].startswith("lot:") and LOTS[o[0][4:]]["owner"] == "TOWN-019" and on_road:
                    continue
                if o[5] < 2.5 and hit_box(x, z, half + 0.1, o[1:5]):
                    bad_obs.append((o[0], round(x, 1), round(z, 1)))
            for (px, pz) in pillar_pts:
                if abs(px - x) < half + 0.7 and abs(pz - z) < half + 0.7:
                    bad_obs.append(("pillar", round(x, 1), round(z, 1)))
            if in_homan(x, z, half + 0.5):
                bad_obs.append(("homan", round(x, 1), round(z, 1)))
            s += 0.5
        if bad_drive:
            errors.append("道 %s: 道の外を走る所がある %s" % (road["id"], sorted(set(bad_drive))[:6]))
        if bad_obs:
            errors.append("道 %s: ぶつかる物がある %s" % (road["id"], sorted(set(bad_obs))[:6]))
        # 同じ道の車の間（1 周を等間かくに並べる・止まるときは道ぜんぶが止まるので、間は変わらない）は上で見た
    for i, a in enumerate(data["roads"]):
        for b in data["roads"][i + 1:]:
            if a.get("y") != b.get("y"):
                continue  # 高さのちがう道（地面と都市高速）は、上から見てかさなってよい
            if a.get("y") and b.get("y"):
                # 都市高速の内回りと外回り: まん中の分かれ目をはさむ（バスのはば 1.7 ＋ すき間 0.5 より広いか）
                worst = min(math.dist(p, q) for p in a["loop"][::4] for q in b["loop"][::4])
                if worst < CAR["bus"][1] + 0.5:
                    errors.append("道 %s と %s が近すぎる（%.2f）" % (a["id"], b["id"], worst))
                continue
            near = None
            for p in a["loop"]:
                for q in b["loop"]:
                    if math.dist(p, q) < 4.0:
                        near = (p, q)
                        break
                if near:
                    break
            if near:
                errors.append("道 %s と %s が近すぎる（車がかさなる）: %s" % (a["id"], b["id"], near))
    # 2) 高架
    decks = []
    for rail in data["rails"]:
        center = [tuple(p) for p in rail["center"]]
        L = length(center)
        y0 = rail["deckTop"] - 0.8
        y1 = rail["deckTop"] + rail["carH"] + 0.3
        half = rail["deckW"] / 2
        hits = set()
        s = 0.0
        while s <= L:
            (x, z), _ = at_dist(center, s)
            if rail["pillarFrom"] >= 0 and in_homan(x, z, half + 1.0):
                hits.add("homan")
            for o in CHK:
                if o[6] > y0 and o[5] < y1 and hit_box(x, z, half, o[1:5]):
                    hits.add(o[0])
            if rail["pillarFrom"] >= 0 and not in_rect(x, z, LAND, -half):
                hits.add("陸の外")
            if not rail.get("shared"):
                decks.append((rail["id"], x, z, half))
            s += 0.5
        for st in rail.get("stations", []):
            s = st["s0"] - 0.5
            while s <= st["s1"] + 0.5:
                (x, z), _ = at_dist(center, s)
                for o in CHK:
                    # ホーム（橋げたの外 1.4）
                    if o[6] > y0 and o[5] < rail["deckTop"] + 0.35 and hit_box(x, z, half + 1.4, o[1:5]):
                        hits.add("ホーム:" + o[0])
                    # 屋根の柱と屋根・名前の板
                    if o[6] > rail["deckTop"] and o[5] < rail["deckTop"] + 0.35 + ROOF_GAP + 1.9 and hit_box(x, z, half + 1.6, o[1:5]):
                        hits.add("屋根:" + o[0])
                if in_homan(x, z, half + 1.6):
                    hits.add("屋根:homan")
                s += 0.5
        if hits:
            errors.append("高架 %s: ぶつかる物がある %s" % (rail["id"], sorted(hits)[:8]))
        for (x, z) in rail["pillars"]:
            for e in pillar_problems(rail, x, z, CHK):
                errors.append("高架 %s: 柱 (%s, %s) %s" % (rail["id"], x, z, e))
        for st in rail.get("stations", []):
            rp = st.get("ramp")
            if rp:
                bad = [e for e in ramp_problems(rail, ramp_rect(rail, center, rp["low"], rp["high"], rp["side"]),
                                                [tuple(p) for p in rail["pillars"]], CHK) if e.startswith("house:")]
                if bad:
                    errors.append("高架 %s: 駅 %s の坂が %s とぶつかる" % (rail["id"], st["text"], bad))
            lk = st.get("link")
            if "link" in st and not lk:
                errors.append("高架 %s: 駅 %s ののりかえの通路を置ける所がない" % (rail["id"], st["text"]))
                continue
            if lk:
                for o in CHK:
                    if o[6] > lk["top"] - 1.2 and o[5] < lk["top"] + ROOF_GAP and o[1] < lk["x1"] and o[2] > lk["x0"] and o[3] < lk["z1"] and o[4] > lk["z0"]:
                        errors.append("高架 %s: のりかえの通路が %s とぶつかる" % (rail["id"], o[0]))
                if lk["x1"] - lk["x0"] > 16:
                    errors.append("高架 %s: のりかえの通路が長すぎる（%.1f）" % (rail["id"], lk["x1"] - lk["x0"]))
                continue
            if not st.get("ramp"):
                errors.append("高架 %s: 駅 %s にのぼり坂を置ける所がない" % (rail["id"], st["text"]))
        gaps = [math.dist(a, b) for a, b in zip(rail["pillars"], rail["pillars"][1:])]
        if rail.get("shared"):
            pass
        elif not rail["pillars"] or max(gaps or [0]) > 22:
            errors.append("高架 %s: 柱の間が 22 studs より広い所がある" % rail["id"])
        for tr in rail["tracks"]:
            tl = length([tuple(p) for p in tr["pts"]])
            train_len = rail["cars"] * rail["carLen"] + (rail["cars"] - 1) * rail["gap"]
            if min(tr["p"]) < train_len - 0.01 or max(tr["p"]) > tl + 0.01:
                errors.append("高架 %s: 電車が線路のはしからはみ出す" % rail["id"])
    # 高架どうし（橋げたの四角が重ならない）
    for i in range(len(decks)):
        a = decks[i]
        for b in decks[i + 1:]:
            if a[0] != b[0] and abs(a[1] - b[1]) < a[3] + b[3] + 1.0 and abs(a[2] - b[2]) < a[3] + b[3] + 1.0:
                errors.append("高架 %s と %s がかさなる（%.1f, %.1f）" % (a[0], b[0], a[1], a[2]))
                break

    # 3) 飛行機
    ap = data["airport"]
    f = ap["fence"]
    if not in_rect((f["x0"] + f["x1"]) / 2, (f["z0"] + f["z1"]) / 2, LOTS["airport"]["rect"]) or f["x0"] < LOTS["airport"]["rect"][0] or f["x1"] > LOTS["airport"]["rect"][1] \
            or f["z0"] < LOTS["airport"]["rect"][2] or f["z1"] > LOTS["airport"]["rect"][3]:
        errors.append("空港のさくが、区画 airport の外に出る")
    half_len, half_span = ap["plane"]["len"] / 2, ap["plane"]["span"] / 2
    jr = [r for r in data["rails"] if r["look"] == "jr"]
    for mode, pl in ap["modes"].items():
        n = len(pl["samples"])
        for k, sm in enumerate(pl["samples"]):
            x, y, z, fx, fy, fz, roll = sm
            hl = math.hypot(fx, fz) or 1
            fx, fz = fx / hl, fz / hl
            if y < 3.0:
                for a, b in ((half_len, 0), (-half_len, 0), (1.5, half_span), (1.5, -half_span), (-1.5, half_span), (-1.5, -half_span),
                             (-half_len + 1, 3.6), (-half_len + 1, -3.6)):
                    cx = x + fx * a + (-fz) * b
                    cz = z + fz * a + fx * b
                    if not (f["z0"] + 0.3 < cz < f["z1"] - 0.3) or cx > f["x1"] - 0.3:
                        errors.append("飛行機 %s: 地面を走るときにさくの外へ出る（%.1f 秒・%.1f, %.1f）" % (mode, k * pl["dt"], cx, cz))
                        break
            for r in jr:
                xs = [p[0] for p in r["center"]]
                zs = [p[1] for p in r["center"]]
                if min(xs) - 6 < x < max(xs) + 6 and min(zs) - 12 < z < max(zs) + 12 and y < r["deckTop"] + r["carH"] + 4:
                    errors.append("飛行機 %s: JR の高架の上を低く通る（%.1f, %.1f, 高さ %.1f）" % (mode, x, z, y))
                    break
            # 陸の上（滑走路のさくの中と、その西の着陸の通り道〔さくと同じ z のはば・陸の西のはしまで〕はのぞく）を低く飛ばない。
            # 宝満山・ターミナル・管制塔より十分高い。陸を宗像・福津まで広げたので（TOWN-037）、通り道は宗像の地区の中を通る。
            # その通り道（x LAND.x0〜さく・z さくの z0〜z1）には物を置かない（Town13Layout の munakata の決まり）
            if y < 12.0 and in_rect(x, z, LAND) and not (f["z0"] < z < f["z1"] and LAND[0] - 1 < x < f["x1"]):
                errors.append("飛行機 %s: 陸の上を低く飛ぶ（%.1f, %.1f, 高さ %.1f）" % (mode, x, z, y))
            for o in CHK:
                if o[6] > y - 3 and hit_box(x, z, half_span, o[1:5]) and not o[0].startswith("lot:"):
                    errors.append("飛行機 %s: %s にぶつかる（%.1f, %.1f, 高さ %.1f）" % (mode, o[0], x, z, y))
                    break
        best = 1e9
        idx = [int(round(ph / pl["dt"])) for ph in pl["phases"]]
        for k in range(n):
            for i in range(len(idx)):
                for j in range(i + 1, len(idx)):
                    best = min(best, math.dist(pl["samples"][(k + idx[i]) % n][:3], pl["samples"][(k + idx[j]) % n][:3]))
        if best < 40.0:
            errors.append("飛行機 %s: 2 機が近づきすぎる（%.1f studs）" % (mode, best))
        print("  飛行機 %s: 1 周 %.1f 秒・地面 %.1f 秒・2 機のいちばん近いきょり %.1f" % (mode, pl["period"], pl["ground"]["groundTime"], best))

    # 4) 人がいたら止まる（サーバーの TownSmashService と同じ決まりで動かしてみる）
    errors += stop_sim(data)
    return errors


# ---- 人がいたら止まる（計算）----------------------------------------------------------------------------------------


def _vehicle_frame(loop_pts, s, length_, total):
    """クライアント・サーバーの placeBetween と同じ: 前 s + 0.4L と うしろ s - 0.4L の点のまん中と向き"""
    half = length_ * 0.4
    (fx, fz), _ = at_dist(loop_pts, (s + half) % total, closed=True)
    (bx, bz), _ = at_dist(loop_pts, (s - half) % total, closed=True)
    d = norm(fx - bx, fz - bz)
    return ((fx + bx) / 2, (fz + bz) / 2), d


def stop_sim(data):
    """人を道の車線のまん中・線路の上に立たせて、0.1 秒ごとに TownSmashService と同じ決まりで待ち時間を数える。
    乗り物の体（長さ × はば）が人の体（はば 2・半径 1）にかさなったら問題"""
    errors = []
    dt = 0.1
    body = 1.0  # 人の体の半径（HumanoidRootPart のまわり・おおよそ）
    for road in data["roads"]:
        loop = [tuple(p) for p in road["loop"]]
        total = road["length"]
        n = len(road["vehicles"])
        worst = 1e9
        for frac in (0.13, 0.37, 0.61, 0.86):  # 1 周のいろいろな所に人を立たせる（U ターンの近くもふくむ）
            (px, pz), _ = at_dist(loop, total * frac, closed=True)
            delay = 0.0
            t = 0.0
            armed = False  # はじめから人に車がかさなっている所は数えない（車のいる所に、あとから人が立つのは止められない）
            while t < total / road["speed"] + 10.0:
                blocked = False
                near = 1e9
                for k in range(n):
                    L, Wd = CAR[road["vehicles"][k]]
                    s = (t - delay) * road["speed"] + total * k / n
                    (cx, cz), (dx, dz) = _vehicle_frame(loop, s, L, total)
                    rx, rz = px - cx, pz - cz
                    fwd = rx * dx + rz * dz
                    side = abs(rx * (-dz) + rz * dx)
                    if -L / 2 - 0.5 < fwd < L / 2 + STOP_AHEAD and side < Wd / 2 + 1.4:
                        blocked = True
                    # かさなり: 車の四角（長さ × はば）と人の円
                    ox = max(0.0, abs(fwd) - L / 2)
                    oz = max(0.0, side - Wd / 2)
                    near = min(near, math.hypot(ox, oz) - body)
                armed = armed or near > 0.5
                if armed:
                    worst = min(worst, near)
                if blocked:
                    delay += dt
                t += dt
        if worst < 0:
            errors.append("道 %s: 前に立った人に車がかさなる（%.2f studs）" % (road["id"], worst))
        print("  止まる 道 %-10s 人と車のいちばん近いきょり %.2f studs" % (road["id"], worst))
    for rail in data["rails"]:
        for ti, tr in enumerate(rail["tracks"]):
            pts = [tuple(p) for p in tr["pts"]]
            tl = length(pts)
            train_len = rail["cars"] * rail["carLen"] + (rail["cars"] - 1) * rail["gap"]
            period, tdt, samples = tr["period"], tr["dt"], tr["p"]

            def front(t, delay):
                tt = (t + tr["phase"] - delay) % period
                k = int(tt // tdt)
                u = tt / tdt - k
                a, b = samples[k % len(samples)], samples[(k + 1) % len(samples)]
                return a + (b - a) * u

            worst = 1e9
            for frac in (0.2, 0.5, 0.8):
                ps = tl * frac
                delay = 0.0
                t = 0.0
                armed = False  # はじめから電車がいる所は数えない
                while t < period + 10.0:
                    p = front(t, delay)
                    d = front(t + 0.3, delay) - p
                    s0, s1 = p - train_len, p
                    if d > 0.001:
                        s1 += TRAIN_AHEAD
                    elif d < -0.001:
                        s0 -= TRAIN_AHEAD
                    if s0 - 0.5 < ps < s1 + 0.5:
                        delay += dt
                    # 体どうしのきょり（線路にそって）
                    p = front(t + dt, delay)
                    gap = max(p - train_len - ps, ps - p) - body
                    armed = armed or gap > 0.5
                    if armed:
                        worst = min(worst, gap)
                    t += dt
            if worst < 0:
                errors.append("高架 %s の線路 %d: 線路に立った人に電車がかさなる（%.2f studs）" % (rail["id"], ti + 1, worst))
            print("  止まる 電車 %-10s 線路 %d 人と電車のいちばん近いきょり %.2f studs" % (rail["id"], ti + 1, worst))
    return errors


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    data = build()
    text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    for r in data["roads"]:
        print("  道 %-10s 1 周 %6.1f studs・%d 台" % (r["id"], r["length"], len(r["vehicles"])))
    for r in data["rails"]:
        print("  電車 %-11s 柱 %d 本・1 往復 %s 秒・駅 %s" % (r["id"], len(r["pillars"]), [t["period"] for t in r["tracks"]],
                                                     [(s["text"], s["ramp"]) for s in r.get("stations", [])]))
    errors = check(data)
    if "--check" in sys.argv:
        if not OUT.exists() or OUT.read_text(encoding="utf-8").strip() != text:
            errors.append("%s が台本と合っていない。python scripts/gen-town13-traffic.py で書き出し直す" % OUT.relative_to(ROOT))
    else:
        OUT.write_text(text + "\n", encoding="utf-8")
        print("書き出した: %s（%d バイト）" % (OUT.relative_to(ROOT), len(text)))
    if errors:
        print("問題:")
        for e in errors:
            print("  - " + e)
        return 1
    print("OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
