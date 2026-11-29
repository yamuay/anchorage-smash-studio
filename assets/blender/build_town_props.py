"""TOWN-009: 街のくり返し部品（同じ形を何度も置く小物）を作り、1 つの FBX に書き出す。

使い方（fukuoka_town.blend を開いた Blender の Python / Blender MCP）:
    ROOT = r"<リポジトリ>\\assets\\blender"; exec(open(ROOT + r"\\build_town_props.py", encoding="utf-8").read())
    → assets/meshes/town/town_props.fbx（部品ごとのメッシュ・原点の目印つき）
    → assets/design/town_props_meta.json（種類ごとの三角形の数。gen_props.py が、置いた物の合計を 60,000 までに抑えるのに使う）

決まり（docs/proposals/TOWN_DIORAMA_2026-11-26.md §3）: 種類 24 まで（オーナー 2026-11-27 に 16 → 24）・1 種類 500 三角形まで・当たりなし（見た目だけ）。
部品の原点 = 足もとのまん中（地面の高さ 0）。前（自販機の正面など）は街の -z（扉の側）。色は頂点カラー（街のメッシュと同じ画像を貼る）。
木の葉は、白に近い色の別のメッシュ（Season_Maple_*）にして、WorldClockService が季節の色をかける（街の季節の木と同じ）。
形はすべて自分で作った簡単な形。実在の会社の名前・ロゴ・字は入れない。
"""
import json
import os

import bpy

try:
    ROOT
except NameError:
    ROOT = os.path.dirname(os.path.abspath(__file__))
_lib_globals = {}
exec(open(os.path.join(ROOT, "fukuoka_town_lib.py"), encoding="utf-8").read(), globals())

OUT = os.path.normpath(os.path.join(ROOT, "..", "meshes", "town", "town_props.fbx"))
META = os.path.normpath(os.path.join(ROOT, "..", "design", "town_props_meta.json"))
TRI_MAX = 500
TRUNK = (118, 90, 66)
LEAF = (236, 240, 232)  # 白に近い（季節の色をかける）


def P(name):
    a = Acc(name)
    a.ao = False
    return a


def prop_tree(kind):
    """街路樹。葉の下のはしを高さ約 4.9（キャラクターの頭（約 5）の上）にして、歩道を歩く体が葉にめりこまないようにした
    （当たりの点検で、高さ 1.4 から葉があると、胸の高さで入りこめる所がふえた・2026-11-26）。幹だけぶつかる（Config.FUKUOKA_TOWN.PROPS.SOLID）"""
    trunk, leaves = P("Prop_%s" % kind), P("Season_Maple_Prop_%s" % kind)
    if kind == "tree_a":  # まるい木
        frustum(trunk, 0, 0, 0.14, 5.2, 0.17, 0.11, TRUNK, seg=5)
        for (x, y, z, r) in ((0, 6.0, 0, 1.15), (0.55, 5.65, 0.25, 0.75), (-0.5, 5.7, -0.3, 0.72)):
            sphere(leaves, x, y, z, r, r * 0.85, r, LEAF, seg=7, rings=5, jitter=0.08, seed=int(x * 10 + 3))
    elif kind == "tree_b":  # 背の高いたまご形（けやき）
        frustum(trunk, 0, 0, 0.14, 5.0, 0.16, 0.1, TRUNK, seg=5)
        sphere(leaves, 0, 6.35, 0, 0.9, 1.45, 0.9, LEAF, seg=7, rings=6, jitter=0.07, seed=5)
        sphere(leaves, 0.3, 5.6, -0.18, 0.62, 0.55, 0.62, LEAF, seg=6, rings=4, jitter=0.07, seed=6)
    else:  # 横に広い木
        frustum(trunk, 0, 0, 0.14, 4.9, 0.18, 0.12, TRUNK, seg=5)
        rod(trunk, (0, 4.4, 0), (0.55, 5.2, 0.12), 0.08, TRUNK, seg=4)
        sphere(leaves, 0, 5.55, 0, 1.45, 0.65, 1.35, LEAF, seg=8, rings=5, jitter=0.07, seed=7)
        sphere(leaves, 0.6, 5.85, 0.25, 0.8, 0.45, 0.8, LEAF, seg=6, rings=4, jitter=0.07, seed=8)
    return [trunk, leaves]


def prop_vending():
    m = P("Prop_vending")
    body = (240, 240, 236)
    box(m, -0.45, 0.45, 0.14, 1.95, -0.32, 0.32, body, top=(200, 60, 56))
    # 正面（-z）: 見本の窓（明るい青）・ボタンの列・取り出し口（暗い）。字なし
    m.poly([(-0.36, 1.15, -0.325), (0.36, 1.15, -0.325), (0.36, 1.8, -0.325), (-0.36, 1.8, -0.325)], (150, 200, 236), (0, 0, -1))
    for k in range(4):
        x = -0.27 + k * 0.18
        m.poly([(x - 0.05, 1.06, -0.326), (x + 0.05, 1.06, -0.326), (x + 0.05, 1.11, -0.326), (x - 0.05, 1.11, -0.326)], (220, 70, 60), (0, 0, -1))
    m.poly([(-0.3, 0.3, -0.326), (0.3, 0.3, -0.326), (0.3, 0.52, -0.326), (-0.3, 0.52, -0.326)], (44, 44, 50), (0, 0, -1))
    m.poly([(-0.45, 1.95, -0.33), (0.45, 1.95, -0.33), (0.45, 2.05, -0.33), (-0.45, 2.05, -0.33)], (200, 60, 56), (0, 0, -1))
    return [m]


def prop_bicycle():
    m = P("Prop_bicycle")
    frame, tire = (60, 120, 200), (40, 40, 44)
    # 自転車は z の向きに長い（前輪 = -z）。車輪は 10 角の輪
    import math as _m
    for zc in (-0.42, 0.42):
        pts = [(0, 0.14 + 0.32 + 0.32 * _m.sin(2 * _m.pi * i / 10), zc + 0.32 * _m.cos(2 * _m.pi * i / 10)) for i in range(10)]
        for i in range(10):
            rod(m, pts[i], pts[(i + 1) % 10], 0.035, tire, seg=4)
    rod(m, (0, 0.46, 0.42), (0, 0.78, -0.05), 0.03, frame, seg=4)
    rod(m, (0, 0.46, -0.42), (0, 0.85, -0.3), 0.03, frame, seg=4)
    rod(m, (0, 0.78, -0.05), (0, 0.85, -0.3), 0.03, frame, seg=4)
    rod(m, (0, 0.46, 0.42), (0, 0.46, -0.0), 0.03, frame, seg=4)
    box(m, -0.07, 0.07, 0.86, 0.92, -0.02, 0.16, (30, 30, 34))  # サドル
    rod(m, (-0.25, 0.98, -0.32), (0.25, 0.98, -0.32), 0.025, (120, 124, 130), seg=4)  # ハンドル
    box(m, -0.14, 0.14, 0.8, 0.98, -0.62, -0.42, (150, 150, 156))  # 前のかご
    return [m]


def prop_busstop():
    m = P("Prop_busstop")
    pole = (150, 154, 160)
    cyl(m, -0.9, 0, 0.14, 2.6, 0.06, pole, seg=5)
    cyl(m, -0.9, 0, 2.6, 2.66, 0.36, (52, 120, 214), seg=10)  # 丸い標識（字なし）
    cyl(m, -0.9, 0, 2.66, 2.68, 0.26, (244, 244, 240), seg=10)
    # 屋根つきの待合（うしろの板・屋根・ベンチ）
    box(m, -0.6, 1.1, 0.14, 2.3, 0.28, 0.34, (180, 214, 236))
    box(m, -0.7, 1.2, 2.3, 2.4, -0.25, 0.4, (200, 204, 210), bottom=True)
    for x in (-0.6, 1.1):
        cbox(m, x, 0.31, 0.08, 0.08, 0.14, 2.3, pole)
    box(m, -0.3, 0.9, 0.55, 0.62, 0.0, 0.25, (176, 124, 84))
    return [m]


def prop_guardrail():
    m = P("Prop_guardrail")
    white = (236, 238, 240)
    for x in (-0.95, 0.95):
        cbox(m, x, 0, 0.08, 0.08, 0.14, 0.85, (150, 154, 160))
    box(m, -1.0, 1.0, 0.62, 0.78, -0.04, 0.04, white)
    box(m, -1.0, 1.0, 0.36, 0.48, -0.04, 0.04, white)
    return [m]


def prop_manhole():
    m = P("Prop_manhole")
    cyl(m, 0, 0, 0.066, 0.074, 0.42, (70, 72, 78), seg=12)
    cyl(m, 0, 0, 0.074, 0.078, 0.32, (92, 94, 100), seg=12)
    return [m]


def prop_yatai(kind):
    """中洲の川ぞいの屋台（TOWN-009 中洲）。前（-z）= 客の側（陸）・うしろ（+z）= 川の側。台の長い辺は x（4）。
    当たりは見た目と別に Luau（FukuokaAreas の nakasuYatai）が台の箱だけ作る（高さ 1.4・ジャンプでこえられる）。いす・屋根・ちょうちんは見た目だけ。
    屋根の下のはしは 5.0（キャラクターの頭（約 5）にかからない）。のれんの字は Luau の看板（ふつうの食べ物の名前だけ・店の名前なし）。
    夜の灯り: Night_Prop_<種類>（台のおくの板・あたたかい色）と Night_Lantern_Prop_<種類>（ちょうちん・赤だいだい）。昼は見えない（WorldClockService）"""
    m = P("Prop_%s" % kind)
    wood, dark, light = (150, 110, 76), (104, 76, 54), (204, 168, 124)
    roof = (200, 64, 54) if kind == "yatai_a" else (70, 112, 176)
    box(m, -2.0, 2.0, 0.0, 1.25, -0.5, 0.9, wood, top=dark)  # 台の下（板の箱）
    box(m, -2.1, 2.1, 1.25, 1.4, -0.85, 0.95, light)  # 台の上の板（客の側に少し出す）
    for x in (-1.0, 1.0):  # 板のすじ（台の前の面）
        m.poly([(x - 0.04, 0.1, -0.51), (x + 0.04, 0.1, -0.51), (x + 0.04, 1.2, -0.51), (x - 0.04, 1.2, -0.51)], dark, (0, 0, -1))
    box(m, -1.9, 1.9, 1.4, 1.95, 0.55, 0.9, dark, top=wood)  # おくの棚
    for x, r in ((-1.2, 0.3), (-0.3, 0.26), (0.8, 0.34)):  # なべ
        cyl(m, x, 0.15, 1.4, 1.78, r, (196, 198, 204), seg=6)
    for sx in (-1.95, 1.95):  # 柱
        for sz in (-0.75, 0.85):
            cbox(m, sx, sz, 0.12, 0.12, 1.4, 5.0, dark)
    gable(m, 0, 0.05, 5.0, 4.6, 2.7, 0.55, roof, ridge="x", wall=roof)
    for x in (-1.2, 0.0, 1.2):  # 客のいす
        cyl(m, x, -1.4, 0.0, 0.72, 0.26, wood, seg=6, top=(170, 64, 52))
    for sx in (-2.08, 2.08):  # 車輪（横の面）
        rod(m, (sx, 0.45, 0.25), (sx + (0.08 if sx > 0 else -0.08), 0.45, 0.25), 0.45, (60, 50, 44), seg=8)
    cyl(m, 2.2, -1.25, 4.3, 4.45, 0.16, (40, 40, 44), seg=6)  # ちょうちんの上のふた
    sphere(m, 2.2, 3.95, -1.25, 0.36, 0.42, 0.36, (226, 62, 48), seg=7, rings=4)  # ちょうちん
    glow = P("Night_Prop_%s" % kind)
    glow.poly([(-1.85, 1.95, 0.88), (1.85, 1.95, 0.88), (1.85, 3.8, 0.88), (-1.85, 3.8, 0.88)], (255, 255, 255), (0, 0, -1))
    red = P("Night_Lantern_Prop_%s" % kind)
    sphere(red, 2.2, 3.95, -1.25, 0.39, 0.45, 0.39, (255, 255, 255), seg=7, rings=4)
    return [m, glow, red]


def prop_rail_river():
    """川ぞいの低い手すり（長さ 2・x の向き）。石の柱と 2 本の手すり。見た目だけ"""
    m = P("Prop_rail_river")
    stone, bar = (182, 178, 168), (84, 74, 66)
    for x in (-0.95, 0.95):
        cbox(m, x, 0, 0.2, 0.2, 0.0, 1.05, stone, top=(200, 196, 186))
    rod(m, (-1.0, 0.95, 0), (1.0, 0.95, 0), 0.05, bar, seg=5)
    rod(m, (-1.0, 0.55, 0), (1.0, 0.55, 0), 0.04, bar, seg=5)
    return [m]


def prop_river_glow():
    """夜の川面に映る灯りのすじ（Night_ だけ・昼は見えない）。水面（-0.8）のすぐ上。前（-z）が屋台の側"""
    m = P("Night_Prop_river_glow")
    for (x, z0, z1, w) in ((-1.2, -0.4, 1.6, 0.22), (-0.3, -1.4, 0.9, 0.3), (0.6, -0.8, 1.9, 0.18), (1.3, -1.6, -0.1, 0.24), (0.2, 1.4, 2.6, 0.16)):
        m.poly([(x - w, -0.62, z0), (x + w, -0.62, z0), (x + w * 0.6, -0.62, z1), (x - w * 0.6, -0.62, z1)], (255, 255, 255), (0, 1, 0))
    return [m]


def prop_willow():
    """柳（TOWN-009 大濠。実物の池の島の 1 つに柳がならぶ）。幹だけぶつかる（PROPS.SOLID の ^Prop_）。
    たれた葉は Season_Willow_Prop_willow（白に近い色・柳の季節の色 Config.WORLD_CLOCK.SEASON_TINTS.*.Willow がかかる。もみじの色だと秋に赤くなってしまう）。葉のすそは高さ 4.1（池のふちに置くので、歩く所の上にはかかりにくい）"""
    trunk, leaves = P("Prop_willow"), P("Season_Willow_Prop_willow")
    frustum(trunk, 0, 0, 0.0, 4.6, 0.2, 0.12, TRUNK, seg=5)
    rod(trunk, (0, 4.0, 0), (0.5, 5.1, 0.2), 0.07, TRUNK, seg=4)
    rod(trunk, (0, 4.2, 0), (-0.45, 5.2, -0.25), 0.07, TRUNK, seg=4)
    sphere(leaves, 0.1, 5.8, 0, 1.25, 0.55, 1.2, LEAF, seg=8, rings=4, jitter=0.1, seed=11)
    sphere(leaves, -0.35, 5.55, 0.3, 0.8, 0.4, 0.8, LEAF, seg=6, rings=3, jitter=0.1, seed=12)
    import math as _m
    import random as _r
    rnd = _r.Random(7)
    for i in range(24):  # たれた枝（細長い帯を、まわりにすだれのように。すその高さを 1 本ずつ変える）
        a = 2 * _m.pi * i / 24 + rnd.uniform(-0.08, 0.08)
        ca, sa = _m.cos(a), _m.sin(a)
        tx, tz = -sa, ca  # 帯の横の向き
        r0, r1 = 0.95 + rnd.uniform(0, 0.2), 1.5 + rnd.uniform(0, 0.3)
        y0, y1 = 5.65, 4.1 + rnd.uniform(0, 0.55)
        w0, w1 = 0.2, 0.07
        top_a, top_b = (ca * r0 - tx * w0, y0, sa * r0 - tz * w0), (ca * r0 + tx * w0, y0, sa * r0 + tz * w0)
        bot_a, bot_b = (ca * r1 - tx * w1, y1, sa * r1 - tz * w1), (ca * r1 + tx * w1, y1, sa * r1 + tz * w1)
        c = shade(LEAF, 0.9 + 0.1 * (i % 2))
        leaves.poly([top_a, top_b, bot_b, bot_a], c, (ca, 0, sa))
        leaves.poly([top_a, top_b, bot_b, bot_a], shade(c, 0.85), (-ca, 0, -sa))
    return [trunk, leaves]


def prop_boat_row():
    """手こぎのボート（TOWN-009 大濠）。長さ 4.5（z の向き・へさき = -z）。水面（-0.8）にうかぶ高さで作る（大きさの倍率をかけると高さもずれるので、形そのものをこの大きさにした）。見た目だけ"""
    m = P("Prop_boat_row")
    hull, stripe, inner, wood = (244, 242, 232), (64, 132, 196), (200, 190, 168), (150, 110, 76)
    k = 1.5
    outline = [(x * k, z * k) for x, z in ((0, -1.55), (0.55, -1.0), (0.62, 0.2), (0.55, 1.35), (-0.55, 1.35), (-0.62, 0.2), (-0.55, -1.0))]
    n = len(outline)
    for i in range(n):  # 外がわの壁（上は開けて、中が見えるように）
        a, b = outline[i], outline[(i + 1) % n]
        out = ((a[0] + b[0]) / 2, 0, (a[1] + b[1]) / 2)
        m.poly([(a[0], -1.0, a[1]), (b[0], -1.0, b[1]), (b[0], -0.62, b[1]), (a[0], -0.62, a[1])], hull, out)
        m.poly([(a[0], -0.62, a[1]), (b[0], -0.62, b[1]), (b[0], -0.5, b[1]), (a[0], -0.5, a[1])], stripe, out)
        m.poly([(a[0], -0.5, a[1]), (b[0], -0.5, b[1]), (b[0], -0.66, b[1]), (a[0], -0.66, a[1])], inner, (-out[0], 0, -out[2]))  # 内がわ
    m.poly([(x, -0.66, z) for x, z in outline], inner, (0, 1, 0))  # 底（中から見える面）
    for z in (-0.75, 0.68):  # こしかけの板
        box(m, -0.82, 0.82, -0.62, -0.55, z - 0.2, z + 0.2, wood)
    for s in (-1, 1):  # オール
        rod(m, (s * 0.85, -0.5, 0.0), (s * 2.3, -0.82, 0.8), 0.05, wood, seg=4)
    return [m]


def prop_palm_b():
    """少し曲がったヤシ（TOWN-009 百道。浜のうしろの板の道ぞい）。見た目だけ（葉と幹が 1 つのメッシュなので、PROPS.SOLID に入れると
    Box の当たりが葉の幅まで広がる＝Codex の指摘 PR #80。幹だけぶつけるなら、葉を別のメッシュに分けてから）。葉は一年中緑（季節の色はかけない）。
    葉の下のはしは高さ約 5.2（頭にかからない）"""
    m = P("Prop_palm_b")
    bark, leaf = (170, 140, 100), (70, 160, 90)
    pts = [(0, 0.0, 0), (0.12, 1.6, 0.05), (0.35, 3.2, 0.1), (0.7, 4.7, 0.15), (1.1, 5.9, 0.2)]
    for i in range(len(pts) - 1):
        rod(m, pts[i], pts[i + 1], 0.2 - 0.025 * i, bark, seg=6)
    top = pts[-1]
    import math as _m
    for k in range(7):  # たれた葉（細長い板・両面）
        a = 2 * _m.pi * k / 7 + 0.3
        ca, sa = _m.cos(a), _m.sin(a)
        tx, tz = -sa, ca
        tip = (top[0] + ca * 2.3, top[1] - 0.75, top[2] + sa * 2.3)
        mid = (top[0] + ca * 1.2, top[1] + 0.15, top[2] + sa * 1.2)
        w = 0.32
        quad = [(top[0] - tx * 0.08, top[1], top[2] - tz * 0.08), (top[0] + tx * 0.08, top[1], top[2] + tz * 0.08),
                (mid[0] + tx * w, mid[1], mid[2] + tz * w), (mid[0] - tx * w, mid[1], mid[2] - tz * w)]
        quad2 = [(mid[0] - tx * w, mid[1], mid[2] - tz * w), (mid[0] + tx * w, mid[1], mid[2] + tz * w), (tip[0], tip[1], tip[2]), (tip[0] - tx * 0.02, tip[1], tip[2] - tz * 0.02)]
        for q in (quad, quad2):
            m.poly(q, leaf, (0, 1, 0))
            m.poly(q, shade(leaf, 0.8), (0, -1, 0))
    sphere(m, top[0], top[1] - 0.15, top[2], 0.28, 0.25, 0.28, (120, 96, 60), seg=6, rings=3)  # 実
    return [m]


def prop_moon_band():
    """夜の海に映る月の光の帯（TOWN-009 百道・Night_ だけ・昼は見えない）。前（-z）が沖。水面（-0.8）のすぐ上。青白い色は NightColor"""
    m = P("Night_Prop_moon_band")
    import random as _r
    rnd = _r.Random(3)
    z = -5.0
    while z < 5.0:
        w = 0.45 + rnd.uniform(-0.2, 0.25)
        x = rnd.uniform(-0.5, 0.5)
        l = rnd.uniform(0.5, 1.1)
        m.poly([(x - w, -0.62, z), (x + w, -0.62, z), (x + w * 0.7, -0.62, z + l), (x - w * 0.7, -0.62, z + l)], (255, 255, 255), (0, 1, 0))
        z += l + rnd.uniform(0.25, 0.6)
    return [m]


def prop_shop(kind):
    """太宰府の参道の古い木の店（TOWN-009 太宰府）。前（-z）= 参道の側。間口 5（x）・奥行き 4.5（z -2.25〜2.25）。入れない店先だけ（戸はない）。
    1 階: 木の柱・上に格子・店先の台に串だんごと焼き餅の形（字より大きい形・Grok の講評）。のれんは店ごとの色（shop_a = あい色・shop_b = かき色）で字なし。
    2 階: 低い白い壁と、こい灰の瓦の屋根。当たりは Luau の箱（FukuokaAreas の dazaifuShops）。名前・ロゴなし"""
    m = P("Prop_%s" % kind)
    wood, dark, white, roof = (132, 96, 64), (88, 62, 44), (238, 232, 218), (78, 76, 82)
    noren = (52, 68, 120) if kind == "shop_a" else (206, 110, 60)
    box(m, -2.5, 2.5, 0.0, 3.2, -1.6, 2.25, wood, top=dark)  # 1 階の本体（前は -1.6 まで）
    box(m, -2.5, 2.5, 3.2, 4.6, -1.0, 2.25, white)  # 2 階の低い壁
    for x in (-1.6, 0.0, 1.6):  # 2 階の格子窓
        box(m, x - 0.55, x + 0.55, 3.45, 4.3, -1.03, -1.0, dark)
        for k in range(4):
            m.poly([(x - 0.5 + k * 0.33, 3.45, -1.04), (x - 0.46 + k * 0.33, 3.45, -1.04), (x - 0.46 + k * 0.33, 4.3, -1.04), (x - 0.5 + k * 0.33, 4.3, -1.04)], wood, (0, 0, -1))
    gable(m, 0, 0.6, 4.6, 5.6, 4.4, 1.1, roof, ridge="x", wall=white, thick=0.15)  # 瓦の色の屋根
    box(m, -2.7, 2.7, 3.0, 3.2, -2.3, -1.6, roof)  # 1 階のひさし
    for x in (-2.4, 2.4):  # 店先の柱
        cbox(m, x, -1.65, 0.18, 0.18, 0.0, 3.0, dark)
    box(m, -2.0, 2.0, 0.0, 0.95, -2.2, -1.6, wood, top=(170, 128, 86))  # 店先の台
    for i in range(3):  # 串だんご（大きめの玉 3 つ。角ばった玉にして三角形をおさえる）
        x = -1.6 + i * 0.5
        rod(m, (x, 0.95, -1.9), (x, 1.9, -1.9), 0.03, (220, 200, 160), seg=3)
        for j, c in enumerate(((246, 238, 226), (236, 150, 170), (150, 196, 120))):
            y = 1.2 + j * 0.28
            box(m, x - 0.13, x + 0.13, y - 0.12, y + 0.12, -2.03, -1.77, c, yaw=45)
    for i in range(2):  # 焼き餅（平たい丸・大きめ）
        cyl(m, 0.5 + i * 0.75, -1.9, 0.95, 1.07, 0.3, (226, 196, 146), seg=6, top=(190, 140, 80))
    for k in range(3):  # のれん（3 枚・字なし）
        x0 = -1.5 + k * 1.02
        m.poly([(x0, 2.1, -1.66), (x0 + 0.96, 2.1, -1.66), (x0 + 0.96, 3.0, -1.66), (x0, 3.0, -1.66)], noren, (0, 0, -1))
    return [m]


def prop_plum():
    """梅の木（TOWN-009 太宰府）。枝の曲がった低い木。花と葉は Season_Plum_Prop_plum（白に近い色・うめの季節の色 Config.WORLD_CLOCK.SEASON_TINTS.*.Plum
    がかかり、冬（2 月ごろ）に桃色と白の花）。幹だけぶつかる（^Prop_plum$・まっすぐな幹だけのメッシュ。横の枝は花のメッシュ）。花の下のはしは高さ約 4.6"""
    trunk, flowers = P("Prop_plum"), P("Season_Plum_Prop_plum")
    pts = [(0, 0.0, 0), (0.25, 1.6, 0.1), (-0.15, 3.0, 0.2), (0.3, 4.2, 0.0)]
    for i in range(len(pts) - 1):
        rod(trunk, pts[i], pts[i + 1], 0.2 - 0.04 * i, (96, 70, 54), seg=5)
    # 横に広がる枝は、花と同じ見た目だけのメッシュに入れる（幹のメッシュに入れると、Box の当たりが枝の幅まで広がる＝百道のヤシで Codex に指摘された）
    for b in (((0.25, 1.6, 0.1), (1.0, 5.0, 0.4)), ((-0.15, 3.0, 0.2), (-1.0, 5.1, -0.2)), ((0.3, 4.2, 0.0), (0.3, 5.6, -0.5))):
        rod(flowers, b[0], b[1], 0.08, (120, 92, 72), seg=4)
    for (x, y, z, r, sd) in ((1.0, 5.3, 0.4, 1.3, 1), (-1.0, 5.35, -0.2, 1.3, 2), (0.3, 5.9, -0.5, 1.35, 3)):
        sphere(flowers, x, y, z, r, r * 0.6, r, LEAF, seg=6, rings=3, jitter=0.12, seed=sd)
    return [trunk, flowers]


def prop_bush():
    """山はだのしげみ（TOWN-009 宝満山）。原点 = 当たりの壁の面・前（-z）= 山の外の向き。半分は壁の中にうまる。
    外へ出るのは 0.9 まで（めりこんで見えにくいように）。一年中緑・見た目だけ（当たりなし）"""
    m = P("Prop_bush")
    sphere(m, -0.45, 0.0, 0.0, 0.95, 0.75, 0.8, (74, 128, 72), seg=5, rings=3, jitter=0.1, seed=21)
    sphere(m, 0.65, 0.2, 0.05, 0.8, 0.6, 0.7, (92, 146, 80), seg=5, rings=3, jitter=0.1, seed=22)
    return [m]


BUILD = [("tree_a", lambda: prop_tree("tree_a")), ("tree_b", lambda: prop_tree("tree_b")), ("tree_c", lambda: prop_tree("tree_c")),
         ("vending", prop_vending), ("bicycle", prop_bicycle), ("busstop", prop_busstop), ("guardrail", prop_guardrail), ("manhole", prop_manhole),
         ("yatai_a", lambda: prop_yatai("yatai_a")), ("yatai_b", lambda: prop_yatai("yatai_b")), ("rail_river", prop_rail_river), ("river_glow", prop_river_glow),
         ("willow", prop_willow), ("boat_row", prop_boat_row),
         ("palm_b", prop_palm_b), ("moon_band", prop_moon_band),
         ("shop_a", lambda: prop_shop("shop_a")), ("shop_b", lambda: prop_shop("shop_b")), ("plum", prop_plum),
         ("bush", prop_bush)]


def run():
    scene = bpy.data.scenes.get("FukuokaTown") or bpy.context.scene
    old = bpy.data.collections.get("TOWN_Props")
    if old:
        for o in list(old.objects):
            me = o.data
            bpy.data.objects.remove(o, do_unlink=True)
            if me and me.users == 0:
                bpy.data.meshes.remove(me)
        bpy.data.collections.remove(old)
    coll = bpy.data.collections.new("TOWN_Props")
    scene.collection.children.link(coll)
    meta = {}
    for kind, fn in BUILD:
        accs = fn()
        made = []
        for a in accs:
            made += emit(a, coll)
        tris = sum(t for _, t in made)
        assert tris <= TRI_MAX, (kind, tris)
        # 名前の末尾の "_1"（かたまりの番号）を外す
        for (name, _) in made:
            o = bpy.data.objects[name]
            o.name = name[:-2] if name.endswith("_1") else name
        meta[kind] = {"tris": tris, "meshes": [n[:-2] if n.endswith("_1") else n for n, _ in made]}
    mk = Acc("Origin_Marker")
    mk.ao = False
    box(mk, -0.1, 0.1, -0.1, 0.1, -0.1, 0.1, (255, 0, 255), bottom=True)
    marker = emit(mk, coll)
    bpy.data.objects[marker[0][0]].name = "Origin_Marker_Props"
    window = bpy.context.window
    prev = window.scene
    window.scene = scene
    try:
        bpy.ops.object.select_all(action="DESELECT")
        for o in coll.objects:
            o.select_set(True)
        bpy.context.view_layer.objects.active = coll.objects[0]
        bpy.ops.export_scene.fbx(
            filepath=OUT, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
            global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
            mesh_smooth_type="FACE", use_mesh_modifiers=False, colors_type="SRGB", add_leaf_bones=False, bake_anim=False, path_mode="STRIP",
        )
    finally:
        window.scene = prev
    json.dump({"_comment": "TOWN-009: くり返し部品の種類ごとの三角形の数とメッシュの名前（build_town_props.py が書く）", "kinds": meta},
              open(META, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    return meta


PROPS_META = run()
for k, v in PROPS_META.items():
    print(k, v)
print("exported", OUT, os.path.getsize(OUT))
