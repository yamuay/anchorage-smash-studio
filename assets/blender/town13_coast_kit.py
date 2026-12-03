"""TOWN-037: 1/13 の新しい街のはしに足す「糸島の海辺」と「宗像・福津」の名所 5 つの見た目を作る（v2: 2026-12-03 に、丸い岩・山・木・水・反った屋根に作り直した）。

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
    "t13c_miyajidake": (-262.0, 0.0),  # 宮地嶽神社の参道のはし（浜）。TOWN-038 で 40 だけ左へ
    "t13c_munakata": (-262.0, 175.0),  # 宗像大社の参道のはし。TOWN-038 で左へ 40・南へ 71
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


# ======== v2 の道具（丸い形・なめらかな面） ========
# v1 は箱と角柱だけで、Studio で「角ばって見える」（オーナー 2026-12-03）。v2 では、岩・山・木・水を、点を共有した丸い形にして
# 面をなめらか（smooth）にする。社の屋根は反りのある曲面にする。当たり（Town13Coast.luau）は v1 と同じ。


def nz(x, y, seed=0.0):
    """なめらかなでこぼこ（−1〜1）。乱数を使わず、毎回同じ形になる"""
    return (math.sin(x * 1.7 + seed * 3.1) * math.cos(y * 1.3 - seed * 1.7) * 0.5
            + math.sin(x * 3.9 - y * 2.7 + seed * 5.3) * 0.3 + math.cos(x * 7.1 + y * 6.3 + seed) * 0.2)


class Smooth:
    """with Smooth(m): の中で作った面を、なめらかな面にする"""

    def __init__(self, m):
        self.m = m

    def __enter__(self):
        self.m.smooth = True

    def __exit__(self, *a):
        self.m.smooth = False


class SMesh(Mesh):
    """Mesh（town13_ohori_kit.py）に、なめらかな面の印を足した物"""

    def __init__(self, name, cells):
        super().__init__(name, cells)
        self.smooth = False
        self.flip = False

    def poly(self, pts, cell, uvs=None):
        dense = (uvs is None or uvs == QUAD) and cell in DENSE and self.cells is DAZ2
        if self.flip:
            pts = list(reversed(pts))
            uvs = list(reversed(uvs)) if uvs else None
        if dense:
            uvs = dense_uv(pts, cell)
        super().poly(pts, cell, uvs)
        if self.smooth:
            self.bm.faces.ensure_lookup_table()
            self.bm.faces[-1].smooth = True

    def done(self, coll):
        bmesh.ops.triangulate(self.bm, faces=[f for f in self.bm.faces if len(f.verts) > 4])
        self.bm.normal_update()
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        ob = bpy.data.objects.new(self.name, me)
        coll.objects.link(ob)
        return ob


# v2: 岩は、dazaifu の rock の置き場所（石垣の模様）全体ではなく、1 つの石の中（目地の線のない所・こけの点がある灰色）だけを
# くり返してはる。石垣に見えず、自然の岩はだに見える。画像は上げてある物のまま
DAZ2 = dict(DAZ)
DAZ2["rock"] = (DAZ["rock"][0] + 66, DAZ["rock"][1] + 63, 30, 14)
DAZ2["basalt"] = (DAZ["rock"][0], DAZ["rock"][1], 140, 88)  # rock の下の石の所（上の草は入れない）。暗い線が、柱の割れ目・崖の地層に見える
# 置き場所が小さいので、面ごとに置き場所の全体へ広げると、同じ絵が面の数だけ四角くならぶ。岩・木の葉は、面の大きさ（studs）に
# 合わせた広さ（DENSE = 1 studs あたりの画素）だけを、面ごとにずらした所から取る（もようの細かさがそろい、つぎ目が目立たない）
DENSE = {"rock": 7.0, "basalt": 8.0, "foliage": 9.0, "forest": 9.0, "grass": 9.0, "soil": 9.0}


def dense_uv(pts, cell):
    a = [pts[1][k] - pts[0][k] for k in range(3)]
    b = [pts[-1][k] - pts[0][k] for k in range(3)]
    n = (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
    la = math.sqrt(sum(c * c for c in a)) or 1e-9
    u = [c / la for c in a]
    ln = math.sqrt(sum(c * c for c in n)) or 1e-9
    nn = [c / ln for c in n]
    v = (nn[1] * u[2] - nn[2] * u[1], nn[2] * u[0] - nn[0] * u[2], nn[0] * u[1] - nn[1] * u[0])
    pu = [sum((p[k] - pts[0][k]) * u[k] for k in range(3)) for p in pts]
    pv = [sum((p[k] - pts[0][k]) * v[k] for k in range(3)) for p in pts]
    w, h = DAZ2[cell][2], DAZ2[cell][3]
    su = min(1.0, (max(pu) - min(pu)) * DENSE[cell] / w)
    sv = min(1.0, (max(pv) - min(pv)) * DENSE[cell] / h)
    cx = sum(p[0] for p in pts) / len(pts)
    cy = sum(p[1] for p in pts) / len(pts)
    cz = sum(p[2] for p in pts) / len(pts)
    r1 = (math.sin(cx * 12.9898 + cy * 78.233 + cz * 37.719) * 43758.5453) % 1.0
    r2 = (math.sin(cx * 39.346 + cy * 11.135 + cz * 83.155) * 24634.6345) % 1.0
    ou, ov = r1 * (1.0 - su), r2 * (1.0 - sv)
    du, dv = (max(pu) - min(pu)) or 1e-9, (max(pv) - min(pv)) or 1e-9
    return [(ou + (q - min(pu)) / du * su, ov + (r - min(pv)) / dv * sv) for q, r in zip(pu, pv)]


def part(name):  # noqa: F811（v2: なめらかな面を使える Mesh）
    m = SMesh(name, PLAIN if SET_OF[name] == "plain" else DAZ2)
    parts[name] = m
    return m


def blob(m, cx, cy, cz, rx, ry, rz, nu=8, nv=5, cell="rock", top=None, seed=0.0, amp=0.14, zmin=None, flat_top=0.0):
    """丸い岩・木の葉のかたまり（でこぼこの玉）。zmin = 下をたいらに切る高さ。top = 上を向いた面の置き場所"""
    m.new_shell()
    rings_ = []
    for j in range(1, nv):
        th = math.pi * j / nv
        ring_ = []
        for i in range(nu):
            ph = 2 * math.pi * i / nu + seed
            k = 1.0 + amp * nz(math.cos(ph) * 2 + j, math.sin(ph) * 2 - j, seed)
            x = cx + rx * k * math.sin(th) * math.cos(ph)
            y = cy + ry * k * math.sin(th) * math.sin(ph)
            z = cz + rz * k * math.cos(th)
            if flat_top and z > cz + rz * (1 - flat_top):
                z = cz + rz * (1 - flat_top) + (z - cz - rz * (1 - flat_top)) * 0.3
            if zmin is not None:
                z = max(z, zmin)
            ring_.append((x, y, z))
        rings_.append(ring_)
    north = (cx, cy, cz + rz * (1 - flat_top * 0.7))
    south = (cx, cy, max(cz - rz, zmin) if zmin is not None else cz - rz)

    def pick(pts):
        if top is None:
            return cell
        a = [pts[1][k] - pts[0][k] for k in range(3)]
        b = [pts[2][k] - pts[0][k] for k in range(3)]
        n = (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
        ln = math.sqrt(sum(c * c for c in n)) or 1
        return top if n[2] / ln > 0.55 else cell

    with Smooth(m):
        for i in range(nu):
            j2 = (i + 1) % nu
            t = [north, rings_[0][i], rings_[0][j2]]
            m.poly(t, pick(t), [(0.5, 1), (0, 0), (1, 0)])
        for r in range(nv - 2):
            for i in range(nu):
                j2 = (i + 1) % nu
                q = [rings_[r][i], rings_[r + 1][i], rings_[r + 1][j2], rings_[r][j2]]
                m.poly(q, pick(q), QUAD)
        for i in range(nu):
            j2 = (i + 1) % nu
            t = [south, rings_[-1][j2], rings_[-1][i]]
            m.poly(t, cell, [(0.5, 1), (0, 0), (1, 0)])


def terrain(m, xs, ys, h, base, top="grass", side="rock", smooth=True, refine=False):
    """たいらでない地面のかたまり（上 = h(x, y) の格子・まわりと下は base まで）。xs・ys = 格子の線（小さい順）"""
    m.new_shell()
    if refine:  # 格子の線の間に 1 本ずつ足して、なめらかに
        xs = [v for a, b in zip(xs, xs[1:]) for v in (a, (a + b) / 2)] + [xs[-1]]
        ys = [v for a, b in zip(ys, ys[1:]) for v in (a, (a + b) / 2)] + [ys[-1]]
    nx, ny = len(xs), len(ys)
    H = [[h(xs[i], ys[j]) for j in range(ny)] for i in range(nx)]
    P = lambda i, j: (xs[i], ys[j], H[i][j])  # noqa: E731
    B = lambda i, j: (xs[i], ys[j], base)  # noqa: E731
    with Smooth(m):
        for i in range(nx - 1):
            for j in range(ny - 1):
                m.poly([P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)], top, QUAD)
    # まわり（角ばった面のまま。地面の下にかくれる所が多い）
    for i in range(nx - 1):
        m.poly([B(i, 0), B(i + 1, 0), P(i + 1, 0), P(i, 0)], side)
        m.poly([B(i + 1, ny - 1), B(i, ny - 1), P(i, ny - 1), P(i + 1, ny - 1)], side)
    for j in range(ny - 1):
        m.poly([B(nx - 1, j), B(nx - 1, j + 1), P(nx - 1, j + 1), P(nx - 1, j)], side)
        m.poly([B(0, j + 1), B(0, j), P(0, j), P(0, j + 1)], side)
    loop = [B(i, 0) for i in range(nx)] + [B(nx - 1, j) for j in range(1, ny)] + [B(i, ny - 1) for i in range(nx - 2, -1, -1)] + [B(0, j) for j in range(ny - 2, 0, -1)]
    m.poly(list(reversed(loop)), side)


def cliff(m, ys, front, back_x, levels, caps, seed=0.0, cell="rock", top="grass", lean=0.4, amp=0.35):
    """崖のかたまり。ys = 横の線。front(y) = (前の x, 前の上の高さ)。caps(y) = 上の面の点 [(x, z), ...]（前から後ろへ）。
    前の面は levels 段で、でこぼこと、上へ行くほど後ろへたおれる。後ろは back_x のたいらな面"""
    m.new_shell()
    m.flip = True  # 下の面の並びは、すべて内向きに書いたので、まとめて裏返す
    N = len(ys)
    F, Bk = [], []
    for i, y in enumerate(ys):
        xf, zf = front(y)
        col, colb = [], []
        for k in range(levels + 1):
            t = k / levels
            z = -0.1 + (zf + 0.1) * t
            e = 0.0 if (i in (0, N - 1) or k in (0, levels)) else amp * nz(y * 0.6, t * 5, seed)
            col.append((xf + lean * t + e, y, z))
            colb.append((back_x, y, z))
        F.append(col)
        Bk.append(colb)
    C = [[(x, ys[i], z) for (x, z) in caps(ys[i])] for i in range(N)]
    with Smooth(m):
        for i in range(N - 1):
            for k in range(levels):
                m.poly([F[i][k], F[i + 1][k], F[i + 1][k + 1], F[i][k + 1]], cell, QUAD)
    for i in range(N - 1):  # 上の面（前の上 → caps → 後ろの上）
        row_a = [F[i][levels]] + C[i] + [Bk[i][levels]]
        row_b = [F[i + 1][levels]] + C[i + 1] + [Bk[i + 1][levels]]
        for k in range(len(row_a) - 1):
            m.poly([row_a[k], row_b[k], row_b[k + 1], row_a[k + 1]], top if k > 0 else cell)
        for k in range(levels):  # 後ろ
            m.poly([Bk[i][k + 1], Bk[i + 1][k + 1], Bk[i + 1][k], Bk[i][k]], cell)
        m.poly([F[i][0], Bk[i][0], Bk[i + 1][0], F[i + 1][0]], cell)  # 下
    for i, sgn in ((0, 1), (N - 1, -1)):  # 両はし
        for k in range(levels):
            q = [F[i][k], F[i][k + 1], Bk[i][k + 1], Bk[i][k]]
            m.poly(q if sgn > 0 else q[::-1], cell)
        topq = [F[i][levels]] + C[i] + [Bk[i][levels]]
        m.poly(topq if sgn > 0 else topq[::-1], cell)
    m.flip = False


def curved_roof(m, x0, x1, y0, y1, z0, h, cell="hiwada", ridge_at=0.5, n=5, sori=0.45, end_cell="wood", over=0.0):
    """反りのある切妻の屋根（棟は X の向き）。断面 = 軒から棟へ、下へたわむ曲線。ridge_at = 棟の位置（流造は前を長く）。
    over = 棟の両はしが軒より少し外へ出る量"""
    m.new_shell()
    yr = y0 + (y1 - y0) * ridge_at
    prof = []  # (y, z) 前の軒 → 棟 → 後ろの軒
    for k in range(n + 1):
        t = k / n
        prof.append((y0 + (yr - y0) * t, z0 + h * (t ** (1 + sori))))
    for k in range(n - 1, -1, -1):
        t = k / n
        prof.append((y1 + (yr - y1) * t, z0 + h * (t ** (1 + sori))))
    hub0, hub1 = (x0 - over, yr, z0), (x1 + over, yr, z0)
    L = [(x0 - over * (1 if abs(p[0] - yr) < 1e-6 else 0), p[0], p[1]) for p in prof]
    R = [(x1 + over * (1 if abs(p[0] - yr) < 1e-6 else 0), p[0], p[1]) for p in prof]
    with Smooth(m):
        for k in range(len(prof) - 1):
            m.poly([L[k], R[k], R[k + 1], L[k + 1]], cell, QUAD)
    for k in range(len(prof) - 1):  # 妻（三角の面）を、下のまん中からの扇でふさぐ
        m.poly([hub0, L[k], L[k + 1]], end_cell, [(0.5, 0), (0, 1), (1, 1)])
        m.poly([hub1, R[k + 1], R[k]], end_cell, [(0.5, 0), (1, 1), (0, 1)])
    m.poly([L[0], hub0, hub1, R[0]], cell)  # 下（軒から棟の下まで）
    m.poly([hub0, L[-1], R[-1], hub1], cell)


def rblock(m, x0, x1, y0, y1, h, seed=0.0, rc=0.7, n=4):
    """登れる岩の段。上は当たりと同じ高さ h のたいら（こけ）、横とかどは丸い岩はだ。下は少し外へふくらむ"""
    def ring_(grow, z, sd):
        pts = []
        cs = ((x1 - rc, y0 + rc, -math.pi / 2), (x1 - rc, y1 - rc, 0.0), (x0 + rc, y1 - rc, math.pi / 2), (x0 + rc, y0 + rc, math.pi))
        for (cx, cy, a0) in cs:
            for i in range(n):
                a = a0 + (math.pi / 2) * i / (n - 1)
                g = grow + 0.12 * nz(math.cos(a) * 2 + cx, math.sin(a) * 2 + cy, sd) if grow > 0 else grow
                pts.append((cx + (rc + g) * math.cos(a), cy + (rc + g) * math.sin(a), z))
        return pts
    rs = [ring_(0.25, -0.1, seed), ring_(0.18, h * 0.45, seed + 1), ring_(0.0, h - 0.3, seed + 2), ring_(-0.15, h - 0.06, seed), ring_(-0.32, h, seed)]
    m.new_shell()
    with Smooth(m):
        for k in range(len(rs) - 1):
            for i in range(len(rs[0])):
                j = (i + 1) % len(rs[0])
                m.poly([rs[k][i], rs[k][j], rs[k + 1][j], rs[k + 1][i]], "rock" if k < 2 else "grass", QUAD)
    m.poly(list(rs[-1]), "grass")
    m.poly(list(reversed(rs[0])), "rock")


def broadleaf(m, x, y, z0, h, r, seed=0.0):
    """広葉樹（幹と、でこぼこの丸い葉）"""
    post(m, x, y, z0, z0 + h * 0.45, r * 0.13, "wood", n=5)
    blob(m, x, y, z0 + h * 0.62, r, r * 0.92, h * 0.4, nu=9, nv=6, cell="foliage", seed=seed, amp=0.18)


def sugi(m, x, y, z0, h, r=1.0, seed=0.0):
    """すぎ（細い幹と、なめらかな 2 段のとがった葉）"""
    post(m, x, y, z0, z0 + h * 0.28, 0.13, "wood", n=5)
    m.new_shell()
    n = 9
    rs = [ring(r, n, z0 + h * 0.2, x, y, seed), ring(r * 0.8, n, z0 + h * 0.4, x, y, seed + 0.3),
          ring(r * 0.55, n, z0 + h * 0.6, x, y, seed + 0.6), ring(r * 0.28, n, z0 + h * 0.8, x, y, seed + 0.9)]
    apex = (x, y, z0 + h)
    with Smooth(m):
        for k in range(len(rs) - 1):
            for i in range(n):
                j = (i + 1) % n
                m.poly([rs[k][i], rs[k][j], rs[k + 1][j], rs[k + 1][i]], "foliage", QUAD)
        for i in range(n):
            j = (i + 1) % n
            m.poly([rs[-1][i], rs[-1][j], apex], "foliage", [(0, 0), (1, 0), (0.5, 1)])
    m.poly(list(reversed(rs[0])), "foliage")


def roundrock(m, x, y, z0, z1, r, n=12, levels=6, seed=0, top="grass", lean=(0.0, 0.0), waist=1.0):
    """背の高い丸い岩（夫婦岩）。輪を重ね、上は丸くしぼる"""
    m.new_shell()
    wob = [1.0 + 0.12 * nz(math.cos(2 * math.pi * k / n) * 3, math.sin(2 * math.pi * k / n) * 3, seed) for k in range(n)]
    h = z1 - z0
    rs = []
    for k in range(levels):
        t = k / (levels - 1)
        s = (1.0 - 0.12 * t) * (1 + (waist - 1) * math.sin(math.pi * t)) if t < 0.7 else (1.0 - 0.12 * 0.7) * math.cos((t - 0.7) / 0.3 * math.pi * 0.38)
        rs.append(ring(r * s, n, z0 + h * (t * 0.9 if t < 0.7 else 0.63 + (t - 0.7) / 0.3 * 0.33), x + lean[0] * t, y + lean[1] * t, spin=seed * 0.3, wob=wob))
    apex = (x + lean[0], y + lean[1], z1)
    with Smooth(m):
        for k in range(levels - 1):
            for i in range(n):
                j = (i + 1) % n
                m.poly([rs[k][i], rs[k][j], rs[k + 1][j], rs[k + 1][i]], "rock", QUAD)
        for i in range(n):
            j = (i + 1) % n
            m.poly([rs[-1][i], rs[-1][j], apex], top, [(0, 0), (1, 0), (0.5, 1)])
    m.poly(list(reversed(rs[0])), "rock")


def twisted_rope(m, xa, xb, y, za, zb, sag, thick, n=8):
    """よった大しめなわ（まん中が太い・2 本をよった形を、なめらかな 6 角の管で見せる）"""
    pts = []
    for k in range(n + 1):
        t = k / n
        pts.append((xa + (xb - xa) * t, y, za + (zb - za) * t - sag * 4 * t * (1 - t)))
    m.new_shell()
    sides = 6
    rr = []
    for k, p in enumerate(pts):
        t = k / n
        w = thick * (0.45 + 0.55 * math.sin(math.pi * t)) / 2 + 0.02
        rr.append([(p[0], p[1] + w * math.cos(2 * math.pi * s / sides + t * 6), p[2] + w * math.sin(2 * math.pi * s / sides + t * 6)) for s in range(sides)])
    with Smooth(m):
        for k in range(n):
            for s in range(sides):
                q = (s + 1) % sides
                m.poly([rr[k][s], rr[k][q], rr[k + 1][q], rr[k + 1][s]], "soil", QUAD)
    m.poly(list(reversed(rr[0])), "soil")
    m.poly(rr[-1], "soil")
    return pts


# ======== 1. 桜井二見ヶ浦（白い鳥居・夫婦岩・大しめなわ） ========
# 公開の数: 夫婦岩は岸から約 150 m 沖・男岩 11.8 m・女岩 11.2 m・大しめなわ 長さ約 30 m。鳥居は白く、浜の先の海の中に立つ。
# 1/13 では岩が 3.2 studs と小さいので約 1.7 倍、沖の距離は見えない壁（z −11）の外の z −20 に縮めた（鳥居ごしに岩が見える向き）。
# v2: 岩を、すそが広く上が丸い、なめらかな形に（実物は波にけずられた丸い岩で、男岩の上に木と小さな鳥居。鳥居は作らない）。
m = part("t13c_futami")
torii(m, 0.0, 0.0, SEABED, 7.0, 4.6, "white", foot=(1.2, "white"))
FY = -16.0  # 夫婦岩（街の z −20）
roundrock(m, -2.9, FY, SEABED, 6.3, 2.1, n=14, levels=8, seed=1, top="foliage", lean=(-0.25, 0.15), waist=0.92)  # 男岩
roundrock(m, 2.9, FY, SEABED, 5.6, 1.9, n=14, levels=8, seed=2, top="grass", lean=(0.25, 0.1), waist=0.95)  # 女岩
blob(m, -3.1, FY + 0.25, 6.15, 1.2, 1.05, 0.8, nu=9, nv=6, cell="foliage", seed=3, amp=0.22)  # 男岩の上の木
for (x, y, r, h, sd) in ((0.4, FY - 2.6, 1.1, 0.9, 4), (-5.6, FY + 1.4, 0.8, 0.6, 5), (5.2, FY - 1.2, 0.9, 0.7, 6)):  # 波の間の低い岩
    blob(m, x, y, SEABED + 1.0, r, r * 0.85, h + 1.0, nu=9, nv=6, cell="rock", seed=sd, zmin=SEABED)
pts = twisted_rope(m, -1.75, 1.85, FY + 0.35, 4.4, 4.0, 0.75, 0.42)
for t in (0.25, 0.5, 0.75):  # たれさがるわらの房
    p = pts[round(t * 8)]
    blob(m, p[0], p[1], p[2] - 0.5, 0.12, 0.12, 0.42, nu=5, nv=3, cell="soil", seed=t, amp=0.05)

# ======== 2. 芥屋の大門（柱状節理の岬と、海へ口を開けたほら穴） ========
# 公開の数: 高さ 64 m・ほら穴の奥行き 90 m・口の幅 10 m。玄武岩の六角の柱が集まった岬で、上は木でおおわれる。
# 1/13 の高さ 17.6 を 13 に、口の幅 2.8・奥行き 14。南の陸の側は、柱が段になって登れる。
# v2: 柱の頭をななめに切り（そろわない）、太さも変える。上は四角い板でなく、もり上がった森（丸い木のかたまり）。すそに丸い岩。
m = part("t13c_keya")
TOP = 13.0
CAVE_W, CAVE_H, CAVE_IN = 1.4, 7.0, 6.0


def column(m, x, y, z0, z1, r, spin=0.0, tilt=0.0, tdir=0.0):
    """柱状節理の六角の柱。頭は tilt だけななめ（tdir の向きに下がる）"""
    top_ = ring(r, 6, z1, x, y, spin)
    top_ = [(p[0], p[1], p[2] - tilt * ((p[0] - x) * math.cos(tdir) + (p[1] - y) * math.sin(tdir)) / r) for p in top_]
    rings(m, [ring(r * 1.03, 6, z0, x, y, spin), top_], ["basalt"], "stone", "basalt")


box(m, -12.0, -CAVE_W, -8.0, 12.0, SEABED, TOP - 0.6, "basalt", top="forest")
box(m, CAVE_W, 12.0, -8.0, 12.0, SEABED, TOP - 0.6, "basalt", top="forest")
box(m, -CAVE_W, CAVE_W, -8.0, CAVE_IN, CAVE_H, TOP - 0.6, "basalt", top="forest", bottom="rock")
box(m, -CAVE_W, CAVE_W, CAVE_IN, 12.0, SEABED, TOP - 0.6, "basalt", top="forest")
HX = [-11.3, -9.7, -8.2, -6.7, -5.1, -3.6, 3.6, 5.1, 6.7, 8.2, 9.7, 11.3]
for i, x in enumerate(HX):
    hh = TOP - 1.2 + 2.4 * abs(math.sin(i * 1.7)) - 1.4 * (abs(x) > 10)
    column(m, x, -8.5 - 0.25 * math.sin(i * 2.3), SEABED, hh, 0.85 + 0.12 * math.sin(i * 1.3), spin=0.3 * i, tilt=0.35, tdir=-math.pi / 2 + 0.4 * math.sin(i))
for s in (-1, 1):
    column(m, s * (CAVE_W + 0.72), -8.85, SEABED, TOP + 1.2, 0.78, spin=0.5, tilt=0.3, tdir=-math.pi / 2)
for s in (-1, 1):
    for k, y in enumerate((-6.0, -1.6, 2.8, 7.2)):
        column(m, s * 12.5, y, SEABED, TOP - 1.3 * k - 0.6, 1.25, spin=0.4 * k, tilt=0.3, tdir=0 if s > 0 else math.pi)
# 陸の側と左右も柱で包む（箱の壁を見せない）。頭は歩く上の面（13）より上に出さない
for s in (-1, 1):
    for k, y in enumerate((-3.8, 0.6, 5.0, 9.4)):
        column(m, s * 12.35, y, SEABED, TOP - 0.06 - 0.08 * (k % 2), 1.25, spin=0.7 * k, tilt=0.2, tdir=0 if s > 0 else math.pi)
for i, x in enumerate((-11.2, -9.6, -8.0, -6.4, -4.8, -3.2, -1.6, 0.0, 1.6, 3.1, 4.7, 6.3, 7.9, 9.9, 11.3)):
    column(m, x, 11.6 + 0.12 * math.sin(i * 1.9), 0.0, TOP - 0.06 - 0.1 * abs(math.sin(i * 2.1)), 0.95, spin=0.4 * i, tilt=0.2, tdir=math.pi / 2)
STEP_H = [2.2, 4.4, 6.6, 8.8, 11.0]
for k, h in enumerate(STEP_H):
    y = 12.0 + 1.6 * (len(STEP_H) - k) - 0.8
    for i, x in enumerate((4.3, 5.5, 6.7, 7.9, 9.1)):  # 当たり（Keya_Step: x 3.7〜9.5・奥行き 1.6）を、すき間なく柱の頭でおおう
        column(m, x, y, 0.0, h, 1.0, spin=0.0, tilt=0.08, tdir=math.pi / 2)
# 上の森（もり上がった地面と、丸い木のかたまり）
# 上は歩く所なので、当たり（Keya_West / East / Roof / Back の上 13）と同じ高さのたいら。ふちだけ丸く下げる（Codex P2）
terrain(m, [-13.6, -13.2, -7.5, -2.5, 2.5, 7.5, 13.2, 13.6], [-9.6, -9.2, -4, 1, 6, 11.6, 12.0],
        lambda x, y: TOP - 0.03 - (0.25 if (abs(x) > 13.4 or y < -9.4 or y > 11.8) else 0.0),
        TOP - 1.6, top="forest", side="basalt")
for (x, y, r, h, sd) in ((-8.0, -4.5, 3.4, 2.2, 1), (-1.5, -5.5, 2.6, 1.8, 9), (6.5, -4.0, 3.6, 2.4, 2), (-4.0, 4.5, 3.4, 2.0, 3), (5.0, 6.0, 3.0, 2.1, 4)):
    blob(m, x, y, TOP + 1.3, r, r * 0.9, h, nu=9, nv=6, cell="foliage", top="forest", seed=sd, amp=0.22, zmin=TOP + 0.3)
for (x, y, r, sd) in ((-6.0, -10.4, 1.3, 5), (5.4, -10.6, 1.1, 6), (11.8, -9.6, 1.2, 7), (-12.2, -9.2, 1.0, 8)):  # すその丸い岩
    blob(m, x, y, SEABED + 1.2, r, r * 0.8, 1.5, nu=9, nv=6, cell="rock", seed=sd, zmin=SEABED)

# ======== 3. 白糸の滝（崖・滝つぼの岩・登れる岩の段・木） ========
# 公開の数: 落差 24 m（細い糸のように岩はだを落ちる）。1/13 で 6.6 → 10。滝は街の側（東 = −X）を向く。
# v2: 崖を、でこぼこで上へ行くほど後ろへたおれる、なめらかな岩はだに（箱をやめた）。滝は 3 すじの水が下で広がり、滝つぼに白いしぶき。
#     まわりはこけの岩・広葉樹とすぎ。当たり（崖 10・左右の出っぱり 8.6 / 8・南の岩の段 2→4→6）に合わせた。
m = part("t13c_shiraito")
YS = [-18.0, -15.0, -12.0, -9.0, -6.0, -4.2, -2.4, 0.0, 2.4, 4.2, 6.0, 9.0, 12.0, 15.0, 18.0]


def sh_front(y):
    if abs(y) < 3.0:
        return (-6.0 - 0.35 * math.cos(y / 3.0 * math.pi / 2), 10.0)  # 滝のくぼみ（後ろへ下がる）
    return (-8.2 + 0.2 * nz(y * 0.3, 1.0, 2), 8.6 if y < 0 else 8.0)  # 上は lean で x −8（当たりの出っぱりのふち）


def sh_caps(y):
    if abs(y) < 3.0:
        return [(-4.8, 10.03), (-1.0, 10.03)]
    zf = 8.6 if y < 0 else 8.0  # 出っぱり（x −8〜−6）は zf のたいら、x −6 から崖の上 10（当たりと同じ段）
    return [(-6.1, zf + 0.02), (-5.9, 10.03)]


cliff(m, YS, sh_front, 10.0, 6, sh_caps, seed=3, cell="basalt", top="grass", lean=0.2, amp=1.4)
terrain(m, [-5.6, -2, 2, 6, 10], [-18, -12, -6, 0, 6, 12, 18],
        lambda x, y: 10.03, 9.9, top="forest", side="rock")  # 崖の上は歩く所。当たり（Shiraito_Cliff の上 10）と同じ高さ
for (x, y, r, h, sd) in ((-15.4, -5.0, 1.0, 0.9, 10), (-16.0, 3.6, 1.1, 1.1, 11), (-9.8, 6.4, 1.2, 1.3, 12), (-12.4, -7.0, 1.0, 1.0, 13), (-9.6, -4.4, 0.8, 0.8, 14)):
    blob(m, x, y, 0.1, r, r * 0.85, h, nu=9, nv=6, cell="rock", top="grass", seed=sd, zmin=-0.1)  # 滝つぼのまわりの、こけの岩
for k, (x0, x1, h) in enumerate(((-18.0, -14.0, 2.0), (-14.0, -10.0, 4.0), (-10.0, -8.0, 6.0))):  # 登れる岩の段（上は当たりの高さ）
    y0 = 9.0 + k * 0.6
    rblock(m, x0, x1, y0, 16.0, h, seed=20 + k)
for (x, y, h, r, sd) in ((1.5, -12.0, 5.5, 1.1, 1), (6.0, 3.0, 6.0, 1.2, 2)):
    sugi(m, x, y, 10.0, h, r, seed=sd)
for (x, y, h, r, sd) in ((-1.0, 8.5, 4.6, 2.0, 3), (2.0, -4.0, 4.2, 1.9, 4), (-19.0, -11.0, 4.0, 1.7, 5), (-19.5, 10.0, 3.8, 1.6, 6)):
    broadleaf(m, x, y, 10.0 if x > -6 else 0.0, h, r, seed=sd)

m = part("t13c_shiraito_Water")  # 滝の水（画像なし・色と透明はコード）。崖の面から少しはなす
for (yc, w0, w1, sd) in ((-1.1, 0.2, 0.7, 1), (-0.35, 0.3, 0.9, 2), (0.3, 0.35, 1.0, 3), (0.95, 0.22, 0.75, 4), (1.6, 0.12, 0.45, 5)):
    rs_ = []
    for k in range(7):
        t = k / 6
        z = 10.05 - (10.05 - 0.25) * t
        xf = -6.35 - 0.35 * math.cos(yc / 3.0 * math.pi / 2) + 0.5 * (1 - t) * 0.6 - 0.12
        y = yc * (0.6 + 0.6 * t) + 0.12 * math.sin(t * 7 + sd)
        w = (w0 + (w1 - w0) * t) / 2
        rs_.append([(xf - 0.07, y - w, z), (xf - 0.07, y + w, z), (xf + 0.07, y + w, z), (xf + 0.07, y - w, z)])
    m.new_shell()
    with Smooth(m):
        for k in range(6):
            for i in range(4):
                j = (i + 1) % 4
                m.poly([rs_[k][i], rs_[k][j], rs_[k + 1][j], rs_[k + 1][i]], "plain", QUAD)
    m.poly(list(reversed(rs_[0])), "plain")
    m.poly(rs_[-1], "plain")
blob(m, -7.2, 0.2, 0.18, 1.9, 2.4, 0.32, nu=12, nv=5, cell="plain", seed=5, amp=0.2, zmin=0.06)  # 滝つぼのしぶき
blob(m, -6.0, 0.2, 10.05, 0.6, 1.2, 0.12, nu=6, nv=3, cell="plain", seed=6, amp=0.1)  # 崖の上の口

# ======== 4. 宮地嶽神社（浜の鳥居・海までまっすぐの参道・123 段の石段・上の鳥居・拝殿の大しめなわ・本殿） ========
# 公開の特ちょう: 町から石段を上った所に社があり、石段の上から海までまっすぐの参道が見える（夕日の道）。拝殿の大しめなわは
# 直径 2.6 m・長さ 11 m（1/13 で 0.7 × 3.0 → 1.0 × 7.6 に大きく）。123 段は、1 段 3 段分の 41 段で見せる（3 つの流れと 2 つのおどり場）。
# v2: 山を、箱から丸い森の山（境内は当たりと同じ高さ 6 のたいら）に。屋根は反りのある曲面、木は丸い葉とすぎ。
m = part("t13c_miyajidake")
torii(m, 0.0, 4.0, 0.0, 5.0, 4.8, "stone", r=0.3, foot=(0.5, "stone"))
slab(m, -2.0, 2.0, 2.0, 40.0, 0.0, 0.06, "stone", side="stone", step=6.0)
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
        box(m, -2.2, 2.2, y, y1, 0.0, z, "stone")
        y = y1
assert abs(y - Y1) < 1e-6 and abs(z - RISE) < 1e-6
for s in (-1, 1):  # 石段の両がわの低い石のかべ
    wedge(m, 2.2 if s > 0 else -2.6, 2.6 if s > 0 else -2.2, Y0, Y1, 0.45, RISE + 0.45, side="stone", top="stone")


def hill_h(x, y):
    """山の高さ。境内（|x| ≦ 16・y 54〜92）は 6 のたいら。まわりは丸くなだらかに下がる。石段の左右は前へ下がる坂"""
    ax = abs(x)
    if y >= 54.0:
        d = max(ax - 15.4, 0.0, y - 91.4)
        if d <= 0:
            return RISE
        return max(0.05, RISE * math.cos(min(d / 1.6, 1.0) * math.pi / 2))
    t = min(max((y - 44.0) / 10.0, 0.0), 1.0)  # 当たりの坂（Miyajidake_SlopeE / W）と同じ、まっすぐの坂
    edge = max(ax - 15.4, 0.0)
    return max(0.05, RISE * t * math.cos(min(edge / 1.6, 1.0) * math.pi / 2))


# 山のふちは、当たりの箱（x ±16・z 54〜92）のふちで丸く下がる（当たりのない所に見た目の坂を広げない）
terrain(m, [-17.0, -16.2, -15.4, -8.0, 0.0, 8.0, 15.4, 16.2, 17.0], [54.0, 63.0, 73.0, 83.0, 91.4, 92.2, 93.0], hill_h, -0.2,
        top="forest", side="forest")
for s in (-1, 1):
    xs_ = [2.6, 9.0, 15.4, 16.2, 17.0] if s > 0 else [-17.0, -16.2, -15.4, -9.0, -2.6]
    terrain(m, xs_, [44.0, 49.0, 54.0], hill_h, -0.2, top="grass", side="forest")
torii(m, 0.0, 56.5, RISE, 4.2, 4.0, "stone", r=0.26, foot=(0.4, "stone"))
slab(m, -1.6, 1.6, 54.0, 64.0, RISE, RISE + 0.05, "stone", side="stone", step=5.0)  # 境内の石だたみ
box(m, -6.0, 6.0, 64.0, 70.0, RISE, RISE + 0.5, "stone")  # 拝殿の基だん
box(m, -5.6, 5.6, 64.4, 69.6, RISE + 0.5, RISE + 2.2, "wood")
box(m, -5.6, 5.6, 64.4, 69.6, RISE + 2.2, RISE + 2.9, "white")
curved_roof(m, -6.8, 6.8, 63.0, 71.0, RISE + 2.9, 2.4, over=0.25)
twisted_rope(m, -3.8, 3.8, 62.9, RISE + 2.8, RISE + 2.8, 0.4, 1.05, n=8)  # 大しめなわ
for x in (-2.0, 0.0, 2.0):
    blob(m, x, 62.9, RISE + 1.65, 0.17, 0.17, 0.6, nu=5, nv=3, cell="soil", seed=x, amp=0.05)
box(m, -4.2, 4.2, 74.0, 82.0, RISE, RISE + 0.8, "wood")  # 本殿
box(m, -3.6, 3.6, 74.6, 81.4, RISE + 0.8, RISE + 3.0, "honden")
curved_roof(m, -4.8, 4.8, 73.0, 83.0, RISE + 3.0, 2.6, over=0.2)
for (x, yy, h, r, sd) in ((-12.0, 60.0, 6.0, 1.3, 1), (12.0, 62.0, 6.4, 1.3, 2), (-11.0, 86.0, 6.2, 1.3, 3), (11.5, 87.0, 5.8, 1.2, 4)):
    sugi(m, x, yy, RISE, h, r, seed=sd)
for (x, yy, h, r, sd) in ((-13.0, 73.0, 4.2, 2.2, 5), (13.5, 75.0, 4.0, 2.1, 6)):
    broadleaf(m, x, yy, RISE, h, r, seed=sd)

# ======== 5. 宗像大社 辺津宮（鳥居・心字池と太鼓橋・神門と玉垣・拝殿・流造の本殿・高宮祭場） ========
# 公開の特ちょう: 参道の先に心字池と太鼓橋、神門、拝殿、本殿（五間社流造）。本殿のうしろの山に、社のない古い祭りの場（高宮祭場）。
# ぬってない木の色。1/13 の大きさ（本殿は約 16 m → 4.4）を少し大きくした（8.4）。
# v2: 屋根を反りのある曲面に（流造は前が長い）。太鼓橋はなめらかな弧。木は丸い葉とすぎ。高宮の大きな木は丸い葉のかたまり。
m = part("t13c_munakata")
torii(m, 0.0, 2.0, 0.0, 5.0, 5.2, "wood", r=0.3, foot=(0.5, "stone"))
slab(m, -1.8, 1.8, 0.5, 11.0, 0.0, 0.06, "stone", side="stone", step=5.5)
slab(m, -1.8, 1.8, 19.0, 34.0, 0.0, 0.06, "stone", side="stone", step=5.0)
NB = 8
BR = [(11.0 + 8.0 * k / NB, 1.1 * math.sin(math.pi * k / NB)) for k in range(NB + 1)]  # 太鼓橋（なめらかな弧・てっぺん 1.1）
m.new_shell()
deck_t, deck_b = [], []
for (yy, zz) in BR:
    deck_t.append([(-1.6, yy, zz), (1.6, yy, zz)])
    deck_b.append([(-1.6, yy, zz - 0.25), (1.6, yy, zz - 0.25)])
for k in range(NB):
    m.poly([deck_t[k][0], deck_t[k][1], deck_t[k + 1][1], deck_t[k + 1][0]], "wood", QUAD)
    m.poly([deck_b[k + 1][0], deck_b[k + 1][1], deck_b[k][1], deck_b[k][0]], "wood", QUAD)
    m.poly([deck_b[k][0], deck_t[k][0], deck_t[k + 1][0], deck_b[k + 1][0]], "wood")
    m.poly([deck_b[k + 1][1], deck_t[k + 1][1], deck_t[k][1], deck_b[k][1]], "wood")
m.poly([deck_b[0][1], deck_t[0][1], deck_t[0][0], deck_b[0][0]], "wood")
m.poly([deck_b[-1][0], deck_t[-1][0], deck_t[-1][1], deck_b[-1][1]], "wood")
for s in (-1, 1):  # 手すり（弧にそった 4 つの折れ）
    for k in range(0, NB, 2):
        (ya, za), (yb, zb) = BR[k], BR[k + 2]
        bar(m, (s * 1.5, ya, za + 0.55), (s * 1.5, yb, zb + 0.55), 0.14, 0.14, "verm")
    for k in (0, NB // 2, NB):
        post(m, s * 1.5, BR[k][0], BR[k][1] - 0.2, BR[k][1] + 0.69, 0.08, "verm", n=4)
for (x, yy) in ((-2.4, 25.4), (2.4, 25.4), (-2.4, 27.6), (2.4, 27.6)):  # 神門
    post(m, x, yy, 0.0, 3.0, 0.22, "wood", n=6)
box(m, -2.8, 2.8, 25.0, 28.0, 3.0, 3.4, "wood")
curved_roof(m, -3.7, 3.7, 24.2, 28.8, 3.4, 1.8, over=0.2)
for (x0, x1, y0, y1) in ((-12.0, -2.8, 26.3, 26.7), (2.8, 12.0, 26.3, 26.7), (-12.0, -11.6, 26.7, 56.0), (11.6, 12.0, 26.7, 56.0), (-11.6, 11.6, 55.6, 56.0)):
    box(m, x0, x1, y0, y1, 0.0, 1.1, "wood", top="hiwada")
box(m, -5.4, 5.4, 34.0, 40.0, 0.0, 0.5, "stone")  # 拝殿
box(m, -5.0, 5.0, 34.4, 39.6, 0.5, 2.6, "renji")
curved_roof(m, -6.1, 6.1, 33.3, 40.7, 2.6, 2.1, over=0.25)
box(m, -5.2, 5.2, 44.0, 52.0, 0.0, 0.9, "wood")  # 本殿（流造: 前の屋根が長い）
box(m, -4.6, 4.6, 45.6, 51.4, 0.9, 3.2, "honden")
curved_roof(m, -5.7, 5.7, 42.2, 52.7, 3.2, 2.4, ridge_at=0.66, over=0.2)
box(m, -4.4, 4.4, 44.0, 45.6, 0.9, 1.2, "wood")
for (x0, x1, y0, y1) in ((-4.0, 4.0, 58.0, 58.4), (-4.0, 4.0, 65.6, 66.0), (-4.0, -3.6, 58.4, 65.6), (3.6, 4.0, 58.4, 65.6)):  # 高宮祭場
    box(m, x0, x1, y0, y1, 0.0, 0.45, "stone", top="stone")
post(m, 0.0, 62.0, 0.0, 2.8, 0.35, "wood", n=6)
blob(m, 0.0, 62.0, 4.0, 2.6, 2.4, 1.9, nu=14, nv=8, cell="foliage", seed=7, amp=0.2)
for (x, yy, h, r, sd) in ((-9.0, 8.0, 6.5, 1.3, 1), (9.0, 8.0, 6.2, 1.3, 2), (8.0, 62.0, 6.4, 1.3, 3)):
    sugi(m, x, yy, 0.0, h, r, seed=sd)
for (x, yy, h, r, sd) in ((-15.0, 40.0, 4.6, 2.2, 4), (15.0, 46.0, 4.4, 2.1, 5)):
    broadleaf(m, x, yy, 0.0, h, r, seed=sd)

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
LIMIT = int(os.environ.get("COAST_LIMIT", "9600"))  # v1 は 4,000 の中で 3,762。v2 は自然の物をなめらかにして約 9,500（コーディネーターに知らせる）
report["placed_tris"] = sum(p["triangles"] for p in report["parts"].values())
print("PLACED", report["placed_tris"])
assert report["placed_tris"] <= LIMIT, "このスレッドの三角形の目安をこえた: %d" % report["placed_tris"]
with open(os.path.join(OUT, "t13c_kit.json"), "w", encoding="utf-8", newline="\n") as fh:
    json.dump(report, fh, ensure_ascii=False, indent=1)
