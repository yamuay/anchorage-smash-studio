"""TOWN-LM100 tenjin 組: 福岡市のランドマーク 100 のうち、天神・中央区の 17 か所の見た目のメッシュ（docs/proposals/town_lm100/PLAN.md 8 章）。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/lm100_tenjin_kit.py -- <出力フォルダ> [preview]
    （クラウドでは pip の bpy 5.3.0 で: python3 -c "import bpy, runpy, sys; sys.argv = ['x', '--', '<出力>', 'preview']; runpy.run_path('assets/blender/lm100_tenjin_kit.py', run_name='__main__')"）
出力:
    lm_<id>.fbx            MeshPart lm_<id>（hakata か station の組。どちらかは SETS の表）。基準点 = 底のまん中・正面 −Y
    lm_<id>_g.fbx          MeshPart lm_<id>_g（station の組）: 芝生・木・池など、hakata の組の建物といっしょに置く緑（ある所だけ）
    lm100_tenjin_kit.json  三角形・大きさ・SHA-256・閉じた形か・画像の組
    preview/<id>.png       見本の絵（preview を付けたとき・docs/proposals/town_lm100/preview/ に写す）

決まり:
- 大きさは実物の寸法 × 1/13（K = (1/13)/0.28 studs/m）。広い公園・動物園・競技場は、まん中の目立つ所だけを 1/13 で作った「名場面」（全部の広さは作らない）
- 形は、公開されている寸法と配置（文章）から自分で作る。写真をトレースしない。名前・紋・ロゴ・看板の字は入れない。特ちょうのある建物は、
  よくある形（階段の庭のビル・洋館・船の形の屋根など）として自分の比で作り、実物の形をそのまま写さない
- 画像は新しく作らない（上げてある hakata・station の組）。閉じた形（開いた辺 0・向きのちがう辺 0）。FBX に PC の場所や画像の場所を入れない
- 出典の文章: docs/proposals/town_lm100/SOURCES_tenjin.md
"""
import hashlib
import importlib.util
import json
import math
import os
import sys

import bpy  # noqa: I001（pip の bpy は、bmesh より先に読む）
import bmesh  # noqa: F401
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))


def _load(name):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, name + ".py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


tk = _load("town13_tenjin_kit")  # Mesh（画像の組をえらべる）・frustum・prism・roof・blob_poly
hk = tk.hk  # town13_hakata_kit: make_shrine・make_torii・make_toro・make_arcade・make_yatai・gable_prof・check_solid
K = tk.K
QUAD = hk.QUAD


def M(name, setname):
    return tk.Mesh(name, setname)


# ======================= 共通の道具 =======================
def tree(g, x, y, h=3.2, r=1.3, seed=0):
    """木（幹 = wood・葉 = leaf の玉 2 つ）"""
    g.cyl(x, y, 0.16 * h / 3.2, 0.0, h * 0.55, "wood", "wood", 6)
    g.blob(x, y, h * 0.72, r, r, r * 0.8, "leaf", 7, 4)
    g.blob(x + 0.35 * r * math.cos(seed), y + 0.35 * r * math.sin(seed), h * 0.95, r * 0.7, r * 0.7, r * 0.55, "leaf", 6, 3)


def lawn(g, pts, z1=0.06, cell="grass"):
    g.prism(tk.ccw(pts), 0.0, z1, cell, cell)


def rect(x0, x1, y0, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def stairs(m, x0, x1, y_front, depth, h, n, cell):
    """正面（−Y）へ下りる石段（1 つの閉じた形にせず、段ごとに重ならない箱）"""
    for k in range(n):
        ya = y_front + depth * k / n
        m.box(x0, x1, ya, ya + depth / n, 0.0, h * (k + 1) / n, cell)


def fence(m, x0, y0, x1, y1, h, cell, post=0.12, n=None):
    """手すり（上の横木と柱）"""
    L = math.hypot(x1 - x0, y1 - y0)
    n = n or max(2, int(L / 1.6))
    m.bar((x0, y0, h), (x1, y1, h), 0.08, 0.08, cell)
    for k in range(n + 1):
        t = k / n
        x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
        m.box(x - post / 2, x + post / 2, y - post / 2, y + post / 2, 0.0, h, cell)


def windows_grid(m, x0, x1, y, z0, z1, cell, face=-1):
    """建物の正面（y の面）にうすいガラスの帯（正面 face = −1 なら −Y の外へ 0.03）"""
    m.box(x0, x1, y + (0.0 if face < 0 else -0.03), y + (0.03 if face < 0 else 0.0), z0, z1, cell)


def join(name, objs):
    """いくつかのメッシュを 1 つにまとめる（同じ画像の組のものだけ）"""
    objs = [o for o in objs if o is not None]
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    ob.name = name
    ob.data.name = name
    return ob


def placed(ob, x=0.0, y=0.0, turn=0.0, s=1.0):
    ob.location = (x, y, 0.0)
    ob.rotation_euler = (0, 0, math.radians(turn))
    ob.scale = (s, s, s)
    return ob


def stone_torii(name, w, h):
    """石の明神鳥居（hakata の torii を灰色の石で作り直す。字なし）"""
    m = M(name, "hakata")
    t = max(0.25, h * 0.09)
    r = t * 0.55
    for x in (-w / 2, w / 2):
        m.box(x - r * 1.6, x + r * 1.6, -r * 1.6, r * 1.6, 0.0, 0.25, "paving")
        m.cyl(x, 0, r, 0.25, h, "paving", "paving", 8, r1=r * 0.9)
    ext = w / 2 * 1.32
    for k in range(4):
        x0, x1 = -ext + 2 * ext * k / 4, -ext + 2 * ext * (k + 1) / 4
        lf = lambda x: 0.18 * (abs(x) / ext) ** 2.2 * h / 5
        m.bar((x0, 0, h + t * 0.7 + lf(x0)), (x1, 0, h + t * 0.7 + lf(x1)), t * 1.2, t * 0.45, "paving")
        m.bar((x0 * 0.94, 0, h + t * 0.2 + lf(x0) * 0.8), (x1 * 0.94, 0, h + t * 0.2 + lf(x1) * 0.8), t * 1.0, t * 0.45, "paving")
    m.bar((-w / 2 * 1.18, 0, h * 0.74), (w / 2 * 1.18, 0, h * 0.74), t * 0.55, t * 0.6, "paving")
    m.box(-t * 0.28, t * 0.28, -t * 0.22, t * 0.22, h * 0.74 + t * 0.3, h, "paving")
    return m.done()


def wood_torii(name, w, h):
    """白木（色をぬらない木）の大きな明神鳥居（station の wood）"""
    m = M(name, "station")
    t = max(0.3, h * 0.085)
    r = t * 0.6
    for x in (-w / 2, w / 2):
        m.box(x - r * 1.7, x + r * 1.7, -r * 1.7, r * 1.7, 0.0, 0.3, "roof")
        m.cyl(x, 0, r, 0.3, h, "wood", "wood", 10, r1=r * 0.92)
    ext = w / 2 * 1.3
    lf = lambda x: 0.2 * (abs(x) / ext) ** 2.2 * h / 6
    for k in range(6):
        x0, x1 = -ext + 2 * ext * k / 6, -ext + 2 * ext * (k + 1) / 6
        m.bar((x0, 0, h + t * 0.75 + lf(x0)), (x1, 0, h + t * 0.75 + lf(x1)), t * 1.3, t * 0.5, "wood")
        m.bar((x0 * 0.94, 0, h + t * 0.22 + lf(x0) * 0.8), (x1 * 0.94, 0, h + t * 0.22 + lf(x1) * 0.8), t * 1.05, t * 0.48, "wood")
    m.bar((-w / 2 * 1.16, 0, h * 0.73), (w / 2 * 1.16, 0, h * 0.73), t * 0.6, t * 0.65, "wood")
    m.box(-t * 0.3, t * 0.3, -t * 0.24, t * 0.24, h * 0.73 + t * 0.32, h, "wood")
    return m.done()


def shrine_set(prefix, s, torii, torii_w, torii_h, torii_y, toro_y=None):
    """神社（拝殿・本殿 = hakata の make_shrine を s 倍）＋鳥居＋石の灯ろう 2 つ。正面 −Y・基準点 = 境内のまん中"""
    sh = placed(hk.make_shrine(), 0, 0, 0, s)
    parts = [sh]
    if torii == "roof":
        parts.append(placed(stone_torii(prefix + "_t", torii_w, torii_h), 0, torii_y))
    elif torii == "red":
        parts.append(placed(hk.make_torii(prefix + "_t", torii_w, torii_h), 0, torii_y))
    if toro_y is not None:
        for x in (-torii_w * 0.55, torii_w * 0.55):
            parts.append(placed(hk.make_toro(), x, toro_y, 0, 0.8))
    return parts


# ======================= 17 か所 =======================
def kego():
    """警固神社: 天神のまん中の神社。拝殿・本殿・石の鳥居、うしろに緑。境内 約 40 × 50 m → 11 × 14"""
    parts = shrine_set("kego", 0.62, "roof", 3.4, 3.0, -7.5, -5.4)
    main = join("lm_kego", parts)
    g = M("lm_kego_g", "station")
    lawn(g, rect(-6.0, 6.0, -8.6, 6.5), 0.03, "roof")  # 境内の石だたみ
    for k, (x, y) in enumerate(((-5, 4.8), (5, 4.6), (-5.2, 0.5), (5.3, -0.2), (-2.5, 5.6), (2.8, 5.8))):
        tree(g, x, y, 3.6, 1.4, k)
    return main, g.done()


def suikyo():
    """水鏡天満宮: ビルにはさまれた小さな天満宮。境内 約 20 × 30 m → 5.5 × 8"""
    parts = shrine_set("suikyo", 0.42, "roof", 2.4, 2.4, -4.6, -3.4)
    main = join("lm_suikyo", parts)
    g = M("lm_suikyo_g", "station")
    lawn(g, rect(-3.0, 3.0, -5.4, 4.0), 0.03, "roof")
    for k, (x, y) in enumerate(((-2.4, 3.0), (2.4, 3.2))):
        tree(g, x, y, 2.8, 1.0, k)
        g.blob(x * 0.9, -2.2, 0.9, 0.55, 0.55, 0.5, "red", 6, 3)  # うめ（赤い花の玉）
    return main, g.done()


def kihinkan():
    """天神中央公園と古い洋館: 明治の 2 階建ての木造の洋館（白いかべ・水色のまど枠・灰色の屋根と小さな屋根まど）と、川ぞいの芝生。
    洋館 約 32 × 14 m・高さ 13 m → 8.8 × 3.8 × 3.6。公園は名場面 26 × 20"""
    m = M("lm_kihinkan", "station")
    W, D, H = 8.8, 3.8, 2.6
    m.box(-W / 2 - 0.2, W / 2 + 0.2, -D / 2 - 0.2, D / 2 + 0.2, 0.0, 0.3, "roof")
    for f in range(2):  # 1 階・2 階の白いかべ（panel）とまど（glass の帯）・かべの帯（soffit）
        z0 = 0.3 + f * 1.25
        m.box(-W / 2, W / 2, -D / 2, D / 2, z0, z0 + 1.25, "panel", "soffit", "soffit")
        for x in [(-W / 2 + 0.55) + i * 0.9 for i in range(10)]:
            m.box(x - 0.2, x + 0.2, -D / 2 - 0.05, -D / 2, z0 + 0.3, z0 + 1.0, "bay")
            m.box(x - 0.2, x + 0.2, D / 2, D / 2 + 0.05, z0 + 0.3, z0 + 1.0, "bay")
        m.box(-W / 2 - 0.08, W / 2 + 0.08, -D / 2 - 0.08, D / 2 + 0.08, z0 + 1.15, z0 + 1.25, "ledge")
    # 正面のまん中の玄関（少し前へ出たポーチ・柱）
    m.box(-1.3, 1.3, -D / 2 - 1.0, -D / 2, 0.3, 2.85, "panel", "soffit")
    for x in (-1.2, -0.45, 0.45, 1.2):
        m.cyl(x, -D / 2 - 0.9, 0.09, 0.3, 1.55, "ledge", "ledge", 6)
    m.box(-0.45, 0.45, -D / 2 - 1.03, -D / 2 - 0.98, 0.3, 1.3, "fin")  # 玄関のとびら
    # 屋根: 急な寄棟（マンサードに近い）・屋根まど
    m.roof(-W / 2 - 0.25, W / 2 + 0.25, -D / 2 - 0.25, D / 2 + 0.25, 2.8, H + 1.5, W / 2 - 1.6, 0.25, "roof")
    m.roof(-1.5, 1.5, -D / 2 - 1.15, -D / 2 + 0.2, 2.85, 3.7, 0.4, 0.1, "roof")
    for x in (-3.2, -1.9, 1.9, 3.2):
        m.box(x - 0.28, x + 0.28, -D / 2 + 0.25, -D / 2 + 0.75, 3.0, 3.6, "panel", "roof")
        m.box(x - 0.18, x + 0.18, -D / 2 + 0.22, -D / 2 + 0.25, 3.1, 3.5, "bay")
    for x in (-2.6, 2.6):  # えんとつ
        m.box(x - 0.18, x + 0.18, -0.2, 0.2, 3.6, 4.4, "red")
    main = m.done()
    g = M("lm_kihinkan_g", "station")
    lawn(g, rect(-13, 13, -12, 8), 0.04)
    lawn(g, rect(-2.0, 2.0, -12, -D / 2 - 1.1), 0.06, "roof")  # 玄関への道
    for k, (x, y) in enumerate(((-11, 6), (-8, 6.5), (8, 6.4), (11, 5.6), (-11.5, -6), (11.4, -7), (-6, -10), (6.5, -10.5))):
        tree(g, x, y, 3.4, 1.4, k)
    return main, g.done()


def stepgreen():
    """階段の緑のビル: 片がわが階段のように下がる庭（各段に木と草）になった大きなビル。高さ 約 60 m → 16。
    よくある「階段の庭のビル」を自分の比で作る（段の数・ガラスの面・横はばは実物とちがう）"""
    m = M("lm_stepgreen", "station")
    W, D, H, N = 18.0, 14.0, 16.0, 12
    m.box(-W / 2, W / 2, -D / 2 + 3.0, D / 2, 0.0, H, "glass", "roof", "roof")  # うしろのガラスのビル
    m.box(-W / 2 - 0.1, W / 2 + 0.1, D / 2 - 0.1, D / 2 + 0.05, 0.0, H, "panel")
    for k in range(N):  # 前（−Y）へ下がる段の庭。段ごとに、草の面と、ふちの手すり（ledge）
        z = H * (k + 1) / N
        yf = -D / 2 - 5.0 + 8.0 * k / N
        m.box(-W / 2, W / 2, yf, -D / 2 + 3.0, z - H / N, z, "panel", "grass", "roof")
        m.box(-W / 2, W / 2, yf - 0.02, yf + 0.02, z - H / N + 0.15, z - 0.2, "glass")
        m.box(-W / 2, W / 2, yf, yf + 0.15, z, z + 0.25, "ledge")
    for k in range(0, N, 1):
        z = H * (k + 1) / N
        yf = -D / 2 - 5.0 + 8.0 * k / N
        for x in (-W / 2 + 1.5 + i * 3.0 for i in range(6)):
            m.blob(x + (k % 2) * 1.2, yf + 0.5, z + 0.45, 0.75, 0.45, 0.45, "leaf", 6, 3)
    m.box(-2.0, 2.0, -D / 2 - 5.05, -D / 2 - 4.9, 0.0, 1.0, "shop")  # 入口
    return m.done(), None


def cityhall():
    """市役所前の広場: 15 階ほどの市役所（低い 3 階の台の上に、白いかべとガラスのたての帯のビル）と、前の芝生の広場。
    ビル 約 60 × 36 × 60 m → 16 × 10 × 16"""
    m = M("lm_cityhall", "station")
    m.box(-8.6, 8.6, -0.6, 10.6, 0.0, 3.0, "shop", "roof", "roof", "shop")  # 低い台（1〜3 階・ガラスの店の面）
    m.box(-8.7, 8.7, -0.7, 10.7, 3.0, 3.3, "ledge")
    m.box(-6.5, 6.5, 1.0, 9.0, 3.3, 15.5, "panel", "roof", "roof", "panel")  # 上のビル（白います目）
    for x in (-4.5, -1.5, 1.5, 4.5):  # 正面のガラスのたての帯
        m.box(x - 0.9, x + 0.9, 0.96, 1.0, 3.6, 15.2, "glass")
        m.box(x - 0.9, x + 0.9, 9.0, 9.04, 3.6, 15.2, "glass")
    for z in (6.5, 9.7, 12.9):  # 横の帯
        m.box(-6.6, 6.6, 0.9, 9.1, z, z + 0.15, "ledge")
    m.box(-6.8, 6.8, 0.8, 9.2, 15.5, 16.0, "ledge")
    m.box(-2.0, 2.0, 3.0, 6.0, 16.0, 17.2, "panel", "roof")  # 屋上の機械の部屋
    m.box(-3.0, 3.0, -1.9, -0.6, 2.2, 2.45, "ledge")  # 入口のひさし
    for x in (-2.8, 2.8):
        m.cyl(x, -1.7, 0.1, 0.0, 2.2, "ledge", "ledge", 6)
    for x in (-5.5, 0.0, 5.5):  # 旗の柱
        m.cyl(x, -9.0, 0.06, 0.0, 4.5, "ledge", "ledge", 6)
    main = m.done()
    g = M("lm_cityhall_g", "station")
    lawn(g, rect(-9, 9, -14, -2), 0.05)
    lawn(g, rect(-1.5, 1.5, -14, -1.9), 0.07, "roof")
    for k, x in enumerate((-8, -5, 5, 8)):
        tree(g, x, -13, 3.0, 1.2, k)
    return main, g.done()


def shipgarden():
    """船の形の水上公園: 川ぞいの公園に、船の底のような曲がった屋根の 2 階のしせつ（屋根の上は芝生の広場）。
    よくある「船の形の屋根」を自分で作る。約 50 × 20 m → 14 × 5.5"""
    m = M("lm_shipgarden", "station")
    L, B, H = 14.0, 5.5, 3.2
    prof = []
    for k in range(9):  # 船の横の形（y-z の断面・下がまるい）
        a = math.pi * k / 8
        prof.append((B / 2 * math.cos(a), 0.6 + H * 0.5 * (1 - math.sin(a) ** 0.6)))
    # 長さ方向に、前とうしろが細くなる 5 つの断面をつなぐ（船首 +x）
    xs = [-L / 2, -L / 4, 0, L / 4, L / 2]
    sc = [0.55, 0.92, 1.0, 0.9, 0.25]
    rings = [[(x, y * s, z) for y, z in prof] for x, s in zip(xs, sc)]
    m.cache = {}
    n = len(prof)
    for i in range(len(rings) - 1):
        a, b = rings[i], rings[i + 1]
        for j in range(n - 1):
            m.poly([a[j], a[j + 1], b[j + 1], b[j]], "wood", QUAD)
        m.poly([a[-1], a[0], b[0], b[-1]], "grass", QUAD)  # 上の甲板の面（船の口をふさぐ）
    for ring, back in ((rings[0], True), (rings[-1], False)):
        pts = list(reversed(ring)) if back else ring
        m.poly(pts, "glass")
    # 甲板（芝生）と手すり・階段・下の柱
    m.box(-L / 2, L / 4, -B / 2 * 0.9, B / 2 * 0.9, H * 0.5 + 0.6, H * 0.5 + 0.7, "grass")
    fence(m, -L / 2, -B / 2 * 0.95, L / 4, -B / 2 * 0.95, H * 0.5 + 1.4, "ledge")
    for x in (-5, -1, 3):
        m.cyl(x, 0, 0.25, 0.0, 0.8, "roof", "roof", 6)
    stairs(m, -L / 2 - 1.5, -L / 2 + 0.2, -B / 2 - 2.0, 2.0, H * 0.5 + 0.7, 6, "roof")
    main = m.done()
    g = M("lm_shipgarden_g", "station")
    lawn(g, rect(-10, 10, -6, 6), 0.03, "roof")
    for k, (x, y) in enumerate(((-9, 5), (9, 5), (-9, -5), (9.2, -4.6))):
        tree(g, x, y, 3.0, 1.1, k)
    return main, g.done()


def korokan():
    """鴻臚館あと: 古代の外国のお客をむかえた館のあと。発掘のあとをおおう低い展示館と、柱を立て直した奈良時代ふうの建物（朱の柱・白いかべ・瓦）。
    展示館 約 40 × 25 m → 11 × 7、建物 約 20 × 10 m → 5.5 × 2.8"""
    m = M("lm_korokan", "hakata")
    m.box(-6, 6, 0, 7, 0.0, 2.2, "white", "tile", "paving")
    m.box(-6.1, 6.1, -0.05, 7.05, 2.2, 2.45, "steel")
    m.box(-1.8, 1.8, -0.06, 0, 0.0, 1.6, "glass")
    # 立て直した建物: 基だん・朱の柱 8 本・白いかべ・瓦の寄棟
    by = -5.5
    m.box(-3.4, 3.4, by - 1.9, by + 1.9, 0.0, 0.4, "paving")
    for x in [-2.7 + i * 0.9 for i in range(7)]:
        for y in (by - 1.4, by + 1.4):
            m.cyl(x, y, 0.13, 0.4, 2.2, "red", "red", 6)
    m.box(-2.6, 2.6, by - 1.2, by + 1.2, 0.4, 2.1, "white", "white", "paving")
    m.box(-2.9, 2.9, by - 1.55, by + 1.55, 2.0, 2.25, "red_plain")
    m.hip_roof(0, by, 3.9, 2.4, 1.8, 2.2, 3.6, 0.25, "tile", "eave", "steel", nx=(2, 1), lift=0.25)
    m.box(-1.9, 1.9, by - 0.15, by + 0.15, 3.5, 3.8, "steel")
    main = m.done()
    g = M("lm_korokan_g", "station")
    lawn(g, rect(-8, 8, -9, 9), 0.03)
    for k, (x, y) in enumerate(((-7, 8), (7, 8), (-7.4, -8), (7.2, -8.2))):
        tree(g, x, y, 3.2, 1.3, k)
    return main, g.done()


def heiwadai():
    """平和台の競技場: 陸上の赤いトラック（6 レーン）・芝のまん中・屋根つきの観客席。名場面: トラック 1 周を 1/2 の長さで（40 × 26）"""
    m = M("lm_heiwadai", "station")
    R, S = 9.0, 11.0  # まがる所の半径・まっすぐの半分
    def track(r0, r1, z, cell):
        pts_o, pts_i = [], []
        for side in (1, -1):
            for k in range(9):
                a = -math.pi / 2 + math.pi * k / 8
                cx = side * S
                pts_o.append((cx + side * r1 * math.cos(a), side * r1 * math.sin(a)))
                pts_i.append((cx + side * r0 * math.cos(a), side * r0 * math.sin(a)))
        n = len(pts_o)
        m.cache = {}
        for i in range(n):
            j = (i + 1) % n
            a0, a1, b0, b1 = pts_o[i], pts_o[j], pts_i[i], pts_i[j]
            m.poly([(b0[0], b0[1], z), (b1[0], b1[1], z), (a1[0], a1[1], z), (a0[0], a0[1], z)], cell, QUAD)
            m.poly([(a0[0], a0[1], 0.0), (a1[0], a1[1], 0.0), (b1[0], b1[1], 0.0), (b0[0], b0[1], 0.0)], cell, QUAD)
            m.poly([(a0[0], a0[1], 0.0), (a0[0], a0[1], z), (a1[0], a1[1], z), (a1[0], a1[1], 0.0)], cell, QUAD)
            m.poly([(b1[0], b1[1], 0.0), (b1[0], b1[1], z), (b0[0], b0[1], z), (b0[0], b0[1], 0.0)], cell, QUAD)
    track(R - 2.0, R, 0.08, "red")
    # 観客席（うしろ +Y の長い側）: 段・屋根・柱
    for k in range(6):
        m.box(-S, S, R + 0.6 + k * 0.7, R + 1.3 + k * 0.7, 0.0, 0.4 + k * 0.45, "roof", "roof")
    for x in (-S, -S / 2, 0, S / 2, S):
        m.box(x - 0.15, x + 0.15, R + 5.0, R + 5.3, 0.0, 5.0, "ledge")
    m.box(-S - 0.5, S + 0.5, R + 0.8, R + 5.4, 5.0, 5.25, "panel", "roof", "soffit")
    # ほかの 3 方の土手（芝生は緑のメッシュ）
    main = m.done()
    g = M("lm_heiwadai_g", "station")
    pts = []
    for side in (1, -1):
        for k in range(9):
            a = -math.pi / 2 + math.pi * k / 8
            pts.append((side * S + side * (R - 2.0) * math.cos(a), side * (R - 2.0) * math.sin(a)))
    lawn(g, pts, 0.07)
    for k, (x, y) in enumerate(((-S - R - 1.5, 6), (S + R + 1.5, 6), (-S - R - 1.5, -6), (S + R + 1.5, -6), (0, -R - 2.5), (-8, -R - 2.5), (8, -R - 2.5))):
        tree(g, x, y, 3.4, 1.4, k)
    return main, g.done()


def animal_giraffe(m, x, y, s=1.0):
    """キリンの像（黄色と茶のもよう = gold）"""
    for dx in (-0.35, 0.35):
        for dy in (-0.5, 0.5):
            m.box(x + dx * s - 0.08 * s, x + dx * s + 0.08 * s, y + dy * s - 0.08 * s, y + dy * s + 0.08 * s, 0, 1.4 * s, "gold")
    m.blob(x, y, 1.6 * s, 0.5 * s, 0.8 * s, 0.4 * s, "gold", 6, 3)
    m.bar((x, y - 0.6 * s, 1.7 * s), (x, y - 1.1 * s, 3.3 * s), 0.2 * s, 0.2 * s, "gold")
    m.blob(x, y - 1.3 * s, 3.4 * s, 0.18 * s, 0.38 * s, 0.18 * s, "gold", 6, 3)


def animal_elephant(m, x, y, s=1.0):
    """ゾウの像（灰色 = steel ではなく paving）"""
    m.blob(x, y, 1.4 * s, 0.9 * s, 1.3 * s, 0.85 * s, "paving", 7, 4)
    for dx in (-0.5, 0.5):
        for dy in (-0.7, 0.7):
            m.cyl(x + dx * s, y + dy * s, 0.25 * s, 0, 0.9 * s, "paving", "paving", 6)
    m.blob(x, y - 1.35 * s, 1.75 * s, 0.6 * s, 0.55 * s, 0.6 * s, "paving", 6, 3)
    m.bar((x, y - 1.75 * s, 1.6 * s), (x, y - 2.0 * s, 0.4 * s), 0.18 * s, 0.18 * s, "paving")
    for dx in (-0.65, 0.65):
        m.blob(x + dx * s, y - 1.2 * s, 1.8 * s, 0.1 * s, 0.4 * s, 0.45 * s, "paving", 6, 3)


def zoo():
    """動物園: 山の上の動物園の名場面。入口の門（屋根・柵の門）・キリンとゾウの場所（柵・小屋・岩）・木。28 × 22"""
    m = M("lm_zoo", "hakata")
    # 入口の門: 2 本のはしらと、ゆるい山形の屋根・券売所
    for x in (-4.0, 4.0):
        m.box(x - 0.5, x + 0.5, -10.5, -9.5, 0.0, 3.2, "white", "steel")
    m.roof(-5.2, 5.2, -11.2, -8.8, 3.2, 4.0, 4.0, 0.2, "tile")
    m.box(-6.8, -5.0, -10.6, -9.0, 0.0, 2.2, "shop", "steel")
    m.box(5.0, 6.8, -10.6, -9.0, 0.0, 2.2, "shop", "steel")
    # キリンの場所（右）・ゾウの場所（左）の柵と小屋
    for cx in (-7.5, 7.5):
        fence(m, cx - 5.5, -6, cx + 5.5, -6, 1.0, "steel")
        fence(m, cx - 5.5, -6, cx - 5.5, 6, 1.0, "steel")
        fence(m, cx + 5.5, -6, cx + 5.5, 6, 1.0, "steel")
        m.box(cx - 3.0, cx + 3.0, 6.5, 9.5, 0.0, 3.0 if cx > 0 else 2.4, "paving", "tile")
        m.roof(cx - 3.3, cx + 3.3, 6.2, 9.8, 3.0 if cx > 0 else 2.4, 4.4 if cx > 0 else 3.6, 2.0, 0.2, "tile")
    animal_giraffe(m, 6.0, 0.5, 1.2)
    animal_giraffe(m, 9.0, 2.5, 1.0)
    animal_elephant(m, -7.5, 1.0, 1.15)
    m.blob(-10.5, 3.5, 0.8, 1.4, 1.0, 0.8, "paving", 6, 3)  # 岩
    main = m.done()
    g = M("lm_zoo_g", "station")
    lawn(g, rect(-14, 14, -8.5, 11), 0.04)
    lawn(g, rect(-3.0, 3.0, -12, 11), 0.06, "roof")
    for k, (x, y) in enumerate(((-13, 10), (-1.5, 10.5), (1.5, 10.5), (13, 10), (-13, -7), (13, -7), (-1.8, 0), (1.8, 4))):
        tree(g, x, y, 3.6, 1.5, k)
    return main, g.done()


def botanical():
    """植物園: 丘の上のガラスの温室（まるい屋根のまん中と、両がわの低い温室）と、花だん。温室 約 40 × 20 m → 11 × 5.5"""
    m = M("lm_botanical", "station")
    m.box(-6, 6, -2.8, 2.8, 0.0, 0.4, "roof")
    m.box(-5.6, -1.8, -2.4, 2.4, 0.4, 2.4, "glass", "glass")
    m.box(1.8, 5.6, -2.4, 2.4, 0.4, 2.4, "glass", "glass")
    m.lathe(0, 0, [(2.6, 0.4), (2.6, 2.6), (2.35, 3.6), (1.7, 4.4), (0.9, 4.9), (0.0, 5.05)], "glass", None, 12)
    for a in range(6):  # ガラスの骨（白）
        ang = math.pi * 2 * a / 6
        m.bar((2.62 * math.cos(ang), 2.62 * math.sin(ang), 0.4), (2.62 * math.cos(ang), 2.62 * math.sin(ang), 2.6), 0.08, 0.08, "ledge")
    m.box(-0.6, 0.6, -3.0, -2.5, 0.4, 1.6, "shop")
    main = m.done()
    g = M("lm_botanical_g", "station")
    lawn(g, rect(-9, 9, -9, 5), 0.04)
    for k, x in enumerate((-6, -2, 2, 6)):  # 花だん（赤い花の玉）
        lawn(g, rect(x - 1.5, x + 1.5, -7.5, -5.0), 0.12, "grass")
        for dx in (-0.8, 0.0, 0.8):
            g.blob(x + dx, -6.25, 0.3, 0.35, 0.35, 0.22, "red", 6, 3)
    for k, (x, y) in enumerate(((-8, 4), (8, 4), (-8, -3), (8, -3))):
        tree(g, x, y, 3.2, 1.3, k)
    return main, g.done()


def minamikoen():
    """南公園の展望台: 木の多い丘（高さ 5）の上の、屋根のある展望のあずまやと、手すりの見晴らし台。丘 26 × 22"""
    g = M("lm_minamikoen", "station")
    # 丘（段々の 3 つの台形・草）
    for k, (w, d, z0, z1) in enumerate(((24, 20, 0.0, 1.8), (17, 14, 1.8, 3.6), (10, 9, 3.6, 5.0))):
        g.tbox(0, 0, w, d, w - 2.5, d - 2.5, z0, z1, "grass", "grass", "grass")
    # 見晴らし台（木の床・手すり）とあずまや
    g.box(-3.5, 3.5, -3.5, 3.5, 5.0, 5.25, "wood")
    for (x0, y0, x1, y1) in ((-3.5, -3.5, 3.5, -3.5), (3.5, -3.5, 3.5, 3.5), (-3.5, -3.5, -3.5, 3.5)):
        g.bar((x0, y0, 6.1), (x1, y1, 6.1), 0.08, 0.08, "ledge")
    for x in (-1.5, 1.5):
        for y in (0.5, 3.0):
            g.box(x - 0.12, x + 0.12, y - 0.12, y + 0.12, 5.25, 7.4, "wood")
    g.roof(-2.2, 2.2, -0.2, 3.7, 7.4, 8.4, 0.6, 0.6, "roof")
    stairs(g, -1.0, 1.0, -12.0, 3.0, 1.8, 6, "roof")
    for k, (x, y) in enumerate(((-11, 9), (11, 9), (-11, -9), (11.5, -8.5))):
        tree(g, x, y, 3.4, 1.4, k)
    main = g.done()
    # 丘の上に立つ木（下の木は地面の高さなので、丘の段に合わせて上げた木を足す）
    g2 = M("lm_minamikoen_g", "station")
    for k, (x, y, z) in enumerate(((-6.0, 5.0, 1.8), (6.2, 4.6, 1.8), (-6.5, -4.8, 1.8), (6.4, -5.0, 1.8), (-3.8, 3.2, 3.6), (4.0, -3.0, 3.6))):
        g2.cyl(x, y, 0.16, z, z + 1.8, "wood", "wood", 6)
        g2.blob(x, y, z + 2.3, 1.3, 1.3, 1.0, "leaf", 7, 4)
    return main, g2.done()


def science():
    """科学館: 4 階ほどの新しいビル（ガラスと白いかべ）と、屋上の銀色の丸いプラネタリウムの屋根。約 50 × 40 × 20 m → 14 × 11 × 5.5"""
    m = M("lm_science", "station")
    m.box(-7, 7, -5.5, 5.5, 0.0, 5.5, "panel", "roof", "roof", "glass")
    m.box(-7.05, 7.05, -5.55, 5.55, 1.5, 1.7, "ledge")
    m.box(-2.4, 2.4, -6.6, -5.5, 0.0, 1.6, "glass", "roof")
    m.lathe(2.0, 1.0, [(3.4, 5.5), (3.4, 6.0), (3.0, 7.3), (2.1, 8.3), (1.1, 8.8), (0.0, 8.95)], "fin", None, 14)
    m.box(-6.5, -3.0, -5.6, 5.6, 5.5, 6.4, "glass", "roof")
    return m.done(), None


def gokoku():
    """護国神社: 白木の大きな鳥居（高さ 約 15 m → 4.1）、長い参道、緑の銅の屋根の大きな拝殿。名場面 18 × 30"""
    sh = placed(hk.make_shrine(), 0, 7.0, 0, 0.9)
    main = join("lm_gokoku", [sh, placed(hk.make_toro(), -3.0, -2.0, 0, 0.9), placed(hk.make_toro(), 3.0, -2.0, 0, 0.9)])
    g = M("lm_gokoku_g", "station")
    lawn(g, rect(-2.0, 2.0, -15, 1.5), 0.04, "roof")  # 参道
    lawn(g, rect(-9, 9, 1.5, 15), 0.03, "roof")
    for k, y in enumerate((-13, -10, -7, -4)):
        tree(g, -4.5, y, 4.0, 1.5, k)
        tree(g, 4.5, y, 4.0, 1.5, k + 1)
    for k, (x, y) in enumerate(((-8, 13), (8, 13), (-8.5, 4), (8.5, 4))):
        tree(g, x, y, 4.2, 1.6, k)
    big = placed(wood_torii("lm_gokoku_torii", 5.2, 4.1), 0, -12.0)
    gj = join("lm_gokoku_g", [g.done(), big])
    return main, gj


def torikai():
    """鳥飼八幡宮: 朱の鳥居と、建て直した新しい社殿（入母屋の屋根）。境内 約 30 × 40 m → 8 × 11"""
    parts = shrine_set("torikai", 0.55, "red", 3.0, 2.8, -6.0, -4.4)
    main = join("lm_torikai", parts)
    g = M("lm_torikai_g", "station")
    lawn(g, rect(-4.8, 4.8, -7.0, 5.5), 0.03, "roof")
    for k, (x, y) in enumerate(((-4.2, 4.6), (4.2, 4.6), (-4.4, -1.0), (4.4, -1.4))):
        tree(g, x, y, 3.2, 1.2, k)
    return main, g.done()


def nishikoen():
    """西公園の展望台: 海に向いた丘（高さ 6）の上の、手すりのある見晴らしの広場と、さくらの木。丘の上の小さな神社。丘 28 × 22"""
    g = M("lm_nishikoen", "station")
    for (w, d, z0, z1) in ((26, 20, 0.0, 2.2), (19, 14, 2.2, 4.4), (12, 9, 4.4, 6.0)):
        g.tbox(0, 0, w, d, w - 3.0, d - 3.0, z0, z1, "grass", "grass", "grass")
    g.box(-5.0, 5.0, -4.0, 1.0, 6.0, 6.2, "roof")  # 見晴らしの広場（海 = −Y）
    for (x0, y0, x1, y1) in ((-5, -4, 5, -4), (-5, -4, -5, 1), (5, -4, 5, 1)):
        g.bar((x0, y0, 7.0), (x1, y1, 7.0), 0.08, 0.08, "ledge")
        n = int(math.hypot(x1 - x0, y1 - y0) / 1.6)
        for k in range(n + 1):
            t = k / n
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            g.box(x - 0.06, x + 0.06, y - 0.06, y + 0.06, 6.2, 7.0, "ledge")
    stairs(g, 8.0, 10.0, -11.0, 3.0, 2.2, 6, "roof")
    main = g.done()
    g2 = M("lm_nishikoen_g", "station")
    for k, (x, y, z) in enumerate(((-10, 7, 0.0), (10, 7, 0.0), (-11, -6, 0.0), (11, -7, 0.0), (-7, 4.5, 2.2), (7, 4.5, 2.2), (-7.5, -4.5, 2.2), (-3.5, 3.0, 4.4), (3.5, 3.0, 4.4))):
        g2.cyl(x, y, 0.16, z, z + 1.8, "wood", "wood", 6)
        g2.blob(x, y, z + 2.3, 1.3, 1.3, 1.0, "red" if k % 3 == 0 else "leaf", 7, 4)  # さくら（赤の玉は春の色の代わり）
    sh = placed(hk.make_shrine(), 0, 3.4, 0, 0.32)
    sh.location.z = 6.2
    shj = join("lm_nishikoen_s", [sh])  # 丘の上の小さな神社（hakata の組）
    return main, g2.done(), shj


def nagahamayatai():
    """長浜の屋台: 魚市場の近くの道ぞいに、屋台が 3 つならぶ（hakata の make_yatai をならべる）。12 × 3"""
    parts = []
    for k, x in enumerate((-4.8, 0.0, 4.8)):
        objs = hk.make_yatai("lmy_%d" % k, "a" if k != 1 else "b")
        main_o, night_o = objs
        bpy.data.objects.remove(night_o)
        parts.append(placed(main_o, x, 0))
    return join("lm_nagahamayatai", parts), None


def tojinmachi():
    """唐人町の商店街: アーケード（hakata の make_arcade と同じ形）。基準点 = 通りのまん中・通り = x"""
    return join("lm_tojinmachi", [hk.make_arcade()]), None


def bx(x0, x1, y0, y1, h0, h1):
    return {"k": "box", "x": [x0, x1], "y": [h0, h1], "z": [y0, y1]}


# 当たりの案（1 か所 10 個まで・屋根に乗れる高さ）。見た目は当たりの外へ大きく出さない。木と芝生は当たりなし
COLLIDERS = {
    "lm_kego": [bx(-3.3, 3.3, -4.6, 0.0, 0.0, 3.3), bx(-3.5, 3.5, 0.3, 5.3, 0.0, 4.4)],
    "lm_suikyo": [bx(-2.2, 2.2, -3.1, 0.0, 0.0, 2.2), bx(-2.4, 2.4, 0.2, 3.6, 0.0, 3.0)],
    "lm_kihinkan": [bx(-4.4, 4.4, -1.9, 1.9, 0.0, 3.3), bx(-1.3, 1.3, -2.9, -1.9, 0.0, 2.85)],
    "lm_stepgreen": [bx(-9, 9, -4.0, 7.0, 0.0, 16.0)] + [bx(-9, 9, -12.0 + 8.0 * k / 6, -4.0, 0.0, 16.0 * (2 * k + 1) / 12) for k in range(6)],
    "lm_cityhall": [bx(-8.6, 8.6, -0.6, 10.6, 0.0, 3.3), bx(-6.5, 6.5, 1.0, 9.0, 3.3, 16.0)],
    "lm_shipgarden": [bx(-7.0, 3.5, -2.6, 2.6, 0.0, 2.3), bx(3.5, 7.0, -1.3, 1.3, 0.0, 2.3)],
    "lm_korokan": [bx(-6, 6, 0, 7, 0.0, 2.45), bx(-2.9, 2.9, -7.0, -4.0, 0.0, 2.3)],
    "lm_heiwadai": [bx(-11, 11, 9.6, 14.4, 0.0, 2.6), bx(-11.5, 11.5, 9.8, 14.4, 5.0, 5.25)],
    "lm_zoo": [bx(-4.5, -3.5, -10.5, -9.5, 0, 3.2), bx(3.5, 4.5, -10.5, -9.5, 0, 3.2), bx(-5.2, 5.2, -11.2, -8.8, 3.2, 3.6),
               bx(-10.5, -4.5, 6.5, 9.5, 0, 2.4), bx(4.5, 10.5, 6.5, 9.5, 0, 3.0)],
    "lm_botanical": [bx(-6, 6, -2.8, 2.8, 0.0, 2.4), {"k": "cyl", "at": [0, 0], "d": 5.2, "y": [0.0, 4.4]}],
    "lm_minamikoen": [bx(-12, 12, -10, 10, 0.0, 1.8), bx(-8.5, 8.5, -7, 7, 1.8, 3.6), bx(-5, 5, -4.5, 4.5, 3.6, 5.25)],
    "lm_science": [bx(-7, 7, -5.5, 5.5, 0.0, 5.5), bx(-6.5, -3.0, -5.5, 5.5, 5.5, 6.4), {"k": "cyl", "at": [2.0, 1.0], "d": 6.4, "y": [5.5, 8.2]}],
    "lm_gokoku": [bx(-4.3, 4.3, 2.5, 6.8, 0.0, 4.4), bx(-4.8, 4.8, 7.3, 13.8, 0.0, 6.2)],
    "lm_torikai": [bx(-2.9, 2.9, -4.1, 0.0, 0.0, 2.9), bx(-3.1, 3.1, 0.3, 4.7, 0.0, 3.9)],
    "lm_nishikoen": [bx(-13, 13, -10, 10, 0.0, 2.2), bx(-9.5, 9.5, -7, 7, 2.2, 4.4), bx(-6, 6, -4.5, 4.5, 4.4, 6.2)],
    "lm_nagahamayatai": [bx(-6.9, -2.7, -0.9, 0.9, 0, 1.4), bx(-2.1, 2.1, -0.9, 0.9, 0, 1.4), bx(2.7, 6.9, -0.9, 0.9, 0, 1.4)],
    # アーケード（hk.make_arcade と同じ形・x を +71.2 ずらしてまん中が 0）: 北と南の店 8 けん（高さ 4.6）と、アーチの屋根の上（乗れる）。9 こ
    "lm_tojinmachi": [bx(sx0 + 71.2, sx1 + 71.2, y0, y1, 0.0, 4.6) for y0, y1 in ((-7.5, -3.4), (3.4, 7.5)) for sx0, sx1 in hk.SHOP_X]
                     + [bx(-14.8, 14.8, -3.4, 3.4, 6.9, 7.2)],
}

BUILDERS = [
    ("kego", kego, "hakata"), ("suikyo", suikyo, "hakata"), ("kihinkan", kihinkan, "station"), ("stepgreen", stepgreen, "station"),
    ("cityhall", cityhall, "station"), ("shipgarden", shipgarden, "station"), ("korokan", korokan, "hakata"),
    ("heiwadai", heiwadai, "station"), ("zoo", zoo, "hakata"), ("botanical", botanical, "station"), ("minamikoen", minamikoen, "station"),
    ("science", science, "station"), ("gokoku", gokoku, "hakata"), ("torikai", torikai, "hakata"), ("nishikoen", nishikoen, "station"),
    ("nagahamayatai", nagahamayatai, "hakata"), ("tojinmachi", tojinmachi, "hakata"),
]


# 組の名前 → 画像の組（_g は station・_s は hakata）
def setname_of(name, main_set):
    if name.endswith("_g"):
        return "station"
    if name.endswith("_s"):
        return "hakata"
    return main_set


def solid_facts(ob):
    f = hk.check_solid(ob)
    return f


def export_one(out, ob, setname):
    scene = bpy.context.scene
    for o in scene.objects:
        o.select_set(o == ob)
    bpy.context.view_layer.objects.active = ob
    me = ob.data
    me.materials.clear()
    me.materials.append(bpy.data.materials.get("pbr_" + setname) or bpy.data.materials.new("pbr_" + setname))
    path = os.path.join(out, ob.name + ".fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_tspace=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
    raw = open(path, "rb").read()
    assert b"/tmp" not in raw and b"\\Users\\" not in raw and b"/home/" not in raw, "FBX に PC の場所が入った: " + path
    me.calc_loop_triangles()
    lo = [round(min(v.co[k] for v in me.vertices), 3) for k in range(3)]
    hi = [round(max(v.co[k] for v in me.vertices), 3) for k in range(3)]
    uvs = [tuple(q.uv) for q in me.uv_layers["UVMap"].data]
    return {"set": setname, "triangles": len(me.loop_triangles), "min_studs": lo, "max_studs": hi,
            "bounds_studs": [round(hi[k] - lo[k], 3) for k in range(3)], "pivot": "底のまん中（0, 0, 0）", "front": "-Y",
            "uv_in_0_1": all(-1e-6 <= a <= 1 + 1e-6 and -1e-6 <= b <= 1 + 1e-6 for a, b in uvs),
            "sha256": hashlib.sha256(raw).hexdigest(), **solid_facts(ob)}


def render_previews(out, built):
    """1 か所 1 枚の見本の絵（上げてある画像のリポジトリの控えをはる）"""
    cam, co = hk.setup_render(int(os.environ.get("LM_SAMPLES", "24")))
    scene = bpy.context.scene
    mats = {"hakata": hk.show_material("show_hakata", "hakata"), "station": hk.show_material("show_station", "station")}
    ground = bpy.data.meshes.new("ground")
    ground.from_pydata([(-80, -80, -0.02), (80, -80, -0.02), (80, 80, -0.02), (-80, 80, -0.02)], [], [(0, 1, 2, 3)])
    ground.materials.append(hk.flat_material((196, 192, 182)))
    gob = bpy.data.objects.new("ground", ground)
    scene.collection.objects.link(gob)
    pv = os.path.join(out, "preview")
    os.makedirs(pv, exist_ok=True)
    for lid, objs in built:
        for o in scene.objects:
            if o.type == "MESH" and o.name not in ("ground",):
                o.hide_render = o not in [b for b, _ in objs]
        lo = Vector((1e9, 1e9, 1e9))
        hi = Vector((-1e9, -1e9, -1e9))
        for ob, setname in objs:
            ob.data.materials.clear()
            ob.data.materials.append(mats[setname])
            for v in ob.data.vertices:
                lo = Vector(map(min, lo, v.co))
                hi = Vector(map(max, hi, v.co))
        c = (lo + hi) / 2
        r = max((hi - lo).length / 2, 3.0)
        d = r / math.tan(math.radians(25)) * 1.05
        loc = c + Vector((d * 0.55, -d * 0.75, d * 0.45))
        hk.shoot(pv, [("%s.png" % lid, tuple(loc), tuple(c), 50, (960, 640))])


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = os.path.abspath(args[0] if args else "lm100_tenjin_out")
    preview = len(args) > 1 and args[1] == "preview"
    only = os.environ.get("LM_ONLY", "")
    os.makedirs(out, exist_ok=True)
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    report, built = {}, []
    for lid, fn, main_set in BUILDERS:
        if only and lid not in only.split(","):
            continue
        res = fn()
        objs = []
        for ob in res:
            if ob is None:
                continue
            setname = setname_of(ob.name, main_set)
            objs.append((ob, setname))
        built.append((lid, objs))
    for lid, objs in built:
        total = 0
        for ob, setname in objs:
            report[ob.name] = export_one(out, ob, setname)
            total += report[ob.name]["triangles"]
            print("TRI", ob.name, report[ob.name]["triangles"], report[ob.name]["bounds_studs"], report[ob.name]["open_edges"], report[ob.name]["mixed_edges"])
        report["_total_lm_" + lid] = total
    report["_total"] = sum(v for k, v in report.items() if k.startswith("_total_lm_"))
    report["_colliders"] = {k: v for k, v in COLLIDERS.items() if not only or k[3:] in only.split(",")}
    assert all(len(v) <= 10 for v in COLLIDERS.values()), "当たりは 1 か所 10 個まで"
    json.dump(report, open(os.path.join(out, "lm100_tenjin_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("TOTAL", report["_total"])
    if preview:
        render_previews(out, built)


if __name__ == "__main__":
    main()
