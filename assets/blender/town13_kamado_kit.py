"""TOWN-031: 1/13 の新しい街の宝満山に、竈門神社（かまどじんじゃ）の「下宮（げぐう・ふもと）」と「上宮（じょうぐう・山頂）」を足す。

今の宝満山には、ふもとと山頂に小さなお社（MountainShrine・Summit_Shrine）しかない。これを、実物の配置と形に近い、
オリジナルの形の神社 2 か所に置きかえる（宝満山の地形の作り直しは別のスレッド。高さと場所はそのスレッドと合わせた）。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    python3 assets/blender/town13_kamado_kit.py -- <出力フォルダ> [size]     （クラウドの pip の bpy 5.3.0）
    blender --background --factory-startup --python assets/blender/town13_kamado_kit.py -- <出力フォルダ> [size]
    size = 0 なら形だけを調べる（FBX を書かない）。KAMADO_PREVIEW=1 なら、確かめる絵も書く（Cycles・CPU）。
出力（基準点 = その神社の地面の真ん中の目印 Origin_Marker_<Model>。置く場所は src/server/Town13Kamado.luau の SPOTS）:
    town13_kamado_gegu.fbx    Town13KamadoGegu    下宮（鳥居・石段・石がきの台・拝殿・本殿・手水舎・社務所・灯ろう・岩・木の幹）
    town13_kamado_jogu.fbx    Town13KamadoJogu    上宮（山頂の大きな岩・石がき・小さな本殿・石のさく・鳥居・灯ろう）
    town13_kamado_season.fbx  Town13KamadoSeason  下宮のもみじの葉 Season_Maple_*（画像なし・色は WorldClockService。基準点は下宮と同じ）
    town13_kamado_kit.json    三角形・大きさ・SHA-256・使う画像・置く場所
画像: 新しい画像は作らない。太宰府の画像の組 dazaifu（TOWN-026・Roblox に上げ済み）の置き場所をそのまま使う
    （置き場所の表 CELLS は town13_dazaifu_kit.py を読んで使う＝ずれない）。

数字のもと（2026-12-02。写真はトレースしない・文章と一般の知識だけ）:
- 竈門神社は宝満山（高さ 829 m）をご神体とする神社。ふもとに下宮、山頂に上宮がある。下宮は石の鳥居と石段の先に拝殿・本殿があり、
  秋のもみじが名所。上宮は山頂の大きな岩の上に建つ小さなお社
- 形は、ふつうの神社の形からの設計値（拝殿 = 入母屋ふうの屋根と前の小さな破風・本殿 = 前の屋根が長い流造（ながれづくり））
決まり（コーディネーターから・敬意をもって）: 神社の紋・名前の看板・お札・おみくじなど、宗教的な印や文字はいっさい作らない。
社務所はふつうの白いかべと瓦の建物にし、実物の新しい建物のデザインは写さない。名前・ロゴ・写真なし。
座標: Blender の (x, y, z) = その神社の (横, 奥, 高さ)。正面 = -Y（鳥居の側）。街に置くときは Luau が回す（下宮は正面を -x＝太宰府の側へ）
"""
import hashlib
import json
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", ".."))

# ---- 太宰府のキットの道具（Mesh・屋根・画像の置き場所 CELLS）だけを読む。太宰府の形は作らない ----
_KIT = os.path.join(HERE, "town13_dazaifu_kit.py")
_src = open(_KIT, encoding="utf-8").read()
_cut = _src.index("# =============================== 太宰府（地面の上")
_ns = {"__file__": _KIT, "__name__": "dazaifu_tools"}
exec(compile(_src[:_cut], _KIT, "exec"), _ns)  # noqa: S102（同じリポジトリの台本の前半だけ）
bpy, bmesh, Vector = _ns["bpy"], _ns["bmesh"], _ns["Vector"]
Mesh, CELLS, FULL = _ns["Mesh"], _ns["CELLS"], _ns["FULL"]
rect_ring, hip_roof, gable_x, gable_y, attic = _ns["rect_ring"], _ns["hip_roof"], _ns["gable_x"], _ns["gable_y"], _ns["attic"]
OUT, SIZE, scene = _ns["OUT"], _ns["SIZE"], _ns["scene"]

TRI_LIMIT = 6000  # 2 か所＋もみじの合計（街全体の目標 約 22.9 万のうち、この ID の分）

# 置く場所（新しい街の座標・studs）。宝満山のスレッドの答え（2026-12-02）。Luau の Town13Kamado.SPOTS と同じでないと止める
SPOTS = {
    "gegu": {"x": 50.6, "z": 206.0, "y": 5.0, "yaw": -90.0},  # ふもとの石がきの台（半径およそ 8）。正面 = -x（太宰府の側）
    "jogu": {"x": 100.0, "z": 224.0, "y": 45.0, "yaw": -20.0},  # 山頂の平らな岩の台（半径 6.5）。正面 = 石段が着く所（x98.1 z218.8）の向き
}


# =============================== 小さな部品（座標はそのまま＝Y() でずらさない） ===============================
def stone_torii(m, x, y, w, h, cell="white", z0=0.0):
    """石の鳥居（明神ふうの、両はしがそり上がる笠木）。額束は無地（文字・紋なし）"""
    t = max(0.32, h * 0.085)
    r = t * 0.55
    for s in (-1, 1):
        m.cyl(x + s * w / 2, y, r * 1.05, r * 0.9, z0, z0 + h, cell, seg=8)
        m.cyl(x + s * w / 2, y, r * 1.55, r * 1.15, z0, z0 + 0.3, "stone", seg=8)
    half = w / 2 * 1.32
    zs = z0 + h + 0.03
    top = [(x + half * u, zs + t * 0.95 + 0.3 * u ** 4) for u in [-1 + 2 * q / 6 for q in range(7)]]
    bot = [(a, b - t * 0.9) for (a, b) in reversed(top)]
    prof = top + bot
    m.new_solid()
    rings = [[(a, y + d, b) for (a, b) in prof] for d in (-t * 0.6, t * 0.6)]
    nn = len(prof)
    for i in range(nn):
        j = (i + 1) % nn
        m.poly([rings[0][i], rings[0][j], rings[1][j], rings[1][i]], cell)
    m.poly(rings[1], cell)
    m.poly(list(reversed(rings[0])), cell)
    m.box(x - w / 2 * 1.12, x + w / 2 * 1.12, y - t * 0.3, y + t * 0.3, z0 + h * 0.74, z0 + h * 0.74 + t * 0.65, cell)  # 貫
    m.box(x - 0.18, x + 0.18, y - t * 0.28, y + t * 0.28, z0 + h * 0.74 + t * 0.65, zs, "stone")  # 額束（無地）


def lantern(m, x, y, s=1.0, z0=0.0):
    """石の灯ろう（台・竿・火袋・笠・宝珠）"""
    m.box(x - 0.36 * s, x + 0.36 * s, y - 0.36 * s, y + 0.36 * s, z0, z0 + 0.22 * s, "stone")
    m.cyl(x, y, 0.17 * s, 0.14 * s, z0 + 0.22 * s, z0 + 1.2 * s, "white", seg=6)
    m.box(x - 0.32 * s, x + 0.32 * s, y - 0.32 * s, y + 0.32 * s, z0 + 1.2 * s, z0 + 1.34 * s, "stone")
    m.box(x - 0.25 * s, x + 0.25 * s, y - 0.25 * s, y + 0.25 * s, z0 + 1.34 * s, z0 + 1.72 * s, "white", "stone")
    m.loft([rect_ring(x, y, 0.48 * s, 0.48 * s, z0 + 1.7 * s, 0.05 * s, 1), rect_ring(x, y, 0.48 * s, 0.48 * s, z0 + 1.79 * s, 0.05 * s, 1),
            rect_ring(x, y, 0.1 * s, 0.1 * s, z0 + 2.02 * s, 0.0, 1)], ["stone", "stone"], ("stone", "stone"))


def steps(m, x0, x1, y_front, y_back, z0, z1, n, cell="stone"):
    """石段（前 y_front の高さ z0 → うしろ y_back の高さ z1）。段の形の断面を x へ押し出した 1 つの閉じた形"""
    prof = []
    for i in range(n):
        ya, yb = y_front + (y_back - y_front) * i / n, y_front + (y_back - y_front) * (i + 1) / n
        zt = z0 + (z1 - z0) * (i + 1) / n
        prof += [(ya, zt), (yb, zt)]
    prof += [(y_back, z0 - 0.3), (y_front, z0 - 0.3)]
    m.extrude(list(reversed(prof)), [x0, x1], "x", cell, "stone")


def ishigaki(m, x0, x1, y0, y1, z0, z1, top="stone", batter=0.25):
    """石がきの台（足もとが少し外へ広がる＝のり）。かべは岩の絵（rock）、上は石だたみ"""
    b = batter
    m.loft([[(x0 - b, y0 - b, z0), (x1 + b, y0 - b, z0), (x1 + b, y1 + b, z0), (x0 - b, y1 + b, z0)],
            [(x0, y0, z1 - 0.12), (x1, y0, z1 - 0.12), (x1, y1, z1 - 0.12), (x0, y1, z1 - 0.12)],
            [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]],
           ["rock", "stone"], ("soil", top), tile=1.6, vband=[(0, 0.75), (0.9, 1.0)])


def nagare(m, x0, x1, yf, yb, zf, zb, ry, rz, thick=0.14, roof="hiwada", side="wood", segs=3, sag=0.12):
    """流造（ながれづくり）の屋根: 前の屋根が長くのびる切妻。前の軒 (yf, zf) → 棟 (ry, rz) → うしろの軒 (yb, zb)。x へ押し出す"""
    top = []
    for q in range(segs + 1):
        t = q / segs
        top.append((yf + (ry - yf) * t, zf + (rz - zf) * t - sag * math.sin(math.pi * t)))
    for q in range(1, 3):
        t = q / 2
        top.append((ry + (yb - ry) * t, rz + (zb - rz) * t - sag * 0.6 * math.sin(math.pi * t)))
    bot = [(a, b - thick) for (a, b) in reversed(top)]
    edges = [roof] * (len(top) - 1) + [side] * (len(bot) + 1)
    m.extrude(top + bot, [x0, x1], "x", edges, side)
    m.box(x0 - 0.05, x1 + 0.05, ry - 0.09, ry + 0.09, rz - 0.05, rz + 0.12, "wood")  # 棟（こい色の木。金のかざりや紋なし）


def posts(m, pts, z0, z1, r=0.12, cell="verm"):
    for (x, y) in pts:
        m.box(x - r, x + r, y - r, y + r, z0, z1, cell)


def rock(m, x, y, z0, rx, ry, rz, seed, flat=-0.35, jitter=0.2):
    m.ell(x, y, z0 + rz * 0.3, rx, ry, rz, "rock", 8, 3, jitter, seed, (0.0, 1.0, 0.0, 0.6), flat=flat)


def maple(trunks, crowns, x, y, z0, crown, trunk_h, seed, lumps=4):
    """もみじ: 幹と枝は trunks（画像 wood）、葉のかたまりは crowns（Season_Maple・季節の色）"""
    rr = random.Random(seed)
    trunks.cyl(x, y, 0.2, 0.14, z0 - 0.15, z0 + trunk_h + 0.2, "wood", seg=6)
    for q in range(3):
        a = 2 * math.pi * q / 3 + rr.random()
        trunks.bar((x, y, z0 + trunk_h * 0.75), (x + math.cos(a) * crown * 0.3, y + math.sin(a) * crown * 0.3, z0 + trunk_h + crown * 0.2), 0.1, 0.1, "wood")
    cz = z0 + trunk_h + crown * 0.3
    for q in range(lumps):
        a = 2 * math.pi * q / lumps + rr.random() * 0.6
        off = crown * (0.24 if q else 0.0)
        r = crown * rr.uniform(0.3, 0.38) * (1.15 if q == 0 else 1.0)
        crowns.ell(x + math.cos(a) * off, y + math.sin(a) * off, cz + rr.uniform(-0.1, 0.3) * crown * 0.3, r, r, r * 0.78, "foliage", 7, 3, 0.18, seed * 10 + q)


def cedar(m, x, y, z0, s):
    """ご神木ふうの、すぎ（段の重なった円すい）"""
    m.cyl(x, y, 0.3, 0.22, z0 - 0.2, z0 + 2.4 * s, "wood", seg=7)
    for q, (zz, rr_, hh) in enumerate(((1.6, 1.0, 1.6), (2.6, 0.82, 1.5), (3.5, 0.6, 1.4), (4.3, 0.38, 1.2))):
        m.cyl(x, y, rr_ * s, 0.0, z0 + zz * s, z0 + (zz + hh) * s, "foliage", seg=7, spin=q * 0.5)


# =============================== 下宮（ふもと・Town13KamadoGegu） ===============================
# 台の大きさ: 地形のスレッドが作る、半径およそ 8 の平らな石がきの台の上（高さ 0 = 台の上の面）。全部を中心から 8.6 以内に入れる（木の葉だけ少し外へ出てよい）
GEGU_TERRACE = (-5.6, 5.6, -2.4, 5.6, 0.0, 0.9)  # 拝殿・本殿の上がった台（石がき）: x0, x1, y0, y1, z0, z1


def build_gegu(m, trunks, crowns):
    tz = GEGU_TERRACE[5]
    # 地面: 鳥居から石段までの石だたみ・まわりの白い砂利（薄い板・当たりなし）
    m.slab(-5.6, 5.6, -6.0, -2.4, 0.0, 0.04, "gravel", 2.2)
    m.slab(-1.0, 1.0, -6.0, -3.6, 0.04, 0.07, "stone", 1.0)
    # 石の鳥居（入口）
    stone_torii(m, 0.0, -5.5, 3.2, 3.4, z0=-0.05)
    # 灯ろう 2 つ
    lantern(m, -1.8, -4.4, 0.9, 0.02)  # 下の面は地面より少し下（同じ高さの面のちらつきをさける）
    lantern(m, 1.8, -4.4, 0.9, 0.02)
    # 石がきの台と石段（台の上 = 0.9）
    ishigaki(m, *GEGU_TERRACE)
    steps(m, -1.25, 1.25, -3.6, -2.4, 0.0, tz, 4)
    m.slab(-0.9, 0.9, -2.4, -1.4, tz, tz + 0.03, "stone", 0.9)
    m.slab(-5.4, 5.4, -2.3, 5.4, tz, tz + 0.02, "gravel", 2.7)
    # ---- 拝殿（入母屋ふうの屋根・前に小さな破風の向拝）----
    hx0, hx1, hy0, hy1 = -2.9, 2.9, -1.4, 1.8
    f0 = tz + 0.02
    m.box(hx0 - 0.25, hx1 + 0.25, hy0 - 0.25, hy1 + 0.25, f0, f0 + 0.35, "white", "wood")  # 基壇
    fl = f0 + 0.35
    m.box(hx0 + 0.12, hx1 - 0.12, hy0 + 0.35, hy1 - 0.12, fl, fl + 2.1, "honden", "wood")  # かべ（前は少し下げて、縁側）
    m.box(hx0 + 0.2, hx1 - 0.2, hy0 + 0.33, hy0 + 0.36, fl + 0.15, fl + 1.85, "renji", "wood")  # 前の格子戸
    posts(m, [(hx0, hy0), (hx1, hy0), (hx0, hy1), (hx1, hy1), (-1.0, hy0), (1.0, hy0)], fl, fl + 2.2)
    m.box(hx0 - 0.05, hx1 + 0.05, hy0 - 0.05, hy1 + 0.05, fl + 2.1, fl + 2.3, "verm")  # 頭の貫
    hip_roof(m, 0.0, (hy0 + hy1) / 2, fl + 2.3, (hx1 - hx0) / 2, (hy1 - hy0) / 2, 0.95, 1.9, 1.7, 0.12, 0.38, 0.16, "hiwada", "wood", "wood", 3)
    m.box(-1.85, 1.85, (hy0 + hy1) / 2 - 0.12, (hy0 + hy1) / 2 + 0.12, fl + 4.12, fl + 4.36, "wood")  # 大棟
    # 向拝（前の小さな破風の屋根・柱 2 本）
    posts(m, [(-1.0, hy0 - 1.2), (1.0, hy0 - 1.2)], fl - 0.35, fl + 1.95, 0.1)
    m.box(-1.15, 1.15, hy0 - 1.3, hy0 - 1.1, fl + 1.85, fl + 2.05, "verm")
    gable_y(m, hy0 - 1.75, hy0 + 0.2, 0.0, 1.1, fl + 2.05, 0.75, 0.35, 0.12, "hiwada", "wood", 0.18, 3)
    attic(m, hy0 - 1.62, hy0 - 1.5, -1.1, 1.1, fl + 2.04, 0.56, "y", "wood", FULL)
    m.box(-0.9, 0.9, hy0 - 1.15, hy0 - 0.75, fl - 0.35, fl, "stone")  # 向拝の下の石段 1 段
    m.box(-0.55, 0.55, hy0 - 0.62, hy0 - 0.2, fl, fl + 0.55, "wood")  # さい銭箱ふうの木の箱（文字なし）
    # ---- 本殿（流造・うしろの高い石の台）----
    bx0, bx1, by0, by1 = -1.7, 1.7, 2.9, 4.7
    m.box(bx0 - 0.5, bx1 + 0.5, by0 - 0.7, by1 + 0.5, tz, tz + 0.55, "white", "stone")
    m.box(-0.7, 0.7, by0 - 1.15, by0 - 0.7, tz, tz + 0.3, "stone")  # 前の石段
    b0 = tz + 0.55
    m.box(bx0, bx1, by0, by1, b0, b0 + 1.55, "honden", "wood")
    posts(m, [(bx0, by0), (bx1, by0), (bx0, by1), (bx1, by1)], b0, b0 + 1.65, 0.1)
    posts(m, [(-1.2, by0 - 0.95), (1.2, by0 - 0.95)], b0, b0 + 1.2, 0.09)  # 前の長い屋根を受ける柱
    nagare(m, bx0 - 0.55, bx1 + 0.55, by0 - 1.4, by1 + 0.55, b0 + 1.15, b0 + 1.45, by0 + 0.75, b0 + 2.6)
    m.extrude([(by0, b0 + 1.55), (by1, b0 + 1.55), (by0 + 0.75, b0 + 2.45)], [bx0, bx1], "x", "wood", "wood")  # 妻かべ
    # 本殿のまわりの低い板の垣（瑞垣ふう・朱）
    for (a, b) in (((-2.6, 2.0), (-2.6, 5.3)), ((2.6, 2.0), (2.6, 5.3)), ((-2.6, 5.3), (2.6, 5.3))):
        m.bar((a[0], a[1], tz + 0.45), (b[0], b[1], tz + 0.45), 0.12, 0.9, "verm")
    # ---- 手水舎（左の前・4 本柱と切妻の屋根・水の石の箱）----
    cx, cy = -4.0, -4.4
    posts(m, [(cx - 0.8, cy - 0.6), (cx + 0.8, cy - 0.6), (cx - 0.8, cy + 0.6), (cx + 0.8, cy + 0.6)], 0.04, 1.85, 0.09, "wood")
    gable_x(m, cx - 1.15, cx + 1.15, cy, 0.6, 1.85, 0.7, 0.4, 0.1, "hiwada", "wood", 0.12, 3)
    m.box(cx - 0.65, cx + 0.65, cy - 0.35, cy + 0.35, 0.04, 0.6, "white", "stone")
    # ---- 社務所（右の前・白いかべと瓦の、ふつうの平屋）----
    sx0, sx1, sy0, sy1 = 2.8, 5.4, -5.6, -3.4
    m.box(sx0, sx1, sy0, sy1, 0.0, 0.3, "stone")
    m.box(sx0 + 0.1, sx1 - 0.1, sy0 + 0.1, sy1 - 0.1, 0.3, 2.0, "white", "wood")
    m.box(sx0 + 0.6, sx1 - 0.6, sy0 + 0.07, sy0 + 0.1, 0.65, 1.65, "renji", "wood")  # 前の窓（文字・看板なし）
    gable_x(m, sx0 - 0.35, sx1 + 0.35, (sy0 + sy1) / 2, (sy1 - sy0) / 2, 2.0, 0.95, 0.45, 0.12, "kawara", "wood", 0.1, 3)
    attic(m, sx0 + 0.1, sx1 - 0.1, sy0 + 0.1, sy1 - 0.1, 1.99, 0.8, "x", "white", FULL)
    # ---- 二つの岩（台の上の左右に、間をあけて置いた丸い石。文字・札なし）----
    rock(m, -4.5, -0.6, tz, 0.55, 0.45, 0.5, 11, flat=-0.4, jitter=0.12)
    rock(m, -4.4, 3.4, tz, 0.5, 0.45, 0.48, 12, flat=-0.4, jitter=0.12)
    # ---- 木（台の上の左奥にすぎ・もみじ 4 本）----
    cedar(trunks, -4.6, 4.8, tz, 0.95)
    maple(trunks, crowns, 4.6, 3.8, tz, 2.6, 1.5, 21)
    maple(trunks, crowns, 4.5, -1.2, tz, 2.3, 1.4, 22)
    maple(trunks, crowns, -5.6, -3.3, 0.0, 2.4, 1.5, 23)
    maple(trunks, crowns, 5.9, -2.4, 0.0, 2.0, 1.3, 24)


# 下宮の当たり（Luau の Town13Kamado.COLLIDERS.gegu と同じでないと止める。神社の座標・{x0, x1, y0, y1, z0, z1}・y = 奥）
GEGU_COLLIDERS = {
    "Terrace": (-5.6, 5.6, -2.4, 5.6, 0.0, 0.9),
    "HaidenBase": (-3.15, 3.15, -1.65, 2.05, 0.9, 1.27),
    "Haiden": (-2.65, 2.65, -1.05, 1.55, 1.27, 5.3),
    "Honden": (-2.2, 2.2, 2.2, 5.2, 0.9, 4.0),
    "Temizuya": (-4.65, -3.35, -4.75, -4.05, 0.0, 0.6),
    "Shamusho": (2.8, 5.4, -5.6, -3.4, 0.0, 2.9),
}


# =============================== 上宮（山頂・Town13KamadoJogu） ===============================
# 山頂の平らな岩の台（半径およそ 6・高さ 0 = 台の上の面）。大きな岩の上に、石がきと小さな本殿。全部を半径 6 に入れる
def build_jogu(m):
    # 大きな岩（花こう岩のかたまり。上を平らにして、石がきをのせる）
    rock(m, 0.0, 1.6, -0.43, 3.3, 2.7, 1.0, 31, flat=-0.3, jitter=0.12)  # 上 = 約 0.85（石がきの中にかくれる）
    rock(m, 2.9, 0.2, -0.3, 1.4, 1.2, 0.7, 32)  # まわりの岩は、ひざより低く（当たりなし）
    rock(m, -3.0, 2.4, -0.3, 1.5, 1.3, 0.7, 33)
    rock(m, -2.4, -1.6, -0.2, 0.9, 0.8, 0.55, 34)
    rock(m, 2.2, 3.9, -0.2, 1.1, 0.9, 0.6, 35)
    # 石がきの台（上 = 1.0）と前の石段
    ishigaki(m, -1.9, 1.9, -0.4, 3.2, 0.0, 1.0, batter=0.2)
    steps(m, -0.7, 0.7, -1.5, -0.4, 0.0, 1.0, 4)
    # 小さな本殿（流造・板のかべ）
    b0 = 1.0
    m.box(-0.95, 0.95, 1.05, 2.55, b0, b0 + 0.25, "white", "stone")
    m.box(-0.75, 0.75, 1.25, 2.4, b0 + 0.25, b0 + 1.35, "wood", "wood")
    posts(m, [(-0.75, 1.25), (0.75, 1.25), (-0.75, 2.4), (0.75, 2.4)], b0 + 0.25, b0 + 1.4, 0.07, "wood")
    nagare(m, -1.05, 1.05, 0.45, 2.75, b0 + 1.05, b0 + 1.25, 1.75, b0 + 2.05, 0.1, "hiwada", "wood", 3, 0.08)
    m.extrude([(1.25, b0 + 1.35), (2.4, b0 + 1.35), (1.75, b0 + 1.95)], [-0.75, 0.75], "x", "wood", "wood")
    # 石のさく（玉垣ふう・低い。前はあける）
    fence_posts = set()
    for (a, b) in (((-1.75, 0.0), (-1.75, 3.05)), ((1.75, 0.0), (1.75, 3.05)), ((-1.75, 3.05), (1.75, 3.05)),
                   ((-1.75, 0.0), (-0.85, 0.0)), ((0.85, 0.0), (1.75, 0.0))):
        m.bar((a[0], a[1], 1.0 + 0.42), (b[0], b[1], 1.0 + 0.42), 0.12, 0.12, "white")
        n = max(1, round(math.dist(a, b) / 0.75))
        for k in range(n + 1):
            px, py = round(a[0] + (b[0] - a[0]) * k / n, 3), round(a[1] + (b[1] - a[1]) * k / n, 3)
            if (px, py) in fence_posts:  # 角とつなぎ目の柱は 1 本だけ（重なった面のちらつきをさける）
                continue
            fence_posts.add((px, py))
            m.box(px - 0.08, px + 0.08, py - 0.08, py + 0.08, 1.0 - 0.02, 1.0 + 0.55, "white")
    # 石の鳥居（石段の前）と灯ろう
    stone_torii(m, 0.0, -2.9, 2.3, 2.6, z0=-0.05)
    lantern(m, -1.35, -2.0, 0.65, -0.05)
    lantern(m, 1.35, -2.0, 0.65, -0.05)


JOGU_COLLIDERS = {
    "Rock": (-2.4, 2.4, -0.6, 3.6, 0.0, 1.0),
    "Hokora": (-0.95, 0.95, 1.05, 2.55, 1.0, 3.1),
}


# =============================== 作る・調べる ===============================
gegu, gegu_trunks = Mesh("KamadoGegu"), Mesh("KamadoGegu_Trees")
crowns = Mesh("Season_Maple_KamadoGegu")
jogu = Mesh("KamadoJogu")
build_gegu(gegu, gegu_trunks, crowns)
build_jogu(jogu)

# Luau の SPOTS・当たりと、この台本の数がずれていたら止める
_lu = open(os.path.join(REPO, "src", "server", "Town13Kamado.luau"), encoding="utf-8").read()
for key, s in SPOTS.items():
    want = "%s = { x = %s, z = %s, y = %s, yaw = %s }" % (key, s["x"], s["z"], s["y"], s["yaw"])
    assert want in _lu, "Town13Kamado.SPOTS とちがう: " + want
for name, b in list(GEGU_COLLIDERS.items()) + list(JOGU_COLLIDERS.items()):
    want = "%s = { %s }" % (name, ", ".join(repr(v) for v in b))
    assert want in _lu, "Town13Kamado.COLLIDERS とちがう: " + want

check_solid = None  # 太宰府のキットの check_solid は main の後ろにあるので、ここで同じ物を書く


def _check_solid(ob):
    b = bmesh.new()
    b.from_mesh(ob.data)
    bmesh.ops.triangulate(b, faces=[f for f in b.faces if len(f.verts) > 3], quad_method="BEAUTY", ngon_method="EAR_CLIP")
    b.to_mesh(ob.data)
    b.faces.ensure_lookup_table()
    opened = sum(1 for e in b.edges if len(e.link_faces) != 2)
    mixed = sum(1 for e in b.edges if len(e.link_faces) == 2 and not e.is_contiguous)
    seen, shells, inside = set(), 0, 0
    for f0 in b.faces:
        if f0.index in seen:
            continue
        shells += 1
        seen.add(f0.index)
        todo, vol, org = [f0], 0.0, f0.verts[0].co.copy()
        while todo:
            f = todo.pop()
            q = [v.co - org for v in f.verts]
            for k in range(1, len(q) - 1):
                vol += q[0].dot(q[k].cross(q[k + 1])) / 6
            for e in f.edges:
                for g in e.link_faces:
                    if g.index not in seen:
                        seen.add(g.index)
                        todo.append(g)
        inside += vol <= 0
    b.free()
    print("SOLID", ob.name, "shells", shells, "open", opened, "mixed", mixed, "inside-out", inside)
    assert opened == 0 and mixed == 0 and inside == 0, ob.name + " に、開いた形か裏返しの面がある"
    return {"shells": shells, "open_edges": opened, "mixed_edges": mixed, "inside_out_shells": inside}


GROUPS = [
    ("Town13KamadoGegu", [gegu, gegu_trunks], "town13_kamado_gegu.fbx", "dazaifu", "gegu"),
    ("Town13KamadoJogu", [jogu], "town13_kamado_jogu.fbx", "dazaifu", "jogu"),
    ("Town13KamadoSeason", [crowns], "town13_kamado_season.fbx", "なし（季節の色は WorldClockService が MeshPart.Color で付ける）", "gegu"),
]
built = {}
for (model, meshes, fname, tex, spot) in GROUPS:
    obs = []
    for mm in meshes:
        ob = mm.done()
        facts = _check_solid(ob)
        ob.data.calc_loop_triangles()
        obs.append((ob, facts, len(ob.data.loop_triangles)))
        print("TRI", ob.name, len(ob.data.loop_triangles))
    built[model] = obs
TOTAL = sum(t for obs in built.values() for (_, _, t) in obs)
print("TOTAL", TOTAL)
assert TOTAL <= TRI_LIMIT, "三角形が上限 %d をこえた: %d" % (TRI_LIMIT, TOTAL)


def bounds_of(obs):
    xs = [v.co.x for ob in obs for v in ob.data.vertices]
    ys = [v.co.y for ob in obs for v in ob.data.vertices]
    zs = [v.co.z for ob in obs for v in ob.data.vertices]
    return {"x0": round(min(xs), 2), "x1": round(max(xs), 2), "y0": round(min(ys), 2), "y1": round(max(ys), 2), "z0": round(min(zs), 2), "z1": round(max(zs), 2)}


# 台からはみ出さないこと（下宮 半径 8 の台・上宮 半径 6 の台。木の葉は少し外へ出てよい＝当たりなし）
for model, lim in (("Town13KamadoGegu", 8.6), ("Town13KamadoJogu", 6.0)):
    for (ob, _, _) in built[model]:
        far = max(math.hypot(v.co.x, v.co.y) for v in ob.data.vertices)
        print("REACH", ob.name, round(far, 2))
        assert far <= lim, "%s が台からはみ出す（%.2f > %.1f）" % (ob.name, far, lim)

if SIZE == 0:
    print("SHAPES OK")
    sys.exit(0)

plain = bpy.data.materials.new("TownSeasonPlain")
flat_pbr = bpy.data.materials.new("TownDazaifuPBR")  # 画像をつながない材質（FBX に画像の場所を入れない）。Studio で dazaifu の 4 枚をはる
report = {"_comment": "TOWN-031 竈門神社の下宮・上宮（town13_kamado_kit.py が書く）。座標 = その神社の (横 x, 奥 y, 高さ z)・studs。"
                      "基準点 = 神社の地面の真ん中（Origin_Marker）。正面 = -Y（FBX）。街に置く場所と向きは spots（Luau の Town13Kamado.SPOTS と同じ）。"
                      "当たりは src/server/Town13Kamado.luau",
          "texture_set": "dazaifu（TOWN-026 で上げ済み・新しい画像なし）", "spots": SPOTS, "files": [], "total_tris": TOTAL,
          "colliders": {"gegu": GEGU_COLLIDERS, "jogu": JOGU_COLLIDERS}}
for (model, meshes, fname, tex, spot) in GROUPS:
    obs = built[model]
    coll = bpy.data.collections.new(model)
    scene.collection.children.link(coll)
    for (ob, _, _) in obs:
        scene.collection.objects.unlink(ob)
        coll.objects.link(ob)
        ob.data.materials.clear()
        ob.data.materials.append(plain if model.endswith("Season") else flat_pbr)
    mk = bpy.data.meshes.new("Origin_Marker_" + model)
    q = 0.1
    mk.from_pydata([(x, y, z) for z in (-q, q) for y in (-q, q) for x in (-q, q)], [],
                   [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    mk.materials.append(plain if model.endswith("Season") else flat_pbr)
    mko = bpy.data.objects.new("Origin_Marker_" + model, mk)
    coll.objects.link(mko)
    path = os.path.join(OUT, fname)
    bpy.ops.object.select_all(action="DESELECT")
    for o in coll.objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = coll.objects[0]
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_mesh_modifiers=False, use_tspace=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
    data = open(path, "rb").read()
    for bad in (b"/home/", b"/tmp/", b"/root", b"C:\\Users", b"/Users/", b".png"):
        assert bad not in data, "FBX に PC の場所が入った: %r" % bad
    report["files"].append({"file": fname, "model": model, "spot": spot, "meshes": [ob.name for (ob, _, _) in obs],
                            "tris": sum(t for (_, _, t) in obs), "tris_each": {ob.name: t for (ob, _, t) in obs}, "bytes": len(data),
                            "sha256": hashlib.sha256(data).hexdigest(), "bounds": bounds_of([ob for (ob, _, _) in obs]), "texture": tex,
                            "solid": {ob.name: f for (ob, f, _) in obs}})
    print(model, report["files"][-1]["tris"], "tris", report["files"][-1]["sha256"][:12])
with open(os.path.join(OUT, "town13_kamado_kit.json"), "w", encoding="utf-8", newline="\n") as fh:
    json.dump(report, fh, ensure_ascii=False, indent=1)

# =============================== 確かめる絵（KAMADO_PREVIEW=1 のときだけ・書き出した後） ===============================
if os.environ.get("KAMADO_PREVIEW") != "1":
    sys.exit(0)
sys.path.insert(0, os.path.join(REPO, "docs", "proposals", "town13_kamado"))
import preview_kamado  # noqa: E402

preview_kamado.shoot(scene, built, SPOTS, flat_pbr, plain, os.environ.get("KAMADO_PREVIEW_DIR", os.path.join(REPO, "docs", "proposals", "town13_kamado")))
