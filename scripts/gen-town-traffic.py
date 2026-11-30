#!/usr/bin/env python3
"""TOWN-011: 福岡の街の乗り物（車・バス・電車・飛行機）の道すじを作り、確かめる。

書き出すもの: src/shared/TownTrafficLayout.json（サーバーの TownTraffic が高架と空港のさくを、クライアントの TownTraffic が乗り物を動かすのに読む）。
座標は街の座標（TownKit と同じ）: x = ジムの扉を出て右（西）が＋・z = 扉から前（南）が＋・y = 高さ。単位は studs。

確かめること（--check。CI でも走らせる）:
  - JSON が、この台本から作ったものと同じか（手で直していないか）
  - 車とバスの道すじ（左側通行・両はしで U ターン）が、道（PLATEAU の車道の面・手で作った道の板）の上にあるか。
    当たりのある部品（自販機・バス停・木の幹・駐車中の車の当たり）とぶつからないか
  - 電車の高架（橋げた・駅・電車の高さまで）が、建物・木・看板とぶつからないか。柱が車道に立っていないか
  - 飛行機が、滑走路のさくの中だけを地面で走り、2 機がいつでも十分はなれているか。高架の電車の上を低く通らないか

使い方:
  python scripts/gen-town-traffic.py          # JSON を書き出す
  python scripts/gen-town-traffic.py --check  # 書き出さずに確かめる（問題があれば 1 で終わる）
外部のライブラリは使わない（CI の Windows ランナーでそのまま動く）。
"""
import csv
import json
import math
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "src/shared/TownTrafficLayout.json"

# ---- 道すじの設計 -------------------------------------------------------------------------------------------------
# when: always = いつも走る / parked = Blender の見た目に駐車中の車と飛行機があるあいだだけ / clear = それを消した見た目になってから
#   （今の見た目のメッシュには、道に止まっている車と滑走路の飛行機が焼きこんである。それとかさならない道すじだけを parked で走らせる）
# pts = 道のまん中の線。lane = まん中から車線のまん中まで（左側通行）。vehicles = 1 周に並べる順番（等間かく）
ROADS = [
    {"id": "avenue", "when": "always", "lane": 1.8, "speed": 7.0, "vehicles": ["car", "bus", "car", "car", "bus", "car"],
     "pts": [[1.0, 48.5], [1.5, 51], [2.1, 56], [1.7, 64], [1.2, 72], [0.7, 81], [0.2, 90], [-0.3, 100], [-0.8, 110],
             [-1.6, 118], [-2.6, 125], [-4.5, 130], [-7.6, 134.0]]},  # 天神の大通り（天神の北の入口 → 南のはしで曲がる所）
    {"id": "hakata", "when": "always", "lane": 1.5, "speed": 6.0, "vehicles": ["bus", "car", "car"],
     "pts": [[-110.8, 80], [-110.8, 142]]},  # 博多駅の前の通り
    {"id": "showa_center", "when": "parked", "lane": 2.0, "speed": 7.0, "vehicles": ["car", "bus", "car"],
     "pts": [[-24, 38], [34, 38]]},  # 扉の前の広場の先の大通り（駐車中の車の間だけ）
    {"id": "west_mid", "when": "parked", "lane": 1.8, "speed": 6.0, "vehicles": ["car", "car"],
     "pts": [[76, 66], [76, 112]]},
    {"id": "dazaifu_east", "when": "parked", "lane": 2.0, "speed": 6.0, "vehicles": ["car"],
     "pts": [[26.5, 146], [57, 146]]},
    {"id": "showa", "when": "clear", "lane": 2.0, "speed": 8.0, "vehicles": ["car", "bus", "car", "car", "car", "bus", "car"],
     "pts": [[-161, 38], [143, 38]]},  # 博多 ↔ 天神 ↔ 百道の大通り（はしからはしまで）
    {"id": "west", "when": "clear", "lane": 1.8, "speed": 7.0, "vehicles": ["car", "car", "car"],
     "pts": [[76, 45], [76, 132]]},
    {"id": "dazaifu", "when": "clear", "lane": 2.0, "speed": 6.0, "vehicles": ["car", "car"],
     "pts": [[-1, 146], [57, 146]]},
]
CAR = {"car": (2.6, 1.4), "bus": (4.4, 1.7)}  # 長さ・はば（Blender の駐車中の車と同じ大きさ）

# 電車: center = 高架のまん中の線（角は r で丸める）。tracks = まん中から線路までのずれ（2 本＝上りと下り）
RAILS = [
    {"id": "jr", "look": "jr", "deckTop": 3.4, "deckW": 6.0, "pillarFrom": -2.2, "pillarStep": 12,
     "center": [[-178, 4], [-178, 172]], "r": 0, "tracks": [-1.6, 1.6],
     "cars": 3, "carLen": 8.0, "gap": 0.5, "vmax": 14.0, "acc": 3.0, "wait": 6.0,
     "stops": ["start", 108.0, "end"]},  # 博多の海ぞい（見えない壁の外・海の上）。北のはし → 博多駅の横 → 南のはし（空港の手前）
    {"id": "nishitetsu", "look": "nishitetsu", "deckTop": 10.0, "deckW": 6.0, "pillarFrom": 0.0, "pillarStep": 11,
     "center": [[85.5, 70], [85.5, 139.5], [36, 139.5]], "r": 9, "tracks": [-1.6, 1.6],
     "cars": 3, "carLen": 8.0, "gap": 0.5, "vmax": 12.0, "acc": 3.0, "wait": 6.0,
     "stops": ["start", "end"],
     "stations": [{"text": "ohori", "at": "start"}, {"text": "tenjin", "at": "end", "sign": False}]},  # 大濠公園の東 → 天神の南のはし（大牟田線と同じ天神駅）
    # 2026-11-30 オーナー「西鉄大牟田線も天神駅につながる線として追加」: 天神駅（上の線の終点のすぐ東・同じ向き）から南へ。薄いグリーンの車両
    {"id": "omuta", "look": "omuta", "deckTop": 10.0, "deckW": 6.0, "pillarFrom": 0.0, "pillarStep": 11,
     "center": [[35, 139.5], [-49, 139.5], [-49, 246]], "r": 9, "tracks": [-1.6, 1.6],
     "cars": 3, "carLen": 8.0, "gap": 0.5, "vmax": 12.0, "acc": 3.0, "wait": 6.0,
     "stops": ["start", "end"],
     "stations": [{"text": "tenjin", "at": "start", "signS": 0.0}, {"text": "futsukaichi", "at": "end"}]},  # 天神 → 那珂川ぞいに南へ → 二日市
    # 2026-11-30 オーナー「JRの電車や新幹線も動くようにしてください」: 博多駅のうしろの高架（Blender の見た目と、当たりの箱 Track_Bed がもうある・上の面 y 3）。
    # mesh = True: 高架・柱・駅はサーバーで作らない。flag = Config の TRAFFIC.HAKATA_TRAINS が true のときだけ走らせる
    # （見た目のメッシュに止まっている新幹線が焼きこんであるあいだは false。メッシュを入れかえたら true）
    {"id": "hakata_jr", "look": "jr", "mesh": True, "flag": "HAKATA_TRAINS", "deckTop": 3.0, "deckW": 7.0, "pillarFrom": 0.0, "pillarStep": 0,
     "center": [[-165.5, 47.5], [-165.5, 133.0]], "r": 0, "tracks": [-1.6], "phase0": 0.0,
     "cars": 3, "carLen": 8.0, "gap": 0.5, "vmax": 9.0, "acc": 2.5, "wait": 6.0,
     "stops": ["start", 42.75, "end"]},  # 東がわの線路（x -163.9）。北のはし → 博多駅 → 南のはし
    {"id": "shinkansen", "look": "shinkansen", "mesh": True, "flag": "HAKATA_TRAINS", "deckTop": 3.0, "deckW": 7.0, "pillarFrom": 0.0, "pillarStep": 0,
     "center": [[-165.5, 47.5], [-165.5, 133.0]], "r": 0, "tracks": [1.6], "phase0": 9.0,
     "cars": 3, "carLen": 10.0, "gap": 0.4, "vmax": 11.0, "acc": 2.5, "wait": 8.0,
     "stops": ["start", 42.75, "end"]},  # 西がわの線路（x -167.1）
]
ROOF_GAP = 7.2  # 駅のホームの上の面から屋根の下まで（src/server/TownTraffic.luau と同じ）
RAMP_W = 2.0  # 駅ののぼり坂（高架の駅に歩いてのぼる）のはば
TRAIN_H = 2.5  # 電車の高さ（橋げたの上から）
TRAIN_W = 2.4

# 飛行機: 滑走路（Blender の空港と同じ・z = 195）。さくの中だけ地面を走る。2 機が半周ずらして同じ道すじを回る
RUNWAY_Z = 195.0
FENCE = {"x0": -171.0, "x1": -76.0, "z0": 184.0, "z1": 206.0}  # 海側（x0）は街の見えない壁（Barrier_Left）がふさぐ
PLANE = {"len": 20.0, "span": 18.0, "count": 2, "dt": 0.2}
PLANE_MODES = {
    # 着地 → 止まる → その場で向きを変える → 海へ向かって飛び立つ → 海の上で大回り → また着地
    "clear": {"touch": -161.0, "stop": -121.0, "lift": -153.0},
    "parked": {"touch": -168.0, "stop": -150.0, "lift": -169.0},  # 滑走路のまん中の飛行機（メッシュ）の手前だけで
}
V_TOUCH, V_LIFT, V_AIR = 16.0, 20.0, 18.0
WAIT_GROUND, SPIN_TIME = 3.0, 3.5

# ---- 街のデータを読む ----------------------------------------------------------------------------------------------


def load(path):
    return json.load(open(ROOT / path, encoding="utf-8"))


HAND_ROADS = [(-5, 5, 30, 44), (-5, 5, 140, 150), (-165, 146, 34, 42), (-86, -50, 100, 108), (62, 92, 100, 108),
              (-112, -104, 42, 74), (72, 80, 14, 135), (-5, 60, 142, 150)]  # FukuokaTown.luau の buildRoads と同じ
TENJIN_WINDOW = (-50, 62, 44, 140)
PLATEAU_WINDOWS = [TENJIN_WINDOW, (-163, -86, 74, 147), (84, 136, 43, 67)]
# 駐車中の車とバス（Blender の build_ground・FukuokaAreas.streetColliders と同じ。PLATEAU の範囲の中は置かれない）
PARKED_CARS = [(-30, 36, 0, False), (40, 40, 0, False), (-90, 36, 0, True), (112, 40, 0, False), (-2.5, 70, 90, False),
               (2.5, 120, 90, True), (-60, 102, 0, False), (30, 106, 0, False), (-110, 70, 90, False), (-106, 122, 90, False),
               (74, 60, 90, False), (78, 118, 90, False), (20, 144, 0, False), (-140, 106, 0, True)]
PARKED_PLANE = (-133.5, -108.5, 185.0, 205.0, 0.0, 7.0)  # 滑走路のまん中の飛行機（Blender）。x0, x1, z0, z1, y0, y1


HOMAN = load("src/shared/HomanShape.json")


def homan_r(x, z):
    """宝満山のいちばん下の段の、(x, z) の向きの半径（FukuokaAreas の rAt と同じ考え・となりの 2 つの向きの大きいほう）"""
    a = math.degrees(math.atan2(z - HOMAN["cz"], x - HOMAN["cx"])) % 360
    row = HOMAN["tiers"][0]
    n = HOMAN["dirs"]
    i = int(a // (360 / n)) % n
    return max(row[i], row[(i + 1) % n])


def in_homan(x, z, margin):
    return math.hypot(x - HOMAN["cx"], z - HOMAN["cz"]) < homan_r(x, z) + margin


def in_window(x, z, w, m=0.0):
    return w[0] - m < x < w[1] + m and w[2] - m < z < w[3] + m


def parked_boxes():
    out = []
    for x, z, yaw, bus in PARKED_CARS:
        if any(in_window(x, z, w) for w in PLATEAU_WINDOWS):
            continue
        L, W = (4.4, 1.7) if bus else (2.6, 1.4)
        hx, hz = (W / 2, L / 2) if yaw == 90 else (L / 2, W / 2)
        out.append((x - hx, x + hx, z - hz, z + hz))
    return out


class Drivable:
    """車が走れる所: PLATEAU の車道の三角形（天神・博多駅）と、それ以外の手で作った道の板"""

    def __init__(self):
        self.tris = []
        for area in ("tenjin", "hakata"):
            for t in load("assets/design/streets_%s.json" % area)["carriage"]:
                self.tris.append([(p[0], p[1]) for p in t])
        self.rects = [r for r in HAND_ROADS]
        self.grid = {}
        for i, t in enumerate(self.tris):
            xs, zs = [p[0] for p in t], [p[1] for p in t]
            for gx in range(int(math.floor(min(xs) / 4)), int(math.floor(max(xs) / 4)) + 1):
                for gz in range(int(math.floor(min(zs) / 4)), int(math.floor(max(zs) / 4)) + 1):
                    self.grid.setdefault((gx, gz), []).append(i)

    def inside(self, x, z):
        for (x0, x1, z0, z1) in self.rects:
            # PLATEAU の範囲の中は、手で作った道の板を置いていない（FukuokaTown.luau の buildRoads）
            if x0 <= x <= x1 and z0 <= z <= z1 and not any(in_window(x, z, w) for w in PLATEAU_WINDOWS[:2]):
                return True
        for i in self.grid.get((int(math.floor(x / 4)), int(math.floor(z / 4))), []):
            if point_in_tri(x, z, self.tris[i]):
                return True
        return False


def point_in_tri(x, z, t):
    (ax, az), (bx, bz), (cx, cz) = t
    d1 = (x - bx) * (az - bz) - (ax - bx) * (z - bz)
    d2 = (x - cx) * (bz - cz) - (bx - cx) * (z - cz)
    d3 = (x - ax) * (cz - az) - (cx - ax) * (z - az)
    neg = d1 < -1e-9 or d2 < -1e-9 or d3 < -1e-9
    pos = d1 > 1e-9 or d2 > 1e-9 or d3 > 1e-9
    return not (neg and pos)


NUM = r"(-?\d+(?:\.\d+)?)"


def obstacles():
    """ぶつかってはいけない物（上から見た四角と高さ）。[name, x0, x1, z0, z1, y0, y1, solid]"""
    out = []
    t = load("src/shared/TenjinLayout.json")
    p = load("src/shared/PlateauLayout.json")
    for b in t["plateau"] + t["buildings"] + p["hakata"]["boxes"] + p["momochi"]["boxes"]:
        out.append(["bldg:" + b["id"], b["x0"], b["x1"], b["z0"], b["z1"], 0.0, b["h"], True])
    for row in csv.DictReader(open(ROOT / "assets/blender/fukuoka_town_layout.csv", encoding="utf-8")):
        x, y, z = float(row["x"]), float(row["y"]), float(row["z"])
        sx, sy, sz = float(row["sx"]), float(row["sy"]), float(row["sz"])
        out.append(["csv:" + row["name"], x - sx / 2, x + sx / 2, z - sz / 2, z + sz / 2, y - sy / 2, y + sy / 2, True])
    box_re = re.compile(r'K\.box\(parent, "([^"]+)"[^,]*, ' + ", ".join([NUM] * 6) + r"(.*)")
    cyl_re = re.compile(r'K\.cyl\(parent, "([^"]+)"[^,]*, ' + ", ".join([NUM] * 5) + r"(.*)")
    sign_re = re.compile(r'K\.signPost\(parent, "([^"]+)", ' + ", ".join([NUM] * 5))
    for f in ("src/server/FukuokaAreas.luau", "src/server/FukuokaTown.luau", "src/server/TownPhotoSpot.luau", "src/server/TownRally.luau"):
        for line in open(ROOT / f, encoding="utf-8"):
            m = box_re.search(line)
            if m:
                name = m.group(1)
                if name.startswith(("Barrier", "Land_", "Road", "Airport_Runway", "Airport_Dash", "Plane_", "Track_Bed", "Train_")) or name in ("Seabed", "Water"):
                    continue
                x0, x1, y0, y1, z0, z1 = map(float, m.groups()[1:7])
                out.append(["box:" + name, min(x0, x1), max(x0, x1), min(z0, z1), max(z0, z1), y0, y1, "collide = false" not in m.group(8)])
                continue
            m = cyl_re.search(line)
            if m:
                x, z, y0, y1, d = map(float, m.groups()[1:6])
                out.append(["cyl:" + m.group(1), x - d / 2, x + d / 2, z - d / 2, z + d / 2, y0, y1, "collide = false" not in m.group(7)])
                continue
            m = sign_re.search(line)
            if m:
                x, z, w, h, top = map(float, m.groups()[1:6])
                yaw90 = "yaw = 90" in line
                hx, hz = (0.3, w / 2) if yaw90 else (w / 2, 0.3)
                out.append(["sign:" + m.group(1), x - hx, x + hx, z - hz, z + hz, 0.0, top, False])
    # お社と鳥居（K.shrine・K.torii。屋根は w + 2.4 × d + 2.4 まで出る。2026-11-30 Studio で柱がけごのお社の屋根にめりこんだので足した）
    shrine_re = re.compile(r'K\.shrine\(parent, "([^"]+)", ' + ", ".join([NUM] * 5))
    torii_re = re.compile(r'K\.torii\(parent, "([^"]+)", ' + ", ".join([NUM] * 4))
    shrines = [("KegoShrine", t["park"]["shrine"][0], t["park"]["shrine"][1], 5.0, 4.0, 2.6)]
    toriis = [("KegoShrine_Torii", t["park"]["torii"][0], t["park"]["torii"][1], 4.0, 4.0)]
    for line in open(ROOT / "src/server/FukuokaAreas.luau", encoding="utf-8"):
        m = shrine_re.search(line)
        if m:
            shrines.append((m.group(1),) + tuple(map(float, m.groups()[1:6])))
        m = torii_re.search(line)
        if m:
            toriis.append((m.group(1),) + tuple(map(float, m.groups()[1:5])))
    for name, x, z, w, d, h in shrines:
        top = 0.6 + h + max(1.6, h * 0.6) + 0.3
        out.append(["shrine:" + name, x - w / 2 - 1.2, x + w / 2 + 1.2, z - d / 2 - 1.2, z + d / 2 + 1.2, 0.0, top, True])
    for name, x, z, w, hh in toriis:
        r = w / 2 + 0.8
        out.append(["torii:" + name, x - r, x + r, z - r, z + r, 0.0, hh + 1.0, True])
    # 城あとの桜（for の中で植えている）と、太宰府の参道のうめ（メッシュの無い街だけ）
    for (x, z) in ((52, 112), (72, 112), (73, 124), (51, 128), (62, 135)):
        out.append(["tree:castle", x - 2.2, x + 2.2, z - 2.2, z + 2.2, 0.0, 5.9, False])
        out.append(["trunk:castle", x - 0.35, x + 0.35, z - 0.35, z + 0.35, 0.0, 2.4, True])
    # 宝満山（まん中 100, 200・いちばん外の段の半径はおよそ 62・高さ 45）
    # くり返し部品（木・ヤナギ・自販機・バス停など）
    props = load("src/shared/TownPropsLayout.json")
    for area, items in props.items():
        if area in ("_comment", "kinds"):
            continue
        for it in items:
            kind, x, z, s = it[0], it[1], it[2], it[4]
            base = it[5] if len(it) > 5 else 0.0
            if kind.startswith("tree_") or kind == "plum":
                out.append(["prop:" + kind, x - 1.7 * s, x + 1.7 * s, z - 1.7 * s, z + 1.7 * s, base, base + 8.0 * s, False])
                out.append(["prop:%s_trunk" % kind, x - 0.3, x + 0.3, z - 0.3, z + 0.3, base, base + 5.0 * s, True])
            elif kind == "willow":
                out.append(["prop:willow", x - 2.0 * s, x + 2.0 * s, z - 2.0 * s, z + 2.0 * s, base, base + 6.5 * s, True])
            elif kind in ("vending", "busstop"):
                r = 1.4
                out.append(["prop:" + kind, x - r, x + r, z - r, z + r, base, base + 3.2, True])
            elif kind in ("yatai_a", "yatai_b", "shop_a", "shop_b"):
                out.append(["prop:" + kind, x - 2.5, x + 2.5, z - 2.5, z + 2.5, base, base + 4.0, True])
            elif kind == "palm_b":
                out.append(["prop:palm", x - 3, x + 3, z - 3, z + 3, base, base + 8.0 * s, False])
    return out


_CACHE = {}


def town():
    if not _CACHE:
        _CACHE["drive"] = Drivable()
        _CACHE["obs"] = obstacles()
    return _CACHE["drive"], _CACHE["obs"]


def pillar_problems(rail, x, z):
    """柱（1 x 1）を (x, z) に立てるときの問題の一覧（空なら OK）"""
    drive, obs = town()
    out = []
    if rail["pillarFrom"] >= 0:
        if any(drive.inside(x + dx, z + dz) for dx, dz in ((0, 0), (0.9, 0), (-0.9, 0), (0, 0.9), (0, -0.9))):
            out.append("が車道に立っている")
        if in_homan(x, z, 1.0):
            out.append("が宝満山とぶつかる")
        for o in obs:
            if o[5] < rail["deckTop"] and o[0x1] - 0.9 < x < o[2] + 0.9 and o[3] - 0.9 < z < o[4] + 0.9:
                out.append("が %s とぶつかる" % o[0])
    elif x > -171.5:
        out.append("が見えない壁の内がわ（陸）にある")
    return out


# ---- 形の計算 ----------------------------------------------------------------------------------------------------


def norm(x, z):
    d = math.hypot(x, z)
    return (x / d, z / d) if d > 1e-9 else (0.0, 0.0)


def left_of(dx, dz):
    """進む向き (dx, dz) の左（街の座標）。南（+z）を向くと左は東（-x）"""
    return (-dz, dx)


def offset_line(pts, off):
    """折れ線を左へ off ずらす（角は2本の線の交わる所）"""
    out = []
    n = len(pts)
    for i in range(n):
        if i == 0:
            d = norm(pts[1][0] - pts[0][0], pts[1][1] - pts[0][1])
            l = left_of(*d)
            out.append((pts[0][0] + l[0] * off, pts[0][1] + l[1] * off))
        elif i == n - 1:
            d = norm(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1])
            l = left_of(*d)
            out.append((pts[i][0] + l[0] * off, pts[i][1] + l[1] * off))
        else:
            d0 = norm(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1])
            d1 = norm(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1])
            l0, l1 = left_of(*d0), left_of(*d1)
            mx, mz = norm(l0[0] + l1[0], l0[1] + l1[1])
            c = mx * l0[0] + mz * l0[1]
            k = off / max(c, 0.3)
            out.append((pts[i][0] + mx * k, pts[i][1] + mz * k))
    return out


def arc(cx, cz, r, a0, a1, steps):
    return [(cx + r * math.cos(a0 + (a1 - a0) * i / steps), cz + r * math.sin(a0 + (a1 - a0) * i / steps)) for i in range(steps + 1)]


def road_loop(pts, lane):
    """左側通行の 1 周: 行きの車線 → 先のはしで U ターン → 帰りの車線 → 始めのはしで U ターン"""
    go = offset_line(pts, lane)
    back = offset_line(list(reversed(pts)), lane)

    def uturn(end, prev, steps=6):
        dx, dz = norm(end[0] - prev[0], end[1] - prev[1])
        lx, lz = left_of(dx, dz)
        a0 = math.atan2(lz, lx)
        # 左から右へ、進む向きの先を回る半円（右回り＝左のずれから、前を通って、右のずれへ）
        a_front = math.atan2(dz, dx)
        sgn = 1 if ((a_front - a0 + math.pi) % (2 * math.pi) - math.pi) > 0 else -1
        return arc(end[0], end[1], lane, a0, a0 + sgn * math.pi, steps)[1:-1]

    loop = list(go) + uturn(pts[-1], pts[-2]) + list(back) + uturn(pts[0], pts[1])
    return [(round(x, 3), round(z, 3)) for x, z in loop]


def fillet(pts, r, step_deg=10):
    """折れ線の角を半径 r の円弧で丸める"""
    if r <= 0 or len(pts) < 3:
        return [tuple(p) for p in pts]
    out = [tuple(pts[0])]
    for i in range(1, len(pts) - 1):
        p0, p1, p2 = pts[i - 1], pts[i], pts[i + 1]
        d0 = norm(p1[0] - p0[0], p1[1] - p0[1])
        d1 = norm(p2[0] - p1[0], p2[1] - p1[1])
        turn = math.atan2(d0[0] * d1[1] - d0[1] * d1[0], d0[0] * d1[0] + d0[1] * d1[1])
        t = r * math.tan(abs(turn) / 2)
        a = (p1[0] - d0[0] * t, p1[1] - d0[1] * t)
        n0 = left_of(*d0) if turn > 0 else (d0[1], -d0[0])
        c = (a[0] + n0[0] * r, a[1] + n0[1] * r)
        start = math.atan2(a[1] - c[1], a[0] - c[0])
        steps = max(2, int(math.ceil(math.degrees(abs(turn)) / step_deg)))
        out += arc(c[0], c[1], r, start, start + turn, steps)
    out.append(tuple(pts[-1]))
    return [(round(x, 3), round(z, 3)) for x, z in out]


def length(pts):
    return sum(math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1]) for i in range(len(pts) - 1))


def at_dist(pts, s, closed=False):
    """折れ線の上の距離 s の点と向き"""
    seq = list(pts) + ([pts[0]] if closed else [])
    total = length(seq)
    if closed:
        s %= total
    s = max(0.0, min(total, s))
    for i in range(len(seq) - 1):
        a, b = seq[i], seq[i + 1]
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        if s <= L or i == len(seq) - 2:
            t = 0 if L < 1e-9 else min(1.0, s / L)
            return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t), norm(b[0] - a[0], b[1] - a[1])
        s -= L
    return seq[-1], (1.0, 0.0)


# ---- 電車の時刻表（行きと帰り・駅で止まる）----------------------------------------------------------------------


def trapezoid(d, vmax, acc):
    """d だけ進むのにかかる時間と、t 秒後の進んだ距離を返す関数"""
    ta = vmax / acc
    if d < vmax * ta:  # 最高速まで行かない
        ta = math.sqrt(d / acc)
        vmax = acc * ta
        tc = 0.0
    else:
        tc = (d - vmax * ta) / vmax
    T = 2 * ta + tc

    def pos(t):
        if t <= ta:
            return 0.5 * acc * t * t
        if t <= ta + tc:
            return 0.5 * acc * ta * ta + vmax * (t - ta)
        u = T - t
        return d - 0.5 * acc * u * u

    return T, pos


def train_schedule(rail, line_len):
    """前のはしの位置 p（線路の始めからの距離）の時刻表。行きで駅に止まり、終点で折り返す。[(長さ, 関数)]"""
    train_len = rail["cars"] * rail["carLen"] + (rail["cars"] - 1) * rail["gap"]
    lo, hi = train_len + 1.0, line_len - 1.0
    stops = []
    for s in rail["stops"]:
        if s == "start":
            stops.append(lo)
        elif s == "end":
            stops.append(hi)
        else:
            stops.append(min(hi, max(lo, s + train_len / 2)))  # 数字は電車のまん中を止める所
    route = stops + list(reversed(stops[:-1]))
    legs = []
    for i in range(len(route) - 1):
        legs.append(("wait", rail["wait"], route[i]))
        T, f = trapezoid(abs(route[i + 1] - route[i]), rail["vmax"], rail["acc"])
        legs.append(("move", T, route[i], route[i + 1], f))
    return legs


def sample_schedule(legs, dt):
    period = sum(l[1] for l in legs)
    n = int(round(period / dt))
    dt = period / n
    out = []
    for k in range(n):
        t = k * dt
        for l in legs:
            if t <= l[1] + 1e-9:
                if l[0] == "wait":
                    out.append(round(l[2], 2))
                else:
                    a, b, f = l[2], l[3], l[4]
                    d = f(min(t, l[1]))
                    out.append(round(a + (d if b >= a else -d), 2))
                break
            t -= l[1]
    return period, dt, out


# ---- 飛行機の 1 周 -----------------------------------------------------------------------------------------------


def bezier(p0, p1, p2, p3, t):
    u = 1 - t
    return tuple(u * u * u * a + 3 * u * u * t * b + 3 * u * t * t * c + t * t * t * d for a, b, c, d in zip(p0, p1, p2, p3))


def air_points(lift_x, touch_x):
    """飛び立ってから着地するまで（海の上で大回り）。(x, y, z) の点の列（細かく・角が目立たないように 1〜2 studs ごと）"""
    pts = []
    # 1) 海へ向かって上がる（-x へ）。はじめはゆっくり上がりはじめる（機首が急に上がらないように・高さの式の傾きが 0 から）
    D = (-320.0, 36.0, RUNWAY_Z)
    n1 = 120
    for i in range(n1 + 1):
        t = i / n1
        u = 3 * t * t - 2 * t * t * t if t < 0.5 else 0.5 + (t - 0.5) * 1.5 - (t - 0.5) ** 2 * 1.0  # なめらかに上がり、終わりで少しゆるむ
        pts.append((lift_x + (D[0] - lift_x) * t, D[1] * min(1.0, u), RUNWAY_Z))
    # 2) 南（+z）へ半円を描いて向きを変える（まん中 (-320, 295)・半径 100）
    R, cz = 100.0, RUNWAY_Z + 100.0
    for i in range(1, 181):
        a = math.pi * i / 180
        pts.append((D[0] - R * math.sin(a), 36.0 + 4.0 * math.sin(a), cz - R * math.cos(a)))
    # 3) 滑走路の線へもどる S 字（+x へ向いたまま）・下がりはじめる
    E, G = (D[0], 36.0, RUNWAY_Z + 2 * R), (-236.0, 12.0, RUNWAY_Z)
    for i in range(1, 161):
        pts.append(bezier(E, (E[0] + 60.0, 34.0, E[2]), (G[0] - 60.0, 14.0, RUNWAY_Z), G, i / 160))
    # 4) 最後の進入と、地面の近くで機首を少し上げて（下がり方をゆるめて）着地する
    for i in range(1, 81):
        pts.append(bezier(G, (G[0] + 25.0, 7.0, RUNWAY_Z), (touch_x - 22.0, 0.6, RUNWAY_Z), (touch_x, 0.0, RUNWAY_Z), i / 80))
    return pts, G


def build_plane(mode):
    m = PLANE_MODES[mode]
    touch, stop, lift = m["touch"], m["stop"], m["lift"]
    dt = PLANE["dt"]
    timeline = []  # (時間, 関数(t) -> (x, y, z, fx, fy, fz))

    # 着地のあとの減速（+x へ）
    d1 = stop - touch
    T1 = 2 * d1 / V_TOUCH

    def roll_in(t):
        x = touch + V_TOUCH * t - 0.5 * (V_TOUCH / T1) * t * t
        return (x, 0.0, RUNWAY_Z, 1.0, 0.0, 0.0)

    timeline.append((T1, roll_in))
    timeline.append((WAIT_GROUND, lambda t: (stop, 0.0, RUNWAY_Z, 1.0, 0.0, 0.0)))

    def spin(t):
        u = t / SPIN_TIME
        a = math.pi * (0.5 - 0.5 * math.cos(math.pi * u))  # ゆっくり回りはじめて、ゆっくり止まる
        return (stop, 0.0, RUNWAY_Z, math.cos(a), 0.0, math.sin(a))

    timeline.append((SPIN_TIME, spin))
    d2 = stop - lift
    T2 = 2 * d2 / V_LIFT

    def roll_out(t):
        x = stop - 0.5 * (V_LIFT / T2) * t * t
        return (x, 0.0, RUNWAY_Z, -1.0, 0.0, 0.0)

    timeline.append((T2, roll_out))
    air, G = air_points(lift, touch)
    seg = []
    for i in range(len(air) - 1):
        a, b = air[i], air[i + 1]
        seg.append(math.dist(a, b))
    total = sum(seg)
    # 速さ: 飛び立ち V_LIFT → 空 V_AIR → 着地 V_TOUCH（はしの 60 studs でなめらかに変える）
    cum = [0.0]
    for L in seg:
        cum.append(cum[-1] + L)

    def speed_at(s):
        if s < 60:
            return V_LIFT + (V_AIR - V_LIFT) * s / 60
        if s > total - 60:
            return V_TOUCH + (V_AIR - V_TOUCH) * (total - s) / 60
        return V_AIR

    # s → t の表（細かく積分）
    ts = [0.0]
    ss = [0.0]
    s = 0.0
    while s < total:
        ds = 0.5
        ts.append(ts[-1] + ds / speed_at(s + ds / 2))
        s = min(total, s + ds)
        ss.append(s)
    T3 = ts[-1]

    def fly(t):
        # t → s
        lo, hi = 0, len(ts) - 1
        while hi - lo > 1:
            mid = (lo + hi) // 2
            if ts[mid] <= t:
                lo = mid
            else:
                hi = mid
        k = 0 if ts[hi] == ts[lo] else (t - ts[lo]) / (ts[hi] - ts[lo])
        s = ss[lo] + (ss[hi] - ss[lo]) * k
        # s → 点
        j = 0
        lo, hi = 0, len(cum) - 1
        while hi - lo > 1:
            mid = (lo + hi) // 2
            if cum[mid] <= s:
                lo = mid
            else:
                hi = mid
        j = lo
        L = seg[j] if j < len(seg) else 1
        u = 0 if L < 1e-9 else (s - cum[j]) / L
        a, b = air[j], air[min(j + 1, len(air) - 1)]
        p = tuple(a[i] + (b[i] - a[i]) * u for i in range(3))
        f = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
        n = math.sqrt(sum(c * c for c in f)) or 1
        return (p[0], p[1], p[2], f[0] / n, f[1] / n, f[2] / n)

    timeline.append((T3, fly))
    period = sum(T for T, _ in timeline)
    n = int(round(period / dt))
    dt = period / n
    samples = []
    for k in range(n):
        t = k * dt
        for T, f in timeline:
            if t <= T + 1e-9:
                samples.append(f(min(t, T)))
                break
            t -= T
    # 空の向きは、前後 W 個の位置の差から決める（折れ線の角で向きがガクッと変わらないように）。地面ではそのまま
    W = 3
    fwd = []
    for k, sm in enumerate(samples):
        if sm[1] < 0.05 and samples[(k + 1) % n][1] < 0.05 and samples[(k - 1) % n][1] < 0.05:
            fwd.append(sm[3:6])
            continue
        a = samples[(k - W) % n]
        b = samples[(k + W) % n]
        f = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
        L = math.sqrt(sum(c * c for c in f))
        fwd.append(tuple(c / L for c in f) if L > 0.5 else sm[3:6])
    # かたむき（曲がるときに内がわへ）。向きの変わる速さを前後 1 秒の平均にして、なめらかに
    rates = []
    for k in range(n):
        a, b = fwd[(k - 1) % n], fwd[(k + 1) % n]
        ya, yb = math.atan2(a[2], a[0]), math.atan2(b[2], b[0])
        rates.append(((yb - ya + math.pi) % (2 * math.pi) - math.pi) / (2 * dt))
    span = int(round(1.0 / dt))
    out = []
    for k, sm in enumerate(samples):
        avg = sum(rates[(k + j) % n] for j in range(-span, span + 1)) / (2 * span + 1)
        roll = max(-30.0, min(30.0, math.degrees(avg) * 0.9))
        roll *= max(0.0, min(1.0, (sm[1] - 1.0) / 4.0))  # 地面の近くではかたむけない
        out.append([round(v, 2) for v in sm[:3]] + [round(v, 3) for v in fwd[k]] + [round(roll, 1)])
    ground = {"touch": touch, "stop": stop, "lift": lift, "groundTime": round(T1 + WAIT_GROUND + SPIN_TIME + T2, 2)}
    # 2 機目のずらし: 2 機のいちばん近いきょりが最も大きくなる所（半周の前後をさがす）
    phases = [0.0]
    if PLANE["count"] == 2:
        best, best_off = -1, n // 2
        for off in range(n // 4, 3 * n // 4 + 1):
            d = min(math.dist(out[k][:3], out[(k + off) % n][:3]) for k in range(0, n, 2))
            if d > best:
                best, best_off = d, off
        phases.append(round(best_off * dt, 4))
    return {"period": round(period, 4), "dt": round(dt, 6), "phases": phases, "samples": out, "ground": ground}


# ---- 組み立て ----------------------------------------------------------------------------------------------------


def ramp_rect(rail, center, s0, s1, side):
    """駅ののぼり坂の 4 すみ（街の座標）。ホームの外がわに、線路と同じ向きで、s0 のはしが地面・s1 のはしがホームの高さ"""
    (ax, az), (dx, dz) = at_dist(center, s0)
    (bx, bz), _ = at_dist(center, s1)
    lx, lz = left_of(dx, dz)
    o0 = side * (rail["deckW"] / 2 + 1.4 + 0.05)
    o1 = side * (rail["deckW"] / 2 + 1.4 + 0.05 + RAMP_W)
    return [(ax + lx * o0, az + lz * o0), (bx + lx * o0, bz + lz * o0), (bx + lx * o1, bz + lz * o1), (ax + lx * o1, az + lz * o1)]


def ramp_problems(rail, pts):
    drive, obs = town()
    xs, zs = [p[0] for p in pts], [p[1] for p in pts]
    out = []
    n = 12
    for i in range(n + 1):
        for j in range(5):
            u, v = i / n, j / 4
            a = (pts[0][0] + (pts[1][0] - pts[0][0]) * u, pts[0][1] + (pts[1][1] - pts[0][1]) * u)
            b = (pts[3][0] + (pts[2][0] - pts[3][0]) * u, pts[3][1] + (pts[2][1] - pts[3][1]) * u)
            x, z = a[0] + (b[0] - a[0]) * v, a[1] + (b[1] - a[1]) * v
            if drive.inside(x, z):
                out.append("車道")
            if in_homan(x, z, 0.5):
                out.append("宝満山")
            for w in WATER:
                if in_window(x, z, w, 0.3):
                    out.append("水")
    for o in obs:
        if o[5] < rail["deckTop"] + 3 and o[6] - o[5] > 0.3 and o[1] < max(xs) + 0.4 and o[2] > min(xs) - 0.4 and o[3] < max(zs) + 0.4 and o[4] > min(zs) - 0.4:
            # 四角どうしで見る（坂は線路と同じ向き＝ x か z の向きにまっすぐ）
            out.append(o[0])
    return sorted(set(out))


def find_ramp(rail, center, s0, s1):
    """駅ののぼり坂の場所を、ホームの外がわの右・左で、ぶつかる物のないほうに。低いはしは駅の両はしのどちらか"""
    if rail.get("mesh"):
        return None
    # 高いはし（ホームの高さ）はホームの横のどこか。低いはしは、そこから線路の向きに RAMP_LEN（駅の外まで出てもよい）
    L = length(center)
    for side in (1, -1):
        hi = s0 + 0.5
        while hi <= s1 - 0.5 + 1e-6:
            for lo in (hi + RAMP_LEN, hi - RAMP_LEN):
                if 0.5 <= lo <= L - 0.5 and not ramp_problems(rail, ramp_rect(rail, center, lo, hi, side)):
                    return {"side": side, "low": round(lo, 2), "high": round(hi, 2), "w": RAMP_W}
            hi += 1.0
    return None


RAMP_LEN = 13.0  # 坂の長さ（高さ 10.35 をのぼる・およそ 38 度。Humanoid は 89 度までの坂を歩ける）


WATER = [(-62, -50, 0, 250), (96, 168, 72, 128), (4, 36, 172, 188)]  # FukuokaTown.luau の WATER_HOLES（那珂川・大濠・心字池）


def build():
    roads = []
    for r in ROADS:
        loop = road_loop(r["pts"], r["lane"])
        roads.append({"id": r["id"], "when": r["when"], "speed": r["speed"], "vehicles": r["vehicles"],
                      "loop": [list(p) for p in loop], "length": round(length(loop + [loop[0]]), 3)})
    rails = []
    for r in RAILS:
        center = fillet(r["center"], r["r"])
        L = length(center)
        tracks = []
        for k, off in enumerate(r["tracks"]):
            pts = offset_line(center, off)
            # 線路の長さはまん中の線と少しちがうので、それぞれの線路で時刻表を作る
            legs = train_schedule(r, length(pts))
            period, dt, samples = sample_schedule(legs, 0.2)
            tracks.append({"pts": [[round(x, 3), round(z, 3)] for x, z in pts], "period": round(period, 4), "dt": round(dt, 6),
                           "phase": round(r.get("phase0", 0.0) + period * k / len(r["tracks"]) + period * 0.25 * k, 3), "p": samples})
        # 柱: だいたい pillarStep ごと。車道・物とぶつかる所は前後に 0.5 ずつずらして探す（見つからなければ置かない）
        pillars = []
        s = r["pillarStep"] / 2
        while s < L and not r.get("mesh"):
            for ds in [0.0] + [k * 0.5 * sgn for k in range(1, 9) for sgn in (1, -1)]:
                if 0 < s + ds < L:
                    (x, z), _ = at_dist(center, s + ds)
                    if not pillar_problems(r, x, z):
                        pillars.append([round(x, 2), round(z, 2)])
                        break
            s += r["pillarStep"]
        item = {"id": r["id"], "look": r["look"], "deckTop": r["deckTop"], "deckW": r["deckW"], "pillarFrom": r["pillarFrom"],
                "center": [list(p) for p in center], "pillars": pillars, "tracks": tracks,
                "cars": r["cars"], "carLen": r["carLen"], "gap": r["gap"], "carW": TRAIN_W, "carH": TRAIN_H}
        if r.get("mesh"):
            item["mesh"] = True
        if r.get("flag"):
            item["flag"] = r["flag"]
        if r.get("stations"):
            train_len = r["cars"] * r["carLen"] + (r["cars"] - 1) * r["gap"]
            sts = []
            for st in r["stations"]:
                s0 = 0.5 if st["at"] == "start" else L - train_len - 1.5
                item_st = {"text": st["text"], "s0": round(s0, 2), "s1": round(s0 + train_len + 1.0, 2), "sign": st.get("sign", True)}
                if "signS" in st:  # 名前の板の場所（まん中の線の上の距離）。天神駅は 2 つのホームの間に 1 枚
                    item_st["signS"] = st["signS"]
                item_st["ramp"] = find_ramp(r, center, item_st["s0"], item_st["s1"])
                sts.append(item_st)
            item["stations"] = sts
        rails.append(item)
    airport = {"fence": FENCE, "runwayZ": RUNWAY_Z, "plane": {"len": PLANE["len"], "span": PLANE["span"], "count": PLANE["count"]},
               "modes": {mode: build_plane(mode) for mode in PLANE_MODES}}
    return {
        "_comment": "TOWN-011: 街の乗り物の道すじ（scripts/gen-town-traffic.py が書く・手で直さない）。座標は街の座標（x = 扉を出て右（西）が＋・z = 扉から前（南）が＋）。"
                    "roads = 車とバスの 1 周（左側通行・両はしで U ターン・when = always / parked（見た目に駐車中の車と飛行機があるあいだ）/ clear（それを消したあと））。"
                    "rails = 高架の電車（center = 高架のまん中・tracks = 線路ごとの線と、前のはしの位置 p の時刻表（dt 秒ごと））。"
                    "airport = 滑走路のさくと、飛行機 1 機の 1 周（samples = [x, y, z, 前の向き x, y, z, かたむき（度）]・dt 秒ごと・count 機を半周ずつずらす）",
        "roads": roads,
        "rails": rails,
        "airport": airport,
    }


# ---- 確かめる ----------------------------------------------------------------------------------------------------


def check(data):
    errors = []
    drive, obs = town()
    parked = parked_boxes()

    def hit_box(x, z, r, b):
        return b[0] - r < x < b[1] + r and b[2] - r < z < b[3] + r

    # 1) 車とバス
    for road in data["roads"]:
        loop = [tuple(p) for p in road["loop"]]
        total = road["length"]
        half = max(CAR[v][1] for v in road["vehicles"]) / 2
        bad_drive, bad_obs = [], []
        s = 0.0
        while s < total:
            (x, z), (dx, dz) = at_dist(loop, s, closed=True)
            lx, lz = left_of(dx, dz)
            for k in (-half, 0.0, half):
                if not drive.inside(x + lx * k, z + lz * k):
                    bad_drive.append((round(x, 1), round(z, 1)))
                    break
            for o in obs:
                if o[7] and o[5] < 2.0 and hit_box(x, z, half + 0.1, o[1:5]):
                    bad_obs.append((o[0], round(x, 1), round(z, 1)))
            if in_homan(x, z, half + 0.5):
                bad_obs.append(("homan", round(x, 1), round(z, 1)))
            if road["when"] != "clear":
                for b in parked:
                    if hit_box(x, z, half + 1.4, b):
                        bad_obs.append(("parked-car", round(x, 1), round(z, 1)))
            s += 0.5
        if bad_drive:
            errors.append("道 %s: 道の外を走る所がある %s" % (road["id"], sorted(set(bad_drive))[:6]))
        if bad_obs:
            errors.append("道 %s: ぶつかる物がある %s" % (road["id"], sorted(set(bad_obs))[:6]))
    # 道どうしが交わらない（ちがう 1 周の車は同じ所を通らない）
    for i, a in enumerate(data["roads"]):
        for b in data["roads"][i + 1:]:
            if {a["when"], b["when"]} == {"parked", "clear"}:
                continue
            near = None
            for p in a["loop"][::2]:
                for q in b["loop"][::2]:
                    if math.dist(p, q) < 4.0:
                        near = (p, q)
                        break
                if near:
                    break
            if near:
                errors.append("道 %s と %s が近すぎる（車がかさなる）: %s" % (a["id"], b["id"], near))

    # 2) 電車の高架
    for rail in data["rails"]:
        center = [tuple(p) for p in rail["center"]]
        L = length(center)
        y0 = rail["deckTop"] - 0.8
        y1 = rail["deckTop"] + rail["carH"] + 0.3
        half = rail["deckW"] / 2 + (2.0 if rail.get("stations") else 0.0)
        hits = set()
        s = 0.0
        while s <= L:
            (x, z), _ = at_dist(center, s)
            if in_homan(x, z, half + 1.0):
                hits.add("homan")
            for o in obs:
                if o[6] > y0 and o[5] < y1 and hit_box(x, z, half, o[1:5]):
                    hits.add(o[0])
            s += 0.5
        # 駅の屋根と名前の板（ホームの上 ROOF_GAP の屋根・その上の板）。屋根のはばは deckW + 3.2
        for st in rail.get("stations", []):
            s = st["s0"] - 0.5
            while s <= st["s1"] + 0.5:
                (x, z), _ = at_dist(center, s)
                for o in obs:
                    if o[6] > rail["deckTop"] and o[5] < rail["deckTop"] + 0.35 + ROOF_GAP + 1.9 and hit_box(x, z, rail["deckW"] / 2 + 1.6, o[1:5]):
                        hits.add("屋根:" + o[0])
                s += 0.5
        if hits:
            errors.append("高架 %s: ぶつかる物がある %s" % (rail["id"], sorted(hits)[:8]))
        for (x, z) in rail["pillars"]:
            for e in pillar_problems(rail, x, z):
                errors.append("高架 %s: 柱 (%s, %s) %s" % (rail["id"], x, z, e))
        for st in rail.get("stations", []):
            if not st.get("ramp"):
                errors.append("高架 %s: 駅 %s にのぼり坂を置ける所がない" % (rail["id"], st["text"]))
        gaps = [math.dist(a, b) for a, b in zip(rail["pillars"], rail["pillars"][1:])]
        if rail.get("mesh"):
            pass  # 高架は Blender の見た目と当たりの箱（Track_Bed）がもうある
        elif not rail["pillars"] or max(gaps or [0]) > 22:  # 22 = 天神の南で、大通りと太宰府の道の交わる所をまたぐ（2026-11-30）
            errors.append("高架 %s: 柱の間が 22 studs より広い所がある" % rail["id"])
        for tr in rail["tracks"]:
            tl = length([tuple(p) for p in tr["pts"]])
            train_len = rail["cars"] * rail["carLen"] + (rail["cars"] - 1) * rail["gap"]
            if min(tr["p"]) < train_len - 0.01 or max(tr["p"]) > tl + 0.01:
                errors.append("高架 %s: 電車が線路のはしからはみ出す" % rail["id"])

    # 3) 飛行機
    ap = data["airport"]
    fz0, fz1 = ap["fence"]["z0"], ap["fence"]["z1"]
    half_len, half_span = ap["plane"]["len"] / 2, ap["plane"]["span"] / 2
    jr = [r for r in data["rails"] if r["look"] == "jr"]
    for mode, pl in ap["modes"].items():
        n = len(pl["samples"])
        for k, sm in enumerate(pl["samples"]):
            x, y, z, fx, fy, fz, roll = sm
            hl = math.hypot(fx, fz) or 1
            fx, fz = fx / hl, fz / hl
            if y < 3.0:
                # 地面の近く: 飛行機の四すみがさくの中（海側のはしは見えない壁の外まで出てよい）
                # 飛行機の形の出っぱり（はな・しっぽ・主翼の先・尾翼の先）。前 a・左 b
                for a, b in ((half_len, 0), (-half_len, 0), (1.5, half_span), (1.5, -half_span), (-1.5, half_span), (-1.5, -half_span),
                             (-half_len + 1, 3.6), (-half_len + 1, -3.6)):
                    cx = x + fx * a + (-fz) * b
                    cz = z + fz * a + fx * b
                    if not (fz0 + 0.3 < cz < fz1 - 0.3) or cx > ap["fence"]["x1"] - 0.3:
                        errors.append("飛行機 %s: 地面を走るときにさくの外へ出る（%.1f 秒・%.1f, %.1f）" % (mode, k * pl["dt"], cx, cz))
                        break
                if mode == "parked" and x + half_len > PARKED_PLANE[0] - 1.0 and z > PARKED_PLANE[2] - 1 and z < PARKED_PLANE[3] + 1:
                    errors.append("飛行機 parked: 滑走路のまん中の飛行機（メッシュ）とかさなる（x %.1f）" % x)
            for r in jr:
                xs = [p[0] for p in r["center"]]
                zs = [p[1] for p in r["center"]]
                if min(xs) - 6 < x < max(xs) + 6 and min(zs) - 12 < z < max(zs) + 12 and y < r["deckTop"] + r["carH"] + 4:
                    errors.append("飛行機 %s: JR の高架の上を低く通る（%.1f, %.1f, 高さ %.1f）" % (mode, x, z, y))
                    break
            if 3.0 <= y < 12.0 and -170 < x < 0 and not (fz0 < z < fz1):
                errors.append("飛行機 %s: 陸の上を低く飛ぶ（%.1f, %.1f, 高さ %.1f）" % (mode, x, z, y))
        # なめらかさ: 0.2 秒で機首の上げ下げ・かたむき・向きが大きく変わらない（Studio の確認で見つけたガクガクと急な機首上げ）
        for k in range(n):
            a, b = pl["samples"][k], pl["samples"][(k + 1) % n]
            pa = math.degrees(math.asin(max(-1, min(1, a[4]))))
            pb = math.degrees(math.asin(max(-1, min(1, b[4]))))
            if abs(pb - pa) > 4.0 or abs(b[6] - a[6]) > 4.0 or abs(pa) > 25.0:
                errors.append("飛行機 %s: %.1f 秒で向きが急に変わる（機首 %.1f → %.1f 度・かたむき %.1f → %.1f 度）" % (mode, k * pl["dt"], pa, pb, a[6], b[6]))
                break
        # 何機かを、それぞれ phases 秒ずらして同じ道すじを回す。どの 2 機もいつでも十分はなれているか
        best = 1e9
        idx = [int(round(ph / pl["dt"])) for ph in pl["phases"]]
        for k in range(n):
            for i in range(len(idx)):
                for j in range(i + 1, len(idx)):
                    a = pl["samples"][(k + idx[i]) % n]
                    b = pl["samples"][(k + idx[j]) % n]
                    best = min(best, math.dist(a[:3], b[:3]))
        if best < 40.0:
            errors.append("飛行機 %s: 2 機が近づきすぎる（%.1f studs）" % (mode, best))
        pl_info = "%s: 1 周 %.1f 秒・地面 %.1f 秒・2 機のいちばん近いきょり %.1f" % (mode, pl["period"], pl["ground"]["groundTime"], best)
        print("  飛行機 " + pl_info)
    return errors


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")  # Windows の CI でも日本語を出せるように
    data = build()
    text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    errors = check(data)
    for r in data["roads"]:
        print("  道 %-13s %-7s 1 周 %6.1f studs・%d 台" % (r["id"], r["when"], r["length"], len(r["vehicles"])))
    for r in data["rails"]:
        print("  電車 %-11s 柱 %d 本・1 往復 %s 秒" % (r["id"], len(r["pillars"]), [t["period"] for t in r["tracks"]]))
    if "--check" in sys.argv:
        if not OUT.exists() or OUT.read_text(encoding="utf-8").strip() != text:
            errors.append("%s が台本と合っていない。python scripts/gen-town-traffic.py で書き出し直す" % OUT.relative_to(ROOT))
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
