"""TOWN-035: 1/13 の新しい街の「百道と海の中道」を、実物の配置と形に近づける（ドームの屋根・タワーの夜・ドームのとなりの施設・海の中道）。

オーナー 2026-12-02 13:12 JST「以下のランドマークも、新しい福岡の街として実物のように並列で追加・ブラッシュアップしてください。重複するものは外してよいです。」
このスレッドの担当: 福岡タワー・ドーム・ドームのとなりの複合施設・海の中道海浜公園・マリンワールド海の中道。

作る物（どれも新しい名前。今の部品 seatower_b・dome_b は、新しい部品が確かめられるまで残す）:
    t13m_dome           ドーム（dome の組）。dome_b と同じ外わく・基準点・正面。屋根だけを作り直す:
                        dome_b はまん中から 3 本の弓なりのつなぎ目（風車の形）だったが、実物は「扇形の 3 枚。2 枚が、固定の 1 枚の下へ回って開く」
                        （web-japan.org Japan Atlas）。扇のかなめを奥（+Y）のふちに置き、まん中の 1 枚（固定）をいちばん上、両わきの 2 枚を 4 m 下にした
    Night_t13m_tower    福岡タワーの夜のライトアップ（画像なし）。鏡の面の上の光の帯と、展望室の帯。seatower_b と同じ基準点。
                        実物は、鏡の面を季節の絵で照らす（crossroadfukuoka.jp）。絵は写さず、帯の光だけにした。タワーの本体は seatower_b のまま
    t13m_ezo            ドームのとなりの複合施設（tower の組）。地上 7 階・屋上に 3 つの遊び（つり下がって走るコースター・
                        建物の外をまわって下りる筒のすべり台・かたむいたかべの壁のぼり）。名前・ロゴ・外の模様は写さない（実物の外の見た目は調べていない）
    t13m_uminaka        海の中道（station の組）。湾の向こうの遠景の細長い砂州・松林・芝生・公園の建物
    t13m_marine         マリンワールド海の中道（tower の組）。貝の形・半円・ワイヤーでつったテントの屋根（Wikipedia 英語版）と、
                        花の丘（春のネモフィラの青・秋のコキアの赤）
数字のもと（2026-12-02 に読んだ。文章だけ・写真のトレースなし）:
- ドーム: 高さ 84 m・屋根 3 枚・1 枚の厚さ 4 m・表面はチタン（web-japan.org/atlas/architecture/arc24.html・structurae.net）
- タワー: 高さ 234 m・三角形の断面・ハーフミラー 8,000 枚・季節のライトアップ（en.wikipedia.org・crossroadfukuoka.jp）
- 複合施設: 2020 年 7 月・地上 7 階・屋上に 3 つの遊び。コースターは 60 m の高さから、ドームの屋根の上を通る 300 m。すべり台は 40 m の屋上から
  地上まで、はじめの半分が透明。壁のぼりは 9 m・100 度（fukuoka-now.com・walkerplus.com・crossroadfukuoka.jp）。高さと建物の大きさは書かれていない
- マリンワールド: 1989 年・貝の形・半円・ワイヤーでつったテントの屋根・ショーのプールの前に博多湾（en.wikipedia.org・marine-world.jp）
- 海の中道海浜公園: 東西およそ 6 km・花の丘 12,000 m²（春ネモフィラ・秋コキア）・白い砂と青い松（kids.rurubu.jp・qsr.mlit.go.jp）
書かれていないので、自分で決めた数（設計値）: 複合施設の大きさ 64 × 46 m・高さ 38 m・屋上の物の形と大きさ、マリンワールドの半径 48 m と高さ、
  海の中道を縮めた長さ（実物の約 6 km → 200 studs。遠景なので、およそ 1/2.3 に縮めた）と形。

使い方（pip の bpy か blender --background。街の .blend は使わない・保存しない・アップロードしない）:
    python assets/blender/town13_momochi_kit.py -- <出力フォルダ> [preview]
出力: t13m_dome.fbx・t13m_tower_night.fbx・t13m_ezo.fbx・t13m_uminaka.fbx（t13m_uminaka と t13m_marine の 2 つ）・t13m_kit.json・
  t13m_colliders.json（当たりの案。Town13Colliders.json と同じ形・studs）。preview を付けると docs/proposals/town13_momochi/ に絵をかく。
基準点・向き: どれも Blender の原点 = 街の基準点（高さ 0）。正面は -Y。
  t13m_dome・Night_t13m_tower = 今の dome・seatower と同じ（Town13Town.json の x・z・turn のまま）
  t13m_ezo = 街の (173.5, 58)・turn 0（Blender の X = 街の x・Y = 街の z。コースターは -X = ドームの側へ出る）
  t13m_uminaka・t13m_marine = 街の (-85, -177)・turn 0（見えない壁 z -11 の外の海の上。行けない・当たりなし）
"""
import hashlib
import json
import math
import os
import sys

import bpy  # bmesh より先に読む（pip の bpy）
import bmesh  # noqa: F401
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", ".."))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(ARGS[0]) if ARGS else os.path.join(REPO, "assets", "meshes", "town13")
PREVIEW = any(a.startswith("preview") for a in ARGS[1:])
ONLY = next((a.split(":", 1)[1] for a in ARGS[1:] if a.startswith("preview:")), "")  # preview:tower なら、名前に tower がある絵だけ
os.makedirs(OUT, exist_ok=True)
TMP = os.path.join(OUT, "_tools_tmp")
K = (1 / 13) / 0.28  # m → 1/13 の studs


def load(fname, stop, extra_argv):
    """作り直した 16 か所の台本の前半（道具と形の数）だけを読む。画像は作らない（上げてある組のまま使う）"""
    src = open(os.path.join(HERE, fname), encoding="utf-8").read()
    old = sys.argv
    sys.argv = [fname, "--"] + extra_argv
    ns = {"__name__": fname[:-3] + "_tools", "__file__": os.path.join(HERE, fname)}
    try:
        exec(compile(src[:src.index(stop)], fname, "exec"), ns)
    finally:
        sys.argv = old
    return ns


DOME = load("real_dome_kit.py", "dome = make_dome()", [TMP, "0"])
TOWER = load("real_tower_kit.py", "tower = make_tower()", [TMP, "0"])
ST = load("town13_ohori_kit.py", "# ======== ここから上は town13_beach_kit.py も読む", [TMP])
try:
    os.rmdir(TMP)
except OSError:
    pass
for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob)
FINAL = bpy.data.scenes.new("Town13Momochi")
bpy.context.window.scene = FINAL


def relink(ob):
    for c in list(ob.users_collection):
        c.objects.unlink(ob)
    FINAL.collection.objects.link(ob)
    return ob


# ======================================================================================
# 1. ドーム: 屋根を「扇形の 3 枚」に作り直す（ほかは dome_b と同じ）
# ======================================================================================
D = DOME
R, TOP, EAVE, PANEL, WALL_R, SEG, FRONT = D["R"], D["TOP"], D["EAVE"], D["PANEL"], D["WALL_R"], D["SEG"], D["FRONT"]
DECK_R, DECK_H = D["DECK_R"], D["DECK_H"]
polar = D["polar"]
PIVOT = (0.0, R)  # 扇のかなめ（奥のふち・+Y）
FAN = ((-88.0, -30.0, 0), (-30.0, 30.0, 1), (30.0, 88.0, 0))  # かなめから見た向き（-Y が 0 度）・下から何枚目か。まん中が固定（いちばん上）
RISE = TOP - 0.7 - (EAVE + 1.5 + PANEL)  # まん中（固定）の板のてっぺんが TOP - 0.7（dome_b と同じ高さ）
BALL = (R * R + RISE * RISE) / (2 * RISE)
FAN_NA, FAN_NR = 10, 12


def roof_z(x, y, level):
    r = min(math.hypot(x, y), R)
    return EAVE + 1.5 + level * PANEL + RISE - (BALL - math.sqrt(BALL * BALL - r * r))


def fan_point(psi, u, level):
    """かなめから psi 度の向きに、弦の長さの u の割合だけ進んだ点（屋根の面の上）"""
    L = 2 * R * math.cos(math.radians(psi))
    x = PIVOT[0] + u * L * math.sin(math.radians(psi))
    y = PIVOT[1] - u * L * math.cos(math.radians(psi))
    return (x, y, roof_z(x, y, level))


def fan_panel(m, a0, a1, level):
    """扇形の 1 枚（閉じた形）。上の面に titan を 1 枚つなげてはり、まわりは EAVE + 0.5 までの seam の帯で閉じる"""
    m.cache = {}
    low = EAVE + 0.5
    ang = [a0 + (a1 - a0) * i / FAN_NA for i in range(FAN_NA + 1)]
    P = [[fan_point(a, j / FAN_NR, level) for a in ang] for j in range(FAN_NR + 1)]
    uv = lambda i, j: (0.06 + 0.88 * i / FAN_NA, 0.06 + 0.88 * j / FAN_NR)
    for j in range(FAN_NR):
        for i in range(FAN_NA):
            if j == 0:  # かなめのまわりは三角
                m.poly([P[0][0], P[1][i], P[1][i + 1]], "titan", [uv(i + 0.5, 0), uv(i, 1), uv(i + 1, 1)])
            else:
                m.poly([P[j][i], P[j + 1][i], P[j + 1][i + 1], P[j][i + 1]], "titan", [uv(i, j), uv(i, j + 1), uv(i + 1, j + 1), uv(i + 1, j)])
    # ふち（上から見て左まわり）: かなめ → a0 の辺 → 外の弧 → a1 の辺
    edge = [P[0][0]] + [P[j][0] for j in range(1, FAN_NR + 1)] + [P[FAN_NR][i] for i in range(1, FAN_NA + 1)] + [P[j][FAN_NA] for j in range(FAN_NR - 1, 0, -1)]
    # 上から見た向きを確かめる（右まわりなら反対にする）
    area = sum(edge[k][0] * edge[(k + 1) % len(edge)][1] - edge[(k + 1) % len(edge)][0] * edge[k][1] for k in range(len(edge)))
    if area < 0:
        edge = list(reversed(edge))
    down = [(p[0], p[1], low) for p in edge]
    n = len(edge)
    for k in range(n):
        j = (k + 1) % n
        m.poly([down[k], down[j], edge[j], edge[k]], "seam", m.QUAD)
    m.poly(list(reversed(down)), "seam")


def make_dome():
    m = D["Mesh"]("t13m_dome")
    # ---- ここから屋根の前までは、real_dome_kit.py の make_dome と同じ（デッキ・壁・柱・軒・正面のガラス・大階段） ----
    m.drum(DECK_R, DECK_R, 0.0, DECK_H - 1.0, "deckside", "paving", SEG, 1)
    m.drum(DECK_R + 0.8, DECK_R + 0.8, DECK_H - 1.1, DECK_H, "ledge", "paving", SEG, 1)
    for i in range(SEG):
        a, b = FRONT + 360.0 * i / SEG, FRONT + 360.0 * (i + 1) / SEG
        if abs((a + b) / 2 - FRONT) < 9 or abs((a + b) / 2 - FRONT - 360) < 9:
            continue
        m.bar((*polar(DECK_R + 0.2, a), DECK_H + 1.2), (*polar(DECK_R + 0.2, b), DECK_H + 1.2), 0.45, 0.45, "ledge")
        m.bar((*polar(DECK_R + 0.2, a), DECK_H - 0.2), (*polar(DECK_R + 0.2, a), DECK_H + 1.3), 0.5, 0.5, "ledge")
    m.drum(WALL_R, WALL_R, DECK_H - 0.2, EAVE - 2.0, "wall", "ledge", SEG, 1)
    for i in range(SEG):
        a = FRONT + 360.0 * i / SEG
        if abs(((a - FRONT + 180) % 360) - 180) > 33:
            m.block(a, WALL_R - 0.3, 1.7, 1.5, DECK_H - 0.2, EAVE - 2.4, "fin")
    m.drum(WALL_R + 0.5, R + 2.2, EAVE - 4.5, EAVE - 2.0, "ledge", "ledge")
    m.drum(R + 2.2, R + 2.2, EAVE - 2.1, EAVE + 0.8, "ledge", "ledge")
    m.drum(R + 2.2, R + 0.3, EAVE + 0.7, EAVE + 2.0, "ledge", "ledge")
    # ---- 屋根（新しい）: 扇形の 3 枚。まん中の固定の板のふちに、白い細い帯（つなぎ目のカバー）を 2 本 ----
    for a0, a1, level in FAN:
        fan_panel(m, a0, a1, level)
    for psi in (-30.0, 30.0):
        for j in range(FAN_NR):
            p, q = fan_point(psi, j / FAN_NR, 1), fan_point(psi, (j + 1) / FAN_NR, 1)
            m.bar((p[0], p[1], p[2] + 0.2), (q[0], q[1], q[2] + 0.2), 1.8, 1.0, "ledge")
    # かなめの台（3 枚が回る軸の上の、低い丸い台。設計値）
    m.drum(5.5, 4.5, EAVE + 1.0, EAVE + 3.4, "ledge", "ledge", 12, 1)
    # ---- 正面のガラスと大階段（dome_b と同じ） ----
    bays, fh = 10, 7.0
    for b in range(bays):
        mid = FRONT - 30 + 60.0 * (b + 0.5) / bays
        width = 2 * (WALL_R + 4.2) * math.tan(math.radians(3.0))
        for f in range(3):
            z = DECK_H + fh * f
            m.block(mid, WALL_R - 1.0, 5.2, width, z - 0.1, z + fh - 1.0, "front", "ledge")
    for f in range(3):
        z = DECK_H + fh * (f + 1)
        m.arc(WALL_R - 1.0, WALL_R + 7.0, FRONT - 30.8, FRONT + 30.8, 20, z - 1.1, z, "ledge")
    for b in range(bays + 1):
        m.block(FRONT - 30 + 60.0 * b / bays, WALL_R + 4.0, 2.2, 1.0, DECK_H - 0.1, DECK_H + fh * 3 - 0.9, "fin")
    n, run = 10, 1.9
    for k in range(n):
        m.block(FRONT, DECK_R - 3.0, 3.5 + run * (k + 1), 34.0, 0.0, DECK_H - 0.2 - (DECK_H - 0.4) * (k + 0.5) / n, "step", "step")
    for s in (-1, 1):
        m.block(FRONT, DECK_R - 4.0, 12.0, 1.4, 0.0, DECK_H + 1.0, "ledge", shift=s * 17.6)
        m.block(FRONT, DECK_R + 7.9, 11.8, 1.4, 0.0, DECK_H * 0.5 + 0.6, "ledge", shift=s * 17.6)
    return m.done()


# ======================================================================================
# 2. 福岡タワーの夜のライトアップ（Night_。画像なし・WorldClockService が夕方と夜だけ光らせる）
# ======================================================================================
T = TOWER
SIDE, BASE_TOP, DECK0, DECK1, GLASS_TOP = T["SIDE"], T["BASE_TOP"], T["DECK0"], T["DECK1"], T["GLASS_TOP"]
tri = T["tri"]


def ccw(pts):
    """上から見て左まわりにそろえる"""
    a = sum(pts[k][0] * pts[(k + 1) % len(pts)][1] - pts[(k + 1) % len(pts)][0] * pts[k][1] for k in range(len(pts)))
    return list(pts) if a > 0 else list(reversed(pts))


def make_tower_night():
    m = T["Mesh"]("Night_t13m_tower")
    pts = tri(SIDE)  # 鏡の三角柱の角（左まわり）
    off = 0.12  # 鏡の面から少しはなす（ちらつかないように）
    for i in range(3):
        a, b = Vector((*pts[i], 0)), Vector((*pts[(i + 1) % 3], 0))
        nrm = Vector((b.y - a.y, -(b.x - a.x), 0)).normalized()  # 外向き
        for k in range(6):  # 1 つの面に 6 本の縦の光の帯（面の半分ほどが光る。季節の絵の代わり）
            t = (k + 0.5) / 6
            c = a.lerp(b, t) + nrm * off
            d = (b - a).normalized() * 1.1
            q = [c - d, c + d, c + d + nrm * 0.1, c - d + nrm * 0.1]
            z1 = DECK0 - 3.0 - (2.0 if k % 2 else 0.0)
            q2 = ccw([tuple(p)[:2] for p in q])
            m.prism(q2, q2, BASE_TOP + 0.6, z1, "white", "white")
    # 展望室の帯（窓の帯の上下の白いふちのすぐ外）と、上の鏡のてっぺんの輪
    for z0, z1, s in ((DECK0 + 0.7, DECK0 + 1.2, SIDE + 6.6), (DECK1 - 1.6, DECK1 - 1.1, SIDE + 6.6), (GLASS_TOP + 0.75, GLASS_TOP + 1.1, SIDE - 5.6)):
        outer, inner = tri(s, cut=2.4 if s > SIDE else 1.1), tri(s - 0.4, cut=2.3 if s > SIDE else 1.0)
        # 輪（外の輪と内の輪の間の板）を、6 角形の外の面だけの帯で作る: 角ごとの細い箱
        for i in range(len(outer)):
            j = (i + 1) % len(outer)
            q2 = ccw([outer[i], outer[j], inner[j], inner[i]])
            m.prism(q2, q2, z0, z1, "white", "white")
    return m.done()


# ======================================================================================
# 3. ドームのとなりの複合施設（tower の組・m で作って最後に studs）
# ======================================================================================
def hexa(m, c, cell):
    """8 点の箱（c = 下の 4 点・上の 4 点。どれも上から見て左まわり）。面の向きは、まん中から外へそろえる"""
    m.cache = {}
    lo, hi = c[:4], c[4:]
    faces = [[lo[k], lo[(k + 1) % 4], hi[(k + 1) % 4], hi[k]] for k in range(4)] + [list(reversed(lo)), list(hi)]
    mid = sum((Vector(p) for p in c), Vector()) / 8
    for f in faces:
        cen = sum((Vector(p) for p in f), Vector()) / 4
        if (Vector(f[1]) - Vector(f[0])).cross(Vector(f[2]) - Vector(f[1])).dot(cen - mid) < 0:
            f = list(reversed(f))
        m.poly([tuple(p) for p in f], cell, [(0.1, 0.1), (0.9, 0.1), (0.9, 0.9), (0.1, 0.9)])


def tube(m, path, r, cells, sides=6):
    """path にそった、sides 角の筒（両はしを閉じる）。cells = 区間ごとの置き場所（1 つなら全部同じ）"""
    m.cache = {}
    rings_ = []
    for k, p in enumerate(path):
        p = Vector(p)
        d = (Vector(path[min(k + 1, len(path) - 1)]) - Vector(path[max(k - 1, 0)])).normalized()
        s = d.cross(Vector((0, 0, 1)))
        s = s.normalized() if s.length > 1e-4 else Vector((1, 0, 0))
        t = s.cross(d).normalized()
        rings_.append([tuple(p + (s * math.cos(2 * math.pi * i / sides) + t * math.sin(2 * math.pi * i / sides)) * r) for i in range(sides)])
    def face(pts, cell, out_dir):
        n = (Vector(pts[1]) - Vector(pts[0])).cross(Vector(pts[2]) - Vector(pts[1]))
        if n.dot(out_dir) < 0:
            pts = list(reversed(pts))
        m.poly(pts, cell, [(0, 0), (1, 0), (1, 1), (0, 1)][:len(pts)] if len(pts) == 4 else None)

    for k in range(len(path) - 1):
        cell = cells[min(k * len(cells) // (len(path) - 1), len(cells) - 1)]
        mid = (Vector(path[k]) + Vector(path[k + 1])) / 2
        for i in range(sides):
            j = (i + 1) % sides
            q = [rings_[k][i], rings_[k][j], rings_[k + 1][j], rings_[k + 1][i]]
            cen = sum((Vector(p) for p in q), Vector()) / 4
            face(q, cell, cen - mid)
    face(list(rings_[0]), cells[0], Vector(path[0]) - Vector(path[1]))
    face(list(rings_[-1]), cells[-1], Vector(path[-1]) - Vector(path[-2]))


EZO_W, EZO_D, EZO_H = 64.0, 46.0, 38.0  # 設計値（m）


def make_ezo():
    m = T["Mesh"]("t13m_ezo")
    hw, hd = EZO_W / 2, EZO_D / 2
    # 下の台・ガラスの 1〜2 階・白い床・3〜7 階の窓の帯・屋上のふち
    m.box(-hw - 2, hw + 2, -hd - 2, hd + 2, 0, 0.8, "stone", "stone")
    m.box(-hw, hw, -hd, hd, 0.8, 10.0, "hall", "roof", 4)
    m.box(-hw - 0.8, hw + 0.8, -hd - 0.8, hd + 0.8, 10.0, 11.2, "white", "roof")
    # 3 階（食べ物の階）はガラスの窓の帯、4〜7 階（劇場・展示・遊びの階で、窓が少ない）は金属の横のルーバーの外かべ
    rect4 = [(-hw, -hd), (hw, -hd), (hw, hd), (-hw, hd)]
    m.prism(rect4, rect4, 11.2, 16.6, "deck", "roof", 1, 3, fit=14)
    m.prism(rect4, rect4, 16.6, EZO_H, "louver", "roof", 4, 3)
    for x, y in ((-hw, -hd), (hw, -hd)):  # 正面の 2 つの角の赤い縦の帯（遊びの建物の目じるし。設計値）
        m.box(x - 1.0, x + 1.0, y - 1.0, y + 1.0, 10.0, EZO_H + 1.4, "red", "red")
    for z in (16.6, 22.0, 27.4, 32.8):  # 階ごとの白い横の帯（外へ 0.6 m）
        m.box(-hw - 0.6, hw + 0.6, -hd - 0.6, hd + 0.6, z - 0.35, z + 0.35, "white", "white")
    m.box(-hw - 0.8, hw + 0.8, -hd - 0.8, hd + 0.8, EZO_H, EZO_H + 1.4, "white", "roof")
    # 正面（-Y）: 吹きぬけのガラスの縦の帯と、入口のひさし
    m.box(-9, 9, -hd - 1.2, -hd + 0.4, 1.0, EZO_H - 0.4, "mirror", "white")
    m.box(-13, 13, -hd - 6.0, -hd - 1.2, 5.6, 6.4, "white", "white")
    for x in (-12, 12):
        m.box(x - 0.4, x + 0.4, -hd - 5.6, -hd - 4.8, 0.8, 5.6, "steel", "steel")
    # ---- 屋上 1: コースターの駅（-X の側）と、60 m の高さの台・4 本の柱 ----
    m.box(-hw + 2, -hw + 20, -14, 6, EZO_H + 1.4, EZO_H + 7.0, "hall", "roof")
    legs = [(-hw + 3, -12), (-hw + 15, -12), (-hw + 15, 0), (-hw + 3, 0)]
    for x, y in legs:
        T["Mesh"].bar(m, (x, y, EZO_H + 7.0), (x, y, 57.6), 1.0, "steel")
    for k in range(4):
        (x0, y0), (x1, y1) = legs[k], legs[(k + 1) % 4]
        T["Mesh"].bar(m, (x0, y0, EZO_H + 7.0), (x1, y1, 57.0), 0.5, "steel")
    m.box(-hw + 1, -hw + 17, -14, 2, 57.6, 59.0, "white", "roof")
    # レール: 台から -X へ出て、ドームの上で半円をえがき、低くなって建物の屋上へもどる（赤）
    rail = [(-hw + 1, -4.0, 58.4), (-hw - 8, -4.0, 58.0), (-hw - 18, -4.0, 57.4)]
    cx, cy, rr = -hw - 18, 4.0, 8.0
    for k in range(1, 8):
        a = -math.pi / 2 - math.pi * k / 8
        rail.append((cx + rr * math.cos(a), cy + rr * math.sin(a), 57.4 - 1.6 * k / 8))
    rail += [(-hw - 18, 12.0, 55.8), (-hw - 6, 12.0, 54.6), (-hw + 4, 12.0, 50.0), (-hw + 12, 12.0, EZO_H + 4.0)]
    T["Mesh"].bar(m, (-hw + 0.5, 12.0, EZO_H + 1.4), (-hw + 0.5, 12.0, 52.6), 0.9, "steel")  # 屋上のふちの、もどりのレールの柱
    for a, b in zip(rail, rail[1:]):
        T["Mesh"].bar(m, a, b, 1.5, "red")
    T["Mesh"].bar(m, (-hw - 3, -4.0, 57.4), (-hw - 3, -4.0, 55.4), 0.4, "steel")  # つり下がった車（1 台）
    m.box(-hw - 4.2, -hw - 1.8, -5.0, -3.0, 53.6, 55.6, "red", "white")
    # ---- 屋上 2: 壁のぼり（+X の側。100 度のかたむき・9 m・つかむ所） ----
    x0 = hw - 6.0
    hexa(m, [(x0, -10, EZO_H + 1.4), (x0 + 2.0, -10, EZO_H + 1.4), (x0 + 2.0, 10, EZO_H + 1.4), (x0, 10, EZO_H + 1.4),
             (x0 - 1.6, -10, EZO_H + 10.4), (x0 + 0.4, -10, EZO_H + 10.4), (x0 + 0.4, 10, EZO_H + 10.4), (x0 - 1.6, 10, EZO_H + 10.4)], "stone")
    for k, (y, z) in enumerate(((-6, 3), (-2, 5.5), (3, 2.5), (6, 7), (0, 8.2), (-7, 6.4))):
        xx = x0 - 1.6 * (z / 9.0)
        m.box(xx - 0.5, xx, y - 0.4, y + 0.4, EZO_H + 1.4 + z - 0.4, EZO_H + 1.4 + z + 0.4, "red", "red")
    # ---- 屋上 3: 筒のすべり台（+X・+Y の角の外を、らせんで地上まで。上の半分は透明＝ガラス、下の半分は白） ----
    cx, cy, rr, z0 = hw + 7.0, hd - 6.0, 5.5, EZO_H + 2.0
    path = [(hw - 2.0, hd - 6.0, z0 + 0.5), (hw + 1.5, hd - 6.0, z0)]
    turns, steps = 2.25, 28
    for k in range(1, steps + 1):
        a = math.pi + 2 * math.pi * turns * k / steps
        path.append((cx + rr * math.cos(a), cy + rr * math.sin(a), z0 - (z0 - 2.2) * k / steps))
    path.append((cx + rr + 3.5, cy, 1.6))
    tube(m, path, 1.2, ["mirror"] * 4 + ["white"] * 4)
    T["Mesh"].bar(m, (cx, cy, 0.0), (cx, cy, z0 + 1.0), 1.1, "steel")  # まん中の柱
    for z in (10.0, 22.0, 34.0):
        T["Mesh"].bar(m, (hw + 0.2, cy, z), (cx - rr + 1.0, cy, z), 0.5, "steel")
    return m.done()


# ======================================================================================
# 4. 海の中道（遠景）。基準点 = 街の (-85, -177)。Blender の X = 街の x・Y = 街の z（studs）
# ======================================================================================
UM_X, UM_Z = -85.0, -177.0


def shore(X):
    """X での、砂州の南（湾の側・+Y）と北（玄界灘の側・-Y）のはし（studs）"""
    south = 7.0 + 1.6 * math.sin(X / 17.0) + 1.0 * math.sin(X / 7.3 + 1.0) + 9.0 * math.exp(-((X - 72.0) / 15.0) ** 2)  # マリンワールドの所は湾へ出る
    north = -7.5 + 1.2 * math.sin(X / 23.0 + 2.0) - 0.8 * math.sin(X / 9.1)
    taper = 1.0
    if X > 90:  # 西のはし（マリンワールドの先）は細くなって終わる
        taper = max(0.15, 1 - (X - 90) / 12)
    mid = (south + north) / 2
    return mid + (south - mid) * taper, mid + (north - mid) * taper


XS = [-100 + 10 * k for k in range(15)] + [55, 62, 68, 74, 80, 86, 91, 96, 100]


def make_uminaka():
    S = ST
    m = S["Mesh"]("t13m_uminaka", S["STATION"])
    top, bot = 0.25, -2.6  # 水の面は -0.8・海の底は -2.2
    # 砂州（上は白い砂 soffit・横も砂）
    m.new_shell()
    sn = [shore(X) for X in XS]
    for k in range(len(XS) - 1):
        (s0, n0), (s1, n1) = sn[k], sn[k + 1]
        X0, X1 = XS[k], XS[k + 1]
        m.poly([(X0, n0, top), (X1, n1, top), (X1, s1, top), (X0, s0, top)], "soffit", [(0, 0), (1, 0), (1, 1), (0, 1)])
        m.poly([(X0, s0, bot), (X1, s1, bot), (X1, n1, bot), (X0, n0, bot)], "soffit")
        m.poly([(X1, s1, bot), (X0, s0, bot), (X0, s0, top), (X1, s1, top)], "soffit", [(0, 0), (1, 0), (1, 1), (0, 1)])
        m.poly([(X0, n0, bot), (X1, n1, bot), (X1, n1, top), (X0, n0, top)], "soffit", [(0, 0), (1, 0), (1, 1), (0, 1)])
    (s0, n0), (s1, n1) = sn[0], sn[-1]
    m.poly([(XS[0], s0, bot), (XS[0], n0, bot), (XS[0], n0, top), (XS[0], s0, top)], "soffit")
    m.poly([(XS[-1], n1, bot), (XS[-1], s1, bot), (XS[-1], s1, top), (XS[-1], n1, top)], "soffit")

    def belt(x0, x1, side, width, h, step=10.0):
        """松林の帯（はしから inset の所を、x0〜x1 に、断面が台形の長い形）。side = +1 南・-1 北"""
        m.new_shell()
        n = max(1, round((x1 - x0) / step))
        cols = []
        for k in range(n + 1):
            X = x0 + (x1 - x0) * k / n
            s, nn = shore(X)
            edge = (s - 1.6) if side > 0 else (nn + 1.4)
            a, b = (edge - width, edge) if side > 0 else (edge, edge + width)
            hh = h * (0.85 + 0.15 * math.sin(X * 0.9 + side))
            cols.append([(X, a, top - 0.05), (X, b, top - 0.05), (X, b - width * 0.25, top + hh), (X, a + width * 0.25, top + hh)])
        for k in range(n):
            A, B = cols[k], cols[k + 1]
            m.poly([A[1], B[1], B[2], A[2]], "leaf", [(0, 0), (1, 0), (1, 1), (0, 1)])  # 南の面
            m.poly([A[2], B[2], B[3], A[3]], "leaf", [(0, 0), (1, 0), (1, 1), (0, 1)])  # 上
            m.poly([B[0], A[0], A[3], B[3]], "leaf", [(0, 0), (1, 0), (1, 1), (0, 1)])  # 北の面
            m.poly([A[0], B[0], B[1], A[1]], "leaf")  # 下
        m.poly([cols[0][0], cols[0][1], cols[0][2], cols[0][3]][::-1], "leaf")
        m.poly([cols[-1][0], cols[-1][1], cols[-1][2], cols[-1][3]], "leaf")

    # 北（玄界灘の側）は長い松林。南（湾の側）は、公園の所であける
    belt(-100, 84, -1, 4.2, 3.0, 11.5)
    belt(-100, -48, +1, 3.0, 2.6)
    belt(-6, 52, +1, 2.6, 2.4, 12.0)
    # 公園の芝生（大きな芝生・花の丘のまわり・動物の森）
    for x0, x1 in ((-46, -10), (8, 40)):
        s0, n0 = shore((x0 + x1) / 2)
        S["slab"](m, x0, x1, n0 + 6.2, s0 - 2.2, top - 0.05, top + 0.12, "grass", "grass", step=9.0)
    # 森のかたまり（遠くから見た形をでこぼこにする）
    for k, X in enumerate((-92, -76, -61, -27, -3, 24, 47, 63, 74)):
        s, nn = shore(X)
        Y = nn + 5.5 + 1.8 * math.sin(k * 2.1)
        S["puff"](m, X, Y, top, 2.6 + 0.6 * (k % 3), 3.4 + 0.5 * (k % 2), "leaf", 6, k * 0.4)
    # 公園の建物（白い低い屋根・設計値）とプール（夏のプール。panel の青い灰色）
    for x0, x1, y0, y1, h in ((-30, -24, 1.0, 4.0, 1.4), (14, 20, 0.0, 3.0, 1.2), (-60, -55, 1.5, 4.0, 1.0)):
        S["box"](m, x0, x1, y0, y1, top, top + h, "ledge", top="roof")
    S["box"](m, 26, 34, 0.5, 3.8, top, top + 0.1, "panel")
    return m.done(FINAL.collection)


MW = (72.0, -3.0)  # マリンワールドのまん中（基準点からの studs）


def make_marine():
    m = T["Mesh"]("t13m_marine")
    cx, cy = MW[0] / K, MW[1] / K  # m
    R0, N = 48.0, 10  # 半円の半径（設計値）・分け方
    # 半円の建物（平らな面は北 -Y・まるい面は南 = 湾と街の側）
    arc = [(cx + R0 * math.cos(math.pi * k / N), cy + R0 * math.sin(math.pi * k / N)) for k in range(N + 1)]
    plan = arc + [(cx - R0, cy - 6.0), (cx + R0, cy - 6.0)]
    plan = [plan[-1]] + plan[:-1]  # 左まわり
    m.prism(plan, plan, 0.0, 1.2, "stone", "stone")
    inner = [(cx + (p[0] - cx) * 0.97, cy + (p[1] - cy) * 0.97) for p in plan]
    m.prism(inner, inner, 1.2, 9.0, "hall", "roof")
    m.prism(inner, inner, 9.0, 17.0, "white", "roof")
    # 貝の形のテントの屋根: 北のまん中の高いマストから、扇のようにすじ（高い・低いを交互）を出す
    hub = (cx, cy - 4.0, 34.0)
    m.cache = {}
    edge = []
    for k in range(2 * N + 1):
        a = math.pi * k / (2 * N)
        rr = R0 + 2.5
        z = 19.5 if k % 2 == 0 else 16.0
        edge.append((cx + rr * math.cos(a), cy + rr * math.sin(a), z))
    back = [(cx - R0 - 2.5, cy - 7.0, 18.0), (cx + R0 + 2.5, cy - 7.0, 18.0)]
    ring_ = [back[1]] + edge + [back[0]]
    under = [(p[0], p[1], 16.6) for p in ring_]
    hub_lo = (cx, cy - 4.0, 16.6)
    nn = len(ring_)
    for k in range(nn):
        j = (k + 1) % nn
        m.poly([ring_[k], ring_[j], hub], "white", [(0, 0), (1, 0), (0.5, 1)])
        m.poly([under[j], under[k], hub_lo], "white", [(0, 0), (1, 0), (0.5, 1)])
        m.poly([under[k], under[j], ring_[j], ring_[k]], "white", [(0, 0), (1, 0), (1, 1), (0, 1)])
    # マストとワイヤー（すじの高い所へ）
    T["Mesh"].bar(m, (cx, cy - 4.0, 16.0), (cx, cy - 4.0, 40.0), 1.2, "steel")
    for k in range(0, 2 * N + 1, 4):
        T["Mesh"].bar(m, (cx, cy - 4.0, 39.0), edge[k], 0.3, "steel")
    # となりのアシカとアザラシの所（小さな建物と、外のプール）
    m.box(cx - R0 - 26, cx - R0 - 6, cy - 6, cy + 10, 0.0, 7.0, "white", "roof")
    m.box(cx - R0 - 24, cx - R0 - 8, cy + 10, cy + 22, 0.0, 0.6, "mirror", "stone")
    # 入口の広場（南）
    m.box(cx - 30, cx + 30, cy + R0 + 0.5, cy + R0 + 14, 0.0, 0.3, "stone", "stone")
    # 花の丘（公園の東の所。春のネモフィラの青 = mirror・秋のコキアの赤い玉）
    hx, hy = -28.0 / K, 2.0 / K
    ring8 = lambda rx, ry: [(hx + rx * math.cos(2 * math.pi * k / 8), hy + ry * math.sin(2 * math.pi * k / 8)) for k in range(8)]
    m.prism(ring8(34, 22), ring8(24, 15), 0.5, 4.5, "mirror", "mirror")
    m.prism(ring8(24.5, 15.5), ring8(9, 6), 4.4, 8.0, "mirror", "mirror")
    for k in range(7):
        a = 2 * math.pi * k / 7
        x, y, z = hx + 26 * math.cos(a), hy + 15 * math.sin(a), 3.2
        m.cache = {}
        r = 2.2
        pts = [(x + r * math.cos(2 * math.pi * i / 4), y + r * math.sin(2 * math.pi * i / 4), z) for i in range(4)]
        for i in range(4):
            j = (i + 1) % 4
            m.poly([pts[i], pts[j], (x, y, z + 2.6)], "red", [(0, 0), (1, 0), (0.5, 1)])
            m.poly([pts[j], pts[i], (x, y, z - 1.6)], "red", [(0, 0), (1, 0), (0.5, 1)])
    return m.done()


# ======================================================================================
# 作る・確かめる・書き出す
# ======================================================================================
def finish(ob, scale):
    """面の向きを、閉じた形ごとに外向きにそろえる（手で書いた面の順のまちがいを直す）。そのあと check_solid で確かめる"""
    relink(ob)
    b = bmesh.new()
    b.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    b.to_mesh(ob.data)
    b.free()
    if scale != 1.0:
        ob.data.transform(Matrix.Scale(scale, 4))
        ob.data.update()
    return ob


dome = finish(make_dome(), K)
night = finish(make_tower_night(), K)
ezo = finish(make_ezo(), K)
uminaka = finish(make_uminaka(), 1.0)
marine = finish(make_marine(), K)

SET_OF = {"t13m_dome": "dome", "Night_t13m_tower": "plain", "t13m_ezo": "tower", "t13m_uminaka": "station", "t13m_marine": "tower"}
GROUPS = [("t13m_dome.fbx", [dome]), ("t13m_tower_night.fbx", [night]), ("t13m_ezo.fbx", [ezo]), ("t13m_uminaka.fbx", [uminaka, marine])]
MATS = {}
report = {"_comment": "TOWN-035 assets/blender/town13_momochi_kit.py の出力。三角形は書き出した FBX を読み直して数えた数（tris_fbx）。大きさは studs（Blender の X・Y・高さ Z）",
          "parts": {}, "files": {}}


def mat(set_name):
    if set_name not in MATS:
        MATS[set_name] = bpy.data.materials.new("pbr_" + set_name)
    return MATS[set_name]


for fname, objs in GROUPS:
    for ob in objs:
        solid = ST["check_solid"](ob)
        ob.data.materials.clear()
        ob.data.materials.append(mat(SET_OF[ob.name]))
        ob.data.calc_loop_triangles()
        vs = [v.co for v in ob.data.vertices]
        uvs = ob.data.uv_layers["UVMap"].data
        report["parts"][ob.name] = {
            "file": fname, "set": SET_OF[ob.name], "tris": len(ob.data.loop_triangles),
            "min": [round(min(v[k] for v in vs), 3) for k in range(3)], "max": [round(max(v[k] for v in vs), 3) for k in range(3)],
            "uv_in_0_1": all(0 <= q.uv[0] <= 1 and 0 <= q.uv[1] <= 1 for q in uvs), "solid": solid}
    path = os.path.join(OUT, fname)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_tspace=True, use_mesh_modifiers=False, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
    data = open(path, "rb").read()
    for bad in (b"/home/", b"/root", b"/tmp/", b"C:\\Users", b"/Users/", b".png"):
        assert bad not in data, "FBX に PC の場所か画像が入った: %r" % bad
    report["files"][fname] = {"bytes": len(data), "sha256": hashlib.sha256(data).hexdigest(), "meshes": [o.name for o in objs]}

# FBX を読み直して三角形を数える（別のシーンに読みこむ）
check = bpy.data.scenes.new("Check")
bpy.context.window.scene = check
for fname in report["files"]:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(OUT, fname))
    for ob in set(bpy.data.objects) - before:
        if ob.type == "MESH":
            ob.data.calc_loop_triangles()
            name = ob.name.split(".")[0]
            report["parts"][name]["tris_fbx"] = len(ob.data.loop_triangles)
        bpy.data.objects.remove(ob)
bpy.context.window.scene = FINAL

OLD = {"dome_b": 7194}  # 入れかえる前の部品（同じ台本を流して数えた）
new_total = sum(p["tris_fbx"] for p in report["parts"].values())
report["budget"] = {"new_tris": new_total, "replaced": OLD, "net_added": new_total - sum(OLD.values()), "limit_net_added": 4000,
                    "note": "t13m_dome が dome_b と入れかわる。Night_t13m_tower は夕方と夜だけ見える。t13m_uminaka・t13m_marine は遠景"}
assert report["budget"]["net_added"] <= 4000, report["budget"]
assert report["parts"]["t13m_dome"]["max"][2] <= 23.1 and abs(report["parts"]["t13m_dome"]["min"][0] + 34.286) < 0.01, "ドームの外わくが dome_b とちがう"


# ======================================================================================
# 当たりの案（Town13Colliders.json と同じ形・studs。x・z は Blender の x・y、y は高さ）
# ======================================================================================
def box_(x0, x1, y0, y1, z0, z1, yaw=0):
    return {"k": "box", "x": [x0, x1], "y": [y0, y1], "z": [z0, z1], "yaw": yaw}


def cyl_(x, z, y0, y1, d):
    return {"k": "cyl", "at": [x, z], "y": [y0, y1], "d": d}


def ramp_(a, b, width, thick):
    return {"k": "ramp", "a": list(a), "b": list(b), "w": width, "t": thick}


def studs(shapes):
    def sc(v):
        return [sc(q) for q in v] if isinstance(v, list) else round(v * K, 4)
    return [{k: (v if k in ("k", "yaw") else sc(v)) for k, v in s.items()} for s in shapes]


def dome_colliders():
    """landmark_colliders.py の dome_b と同じ作り（デッキ・壁・軒・正面・階段は同じ数）。屋根の板だけ、扇形の 3 枚の高さに合わせる"""
    r, wall, front = R, WALL_R, FRONT
    out = [cyl_(0, 0, 0, 8, 249.6), cyl_(0, 0, 8, EAVE - 2, 2 * wall), cyl_(0, 0, EAVE - 2.1, EAVE + 0.8, 216.4), cyl_(0, 0, EAVE + 0.8, EAVE + 2, 213.6),
           cyl_(0, 0, 60, roof_z(0, 0, 1), 4)]

    def in_top(x, y):  # まん中の固定の板（いちばん上）の扇の中か（かなめから見て ±30 度）
        return abs(math.degrees(math.atan2(x - PIVOT[0], -(y - PIVOT[1])))) <= 30.0

    def plate(t0, t1, a0, a1, level):
        """輪 t0〜t1・角度 a0〜a1 の、中心から外へ向かうななめの板（dome_b と同じ作り）。四すみ（上から見た点）もいっしょに返す"""
        half = (a1 - a0) / 2
        a = math.radians((a0 + a1) / 2)
        inner = t0 * math.cos(math.radians(half))
        h0, h1 = roof_z(r * t0, 0, level), roof_z(r * t1, 0, level)
        slope = (h1 - h0) / (t1 - t0)
        qq = lambda t: (r * t * math.cos(a), h1 - slope * (t1 - t), r * t * math.sin(a))
        w = 2 * r * t1 * math.tan(math.radians(half))
        ux, uy, px, py = math.cos(a), math.sin(a), -math.sin(a), math.cos(a)
        corners = [(r * t * ux + s_ * px * w / 2, r * t * uy + s_ * py * w / 2) for t in (inner, t1) for s_ in (-1, 1)]
        return ramp_(qq(inner), qq(t1), w, 8.0), corners

    # 屋根の当たり（Codex PR #212 P2 で作り直した）:
    #   1) 下の 2 枚の高さの板を、輪ごとに 1 周すべてにならべる（上の板の下にもぐる所は、上の板にかくれるので、浮かない）
    #   2) 上の 1 枚（固定）の高さの板は、四すみが全部、扇の中に入る物だけを置く（つなぎ目をこえて、下の板の上へはみ出さない）。
    #      細かい角度の板から始め、扇の中に入るあいだは、となりとまとめて大きくする（数をへらす）
    #   見た目より高い所（浮く所）が出ないことは、下の check_roof で 1 m ごとに確かめる。上の板のふちの細い所だけ、少ししずむ（最大 4 m = 1.1 studs）
    edges = (0.0, 0.18, 0.35, 0.51, 0.66, 0.79, 0.9, 1.0)
    roof = []
    spans = (40.0, 40.0, 30.0, 24.0, 20.0, 15.0, 10.0)  # 外の輪ほど細かく（板のすみが外の輪の上へ出て、浮くのを小さくする）
    for k in range(len(edges) - 1):
        t0, t1 = max(edges[k], 0.005), edges[k + 1]
        maxspan = spans[k]
        n = math.ceil(360.0 / maxspan)
        for p in range(n):
            q, corners = plate(t0, t1, 360.0 * p / n, 360.0 * (p + 1) / n, 0)
            if not all(in_top(x, y) for x, y in corners):  # 全部が上の板の扇の中なら、上の板がおおうので置かない
                roof.append(q)
        step = 2.0
        d, start = 0.0, None
        while d < 360.0:
            ok = all(in_top(x, y) for x, y in plate(t0, t1, d, d + step, 1)[1])
            if ok and start is None:
                start = d
            if start is not None and (not ok or d + step >= 360.0 or d + step - start > maxspan
                                      or not all(in_top(x, y) for x, y in plate(t0, t1, start, d + step, 1)[1])):
                end = d if not ok or not all(in_top(x, y) for x, y in plate(t0, t1, start, d + step, 1)[1]) else d + step
                if end > start:
                    roof.append(plate(t0, t1, start, end, 1)[0])
                start = d if ok and end == d else None
            d += step
    out += roof
    for b in range(5):
        deg = front - 30 + 60.0 * (b + 0.5) / 5
        for r0, r1, y0, y1 in ((102.5, 107.7, 8, 28), (102.5, 110.5, 28, 29)):
            rm, half, side = (r0 + r1) / 2, (r1 - r0) / 2, r1 * math.tan(math.radians(6.1))
            x, z = rm * math.cos(math.radians(deg)), rm * math.sin(math.radians(deg))
            out.append(box_(x - half, x + half, y0, y1, z - side, z + side, deg))
    out.append(ramp_((0, 0, -143.5), (0, 7.8, -124.5), 34, 3.0))
    for s in (-1, 1):
        out += [box_(s * 17.6 - 0.7, s * 17.6 + 0.7, 0, 9, -132, -120), box_(s * 17.6 - 0.7, s * 17.6 + 0.7, 0, 4.6, -143.7, -131.9)]
    return out


def ezo_colliders():
    """建物の箱・屋上のふち・コースターの駅と台・壁のぼり（板 1 枚）。レール・すべり台・柱には当たりを作らない（見た目だけ）"""
    hw, hd = EZO_W / 2, EZO_D / 2
    return [box_(-hw - 2, hw + 2, 0, 0.8, -hd - 2, hd + 2), box_(-hw, hw, 0.8, EZO_H + 1.4, -hd, hd),
            box_(-hw + 2, -hw + 20, EZO_H + 1.4, EZO_H + 7.0, -14, 6), box_(-hw + 1, -hw + 17, 57.6, 59.0, -14, 2),
            box_(hw - 7.6, hw - 4.0, EZO_H + 1.4, EZO_H + 10.4, -10, 10), box_(-13, 13, 5.6, 6.4, -hd - 6.0, -hd - 1.2)]


def check_roof(shapes):
    """屋根の上を 1 m ごとに見て、当たりの上の面が、見た目の屋根より高い（浮く）所がないか確かめる。m のまま"""
    ramps = [q for q in shapes if q["k"] == "ramp" and q["a"][1] > EAVE]
    worst_float, worst_sink, n, where, holes = 0.0, 0.0, 0, None, 0
    for ix in range(-104, 105):
        for iy in range(-104, 105):
            x, y = ix + 0.5, iy + 0.5
            if math.hypot(x, y) > R - 2.5:
                continue
            seen = roof_z(x, y, 1 if abs(math.degrees(math.atan2(x - PIVOT[0], -(y - PIVOT[1])))) <= 30.0 else 0)
            best = -1e9
            for q in ramps:
                ax, ay, az = q["a"]
                bx, by, bz = q["b"]
                dx, dz = bx - ax, bz - az
                L = math.hypot(dx, dz)
                t = ((x - ax) * dx + (y - az) * dz) / (L * L)
                off = abs((x - ax) * (-dz) + (y - az) * dx) / L
                if 0 <= t <= 1 and off <= q["w"] / 2:
                    best = max(best, ay + (by - ay) * t)
            if best < -1e8:
                holes += 1
                continue
            n += 1
            if best - seen > worst_float:
                where = (x, y, round(best - seen, 2), round(math.hypot(x, y), 1))
            worst_float = max(worst_float, best - seen)
            worst_sink = max(worst_sink, seen - best)
    return {"points": n, "max_float_m": round(worst_float, 2), "max_sink_m": round(worst_sink, 2), "worst_float_at": where, "holes": holes}


_dome_m = dome_colliders()
ROOF_CHECK = check_roof(_dome_m)
print("ROOF CHECK", ROOF_CHECK)
assert ROOF_CHECK["max_float_m"] <= 1.0 and ROOF_CHECK["holes"] == 0, ROOF_CHECK  # 浮くのは 1 m（0.27 studs）まで（板は平らなので、丸い屋根とは少しずれる）
cols = {"t13m_dome": studs(_dome_m), "t13m_ezo": studs(ezo_colliders()),
        "_comment": "TOWN-035 の当たりの案。src/shared/Town13Colliders.json に足すのは TOWN-019（scripts と src/shared はこの ID では直さない）。"
                    "t13m_dome は dome_b と同じ作りで、屋根の板だけ扇形の 3 枚の高さにした。福岡タワーは seatower_b の当たりのまま。海の中道は当たりなし（行けない）"}
report["colliders"] = {k: len(v) for k, v in cols.items() if not k.startswith("_")}
report["colliders"]["t13m_dome_roof_check"] = ROOF_CHECK
report["colliders"]["dome_b_before"] = len(json.load(open(os.path.join(REPO, "src", "shared", "Town13Colliders.json"), encoding="utf-8"))["dome_b"])
json.dump(cols, open(os.path.join(OUT, "t13m_colliders.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
json.dump(report, open(os.path.join(OUT, "t13m_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("REPORT", json.dumps(report, ensure_ascii=False))

if not PREVIEW:
    sys.exit(0)

# ======================================================================================
# 見本の絵（上げてある画像の組をはる。Cycles の CPU）
# ======================================================================================
PICS = os.path.join(REPO, "docs", "proposals", "town13_momochi")
os.makedirs(PICS, exist_ok=True)
TEX = os.path.join(REPO, "assets", "textures", "real_block", "stage_j")


def pbr(set_name):
    m = mat(set_name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    if set_name == "plain":
        bsdf.inputs["Base Color"].default_value = (1.0, 0.78, 0.45, 1)
        bsdf.inputs["Emission Color"].default_value = (1.0, 0.78, 0.45, 1)
        bsdf.inputs["Emission Strength"].default_value = 6.0
        return
    for kind, inp in (("color", "Base Color"), ("roughness", "Roughness"), ("metalness", "Metallic"), ("normal", None)):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(os.path.join(TEX, "%s_%s.png" % (set_name, kind)))
        if kind != "color":
            t.image.colorspace_settings.name = "Non-Color"
        if inp:
            nt.links.new(t.outputs["Color"], bsdf.inputs[inp])
        else:
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nt.links.new(t.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])


for s in ("dome", "tower", "station", "plain"):
    pbr(s)


def solid_color(name, rgb, alpha=1.0, rough=0.85):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in rgb) + (1.0,)
    b.inputs["Roughness"].default_value = rough
    return m


def plate(name, x0, x1, y0, y1, z0, z1, m):
    me = bpy.data.meshes.new(name)
    v = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    me.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    me.materials.append(m)
    ob = bpy.data.objects.new(name, me)
    FINAL.collection.objects.link(ob)
    return ob


def blob(name, x, y, z, sx, sy, sz, rgb):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, location=(x, y, z))
    ob = bpy.context.active_object
    ob.scale = (sx / 2, sy / 2, sz / 2)
    ob.name = name
    ob.data.materials.append(solid_color(name, rgb))
    for c in list(ob.users_collection):
        c.objects.unlink(ob)
    FINAL.collection.objects.link(ob)
    return ob


def kid(x, y, z):
    for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, -0.04, 0, 2, (38, 52, 92)), (0.04, 1, 0, 2, (38, 52, 92)),
                                (-2, -1.04, 2, 4, (234, 190, 150)), (1.04, 2, 2, 4, (234, 190, 150)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
        plate("kid", x + a, x + b, y - 0.5, y + 0.5, z + c0, z + d0, solid_color("kid", col))


world = bpy.data.worlds.new("W")
FINAL.world = world
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value, bg.inputs[1].default_value = (0.55, 0.70, 0.92, 1), 0.9
sun_d = bpy.data.lights.new("Sun", "SUN")
sun_d.energy, sun_d.angle, sun_d.color = 3.8, math.radians(0.8), (1.0, 0.94, 0.84)
sun = bpy.data.objects.new("Sun", sun_d)
sun.rotation_euler = (math.radians(48), 0, math.radians(-34))
FINAL.collection.objects.link(sun)
cam_d = bpy.data.cameras.new("C")
cam = bpy.data.objects.new("C", cam_d)
FINAL.collection.objects.link(cam)
FINAL.camera = cam
FINAL.render.engine = "CYCLES"
FINAL.cycles.device = "CPU"
FINAL.cycles.samples = 40
FINAL.cycles.use_denoising = True
FINAL.view_settings.view_transform = "AgX"


def shot(fn, loc, look, fov, size=(1400, 850)):
    if ONLY and ONLY not in fn:
        return
    FINAL.render.resolution_x, FINAL.render.resolution_y = size
    cam_d.angle = math.radians(fov)
    cam.location = loc
    cam.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    FINAL.render.filepath = os.path.join(PICS, fn)
    bpy.ops.render.render(write_still=True, scene=FINAL.name)
    print("saved", fn)


everything = [dome, night, ezo, uminaka, marine]


def only(*keep):
    for ob in everything:
        ob.hide_render = ob not in keep


ground = plate("ground", -160, 160, -160, 160, -0.05, 0, solid_color("g", (150, 152, 150)))
# 1) ドームだけ（dome_b と同じ 3 枚の向き）
only(dome)
kid(8.0, -42.0, 0.0)
shot("after_dome.png", (42, -82, 40), (0, 0, 8), 52)
shot("after_dome_roof.png", (-30, -48, 62), (0, 0, 16), 50)
shot("after_dome_top.png", (0, -6, 120), (0, 0, 0), 40, (1000, 1000))
# 2) 複合施設（街の向きのまま。ドームを横に置いて、レールがドームの上へ出る様子）
only(ezo, dome)
dome.location = (124.3 - 173.5, 69.0 - 58.0, 0)  # 街の場所に合わせる（turn 180 = Z で 180 度）
dome.rotation_euler = (0, 0, math.pi)
shot("after_ezo.png", (30, -46, 30), (-4, 0, 9), 55)
shot("after_ezo_roof.png", (22, -26, 26), (-6, 2, 13), 55)
shot("after_ezo_wide.png", (-20, -90, 50), (-30, 10, 8), 50)
dome.location, dome.rotation_euler = (0, 0, 0), (0, 0, 0)
# 3) 福岡タワーの夜（seatower_b の本体を、上げてある FBX から読む）
only(night)
before = set(bpy.data.objects)
bpy.ops.import_scene.fbx(filepath=os.path.join(REPO, "assets", "meshes", "real_block", "seatower_b.fbx"))
tower_body = [o for o in set(bpy.data.objects) - before if o.type == "MESH"]
for o in tower_body:
    o.scale = o.scale * 100  # FBX は 0.01 で書き出してあるので、読みこむと 1/100 になる
    o.data.materials.clear()
    o.data.materials.append(mat("tower"))
    for c in list(o.users_collection):
        c.objects.unlink(o)
    FINAL.collection.objects.link(o)
night.hide_render = True  # 昼は見えない（WorldClockService が Transparency 1 にする）
shot("after_tower_day.png", (34, -66, 12), (0, 0, 31), 56, (900, 1300))
night.hide_render = False
bg.inputs[0].default_value, bg.inputs[1].default_value = (0.02, 0.03, 0.08, 1), 0.6
sun_d.energy = 0.05
shot("after_tower_night.png", (34, -66, 12), (0, 0, 31), 56, (900, 1300))
bg.inputs[0].default_value, bg.inputs[1].default_value = (0.55, 0.70, 0.92, 1), 0.9
sun_d.energy = 3.8
for o in tower_body:
    o.hide_render = True
# 4) 海の中道（百道の浜の写真の台のあたりから、北の湾を見る）。今の島の影（Config.ISLANDS）と海の面もいっしょにかく
only(uminaka, marine)
ground.hide_render = True
for o in (uminaka, marine):
    o.location = (UM_X, -UM_Z, 0)  # 絵のためだけ: 街の座標 → 絵の座標（Y = -z にして、北を奥にする）
    o.scale = (1, -1, 1)
water = plate("water", -430, 450, -40, 240, -2.2, -0.8, solid_color("w", (84, 178, 226), rough=0.15))
for (iid, x, y, z, sx, sy, sz, col) in (("Near_1", 112, 2, -182, 120, 36, 60, (74, 112, 92)), ("Near_2", 70, 1, -178, 92, 22, 50, (80, 118, 96)),
                                        ("Near_3", 152, 1, -186, 84, 18, 46, (70, 108, 90)), ("Far_1", -170, 0, -216, 200, 24, 56, (112, 140, 146)),
                                        ("Far_2", -236, 0, -212, 116, 14, 44, (118, 146, 152))):
    blob(iid, x, -z, y, sx, sz, sy, col)
land = plate("land", -185, 285, -60, -11, -0.8, 0.0, solid_color("l", (214, 200, 170)))  # 浜（砂）
shot("after_uminaka_from_beach.png", (121, -2, 8), (-40, 180, 2), 50)
shot("after_uminaka_phone.png", (121, -2, 8), (-40, 180, 2), 58, (844, 390))
for o in (uminaka, marine):
    o.hide_render = True
shot("before_uminaka_from_beach.png", (121, -2, 8), (-40, 180, 2), 50)
for o in (uminaka, marine):
    o.hide_render = False
shot("after_uminaka_close.png", (UM_X + 60, 150, 26), (UM_X + 40, 178, 2), 50)
shot("after_marine_close.png", (UM_X + 94, 160, 14), (UM_X + 75, 176, 4), 48)
