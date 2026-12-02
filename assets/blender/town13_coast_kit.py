"""TOWN-037: 1/13 の新しい街のはしに足す「糸島の海辺」と「宗像・福津」の名所 5 つの見た目を作る。

- 西のはし（街の x 285〜340）: 桜井二見ヶ浦（白い鳥居と夫婦岩・大しめなわ）・芥屋の大門（柱状節理の岬と海のほら穴）・白糸の滝
- 東のはし（街の x −245〜−199）: 宮地嶽神社（123 段の石段・海までまっすぐの参道・大しめなわ）・宗像大社の辺津宮（鳥居・心字池と太鼓橋・
  神門・拝殿・流造の本殿・高宮祭場）
形は、公開されている寸法と配置（文章）から自分で決めた（写真のトレースなし）。紋・お札・名前の看板・字・ロゴは作らない。
1/13 にすると小さすぎる物（夫婦岩・しめなわ）は大きくし、大きすぎる物（芥屋の大門の高さ 64 m）は少し小さくした（README に表）。

画像は上げてある dazaifu の組（town13_dazaifu_kit.py の CELLS。岩はだ・石段・砂利・ひのきの皮・木・白・金〔わら〕・森）だけを使う。
滝の水 t13c_shiraito_Water だけは画像なし（色と透明はコードが付ける）。新しい画像なし。

使い方（pip の bpy か blender --background）:
    python assets/blender/town13_coast_kit.py -- <出力フォルダ>
出力: t13c_<名前>.fbx（1 つの FBX = 1 つのメッシュ）と t13c_kit.json（三角形・大きさ・基準点・SHA-256・閉じた形の検査）。
基準点 = Blender の原点 = 下の BASE の街の座標（高さ y = 0）。Blender の X = 街の x・Y = 街の z・Z = 高さ（turn = 0 で置く）。
置く場所と当たりは src/server/Town13Coast.luau（同じ BASE を使う）。道具（Mesh・box・rings など）は town13_ohori_kit.py の前半を読む。
"""
import hashlib
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(HERE, "town13_ohori_kit.py"), encoding="utf-8").read()
_ns = {"__name__": "town13_coast_tools", "__file__": os.path.join(HERE, "town13_ohori_kit.py")}
exec(compile(_src[:_src.index("# ======== ここから上は town13_beach_kit.py も読む")], "town13_ohori_kit.py", "exec"), _ns)
globals().update({k: v for k, v in _ns.items() if not k.startswith("__")})
import bpy  # noqa: E402

# ---- dazaifu の組の置き場所（town13_dazaifu_kit.py と同じ。ファイルの文字とくらべて確かめる） ----
_dz = open(os.path.join(HERE, "town13_dazaifu_kit.py"), encoding="utf-8").read()
DZ_NAMES = [
    ["rock", "grass", "soil", "stone", "gravel"],
    ["hiwada", "kawara", "verm", "gold", "bronze"],
    ["honden", "renji", "shopfront", "machiya", "wood"],
    ["glass", "metal", "foliage", "forest", "white"],
]
for _row in DZ_NAMES:
    assert ("[" + ", ".join('"%s"' % n for n in _row) + "]") in _dz, "dazaifu の組の並びが変わった"
assert "CELL = 140" in _dz and "CELLS = {n: (32 + 204 * c, 32 + 204 * r, CELL, CELL)" in _dz, "dazaifu の組の置き場所が変わった"
DAZ = {n: (32 + 204 * c, 32 + 204 * r, 140, 140) for r, row in enumerate(DZ_NAMES) for c, n in enumerate(row)}
PLAIN = {"plain": (0, 0, 1024, 1024)}

# 部品ごとの基準点（街の座標 x, z）。src/server/Town13Coast.luau の MESHES と同じ数
BASE = {
    "t13c_futami": (300.0, -4.0),  # 二見ヶ浦の白い鳥居の 2 本の柱のまん中（海の中）
    "t13c_keya": (326.0, 0.0),  # 芥屋の大門のほら穴の口のまん中（岸の線）
    "t13c_shiraito": (330.0, 190.0),  # 白糸の滝の崖
    "t13c_shiraito_Water": (330.0, 190.0),  # 滝の水（画像なし）
    "t13c_miyajidake": (-222.0, 0.0),  # 宮地嶽神社の参道のはし（浜）
    "t13c_munakata": (-222.0, 104.0),  # 宗像大社の参道のはし
}
SET_OF = {n: ("plain" if n.endswith("_Water") else "dazaifu") for n in BASE}
parts = {}


def part(name):
    m = Mesh(name, PLAIN if SET_OF[name] == "plain" else DAZ)
    parts[name] = m
    return m


SEABED = -2.2  # 海の底（FukuokaTown の SEABED_TOP）


# ======== 道具 ========
def gable(m, x0, x1, y0, y1, z0, h, ridge_x=True, roof="hiwada", gable_cell="wood", ridge_at=0.5):
    """切妻の屋根（閉じた三角柱）。ridge_x = 棟が X の向き。ridge_at = 棟の位置（0〜1。流造は前を長くする）"""
    m.new_shell()
    if ridge_x:
        yr = y0 + (y1 - y0) * ridge_at
        a, b, c, d = (x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)
        r0, r1 = (x0, yr, z0 + h), (x1, yr, z0 + h)
        m.poly([a, b, r1, r0], roof, QUAD)
        m.poly([c, d, r0, r1], roof, QUAD)
        m.poly([d, a, r0], gable_cell, [(0, 0), (1, 0), (0.5, 1)])
        m.poly([b, c, r1], gable_cell, [(0, 0), (1, 0), (0.5, 1)])
        m.poly([d, c, b, a], roof)
    else:
        xr = x0 + (x1 - x0) * ridge_at
        a, b, c, d = (x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)
        r0, r1 = (xr, y0, z0 + h), (xr, y1, z0 + h)
        m.poly([b, c, r1, r0], roof, QUAD)
        m.poly([d, a, r0, r1], roof, QUAD)
        m.poly([a, b, r0], gable_cell, [(0, 0), (1, 0), (0.5, 1)])
        m.poly([c, d, r1], gable_cell, [(0, 0), (1, 0), (0.5, 1)])
        m.poly([d, c, b, a], roof)


def torii(m, cx, cy, z0, H, span, cell, kasagi_cell=None, r=0.26, foot=None):
    """鳥居（柱は X にならぶ・正面は Y）。H = 笠木の下までの高さ。foot = 根まきの (高さ, 置き場所)"""
    kc = kasagi_cell or cell
    th = r * 1.3
    for s in (-1, 1):
        x = cx + s * span / 2
        if foot:
            rings(m, [ring(r * 1.35, 6, z0, x, cy), ring(r * 1.35, 6, z0 + foot[0], x, cy)], [foot[1]], foot[1], foot[1])
            rings(m, [ring(r * 1.05, 6, z0 + foot[0], x, cy), ring(r * 0.95, 6, z0 + H, x, cy)], [cell], cell, cell)
        else:
            rings(m, [ring(r * 1.05, 6, z0, x, cy), ring(r * 0.95, 6, z0 + H, x, cy)], [cell], cell, cell)
    w = span / 2 + r * 4.2
    # 笠木（はしが少し上がる 3 つの折れ）
    m.new_shell()
    xs = [cx - w, cx - span * 0.32, cx + span * 0.32, cx + w]
    lift = [th * 0.6, 0.0, 0.0, th * 0.6]
    yw = th * 0.75
    lo = [((xs[k], cy - yw, z0 + H + lift[k]), (xs[k], cy + yw, z0 + H + lift[k])) for k in range(4)]
    hi = [((xs[k], cy - yw - 0.05, z0 + H + th + lift[k]), (xs[k], cy + yw + 0.05, z0 + H + th + lift[k])) for k in range(4)]
    for k in range(3):
        m.poly([lo[k][0], lo[k + 1][0], hi[k + 1][0], hi[k][0]], kc)
        m.poly([lo[k + 1][1], lo[k][1], hi[k][1], hi[k + 1][1]], kc)
        m.poly([hi[k][0], hi[k + 1][0], hi[k + 1][1], hi[k][1]], kc)
        m.poly([lo[k][1], lo[k + 1][1], lo[k + 1][0], lo[k][0]], kc)
    m.poly([lo[0][1], lo[0][0], hi[0][0], hi[0][1]], kc)
    m.poly([lo[3][0], lo[3][1], hi[3][1], hi[3][0]], kc)
    box(m, cx - span / 2 - r * 2.6, cx + span / 2 + r * 2.6, cy - th * 0.45, cy + th * 0.45, z0 + H * 0.74, z0 + H * 0.74 + th * 0.8, cell)  # 貫
    box(m, cx - th * 0.4, cx + th * 0.4, cy - th * 0.35, cy + th * 0.35, z0 + H * 0.74 + th * 0.8, z0 + H, cell)  # 額束（字なし）


def rock(m, x, y, z0, z1, r, n=9, seed=0, cell="rock", top="grass", lean=(0.0, 0.0)):
    """でこぼこの岩（輪 4 つ・上はしぼる）"""
    wob = [0.86 + 0.28 * ((math.sin(seed * 12.9898 + k * 78.233) * 43758.5453) % 1.0) for k in range(n)]
    h = z1 - z0
    rs = []
    for k, (t, s) in enumerate(((0.0, 1.0), (0.35, 1.06), (0.75, 0.86), (1.0, 0.5))):
        rs.append(ring(r * s, n, z0 + h * t, x + lean[0] * t, y + lean[1] * t, spin=seed, wob=wob))
    rings(m, rs, [cell, cell, cell], top, cell)


def hexcol(m, x, y, z0, z1, r, spin=0.0, side="rock", top="stone"):
    """柱状節理の六角の柱"""
    rings(m, [ring(r, 6, z0, x, y, spin), ring(r, 6, z1, x, y, spin)], [side], top, side)


def cedar(m, x, y, z0, h, r=1.0):
    """すぎ（細い幹ととがった葉）"""
    post(m, x, y, z0, z0 + h * 0.3, 0.14, "wood", n=5)
    cone(m, [ring(r, 6, z0 + h * 0.22, x, y), ring(r * 0.62, 6, z0 + h * 0.62, x, y, math.pi / 6)], (x, y, z0 + h), ["foliage"], "foliage", "foliage")


def rope(m, xa, xb, y, za, zb, sag, thick, cell="gold", n=6):
    """たれた大しめなわ（まん中が太い角の縄）"""
    pts = []
    for k in range(n + 1):
        t = k / n
        pts.append((xa + (xb - xa) * t, y, za + (zb - za) * t - sag * 4 * t * (1 - t)))
    for k in range(n):
        t = (k + 0.5) / n
        w = thick * (0.7 + 0.6 * math.sin(math.pi * t))
        a, b = pts[k], pts[k + 1]
        bar(m, (a[0], a[1], a[2] - w / 2), (b[0], b[1], b[2] - w / 2), w, w, cell)
    return pts


def wedge(m, x0, x1, ya, yb, za, zb, base=0.0, side="forest", top="grass"):
    """Y の向きにのぼる坂（ya で高さ za・yb で zb。下は base）。閉じた形"""
    m.new_shell()
    za, zb = max(za, base + 0.05), max(zb, base + 0.05)  # 高さ 0 の辺は作らない（閉じた形のまま）
    p = [(x0, ya, base), (x1, ya, base), (x1, yb, base), (x0, yb, base)]
    q = [(x0, ya, za), (x1, ya, za), (x1, yb, zb), (x0, yb, zb)]
    m.poly([p[3], p[2], p[1], p[0]], side)
    m.poly([q[0], q[1], q[2], q[3]], top)
    m.poly([p[0], p[1], q[1], q[0]], side)
    m.poly([p[1], p[2], q[2], q[1]], side)
    m.poly([p[2], p[3], q[3], q[2]], side)
    m.poly([p[3], p[0], q[0], q[3]], side)


# ======== 1. 桜井二見ヶ浦（白い鳥居・夫婦岩・大しめなわ） ========
# 公開の数: 夫婦岩は岸から約 150 m 沖・男岩 11.8 m・女岩 11.2 m・大しめなわ 長さ約 30 m。鳥居は白く、浜の先の海の中に立つ。
# 1/13 では岩が 3.2 studs と小さいので約 1.7 倍、沖の距離は見えない壁（z −11）の外の z −20 に縮めた（鳥居ごしに岩が見える向き）。
m = part("t13c_futami")
torii(m, 0.0, 0.0, SEABED, 7.0, 4.6, "white", foot=(1.2, "white"))  # 海の底から笠木の下まで 7（水の上に 5.6 見える）
FY = -16.0  # 夫婦岩（街の z −20）
rock(m, -2.9, FY, SEABED, 6.2, 2.0, n=9, seed=1, top="foliage", lean=(-0.3, 0.2))  # 男岩（上に木）
rock(m, 2.9, FY, SEABED, 5.5, 1.8, n=9, seed=2, top="grass", lean=(0.3, 0.1))  # 女岩
rock(m, 0.6, FY - 2.4, SEABED, -0.3, 0.9, n=6, seed=3, top="rock")  # 低い岩（波の間）
pts = rope(m, -1.6, 1.7, FY + 0.3, 4.3, 3.9, 0.7, 0.36)
for t in (0.25, 0.5, 0.75):  # たれさがるわらの房
    p = pts[round(t * 6)]
    box(m, p[0] - 0.06, p[0] + 0.06, p[1] - 0.06, p[1] + 0.06, p[2] - 0.75, p[2] - 0.15, "gold")

# ======== 2. 芥屋の大門（柱状節理の岬と、海へ口を開けたほら穴） ========
# 公開の数: 高さ 64 m・ほら穴の奥行き 90 m・口の幅 10 m。玄武岩の六角の柱が集まった岬で、上は木でおおわれる。
# 1/13 の高さ 17.6 を 13 に（遊ぶ場所の大きさ）、口の幅は 2.7 → 2.8・奥行きは 25 → 14（陸の z 6 まで）。南の陸の側は、柱が段になって登れる。
m = part("t13c_keya")
TOP = 13.0
CAVE_W, CAVE_H, CAVE_IN = 1.4, 7.0, 6.0  # 口の半分の幅・高さ・奥（Y）
box(m, -12.0, -CAVE_W, -8.0, 12.0, SEABED, TOP, "rock", top="forest")  # 西の岩
box(m, CAVE_W, 12.0, -8.0, 12.0, SEABED, TOP, "rock", top="forest")  # 東の岩
box(m, -CAVE_W, CAVE_W, -8.0, CAVE_IN, CAVE_H, TOP, "rock", top="forest", bottom="rock")  # ほら穴の天井
box(m, -CAVE_W, CAVE_W, CAVE_IN, 12.0, SEABED, TOP, "rock", top="forest")  # ほら穴の奥
# 海の側の柱（口の左右・高さがそろわない六角）
HX = [-11.2, -9.6, -8.0, -6.4, -4.8, -3.2, 3.2, 4.8, 6.4, 8.0, 9.6, 11.2]
for i, x in enumerate(HX):
    hh = TOP - 1.6 + 2.6 * abs(math.sin(i * 1.7))
    hexcol(m, x, -8.55, SEABED, hh, 0.92, spin=0.3 * i)
# 口のまわりの柱（口をかこむ 2 本は高い）
for s in (-1, 1):
    hexcol(m, s * (CAVE_W + 0.75), -8.9, SEABED, TOP + 1.0, 0.8, spin=0.5)
# 東西の面の柱（海から陸へ、少しずつ低い）
for s in (-1, 1):
    for k, y in enumerate((-6.0, -1.6, 2.8, 7.2)):
        hexcol(m, s * 12.55, y, SEABED, TOP - 1.3 * k - 0.4, 0.92, spin=0.4 * k)
# 南（陸）の側の、登れる柱の段（x 3〜10・高さ 2.2 → 11）
STEP_H = [2.2, 4.4, 6.6, 8.8, 11.0]
for k, h in enumerate(STEP_H):
    y = 12.0 + 1.6 * (len(STEP_H) - k) - 0.8
    for x in (4.6, 7.8):
        hexcol(m, x + (k % 2) * 0.8, y, 0.0, h, 0.92, spin=0.2 * k)

# ======== 3. 白糸の滝（崖・滝つぼの岩・登れる岩の段・すぎ） ========
# 公開の数: 落差 24 m（幅は細い糸のような流れ）。1/13 で 6.6 → 10（崖の上に登って見下ろせる高さ）。滝は街の側（東 = −X）を向く。
m = part("t13c_shiraito")
box(m, -6.0, 10.0, -18.0, 18.0, 0.0, 10.0, "rock", top="forest")  # 崖
box(m, -8.0, -6.0, -18.0, -3.4, 0.0, 8.6, "rock", top="grass")  # 崖の出っぱり（滝の左右）
box(m, -8.0, -6.0, 3.4, 18.0, 0.0, 8.0, "rock", top="grass")
for k, (x, y, r, h) in enumerate(((-15.6, -5.2, 0.9, 0.9), (-16.2, -1.0, 0.7, 0.7), (-16.0, 3.4, 0.9, 1.0), (-13.2, 6.4, 0.8, 0.8),
                                  (-10.0, 6.8, 1.0, 1.2), (-12.6, -7.2, 0.9, 1.0), (-9.6, -7.0, 0.8, 0.9))):
    rock(m, x, y, -0.1, h, r, n=6, seed=10 + k, top="rock")  # 滝つぼのまわりの岩
for k, (x0, x1, h) in enumerate(((-18.0, -14.0, 2.0), (-14.0, -10.0, 4.0), (-10.0, -8.0, 6.0))):  # 登れる岩の段（南の側・崖の出っぱり 8 へ）
    box(m, x0, x1, 9.0 + k * 0.6, 16.0, 0.0, h, "rock", top="grass")
for (x, y, h) in ((2.0, -12.0, 5.5), (5.0, 2.0, 6.2), (1.0, 12.0, 5.0)):
    cedar(m, x, y, 10.0, h, r=1.1)
for (x, y) in ((-11.0, -10.5), (-17.5, 6.0)):
    puff(m, x, y, 0.0, 1.0, 1.3, cell="foliage")
m = part("t13c_shiraito_Water")  # 滝の水（画像なし・色と透明はコード）。崖の面から少しはなす
box(m, -6.32, -6.12, -2.1, 2.1, 0.25, 9.95, "plain")
box(m, -6.32, -5.2, -2.1, 2.1, 9.95, 10.08, "plain")  # 崖の上の口
box(m, -9.2, -6.32, -2.8, 2.8, 0.06, 0.24, "plain")  # 滝つぼのしぶき

# ======== 4. 宮地嶽神社（浜の鳥居・海までまっすぐの参道・123 段の石段・上の鳥居・拝殿の大しめなわ・本殿） ========
# 公開の特ちょう: 町から石段を上った所に社があり、石段の上から海までまっすぐの参道が見える（夕日の道）。拝殿の大しめなわは
# 直径 2.6 m・長さ 11 m（1/13 で 0.7 × 3.0 → 1.0 × 7.6 に大きく）。123 段は、1 段 3 段分の 41 段で見せる（3 つの流れと 2 つのおどり場）。
m = part("t13c_miyajidake")
torii(m, 0.0, 4.0, 0.0, 5.0, 4.8, "stone", r=0.3, foot=(0.5, "stone"))  # 浜の石の鳥居
slab(m, -2.0, 2.0, 2.0, 40.0, 0.0, 0.06, "stone", side="stone", step=6.0)  # 参道の石だたみ
RISE, Y0, Y1 = 6.0, 40.0, 54.0
FLIGHTS = [14, 14, 13]
LAND = 1.0
run = (Y1 - Y0 - LAND * (len(FLIGHTS) - 1)) / sum(FLIGHTS)
step_h = RISE / sum(FLIGHTS)
y, z = Y0, 0.0
for fi, n in enumerate(FLIGHTS):
    for k in range(n):
        z += step_h
        last = (k == n - 1 and fi < len(FLIGHTS) - 1)
        y1 = y + run + (LAND if last else 0.0)
        box(m, -2.2, 2.2, y, y1, 0.0, z, "stone")  # 1 段（3 段分）
        y = y1
assert abs(y - Y1) < 1e-6 and abs(z - RISE) < 1e-6
for s in (-1, 1):  # 石段の両がわの低い石のかべ（坂）
    wedge(m, s * 2.2 if s > 0 else -2.6, 2.6 if s > 0 else -2.2, Y0, Y1, 0.45, RISE + 0.45, side="stone", top="stone")
    # 石段の左右の、木のしげる坂
    wedge(m, 2.6 if s > 0 else -16.0, 16.0 if s > 0 else -2.6, Y0 + 4.0, Y1, 0.0, RISE)
box(m, -16.0, 16.0, Y1, 92.0, 0.0, RISE, "forest", top="gravel")  # 山の上の境内（白い砂利）
torii(m, 0.0, 56.5, RISE, 4.2, 4.0, "stone", r=0.26, foot=(0.4, "stone"))  # 上の鳥居
# 拝殿（正面 = 海の側 −Y）。木のかべ・白い上のかべ・ひのきの皮の屋根
box(m, -6.0, 6.0, 64.0, 70.0, RISE, RISE + 0.5, "stone")  # 基だん
box(m, -5.6, 5.6, 64.4, 69.6, RISE + 0.5, RISE + 2.2, "wood")
box(m, -5.6, 5.6, 64.4, 69.6, RISE + 2.2, RISE + 2.9, "white")
gable(m, -6.6, 6.6, 63.2, 70.8, RISE + 2.9, 2.3, ridge_x=True)
rope(m, -3.8, 3.8, 63.0, RISE + 2.75, RISE + 2.75, 0.35, 1.0, n=5)  # 大しめなわ
for x in (-2.0, 0.0, 2.0):  # しめなわの房
    box(m, x - 0.12, x + 0.12, 62.9, 63.1, RISE + 1.0, RISE + 2.1, "gold")
# 本殿（拝殿のうしろ・高い床）
box(m, -4.2, 4.2, 74.0, 82.0, RISE, RISE + 0.8, "wood")
box(m, -3.6, 3.6, 74.6, 81.4, RISE + 0.8, RISE + 3.0, "honden")
gable(m, -4.6, 4.6, 73.2, 82.8, RISE + 3.0, 2.6, ridge_x=True)
for (x, yy) in ((-12.0, 60.0), (12.0, 62.0), (-11.0, 84.0), (11.5, 86.0)):
    cedar(m, x, yy, RISE, 6.0, r=1.3)

# ======== 5. 宗像大社 辺津宮（鳥居・心字池と太鼓橋・神門と玉垣・拝殿・流造の本殿・高宮祭場） ========
# 公開の特ちょう: 参道の先に心字池と太鼓橋、神門、拝殿、本殿（五間社流造・こけら / ひのきの皮のような屋根）。本殿のうしろの山に、
# 社のない古い祭りの場（高宮祭場）。ぬってない木の色。1/13 の大きさ（本殿は約 16 m → 4.4）を少し大きくした（8.4）。
m = part("t13c_munakata")
torii(m, 0.0, 2.0, 0.0, 5.0, 5.2, "wood", r=0.3, foot=(0.5, "stone"))  # 木の鳥居
slab(m, -1.8, 1.8, 0.5, 11.0, 0.0, 0.06, "stone", side="stone", step=5.5)
slab(m, -1.8, 1.8, 19.0, 34.0, 0.0, 0.06, "stone", side="stone", step=5.0)
# 太鼓橋（池 Y 12〜18 をこえる・てっぺん 1.1）
BR = [(11.0, 0.0), (13.0, 0.75), (15.0, 1.1), (17.0, 0.75), (19.0, 0.0)]
for k in range(4):
    (ya, za), (yb, zb) = BR[k], BR[k + 1]
    bar(m, (0.0, ya, za - 0.25), (0.0, yb, zb - 0.25), 3.2, 0.25, "wood")
    for s in (-1, 1):
        bar(m, (s * 1.5, ya, za + 0.55), (s * 1.5, yb, zb + 0.55), 0.14, 0.14, "wood")
# 神門（4 本の柱・切妻）と玉垣（低い木の垣・前は神門の左右）
for (x, yy) in ((-2.4, 25.4), (2.4, 25.4), (-2.4, 27.6), (2.4, 27.6)):
    post(m, x, yy, 0.0, 3.0, 0.22, "wood", n=6)
box(m, -2.8, 2.8, 25.0, 28.0, 3.0, 3.4, "wood")
gable(m, -3.6, 3.6, 24.4, 28.6, 3.4, 1.7, ridge_x=True)
for (x0, x1, y0, y1) in ((-12.0, -2.8, 26.3, 26.7), (2.8, 12.0, 26.3, 26.7), (-12.0, -11.6, 26.7, 56.0), (11.6, 12.0, 26.7, 56.0), (-11.6, 11.6, 55.6, 56.0)):
    box(m, x0, x1, y0, y1, 0.0, 1.1, "wood", top="hiwada")
# 拝殿
box(m, -5.4, 5.4, 34.0, 40.0, 0.0, 0.5, "stone")
box(m, -5.0, 5.0, 34.4, 39.6, 0.5, 2.6, "renji")
gable(m, -6.0, 6.0, 33.4, 40.6, 2.6, 2.1, ridge_x=True)
# 本殿（高い床・五間の流造: 前の屋根が長い）
box(m, -5.2, 5.2, 44.0, 52.0, 0.0, 0.9, "wood")
box(m, -4.6, 4.6, 45.6, 51.4, 0.9, 3.2, "honden")
gable(m, -5.6, 5.6, 42.4, 52.6, 3.2, 2.4, ridge_x=True, ridge_at=0.68)
box(m, -4.4, 4.4, 44.0, 45.6, 0.9, 1.2, "wood")  # 前のえん
# 高宮祭場（社のない古い祭りの場: 低い石のかこい・白い砂利・大きな木）
for (x0, x1, y0, y1) in ((-4.0, 4.0, 58.0, 58.4), (-4.0, 4.0, 65.6, 66.0), (-4.0, -3.6, 58.4, 65.6), (3.6, 4.0, 58.4, 65.6)):
    box(m, x0, x1, y0, y1, 0.0, 0.45, "stone", top="stone")
post(m, 0.0, 62.0, 0.0, 2.6, 0.35, "wood", n=6)
puff(m, 0.0, 62.0, 2.0, 2.4, 3.6, cell="foliage", n=7)
for (x, yy) in ((-9.0, 8.0), (9.0, 8.0), (-15.0, 40.0), (15.0, 46.0), (8.0, 62.0)):
    cedar(m, x, yy, 0.0, 6.5, r=1.3)

# ======== 書き出し（部品ごとに 1 つの FBX・原点の目印なし） ========
report = {"_comment": "TOWN-037 糸島と宗像の名所（town13_coast_kit.py が書く）。1 つの FBX = 1 つのメッシュ。基準点 = Blender の原点 = base（街の座標・高さ 0）。"
                      "min_studs / max_studs = 基準点から見た外わく（Blender の向き: X = 街の x・Y = 街の z・Z = 高さ）。set = dazaifu（上げ済み）か plain（画像なし）",
          "parts": {}}
for name, mesh in parts.items():
    ob = mesh.done(scene.collection)
    info = export_group(name, [ob], name + ".fbx", SET_OF[name])
    for o in list(bpy.data.collections[name].objects):
        if o.name.startswith("Origin_Marker"):
            bpy.data.objects.remove(o)
    path = os.path.join(OUT, name + ".fbx")
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_tspace=True, use_mesh_modifiers=False, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
    data = open(path, "rb").read()
    for bad in (b"/home/", b"/root", b"/tmp/", b"C:\\Users", b"/Users/", b".png"):
        assert bad not in data, "FBX に PC の場所か画像が入った: %r" % bad
    lo = [round(min(v.co[k] for v in ob.data.vertices), 3) for k in range(3)]
    hi = [round(max(v.co[k] for v in ob.data.vertices), 3) for k in range(3)]
    report["parts"][name] = {"base_town_xz": list(BASE[name]), "triangles": info["tris"], "min_studs": lo, "max_studs": hi,
                             "bounds_studs": [round(hi[k] - lo[k], 3) for k in range(3)], "set": SET_OF[name], "uv_in_0_1": info["uv_in_0_1"],
                             "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest(), "solid": info["solid"]}
    print(name, info["tris"], "tris", lo, hi, report["parts"][name]["sha256"][:12])
report["placed_tris"] = sum(p["triangles"] for p in report["parts"].values())
print("PLACED", report["placed_tris"])
assert report["placed_tris"] <= 4000, "このスレッドの上限 +4,000 三角形をこえた: %d" % report["placed_tris"]
with open(os.path.join(OUT, "t13c_kit.json"), "w", encoding="utf-8", newline="\n") as fh:
    json.dump(report, fh, ensure_ascii=False, indent=1)
