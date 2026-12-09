"""TOWN-LM100 east 組: 東区と島・海の中道のランドマーク 14 か所の見た目（メッシュ）と当たりの案を作る。

docs/proposals/town_lm100/PLAN.md 8 章の約束どおり:
- 1 か所 = MeshPart 1〜3 個。名前 lm_<id>（画像の組が 2 つ以上なら lm_<id>_a・_b・_c）。
  **基準点 = 底のまん中（Blender の原点）・正面 = −Y**。Blender の X = 右・Y = おく・Z = 高さ（studs）。道に向ける向きは置く側の Luau が決める。
- 大きさは実物の寸法 × 1/13（K = (1/13)/0.28）。ただし 1/13 では大きすぎる所（広い公園・干潟・山）は、目立つ物を残して
  敷地を縮めた「ぎゅっとした場面」にし、小さすぎる物（鳥・金印・蒸気機関車）は少し大きくした（SOURCES_east.md に表）。
- 画像は上げてある組だけ: dazaifu（town13_dazaifu_kit.py・岩・草・土・石・砂利・ひのきの皮・瓦・朱・金・木・ガラス・青・葉・白）、
  hakata（real_hakata_kit.py・水・石だたみ・色の帯・こい灰色）、station（real_station_kit.py・ビルのパネル・ガラス・赤）。新しい画像なし。
- 形は、公開されている寸法と配置（文章）から自分で決めた（写真のトレースなし）。会社・施設の名前・ロゴ・紋・看板の字は作らない。
  特ちょう的な建物の形のコピーもしない（例: 公園の体験学習しせつは、ふつうのガラスの温室にした）。
- 閉じた形（開いた辺 0・向きのちがう辺 0・裏返し 0）。FBX に PC の場所や画像の場所を入れない。
- 当たり: Town13Colliders.json と同じ形（box・cyl・ramp。x = 横・y = 高さ・z = おく = Blender の Y）で 1 か所 10 個まで。
  丘の山はだだけは三角形 tri（宝満山 TOWN-030 と同じ考え・10 個に数えない）で、見た目の地面と同じ三角形から作るので、ずれない。
  歩く面の見た目と当たりのずれは、書き出したメッシュに光線を当てて測り、json に書く（0.35 をこえると止める）。
  建物の屋根は坂の板 2 枚で、屋根に乗れる（1/13 でビルを飛び回る決まり）。

使い方（pip の bpy 5.x か blender --background）:
    python assets/blender/lm100_east_kit.py -- <出力フォルダ>
    （python3 -c "import bpy, runpy, sys; sys.argv = ['x', '--', '<出力>']; runpy.run_path('assets/blender/lm100_east_kit.py', run_name='__main__')" でもよい）
出力: lm_<id>[_a|_b|_c].fbx（1 つの FBX = 1 つのメッシュ・原点の目印なし）と lm100_east_kit.json（三角形・大きさ・SHA-256・画像の組・
閉じた形・当たり colliders・見た目と当たりのずれ）。見本の絵は docs/proposals/town_lm100/render_east.py。
道具（Mesh・box・ring・blob・curved_roof・sugi など）は town13_coast_kit.py の前半（その中で town13_ohori_kit.py の前半）を読む。
"""
import hashlib
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(HERE, "town13_coast_kit.py"), encoding="utf-8").read()
_ns = {"__name__": "lm100_east_tools", "__file__": os.path.join(HERE, "town13_coast_kit.py")}
exec(compile(_src[:_src.index("# ======== 1. 桜井二見ヶ浦")], "town13_coast_kit.py", "exec"), _ns)
globals().update({k: v for k, v in _ns.items() if not k.startswith("__")})
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Vector  # noqa: E402

K = (1 / 13) / 0.28  # m → 1/13 の studs

# ---- hakata の組（real_hakata_kit.py と同じ置き場所。ファイルの文字とくらべて確かめる） ----
HK_NAMES = [
    ["band_red", "band_ochre", "band_purple", "band_teal"],
    ["shop", "water", "paving", "white"],
    ["tera", "tile", "eave", "gold"],
    ["metal", "steel"],
]
_hk = open(os.path.join(HERE, "real_hakata_kit.py"), encoding="utf-8").read()
assert "CELLS = {n: (32 + 256 * c, 32 + 256 * r, 192, 192) for r, row in enumerate(NAMES) for c, n in enumerate(row)}" in _hk, "hakata の組の置き場所が変わった"
for _row in HK_NAMES:
    assert ("[%s]" % ", ".join('"%s"' % n for n in _row)) in _hk, "hakata の組の並びが変わった: %s" % _row
HAKATA = {n: (32 + 256 * c, 32 + 256 * r, 192, 192) for r, row in enumerate(HK_NAMES) for c, n in enumerate(row)}
for _n, (_base, (_u0, _v0, _u1, _v1)) in {  # 1 つの置き場所の中の無地の所（town13_hakata_kit.py の SUB と同じ）
    "red_plain": ("band_red", (0.1, 0.14, 0.9, 0.24)), "ochre_plain": ("band_ochre", (0.1, 0.14, 0.9, 0.24)),
    "purple_plain": ("band_purple", (0.1, 0.14, 0.9, 0.24)), "teal_plain": ("band_teal", (0.1, 0.14, 0.9, 0.24)),
    "red": ("eave", (0.05, 0.05, 0.95, 0.40)), "cream": ("eave", (0.1, 0.52, 0.9, 0.58)),
}.items():
    _x, _y, _w, _h = HAKATA[_base]
    HAKATA[_n] = (_x + _u0 * _w, _y + _v0 * _h, (_u1 - _u0) * _w, (_v1 - _v0) * _h)
SETCELLS = {"dazaifu": DAZ2, "hakata": HAKATA, "station": STATION}


class EMesh(SMesh):
    """SMesh に「書き出す前に、閉じた形ごとに面を外向きにそろえる」を足した物"""

    def done(self, coll):
        bmesh.ops.recalc_face_normals(self.bm, faces=list(self.bm.faces))
        return super().done(coll)


# =====================================================================================================
# 当たり（Town13Colliders.json の形）。内部は Blender の座標（x, y = おく, z = 高さ）で持ち、書き出すときに変える
# =====================================================================================================
class Cols:
    def __init__(self):
        self.s = []

    def box(self, x0, x1, y0, y1, z0, z1):
        self.s.append(("box", (x0, x1, y0, y1, z0, z1)))

    def cyl(self, cx, cy, d, z0, z1):
        self.s.append(("cyl", (cx, cy, d, z0, z1)))

    def ramp(self, a, b, w, t=0.8):
        """a・b = 坂の板の上の面の中心線のはし（x, y, z）。上の面が a と b を通る"""
        self.s.append(("ramp", (a, b, w, t)))

    def tri(self, a, b, c, t=2.0):
        """丘の山はだの三角形（上の面 = a・b・c、下へ t のあつさの板）。組みこみでは、くさび 2 つ（Town13Dazaifu.luau の tri3 と同じ）"""
        self.s.append(("tri", (a, b, c, t)))

    def top(self, x, y, only=None):
        """(x, y) の当たりのいちばん上の高さ（無ければ None）"""
        best = None
        for i, (k, p) in enumerate(self.s):
            if only is not None and i not in only:
                continue
            h = None
            if k == "box":
                x0, x1, y0, y1, z0, z1 = p
                if x0 <= x <= x1 and y0 <= y <= y1:
                    h = z1
            elif k == "cyl":
                cx, cy, d, z0, z1 = p
                if math.hypot(x - cx, y - cy) <= d / 2:
                    h = z1
            elif k == "tri":
                a, b, c, t = p
                d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
                if abs(d) > 1e-9:
                    l1 = ((b[1] - c[1]) * (x - c[0]) + (c[0] - b[0]) * (y - c[1])) / d
                    l2 = ((c[1] - a[1]) * (x - c[0]) + (a[0] - c[0]) * (y - c[1])) / d
                    l3 = 1 - l1 - l2
                    if min(l1, l2, l3) >= -1e-6:
                        h = l1 * a[2] + l2 * b[2] + l3 * c[2]
            else:
                a, b, w, t = p
                dx, dy = b[0] - a[0], b[1] - a[1]
                L2 = dx * dx + dy * dy
                u = ((x - a[0]) * dx + (y - a[1]) * dy) / L2
                lat = abs((x - a[0]) * dy - (y - a[1]) * dx) / math.sqrt(L2)
                if 0 <= u <= 1 and lat <= w / 2:
                    h = a[2] + (b[2] - a[2]) * u
            if h is not None and (best is None or h > best):
                best = h
        return best

    def out(self):
        r = lambda v: round(v, 4)  # noqa: E731
        res = []
        for k, p in self.s:
            if k == "box":
                x0, x1, y0, y1, z0, z1 = p
                res.append({"k": "box", "x": [r(x0), r(x1)], "y": [r(z0), r(z1)], "z": [r(y0), r(y1)], "yaw": 0})
            elif k == "cyl":
                cx, cy, d, z0, z1 = p
                res.append({"k": "cyl", "at": [r(cx), r(cy)], "y": [r(z0), r(z1)], "d": r(d)})
            elif k == "tri":
                a, b, c, t = p
                res.append({"k": "tri", "a": [r(a[0]), r(a[2]), r(a[1])], "b": [r(b[0]), r(b[2]), r(b[1])], "c": [r(c[0]), r(c[2]), r(c[1])], "t": r(t)})
            else:
                a, b, w, t = p
                res.append({"k": "ramp", "a": [r(a[0]), r(a[2]), r(a[1])], "b": [r(b[0]), r(b[2]), r(b[1])], "w": r(w), "t": r(t)})
        return res


# =====================================================================================================
# 1 か所 = Land。画像の組ごとに 1 つのメッシュ（m("dazaifu") などで、はじめて使うときに作る）
# =====================================================================================================
LANDS = {}


class Land:
    def __init__(self, lid, name, size):
        self.id, self.name, self.size = lid, name, size  # size = 敷地の外わく（x0, x1, y0, y1）
        self.meshes = {}
        self.col = Cols()
        self.ground = []  # 見た目と当たりをくらべる「歩く面」: (当たりの番号の組, 見た目の高さの関数)
        self.notes = []
        LANDS[lid] = self

    def m(self, setname):
        if setname not in self.meshes:
            self.meshes[setname] = EMesh("lm_%s_%s" % (self.id, setname), SETCELLS[setname])
        return self.meshes[setname]


# =====================================================================================================
# このファイルの道具
# =====================================================================================================
def tri_ok(pts):
    return len({tuple(round(v, 5) for v in p) for p in pts}) == len(pts)


def terrain2(m, xs, ys, h, base, topfn, side="soil", smooth=True):
    """たいらでない地面（上 = h(x, y)・まわりと下は base まで）。topfn(x, y, z) = その四角の上の面の置き場所"""
    m.new_shell()
    nx, ny = len(xs), len(ys)
    H = [[h(xs[i], ys[j]) for j in range(ny)] for i in range(nx)]
    P = lambda i, j: (xs[i], ys[j], H[i][j])  # noqa: E731
    B = lambda i, j: (xs[i], ys[j], base)  # noqa: E731
    m.smooth = smooth
    for i in range(nx - 1):
        for j in range(ny - 1):
            cx, cy = (xs[i] + xs[i + 1]) / 2, (ys[j] + ys[j + 1]) / 2
            cz = (H[i][j] + H[i + 1][j] + H[i + 1][j + 1] + H[i][j + 1]) / 4
            m.poly([P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)], topfn(cx, cy, cz), QUAD)
    m.smooth = False
    for i in range(nx - 1):
        m.poly([B(i, 0), B(i + 1, 0), P(i + 1, 0), P(i, 0)], side)
        m.poly([B(i + 1, ny - 1), B(i, ny - 1), P(i, ny - 1), P(i + 1, ny - 1)], side)
    for j in range(ny - 1):
        m.poly([B(nx - 1, j), B(nx - 1, j + 1), P(nx - 1, j + 1), P(nx - 1, j)], side)
        m.poly([B(0, j + 1), B(0, j), P(0, j), P(0, j + 1)], side)
    loop = [B(i, 0) for i in range(nx)] + [B(nx - 1, j) for j in range(1, ny)] + [B(i, ny - 1) for i in range(nx - 2, -1, -1)] + [B(0, j) for j in range(ny - 2, 0, -1)]
    m.poly(list(reversed(loop)), side)


def grid(a, b, step):
    n = max(2, round((b - a) / step))
    return [a + (b - a) * k / n for k in range(n + 1)]


def hill(L, m, cx, cy, R0, R1, H, dirs=12, rings=5, phase=0.0, topfn=None, noise=0.12, wob=0.06, side="soil", slab=2.0):
    """丸い丘。上から見て dirs 方向 × rings 輪の点の網（すそ R0 → てっぺん R1・高さ H・すそとてっぺんがなだらかな形）を作り、
    **見た目の地面と当たりを同じ三角形から作る**（当たり = 三角形 tri の板 = 宝満山 TOWN-030 と同じ考え。見た目と当たりがずれない）。
    三角形の対角線も同じにする（見た目のメッシュは三角形の面で書くので、書き出しや Roblox で分け方が変わらない）。
    戻り値 = 当たりの番号の組と、地面の高さの関数"""
    first = len(L.col.s)

    def prof(s_):  # s_ = 0（すそ）〜 1（てっぺん）の高さ
        return H * (1 - math.cos(math.pi * s_)) / 2

    pts = []  # pts[j][i]: j = 0 がてっぺんの輪
    for j in range(rings + 1):
        s_ = 1 - j / rings
        r = R1 + (R0 - R1) * (j / rings)
        ring_ = []
        for i in range(dirs):
            a = phase + 2 * math.pi * i / dirs
            rr = r * (1 + wob * nz(math.cos(a) * 2.1, math.sin(a) * 2.1, cx + j * 0.37))
            z = prof(s_) + (noise * nz(math.cos(a) * 3 + j, math.sin(a) * 3 - j, cy) if 0 < j < rings else 0.0)
            ring_.append((cx + rr * math.cos(a), cy + rr * math.sin(a), max(z, 0.04)))
        pts.append(ring_)
    top_c = (cx, cy, H)
    tris = []
    for i in range(dirs):
        i1 = (i + 1) % dirs
        tris.append((top_c, pts[0][i], pts[0][i1]))
        for j in range(rings):
            a, b, c, d = pts[j][i], pts[j][i1], pts[j + 1][i1], pts[j + 1][i]
            tris.append((a, d, c))
            tris.append((a, c, b))
    topfn = topfn or (lambda x, y, z: "grass")
    m.new_shell()
    m.smooth = True
    for t in tris:
        cxm = sum(p[0] for p in t) / 3
        cym = sum(p[1] for p in t) / 3
        czm = sum(p[2] for p in t) / 3
        m.poly(list(t), topfn(cxm, cym, czm), [(0, 0), (1, 0), (0.5, 1)])
    m.smooth = False
    outer = pts[-1]
    base = -0.3
    for i in range(dirs):
        i1 = (i + 1) % dirs
        p, q = outer[i], outer[i1]
        m.poly([(p[0], p[1], base), (q[0], q[1], base), q, p], side, QUAD)
        m.poly([(cx, cy, base), (q[0], q[1], base), (p[0], p[1], base)], side)
    for t in tris:
        if min(p[2] for p in t) > 0.05 or max(p[2] for p in t) > 0.05:
            L.col.tri(t[0], t[1], t[2], slab)
    ids = set(range(first, len(L.col.s)))
    rr = R0 * (1 + wob) + 0.6

    def h(x, y):
        return L.col.top(x, y, ids) or 0.04

    L.ground.append((ids, h, (cx - rr, cx + rr, cy - rr, cy + rr)))
    return ids, h


def strip_solid(m, xs, zb, zt, y0, y1, side, top=None, bottom=None, front=None):
    """下の線 zb(x)・上の線 zt(x) の間の形を、y0〜y1 にのばした閉じた形（アーチの橋のかべ・坂の台）"""
    m.new_shell()
    top, bottom, front = top or side, bottom or side, front or side
    B = [(x, zb(x)) for x in xs]
    T = [(x, zt(x)) for x in xs]
    for i in range(len(xs) - 1):
        (xa, ba), (xb, bb) = B[i], B[i + 1]
        ta, tb = T[i][1], T[i + 1][1]
        m.poly([(xa, y0, ba), (xb, y0, bb), (xb, y0, tb), (xa, y0, ta)], front, QUAD)
        m.poly([(xb, y1, bb), (xa, y1, ba), (xa, y1, ta), (xb, y1, tb)], side, QUAD)
        m.poly([(xa, y0, ta), (xb, y0, tb), (xb, y1, tb), (xa, y1, ta)], top, QUAD)
        m.poly([(xa, y1, ba), (xb, y1, bb), (xb, y0, bb), (xa, y0, ba)], bottom, QUAD)
    xa, xb = xs[0], xs[-1]
    m.poly([(xa, y1, B[0][1]), (xa, y0, B[0][1]), (xa, y0, T[0][1]), (xa, y1, T[0][1])], side, QUAD)
    m.poly([(xb, y0, B[-1][1]), (xb, y1, B[-1][1]), (xb, y1, T[-1][1]), (xb, y0, T[-1][1])], side, QUAD)


def sweep(m, pts, r, cell, n=8, smooth=True, r_end=None):
    """折れ線 pts にそった管（すべり台・観覧車のわく・ボイラー）。両はしはふさぐ"""
    m.new_shell()
    V = [Vector(p) for p in pts]
    rings_ = []
    for i, p in enumerate(V):
        t = (V[min(i + 1, len(V) - 1)] - V[max(i - 1, 0)]).normalized()
        ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
        a = t.cross(ref).normalized()
        b = t.cross(a).normalized()
        rad = r if r_end is None else r + (r_end - r) * i / (len(V) - 1)
        rings_.append([tuple(p + (a * math.cos(2 * math.pi * k / n) + b * math.sin(2 * math.pi * k / n)) * rad) for k in range(n)])
    m.smooth = smooth
    for i in range(len(rings_) - 1):
        for k in range(n):
            j = (k + 1) % n
            m.poly([rings_[i][k], rings_[i][j], rings_[i + 1][j], rings_[i + 1][k]], cell, QUAD)
    m.smooth = False
    m.poly(list(reversed(rings_[0])), cell)
    m.poly(list(rings_[-1]), cell)


def xcyl(m, x0, x1, y, z, r, cell, n=10, cap=None):
    """X の向きの円柱（車輪・ボイラー）"""
    sweep(m, [(x0, y, z), (x1, y, z)], r, cell, n)


def ycyl(m, x, y0, y1, z, r, cell, n=10):
    sweep(m, [(x, y0, z), (x, y1, z)], r, cell, n)


def tree(m, x, y, z0, h, r, seed=0.0, kind="broad", cell="foliage"):
    """木（dazaifu の組）。broad = 広葉樹（くす）・pine = 松（平たい葉の段）・sugi = すぎ・palm = やし"""
    if kind == "broad":
        post(m, x, y, z0, z0 + h * 0.45, r * 0.12, "wood", n=5)
        blob(m, x, y, z0 + h * 0.62, r, r * 0.9, h * 0.38, nu=8, nv=5, cell=cell, seed=seed, amp=0.2)
    elif kind == "broadlow":  # 遠くの森・山の木（三角形を少なく）
        blob(m, x, y, z0 + h * 0.45, r, r * 0.9, h * 0.55, nu=6, nv=4, cell=cell, seed=seed, amp=0.22, zmin=z0 - 0.2)
    elif kind == "pine":
        lean = 0.25 * math.sin(seed * 3.1)
        sweep(m, [(x, y, z0 - 0.1), (x + lean * 0.5, y, z0 + h * 0.4), (x + lean, y + 0.1, z0 + h * 0.75)], r * 0.09, "wood", n=5, smooth=False)
        for (t, s) in ((0.62, 1.0), (0.82, 0.72), (0.98, 0.45)):
            blob(m, x + lean * t, y + 0.1 * t, z0 + h * t, r * s, r * s * 0.85, h * 0.1, nu=7, nv=3, cell=cell, seed=seed + t, amp=0.25)
    elif kind == "sugi":
        sugi(m, x, y, z0, h, r, seed=seed)
    elif kind == "palm":
        top = (x + 0.4 * math.cos(seed), y + 0.4 * math.sin(seed), z0 + h)
        sweep(m, [(x, y, z0 - 0.1), (x + 0.15 * math.cos(seed), y + 0.15 * math.sin(seed), z0 + h * 0.5), top], r * 0.1, "wood", n=5, smooth=False, r_end=r * 0.07)
        for k in range(6):
            a = seed + 2 * math.pi * k / 6
            tip = (top[0] + r * math.cos(a), top[1] + r * math.sin(a), top[2] - r * 0.45)
            mid = (top[0] + r * 0.55 * math.cos(a), top[1] + r * 0.55 * math.sin(a), top[2] + r * 0.12)
            sweep(m, [top, mid, tip], r * 0.12, cell, n=4, smooth=False, r_end=r * 0.03)


def bar3(m, a, b, w, cell):
    """a → b の 3 次元の細い棒（たて・ななめの棒。town13_ohori_kit.py の bar は上下がまっすぐの角材なので、たての棒には使えない）"""
    sweep(m, [a, b], w / 2, cell, n=4, smooth=False)


def rim(m, pts, r, cell, n=4):
    """閉じた輪の管（観覧車の輪）"""
    m.new_shell()
    N = len(pts)
    V = [Vector(p) for p in pts]
    rs = []
    for i in range(N):
        t = (V[(i + 1) % N] - V[i - 1]).normalized()
        ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
        a = t.cross(ref).normalized()
        b = t.cross(a).normalized()
        rs.append([tuple(V[i] + (a * math.cos(2 * math.pi * k / n) + b * math.sin(2 * math.pi * k / n)) * r) for k in range(n)])
    for i in range(N):
        j = (i + 1) % N
        for k in range(n):
            q = (k + 1) % n
            m.poly([rs[i][k], rs[i][q], rs[j][q], rs[j][k]], cell, QUAD)


def rail(m, pts, z0, hgt, cell, post_every=2.0, w=0.07):
    """手すり（上の横木＋柱）"""
    for (a, b) in zip(pts, pts[1:]):
        bar(m, (a[0], a[1], z0 + hgt - w), (b[0], b[1], z0 + hgt - w), w, w, cell)
        L_ = math.hypot(b[0] - a[0], b[1] - a[1])
        k = max(1, round(L_ / post_every))
        for i in range(k):
            t = i / k
            post(m, a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, z0, z0 + hgt - w, w * 0.6, cell, n=4)
    post(m, pts[-1][0], pts[-1][1], z0, z0 + hgt - w, w * 0.6, cell, n=4)


def stairs(m, x0, x1, ya, yb, za, zb, n, cell, top=None):
    """ya（高さ za）から yb（高さ zb）へ上がる n 段の石段（y の向き）。段は前の段と重ねない"""
    for i in range(n):
        y0 = ya + (yb - ya) * i / n
        y1 = ya + (yb - ya) * (i + 1) / n
        lo, hi = min(y0, y1), max(y0, y1)
        box(m, x0, x1, lo, hi, za - 0.02 if i == 0 else za, za + (zb - za) * (i + 1) / n, cell, top or cell)


def egret(m, x, y, z0, s=1.0, turn=0.0):
    """白いさぎ（1/13 では小さすぎるので、約 3 倍の 0.8 studs）。体・首・頭・くちばし・足"""
    c, sn = math.cos(turn), math.sin(turn)
    P = lambda dx, dy, dz: (x + (dx * c - dy * sn) * s, y + (dx * sn + dy * c) * s, z0 + dz * s)  # noqa: E731
    for dx in (-0.06, 0.06):
        bar3(m, P(dx, 0.0, 0.0), P(dx, 0.02, 0.36), 0.035 * s, "wood")
    blob(m, *P(0, 0, 0.46), 0.12 * s, 0.24 * s, 0.11 * s, nu=6, nv=4, cell="white", seed=x)
    sweep(m, [P(0, 0.16, 0.5), P(0, 0.2, 0.66), P(0, 0.16, 0.76)], 0.035 * s, "white", n=4, smooth=False)
    blob(m, *P(0, 0.19, 0.79), 0.05 * s, 0.07 * s, 0.045 * s, nu=5, nv=3, cell="white", seed=y)
    bar3(m, P(0, 0.24, 0.79), P(0, 0.36, 0.77), 0.03 * s, "gold")


def gate2(m, cx, cy, w, d, h1, h2, roof_h, wall="white", col="verm", roof="kawara", rail_cell="verm"):
    """2 階の門（楼門）: 1 階は柱と通り道、2 階は縁と高欄、上に入母屋ふうの反りのある屋根。戻り値 = 屋根のてっぺんの高さ"""
    x0, x1, y0, y1 = cx - w / 2, cx + w / 2, cy - d / 2, cy + d / 2
    box(m, x0 - 0.3, x1 + 0.3, y0 - 0.3, y1 + 0.3, 0.0, 0.35, "stone")  # 基だん
    for x in (x0 + 0.2, cx - w / 6, cx + w / 6, x1 - 0.2):
        for y in (y0 + 0.2, y1 - 0.2):
            post(m, x, y, 0.35, h1, 0.17, col, n=6)
    for x0w, x1w in ((x0, cx - w / 6 - 0.2), (cx + w / 6 + 0.2, x1)):  # 両がわのかべ（まん中が通り道）
        box(m, x0w + 0.1, x1w, y0 + 0.35, y1 - 0.35, 0.35, h1 - 0.3, wall)
    box(m, x0 - 0.1, x1 + 0.1, y0 - 0.1, y1 + 0.1, h1 - 0.3, h1, col)  # 1 階の梁
    curved_roof(m, x0 - 0.8, x1 + 0.8, y0 - 0.8, y1 + 0.8, h1, 0.55, cell=roof, sori=0.3, end_cell=roof, over=0.1)  # 1 階の腰屋根
    box(m, x0 - 0.35, x1 + 0.35, y0 - 0.35, y1 + 0.35, h1 + 0.35, h1 + 0.5, "wood")  # 2 階の縁
    rail(m, [(x0 - 0.3, y0 - 0.3), (x1 + 0.3, y0 - 0.3), (x1 + 0.3, y1 + 0.3), (x0 - 0.3, y1 + 0.3), (x0 - 0.3, y0 - 0.3)], h1 + 0.5, 0.45, rail_cell, 1.2, 0.08)
    box(m, x0 + 0.25, x1 - 0.25, y0 + 0.25, y1 - 0.25, h1 + 0.5, h2, wall, top=col)
    for x in (x0 + 0.25, cx, x1 - 0.25):
        post(m, x, y0 + 0.2, h1 + 0.5, h2, 0.13, col, n=6)
    curved_roof(m, x0 - 1.1, x1 + 1.1, y0 - 1.1, y1 + 1.1, h2, roof_h, cell=roof, sori=0.45, end_cell="white", over=0.25)
    box(m, x0 - 0.6, x1 + 0.6, cy - 0.12, cy + 0.12, h2 + roof_h - 0.02, h2 + roof_h + 0.22, "kawara")  # 棟
    return h2 + roof_h


def hall(m, x0, x1, y0, y1, h, roof_h, wall="renji", base_h=0.5, col="verm", roof="kawara", end="white", ridge_at=0.5, over_eave=0.9, posts=4):
    """社の建物（拝殿・本殿）: 石の基だん・縁・柱・かべ・反りのある切妻の屋根（棟は X の向き）"""
    box(m, x0 - 0.4, x1 + 0.4, y0 - 0.4, y1 + 0.4, 0.0, base_h, "stone")
    box(m, x0 - 0.2, x1 + 0.2, y0 - 0.2, y1 + 0.2, base_h, base_h + 0.15, "wood")
    box(m, x0 + 0.15, x1 - 0.15, y0 + 0.15, y1 - 0.15, base_h + 0.15, h, wall, top="wood")
    for i in range(posts):
        x = x0 + (x1 - x0) * i / (posts - 1)
        post(m, x, y0, base_h + 0.15, h, 0.14, col, n=6)
    curved_roof(m, x0 - over_eave, x1 + over_eave, y0 - over_eave, y1 + over_eave, h, roof_h, cell=roof, ridge_at=ridge_at, end_cell=end, over=0.2)
    yr = (y0 - over_eave) + (y1 - y0 + 2 * over_eave) * ridge_at
    box(m, x0 - over_eave * 0.6, x1 + over_eave * 0.6, yr - 0.12, yr + 0.12, h + roof_h - 0.03, h + roof_h + 0.2, "kawara")
    return yr


def roof_cols(L, x0, x1, y0, y1, h, roof_h, ridge_at=0.5, over=0.9):
    """反りのある切妻の屋根に乗れる坂の板 2 枚（軒から棟へ）"""
    Y0, Y1 = y0 - over, y1 + over
    yr = Y0 + (Y1 - Y0) * ridge_at
    w = x1 - x0 + 2 * over
    cx = (x0 + x1) / 2
    zr = h + roof_h * 0.92  # 反りで棟の近くが急なので、板は少し低め
    L.col.ramp((cx, Y0 + 0.3, h + 0.05), (cx, yr, zr), w, 0.6)
    L.col.ramp((cx, Y1 - 0.3, h + 0.05), (cx, yr, zr), w, 0.6)


def slab_ground(m, x0, x1, y0, y1, cell, z1=0.06, step=4.0):
    """地面の板（芝生・石だたみ・砂利）。町の地面 0 より少しだけ上（同じ高さで重ならないように）"""
    slab(m, x0, x1, y0, y1, -0.1, z1, cell, step=step)


# =====================================================================================================
# 1. 海の水族館（lm_marineworld）
# 公開の特ちょう: 海の中道の博多湾がわにある大きな水族館。大きな水そう、イルカ・アシカのショーのプール（うしろが海に見える）。
# 形は自分で決めた: 波のようにゆるく曲がる屋根の 2 階の館・大水そうの丸い塔・ショーのプールと海を向いた段の客席・やしの木。
# 実物 約 130 × 70 m → 1/13 で 36 × 19 studs。看板・名前・ロゴなし。
# =====================================================================================================
def build_marineworld():
    L = Land("marineworld", "海の水族館", (-27, 27, -18, 18))
    a, b, c = L.m("station"), L.m("hakata"), L.m("dazaifu")
    slab_ground(b, -27, 27, -18, 18, "paving")
    # 館（パネルのかべ・正面の大きなガラス・2 階の帯）
    X0, X1, Y0, Y1, H = -20.0, 8.0, -9.0, 9.0, 4.6
    box(a, X0, X1, Y0, Y1, 0.0, H, "panel", top="roof")
    box(a, -9.0, 1.0, Y0 - 0.15, Y0 + 0.2, 0.06, 3.6, "glass")  # 入口のガラス
    box(a, X0 - 0.1, X1 + 0.1, Y0 - 0.25, Y1 + 0.25, 2.2, 2.45, "ledge")  # 2 階の帯
    for x in (-9.0, -4.0, 1.0):
        box(a, x - 0.18, x + 0.18, Y0 - 0.5, Y0 - 0.1, 0.06, 3.7, "ledge")  # 入口の柱
    box(a, -10.5, 2.5, Y0 - 2.2, Y0 - 0.1, 3.7, 3.95, "ledge", top="roof")  # 入口のひさし
    # 波のような屋根（おくへ向かって 2 つの波）。上は当たりの坂の板と同じ高さ
    def wave(y):
        t = (y - (Y0 - 0.6)) / (Y1 - Y0 + 1.2)
        return H + 0.15 + 1.6 * math.sin(math.pi * t) ** 1.2
    ys = grid(Y0 - 0.6, Y1 + 0.6, 1.2)
    a.new_shell()
    a.smooth = True
    for y0_, y1_ in zip(ys, ys[1:]):
        a.poly([(X0 - 0.6, y0_, wave(y0_)), (X1 + 0.6, y0_, wave(y0_)), (X1 + 0.6, y1_, wave(y1_)), (X0 - 0.6, y1_, wave(y1_))], "panel", QUAD)
        a.poly([(X1 + 0.6, y0_, wave(y0_) - 0.3), (X0 - 0.6, y0_, wave(y0_) - 0.3), (X0 - 0.6, y1_, wave(y1_) - 0.3), (X1 + 0.6, y1_, wave(y1_) - 0.3)], "soffit", QUAD)
    a.smooth = False
    for xe, sgn in ((X0 - 0.6, -1), (X1 + 0.6, 1)):
        for y0_, y1_ in zip(ys, ys[1:]):
            q = [(xe, y0_, wave(y0_) - 0.3), (xe, y1_, wave(y1_) - 0.3), (xe, y1_, wave(y1_)), (xe, y0_, wave(y0_))]
            a.poly(q if sgn < 0 else list(reversed(q)), "ledge", QUAD)
    a.poly([(X0 - 0.6, ys[0], wave(ys[0]) - 0.3), (X0 - 0.6, ys[0], wave(ys[0])), (X1 + 0.6, ys[0], wave(ys[0])), (X1 + 0.6, ys[0], wave(ys[0]) - 0.3)], "ledge")
    a.poly([(X1 + 0.6, ys[-1], wave(ys[-1]) - 0.3), (X1 + 0.6, ys[-1], wave(ys[-1])), (X0 - 0.6, ys[-1], wave(ys[-1])), (X0 - 0.6, ys[-1], wave(ys[-1]) - 0.3)], "ledge")
    # 屋根の当たり: 箱（屋上の高さ H）＋ 坂の板 2 枚（波の山へ）
    L.col.box(X0, X1, Y0, Y1, 0.0, H)
    mid = (Y0 + Y1) / 2
    L.col.ramp(((X0 + X1) / 2, Y0 - 0.6, wave(Y0 - 0.6)), ((X0 + X1) / 2, mid, wave(mid)), X1 - X0 + 1.2, 0.6)
    L.col.ramp(((X0 + X1) / 2, Y1 + 0.6, wave(Y1 + 0.6)), ((X0 + X1) / 2, mid, wave(mid)), X1 - X0 + 1.2, 0.6)
    L.ground.append(({1, 2}, lambda x, y: wave(y), (X0, X1, Y0 - 0.5, Y1 + 0.5)))
    # 大水そうの丸い塔（ガラスの帯と、青い光の見える上の帯）
    rings(a, [ring(4.2, 16, 0.0, 12.0, 4.0), ring(4.2, 16, 2.0, 12.0, 4.0)], ["panel"], "roof", "panel")
    rings(a, [ring(4.25, 16, 2.0, 12.0, 4.0), ring(4.25, 16, 4.4, 12.0, 4.0)], ["glass"], "roof", "glass")
    rings(a, [ring(4.2, 16, 4.4, 12.0, 4.0), ring(4.2, 16, 6.2, 12.0, 4.0), ring(3.6, 16, 6.6, 12.0, 4.0)], ["panel", "ledge"], "roof", "panel")
    L.col.cyl(12.0, 4.0, 8.4, 0.0, 6.6)
    # ショーのプール（うしろ = おく +Y が海）と、海を向いた段の客席
    PX, PY = 18.0, 9.0
    rings(b, [ring(5.6, 20, -0.1, PX, PY), ring(5.6, 20, 0.45, PX, PY)], ["paving"], "paving", "paving")  # ふち
    rings(b, [ring(5.0, 20, 0.0, PX, PY), ring(5.0, 20, 0.5, PX, PY)], ["water"], "water", "water")
    blob(b, PX, PY + 3.0, 0.5, 1.4, 0.8, 0.5, nu=8, nv=4, cell="paving", seed=2, zmin=0.3)  # 台の岩（イルカが飛ぶ前の台）
    for i in range(4):  # 客席 4 段（前から後ろへ高く）
        y0_ = PY - 6.4 - 1.3 * (i + 1)
        box(b, PX - 7.5, PX + 7.5, y0_, y0_ + 1.3 if i == 0 else y0_ + 1.3, 0.0, 0.55 * (i + 1), "band_teal", top="teal_plain")
    L.col.ramp((PX, PY - 6.4, 0.55), (PX, PY - 6.4 - 1.3 * 3.5, 0.55 * 4), 15.0, 0.6)
    for x in (PX - 7.5, PX + 7.5):
        post(b, x, PY - 11.6, 0.0, 3.4, 0.1, "steel")
    box(b, PX - 7.7, PX + 7.7, PY - 12.2, PY - 7.0, 3.4, 3.55, "white")  # 客席の日よけ
    # やしの木と植えこみ
    for (x, y, s) in ((-24, -14, 0.3), (-24, -4, 1.4), (-24, 6, 2.2), (-14, -15, 3.1), (4, -15, 4.0), (24, -16, 4.6), (24, -3, 5.5), (-6, 14, 6.1), (2, 15, 0.9)):
        tree(c, x, y, 0.06, 4.2, 1.5, seed=s, kind="palm")
    for (x, y) in ((-17, -14), (-1, -14), (11, -15)):
        box(c, x - 2.0, x + 2.0, y - 0.8, y + 0.8, 0.0, 0.5, "stone", top="grass")
        blob(c, x, y, 0.55, 1.8, 0.6, 0.45, nu=8, nv=3, cell="foliage", seed=x, zmin=0.45)
    return L


# =====================================================================================================
# 2. 海の中道の公園（lm_uminakapark）
# 公開の数: 約 350 ha・大観覧車 高さ 62.5 m・花の丘（春のネモフィラ 約 120 万本・秋のコキア）・夏のプール（長さ約 100 m のすべり台）。
# 1/13 では敷地が約 500 studs になるので、観覧車・花の丘・プールとすべり台・芝生と道を 64 × 52 にまとめた。観覧車は 1/13 どおり 17 studs。
# =====================================================================================================
def build_uminakapark():
    L = Land("uminakapark", "海の中道の公園", (-32, 32, -26, 26))
    g, h = L.m("dazaifu"), L.m("hakata")
    slab_ground(g, -32, 32, -26, 26, "grass", step=4.0)
    # 道（サイクリングの道・砂利）
    for (x0, x1, y0, y1) in ((-32, 32, -21.5, -19.5), (-3, -1, -19.5, 26), (-32, -3, 20.5, 22.5)):
        slab(g, x0, x1, y0, y1, -0.1, 0.1, "gravel", step=4.0)
    # 花の丘（6 つの坂の板の丘）。春の青い花（dazaifu の青）と、白・黄色の帯、細い土の道
    def flowers(x, y, z):
        if z < 0.1:
            return "grass"
        return "metal"  # 春の青い花（色の帯を四角で分けると、ぎざぎざに見えるので 1 色）
    hill(L, g, -15.0, 6.0, 13.0, 3.0, 3.8, dirs=14, rings=4, topfn=flowers, noise=0.1)
    # 大観覧車（直径 15・てっぺん 17）。軸は Y の向き・正面から輪が見える
    WX, WY, HUB, R = 17.0, 12.0, 9.2, 7.4
    box(h, WX - 3.0, WX + 3.0, WY - 2.2, WY + 2.2, 0.0, 1.0, "white", top="paving")  # のり場
    L.col.box(WX - 3.0, WX + 3.0, WY - 2.2, WY + 2.2, 0.0, 1.0)
    for yy in (WY - 0.7, WY + 0.7):
        for sx in (-1, 1):
            bar3(h, (WX + sx * 3.4, yy + (yy - WY) * 1.6, 0.0), (WX + sx * 0.1, yy, HUB), 0.32, "steel")  # A の形の足
    ycyl(h, WX, WY - 1.2, WY + 1.2, HUB, 0.5, "steel", n=10)  # 軸
    N = 18
    for yy in (WY - 0.55, WY + 0.55):
        pts = [(WX + R * math.cos(2 * math.pi * k / N), yy, HUB + R * math.sin(2 * math.pi * k / N)) for k in range(N)]
        rim(h, pts, 0.13, "white")
        for k in range(0, N, 2):
            bar3(h, (WX, yy, HUB), pts[k], 0.1, "white")
    cols = ("red_plain", "ochre_plain", "teal_plain", "purple_plain", "white", "red_plain")
    for k in range(N):  # ゴンドラ（色ちがい）
        a_ = 2 * math.pi * k / N
        gx, gz = WX + R * math.cos(a_), HUB + R * math.sin(a_) - 0.75
        bar3(h, (gx, WY - 0.55, gz + 0.75), (gx, WY + 0.55, gz + 0.75), 0.07, "steel")
        blob(h, gx, WY, gz, 0.45, 0.4, 0.5, nu=5, nv=3, cell=cols[k % len(cols)], seed=k)
    # 夏のプール: 流れるプール（輪）と、塔からの赤いすべり台（ぐるっと回って下りる）
    PX, PY = 15.0, -10.0
    rings(h, [ring(7.2, 20, -0.1, PX, PY), ring(7.2, 20, 0.2, PX, PY)], ["paving"], "paving", "paving")
    b_ = h
    b_.new_shell()
    n_ = 20
    outer = ring(6.6, n_, 0.25, PX, PY)
    inner = ring(4.0, n_, 0.25, PX, PY)
    for k in range(n_):
        j = (k + 1) % n_
        b_.poly([inner[k], outer[k], outer[j], inner[j]], "water", QUAD)
    lo_o, lo_i = ring(6.6, n_, 0.15, PX, PY), ring(4.0, n_, 0.15, PX, PY)
    for k in range(n_):
        j = (k + 1) % n_
        b_.poly([lo_o[j], lo_o[k], lo_i[k], lo_i[j]], "water")
        b_.poly([lo_o[k], lo_o[j], outer[j], outer[k]], "water")
        b_.poly([lo_i[j], lo_i[k], inner[k], inner[j]], "water")
    rings(g, [ring(3.9, 14, 0.0, PX, PY), ring(3.9, 14, 0.35, PX, PY)], ["stone"], "grass", "stone")  # まん中の島
    TX, TY = PX - 2.0, PY + 1.0
    for (dx, dy) in ((-0.9, -0.9), (0.9, -0.9), (0.9, 0.9), (-0.9, 0.9)):
        post(h, TX + dx, TY + dy, 0.35, 6.0, 0.12, "steel")
    box(h, TX - 1.2, TX + 1.2, TY - 1.2, TY + 1.2, 5.6, 6.0, "white")
    box(h, TX - 1.3, TX + 1.3, TY - 1.3, TY + 1.3, 7.2, 7.4, "red")  # 塔の屋根
    for (dx, dy) in ((-1.1, -1.1), (1.1, 1.1)):
        post(h, TX + dx, TY + dy, 6.0, 7.2, 0.08, "steel")
    pts = []
    for k in range(29):
        t = k / 28
        a_ = math.pi * 0.25 + t * math.pi * 3.2
        r_ = 2.0 + 3.2 * t
        pts.append((TX + r_ * math.cos(a_), TY + r_ * math.sin(a_), 6.0 - 5.5 * t))
    sweep(h, pts, 0.42, "red_plain", n=6)
    L.col.box(TX - 1.2, TX + 1.2, TY - 1.2, TY + 1.2, 5.6, 6.0)
    # 木（公園のまわり）
    for i, (x, y) in enumerate(((-29, -24), (-22, -24), (-12, -24), (2, -24), (27, -24), (29, -15), (29, 0), (29, 23), (22, 24), (6, 24),
                                (-8, 24), (-20, 25), (-29, 24), (-30, 12), (-30, -4), (-30, -13), (4, 4), (6, 18))):
        tree(g, x, y, 0.06, 3.6 + 0.8 * math.sin(i), 1.5, seed=i, kind="broadlow" if i % 3 else "pine")
    return L


# =====================================================================================================
# 3. 金印公園（lm_kinin）
# 公開の特ちょう: 志賀島の南の海ぞい。1784 年に「漢委奴国王」の金印が見つかった所。石段を上がった所に記念の碑と展望の広場、博多湾が見える。
# 金印の実物は 2.3 cm 四方（とても小さい）なので、碑の前の台の金印の模型は大きく 1.4 studs にした（遊びの目じるし・字なし）。
# =====================================================================================================
def build_kinin():
    L = Land("kinin", "金印公園", (-12, 12, -10, 10))
    m = L.m("dazaifu")
    slab_ground(m, -12, 12, -10, -3, "grass")
    # 石垣の上の広場（高さ 1.8）と、まん中の石段
    TZ = 1.8
    m.new_shell()
    box(m, -11.0, 11.0, -3.0, 9.0, 0.0, TZ, "rock", top="gravel")
    L.col.box(-11.0, 11.0, -3.0, 9.0, 0.0, TZ)
    stairs(m, -1.6, 1.6, -7.2, -3.0, 0.0, TZ, 6, "stone")
    L.col.ramp((0, -7.2, 0.15), (0, -3.0, TZ), 3.2, 0.6)
    for x in (-1.8, 1.8):
        box(m, x - 0.2, x + 0.2, -7.2, -3.0, 0.0, 0.5, "stone")  # 石段のふち
    # 碑（大きな自然石の板・字なし）と台
    box(m, -2.4, 2.4, 4.0, 6.4, TZ, TZ + 0.5, "stone")
    L.col.box(-2.4, 2.4, 4.0, 6.4, TZ, TZ + 0.5)
    m.new_shell()
    roundrock(m, 0.0, 5.2, TZ + 0.45, TZ + 4.6, 1.15, n=10, levels=6, seed=4, top="rock", waist=1.0)
    L.col.box(-1.1, 1.1, 4.5, 5.9, TZ + 0.5, TZ + 4.4)
    # 金印の模型（四角い印と、とぐろをまいたへびのつまみ）
    box(m, -1.2, 1.2, 0.6, 2.4, TZ, TZ + 1.2, "stone")  # 台
    L.col.box(-1.2, 1.2, 0.6, 2.4, TZ, TZ + 1.2)
    box(m, -0.7, 0.7, 0.8, 2.2, TZ + 1.2, TZ + 1.75, "gold")
    pts = []
    for k in range(13):
        t = k / 12
        a_ = t * math.pi * 3.0
        pts.append((0.35 * math.cos(a_) * (1 - 0.4 * t), 1.5 + 0.35 * math.sin(a_) * (1 - 0.4 * t), TZ + 1.85 + 0.45 * t))
    sweep(m, pts, 0.12, "gold", n=6)
    blob(m, pts[-1][0] + 0.12, pts[-1][1] - 0.1, pts[-1][2] + 0.12, 0.13, 0.17, 0.1, nu=6, nv=3, cell="gold", seed=1)
    # 石の灯ろう 2 つ・松・海がわ（前）の手すり・ベンチ
    for x in (-4.5, 4.5):
        box(m, x - 0.4, x + 0.4, 2.2, 3.0, TZ, TZ + 0.2, "stone")
        post(m, x, 2.6, TZ + 0.2, TZ + 1.0, 0.12, "stone", n=6)
        box(m, x - 0.32, x + 0.32, 2.28, 2.92, TZ + 1.0, TZ + 1.45, "stone")
        cone(m, [ring(0.55, 6, TZ + 1.45, x, 2.6)], (x, 2.6, TZ + 1.85), [], "stone", "stone")
    rail(m, [(-11.0, -2.8), (-1.9, -2.8)], TZ, 0.8, "wood", 1.6)
    rail(m, [(1.9, -2.8), (11.0, -2.8)], TZ, 0.8, "wood", 1.6)
    for (x, y, s) in ((-8.5, 6.5, 1), (8.5, 6.0, 2), (-8.0, 0.5, 3), (9.0, 1.0, 4), (-5.0, 8.0, 5), (5.5, 8.2, 6), (-9.5, -7.0, 7), (9.5, -7.5, 8)):
        tree(m, x, y, TZ if y > -3 else 0.06, 3.6, 1.4, seed=s, kind="pine")
    for x in (-7.5, 7.5):
        box(m, x - 1.0, x + 1.0, -1.6, -1.2, TZ + 0.35, TZ + 0.5, "wood")
        for xx in (x - 0.8, x + 0.8):
            box(m, xx - 0.1, xx + 0.1, -1.55, -1.25, TZ, TZ + 0.35, "stone")
    return L


# =====================================================================================================
# 4. 志賀海神社（lm_shikaumi）
# 公開の特ちょう: 海の神さまの総本社。入口で砂をふってきよめる・石段・楼門・拝殿と本殿・1 万本以上の鹿の角をおさめた鹿角堂・海を向いた遥拝所。
# 形は社の「よくある形」（2 階の楼門・入母屋/流造の屋根）から自分で決めた。紋・字なし。鹿の角は見えるように 2 倍の大きさ。
# =====================================================================================================
def build_shikaumi():
    L = Land("shikaumi", "志賀海神社", (-17, 17, -21, 21))
    m = L.m("dazaifu")
    slab_ground(m, -17, 17, -21, -10, "gravel")
    # 鳥居（石・海がわの入口）
    torii(m, 0.0, -18.0, 0.0, 4.2, 3.4, "stone", r=0.24)
    # 石垣の上の境内（高さ 2.4）・石段
    PZ = 2.4
    box(m, -16.0, 16.0, -10.0, 20.0, 0.0, PZ, "rock", top="gravel")
    L.col.box(-16.0, 16.0, -10.0, 20.0, 0.0, PZ)
    stairs(m, -1.8, 1.8, -15.0, -10.0, 0.0, PZ, 8, "stone")
    L.col.ramp((0, -15.0, 0.15), (0, -10.0, PZ), 3.6, 0.6)
    # 楼門
    # 楼門は境内の上に置く（gate2 は 0 から作るので、高さ PZ ぶん上げた形にする）
    sub = EMesh("tmp_gate", DAZ2)
    gtop = gate2(sub, 0.0, -7.5, 5.2, 2.8, 2.6, 4.6, 1.6)
    _merge(sub, m, (0, 0, PZ))
    L.col.box(-2.6, 2.6, -8.9, -6.1, PZ, PZ + 4.6)
    # 拝殿・本殿（流造）
    hall(m, -4.2, 4.2, 1.0, 6.0, PZ + 2.6, 1.9, wall="renji", base_h=PZ + 0.4, ridge_at=0.5)
    L.col.box(-4.2, 4.2, 1.0, 6.0, 0.0, PZ + 2.6)
    roof_cols(L, -4.2, 4.2, 1.0, 6.0, PZ + 2.6, 1.9)
    hall(m, -3.2, 3.2, 10.0, 15.0, PZ + 3.2, 2.2, wall="honden", base_h=PZ + 0.8, ridge_at=0.62, over_eave=1.0)
    L.col.box(-3.2, 3.2, 10.0, 15.0, 0.0, PZ + 3.2)
    roof_cols(L, -3.2, 3.2, 10.0, 15.0, PZ + 3.2, 2.2, ridge_at=0.62, over=1.0)
    box(m, -1.0, 1.0, 6.0, 10.0, PZ, PZ + 2.2, "white", top="kawara")  # 渡り廊下
    # 鹿角堂（格子の正面から、白い角の山が見える）
    DX, DY = 10.0, 2.0
    box(m, DX - 2.0, DX + 2.0, DY - 1.5, DY + 1.5, PZ, PZ + 0.3, "stone")
    box(m, DX - 1.8, DX + 1.8, DY - 0.9, DY + 1.3, PZ + 0.3, PZ + 2.2, "wood")
    for k in range(9):
        x = DX - 1.6 + 3.2 * k / 8
        box(m, x - 0.05, x + 0.05, DY - 1.3, DY - 1.2, PZ + 0.3, PZ + 2.2, "wood")  # 前の格子
    for k in range(26):  # 角（えだわかれした白い棒を、つみ上げる）
        rx = DX - 1.4 + 2.8 * ((k * 0.618) % 1.0)
        rz = PZ + 0.35 + 1.4 * ((k * 0.381) % 1.0) * (1 - abs(rx - DX) / 2.2)
        a_ = k * 2.3
        p0 = (rx, DY - 1.0, rz)
        p1 = (rx + 0.5 * math.cos(a_), DY - 1.05, rz + 0.35 + 0.15 * math.sin(a_))
        bar3(m, p0, p1, 0.08, "white")
        bar3(m, ((p0[0] + p1[0]) / 2, DY - 1.05, (p0[2] + p1[2]) / 2), (p1[0] - 0.2, DY - 1.1, p1[2] + 0.2), 0.06, "white")
    curved_roof(m, DX - 2.4, DX + 2.4, DY - 1.9, DY + 1.9, PZ + 2.2, 1.1, cell="hiwada", end_cell="wood", over=0.1)
    L.col.box(DX - 2.0, DX + 2.0, DY - 1.5, DY + 1.5, PZ, PZ + 2.5)
    # 遥拝所（境内の左はし・海を向いた石の台と小さな鳥居）
    box(m, -15.0, -11.0, -9.0, -5.0, PZ, PZ + 0.3, "stone")
    torii(m, -13.0, -8.4, PZ + 0.3, 1.8, 1.6, "stone", r=0.12)
    # すぎと、くすの木
    for (x, y, hh, s) in ((-13.5, 2, 7.5, 1), (-12, 12, 8.0, 2), (-6.5, 18, 7.8, 3), (6.5, 18, 8.2, 4), (12.5, 12, 7.6, 5), (13.5, -6, 7.0, 6), (-7.5, -3, 6.8, 7), (7.5, -3.5, 6.6, 8)):
        tree(m, x, y, PZ, hh, 1.2, seed=s, kind="sugi")
    for (x, y, s) in ((-11, -16, 1), (11, -17, 2), (-14.5, -12, 3), (14, -13, 4)):
        tree(m, x, y, 0.06, 4.4, 2.0, seed=s, kind="broad")
    return L


def _merge(src, dst, off):
    """作りかけの形 src を、off だけずらして dst に入れる（同じ画像の組どうし）"""
    tmp = bpy.data.meshes.new("tmp_merge")
    src.bm.to_mesh(tmp)
    src.bm.free()
    for v in tmp.vertices:
        v.co.x += off[0]
        v.co.y += off[1]
        v.co.z += off[2]
    dst.bm.from_mesh(tmp)
    dst.cache = {}
    bpy.data.meshes.remove(tmp)


# =====================================================================================================
# 5. 志賀島の展望台（lm_shiomi）
# 公開の特ちょう: 志賀島の山の上の公園の展望台。博多湾・能古島・玄界島、晴れた日は壱岐や沖ノ島まで見える。
# 実物の山は高さ約 170 m（1/13 で 46 studs）なので 10 studs の丘に縮め、てっぺんに 2 段の丸い展望台（形は自分で決めた）。
# =====================================================================================================
def build_shiomi():
    L = Land("shiomi", "志賀島の展望台", (-21, 21, -21, 21))
    g = L.m("dazaifu")
    H = 10.0

    def ground(x, y, z):
        if z > H - 0.15:
            return "gravel"
        a_ = math.atan2(y, x)
        r_ = math.hypot(x, y)
        # 山を 1 周半して登る道（土）
        t = (r_ - 4.0) / 16.0
        if 0 < t < 1 and abs(((a_ / (2 * math.pi) + t * 1.5) % 1.0) - 0.5) < 0.035:
            return "soil"
        return "grass" if z < 3.0 else "forest"
    hill_ids, _ = hill(L, g, 0.0, 0.0, 19.0, 4.0, H, dirs=16, rings=6, topfn=ground, noise=0.2)
    # 展望台（コンクリートの柱・らせんの階段・2 段の丸い床と手すり）
    rings(g, [ring(1.3, 12, H - 0.1), ring(1.3, 12, H + 3.6)], ["white"], "white", "white")
    rings(g, [ring(3.4, 16, H + 3.6), ring(3.4, 16, H + 4.0)], ["white"], "stone", "white")
    pts = [(3.25 * math.cos(2 * math.pi * k / 24), 3.25 * math.sin(2 * math.pi * k / 24)) for k in range(25)]
    rail(g, pts, H + 4.0, 0.7, "metal", 1.4, 0.07)
    rings(g, [ring(1.0, 12, H + 4.0), ring(1.0, 12, H + 5.6)], ["white"], "white", "white")
    rings(g, [ring(2.3, 14, H + 5.6), ring(2.3, 14, H + 5.95)], ["white"], "stone", "white")
    pts = [(2.18 * math.cos(2 * math.pi * k / 18), 2.18 * math.sin(2 * math.pi * k / 18)) for k in range(19)]
    rail(g, pts, H + 5.95, 0.7, "metal", 1.4, 0.07)
    cone(g, [ring(2.0, 12, H + 7.4)], (0, 0, H + 8.3), [], "kawara", "white")  # 上の日よけの屋根
    for k in range(4):
        a_ = math.pi / 4 + k * math.pi / 2
        post(g, 1.8 * math.cos(a_), 1.8 * math.sin(a_), H + 5.95, H + 7.4, 0.08, "metal")
    for k in range(16):  # らせんの階段（柱のまわりの段）
        a_ = 2 * math.pi * k / 12
        z = H + 3.6 * k / 16
        bar(g, (1.3 * math.cos(a_), 1.3 * math.sin(a_), z), (2.5 * math.cos(a_), 2.5 * math.sin(a_), z), 0.7, 0.12, "stone")
    L.col.cyl(0.0, 0.0, 6.8 * math.cos(math.pi / 16), H, H + 4.0)  # 16 角の床の内側の円
    L.col.cyl(0.0, 0.0, 4.6 * math.cos(math.pi / 14), H + 4.0, H + 5.95)  # 上の段の床（14 角の内側の円）（柱と床。下の段の上に立つ）
    n_ = len(L.col.s)
    L.ground.append(({n_ - 2, n_ - 1}, None, (-3.4, 3.4, -3.4, 3.4)))  # 2 つの床の上の面も、メッシュとのずれを数える
    # 山の木（くす・松）
    k = 0
    for i in range(24):
        a_ = i * 2.399
        r_ = 6.5 + 12.0 * ((i * 0.618) % 1.0)
        x, y = r_ * math.cos(a_), r_ * math.sin(a_)
        z0 = L.col.top(x, y, hill_ids) or 0.0
        tree(g, x, y, z0 - 0.1, 3.4 + 1.2 * ((i * 0.37) % 1.0), 1.6, seed=i, kind="broadlow" if i % 4 else "pine", cell="foliage" if i % 2 else "forest")
    return L


# =====================================================================================================
# 6. 雁の巣の運動公園（lm_ganosu）
# 公開の特ちょう: 海の中道のつけねの大きな運動公園（もとは飛行場）。野球場・サッカーの広場・テニスコート、海の風をさえぎる松林。
# 1/13 の大きさ: 野球のグラウンド 約 100 m → 27 studs・サッカー 105 × 68 m → 29 × 19 studs。敷地は 64 × 48 にまとめた。
# =====================================================================================================
def build_ganosu():
    L = Land("ganosu", "雁の巣の運動公園", (-32, 32, -24, 24))
    g, h = L.m("dazaifu"), L.m("hakata")
    slab_ground(g, -32, 32, -24, 24, "grass", z1=0.05)
    # 野球場（ホーム = (-24, -16)・外野はおく右）
    HX, HY = -24.0, -16.0
    D = 27.0
    g.new_shell()
    fan = [(HX, HY, 0.08)]
    for k in range(13):
        a_ = math.radians(0 + 90 * k / 12)
        fan.append((HX + D * math.cos(a_), HY + D * math.sin(a_), 0.08))
    lo = [(p[0], p[1], 0.0) for p in fan]
    g.poly(fan, "grass")
    g.poly(list(reversed(lo)), "grass")
    for i in range(len(fan)):
        j = (i + 1) % len(fan)
        g.poly([lo[i], lo[j], fan[j], fan[i]], "grass")
    # 内野の土（扇）と、ダイヤモンドの芝
    g.new_shell()
    inf = [(HX, HY, 0.11)] + [(HX + 11.0 * math.cos(math.radians(90 * k / 6)), HY + 11.0 * math.sin(math.radians(90 * k / 6)), 0.11) for k in range(7)]
    lo2 = [(p[0], p[1], 0.07) for p in inf]
    g.poly(inf, "soil")
    g.poly(list(reversed(lo2)), "soil")
    for i in range(len(inf)):
        j = (i + 1) % len(inf)
        g.poly([lo2[i], lo2[j], inf[j], inf[i]], "soil")
    c45 = math.cos(math.radians(45))
    box(g, HX + 1.6, HX + 6.6, HY + 1.6, HY + 6.6, 0.07, 0.13, "grass")  # 内野の芝（四角）
    for (bx, by) in ((HX + 7.0, HY), (HX + 7.0, HY + 7.0), (HX, HY + 7.0)):
        box(g, bx - 0.25, bx + 0.25, by - 0.25, by + 0.25, 0.1, 0.18, "white")  # ベース
    blob(g, HX + 3.5, HY + 3.5, 0.1, 0.9, 0.9, 0.18, nu=8, nv=3, cell="soil", seed=1, zmin=0.08)  # マウンド
    # 外野のフェンス（低い緑のかべ）と、ホームのうしろのネット・客席
    pts = [(HX + D * math.cos(math.radians(90 * k / 12)), HY + D * math.sin(math.radians(90 * k / 12))) for k in range(13)]
    for p, q in zip(pts, pts[1:]):
        bar(h, (p[0], p[1], 0.0), (q[0], q[1], 0.0), 0.2, 0.9, "teal_plain")
    for k in range(5):
        a_ = math.radians(180 + 22.5 * k)
        post(h, HX + 2.6 * math.cos(a_ + math.pi / 4), HY + 2.6 * math.sin(a_ + math.pi / 4), 0.0, 3.2, 0.06, "steel")
    for i in range(3):  # 客席（ホームのうしろ・3 段）
        box(h, HX - 6.5, HX + 1.5, HY - 6.5 + i * 0.0 - 1.0 * (i + 1), HY - 6.5 - 1.0 * i, 0.0, 0.5 * (i + 1), "paving", top="red_plain")
    L.col.ramp((HX - 2.5, HY - 6.5, 0.5), (HX - 2.5, HY - 9.0, 1.5), 8.0, 0.6)
    for (lx, ly) in ((HX - 3.0, HY - 5.0), (HX + 29.0, HY - 2.0), (HX - 2.0, HY + 29.0), (HX + 22.0, HY + 22.0)):  # 照明の塔
        if not (-32 < lx < 32 and -24 < ly < 24):
            continue
        post(h, lx, ly, 0.0, 9.0, 0.16, "steel", n=6)
        box(h, lx - 1.0, lx + 1.0, ly - 0.25, ly + 0.25, 9.0, 10.2, "white")
    # サッカーの広場（白い線・ゴール）
    SX0, SX1, SY0, SY1 = 6.0, 29.0, -21.0, -3.0
    slab(g, SX0, SX1, SY0, SY1, 0.0, 0.08, "grass", step=4.0)
    for (x0, x1, y0, y1) in ((SX0, SX1, SY0, SY0 + 0.15), (SX0, SX1, SY1 - 0.15, SY1), (SX0, SX0 + 0.15, SY0, SY1), (SX1 - 0.15, SX1, SY0, SY1),
                             ((SX0 + SX1) / 2 - 0.08, (SX0 + SX1) / 2 + 0.08, SY0, SY1)):
        box(g, x0, x1, y0, y1, 0.07, 0.1, "white")
    for sx in (SX0, SX1):
        d = 1 if sx == SX0 else -1
        for yy in ((SY0 + SY1) / 2 - 1.0, (SY0 + SY1) / 2 + 1.0):
            post(g, sx, yy, 0.0, 0.7, 0.05, "white")
        bar(g, (sx, (SY0 + SY1) / 2 - 1.0, 0.65), (sx, (SY0 + SY1) / 2 + 1.0, 0.65), 0.08, 0.08, "white")
    # テニスコート 4 面（青緑のコート・白い線・まわりのフェンス）
    for i in range(4):
        cx = 10.0 + i * 5.0
        box(h, cx - 2.0, cx + 2.0, 6.0, 15.0, 0.0, 0.1, "teal_plain")
        box(h, cx - 0.04, cx + 0.04, 6.0, 15.0, 0.1, 0.12, "white")
        box(h, cx - 2.0, cx + 2.0, 10.45, 10.55, 0.1, 0.4, "white")  # ネット
    for (p, q) in (((7.5, 5.5), (28.5, 5.5)), ((28.5, 5.5), (28.5, 15.5)), ((28.5, 15.5), (7.5, 15.5)), ((7.5, 15.5), (7.5, 5.5))):
        bar(h, (p[0], p[1], 0.0), (q[0], q[1], 0.0), 0.05, 1.0, "steel")
    # クラブハウス（小さな 2 階の建物・平たい屋根）
    box(h, -6.0, 2.0, 16.0, 22.0, 0.0, 2.6, "white", top="paving")
    box(h, -6.1, 2.1, 15.9, 16.1, 0.6, 2.0, "shop")
    L.col.box(-6.0, 2.0, 16.0, 22.0, 0.0, 2.6)
    # 海の風よけの松林（おくのはし）と、まわりの木
    for i in range(16):
        x = -30.0 + 60.0 * i / 15
        tree(g, x, 22.6 + 0.8 * math.sin(i * 1.7), 0.05, 3.8 + 0.6 * math.sin(i), 1.3, seed=i, kind="pine")
    for (x, y, s) in ((-30, -22, 1), (-30, -4, 2), (30, -22.5, 3), (3.5, -22, 4), (3.5, 2, 5)):
        tree(g, x, y, 0.05, 3.6, 1.6, seed=s, kind="broad")
    return L


# =====================================================================================================
# 7. 和白干潟（lm_wajiro）
# 公開の特ちょう: 博多湾のいちばんおくの干潟（約 80 ha）。シギ・チドリ・サギなどの渡り鳥が来る。ヨシ原と、鳥を見る場所がある。
# 1/13 では大きすぎるので 56 × 44 の場面に: 土の干潟と、くねる水の筋、ヨシ原、板の道と鳥を見る小屋、白いさぎ・小さな鳥のむれ（約 3 倍）。
# =====================================================================================================
def build_wajiro():
    L = Land("wajiro", "和白干潟", (-28, 28, -22, 22))
    g, h = L.m("dazaifu"), L.m("hakata")
    # 干潟（ゆるいでこぼこの土の面。陸 = おく +Y がわが少し高い）
    def flat(x, y):
        return 0.08 + 0.05 * nz(x * 0.15, y * 0.15) + 0.04 * (y + 22) / 44
    terrain2(g, grid(-28, 28, 2.8), grid(-22, 14, 2.4), flat, -0.2, lambda x, y, z: "soil", side="soil")
    # 水の筋（くねる 2 本。干潟より少し上の水の面）
    for (x0, amp, ph, w) in ((-6.0, 6.0, 0.0, 2.4), (14.0, 4.0, 1.7, 1.6)):
        ys = grid(-22, 12, 2.0)
        cx = [x0 + amp * math.sin(y * 0.16 + ph) for y in ys]
        h.new_shell()
        L_, R_ = [], []
        for y, c_ in zip(ys, cx):
            ww = w * (1.0 - 0.5 * (y + 22) / 34)
            L_.append((c_ - ww / 2, y))
            R_.append((c_ + ww / 2, y))
        top_z, bot_z = 0.18, 0.02
        for i in range(len(ys) - 1):
            h.poly([(L_[i][0], L_[i][1], top_z), (R_[i][0], R_[i][1], top_z), (R_[i + 1][0], R_[i + 1][1], top_z), (L_[i + 1][0], L_[i + 1][1], top_z)], "water", QUAD)
            h.poly([(L_[i + 1][0], L_[i + 1][1], bot_z), (R_[i + 1][0], R_[i + 1][1], bot_z), (R_[i][0], R_[i][1], bot_z), (L_[i][0], L_[i][1], bot_z)], "water")
            h.poly([(L_[i][0], L_[i][1], bot_z), (L_[i][0], L_[i][1], top_z), (L_[i + 1][0], L_[i + 1][1], top_z), (L_[i + 1][0], L_[i + 1][1], bot_z)], "water")
            h.poly([(R_[i + 1][0], R_[i + 1][1], bot_z), (R_[i + 1][0], R_[i + 1][1], top_z), (R_[i][0], R_[i][1], top_z), (R_[i][0], R_[i][1], bot_z)], "water")
        h.poly([(L_[0][0], L_[0][1], bot_z), (R_[0][0], R_[0][1], bot_z), (R_[0][0], R_[0][1], top_z), (L_[0][0], L_[0][1], top_z)], "water")
        h.poly([(R_[-1][0], R_[-1][1], bot_z), (L_[-1][0], L_[-1][1], bot_z), (L_[-1][0], L_[-1][1], top_z), (R_[-1][0], R_[-1][1], top_z)], "water")
    # 陸がわ（おく）の草地とヨシ原
    slab(g, -28, 28, 14, 22, -0.1, 0.3, "grass", step=4.0)
    for i in range(26):
        x = -27.0 + 54.0 * ((i * 0.618) % 1.0)
        y = 10.5 + 3.5 * ((i * 0.37) % 1.0)
        if abs(x - 6.0) < 2.2:
            continue  # 板の道のところはあける
        hh = 1.1 + 0.5 * ((i * 0.73) % 1.0)
        cone(g, [ring(0.55, 5, 0.05, x, y, i), ring(0.4, 5, hh * 0.7, x, y, i + 0.5)], (x + 0.1, y, hh), ["grass"], "soil" if i % 3 == 0 else "grass", "grass")
    # 板の道（陸から干潟へ、高さ 0.9 の足の上）と、鳥を見る小屋
    BZ = 0.9
    L.col.ramp((6.0, 20.0, 0.3), (6.0, 16.0, BZ), 2.0, 0.5)
    box(g, 5.0, 7.0, 16.0, 20.0, 0.3, 0.45, "wood")
    g.new_shell()
    wedge(g, 5.0, 7.0, 20.0, 16.0, 0.3, BZ, base=0.3, side="wood", top="wood")
    box(g, 5.0, 7.0, -4.0, 16.0, BZ - 0.15, BZ, "wood")
    L.col.box(5.0, 7.0, -4.0, 16.0, 0.0, BZ)
    for y in range(-4, 17, 4):
        for x in (5.15, 6.85):
            post(g, x, y, 0.0, BZ - 0.15, 0.08, "wood")
    rail(g, [(5.05, -4.0), (5.05, 16.0)], BZ, 0.6, "wood", 2.0, 0.06)
    rail(g, [(6.95, -4.0), (6.95, 16.0)], BZ, 0.6, "wood", 2.0, 0.06)
    box(g, 2.5, 9.5, -10.0, -4.0, BZ - 0.15, BZ, "wood")  # 小屋の床
    L.col.box(2.5, 9.5, -10.0, -4.0, 0.0, BZ)
    for (x, y) in ((2.65, -9.85), (9.35, -9.85), (2.65, -4.15), (9.35, -4.15)):
        post(g, x, y, 0.0, BZ + 2.0, 0.1, "wood")
    box(g, 2.6, 9.4, -4.3, -4.1, BZ, BZ + 0.8, "wood")
    box(g, 2.6, 9.4, -9.9, -9.7, BZ, BZ + 0.8, "wood")  # 前のかべ（のぞき窓の下）
    box(g, 2.6, 9.4, -9.9, -9.7, BZ + 1.6, BZ + 2.0, "wood")
    curved_roof(g, 2.0, 10.0, -10.6, -3.4, BZ + 2.0, 1.0, cell="hiwada", end_cell="wood", sori=0.2, over=0.1)
    roof_cols(L, 2.6, 9.4, -10.0, -4.0, BZ + 2.0, 1.0, over=0.6)
    # 鳥: さぎ 7 わと、小さな鳥のむれ（シギ・チドリ・灰色）
    for i, (x, y, t) in enumerate(((-10, -6, 0.4), (-8, -12, 2.0), (-14, 2, 1.2), (12, -14, 3.0), (16, -2, 4.1), (20, 6, 0.8), (-20, -16, 5.0))):
        egret(g, x, y, flat(x, y), 2.6, t)
    for i in range(12):
        x = -22.0 + 12.0 * ((i * 0.618) % 1.0)
        y = -18.0 + 8.0 * ((i * 0.43) % 1.0)
        z = flat(x, y)
        blob(g, x, y, z + 0.32, 0.18, 0.28, 0.14, nu=5, nv=3, cell="stone", seed=i)
        bar3(g, (x, y + 0.2, z + 0.3), (x, y + 0.4, z + 0.26), 0.05, "wood")
        bar3(g, (x, y, z - 0.02), (x, y, z + 0.22), 0.06, "wood")
    return L


# =====================================================================================================
# 8. アイランドシティ中央公園（lm_islandpark）
# 公開の数: 約 15.3 ha。体験学習のしせつ（亜熱帯の植物）・大型の複合遊具・修景池・芝生・6 つの姉妹都市の庭。
# 体験学習のしせつは有名な建築家の特ちょう的な形なので写さず、ふつうのガラスの温室にした。遊具も自分で決めた「木の形の塔」。
# =====================================================================================================
def build_islandpark():
    L = Land("islandpark", "アイランドシティ中央公園", (-30, 30, -25, 25))
    g, h, s = L.m("dazaifu"), L.m("hakata"), L.m("station")
    slab_ground(g, -30, 30, -25, 25, "grass")
    for (x0, x1, y0, y1) in ((-30, 30, -2, 0.5), (-2, 0.5, -25, 25)):
        slab(g, x0, x1, y0, y1, -0.1, 0.1, "gravel", step=4.0)
    # 修景池（でこぼこのだ円・石のふち）
    pond = []
    for k in range(18):
        a_ = 2 * math.pi * k / 18
        r_ = 1 + 0.12 * math.sin(3 * a_ + 1) + 0.08 * math.cos(5 * a_)
        pond.append((14.0 + 11.0 * r_ * math.cos(a_), 12.5 + 8.0 * r_ * math.sin(a_)))
    h.new_shell()
    for (pts_, z0, z1, cell) in ((grow(pond, 0.6), -0.05, 0.22, "paving"),):
        prism_(h, pts_, z0, z1, cell, "paving")
    prism_(h, pond, 0.0, 0.26, "water", "water")
    # 温室（ガラスのかまぼこの屋根と骨組み）
    GX0, GX1, GY0, GY1 = -24.0, -6.0, 6.0, 16.0
    box(s, GX0, GX1, GY0, GY1, 0.0, 0.5, "stone")
    box(s, GX0 + 0.2, GX1 - 0.2, GY0 + 0.2, GY1 - 0.2, 0.5, 2.0, "glass")
    R = (GY1 - GY0) / 2 - 0.2
    xs = grid(GX0 + 0.2, GX1 - 0.2, 2.0)
    cy = (GY0 + GY1) / 2
    vault = lambda t: (cy - R * math.cos(t), 2.0 + 2.6 * math.sin(t))  # noqa: E731
    s.new_shell()
    s.smooth = True
    ts = [math.pi * k / 10 for k in range(11)]
    for t0, t1 in zip(ts, ts[1:]):
        (ya, za), (yb, zb) = vault(t0), vault(t1)
        s.poly([(xs[0], ya, za), (xs[-1], ya, za), (xs[-1], yb, zb), (xs[0], yb, zb)], "glass", QUAD)
    s.smooth = False
    hub0 = (xs[0], cy, 2.0)
    hub1 = (xs[-1], cy, 2.0)
    for t0, t1 in zip(ts, ts[1:]):
        (ya, za), (yb, zb) = vault(t0), vault(t1)
        s.poly([hub0, (xs[0], yb, zb), (xs[0], ya, za)], "glass")
        s.poly([hub1, (xs[-1], ya, za), (xs[-1], yb, zb)], "glass")
    s.poly([(xs[0], vault(0)[0], 2.0), hub0, hub1, (xs[-1], vault(0)[0], 2.0)], "glass")
    s.poly([hub0, (xs[0], vault(math.pi)[0], 2.0), (xs[-1], vault(math.pi)[0], 2.0), hub1], "glass")
    for x in xs:  # 白い骨組み（アーチ）
        pts_ = [(x, vault(t)[0], vault(t)[1] + 0.05) for t in ts]
        sweep(s, pts_, 0.09, "ledge", n=4, smooth=False)
    L.col.box(GX0, GX1, GY0, GY1, 0.0, 2.0)
    L.col.ramp(((GX0 + GX1) / 2, GY0 + 0.3, 2.0 + 2.6 * 0.3), ((GX0 + GX1) / 2, cy, 4.6), GX1 - GX0 - 0.4, 0.6)
    L.col.ramp(((GX0 + GX1) / 2, GY1 - 0.3, 2.0 + 2.6 * 0.3), ((GX0 + GX1) / 2, cy, 4.6), GX1 - GX0 - 0.4, 0.6)
    for (x, y, sd) in ((-20, 11, 1), (-15, 10.5, 2), (-10, 11.5, 3)):  # 中の南の木（ガラスごしに見える）
        tree(g, x, y, 0.5, 3.4, 1.2, seed=sd, kind="palm")
    # 木の形の遊具（太い幹の塔・2 つの床・3 本のすべり台・ネット）
    TX, TY = -14.0, -14.0
    rings(g, [ring(1.4, 10, 0.0, TX, TY), ring(1.1, 10, 6.0, TX, TY)], ["wood"], "wood", "wood")
    for (zf, rf) in ((2.6, 3.2), (4.8, 2.6)):
        rings(g, [ring(rf, 12, zf - 0.25, TX, TY), ring(rf, 12, zf, TX, TY)], ["wood"], "wood", "wood")
        pts_ = [(TX + (rf - 0.1) * math.cos(2 * math.pi * k / 12), TY + (rf - 0.1) * math.sin(2 * math.pi * k / 12)) for k in range(13)]
        rail(g, pts_, zf, 0.6, "verm", 1.6, 0.07)
    blob(g, TX, TY, 7.4, 3.6, 3.4, 1.9, nu=10, nv=6, cell="foliage", seed=3, amp=0.2)  # 葉の屋根
    L.col.cyl(TX, TY, 6.4, 2.35, 2.6)
    L.col.cyl(TX, TY, 5.2, 4.55, 4.8)
    for k, (a0, cell) in enumerate(((0.0, "red_plain"), (2.1, "ochre_plain"), (4.2, "teal_plain"))):
        zf = 4.8 if k == 0 else 2.6
        pts_ = []
        for i in range(13):
            t = i / 12
            a_ = a0 + t * (2.4 if k == 0 else 0.0)
            r_ = 3.0 + (3.5 if k else 1.5) * t
            pts_.append((TX + r_ * math.cos(a_), TY + r_ * math.sin(a_), zf - (zf - 0.35) * t))
        sweep(h, pts_, 0.38, cell, n=7)
    # 姉妹都市の庭（小さな石の庭とあずまや）・木
    box(g, 6.0, 12.0, -20.0, -14.0, 0.0, 0.25, "gravel")
    for (x, y, r_) in ((7.5, -18, 0.6), (10.2, -15.5, 0.8), (9.0, -19.0, 0.4)):
        blob(g, x, y, 0.25, r_, r_ * 0.8, r_ * 0.6, nu=7, nv=4, cell="rock", seed=x, zmin=0.2)
    for (x, y) in ((16.5, -19.5), (21.5, -19.5), (16.5, -14.5), (21.5, -14.5)):
        post(g, x, y, 0.0, 2.2, 0.12, "wood")
    curved_roof(g, 15.6, 22.4, -20.4, -13.6, 2.2, 1.3, cell="kawara", end_cell="wood", over=0.1)
    roof_cols(L, 16.5, 21.5, -19.5, -14.5, 2.2, 1.3, over=0.9)
    for i, (x, y) in enumerate(((-28, -23), (-28, -6), (-28, 22), (-14, 23), (-4, 22), (27, 23), (28, 2), (28, -10), (28, -23), (4, -23), (-6, -6), (4, 4), (26, -15))):
        tree(g, x, y, 0.06, 3.8, 1.6, seed=i, kind="broadlow", cell="foliage" if i % 2 else "forest")
    return L


def prism_(m, pts, z0, z1, side, top):
    """上から見た多角形（左まわり）を z0〜z1 にのばした閉じた形（上と下は、まん中からの扇）"""
    m.new_shell()
    n = len(pts)
    cx = sum(p[0] for p in pts) / n
    cy = sum(p[1] for p in pts) / n
    for i in range(n):
        j = (i + 1) % n
        m.poly([(pts[i][0], pts[i][1], z0), (pts[j][0], pts[j][1], z0), (pts[j][0], pts[j][1], z1), (pts[i][0], pts[i][1], z1)], side, QUAD)
        m.poly([(cx, cy, z1), (pts[i][0], pts[i][1], z1), (pts[j][0], pts[j][1], z1)], top)
        m.poly([(cx, cy, z0), (pts[j][0], pts[j][1], z0), (pts[i][0], pts[i][1], z0)], side)


def grow(pts, d):
    cx = sum(p[0] for p in pts) / len(pts)
    cy = sum(p[1] for p in pts) / len(pts)
    out = []
    for x, y in pts:
        L_ = math.hypot(x - cx, y - cy)
        out.append((x + (x - cx) / L_ * d, y + (y - cy) / L_ * d))
    return out


# =====================================================================================================
# 9. みなと100年公園（lm_minato100）
# 公開の数: 博多港の香椎パークポートの緑地 約 12 ha。となりはコンテナの港（大きなクレーンが見える）。
# 形は自分で決めた: 芝生の丘・海ぞいの散歩道と手すり・木の板のテラス・港がわのコンテナのクレーン 2 台とコンテナの山（色の帯・字なし）。
# クレーンは実物の高さ 約 70 m → 1/13 で 19 studs（そのまま）。
# =====================================================================================================
def build_minato100():
    L = Land("minato100", "みなと100年公園", (-32, 32, -20, 20))
    g, h = L.m("dazaifu"), L.m("hakata")
    slab_ground(g, -32, 6, -20, 12, "grass")
    slab(h, -32, 32, 12, 20, -0.1, 0.1, "paving", step=4.0)  # 海ぞいの散歩道（おく = 海）
    slab(h, 6, 32, -20, 12, -0.1, 0.08, "paving", step=4.0)  # 港の床
    rail(h, [(-32, 19.7), (32, 19.7)], 0.1, 0.8, "steel", 2.0, 0.07)
    # 芝生の丘（坂の板 6 枚）と、てっぺんの木
    hill(L, g, -14.0, -2.0, 10.0, 2.5, 2.6, dirs=12, rings=4, topfn=lambda x, y, z: "grass", noise=0.08)
    tree(g, -14.0, -2.0, 2.5, 4.4, 2.2, seed=1, kind="broad")
    # 木の板のテラス（海を向く）
    box(g, -26.0, -18.0, 13.0, 18.0, 0.0, 0.3, "wood")
    for x in (-25.0, -21.0):
        box(g, x, x + 3.0, 14.5, 15.0, 0.3, 0.7, "wood")  # ベンチ
    # コンテナのクレーン 2 台（4 本の足・上の横の腕が海へ出る）
    for cx in (14.0, 25.0):
        for (dx, dy) in ((-2.6, 6.0), (2.6, 6.0), (-2.6, 12.0), (2.6, 12.0)):
            post(h, cx + dx, dy, 0.0, 12.0, 0.3, "red_plain", n=4)
        for dy in (6.0, 12.0):
            box(h, cx - 2.9, cx + 2.9, dy - 0.3, dy + 0.3, 11.4, 12.2, "red_plain")
        box(h, cx - 0.6, cx + 0.6, -2.0, 30.0, 14.4, 15.4, "white")  # 腕（海へ出る）
        for dy in (6.0, 12.0):
            for dx in (-0.5, 0.5):
                post(h, cx + dx, dy, 12.2, 14.4, 0.18, "white")
        bar3(h, (cx, 9.0, 15.4), (cx, 9.0, 19.0), 0.3, "white")  # 上の柱とつり線
        bar3(h, (cx, 9.0, 19.0), (cx, 26.0, 15.4), 0.1, "steel")
        bar3(h, (cx, 9.0, 19.0), (cx, -1.5, 15.4), 0.1, "steel")
        box(h, cx - 1.2, cx + 1.2, 8.0, 10.0, 12.6, 14.4, "white")  # 運転室
        L.col.box(cx - 0.6, cx + 0.6, -2.0, 30.0, 14.4, 15.4)
    # コンテナの山（色ちがいの箱。字なし）
    cols = ("red_plain", "teal_plain", "ochre_plain", "purple_plain", "white", "teal_plain", "red_plain")
    # 3 列。列ごとに同じ段の数（1・2・3 段 = 階段のように登れる）。列の中の 4 つの箱はすき間なくならべ、当たりは列ごとに 1 つの箱
    k = 0
    for col in range(3):
        n_ = col + 1
        x0 = 8.0 + col * 7.5
        for row in range(4):
            y0 = -18.0 + row * 2.2
            for lev in range(n_):
                box(h, x0, x0 + 6.0, y0, y0 + 2.2, lev * 0.7, lev * 0.7 + 0.7 - (0.0 if lev == n_ - 1 else 0.04), cols[k % len(cols)])
                k += 1
        L.col.box(x0, x0 + 6.0, -18.0, -18.0 + 3 * 2.2 + 2.2, 0.0, n_ * 0.7)
        L.ground.append(({len(L.col.s) - 1}, None, (x0 + 0.2, x0 + 5.8, -17.9, -18.0 + 3 * 2.2 + 2.1)))
    for i, (x, y) in enumerate(((-30, -18), (-22, -18), (-8, -18), (2, -18), (-30, -6), (-30, 8), (-4, 8), (2, 2), (-6, -10))):
        tree(g, x, y, 0.06, 3.6, 1.5, seed=i, kind="broad" if i % 2 else "pine")
    return L


# =====================================================================================================
# 10. 香椎宮（lm_kashiigu）
# 公開の特ちょう: 楼門・中門・拝殿、本殿は 1801 年に建てなおされた「香椎造」（ほかにない形）。本殿の前に 1800 年をこえるといわれる綾杉、
# 約 1 km の楠の並木の勅使道。香椎造は「入母屋の大屋根の両がわに、ひくい切妻の屋根が前とうしろにつく」形として作った（字・紋なし）。
# =====================================================================================================
def build_kashiigu():
    L = Land("kashiigu", "香椎宮", (-20, 20, -25, 25))
    m = L.m("dazaifu")
    slab_ground(m, -20, 20, -25, 25, "gravel")
    # 楼門（入口）
    gate2(m, 0.0, -18.0, 6.0, 3.2, 2.8, 5.0, 1.8, wall="white", col="verm")
    L.col.box(-3.0, 3.0, -19.6, -16.4, 0.0, 5.0)
    L.col.ramp((0.0, -20.4, 5.0), (0.0, -18.0, 6.6), 7.6, 0.6)
    L.col.ramp((0.0, -15.6, 5.0), (0.0, -18.0, 6.6), 7.6, 0.6)
    # まわりの白いかべ（瓦の屋根）
    for (x0, x1, y0, y1) in ((-19.0, -3.6, -18.2, -17.8), (3.6, 19.0, -18.2, -17.8), (-19.0, -18.6, -17.8, 23.0), (18.6, 19.0, -17.8, 23.0), (-18.6, 18.6, 22.6, 23.0)):
        box(m, x0, x1, y0, y1, 0.0, 1.4, "white")
        box(m, x0 - 0.2, x1 + 0.2, y0 - 0.2, y1 + 0.2, 1.4, 1.6, "kawara")
    # 中門と、左右の回廊
    hall(m, -2.4, 2.4, -6.5, -4.5, 2.6, 1.2, wall="white", base_h=0.4, ridge_at=0.5, over_eave=0.7, posts=3)
    for (x0, x1) in ((-12.0, -2.6), (2.6, 12.0)):
        box(m, x0, x1, -6.1, -4.9, 0.0, 2.0, "renji", top="kawara")
        curved_roof(m, x0, x1, -6.6, -4.4, 2.0, 0.6, cell="kawara", end_cell="white", over=0.0)
    L.col.box(-12.0, 12.0, -6.5, -4.5, 0.0, 2.4)
    # 拝殿
    hall(m, -4.5, 4.5, -1.0, 4.5, 2.8, 2.0, wall="renji", base_h=0.6)
    L.col.box(-4.5, 4.5, -1.0, 4.5, 0.0, 2.8)
    roof_cols(L, -4.5, 4.5, -1.0, 4.5, 2.8, 2.0)
    # 本殿（香椎造: 入母屋の大屋根＋左右のひくい切妻の屋根が前とうしろに）
    BX0, BX1, BY0, BY1, BH = -4.0, 4.0, 8.5, 16.5, 3.4
    box(m, BX0 - 2.6, BX1 + 2.6, BY0 - 0.6, BY1 + 0.6, 0.0, 1.0, "stone")
    box(m, BX0 - 2.3, BX1 + 2.3, BY0 - 0.3, BY1 + 0.3, 1.0, 1.15, "wood")
    rail(m, [(BX0 - 2.2, BY0 - 0.2), (BX1 + 2.2, BY0 - 0.2)], 1.15, 0.45, "verm", 1.0, 0.07)
    box(m, BX0, BX1, BY0, BY1, 1.15, BH, "honden", top="wood")
    for x in (BX0, -1.3, 1.3, BX1):
        post(m, x, BY0, 1.15, BH, 0.16, "verm", n=6)
    yr = hall_roof_irimoya(m, BX0 - 1.0, BX1 + 1.0, BY0 - 1.0, BY1 + 1.0, BH, 2.6)
    for (x0, x1) in ((BX0 - 2.3, BX0), (BX1, BX1 + 2.3)):  # 左右の脇の建物と、その前とうしろの切妻の屋根
        box(m, x0, x1, BY0 + 0.4, BY1 - 0.4, 1.15, BH - 0.8, "honden", top="wood")
        for (y0, y1) in ((BY0 - 0.3, (BY0 + BY1) / 2), ((BY0 + BY1) / 2, BY1 + 0.3)):
            gable(m, x0 - 0.3, x1 + 0.3, y0, y1, BH - 0.8, 0.6, ridge_x=False, roof="hiwada", gable_cell="white")
    # 当たり: 脇までの箱（脇の屋根の軒の高さ）＋大屋根の坂の板 2 枚（大屋根の下のかべは、箱と板のすき間 0.8 なので人は入れない）
    L.col.box(BX0 - 2.3, BX1 + 2.3, BY0, BY1, 0.0, BH - 0.8)
    roof_cols(L, BX0, BX1, BY0, BY1, BH, 2.6, over=1.0)
    box(m, -1.0, 1.0, 4.5, 8.5, 0.0, 2.4, "white", top="kawara")  # 拝殿と本殿をつなぐ廊下
    # 綾杉（本殿の前のご神木・石のかこい）
    AX, AY = -9.0, 5.0
    for (p, q) in (((AX - 1.4, AY - 1.4), (AX + 1.4, AY - 1.4)), ((AX + 1.4, AY - 1.4), (AX + 1.4, AY + 1.4)), ((AX + 1.4, AY + 1.4), (AX - 1.4, AY + 1.4)), ((AX - 1.4, AY + 1.4), (AX - 1.4, AY - 1.4))):
        bar(m, (p[0], p[1], 0.0), (q[0], q[1], 0.0), 0.25, 0.45, "stone")
    tree(m, AX, AY, 0.0, 11.0, 1.7, seed=2, kind="sugi")
    rope(m, AX - 0.6, AX + 0.6, AY - 0.5, 1.8, 1.8, 0.15, 0.14, cell="gold", n=4)
    # 楠（勅使道のはじまり・楼門の前）と、境内のすぎ
    for (x, y, sd) in ((-6.5, -22.5, 1), (6.5, -22.5, 2), (-13.0, -22.0, 3), (13.0, -22.0, 4)):
        tree(m, x, y, 0.06, 5.2, 2.4, seed=sd, kind="broad")
    for (x, y, hh, sd) in ((14.0, 4.0, 8.0, 5), (-14.5, 15.0, 8.4, 6), (14.5, 18.0, 7.8, 7), (-14.0, -10.0, 7.2, 8)):
        tree(m, x, y, 0.06, hh, 1.3, seed=sd, kind="sugi")
    return L


def hall_roof_irimoya(m, x0, x1, y0, y1, z0, h):
    """入母屋ふうの大屋根: 反りのある切妻の屋根の妻を内へ入れ、下に小さな寄棟のふち（腰）をつける"""
    yr = curved_roof(m, x0 + 0.9, x1 - 0.9, y0, y1, z0 + 0.35, h - 0.35, cell="hiwada", end_cell="white", sori=0.5, over=0.2)
    m.new_shell()
    box(m, x0, x1, y0, y1, z0, z0 + 0.35, "hiwada")
    box(m, x0 + 0.4, x1 - 0.4, (y0 + y1) / 2 - 0.15, (y0 + y1) / 2 + 0.15, z0 + h - 0.05, z0 + h + 0.25, "kawara")
    return yr


# =====================================================================================================
# 11. 名島城あと（lm_najima）
# 公開の特ちょう: 多々良川の河口の海につき出た丘の上の城あと（1588 年ころ小早川隆景が築いた・石垣が少し残る）。
# 丘のふもとには、神功皇后の船の帆柱が石になったと伝わる「檣石（ほばしらいし）」（木の化石）がある。
# 形: 丘（坂の板 6 枚）・てっぺんの石垣の名残と石碑（字なし）・松・ふもとの横たわる 3 本の石の柱・小さな社と鳥居。
# =====================================================================================================
def build_najima():
    L = Land("najima", "名島城あと", (-20, 20, -17, 17))
    g = L.m("dazaifu")
    H = 4.4
    hill(L, g, 0.0, 3.0, 14.0, 5.0, H, dirs=14, rings=4,
         topfn=lambda x, y, z: "gravel" if z > H - 0.2 else ("rock" if z < 0.6 else "grass"), noise=0.12)
    # 石垣の名残（てっぺんのふちに、ところどころ残る低い石の壁）
    for k in range(6):
        a0 = math.pi / 6 + k * math.pi / 3
        if k in (1, 4):
            continue
        p = (4.2 * math.cos(a0 - 0.35), 3.0 + 4.2 * math.sin(a0 - 0.35))
        q = (4.2 * math.cos(a0 + 0.35), 3.0 + 4.2 * math.sin(a0 + 0.35))
        bar(g, (p[0], p[1], H - 0.2), (q[0], q[1], H - 0.2), 0.6, 0.9 + 0.3 * (k % 2), "rock")
    box(g, -0.6, 0.6, 5.0, 5.5, H, H + 1.8, "stone")  # 石碑（字なし）
    box(g, -0.9, 0.9, 4.8, 5.7, H - 0.05, H + 0.25, "stone")
    L.col.box(-0.6, 0.6, 5.0, 5.5, H, H + 1.8)
    for (x, y, sd) in ((-2.5, 1.5, 1), (2.8, 2.0, 2), (-1.0, 6.2, 3), (6.5, 6.5, 4), (-7.0, 7.5, 5), (-8.5, -1.0, 6), (8.0, -2.0, 7), (2.0, 11.0, 8)):
        z0 = L.col.top(x, y) or 0.0
        tree(g, x, y, z0 - 0.05, 3.6, 1.4, seed=sd, kind="pine")
    # 檣石（ふもと・前の浜に横たわる 3 本の石の柱。木の年輪のような切り口）
    for (x0, y0, x1, y1, r_) in ((-14.0, -12.5, -8.0, -13.5, 0.5), (-13.5, -11.0, -9.0, -10.4, 0.42), (-7.0, -12.0, -3.5, -13.0, 0.38)):
        sweep(g, [(x0, y0, r_ * 0.8), (x1, y1, r_ * 0.8)], r_, "rock", n=9)
    box(g, -15.5, -2.0, -15.5, -9.0, -0.1, 0.08, "gravel")
    # ふもとの小さな社と鳥居
    torii(g, 11.0, -12.5, 0.0, 2.4, 2.0, "verm", kasagi_cell="kawara", r=0.14)
    box(g, 9.5, 12.5, -9.6, -7.4, 0.0, 0.35, "stone")
    box(g, 9.8, 12.2, -9.3, -7.7, 0.35, 1.6, "wood")
    curved_roof(g, 9.3, 12.7, -9.9, -7.1, 1.6, 0.9, cell="hiwada", end_cell="wood", over=0.1)
    L.col.box(9.5, 12.5, -9.6, -7.4, 0.0, 1.6)
    return L


# =====================================================================================================
# 12. 名島橋（lm_najimabashi）
# 公開の特ちょう: 多々良川にかかる 1933 年の鉄筋コンクリートのアーチ橋（7 つのアーチ・石をはった見た目）。長さ約 204 m → 1/13 で 56 studs。
# 形: 7 つの半円に近いアーチ・はしらの水切り・らんかん・はしらの上の照明・川の水の面。歩く床は当たりの箱の上と同じ高さ。
# =====================================================================================================
def build_najimabashi():
    L = Land("najimabashi", "名島橋", (-31, 31, -8, 8))
    m, h = L.m("dazaifu"), L.m("hakata")
    X0, X1, W, DZ = -28.0, 28.0, 5.4, 2.8  # 橋の長さ・はば・床の高さ
    n = 7
    span = (X1 - X0) / n
    pier = 0.9
    # 川の水と岸
    slab(h, X0 + 1.0, X1 - 1.0, -8.0, 8.0, -0.2, 0.05, "water", step=4.0)
    for sx in (-1, 1):
        box(m, (X0 - 3.0) if sx < 0 else (X1 - 1.0), (X0 + 1.0) if sx < 0 else (X1 + 3.0), -8.0, 8.0, 0.0, 0.3, "rock", top="grass")
    # アーチのかべ（両がわの面と、アーチの下の面）
    def arch_bottom(x):
        k = min(int((x - X0) / span), n - 1)
        a0 = X0 + k * span + pier / 2
        a1 = X0 + (k + 1) * span - pier / 2
        if x <= a0 or x >= a1:
            return 0.1
        t = (x - a0) / (a1 - a0)
        return 0.6 + 1.6 * math.sin(math.pi * t) ** 0.8
    xs = []
    for k in range(n):
        a0 = X0 + k * span
        for i in range(12):
            xs.append(a0 + span * i / 12)
    xs.append(X1)
    xs2 = sorted(set([round(x, 4) for x in xs] + [round(X0 + k * span + pier / 2, 4) for k in range(n)] + [round(X0 + (k + 1) * span - pier / 2, 4) for k in range(n)]))
    strip_solid(m, xs2, arch_bottom, lambda x: DZ - 0.3, -W / 2 + 0.2, W / 2 - 0.2, "stone", top="stone", bottom="stone")
    # はしらの水切り（上流がわの三角）と、はしらのふち
    for k in range(1, n):
        x = X0 + k * span
        for sy in (-1, 1):
            m.new_shell()
            yb = sy * (W / 2 - 0.2)
            tip = sy * (W / 2 + 0.9)
            pts = [(x - pier / 2, yb), (x + pier / 2, yb), (x, tip)]
            if sy > 0:
                pts = list(reversed(pts))
            prism_(m, pts, 0.0, 1.0, "stone", "stone")
    # 床（車道の石・歩道のふち）とらんかん
    box(m, X0 - 0.5, X1 + 0.5, -W / 2, W / 2, DZ - 0.3, DZ, "gravel", top="stone")
    box(h, X0 - 0.5, X1 + 0.5, -W / 2 + 0.9, W / 2 - 0.9, DZ, DZ + 0.03, "steel")  # 車道
    for sy in (-1, 1):
        y0, y1 = (sy * (W / 2 - 0.3), sy * W / 2)
        box(m, X0 - 0.5, X1 + 0.5, min(y0, y1), max(y0, y1), DZ, DZ + 0.55, "stone")
        for k in range(n + 1):  # らんかんの親柱と、はしらの上の照明
            x = X0 + k * span
            box(m, x - 0.3, x + 0.3, min(y0, y1) - 0.05, max(y0, y1) + 0.05, DZ, DZ + 0.9, "stone")
            if 0 < k < n and k % 2 == 1:
                post(h, x, sy * (W / 2 - 0.15), DZ + 0.9, DZ + 2.9, 0.07, "steel", n=6)
                blob(h, x, sy * (W / 2 - 0.15), DZ + 3.05, 0.22, 0.22, 0.26, nu=6, nv=4, cell="white", seed=k)
    L.col.box(X0 - 0.5, X1 + 0.5, -W / 2, W / 2, DZ - 0.6, DZ)
    for sy in (-1, 1):
        L.col.box(X0 - 0.5, X1 + 0.5, min(sy * (W / 2 - 0.3), sy * W / 2), max(sy * (W / 2 - 0.3), sy * W / 2), DZ, DZ + 0.55)
    # 両はしの坂（岸から床へ）
    for sx in (-1, 1):
        xa = X0 - 0.5 if sx < 0 else X1 + 0.5
        xb = xa + sx * 2.5
        m.new_shell()
        wedge_x(m, xb, xa, -W / 2, W / 2, 0.3, DZ, base=0.0, side="stone", top="gravel")
        L.col.ramp((xb, 0.0, 0.3), (xa, 0.0, DZ), W, 0.6)
    return L


def wedge_x(m, xa, xb, y0, y1, za, zb, base=0.0, side="stone", top="gravel"):
    """X の向きにのぼる坂（xa で高さ za・xb で zb）"""
    m.new_shell()
    p = [(xa, y0, base), (xb, y0, base), (xb, y1, base), (xa, y1, base)]
    q = [(xa, y0, za), (xb, y0, zb), (xb, y1, zb), (xa, y1, za)]
    m.poly([p[3], p[2], p[1], p[0]], side)
    m.poly([q[0], q[1], q[2], q[3]], top)
    for i in range(4):
        j = (i + 1) % 4
        m.poly([p[i], p[j], q[j], q[i]], side)


# =====================================================================================================
# 13. 蒸気機関車の公園（lm_kaizuka）
# 公開の特ちょう: 東区の公園に、9600 形の蒸気機関車（49627）と、20 系の寝台客車（ナハネフ22 の 1007）がつながってかざられている。
# 形は 9600 形・20 系の「よくある形」から自分で決めた（番号・字・マークなし）。1/13 では小さすぎるので 1.5 倍（SOURCES に表）。
# =====================================================================================================
def build_kaizuka():
    L = Land("kaizuka", "蒸気機関車の公園", (-20, 20, -9, 9))
    g, h = L.m("dazaifu"), L.m("hakata")
    slab_ground(g, -20, 20, -9, 9, "grass")
    S = K * 1.5  # m → studs（1.5 倍）
    # 線路と砂利の台
    box(g, -18.0, 18.0, -1.2, 1.2, 0.0, 0.25, "gravel")
    for y in (-0.55, 0.55):
        box(h, -18.0, 18.0, y - 0.05, y + 0.05, 0.25, 0.37, "steel")
    for i in range(37):
        x = -18.0 + i
        box(g, x - 0.12, x + 0.12, -0.9, 0.9, 0.2, 0.3, "wood")
    RZ = 0.37
    # ---- 9600 形の機関車（前 = −X）: 動輪 4 つ・ボイラー・煙突・ドーム・運転室・炭水車 ----
    lx0 = -16.0
    loco_len = 11.3 * S
    bz = RZ + 2.6 * S  # ボイラーの中心の高さ
    br = 0.8 * S
    sweep(h, [(lx0 + 0.6 * S, 0, bz), (lx0 + 8.0 * S, 0, bz)], br, "steel", n=12)  # ボイラー
    sweep(h, [(lx0 + 0.3 * S, 0, bz), (lx0 + 0.65 * S, 0, bz)], br * 1.03, "steel", n=12)  # 煙室の前
    rings(h, [ring(0.28 * S, 8, bz + br * 0.9, lx0 + 1.4 * S, 0), ring(0.33 * S, 8, bz + br + 0.55 * S, lx0 + 1.4 * S, 0)], ["steel"], "steel", "steel")  # 煙突
    blob(h, lx0 + 4.6 * S, 0, bz + br * 0.95, 0.4 * S, 0.38 * S, 0.35 * S, nu=8, nv=4, cell="steel", seed=1, zmin=bz + br * 0.7)  # 蒸気だめ
    blob(h, lx0 + 6.2 * S, 0, bz + br * 0.95, 0.32 * S, 0.3 * S, 0.28 * S, nu=8, nv=4, cell="steel", seed=2, zmin=bz + br * 0.7)  # 砂まき
    box(h, lx0 + 0.1 * S, lx0 + 0.3 * S, -1.3 * S, 1.3 * S, RZ + 0.9 * S, RZ + 1.4 * S, "red_plain")  # 前の赤い梁
    box(h, lx0 + 0.3 * S, lx0 + loco_len - 0.4 * S, -1.25 * S, 1.25 * S, RZ + 1.2 * S, RZ + 1.45 * S, "steel")  # 台わく
    for i in range(4):  # 動輪（赤いふち・黒）
        x = lx0 + (2.4 + 1.3 * i) * S
        for sy in (-1, 1):
            ycyl(h, x, sy * 0.85 * S, sy * 1.05 * S, RZ + 0.62 * S, 0.62 * S, "steel", n=12)
    for sy in (-1, 1):
        bar(h, (lx0 + 2.4 * S, sy * 1.1 * S, RZ + 0.55 * S), (lx0 + 6.3 * S, sy * 1.1 * S, RZ + 0.55 * S), 0.08, 0.12, "red_plain")  # 連結棒
        ycyl(h, lx0 + 1.1 * S, sy * 0.8 * S, sy * 1.0 * S, RZ + 0.42 * S, 0.42 * S, "steel", n=10)  # 先の小さな車輪
    cx0, cx1 = lx0 + 8.0 * S, lx0 + loco_len
    box(h, cx0, cx1, -1.4 * S, 1.4 * S, RZ + 1.4 * S, RZ + 3.9 * S, "steel")  # 運転室
    box(h, cx0 + 0.2 * S, cx1 - 0.4 * S, -1.45 * S, 1.45 * S, RZ + 2.6 * S, RZ + 3.4 * S, "white")  # 窓のあたり（明るい）
    box(h, cx0 - 0.15 * S, cx1 + 0.15 * S, -1.55 * S, 1.55 * S, RZ + 3.9 * S, RZ + 4.1 * S, "steel")  # 運転室の屋根
    tx0 = cx1 + 0.3 * S
    tx1 = tx0 + 7.3 * S
    box(h, tx0, tx1, -1.35 * S, 1.35 * S, RZ + 1.0 * S, RZ + 3.2 * S, "steel")  # 炭水車
    blob(h, (tx0 + tx1) / 2 - 0.8 * S, 0, RZ + 3.2 * S, 1.6 * S, 1.0 * S, 0.45 * S, nu=8, nv=3, cell="tile", seed=3, zmin=RZ + 3.15 * S)  # 石炭
    for x in (tx0 + 1.2 * S, tx0 + 2.6 * S, tx1 - 2.6 * S, tx1 - 1.2 * S):
        for sy in (-1, 1):
            ycyl(h, x, sy * 0.8 * S, sy * 0.98 * S, RZ + 0.45 * S, 0.45 * S, "steel", n=10)
    L.col.box(lx0, tx1, -1.6 * S, 1.6 * S, 0.0, RZ + 4.1 * S)
    # ---- 20 系の寝台客車（青い車体・クリーム色の 3 本の線・丸い屋根） ----
    kx0 = tx1 + 0.5 * S
    kx1 = kx0 + 20.0 * S
    hw, roof0, roof1 = 1.45 * S, RZ + 3.2 * S, RZ + 4.0 * S
    prof = [(-hw, RZ + 1.0 * S), (hw, RZ + 1.0 * S), (hw, roof0)] + [(hw * math.cos(t), roof0 + (roof1 - roof0) * math.sin(t)) for t in [math.pi * k / 8 for k in range(1, 8)]] + [(-hw, roof0)]
    extrude_x_prof(g, prof, kx0, kx1, "metal", "metal")
    for z in (RZ + 1.25 * S, RZ + 1.45 * S, RZ + 3.05 * S):  # クリーム色の線
        box(g, kx0 + 0.05, kx1 - 0.05, -hw - 0.02, hw + 0.02, z, z + 0.06, "white")
    for i in range(10):  # 窓（こい色の四角）
        x = kx0 + 1.6 * S + i * 1.8 * S
        box(h, x, x + 1.1 * S, -hw - 0.03, hw + 0.03, RZ + 2.1 * S, RZ + 2.8 * S, "steel")
    for x in (kx0 + 2.6 * S, kx1 - 2.6 * S):
        for dx in (-0.7 * S, 0.7 * S):
            for sy in (-1, 1):
                ycyl(h, x + dx, sy * 0.75 * S, sy * 0.9 * S, RZ + 0.42 * S, 0.42 * S, "steel", n=8)
    L.col.box(kx0, kx1, -hw, hw, 0.0, roof1)
    # 屋根（雨よけ）の柱と屋根、まわりのさく
    RZ2 = 4.2
    for x in range(-16, 19, 4):
        for sy in (-1, 1):
            post(h, x, sy * 2.6, 0.0, RZ2, 0.12, "steel")
    box(h, -17.0, 19.0, -3.0, 3.0, RZ2, RZ2 + 0.25, "white")
    L.col.box(-17.0, 19.0, -3.0, 3.0, RZ2, RZ2 + 0.25)
    for sy in (-1, 1):
        rail(g, [(-18.0, sy * 3.6), (18.5, sy * 3.6)], 0.0, 0.6, "white", 2.0, 0.06)
    for i, (x, y) in enumerate(((-19, -7), (-12, -7.5), (-4, -7), (4, -7.5), (12, -7), (19, -7.5), (-18, 7), (-8, 7.5), (2, 7), (12, 7.5), (19, 7))):
        tree(g, x, y, 0.06, 3.8, 1.5, seed=i, kind="broad")
    return L


def extrude_x_prof(m, prof, x0, x1, side, cap):
    """y-z のふくらんだ断面（左まわり）を x0〜x1 にのばした閉じた形（客車の車体）"""
    m.new_shell()
    n = len(prof)
    a = [(x0, y, z) for y, z in prof]
    b = [(x1, y, z) for y, z in prof]
    m.smooth = True
    for i in range(n):
        j = (i + 1) % n
        m.poly([a[j], a[i], b[i], b[j]], side, QUAD)
    m.smooth = False
    m.poly(list(reversed(a)), cap)
    m.poly(b, cap)


# =====================================================================================================
# 14. 立花山（lm_tachibana）
# 公開の特ちょう: 東区と新宮町・久山町のさかいの山（標高 367 m）。山頂に立花城あと、ふもとから中腹に国の特別天然記念物のクスノキの原生林。
# 1/13 では高さ 100 studs・すそが数百 studs になるので、高さ 16 studs の山に縮めた（坂の板 8 枚）。山はだはクスの森、ジグザグの登山道、
# 山頂に石垣の名残と見晴らしの広場。
# =====================================================================================================
def build_tachibana():
    L = Land("tachibana", "立花山", (-35, 35, -32, 32))
    g = L.m("dazaifu")
    H = 16.0

    def ground(x, y, z):
        if z > H - 0.2:
            return "gravel"
        if z < 0.3:
            return "grass"
        # ジグザグの登山道（正面 −Y から）
        if y < 0:
            zz = z / H
            xp = 6.0 * math.sin(zz * math.pi * 3.0)
            if abs(x - xp) < 1.1:
                return "soil"
        return "forest"  # 山はだは森の色 1 つ（四角の色ちがいは市松もように見えるため）。木のかたまりで変化をつける
    hill(L, g, 0.0, 0.0, 30.0, 5.5, H, dirs=18, rings=7, topfn=ground, noise=0.3)
    ids = set(range(len(L.col.s)))
    # 山頂: 石垣の名残（ふちの低い石の壁）と、見晴らしの手すり・小さな石の目じるし
    for k in range(8):
        if k in (2, 6):
            continue
        a0 = math.pi / 8 + k * math.pi / 4
        p = (4.6 * math.cos(a0 - 0.3), 4.6 * math.sin(a0 - 0.3))
        q = (4.6 * math.cos(a0 + 0.3), 4.6 * math.sin(a0 + 0.3))
        bar(g, (p[0], p[1], H - 0.25), (q[0], q[1], H - 0.25), 0.7, 0.85, "rock")
    box(g, -0.4, 0.4, -0.4, 0.4, H, H + 1.2, "stone")
    rail(g, [(-3.0, -3.6), (3.0, -3.6)], H, 0.7, "wood", 1.5, 0.07)
    # クスの原生林（山はだ）
    for i in range(52):
        a_ = i * 2.399
        r_ = 6.5 + 24.0 * math.sqrt((i * 0.618) % 1.0)
        x, y = r_ * math.cos(a_), r_ * math.sin(a_)
        if y < 0 and abs(x - 6.0 * math.sin(((L.col.top(x, y, ids) or 0.0) / H) * math.pi * 3.0)) < 2.4:
            continue  # 登山道の上には木を置かない
        z0 = L.col.top(x, y, ids) or 0.0
        tree(g, x, y, z0 - 0.2, 3.6 + 1.6 * ((i * 0.41) % 1.0), 2.0 + 0.6 * ((i * 0.29) % 1.0), seed=i, kind="broadlow", cell="foliage" if i % 3 else "forest")
    return L


BUILDERS = [build_marineworld, build_uminakapark, build_kinin, build_shikaumi, build_shiomi, build_ganosu, build_wajiro,
            build_islandpark, build_minato100, build_kashiigu, build_najima, build_najimabashi, build_kaizuka, build_tachibana]


# =====================================================================================================
# 書き出しと検査
# =====================================================================================================
def ground_gap(L, objs):
    """見た目と当たりのずれ: 「歩く面」（丘・波の屋根）の当たりの上の面と、**書き出したメッシュの面**の差。
    0.37 studs ごとの点で、上から下へ光線を当て、当たりの上の面にいちばん近い面との高さの差をとる（木などが上にあっても、下の地面まで数える）"""
    from mathutils.bvhtree import BVHTree
    verts, polys = [], []
    for ob in objs:
        off = len(verts)
        verts += [v.co.copy() for v in ob.data.vertices]
        polys += [[off + i for i in p.vertices] for p in ob.data.polygons]
    bvh = BVHTree.FromPolygons(verts, polys)
    worst = 0.0
    down = Vector((0, 0, -1))
    for ids, h, (x0, x1, y0, y1) in L.ground:
        for x in grid(x0, x1, 0.37):
            for y in grid(y0, y1, 0.37):
                t = L.col.top(x, y, ids)
                if t is None or t < 0.3:
                    continue
                o = Vector((x, y, t + 1.0))
                best = 9.0
                for _ in range(12):
                    loc, nrm, idx, dist = bvh.ray_cast(o, down, 3.0)
                    if loc is None:
                        break
                    best = min(best, abs(loc.z - t))
                    o = loc + down * 1e-3
                worst = max(worst, best)
    return round(worst, 3)


def main():
    report = {
        "_comment": "TOWN-LM100 east 組（lm100_east_kit.py が書く）。1 つの FBX = 1 つのメッシュ。基準点 = Blender の原点 = 底のまん中・正面 −Y。"
                    "Blender の X = 右・Y = おく・Z = 高さ（studs）。colliders = Town13Colliders.json と同じ形（x = 横・y = 高さ・z = おく = Blender の Y）。"
                    "set = 上げてある画像の組（dazaifu・hakata・station）。ground_gap = 丘・屋根の見た目と当たりの上の面のずれ（studs）",
        "landmarks": {},
    }
    total = 0
    for fn in BUILDERS:
        L = fn()
        sets = list(L.meshes)
        multi = len(sets) > 1
        info = {"name": L.name, "site_studs": list(L.size), "meshes": {}, "colliders": L.col.out()}
        tris = 0
        made = []
        for i, sname in enumerate(sets):
            mesh = L.meshes[sname]
            mesh.name = ("lm_%s_%s" % (L.id, "abc"[i])) if multi else "lm_%s" % L.id
            ob = mesh.done(scene.collection)
            made.append(ob)
            solid = check_solid(ob)
            mat = bpy.data.materials.get("pbr_" + sname) or bpy.data.materials.new("pbr_" + sname)
            ob.data.materials.clear()
            ob.data.materials.append(mat)
            ob.data.calc_loop_triangles()
            nt = len(ob.data.loop_triangles)
            path = os.path.join(OUT, ob.name + ".fbx")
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
            uv_ok = all(0 <= q.uv[0] <= 1 and 0 <= q.uv[1] <= 1 for q in ob.data.uv_layers["UVMap"].data)
            info["meshes"][ob.name] = {"set": sname, "triangles": nt, "min_studs": lo, "max_studs": hi, "uv_in_0_1": uv_ok,
                                       "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest(), "solid": solid}
            tris += nt
            print(" ", ob.name, sname, nt, "tris", lo, hi)
        info["triangles"] = tris
        info["ground_gap"] = ground_gap(L, made) if L.ground else None
        report["landmarks"]["lm_" + L.id] = info
        total += tris
        print("lm_%s %s: %d tris, colliders %d + hill tri %d, gap %s" % (L.id, L.name, tris, sum(1 for c in info["colliders"] if c["k"] != "tri"),
                                                                     sum(1 for c in info["colliders"] if c["k"] == "tri"), info["ground_gap"]))
        n_main = sum(1 for c in info["colliders"] if c["k"] != "tri")
        info["colliders_main"] = n_main
        info["colliders_hill_tri"] = len(info["colliders"]) - n_main
        assert n_main <= 10, "当たり（丘の三角形をのぞく）が 10 個をこえた: %s %d" % (L.id, n_main)
        assert tris <= 4000, "1 か所の三角形の目安（大 4,000）をこえた: %s %d" % (L.id, tris)
        assert (info["ground_gap"] or 0.0) <= 0.35, "丘・屋根の見た目と当たりがずれる: %s %.3f" % (L.id, info["ground_gap"])
    report["triangles_total"] = total
    print("TOTAL", total)
    with open(os.path.join(OUT, "lm100_east_kit.json"), "w", encoding="utf-8", newline="\n") as fh:
        json.dump(report, fh, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
