#!/usr/bin/env python3
"""TOWN-021: 1/13 の新しい街の「博多の町」（お祭りの神社・清道旗・商店街のアーケード・町家・中洲の屋台と柳）と、
そこを駆け巡る舁き山（かきやま）の道すじを作り、確かめる。計画は docs/proposals/TOWN_REPLACE_2026-12-01.md（4 章・5 章）。

書き出すもの: src/shared/Town13YamakasaLayout.json
  - course / length / dt / period / s / count / span / lead / flag / water: 今の TownYamakasaLayout.json と同じ形（クライアントの TownYamakasa が読む）
  - hakata: 博多の町の部品の一覧（サーバーの Town13Hakata.luau が読んで作る）。種類ごとの形は Town13Hakata.luau と同じ数で、下の obstacles() が当たりを計算する
  - breakables: こわせる町家の id・名前・四角・高さ（TOWN-023 がまとめる。見た目は Brk_<id>）
座標は街の座標（TownKit と同じ）: x = ジムの扉を出て右（西）が＋・z = 扉から前（南）が＋・y = 高さ。単位は studs。

区画（Town13Layout.LOTS）: hakataOld = x -190〜-92・z 4〜48、nakasu = x -90〜-83.5・z 4〜108（TOWN-038 で 40 だけ左へ動かした）。この外に部品を置かない。
並び（上から見て。左 = 東 = -x）:
  - 中洲（川ぞい）: 屋台の列と柳と手すり。z 26 の橋（Town13Layout.BRIDGES）の着く所はあけ、そこから東へ商店街が続く（本物の川端の商店街と同じ考え）
  - 商店街のアーケード: z 23〜29・x -124〜-96。北と南に店。その東のはしに、お祭りの神社の大きな鳥居
  - お祭りの神社: x -168〜-130・z 9〜44（玉垣でかこむ）。清道旗・拝殿と本殿・飾り山（一年中）・舁き山の置物・大きな木
  - 町家（こわせる）: 神社の東 x -190〜-168
  - 行事の広場: 商店街の北（A）と南（B）。神社の中（P）。中洲の屋台の切れ目（N）。場所は src/shared/Town13Events.luau
コース（1 周）: 中洲の側の通りを南へ → 商店街の中を東へ → 鳥居をくぐって神社に入り、清道旗のまわりを回る（櫛田入りふう）→
  北の門から出て → 北の通りを西へ → もどる。車の道には入らない（区画の中だけ。道は TOWN-019・022 が区画の外に作る）。

確かめること（--check。CI でも走らせる）:
  - JSON が、この台本から作ったものと同じか（手で直していないか）
  - 部品・行事の飾り・コース（行列のはば）が、自分の区画の中にあるか。ほかの区画・Town13Town.json の建物と重ならないか
  - 行列（鼻取り〜後押し・はば 2.9）が、コースのどこでも部品・行事の飾り（その日に出る物を全部）とぶつからないか。
    山（高さ 4.4）がアーケードの屋根・鳥居の横木より低いか。先走りの子ども・勢い水の場所・清道旗もぶつからないか
  - 2 つの山が、いつでも十分はなれているか。同じ日に出る行事どうしが重ならないか。橋の着く所に物を置いていないか

使い方:
  python scripts/gen-town13-yamakasa.py          # JSON を書き出す
  python scripts/gen-town13-yamakasa.py --check  # 書き出さずに確かめる（問題があれば 1 で終わる）
外部のライブラリは使わない（CI の Windows ランナーでそのまま動く）。今の街の台本（gen-town-yamakasa.py）は、古い街を消すときに消すので、読まない。
"""
import json
import math
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "src/shared/Town13YamakasaLayout.json"
LAYOUT = ROOT / "src/shared/Town13Layout.luau"
TOWN = ROOT / "src/shared/Town13Town.json"
EVENTS = ROOT / "src/shared/Town13Events.luau"
CONFIG = ROOT / "src/shared/Config.luau"

MY_LOTS = ("hakataOld", "nakasu")

# ---- 行列の形（今の街と同じ。クライアントの TownYamakasa.luau と同じ数字）------------------------------------------
RIG = {"front": -2.85, "back": 3.25, "half": 1.55, "core": 0.75, "top": 4.4, "span": 1.8}
LEAD = {"ahead": 5.6, "wave": 2.0, "half": 0.75}
V_RUN = 3.6
V_TURN = 2.4          # 清道旗のまわりはゆっくり、勢いよく回る
SLOW_NEAR_FLAG = 9.0
DT = 0.25
COUNT = 2

# ---- 博多の町の配置 -------------------------------------------------------------------------------------------------
FLAG = (-142.0, 26.0)  # 清道旗（せいどうばた）。コースはこのまわりを回る

# コースの角（x, z, 角を丸める半径）。1 周する
COURSE = [
    (-95.2, 6.6, 3.0),     # 北の通りの西のはし → 中洲の側の通りを南へ
    (-95.2, 26.0, 2.4),    # 商店街の入口（橋の着く所の東）→ 東へ
    (-134.0, 26.0, 2.0),    # 鳥居をくぐって、清道旗の西
    (-139.0, 31.2, 2.0),   # 清道旗の南
    (-145.0, 31.2, 2.0),
    (-147.2, 26.0, 2.0),   # 清道旗の東（拝殿の前）
    (-145.0, 20.8, 2.0),   # 清道旗の北
    (-140.0, 20.8, 2.0),
    (-137.0, 17.0, 2.4),    # 北の門へ
    (-137.0, 6.6, 2.4),     # 北の通り → 西へ
]

# 勢い水の水係（コースのわき）。face はコースのほうへ自動で向ける
WATER = [(-97.8, 14.0), (-104.0, 9.15), (-143.0, 34.4)]

C_STONE = [232, 226, 210]
C_FENCE = [214, 62, 52]
C_WALL = [246, 240, 228]
C_ROOF = [70, 68, 74]
SHOP_COLORS = [[236, 222, 200], [214, 228, 240], [248, 214, 200], [222, 236, 214], [250, 240, 214], [236, 222, 240]]
SHOP_WORDS = ["おかし", "ふく", "おもちゃ", "ぶんぐ", "やおや", "パン", "おちゃ", "くつ"]  # 一般の言葉だけ（店の名前は作らない）
HOUSE_WALLS = [[246, 240, 228], [234, 224, 204], [226, 214, 196], [240, 232, 216]]
HOUSE_ROOFS = [[74, 72, 78], [92, 84, 80]]

ARCADE = {"x0": -124.0, "x1": -98.4, "z0": 23.0, "z1": 29.0, "y": 6.0}
SHOP_ROWS = [(18.5, 22.6, "s"), (29.4, 33.5, "n")]  # (z0, z1, 店の正面の向き s = 南を向く)
SHOP_X = [(-124.0, -117.8), (-117.6, -111.4), (-111.2, -105.0), (-104.8, -99.6)]
YATAI_X = -86.6
YATAI_Z = [8.0, 14.5, 36.0, 42.5, 49.0, 55.5, 84.0, 90.5, 97.0, 103.5]  # 62〜78 は中洲の行事（N）のためにあける
WILLOW_Z = [11.25, 33.0, 45.75, 59.0, 81.0, 93.75, 106.0]
RAIL_X = -83.75


def hakata_items():
    """博多の町の部品の一覧（Town13Hakata.luau が読む）。名前は見た目のメッシュとこわせる建物の id と合わせる"""
    it = []
    # お祭りの神社の地面と玉垣（低いさく・ジャンプでこえられる 0.9）。北の門と西の鳥居はあける
    it.append({"k": "ground", "name": "Shrine_Ground", "x0": -168, "x1": -130, "z0": 9, "z1": 44, "c": C_STONE})
    for name, x0, x1, z0, z1 in (
        ("Tamagaki_N1", -168, -140.6, 9, 9.4), ("Tamagaki_N2", -133.4, -130, 9, 9.4),
        ("Tamagaki_S", -168, -130, 43.6, 44), ("Tamagaki_E", -168, -167.6, 9.4, 43.6),
        ("Tamagaki_W1", -130.4, -130, 9.4, 20.6), ("Tamagaki_W2", -130.4, -130, 31.4, 43.6),
    ):
        it.append({"k": "wall", "name": name, "x0": x0, "x1": x1, "z0": z0, "z1": z1, "y1": 0.9, "c": C_FENCE})
    it.append({"k": "torii", "name": "Shrine_Torii", "x": -129.0, "z": 26.0, "w": 10.0, "h": 7.0, "along": "x"})
    it.append({"k": "torii", "name": "Shrine_NorthGate", "x": -137.0, "z": 9.2, "w": 6.4, "h": 6.4, "along": "z"})
    it.append({"k": "shrine", "name": "Shrine_Haiden", "x": -153.5, "z": 26.0, "w": 5.0, "d": 8.0, "h": 3.0, "ridge": "z", "steps": 1.25})  # steps = 正面（西）の石段とさいせん箱が台から出る長さ（メッシュと同じ）
    it.append({"k": "shrine", "name": "Shrine_Honden", "x": -161.5, "z": 26.0, "w": 7.0, "d": 10.0, "h": 4.2, "ridge": "z"})
    for x, z in ((-133.0, 22.0), (-133.0, 30.0), (-156.0, 20.6), (-156.0, 31.4)):
        it.append({"k": "lantern", "x": x, "z": z})
    it.append({"k": "tree", "name": "Shrine_Ginkgo", "x": -151.0, "z": 40.0, "kind": "maple2", "s": 1.5})
    it.append({"k": "tree", "name": "Shrine_Tree", "x": -166.0, "z": 41.5, "kind": "dark", "s": 0.9})
    it.append({"k": "tree", "name": "Shrine_Tree", "x": -133.0, "z": 41.0, "kind": "dark", "s": 0.9})
    it.append({"k": "tree", "name": "Shrine_Tree", "x": -133.0, "z": 12.0, "kind": "round", "s": 0.85})
    # 商店街のアーケード（すけた屋根・柱）と、北と南の店
    it.append({"k": "arcade", "name": "Arcade", **ARCADE, "posts": [-124, -117.6, -111.2, -104.8, -98.4]})
    n = 0
    for z0, z1, face in SHOP_ROWS:
        for x0, x1 in SHOP_X:
            n += 1
            it.append({"k": "shop", "name": "Arcade_Shop%02d" % n, "x0": x0, "x1": x1, "z0": z0, "z1": z1, "h": 4.6, "face": face,
                       "c": SHOP_COLORS[n % len(SHOP_COLORS)], "text": SHOP_WORDS[(n - 1) % len(SHOP_WORDS)]})
    it.append({"k": "sign", "name": "Arcade_Gate", "x": -98.6, "z": 26.0, "w": 6.0, "h": 1.0, "y": 5.9, "yaw": 90, "text": "しょうてんがい"})
    it.append({"k": "sign", "name": "Arcade_GateE", "x": -123.8, "z": 26.0, "w": 6.0, "h": 1.0, "y": 5.9, "yaw": 90, "text": "しょうてんがい"})
    it.append({"k": "signpost", "name": "Sign_Hakata", "x": -100.0, "z": 46.6, "w": 6.0, "h": 1.4, "y": 6.0, "text": "@hakata"})
    # 町家（こわせる・2 列 × 4 けん）。見た目は町家のメッシュ（Brk_<id>）
    k = 0
    for col, (x0, x1) in enumerate(((-189.0, -181.0), (-179.5, -171.5))):
        for row, (z0, z1) in enumerate(((5.0, 13.0), (15.0, 23.0), (29.0, 37.0), (39.0, 47.0))):
            k += 1
            it.append({"k": "house", "id": "hk%02d" % k, "label": "町家", "x0": x0, "x1": x1, "z0": z0, "z1": z1,
                       "h": 3.8 if (k % 2) else 4.6, "kit": "machiya_a" if (k % 2) else "machiya_b",  # 町家のメッシュ（town13_hakata_kit.py）の 2 階の高さと同じ
                       "c": HOUSE_WALLS[k % len(HOUSE_WALLS)], "roof": HOUSE_ROOFS[k % len(HOUSE_ROOFS)]})
    # 中洲: 屋台（客は東の通りの側・川は西のうしろ）・柳・川のふちの手すり（橋の着く所はあける）
    for i, z in enumerate(YATAI_Z):
        it.append({"k": "yatai", "x": YATAI_X, "z": z, "yaw": -90, "kind": "yatai_a" if i % 2 == 0 else "yatai_b", "n": i + 1})
    for z in WILLOW_Z:
        it.append({"k": "willow", "x": -84.6, "z": z, "s": 1.1})
    for z0, z1 in ((4.5, 21.5), (30.5, 107.5)):
        it.append({"k": "rail", "x": RAIL_X, "z0": z0, "z1": z1})
    return it


def obstacles_of(item):
    """部品 1 つの当たり（と見た目の大きさ）: [name, x0, x1, z0, z1, y0, y1, solid]。Town13Hakata.luau の作り方と同じ数"""
    k = item["k"]
    out = []
    if k == "wall":
        out.append([item["name"], item["x0"], item["x1"], item["z0"], item["z1"], 0.0, item["y1"], True])
    elif k == "torii":
        x, z, w, h = item["x"], item["z"], item["w"], item["h"]
        t = max(0.5, h * 0.09)
        hx, hz = (0.0, w / 2) if item["along"] == "x" else (w / 2, 0.0)
        r = t * 1.1 / 2
        for s in (-1, 1):
            out.append([item["name"] + ":post", x + s * hx - r, x + s * hx + r, z + s * hz - r, z + s * hz + r, 0.0, h, True])
        if item["along"] == "x":
            out.append([item["name"] + ":kasagi", x - t * 0.7, x + t * 0.7, z - hz * 1.35, z + hz * 1.35, h * 0.74, h + t, False])
        else:
            out.append([item["name"] + ":kasagi", x - hx * 1.35, x + hx * 1.35, z - t * 0.7, z + t * 0.7, h * 0.74, h + t, False])
    elif k == "shrine":
        x, z, w, d, h = item["x"], item["z"], item["w"], item["d"], item["h"]
        out.append([item["name"] + ":base", x - w / 2 - 0.6, x + w / 2 + 0.6, z - d / 2 - 0.6, z + d / 2 + 0.6, 0.0, 0.6 + h, True])
        if item.get("steps"):
            fx = x + w / 2 + 0.6
            out.append([item["name"] + ":steps", fx, fx + item["steps"], z - 1.6, z + 1.6, 0.0, 1.4, True])
        out.append([item["name"] + ":roof", x - w / 2 - 1.2, x + w / 2 + 1.2, z - d / 2 - 1.2, z + d / 2 + 1.2, 0.6 + h, 0.6 + h + max(1.6, h * 0.6), False])
    elif k == "lantern":
        out.append(["lantern", item["x"] - 0.55, item["x"] + 0.55, item["z"] - 0.55, item["z"] + 0.55, 0.0, 2.4, True])
    elif k == "tree":
        s = item["s"]
        sizes = {"round": (4.2, 2.4), "dark": (5.0, 2.0), "maple2": (3.4, 2.0)}
        size, trunk = sizes[item["kind"]]
        r = 0.35 * s
        out.append([item["name"] + ":trunk", item["x"] - r, item["x"] + r, item["z"] - r, item["z"] + r, 0.0, trunk * s, True])
        c = size * s / 2
        y = (trunk + size * 0.35) * s
        out.append([item["name"] + ":crown", item["x"] - c, item["x"] + c, item["z"] - c, item["z"] + c, y - size * 0.85 * s / 2, y + size * 0.85 * s / 2, False])
    elif k == "arcade":
        out.append(["Arcade_Roof", item["x0"] - 2, item["x1"] + 2, item["z0"] - 0.4, item["z1"] + 0.4, item["y"], item["y"] + 0.3, False])
        for x in item["posts"]:
            for z in (item["z0"] - 0.2, item["z1"] + 0.2):
                out.append(["Arcade_Post", x - 0.2, x + 0.2, z - 0.2, z + 0.2, 0.0, item["y"], False])
    elif k == "shop":
        out.append([item["name"], item["x0"], item["x1"], item["z0"], item["z1"], 0.0, item["h"], True])
    elif k == "house":
        out.append(["house:" + item["id"], item["x0"], item["x1"], item["z0"], item["z1"], 0.0, item["h"] + 1.8, True])
    elif k == "yatai":
        # 台（局所 x ±2.1・z -0.85〜0.95）と屋根（±2.5・±1.6）。yaw -90 なので、局所 x が街の z・局所 z の前が街の -x
        x, z = item["x"], item["z"]
        out.append(["yatai:counter", x - 0.95, x + 0.95, z - 2.1, z + 2.1, 0.0, 1.4, True])
        out.append(["yatai:roof", x - 1.6, x + 1.6, z - 2.5, z + 2.5, 1.4, 4.95, False])
        out.append(["yatai:stools", x - 2.3, x - 0.95, z - 2.0, z + 2.0, 0.0, 0.8, False])
    elif k == "willow":
        out.append(["willow:trunk", item["x"] - 0.35, item["x"] + 0.35, item["z"] - 0.35, item["z"] + 0.35, 0.0, 3.0, True])
    elif k == "rail":
        out.append(["rail", item["x"] - 0.15, item["x"] + 0.15, item["z0"], item["z1"], 0.0, 1.0, True])
    elif k in ("sign", "signpost"):
        w = item["w"] / 2
        if item.get("yaw") == 90:
            out.append([item["name"], item["x"] - 0.2, item["x"] + 0.2, item["z"] - w, item["z"] + w, item["y"] - item["h"], item["y"], False])
        else:
            out.append([item["name"], item["x"] - w, item["x"] + w, item["z"] - 0.2, item["z"] + 0.2, item["y"] - item["h"], item["y"], False])
    return out


# ---- 行事の飾りの広さ（TownEvents の作り方から。spot からのずれ x0, x1, z0, z1 と高さ）-----------------------------------
EVENT_FOOT = {
    "tamaseseri": (-2.4, 2.4, -2.3, 1.6, 4.6), "ebisu": (-3.5, 3.5, -1.5, 2.7, 8.0), "setsubun": (-3.0, 3.0, -2.7, 1.7, 3.0),
    "sakura": (-3.2, 3.2, -2.5, 2.1, 4.4), "dontaku": (-2.6, 2.6, -1.5, 1.5, 4.6), "hojoya": (-5.8, 5.8, -1.2, 1.4, 4.4),
    "tsukimi": (-3.3, 3.3, -1.0, 1.0, 4.0), "tomyo": (-3.95, 3.95, -3.95, 3.95, 1.3), "okunchi": (-3.7, 3.7, -3.5, 3.5, 6.4),
    "sumo": (-4.9, 4.9, -3.3, 2.5, 8.2), "christmas": (-4.0, 4.0, -3.8, 4.0, 13.0),
}
EVENT_FOOT_Z = {"nakasu": (-2.7, 1.5, -5.5, 5.5, 5.0)}  # along = "z"（ちょうちんの列が x - 2.4 の線）
KAZARI_FOOT = (-2.7, 2.7, -4.75, 4.75, 15.0)
KAKI_FOOT = (-1.7, 1.7, -3.75, 3.75, 5.4)


def read_events():
    text = EVENTS.read_text(encoding="utf-8")
    out = {}
    for m in re.finditer(r"^\t(\w+) = \{ (.*) \},", text, re.M):
        fields = {}
        for f in re.finditer(r"(\w+) = \{ (-?[\d.]+), (-?[\d.]+) \}", m.group(2)):
            fields[f.group(1)] = (float(f.group(2)), float(f.group(3)))
        a = re.search(r'along = "(\w)"', m.group(2))
        if a:
            fields["along"] = a.group(1)
        out[m.group(1)] = fields
    return out


def read_sign_yaw(eid):
    m = re.search(r"^\t%s = \{ (.*) \}," % eid, EVENTS.read_text(encoding="utf-8"), re.M)
    return m.group(1) if m else ""


def read_config_events():
    text = CONFIG.read_text(encoding="utf-8")
    out = {}
    for m in re.finditer(r'\{ id = "(\w+)", from = \{ (\d+), (\d+) \}, to = \{ (\d+), (\d+) \}', text):
        out[m.group(1)] = ((int(m.group(2)), int(m.group(3))), (int(m.group(4)), int(m.group(5))))
    return out


def days_of(frm, to):
    """期間の日（月 * 100 + 日）の集まり。年をまたぐ期間（12/28〜1/7）も"""
    out = set()
    m, d = frm
    for _ in range(400):
        out.add(m * 100 + d)
        if (m, d) == tuple(to):
            break
        d += 1
        if d > [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][m - 1]:
            m, d = m % 12 + 1, 1
    return out


def event_boxes(spots):
    """行事ごとの、飾りの四角 [name, x0, x1, z0, z1, y0, y1, solid] の一覧"""
    out = {}
    for eid, f in spots.items():
        boxes = []
        if eid == "yamakasa":
            for key, foot in (("kazari", KAZARI_FOOT), ("kaki", KAKI_FOOT)):
                x, z = f[key]
                boxes.append(["event:" + key, x + foot[0], x + foot[1], z + foot[2], z + foot[3], 0.0, foot[4], True])
        elif "spot" in f:
            foot = EVENT_FOOT_Z[eid] if f.get("along") == "z" else EVENT_FOOT[eid]
            x, z = f["spot"]
            boxes.append(["event:" + eid, x + foot[0], x + foot[1], z + foot[2], z + foot[3], 0.0, foot[4], True])
        out[eid] = boxes
    return out


# ---- 区画と、まわりの物 ------------------------------------------------------------------------------------------------


def read_lots():
    text = LAYOUT.read_text(encoding="utf-8")
    lots = {}
    for m in re.finditer(r"(\w+) = \{ owner = \"([\w-]+)\", rect = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+) \} \}", text):
        lots[m.group(1)] = (m.group(2), tuple(float(v) for v in m.groups()[2:]))
    bridges = [(float(a), float(b)) for a, b in re.findall(r"\{ z = (-?[\d.]+), w = (-?[\d.]+) \}", text)]
    water = {m.group(1): tuple(float(v) for v in m.groups()[1:]) for m in re.finditer(r"\t(\w+) = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+) \},", text)}
    return lots, bridges, water


def town_boxes():
    data = json.loads(TOWN.read_text(encoding="utf-8"))
    out = []
    for key in ("landmarks", "fillers"):
        for o in data[key]:
            r = o["rect"]
            out.append([key + ":" + o["id"], r[0], r[1], r[2], r[3], 0.0, o["top"], True])
    return out


# ---- 形の計算 ---------------------------------------------------------------------------------------------------------


def norm(x, z):
    d = math.hypot(x, z)
    return (x / d, z / d) if d > 1e-9 else (0.0, 0.0)


def left_of(dx, dz):
    """進む向き (dx, dz) の左（街の座標）"""
    return (-dz, dx)


def closed_fillet(pts, step_deg=12):
    """1 周する折れ線 [(x, z, r)] の角を、角ごとの半径 r の円弧で丸める"""
    n = len(pts)
    out = []
    for i in range(n):
        p0, p1, p2 = pts[i - 1], pts[i], pts[(i + 1) % n]
        r = p1[2]
        d0 = norm(p1[0] - p0[0], p1[1] - p0[1])
        d1 = norm(p2[0] - p1[0], p2[1] - p1[1])
        turn = math.atan2(d0[0] * d1[1] - d0[1] * d1[0], d0[0] * d1[0] + d0[1] * d1[1])
        if abs(turn) < 1e-6:
            out.append((p1[0], p1[1]))
            continue
        t = r * math.tan(abs(turn) / 2)
        a = (p1[0] - d0[0] * t, p1[1] - d0[1] * t)
        n0 = left_of(*d0) if turn > 0 else (d0[1], -d0[0])
        c = (a[0] + n0[0] * r, a[1] + n0[1] * r)
        start = math.atan2(a[1] - c[1], a[0] - c[0])
        steps = max(2, int(math.ceil(math.degrees(abs(turn)) / step_deg)))
        for j in range(steps + 1):
            ang = start + turn * j / steps
            out.append((c[0] + r * math.cos(ang), c[1] + r * math.sin(ang)))
    return [(round(x, 3), round(z, 3)) for x, z in out]


def cumulative(pts):
    seq = list(pts) + [pts[0]]
    cum = [0.0]
    for i in range(1, len(seq)):
        cum.append(cum[-1] + math.hypot(seq[i][0] - seq[i - 1][0], seq[i][1] - seq[i - 1][1]))
    return seq, cum


def point_at(seq, cum, s):
    total = cum[-1]
    s %= total
    lo, hi = 0, len(cum) - 1
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if cum[mid] <= s:
            lo = mid
        else:
            hi = mid
    seg = cum[hi] - cum[lo]
    t = (s - cum[lo]) / seg if seg > 0 else 0
    a, b = seq[lo], seq[hi]
    return a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t


def frame(seq, cum, s, span):
    """クライアントの placeBetween と同じ: 前の点と後ろの点のまん中と向き"""
    fx, fz = point_at(seq, cum, s + span)
    bx, bz = point_at(seq, cum, s - span)
    return (fx + bx) / 2, (fz + bz) / 2, norm(fx - bx, fz - bz)


def to_world(cx, cz, d, lx, lz):
    """山の向き（-Z が前・+X が右）の点 (lx, lz) → 街の座標"""
    l = left_of(*d)
    fwd = -lz
    return cx + d[0] * fwd - l[0] * lx, cz + d[1] * fwd - l[1] * lx


def rect_hits_box(corners, box, margin):
    """向きのある四角（4 つの角）と、軸にそろった箱（x0, x1, z0, z1）が重なるか（分離軸）"""
    x0, x1, z0, z1 = box[0] - margin, box[1] + margin, box[2] - margin, box[3] + margin
    xs = [c[0] for c in corners]
    zs = [c[1] for c in corners]
    if max(xs) < x0 or min(xs) > x1 or max(zs) < z0 or min(zs) > z1:
        return False
    bc = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
    for i in range(2):
        ax = (corners[i + 1][0] - corners[i][0], corners[i + 1][1] - corners[i][1])
        p1 = [ax[0] * c[0] + ax[1] * c[1] for c in corners]
        p2 = [ax[0] * c[0] + ax[1] * c[1] for c in bc]
        if max(p1) < min(p2) or max(p2) < min(p1):
            return False
    return True


def boxes_overlap(a, b, margin=0.0):
    return a[1] > b[0] - margin and a[0] < b[1] + margin and a[3] > b[2] - margin and a[2] < b[3] + margin


def speed_table(seq, cum):
    total = cum[-1]
    s, out = 0.0, []
    while s < total:
        out.append(round(s, 3))
        x, z = point_at(seq, cum, s)
        v = V_TURN if math.hypot(x - FLAG[0], z - FLAG[1]) < SLOW_NEAR_FLAG else V_RUN
        s += v * DT
    return out, round(len(out) * DT, 3)


# ---- 作る ---------------------------------------------------------------------------------------------------------------


def build():
    pts = closed_fillet(COURSE)
    seq, cum = cumulative(pts)
    total = cum[-1]
    table, period = speed_table(seq, cum)
    water = []
    samples = [point_at(seq, cum, i * 0.2) for i in range(int(total / 0.2))]
    for wx, wz in WATER:
        nx, nz = min(samples, key=lambda p: math.hypot(p[0] - wx, p[1] - wz))
        f = norm(nx - wx, nz - wz)
        best = min(range(len(samples)), key=lambda i: math.hypot(samples[i][0] - wx, samples[i][1] - wz))
        water.append({"x": wx, "z": wz, "s": round(best * 0.2, 2), "face": [round(f[0], 3), round(f[1], 3)]})
    items = hakata_items()
    breakables = []
    for it in items:
        if it["k"] == "house":
            # TOWN-023 と同じ形（TOWN-020 の kit.json と同じ）: 街の座標・studs
            breakables.append({"id": it["id"], "label": it["label"], "x0": it["x0"], "x1": it["x1"], "z0": it["z0"], "z1": it["z1"], "y0": 0, "y1": round(it["h"] + 1.8, 2)})
    return {
        "_comment": "TOWN-021 1/13 の新しい街の博多の町と舁き山の道すじ。scripts/gen-town13-yamakasa.py が作る（手で直さない）",
        "course": [[x, z] for x, z in pts],
        "length": round(total, 2),
        "dt": DT,
        "period": period,
        "s": table,
        "count": COUNT,
        "span": RIG["span"],
        "lead": LEAD,
        "flag": list(FLAG),
        "water": water,
        "hakata": items,
        "breakables": breakables,
    }


def check(data):
    errors = []
    lots, bridges, waterRects = read_lots()
    mine = [lots[k][1] for k in MY_LOTS]
    others = [(k, v[1]) for k, v in lots.items() if k not in MY_LOTS]

    def in_mine(box, margin=0.0):
        return any(box[0] >= r[0] - margin and box[1] <= r[1] + margin and box[2] >= r[2] - margin and box[3] <= r[3] + margin for r in mine)

    obs = []
    for it in data["hakata"]:
        for o in obs_of_item(it):
            obs.append(o)
    # 部品が自分の区画の中か・ほかの区画と水・ほかの建物と重ならないか
    town = town_boxes()
    for o in obs:
        box = o[1:5]
        # 柳の葉と屋根の出は川の上へ出てよい（見た目だけ）。当たりのある物と、地面の上の物だけ見る
        if o[7] and not in_mine(box):
            errors.append("部品 %s %s が自分の区画（hakataOld・nakasu）の外にある" % (o[0], [round(v, 2) for v in box]))
        for name, r in others:
            if o[7] and boxes_overlap(box, r):
                errors.append("部品 %s がほかの区画 %s と重なる" % (o[0], name))
        for name, r in waterRects.items():
            if o[7] and boxes_overlap(box, r):
                errors.append("部品 %s が水 %s の上にある" % (o[0], name))
        for t in town:
            if boxes_overlap(box, t[1:5]):
                errors.append("部品 %s が %s と重なる" % (o[0], t[0]))
    # 橋の着く所（川の東の岸の、橋のはばの前 4 studs）に、当たりのある物を置かない
    for bz, bw in bridges:
        land = (lots["nakasu"][1][0], lots["nakasu"][1][1], bz - bw / 2, bz + bw / 2)
        for o in obs:
            if o[7] and boxes_overlap(o[1:5], land):
                errors.append("部品 %s が橋（z %.0f）の着く所をふさぐ" % (o[0], bz))
    # 行事の飾り: 区画の中・部品と重ならない・同じ日に出る物どうしが重ならない
    spots = read_events()
    dates = read_config_events()
    eboxes = event_boxes(spots)
    for eid, boxes in eboxes.items():
        if eid not in dates:
            errors.append("Town13Events の %s が Config.WORLD_CLOCK.EVENTS に無い" % eid)
        for b in boxes:
            if not in_mine(b[1:5]):
                errors.append("行事 %s の飾り %s が自分の区画の外にある" % (eid, [round(v, 2) for v in b[1:5]]))
            for o in obs:
                if o[7] and boxes_overlap(b[1:5], o[1:5], 0.1):
                    errors.append("行事 %s の飾りが %s とぶつかる" % (eid, o[0]))
    # 行事の看板（はば 6.5・高さ 2.1〜3.4 の板）が、部品（見た目もふくむ）にめりこまないか
    for eid, f in spots.items():
        if "sign" in f:
            sx, sz = f["sign"]
            yaw90 = "signYaw" in read_sign_yaw(eid)
            sb = (sx - 0.2, sx + 0.2, sz - 3.25, sz + 3.25) if yaw90 else (sx - 3.25, sx + 3.25, sz - 0.2, sz + 0.2)
            if not in_mine(sb):
                errors.append("行事 %s の看板が自分の区画の外にある" % eid)
            for o in obs:
                if boxes_overlap(sb, o[1:5]) and o[5] < 3.4 and o[6] > 2.1:
                    errors.append("行事 %s の看板が %s にめりこむ" % (eid, o[0]))
    for eid in dates:
        if eid not in spots and eid not in ("shogatsu",):
            errors.append("行事 %s の新しい場所が Town13Events.luau に無い" % eid)
    ids = sorted(eboxes)
    for i, a in enumerate(ids):
        for b in ids[i + 1:]:
            if a in dates and b in dates and days_of(*dates[a]) & days_of(*dates[b]):
                for ba in eboxes[a]:
                    for bb in eboxes[b]:
                        if boxes_overlap(ba[1:5], bb[1:5], 0.3):
                            errors.append("同じ日に出る行事 %s と %s の飾りが重なる" % (a, b))
    # 舁き山の行列: どの日でも、部品と行事の飾り（全部）とぶつからない
    all_event = [b for boxes in eboxes.values() for b in boxes]
    solid_low = [o for o in obs + all_event if o[5] < 1.7]
    high = [o for o in obs + all_event if 1.7 <= o[5] < RIG["top"] + 0.2]
    seq, cum = cumulative([tuple(p) for p in data["course"]])
    total = cum[-1]
    span = data["span"]
    reported = set()

    def report(key, msg):
        if key not in reported:
            reported.add(key)
            errors.append(msg)

    for i in range(int(total / 0.4)):
        s = i * 0.4
        cx, cz, d = frame(seq, cum, s, span)
        full = [to_world(cx, cz, d, lx, lz) for lx, lz in ((-RIG["half"], RIG["front"]), (RIG["half"], RIG["front"]), (RIG["half"], RIG["back"]), (-RIG["half"], RIG["back"]))]
        core = [to_world(cx, cz, d, lx, lz) for lx, lz in ((-RIG["core"], -RIG["core"]), (RIG["core"], -RIG["core"]), (RIG["core"], RIG["core"]), (-RIG["core"], RIG["core"]))]
        for o in solid_low:
            if rect_hits_box(full, o[1:5], 0.15):
                report(("rig", o[0], tuple(o[1:5])), "行列が %s %s とぶつかる（s = %.1f・(%.1f, %.1f)）" % (o[0], [round(v, 1) for v in o[1:5]], s, cx, cz))
        for o in high:
            if rect_hits_box(core, o[1:5], 0.1):
                report(("core", o[0]), "山の飾りが %s とぶつかる（s = %.1f・(%.1f, %.1f)）" % (o[0], s, cx, cz))
        xs, zs = [c[0] for c in full], [c[1] for c in full]
        if not in_mine((min(xs), max(xs), min(zs), max(zs)), 0.01):
            report(("lot", round(s)), "行列が自分の区画の外へ出る（s = %.1f・(%.1f, %.1f)）" % (s, cx, cz))
        for ahead in (LEAD["ahead"], LEAD["ahead"] - LEAD["wave"]):
            lx_, lz_ = point_at(seq, cum, s + ahead)
            h = LEAD["half"]
            box = [(lx_ - h, lz_ - h), (lx_ + h, lz_ - h), (lx_ + h, lz_ + h), (lx_ - h, lz_ + h)]
            for o in solid_low:
                if rect_hits_box(box, o[1:5], 0.1):
                    report(("lead", o[0]), "先走りが %s とぶつかる（s = %.1f）" % (o[0], s + ahead))
    for o in obs:
        if o[0] == "Arcade_Roof" and o[5] < RIG["top"] + 0.3:
            errors.append("山（高さ %.1f）がアーケードの屋根（%.1f）にとどく" % (RIG["top"], o[5]))
    fx, fz = data["flag"]
    for o in obs + all_event:
        if o[1] - 0.3 < fx < o[2] + 0.3 and o[3] - 0.3 < fz < o[4] + 0.3 and o[5] < 6:
            errors.append("清道旗が %s とぶつかる" % o[0])
    ring = [point_at(seq, cum, i * 0.3) for i in range(int(total / 0.3))]
    dmin = min(math.hypot(x - fx, z - fz) for x, z in ring)
    if dmin < RIG["half"] + 0.4:
        errors.append("清道旗がコースに近すぎる（%.2f）" % dmin)
    if dmin > 7.0:
        errors.append("清道旗のまわりを回っていない（いちばん近くで %.1f）" % dmin)
    for w in data["water"]:
        box = [(w["x"] - 0.4, w["z"] - 0.4), (w["x"] + 0.4, w["z"] - 0.4), (w["x"] + 0.4, w["z"] + 0.4), (w["x"] - 0.4, w["z"] + 0.4)]
        for o in solid_low:
            if rect_hits_box(box, o[1:5], 0.1):
                errors.append("勢い水の場所 (%.1f, %.1f) が %s とぶつかる" % (w["x"], w["z"], o[0]))
        if not in_mine((w["x"] - 0.4, w["x"] + 0.4, w["z"] - 0.4, w["z"] + 0.4)):
            errors.append("勢い水の場所 (%.1f, %.1f) が自分の区画の外" % (w["x"], w["z"]))
        near = min(math.hypot(x - w["x"], z - w["z"]) for x, z in ring)
        if near < RIG["half"] + 0.6:
            errors.append("勢い水の場所 (%.1f, %.1f) がコースに近すぎる（%.2f）" % (w["x"], w["z"], near))
        if near > 3.6 - 0.2:
            errors.append("勢い水の場所 (%.1f, %.1f) がコースから遠すぎて水がとどかない（%.2f）" % (w["x"], w["z"], near))
    tab, dt, period, count = data["s"], data["dt"], data["period"], data["count"]
    if count > 1:
        gap_need = (RIG["back"] - RIG["front"]) + LEAD["ahead"] + 3.0
        worst = 1e9
        nn = len(tab)
        for k in range(nn):
            t = k * dt
            ss = sorted(tab[int(((t + period * j / count) % period) / dt) % nn] for j in range(count))
            for j in range(count):
                worst = min(worst, (ss[(j + 1) % count] - ss[j]) % total)
        if worst < gap_need:
            errors.append("2 つの山が近づきすぎる（いちばん近くで %.1f・%.1f いる）" % (worst, gap_need))
    ids = [b["id"] for b in data["breakables"]]
    if len(ids) != len(set(ids)):
        errors.append("こわせる町家の id が重なる")
    return errors


def obs_of_item(it):
    return obstacles_of(it)


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    data = build()
    text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    errors = check(data)
    print("  新しい街の舁き山のコース 1 周 %.1f studs・%.1f 秒・山 %d つ・勢い水 %d か所・博多の町の部品 %d・こわせる町家 %d"
          % (data["length"], data["period"], data["count"], len(data["water"]), len(data["hakata"]), len(data["breakables"])))
    if "--check" in sys.argv:
        if not OUT.exists() or OUT.read_text(encoding="utf-8").strip() != text:
            errors.append("%s が台本と合っていない。python scripts/gen-town13-yamakasa.py で書き出し直す" % OUT.relative_to(ROOT))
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
