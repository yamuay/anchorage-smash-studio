"""TOWN-001: 福岡の街を Blender に作り、エリアごとの FBX に書き出す。

使い方（Blender の Python / Blender MCP）:
    ROOT = r"<リポジトリ>\\assets\\blender"; exec(open(ROOT + r"\\build_fukuoka_town.py", encoding="utf-8").read())
    → シーン "FukuokaTown" を作り直し、assets/meshes/town/town_<エリア>.fbx を書き出す（EXPORT = False で書き出さない）
    アップロードする FBX は、名前の入らない場所で書き出す（TOWN-014）: FBX には、開いている .blend の場所と、書き出し先のフォルダ（画像の場所として）が
    そのまま入る。.blend の写しを C:\\tmp などで開き、OUT_DIR も C:\\tmp などにして書き出し、できた FBX をリポジトリへ写す（ユーザー名が入っていないか調べる）

- 置き場所と大きさは Luau（src/server/FukuokaAreas.luau・FukuokaTown.luau）と同じ。Luau の箱は「当たり」として残り、ここで作る形が「見た目」になる。
- ふつうの建物と山の木の並びは、Studio から書き出した fukuoka_town_layout.csv を読む（Luau の乱数と同じ並びにするため）。
- 建物はすべて、実物を見て自分で簡単な形に作り直したもの。会社・店の名前やロゴ、実物の看板・紋は入れない。文字は Luau の看板だけ。
- 各 FBX には原点の目印（Origin_Marker・一辺 0.2 の箱）を入れる。Roblox では、この目印を街の基準点に合わせて置く。
"""
import csv
import json
import os

import bpy

try:
    ROOT
except NameError:
    ROOT = os.path.dirname(os.path.abspath(__file__))
try:
    EXPORT
except NameError:
    EXPORT = True
try:
    OUT_DIR
except NameError:
    OUT_DIR = None
exec(open(os.path.join(ROOT, "fukuoka_town_lib.py"), encoding="utf-8").read())

OUT_DIR = OUT_DIR or os.path.normpath(os.path.join(ROOT, "..", "meshes", "town"))

RED = (206, 62, 50)  # 朱
DARK = (70, 68, 76)  # 瓦
STONE = (188, 184, 174)
WOOD = (150, 110, 76)
WHITE = (246, 240, 228)
GLASS = (150, 198, 228)
GREEN = (110, 176, 96)
GOLD = (222, 184, 80)
ASPHALT = (112, 116, 124)
LINE = (240, 240, 236)
TRAFFIC_MOVES = True  # TOWN-011: 道の車と空港の飛行機はゲームの中で動かす（止まっている車と飛行機をメッシュに焼かない）。書き出し直して Studio に入れたら Config.FUKUOKA_TOWN.TRAFFIC.PARKED_IN_MESH を false に

LAYOUT = list(csv.DictReader(open(os.path.join(ROOT, "fukuoka_town_layout.csv"), encoding="utf-8")))
for row in LAYOUT:
    for k in ("x", "y", "z", "sx", "sy", "sz"):
        row[k] = float(row[k])
    row["col"] = (int(row["r"]), int(row["g"]), int(row["b"]))


def rows(area, suffix):
    return [r for r in LAYOUT if r["area"] == area and r["name"].endswith(suffix)]


ROOFS = [(120, 130, 146), (190, 96, 84), (96, 140, 120), (150, 150, 156), (84, 110, 160)]
OLD_ROOFS = [(74, 72, 78), (92, 84, 80)]


# TOWN-015: 街のモンコンで吹っ飛ばせる建物。オーナー 2026-11-30「建物は 10 発で吹っ飛ぶ」→「神社仏閣以外はパンチ・キックで吹っ飛ばせるように」。
# 吹っ飛ばせる建物は、エリアのメッシュに入れず、1 けんずつ別のメッシュにする（Roblox では、吹っ飛んだ建物のメッシュだけを消す・TownSmashService）:
#   Brk_<id>（頂点カラー × 街の質感の画像・town_breakables.fbx）・Brk_<id>_Glass（ガラス）・Night_Brk_<id>（夜の窓の灯り。WorldClockService が Night_* として光らせる）
#   Brk_<id>_Lm / _Lk（色を画像に焼いた目立つ物・BakedAcc / KawaraAcc・town_breakablesbaked.fbx）
# 書き方: with brk("id", m, g, "名前") as (m, g): ... の中で描いた物が、その建物になる（同じ id なら何回に分けてもよい・博多駅など）。
# run() が src/shared/TownSmashLayout.json（id・名前・足もとの四角・高さ）を書く。神社・お寺・鳥居・浮見堂・アーケード・高架・山はこわれない（brk で囲まない）。
# False にすると前と同じ（全部エリアのメッシュに入れる・JSON は書かない）
BREAKABLES_SPLIT = True
BRK = None  # run() が入れる（id → { accs: {クラス: Acc}, glass, night, label }）
BRK_ORDER = []
SMASH_LAYOUT = os.path.normpath(os.path.join(ROOT, "..", "..", "src", "shared", "TownSmashLayout.json"))
# ふつうの建物（fukuoka_town_layout.csv）の id: 名前の頭の字 ＋ その名前の何行目か（PLATEAU で外した行も数える）
FILL_PREFIX = {"HakataBldg": "hb", "HakataHouse": "hh", "WestHouse": "wh", "DazaifuHouse": "dh"}
FILL_ID = {}
_fill_count = {}
for _r in LAYOUT:
    if _r["name"] in FILL_PREFIX:
        _fill_count[_r["name"]] = _fill_count.get(_r["name"], 0) + 1
        FILL_ID[(_r["name"], _r["x"], _r["z"])] = "%s%02d" % (FILL_PREFIX[_r["name"]], _fill_count[_r["name"]])


class brk:
    """with brk(id, m, g, label) as (m2, g2): の中で m2・g2 に描いた物と、夜の窓（NIGHT_ACC）が、その建物だけのメッシュになる"""

    def __init__(self, bid, m, g=None, label=None):
        self.bid, self.m, self.g, self.label = bid, m, g, label
        self.on = False

    def __enter__(self):
        global NIGHT_ACC
        if not BREAKABLES_SPLIT or BRK is None:
            return self.m, (self.g if self.g is not None else self.m)
        self.on = True
        e = BRK.get(self.bid)
        if e is None:
            e = {"accs": {}, "glass": Acc("Brk_" + self.bid + "_Glass"), "night": Acc("Night_Brk_" + self.bid), "label": self.label or self.bid}
            e["night"].ao = False
            BRK[self.bid] = e
            BRK_ORDER.append(self.bid)
        cls = type(self.m)
        acc = e["accs"].get(cls)
        if acc is None:
            suffix = "_Lk" if cls is KawaraAcc else ("_Lm" if issubclass(cls, BakedAcc) else "")
            acc = cls("Brk_" + self.bid + suffix)
            e["accs"][cls] = acc
        acc.base, acc.ao = self.m.base, self.m.ao
        if self.g is not None:
            e["glass"].base, e["glass"].ao = self.g.base, self.g.ao
        self.prev_night = NIGHT_ACC
        if NIGHT_ACC is not None:
            NIGHT_ACC = e["night"]
        return acc, (e["glass"] if self.g is not None else acc)

    def __exit__(self, *exc):
        global NIGHT_ACC
        if self.on:
            NIGHT_ACC = self.prev_night
        return False


def brk_bounds(e):
    """建物の足もとの四角と高さ（街の座標）。ガラスも入れる・夜の窓は入れない"""
    xs, ys, zs = [], [], []
    for acc in list(e["accs"].values()) + [e["glass"]]:
        for (v, f, col, smooth, uvs) in acc.chunks:
            for p in v:
                xs.append(p[0])
                ys.append(p[1])
                zs.append(p[2])
    if not xs:
        return None
    return {"x0": round(min(xs), 2), "x1": round(max(xs), 2), "z0": round(min(zs), 2), "z1": round(max(zs), 2),
            "y0": round(min(ys), 2), "y1": round(max(ys), 2)}


def fill_buildings(m, g, area, suffix, kind="building", real=True):
    """ふつうの建物を並べる。real = True（TOWN-003）: 質感つき（ビルは building_real・家は壁と瓦に質感）"""
    area_m, area_g = m, g
    for i, r in enumerate(rows(area, suffix)):
        if in_plateau(r["x"], r["z"], max(r["sx"], r["sz"]) / 2):
            continue  # TOWN-003: PLATEAU の範囲にかかる建物は置かない（Luau の fill と同じ）
        with brk(FILL_ID[(r["name"], r["x"], r["z"])], area_m, area_g, "家" if kind != "building" else "ビル") as (m, g):  # TOWN-015
            _fill_one(m, g, r, i, kind, real)
        area_m.mark()


def _fill_one(m, g, r, i, kind, real):
    if kind == "building" and r["sy"] >= 4.6:
        if real:
            building_real(m, r["x"], r["z"], r["sx"], r["sz"], r["sy"], r["col"], kind=("apartment", "office", "stone")[i % 3], seed=i)
        else:
            building(m, r["x"], r["z"], r["sx"], r["sz"], r["sy"], r["col"], roof=ROOFS[i % len(ROOFS)], seed=i, glass=g)
    elif kind == "old":
        house(m, r["x"], r["z"], r["sx"], r["sz"], r["sy"], r["col"], roof=OLD_ROOFS[i % 2], seed=i, old=True, real=real)
    else:
        house(m, r["x"], r["z"], r["sx"], r["sz"], r["sy"], r["col"], roof=ROOFS[i % len(ROOFS)], seed=i, real=real)


# ---- TOWN-007 段階 4: 目立つ物（質感の画像つき・別のメッシュ） -------------------------------------------
# オーナー（2026-11-25 20:30 JST）「おすすめですすめて」＝目立つ物だけ、色と質感の画像つきで作り直す。
# Roblox の SurfaceAppearance は頂点カラーを使わないので、色を画像（assets/textures/town/LandmarksV3・gen_landmark_textures.py）に
# 焼き、街のほかのメッシュとは別の 1 メッシュ（Landmark_Plaza）にまとめる。区画は assets/design/landmark_atlas.json
LM = json.load(open(os.path.normpath(os.path.join(ROOT, "..", "design", "landmark_atlas.json")), encoding="utf-8"))
LANDMARK_ACC = None  # run() が入れる
YAMAKASA_ACC = None  # run() が入れる（飾り山と舁き山だけ。行事の設定で見せる・かくすので、ほかの物と分ける＝Codex P2 2026-11-25）
LANDMARK2_ACC = None  # run() が入れる（TOWN-007 段階 4 の 7・9・10: 博多駅の正面・百道のドーム・太宰府。メッシュの数の上限 21）


def lm_rect(name, inset=2.0):
    """区画の UV の範囲 (u0, v0, u1, v1)。v は下が 0"""
    x0, y0, x1, y1 = LM["regions"][name]
    size, width = float(LM["size"]), float(LM.get("width", LM["size"]))
    return ((x0 + inset) / width, 1 - (y1 - inset) / size, (x1 - inset) / width, 1 - (y0 + inset) / size)


def lm_swatch(col):
    """無地の色見本のうち、いちばん近い色のまん中の UV。palette2（TOWN-014）は、同じ色を渡したときだけ使う（前からある物の色を変えない）"""
    key = [int(round(v)) for v in col]
    if key in LM.get("palette2", []):
        bx, by = LM["palette2_rect"][0], LM["palette2_rect"][1]
        c = LM["palette_cell"]
        return ((bx + (LM["palette2"].index(key) + 0.5) * c) / float(LM["width"]), 1 - (by + 0.5 * c) / float(LM["size"]))
    best = min(range(len(LM["palette"])), key=lambda i: sum((LM["palette"][i][k] - col[k]) ** 2 for k in range(3)))
    x0, y0, x1, y1 = LM["palette_rect"]
    cell = LM["palette_cell"]
    r, k = divmod(best, (x1 - x0) // cell)
    size, width = float(LM["size"]), float(LM.get("width", LM["size"]))
    return ((x0 + (k + 0.5) * cell) / width, 1 - (y0 + (r + 0.5) * cell) / size)


class BakedAcc(Acc):
    """色を画像に焼いた物をためる。質感の UV を渡さない面は、色見本の 1 点を指す（頂点カラーは白）"""

    def __init__(self, name):
        Acc.__init__(self, name)
        self.ao = False

    def poly(self, pts, col, out, smooth=False, uv=None):
        if uv is None or all(tuple(q) == tuple(WHITE_UV) for q in uv):
            uv = [lm_swatch(col)] * len(pts)
        Acc.poly(self, pts, (255, 255, 255), out, smooth, uv)


class KawaraAcc(BakedAcc):
    """BakedAcc に、瓦の色（ROOF_COLS）の上向きの面へ、瓦の絵を 1 枚引きのばして貼る働きを足したもの。
    hip_roof・gable など、前からある屋根の道具をそのまま使って、屋根にだけ質感を付けるため"""
    ROOF_COLS = ((70, 68, 76),)

    def poly(self, pts, col, out, smooth=False, uv=None):
        if uv is None and tuple(int(round(c)) for c in col) in self.ROOF_COLS and out[1] > 0.2 and len(pts) >= 3:
            uv = _kawara_fit(pts)
        BakedAcc.poly(self, pts, col, out, smooth, uv)


def _kawara_fit(pts):
    """面の平面に、瓦の区画を 1 枚貼る（横 = 水平・縦 = 坂の向き）"""
    P = [Vector(q) for q in pts]
    n = Vector((0, 0, 0))
    for k in range(len(P)):
        a, b = P[k], P[(k + 1) % len(P)]
        n += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
    if n.length < 1e-9:
        return None
    n.normalize()
    up = Vector((0, 1, 0))
    u = up.cross(n)
    if u.length < 1e-6:
        u = Vector((1, 0, 0))
    u.normalize()
    v = n.cross(u)
    us = [q.dot(u) for q in P]
    vs = [q.dot(v) for q in P]
    u0, v0, u1, v1 = lm_rect("kawara")
    du, dv = max(1e-6, max(us) - min(us)), max(1e-6, max(vs) - min(vs))
    return [(u0 + (u1 - u0) * (a - min(us)) / du, v0 + (v1 - v0) * (b - min(vs)) / dv) for a, b in zip(us, vs)]


def lm_station_front(m, fx, z0, z1):
    """博多駅の正面（西の面 x = fx・z0〜z1）: 1 階のガラスの入口（窓の絵）・大きなひさし（板の絵の小口）・ひさしの柱。
    2 階より上は、PLATEAU の建物のまま（夜の窓の灯りもそのまま）"""
    k = int((z1 - z0) / 6.0)
    w = (z1 - z0) / k
    for i in range(k):
        za, zb = z0 + i * w, z0 + (i + 1) * w
        lm_quad(m, (fx + 0.03, 0.3, zb), (fx + 0.03, 0.3, za), (fx + 0.03, 5.4, za), (fx + 0.03, 5.4, zb), "windows", (1, 0, 0))
    # ひさし（奥行き 3.5・厚み 0.35）。高さ 5.6: キャラクター（背の高さ 約 5）の頭がめりこまない高さ・時計（下のはし 約 6.6）より下
    x0, x1, y0, y1 = fx, fx + 3.5, 5.6, 5.95
    m.poly([(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], (160, 160, 164), (0, 1, 0))
    m.poly([(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)], (230, 230, 230), (0, -1, 0))
    for i in range(k):
        za, zb = z0 + i * w, z0 + (i + 1) * w
        lm_quad(m, (x1, y0, zb), (x1, y0, za), (x1, y1, za), (x1, y1, zb), "panel", (1, 0, 0), sub=(0.0, 1.0, 0.35, 0.65))
    for zz in (z0, z1):
        m.poly([(x0, y0, zz), (x1, y0, zz), (x1, y1, zz), (x0, y1, zz)], (230, 230, 230), (0, 0, 1 if zz == z1 else -1))
    for i in range(k + 1):
        cyl(m, x1 - 0.4, z0 + i * w, 0, 5.6, 0.22, (230, 230, 230), seg=8)


def lm_quad(m, a, b, c, d, region, out, sub=(0.0, 1.0, 0.0, 1.0), smooth=False, both=False):
    """質感つきの四角（a = 左下・b = 右下・c = 右上・d = 左上）。sub = 区画の中で使う範囲（横 0〜1・縦 0〜1。縦は下が 0）"""
    u0, v0, u1, v1 = lm_rect(region)
    s0, s1, t0, t1 = sub
    uv = [(u0 + (u1 - u0) * s0, v0 + (v1 - v0) * t0), (u0 + (u1 - u0) * s1, v0 + (v1 - v0) * t0),
          (u0 + (u1 - u0) * s1, v0 + (v1 - v0) * t1), (u0 + (u1 - u0) * s0, v0 + (v1 - v0) * t1)]
    m.poly([a, b, c, d], (255, 255, 255), out, smooth, uv=uv)
    if both:  # うらからも見える布
        m.poly([a, b, c, d], (255, 255, 255), (-out[0], -out[1], -out[2]), smooth, uv=uv)


def lm_ring(m, cx, cz, y0, y1, r0, r1, region, seg, repeat, sub_v=(0.0, 1.0), smooth=False):
    """つつ（円すい台）の側面に、区画の絵を巻く。repeat = 何面で絵の横 1 枚ぶんを使うか（1 なら 1 面に 1 枚）"""
    for i in range(seg):
        a0, a1 = 2 * math.pi * i / seg, 2 * math.pi * (i + 1) / seg
        p0, p1 = (math.cos(a0), math.sin(a0)), (math.cos(a1), math.sin(a1))
        k = i % repeat
        lm_quad(m, (cx + p0[0] * r0, y0, cz + p0[1] * r0), (cx + p1[0] * r0, y0, cz + p1[1] * r0),
                (cx + p1[0] * r1, y1, cz + p1[1] * r1), (cx + p0[0] * r1, y1, cz + p0[1] * r1),
                region, (p0[0] + p1[0], 0.2 if r0 > r1 else 0.0, p0[1] + p1[1]), sub=(k / repeat, (k + 1) / repeat, sub_v[0], sub_v[1]), smooth=smooth)


# ---- TOWN-014: 百道のドームと、となりの商業施設 --------------------------------------------------------------
# 形は、公開されている写真と PLATEAU（福岡市 2024 年度）の高さ（ドーム 84.8 m・商業施設 31.2 m）を見て、自分で作り直したもの。
# 名前・ロゴ・店の看板は入れない。当たりは FukuokaAreas の bayDome・bayMall（同じ数字。変えるときは両方）
DOME = {"x": 169.0, "z": 34.0, "r": 14.0, "deck_r": 19.0, "deck_h": 2.4, "eave": 9.0, "top": 14.6, "front": 212.0,
        "front_half": 32.0, "front_out": 1.0, "stair_w": 8.0, "stair_r": 25.4}
MALL = {"x0": 144.0, "x1": 170.5, "z0": 59.0, "z1": 65.0, "corner": 5.5, "out": 0.6, "terrace_x0": 149.5, "terrace_z0": 54.4,
        "deck_h": 2.4, "band0": 4.3, "band1": 5.1, "roof": 7.4, "peak": 10.4, "bridge_x0": 160.0, "bridge_x1": 170.5, "stair_x0": 143.6}
C_WALL, C_SEAM, C_LEDGE, C_DECK, C_FRAME, C_FIN, C_RIBBON, C_BAND, C_ROOF, C_BROWN, C_CONC, C_EDGE = [tuple(c) for c in LM["palette2"]]


def bx(m, x0, x1, y0, y1, z0, z1, col, faces="xXzZY"):
    """要る面だけの箱（x = -x の面・X = +x・z = -z・Z = +z・Y = 上・y = 下）"""
    F = {"x": ([(x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0)], (-1, 0, 0)), "X": ([(x1, y0, z0), (x1, y0, z1), (x1, y1, z1), (x1, y1, z0)], (1, 0, 0)),
         "z": ([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)], (0, 0, -1)), "Z": ([(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], (0, 0, 1)),
         "Y": ([(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], (0, 1, 0)), "y": ([(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)], (0, -1, 0))}
    for f in faces:
        m.poly(F[f][0], col, F[f][1])


def night_quad(pts, out, k=1.0):
    if NIGHT_ACC is not None:
        NIGHT_ACC.poly(pts, shade((255, 255, 255), k), out)


def lm_dome(m):
    """ドーム: 駐車場のデッキ・うす茶の壁（上に窓の列）・3 階の正面・うすい色の縁・3 枚が重なる茶色い金属の屋根・大階段。屋根は開かない"""
    D = DOME
    cx, cz, R, DK, H, EV = D["x"], D["z"], D["r"], D["deck_r"], D["deck_h"], D["eave"]
    SEG = 48

    def pt(r, deg, y):
        a = math.radians(deg)
        return (cx + r * math.cos(a), y, cz + r * math.sin(a))

    def outw(deg, dy=0.0):
        a = math.radians(deg)
        return (math.cos(a), dy, math.sin(a))

    def ring_flat(r0, r1, y, col, up=1):
        for i in range(SEG):
            a, b = 360.0 * i / SEG, 360.0 * (i + 1) / SEG
            m.poly([pt(r0, a, y), pt(r1, a, y), pt(r1, b, y), pt(r0, b, y)], col, (0, up, 0))

    def ring_wall(r0, y0, r1, y1, col, inward=False):
        for i in range(SEG):
            a, b = 360.0 * i / SEG, 360.0 * (i + 1) / SEG
            o = outw((a + b) / 2, 0.2 if r1 < r0 else 0.0)
            m.poly([pt(r0, a, y0), pt(r0, b, y0), pt(r1, b, y1), pt(r1, a, y1)], col, (-o[0], o[1], -o[2]) if inward else o, True)

    # デッキ（横に駐車場のすき間の絵・上の面・外の明るいふち）
    lm_ring(m, cx, cz, 0.0, H - 0.3, DK, DK, "deckside", SEG, 4, smooth=True)
    ring_wall(DK + 0.12, H - 0.3, DK + 0.12, H, C_LEDGE)
    ring_flat(DK - 0.5, DK + 0.12, H, C_LEDGE)
    ring_flat(R, DK - 0.5, H - 0.01, C_DECK)
    # 壁（上の窓の列が 1 本の帯に見える）・壁と屋根の間のうすい色の縁
    lm_ring(m, cx, cz, H, EV - 0.35, R, R, "domewall", SEG, 6, smooth=True)
    ring_flat(R, R + 0.45, EV - 0.35, C_SEAM, -1)
    ring_wall(R + 0.45, EV - 0.35, R + 0.45, EV + 0.1, C_LEDGE)
    ring_wall(R + 0.45, EV + 0.1, R - 0.7, EV + 0.4, C_LEDGE)
    # 屋根: 3 枚（120 度ずつ）。つなぎ目を曲げ、1 枚ずつ高さを変えて重ね、段差の面を暗い色にする（遠くからも 3 枚と分かるように）
    RR, lifts = R - 0.7, (0.0, 0.42, 0.84)
    base_y = EV + 0.3
    h = D["top"] - base_y - lifts[2]
    rad = (RR * RR + h * h) / (2 * h)
    NA, NR = 14, 6

    def roof_pt(t, ang, lift, r_add=0.0):
        r = RR * t
        y = base_y + lift + h - (rad - math.sqrt(max(0.0, rad * rad - r * r)))
        a = math.radians(ang + 30.0 * math.sin(math.pi * t))
        return (cx + (r + r_add) * math.cos(a), y, cz + (r + r_add) * math.sin(a))

    for q in range(3):
        a0, lift = D["front"] + 60.0 + 120.0 * q, lifts[q]
        for j in range(NR):
            t0, t1 = j / NR, (j + 1) / NR
            for i in range(NA):
                b0, b1 = a0 + 120.0 * i / NA, a0 + 120.0 * (i + 1) / NA
                P = [roof_pt(t1, b0, lift), roof_pt(t1, b1, lift), roof_pt(t0, b1, lift), roof_pt(t0, b0, lift)]
                o = (P[0][0] - cx, 14.0, P[0][2] - cz)
                if j == 0:  # まん中は三角形
                    u0, v0, u1, v1 = lm_rect("titan")
                    m.poly(P[:3], (255, 255, 255), o, True, uv=[(u0, v0), (u0 + (u1 - u0) / 4, v0), (u0 + (u1 - u0) / 8, v0 + (v1 - v0) / 4)])
                else:
                    lm_quad(m, P[0], P[1], P[2], P[3], "titan", o, sub=((i % 4) / 4.0, (i % 4 + 1) / 4.0, ((NR - 1 - j) % 4) / 4.0, ((NR - 1 - j) % 4 + 1) / 4.0), smooth=True)
        # 板の外のはし（縁まで下りる面）
        for i in range(NA):
            b0, b1 = a0 + 120.0 * i / NA, a0 + 120.0 * (i + 1) / NA
            A, B = roof_pt(1.0, b0, lift), roof_pt(1.0, b1, lift)
            m.poly([(A[0], EV + 0.3, A[2]), (B[0], EV + 0.3, B[2]), B, A], C_BROWN, (A[0] - cx, 0, A[2] - cz), True)
    for q in range(3):
        # つなぎ目: q の板の始まりと、前の板の終わり。高いほうの板のふちに、明るい細い帯をのせる
        ang = D["front"] + 60.0 + 120.0 * q
        la, lb = lifts[q], lifts[(q + 2) % 3]
        lo, hi, side = min(la, lb), max(la, lb), (1 if la < lb else -1)
        for j in range(NR):
            t0, t1 = j / NR, (j + 1) / NR
            P0, P1, Q0, Q1 = roof_pt(t0, ang, lo), roof_pt(t1, ang, lo), roof_pt(t0, ang, hi), roof_pt(t1, ang, hi)
            am = math.radians(ang + 30.0 * math.sin(math.pi * (t0 + t1) / 2))
            m.poly([P0, P1, Q1, Q0], C_SEAM, (-math.sin(am) * side, 0, math.cos(am) * side))
            if j >= 1:
                w0, w1 = math.degrees(0.4 / (RR * t0)), math.degrees(0.4 / (RR * t1))
                E = [roof_pt(t0, ang, hi + 0.06), roof_pt(t1, ang, hi + 0.06), roof_pt(t1, ang - side * w1, hi + 0.06), roof_pt(t0, ang - side * w0, hi + 0.06)]
                m.poly(E, C_LEDGE, (0, 1, 0))
    for deg in (20, 140, 260):  # 縁の上の細い避雷針
        P = pt(R - 0.2, deg, EV + 0.3)
        rod(m, P, (P[0], P[1] + 1.8, P[2]), 0.05, C_FIN, seg=3)
    # 正面（3 階・うすい色の床と柱・青いガラス。戸は作らない）
    BAYS, fh = 10, 1.35  # 上のはし 6.45。壁の窓の列（約 6.6〜8.1）をかくさない
    fr, f0, fa = R + D["front_out"], D["front"] - D["front_half"], 2 * D["front_half"] / 10
    for b in range(BAYS):
        a, c = f0 + fa * b, f0 + fa * (b + 1)
        o = outw((a + c) / 2)
        for f in range(3):
            y0, y1 = H + fh * f, H + fh * (f + 1)
            g = R + 0.35
            A, B = pt(g, a, y0), pt(g, c, y0)
            # 外から見て左右が逆でもよい絵（窓わく）
            lm_quad(m, A, B, (B[0], y1, B[2]), (A[0], y1, A[2]), "balcony", o, sub=((b % 8) / 8.0, (b % 8 + 1) / 8.0, f / 3.0, (f + 1) / 3.0))
            n0, n1 = pt(g + 0.06, a + 0.6, y0 + 0.28), pt(g + 0.06, c - 0.6, y0 + 0.28)
            night_quad([n0, n1, (n1[0], y1 - 0.36, n1[2]), (n0[0], y1 - 0.36, n0[2])], o, (1.0, 0.86, 0.94)[(b * 2 + f) % 3])
            # 床の板（上・前・下）
            yt, yb = y1, y1 - 0.22
            m.poly([pt(fr, a, yb), pt(fr, c, yb), pt(fr, c, yt), pt(fr, a, yt)], C_FRAME, o)
            m.poly([pt(R, a, yt), pt(fr, a, yt), pt(fr, c, yt), pt(R, c, yt)], C_FRAME, (0, 1, 0))
            m.poly([pt(g, a, yb), pt(fr, a, yb), pt(fr, c, yb), pt(g, c, yb)], C_LEDGE, (0, -1, 0))
    for b in range(BAYS + 1):
        a = f0 + fa * b
        wd = math.degrees(0.13 / fr)
        y1 = H + fh * 3
        m.poly([pt(fr + 0.04, a - wd, H), pt(fr + 0.04, a + wd, H), pt(fr + 0.04, a + wd, y1), pt(fr + 0.04, a - wd, y1)], C_FRAME, outw(a))
        for sgn in (-1, 1):
            t_ = math.radians(a)
            m.poly([pt(fr + 0.04, a + sgn * wd, H), pt(R, a + sgn * wd, H), pt(R, a + sgn * wd, y1), pt(fr + 0.04, a + sgn * wd, y1)], C_FRAME,
                   (-math.sin(t_) * sgn, 0, math.cos(t_) * sgn))
    # 大階段（正面の向き。デッキのふち → 地面）
    fa_, N = math.radians(D["front"]), 8
    ux, uz, vx, vz = math.cos(fa_), math.sin(fa_), -math.sin(fa_), math.cos(fa_)
    hw, r_in, r_out = D["stair_w"] / 2, DK - 0.5, D["stair_r"]

    def sp(r, v, y):
        return (cx + ux * r + vx * v, y, cz + uz * r + vz * v)
    for k in range(N):
        ra, rb = r_in + (r_out - r_in) * k / N, r_in + (r_out - r_in) * (k + 1) / N
        yt = H - H * (k + 0.5) / N  # 当たりの坂を上下に半分ずつはさむ（差は最大 0.15）
        yn = max(0.0, yt - H / N)
        m.poly([sp(ra, -hw, yt), sp(ra, hw, yt), sp(rb, hw, yt), sp(rb, -hw, yt)], C_LEDGE if k % 2 else C_DECK, (0, 1, 0))
        m.poly([sp(rb, -hw, yn), sp(rb, hw, yn), sp(rb, hw, yt), sp(rb, -hw, yt)], C_CONC, (ux, 0, uz))
        for sgn in (-1, 1):
            m.poly([sp(ra, sgn * hw, 0), sp(rb, sgn * hw, 0), sp(rb, sgn * hw, yt), sp(ra, sgn * hw, yt)], C_CONC, (vx * sgn, 0, vz * sgn))


def mall_path():
    """商業施設の正面の線（東のはし → 北の面 → 丸い角 → 西の面）。[(x, z, 外向き x, 外向き z, 長さ)]"""
    M = MALL
    c, pts = M["corner"], []
    ccx, ccz = M["x0"] + c, M["z0"] + c
    n = 14
    for i in range(n + 1):
        pts.append((M["x1"] + (ccx - M["x1"]) * i / n, M["z0"], 0.0, -1.0))
    for i in range(1, 9):
        a = math.radians(-90 - 90 * i / 8)
        pts.append((ccx + c * math.cos(a), ccz + c * math.sin(a), math.cos(a), math.sin(a)))
    pts.append((M["x0"], M["z1"], -1.0, 0.0))
    out, total = [], 0.0
    for i, q in enumerate(pts):
        if i:
            total += math.hypot(q[0] - pts[i - 1][0], q[1] - pts[i - 1][1])
        out.append(q + (total,))
    return out


def lm_mall(m):
    """となりの商業施設: 丸い角・たての細い板が弓のように上がる正面・太い波の帯・白い帯・くもりガラス・テラスと、ドームのデッキへの橋。中には入れない"""
    M = MALL
    P = mall_path()
    total = P[-1][4]
    peak_s = next(q[4] for q in P if q[0] < M["terrace_x0"] - 0.2) + 1.5  # 弓のいちばん高い所 = 丸い角

    def top_at(s_):
        w = 21.0 if s_ < peak_s else total - peak_s  # 西のはしで、ちょうど帯の高さまで下りる
        u = min(1.0, abs(s_ - peak_s) / w)
        return M["band1"] + (M["peak"] - M["band1"]) * (0.5 + 0.5 * math.cos(math.pi * u))

    def at(q, d, y):
        return (q[0] + q[2] * d, y, q[1] + q[3] * d)

    for i in range(len(P) - 1):
        A, B = P[i], P[i + 1]
        o = (A[2] + B[2], 0, A[3] + B[3])
        u0, u1 = (i % 4) / 4.0, (i % 4 + 1) / 4.0
        on_terrace = A[0] > M["terrace_x0"] + 0.01
        # くもりガラス（角は地面から・テラスの上は 2 階から）
        gy0 = M["deck_h"] if on_terrace else 0.0
        lm_quad(m, at(A, 0.5, gy0), at(B, 0.5, gy0), at(B, 0.5, M["band0"]), at(A, 0.5, M["band0"]), "mallglass", o, sub=(u0, u1, 0.0, 1.0), smooth=True)
        if i % 4 != 2:  # 夜の灯りは 1 枚ずつ分ける（ひとつづきの光る壁に見えないように）
            def mix_pt(t_, y):
                return tuple(a_ + (b_ - a_) * t_ for a_, b_ in zip(at(A, 0.56, y), at(B, 0.56, y)))
            ny0, ny1 = gy0 + 0.35, M["band0"] - (0.35 if on_terrace else 1.1)
            night_quad([mix_pt(0.16, ny0), mix_pt(0.84, ny0), mix_pt(0.84, ny1), mix_pt(0.16, ny1)], o, 0.9)
        # 白い帯（文字なし）
        m.poly([at(A, M["out"], M["band0"]), at(B, M["out"], M["band0"]), at(B, M["out"], M["band1"]), at(A, M["out"], M["band1"])], C_BAND, o, True)
        m.poly([at(A, 0.0, M["band1"]), at(B, 0.0, M["band1"]), at(B, M["out"], M["band1"]), at(A, M["out"], M["band1"])], C_BAND, (0, 1, 0))
        m.poly([at(A, 0.5, M["band0"]), at(B, 0.5, M["band0"]), at(B, M["out"], M["band0"]), at(A, M["out"], M["band0"])], C_BAND, (0, -1, 0))
        # 帯の上の壁
        lm_quad(m, at(A, 0, M["band1"]), at(B, 0, M["band1"]), at(B, 0, M["roof"]), at(A, 0, M["roof"]), "mallwall", o, sub=(u0, u1, 0.0, 0.75), smooth=True)
        # たての板の面（絵 1 枚）。上のふちが弓の形。うらからも見える（屋根より高い所）
        ta, tb = top_at(A[4]), top_at(B[4])
        if max(ta, tb) > M["band1"] + 0.15:
            full = M["peak"] - M["band1"]
            x0_, v0_, x1_, v1_ = lm_rect("fins")
            uv = [(x0_ + (x1_ - x0_) * u0, v0_), (x0_ + (x1_ - x0_) * u1, v0_), (x0_ + (x1_ - x0_) * u1, v0_ + (v1_ - v0_) * (tb - M["band1"]) / full),
                  (x0_ + (x1_ - x0_) * u0, v0_ + (v1_ - v0_) * (ta - M["band1"]) / full)]
            face = [at(A, 0.4, M["band1"]), at(B, 0.4, M["band1"]), at(B, 0.4, tb), at(A, 0.4, ta)]
            m.poly(face, (255, 255, 255), o, True, uv=uv)
            m.poly(face, (255, 255, 255), (-o[0], 0, -o[2]), True, uv=uv)
            # 弓の上のふち（太め・夜に光る）
            e0, e1 = 0.3, 0.62
            m.poly([at(A, e1, ta - 0.3), at(B, e1, tb - 0.3), at(B, e1, tb + 0.15), at(A, e1, ta + 0.15)], C_EDGE, o, True)
            m.poly([at(A, e0, ta + 0.15), at(B, e0, tb + 0.15), at(B, e1, tb + 0.15), at(A, e1, ta + 0.15)], C_EDGE, (0, 1, 0))
            m.poly([at(A, e0, ta - 0.3), at(B, e0, tb - 0.3), at(B, e0, tb + 0.15), at(A, e0, ta + 0.15)], C_EDGE, (-o[0], 0, -o[2]), True)
            night_quad([at(A, e1 + 0.05, ta - 0.22), at(B, e1 + 0.05, tb - 0.22), at(B, e1 + 0.05, tb + 0.08), at(A, e1 + 0.05, ta + 0.08)], o)
            # 太い波の帯 2 本
            for (f_, ph) in ((0.3, 0.0), (0.62, 2.2)):
                def yy(s_, t_):
                    hh = t_ - M["band1"]
                    return M["band1"] + hh * (f_ + 0.14 * math.sin(s_ * 0.34 + ph))
                ya, yb = yy(A[4], ta), yy(B[4], tb)
                if min(ta, tb) - M["band1"] > 1.2:
                    m.poly([at(A, 0.6, ya), at(B, 0.6, yb), at(B, 0.6, yb + 0.42), at(A, 0.6, ya + 0.42)], C_RIBBON if f_ < 0.5 else C_BAND, o, True)
                    m.poly([at(A, 0.4, ya + 0.42), at(B, 0.4, yb + 0.42), at(B, 0.6, yb + 0.42), at(A, 0.6, ya + 0.42)], C_FIN, (0, 1, 0))
    # 板の線を 1 本ずつ立体にするのは、広い間をあけた太い柱だけ（スマホでちらつかないように）
    for k, q in enumerate(P):
        t_ = top_at(q[4])
        if t_ > M["band1"] + 1.5 and k % 2 == 0:
            tx, tz = -q[3] * 0.11, q[2] * 0.11
            a_, b_ = at(q, 0.58, M["band1"]), at(q, 0.58, t_ - 0.2)
            m.poly([(a_[0] - tx, a_[1], a_[2] - tz), (a_[0] + tx, a_[1], a_[2] + tz), (b_[0] + tx, b_[1], b_[2] + tz), (b_[0] - tx, b_[1], b_[2] - tz)], C_FIN, (q[2], 0, q[3]))
    # 東と南の壁・西のはしのふた（ガラスと帯の厚みのすき間をふさぐ）
    x0, x1, z0, z1, rf = M["x0"], M["x1"], M["z0"], M["z1"], M["roof"]
    m.poly([(x0 - 0.5, 0, z1), (x0, 0, z1), (x0, M["band0"], z1), (x0 - 0.5, M["band0"], z1)], C_CONC, (0, 0, 1))
    m.poly([(x0 - M["out"], M["band0"], z1), (x0, M["band0"], z1), (x0, M["band1"], z1), (x0 - M["out"], M["band1"], z1)], C_BAND, (0, 0, 1))
    n = 4
    for i in range(n):
        a, b = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
        lm_quad(m, (a, 0, z1), (b, 0, z1), (b, rf, z1), (a, rf, z1), "mallwall", (0, 0, 1))
    lm_quad(m, (x1, 0, z0 - M["out"]), (x1, 0, z1), (x1, rf, z1), (x1, rf, z0 - M["out"]), "mallwall", (1, 0, 0))
    # 屋根（平ら）と、屋上の箱（機械室・駐車場の上がり口）
    m.poly([(q[0], rf, q[1]) for q in P if q[0] < x1 + 0.01] + [(x1, rf, z1)], C_ROOF, (0, 1, 0))
    for (a, b, c, d, hh) in ((160, 165, 60.2, 63.4, 1.1), (167, 169.6, 60.4, 63.8, 0.8), (153.5, 156.5, 61.4, 63.6, 0.7)):
        bx(m, a, b, rf, rf + hh, c, d, C_CONC)
    # テラス（2 階の高さ・前の面は 1 階のくもりガラス）とふち
    tx0, tz0, th = M["terrace_x0"], M["terrace_z0"], M["deck_h"]
    tz1 = z0 - 0.5
    n = 6
    for i in range(n):
        a, b = tx0 + (x1 - tx0) * i / n, tx0 + (x1 - tx0) * (i + 1) / n
        lm_quad(m, (a, 0, tz0), (b, 0, tz0), (b, th - 0.35, tz0), (a, th - 0.35, tz0), "mallglass", (0, 0, -1))
        if not (a < M["bridge_x1"] and b > M["bridge_x0"]):
            night_quad([(a + 0.2, 0.25, tz0 - 0.06), (b - 0.2, 0.25, tz0 - 0.06), (b - 0.2, th - 0.5, tz0 - 0.06), (a + 0.2, th - 0.5, tz0 - 0.06)], (0, 0, -1), 0.92)
    bx(m, tx0, x1, th - 0.35, th, tz0 - 0.08, tz1, C_BAND, "zX")
    m.poly([(tx0, th, tz0 - 0.08), (x1, th, tz0 - 0.08), (x1, th, tz1), (tx0, th, tz1)], C_DECK, (0, 1, 0))
    m.poly([(x1, 0, tz0), (x1, 0, z0), (x1, th, z0), (x1, th, tz0)], C_CONC, (1, 0, 0))
    m.poly([(tx0, 0, tz0), (tx0, 0, tz1), (tx0, th, tz1), (tx0, th, tz0)], C_CONC, (-1, 0, 0))
    # ドームのデッキへの橋（平ら・横は駐車場のすき間の絵）
    D = DOME
    ba, bb = M["bridge_x0"], M["bridge_x1"]

    def edge_z(x):
        return D["z"] + math.sqrt(D["deck_r"] ** 2 - (x - D["x"]) ** 2) - 0.2
    xs = [ba + (bb - ba) * k / 4 for k in range(5)]
    for k in range(4):
        m.poly([(xs[k], th + 0.01, edge_z(xs[k])), (xs[k + 1], th + 0.01, edge_z(xs[k + 1])), (xs[k + 1], th + 0.01, tz0), (xs[k], th + 0.01, tz0)], C_DECK, (0, 1, 0))
    for (x, o) in ((ba, -1), (bb, 1)):
        za = edge_z(x)
        lm_quad(m, (x, 0, za), (x, 0, tz0), (x, th - 0.3, tz0), (x, th - 0.3, za), "deckside", (o, 0, 0), sub=(0.0, 0.5, 0.0, 1.0))
        m.poly([(x, th - 0.3, za), (x, th - 0.3, tz0), (x, th + 0.01, tz0), (x, th + 0.01, za)], C_LEDGE, (o, 0, 0))
    # テラスから地面への階段（西のはし）
    N, sx0 = 8, M["stair_x0"]
    for k in range(N):
        xa, xb = tx0 + (sx0 - tx0) * k / N, tx0 + (sx0 - tx0) * (k + 1) / N
        yt = th - th * (k + 0.5) / N
        yn = max(0.0, yt - th / N)
        m.poly([(xa, yt, tz0), (xb, yt, tz0), (xb, yt, tz1), (xa, yt, tz1)], C_LEDGE if k % 2 else C_DECK, (0, 1, 0))
        m.poly([(xb, yn, tz0), (xb, yn, tz1), (xb, yt, tz1), (xb, yt, tz0)], C_CONC, (-1, 0, 0))
        for (z_, o) in ((tz0, -1), (tz1, 1)):
            m.poly([(xa, 0, z_), (xb, 0, z_), (xb, yt, z_), (xa, yt, z_)], C_CONC, (0, 0, o))


def lm_tower(m, x, z):
    """港の赤いタワー（石の土台・鉄骨の格子・白い輪・窓のある展望台・アンテナ）。実物を見て、自分で簡単な形に作り直したもの"""
    lm_ring(m, x, z, 0, 1, 3.2, 3.2, "stonebase", 16, 4, smooth=True)
    m.poly([(x + math.cos(2 * math.pi * i / 16) * 3.2, 1, z + math.sin(2 * math.pi * i / 16) * 3.2) for i in range(16)], STONE, (0, 1, 0))
    # 鉄骨の柱（12 角・上へ細くなる）。2.5 studs ごとの段に、すじかいの絵を 1 面 1 枚ずつ
    bands = 6
    for j in range(bands):
        y0, y1 = 1 + 15.0 * j / bands, 1 + 15.0 * (j + 1) / bands
        r0, r1 = 1.9 - 0.85 * j / bands, 1.9 - 0.85 * (j + 1) / bands
        lm_ring(m, x, z, y0, y1, r0, r1, "lattice", 12, 1)
    for y in (4, 7, 10, 13):
        r = 1.9 - (y - 1) / 15 * 0.85 + 0.12
        cyl(m, x, z, y, y + 0.25, r, (250, 246, 240), seg=12, bottom=True)
    frustum(m, x, z, 16, 16.5, 1.1, 2.6, (250, 246, 240), seg=16, cap=False)
    lm_ring(m, x, z, 16.5, 16.9, 2.6, 2.6, "panel", 16, 4, smooth=True)
    lm_ring(m, x, z, 16.9, 17.8, 2.6, 2.6, "windows", 16, 4, smooth=True)
    lm_ring(m, x, z, 17.8, 18.2, 2.6, 2.6, "panel", 16, 4, smooth=True)
    # 展望台の外の手すり（細い輪）
    cyl(m, x, z, 16.5, 16.58, 2.85, (230, 230, 230), seg=16, bottom=True)
    frustum(m, x, z, 18.2, 19.2, 2.6, 1.2, RED, seg=16)
    cyl(m, x, z, 19.2, 23.5, 0.14, (230, 230, 230), seg=6)
    sphere(m, x, 23.6, z, 0.3, 0.3, 0.3, (232, 64, 50), seg=6, rings=3)


def lm_yatai(m, x, z):
    """屋台（木の板の台・布の屋根・のれん・紙のちょうちん・いす・車輪）。文字は Luau の看板。のれんは無地の帯だけ"""
    # 台（4 面に板の絵・上は木の色）
    x0, x1, y0, y1, z0, z1 = x - 2, x + 2, 0.35, 1.5, z - 1, z + 1
    lm_quad(m, (x1, y0, z0), (x0, y0, z0), (x0, y1, z0), (x1, y1, z0), "planks", (0, 0, -1))
    lm_quad(m, (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1), "planks", (0, 0, 1))
    lm_quad(m, (x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0), "planks", (-1, 0, 0), sub=(0.0, 0.5, 0.0, 1.0))
    lm_quad(m, (x1, y0, z1), (x1, y0, z0), (x1, y1, z0), (x1, y1, z1), "planks", (1, 0, 0), sub=(0.5, 1.0, 0.0, 1.0))
    m.poly([(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], (196, 160, 120), (0, 1, 0))
    for sx in (-1.6, 1.6):
        sphere(m, x + sx, 0.4, z + 1.02, 0.4, 0.4, 0.12, (60, 50, 44), seg=8, rings=3)
    for sx in (-1.95, 1.95):
        for sz in (-0.9, 0.9):
            cbox(m, x + sx, z + sz, 0.14, 0.14, 1.5, 3.4, WOOD)
    # 屋根（布・棟は x の向き）。幅 5.2・奥行き 3.4・高さ 0.7（前の形と同じ外わく）
    ry, hw, hd, rh = 3.35, 2.6, 1.7, 0.7
    for side in (-1, 1):
        a, b = (x - hw, ry, z + side * hd), (x + hw, ry, z + side * hd)
        c, d = (x + hw, ry + rh, z), (x - hw, ry + rh, z)
        lm_quad(m, a, b, c, d, "canvas", (0, 0.6, side))
        m.poly([(a[0], a[1] - 0.12, a[2]), (b[0], b[1] - 0.12, b[2]), (c[0], c[1] - 0.12, c[2]), (d[0], d[1] - 0.12, d[2])], (144, 49, 42), (0, -1, 0))
        m.poly([a, b, (b[0], b[1] - 0.12, b[2]), (a[0], a[1] - 0.12, a[2])], (175, 60, 51), (0, 0, side))
    for end in (-1, 1):
        m.poly([(x + end * hw * 0.96, ry - 0.12, z - hd * 0.92), (x + end * hw * 0.96, ry + rh * 0.96 - 0.12, z), (x + end * hw * 0.96, ry - 0.12, z + hd * 0.92)], (206, 70, 60), (end, 0, 0))
    # のれん（客の側 = z の小さい側。4 枚・すき間あり・うらからも見える）
    for i in range(4):
        nx0 = x - 1.9 + i * 0.96
        lm_quad(m, (nx0 + 0.9, 2.5, z - 1.06), (nx0, 2.5, z - 1.06), (nx0, 3.32, z - 1.06), (nx0 + 0.9, 3.32, z - 1.06), "noren", (0, 0, -1), both=True)
    for i in range(3):
        cyl(m, x - 1.3 + i * 1.3, z - 2.0, 0, 0.75, 0.32, (120, 86, 60), seg=7, top=(196, 160, 120))
    # ちょうちん（紙の絵を 1 周に 1 枚）
    cx, cy, cz, rx, ry2 = x + 2.9, 2.6, z - 1.4, 0.45, 0.55
    seg, rings = 10, 5
    u0, v0, u1, v1 = lm_rect("lantern")
    for j in range(rings):
        la0, la1 = -math.pi / 2 * 0.86 + math.pi * 0.86 * j / rings, -math.pi / 2 * 0.86 + math.pi * 0.86 * (j + 1) / rings
        for i in range(seg):
            lo0, lo1 = 2 * math.pi * i / seg, 2 * math.pi * (i + 1) / seg

            def P(la, lo):
                return (cx + rx * math.cos(la) * math.cos(lo), cy + ry2 * math.sin(la), cz + rx * math.cos(la) * math.sin(lo))
            uv = [(u0 + (u1 - u0) * i / seg, v0 + (v1 - v0) * j / rings), (u0 + (u1 - u0) * (i + 1) / seg, v0 + (v1 - v0) * j / rings),
                  (u0 + (u1 - u0) * (i + 1) / seg, v0 + (v1 - v0) * (j + 1) / rings), (u0 + (u1 - u0) * i / seg, v0 + (v1 - v0) * (j + 1) / rings)]
            mid = (math.cos((lo0 + lo1) / 2), math.sin((la0 + la1) / 2), math.sin((lo0 + lo1) / 2))
            m.poly([P(la0, lo0), P(la0, lo1), P(la1, lo1), P(la1, lo0)], (255, 255, 255), mid, True, uv=uv)
    cyl(m, cx, cz, 3.1, 3.25, 0.2, (40, 40, 44), seg=6, bottom=True)
    cyl(m, cx, cz, 2.0, 2.1, 0.2, (40, 40, 44), seg=6, bottom=True)


def lm_box(m, x0, x1, y0, y1, z0, z1, region, top=None):
    """質感つきの箱（4 つの側面に、区画の絵を 1 枚ずつ）。top = 上の面の色（None なら上の面なし）"""
    lm_quad(m, (x1, y0, z0), (x0, y0, z0), (x0, y1, z0), (x1, y1, z0), region, (0, 0, -1))
    lm_quad(m, (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1), region, (0, 0, 1))
    lm_quad(m, (x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0), region, (-1, 0, 0))
    lm_quad(m, (x1, y0, z1), (x1, y0, z0), (x1, y1, z0), (x1, y1, z1), region, (1, 0, 0))
    if top is not None:
        m.poly([(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], top, (0, 1, 0))


def lm_eave(m, cx, cz, y, half_in, half_out, h, col, under):
    """段のひさし（下が広く、上へすぼまる 4 面）。下の面は under の色"""
    for (dx, dz) in ((0, -1), (1, 0), (0, 1), (-1, 0)):
        px, pz = -dz, dx  # ひさしの辺の向き
        a = (cx + dx * half_out + px * half_out, y, cz + dz * half_out + pz * half_out)
        b = (cx + dx * half_out - px * half_out, y, cz + dz * half_out - pz * half_out)
        c = (cx + dx * half_in - px * half_in, y + h, cz + dz * half_in - pz * half_in)
        d = (cx + dx * half_in + px * half_in, y + h, cz + dz * half_in + pz * half_in)
        m.poly([a, b, c, d], col, (dx, 0.8, dz))
    m.poly([(cx - half_out, y, cz - half_out), (cx + half_out, y, cz - half_out), (cx + half_out, y, cz + half_out), (cx - half_out, y, cz + half_out)], under, (0, -1, 0))


LM_GOLD = (226, 184, 80)
LM_PINE = (60, 128, 78)


def lm_kazariyama(m, cx, cz):
    """飾り山（かざりやま）: 高い山。木の台と丸太・にしきの布の段 4 つ・段ごとのひさしと金のふち・波の板・松・雲の玉・金の玉。
    実物を見て、自分で簡単な形に作り直したもの。人形・面・流（ながれ）の名前・紋は作らない。外わくは Luau の当たり（半分 2.7・高さ 15）の中"""
    for sx in (-2.1, 2.1):
        for sz in (-2.1, 2.1):
            cbox(m, cx + sx, cz + sz, 0.5, 0.5, 0, 1.2, WOOD)
    for i in range(4):
        x = cx - 2.0 + i * (4.0 / 3)
        rod(m, (x, 1.0, cz - 4.75), (x, 1.0, cz + 4.75), 0.21, (128, 94, 65), seg=8)
    lm_box(m, cx - 2.6, cx + 2.6, 1.2, 2.0, cz - 2.6, cz + 2.6, "planks", top=(196, 160, 120))
    tiers = ((2.0, 4.8, 2.3, "brocade_red"), (5.1, 7.7, 1.9, "brocade_purple"), (8.0, 10.3, 1.5, "brocade_blue"), (10.6, 12.4, 1.1, "brocade_red"))
    deco = ((250, 250, 250), (120, 190, 226), LM_PINE, LM_GOLD)
    for i, (y0, y1, half, region) in enumerate(tiers):
        lm_box(m, cx - half, cx + half, y0, y1, cz - half, cz + half, region)
        # 波の板（前と後ろ・段の下 3 分の 1）
        for side in (-1, 1):
            zz = cz + side * (half + 0.04)
            lm_quad(m, (cx - half * 0.86 * side, y0 + 0.05, zz), (cx + half * 0.86 * side, y0 + 0.05, zz),
                    (cx + half * 0.86 * side, y0 + 0.05 + (y1 - y0) * 0.36, zz), (cx - half * 0.86 * side, y0 + 0.05 + (y1 - y0) * 0.36, zz), "wave", (0, 0, side))
        lm_eave(m, cx, cz, y1, half - 0.1, half + 0.4, 0.3, (70, 68, 76), (144, 49, 42))
        box(m, cx - half - 0.42, cx + half + 0.42, y1 - 0.06, y1 + 0.02, cz - half - 0.42, cz + half + 0.42, LM_GOLD if i % 2 else (250, 246, 240), bottom=True)
        for j, (sx, sz) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
            d = (1.5 - (i + 1) * 0.18) / 2
            sphere(m, cx + sx * half, y0 + (y1 - y0) * (0.45 + 0.1 * j), cz + sz * half, d, d * 0.8, d, deco[(i + j + 2) % 4], seg=8, rings=5,
                   jitter=0.1 if deco[(i + j + 2) % 4] == LM_PINE else 0.0, seed=i * 4 + j)
    cyl(m, cx, cz, 12.7, 14.4, 0.15, LM_GOLD, seg=8)
    sphere(m, cx, 14.8, cz, 0.5, 0.5, 0.5, LM_GOLD, seg=10, rings=6)


def lm_kakiyama(m, cx, cz):
    """舁き山（かきやま）: 低い山。木の台と丸太 6 本・にしきの布の箱・白いふち・松・金の玉。外わくは Luau の当たり（半分 1.7・高さ 5.4）の中"""
    for sx in (-1.3, 1.3):
        for sz in (-1.3, 1.3):
            cbox(m, cx + sx, cz + sz, 0.4, 0.4, 0, 1.0, WOOD)
    for i in range(6):
        x = cx - 1.4 + i * (2.8 / 5)
        rod(m, (x, 0.85, cz - 3.75), (x, 0.85, cz + 3.75), 0.21, (128, 94, 65), seg=8)
    lm_box(m, cx - 1.6, cx + 1.6, 1.0, 1.6, cz - 1.6, cz + 1.6, "planks", top=(196, 160, 120))
    lm_box(m, cx - 1.3, cx + 1.3, 1.6, 3.4, cz - 1.3, cz + 1.3, "brocade_red")
    for side in (-1, 1):
        zz = cz + side * 1.34
        lm_quad(m, (cx - 1.1 * side, 1.65, zz), (cx + 1.1 * side, 1.65, zz), (cx + 1.1 * side, 2.3, zz), (cx - 1.1 * side, 2.3, zz), "wave", (0, 0, side))
    box(m, cx - 1.45, cx + 1.45, 3.4, 3.65, cz - 1.45, cz + 1.45, (250, 246, 240), bottom=True)
    sphere(m, cx - 0.5, 4.3, cz, 0.8, 0.7, 0.8, LM_PINE, seg=8, rings=5, jitter=0.1, seed=1)
    sphere(m, cx + 0.6, 4.1, cz + 0.3, 0.65, 0.55, 0.65, LM_PINE, seg=8, rings=5, jitter=0.1, seed=2)
    sphere(m, cx, 5.1, cz, 0.3, 0.3, 0.3, LM_GOLD, seg=8, rings=5)


def yatai(m, x, z):
    """屋台（台・いす・屋根・のれん・ちょうちん・車輪）。文字は Luau の看板"""
    box(m, x - 2, x + 2, 0.35, 1.5, z - 1, z + 1, WOOD, top=(196, 160, 120))
    for sx in (-1.6, 1.6):
        sphere(m, x + sx, 0.4, z + 1.02, 0.4, 0.4, 0.12, (60, 50, 44), seg=8, rings=3)
    for sx in (-1.95, 1.95):
        for sz in (-0.9, 0.9):
            cbox(m, x + sx, z + sz, 0.14, 0.14, 1.5, 3.4, WOOD)
    gable(m, x, z, 3.35, 5.2, 3.4, 0.7, (206, 70, 60), ridge="x", wall=(206, 70, 60))
    for i in range(3):
        cyl(m, x - 1.3 + i * 1.3, z - 2.0, 0, 0.75, 0.32, (120, 86, 60), seg=7)
    sphere(m, x + 2.9, 2.6, z - 1.4, 0.45, 0.55, 0.45, (232, 64, 50), seg=8, rings=5)
    cyl(m, x + 2.9, z - 1.4, 3.1, 3.25, 0.2, (40, 40, 44), seg=6)


def river_bridge(m, z):
    deck = (198, 192, 178)
    box(m, -63, -49, -0.6, 0.03, z - 4, z + 4, deck, bottom=True)
    for side in (-3.8, 3.8):
        rod(m, (-63, 1.25, z + side), (-49, 1.25, z + side), 0.14, RED, seg=6)
        rod(m, (-63, 0.7, z + side), (-49, 0.7, z + side), 0.09, RED, seg=5)
        for px in (-62.8, -59.3, -56, -52.7, -49.2):
            cyl(m, px, z + side, 0, 1.45, 0.17, RED, seg=6)
        for px in (-62.8, -49.2):
            sphere(m, px, 1.62, z + side, 0.24, 0.28, 0.24, (44, 44, 48), seg=6, rings=3)


# ---- 地面の上の道・広場のしき石 -------------------------------------------------------------------------
def _load_plateau(name):
    return json.load(open(os.path.normpath(os.path.join(ROOT, "..", "design", name)), encoding="utf-8"))


# TOWN-003: 国土交通省 PLATEAU（福岡市 2024 年度）の建物と道路（assets/blender/plateau_town.py が作る）
PLATEAU = _load_plateau("tenjin_plateau.json")
PLATEAU_HAKATA = _load_plateau("plateau_hakata.json")
PLATEAU_MOMOCHI = _load_plateau("plateau_momochi.json")
PLATEAU_ALL = (PLATEAU, PLATEAU_HAKATA, PLATEAU_MOMOCHI)
TOWN_PLATEAU = json.load(open(os.path.normpath(os.path.join(ROOT, "..", "..", "src", "shared", "PlateauLayout.json")), encoding="utf-8"))  # 範囲・当たり・駅の面


def build_plateau_roads(m):
    """TOWN-003: 天神・博多駅・百道の道路（国土交通省 PLATEAU の道路の面・平ら）。アスファルトの質感（面の外形に合わせて 1 枚を引きのばす）"""
    tr = tile_rect("asphalt")
    m.ao = False
    detailed = [d for d in PLATEAU_ALL if _streets(d) is not None]  # TOWN-009: 車道と歩道を分けた地区は、build_streets で作る
    for d in detailed:
        build_streets(m, _streets(d))
    for poly in [q for d in PLATEAU_ALL if d not in detailed for q in d["roads"]]:
        pts = [(p[0], 0.065, p[1]) for p in poly]
        xs, zs = [p[0] for p in pts], [p[2] for p in pts]
        x0, x1, z0, z1 = min(xs), max(xs), min(zs), max(zs)
        w, d = max(1e-3, x1 - x0), max(1e-3, z1 - z0)
        # 大きな面は絵が粗く伸びるので、6 studs ごとに 1 枚の大きさに見えるよう、絵の中で小さめに使う
        uv = [(tr[0] + (tr[2] - tr[0]) * ((p[0] - x0) / w) * min(1, w / 30), tr[1] + (tr[3] - tr[1]) * ((p[2] - z0) / d) * min(1, d / 30)) for p in pts]
        m.poly(pts, (236, 236, 240), (0, 1, 0), uv=uv)
    m.ao = True
    m.mark()


# ---- TOWN-009: 道の細部（車道・歩道・縁石・中央の点線・横断歩道）--------------------------------------------
# assets/blender/gen_streets.py が PLATEAU の道路の面から計算した表（assets/design/streets_<地区>.json）を読む。表の無い地区は、前のまま 1 枚の面
STREET_FILES = {"tenjin_plateau.json": "streets_tenjin.json", "plateau_hakata.json": "streets_hakata.json"}
ROAD_Y, WALK_Y, CURB_Y = 0.065, 0.14, 0.16  # 車道・歩道・縁石の上の高さ（見た目だけ。当たりは平らな地面のまま）
CURB_W = 0.22  # 縁石の上の幅


def _streets(d):
    name = next((k for k, v in (("tenjin_plateau.json", PLATEAU), ("plateau_hakata.json", PLATEAU_HAKATA)) if v is d), None)
    f = STREET_FILES.get(name)
    if not f:
        return None
    path = os.path.normpath(os.path.join(ROOT, "..", "design", f))
    return json.load(open(path, encoding="utf-8")) if os.path.exists(path) else None


def build_streets(m, S):
    """車道（アスファルト・升目ごとに 1 枚）・歩道（しき石・1 段高い）・縁石（車道のふちの立ち上がりと上の帯）・白い線"""
    m.ao = False
    for tile, tris, y, col in (("asphalt", S["carriage"], ROAD_Y, (236, 236, 240)), ("paving", S["sidewalk"], WALK_Y, (236, 232, 224))):
        tr = tile_rect(tile)
        for t in tris:
            pts = [(p[0], y, p[1]) for p in t]
            uv = [(tr[0] + (tr[2] - tr[0]) * p[2], tr[1] + (tr[3] - tr[1]) * p[3]) for p in t]
            m.poly(pts, col, (0, 1, 0), uv=uv)
    curb = (214, 212, 206)
    for ax, az, bx, bz, nx, nz in S["curbs"]:
        # 車道の側を向く立ち上がり
        m.poly([(ax, ROAD_Y, az), (bx, ROAD_Y, bz), (bx, CURB_Y, bz), (ax, CURB_Y, az)], shade(curb, 0.82), (nx, 0, nz))
        # 上の帯（歩道の側へ CURB_W）
        ox, oz = -nx * CURB_W, -nz * CURB_W
        m.poly([(ax, CURB_Y, az), (bx, CURB_Y, bz), (bx + ox, CURB_Y, bz + oz), (ax + ox, CURB_Y, az + oz)], curb, (0, 1, 0))
    white = (246, 246, 242)
    for (ax, az), (bx, bz) in S["dashes"]:
        ln = math.hypot(bx - ax, bz - az) or 1
        px, pz = -(bz - az) / ln * 0.09, (bx - ax) / ln * 0.09
        m.poly([(ax - px, ROAD_Y + 0.008, az - pz), (bx - px, ROAD_Y + 0.008, bz - pz), (bx + px, ROAD_Y + 0.008, bz + pz), (ax + px, ROAD_Y + 0.008, az + pz)], white, (0, 1, 0))
    for q in S["crosswalks"]:
        m.poly([(p[0], ROAD_Y + 0.008, p[1]) for p in q], white, (0, 1, 0))
    m.ao = True
    m.mark()


def build_street_furniture(m, S):
    """街灯と信号（地区のメッシュに入れる。地面のメッシュの三角形の上限 9,500 をこえないように、地面とは分ける）"""
    if not S:
        return
    for x, z in S.get("lamps", []):
        street_lamp(m, x, z)
    for x, z, nx, nz in S.get("signals", []):
        traffic_signal(m, x, z, nx, nz)
    for row in S.get("shop_signs", []):
        shop_sign(m, *row)
    arcade_roof(m, S.get("arcade", []))


SIGN_COLORS = [(214, 58, 52), (246, 196, 52), (52, 120, 214), (60, 170, 96), (240, 136, 46), (244, 244, 240), (186, 78, 186), (44, 176, 190)]


def shop_sign(m, x, z, nx, nz, w, ci, kind):
    """看板の形（文字なし）。kind 0 = 1 階の上の横長の帯（かべに付ける）・1 = かべから道へつき出す、たての看板。nx, nz = 道へ向く向き"""
    c = SIGN_COLORS[ci]
    tx, tz = -nz, nx  # かべに沿う向き
    if kind == 0:
        y0, y1, dep = 2.0, 2.65, 0.12
        hx, hz = tx * w / 2, tz * w / 2
        fx, fz = nx * dep, nz * dep
        a, b = (x - hx, z - hz), (x + hx, z + hz)
        m.poly([(a[0] + fx, y0, a[1] + fz), (b[0] + fx, y0, b[1] + fz), (b[0] + fx, y1, b[1] + fz), (a[0] + fx, y1, a[1] + fz)], c, (nx, 0, nz))
        m.poly([(a[0], y1, a[1]), (b[0], y1, b[1]), (b[0] + fx, y1, b[1] + fz), (a[0] + fx, y1, a[1] + fz)], shade(c, 0.85), (0, 1, 0))
        m.poly([(a[0], y0, a[1]), (b[0], y0, b[1]), (b[0] + fx, y0, b[1] + fz), (a[0] + fx, y0, a[1] + fz)], shade(c, 0.6), (0, -1, 0))
        # 中の明るい帯（字のかわりの、色のちがう面）
        i0, i1 = y0 + 0.17, y1 - 0.17
        ix, iz = tx * (w / 2 - 0.2), tz * (w / 2 - 0.2)
        e = 0.005
        m.poly([(x - ix + nx * (dep + e), i0, z - iz + nz * (dep + e)), (x + ix + nx * (dep + e), i0, z + iz + nz * (dep + e)),
                (x + ix + nx * (dep + e), i1, z + iz + nz * (dep + e)), (x - ix + nx * (dep + e), i1, z - iz + nz * (dep + e))], mix(c, (255, 255, 255), 0.55), (nx, 0, nz))
        # 夜の灯り（Grok の講評の安い案）: 夜の窓の重ね板（Night_Windows・昼は見えず、夕方と夜だけ光る）に、同じ形の板を少し前へ
        if NIGHT_ACC is not None:
            e2 = 0.02
            NIGHT_ACC.poly([(x - ix + nx * (dep + e2), i0, z - iz + nz * (dep + e2)), (x + ix + nx * (dep + e2), i0, z + iz + nz * (dep + e2)),
                            (x + ix + nx * (dep + e2), i1, z + iz + nz * (dep + e2)), (x - ix + nx * (dep + e2), i1, z - iz + nz * (dep + e2))], mix(c, (255, 255, 255), 0.35), (nx, 0, nz))
    else:
        y0, y1, out, th = 5.4, 7.8, 0.7, 0.09  # キャラクターの頭（約 5）より上につき出す（体がすりぬけて見えないように）
        # かべから道へつき出す板（両面）
        p0, p1 = (x + nx * 0.1, z + nz * 0.1), (x + nx * (0.1 + out), z + nz * (0.1 + out))
        for side in (-1, 1):
            ox, oz = tx * th * side, tz * th * side
            m.poly([(p0[0] + ox, y0, p0[1] + oz), (p1[0] + ox, y0, p1[1] + oz), (p1[0] + ox, y1, p1[1] + oz), (p0[0] + ox, y1, p0[1] + oz)], c, (tx * side, 0, tz * side))
            m.poly([(p0[0] + ox * 1.05, y0 + 0.25, p0[1] + oz * 1.05), (p1[0] + ox * 1.05 - nx * 0.12, y0 + 0.25, p1[1] + oz * 1.05 - nz * 0.12),
                    (p1[0] + ox * 1.05 - nx * 0.12, y1 - 0.25, p1[1] + oz * 1.05 - nz * 0.12), (p0[0] + ox * 1.05, y1 - 0.25, p0[1] + oz * 1.05)], mix(c, (255, 255, 255), 0.55), (tx * side, 0, tz * side))
        m.poly([(p1[0] - tx * th, y0, p1[1] - tz * th), (p1[0] + tx * th, y0, p1[1] + tz * th), (p1[0] + tx * th, y1, p1[1] + tz * th), (p1[0] - tx * th, y1, p1[1] - tz * th)], shade(c, 0.8), (nx, 0, nz))


def arcade_roof(m, pts):
    """屋根のある商店街: 中心の線にそって、両がわの柱・アーチの骨（3 studs ごと）・すけた屋根・つり下げの色の旗。
    屋根のいちばん低い所は高さ 6.0（キャラクターの頭（約 5）にめりこまない）。当たりなし"""
    if len(pts) < 2:
        return
    frame = (186, 190, 198)
    roof = (206, 226, 236)
    lo, hi = 6.0, 7.0
    prof = [(-1.0, lo), (-0.7, lo + 0.55), (-0.35, hi - 0.1), (0.0, hi), (0.35, hi - 0.1), (0.7, lo + 0.55), (1.0, lo)]
    secs = []
    for i, (x, z, hw) in enumerate(pts):
        a = pts[max(0, i - 1)]
        b = pts[min(len(pts) - 1, i + 1)]
        dx, dz = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(dx, dz) or 1
        nx, nz = -dz / ln, dx / ln  # 道をよこぎる向き
        ring = [(x + nx * hw * u, y, z + nz * hw * u) for u, y in prof]
        secs.append(ring)
        # 骨（アーチ）と柱
        for k in range(len(ring) - 1):
            rod(m, ring[k], ring[k + 1], 0.07, frame, seg=4)
        for side in (-1, 1):
            cx, cz = x + nx * hw * side, z + nz * hw * side
            cbox(m, cx, cz, 0.16, 0.16, WALK_Y, lo, frame)
        if i % 2 == 1:
            # つり下げの旗（色の板・字なし）
            c = SIGN_COLORS[i % len(SIGN_COLORS)]
            px, pz = -nz * 0.0, nx * 0.0
            m.poly([(x - nx * 0.6, hi - 0.5, z - nz * 0.6), (x + nx * 0.6, hi - 0.5, z + nz * 0.6), (x + nx * 0.6, hi - 1.4, z + nz * 0.6), (x - nx * 0.6, hi - 1.4, z - nz * 0.6)], c, (dx, 0, dz))
            m.poly([(x - nx * 0.6, hi - 0.5, z - nz * 0.6), (x + nx * 0.6, hi - 0.5, z + nz * 0.6), (x + nx * 0.6, hi - 1.4, z + nz * 0.6), (x - nx * 0.6, hi - 1.4, z - nz * 0.6)], c, (-dx, 0, -dz))
    # すけた屋根（骨と骨のあいだ・上と下の両面）
    for s0, s1 in zip(secs, secs[1:]):
        for k in range(len(s0) - 1):
            q = [s0[k], s0[k + 1], s1[k + 1], s1[k]]
            mx = sum(p[0] for p in q) / 4
            mz = sum(p[2] for p in q) / 4
            m.poly(q, roof, (0, 1, 0), True)
            # 下の面は 0.04 だけ下げる（上の面と同じ点だと、書き出しで点がまとめられて、Roblox で下から見えなくなった）
            m.poly([(p[0], p[1] - 0.04, p[2]) for p in q], shade(roof, 0.8), (0, -1, 0), True)


def street_lamp(m, x, z, h=5.2):
    """街灯（軽い形: 6 角の柱・平たい笠・灯りの面）。lamp より三角形が少ない"""
    pole = (96, 102, 112)
    cyl(m, x, z, WALK_Y, h, 0.1, pole, seg=5)  # 5 角は丸めの倍率がかからない（_rseg）
    box(m, x - 0.32, x + 0.32, h, h + 0.1, z - 0.32, z + 0.32, pole, bottom=True)
    m.poly([(x - 0.26, h - 0.01, z - 0.26), (x + 0.26, h - 0.01, z - 0.26), (x + 0.26, h - 0.01, z + 0.26), (x - 0.26, h - 0.01, z + 0.26)], (252, 240, 196), (0, -1, 0))


def traffic_signal(m, x, z, nx, nz):
    """信号機（柱・車道の上へのびる腕・3 つの灯り・歩行者の信号）。nx, nz = 柱から車道へ向く向き。文字なし"""
    pole = (120, 124, 130)
    # 高さ: 腕と灯りは、キャラクターの頭（約 5）より上（車道の上へのびるので、下をくぐる体がめりこまないように）
    cyl(m, x, z, WALK_Y, 5.75, 0.1, pole, seg=8)
    ex, ez = x + nx * 1.8, z + nz * 1.8
    rod(m, (x, 5.6, z), (ex, 5.6, ez), 0.06, pole, seg=6)
    # 車の信号（腕の先・横長の箱）。灯りは車の来る両がわに向ける
    tx, tz = -nz, nx  # 車の進む向き
    hx, hz = ex, ez
    yaw = math.degrees(math.atan2(nz, nx))
    box(m, hx - 0.6, hx + 0.6, 5.25, 5.55, hz - 0.14, hz + 0.14, (70, 74, 80), yaw=yaw, bottom=True)
    for k, col in enumerate(((60, 200, 110), (240, 190, 50), (220, 60, 50))):
        off = (k - 1) * 0.38
        cx, cz = hx + nx * off, hz + nz * off
        for side in (-1, 1):
            px, pz = cx + tx * side * 0.15, cz + tz * side * 0.15
            rod(m, (px, 5.4, pz), (px + tx * side * 0.03, 5.4, pz + tz * side * 0.03), 0.12, col, seg=8)
    # 歩行者の信号（柱の横・たての箱）
    px, pz = x - nx * 0.18, z - nz * 0.18
    box(m, px - 0.13, px + 0.13, 2.2, 2.8, pz - 0.13, pz + 0.13, (70, 74, 80), bottom=True)
    box(m, px - 0.135, px + 0.135, 2.52, 2.74, pz - 0.135, pz + 0.135, (220, 70, 60))
    box(m, px - 0.135, px + 0.135, 2.26, 2.48, pz - 0.135, pz + 0.135, (80, 170, 220))


TENJIN_WINDOW = (-50, 62, 44, 140)  # TOWN-003: 天神（PLATEAU の建物と道を使う範囲。東は川の岸まで）
PLATEAU_WINDOWS = [TENJIN_WINDOW, tuple(PLATEAU_HAKATA["window"]), tuple(PLATEAU_MOMOCHI["window"])]


def in_tenjin(x, z):
    return TENJIN_WINDOW[0] < x < TENJIN_WINDOW[1] and TENJIN_WINDOW[2] < z < TENJIN_WINDOW[3]


def in_plateau(x, z, margin=0.0):
    """PLATEAU の建物と道を使う範囲（天神・博多駅・百道）か。src/server/FukuokaAreas.luau の inPlateauWindow と同じ"""
    return any(w[0] - margin < x < w[1] + margin and w[2] - margin < z < w[3] + margin for w in PLATEAU_WINDOWS)


# TOWN-017: 広場の床の細部（見た目だけ・高さ 0.06 まで＝道しるべの帯〔0.13〕より下・当たりは変えない）。
PLAZA_MARKET = (20.9, 35.1, 5.9, 14.1)  # 魚の市場の足もと（x0, x1, z0, z1）
PLAZA_YATAI = [(-26.6, -21.4, 23.0, 27.0), (-19.6, -14.4, 23.0, 27.0), (-12.6, -7.4, 23.0, 27.0)]  # 屋台の下
PLAZA_TOWER = (-32, 12, 3.6)  # 港のタワーの台（x, z, 半径）
PLAZA_TREES = [(-38, 24), (38, 22), (8, 27)]


def _frame(m, x0, x1, z0, z1, w, y, tile, cell, col):
    """四角のまわり（外がわへ幅 w）を、絵つきの帯でかこむ"""
    tplane(m, x0 - w, x1 + w, z0 - w, z0, y, tile, cell, col)
    tplane(m, x0 - w, x1 + w, z1, z1 + w, y, tile, cell, col)
    tplane(m, x0 - w, x0, z0, z1, y, tile, cell, col)
    tplane(m, x1, x1 + w, z0, z1, y, tile, cell, col)


def plaza_details(m):
    # 墨入れ: 建物の足もとのしき石を暗く（地面から生えているように見える）。屋台は下ぜんぶ（輪だけだと、空の四角に見える）
    x0, x1, z0, z1 = PLAZA_MARKET
    _frame(m, x0, x1, z0, z1, 0.5, 0.06, "paving", 4, (150, 142, 128))
    for (x0, x1, z0, z1) in PLAZA_YATAI:
        tplane(m, x0, x1, z0, z1, 0.06, "paving", 4, (186, 176, 160))
    tx, tz, tr = PLAZA_TOWER
    frustum(m, tx, tz, 0.04, 0.06, tr, tr, (138, 130, 116), seg=24)
    # 木の植えこみ: 植毛の草と、石のふち
    for (x, z) in PLAZA_TREES:
        tplane(m, x - 1.5, x + 1.5, z - 1.5, z + 1.5, 0.06, "grass", 3)
        _frame(m, x - 1.5, x + 1.5, z - 1.5, z + 1.5, 0.25, 0.06, "stone", 2, (236, 230, 216))
    # 広場のふち: 石の帯と、その内がわの細かい砂（道・海とのさかいをつなぐ）
    tplane(m, -40, 40, 29.4, 30, 0.06, "stone", 2, (236, 230, 216))
    tplane(m, -40, 40, 29.1, 29.4, 0.06, "sand", 3)
    # 左右の帯は、植えこみ（石のふちまで）の所で切る。同じ高さで重なると、ちらつく（Codex PR #120 P2）
    for (a, b, c, d, tz) in ((-40, -39.4, -39.4, -39.1, PLAZA_TREES[0][1]), (39.4, 40, 39.1, 39.4, PLAZA_TREES[1][1])):
        for (z0, z1) in ((0, tz - 1.75), (tz + 1.75, 29.1)):
            tplane(m, a, b, z0, z1, 0.06, "stone", 2, (236, 230, 216))
            tplane(m, c, d, z0, z1, 0.06, "sand", 3)
        # 植えこみ（石のふちまでで x = ±39.75）の外側に残る細い石の帯。ここまで切ると、すき間ができる（Codex PR #122 P2）
        outer = (-40, -39.75) if a < 0 else (39.75, 40)
        tplane(m, outer[0], outer[1], tz - 1.75, tz + 1.75, 0.06, "stone", 2, (236, 230, 216))


def build_ground(m, g):
    m.ao = False
    # TOWN-003: 天神・博多駅のまわりの道は PLATEAU の道路の面（build_plateau_roads）を使うので、自分の道は範囲の外だけ
    roads = [(-5, 5, 30, 44), (-5, 5, 140, 150), (-165, 146, 34, 42), (-86, -50, 100, 108), (62, 92, 100, 108), (-112, -104, 42, 74), (72, 80, 14, 135),
             (-5, 60, 142, 150)]
    for (x0, x1, z0, z1) in roads:
        tplane(m, x0, x1, z0, z1, 0.06, "asphalt", 6, (236, 236, 240))  # TOWN-003: アスファルトの質感
        # 歩道のふち（道の両わきの明るい帯）
        if x1 - x0 > z1 - z0:
            tplane(m, x0, x1, z0 - 0.9, z0, 0.05, "paving", 3)
            tplane(m, x0, x1, z1, z1 + 0.9, 0.05, "paving", 3)
        else:
            tplane(m, x0 - 0.9, x0, z0, z1, 0.05, "paving", 3)
            tplane(m, x1, x1 + 0.9, z0, z1, 0.05, "paving", 3)

    def on_other(x, z, me):
        return any(r is not me and r[0] - 1 <= x <= r[1] + 1 and r[2] - 1 <= z <= r[3] + 1 for r in roads)

    for r in roads:
        x0, x1, z0, z1 = r
        if x1 - x0 > z1 - z0:
            zc = (z0 + z1) / 2
            x = x0 + 3
            while x < x1 - 3:
                if not on_other(x, zc, r) and not (-63 < x < -49):
                    plane(m, x - 1.2, x + 1.2, zc - 0.15, zc + 0.15, 0.08, LINE)
                x += 6
        else:
            xc = (x0 + x1) / 2
            z = z0 + 3
            while z < z1 - 3:
                if not on_other(xc, z, r):
                    plane(m, xc - 0.15, xc + 0.15, z - 1.2, z + 1.2, 0.08, LINE)
                z += 6
    # 横断歩道（大通りと交わる所）
    for (cx, cz, along) in ((0, 31.5, "x"), (0, 44.5, "x"), (0, 97.5, "x"), (0, 110.5, "x"), (-8.5, 38, "z"), (8.5, 38, "z"), (-8.5, 104, "z"), (8.5, 104, "z"),
                            (-108, 44.5, "x"), (-108, 97.5, "x"), (76, 44.5, "x"), (76, 97.5, "x"), (-101.5, 104, "z"), (69.5, 38, "z")):
        if in_plateau(cx, cz):
            continue
        for i in range(-3, 4):
            if along == "x":
                plane(m, cx + i * 1.3 - 0.4, cx + i * 1.3 + 0.4, cz - 1.2, cz + 1.2, 0.08, LINE)
            else:
                plane(m, cx - 1.2, cx + 1.2, cz + i * 1.05 - 0.35, cz + i * 1.05 + 0.35, 0.08, LINE)
    # 扉の前の広場のしき石（市松）と、まるい目印
    for i in range(-5, 5):
        for j in range(0, 4):
            # TOWN-017: 大きな白います目をやめて、縮尺に合う細かいしき石の絵に（ます目の色のちがいは、うすく残す）
            c = (236, 228, 212) if (i + j) % 2 == 0 else (222, 212, 194)
            tplane(m, i * 8, i * 8 + 8, j * 7.5, j * 7.5 + 7.5, 0.04, "paving", 4, c)
    plaza_details(m)
    frustum(m, 0, 14, 0.04, 0.07, 6.5, 6.5, (120, 170, 200), seg=24)
    frustum(m, 0, 14, 0.07, 0.09, 5.2, 5.2, (240, 236, 224), seg=24)
    frustum(m, 0, 14, 0.09, 0.11, 1.6, 1.6, (232, 110, 90), seg=16)
    m.ao = True
    m.mark()
    river_bridge(m, 38)
    river_bridge(m, 104)
    for z in (33, 43, 99, 109):
        lamp(m, -65.5, z)
        if not in_plateau(-46.5, z):
            lamp(m, -46.5, z)
    # 道の車とバス（TOWN-011: TRAFFIC_MOVES = True なら、止まっている車は置かない。走る車はゲームの中で動かす）
    for (x, z, yaw, col, bus) in () if TRAFFIC_MOVES else ((-30, 36, 0, (220, 80, 70), False), (40, 40, 0, (70, 130, 200), False), (-90, 36, 0, (250, 250, 250), True), (112, 40, 0, (240, 190, 70), False),
                                  (-2.5, 70, 90, (90, 170, 120), False), (2.5, 120, 90, (250, 250, 250), True), (-60, 102, 0, (230, 120, 160), False), (30, 106, 0, (250, 250, 250), False),
                                  (-110, 70, 90, (70, 130, 200), False), (-106, 122, 90, (220, 80, 70), False), (74, 60, 90, (240, 190, 70), False), (78, 118, 90, (90, 170, 120), False),
                                  (20, 144, 0, (220, 80, 70), False), (-140, 106, 0, (240, 190, 70), True)):
        if not in_plateau(x, z):
            car(m, x, z, yaw, col, bus)
    m.mark()
    # 大通りの街灯
    for z in range(47, 150, 14):
        if not (96 < z < 112) and not (140 < z) and not in_tenjin(0, z):
            lamp(m, -6.3, z)
            lamp(m, 6.3, z)
    m.mark()
    build_plateau_roads(m)


# ---- 扉の前の広場（長浜） -------------------------------------------------------------------------------
def build_plaza(m, g):
    # 港の赤いタワー: TOWN-007 段階 4 から、質感の画像つきの別メッシュ（LANDMARK_ACC・lm_tower）。展望台のガラスの輪は、窓の絵にかえた
    with brk("tower", LANDMARK_ACC, None, "港のタワー") as (_lm, _):  # TOWN-015
        lm_tower(_lm, -32, 12)
    # 魚の市場（青い屋根・木箱・たる）
    _m0, _g0 = m, g
    with brk("market", m, g, "魚市場") as (m, g):  # TOWN-015
        box(m, 21, 35, 0, 4, 6, 14, (240, 240, 236))
        box(m, 20.9, 35.1, 0, 0.9, 5.9, 14.1, (150, 170, 190))
        gable(m, 28, 10, 4, 15.6, 9.6, 2.2, (70, 130, 200), ridge="x", wall=(240, 240, 236))
        for i, x in enumerate((23, 26, 30, 33)):
            box(m, x - 1.0, x + 1.0, 0.6, 3.0, 14.0, 14.06, (60, 80, 100) if i % 2 else (96, 132, 172))
        for (x, z) in ((19.5, 8), (19.5, 10.2), (37, 12), (36.6, 9.8)):
            cbox(m, x, z, 1.5, 1.5, 0, 1.0, (190, 150, 110), top=(120, 180, 220))
        cyl(m, 37.2, 7, 0, 1.3, 0.6, (120, 86, 60), seg=10)
    m, g = _m0, _g0
    m.mark()
    for yi, x in enumerate((-24, -17, -10)):
        with brk("yatai%d" % (yi + 1), LANDMARK_ACC, None, "広場の屋台") as (_lm, _):  # TOWN-015
            lm_yatai(_lm, x, 25)  # TOWN-007 段階 4: 広場の屋台も、質感の画像つきの別メッシュへ（中洲の屋台は今までどおり yatai）
    tree(m, -38, 24, "round", seed=1)
    tree(m, 38, 22, "round", seed=2)
    tree(m, 8, 27, "round", 0.9, seed=3)
    for (x, z, yaw) in ((-6, 22, 0), (26, 24, 0), (-36, 18, 90)):
        bench(m, x, z, yaw)
    for (x, z) in ((-20, 4), (20, 4), (-40, 28), (40, 28)):
        lamp(m, x, z)
    # 岸のくい（ふちの目印）
    for x in list(range(-160, -66, 9)) + list(range(-44, -50, -1)) + list(range(14, 82, 9)):
        frustum(m, x, 0.8, 0, 0.9, 0.3, 0.22, (90, 96, 106), seg=7)
        cyl(m, x, 0.8, 0.9, 1.0, 0.34, (240, 200, 70), seg=7)
    m.mark()
    # 湾の船（壁の外）
    hull = [(60, -45), (64, -48), (78, -48), (80, -45), (78, -42), (64, -42)]
    prism(m, hull, -1.3, 1.0, (250, 250, 250), top=(214, 200, 170))
    prism(m, [(60.2, -45), (64, -47.9), (78, -47.9), (79.8, -45), (78, -42.1), (64, -42.1)], -0.2, 0.15, (60, 110, 180))
    box(m, 65, 76, 1.0, 2.6, -47, -43, (250, 250, 250))
    windows(g, 65, 76, -47, -43, 1.2, 2.5, floor=1.3, pitch=1.2, win=(0.8, 0.7))
    box(m, 67, 73, 2.6, 3.6, -46.4, -43.6, (250, 250, 250), top=(120, 180, 220))
    cyl(m, 71.5, -45, 3.6, 5.0, 0.7, (226, 80, 66), seg=10)
    m.mark()


# ---- 天神 ---------------------------------------------------------------------------------------------
def fill_real(m, area, suffix, kinds=("apartment", "office", "stone"), seed0=0):
    """TOWN-003: ふつうの建物を質感つきで並べる（位置と大きさは Luau の当たりと同じ・高さは見た目だけ少し高くしてよい）"""
    for i, r in enumerate(rows(area, suffix)):
        h = r["sy"]
        kind = kinds[(i + seed0) % len(kinds)]
        if h < 4.6:
            kind = "apartment"
        building_real(m, r["x"], r["z"], r["sx"], r["sz"], h, r["col"], kind=kind, seed=i + seed0)
        m.mark()


import json as _json

TENJIN = _json.load(open(os.path.normpath(os.path.join(ROOT, "..", "..", "src", "shared", "TenjinLayout.json")), encoding="utf-8"))


def _planters(m, x0, x1, z, y, step=1.6):
    """ビルの外の植えこみ（細い箱と葉の玉）"""
    box(m, x0, x1, y, y + 0.35, z - 0.45, z + 0.45, (120, 120, 118))
    x = x0 + 0.8
    k = 0
    while x < x1 - 0.5:
        sphere(m, x, y + 0.75, z, 0.6, 0.5, 0.5, shade((255, 255, 255), 0.85 + 0.1 * (k % 2)), seg=6, rings=3, smooth=False, jitter=0.12, seed=k, tile="leaves")
        x += step
        k += 1


def tenjin_one(m, b):
    """ワンビル: 黒い格子とガラスの大きな箱。低層（店）・6〜7 階のスカイロビー（明るいガラス）・高層（オフィス）・屋上の張り出した屋根・ところどころに緑"""
    x0, x1, z0, z1, h = b["x0"], b["x1"], b["z0"], b["z1"], b["h"]
    tbox(m, x0, x1, 0, 2.6, z0, z1, "shop", 3.6, 2.6, (255, 255, 255), top=None)
    tbox(m, x0, x1, 2.6, 7.4, z0, z1, "darkgrid", 3.0, 2.4, (255, 255, 255), top=None)
    tbox(m, x0 - 0.05, x1 + 0.05, 7.4, 10.0, z0 - 0.05, z1 + 0.05, "glass", 3.0, 2.6, (235, 240, 245), top=None)  # スカイロビー
    tbox(m, x0, x1, 10.0, h, z0, z1, "darkgrid", 3.0, 2.4, (255, 255, 255), top="rooftop", tcw=6, tch=6)
    # 屋上の張り出した屋根（黒いふちの薄い板）と柱
    o = 1.2
    tbox(m, x0 - o, x1 + o, h + 0.6, h + 1.2, z0 - o, z1 + o, "concrete", 6, 0.6, (70, 72, 78), top="rooftop", tcw=6, tch=6, top_col=(150, 150, 150))
    for (px, pz) in ((x0 - o + 0.3, z0 - o + 0.3), (x1 + o - 0.3, z0 - o + 0.3), (x0 - o + 0.3, z1 + o - 0.3), (x1 + o - 0.3, z1 + o - 0.3)):
        cbox(m, px, pz, 0.35, 0.35, h, h + 0.6, (60, 62, 68))
    # ところどころの緑（スカイロビーの上・高層の途中・屋上）
    _planters(m, x0 + 0.5, x1 - 0.5, z1 + 0.45, 10.0)
    _planters(m, x0 + 2, x1 - 6, z1 + 0.45, 18.4)
    _planters(m, x0 + 1, x1 - 1, z0 + (z1 - z0) / 2, h)
    # 交差点の角（南西の角）の入口のひさし
    box(m, x1 - 7, x1 + 0.8, 2.4, 2.7, z1 - 0.2, z1 + 1.6, (60, 62, 68), bottom=True)
    m.mark()


def _slab(m, x0, x1, y0, y1, z0, z1, cuts, side, cw, ch, col, top="rooftop"):
    """長方形から角の四角を除いた板（cuts = [(x0, x1, z0, z1)]）を、箱に分けて作る"""
    xs = sorted({x0, x1} | {c[0] for c in cuts} | {c[1] for c in cuts})
    zs = sorted({z0, z1} | {c[2] for c in cuts} | {c[3] for c in cuts})
    xs = [x for x in xs if x0 <= x <= x1]
    zs = [z for z in zs if z0 <= z <= z1]
    for i in range(len(xs) - 1):
        for j in range(len(zs) - 1):
            cx, cz = (xs[i] + xs[i + 1]) / 2, (zs[j] + zs[j + 1]) / 2
            if any(c[0] <= cx <= c[1] and c[2] <= cz <= c[3] for c in cuts):
                continue
            tbox(m, xs[i], xs[i + 1], y0, y1, zs[j], zs[j + 1], side, cw, ch, col, top=top, tcw=6, tch=6)
            box(m, xs[i], xs[i + 1], y0 - 0.02, y0, zs[j], zs[j + 1], (236, 238, 242))  # 下の面（削れた角の軒裏が明るく見える）


def tenjin_tbc(m, b):
    """天神ビジネスセンター: 細い縦の桟の鏡のようなガラス。南東の下の角（交差点の側）と北西の上の角が、ピクセルのように階段状に削れている"""
    x0, x1, z0, z1, h = b["x0"], b["x1"], b["z0"], b["z1"], b["h"]
    lower = {0: 6.0, 1: 5.0, 2: 4.0, 3: 2.5}  # 下の角（x0, z1）の削り（2 studs ごとの段）
    y = 0.0
    k = 0
    while y < h - 0.01:
        y1 = min(h, y + 2.0)
        cuts = []
        c = lower.get(k)
        if c:
            cuts.append((x0, x0 + c, z1 - c, z1))
        up = h - y1  # 上から何 studs か
        if up < 10:
            cu = (10 - up) * 0.8 + 1.0
            cuts.append((x1 - cu, x1, z0, z0 + cu))
        _slab(m, x0, x1, y, y1, z0, z1, cuts, "mirror", 4.0, 2.0, (255, 255, 255))
        y = y1
        k += 1
    # 東西の面の日よけの縦のひれ
    for x in (x0 - 0.15, x1 + 0.15):
        z = z0 + 1
        while z < z1 - 1:
            box(m, x - 0.06, x + 0.06, 8, h - 1, z - 0.06, z + 0.06, (220, 226, 232))
            z += 2.0
    # 削れた角の下の広場（しき石）
    m.ao = False
    tplane(m, x0 - 1, x0 + 6, z1 - 6, z1 + 1, 0.06, "paving", 3)
    m.ao = True
    m.mark()


def tenjin_dgc(m, b):
    """大名ガーデンシティ: 細い縦の線の入ったガラスの塔（2 つを前後にずらす）。低層は石"""
    x0, x1, z0, z1, h = b["x0"], b["x1"], b["z0"], b["z1"], b["h"]
    tbox(m, x0, x1, 0, 4.0, z0, z1, "paving", 3.0, 1.4, (232, 226, 214), top=None)
    tbox(m, x0, x1, 4.0, h, z0, z1, "glass", 3.0, 4.4, (240, 246, 252), top="rooftop", tcw=6, tch=6)
    for x in (x0, x1):
        zz = z0 + 0.6
        while zz < z1:
            box(m, x - 0.08, x + 0.08, 4.0, h, zz - 0.05, zz + 0.05, (236, 240, 244))
            zz += 1.2
    for z in (z0, z1):
        xx = x0 + 0.6
        while xx < x1:
            box(m, xx - 0.05, xx + 0.05, 4.0, h, z - 0.08, z + 0.08, (236, 240, 244))
            xx += 1.2
    tbox(m, x0 + 0.6, x1 - 0.6, h, h + 1.6, z0 + 0.6, z1 - 0.6, "concrete", 6, 1.6, (230, 232, 236), top="rooftop", tcw=6, tch=6)
    m.mark()


def tenjin_brickcross(m, b):
    """れんが色の低層とガラスの塔"""
    x0, x1, z0, z1, h = b["x0"], b["x1"], b["z0"], b["z1"], b["h"]
    tbox(m, x0, x1, 0, 6.0, z0, z1, "brick", 2.4, 1.7, (255, 255, 255), top="rooftop", tcw=6, tch=6)
    windows(m, x0, x1, z0, z1, 0.6, 5.6, col=(70, 88, 106), floor=1.9, pitch=1.6, win=(1.0, 1.3))
    tbox(m, x0 + 1, x1 - 1, 6.0, h, z0 + 1, z1 - 1, "glass", 4.0, 4.4, (255, 255, 255), top="rooftop", tcw=6, tch=6)
    _planters(m, x0 + 0.5, x1 - 0.5, z1 - 0.6, 6.0)
    m.mark()


def tenjin_depart(m, b):
    """百貨店・商業ビル: 1 階のショーウィンドー・石の壁と窓・屋上の近くの色の帯（文字なし）・ひさし"""
    x0, x1, z0, z1, h = b["x0"], b["x1"], b["z0"], b["z1"], b["h"]
    col = tuple(b["col"])
    tbox(m, x0, x1, 0, 2.4, z0, z1, "shop", 4.0, 2.4, (255, 255, 255), top=None)
    tbox(m, x0, x1, 2.4, h, z0, z1, "paving", 3.0, 1.6, col, top="rooftop", tcw=6, tch=6)
    windows(m, x0, x1, z0, z1, 3.0, h - 1.8, col=(84, 112, 144), floor=2.0, pitch=2.0, win=(1.4, 1.2), lit=0.15, seed=int(x0 * 3))
    box(m, x0 - 0.12, x1 + 0.12, h - 1.2, h + 0.3, z0 - 0.12, z1 + 0.12, shade(col, 0.82), top=shade(col, 0.75))
    box(m, x0 - 1.0, x1 + 1.0, 2.4, 2.6, z0 - 1.0, z0, (238, 238, 234), bottom=True)
    box(m, x0 - 1.0, x1 + 1.0, 2.4, 2.6, z1, z1 + 1.0, (238, 238, 234), bottom=True)
    cbox(m, (x0 + x1) / 2 + 2, (z0 + z1) / 2, 2.4, 1.8, h, h + 1.6, (200, 204, 210))
    m.mark()


def tenjin_solaria(m, b):
    """駅の前の商業ビル: ベージュの石と横の帯・渡辺通りの側の大きなガラス"""
    x0, x1, z0, z1, h = b["x0"], b["x1"], b["z0"], b["z1"], b["h"]
    col = tuple(b["col"])
    tbox(m, x0, x1, 0, 2.6, z0, z1, "shop", 3.6, 2.6, (255, 255, 255), top=None)
    tbox(m, x0 + 3, x1, 2.6, h, z0, z1, "paving", 3.0, 1.6, col, top="rooftop", tcw=6, tch=6)
    tbox(m, x0, x0 + 3, 2.6, h + 1.0, z0, z1, "glass", 3.0, 4.0, (240, 246, 252), top="rooftop", tcw=4, tch=4)
    for y in range(4, int(h), 2):
        box(m, x0 + 2.95, x1 + 0.1, y - 0.12, y + 0.12, z0 - 0.1, z1 + 0.1, shade(col, 0.88))
    m.mark()


def build_tenjin_layout(area_m):
    for i, b in enumerate(TENJIN["buildings"]):
        with brk("tl_" + b["id"], area_m, None, "ビル") as (m, _g):  # TOWN-015
            _tenjin_one(m, b, i)
    m = area_m
    # 大名ガーデンシティの 2 つの塔のまわりの広場（しき石）
    m.ao = False
    tplane(m, 44, 61, 110, 121, 0.05, "paving", 3)
    m.ao = True


def _tenjin_one(m, b, i):
    k = b["kind"]
    if k == "one":
        tenjin_one(m, b)
    elif k == "tbc":
        tenjin_tbc(m, b)
    elif k == "dgc":
        tenjin_dgc(m, b)
    elif k == "brickcross":
        tenjin_brickcross(m, b)
    elif k == "depart":
        tenjin_depart(m, b)
    elif k == "solaria":
        tenjin_solaria(m, b)
    else:
        cx, cz = (b["x0"] + b["x1"]) / 2, (b["z0"] + b["z1"]) / 2
        building_real(m, cx, cz, b["x1"] - b["x0"], b["z1"] - b["z0"], b["h"], tuple(b["col"]),
                      kind={"glass": "office", "office": "office", "stone": "stone"}.get(k, "apartment"), seed=i)
        m.mark()


def _plateau_facade(b, i):
    """建物の高さで壁の質感を選ぶ（実物の外装の写真は使わない）。戻り値: (絵, ます目の幅, 高さ, 色)"""
    h = b["h"]
    if h >= 18:  # 約 67 m 以上: ガラスのオフィス（鏡のガラスと青いガラスを交互に）
        return ("mirror", 4.0, 2.0, (255, 255, 255)) if i % 2 == 0 else ("glass", 4.0, 4.4, (255, 255, 255))
    if h >= 9:  # 約 34 m 以上: オフィス（ガラス・石・黒い格子）
        return [("glass", 4.0, 4.4, (255, 255, 255)), ("paving", 3.0, 1.6, (236, 230, 220)), ("darkgrid", 3.0, 2.4, (255, 255, 255))][i % 3]
    return [("apartment", 3.0, 3.3, (240, 232, 220)), ("apartment", 3.0, 3.3, (220, 230, 238)), ("paving", 3.0, 1.6, (232, 226, 214))][i % 3]


def _fit_uv(pts, tile):
    """多角形の面の平面に、絵を 1 枚引きのばして貼る（四角でない面・屋根用）"""
    tr = tile_rect(tile)
    a = Vector(pts[0])
    n = Vector((0, 0, 0))
    for k in range(len(pts)):
        p, q = Vector(pts[k]), Vector(pts[(k + 1) % len(pts)])
        n += Vector(((p.y - q.y) * (p.z + q.z), (p.z - q.z) * (p.x + q.x), (p.x - q.x) * (p.y + q.y)))
    if n.length < 1e-9:
        return None
    n.normalize()
    ref = Vector((0, 1, 0)) if abs(n.y) < 0.9 else Vector((1, 0, 0))
    u_ax = ref.cross(n).normalized()
    v_ax = n.cross(u_ax).normalized()
    us = [(Vector(p) - a).dot(u_ax) for p in pts]
    vs = [(Vector(p) - a).dot(v_ax) for p in pts]
    u0, u1, v0, v1 = min(us), max(us), min(vs), max(vs)
    du, dv = max(1e-3, u1 - u0), max(1e-3, v1 - v0)
    return [(tr[0] + (tr[2] - tr[0]) * (u - u0) / du, tr[1] + (tr[3] - tr[1]) * (v - v0) / dv) for u, v in zip(us, vs)]


def _plateau_out(pts):
    """面の外向き。PLATEAU（CityGML）の面は外から見て反時計回り。街の座標への変換（x = -東・z = -北）で左右が入れかわるので、
    頂点の順から求めた向き（Newell）を逆にする。凹んだ形・段のある建物でも、面ごとに正しい向きになる"""
    n = [0.0, 0.0, 0.0]
    for k in range(len(pts)):
        a, b = pts[k], pts[(k + 1) % len(pts)]
        n[0] += (a[1] - b[1]) * (a[2] + b[2])
        n[1] += (a[2] - b[2]) * (a[0] + b[0])
        n[2] += (a[0] - b[0]) * (a[1] + b[1])
    if abs(n[0]) + abs(n[1]) + abs(n[2]) < 1e-9:
        return None
    return (-n[0], -n[1], -n[2])


# TOWN-006 段階 3: 夜の窓の灯り。PLATEAU の建物の壁（縦の四角）のます目のうち、いくつかに小さな四角を重ねる（壁から 0.06 だけ外）。
# 街ぜんたいで 1 つのメッシュ（Night_Windows_*・白に近い色）にまとめ、Roblox では昼は見せず、夕方と夜だけ光る色にする（WorldClockService）。
NIGHT_ACC = None  # run が入れる
NIGHT_CELL = (2.4, 2.2)  # ます目の幅と高さ（studs）
NIGHT_RATE = 0.42  # 灯りがつく割合
NIGHT_MIN = (2.4, 3.6)  # 灯りを置く壁の、幅と高さの下限


def _night_windows(a, bb, da, db, out, seed):
    """壁の四角（下の 2 点 a・bb、上の 2 点 da・db）に、灯りの四角をまばらに置く"""
    if NIGHT_ACC is None:
        return
    w = ((bb[0] - a[0]) ** 2 + (bb[2] - a[2]) ** 2) ** 0.5
    h = min(da[1], db[1]) - max(a[1], bb[1])
    ol = (out[0] ** 2 + out[2] ** 2) ** 0.5
    if w < NIGHT_MIN[0] or h < NIGHT_MIN[1] or ol < 1e-9:
        return
    ox, oz = out[0] / ol * 0.06, out[2] / ol * 0.06
    ux, uz = (bb[0] - a[0]) / w, (bb[2] - a[2]) / w
    nx, ny = max(1, int(w / NIGHT_CELL[0])), max(1, int((h - 1.6) / NIGHT_CELL[1]))
    cw, ch = w / nx, (h - 1.6) / ny
    rnd = random.Random(seed)
    y0 = max(a[1], bb[1]) + 1.6  # 1 階（店の高さ）には置かない
    for iy in range(ny):
        for ix in range(nx):
            if rnd.random() > NIGHT_RATE:
                continue
            k = 0.72 + 0.28 * rnd.random()
            s0, s1 = (ix + 0.2) * cw, (ix + 0.8) * cw
            b0, b1 = y0 + (iy + 0.25) * ch, y0 + (iy + 0.75) * ch
            pts = [(a[0] + ux * s0 + ox, b0, a[2] + uz * s0 + oz), (a[0] + ux * s1 + ox, b0, a[2] + uz * s1 + oz),
                   (a[0] + ux * s1 + ox, b1, a[2] + uz * s1 + oz), (a[0] + ux * s0 + ox, b1, a[2] + uz * s0 + oz)]
            NIGHT_ACC.poly(pts, shade((255, 255, 255), k), out)


def build_plateau_buildings(m, data=None, prefix="tj", station=None):
    """TOWN-003: 天神の建物（国土交通省 PLATEAU 福岡市 2024 年度の形と高さ・LOD2 は屋根や段の形まで）。
    壁は縦の四角ならます目に分けて質感を貼り、そうでない面と屋根は 1 枚を引きのばす。
    TOWN-015: 1 けんずつ吹っ飛ばせる建物（id = prefix ＋ 番号。station の点 (x, z) をふくむ建物は "station" ＝博多駅）"""
    area_m = m
    for i, b in enumerate((data or PLATEAU)["buildings"]):
        bid, label = "%s%03d" % (prefix, i + 1), "ビル"
        if station is not None:
            xs = [p[0] for _, q in b["surfaces"] for p in q]
            zs = [p[2] for _, q in b["surfaces"] for p in q]
            if min(xs) <= station[0] <= max(xs) and min(zs) <= station[1] <= max(zs):
                bid, label = "station", "博多駅"
        with brk(bid, area_m, None, label) as (m, _g):
            _plateau_one(m, b, i)


def _plateau_one(m, b, i):
    tile, cw, ch, col = _plateau_facade(b, i)
    for kind, q in b["surfaces"]:
        pts = [tuple(p) for p in q]
        if len(pts) < 3:
            continue
        if kind == "ground":
            continue  # 地面の面は見えない
        cx = sum(p[0] for p in pts) / len(pts)
        cz = sum(p[2] for p in pts) / len(pts)
        nrm = _plateau_out(pts)
        if kind == "roof":
            uv = _fit_uv(pts, "rooftop")
            if uv:
                m.poly(pts, (226, 226, 224), nrm if nrm and nrm[1] > 0 else (0, 1, 0), uv=uv)
            continue
        # 壁: 外向きは面の頂点の順から（求められないときだけ、建物の中心から面の中心へ）
        out = (nrm[0], 0, nrm[2]) if nrm and abs(nrm[0]) + abs(nrm[2]) > 1e-9 else (cx - b.get("_cx", cx), 0, cz - b.get("_cz", cz))
        ys = [p[1] for p in pts]
        if len(pts) == 4 and max(ys) - min(ys) > 0.3:
            lo = sorted(pts, key=lambda p: p[1])[:2]
            hi = sorted(pts, key=lambda p: p[1])[2:]
            if abs(lo[0][1] - lo[1][1]) < 0.05 and abs(hi[0][1] - hi[1][1]) < 0.05:
                a, bb = lo
                # 上の 2 点を、下の 2 点と同じ側の順にそろえる
                d0 = (hi[0][0] - a[0]) ** 2 + (hi[0][2] - a[2]) ** 2
                d1 = (hi[1][0] - a[0]) ** 2 + (hi[1][2] - a[2]) ** 2
                da, db = (hi[0], hi[1]) if d0 <= d1 else (hi[1], hi[0])
                tquad(m, a, bb, db, da, tile, cw, ch, col, out)
                _night_windows(a, bb, da, db, out, i * 7919 + int(cx * 13) + int(cz * 31))
                continue
        uv = _fit_uv(pts, tile)
        if uv:
            m.poly(pts, col, out, uv=uv)
    m.mark()


def _plateau_centers():
    for b in [b for d in PLATEAU_ALL for b in d["buildings"]]:
        xs = [p[0] for _, q in b["surfaces"] for p in q]
        zs = [p[2] for _, q in b["surfaces"] for p in q]
        b["_cx"], b["_cz"] = (min(xs) + max(xs)) / 2, (min(zs) + max(zs)) / 2


_plateau_centers()


def in_tenjin_building(x, z, margin=0.0):
    for b in TENJIN["buildings"] + TENJIN.get("plateau", []):
        if b["x0"] - margin < x < b["x1"] + margin and b["z0"] - margin < z < b["z1"] + margin:
            return True
    return False


def build_tenjin(m, g):
    """天神（TOWN-003: 質感つき・実物に近い形）。位置と足もとの大きさは Luau の当たりと同じ"""
    # TOWN-003: 段々の森のビルと赤れんがの館は、実物は天神の中心より東（この街の範囲の外）なので、天神の実物の建物（PLATEAU）に置きかえた
    build_tenjin_layout(m)  # TOWN-003: 自分で作る建物（ワンビル・大名ガーデンシティ）（TenjinLayout.json）
    build_plateau_buildings(m)  # TOWN-003: 国土交通省 PLATEAU の天神の建物（実物の形と高さ）
    # けごの公園（芝・しき石の小道・お社）。場所は TenjinLayout.json の park
    P = TENJIN["park"]
    m.ao = False
    tplane(m, P["x0"], P["x1"], P["z0"], P["z1"], 0.05, "grass", 5)
    tplane(m, P["torii"][0] - 1.4, P["torii"][0] + 1.4, P["z0"], P["shrine"][1] - 2, 0.07, "paving", 3)
    m.ao = True
    torii(m, P["torii"][0], P["torii"][1], 4, 4, RED, "z")
    shrine(m, P["shrine"][0], P["shrine"][1], 5, 4, 2.6)
    lantern(m, P["torii"][0] - 2.6, P["torii"][1] + 2.5)
    lantern(m, P["torii"][0] + 2.6, P["torii"][1] + 2.5)
    tree(m, P["x0"] + 2.5, P["z0"] + 3, "sakura", seed=4)
    tree(m, P["x1"] - 2.5, P["z0"] + 3, "round", seed=5)
    tree(m, P["x0"] + 2.5, P["z1"] - 3, "round", 0.9, seed=6)
    tree(m, P["x1"] - 2.5, P["z1"] - 3, "round", seed=7)
    m.mark()
    # 大通りの並木: TOWN-009 から、くり返し部品の木（src/shared/TownPropsLayout.json・3 つの形・季節で色が変わる）に置きかえた
    m.mark()
    # TOWN-009: 街灯・信号・1 階の看板の帯・屋根のある商店街（場所は assets/design/streets_tenjin.json）。
    # 最後に、区切り（mark）なしで足す: 天神の 2 つ目のかたまりに入れ、メッシュの数（21）をふやさない（かたまりは 9,500 を少しこえてよい・Roblox の上限は 20,000）
    build_street_furniture(m, _streets(PLATEAU))


# ---- 博多 ---------------------------------------------------------------------------------------------
def pagoda(m, cx, cz):
    for i in range(5):
        half = (5 - 0.6 * i) / 2
        y = i * 3
        box(m, cx - half, cx + half, y, y + 2.2, cz - half, cz + half, (200, 66, 54))
        box(m, cx - half - 0.05, cx + half + 0.05, y + 1.7, y + 2.2, cz - half - 0.05, cz + half + 0.05, WHITE)
        for s in (-1, 1):
            for t in (-1, 1):
                cbox(m, cx + s * half, cz + t * half, 0.3, 0.3, y, y + 2.2, (150, 44, 40))
        hip_roof(m, cx, cz, y + 2.2, half * 2 + 3.0, half * 2 + 3.0, 0.95, DARK, top_w=half * 2 - 0.9, top_d=half * 2 - 0.9, sag=0.45, lift=0.35, n=3, thick=0.16)
    cyl(m, cx, cz, 15.1, 15.6, 0.5, GOLD, seg=8)
    for k in range(5):
        cyl(m, cx, cz, 15.7 + k * 0.42, 15.9 + k * 0.42, 0.42 - k * 0.05, GOLD, seg=8)
    cyl(m, cx, cz, 15.6, 18.3, 0.07, GOLD, seg=5)
    sphere(m, cx, 18.4, cz, 0.2, 0.26, 0.2, GOLD, seg=6, rings=3)


def lm_hip_roof(m, cx, cz, y0, w, d, h, top_w, top_d, sag=0.45, lift=0.35, n=3, thick=0.16):
    """寄棟の屋根（hip_roof と同じ形）に、瓦の絵を貼る。軒の下と小口は色だけ"""
    u0, v0, u1, v1 = lm_rect("kawara")
    rings = []
    for i in range(n + 1):
        t = i / n
        hw = (w / 2) * (1 - t) + (top_w / 2) * t
        hd = (d / 2) * (1 - t) + (top_d / 2) * t
        y = y0 + h * (t ** (1.0 + sag * 2.2))
        up = lift * (1 - t) ** 3
        rings.append([
            (cx - hw, y + up, cz - hd), (cx, y, cz - hd), (cx + hw, y + up, cz - hd), (cx + hw, y, cz),
            (cx + hw, y + up, cz + hd), (cx, y, cz + hd), (cx - hw, y + up, cz + hd), (cx - hw, y, cz),
        ])
    outs = [(0, 0.6, -1), (0, 0.6, -1), (1, 0.6, 0), (1, 0.6, 0), (0, 0.6, 1), (0, 0.6, 1), (-1, 0.6, 0), (-1, 0.6, 0)]
    for i in range(n):
        for k in range(8):
            a, b = rings[i][k], rings[i][(k + 1) % 8]
            c, e = rings[i + 1][(k + 1) % 8], rings[i + 1][k]
            s0, s1 = (k % 2) * 0.5, (k % 2) * 0.5 + 0.5
            t0, t1 = i / n, (i + 1) / n
            uv = [(u0 + (u1 - u0) * s0, v0 + (v1 - v0) * t0), (u0 + (u1 - u0) * s1, v0 + (v1 - v0) * t0),
                  (u0 + (u1 - u0) * s1, v0 + (v1 - v0) * t1), (u0 + (u1 - u0) * s0, v0 + (v1 - v0) * t1)]
            m.poly([a, b, c, e], (255, 255, 255), outs[k], True, uv=uv)
    m.poly(rings[-1], (70, 68, 76), (0, 1, 0))
    eave = rings[0]
    low = [(p[0], p[1] - thick, p[2]) for p in eave]
    for k in range(8):
        a, b = eave[k], eave[(k + 1) % 8]
        m.poly([a, b, low[(k + 1) % 8], low[k]], (70, 68, 76), outs[k])
    m.poly(low, (100, 72, 50), (0, -1, 0))


def lm_pagoda(m, cx, cz):
    """五重の塔（pagoda と同じ大きさ）。寺の壁の絵（朱の柱・白いしっくい・格子の戸）・瓦の屋根・金の相輪"""
    for i in range(5):
        half = (5 - 0.6 * i) / 2
        y = i * 3
        x0, x1, z0, z1, y1 = cx - half, cx + half, cz - half, cz + half, y + 2.2
        # 4 面（となりの面で、絵の左と右を使い分ける）
        lm_quad(m, (x1, y, z0), (x0, y, z0), (x0, y1, z0), (x1, y1, z0), "temple_wall", (0, 0, -1), sub=(0.0, 0.5, 0.0, 1.0))
        lm_quad(m, (x0, y, z1), (x1, y, z1), (x1, y1, z1), (x0, y1, z1), "temple_wall", (0, 0, 1), sub=(0.5, 1.0, 0.0, 1.0))
        lm_quad(m, (x0, y, z0), (x0, y, z1), (x0, y1, z1), (x0, y1, z0), "temple_wall", (-1, 0, 0), sub=(0.5, 1.0, 0.0, 1.0))
        lm_quad(m, (x1, y, z1), (x1, y, z0), (x1, y1, z0), (x1, y1, z1), "temple_wall", (1, 0, 0), sub=(0.0, 0.5, 0.0, 1.0))
        # 段の上の、白い組み物の帯（軒の下）
        box(m, x0 - 0.05, x1 + 0.05, y + 1.95, y1, z0 - 0.05, z1 + 0.05, (240, 236, 224))
        lm_hip_roof(m, cx, cz, y1, half * 2 + 3.0, half * 2 + 3.0, 0.95, half * 2 - 0.9, half * 2 - 0.9)
    cyl(m, cx, cz, 15.1, 15.6, 0.5, LM_GOLD, seg=10)
    for k in range(5):
        cyl(m, cx, cz, 15.7 + k * 0.42, 15.9 + k * 0.42, 0.42 - k * 0.05, LM_GOLD, seg=10, bottom=True)
    cyl(m, cx, cz, 15.6, 18.3, 0.07, LM_GOLD, seg=6)
    sphere(m, cx, 18.4, cz, 0.2, 0.26, 0.2, LM_GOLD, seg=8, rings=4)


def build_hakata(m, g):
    # TOWN-007 段階 4: 飾り山と舁き山（一年中・博多駅の前。場所は Config.WORLD_CLOCK.EVENTS の yamakasa の kazari・kaki と同じ）。
    # 質感の画像つきの別メッシュ（YAMAKASA_ACC・Landmark_Yamakasa）。Luau の TownEvents は、このメッシュがあるとき、当たりと看板だけを作り、
    # FukuokaTown は、行事（yamakasa）を出していないとき、このメッシュをかくす
    lm_kazariyama(YAMAKASA_ACC, -98, 78)
    lm_kakiyama(YAMAKASA_ACC, -98, 70)
    # 駅と駅前（TOWN-003: 国土交通省 PLATEAU の実物の形と高さ・博多口の広場とビル）。駅ビルの西の面（博多口）に大きな時計
    build_plateau_buildings(m, PLATEAU_HAKATA, "hk", (TOWN_PLATEAU["hakata"]["station"]["x"], TOWN_PLATEAU["hakata"]["station"]["z"]))  # TOWN-015
    _m0, _g0 = m, g
    with brk("station", m, g, "博多駅") as (m, g):  # TOWN-015: 駅の時計（駅ビルは PLATEAU の建物の 1 つ・同じ id）
        st = TOWN_PLATEAU["hakata"]["station"]
        fx, zc, yc = st["x"], st["z"], st["h"] * 0.62
        for (r, x0, x1, c) in ((2.7, fx, fx + 0.35, (60, 62, 74)), (2.45, fx + 0.35, fx + 0.42, (252, 252, 248))):
            ring = [(zc + r * math.cos(2 * math.pi * i / 24), yc + r * math.sin(2 * math.pi * i / 24)) for i in range(24)]
            m.ao = False
            m.poly([(x1, y, z) for (z, y) in ring], c, (1, 0, 0))
            for i in range(24):
                a_, b_ = ring[i], ring[(i + 1) % 24]
                m.poly([(x0, a_[1], a_[0]), (x0, b_[1], b_[0]), (x1, b_[1], b_[0]), (x1, a_[1], a_[0])], c, (0, a_[1] - yc, a_[0] - zc), True)
        for i in range(12):
            a_ = 2 * math.pi * i / 12
            z_, y_ = zc + 2.1 * math.sin(a_), yc + 2.1 * math.cos(a_)
            m.poly([(fx + 0.44, y_ - 0.12, z_ - 0.12), (fx + 0.44, y_ - 0.12, z_ + 0.12), (fx + 0.44, y_ + 0.12, z_ + 0.12), (fx + 0.44, y_ + 0.12, z_ - 0.12)], (40, 40, 50), (1, 0, 0))
        m.poly([(fx + 0.45, yc - 0.1, zc - 0.15), (fx + 0.45, yc - 0.1, zc + 0.15), (fx + 0.45, yc + 1.5, zc + 0.15), (fx + 0.45, yc + 1.5, zc - 0.15)], (40, 40, 50), (1, 0, 0))
        m.poly([(fx + 0.45, yc - 0.15, zc), (fx + 0.45, yc + 0.15, zc), (fx + 0.45, yc + 0.15, zc + 1.9), (fx + 0.45, yc - 0.15, zc + 1.9)], (40, 40, 50), (1, 0, 0))
        m.ao = True
    m, g = _m0, _g0
    m.mark()
    # TOWN-007 段階 4（7 つ目）: 駅の正面の 1 階のガラスとひさし（2 つ目の目立つ物のメッシュ）。時計の下（y 6.6 より下）だけ。
    # ひさしの柱は見た目だけ（当たりなし・太さ 0.44）
    with brk("station", LANDMARK2_ACC, None, "博多駅") as (_lm, _):  # TOWN-015
        lm_station_front(_lm, fx, 80.0, 133.0)
    # 高架の線路（柱・架線の柱）。こわれない
    tbox(m, -169, -162, 2.2, 3, 46, 134, "concrete", 6, 0.8, (226, 226, 228), top="concrete", tcw=4, tch=8)
    box(m, -169, -162, 2.15, 2.2, 46, 134, (150, 150, 154), bottom=True)
    for z in range(50, 134, 12):
        cbox(m, -165.5, z, 2.4, 2.0, 0, 2.2, (160, 160, 166))
        cyl(m, -168.6, z, 3, 6.4, 0.1, (110, 114, 122), seg=5)
        rod(m, (-168.6, 6.2, z), (-164.4, 6.2, z), 0.07, (110, 114, 122), seg=4)
    for x in (-166.4, -164.6):
        box(m, x - 0.08, x + 0.08, 3, 3.12, 46, 134, (110, 104, 100))
    # 止まっている白い新幹線は消した（TOWN-011 の走る新幹線と重なるため。2026-11-30）
    m.mark()
    # お祭りの神社（鳥居・社殿・灯ろう・かざり山）
    m.ao = False
    tplane(m, -98, -70, 44, 64, 0.05, "sand", 5, (250, 244, 232))  # 境内の砂利
    plane(m, -87.5, -84.5, 44, 54, 0.07, (200, 196, 186))
    m.ao = True
    torii(m, -86, 47, 5, 5, RED, "z")
    shrine(m, -86, 58, 9, 6, 3.4)
    box(m, -88.5, -83.5, 0, 0.3, 53.6, 54.4, STONE)
    rod(m, (-89.4, 3.6, 54.6), (-82.6, 3.6, 54.6), 0.22, (226, 214, 170), seg=6)
    lantern(m, -90, 50)
    lantern(m, -82, 50)
    tree(m, -95, 60, "dark", seed=13)
    tree(m, -95, 48, "round", 0.9, seed=14)
    # かざり山（台・かつぎ棒・だんだんの色の山・金のかざり）
    box(m, -76.6, -73.4, 0.5, 1.3, 52.4, 55.6, WOOD, bottom=True)
    for s in (-1.1, 1.1):
        rod(m, (-78.2, 0.9, 54 + s), (-71.8, 0.9, 54 + s), 0.13, (120, 86, 60), seg=6)
    for s in (-1.4, 1.4):
        for t in (-1.4, 1.4):
            cbox(m, -75 + s, 54 + t, 0.22, 0.22, 0, 0.5, WOOD)
    tiers = ((1.3, 1.3, 4.0, (220, 70, 60)), (1.1, 4.0, 6.5, (236, 190, 70)), (0.9, 6.5, 9.0, (70, 124, 204)), (0.6, 9.0, 11.0, (240, 150, 180)))
    for i, (hw, y0, y1, c) in enumerate(tiers):
        frustum(m, -75, 54, y0, y1, hw * 1.25, hw * 0.95, c, seg=8, smooth=False, start=math.pi / 8)
        cyl(m, -75, 54, y1 - 0.25, y1, hw * 1.35, GOLD, seg=8, start=math.pi / 8)
        for k in range(4):
            a = math.pi / 4 + k * math.pi / 2
            sphere(m, -75 + hw * 1.25 * math.cos(a), (y0 + y1) / 2, 54 + hw * 1.25 * math.sin(a), 0.32, 0.32, 0.32, (250, 250, 250) if i % 2 else (90, 170, 120), seg=6, rings=3)
    sphere(m, -75, 11.7, 54, 0.7, 0.7, 0.7, GOLD, seg=8, rings=5)
    m.mark()
    lm_pagoda(LANDMARK_ACC, -84, 86)  # TOWN-007 段階 4: 五重の塔も、質感の画像つきの目立つ物のメッシュへ（前の pagoda と同じ大きさ）
    lantern(m, -80.2, 82.6)
    lantern(m, -87.8, 82.6)
    m.mark()
    # 運河のまち（まるくカーブした色の建物・運河・ふん水・歩く橋）
    m.ao = False
    plane(m, -140, -112, 58, 63, 0.1, (96, 190, 232))
    m.ao = True
    for ci, (x0, x1, z0, z1, h, c) in enumerate(((-136, -126, 46, 56, 8, (214, 86, 80)), (-126, -114, 47, 55, 6, (240, 150, 150)), (-138, -128, 65, 74, 7, (244, 220, 170)), (-126, -114, 65, 73, 5, (232, 150, 96)))):
        _m0, _g0 = m, g
        with brk("canal%d" % (ci + 1), m, g, "運河のまちの建物") as (m, g):  # TOWN-015
            tbox(m, x0, x1, 0, h, z0, z1, "concrete", 3.0, 2.4, c, top="rooftop", tcw=6, tch=6, top_col=shade(c, 0.9))
            zf = z1 if z1 < 60 else z0  # 運河の側の面
            cyl(m, (x0 + x1) / 2, zf, 0, h, (x1 - x0) * 0.32, shade(c, 1.06), seg=14, top=shade(c, 0.8))
            windows(g, x0, x1, z0, z1, 1.0, h - 0.4, col=(250, 240, 200), floor=1.7, pitch=1.7, win=(0.9, 0.9), faces="xX" + ("z" if z1 < 60 else "Z"))
            for k in range(3):
                y = 1.9 + k * 1.7
                if y < h - 0.5:
                    box(m, x0 - 0.3, x1 + 0.3, y, y + 0.14, zf - (0.9 if z1 >= 60 else -0.0), zf + (0.9 if z1 < 60 else 0.0), (250, 250, 250))
        m, g = _m0, _g0
    box(m, -127.5, -124.5, 0.4, 0.6, 56.5, 64.5, (250, 250, 250), bottom=True)
    for z in (57, 64):
        rod(m, (-127.4, 1.3, z), (-124.6, 1.3, z), 0.08, (250, 250, 250), seg=5)
    for x in (-134, -119):
        cyl(m, x, 60.5, 0.1, 0.4, 1.0, STONE, seg=10)
        frustum(m, x, 60.5, 0.4, 2.2, 0.28, 0.06, (220, 244, 252), seg=6)
    m.mark()
    # アーケード（まるい屋根のほね・すけた屋根は Luau の飾りに代えて、ここで作る）
    for z in range(65, 99, 4):
        for x in (-72.6, -66.4):
            cyl(m, x, z, 0, 4.2, 0.16, (200, 200, 204), seg=6)
        prev = None
        for i in range(9):
            a = math.pi * i / 8
            p = (-69.5 - 3.1 * math.cos(a), 4.2 + 1.5 * math.sin(a), z)
            if prev:
                rod(m, prev, p, 0.1, (200, 200, 204), seg=4)
            prev = p
    was = g.ao
    g.ao = False
    for i in range(8):
        a0, a1 = math.pi * i / 8, math.pi * (i + 1) / 8
        p0 = (-69.5 - 3.1 * math.cos(a0), 4.25 + 1.5 * math.sin(a0))
        p1 = (-69.5 - 3.1 * math.cos(a1), 4.25 + 1.5 * math.sin(a1))
        quad = [(p0[0], p0[1], 64), (p1[0], p1[1], 64), (p1[0], p1[1], 98), (p0[0], p0[1], 98)]
        g.poly(quad, (206, 232, 244), (0, 1, 0), True)
        g.poly(quad, (190, 216, 230), (0, -1, 0), True)
    g.ao = was
    for z in (68, 76, 84, 92):
        cbox(m, -74.2, z, 1.6, 3.0, 0, 2.6, [(250, 220, 170), (220, 236, 240), (248, 210, 200), (224, 240, 214)][(z // 8) % 4], top=(200, 96, 84))
    m.mark()
    # 中洲の川ぞいの屋台（那珂川の東の岸）は、TOWN-009 中洲でくり返し部品（build_town_props.py の prop_yatai・8 台）に置きかえた
    fill_buildings(m, g, "Hakata", "Bldg")
    fill_buildings(m, g, "Hakata", "House", kind="house")
    # 空港（滑走路・ターミナル・管制塔・飛行機）
    m.ao = False
    tplane(m, -162, -78, 189, 201, 0.08, "asphalt", 6, (200, 200, 205))
    for x in range(-152, -87, 16):
        plane(m, x - 3, x + 3, 194.6, 195.4, 0.1, LINE)
    for z in (190.2, 199.8):
        plane(m, -162, -78, z - 0.2, z + 0.2, 0.1, LINE)
    for k in range(6):
        plane(m, -160.5, -157, 190.6 + k * 1.7, 191.6 + k * 1.7, 0.1, LINE)
    tplane(m, -150, -108, 202, 212, 0.07, "concrete", 6, (220, 220, 220))
    m.ao = True
    _m0, _g0 = m, g
    with brk("terminal", m, g, "空港のターミナル") as (m, g):  # TOWN-015
        tbox(m, -150, -112, 0, 5, 212, 222, "glass", 4.0, 5.0, (255, 255, 255), top="rooftop", tcw=6, tch=6)
        box(g, -150.05, -111.95, 0.8, 4.2, 211.95, 212.0, (120, 170, 210))
        for k in range(13):
            box(m, -149.5 + k * 3.1, -149.3 + k * 3.1, 0, 5, 211.9, 212.0, (240, 244, 248))
        prev = None
        for i in range(13):
            t = i / 12
            zc = 211 + 12 * t
            y = 5 + 2.2 * math.sin(math.pi * t)
            if prev:
                quad = [(-151, prev[1], prev[0]), (-111, prev[1], prev[0]), (-111, y, zc), (-151, y, zc)]
                m.poly(quad, (250, 250, 250), (0, 1, 0), True)
                m.poly(quad, (200, 204, 210), (0, -1, 0), True)
            prev = (zc, y)
    m, g = _m0, _g0
    _m0, _g0 = m, g
    with brk("ctower", m, g, "空港の管制塔") as (m, g):  # TOWN-015
        frustum(m, -104, 216, 0, 12, 1.4, 1.0, (236, 236, 232), seg=10)
        frustum(g, -104, 216, 12, 14, 1.8, 2.5, (110, 160, 196), seg=10, smooth=False)
        cyl(m, -104, 216, 14, 14.4, 2.6, (236, 236, 232), seg=10)
        cyl(m, -104, 216, 14.4, 16, 0.08, (230, 230, 230), seg=4)
    m, g = _m0, _g0
    # 飛行機（胴体・つばさ・エンジン・尾つばさ）。TOWN-011: TRAFFIC_MOVES = True なら置かない（ゲームの中で 2 機が発着する）
    if not TRAFFIC_MOVES:
        body, y = (252, 252, 252), 2.6
        secs = ((-133, 0.3, 0.9), (-131, 0.9, 0.35), (-128, 1.35, 0.0), (-113, 1.35, 0.0), (-110.5, 1.0, -0.15), (-109, 0.3, -0.3))
        for i in range(len(secs) - 1):
            (xa, ra, da), (xb, rb, db) = secs[i], secs[i + 1]
            ring_a = [(xa, y + da + ra * math.sin(2 * math.pi * k / 10), 195 + ra * math.cos(2 * math.pi * k / 10)) for k in range(10)]
            ring_b = [(xb, y + db + rb * math.sin(2 * math.pi * k / 10), 195 + rb * math.cos(2 * math.pi * k / 10)) for k in range(10)]
            for k in range(10):
                a, b, c, d = ring_a[k], ring_a[(k + 1) % 10], ring_b[(k + 1) % 10], ring_b[k]
                m.poly([a, b, c, d], body, (0, (a[1] + b[1]) / 2 - y - (da + db) / 2, (a[2] + b[2]) / 2 - 195), True)
            if i == 0:
                m.poly(ring_a, body, (-1, 0, 0))
            if i == len(secs) - 2:
                m.poly(ring_b, body, (1, 0, 0))
        for s in (-1, 1):
            wing = [(-123.5, 195 + s * 1.2), (-119.5, 195 + s * 1.2), (-122.5, 195 + s * 10), (-124, 195 + s * 10)]
            prism(m, wing, y - 0.5, y - 0.3, (244, 244, 244), bottom=True)
            tail = [(-132.6, 195 + s * 0.4), (-130.6, 195 + s * 0.4), (-132.2, 195 + s * 3.6), (-133, 195 + s * 3.6)]
            prism(m, tail, y + 0.5, y + 0.65, (244, 244, 244), bottom=True)
            rod(m, (-123.5, y - 1.0, 195 + s * 4.2), (-120.6, y - 1.0, 195 + s * 4.2), 0.55, (200, 204, 210), seg=8)
            cyl(m, -121, 195 + s * 2.2, 0, y - 1.2, 0.1, (90, 94, 100), seg=4)
            sphere(m, -121, 0.35, 195 + s * 2.2, 0.35, 0.35, 0.2, (40, 40, 44), seg=6, rings=3)
        m.poly([(-133, y + 0.9, 195), (-130.2, y + 0.9, 195), (-131.8, y + 4.2, 195), (-133.2, y + 4.2, 195)], (60, 124, 204), (0, 0, 1))
        m.poly([(-133, y + 0.9, 195), (-130.2, y + 0.9, 195), (-131.8, y + 4.2, 195), (-133.2, y + 4.2, 195)], (60, 124, 204), (0, 0, -1))
        windows(g, -127, -114, 193.65, 196.35, y + 0.2, y + 0.7, col=(60, 80, 110), floor=0.6, pitch=0.9, win=(0.45, 0.4), faces="zZ")
        cyl(m, -111.5, 195, 0, y - 1.2, 0.1, (90, 94, 100), seg=4)
        sphere(m, -111.5, 0.35, 195, 0.35, 0.35, 0.2, (40, 40, 44), seg=6, rings=3)
    m.mark()
    # TOWN-009 博多 1: 駅前の道の街灯と信号（場所は assets/design/streets_hakata.json）。区切りなしで最後に足す（メッシュの数をふやさない）
    build_street_furniture(m, _streets(PLATEAU_HAKATA))
    # TOWN-009 博多 3: 駅ビルの屋上の庭（実物の駅ビルの屋上にある、花と緑の広場・小さな電車・展望テラスをもとに、自分で簡単な形にした。名前・ロゴなし）
    with brk("station", m, g, "博多駅") as (_sm, _):  # TOWN-015: 屋上の庭は駅といっしょに飛ぶ
        station_roof_garden(_sm)


def station_roof_garden(m):
    """博多駅ビルの屋上（PLATEAU の屋根の高さ 15.06・L 字の形）に、芝・花だん・木・小さな電車の線路と車両・展望テラスの手すり・小さな鳥居。
    上から見たとき「博多駅の屋根」と分かる目印にする（Grok の講評・仮説「博多は、いつも見える大きな駅の屋根」）。見た目だけ"""
    y = 15.06
    grass, path = (112, 172, 92), (214, 204, 182)
    # 西のかたまり（x -160〜-147・z 113〜137）と、東の細い所（x -144〜-134・z 78〜128）に芝と小道
    for (x0, x1, z0, z1) in ((-160.0, -147.5, 113.0, 137.5), (-144.5, -133.5, 77.5, 129.5)):
        box(m, x0, x1, y, y + 0.08, z0, z1, path)
        box(m, x0 + 0.6, x1 - 0.6, y + 0.08, y + 0.14, z0 + 0.6, z1 - 0.6, grass)
    # 花だん（色の帯）と木
    flowers = ((236, 120, 150), (250, 210, 80), (170, 110, 210), (250, 250, 250))
    for i, z in enumerate(range(116, 136, 4)):
        box(m, -158.5, -149.0, y + 0.14, y + 0.4, z, z + 1.2, (128, 96, 70))
        box(m, -158.3, -149.2, y + 0.4, y + 0.55, z + 0.1, z + 1.1, flowers[i % 4])
    for (x, z) in ((-157.5, 136.0), (-149.5, 136.0), (-142.5, 126.5), (-135.5, 80.0)):  # 4 本（まとめたメッシュの三角形の上限 110,000 に収めるため）
        tree(m, x, z, "round", 0.55, y0=y + 0.14, seed=int(x * 3 + z))
    # 小さな電車: 東の細い所に、細長い輪の線路と、3 両の車両（赤と白）
    import math as _m
    cx, cz, ra, rb = -139.0, 103.0, 3.2, 17.5
    pts = [(cx + ra * _m.cos(2 * _m.pi * i / 28), cz + rb * _m.sin(2 * _m.pi * i / 28)) for i in range(28)]
    for i in range(28):  # 線路は、芝の上の平たい帯（棒にすると三角形がふえる）
        a, b = pts[i], pts[(i + 1) % 28]
        dx, dz = b[0] - a[0], b[1] - a[1]
        ln = _m.hypot(dx, dz) or 1
        px, pz = -dz / ln * 0.12, dx / ln * 0.12
        m.poly([(a[0] - px, y + 0.17, a[1] - pz), (b[0] - px, y + 0.17, b[1] - pz), (b[0] + px, y + 0.17, b[1] + pz), (a[0] + px, y + 0.17, a[1] + pz)], (96, 92, 90), (0, 1, 0))
    for k in range(3):
        zc = cz - rb + 1.2 + k * 1.7
        box(m, cx + ra - 0.45, cx + ra + 0.45, y + 0.25, y + 0.95, zc - 0.75, zc + 0.75, (210, 50, 44) if k != 1 else (244, 240, 230), top=(60, 60, 66), bottom=True)
        box(m, cx + ra - 0.46, cx + ra + 0.46, y + 0.6, y + 0.8, zc - 0.6, zc + 0.6, (60, 80, 110))
    # 展望テラスの手すり（屋上の北のはし z 129.5〜131.5・東の細い所）と、小さな鳥居（線路の神社をもとに。名前なし）
    for x in [x * 0.5 for x in range(-288, -266)]:
        cyl(m, x, 131.2, y, y + 1.0, 0.05, (200, 204, 210), seg=4)
    rod(m, (-144.0, y + 1.0, 131.2), (-133.0, y + 1.0, 131.2), 0.06, (200, 204, 210), seg=4)
    torii(m, -153.5, 112.6, 1.6, 1.8, RED, "z", y0=y + 0.14)


# ---- 大濠・百道 ----------------------------------------------------------------------------------------
def swan(m, x, z):
    w = (252, 252, 252)
    sphere(m, x, -0.35, z, 2.0, 0.95, 1.3, w, seg=10, rings=5)
    sphere(m, x - 1.5, 0.3, z, 0.9, 0.7, 0.6, w, seg=6, rings=3)
    pts = [(x + 1.3, 0.1, z), (x + 1.9, 1.0, z), (x + 1.7, 1.9, z), (x + 2.0, 2.3, z)]
    for i in range(3):
        rod(m, pts[i], pts[i + 1], 0.28 - 0.03 * i, w, seg=6)
    sphere(m, x + 2.15, 2.4, z, 0.42, 0.36, 0.36, w, seg=6, rings=4)
    rod(m, (x + 2.45, 2.35, z), (x + 3.0, 2.2, z), 0.12, (240, 150, 50), seg=4)
    box(m, x - 0.9, x + 0.5, 0.2, 1.5, z - 0.9, z + 0.9, (120, 190, 230), bottom=True)
    box(m, x - 1.0, x + 0.6, 1.5, 1.65, z - 1.0, z + 1.0, (250, 250, 250), bottom=True)


def build_ohori(m, g):
    # 浜辺（砂・パラソル・ヤシ）
    m.ao = False
    tplane(m, 84, 188, 0, 14, 0.06, "sand", 7)  # TOWN-003: 砂の質感
    m.ao = True
    for r in rows("OhoriMomochi", "PalmTrunk"):
        palm(m, r["x"], r["z"], r["sx"], seed=int(r["x"]))
    for i, (x, z) in enumerate(((100, 4), (116, 5), (142, 4), (160, 5), (176, 4))):
        c = ((232, 90, 80), (70, 150, 210), (250, 200, 70), (90, 180, 140), (240, 130, 170))[i]
        cyl(m, x, z, 0, 2.6, 0.06, (240, 240, 240), seg=5)
        frustum(m, x, z, 2.2, 2.9, 1.7, 0.05, c, seg=8, smooth=False, bottom=True)
        box(m, x - 1.3, x - 0.5, 0.06, 0.12, z + 0.5, z + 2.1, (250, 250, 250))
    m.mark()
    build_plateau_buildings(m, PLATEAU_MOMOCHI, "mm")  # TOWN-003: 百道のオフィス街（国土交通省 PLATEAU の実物の形と高さ）
    m.mark()
    # 海のタワー（三角柱・鏡のガラス・展望台・アンテナ）
    _m0, _g0 = m, g
    with brk("seatower", m, g, "海のタワー") as (m, g):  # TOWN-015
        box(m, 125, 139, 0, 1.5, 19.5, 32.5, (226, 226, 222))
        box(m, 127, 137, 1.5, 3.2, 21.5, 30.5, (236, 236, 232))
        windows(g, 127, 137, 21.5, 30.5, 1.7, 3.0, floor=1.4, pitch=1.3, win=(1.0, 0.9))

        def tri(half, depth):
            return [(132, 26 - depth / 2), (132 + half, 26 + depth / 2), (132 - half, 26 + depth / 2)]

        prism(g, tri(3.2, 6.4), 3.2, 30, (150, 204, 236), top=(120, 150, 180))
        for y in range(5, 30, 2):
            prism(m, tri(3.25, 6.5), y - 0.05, y + 0.05, (214, 232, 244))
        prism(m, tri(3.6, 7.2), 23, 25.6, (96, 150, 196), top=(214, 232, 244))
        prism(g, tri(3.62, 7.24), 23.6, 25.0, (60, 90, 130))
        prism(g, tri(2.0, 4.0), 30, 33, (190, 222, 240), top=(214, 232, 244))
        cyl(m, 132, 26.4, 33, 39, 0.16, (236, 236, 236), seg=6)
        sphere(m, 132, 39.1, 26.4, 0.3, 0.3, 0.3, (232, 64, 50), seg=6, rings=3)
    m, g = _m0, _g0
    m.mark()
    # ドームと、となりの商業施設（TOWN-014）: 画像つきの 2 つ目の目立つ物のメッシュへ。海のタワーは、鏡のガラス（g）が夜に灯るので、今のまま
    with brk("dome", LANDMARK2_ACC, None, "ドーム") as (_lm, _):  # TOWN-015
        lm_dome(_lm)
    with brk("mall", LANDMARK2_ACC, None, "商業施設") as (_lm, _):  # TOWN-015
        lm_mall(_lm)
    m.mark()
    # 博物館（白い箱・鏡のガラスの正面・前のひろば）
    _m0, _g0 = m, g
    with brk("museum", m, g, "百道の博物館") as (m, g):  # TOWN-015: 前のひろばの床とふん水は残す
        tbox(m, 92, 112, 0, 4.5, 20, 30, "concrete", 4.0, 2.2, (250, 250, 246), top="rooftop", tcw=6, tch=6)
        box(g, 94, 110, 0.4, 4.0, 19.9, 20.0, (140, 186, 214))
        for k in range(9):
            box(m, 94 + k * 2 - 0.06, 94 + k * 2 + 0.06, 0.4, 4.0, 19.84, 19.92, (236, 236, 232))
        box(m, 91.6, 112.4, 4.5, 5.0, 19.2, 30.4, (250, 250, 246), bottom=True)
    m, g = _m0, _g0
    m.ao = False
    plane(m, 92, 112, 14.5, 20, 0.05, (224, 218, 204))
    m.ao = True
    cyl(m, 102, 17, 0, 0.4, 1.6, STONE, seg=12, top=(110, 196, 236))
    m.mark()
    # 大濠の池: ふちの散歩道・島 3 つ（しばふの丘・松）・橋 4 つ・浮見堂・スワン
    m.ao = False
    path = (222, 206, 170)
    for (x0, x1, z0, z1) in ((93, 171, 69, 72), (93, 171, 128, 131), (93, 96, 72, 128), (168, 171, 72, 128)):
        tplane(m, x0, x1, z0, z1, 0.05, "paving", 3, (250, 240, 220))
    m.ao = True
    for (z, r) in ((86, 6.5), (100, 5), (114, 6.5)):
        cyl(m, 132, z, -2.2, -0.05, r, (150, 140, 120), seg=20, cap=False)
        cyl(m, 132, z, -0.05, 0.02, r, (150, 196, 124), seg=20)
        plane(m, 130.4, 133.6, z - r + 0.4, z + r - 0.4, 0.04, path)
    tree(m, 135.5, 86, "pine", 0.9, seed=21)
    tree(m, 128.3, 88.5, "pine", 0.8, seed=22)
    tree(m, 135.2, 100, "pine", 0.8, seed=23)
    tree(m, 128.5, 114, "sakura", 0.8, seed=24)
    tree(m, 135.6, 116, "pine", 0.9, seed=25)
    for (z0, z1) in ((71, 80.6), (91.4, 96), (104, 108.6), (119.4, 129)):
        box(m, 130.2, 133.8, -0.5, 0.03, z0, z1, (204, 192, 170), bottom=True)
        for s in (130.35, 133.65):
            rod(m, (s, 1.0, z0), (s, 1.0, z1), 0.1, (176, 150, 120), seg=5)
            n = max(2, int((z1 - z0) / 2.2))
            for k in range(n + 1):
                cyl(m, s, z0 + (z1 - z0) * k / n, 0, 1.15, 0.13, (176, 150, 120), seg=5)
        cbox(m, 132, (z0 + z1) / 2, 0.6, 0.6, -2.2, -0.5, STONE)
    m.mark()
    # 浮見堂（池に浮かぶ赤い六角のあずまや）
    box(m, 118, 126.5, -0.4, 0.03, 84.4, 87.6, (204, 192, 170), bottom=True)
    hexa = [(117 + 3.5 * math.cos(math.pi / 3 * k), 86 + 3.5 * math.sin(math.pi / 3 * k)) for k in range(6)]
    prism(m, hexa, -0.4, 0.3, RED, top=(214, 196, 168), bottom=True)
    for k in range(6):
        a = math.pi / 3 * k
        cyl(m, 117 + 2.9 * math.cos(a), 86 + 2.9 * math.sin(a), 0.3, 3.3, 0.2, RED, seg=6)
        b = math.pi / 3 * (k + 1)
        rod(m, (117 + 2.9 * math.cos(a), 1.2, 86 + 2.9 * math.sin(a)), (117 + 2.9 * math.cos(b), 1.2, 86 + 2.9 * math.sin(b)), 0.08, RED, seg=4) if k not in (0, 5) else None
    for (y0, y1, r0, r1) in ((3.3, 3.5, 4.6, 4.5), (3.5, 4.4, 4.5, 2.2), (4.4, 5.6, 2.2, 0.25)):
        frustum(m, 117, 86, y0, y1, r0, r1, (84, 110, 100), seg=6, smooth=False, bottom=(y0 == 3.3))
    sphere(m, 117, 5.9, 86, 0.3, 0.42, 0.3, GOLD, seg=6, rings=4)
    for s in (-2.2, 2.2):
        cyl(m, 117 + s, 86, -2.2, -0.4, 0.25, STONE, seg=6)
    m.mark()
    swan(m, 110, 104)
    swan(m, 152, 92)
    for i, (x, z) in enumerate(((100, 68), (116, 67), (148, 67), (164, 68), (172, 84), (172, 116), (160, 133), (142, 134), (120, 134), (102, 133))):
        tree(m, x, z, "round" if i % 3 else "dark", seed=30 + i)
    for (x, z, yaw) in ((108, 70.5, 0), (156, 70.5, 0), (94.5, 100, 90), (169.5, 100, 90), (132, 129.8, 0)):
        bench(m, x, z, yaw)
    for (x, z) in ((94, 70), (170, 70), (94, 130), (170, 130), (126, 70), (138, 70)):
        lamp(m, x, z, 3.6)
    m.mark()
    # お城の石垣とやぐら（ななめの石垣・白い壁・2 だんの屋根・さくら）
    def stone_tier(x0, x1, z0, z1, y0, y1, inset, c):
        a = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
        b = [(x0 + inset, z0 + inset), (x1 - inset, z0 + inset), (x1 - inset, z1 - inset), (x0 + inset, z1 - inset)]
        outs = ((0, 0.3, -1), (1, 0.3, 0), (0, 0.3, 1), (-1, 0.3, 0))
        for k in range(4):
            p, q = a[k], a[(k + 1) % 4]
            r, s2 = b[(k + 1) % 4], b[k]
            # 石の目地（色を少し変えた帯に分ける）
            rowsN = 3
            for j in range(rowsN):
                t0, t1 = j / rowsN, (j + 1) / rowsN
                lerp = lambda u, v, t: (u[0] + (v[0] - u[0]) * t, u[1] + (v[1] - u[1]) * t)
                P0, Q0, P1, Q1 = lerp(p, s2, t0), lerp(q, r, t0), lerp(p, s2, t1), lerp(q, r, t1)
                cc = shade(c, 0.92 + 0.08 * ((j + k) % 2))
                # TOWN-003: 石垣の質感（ます目に分けて貼る）
                tquad(m, (P0[0], y0 + (y1 - y0) * t0, P0[1]), (Q0[0], y0 + (y1 - y0) * t0, Q0[1]), (Q1[0], y0 + (y1 - y0) * t1, Q1[1]), (P1[0], y0 + (y1 - y0) * t1, P1[1]),
                      "stone", 3.0, 1.0, shade((255, 255, 255), 0.92 + 0.08 * ((j + k) % 2)), outs[k])
        m.poly([(p[0], y1, p[1]) for p in b], (170, 176, 150), (0, 1, 0))

    stone_tier(53.4, 70.6, 113.4, 132.6, 0, 3, 0.6, (150, 150, 146))
    stone_tier(56.6, 67.4, 116.6, 129.4, 3, 5, 0.4, (160, 160, 154))
    _m0, _g0 = m, g
    with brk("yagura", m, g, "お城のやぐら") as (m, g):  # TOWN-015: 石垣（のぼれる段）は残す
        box(m, 59, 65, 5, 7.4, 119.5, 126.5, WHITE)
        box(m, 58.95, 65.05, 5, 5.9, 119.45, 126.55, (60, 58, 62))
        hip_roof(m, 62, 123, 7.4, 8.4, 9.4, 1.0, DARK, top_w=4.6, top_d=5.6, sag=0.4, lift=0.3, n=3, thick=0.2)
        box(m, 59.9, 64.1, 8.3, 9.9, 120.4, 125.6, WHITE)
        windows(m, 59.9, 64.1, 120.4, 125.6, 8.6, 9.6, col=(60, 58, 62), floor=1.0, pitch=1.4, win=(0.6, 0.5))
        hip_roof(m, 62, 123, 9.9, 6.4, 7.4, 1.7, DARK, top_w=0.3, top_d=3.6, sag=0.45, lift=0.35, n=4, thick=0.2)
        box(m, 61.8, 62.2, 11.5, 11.85, 121.0, 125.0, DARK)
        for z in (121.1, 124.9):
            cbox(m, 62, z, 0.3, 0.4, 11.6, 12.3, GOLD)
    m, g = _m0, _g0
    slab_between(m, (62, 0, 108.5), (62, 3, 114.4), 4, 0.6, (170, 168, 160))
    for k in range(6):
        t = (k + 0.5) / 6
        box(m, 60.05, 63.95, 3 * t - 0.02, 3 * t + 0.3, 108.5 + 5.9 * t - 0.1, 108.5 + 5.9 * t + 0.5, (186, 184, 176))
    for i, (x, z) in enumerate(((52, 112), (72, 112), (73, 124), (51, 128), (62, 135))):
        tree(m, x, z, "sakura", seed=40 + i)
    m.mark()
    fill_buildings(m, g, "OhoriMomochi", "House", kind="house")


# ---- 太宰府・宝満山 --------------------------------------------------------------------------------------
def ox(m, x, z):
    c = (124, 96, 64)
    box(m, x - 2.1, x + 2.1, 0, 0.6, z - 1.2, z + 1.2, STONE)
    m.base = 0.6
    sphere(m, x - 0.1, 1.4, z, 1.6, 0.85, 0.95, c, seg=10, rings=5)
    worn = (184, 150, 98)  # TOWN-009 太宰府: 頭はたくさんなでられて、すりへって明るい色（Grok の講評）
    sphere(m, x + 1.5, 1.6, z, 0.62, 0.55, 0.55, worn, seg=8, rings=4)
    sphere(m, x + 2.0, 1.45, z, 0.32, 0.28, 0.34, shade(worn, 0.9), seg=6, rings=3)
    for s in (-1, 1):
        rod(m, (x + 1.5, 2.0, z + s * 0.35), (x + 1.75, 2.35, z + s * 0.75), 0.08, (230, 220, 190), seg=4)
        sphere(m, x + 0.9, 0.85, z + s * 0.75, 0.5, 0.25, 0.3, c, seg=6, rings=3)
        sphere(m, x - 1.0, 0.85, z + s * 0.8, 0.55, 0.25, 0.3, c, seg=6, rings=3)
    m.base = 0.0


HOMAN_BULGE = 0.85  # TOWN-009 宝満山: 岩はだが、当たりの壁より外へ出る最大の長さ（体がめりこんで見えにくいように 1 より小さく）


def build_dazaifu(m, g):
    # 参道（しき石）・石の鳥居・灯ろう・うめ・うしの像
    m.ao = False
    tplane(m, 15, 25, 150, 172, 0.05, "paving", 2.5, (226, 222, 214))  # TOWN-003: 参道のしき石
    tplane(m, 0, 40, 188, 244, 0.05, "sand", 6, (255, 250, 240))  # 境内の砂利
    tplane(m, 16.5, 23.5, 188.8, 222, 0.07, "paving", 2.5, (226, 222, 214))
    plane(m, 25, 58, 153.5, 159.5, 0.05, (222, 206, 170))
    m.ao = True
    torii(m, 20, 155, 7, 7, (178, 176, 170), "z", stone=True)
    for z in (159, 164, 169):
        lantern(m, 14, z)
        lantern(m, 26, z)
    lantern(m, 13, 204, s=1.2)
    lantern(m, 27, 204, s=1.2)
    # 参道の両わきの木 4 本は、TOWN-009 太宰府で参道の店（くり返し部品 shop_a・shop_b）に場所をゆずり、梅の木（くり返し部品 plum）を店のうしろと境内に植えた
    ox(m, 40.5, 166)
    m.mark()
    # 池の 3 つの橋（まるい橋・平らな橋・まるい橋）。当たりの板と同じ折れ線の上に、細かい弧をのせる
    def arc(z0, y0, z1, y1, peak):
        pts = []
        for i in range(9):
            t = i / 8
            pts.append((z0 + (z1 - z0) * t, y0 + (y1 - y0) * t + (peak - max(y0, y1)) * math.sin(math.pi * t)))
        return pts
    arc_bridge(m, 20, arc(171.2, 0, 178.8, 0.5, 2.1), 5, RED)
    arc_bridge(m, 20, [(178.8, 0.5), (181.2, 0.5)], 5, RED)
    arc_bridge(m, 20, arc(181.2, 0.5, 188.8, 0, 2.1), 5, RED)
    box(m, 18, 22, -2.2, 0.0, 178.8, 181.2, STONE)
    for (x, z) in ((8, 176), (30, 184), (12, 185)):
        sphere(m, x, -0.75, z, 1.1, 0.12, 0.9, (120, 180, 110), seg=8, rings=2)
    m.mark()
    # TOWN-007 段階 4（10 個目）: 楼門・本殿・回廊は、2 つ目の目立つ物のメッシュへ（KawaraAcc: こい灰の屋根に瓦の絵）。
    # 本殿の茶色の屋根（ひわだぶき）は、瓦ではないので色のまま
    m_area, m = m, LANDMARK2_ACC
    # 楼門（2 階だての赤い門・くぐれる）
    for (x0, x1) in ((12.5, 16.5), (23.5, 27.5)):
        box(m, x0, x1, 0, 5, 192.5, 195.5, RED)
        box(m, x0 - 0.1, x1 + 0.1, 0, 0.5, 192.4, 195.6, STONE)
        box(m, x0 + 0.5, x1 - 0.5, 1.2, 4.0, 192.44, 195.56, WHITE)
    for x in (16.9, 23.1):
        for z in (192.7, 195.3):
            cyl(m, x, z, 0, 5, 0.32, RED, seg=8)
    box(m, 12.5, 27.5, 5, 6, 192.5, 195.5, RED, bottom=True)
    box(m, 16.5, 23.5, 4.45, 5.0, 193.75, 194.25, (226, 214, 170), bottom=True)
    hip_roof(m, 20, 194, 6, 20, 8, 1.2, DARK, top_w=13, top_d=3.2, sag=0.45, lift=0.5, n=4, thick=0.25)
    box(m, 14, 26, 7.1, 9.2, 192.8, 195.2, WHITE)
    for k in range(7):
        cbox(m, 14.2 + k * 1.93, 194, 0.3, 2.5, 7.1, 9.2, RED)
    box(m, 13.6, 26.4, 7.1, 7.5, 192.4, 195.6, RED)
    hip_roof(m, 20, 194, 9.2, 18, 7.6, 2.3, DARK, top_w=11, top_d=0.5, sag=0.5, lift=0.6, n=5, thick=0.25)
    box(m, 14.3, 25.7, 11.4, 11.8, 193.75, 194.25, DARK)
    for x in (14.4, 25.6):
        cbox(m, x, 194, 0.3, 0.6, 11.5, 12.4, GOLD)
    m.mark()
    # 本殿（大きなそり屋根・正面のひさし・回廊・うめ）
    box(m, 9.4, 30.6, 0, 0.6, 223.4, 234.6, STONE)
    box(m, 10, 30, 0.6, 5.6, 224, 234, WHITE)
    for k in range(9):
        cbox(m, 10 + k * 2.5, 223.98, 0.42, 0.42, 0.6, 5.6, RED)
        cbox(m, 10 + k * 2.5, 234.02, 0.42, 0.42, 0.6, 5.6, RED)
    for z in (224, 226.5, 229, 231.5, 234):
        cbox(m, 9.98, z, 0.42, 0.42, 0.6, 5.6, RED)
        cbox(m, 30.02, z, 0.42, 0.42, 0.6, 5.6, RED)
    box(m, 9.9, 30.1, 4.9, 5.6, 223.9, 234.1, RED)
    box(m, 9.92, 30.08, 0.6, 1.5, 223.92, 234.08, (150, 60, 50))
    for k in range(4):
        box(m, 12.9 + k * 5 - 0.9, 12.9 + k * 5 + 0.9, 1.7, 4.6, 223.9, 223.95, (96, 60, 44)) if k in (1, 2) else box(m, 12.9 + k * 5 - 0.9, 12.9 + k * 5 + 0.9, 2.2, 4.4, 223.9, 223.95, (226, 214, 170))
    roof = (98, 70, 56)
    hip_roof(m, 20, 229, 5.6, 25.5, 15, 4.4, roof, top_w=13, top_d=0.6, sag=0.55, lift=0.9, n=6, thick=0.4)
    box(m, 13.2, 26.8, 9.85, 10.4, 228.65, 229.35, roof)
    for x in (13.4, 26.6):
        cbox(m, x, 229, 0.4, 0.9, 9.9, 11.2, GOLD)
    for k in range(5):
        cbox(m, 15.5 + k * 2.25, 229, 0.5, 1.2, 10.4, 10.75, GOLD)
    box(m, 15, 25, 0, 0.3, 220, 223.4, STONE)
    box(m, 15.5, 24.5, 0.3, 0.6, 221.2, 223.4, STONE)
    for x in (16.5, 23.5):
        cyl(m, x, 220.6, 0, 4.2, 0.3, RED, seg=8)
    hip_roof(m, 20, 221.6, 4.2, 10.5, 6.2, 1.9, roof, top_w=0.4, top_d=4.4, sag=0.5, lift=0.5, n=4, thick=0.25)
    rod(m, (16.6, 3.9, 220.5), (23.4, 3.9, 220.5), 0.2, (226, 214, 170), seg=6)
    cbox(m, 20, 222.6, 2.2, 1.0, 0.6, 1.4, (120, 86, 60))
    # 回廊（楼門から本殿の左右へ・白い壁と赤い柱・瓦の屋根）
    for (x0, x1, z0, z1, rd) in ((1, 2.6, 196, 232, "z"), (37.4, 39, 196, 232, "z"), (1, 12.5, 193.2, 194.8, "x"), (27.5, 39, 193.2, 194.8, "x")):
        box(m, x0, x1, 0, 2.6, z0, z1, WHITE)
        box(m, x0 - 0.04, x1 + 0.04, 0, 0.7, z0 - 0.04, z1 + 0.04, (150, 60, 50))
        gable(m, (x0 + x1) / 2, (z0 + z1) / 2, 2.6, (x1 - x0) + (1.4 if rd == "z" else 0.4), (z1 - z0) + (0.4 if rd == "z" else 1.4), 0.9, DARK, ridge=rd, wall=WHITE, sag=0.3, thick=0.15)
        n = int(max(x1 - x0, z1 - z0) / 3)
        for k in range(n + 1):
            t = k / n
            if rd == "z":
                cbox(m, x0 + (0 if x0 < 20 else 1.6) + (1.64 if x0 < 20 else -1.64), z0 + (z1 - z0) * t, 0.3, 0.3, 0, 2.6, RED)
            else:
                cbox(m, x0 + (x1 - x0) * t, z1 + 0.04, 0.3, 0.3, 0, 2.6, RED)
    tree(m, 31, 217, "white", 1.3, seed=54)
    tree(m, 9, 217, "plum", 1.2, seed=55)
    for (x0, x1, z0, z1) in ((28.8, 33.2, 214.9, 215.1), (28.8, 33.2, 218.9, 219.1), (28.8, 29.0, 215, 219), (33.0, 33.2, 215, 219)):
        box(m, x0, x1, 0.5, 0.65, z0, z1, RED)
    for x in (28.9, 33.1):
        for z in (215, 219):
            cbox(m, x, z, 0.2, 0.2, 0, 0.8, RED)
    m = m_area
    m.mark()
    # 青いなみの屋根の博物館（ガラスの壁・なみの形の屋根）
    _m0, _g0 = m, g
    with brk("dzmuseum", m, g, "太宰府の博物館") as (m, g):  # TOWN-015
        box(g, -42, -10, 0, 6, 214, 234, (160, 200, 226), top=(190, 196, 204))
        for k in range(17):
            box(m, -42 + k * 2 - 0.06, -42 + k * 2 + 0.06, 0, 6, 213.94, 234.06, (236, 240, 244))
        box(m, -42.1, -9.9, 0, 0.6, 213.9, 234.1, (150, 156, 166))
        NX, NZ = 16, 8
        def wave(i, j):
            x = -45 + 38 * i / NX
            z = 211.5 + 25 * j / NZ
            edge = math.sin(math.pi * i / NX) * math.sin(math.pi * j / NZ)
            y = 6.2 + 2.6 * (edge ** 0.5) + 0.9 * math.sin(i * 0.9) * math.sin(math.pi * j / NZ)
            return (x, y, z)
        for i in range(NX):
            for j in range(NZ):
                quad = [wave(i, j), wave(i + 1, j), wave(i + 1, j + 1), wave(i, j + 1)]
                m.poly(quad, (60, 112, 192) if (i + j) % 2 else (70, 124, 204), (0, 1, 0), True)
                m.poly(quad, (50, 90, 150), (0, -1, 0), True)
    m, g = _m0, _g0
    m.mark()
    fill_buildings(m, g, "DazaifuHoman", "House", kind="old")

    # 宝満山（TOWN-003: 段の外形は国土地理院の標高タイルの等高線から作った多角形・src/shared/HomanShape.json。
    # 当たりは Luau の同じ多角形の板。見た目は、石がきの段々・しばふ・石段・木）
    HS = json.load(open(os.path.normpath(os.path.join(ROOT, "..", "..", "src", "shared", "HomanShape.json")), encoding="utf-8"))
    cx, cz, STEP, DIRS, T = HS["cx"], HS["cz"], HS["step"], HS["dirs"], HS["tiers"]
    R = T  # 段の数（len(R)）は前と同じ 9

    def polar(r, deg):
        a = math.radians(deg)
        return cx + r * math.cos(a), cz + r * math.sin(a)

    def r_at(k, deg):
        """段 k（0 から）の、角度 deg の半径（多角形の辺の上。dem_homan.py と同じ）"""
        row = T[k]
        t = (deg % 360) / (360.0 / DIRS)
        i = int(t) % DIRS
        a0, a1 = math.radians(360.0 * i / DIRS), math.radians(360.0 * (i + 1) / DIRS)
        r0, r1 = row[i], row[(i + 1) % DIRS]
        p0 = (r0 * math.cos(a0), r0 * math.sin(a0))
        ex, ez = r1 * math.cos(a1) - p0[0], r1 * math.sin(a1) - p0[1]
        d = (math.cos(math.radians(deg)), math.sin(math.radians(deg)))
        den = d[0] * ez - d[1] * ex
        if abs(den) < 1e-9:
            return (r0 + r1) / 2
        return (p0[0] * ez - p0[1] * ex) / den

    def vert(k, i, y, shrink=0.0):
        a = math.radians(360.0 * (i % DIRS) / DIRS)
        r = T[k][i % DIRS] - shrink
        return (cx + r * math.cos(a), y, cz + r * math.sin(a))

    for k in range(len(T)):
        t = k / (len(T) - 1)
        grass = (118 - 30 * t, 176 - 34 * t, 100 - 12 * t) if k < len(T) - 1 else (150, 160, 140)
        y0, y1 = k * STEP, (k + 1) * STEP
        m.base = y0
        # TOWN-009 宝満山: 石がきの平らな壁を、でこぼこの岩はだにする（当たりの壁は前と同じ所）。上のふちは当たりと同じで、足もとほど外へ出る（最大 HOMAN_BULGE）。
        # 上のふちから草が、長さを 1 か所ずつ変えてたれる（段の横の線をかくす）。下の段は土の色・上の段は岩の色（Grok の講評・仮説）
        cols = 3 if k < 3 else 2
        rock = mix((136, 110, 84), (146, 146, 142), min(1.0, t * 1.5))
        pts_on = []
        for i in range(DIRS):
            p0, p1 = vert(k, i, 0), vert(k, i + 1, 0)
            for c_ in range(cols):
                pts_on.append((p0[0] + (p1[0] - p0[0]) * c_ / cols, p0[2] + (p1[2] - p0[2]) * c_ / cols))
        rows = []
        for j, (px, pz) in enumerate(pts_on):
            rr = random.Random(9000 + k * 500 + j)
            dx, dz = px - cx, pz - cz
            dl = math.hypot(dx, dz)
            dx, dz = dx / dl, dz / dl
            foot = rr.uniform(0.45, HOMAN_BULGE)
            levels = ((y1, 0.0), (y1 - rr.uniform(0.5, 1.9), rr.uniform(0.05, 0.22)), (y0 + rr.uniform(2.0, 2.8), foot * rr.uniform(0.35, 0.75)),
                      (y0 + rr.uniform(0.7, 1.4), foot * rr.uniform(0.7, 1.0)), (y0, foot))
            rows.append([(px + dx * o, y, pz + dz * o) for (y, o) in levels])
        for j in range(len(rows)):
            r0_, r1_ = rows[j], rows[(j + 1) % len(rows)]
            mid = (r0_[0][0] + r1_[0][0] - 2 * cx, 0, r0_[0][2] + r1_[0][2] - 2 * cz)
            for n_ in range(4):
                col = shade(grass, 0.8 + 0.06 * (j % 3)) if n_ == 0 else shade(rock, (0.0, 1.08, 0.98, 0.86)[n_] * (0.93 + 0.05 * ((j * 7 + n_ * 3 + k) % 4)))
                # 4 つの角が平らでないので、三角形に分ける（向きを交ごに変える）
                q = (r0_[n_], r1_[n_], r1_[n_ + 1], r0_[n_ + 1])
                tris_ = ((q[0], q[1], q[2]), (q[0], q[2], q[3])) if (j + n_) % 2 else ((q[0], q[1], q[3]), (q[1], q[2], q[3]))
                for tri_ in tris_:
                    m.poly(list(tri_), col, mid)
        for i in range(DIRS):
            c = shade(grass, 0.95 + 0.1 * ((i * 5 + k) % 3) / 2)
            pts = [vert(k, i, y1), vert(k, i + 1, y1)]
            if k + 1 < len(T):
                pts += [vert(k + 1, i + 1, y1, 0.2), vert(k + 1, i, y1, 0.2)]
            else:
                pts += [(cx, y1, cz)]
            tr = tile_rect("grass")  # 段の上の芝の質感
            uvs = [(tr[0], tr[1]), (tr[2], tr[1]), (tr[2], tr[3]), (tr[0], tr[3])][:len(pts)]
            m.poly(pts, shade(c, 1.08) if k < len(T) - 1 else c, (0, 1, 0), uv=uvs if k < len(T) - 1 else None)  # 明るすぎた緑をおさえた（前は 1.35）
        m.mark()
    m.base = 0.0
    # 登り口の坂と石段（当たりの板と同じ線。見た目は段）
    stone = (190, 186, 176)

    def steps(a, b, width, n):
        A, B = Vector(a), Vector(b)
        d = B - A
        side = Vector((d.z, 0, -d.x)).normalized() * (width / 2)
        for i in range(n):
            t0, t1 = i / n, (i + 1) / n
            p0, p1 = A + d * t0, A + d * t1
            yt = (p0.y + p1.y) / 2  # 当たりの坂の板をはさんで上下に半分ずつ
            q = [(p0.x - side.x, yt, p0.z - side.z), (p0.x + side.x, yt, p0.z + side.z), (p1.x + side.x, yt, p1.z + side.z), (p1.x - side.x, yt, p1.z - side.z)]
            m.poly(q, shade(stone, 0.96 + 0.06 * (i % 2)), (0, 1, 0))
            m.poly([(q[0][0], yt - (p1.y - p0.y), q[0][2]), (q[1][0], yt - (p1.y - p0.y), q[1][2]), q[1], q[0]], shade(stone, 0.8), (-d.x, 0, -d.z))
            for s in (0, 1):
                lo = q[s], q[3 - s]
                m.poly([(lo[0][0], A.y - 0.5, lo[0][2]), (lo[1][0], A.y - 0.5, lo[1][2]), lo[1], lo[0]], shade(stone, 0.86), tuple(side * (1 if s else -1)))

    ENTRY = HS["entry"]
    r1e = r_at(0, ENTRY)
    ax, az = polar(r1e + 13, ENTRY)
    bx, bz = polar(r1e - 0.4, ENTRY)
    steps((ax, 0, az), (bx, STEP, bz), 6, 20)  # 段を細かくして、当たりの坂の板とのずれを小さくする（最大 0.125 studs）
    STAIR = HS["stair"]
    start_r = r_at(1, STAIR) + 4.2
    for k in range(1, len(R)):
        end_r = r_at(k, STAIR) - 0.1
        x0, z0 = polar(start_r, STAIR)
        x1, z1 = polar(end_r, STAIR)
        m.base = k * STEP
        steps((x0, k * STEP, z0), (x1, (k + 1) * STEP, z1), 5, 20)
        for s in (-2.6, 2.6):
            sa = math.radians(STAIR)
            px, pz = x0 - s * math.sin(sa), z0 + s * math.cos(sa)
            cyl(m, px, pz, k * STEP, k * STEP + 1.5, 0.16, (150, 110, 76), seg=5)
        start_r = end_r
    m.base = 0.0
    m.mark()
    # 山道: 1 段目の上の、登り口の坂から石段の始まりまでの土の道（鳥居をくぐる。夜も見えるように明るい土の色）
    m.ao = False
    trail_start = r_at(1, STAIR) + 4.2
    # 坂の上 → 鳥居のまん中までまっすぐ → 曲がって石段の始まりへ
    gate, turn, goal = polar(r1e - 5, ENTRY), polar(r1e - 9, ENTRY), polar(trail_start + 0.3, STAIR)
    edge = [polar(r1e - 0.4, ENTRY), polar(r1e - 2.7, ENTRY)]
    for i in range(9):
        u = i / 8
        edge.append(tuple((1 - u) ** 2 * gate[n_] + 2 * u * (1 - u) * turn[n_] + u * u * goal[n_] for n_ in (0, 1)))
    for i in range(10):
        quad = []
        for (n_, w_) in ((i, -1), (i, 1), (i + 1, 1), (i + 1, -1)):
            a_, b_ = edge[max(0, n_ - 1)], edge[min(10, n_ + 1)]
            ex_, ez_ = b_[0] - a_[0], b_[1] - a_[1]
            el_ = math.hypot(ex_, ez_)
            hw = 2.0 + 0.25 * ((n_ * 5) % 3 - 1)
            quad.append((edge[n_][0] - ez_ / el_ * hw * w_, STEP + 0.05, edge[n_][1] + ex_ / el_ * hw * w_))
        m.poly(quad, (206, 178, 132) if i % 2 else (198, 170, 126), (0, 1, 0))
    m.ao = True
    tx, tz = polar(r1e - 5, ENTRY)
    torii(m, tx, tz, 4.5, 4.5, RED, "z", y0=STEP)
    sx, sz = polar(HS["shrine_r"], HS["shrine"])
    shrine(m, sx, sz, 6, 5, 2.6, y0=STEP, ridge="z")
    lantern(m, sx - 1.5, sz - 4.4, y0=STEP)
    lantern(m, sx + 2.5, sz - 4.0, y0=STEP)
    for i, deg in enumerate((184, 190, 207, 213, 178)):
        ri, ro = r_at(1, deg), r_at(0, deg)
        mx, mz = polar(ri + (ro - ri) * (0.3 + ((i + 1) % 3) * 0.2), deg)  # Luau と同じ（i は 1 から数える）
        tree(m, mx, mz, "maple2" if (i + 1) % 2 == 0 else "maple", 1.0, y0=STEP, seed=60 + i)
    m.mark()
    # 山の木（Luau と同じ位置。緑は針葉樹と広葉樹・オレンジはもみじ）
    for i, r in enumerate(HS["trees"]):
        kind = "maple" if r["maple"] else ("conifer" if i % 3 else "dark")
        tree(m, r["x"], r["z"], kind, r["s"] / 4.2, y0=r["k"] * STEP, seed=70 + i)
    # ここから先は区切らない（TOWN-009 宝満山: 岩はだで三角形がふえ、区切るとまとめたメッシュが 1 つふえて上限の 21 をこえる）
    # てっぺん（岩・小さなお社・鳥居）
    top = len(R) * STEP
    m.base = top
    sphere(m, cx + 3, top + 0.5, cz + 2.5, 1.6, 1.5, 1.5, (150, 150, 146), seg=7, rings=4, smooth=False, jitter=0.14, seed=1)
    sphere(m, cx - 3.4, top + 0.3, cz + 3, 1.1, 1.0, 1.2, (164, 162, 156), seg=7, rings=4, smooth=False, jitter=0.14, seed=2)
    sphere(m, cx - 4.4, top + 0.2, cz - 2.2, 0.9, 0.8, 0.8, (156, 156, 150), seg=6, rings=3, smooth=False, jitter=0.14, seed=3)
    shrine(m, cx, cz + 4.2, 1.8, 1.6, 1.1, y0=top, wall=RED)
    torii(m, cx, cz - 1.6, 2.4, 2.6, RED, "z", y0=top)
    m.base = 0.0
    # 遠くの山なみ（壁の外・角ばった低い山）
    for i, (x, z, sx_, sy_, sz_) in enumerate(((-140, 285, 130, 62, 76), (-40, 292, 150, 72, 84), (45, 290, 110, 54, 70), (176, 282, 130, 66, 76))):
        m.ao = False
        sphere(m, x, -4, z, sx_ / 2, sy_ / 2, sz_ / 2, (86 + i * 4, 138 + i * 3, 92), seg=12, rings=5, smooth=False, lo=0.05, jitter=0.07, seed=80 + i, top=(120, 168, 110))
        m.ao = True
    m.mark()


# ---- 組み立てと書き出し -----------------------------------------------------------------------------------
AREAS = [("Ground", build_ground), ("Plaza", build_plaza), ("Tenjin", build_tenjin), ("Hakata", build_hakata), ("OhoriMomochi", build_ohori), ("DazaifuHoman", build_dazaifu)]


def landmark_material():
    name = "TownLandmarkBaked"
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    base = os.path.normpath(os.path.join(ROOT, "..", "textures", "town", "LandmarksV4"))
    if os.path.exists(os.path.join(base, "color.png")):
        c = nt.nodes.new("ShaderNodeTexImage")
        c.image = bpy.data.images.load(os.path.join(base, "color.png"), check_existing=True)
        nt.links.new(c.outputs["Color"], bsdf.inputs["Base Color"])
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = bpy.data.images.load(os.path.join(base, "normal.png"), check_existing=True)
        n.image.colorspace_settings.name = "Non-Color"
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(n.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        r = nt.nodes.new("ShaderNodeTexImage")
        r.image = bpy.data.images.load(os.path.join(base, "roughness.png"), check_existing=True)
        r.image.colorspace_settings.name = "Non-Color"
        nt.links.new(r.outputs["Color"], bsdf.inputs["Roughness"])
    return mat


def run():
    scene = bpy.data.scenes.get("FukuokaTown") or bpy.data.scenes.new("FukuokaTown")
    for c in list(scene.collection.children):
        for o in list(c.objects):
            me = o.data
            bpy.data.objects.remove(o, do_unlink=True)
            if me and me.users == 0:
                bpy.data.meshes.remove(me)
        scene.collection.children.unlink(c)
        bpy.data.collections.remove(c)
    report = {}
    # TOWN-006 段階 2: 季節で色が変わる木の葉（さくら・もみじ・うめ）は、街ぜんたいで 3 つのメッシュにまとめる（fukuoka_town_lib.tree）
    global SEASON_ACC, NIGHT_ACC, LANDMARK_ACC, LANDMARK2_ACC, YAMAKASA_ACC, BRK, BRK_ORDER
    BRK, BRK_ORDER = {}, []
    LANDMARK_ACC = BakedAcc("Landmark_Plaza")
    YAMAKASA_ACC = BakedAcc("Landmark_Yamakasa")
    LANDMARK2_ACC = KawaraAcc("Landmark_District")
    SEASON_ACC = {"Sakura": Acc("Season_Sakura"), "Maple": Acc("Season_Maple"), "Plum": Acc("Season_Plum")}
    NIGHT_ACC = Acc("Night_Windows")
    NIGHT_ACC.ao = False
    for (area, fn) in AREAS:
        coll = bpy.data.collections.new("TOWN_" + area)
        scene.collection.children.link(coll)
        m, g = Acc(area + "_Main"), Acc(area + "_Glass")
        fn(m, g)
        made = emit(m, coll) + emit(g, coll)
        # 原点の目印（街の基準点・一辺 0.2）
        mk = Acc("Origin_Marker")
        mk.ao = False
        box(mk, -0.1, 0.1, -0.1, 0.1, -0.1, 0.1, (255, 0, 255), bottom=True)
        marker = emit(mk, coll)
        bpy.data.objects[marker[0][0]].name = "Origin_Marker_" + area
        report[area] = made
    coll = bpy.data.collections.new("TOWN_Season")
    scene.collection.children.link(coll)
    made = []
    for key in ("Sakura", "Maple", "Plum"):
        made += emit(SEASON_ACC[key], coll)
    mk = Acc("Origin_Marker")
    mk.ao = False
    box(mk, -0.1, 0.1, -0.1, 0.1, -0.1, 0.1, (255, 0, 255), bottom=True)
    marker = emit(mk, coll)
    bpy.data.objects[marker[0][0]].name = "Origin_Marker_Season"
    report["Season"] = made
    SEASON_ACC = None
    coll = bpy.data.collections.new("TOWN_Night")
    scene.collection.children.link(coll)
    made = emit(NIGHT_ACC, coll)
    mk = Acc("Origin_Marker")
    mk.ao = False
    box(mk, -0.1, 0.1, -0.1, 0.1, -0.1, 0.1, (255, 0, 255), bottom=True)
    marker = emit(mk, coll)
    bpy.data.objects[marker[0][0]].name = "Origin_Marker_Night"
    report["Night"] = made
    NIGHT_ACC = None
    # TOWN-007 段階 4: 目立つ物（色を画像に焼いたメッシュ）。Blender の見本では、同じ画像を貼った別の材質にする
    coll = bpy.data.collections.new("TOWN_Landmarks")
    scene.collection.children.link(coll)
    made = emit(LANDMARK_ACC, coll) + emit(LANDMARK2_ACC, coll) + emit(YAMAKASA_ACC, coll)
    lm_mat = landmark_material()
    for (name, _) in made:
        me = bpy.data.objects[name].data
        me.materials.clear()
        me.materials.append(lm_mat)
    mk = Acc("Origin_Marker")
    mk.ao = False
    box(mk, -0.1, 0.1, -0.1, 0.1, -0.1, 0.1, (255, 0, 255), bottom=True)
    marker = emit(mk, coll)
    bpy.data.objects[marker[0][0]].name = "Origin_Marker_Landmarks"
    report["Landmarks"] = made
    # TOWN-015: 吹っ飛ばせる建物（1 けんずつ別のメッシュ）。頂点カラーの物は Breakables、色を画像に焼いた物は BreakablesBaked
    coll = bpy.data.collections.new("TOWN_Breakables")
    scene.collection.children.link(coll)
    coll2 = bpy.data.collections.new("TOWN_BreakablesBaked")
    scene.collection.children.link(coll2)
    made, made2, layout = [], [], []
    for bid in sorted(BRK_ORDER):
        e = BRK[bid]
        bb = brk_bounds(e)
        if bb is None:
            continue
        for cls, acc in e["accs"].items():
            if issubclass(cls, BakedAcc):
                got = emit(acc, coll2)
                for (name, _) in got:
                    me = bpy.data.objects[name].data
                    me.materials.clear()
                    me.materials.append(lm_mat)
                made2 += got
            else:
                made += emit(acc, coll)
        made += emit(e["glass"], coll) + emit(e["night"], coll)
        layout.append(dict({"id": bid, "label": e["label"]}, **bb))
    for (c, area) in ((coll, "Breakables"), (coll2, "BreakablesBaked")):
        mk = Acc("Origin_Marker")
        mk.ao = False
        box(mk, -0.1, 0.1, -0.1, 0.1, -0.1, 0.1, (255, 0, 255), bottom=True)
        marker = emit(mk, c)
        bpy.data.objects[marker[0][0]].name = "Origin_Marker_" + area
    report["Breakables"] = made
    report["BreakablesBaked"] = made2
    if BREAKABLES_SPLIT:
        with open(SMASH_LAYOUT, "w", encoding="utf-8", newline="\n") as fh:
            head = json.dumps(
                "TOWN-015: 街のモンコンで吹っ飛ばせる建物（assets/blender/build_fukuoka_town.py の run() が書く・手で直さない。"
                "scripts/gen-town-smash.py --check が確かめる）。x0..x1・z0..z1 = 足もとの四角（街の座標）・y0..y1 = 高さ。"
                "見た目は Brk_<id>（Breakables / BreakablesBaked）と Night_Brk_<id>", ensure_ascii=False)
            rows = ",\n".join("  " + json.dumps(b, ensure_ascii=False) for b in layout)
            fh.write('{\n "_comment": %s,\n "buildings": [\n%s\n ]\n}\n' % (head, rows))
    BRK = None
    LANDMARK_ACC = None
    LANDMARK2_ACC = None
    YAMAKASA_ACC = None
    return scene, report


def export(scene, area):
    os.makedirs(OUT_DIR, exist_ok=True)
    coll = bpy.data.collections["TOWN_" + area]
    path = os.path.join(OUT_DIR, "town_%s.fbx" % area.lower())
    window = bpy.context.window
    prev = window.scene
    window.scene = scene
    try:
        bpy.ops.object.select_all(action="DESELECT")
        for o in coll.objects:
            o.select_set(True)
        bpy.context.view_layer.objects.active = coll.objects[0]
        bpy.ops.export_scene.fbx(
            filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
            global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
            mesh_smooth_type="FACE", use_mesh_modifiers=False, colors_type="SRGB", add_leaf_bones=False, bake_anim=False, path_mode="STRIP",
        )
    finally:
        window.scene = prev
    return path


SCENE, REPORT = run()
TOTAL = 0
for area, made in REPORT.items():
    n = sum(t for (_, t) in made)
    TOTAL += n
    print(area, n, made)
print("TOTAL tris", TOTAL)
if EXPORT:
    for (area, _) in AREAS + [("Season", None), ("Night", None), ("Landmarks", None), ("Breakables", None), ("BreakablesBaked", None)]:
        p = export(SCENE, area)
        print("exported", p, os.path.getsize(p))
