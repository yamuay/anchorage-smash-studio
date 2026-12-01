"""TOWN-024: 1/13 の新しい街の電車 4 種類（JR ふう・大濠の線・大牟田線ふう・新幹線ふう）の見た目の部品を作る。
docs/proposals/TOWN_REPLACE_2026-12-01.md の 7 章「乗り物のメッシュの約束」。

使い方（街の .blend は使わない・保存しない・アップロードしない。アップロードと組みこみは TOWN-019 の PC のスレッド）:
    blender --background --factory-startup --python assets/blender/town13_train_kit.py -- <出力フォルダ> [preview]
    （クラウドでは pip の bpy でも同じ: python -c "import bpy, runpy, sys; sys.argv=['x','--','<出力フォルダ>']; runpy.run_path('assets/blender/town13_train_kit.py')"）
出力: veh_train_<種類>_<head|mid>.fbx と veh_train_<種類>_<head|mid>_Window.fbx（16 個）・town13_train_kit.json（三角形・大きさ・SHA-256）
      preview を付けると、作り直す前（今の箱）と後の絵 preview_*.png も作る（高架と駅は src/server/TownTraffic.luau の箱を同じ数字でならべた物）

約束（7 章）:
- 部品の名前は veh_<種類>_head（顔つき）と veh_<種類>_mid（中間）。種類 = jr・nishitetsu・omuta・shinkansen（コードの名前。見える字には使わない）
- 1 両 = 本体（veh_○○）と、夜に光る窓（veh_○○_Window・画像なし・外向きの開いた板・本体の面より 0.015 外）。電車に _Paint はない
- 正面は Blender の -Y（Roblox の +Z。クライアントが 180 度回す）。うしろの顔は、同じ _head をコードが反対に向ける。だから _head の +Y のはしは中間の車両とつながるほう
- 基準点 = 車体の長さと横はばのまん中で、レールの上の高さ（z = 0）。大きさは今の箱と同じ: 2.4 × 8.0（新幹線ふうは 2.4 × 10.0）、高さ 2.5。出っぱりは 0.1 まで
- 三角形の上限: 先頭 700・中間 400（本体と窓の合計）
- 画像は TOWN-025 の組 vehicle（assets/textures/town13/vehicle_*.png・PR #189）を使う。面ごとに色の役目（COLOR_CELL）から置き場所（CELLS）を決め、
  UV をその置き場所の中におさめる。色は今の箱の色（src/client/TownTraffic.luau の makeTrainCar）と同じ組み合わせ。
  頂点の色も同じ色で付けてある（画像なしで入れたときの予備。SurfaceAppearance を付けると、頂点の色は使われない）
- 形は、一般的な通勤電車と新幹線の特ちょう（ドア・窓・台車・屋根の機械・パンタグラフ・長い鼻）から自分で決めた。
  会社のロゴ・名前・路線名・会社ならではの塗り分けや、特ちょうのある顔の形は写さない。今ある色だけ使い、模様を本物に近づけない
- 写真・文字・外の素材なし。PC や人の名前・画像の場所は FBX に入れない（path_mode = STRIP・画像なし）
"""
import hashlib
import json
import math
import os
import sys

import bpy  # pip の bpy では、bmesh より先に読む
import bmesh  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(ARGS[0] if ARGS else "town13_train_out")
PREVIEW = "preview" in ARGS[1:]
# 絵で使う vehicle の画像の場所（tex=<フォルダ>。なければ assets/textures/town13）
TEX = next((a[4:] for a in ARGS[1:] if a.startswith("tex=")), os.path.join(os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else ".", "..", "textures", "town13"))
os.makedirs(OUT, exist_ok=True)


def rgb(r, g, b):
    return (r / 255, g / 255, b / 255, 1.0)


# ---- 色（今の箱と同じ数字） ----
SILVER = rgb(206, 210, 216)
GLASS = rgb(30, 34, 42)  # 運転席の窓・行き先の表示（字なし）
UNDER = rgb(54, 56, 60)  # 床下
BOGIE = rgb(40, 40, 44)
EQUIP = rgb(84, 88, 94)  # 床下の機械
GANGWAY = rgb(50, 50, 54)
PANTO = rgb(96, 100, 106)
SKIRT = rgb(110, 114, 120)
LIGHT = rgb(255, 244, 214)
SIGN = rgb(31, 33, 41)  # 前の行き先の表示（画像では、字のないオレンジの点）
ROOF_GEAR = rgb(200, 204, 208)  # 屋根の冷房

# ---- 画像の組 vehicle の置き場所（TOWN-025 の assets/blender/town13_vehicle_kit.py の CELLS と同じ。1024 の画素 (x, y, はば, 高さ)・左下が 0） ----
CELLS = {
    "silver": (16, 16, 240, 240), "bus_side": (288, 16, 448, 208), "roof": (768, 16, 240, 240), "plane_skin": (16, 288, 320, 160),
    "wing": (368, 288, 320, 160), "grille": (720, 288, 160, 80), "plate": (912, 288, 96, 48), "sign": (720, 400, 160, 48),
    "step": (912, 368, 96, 80), "white": (16, 480, 112, 112), "ivory": (160, 480, 112, 112), "green": (304, 480, 112, 112),
    "red": (448, 480, 112, 112), "navy": (592, 480, 112, 112), "blue": (736, 480, 112, 112), "black": (880, 480, 112, 112),
    "rubber": (16, 624, 112, 112), "wheel": (160, 624, 112, 112), "chrome": (304, 624, 112, 112), "under": (448, 624, 112, 112),
    "engine": (592, 624, 112, 112), "headlamp": (736, 624, 112, 112), "taillamp": (880, 624, 112, 112), "glass_dark": (16, 768, 112, 112),
    "metal": (160, 768, 112, 112), "yellow": (304, 768, 112, 112), "intake": (448, 768, 112, 112), "silver_paint": (592, 768, 112, 112),
}
TILED = {"silver", "roof", "plane_skin", "wing", "rubber", "under"}  # くり返しの絵（となりの面とつながる）
TILE = {"silver": 4.0, "roof": 3.0, "under": 2.0}  # 置き場所 1 つ分の studs（くり返しの絵の目の大きさ）
_cells_json = os.path.join(os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else ".", "..", "..", "docs", "proposals", "town13_vehicle", "vehicle_cells.json")
if os.path.exists(_cells_json):  # 025 の表とちがっていたら止める（置き場所が動いたら、ここも直して作り直す）
    _theirs = {k: tuple(v) for k, v in json.load(open(_cells_json, encoding="utf-8"))["cells"].items()}
    assert _theirs == CELLS, "vehicle_cells.json と CELLS がちがう"

LOOKS = {
    # body: 車体 / roof: 屋根 / bands: 横の帯 (z0, z1, 色) / face: 前の顔の色（None = 車体と帯のまま）/ door: ドアの色
    "jr": {"body": SILVER, "roof": rgb(150, 154, 160), "bands": [(0.80, 1.02, rgb(206, 40, 44))], "face": rgb(214, 38, 42), "door": rgb(190, 194, 200)},
    "nishitetsu": {"body": SILVER, "roof": rgb(150, 154, 160), "bands": [(1.05, 1.25, rgb(34, 52, 120)), (0.78, 0.90, rgb(206, 40, 44))], "face": None, "door": rgb(190, 194, 200)},
    "omuta": {"body": rgb(186, 226, 204), "roof": rgb(150, 158, 156), "bands": [(0.95, 1.15, rgb(204, 34, 44)), (0.76, 0.84, rgb(250, 250, 246))], "face": None, "door": rgb(170, 210, 188)},
    "shinkansen": {"body": rgb(250, 250, 250), "roof": rgb(236, 238, 240), "bands": [(0.96, 1.12, rgb(40, 92, 190))], "face": None, "door": rgb(232, 234, 236)},
}

# 色の役目 → 置き場所（同じ色の数字は、同じ置き場所）
COLOR_CELL = {
    SILVER: "silver", rgb(190, 194, 200): "silver", rgb(150, 154, 160): "roof", rgb(150, 158, 156): "roof", ROOF_GEAR: "silver_paint",
    rgb(206, 40, 44): "red", rgb(214, 38, 42): "red", rgb(204, 34, 44): "red", rgb(34, 52, 120): "navy", rgb(250, 250, 246): "white",
    rgb(186, 226, 204): "green", rgb(170, 210, 188): "green", rgb(250, 250, 250): "white", rgb(236, 238, 240): "white", rgb(232, 234, 236): "white",
    rgb(40, 92, 190): "blue", GLASS: "glass_dark", SIGN: "sign", UNDER: "under", EQUIP: "under", BOGIE: "under", GANGWAY: "step",
    PANTO: "metal", SKIRT: "metal", LIGHT: "headlamp",
}
FIT = {"sign": (0.0, 1.0), "headlamp": (0.08, 0.52)}  # 置き場所いっぱい（u の範囲）にはる物。headlamp は明かり 1 つ分

W2 = 1.2  # 横はばの半分（2.4）
TOP = 2.34  # 通勤電車の屋根の上（屋根の機械とパンタグラフをたたんで 2.5 まで）
OUT_OF_WALL = 0.015  # 窓の板は本体の面より外
LIMITS = {"head": 700, "mid": 400}


# ---- 形を作る道具（1 つの部品 = 閉じた形。部品どうしは頂点を分け合わない） ----
def face_uv(pts, cell):
    """面を、いちばん向いている軸の面にうつし、置き場所の中におさめる（はみ出すと、となりの置き場所の色になる）"""
    nx = ny = nz = 0.0
    for i, a in enumerate(pts):
        b = pts[(i + 1) % len(pts)]
        nx += (a[1] - b[1]) * (a[2] + b[2])
        ny += (a[2] - b[2]) * (a[0] + b[0])
        nz += (a[0] - b[0]) * (a[1] + b[1])
    ax, ay, az = abs(nx), abs(ny), abs(nz)
    if ax >= ay and ax >= az:
        flat = [(p[1], p[2]) for p in pts]  # 横の面: u = 長さ・v = 高さ（silver のすじが横に通る）
    elif ay >= az:
        flat = [(p[0], p[2]) for p in pts]
    else:
        flat = [(p[1], p[0]) for p in pts]  # 屋根と床: u = 長さ
    a0, b0 = min(p[0] for p in flat), min(p[1] for p in flat)
    sa, sb = max(p[0] for p in flat) - a0, max(p[1] for p in flat) - b0
    x, y, w, h = CELLS[cell]
    if cell in FIT:
        u0, u1 = FIT[cell]
        loc = [(u0 + (u1 - u0) * ((p[0] - a0) / sa if sa > 1e-6 else 0.5), 0.04 + 0.92 * ((p[1] - b0) / sb if sb > 1e-6 else 0.5)) for p in flat]
    elif cell in TILED:
        t = TILE.get(cell, 4.0)
        k = max(1.0, sa / t, sb / t)  # 置き場所 1 つ分より長い面は、縮めて中におさめる
        loc = [((p[0] - a0) / t / k, (p[1] - b0) / t / k) for p in flat]
    else:  # 1 色の置き場所: まん中の半分に
        loc = [(0.25 + 0.5 * ((p[0] - a0) / sa if sa > 1e-6 else 0.5), 0.25 + 0.5 * ((p[1] - b0) / sb if sb > 1e-6 else 0.5)) for p in flat]
    return [((x + u * w) / 1024, (y + v * h) / 1024) for u, v in loc]


class Mesh:
    def __init__(self, name, textured=True):
        self.name = name
        self.textured = textured  # False = 絵のための今の箱と高架（UV なし）
        self.bm = bmesh.new()
        self.col = self.bm.loops.layers.color.new("Col")
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.cache = {}

    def begin(self):
        self.cache = {}

    def v(self, p):
        key = (round(p[0], 5), round(p[1], 5), round(p[2], 5))
        if key not in self.cache:
            self.cache[key] = self.bm.verts.new(key)
        return self.cache[key]

    def face(self, pts, color):
        f = self.bm.faces.new([self.v(p) for p in pts])
        uvs = face_uv(pts, COLOR_CELL[color]) if self.textured else [(0.0, 0.0)] * len(pts)
        for loop, uv in zip(f.loops, uvs):
            loop[self.col] = color
            loop[self.uv].uv = uv
        return f

    def box(self, x0, x1, y0, y1, z0, z1, color):
        self.begin()
        a = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)]
        b = [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
        self.face(list(reversed(a)), color)
        self.face(b, color)
        for i in range(4):
            j = (i + 1) % 4
            self.face([a[i], a[j], b[j], b[i]], color)

    def beam(self, p0, p1, w, h, color):
        """p0 → p1 の向きに長い箱（はば w は X、高さ h は YZ の面で長さに直角）"""
        self.begin()
        dy, dz = p1[1] - p0[1], p1[2] - p0[2]
        L = math.hypot(dy, dz)
        ny, nz = -dz / L * h / 2, dy / L * h / 2
        ring = lambda p: [(p[0] - w / 2, p[1] - ny, p[2] - nz), (p[0] + w / 2, p[1] - ny, p[2] - nz),
                          (p[0] + w / 2, p[1] + ny, p[2] + nz), (p[0] - w / 2, p[1] + ny, p[2] + nz)]
        a, b = ring(p0), ring(p1)
        self.face(list(reversed(a)), color)
        self.face(b, color)
        for i in range(4):
            j = (i + 1) % 4
            self.face([a[i], a[j], b[j], b[i]], color)

    def cyl_x(self, y, z, r, half, n, color):
        """X の向きの角柱（車輪と車軸）"""
        self.begin()
        a = [(-half, y + r * math.cos(2 * math.pi * k / n), z + r * math.sin(2 * math.pi * k / n)) for k in range(n)]
        b = [(half, p[1], p[2]) for p in a]
        self.face(list(reversed(a)), color)
        self.face(b, color)
        for i in range(n):
            j = (i + 1) % n
            self.face([a[i], a[j], b[j], b[i]], color)

    def loft(self, rings, seg_color, cap0, cap1):
        """同じ数の点の輪をつなぐ（輪 i と i+1 の間の j 番目の面の色 = seg_color(i, j)）。
        cap0 / cap1 = はしのふた（None = 1 枚の面・色は cap_color、関数なら左右の組の帯ごとに色をつける）"""
        self.begin()
        n = len(rings[0])
        for i in range(len(rings) - 1):
            for j in range(n):
                k = (j + 1) % n
                self.face([rings[i][j], rings[i][k], rings[i + 1][k], rings[i + 1][j]], seg_color(i, j))
        for ring, cap, flip in ((rings[0], cap0, False), (rings[-1], cap1, True)):
            if callable(cap):
                # 左右の組（i, n-1-i）で横の帯に分ける（顔の窓・帯の色を面で分けるため）
                m = n // 2
                for i in range(m - 1):
                    quad = [ring[i], ring[i + 1], ring[n - 2 - i], ring[n - 1 - i]]
                    zc = (ring[i][2] + ring[i + 1][2]) / 2
                    self.face(quad if flip else list(reversed(quad)), cap(zc))
            else:
                pts = list(ring) if flip else list(reversed(ring))
                self.face(pts, cap)

    def finish(self):
        bm = self.bm
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        bm.free()
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


class Plates:
    """夜に光る窓の板（外向きの開いた板・画像なし）"""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()

    def quad(self, pts):
        self.bm.faces.new([self.bm.verts.new(p) for p in pts])

    def side(self, y0, y1, z0, z1, xat):
        """左右両方の横の窓（xat(z) = その高さの壁の x）"""
        for s in (1, -1):
            x0, x1 = s * (xat(z0) + OUT_OF_WALL), s * (xat(z1) + OUT_OF_WALL)
            pts = [(x0, y0, z0), (x0, y1, z0), (x1, y1, z1), (x1, y0, z1)]
            self.quad(pts if s > 0 else list(reversed(pts)))  # 外（+X / -X）を向く

    def finish(self):
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces)
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


# ---- 車体の断面（右半分を下から上へ。左は鏡うつし） ----
def profile(kind):
    look = LOOKS[kind]
    if kind == "shinkansen":
        zb = 0.30
        right = [(1.05, zb), (1.17, 0.42), (1.2, 0.62)]
        side_top, upper = 1.25, [(1.18, 1.75), (1.12, 2.02), (0.98, 2.22), (0.72, 2.36), (0.36, 2.42)]
    else:
        zb = 0.42
        right = [(1.10, zb), (1.2, 0.56)]
        side_top, upper = 1.30, [(1.17, 1.96), (1.12, 2.12), (0.98, 2.27), (0.62, TOP)]
    edges = sorted({z for b in look["bands"] for z in b[:2]} | {side_top})
    right += [(1.2, z) for z in edges if right[-1][1] < z <= side_top]
    right += upper
    left = [(-x, z) for x, z in reversed(right)]
    return right + left, zb


def wall_x(kind):
    """窓の高さの壁の x（すこし内へかたむく）"""
    if kind == "shinkansen":
        return lambda z: 1.2 + (1.18 - 1.2) * max(0.0, z - 1.25) / 0.5
    return lambda z: 1.2 + (1.17 - 1.2) * max(0.0, z - 1.30) / 0.66


def band_color(kind, z, x=None):
    look = LOOKS[kind]
    for z0, z1, c in look["bands"]:
        if z0 <= z <= z1:
            return c
    return look["body"]


def seg_color_for(kind, ring_pts, zb):
    """断面の j 番目の辺（j → j+1）の色"""
    look = LOOKS[kind]
    n = len(ring_pts)

    def color(j):
        (xa, za), (xb, zb2) = ring_pts[j], ring_pts[(j + 1) % n]
        zc = (za + zb2) / 2
        if za <= zb + 1e-6 and zb2 <= zb + 1e-6:
            return UNDER  # 床
        if zc > (2.05 if kind != "shinkansen" else 2.15):
            return look["roof"]
        return band_color(kind, zc)

    return color


def to3(ring2d, y, sx=1.0, sz=1.0, zb=0.0, yfun=None):
    return [(x * sx, (yfun(z) if yfun else y), zb + (z - zb) * sz) for x, z in ring2d]


# ---- 台車・床下・屋根 ----
def bogie(m, y, kind):
    if kind == "shinkansen":
        m.box(-0.9, 0.9, y - 0.8, y + 0.8, 0.06, 0.30, BOGIE)  # すそのカバーの下に見える台車
        return
    m.box(-0.95, 0.95, y - 0.85, y + 0.85, 0.20, 0.42, BOGIE)
    for dy in (-0.52, 0.52):
        m.cyl_x(y + dy, 0.2, 0.2, 1.0, 6, BOGIE)  # 車輪（左右を 1 本の軸で）


def roof_gear(m, kind, ys, panto_y=None):
    top = 2.42 if kind == "shinkansen" else TOP
    for y in ys:
        m.box(-0.55, 0.55, y - 0.8, y + 0.8, top - 0.02, 2.48, ROOF_GEAR)  # 屋根の冷房
    if panto_y is not None:
        y = panto_y
        m.box(-0.42, 0.42, y - 0.35, y + 0.35, top - 0.02, top + 0.05, PANTO)  # 台
        m.beam((0.0, y - 0.3, top + 0.05), (0.0, y + 0.25, 2.44), 0.5, 0.04, PANTO)  # たたんだ腕
        m.box(-0.62, 0.62, y + 0.2, y + 0.3, 2.44, 2.5, PANTO)  # 上の すり板


def doors_and_windows(m, p, kind, half, doors, y_from, y_to, door_w):
    look = LOOKS[kind]
    xat = wall_x(kind)
    if kind == "shinkansen":
        dz0, dz1, wz0, wz1, dwz0, dwz1 = 0.62, 1.95, 1.32, 1.64, 1.30, 1.70
    else:
        dz0, dz1, wz0, wz1, dwz0, dwz1 = 0.56, 1.95, 1.36, 1.88, 1.36, 1.86
    for y in doors:
        for s in (1, -1):
            x0, x1 = (1.19, 1.225) if s > 0 else (-1.225, -1.19)
            m.box(x0, x1, y - door_w / 2, y + door_w / 2, dz0, dz1, look["door"])
        # ドアの窓（ドアの外の面より外）
        for s in (1, -1):
            x = s * (1.225 + OUT_OF_WALL)
            pts = [(x, y - door_w / 2 + 0.07, dwz0), (x, y + door_w / 2 - 0.07, dwz0), (x, y + door_w / 2 - 0.07, dwz1), (x, y - door_w / 2 + 0.07, dwz1)]
            p.quad(pts if s > 0 else list(reversed(pts)))
    # 横の窓（ドアの間を、長ければ 2 つ以上に分ける）
    cuts = [y_from] + sorted(sum(([y - door_w / 2 - 0.12, y + door_w / 2 + 0.12] for y in doors), [])) + [y_to]
    spans = [(cuts[i], cuts[i + 1]) for i in range(0, len(cuts), 2)]
    count = 0
    for a, b in spans:
        if b - a < 0.25:
            continue
        step = 0.95 if kind == "shinkansen" else 1.15
        pieces = max(1, round((b - a) / step))
        gap = 0.12 if kind != "shinkansen" else 0.36
        w = (b - a - gap * (pieces - 1)) / pieces
        for k in range(pieces):
            y0 = a + k * (w + gap)
            p.side(y0, y0 + w, wz0, wz1, xat)
            count += 1
    return count


# ---- 車両 ----
def build_car(kind, part):
    look = LOOKS[kind]
    L = 10.0 if kind == "shinkansen" else 8.0
    half = L / 2
    name = "veh_%s_%s" % (kind, part)
    m = Mesh(name)
    p = Plates(name + "_Window")
    ring, zb = profile(kind)
    segc = seg_color_for(kind, ring, zb)
    n = len(ring)
    windows = 0
    if part == "mid":
        rings = [to3(ring, -half), to3(ring, half)]
        m.loft(rings, lambda i, j: segc(j), look["body"], look["body"])
        if kind == "shinkansen":
            windows = doors_and_windows(m, p, kind, half, [-4.25, 4.25], -half + 0.25, half - 0.25, 0.45)
            for y in (-3.5, 3.5):
                bogie(m, y, kind)
            roof_gear(m, kind, [], panto_y=-1.5)
        else:
            windows = doors_and_windows(m, p, kind, half, [-2.6, 0.0, 2.6], -half + 0.25, half - 0.25, 0.55)
            for y in (-2.65, 2.65):
                bogie(m, y, kind)
            m.box(-0.85, 0.85, -1.55, 1.55, 0.24, zb, EQUIP)
            roof_gear(m, kind, [-1.8], panto_y=1.9)
        for s in (-1, 1):  # つなぎ目のほろ（両はし）
            m.box(-0.5, 0.5, s * half - (0.0 if s > 0 else 0.1), s * half + (0.1 if s > 0 else 0.0), zb + 0.1, 2.05, GANGWAY)
    elif kind == "shinkansen":
        nose0, nose_len = -1.6, 3.4
        ts = [0.0, 0.2, 0.4, 0.6, 0.78, 0.9, 1.0]
        rings = [to3(ring, half)]
        for t in ts:
            sx = 1 - 0.75 * t ** 2.2
            sz = 1 - 0.8 * t ** 1.5
            rings.append(to3(ring, nose0 - nose_len * t, sx=sx, sz=sz, zb=zb))

        def nose_color(i, j):
            (xa, za), (xb2, zb2) = ring[j], ring[(j + 1) % n]
            zc, xc = (za + zb2) / 2, abs(xa + xb2) / 2
            k = i - 1  # 0 = 鼻の始まり
            if k in (0, 1) and zc > 1.85 and xc < 1.0:
                return GLASS  # 運転席の窓
            if k == 3 and 0.62 <= zc <= 0.95:
                return LIGHT  # 前の明かり
            return segc(j)

        m.loft(rings, nose_color, look["body"], look["body"])
        windows = doors_and_windows(m, p, kind, half, [-0.85, 4.25], -0.4, half - 0.25, 0.45)
        for y in (-3.1, 3.5):
            bogie(m, y, kind)
        m.box(-0.5, 0.5, half, half + 0.1, zb + 0.1, 2.05, GANGWAY)
    else:
        rake = 0.30
        front = -half
        face = look["face"]

        def yfront(z):
            return front + rake * max(0.0, z - 1.30) / (TOP - 1.30)

        rings = [to3(ring, half), to3(ring, front + 0.45), to3(ring, front, sx=0.96, yfun=yfront)]

        def face_color(z):
            if 1.34 <= z <= 1.94:
                return GLASS  # 前の窓（左右 1 枚・黒い窓まわり）
            if 1.94 < z <= 2.12:
                return SIGN  # 行き先の表示（字なし）
            if face is not None and z < 2.12:
                return face
            if z >= 2.12:
                return look["roof"] if face is None else face
            return band_color(kind, z)

        def body_color(i, j):
            c = segc(j)
            if i == 1 and face is not None:  # 前の角も顔の色でまく
                (xa, za), (xb2, zb2) = ring[j], ring[(j + 1) % n]
                zc = (za + zb2) / 2
                if zb + 0.01 < zc < 2.12:
                    return GLASS if 1.34 <= zc <= 1.94 else face
            return c

        m.loft(rings, body_color, look["body"], face_color)  # rings[0] = 中間とつながるはし・rings[-1] = 前の顔
        # 前の明かり 2 つと、下の すかーと（排障器）
        for s in (-1, 1):
            m.box(min(s * 0.55, s * 0.85), max(s * 0.55, s * 0.85), front - 0.04, front + 0.05, 0.72, 0.86, LIGHT)
        m.box(-0.95, 0.95, front - 0.02, front + 0.28, 0.12, zb + 0.02, SKIRT)
        windows = doors_and_windows(m, p, kind, half, [-2.45, 0.15, 2.75], front + 0.55, half - 0.25, 0.55)
        for y in (-2.55, 2.65):
            bogie(m, y, kind)
        m.box(-0.85, 0.85, -1.45, 1.45, 0.24, zb, EQUIP)
        roof_gear(m, kind, [-1.2, 1.6])
        m.box(-0.5, 0.5, half, half + 0.1, zb + 0.1, 2.05, GANGWAY)
    return m.finish(), p.finish(), windows


# ---- 検査 ----
TEXTURE_SHA = {  # この UV が合わせた vehicle の組（PR #189 の 1 回目の版）
    "vehicle_color.png": "3f47a863c983eb3c2ab60b26736e46846ec0b65cd8704b2dcde57717885adcd2",
    "vehicle_normal.png": "55cbf9af01698fb06c5cad699a43a666c45023eaa064f8656d76fa2a57e855d2",
    "vehicle_roughness.png": "02325bdcfb1accccf213728596a50788380f95f1c2845aaa7e739bd2d69719c8",
    "vehicle_metalness.png": "f9fff46aac1e812ef80bbb3f642d90c614087114f35e73711816ae93a6a8d175",
}


def check(ob, closed):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    open_edges = sum(1 for e in bm.edges if len(e.link_faces) == 1)
    over = sum(1 for e in bm.edges if len(e.link_faces) > 2)
    flipped_pairs = 0
    for e in bm.edges:
        if len(e.link_faces) == 2:
            f1, f2 = e.link_faces
            # 向きがそろっていれば、同じ辺を反対の向きにたどる
            a = [l for l in f1.loops if l.edge == e][0]
            b = [l for l in f2.loops if l.edge == e][0]
            if a.vert == b.vert:
                flipped_pairs += 1
    inverted = 0
    if closed:
        # 部品（つながった形）ごとの体積が正 = 外向き
        seen = set()
        for f in bm.faces:
            if f.index in seen:
                continue
            stack, island = [f], []
            seen.add(f.index)
            while stack:
                g = stack.pop()
                island.append(g)
                for e in g.edges:
                    for h in e.link_faces:
                        if h.index not in seen:
                            seen.add(h.index)
                            stack.append(h)
            vol = 0.0
            for g in island:
                vs = [l.vert.co for l in g.loops]
                for k in range(1, len(vs) - 1):
                    vol += vs[0].dot(vs[k].cross(vs[k + 1])) / 6
            if vol <= 0:
                inverted += 1
    else:
        for f in bm.faces:
            c = f.calc_center_median()
            if (abs(c.x) > 1.0 and f.normal.x * c.x <= 0) or (abs(c.x) <= 1.0 and f.normal.y >= 0):
                inverted += 1
    bm.free()
    return {"open_edges": open_edges if closed else 0, "open_edges_plates": 0 if closed else open_edges, "nonmanifold": over, "flipped_edges": flipped_pairs, "inverted": inverted}


def export(ob, path):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             colors_type="SRGB", add_leaf_bones=False, bake_anim=False, path_mode="STRIP")


def reread_triangles(path):
    """FBX を読み直して三角形を数える"""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    tris = 0
    for o in new:
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
    for o in new:
        bpy.data.objects.remove(o)
    return tris


def main():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    report = {}
    built = {}
    for kind in ("jr", "nishitetsu", "omuta", "shinkansen"):
        for part in ("head", "mid"):
            body, win, nwin = build_car(kind, part)
            built[(kind, part)] = (body, win)
            entry = {"windows": nwin}
            total = 0
            for ob, closed, suffix in ((body, True, ""), (win, False, "_Window")):
                file = "veh_train_%s_%s%s.fbx" % (kind, part, suffix)
                export(ob, os.path.join(OUT, file))
                data = open(os.path.join(OUT, file), "rb").read()
                assert b"/root" not in data and b"/home" not in data and b"/tmp" not in data, file
                tris = reread_triangles(os.path.join(OUT, file))
                vs = [v.co for v in ob.data.vertices]
                lo = [round(min(v[i] for v in vs), 3) for i in range(3)]
                hi = [round(max(v[i] for v in vs), 3) for i in range(3)]
                entry[ob.name] = {"fbx": file, "triangles": tris, "min_studs": lo, "max_studs": hi, "sha256": hashlib.sha256(data).hexdigest(),
                                  "bytes": len(data), **check(ob, closed)}
                total += tris
            entry["triangles_total"] = total
            entry["limit"] = LIMITS[part]
            entry["pass"] = total <= LIMITS[part]
            report["veh_%s_%s" % (kind, part)] = entry
    summary = {
        "pivot": "車体の長さと横はばのまん中・レールの上の高さ（z = 0）", "front": "-Y（Roblox の +Z。クライアントが 180 度回す）",
        "units": "studs（1/13 の街）", "texture": "vehicle の組（TOWN-025・PR #189）。本体だけ SurfaceAppearance。_Window は画像なし", "texture_sha256": TEXTURE_SHA, "parts": report,
    }
    json.dump(summary, open(os.path.join(OUT, "town13_train_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    for k, e in report.items():
        print("TRAIN", k, e["triangles_total"], "/", e["limit"], "PASS" if e["pass"] else "FAIL")
    if PREVIEW:
        preview(built)


# ---- 作り直す前と後の絵（preview を付けたときだけ。FBX には入らない） ----
GLASS_DAY = rgb(58, 70, 86)  # src/client/TownTraffic.luau の GLASS_DAY


def old_box_car(kind, part, front, back):
    """今の箱の電車（src/client/TownTraffic.luau の makeTrainCar と同じ数字。Roblox の (x, y, z) = Blender の (x, z, y)）"""
    m = Mesh("old_%s_%s" % (kind, part), textured=False)
    L, Wd, H = (10.0 if kind == "shinkansen" else 8.0), 2.4, 2.5

    def add(sx, sy, sz, cx, cy, cz, color):
        m.box(cx - sx / 2, cx + sx / 2, cz - sz / 2, cz + sz / 2, cy - sy / 2, cy + sy / 2, color)

    if kind == "shinkansen":
        white, blue = rgb(250, 250, 250), rgb(40, 92, 190)
        body, zc = L, 0.0
        for on, e in ((front, -1), (back, 1)):
            if on:
                body -= 3
                zc -= e * 1.5
        add(Wd, H - 0.3, body, 0, 0.25 + (H - 0.3) / 2, zc, white)
        add(Wd + 0.04, 0.45, body - 0.4, 0, H * 0.68, zc, GLASS_DAY)
        add(Wd + 0.06, 0.16, body + 0.02, 0, H * 0.42, zc, blue)
        for on, e in ((front, -1), (back, 1)):
            if on:
                y_in, y_out = e * (L / 2 - 3), e * L / 2
                hi, lo = 0.25 + (H - 0.3), 0.25
                rings = [[(-Wd / 2, y_in, lo), (Wd / 2, y_in, lo), (Wd / 2, y_in, hi), (-Wd / 2, y_in, hi)],
                         [(-Wd / 2, y_out, lo), (Wd / 2, y_out, lo), (Wd / 2, y_out, lo + 0.01), (-Wd / 2, y_out, lo + 0.01)]]
                m.loft(rings, lambda i, j: white, white, white)
        return m.finish()
    if kind == "omuta":
        green = rgb(186, 226, 204)
        add(Wd, H - 0.35, L, 0, 0.25 + (H - 0.35) / 2, 0, green)
        add(Wd + 0.04, 0.6, L - 0.6, 0, H * 0.66, 0, GLASS_DAY)
        add(Wd - 0.3, 0.2, L - 0.2, 0, H - 0.05, 0, rgb(150, 158, 156))
        add(Wd + 0.06, 0.2, L + 0.02, 0, H * 0.42, 0, rgb(204, 34, 44))
        add(Wd + 0.06, 0.08, L + 0.02, 0, H * 0.32, 0, rgb(250, 250, 246))
        for on, e in ((front, -1), (back, 1)):
            if on:
                add(Wd - 0.3, 0.85, 0.12, 0, H * 0.66, e * (L / 2 + 0.02), rgb(30, 34, 42))
                add(Wd - 0.6, 0.14, 0.1, 0, H * 0.24, e * (L / 2 + 0.03), LIGHT)
        return m.finish()
    add(Wd, H - 0.35, L, 0, 0.25 + (H - 0.35) / 2, 0, SILVER)
    add(Wd + 0.04, 0.6, L - 0.6, 0, H * 0.66, 0, GLASS_DAY)
    add(Wd - 0.3, 0.2, L - 0.2, 0, H - 0.05, 0, rgb(150, 154, 160))
    if kind == "jr":
        add(Wd + 0.06, 0.22, L + 0.02, 0, H * 0.36, 0, rgb(206, 40, 44))
        for on, e in ((front, -1), (back, 1)):
            if on:
                add(Wd + 0.06, H - 0.4, 0.3, 0, 0.25 + (H - 0.4) / 2, e * (L / 2 - 0.1), rgb(214, 38, 42))
    else:
        add(Wd + 0.06, 0.2, L + 0.02, 0, H * 0.46, 0, rgb(34, 52, 120))
        add(Wd + 0.06, 0.12, L + 0.02, 0, H * 0.34, 0, rgb(206, 40, 44))
        for on, e in ((front, -1), (back, 1)):
            if on:
                add(Wd - 0.2, 0.8, 0.12, 0, H * 0.66, e * (L / 2 + 0.02), rgb(30, 34, 42))
    return m.finish()


def viaduct(name, y0, y1, top, pillar_from, station, after, deck_w=6.0):
    """高架と駅（src/server/TownTraffic.luau の buildRail と同じ数字・まっすぐ Y の向き）。after = TOWN-024 の見た目を足す"""
    CON, PAR, BAL, PIL = rgb(196, 194, 188), rgb(226, 224, 218), rgb(122, 112, 104), rgb(180, 178, 172)
    half, gap = deck_w / 2, 7.2
    m = Mesh(name, textured=False)
    m.box(-half, half, y0 - 0.3, y1 + 0.3, top - 0.8, top, CON)
    for s in (-1, 1):
        x = s * (half - 0.15)
        m.box(x - 0.15, x + 0.15, y0, y1, top, top + 0.6, PAR)
    for tx in (-1.6, 1.6):
        m.box(tx - 0.95, tx + 0.95, y0, y1, top, top + 0.12, BAL)
        for rx in (-0.6, 0.6):
            m.box(tx + rx - 0.07, tx + rx + 0.07, y0, y1, top + 0.12, top + 0.22, rgb(96, 92, 90))
    y = y0 + 5.5
    pillars = []
    while y < y1:
        pillars.append(y)
        m.box(-0.6, 0.6, y - 0.6, y + 0.6, pillar_from, top - 0.8, PIL)
        m.box(-half, half, y - 0.7, y + 0.7, top - 1.4, top - 0.8, PIL)
        y += 11
    s0, s1 = station
    for s in (-1, 1):
        x = s * (half + 0.7)
        m.box(x - 0.7, x + 0.7, s0, s1, top - 0.8, top + 0.35, rgb(214, 210, 200))
        for yy in (s0, s1):
            m.box(x - 0.15, x + 0.15, yy - 0.15, yy + 0.15, top + 0.35, top + 0.35 + gap, rgb(120, 126, 136))
    m.box(-half - 1.6, half + 1.6, s0 - 0.5, s1 + 0.5, top + 0.35 + gap, top + 0.6 + gap, rgb(232, 236, 240))
    m.box(-0.7, 0.7, (s0 + s1) / 2 - 3.5, (s0 + s1) / 2 + 3.5, top + 0.7 + gap, top + 2.1 + gap, rgb(40, 60, 110))  # 名前の板（絵では字なし）
    if after:
        m.box(-half + 0.8, half - 0.8, y0 - 0.3, y1 + 0.3, top - 1.6, top - 0.8, rgb(170, 168, 162))
        for s in (-1, 1):
            x = s * (half - 0.04)
            m.box(x - 0.14, x + 0.14, y0 - 0.15, y1 + 0.15, top + 0.6, top + 0.68, rgb(238, 236, 230))
        for yy in pillars:
            m.box(-0.95, 0.95, yy - 0.95, yy + 0.95, pillar_from, pillar_from + 0.3, rgb(160, 158, 152))
        for tx in (-1.6, 1.6):
            m.box(tx - 0.025, tx + 0.025, y0 - 0.1, y1 + 0.1, top + 2.85, top + 2.9, rgb(58, 60, 64))
        yy = y0 + 9
        while yy < y1:
            if not (s0 - 1.5 <= yy <= s1 + 1.5):
                x = -(half + 0.25)
                m.box(x - 0.125, x + 0.125, yy - 0.125, yy + 0.125, top - 1.0, top + 3.6, rgb(118, 124, 132))
                m.box(x, half - 0.9, yy - 0.06, yy + 0.06, top + 3.4, top + 3.5, rgb(118, 124, 132))
            yy += 18
        for s in (-1, 1):
            for off, w, c in ((half + 0.08, 0.1, rgb(246, 246, 240)), (half + 0.36, 0.26, rgb(236, 196, 40))):
                x = s * off
                m.box(x - w / 2, x + w / 2, s0, s1, top + 0.35, top + 0.37, c)
            x = s * (half + 0.7)
            for t in (1 / 3, 2 / 3):
                yy = s0 + (s1 - s0) * t
                m.box(x - 0.15, x + 0.15, yy - 0.15, yy + 0.15, top + 0.35, top + 0.35 + gap, rgb(120, 126, 136))
            x = s * (half + 1.6)
            m.box(x - 0.1, x + 0.1, s0 - 0.5, s1 + 0.5, top + 0.15 + gap, top + 0.75 + gap, rgb(84, 94, 110))
    return m.finish()


def preview(built):
    from mathutils import Vector

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 960, 540
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("sky")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.74, 0.9, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    scene.world = world
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.5
    sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(-40))
    scene.collection.objects.link(sun)

    vmat = bpy.data.materials.new("vcol")
    vmat.use_nodes = True
    nt = vmat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Col"
    nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.55
    gmat = bpy.data.materials.new("glass_day")
    gmat.use_nodes = True
    gmat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = GLASS_DAY
    gmat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.2
    ground = Mesh("ground", textured=False)
    ground.box(-400, 400, -400, 400, -0.2, 0.0, rgb(128, 136, 120))
    ground = ground.finish()

    def use(ob, mat):
        ob.data.materials.clear()
        ob.data.materials.append(mat)
        return ob

    tmat = vmat
    if os.path.exists(os.path.join(TEX, "vehicle_color.png")):  # 画像は書き出しの後につなぐ（FBX に画像の場所が入らない）
        tmat = bpy.data.materials.new("vehicle")
        tmat.use_nodes = True
        tn = tmat.node_tree
        tb = tn.nodes["Principled BSDF"]
        for kind, socket, non_color in (("color", "Base Color", False), ("roughness", "Roughness", True), ("metalness", "Metallic", True), ("normal", None, True)):
            img = tn.nodes.new("ShaderNodeTexImage")
            img.image = bpy.data.images.load(os.path.abspath(os.path.join(TEX, "vehicle_%s.png" % kind)))
            img.interpolation = "Closest" if kind == "color" else "Linear"
            if non_color:
                img.image.colorspace_settings.name = "Non-Color"
            if socket:
                tn.links.new(img.outputs["Color"], tb.inputs[socket])
            else:
                nm = tn.nodes.new("ShaderNodeNormalMap")
                tn.links.new(img.outputs["Color"], nm.inputs["Color"])
                tn.links.new(nm.outputs["Normal"], tb.inputs["Normal"])
    use(ground, vmat)
    for body, win in built.values():
        use(body, tmat)
        use(win, gmat)
        body.hide_render = win.hide_render = True
    made = []

    def place(src, loc, turn=False):
        ob = src.copy()
        scene.collection.objects.link(ob)
        ob.location = loc
        ob.rotation_euler = (0, 0, math.pi if turn else 0)
        ob.hide_render = False
        made.append(ob)
        return ob

    def train(kind, x, top, y_mid, new):
        L = 10.0 if kind == "shinkansen" else 8.0
        gap = 0.4 if kind == "shinkansen" else 0.5
        for k, (yy, part, turn) in enumerate(((y_mid - L - gap, "head", False), (y_mid, "mid", False), (y_mid + L + gap, "head", True))):
            if new:
                body, win = built[(kind, part)]
                place(body, (x, yy, top), turn)
                place(win, (x, yy, top), turn)
            else:
                ob = use(old_box_car(kind, part, k == 0, k == 2), vmat)
                ob.location = (x, yy, top)
                made.append(ob)

    def shot(name, cam_loc, target, lens=35):
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        cam.data.lens = lens
        cam.data.clip_end = 2000
        scene.collection.objects.link(cam)
        cam.location = cam_loc
        cam.rotation_euler = (Vector(target) - Vector(cam_loc)).to_track_quat("-Z", "Y").to_euler()
        scene.camera = cam
        scene.render.filepath = os.path.join(OUT, name)
        bpy.ops.render.render(write_still=True)
        bpy.data.objects.remove(cam)

    def clear():
        for ob in made:
            bpy.data.objects.remove(ob)
        made.clear()

    shots = []
    for state in ("before", "after"):
        new = state == "after"
        for kind, top in (("jr", 10.0), ("nishitetsu", 10.0), ("omuta", 10.0), ("shinkansen", 3.0)):
            made.append(use(viaduct("v", -60, 60, top, 0.0, (20, 46), new, 7.0 if kind == "shinkansen" else 6.0), vmat))
            train(kind, 1.6, top, -4.0, new)
            name = "preview_%s_near_%s.png" % (kind, state)
            shot(name, (9.0, -26.0, top + 3.2), (0.6, -12.0, top + 1.2), 40)
            shots.append(name)
            clear()
        made.append(use(viaduct("v", -60, 60, 10.0, 0.0, (20, 46), new), vmat))
        train("omuta", 1.6, 10.0, 6.0, new)
        train("nishitetsu", -1.6, 10.0, -30.0, new)
        name = "preview_viaduct_far_%s.png" % state
        shot(name, (34.0, -52.0, 24.0), (0.0, 4.0, 9.0), 35)
        shots.append(name)
        name = "preview_station_%s.png" % state
        shot(name, (15.0, 2.0, 19.0), (0.0, 30.0, 11.0), 30)
        shots.append(name)
        clear()
    try:
        from PIL import Image, ImageDraw

        rows = ["jr_near", "nishitetsu_near", "omuta_near", "shinkansen_near", "viaduct_far", "station"]
        tw, th = 480, 270
        sheet = Image.new("RGB", (tw * 2 + 30, th * len(rows) + 40), (250, 250, 250))
        d = ImageDraw.Draw(sheet)
        d.text((tw // 2, 12), "BEFORE", fill=(0, 0, 0))
        d.text((tw + 30 + tw // 2, 12), "AFTER", fill=(0, 0, 0))
        for r, row in enumerate(rows):
            for c, state in enumerate(("before", "after")):
                img = Image.open(os.path.join(OUT, "preview_%s_%s.png" % (row, state))).convert("RGB").resize((tw, th))
                sheet.paste(img, (c * (tw + 30), 40 + r * th))
        sheet.save(os.path.join(OUT, "preview_sheet.jpg"), quality=88)
    except ImportError:
        pass

main()
