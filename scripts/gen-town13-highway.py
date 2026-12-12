#!/usr/bin/env python3
"""TOWN-040: 1/13 の新しい街に「福岡の都市高速の環状線ふう」の高架の道を作る（形を決めて、ぶつからないか確かめる）。

オーナー 2026-12-04「都市高速を再現します。環状線にしてランドマークの配置を確認しながら、都市高速道を配置してください。」

書き出すもの: src/shared/Town13HighwayLayout.json（サーバーの src/server/Town13Highway.luau が読んで橋げた・柱・坂・灯りを作る）。
車の道すじ（環状線の内回り・外回りの 2 本）は、この JSON の lanes に入れ、scripts/gen-town13-traffic.py が
Town13TrafficLayout.json の roads のうしろに足す（高さ y つき。クライアント・サーバーの TownTraffic と TownSmashService が使う）。

実物の環状線（福岡高速 環状線・千鳥橋JCT → 築港 → 天神北 → 西公園 → 百道 → … → 福重JCT → 野芥 → … → 月隈JCT → 半道橋 → 榎田 →
博多駅東 → 千代 → 呉服町 → 千鳥橋JCT）と、街の向き（扉を出て左が市場・博多、正面が天神、右が大濠・百道、奥が太宰府）を合わせて、
小さい街に入るように、次の 1 周にした（街の座標: x = 扉を出て右〔西〕が＋・z = 扉から前〔南〕が＋）:
  北（海ぞい・天神北〜西公園）  : 広場の前の道（昭和通りふう）の上 z 31.6。実物も長浜の市場のすぐ海がわを通る
  那珂川の河口                  : 那珂川の上を北へ（x −77.5）
  博多港（築港）                : 海の上 z −5（博多の町の北・箱崎の手前まで）
  東（千鳥橋〜呉服町〜博多駅東）: 箱崎と JR ふうの高架の間 x −226.5 を南へ
  南（博多駅の南〜天神〜大濠）  : 大通りの上 z 115（中洲・天神の大通りの上を西へ）
  大濠の南                      : 大通りのはし x 92 → 大濠の池の南 z 150.5（大濠の池は環状線の内がわ。実物と同じ）
  西（百道〜地行）              : 大濠の池とドームの間 x 179 を北へ（ドーム・タワー・博物館は外がわ。実物と同じ）
出入りの坂（ランプ）は 3 つ・そのまま先へのびる高架（香椎線ふう）が 1 つ:
  百道ランプ（ドームの前の道へおりる）・大濠ランプ（美術館の東へおりる）・空港ランプ（空港のさくの手前へおりる）・香椎線ふう（海の上を東の見えない壁まで）

形は自分で作った箱と円柱だけ（実在の会社のロゴ・標識・色の組み合わせは使わない。数字は公開の寸法の考え方だけ）。

確かめること（--check）:
  1) JSON が台本と同じか（手で直していないか）
  2) 橋げた（高さ 6.1〜8.4）が、ビル・ランドマーク・屋上の台・ほかの電車の高架・駅とぶつからないか
     （橋げたの下をくぐる物は、高さ 6.0 より低いこと。大牟田線ふうの高架〔下 8.4〕の下はくぐる）
  3) 柱が、車の走る所・水（那珂川と海はよい）・建物・家・くり返し部品（並木・ガードレールなど）・ほかの高架の柱とぶつからないか。柱の間が広すぎないか
  4) 坂が、車の走る所の上で低すぎないか（車の上 3.0 より上）・建物・家・ほかの区画とぶつからないか・陸の中で地面に着くか
  5) 環状線の車の道すじ 2 本が、橋げたの上（手すりの内がわ）だけを走るか
"""
import importlib.util
import json
import math
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "src/shared/Town13HighwayLayout.json"
STUDIO_CHECK = ROOT / "assets/studio/check_town13_highway_play.luau"  # Studio の Play 中だけで高架を置いて重なりを数える台本（JSON とモジュールの写し）

_spec = importlib.util.spec_from_file_location("gen_town13_traffic", ROOT / "scripts/gen-town13-traffic.py")
tr = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(tr)
base = tr.base
fillet, length, at_dist, left_of, norm = tr.fillet, tr.length, tr.at_dist, tr.left_of, tr.norm

# ---- 寸法（studs）---------------------------------------------------------------------------------------------------
DECK_TOP = 9.0  # 道の面の高さ（大通りのビル 4〜13 の間。箱げたの下 7.6 = 背 6.5 のキャラが下の道を歩いても頭が入らない）
DECK_W = 6.4  # 橋げたのはば（手すりの外から外。片がわ 1 車線ずつ）
SLAB = 0.6  # 道の板の厚さ（当たりあり）
GIRDER = 0.8  # 板の下の箱げた（見た目だけ）
UNDER = DECK_TOP - SLAB - GIRDER  # 7.6 = 橋げたのいちばん下
HEADROOM = 6.6  # 高架の上を歩く人の頭の上に、これだけ空ける（キャラの背 6.5）
# 大牟田線ふうの高架（面 10・架線の柱の上 13.6）と交わる所は、高架の上をまたぐ（Studio 確認: 下をくぐると高架の上の人の頭がつかえた）
HUMP_TOP = 18.5  # またぐ所の道の面（箱げたの下 17.1 > 下の高架の線路の上 10.4 + 歩く人の頭 6.6。架線の柱の上 13.6 より高い）
HUMP_FLAT = 7.0  # 交わる所から前後に、高さそのままの長さ
HUMP_RISE = 46.0  # のぼり・くだりの長さ（9.5 上がる・約 11.7 度）
# E2E-FIX-002: ジムの「街へお出かけ」の扉（街の座標 x 28.0・z 3.1 = Roblox の (39.4, 781.8)）の前を通る所も高くする。
# 低いまま（道の面 9・箱げたの下 7.6）だと、扉から出た目の高さに橋げたが横切り、柱が扉の正面に立って街が見えなかった（Roblox Player で確認・2026-12-08）
GYM_DOORS = [(27.98, 3.05)]
DOOR_PILLAR_HALF = 7.0  # 扉の正面の x ± これだけには柱を立てない（扉から見て正面に柱が来ないように）
# 広場の木（Plaza.TreeCrown・街の座標の x, z と、柱をはなす半径）。柱をずらしたら当たった木（Studio の重なりの確かめで見つけた）
PLAZA_TREES = [(8.0, 27.0, 2.6)]
PARAPET_H = 0.55  # 手すりの高さ
LANE = 1.55  # まん中から車線のまん中まで（左側通行）
CORNER_R = 10.0  # 角の丸み
PILLAR_STEP = 14.0  # 柱の間の目安
PILLAR_MAX_GAP = 22.0  # これより広いと問題
PILLAR_D = 1.3  # 柱の太さ
RAMP_W = 4.2  # 坂のはば（1 車線＋手すり）
RAMP_FALL = 38.0  # 坂がおりる長さ（9.0 → 0・約 13 度）
SEA_FLOOR = -4.0  # 海と川の柱は、ここから立てる
LAMP_STEP = 40.0  # 道の灯りの間
CLEAR_CAR = 3.0  # 車の走る所の上は、坂の下がこれより高いこと

# ---- 環状線の 1 周（角を丸める前の点・街の座標）。順番 = 実物の千鳥橋JCT → 築港 → … と同じ向きにそろえた ----------
# TOWN-RELAYOUT（オーナー 2026-12-10「ランドマークもしくは都市高速を福岡市内のマップに合わせて再配置してください。例えば、アクロスは環状線の中にあります。」）:
# 本物の環状線は、天神・博多・大濠だけでなく、南は野芥・堤・野多目、東は月隈・半道橋までの広い 1 周（docs/proposals/town_lm100/ring_real.py）。
# 前の 1 周（大通り z 115・大濠の池の南 z 150.5 で折り返す小さい 1 周）では、福岡城・赤れんが・市役所・美術館・友泉亭・動物園など 31 か所が
# 本物とちがって外になっていた。そこで、地区を動かしたあとの街（座標は動かしたあと・Town13Highway は K.wr で置く）の外まわりを 1 周する形にした:
#   北（天神北〜西公園）は前のまま広場の前の道の上 z 31.6・那珂川の河口・博多港の海の上 z −5（築港）、
#   東（千鳥橋〜博多駅東〜月隈）は JR ふうの高架（x −233）の外の海の上 x −247、南（金隈〜野多目〜堤〜野芥）は z 248、
#   西（福重〜百道）は大濠の南の街のはしの外 x 288。東の辺は空港の飛行機の通り道（z 162・高さ 1〜10）の上を、高くしてまたぐ。
# 名所の側（gen-town13-lm100.py）は、この 1 周の内か外かを本物とそろえて置く。
RING = [
    (288.0, 31.6),  # 北西の角（西公園〜百道のあたり）
    (-77.5, 31.6),  # 那珂川の西の岸（天神北〜那の津）
    (-77.5, -5.0),  # 那珂川の河口
    (-247.0, -5.0),  # 北東の角（千鳥橋JCT ふう）
    (-247.0, 248.0),  # 南東の角（月隈JCT ふう）
    (288.0, 248.0),  # 南西の角（野芥〜福重のあたり）
]
NAMES = ["西公園", "天神北", "築港", "千鳥橋", "月隈", "野芥"]  # 角の近くの名前（README と確かめの文だけ）

# ---- 地区を動かしたあとの座標（TOWN-RELAYOUT）。区画・建物・水・宝満山は「動かす前」の数字なので、地区のずれを足してから比べる ----
DIST = json.loads((ROOT / "src/shared/Town13Districts.json").read_text(encoding="utf-8"))


def d_off(x, z):
    """動かす前の点の地区のずれ（Shared/Town13Map.offset と同じ: part の中なら x0 <= x < x1）"""
    for d in DIST["districts"]:
        for r in d["part"]:
            if r[0] <= x < r[1] and r[2] <= z < r[3]:
                return d["dx"], d["dz"]
    return 0.0, 0.0


def d_key_off(key):
    for d in DIST["districts"]:
        if d["key"] == key:
            return d["dx"], d["dz"]
    return 0.0, 0.0


def fin(o):
    """[name, x0, x1, z0, z1, ...] の四角を、まん中の点の地区のずれで動かす"""
    dx, dz = d_off((o[1] + o[2]) / 2, (o[3] + o[4]) / 2)
    return [o[0], o[1] + dx, o[2] + dx, o[3] + dz, o[4] + dz] + list(o[5:])


def fin_r(r):
    dx, dz = d_off((r[0] + r[1]) / 2, (r[2] + r[3]) / 2)
    return (r[0] + dx, r[1] + dx, r[2] + dz, r[3] + dz)


# 陸（動かしたあと）: 動かさない陸 + 地区ごとの陸を動かした所。名所の台（Town13Land.json）は名所が都市高速をよけて置くので、ここでは海とみなす
FIN_LAND = [tuple(r) for r in DIST["keep"]] + [(r[0] + d["dx"], r[1] + d["dx"], r[2] + d["dz"], r[3] + d["dz"]) for d in DIST["districts"] for r in d["land"]]
FIN_WATER = {k: fin_r(r) for k, r in tr.WATER.items()}
HOMAN_OFF = d_key_off("dazaifu")  # 宝満山は太宰府の地区といっしょに動いた
WORLD = (-500.0, 500.0, -460.0, 460.0)  # 見えない壁のいちばん外（Town13Land.json の outer より内）
# 空港の飛行機の通り道（Town13TrafficLayout.json の airport: 高さ 17 より低い所は x −304〜−158・z 162 の線。つばさ 18 の半分 + 2）
PLANE_Z, PLANE_HALF, PLANE_X = 162.0, 11.0, (-310.0, -150.0)
PILLAR_MAX_GAP_PLANE = 30.0  # 飛行機の通り道をまたぐ所だけ、柱の間をこれまで広げてよい


def in_homan_f(x, z, m):
    return tr.in_homan(x - HOMAN_OFF[0], z - HOMAN_OFF[1], m)


def on_fin_land(x, z):
    return any(r[0] <= x <= r[1] and r[2] <= z <= r[3] for r in FIN_LAND)


def ring_center():
    pts = list(RING) + [RING[0], RING[1]]
    c = fillet(pts, CORNER_R, step_deg=15)
    # fillet は開いた折れ線なので、はじめの点（角の上）を落として、閉じた 1 周にする
    loop = c[1:-1]
    # 2 回目の角（RING[1]）の丸めを使うため、最後の点（RING[1] の角の途中）までで切った列を閉じる
    out = []
    for p in loop:
        if not out or math.dist(out[-1], p) > 1e-6:
            out.append(p)
    if math.dist(out[0], out[-1]) < 1e-6:
        out.pop()
    return [(round(x, 3), round(z, 3)) for x, z in out]


def humps(ring):
    """環状線が、ほかの高架（電車）の橋げたの下を通ってしまう所の、1 周の上の距離 s の列"""
    out = []
    L = closed_len(ring)
    acc = 0.0
    n = len(ring)
    for i in range(n):
        a, b = ring[i], ring[(i + 1) % n]
        seg = math.dist(a, b)
        for r in tr.RAILS:
            if r["pillarFrom"] < 0 or r["deckTop"] - 0.8 > DECK_TOP + HEADROOM or r["deckTop"] + 3.8 < UNDER:
                continue
            c = fillet(r["center"], r["r"])
            for j in range(len(c) - 1):
                p, q = c[j], c[j + 1]
                # 2 本の線分の交わり
                d1 = (b[0] - a[0], b[1] - a[1])
                d2 = (q[0] - p[0], q[1] - p[1])
                den = d1[0] * d2[1] - d1[1] * d2[0]
                if abs(den) < 1e-9:
                    continue
                u = ((p[0] - a[0]) * d2[1] - (p[1] - a[1]) * d2[0]) / den
                v = ((p[0] - a[0]) * d1[1] - (p[1] - a[1]) * d1[0]) / den
                if 0 <= u <= 1 and 0 <= v <= 1:
                    out.append(round((acc + u * seg) % L, 3))
        acc += seg
    return sorted(out)


def plane_humps(ring):
    """環状線が、空港の飛行機の低い通り道（z 162）を横切る所の 1 周の上の距離 s（そこを高くしてまたぐ）"""
    out = []
    L = closed_len(ring)
    acc = 0.0
    n = len(ring)
    for i in range(n):
        a, b = ring[i], ring[(i + 1) % n]
        seg = math.dist(a, b)
        if (a[1] - PLANE_Z) * (b[1] - PLANE_Z) < 0:
            u = (PLANE_Z - a[1]) / (b[1] - a[1])
            x = a[0] + (b[0] - a[0]) * u
            if PLANE_X[0] < x < PLANE_X[1]:
                out.append(round((acc + u * seg) % L, 3))
        acc += seg
    return out


def door_humps(ring):
    """ジムの扉からいちばん近い 1 周の上の距離 s（そこを高くする）"""
    L = closed_len(ring)
    out = []
    for dx, dz in GYM_DOORS:
        best, bs = 1e9, 0.0
        s = 0.0
        while s < L:
            (x, z), _ = at_dist(ring, s, closed=True)
            d = math.hypot(x - dx, z - dz)
            if d < best:
                best, bs = d, s
            s += 0.25
        out.append(round(bs, 3))
    return out


def height_at(s, hs, L):
    h = DECK_TOP
    for c in hs:
        d = abs(s - c) % L
        d = min(d, L - d)
        if d <= HUMP_FLAT:
            h = max(h, HUMP_TOP)
        elif d <= HUMP_FLAT + HUMP_RISE:
            h = max(h, HUMP_TOP - (HUMP_TOP - DECK_TOP) * (d - HUMP_FLAT) / HUMP_RISE)
    return h


def with_breaks(ring, hs):
    """のぼり・くだりの折れ目に点を足した 1 周と、1 周の上の距離の列"""
    L = closed_len(ring)
    ss, acc = [], 0.0
    for i in range(len(ring)):
        ss.append(acc)
        acc += math.dist(ring[i], ring[(i + 1) % len(ring)])
    for c in hs:
        for k in (-HUMP_FLAT - HUMP_RISE, -HUMP_FLAT, HUMP_FLAT, HUMP_FLAT + HUMP_RISE):
            ss.append((c + k) % L)
    ss = sorted(set(round(s, 3) for s in ss))
    pts = []
    out_s = []
    for s in ss:
        (x, z), _ = at_dist(ring, s, closed=True)
        if pts and math.dist(pts[-1], (x, z)) < 0.05:
            continue
        pts.append((round(x, 3), round(z, 3)))
        out_s.append(s)
    return pts, out_s


def closed_offset(pts, off):
    """閉じた 1 周を左へ off ずらす（角は 2 本の線の交わる所）"""
    n = len(pts)
    out = []
    for i in range(n):
        p0, p1, p2 = pts[i - 1], pts[i], pts[(i + 1) % n]
        d0 = norm(p1[0] - p0[0], p1[1] - p0[1])
        d1 = norm(p2[0] - p1[0], p2[1] - p1[1])
        l0, l1 = left_of(*d0), left_of(*d1)
        mx, mz = norm(l0[0] + l1[0], l0[1] + l1[1])
        c = max(0.3, mx * l0[0] + mz * l0[1])
        out.append((round(p1[0] + mx / c * off, 3), round(p1[1] + mz / c * off, 3)))
    return out


def closed_len(pts):
    return length(list(pts) + [pts[0]])


# ---- 出入りの坂（角の手前の直線を、そのまま先へのばす）----------------------------------------------------------------
# a = 橋げたの上の始まり（角の丸めの始まり）・dir = 進む向き・flat = 高さそのままの長さ・fall = おりる長さ・off = まん中の線からの横ずれ
RAMPS = [
    # 百道ランプ（a 169, 31.6 → 西へおりてドームの前の道へ）は、TOWN-RELAYOUT（オーナー 2026-12-10「都市高速や既存の街並みの配置も見直して」）で
    # 百道の地区を地図どおりの海ぞい（扉の右うしろ）へ動かしたので、やめた（坂の先が海になる）。百道へは陸の道でわたる
    # 空港ランプ: 環状線の板の外へ出てからおり（z 117〜）、飛行機の着陸の通り道〔z 151〜〕の手前（z 149）で地面に着く
    # TOWN-RELAYOUT: 空港ランプ（x −226.5 を南へ）は、環状線の東の辺を海の上 x −247 にしたので、やめた。
    # 大濠南ランプ: 西の辺（x 288 を北へ）の内がわにそって橋げたの横からおり、大濠の南の街（陸 x 〜285・z 〜205）の東のはしに着く
    {"id": "ohori_s", "label": "大濠南ランプ", "a": (288.0, 237.0), "dir": (0.0, -1.0), "flat": 8.0, "fall": 38.0, "off": -5.3},
    # 大濠ランプは、Studio 確認で坂の下が道でない空き地におり、家 h108 にかかったので、やめた（2026-12-04）
]
# そのまま先へのびる高架（坂なし・先のはしに止めのかべ）。香椎線ふう: 海の上を東へ。
# TOWN-RELAYOUT: 環状線の北東の角（x −247）から、海の上を東へ x −262 まで（宗像・福津の地区は地図どおりの場所へ動かしたので、その前の海）
SPURS = [
    {"id": "kashii", "label": "香椎線ふう", "pts": [(-237.0, -5.0), (-262.0, -5.0)]},
]

# ---- ぶつかってはいけない物 ---------------------------------------------------------------------------------------------
# 柱を立ててよい区画（広場のはし・港・浜・大濠の公園・川・海ぞいの宗像の海）。中の物は下の EXTRA で見る
PILLAR_OK_LOTS = {"plaza", "harbor", "beach", "ohori", "river", "munakata"}
# 橋げたが上を通ってよい区画（区画の物は低い）。高さは Studio で確かめる（README）
DECK_OK_LOTS = PILLAR_OK_LOTS | {"hakozaki", "sumiyoshi", "nakasu", "jr", "mallWalk", "mallSide"}  # mallWalk・mallSide = モールへの歩道（MALL-MOVE-SE-001・橋げたの下をくぐる・柱は立てない）


def ohori_extra():
    """大濠の池のまわりの家・ボートの家・木（Town13Ohori.luau の表。FBX の座標 + REALMAP.ohori x −97）"""
    import re
    text = (ROOT / "src/server/Town13Ohori.luau").read_text(encoding="utf-8")
    out = []
    for m in re.finditer(r'\{ "(oh\d+)", (-?[\d.]+), (-?[\d.]+), (-?[\d.]+), (-?[\d.]+), (-?[\d.]+),', text):
        x, z, w, d, h = (float(m.group(i)) for i in range(2, 7))
        x -= 97.0
        out.append(["ohori:" + m.group(1), x - w / 2, x + w / 2, z - d / 2, z + d / 2, 0.0, h + 1.2])
    b = re.search(r"BOATHOUSE = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+), h = (-?[\d.]+)", text)
    x0, x1, z0, z1, h = (float(v) for v in b.groups())
    out.append(["ohori:boathouse", x0 - 97.5, x1 - 96.5, z0 - 0.5, z1 + 0.5, 0.0, h + 2.0])
    # 池のまわりの木（K.tree・まわり 1.2）
    for x, z in [(100, 68), (116, 67), (148, 67), (164, 68), (172, 84), (172, 116), (160, 133), (142, 134), (120, 134), (102, 133)]:
        out.append(["ohori:tree", x - 1.2, x + 1.2, z - 1.2, z + 1.2, 0.0, 5.0])
    return out


def props_extra():
    """道のはしのくり返し部品（Town13Props.json・まわり 0.7）"""
    data = json.loads((ROOT / "src/shared/Town13Props.json").read_text(encoding="utf-8"))
    out = []
    for key, rows in data.items():
        if not isinstance(rows, list):
            continue
        for r in rows:
            kind, x, z = r[0], float(r[1]), float(r[2])
            rad = 1.3 if kind in ("guardrail", "busstop") else 0.7
            top = 4.5 if kind.startswith("tree") else 2.5
            out.append(["prop:" + kind, x - rad, x + rad, z - rad, z + rad, 0.0, top])
    return out


def obstacles():
    out = []
    for o in tr.OBS:
        if o[0].startswith("lot:") and o[0][4:] in DECK_OK_LOTS:
            continue
        out.append(o)
    # TOWN-022 の自分の区画（電車・空港）も、ここではよその物
    for name in ("airport",):
        r = tr.LOTS[name]["rect"]
        out.append(["lot:" + name, r[0], r[1], r[2], r[3], 0.0, tr.TALL])
    return out + tr.HOUSES + ohori_extra() + props_extra()


OBS = [fin(o) for o in obstacles()]
# 柱だけが気にする区画（橋げたは上を通ってよいが、柱は立てない）
PILLAR_NG = [fin(["lot:" + n, *tr.LOTS[n]["rect"], 0.0, tr.TALL]) for n in sorted(DECK_OK_LOTS - PILLAR_OK_LOTS)]


def rail_boxes():
    """ほかの高架（電車）の橋げた・ホーム・柱（上から見た四角と高さ）"""
    out, pillars = [], []
    for r in tr.RAILS:
        c = fillet(r["center"], r["r"])
        L = length(c)
        s = 0.0
        while s <= L:
            (x, z), d = at_dist(c, s)
            h = r["deckW"] / 2 + 0.3
            ex, ez = abs(d[1]) * h + abs(d[0]) * 0.8, abs(d[0]) * h + abs(d[1]) * 0.8  # 横は橋げたの半分・前後は 0.8（はしの extend をふくむ）
            out.append(("rail:" + r["id"], x - ex, x + ex, z - ez, z + ez, r["deckTop"] - 1.6, max(r["deckTop"] + 3.8, r["deckTop"] + 0.4 + HEADROOM)))  # 架線の柱の上と、線路の上を歩く人の頭（砂利とレールの上 +0.4・背 HEADROOM）の高い方まで
            s += 1.0
    data = json.loads((ROOT / "src/shared/Town13TrafficLayout.json").read_text(encoding="utf-8"))
    for r in data["rails"]:
        for px, pz in r["pillars"]:
            pillars.append(("railpillar:" + r["id"], px - 0.9, px + 0.9, pz - 0.9, pz + 0.9, r["pillarFrom"], r["deckTop"]))
        for st in r.get("stations") or []:
            c = [tuple(p) for p in r["center"]]
            s = st["s0"]
            while s <= st["s1"]:
                (x, z), d = at_dist(c, s)
                h = r["deckW"] / 2 + 1.6
                ex, ez = abs(d[1]) * h + abs(d[0]) * 0.8, abs(d[0]) * h + abs(d[1]) * 0.8
                out.append(("station:" + r["id"], x - ex, x + ex, z - ez, z + ez, r["deckTop"] - 0.8, r["deckTop"] + 8.0))
                s += 1.0
            if st.get("link"):
                lk = st["link"]
                out.append(("link:" + r["id"], lk["x0"], lk["x1"], lk["z0"], lk["z1"], lk["top"] - 0.8, lk["top"]))
    return out, pillars


RAIL_BOXES, RAIL_PILLARS = rail_boxes()
RAIL_BOXES = [tuple(fin(list(b))) for b in RAIL_BOXES]
RAIL_PILLARS = [tuple(fin(list(b))) for b in RAIL_PILLARS]
CARRIAGE = [tuple(fin(list(c))) for c in tr.CARRIAGE]


def car_paths():
    """今の道の車の道すじ（地面）。柱が車にかからないかを見る"""
    data = json.loads((ROOT / "src/shared/Town13TrafficLayout.json").read_text(encoding="utf-8"))
    out = []
    for r in data["roads"]:
        if r.get("y"):
            continue
        r = dict(r)
        r["loop"] = [[p[0] + d_off(p[0], p[1])[0], p[1] + d_off(p[0], p[1])[1]] for p in r["loop"]]
        out.append(r)
    return out


CAR_PATHS = car_paths()


def near_car_path(x, z, rad):
    for r in CAR_PATHS:
        half = max(tr.CAR[v][1] for v in r["vehicles"]) / 2
        loop = r["loop"]
        n = len(loop)
        for i in range(n):
            a, b = loop[i], loop[(i + 1) % n]
            if seg_dist(x, z, a, b) < half + rad + 0.3:
                return r["id"]
    return None


def seg_dist(x, z, a, b):
    ax, az = a
    bx, bz = b
    dx, dz = bx - ax, bz - az
    L2 = dx * dx + dz * dz
    t = 0.0 if L2 < 1e-9 else max(0.0, min(1.0, ((x - ax) * dx + (z - az) * dz) / L2))
    return math.hypot(x - (ax + dx * t), z - (az + dz * t))


def in_rect(x, z, r, m=0.0):
    return r[0] - m < x < r[1] + m and r[2] - m < z < r[3] + m


def over_water(x, z):
    """海（動かしたあとの陸の外）か那珂川の水の上（橋の上はのぞく）"""
    if not on_fin_land(x, z):
        return True
    rv = tr.WATER["river"]
    return in_rect(x, z, rv) and not tr.on_bridge(z)


def pillar_problems(x, z):
    rad = PILLAR_D / 2 + 0.25
    out = []
    # 車の走る所（大通りのまん中の分かれ目は、車の道すじから十分はなれていればよい）
    who = near_car_path(x, z, PILLAR_D / 2)
    if who:
        out.append("車の道すじ %s にかかる" % who)
    for c in CARRIAGE:
        if c[0] == "avenue":
            continue  # 大通りは、車の道すじ（上）とわたる所（下）で見る
        if c[1] - rad < x < c[2] + rad and c[3] - rad < z < c[4] + rad:
            out.append("道 %s の上に立っている" % c[0])
    # 大通りの横断歩道と横の道の口
    if in_rect(x, z, tr.ROAD_RECTS["avenue"]) and any(abs(x - cx) < 3.2 for cx in tr.TOWN["crossings"]):
        out.append("大通りの横の道の口・横断歩道に立っている")
    if in_rect(x, z, tr.ROAD_RECTS["avenue"]) and abs(z - tr.CENTER_Z) > 0.4:
        out.append("大通りのまん中の線から外れている")
    if in_rect(x, z, tr.WATER["river"], rad) and any(abs(z - bz) < bw / 2 + rad for bz, bw in tr.BRIDGES):
        out.append("那珂川の橋の上に立っている")
    for name, r in FIN_WATER.items():
        if name != "river" and in_rect(x, z, r, rad):
            out.append("池 %s の中に立っている" % name)
    if PLANE_X[0] < x < PLANE_X[1] and abs(z - PLANE_Z) < PLANE_HALF + rad:
        out.append("空港の飛行機の通り道に立っている")
    if in_homan_f(x, z, 1.0):
        out.append("宝満山とぶつかる")
    for dx, dz in GYM_DOORS:
        if abs(x - dx) < DOOR_PILLAR_HALF and dz < z < dz + 60.0:
            out.append("ジムの扉の正面に立っている")
    for tx, tz, tr_ in PLAZA_TREES:
        if math.hypot(x - tx, z - tz) < tr_ + rad:
            out.append("広場の木とぶつかる")
    if not in_rect(x, z, WORLD, -rad):
        out.append("見えない壁の外にある")
    for o in OBS + PILLAR_NG + RAIL_PILLARS:
        if o[1] - rad < x < o[2] + rad and o[3] - rad < z < o[4] + rad:
            out.append("%s とぶつかる" % o[0])
    for b in RAIL_BOXES:
        if b[5] < DECK_TOP and b[1] - rad < x < b[2] + rad and b[3] - rad < z < b[4] + rad:
            out.append("%s とぶつかる" % b[0])
    return out


def place_pillars(line, closed, start_s=0.0, end_trim=0.0):
    """折れ線にそって PILLAR_STEP ごとに柱を立てる。立てられなければ前後と左右にずらす"""
    L = closed_len(line) if closed else length(line)
    out = []
    s = start_s
    sides = [0.0, 0.8, -0.8, 1.6, -1.6, 2.3, -2.3]
    while s < L - end_trim:
        found = None
        for ds in [0.0] + [k * 0.5 * sg for k in range(1, 15) for sg in (1, -1)]:
            for side in sides:
                (x, z), d = at_dist(line, s + ds, closed=closed)
                lx, lz = left_of(*d)
                px, pz = x + lx * side, z + lz * side
                if not pillar_problems(px, pz):
                    found = (round(px, 2), round(pz, 2), round(d[0], 4), round(d[1], 4), side, s + ds)
                    break
            if found:
                break
        if found:
            out.append(found)
            s = found[5] + PILLAR_STEP
        else:
            s += 1.0
    return out


def ramp_line(rp):
    ax, az = rp["a"]
    dx, dz = rp["dir"]
    lx, lz = left_of(dx, dz)
    ax, az = ax + lx * rp["off"], az + lz * rp["off"]
    tot = rp["flat"] + rp["fall"]
    return (ax, az), (ax + dx * rp["flat"], az + dz * rp["flat"]), (ax + dx * tot, az + dz * tot)


def ramp_height(rp, s):
    if s <= rp["flat"]:
        return DECK_TOP
    return max(0.0, DECK_TOP * (1.0 - (s - rp["flat"]) / rp["fall"]))


def ring_dist(ring, x, z):
    return min(seg_dist(x, z, ring[i], ring[(i + 1) % len(ring)]) for i in range(len(ring)))


def edges(ring, H, ramps, spurs):
    """手すり（[[x, z, 高さ], [x, z, 高さ]] の列）と、道の白い線（閉じた 2 本）。
    坂とのびる高架の分かれ目では、環状線の外がわの手すりを切り（入れるように）、坂の手すりは環状線の板の上には置かない"""
    off = DECK_W / 2 - 0.15
    forks = []  # 分かれ目の四角（a から、まだ高さが道と同じ所まで）
    for r in ramps:
        forks.append((tuple(r["a"]), tuple(r["b"]), r["w"] / 2 + 0.3))
    for sp in spurs:
        forks.append((tuple(sp["pts"][0]), tuple(sp["pts"][1]), DECK_W / 2 + 0.3))

    def in_fork(x, z):
        for a, b, hw in forks:
            d = norm(b[0] - a[0], b[1] - a[1])
            rx, rz = x - a[0], z - a[1]
            along = rx * d[0] + rz * d[1]
            side = abs(rx * -d[1] + rz * d[0])
            if -0.5 < along < math.dist(a, b) + 0.5 and side < hw:
                return True
        return False

    out = []
    for sgn in (1, -1):
        e = closed_offset(ring, sgn * off)
        n = len(e)
        for i in range(n):
            a, b = e[i], e[(i + 1) % n]
            # 切るかどうかは 0.5 ごとに見て、かからない所だけを残す
            L = math.dist(a, b)
            steps = max(1, int(L / 0.5))
            run = None
            for k in range(steps + 1):
                u = k / steps
                x, z = a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u
                ok = not in_fork(x, z)
                h = H[i] + (H[(i + 1) % n] - H[i]) * u
                if ok and run is None:
                    run = (x, z, h)
                if (not ok or k == steps) and run is not None:
                    if math.dist(run[:2], (x, z)) > 0.2:
                        out.append([[round(run[0], 3), round(run[1], 3), round(run[2], 3)], [round(x, 3), round(z, 3), round(h, 3)]])
                    run = None
    # 坂とのびる高架の手すり（環状線の板の外だけ）
    pieces = []
    # 環状線の横にそっておりる坂（off ≠ 0）は、環状線の側の手すりを置かない（分かれ目で橋げたとつながる・おりる所は環状線の手すりがある）
    for r in ramps:
        near = DECK_W / 2 + (0.6 if r.get("side") else 0.05)
        pieces.append((tuple(r["a"]), tuple(r["b"]), DECK_TOP, DECK_TOP, r["w"] / 2 - 0.15, near))
        pieces.append((tuple(r["b"]), tuple(r["c"]), DECK_TOP, 0.0, r["w"] / 2 - 0.15, near))
    for sp in spurs:
        pieces.append((tuple(sp["pts"][0]), tuple(sp["pts"][1]), DECK_TOP, DECK_TOP, DECK_W / 2 - 0.15, DECK_W / 2 + 0.05))
    for a, b, ha, hb, o, near in pieces:
        d = norm(b[0] - a[0], b[1] - a[1])
        lx, lz = left_of(*d)
        L = math.dist(a, b)
        for sgn in (1, -1):
            run = None
            steps = max(1, int(L / 0.5))
            for k in range(steps + 1):
                u = k / steps
                x, z = a[0] + (b[0] - a[0]) * u + lx * o * sgn, a[1] + (b[1] - a[1]) * u + lz * o * sgn
                h = ha + (hb - ha) * u
                ok = ring_dist(ring, x, z) > near
                if ok and run is None:
                    run = (x, z, h)
                if (not ok or k == steps) and run is not None:
                    if math.dist(run[:2], (x, z)) > 0.2:
                        out.append([[round(run[0], 3), round(run[1], 3), round(run[2], 3)], [round(x, 3), round(z, 3), round(h, 3)]])
                    run = None
    lines = [[[p[0], p[1], h] for p, h in zip(closed_offset(ring, sgn * (DECK_W / 2 - 0.6)), H)] for sgn in (1, -1)]
    return out, lines


def build():
    ring0 = ring_center()
    hs = sorted(humps(ring0) + door_humps(ring0) + plane_humps(ring0))
    ring, ring_s = with_breaks(ring0, hs)
    L = closed_len(ring)
    H = [round(height_at(s, hs, L), 3) for s in ring_s]
    pillars = []
    for p in place_pillars(ring, True):
        (cx, cz), _ = at_dist(ring, p[5], closed=True)
        pillars.append({"x": p[0], "z": p[1], "dx": p[2], "dz": p[3], "cx": round(cx, 2), "cz": round(cz, 2),
                        "top": round(height_at(p[5], hs, L), 3), "base": SEA_FLOOR if over_water(p[0], p[1]) else 0.0})
    lanes = [
        {"id": "hwy_out", "pts": closed_offset(ring, LANE), "ys": [round(h + 0.1, 3) for h in H]},
        {"id": "hwy_in", "pts": closed_offset(list(reversed(ring)), LANE), "ys": [round(h + 0.1, 3) for h in reversed(H)]},
    ]
    ramps = []
    for rp in RAMPS:
        a, b, c = ramp_line(rp)
        line = [a, c]
        rpil = []
        # 坂の柱: 高さ 2.2 より上の所に、だいたい 10 ごと（橋げたの下にかかる所はのぞく）
        s = rp["flat"] + 2.0
        while s < rp["flat"] + rp["fall"] and ramp_height(rp, s) > 2.2:
            for ds in [0.0] + [k * 0.5 * sg for k in range(1, 8) for sg in (1, -1)]:
                (x, z), d = at_dist(line, s + ds)
                if not pillar_problems(x, z) and min(seg_dist(x, z, ring[i], ring[(i + 1) % len(ring)]) for i in range(len(ring))) > DECK_W / 2 + 0.8:
                    rpil.append({"x": round(x, 2), "z": round(z, 2), "dx": round(d[0], 4), "dz": round(d[1], 4), "top": round(ramp_height(rp, s + ds), 3)})
                    s = s + ds
                    break
            s += 10.0
        ramps.append({"id": rp["id"], "a": [round(a[0], 3), round(a[1], 3)], "b": [round(b[0], 3), round(b[1], 3)], "c": [round(c[0], 3), round(c[1], 3)],
                      "w": RAMP_W, "flat": rp["flat"], "fall": rp["fall"], "pillars": rpil, **({"side": True} if rp["off"] else {})})
    spurs = []
    for sp in SPURS:
        pts = [tuple(p) for p in sp["pts"]]
        spil = []
        for p in place_pillars(pts, False, start_s=6.0, end_trim=1.0):
            (cx, cz), _ = at_dist(pts, p[5])
            spil.append({"x": p[0], "z": p[1], "dx": p[2], "dz": p[3], "cx": round(cx, 2), "cz": round(cz, 2), "top": DECK_TOP,
                         "base": SEA_FLOOR if over_water(p[0], p[1]) else 0.0})
        spurs.append({"id": sp["id"], "pts": [list(p) for p in pts], "pillars": spil})
    parapets, lines = edges(ring, H, ramps, spurs)
    lamps = []
    s = LAMP_STEP / 2
    while s < L:
        (x, z), d = at_dist(ring, s, closed=True)
        lamps.append([round(x, 2), round(z, 2), round(d[0], 4), round(d[1], 4), round(height_at(s, hs, L), 3)])
        s += LAMP_STEP
    return {
        "_comment": "TOWN-040: 1/13 の新しい街の都市高速（環状線ふう）の高架の形。scripts/gen-town13-highway.py が書く（手で直さない）。"
                    "ring = 1 周のまん中の線 [x, z, 道の面の高さ]（閉じている。大牟田線ふうの高架をまたぐ所 humps で高くなる）・pillars = 柱（dx, dz = 道の向き・cx, cz = 道のまん中・top = 道の面・base = 柱の下のはしの高さ）・ramps = 出入りの坂"
                    "（a → b は高さそのまま・b → c でおりる）・spurs = そのまま先へのびる高架（先のはしに止めのかべ）・lamps = 道の灯り（まん中の分かれ目）・"
                    "lanes = 車の道すじ（gen-town13-traffic.py が roads に足す）。街の座標（x = 西が＋・z = 南が＋）",
        "deckTop": DECK_TOP, "deckW": DECK_W, "slab": SLAB, "girder": GIRDER, "parapetH": PARAPET_H, "lane": LANE,
        "ring": [[p[0], p[1], h] for p, h in zip(ring, H)], "length": round(L, 2), "humps": hs, "humpTop": HUMP_TOP,
        "pillars": pillars, "ramps": ramps, "spurs": spurs, "lamps": lamps, "parapets": parapets, "lines": lines,
        "lanes": [{"id": ln["id"], "pts": [list(p) for p in ln["pts"]], "ys": ln["ys"], "length": round(closed_len(ln["pts"]), 3)} for ln in lanes],
    }


# ---- 確かめる -----------------------------------------------------------------------------------------------------


def deck_hits(x, z, half, y0, y1, extra=()):
    hits = set()
    for o in OBS + list(extra):
        if o[6] > y0 and o[5] < y1 and o[1] - half < x < o[2] + half and o[3] - half < z < o[4] + half:
            hits.add(o[0])
    return hits


def check(data):
    errors = []
    ring = [(p[0], p[1]) for p in data["ring"]]
    L = closed_len(ring)
    hs = data["humps"]
    half = DECK_W / 2
    # 2) 橋げた（箱げたの下 〜 手すりの上）。電車の高架と駅は、高架の上を歩く人の頭（HEADROOM）まで見る。区画の中の物（高さ不明）は Studio で見る
    hits = set()
    rail_hits = set()
    s = 0.0
    while s < L:
        (x, z), _ = at_dist(ring, s, closed=True)
        h = height_at(s, hs, L)
        hits |= deck_hits(x, z, half, h - SLAB - GIRDER, h + PARAPET_H)
        for b in RAIL_BOXES:
            if b[6] > h - SLAB - GIRDER and b[5] < h + HEADROOM and b[1] - half < x < b[2] + half and b[3] - half < z < b[4] + half:
                rail_hits.add("%s (%.0f, %.0f)" % (b[0], x, z))
        if in_homan_f(x, z, half):
            hits.add("homan")
        s += 0.5
    if hits:
        errors.append("環状線の橋げたがぶつかる: %s" % sorted(hits))
    if rail_hits:
        errors.append("環状線の橋げたが電車の高架・駅とぶつかる: %s" % sorted(rail_hits))
    # 3) 柱
    pil = data["pillars"]
    for p in pil:
        pr = pillar_problems(p["x"], p["z"])
        if pr:
            errors.append("柱 (%.1f, %.1f) %s" % (p["x"], p["z"], pr))
    # 柱の間（1 周の上の距離）
    ss = []
    for p in pil:
        best, bs = 1e9, 0.0
        s = 0.0
        while s < L:
            (x, z), _ = at_dist(ring, s, closed=True)
            dd = math.hypot(x - p["x"], z - p["z"])
            if dd < best:
                best, bs = dd, s
            s += 0.5
        ss.append(bs)
    ss.sort()
    gaps = [(ss[(i + 1) % len(ss)] - ss[i]) % L for i in range(len(ss))]
    # 飛行機の通り道をまたぐ所（柱を立てない）は PILLAR_MAX_GAP_PLANE まで
    for i in range(len(ss)):
        (x, z), _ = at_dist(ring, (ss[i] + gaps[i] / 2) % L, closed=True)
        if PLANE_X[0] < x < PLANE_X[1] and abs(z - PLANE_Z) < PLANE_HALF + 4 and gaps[i] <= PILLAR_MAX_GAP_PLANE:
            gaps[i] = 0.0
    if max(gaps) > PILLAR_MAX_GAP:
        k = gaps.index(max(gaps))
        (x, z), _ = at_dist(ring, ss[k], closed=True)
        errors.append("柱の間が広すぎる %.1f studs（(%.1f, %.1f) の先）" % (max(gaps), x, z))
    # 4) 坂
    for rp_data, rp in zip(data["ramps"], RAMPS):
        line = [tuple(rp_data["a"]), tuple(rp_data["c"])]
        tot = rp["flat"] + rp["fall"]
        rh = set()
        s = 0.0
        while s <= tot:
            (x, z), d = at_dist(line, s)
            h = ramp_height(rp, s)
            lx, lz = left_of(*d)
            for k in (-RAMP_W / 2, 0.0, RAMP_W / 2):
                px, pz = x + lx * k, z + lz * k
                low = h - SLAB
                if near_car_path(px, pz, 0.0) and low < CLEAR_CAR and h > 0.05:
                    rh.add("車の上で低い (%.1f, %.1f) 下 %.2f" % (px, pz, low))
                if not on_fin_land(px, pz) and h < 2.0:
                    rh.add("陸の外でおりる")
                for name, r in FIN_WATER.items():
                    if in_rect(px, pz, r) and h < 3.0:
                        rh.add("水の上でおりる")
            # 坂のおりる所は、箱げたなし（板の下 = h − SLAB）
            y0 = h - SLAB - (GIRDER if s <= rp["flat"] else 0.0)
            rh |= {"%s" % n for n in deck_hits(x, z, RAMP_W / 2, max(0.0, y0), h + PARAPET_H)}
            for b in RAIL_BOXES:
                if b[6] > h - 1.4 and b[5] < h + PARAPET_H + 0.3 and b[1] - RAMP_W / 2 < x < b[2] + RAMP_W / 2 and b[3] - RAMP_W / 2 < z < b[4] + RAMP_W / 2:
                    rh.add(b[0])
            s += 0.5
        for p in rp_data["pillars"]:
            pr = pillar_problems(p["x"], p["z"])
            if pr:
                rh.add("坂の柱 (%.1f, %.1f) %s" % (p["x"], p["z"], pr))
        if rh:
            errors.append("坂 %s: %s" % (rp["id"], sorted(rh)))
    for sp in data["spurs"]:
        line = [tuple(p) for p in sp["pts"]]
        sh = set()
        s = 0.0
        while s <= length(line):
            (x, z), _ = at_dist(line, s)
            sh |= deck_hits(x, z, half, UNDER, DECK_TOP + PARAPET_H)
            s += 0.5
        for p in sp["pillars"]:
            pr = pillar_problems(p["x"], p["z"])
            if pr:
                sh.add("柱 (%.1f, %.1f) %s" % (p["x"], p["z"], pr))
        if sh:
            errors.append("のびる高架 %s: %s" % (sp["id"], sorted(sh)))
    # 5) 車の道すじが手すりの内がわ（まん中から 0.15〜deckW/2 − 0.3 − 車のはば/2）
    for ln in data["lanes"]:
        pts = [tuple(p) for p in ln["pts"]]
        Ln = closed_len(pts)
        worst = 0.0
        s = 0.0
        while s < Ln:
            (x, z), _ = at_dist(pts, s, closed=True)
            dmin = min(seg_dist(x, z, ring[i], ring[(i + 1) % len(ring)]) for i in range(len(ring)))
            worst = max(worst, dmin)
            s += 1.0
        if worst > half - 0.3 - tr.CAR["bus"][1] / 2 + 0.05:
            errors.append("車の道すじ %s が手すりにかかる（まん中から %.2f）" % (ln["id"], worst))
    return errors


STUDIO_TEMPLATE = r"""-- TOWN-040: Studio の Play 中（サーバー）にだけ流す確かめの台本。編集モードでは流さない（place を変えないため）。
-- Rojo やフォルダの中身を変えずに、都市高速の高架（PR #262 の Town13Highway.luau と Town13HighwayLayout.json の写し）を
-- Play 中の街に置いて、ほかの部品と重ならないか（上から見た四角と高さ）を数える。Play を止めると消える。
-- 作り方: scripts/gen-town13-highway.py が、JSON と src/server/Town13Highway.luau から書く（手で直さない・--check で古いと止まる）。
local RunService = game:GetService("RunService")
assert(RunService:IsRunning() and RunService:IsServer(), "Play 中のサーバーで流す")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local town = workspace:FindFirstChild("FukuokaTown", true)
assert(town, "FukuokaTown が無い（街に入ってから流す）")
local old = town:FindFirstChild("Town13Highway")
if old then old:Destroy() end
if not Shared:FindFirstChild("Town13HighwayLayout") then
	local m = Instance.new("ModuleScript")
	m.Name = "Town13HighwayLayout"
	m.Source = 'return game:GetService("HttpService"):JSONDecode([==[' .. [===[@@LAYOUT@@]===] .. ']==])'
	m.Parent = Shared
end
local hm = Instance.new("ModuleScript")
hm.Name = "Town13Highway_Test"
hm.Source = [===[@@MODULE@@]===]
hm.Parent = ServerScriptService:WaitForChild("Server")
local TownKit = require(ServerScriptService.Server.TownKit)
local K = TownKit.new(town:GetAttribute("OriginX"), town:GetAttribute("OriginZ"))
local folder = K.folder(town, "Town13Highway")
local t0 = os.clock()
local n = require(hm).build(K, folder)
local buildMs = (os.clock() - t0) * 1000

-- 重なりを数える（上から見た四角と高さ・向きのある部品は外わくの四角）。地面と道の板（上 0.3 より低い）・見えない壁・水はのぞく
local function box(p)
	local cf, s = p.CFrame, p.Size / 2
	local ax = math.abs(cf.RightVector.X) * s.X + math.abs(cf.UpVector.X) * s.Y + math.abs(cf.LookVector.X) * s.Z
	local ay = math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z
	local az = math.abs(cf.RightVector.Z) * s.X + math.abs(cf.UpVector.Z) * s.Y + math.abs(cf.LookVector.Z) * s.Z
	local c = cf.Position
	return c.X - ax, c.X + ax, c.Y - ay, c.Y + ay, c.Z - az, c.Z + az
end
local CELL = 16
local grid = {}
local others = 0
for _, d in ipairs(town:GetDescendants()) do
	if d:IsA("BasePart") and not d:IsDescendantOf(folder) and d.Transparency < 0.95 or (d:IsA("BasePart") and d.CanCollide and not d:IsDescendantOf(folder)) then
		local x0, x1, y0, y1, z0, z1 = box(d)
		local nm = d.Name:lower()
		if y1 > 0.3 and (x1 - x0) < 120 and (z1 - z0) < 120 and not nm:find("barrier") and not nm:find("water") and not nm:find("sea") then
			others += 1
			for gx = math.floor(x0 / CELL), math.floor(x1 / CELL) do
				for gz = math.floor(z0 / CELL), math.floor(z1 / CELL) do
					local k = gx .. "," .. gz
					grid[k] = grid[k] or {}
					table.insert(grid[k], d)
				end
			end
		end
	end
end
local hits, seen = {}, {}
local ox, oz = town:GetAttribute("OriginX"), town:GetAttribute("OriginZ")
for _, p in ipairs(folder:GetDescendants()) do
	if p:IsA("BasePart") then
		local x0, x1, y0, y1, z0, z1 = box(p)
		local m = 0.05
		for gx = math.floor(x0 / CELL), math.floor(x1 / CELL) do
			for gz = math.floor(z0 / CELL), math.floor(z1 / CELL) do
				for _, q in ipairs(grid[gx .. "," .. gz] or {}) do
					local a0, a1, b0, b1, c0, c1 = box(q)
					if a1 > x0 + m and a0 < x1 - m and b1 > y0 + m and b0 < y1 - m and c1 > z0 + m and c0 < z1 - m then
						local key = p.Name .. "|" .. q:GetFullName()
						if not seen[key] then
							seen[key] = true
							local c = p.Position
							table.insert(hits, string.format("%s @街(%.1f, %.1f, %.1f) × %s 上%.1f", p.Name, c.X - ox, c.Y, oz - c.Z, (q:GetFullName():gsub("^Workspace%.", "")), b1))
						end
					end
				end
			end
		end
	end
end
print(string.format("[TOWN-040] 部品 %d・作る時間 %.0f ms・くらべた街の部品 %d・重なり %d", n, buildMs, others, #hits))
for i = 1, math.min(#hits, 120) do
	print("  " .. hits[i])
end
return #hits
"""


def studio_check_text(layout_text):
    mod = (ROOT / "src/server/Town13Highway.luau").read_text(encoding="utf-8")
    assert "]===]" not in mod and "]===]" not in layout_text
    return STUDIO_TEMPLATE.replace("@@LAYOUT@@", layout_text).replace("@@MODULE@@", mod)


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    data = build()
    text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    print("  環状線 1 周 %.1f studs・柱 %d 本・灯り %d・坂 %s・のびる高架 %s" % (
        data["length"], len(data["pillars"]), len(data["lamps"]),
        [(r["id"], len(r["pillars"])) for r in data["ramps"]], [(s["id"], len(s["pillars"])) for s in data["spurs"]]))
    for ln in data["lanes"]:
        print("  車の道すじ %-8s 1 周 %.1f studs" % (ln["id"], ln["length"]))
    errors = check(data)
    studio = studio_check_text(text)
    if "--check" in sys.argv:
        if not OUT.exists() or OUT.read_text(encoding="utf-8").strip() != text:
            errors.append("%s が台本と合っていない。python scripts/gen-town13-highway.py で書き出し直す" % OUT.relative_to(ROOT))
        if not STUDIO_CHECK.exists() or STUDIO_CHECK.read_text(encoding="utf-8") != studio:
            errors.append("%s が古い。python scripts/gen-town13-highway.py で書き出し直す" % STUDIO_CHECK.relative_to(ROOT))
    else:
        OUT.write_text(text + "\n", encoding="utf-8")
        STUDIO_CHECK.write_text(studio, encoding="utf-8")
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
