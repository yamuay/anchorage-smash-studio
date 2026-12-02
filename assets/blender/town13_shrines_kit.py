"""TOWN-033: 1/13 の新しい街の「博多の寺社」の見た目の部品（櫛田神社・筥崎宮・住吉神社・楽水園・東長寺）。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/town13_shrines_kit.py -- <出力フォルダ> [preview]
    （クラウドでは pip の bpy 5.3.0 で: python3 -c "import bpy, runpy, sys; sys.argv = ['x', '--', '<出力>']; runpy.run_path('assets/blender/town13_shrines_kit.py', run_name='__main__')"）
出力: t13j_*.fbx・town13_shrines_kit.json（三角形・大きさ・基準点・閉じた形か）・preview の絵（preview を付けたとき）。

- 道具（Mesh・hip_roof・extrude・lathe・blob・書き出し・絵）は assets/blender/town13_hakata_kit.py を読んで使う（あちらのファイルは直さない。
  import しても、あちらは何も書き出さない）。画像も、上げてある「hakata」の組（CELLS）だけを使う。新しい画像は作らない
- 向き: どれも正面 = -Y・基準点 = 足もとのまん中・単位は studs。置く場所と向きは src/server/Town13Shrines.luau の SITES と同じ
- t13j_kushida は、今の t13h_shrine（お祭りの神社の拝殿と本殿）と同じ基準点・外わくの中で作る。拝殿は同じ形、本殿を
  「3 つならんだ流造（ながれづくり）」に作り直した。TOWN-019 が build_town13.luau の t13h_shrine の行を、この FBX に差しかえる
- 形は、それぞれの寺社の「よくある形・公開されている建物の様式と大きさの比」から自分で作ったもの:
  筥崎宮 = 石の一の鳥居（柱が 3 つの石をつないだ形・笠木と島木が 1 本の石で反りなし・貫が柱の外へ出ない）、屋根が大きく張り出した
  朱の楼門（三間一戸・入母屋）、切妻の拝殿と横に長い流造の本殿。住吉神社 = 住吉造（妻入り・まっすぐな切妻・朱の柱と白い壁・
  千木と鰹木・縁なし）と入母屋の拝殿・石の鳥居。楽水園 = 博多塀（石と瓦を練りこんだ土べい）にかこまれた池の庭・薬医門・茶室。
  東長寺 = 入母屋の大きな本堂と向拝・朱の山門（五重の塔は前の PR #161 の pagoda_b のまま）
- **寺社の印は写さない**: 紋・お札・額や看板の字・仏像・特ちょうのある飾りは作らない（額は字のない板・本堂の中は見えない）。
  実在の名前はファイルと説明の中だけで、ゲームの中の見える字には使わない
- 子どもの目の高さで形がわかる大きさだけ作る。細かい所は画像（瓦・朱の格子・石・白かべ）で見せる
- 木の葉 t13j_crown は画像なしの玉（色はコードが付ける・bare）。幹はコードの箱
"""
import importlib.util
import json
import math
import os
import sys

import bpy  # noqa: I001（pip の bpy は、bmesh より先に読む）
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location("town13_hakata_kit", os.path.join(HERE, "town13_hakata_kit.py"))
H = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(H)
Mesh, gable_prof, shide = H.Mesh, H.gable_prof, H.shide

# 三角形の上限（コーディネーターの割り当て: このスレッドで足してよいのは正味 約 4,000）。台本の数で確かめる
TRI_LIMIT = {
    "t13j_kushida": 1404,  # 今の t13h_shrine と同じか少なく（差しかえなので、ふやさない）
    "t13j_hako_torii": 260, "t13j_hako_romon": 650, "t13j_hako_shaden": 420,
    "t13j_sumi_shaden": 560, "t13j_sumi_torii": 140,
    "t13j_rakusui": 600,
    "t13j_tocho_hondo": 560, "t13j_tocho_sanmon": 300,
    "t13j_crown": 50,
}


def flow_prof(yf, yr, yb, zf, zr, zb, thick, n=3, sori=0.12):
    """流造の屋根の断面（y-z）。前の軒 yf（低く・遠く）→ 棟 yr → うしろの軒 yb。前の流れが長い。そりつき・閉じた輪"""
    upper = [(yf + (yr - yf) * k / n, zf + (zr - zf) * k / n - sori * math.sin(math.pi * k / n)) for k in range(n + 1)]
    upper += [(yr + (yb - yr) * k / 2, zr + (zb - zr) * k / 2 - sori * 0.5 * math.sin(math.pi * k / 2)) for k in range(1, 3)]
    lower = [(y, z - thick) for y, z in upper]
    loop = list(reversed(lower)) + upper
    area = sum(loop[i][0] * loop[(i + 1) % len(loop)][1] - loop[(i + 1) % len(loop)][0] * loop[i][1] for i in range(len(loop)))
    return loop if area > 0 else list(reversed(loop))


def irimoya(m, cx, cy, a, b, r, h0, h1, thick, gable_w, nx=(2, 1), ny=3, lift=0.4):
    """入母屋の屋根: そりのある寄棟 + 上の妻の三角（白）と朱の破風・棟・鬼瓦。r = 棟の長さの半分"""
    m.hip_roof(cx, cy, a, b, r, h0, h1, thick, "tile", "eave", "steel", nx=nx, ny=ny, lift=lift)
    gz0 = h0 + (h1 - h0) * 0.55
    for x in (cx - r, cx + r):
        s = 1 if x > cx else -1
        m.hexa([(x, cy - gable_w, gz0), (x + s * 0.06, cy - gable_w, gz0), (x + s * 0.06, cy + gable_w, gz0), (x, cy + gable_w, gz0),
                (x, cy - 0.05, h1 + 0.4), (x + s * 0.06, cy - 0.05, h1 + 0.4), (x + s * 0.06, cy + 0.05, h1 + 0.4), (x, cy + 0.05, h1 + 0.4)], "white")
    m.box(cx - r - 0.3, cx + r + 0.3, cy - 0.2, cy + 0.2, h1 - 0.05, h1 + 0.4, "steel")  # 棟
    for x in (cx - r - 0.35, cx + r + 0.35):  # 鬼瓦
        m.box(x - 0.2, x + 0.2, cy - 0.3, cy + 0.3, h1 - 0.1, h1 + 0.6, "steel")


# ======================= 櫛田神社 t13j_kushida（t13h_shrine の差しかえ） =======================
# 街の表: 拝殿 w 5 × d 8（中心 x -113.5）・本殿 w 7 × d 10（中心 x -121.5）・基準点 x -117.5・turn 90（正面 = 鳥居の側）。
# Blender の y = -(街の x + 117.5)・Blender の x = 街の z - 26。外わくは今の t13h_shrine（x ±6.4・y -8.33〜8.8・高さ 7.771）の中
def make_kushida():
    m = Mesh("t13j_kushida")
    hy0, hy1, hx = -6.5, -1.5, 4.0
    hc = (hy0 + hy1) / 2
    # ---- 拝殿（今の t13h_shrine と同じ形: 石の基だん・縁・朱の柱・白いかべ・入母屋・唐破風の向拝・鈴・しめなわ） ----
    m.box(-hx - 0.6, hx + 0.6, hy0 - 0.6, hy1 + 0.6, 0.0, 0.5, "paving")
    m.box(-hx - 0.3, hx + 0.3, hy0 - 0.3, hy1 + 0.3, 0.5, 0.7, "red_plain", "ochre_plain")
    m.box(-hx + 0.2, hx - 0.2, hy0 + 0.6, hy1 - 0.2, 0.7, 3.6, "tera", "white", "paving")
    m.box(-hx + 0.6, hx - 0.6, hy0 + 0.55, hy0 + 0.62, 0.8, 2.9, "steel")
    for x in (-hx + 0.2, -1.4, 1.4, hx - 0.2):
        m.cyl(x, hy0 + 0.3, 0.2, 0.7, 3.6, "red", "red", 6)
    m.box(-hx, hx, hy0 + 0.1, hy1, 3.3, 3.6, "red_plain")
    irimoya(m, 0, hc, hx + 1.3, 2.5 + 1.2, 1.6, 3.4, 5.1, 0.3, 1.05, lift=0.35)
    ky0, ky1 = hy0 - 1.5, hy0 + 0.4
    for x in (-1.5, 1.5):
        m.cyl(x, ky0 + 0.2, 0.16, 0.0, 3.25, "red", "red", 6)
    prof = []
    for k in range(9):  # 唐破風（まん中が丸く上がり、両はしが反り上がる）
        u = -1 + 2 * k / 8
        prof.append((2.1 * u, 3.45 + 0.55 * math.cos(u * math.pi / 2) ** 2 + 0.12 * u ** 6))
    prof = prof + [(x, z - 0.25) for x, z in reversed(prof)]
    m.extrude_y(prof, ky0 - 0.1, ky1, "tile", "red_plain")
    m.box(-1.7, 1.7, ky0 + 0.1, ky0 + 0.3, 3.0, 3.25, "red_plain")
    m.box(-0.18, 0.18, ky0 - 0.12, ky0 - 0.04, 3.55, 3.85, "gold")
    m.blob(0, ky0 + 0.5, 2.85, 0.22, 0.22, 0.22, "gold", 6, 3)  # 鈴と鈴の緒
    m.bar((0, ky0 + 0.5, 2.65), (0, ky0 + 0.5, 1.0), 0.09, 0.09, "red_plain")
    m.box(-1.0, 1.0, hy0 - 0.95, hy0 - 0.35, 0.5, 1.25, "ochre_plain", "steel")  # さいせん箱（字なし）
    for k in range(3):
        m.box(-1.7, 1.7, hy0 - 0.6 - 0.41 * (k + 1), hy0 - 0.6 - 0.41 * k + 0.02, 0.0, 0.5 * (3 - k) / 3 + 0.02, "paving")
    pts = m.rope((-hx + 0.3, hy0 + 0.05, 3.1), (hx - 0.3, hy0 + 0.05, 3.1), 0.35, 0.26, "cream", 4)
    for p in pts[1:-1]:
        shide(m, p.x, p.y - 0.15, p.z - 0.1, 0.9)
    # 幣殿（拝殿と本殿をつなぐ）
    m.box(-1.4, 1.4, hy1, 1.0, 0.5, 2.9, "white", "steel", "paving")
    m.extrude_x([(y + (hy1 + 1.0) / 2, z) for y, z in gable_prof(1.7, 2.8, 3.5, 0.18, 2, 0.05)], -1.6, 1.6, "tile", "steel")
    # ---- 本殿: 高い石の基だん・朱の縁と高欄・3 つならんだ流造の社（まん中が少し大きい） ----
    by0, by1, bx = 0.6, 7.9, 5.6
    m.box(-bx - 0.2, bx + 0.2, by0 - 0.2, by1 + 0.2, 0.0, 0.7, "paving")
    m.box(-bx, bx, by0, by1, 0.7, 1.0, "red_plain", "ochre_plain")
    m.bar((-bx + 0.1, by0 + 0.1, 1.5), (bx - 0.1, by0 + 0.1, 1.5), 0.1, 0.1, "red_plain")  # 正面の高欄
    for x in (-bx + 0.1, -1.75, 1.75, bx - 0.1):
        m.box(x - 0.07, x + 0.07, by0 + 0.03, by0 + 0.17, 1.0, 1.6, "red_plain")
    for cx, w, s in ((-3.75, 1.45, 0.92), (0.0, 1.65, 1.0), (3.75, 1.45, 0.92)):
        yb0, yb1 = 3.0, 6.9  # 身舎（もや）の前とうしろ
        m.box(cx - w + 0.15, cx + w - 0.15, yb0, yb1, 1.0, 1.0 + 2.6 * s, "tera", "white", "paving")
        m.box(cx - 0.55 * s, cx + 0.55 * s, yb0 - 0.05, yb0, 1.1, 1.0 + 2.1 * s, "steel", None, None, "gold")  # とびら（金のふち）
        for x in (cx - w + 0.3, cx + w - 0.3):  # 向拝の朱の柱（流れた屋根の下）
            m.box(x - 0.11, x + 0.11, 1.35, 1.57, 1.0, 1.0 + 2.05 * s, "red_plain")
        m.box(cx - w + 0.2, cx + w - 0.2, 1.3, 1.62, 1.0 + 2.0 * s, 1.0 + 2.2 * s, "red_plain")  # 向拝の梁
        zr = 1.0 + 3.95 * s
        m.extrude_x(flow_prof(0.95, 5.0, 7.55, 1.0 + 2.35 * s, zr, 1.0 + 2.75 * s, 0.24), cx - w - 0.18, cx + w + 0.18, "tile", "eave")
        m.box(cx - w - 0.1, cx + w + 0.1, 4.85, 5.15, zr - 0.08, zr + 0.22, "steel")  # 棟
        for k in range(3):  # 本殿の前の木の階段
            m.box(cx - 0.6, cx + 0.6, 1.5 + 0.5 * k, 2.0 + 0.5 * k, 1.0, 1.0 + 0.25 * (k + 1), "ochre_plain")
    return m.done()


# ======================= 筥崎宮 =======================
def make_hako_torii():
    """一の鳥居（石）: 柱は 3 つの石をつないだ形（つなぎ目の輪）・笠木と島木が 1 本の太い石で反りなし・はしはまっすぐ切る・
    貫は柱の外へ出ない・額束（字なし）。柱のあいだ 5.2・高さ 5.6。くぐる向き = Y"""
    m = Mesh("t13j_hako_torii")
    w, h = 5.2, 5.6
    for x in (-w / 2, w / 2):
        m.box(x - 0.6, x + 0.6, -0.6, 0.6, 0.0, 0.3, "paving")  # 台石
        m.cyl(x, 0, 0.42, 0.3, h, "metal", "metal", 6, r1=0.36)  # 柱（上が細い）
        for z in (2.05, 3.8):  # 石のつなぎ目
            m.cyl(x, 0, 0.46, z - 0.08, z + 0.08, "paving", "paving", 6)
    m.box(-w / 2 - 1.05, w / 2 + 1.05, -0.42, 0.42, h, h + 0.55, "metal")  # 島木と笠木が 1 本の石
    m.box(-w / 2 - 1.15, w / 2 + 1.15, -0.5, 0.5, h + 0.55, h + 0.9, "metal", "paving")
    m.box(-w / 2 + 0.3, w / 2 - 0.3, -0.28, 0.28, 4.1, 4.55, "metal")  # 貫（柱の中だけ）
    m.box(-0.28, 0.28, -0.22, 0.22, 4.55, h, "metal")  # 額束
    m.box(-0.55, 0.55, -0.3, 0.3, 4.65, h - 0.1, "paving", None, None, "steel")  # 額（字なし）
    return m.done()


def make_hako_romon():
    """楼門（朱・三間一戸）: 下は柱の並びとまん中の通り道、上は高欄のある縁と白いかべ、大きく張り出した入母屋の屋根。
    外わく x ±5.5（屋根）・本体 x ±3.4・y ±1.8。額は字のない板"""
    m = Mesh("t13j_hako_romon")
    m.box(-3.9, 3.9, -2.2, 2.2, 0.0, 0.3, "paving")
    for x in (-3.0, -1.0, 1.0, 3.0):  # 正面とうしろの朱の柱
        m.cyl(x, -1.5, 0.2, 0.3, 3.1, "red", "red", 6)
        m.box(x - 0.17, x + 0.17, 1.33, 1.67, 0.3, 3.1, "red_plain")
    for x0, x1 in ((-3.0, -1.0), (1.0, 3.0)):  # 左右の間のかべ（朱のわくと白）・とびらの通り道はまん中
        m.box(x0 + 0.15, x1 - 0.15, -0.15, 0.15, 0.3, 2.7, "tera", "white")
    m.box(-3.25, 3.25, -1.75, 1.75, 2.75, 3.1, "red_plain")  # 柱の上の梁
    m.box(-3.75, 3.75, -2.15, 2.15, 3.1, 3.38, "red_plain", "ochre_plain")  # 2 階の縁
    for y in (-2.05, 2.05):  # 高欄
        m.bar((-3.65, y, 3.85), (3.65, y, 3.85), 0.1, 0.1, "red_plain")
    for x in (-3.65, 3.65):
        m.bar((x, -2.05, 3.85), (x, 2.05, 3.85), 0.1, 0.1, "red_plain")
    m.box(-2.9, 2.9, -1.3, 1.3, 3.38, 5.25, "tera", "white")  # 2 階のかべ
    m.box(-0.65, 0.65, -1.38, -1.3, 4.0, 4.9, "steel", None, None, "gold")  # 額（字なし）
    irimoya(m, 0, 0, 5.5, 3.7, 2.2, 4.75, 7.3, 0.36, 1.25, lift=0.55)
    return m.done()


def make_hako_shaden():
    """拝殿（切妻・正面 4 本の朱の柱）と、そのうしろに横に長い流造の本殿。幣殿でつなぐ"""
    m = Mesh("t13j_hako_shaden")
    m.box(-4.6, 4.6, -4.8, -0.2, 0.0, 0.45, "paving")
    m.box(-4.0, 4.0, -4.2, -0.6, 0.45, 3.0, "tera", "white", "paving")
    for x in (-3.9, -1.3, 1.3, 3.9):
        m.box(x - 0.17, x + 0.17, -4.5, -4.16, 0.45, 3.0, "red_plain")
    m.box(-4.1, 4.1, -4.55, -4.1, 2.75, 3.0, "red_plain")
    m.extrude_x([(y - 2.4, z) for y, z in gable_prof(2.9, 2.85, 4.55, 0.25, 3, 0.15)], -4.7, 4.7, "tile", "eave")
    m.box(-4.8, 4.8, -2.58, -2.22, 4.4, 4.75, "steel")
    for k in range(2):
        m.box(-1.4, 1.4, -5.3 + 0.45 * k, -4.8 + 0.45 * k, 0.0, 0.22 * (k + 1), "paving")
    m.box(-1.2, 1.2, -0.6, 1.3, 0.45, 2.6, "white", "steel", "paving")  # 幣殿
    m.box(-1.4, 1.4, -0.7, 1.4, 2.6, 2.9, "tile", "tile", "eave")
    # 本殿（九間社流造ふう）: 高い基だん・朱の縁・横に長い身舎・前に長く流れる屋根
    m.box(-5.9, 5.9, 1.1, 4.7, 0.0, 0.75, "paving")
    m.box(-5.6, 5.6, 1.3, 4.5, 0.75, 1.0, "red_plain", "ochre_plain")
    m.box(-5.3, 5.3, 2.4, 4.3, 1.0, 3.3, "tera", "white", "paving")
    for x in (-5.0, -2.5, 0.0, 2.5, 5.0):
        m.box(x - 0.1, x + 0.1, 1.45, 1.65, 1.0, 2.75, "red_plain")
    m.extrude_x(flow_prof(1.25, 3.45, 4.9, 2.7, 4.4, 3.05, 0.24), -5.75, 5.75, "tile", "eave")
    m.box(-5.8, 5.8, 3.3, 3.6, 4.28, 4.58, "steel")
    return m.done()


# ======================= 住吉神社 =======================
def make_sumi_shaden():
    """入母屋の拝殿（前）と住吉造の本殿（うしろ）。住吉造 = 妻入り（妻の側から入る）・まっすぐな切妻（そりなし）・朱の柱と白い壁・
    前の外陣とうしろの内陣・縁なし・千木（外削ぎ）と鰹木 5 本。本殿のまわりに朱の瑞垣"""
    m = Mesh("t13j_sumi_shaden")
    # 拝殿 y -5.6〜-2.0
    m.box(-3.6, 3.6, -5.9, -1.7, 0.0, 0.45, "paving")
    m.box(-3.0, 3.0, -5.3, -2.3, 0.45, 2.9, "tera", "white", "paving")
    for x in (-3.0, -1.0, 1.0, 3.0):
        m.box(x - 0.16, x + 0.16, -5.55, -5.23, 0.45, 2.9, "red_plain")
    irimoya(m, 0, -3.8, 4.0, 2.55, 1.3, 2.75, 4.55, 0.28, 0.85, nx=(1, 1), ny=2, lift=0.3)
    for k in range(2):
        m.box(-1.3, 1.3, -6.5 + 0.4 * k, -5.9 + 0.4 * k, 0.0, 0.22 * (k + 1), "paving")
    # 本殿 y 0.4〜6.8（妻入り: 正面 = 妻）
    m.box(-2.4, 2.4, 0.0, 7.2, 0.0, 0.4, "paving")
    m.box(-1.75, 1.75, 0.6, 6.6, 0.4, 1.05, "red_plain")  # 床の下（縁はない）
    m.box(-1.6, 1.6, 0.7, 3.4, 1.05, 3.3, "tera", "white")  # 外陣
    m.box(-1.6, 1.6, 3.55, 6.5, 1.05, 3.3, "tera", "white")  # 内陣
    m.box(-0.45, 0.45, 0.62, 0.7, 1.15, 2.7, "steel", None, None, "gold")  # とびら（妻の側）
    for k in range(3):  # 妻の前の木の階段
        m.box(-0.7, 0.7, -0.6 + 0.4 * k, 0.0 + 0.4 * k, 0.4, 0.62 + 0.2 * k, "ochre_plain")
    prof = [(x, z) for x, z in gable_prof(2.15, 3.2, 5.05, 0.24, 2, 0.0)]  # まっすぐな切妻（そりなし）
    m.extrude_y(prof, 0.35, 6.85, "tile", "white")
    m.box(-0.18, 0.18, 0.4, 6.8, 4.95, 5.2, "steel")  # 棟
    for y in (1.1, 2.25, 3.4, 4.55, 5.7):  # 鰹木 5 本
        m.box(-0.38, 0.38, y - 0.13, y + 0.13, 5.18, 5.42, "gold", "gold")
    for y in (0.4, 6.8):  # 千木（両はしで交わる 2 本の板）
        for s in (-1, 1):
            m.bar((s * 1.05, y, 4.15), (-s * 0.55, y, 6.05), 0.14, 0.24, "steel")
    for x0, x1, y0, y1 in ((-2.35, 2.35, 7.55, 7.75), (-2.35, -2.15, -0.9, 7.55), (2.15, 2.35, -0.9, 7.55), (-2.35, -0.9, -0.9, -0.7), (0.9, 2.35, -0.9, -0.7)):
        m.box(x0, x1, y0, y1, 0.0, 1.1, "red_plain")  # 瑞垣（みずがき）
    return m.done()


def make_sumi_torii():
    """石の鳥居（角の柱・反りのある笠木・貫は柱の外へ出る・額束は字なし）。柱のあいだ 4.4・高さ 4.4"""
    m = Mesh("t13j_sumi_torii")
    w, h = 4.4, 4.4
    for x in (-w / 2, w / 2):
        m.tbox(x, 0, 0.62, 0.62, 0.5, 0.5, 0.0, h, "metal")
        m.box(x - 0.42, x + 0.42, -0.42, 0.42, 0.0, 0.32, "paving")
    lift = lambda x: 0.22 * (abs(x) / (w / 2 + 1.1)) ** 2.4
    for k in range(4):
        x0, x1 = -(w / 2 + 1.1) + (w + 2.2) * k / 4, -(w / 2 + 1.1) + (w + 2.2) * (k + 1) / 4
        m.bar((x0, 0, h + 0.45 + lift(x0)), (x1, 0, h + 0.45 + lift(x1)), 0.62, 0.3, "metal")
    m.box(-w / 2 - 0.8, w / 2 + 0.8, -0.26, 0.26, h, h + 0.3, "metal")  # 島木
    m.box(-w / 2 - 0.65, w / 2 + 0.65, -0.2, 0.2, 3.3, 3.62, "metal")  # 貫
    m.box(-0.22, 0.22, -0.18, 0.18, 3.62, h, "metal")  # 額束（字なし）
    return m.done()


# ======================= 楽水園 t13j_rakusui =======================
def ellipse_slab(m, cx, cy, rx, ry, z0, z1, cell, seg=10, wob=0.0):
    pts = [(cx + rx * (1 + wob * math.sin(3 * k)) * math.cos(2 * math.pi * k / seg),
            cy + ry * (1 + wob * math.cos(2 * k)) * math.sin(2 * math.pi * k / seg)) for k in range(seg)]
    m.cache = {}
    a = [(x, y, z0) for x, y in pts]
    b = [(x, y, z1) for x, y in pts]
    for i in range(seg):
        j = (i + 1) % seg
        m.poly([a[i], a[j], b[j], b[i]], cell, H.QUAD)
    m.poly(list(reversed(a)), cell)
    m.poly(b, cell)


def make_rakusui():
    """池の庭: まわりの博多塀（石と瓦を練りこんだ土べい + 瓦の笠）・正面の薬医門・池（ゆがんだ形）と石の橋・岩・茶室・石の灯ろう。
    外わく x ±7・y ±10.6（正面 -Y = 大通りの側）"""
    m = Mesh("t13j_rakusui")
    t, hw = 0.5, 1.7
    walls = ((-7.0, 7.0, 9.9, 10.4), (-7.0, -6.5, -10.0, 9.9), (6.5, 7.0, -10.0, 9.9), (-7.0, -1.5, -10.4, -9.9), (1.5, 7.0, -10.4, -9.9))
    for x0, x1, y0, y1 in walls:
        m.box(x0, x1, y0, y1, 0.0, hw, "paving", "paving")
        m.tbox((x0 + x1) / 2, (y0 + y1) / 2, x1 - x0 + 0.3, y1 - y0 + 0.3, x1 - x0 + 0.1, max(y1 - y0 - 0.3, 0.12), hw, hw + 0.38, "tile", "tile", "eave")
    # 薬医門（本柱 2 本・控え柱 2 本・冠木・切妻の屋根）
    for x in (-1.25, 1.25):
        m.box(x - 0.2, x + 0.2, -10.35, -9.95, 0.0, 2.7, "ochre_plain")
        m.box(x - 0.13, x + 0.13, -9.3, -9.04, 0.0, 2.2, "ochre_plain")
    m.box(-1.6, 1.6, -10.4, -9.9, 2.4, 2.7, "ochre_plain")
    m.extrude_x([(y - 9.7, z) for y, z in gable_prof(1.25, 2.6, 3.45, 0.2, 2, 0.08)], -1.9, 1.9, "tile", "eave")
    # 池と橋と岩
    ellipse_slab(m, -1.2, 1.5, 4.2, 3.6, 0.0, 0.06, "water", 10, 0.12)
    m.box(-1.6, -0.6, -2.6, 5.4, 0.0, 0.22, "paving")  # 石の橋
    for x, y, r in ((2.6, -0.8, 0.7), (-4.6, 4.2, 0.55), (2.2, 4.5, 0.5)):
        m.blob(x, y, 0.15, r, r * 0.8, r * 0.6, "paving", 5, 3, 0.25)
    # 茶室（小さな入母屋・白いかべ）
    m.box(2.6, 5.9, 5.6, 8.9, 0.0, 0.35, "paving")
    m.box(2.9, 5.6, 5.9, 8.6, 0.35, 2.2, "white", "white", "paving")
    m.box(3.6, 4.9, 5.85, 5.9, 0.5, 1.7, "steel")  # 障子の入口（こい色）
    irimoya(m, 4.25, 7.25, 2.1, 1.95, 0.6, 2.0, 3.3, 0.2, 0.6, nx=(1, 1), ny=2, lift=0.2)
    # 石の灯ろう
    m.tbox(-4.6, -4.0, 0.7, 0.7, 0.55, 0.55, 0.0, 0.18, "paving")
    m.box(-4.74, -4.46, -4.14, -3.86, 0.18, 0.95, "paving")
    m.box(-4.86, -4.34, -4.26, -3.74, 0.95, 1.35, "paving")
    m.tbox(-4.6, -4.0, 0.85, 0.85, 0.16, 0.16, 1.35, 1.65, "paving")
    return m.done()


# ======================= 東長寺 =======================
def make_tocho_hondo():
    """本堂（入母屋の大きな屋根・朱の柱の並び・白いかべ・正面の向拝と石段）。中の仏さまは作らない（とびらは閉じた形）"""
    m = Mesh("t13j_tocho_hondo")
    m.box(-5.8, 5.8, -4.9, 4.6, 0.0, 0.65, "paving")
    m.box(-5.0, 5.0, -4.0, 4.0, 0.65, 4.3, "tera", "white", "paving")
    for x in (-5.0, -3.0, -1.0, 1.0, 3.0, 5.0):
        m.cyl(x, -4.15, 0.2, 0.65, 4.3, "red", "red", 6)
    m.box(-5.2, 5.2, -4.4, 4.2, 4.0, 4.3, "red_plain")
    m.box(-2.4, 2.4, -4.08, -4.0, 0.8, 3.4, "steel", None, None, "gold")  # とびら
    irimoya(m, 0, 0, 7.0, 5.6, 3.0, 4.0, 7.9, 0.4, 1.6, lift=0.55)
    # 向拝（正面の小さな屋根と 2 本の柱）・石段
    for x in (-1.8, 1.8):
        m.cyl(x, -6.4, 0.17, 0.0, 3.7, "red", "red", 6)
    m.extrude_x([(y - 5.6, z) for y, z in gable_prof(1.45, 3.65, 4.45, 0.22, 2, 0.08)], -2.3, 2.3, "tile", "eave")
    for k in range(3):
        m.box(-2.0, 2.0, -6.2 + 0.43 * k, -5.77 + 0.43 * k + 0.0, 0.0, 0.22 * (k + 1), "paving")
    return m.done()


def make_tocho_sanmon():
    """朱の山門（四脚門）: 本柱 2 本・控え柱 4 本・冠木・本瓦の切妻の屋根と鬼瓦、両わきの白い塀（瓦の笠）"""
    m = Mesh("t13j_tocho_sanmon")
    m.box(-1.9, 1.9, -1.3, 1.3, 0.0, 0.25, "paving")
    for x in (-1.4, 1.4):
        m.cyl(x, 0, 0.24, 0.25, 3.6, "red", "red", 6)
        for y in (-0.95, 0.95):
            m.box(x - 0.14, x + 0.14, y - 0.14, y + 0.14, 0.25, 3.0, "red_plain")
    m.box(-1.75, 1.75, -0.22, 0.22, 3.2, 3.6, "red_plain")  # 冠木
    m.box(-1.7, 1.7, -1.15, 1.15, 3.0, 3.22, "red_plain")
    m.extrude_x(gable_prof(1.85, 3.35, 4.75, 0.26, 3, 0.18), -2.45, 2.45, "tile", "eave")
    m.box(-2.4, 2.4, -0.18, 0.18, 4.62, 4.95, "steel")
    for x in (-2.5, 2.5):
        m.box(x - 0.2, x + 0.2, -0.28, 0.28, 4.55, 5.2, "steel")
    for s in (-1, 1):  # 両わきの塀
        m.box(s * 1.95, s * 4.2, -0.25, 0.25, 0.0, 1.9, "white", "white", "paving")
        m.box(s * 1.9, s * 4.25, -0.42, 0.42, 1.9, 2.18, "tile")
    return m.done()


def make_crown():
    """木の葉の玉（画像なし・bare。色と大きさはコードが付ける）。外わく 2 × 2 × 1.6・基準点 = まん中"""
    m = Mesh("t13j_crown")
    m.blob(0, 0, 0, 1.0, 1.0, 0.8, "white", 7, 4)
    return m.done()


GROUPS = {
    "t13j_kushida": ["t13j_kushida"],
    "t13j_hako_torii": ["t13j_hako_torii"], "t13j_hako_romon": ["t13j_hako_romon"], "t13j_hako_shaden": ["t13j_hako_shaden"],
    "t13j_sumi_shaden": ["t13j_sumi_shaden"], "t13j_sumi_torii": ["t13j_sumi_torii"],
    "t13j_rakusui": ["t13j_rakusui"],
    "t13j_tocho_hondo": ["t13j_tocho_hondo"], "t13j_tocho_sanmon": ["t13j_tocho_sanmon"],
    "t13j_crown": ["t13j_crown"],
}

# 絵のための置き場所（街の座標・turn）。正本は src/server/Town13Shrines.luau の SITES
PLACE = [
    ("t13j_kushida", -117.5, 26, 90),
    ("t13j_hako_torii", -168, 20, 0), ("t13j_hako_romon", -168, 38, 0), ("t13j_hako_shaden", -168, 50, 0),
    ("t13j_sumi_shaden", -175.5, 96, 180), ("t13j_sumi_torii", -175.5, 105.6, 180),
    ("t13j_rakusui", -159, 96.75, 180),
    ("t13j_tocho_hondo", -57.5, 145, -90), ("t13j_tocho_sanmon", -74, 145, -90),
]
TREES = [(-180, 44, 1.6), (-156, 44, 1.6), (-180, 55, 1.8), (-156, 55, 1.8), (-176, 14, 2.0), (-160, 28, 1.8),
         (-182, 90, 1.7), (-170, 89, 1.5), (-157, 104, 1.1), (-163, 102.5, 1.1), (-52, 153, 1.5), (-66, 152, 1.4)]


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = os.path.abspath(args[0] if args else "town13_shrines_out")
    preview = len(args) > 1 and args[1] == "preview"
    os.makedirs(out, exist_ok=True)
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    parts = [make_kushida(), make_hako_torii(), make_hako_romon(), make_hako_shaden(), make_sumi_shaden(), make_sumi_torii(),
             make_rakusui(), make_tocho_hondo(), make_tocho_sanmon(), make_crown()]
    report = H.report_parts(parts)
    report["t13j_crown"]["set"] = "なし（bare・色はコード）"
    bad = [n for n, lim in TRI_LIMIT.items() if report[n]["triangles"] > lim]
    assert not bad, "三角形の上限をこえた: %s" % bad
    open_ = [n for n in GROUPS if report[n]["open_edges"] or report[n]["mixed_edges"]]
    assert not open_, "閉じていない: %s" % open_
    k = report["t13j_kushida"]
    assert k["min_studs"][0] >= -6.4 and k["max_studs"][0] <= 6.4 and k["min_studs"][1] >= -8.33 and k["max_studs"][1] <= 8.8 and k["max_studs"][2] <= 7.771, "櫛田が t13h_shrine の外わくの外"
    H.export_groups(out, GROUPS)
    json.dump(report, open(os.path.join(out, "town13_shrines_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("WROTE", out, "TOTAL", sum(v["triangles"] for v in report.values()))
    if not preview:
        return
    # ---- 確かめる絵（絵のためだけ） ----
    mat = H.show_material()
    green = H.flat_material((74, 120, 70))
    for ob in parts:
        ob.data.materials[0] = mat
    before = os.environ.get("SHRINES_BEFORE") == "1"
    if before:  # 前の絵: 今の t13h_shrine（town13_hakata_kit.py の形）を同じ場所に置く
        old = H.make_shrine()
        old.data.materials.append(mat)
        H.put("t13h_shrine", -117.5, 26, 90)
    for name, x, z, turn in PLACE:
        if not (before and name == "t13j_kushida"):
            H.put(name, x, z, turn, copy=True)
    crown = bpy.context.scene.objects["t13j_crown"]
    crown.data.materials[0] = green
    for x, z, s in TREES:
        H.block(x - 0.25 * s, x + 0.25 * s, z - 0.25 * s, z + 0.25 * s, 0, 2.2 * s, (110, 84, 60))
        c = crown.copy()
        bpy.context.scene.collection.objects.link(c)
        c.location = (x, -z, 2.2 * s + 0.8 * s)
        c.scale = (1.5 * s, 1.5 * s, 1.5 * s)
    for nm in GROUPS:
        for o in GROUPS[nm]:
            bpy.context.scene.objects[o].location = (0, 400, 0)
    scene_preview()
    H.setup_render(int(os.environ.get("SHRINES_SAMPLES", "24")))
    shots = SHOTS
    if before:
        shots = tuple((fn.replace(".png", "_before.png"),) + tuple(rest) for fn, *rest in SHOTS if fn.startswith("kushida"))
    H.shoot(out, shots)


def scene_preview():
    B = H.block
    B(-186, -40, 0, 160, -0.05, 0.0, (206, 200, 186))  # 地面
    B(-186, -40, -14, 0, -0.3, -0.02, (90, 150, 200))  # 海
    B(-185, 190, 109, 121, 0.0, 0.03, (120, 120, 124))  # 大通り
    # 筥崎宮: 参道・玉垣
    B(-170, -166, 0.5, 46, 0.0, 0.05, (220, 214, 198))
    B(-182, -154, 41, 57, 0.0, 0.04, (232, 226, 210))
    for x0, x1, z0, z1 in ((-182, -173.5, 41, 41.4), (-162.5, -154, 41, 41.4), (-182, -154, 56.6, 57), (-182, -181.6, 41, 57), (-154.4, -154, 41, 57)):
        B(x0, x1, z0, z1, 0, 1.0, (200, 70, 56))
    # 住吉・東長寺の地面
    B(-183, -167.5, 87, 107.5, 0.0, 0.04, (232, 226, 210))
    B(-64, -51, 138, 153, 0.0, 0.04, (220, 214, 198))
    B(-166, -152, 86.4, 107.1, 0.0, 0.05, (120, 146, 96))  # 楽水園の苔
    B(-87, -64, 144, 146, 0.0, 0.05, (220, 214, 198))
    # 今ある物（くらべるための箱）: 博多の町家・お祭りの神社の地面・五重の塔のあたり
    B(-128, -90, 9, 44, 0.0, 0.05, (232, 226, 210))
    for x0, x1 in ((-149.0, -141.0), (-139.5, -131.5)):
        for z0, z1 in ((5.0, 13.0), (15.0, 23.0), (29.0, 37.0), (39.0, 47.0)):
            B(x0, x1, z0, z1, 0, 4.0, (180, 170, 160))
    B(-61.3, -58.3, 127.3, 130.5, 0, 7.1, (170, 60, 50))
    B(-56.4, -50.1, 122.1, 125.9, 0, 5.0, (170, 90, 70))
    B(-76.2, -66.2, 131.3, 138.5, 0, 4.9, (170, 175, 180))
    B(-148.5, -82.3, 72.9, 106.9, 0, 16.0, (190, 196, 204))
    for x, z in ((-162, 30), (-171, 100), (-70, 148), (-112, 20)):
        H.kid(x, z)


SHOTS = (
    ("shrines_overview.png", (-95, 35, 95), (-130, -60, 0), 55, (1400, 900)),
    ("hako_sando.png", (-168, 9, 4.5), (-168, -30, 4.0), 55, (1200, 800)),
    ("hako_romon.png", (-163.5, -27.5, 4.2), (-168, -40, 4.0), 55, (1200, 800)),
    ("hako_shaden.png", (-176, -33, 9.0), (-168, -50, 3.0), 55, (1200, 800)),
    ("sumi_rakusui.png", (-168, -120, 9.0), (-168, -96, 2.5), 60, (1200, 800)),
    ("sumi_near.png", (-171, -108, 4.0), (-175.5, -95, 3.5), 55, (1200, 800)),
    ("rakusui_near.png", (-151, -110, 11.0), (-159, -96, 0.5), 55, (1200, 800)),
    ("tocho.png", (-92, -158, 10.0), (-62, -142, 3.0), 50, (1200, 800)),
    ("tocho_near.png", (-82, -140, 3.5), (-60, -145, 4.0), 60, (1200, 800)),
    ("kushida_near.png", (-99, -15, 5.5), (-116, -26, 3.2), 55, (1200, 800)),
    ("kushida_back.png", (-130, -40, 10), (-119, -26, 3.0), 55, (1200, 800)),
)

if __name__ == "__main__":
    main()
