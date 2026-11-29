"""TOWN-009: くり返し部品（街路樹・自販機・自転車・バス停・ガードレール・マンホール・看板の形など）を置く場所を計算する。

使い方: python assets/blender/gen_props.py tenjin
  → src/shared/TownPropsLayout.json の <地区> の行を書きかえる（Luau の TownProps がこの表を読んで、同じ部品を何度も置く）
  → assets/design/props_<地区>_preview.png（上から見た確かめ用）

決まり（docs/proposals/TOWN_DIORAMA_2026-11-26.md §3・オーナー 2026-11-26「おすすめで進めて」）:
  種類 24 まで（オーナー 2026-11-27 に 16 → 24）・置く数は街ぜんたいで 800 まで・当たりなし（見た目だけ）。
表の 1 行 = [種類, x, z, 向き（度・0 = 部品の前が街の -z＝扉の側）, 大きさの倍率, 足もとの高さ（無ければ 0・宝満山のしげみだけ）]。座標は街の座標（studs）。
同じ乱数の種なので、何度実行しても同じ並びになる。
"""
import json
import math
import os
import random
import zlib
import sys

from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union

ROOT = os.path.dirname(os.path.abspath(__file__))
DESIGN = os.path.normpath(os.path.join(ROOT, "..", "design"))
LAYOUT = os.path.normpath(os.path.join(ROOT, "..", "..", "src", "shared", "TownPropsLayout.json"))
KINDS = ["tree_a", "tree_b", "tree_c", "vending", "bicycle", "busstop", "guardrail", "manhole", "yatai_a", "yatai_b", "rail_river", "river_glow", "willow", "boat_row", "palm_b", "moon_band", "shop_a", "shop_b", "plum", "bush"]
META = os.path.join(DESIGN, "town_props_meta.json")  # 種類ごとの三角形の数（assets/blender/build_town_props.py が書く）
LIMIT_TRIS = 60000  # 置いた物の三角形の合計の上限（計画 §3）
# 種類ごとの大きさ（街は小さな模型だが、キャラクターがさわる物はキャラクター（背の高さ 約 5）に合う大きさにする。屋台・街灯と同じ考え）
KIND_SCALE = {"vending": 1.35, "bicycle": 1.6, "guardrail": 1.4, "busstop": 1.2, "willow": 1.1}
LIMIT_KINDS, LIMIT_COUNT = 24, 800  # 種類はオーナー 2026-11-27「作って」で 16 → 24（太宰府の部品のため）。置く数と三角形の上限はそのまま


def yaw_facing(dx, dz):
    """部品の前（局所の -z）を、向き (dx, dz) に向ける角度（度）。街の座標で x から -z へまわす向きが＋。Roblox では CFrame.Angles(0, math.rad(yaw), 0) と同じ（z の向きが逆なので符号がそろう）"""
    return round(math.degrees(math.atan2(dx, -dz)), 1)


def tenjin():
    return district("tenjin", "tenjin_plateau.json")


def hakata():
    return district("hakata", "plateau_hakata.json")


# 中洲（TOWN-009 中洲）: 那珂川の東の岸（川 = 街の x -62〜-50・岸 = x -67〜-62）。PLATEAU の道路の面が無いので、置く場所はここで手で決める。
# 実物: 屋台は那珂川ぞいの岸に一列にならぶ（春吉橋の北側に老舗）。調べた範囲と出典は PR の本文。
# Grok の講評（2026-11-26・仮説）を受けて: 屋台は 3 台と 5 台に分け、間を通れる広さ（約 5 studs）にする／屋台と屋台の間も 2.5 studs あける／
# 台だけぶつかる（高さ 1.4・ジャンプでこえられる。当たりは FukuokaAreas）／昼も置く（灯りは夕方と夜だけ）。
NAKASU_X = -64.3  # 屋台の中心（台のおく = 川の側が x -63.4・客のいす = x -65.7）
NAKASU_YATAI_Z = (47.0, 53.5, 60.0, 70.0, 76.5, 83.0, 89.5, 96.0)  # 南の橋（z 38）の街灯（z 43）と、北の橋（z 104）の間
NAKASU_RAIL_X = -62.25  # 川のふちの手すり


def nakasu():
    out = []
    face_land = yaw_facing(-1, 0)  # 屋台の前（いすの側）を陸（-x）へ
    for i, z in enumerate(NAKASU_YATAI_Z):
        out.append(["yatai_a" if i % 2 == 0 else "yatai_b", NAKASU_X, z, face_land, 1])
        out.append(["river_glow", -59.0, z, face_land, 1])  # 夜だけ見える川面の灯りのすじ
    z = 43.0
    while z <= 99.0:  # 橋のたもとから橋のたもとまで、2 studs ごと
        out.append(["rail_river", NAKASU_RAIL_X, z, 90.0, 1])
        z += 2.0
    return out


# 大濠（TOWN-009 大濠）: 池 = 街の x 96〜168・z 72〜128。まわりの散歩道（幅 3）= x 93〜171・z 69〜131。島 3 つ = x 132・z 86／100／114。
# 実物: 池のまん中を島と橋がつなぎ、島の 1 つには柳がならぶ。ボートの貸し場がある（場所は Web では確かめきれなかったので、北の岸に置く＝仮）。
# Grok の講評（2026-11-26・仮説）: 島が同じ丸い芝生だと景色が変わらない／葉は少ない板でたらす／戦う広い岸に当たりを置かない（幹だけ）。
OHORI_WILLOWS = [(128.6, 101.9), (128.9, 97.9), (91.8, 80.0), (91.8, 92.0), (91.8, 108.0), (91.8, 120.0), (172.2, 92.0), (172.2, 108.0),
                 (124.0, 67.8), (140.0, 67.8), (112.0, 132.2), (132.0, 132.2)]  # まん中の島の西がわに 2 本（柳の島・東がわには松がある）・池のまわりは散歩道の外がわ
OHORI_PIER = {"x": 150.0, "z0": 121.0, "z1": 128.0}  # ボートの桟橋（北の岸から池へ。当たりと板は FukuokaAreas）
OHORI_BOATS = [(146.7, 124.5, 0.0), (153.3, 124.5, 0.0), (108.0, 119.0, 35.0), (121.0, 112.0, 80.0), (157.0, 110.0, -60.0)]  # (x, z, 向き)


def ohori():
    out = []
    for i, (x, z) in enumerate(OHORI_WILLOWS):
        out.append(["willow", x, z, float((i * 47) % 360), round(0.92 + 0.06 * (i % 3), 2)])
    for x, z, yaw in OHORI_BOATS:
        out.append(["boat_row", x, z, yaw, 1])
    return out


# 百道（TOWN-009 百道）: 浜の砂 = 街の x 84〜188・z 0〜14（海へ下る砂の坂は z 0〜-10・見えない壁 z -11）。
# 実物: 長い砂浜とヤシ・浜のうしろの木の板の道・海の上に建つ建物（浜から木の道でわたる）。
# Grok の講評（2026-11-26・仮説）: 同じヤシが同じ間かくだとコピーに見える／砂のまん中は空け、はしに足場／夜は海に月の光の帯（中洲のだいだいと見分ける）。
MOMOCHI_PALMS = [(88.0, 12.9), (99.0, 13.1), (111.0, 12.7), (127.0, 13.0), (137.5, 12.8), (146.0, 13.2), (157.0, 12.9), (175.0, 13.0), (183.5, 12.7)]
MOMOCHI_MOON = [(140.0, -5.2), (147.0, -6.0)]  # 夜だけの月の光の帯（沖の向き = -z）


def momochi():
    out = []
    for i, (x, z) in enumerate(MOMOCHI_PALMS):  # 向きと大きさを 1 本ずつ変える（コピーに見えないように）
        out.append(["palm_b", x, z, float((i * 83 + 20) % 360), round(0.9 + 0.08 * ((i * 5) % 4), 2)])
    for x, z in MOMOCHI_MOON:
        out.append(["moon_band", x, z, 0.0, 1])
    return out


# 太宰府（TOWN-009 太宰府）: 参道 = 街の x 15〜25・z 150〜172（石の鳥居 z 155・石灯ろう x 14／26・z 159／164／169）。その先に池と太鼓橋（z 171〜189）・楼門（z 194）。
# 実物: 参道の両側に古い木の店（焼き餅などの店）がならび、その先に楼門と本殿。梅の木が多い。
# Grok の講評（2026-11-27・仮説）: 両側の店と、その先の赤い門が一枚で太宰府と分かる／入れない店は戸を作らず店先だけ／のれんの色を店ごとに変える／
# 串だんごと焼き餅を字より大きい形で台に置く／まん中の道は 2 人で戦えて、先の門がスマホに入る幅に。
# 店の中心（間口 5）。西の列は 4 けん。東の列は、宝満山への道（x 25〜58・z 153.5〜159.5）をふさがないように、北の 2 けんだけ
DAZAIFU_SHOP_Z = ((152.8, 158.0, 163.2, 168.4), (163.2, 168.4))
DAZAIFU_SHOP_X = (11.1, 28.9)  # 西の列・東の列の店の中心（店先の台が x 13.3／26.7＝石灯ろうのうしろ）
DAZAIFU_PLUMS = [(5.0, 156.0), (35.0, 161.0), (2.0, 179.0), (38.0, 183.0), (7.0, 205.0), (33.0, 205.0), (6.0, 213.0), (34.0, 211.0)]


def dazaifu():
    out = []
    n = 0
    for side, x in enumerate(DAZAIFU_SHOP_X):
        face = yaw_facing(1, 0) if side == 0 else yaw_facing(-1, 0)  # 店の前を参道へ
        for z in DAZAIFU_SHOP_Z[side]:
            out.append(["shop_a" if n % 2 == 0 else "shop_b", x, z, face, 1])
            n += 1
    for i, (x, z) in enumerate(DAZAIFU_PLUMS):
        out.append(["plum", x, z, float((i * 61) % 360), round(0.95 + 0.05 * (i % 3), 2)])
    return out


# 宝満山（TOWN-009 宝満山）: 山はだのしげみ。段の壁（HomanShape.json の多角形の辺）に半分うめて置き、段の横の線をかくす（Grok の講評・仮説）。
# 当たりの壁から外へ出るのは 0.9 まで。石段・登り口の坂のまわりには置かない（登る道がひと目で分かるように）
HOMAN_BUSHES = (14, 12, 10, 8, 7, 5, 3)  # 1 段目から。上の 2 段は岩だけ


def homan():
    H = json.load(open(os.path.normpath(os.path.join(ROOT, "..", "..", "src", "shared", "HomanShape.json")), encoding="utf-8"))
    cx, cz, step, dirs, T = H["cx"], H["cz"], H["step"], H["dirs"], H["tiers"]
    rnd = random.Random(20261129)
    out = []
    for k, count in enumerate(HOMAN_BUSHES):
        for n in range(count):
            for _ in range(40):
                deg = (n + rnd.uniform(0.1, 0.9)) * 360 / count
                i = int(deg / (360 / dirs)) % dirs
                u = rnd.uniform(0.2, 0.8)
                pts = []
                for j in (i, (i + 1) % dirs):
                    a = math.radians(360 * j / dirs)
                    pts.append((cx + T[k][j] * math.cos(a), cz + T[k][j] * math.sin(a)))
                (x0, z0), (x1, z1) = pts
                x, z = x0 + (x1 - x0) * u, z0 + (z1 - z0) * u
                r = math.hypot(x - cx, z - cz)
                at = math.degrees(math.atan2(z - cz, x - cx)) % 360
                clear = [abs((at - H["stair"] + 180) % 360 - 180)]
                if k == 0:
                    clear.append(abs((at - H["entry"] + 180) % 360 - 180))
                if min(math.radians(c) * r for c in clear) > 6.0:  # 石段（幅 5）・坂（幅 6）から
                    break
            else:
                continue
            nx, nz = z1 - z0, x0 - x1  # 辺に直角（外の向き）
            if nx * (x - cx) + nz * (z - cz) < 0:
                nx, nz = -nx, -nz
            out.append(["bush", round(x, 2), round(z, 2), yaw_facing(nx, nz), round(rnd.uniform(0.85, 1.05), 2), round(k * step + rnd.uniform(1.2, 4.4), 2)])
    return out


def district(area, plateau_file):
    """天神（と、同じ決まりで博多）。Grok の講評（計画 §6・仮説）を受けて: 戦う所（車道・交差点）には置かない／体がすりぬけると変に見える物（自販機・自転車）は建物のかべぎわへ／
    ガードレールは横断歩道の近くだけ。看板の形は、天神のメッシュに入れた（build_fukuoka_town.py の shop_sign）"""
    S = json.load(open(os.path.join(DESIGN, "streets_%s.json" % area), encoding="utf-8"))
    P = json.load(open(os.path.join(DESIGN, plateau_file), encoding="utf-8"))
    rnd = random.Random(20261126 if area == "tenjin" else zlib.crc32(area.encode()))  # 地区ごとに決まった種（何度実行しても同じ並び）
    roads = unary_union([Polygon(r).buffer(0) for r in P["roads"]])
    carriage = unary_union([Polygon([(p[0], p[1]) for p in t]).buffer(0.001) for t in S["carriage"]])
    busy = [Point(x, z) for x, z in S["lamps"]] + [Point(x, z) for x, z, _, _ in S["signals"]]
    cw_hull = unary_union([Polygon(q) for q in S["crosswalks"]]).convex_hull
    cross = cw_hull.buffer(3.0)
    arcade = LineString([(p[0], p[1]) for p in S.get("arcade", [])]) if S.get("arcade") else None
    out = []

    def free(q, r):
        return all(q.distance(b) > r for b in busy)

    # 1) 街路樹: 車道のふちに沿って、歩道のまん中（ふちから 0.65）・7 studs ごと。3 つの形を、向きと大きさを変えて
    for ax, az, bx, bz, nx, nz in S["curbs"]:
        seg = LineString([(ax, az), (bx, bz)])
        ln = seg.length
        d = 3.0
        while d < ln - 1.0:
            q = seg.interpolate(d)
            tq = Point(q.x - nx * 0.65, q.y - nz * 0.65)
            if not cross.contains(tq) and free(tq, 2.0):
                kind = ("tree_a", "tree_b", "tree_c")[rnd.randrange(3)]
                out.append([kind, round(tq.x, 2), round(tq.y, 2), round(rnd.uniform(0, 360), 0), round(rnd.uniform(0.85, 1.15), 2)])
                busy.append(tq)
            d += 7.0
    # 2) ガードレール: 横断歩道の近く（交差点から 9 studs まで）の、車道のふち
    near_cross = cw_hull.buffer(9.0).difference(cw_hull.buffer(1.5))
    for ax, az, bx, bz, nx, nz in S["curbs"]:
        seg = LineString([(ax, az), (bx, bz)])
        d = 1.0
        while d < seg.length - 1.0:
            q = seg.interpolate(d)
            gq = Point(q.x - nx * 0.18, q.y - nz * 0.18)
            if near_cross.contains(gq) and free(gq, 1.2):
                out.append(["guardrail", round(gq.x, 2), round(gq.y, 2), yaw_facing(nx, nz), 1])
            d += 2.0
    # 3) マンホール: 車道の中央の点線の近く（5 本に 1 つ）
    for i, ((ax, az), (bx, bz)) in enumerate(S["dashes"]):
        if i % 5 == 2:
            ln = math.hypot(bx - ax, bz - az) or 1
            px, pz = -(bz - az) / ln, (bx - ax) / ln
            out.append(["manhole", round((ax + bx) / 2 + px * 1.6, 2), round((az + bz) / 2 + pz * 1.6, 2), 0, 1])
    # 4) 自販機と自転車: 建物のかべぎわ（道路の面のふちから 0.45 内がわ）。車道から 3 studs 以内の歩道で、交差点の近くと商店街の中はさける
    walls = []
    for ring in [roads.exterior] + list(roads.interiors):
        x0, z0, x1, z1 = roads.bounds
        d = 2.0
        while d < ring.length - 2.0:
            q = ring.interpolate(d)
            p0, p1 = ring.interpolate(d - 1.0), ring.interpolate(d + 1.0)
            straight = abs(q.distance(p0) + q.distance(p1) - p0.distance(p1)) < 0.05
            edge = min(q.x - x0, x1 - q.x, q.y - z0, z1 - q.y) < 1.0
            if straight and not edge and carriage.distance(q) < 3.0 and not cross.contains(q) and (arcade is None or arcade.distance(q) > 3.0):
                tx, tz = p1.x - p0.x, p1.y - p0.y
                tl = math.hypot(tx, tz) or 1
                nx, nz = -tz / tl, tx / tl
                if not roads.buffer(0.01).contains(Point(q.x + nx * 0.3, q.y + nz * 0.3)):
                    nx, nz = -nx, -nz
                walls.append((q.x + nx * 0.45, q.y + nz * 0.45, nx, nz, tx / tl, tz / tl))
            d += 11.0
    for i, (x, z, nx, nz, tx, tz) in enumerate(walls):
        q = Point(x, z)
        if not free(q, 1.4):
            continue
        if i % 3 == 0:
            out.append(["vending", round(x, 2), round(z, 2), yaw_facing(nx, nz), 1])
        elif i % 3 == 1:
            for j in range(3):  # 3 台を、かべに沿って一列に（歩道が細いので、車輪の向きもかべに沿わせる）
                out.append(["bicycle", round(x + tx * (j - 1) * 1.9 + nx * 0.05, 2), round(z + tz * (j - 1) * 1.9 + nz * 0.05, 2), yaw_facing(tx, tz), 1])
        busy.append(q)
    # 5) バス停: 南北の大通りの両がわ（交差点の北と南）。歩道の、車道のふちから 0.6
    cz = sum(z for _, z, _, _ in S["signals"][:4]) / max(1, len(S["signals"][:4]))
    for x, z, nx, nz in S["signals"][:4]:
        q = Point(x, z + (9 if z > cz else -9))
        if roads.contains(q) and not carriage.contains(q) and free(q, 1.5):
            out.append(["busstop", round(q.x, 2), round(q.y, 2), yaw_facing(nx, nz), 1])
    return out


def preview(area, rows):
    from PIL import Image, ImageDraw
    xs = [r[1] for r in rows]
    zs = [r[2] for r in rows]
    x0, x1, z0, z1 = min(xs) - 5, max(xs) + 5, min(zs) - 5, max(zs) + 5
    s = 8
    W, H = int((x1 - x0) * s), int((z1 - z0) * s)
    img = Image.new("RGB", (W, H), (34, 34, 38))
    d = ImageDraw.Draw(img)
    path = os.path.join(DESIGN, "streets_%s.json" % area)
    S = json.load(open(path, encoding="utf-8")) if os.path.exists(path) else {"sidewalk": [], "carriage": []}

    def P(x, z):
        return ((x - x0) * s, H - (z - z0) * s)
    if area == "nakasu":  # 那珂川（x -62〜-50）
        d.rectangle([P(-62, z1)[0], 0, P(-50, z1)[0], H], fill=(70, 130, 190))
    if area == "dazaifu":  # 参道（x 15〜25・z 150〜172）と池（x 4〜36・z 172〜188）
        a, b = P(15, 172), P(25, 150)
        d.rectangle([a[0], a[1], b[0], b[1]], fill=(180, 176, 166))
        a, b = P(4, 188), P(36, 172)
        d.rectangle([a[0], a[1], b[0], b[1]], fill=(70, 130, 110))
    if area == "momochi":  # 浜の砂（x 84〜188・z 0〜14）
        a, b = P(84, 14), P(188, 0)
        d.rectangle([a[0], a[1], b[0], b[1]], fill=(200, 186, 140))
    if area == "ohori":  # 大濠の池（x 96〜168・z 72〜128）
        a, b = P(96, 128), P(168, 72)
        d.rectangle([a[0], a[1], b[0], b[1]], fill=(70, 150, 150))
    for t in S["sidewalk"]:
        d.polygon([P(p[0], p[1]) for p in t], fill=(170, 166, 158))
    for t in S["carriage"]:
        d.polygon([P(p[0], p[1]) for p in t], fill=(80, 84, 92))
    col = {"tree_a": (70, 170, 80), "tree_b": (50, 140, 70), "tree_c": (110, 190, 90), "vending": (230, 60, 60), "bicycle": (240, 200, 60),
           "busstop": (60, 140, 230), "guardrail": (250, 250, 250), "manhole": (40, 40, 40),
           "yatai_a": (220, 70, 60), "yatai_b": (80, 120, 190), "rail_river": (200, 196, 186), "river_glow": (255, 190, 90), "willow": (150, 210, 110), "boat_row": (240, 240, 230), "palm_b": (70, 160, 90), "moon_band": (200, 220, 255), "shop_a": (52, 68, 120), "shop_b": (140, 86, 52), "plum": (242, 160, 190), "bush": (92, 146, 80)}
    for r in rows:
        x, y = P(r[1], r[2])
        rr = 3 if r[0] in ("guardrail", "manhole", "rail_river", "river_glow") else 5
        d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=col[r[0]])
    img.save(os.path.join(DESIGN, "props_%s_preview.png" % area))


def main(area):
    rows = {"tenjin": tenjin, "hakata": hakata, "nakasu": nakasu, "ohori": ohori, "momochi": momochi, "dazaifu": dazaifu, "homan": homan}[area]()
    for r in rows:
        r[4] = round(r[4] * KIND_SCALE.get(r[0], 1.0), 2)
    layout = json.load(open(LAYOUT, encoding="utf-8")) if os.path.exists(LAYOUT) else {}
    layout["_comment"] = ("TOWN-009: くり返し部品を置く場所（assets/blender/gen_props.py が書く）。地区ごとに [種類, x, z, 向き（度）, 大きさ, 高さ（無ければ 0）]。"
                          "種類は kinds の順。部品の形は ReplicatedStorage.Assets.TownProps（assets/studio/build_town_props.luau）。")
    layout["kinds"] = KINDS
    layout[area] = rows
    total = sum(len(v) for k, v in layout.items() if isinstance(v, list) and k != "kinds")
    assert len(KINDS) <= LIMIT_KINDS and total <= LIMIT_COUNT, (len(KINDS), total)
    tris = None
    if os.path.exists(META):
        meta = json.load(open(META, encoding="utf-8"))["kinds"]
        tris = sum(meta[r[0]]["tris"] for k, v in layout.items() if isinstance(v, list) and k != "kinds" for r in v)
        assert tris <= LIMIT_TRIS, ("置いた物の三角形の合計が上限をこえた", tris)
    print("placed tris", tris)
    json.dump(layout, open(LAYOUT, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    preview(area, rows)
    count = {}
    for r in rows:
        count[r[0]] = count.get(r[0], 0) + 1
    print(area, len(rows), "total", total, count)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "tenjin")
