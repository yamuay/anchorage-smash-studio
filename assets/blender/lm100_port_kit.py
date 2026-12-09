"""TOWN-LM100 port 組: 港・博多区の名所 18 か所（見た目のメッシュと当たりの案）。
計画: docs/proposals/town_lm100/PLAN.md の 4 章・8 章。id と緯度経度は docs/proposals/town_lm100/landmarks100.py。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/lm100_port_kit.py -- <出力フォルダ> [preview] [id,id,...]
    （クラウドでは pip の bpy で: python3 -c "import bpy, runpy, sys; sys.argv = ['x', '--', '<出力>']; runpy.run_path('assets/blender/lm100_port_kit.py', run_name='__main__')"）
出力:
    lm_<id>.fbx（1 部品）または lm_<id>_a.fbx・lm_<id>_b.fbx（画像の組がちがう 2 部品。同じ基準点）
    lm100_port_kit.json  三角形・大きさ（studs）・SHA-256・閉じた形か・当たりの案（Town13Colliders.json と同じ形）
    preview を付けると docs/proposals/town_lm100/preview/<id>.jpg（Cycles の見本の絵・軽くするため JPEG）

決まり（PLAN 8 章）:
- 1 か所 = MeshPart 1〜2 個。名前 lm_<id>（2 個なら lm_<id>_a = hakata の組・lm_<id>_b = station の組）
- 基準点 = 底のまん中（地面の高さ）・正面 = -Y。大きさは実物の寸法（m）× 1/13（K = (1/13)/0.28 studs/m）。
  形はこのファイルの中では m で作り、done() で K 倍する
- 例外: 船（lm_cruise_b）の基準点は水面のまん中（船体は水面の下 3 m まで）。橋（lm_deaibashi）の基準点は岸の地面の高さで、橋脚は下へ出る
- 画像は新しく作らない。上げてある hakata の組（real_hakata_kit.py の CELLS）と station の組（real_station_kit.py の CELLS）だけ
- 形は公開されている寸法と配置（文章）から自分で作ったもの。写真をトレースしない。会社・お店・寺社の名前・ロゴ・紋・看板の字・額の字・仏像は作らない
- 閉じた形（開いた辺 0・向きのちがう辺 0・裏返し 0）。FBX に PC の場所や画像の場所を入れない
- 当たり（box・cyl）は 1 か所 10 個まで。屋根に乗れるように、建物の上面の高さに合わせる
"""
import hashlib
import importlib.util
import json
import math
import os
import sys

import bpy  # noqa: I001（pip の bpy は、bmesh より先に読む）
import bmesh
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))

# 天神の台本（hakata kit の道具 + 画像の組をえらべる Mesh・export・solid_facts）を読む。import しても何も書き出さない
_spec = importlib.util.spec_from_file_location("town13_tenjin_kit", os.path.join(HERE, "town13_tenjin_kit.py"))
tk = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(tk)
hk = tk.hk
QUAD = hk.QUAD
K = (1 / 13) / 0.28  # m → 1/13 の studs


class M(tk.Mesh):
    """m で作って、done() で K 倍する Mesh。道具を少し足す"""

    def done(self):
        bmesh.ops.scale(self.bm, vec=Vector((K, K, K)), verts=list(self.bm.verts))
        return super().done()

    def loft(self, rings, side, cap):
        """同じ点の数の輪（3D）の列をつなぐ閉じた形（船体など）。両はしはふた 1 枚（ふくらんだ輪にする）"""
        self.cache = {}
        n = len(rings[0])
        for a, b in zip(rings, rings[1:]):
            for i in range(n):
                j = (i + 1) % n
                self.poly([a[i], a[j], b[j], b[i]], side, QUAD)
        self.poly(list(reversed(rings[0])), cap)
        self.poly(rings[-1], cap)

    def ring_prism(self, cx, cy, rx0, ry0, rx1, ry1, z0, z1, seg, side, top):
        """だ円の輪（内 rx0・ry0、外 rx1・ry1）を z0〜z1 にのばした閉じた形（堀・土塁）"""
        self.cache = {}
        P = lambda rx, ry, z: [(cx + rx * math.cos(2 * math.pi * k / seg), cy + ry * math.sin(2 * math.pi * k / seg), z) for k in range(seg)]
        oi, oo, ti, to = P(rx0, ry0, z0), P(rx1, ry1, z0), P(rx0, ry0, z1), P(rx1, ry1, z1)
        for i in range(seg):
            j = (i + 1) % seg
            self.poly([oo[i], oo[j], to[j], to[i]], side, QUAD)
            self.poly([oi[j], oi[i], ti[i], ti[j]], side, QUAD)
            self.poly([ti[i], to[i], to[j], ti[j]], top, QUAD)
            self.poly([oi[i], oi[j], oo[j], oo[i]], side, QUAD)


def arch_prof(half, z0, rise, thick, n=10):
    """y-z のアーチの板の断面（+half → -half の上の線と、thick 下の線）。extrude_x の _caps が 4 角でつなぐ形"""
    upper = [(half - 2 * half * k / n, z0 + rise * math.sin(math.pi * k / n)) for k in range(n + 1)]
    lower = [(y, z - thick) for y, z in upper]
    loop = list(reversed(lower)) + upper
    area = sum(loop[i][0] * loop[(i + 1) % len(loop)][1] - loop[(i + 1) % len(loop)][0] * loop[i][1] for i in range(len(loop)))
    return loop if area > 0 else list(reversed(loop))


def seg_prof(half, z0, rise, n=10):
    """アーチの下の弓形（妻のかべ）。n は偶数 → 点は奇数でふた 1 枚（ふくらんだ形）"""
    return [(half - 2 * half * k / n, z0 + rise * math.sin(math.pi * k / n)) for k in range(n + 1)]


# ======================= 共通の部品（m） =======================
def tree(g, x, y, h=7.0, r=2.6):
    """広葉樹（station の組: 幹 wood・葉 leaf）"""
    g.cyl(x, y, 0.25 * h / 7, 0, h * 0.45, "wood", "wood", 5)
    g.blob(x, y, h * 0.68, r, r * 0.92, h * 0.34, "leaf", 6, 3)


def pine(g, x, y, h=8.0):
    """松（幹が少しかたむき、平たい葉の段が 2 つ）"""
    g.bar((x, y, 0), (x + 0.6, y + 0.3, h * 0.75), 0.45, 0.45, "wood")
    g.blob(x + 0.3, y + 0.15, h * 0.62, 2.6, 2.2, 0.9, "leaf", 6, 3)
    g.blob(x + 0.7, y + 0.35, h * 0.88, 1.9, 1.6, 0.8, "leaf", 6, 3)


def palm(g, x, y, h=8.0):
    g.bar((x, y, 0), (x + 0.4, y, h), 0.4, 0.4, "wood")
    for k in range(5):
        a = 2 * math.pi * k / 5
        g.bar((x + 0.4, y, h), (x + 0.4 + 3.0 * math.cos(a), y + 3.0 * math.sin(a), h - 1.4), 0.9, 0.12, "leaf")


def mud_wall(m, x0, y0, x1, y1, h=2.4, t=0.6):
    """土塀（白いかべ・瓦の笠）。a → b の向きの線"""
    m.bar((x0, y0, h / 2), (x1, y1, h / 2), t, h, "white")
    m.bar((x0, y0, h + 0.2), (x1, y1, h + 0.2), t + 0.7, 0.4, "tile")


def irimoya(m, cx, cy, hx, hy, h_eave, h_ridge, wall="white", post="steel", base=0.8, lift=0.5, plinth="paving"):
    """入母屋の堂（石の基だん・白いかべ・こい色の柱・そりのある屋根・妻の三角・棟）。hx・hy = かべの半分"""
    m.box(cx - hx - 1.2, cx + hx + 1.2, cy - hy - 1.2, cy + hy + 1.2, 0, base, plinth)
    m.box(cx - hx, cx + hx, cy - hy, cy + hy, base, h_eave, wall, wall, plinth)
    nx = max(2, int(hx / 2.5))
    for i in range(nx + 1):  # 正面とうしろの柱
        x = cx - hx + 2 * hx * i / nx
        for y in (cy - hy - 0.05, cy + hy + 0.05):
            m.box(x - 0.3, x + 0.3, y - 0.2, y + 0.2, base, h_eave, post)
    for y in (cy - hy - 0.06, cy + hy + 0.06):  # 長押（なげし）
        m.box(cx - hx, cx + hx, y - 0.22, y + 0.22, h_eave - 1.0, h_eave - 0.6, post)
    ov = max(2.2, hx * 0.28)
    rr = hx * 0.45
    hm = h_eave + (h_ridge - h_eave) * 0.62
    m.hip_roof(cx, cy, hx + ov, hy + ov, rr, h_eave - 0.2, h_ridge, 0.6, "tile", "eave", "steel", nx=(2, 1), lift=lift)
    for s in (-1, 1):  # 妻の三角（白）
        x = cx + s * rr
        m.hexa([(x, cy - hy * 0.55, hm), (x + s * 0.15, cy - hy * 0.55, hm), (x + s * 0.15, cy + hy * 0.55, hm), (x, cy + hy * 0.55, hm),
                (x, cy - 0.1, h_ridge - 0.2), (x + s * 0.15, cy - 0.1, h_ridge - 0.2), (x + s * 0.15, cy + 0.1, h_ridge - 0.2), (x, cy + 0.1, h_ridge - 0.2)], "white")
    m.box(cx - rr - 0.6, cx + rr + 0.6, cy - 0.5, cy + 0.5, h_ridge - 0.4, h_ridge + 0.5, "steel")  # 棟
    for s in (-1, 1):  # 鬼瓦
        m.box(cx + s * (rr + 0.6) - 0.5, cx + s * (rr + 0.6) + 0.5, cy - 0.7, cy + 0.7, h_ridge - 0.5, h_ridge + 1.1, "steel")


def gable_gate(m, g, cx, cy, w, h, d=3.0, post_cell="wood", door=True):
    """薬医門・四脚門ふうの門（g = 柱と扉を作る Mesh）。w = 柱の間・h = 棟の高さ"""
    hp = h * 0.62
    for x in (cx - w / 2, cx + w / 2):
        g.cyl(x, cy, 0.32, 0, hp, post_cell, post_cell, 8)
        for y in (cy - d / 2, cy + d / 2):  # 控え柱（四脚）
            g.box(x - 0.18, x + 0.18, y - 0.18, y + 0.18, 0, hp - 0.4, post_cell)
    g.box(cx - w / 2 - 0.4, cx + w / 2 + 0.4, cy - 0.3, cy + 0.3, hp - 0.9, hp - 0.2, post_cell)  # 冠木
    g.box(cx - w / 2, cx + w / 2, cy - d / 2 - 0.2, cy + d / 2 + 0.2, hp - 0.2, hp + 0.3, post_cell)  # 梁
    if door:
        for s in (-1, 1):  # 開いた扉 2 枚（うちへ開く）
            x = cx + s * (w / 2 - 0.35)
            g.box(x - 0.07, x + 0.07, cy + 0.2, cy + 0.2 + w / 2 - 0.45, 0.1, hp - 1.1, post_cell)
    prof = [(y + cy, z) for y, z in hk.gable_prof(d / 2 + 1.6, hp + 0.1, h, 0.45, n=4, sori=0.35)]
    m.extrude_x(prof, cx - w / 2 - 1.5, cx + w / 2 + 1.5, "tile", "eave")
    m.box(cx - w / 2 - 1.4, cx + w / 2 + 1.4, cy - 0.35, cy + 0.35, h - 0.3, h + 0.35, "steel")  # 棟


def figure(m, x, y, z, h, cell, arm=True, hat=False):
    """銅像（ころもを着た人の形・顔や持ち物は作らない）。h = 像の高さ"""
    m.lathe(x, y, [(0.0, z), (0.21 * h, z), (0.19 * h, z + 0.12 * h), (0.15 * h, z + 0.55 * h), (0.13 * h, z + 0.78 * h), (0.0, z + 0.84 * h)], cell, cell, 8)
    m.blob(x, y, z + 0.9 * h, 0.07 * h, 0.07 * h, 0.08 * h, cell, 6, 3)
    if hat:
        m.cyl(x, y, 0.05 * h, z + 0.96 * h, z + 1.0 * h, cell, cell, 6)
    if arm:
        m.bar((x + 0.12 * h, y - 0.02 * h, z + 0.74 * h), (x + 0.2 * h, y - 0.16 * h, z + 0.6 * h), 0.06 * h, 0.06 * h, cell)
        m.bar((x - 0.12 * h, y - 0.02 * h, z + 0.74 * h), (x - 0.1 * h, y - 0.17 * h, z + 0.55 * h), 0.06 * h, 0.06 * h, cell)


def nobori(m, x, y, h, cell):
    """のぼり（字は入れない。色だけ）"""
    m.cyl(x, y, 0.06, 0, h, "metal", "metal", 4)
    m.box(x + 0.06, x + 0.75, y - 0.03, y + 0.03, h * 0.35, h - 0.3, cell)


def lantern_row(m, x0, x1, y, z, n, cell="red_plain"):
    for i in range(n):
        x = x0 + (x1 - x0) * (i + 0.5) / n
        m.blob(x, y, z, 0.28, 0.28, 0.4, cell, 6, 3)


def kc(**kw):
    """当たり（m → studs）。box: x=(x0,x1) y=(y0,y1) z=(z0,z1)（y = おく・z = 高さ）。Town13Colliders.json の形に直す"""
    r = lambda v: round(v * K, 4)
    if "d" in kw:
        return {"k": "cyl", "at": [r(kw["at"][0]), r(kw["at"][1])], "y": [r(kw["z"][0]), r(kw["z"][1])], "d": r(kw["d"])}
    return {"k": "box", "x": [r(kw["x"][0]), r(kw["x"][1])], "y": [r(kw["z"][0]), r(kw["z"][1])], "z": [r(kw["y"][0]), r(kw["y"][1])],
            "yaw": kw.get("yaw", 0)}


def hall_cols(cx, cy, hx, hy, h_eave, h_ridge):
    """入母屋の堂の当たり 3 こ: かべ・屋根の中ほど・棟の近く（屋根に乗ったとき見た目の中へしずまないように、屋根の面に近い高さの段にする）"""
    ov = max(2.2, hx * 0.28)
    b = hy + ov
    z_at = lambda y: h_eave - 0.2 + (h_ridge - h_eave + 0.2) * ((b - y) / b) ** 1.5  # hip_roof と同じそり
    y1, y2 = hy * 0.75, hy * 0.35
    return [kc(x=(cx - hx, cx + hx), y=(cy - hy, cy + hy), z=(0, h_eave)),
            kc(x=(cx - hx - ov * 0.5, cx + hx + ov * 0.5), y=(cy - y1, cy + y1), z=(h_eave, z_at(y1))),
            kc(x=(cx - hx * 0.6, cx + hx * 0.6), y=(cy - y2, cy + y2), z=(z_at(y1), z_at(y2)))]


def gable_cols(x0, x1, cy, half, h0, h1):
    """切妻の屋根の当たり 2 こ（半分の中ほどと棟の近く）"""
    za = h0 + (h1 - h0) * 0.5
    zb = h0 + (h1 - h0) * 0.85
    return [kc(x=(x0, x1), y=(cy - half * 0.5, cy + half * 0.5), z=(h0, za)), kc(x=(x0, x1), y=(cy - half * 0.15, cy + half * 0.15), z=(za, zb))]


# ======================= 18 か所 =======================
# どれも戻り値: (a = hakata の Mesh か None, b = station の Mesh か None, 当たりのリスト, 寸法のメモ)

def lm_bayside():
    """港の商業しせつ: 3 階の白い横長の建物・ガラスの入口と円柱の大水槽・海側の木のデッキと小さな船・ヤシ"""
    a, b = M("a", "hakata"), M("b", "station")
    W, D, H = 84.0, 40.0, 13.0
    a.box(-W / 2, W / 2, -D / 2, D / 2, 0, H, "metal", "steel", "paving", "shop")
    for z in (4.3, 8.6):  # 階の帯（白）
        a.box(-W / 2 - 0.3, W / 2 + 0.3, -D / 2 - 0.4, D / 2 + 0.4, z, z + 0.6, "white")
    a.box(-W / 2 - 0.6, W / 2 + 0.6, -D / 2 - 0.6, D / 2 + 0.6, H, H + 0.8, "white")  # 屋上のふち
    a.box(-14, 14, -8, 8, H + 0.8, H + 3.5, "metal", "steel")  # 屋上の機械室
    # 入口: 前に出たガラスの吹きぬけ（station の glass）と、中の円柱の水槽（hakata の water）を前に見せる
    b.box(-11, 11, -D / 2 - 9, -D / 2, 0, 16, "glass", "ledge", "ledge")
    a.box(-11.6, 11.6, -D / 2 - 9.6, -D / 2 + 0.2, 16, 17, "white")  # ひさしの板
    a.cyl(0, -D / 2 - 12.5, 2.2, 0, 9.0, "water", "white", 12)  # 大水槽（外にも見える 9 m の円柱）
    a.cyl(0, -D / 2 - 12.5, 2.6, 0, 0.8, "white", "white", 12)
    a.cyl(0, -D / 2 - 12.5, 2.5, 9.0, 9.6, "white", "white", 12)
    for x in (-W / 2 + 6, -W / 2 + 18, W / 2 - 18, W / 2 - 6):
        palm(b, x, -D / 2 - 6, 8)
    # 海側（+Y）の木のデッキ・手すり・桟橋・小さな船
    b.box(-W / 2, W / 2, D / 2, D / 2 + 12, 0, 0.6, "wood")
    a.box(-W / 2, W / 2, D / 2 + 11.8, D / 2 + 12, 0.6, 1.7, "metal")
    b.box(20, 26, D / 2 + 12, D / 2 + 30, -0.4, 0.5, "wood")  # 桟橋
    boat = [(x, [(x, -w, zb), (x, w, zb), (x, w * 1.1, 2.4), (x, -w * 1.1, 2.4)]) for x, w, zb in
            ((-11, 3.2, -0.8), (-6, 3.6, -1.2), (4, 3.6, -1.2), (9, 2.4, -0.6), (12, 0.4, 0.4))]
    a.loft([[(30 + x, D / 2 + 22 + y, z) for (x, y, z) in ring] for _, ring in boat], "white", "steel")
    a.box(30 - 7, 30 + 4, D / 2 + 19.6, D / 2 + 24.4, 2.4, 5.2, "shop", "white")  # 船の客室
    a.box(-W / 2 - 4, W / 2 + 4, -D / 2 - 18, -D / 2, 0, 0.1, "paving")  # 前の広場
    for k in range(6):  # 海側の弓形のガラスの回廊（2 階）
        t0, t1 = k / 6, (k + 1) / 6
        p0 = (-30 + 60 * t0, D / 2 + 2 + 6 * math.sin(math.pi * t0))
        p1 = (-30 + 60 * t1, D / 2 + 2 + 6 * math.sin(math.pi * t1))
        b.hexa([(p0[0], p0[1] - 2, 4.3), (p1[0], p1[1] - 2, 4.3), (p1[0], p1[1] + 1, 4.3), (p0[0], p0[1] + 1, 4.3),
                (p0[0], p0[1] - 2, 9.0), (p1[0], p1[1] - 2, 9.0), (p1[0], p1[1] + 1, 9.0), (p0[0], p0[1] + 1, 9.0)], "glass", "ledge", "ledge")
        a.cyl(p0[0], p0[1] + 0.6, 0.3, 0.6, 4.3, "white", "white", 5)
    for x in (-36, -24, 24, 36):  # 屋上の白いテントの屋根（テラス）
        a.roof(x - 4, x + 4, -10, 4, H + 0.8, H + 4.2, 0.2, 5.0, "white")
    for x in range(-38, 39, 8):  # 旗（色だけ）
        nobori(a, x, -D / 2 - 15, 6.0, ["red_plain", "teal_plain", "ochre_plain", "purple_plain"][(x // 8) % 4])
    for x in (-W / 2 + 4, W / 2 - 4):
        tree(b, x, D / 2 + 6, 6, 2.2)
    cols = [kc(x=(-W / 2, W / 2), y=(-D / 2, D / 2), z=(0, H + 0.8)), kc(x=(-11, 11), y=(-D / 2 - 9, -D / 2), z=(0, 17)),
            kc(at=(0, -D / 2 - 12.5), d=5.2, z=(0, 9.6)), kc(x=(-W / 2, W / 2), y=(D / 2, D / 2 + 12), z=(0, 0.6))]
    return a, b, cols, "84×40 m・高さ 13 m（3 階）・大水槽 高さ 9 m"


def lm_marinemesse():
    """港の大きなホール: 130×100 m・低い外かべの上に白いかまぼこ形の大屋根（高さ 30 m）・ガラスの正面"""
    a = M("a", "hakata")
    W, D, H = 130.0, 100.0, 14.0
    a.box(-W / 2, W / 2, -D / 2, D / 2, 0, H, "metal", "steel", "paving", "shop")
    a.extrude_x(arch_prof(D / 2 + 3, H, 16.0, 1.4, 12), -W / 2 - 3, W / 2 + 3, "white", "metal")
    for s in (-1, 1):  # 妻のかべ（弓形のガラス）
        x = s * (W / 2 - 0.5)
        a.extrude_x(seg_prof(D / 2 - 0.5, H - 0.5, 15.0, 12), x - 0.5, x + 0.5, "shop", "shop")
    for k in range(7):  # 大屋根の骨（白い太い線）
        x = -W / 2 + W * (k + 0.5) / 7
        pts = [(x, (D / 2 + 3) * math.cos(math.pi * t / 8), H + 0.25 + 16.0 * math.sin(math.pi * t / 8)) for t in range(9)]
        for p, q in zip(pts, pts[1:]):
            a.bar(p, q, 1.0, 0.9, "white")
    # 正面の入口: 大きなひさしと柱・階段
    a.box(-30, 30, -D / 2 - 12, -D / 2, H - 1.5, H - 0.3, "white", "white", "steel")
    for x in (-28, -14, 0, 14, 28):
        a.cyl(x, -D / 2 - 11, 0.6, 0, H - 1.5, "white", "white", 6)
    a.box(-34, 34, -D / 2 - 16, -D / 2, 0, 0.5, "paving")
    for x in (-60, -48, 48, 60):
        a.cyl(x, -D / 2 - 8, 0.3, 0, 3.5, "steel", "steel", 5)
        a.blob(x, -D / 2 - 8, 5.4, 2.8, 2.8, 2.4, "teal_plain", 6, 3)
    cols = [kc(x=(-W / 2, W / 2), y=(-D / 2, D / 2), z=(0, H)),
            kc(x=(-W / 2, W / 2), y=(-D / 2 + 12, D / 2 - 12), z=(H, H + 12.5)),
            kc(x=(-W / 2, W / 2), y=(-D / 2 / 2, D / 2 / 2), z=(H + 12.5, H + 16.3)),
            kc(x=(-30, 30), y=(-D / 2 - 12, -D / 2), z=(H - 1.5, H - 0.3))]
    return a, None, cols, "130×100 m・外かべ 14 m・大屋根の上 30 m"


def lm_kokusai():
    """国際センター: 100×80 m の箱・たての柱の並び・平たい寄棟の屋根・入口のひさしと、色だけののぼり（すもうの場所の雰囲気）"""
    a = M("a", "hakata")
    W, D, H = 100.0, 80.0, 18.0
    a.box(-W / 2, W / 2, -D / 2, D / 2, 0, H, "paving", "steel")
    for i in range(13):  # 正面と横のたての柱
        x = -W / 2 + W * i / 12
        a.box(x - 0.8, x + 0.8, -D / 2 - 1.0, -D / 2, 0, H + 0.5, "white")
    for i in range(9):
        y = -D / 2 + D * i / 8
        for s in (-1, 1):
            a.box(s * W / 2 - 0.5 + s * 0.5, s * W / 2 + 0.5 + s * 0.5, y - 0.8, y + 0.8, 0, H + 0.5, "white")
    a.box(-W / 2 + 4, W / 2 - 4, -D / 2 - 0.3, -D / 2 - 0.05, 2, H - 3, "glass")
    a.roof(-W / 2 - 2, W / 2 + 2, -D / 2 - 2, D / 2 + 2, H + 0.5, H + 8, W * 0.25, 2.0, "tile", "steel")
    a.box(-22, 22, -D / 2 - 10, -D / 2, 5.5, 6.5, "white", "white", "steel")  # ひさし
    for x in (-20, 0, 20):
        a.cyl(x, -D / 2 - 9, 0.4, 0, 5.5, "white", "white", 6)
    colors = ["red_plain", "ochre_plain", "purple_plain", "teal_plain"]
    for i in range(14):  # のぼり（字なし）
        x = -45 + 90 * i / 13
        nobori(a, x, -D / 2 - 14, 7.0, colors[i % 4])
    a.box(-50, 50, -D / 2 - 18, -D / 2, 0, 0.3, "paving")
    for x in (-56, 56):
        for y in (-20, 10, 30):
            a.cyl(x, y, 0.3, 0, 3.5, "steel", "steel", 5)
            a.blob(x, y, 5.6, 3.0, 3.0, 2.6, "teal_plain", 6, 3)
    cols = [kc(x=(-W / 2, W / 2), y=(-D / 2, D / 2), z=(0, H + 0.5)),
            kc(x=(-W / 2 + 25, W / 2 - 25), y=(-D / 2 + 20, D / 2 - 20), z=(H + 0.5, H + 6)),
            kc(x=(-22, 22), y=(-D / 2 - 10, -D / 2), z=(5.5, 6.5))]
    return a, None, cols, "100×80 m・かべ 18 m・屋根の上 26 m・1 万席ほど"


def lm_sunpalace():
    """港のコンサートホール: 低いホールの棟（屋根が客席の形にななめ）と、うしろの 12 階のホテルの棟・正面の列柱"""
    a = M("a", "hakata")
    a.box(-32, 32, -26, 20, 0, 18, "paving", "steel", "paving", "shop")
    # 客席の形のななめの屋根（舞台側が高い）
    a.hexa([(-30, -24, 18), (30, -24, 18), (30, 18, 18), (-30, 18, 18), (-30, -24, 20), (30, -24, 20), (30, 18, 27), (-30, 18, 27)], "steel", "metal")
    for x in range(-28, 29, 7):  # 正面の列柱
        a.box(x - 0.7, x + 0.7, -31, -29.6, 0, 12, "white")
    a.box(-30, 30, -31.5, -26, 12, 13.2, "white", "white", "steel")
    # ホテルの棟（12 階・42 m）: 2 階ずつの帯
    for f in range(6):
        z0 = 3.5 * 2 * f
        a.box(-36, 36, 20, 36, z0, z0 + 7, "ochre_win", "steel", "paving")
    for s_ in (-1, 1):  # ホテルの両はしの丸い階段室
        a.cyl(s_ * 36, 28, 8.0, 0, 44.5, "metal", "white", 12)
    for f in range(1, 12):  # 階ごとの白い帯（バルコニー）
        a.box(-36.2, 36.2, 19.6, 20.2, 3.5 * f, 3.5 * f + 0.35, "white")
    a.box(-37, 37, 19, 37, 42, 43.5, "white")
    a.box(-10, 10, 24, 32, 43.5, 47, "metal", "steel")
    a.box(-44, 44, -46, -26, 0, 0.3, "paving")
    a.cyl(0, -39, 4.0, 0.3, 0.9, "paving", "water", 12)  # 噴水
    a.cyl(0, -39, 0.5, 0.9, 3.2, "white", "white", 6)
    for x in (-38, -26, 26, 38):
        a.cyl(x, -38, 0.25, 0.3, 3.0, "steel", "steel", 5)
        a.blob(x, -38, 4.6, 2.4, 2.4, 2.0, "teal_plain", 6, 3)
    cols = [kc(x=(-32, 32), y=(-26, 20), z=(0, 20)), kc(x=(-36, 36), y=(20, 36), z=(0, 43.5)),
            kc(x=(-30, 30), y=(-31.5, -26), z=(12, 13.2))]
    return a, None, cols, "ホール 64×46 m・高さ 18〜27 m／ホテルの棟 72×16 m・12 階 43 m・席 2,300 ほど"


def lm_cruise():
    """クルーズ船の港: 2 階のガラスのターミナル（ゆるいアーチ屋根）・のりこみ橋（a）／大きな白いクルーズ船 290 m（b の代わりに hakata の 2 つめ）"""
    a = M("a", "hakata")
    W, D, H = 110.0, 28.0, 12.0
    a.box(-W / 2, W / 2, -D / 2, D / 2, 0, H, "shop", "steel", "paving", "shop")
    a.extrude_x(arch_prof(D / 2 + 3, H, 3.5, 0.8, 8), -W / 2 - 3, W / 2 + 3, "metal", "white")
    a.box(-W / 2 - 4, W / 2 + 4, -D / 2 - 6, D / 2 + 22, -0.6, 0, "paving")  # 岸壁（海側 +Y に 22 m）
    for x in range(-50, 51, 20):  # 係船柱
        a.cyl(x, D / 2 + 21, 0.5, 0, 0.9, "steel", "steel", 6)
    for x in (-30, 20):  # のりこみ橋（2 階から船の横へ）
        a.box(x - 1.6, x + 1.6, D / 2, D / 2 + 20, 7.0, 9.6, "metal", "white", "steel")
        a.box(x - 1.0, x + 1.0, D / 2 + 9, D / 2 + 11, 0, 7.0, "steel")
    cols = [kc(x=(-W / 2, W / 2), y=(-D / 2, D / 2), z=(0, H + 2.5)), kc(x=(-W / 2 - 4, W / 2 + 4), y=(-D / 2 - 6, D / 2 + 22), z=(-0.6, 0))]
    return a, None, cols, "ターミナル 110×28 m・高さ 15 m"


def lm_cruise_ship():
    """クルーズ船（lm_cruise_b・station の組）: 長さ 290 m・はば 36 m。基準点 = 水面のまん中・へさき = +X"""
    s = M("b", "station")
    L, B = 290.0, 36.0
    secs = []
    for t in (0.0, 0.04, 0.2, 0.6, 0.78, 0.9, 0.97, 1.0):  # 0 = とも・1 = へさき
        x = -L / 2 + L * t
        w = B / 2 * (1.0 if t < 0.72 else max(0.04, 1 - ((t - 0.72) / 0.28) ** 1.6))
        w *= 0.93 if t == 0.0 else 1.0
        zb = -3.0 if t < 0.9 else -3.0 + 4.0 * (t - 0.9) / 0.1
        zt = 15.0 + (2.5 if t > 0.9 else 0.0)
        secs.append([(x, -w * 0.8, zb), (x, w * 0.8, zb), (x, w, 3.0), (x, w, zt), (x, -w, zt), (x, -w, 3.0)])
    s.loft(secs, "fin", "fin")
    s.box(-L / 2 + 6, L / 2 - 40, -B / 2 - 0.15, B / 2 + 0.15, 9.0, 15.2, "ledge")  # 船体の上の白い帯
    # 客室の段（バルコニーの並び = metal・前の窓 = shop）
    for k, (x0, x1, z0, z1, ins) in enumerate(((-130, 100, 15, 30, 0.6), (-122, 90, 30, 42, 1.4), (-100, 70, 42, 50, 3.0))):
        s.box(x0, x1, -B / 2 + ins, B / 2 - ins, z0, z1, "panel", "ledge", "ledge", "panel")
        s.lathe(x1, 0, [(B / 2 - ins, z0), (B / 2 - ins, z1)], "glass", "ledge", 12, 0.0)  # 前のまるい窓の段
    s.box(-60, -20, -6, 6, 50, 50.6, "glass")  # 屋上のプール
    s.tbox(-80, 0, 9, 12, 7, 10, 50, 60, "red", "fin")  # えんとつ
    s.box(55, 75, -10, 10, 50, 54, "glass", "ledge")  # 船橋の上の展望室
    for x in range(-110, 81, 19):  # 救命ボート（黄土色）
        for side in (-1, 1):
            s.blob(x, side * (B / 2 - 0.8), 17.5, 4.5, 1.6, 1.4, "red", 6, 3)
    cols = [kc(x=(-L / 2, L / 2 - 20), y=(-B / 2, B / 2), z=(-3, 15)), kc(x=(-130, 100), y=(-B / 2 + 0.6, B / 2 - 0.6), z=(15, 30)),
            kc(x=(-122, 90), y=(-B / 2 + 1.4, B / 2 - 1.4), z=(30, 42)), kc(x=(-100, 70), y=(-B / 2 + 3, B / 2 - 3), z=(42, 50)),
            kc(x=(-84.5, -75.5), y=(-6, 6), z=(50, 60))]
    return s, cols, "長さ 290 m・はば 36 m・水面から 50〜60 m"


def zen_site(a, b, W, D, gate_w, gate_h, two_story=False):
    """禅寺の囲い: 土塀・正面の門・石だたみの参道（W・D = 敷地）"""
    for (x0, y0, x1, y1) in ((-W / 2, D / 2, W / 2, D / 2), (-W / 2, -D / 2, -W / 2, D / 2), (W / 2, -D / 2, W / 2, D / 2),
                             (-W / 2, -D / 2, -gate_w / 2 - 2.5, -D / 2), (gate_w / 2 + 2.5, -D / 2, W / 2, -D / 2)):
        mud_wall(a, x0, y0, x1, y1)
    a.box(-2.2, 2.2, -D / 2 - 3, D / 2 - 16, 0, 0.15, "paving")
    b.box(-W / 2 + 0.6, W / 2 - 0.6, -D / 2 + 0.6, D / 2 - 0.6, 0, 0.06, "grass")


def lm_jotenji():
    """承天寺: 土塀の中に門・石の参道・入母屋の仏殿・白い砂の石庭と石・松"""
    a, b = M("a", "hakata"), M("b", "station")
    W, D = 56.0, 64.0
    zen_site(a, b, W, D, 4.5, 7.0)
    gable_gate(a, b, 0, -D / 2, 4.5, 7.0, 3.0, "wood")
    irimoya(a, 0, 12, 7.5, 7.5, 6.0, 13.5)
    a.prism(tk.ccw([(8, -24), (24, -24), (24, -2), (8, -2)]), 0, 0.25, "white", "white")  # 石庭（白い砂）
    for (x, y, r) in ((12, -18, 1.6), (19, -10, 2.2), (15, -6, 1.1), (21, -20, 1.3)):
        a.blob(x, y, 0.4, r, r * 0.8, r * 0.7, "steel", 6, 3, flat=0.4)
        b.blob(x, y, 0.2, r * 1.6, r * 1.3, 0.35, "grass", 6, 3, flat=0.5)  # こけ
    for (x, y) in ((-18, -20), (-20, 2), (-16, 22), (18, 22), (20, 6)):
        pine(b, x, y, 9)
    a.cyl(-14, 26, 1.2, 0, 1.0, "paving", "paving", 8)  # 鐘つき堂の台（小）
    cols = hall_cols(0, 12, 7.5, 7.5, 6.0, 13.5) + [kc(x=(-3.5, 3.5), y=(-D / 2 - 1.5, -D / 2 + 1.5), z=(0, 6.0))] + \
        gable_cols(-3.5, 3.5, -D / 2, 3.1, 4.4, 7.0)
    return a, b, cols, "敷地 56×64 m・仏殿 15×15 m・棟 13.5 m・門 7 m"


def lm_shofukuji():
    """聖福寺: 2 重の山門（14 m）・仏殿・土塀・参道・松の並び"""
    a, b = M("a", "hakata"), M("b", "station")
    W, D = 64.0, 90.0
    zen_site(a, b, W, D, 10.0, 9.0)
    # 山門: 下の層（柱と屋根）＋上の層（白いかべ・高欄）＋入母屋の屋根
    gy = -D / 2 + 12
    for x in (-6, -2, 2, 6):
        for y in (gy - 3, gy + 3):
            b.cyl(x, y, 0.4, 0, 6.0, "wood", "wood", 8)
    a.hip_roof(0, gy, 9.5, 5.8, 5.0, 5.6, 7.4, 0.5, "tile", "eave", "steel", nx=(2, 1), lift=0.4)
    b.box(-6.6, 6.6, gy - 3.6, gy + 3.6, 7.2, 7.6, "wood")  # 高欄の床
    a.box(-5.6, 5.6, gy - 2.6, gy + 2.6, 7.6, 11.0, "white", "white")
    for x in (-5.6, -1.9, 1.9, 5.6):
        b.box(x - 0.25, x + 0.25, gy - 2.75, gy - 2.45, 7.6, 11.0, "wood")
    irimoya_roof_only(a, 0, gy, 5.6, 2.6, 10.6, 14.0)
    irimoya(a, 0, 20, 8.5, 8.0, 6.5, 14.5)
    for y in (-14, -2, 34):
        for x in (-11, 11):
            pine(b, x, y, 8)
    cols = hall_cols(0, 20, 8.5, 8.0, 6.5, 14.5) + [kc(x=(-6.6, 6.6), y=(gy - 3.6, gy + 3.6), z=(0, 11.0)),
                                                     kc(x=(-4, 4), y=(gy - 1.6, gy + 1.6), z=(11.0, 13.2))]
    return a, b, cols, "敷地 64×90 m・山門 13×7 m・高さ 14 m・仏殿 17×16 m"


def irimoya_roof_only(m, cx, cy, hx, hy, h_eave, h_ridge):
    ov, rr = 2.2, hx * 0.45
    hm = h_eave + (h_ridge - h_eave) * 0.62
    m.hip_roof(cx, cy, hx + ov, hy + ov, rr, h_eave - 0.2, h_ridge, 0.5, "tile", "eave", "steel", nx=(2, 1), lift=0.5)
    for s in (-1, 1):
        x = cx + s * rr
        m.hexa([(x, cy - hy * 0.55, hm), (x + s * 0.15, cy - hy * 0.55, hm), (x + s * 0.15, cy + hy * 0.55, hm), (x, cy + hy * 0.55, hm),
                (x, cy - 0.1, h_ridge - 0.2), (x + s * 0.15, cy - 0.1, h_ridge - 0.2), (x + s * 0.15, cy + 0.1, h_ridge - 0.2), (x, cy + 0.1, h_ridge - 0.2)], "white")
    m.box(cx - rr - 0.6, cx + rr + 0.6, cy - 0.45, cy + 0.45, h_ridge - 0.4, h_ridge + 0.45, "steel")


def machiya_house(a, b, cx, w, d, h2, kind="red"):
    """博多の町家（平入りの 2 階・瓦の庇・格子・虫籠窓）。cx = 間口のまん中・正面 y = -d/2"""
    y0, y1 = -d / 2, d / 2
    a.box(cx - w / 2, cx + w / 2, y0 + 1.0, y1, 0, h2, "white", "white", "paving")
    b.box(cx - w / 2 + 0.3, cx + w / 2 - 0.3, y0 + 0.9, y0 + 1.0, 0.3, 2.8, "wood")  # 1 階の戸
    for i in range(int(w / 0.7)):  # 1 階の格子
        x = cx - w / 2 + 0.5 + i * 0.7
        if x > cx + w / 2 - 0.4:
            break
        b.box(x - 0.09, x + 0.09, y0 + 0.75, y0 + 0.9, 0.3, 2.8, "wood")
    b.box(cx - w / 2 + 0.3, cx + w / 2 - 0.3, y0 + 0.7, y0 + 0.92, 2.8, 3.05, "wood")
    a.extrude_x([(y0 + 1.0, 3.1), (y0 + 1.0, 3.6), (y0 - 0.4, 3.25), (y0 - 0.4, 2.95)], cx - w / 2 - 0.2, cx + w / 2 + 0.2, "tile", "steel")  # 庇
    for k in range(3):  # 2 階の虫籠窓（こい色のたて長の窓）
        x = cx - w / 2 + w * (k + 0.5) / 3
        a.box(x - 0.8, x + 0.8, y0 + 0.92, y0 + 1.0, 4.1, 5.3, "steel")
    a.extrude_x(hk.gable_prof(d / 2 + 0.9, h2 - 0.3, h2 + 2.6, 0.35, n=4, sori=0.15), cx - w / 2 - 0.3, cx + w / 2 + 0.3, "tile", "steel")
    a.box(cx - w / 2 - 0.2, cx + w / 2 + 0.2, -0.3, 0.3, h2 + 2.35, h2 + 2.85, "steel")


def lm_machiya():
    """博多の町家: 明治の町家（2 階）・おみやげの町家・あいだの中庭と塀・石の道"""
    a, b = M("a", "hakata"), M("b", "station")
    machiya_house(a, b, -6.0, 10.0, 14.0, 6.2)
    machiya_house(a, b, 9.0, 8.0, 12.0, 5.8)
    a.box(-12, 14, -11, -7, 0, 0.12, "paving")
    mud_wall(a, -11, 7.5, 13, 7.5, 2.0, 0.4)
    a.box(-1.2, 4.8, -7, 6, 0, 0.1, "white")  # 中庭の砂
    tree(b, 2.0, 2.0, 6, 2.0)
    a.cyl(2.0, -2.0, 0.6, 0, 0.7, "paving", "water", 8)  # 井戸
    cols = [kc(x=(-11, -1), y=(-6, 7), z=(0, 6.2)), kc(x=(5, 13), y=(-5, 6), z=(0, 5.8))] + \
        gable_cols(-11, -1, 0, 7.9, 6.2, 8.8) + gable_cols(5, 13, 0, 6.9, 5.8, 8.4)
    return a, b, cols, "町家 間口 10 m・おく 14 m・2 階 棟 8.8 m"


def facade_row(a, x0, x1, side, y_front, length, depth, hs, cells):
    """店の並び（間口ごとに高さと色をかえる）。side = 1 なら正面が +x 向き（通りの左がわ）、-1 なら -x 向き"""
    n = len(hs)
    for i, h in enumerate(hs):
        ya = y_front + length * i / n
        yb = y_front + length * (i + 1) / n - 0.2
        if side > 0:
            a.box(x0 - depth, x0, ya, yb, 0, h, cells[i % len(cells)], "steel", "paving")
            a.box(x0, x0 + 0.15, ya + 0.3, yb - 0.3, 0.2, 3.0, "shop")
        else:
            a.box(x1, x1 + depth, ya, yb, 0, h, cells[i % len(cells)], "steel", "paving")
            a.box(x1 - 0.15, x1, ya + 0.3, yb - 0.3, 0.2, 3.0, "shop")


def lm_kawabata():
    """川端の商店街: はば 8 m のアーケード（ガラスのアーチ屋根）・両がわの店・入口のわく・入口の大きな飾り山（いつも見られる）"""
    a = M("a", "hakata")
    L, Wd = 64.0, 8.0
    cells = ["red_win", "ochre_win", "purple_win", "teal_win"]
    hs = [8, 10, 7.5, 11, 9, 8, 10.5, 7.5]
    facade_row(a, -Wd / 2, Wd / 2, 1, -L / 2, L, 10, hs, cells)
    facade_row(a, -Wd / 2, Wd / 2, -1, -L / 2, L, 10, list(reversed(hs)), list(reversed(cells)))
    a.box(-Wd / 2, Wd / 2, -L / 2, L / 2, 0, 0.1, "paving")
    # アーケードの屋根: 横のアーチの板（y にのびる）
    for s in (-1, 1):
        a.box(s * Wd / 2 - 0.3, s * Wd / 2 + 0.3, -L / 2, L / 2, 6.6, 7.2, "metal")
    for k in range(9):
        y = -L / 2 + L * k / 8
        pts = [(Wd / 2 * math.cos(math.pi * t / 6), y, 7.2 + 2.2 * math.sin(math.pi * t / 6)) for t in range(7)]
        for p, q in zip(pts, pts[1:]):
            a.bar(p, q, 0.35, 0.35, "metal")
    for t in range(6):  # ガラスの屋根の板
        p0 = (Wd / 2 * math.cos(math.pi * t / 6), 7.25 + 2.2 * math.sin(math.pi * t / 6))
        p1 = (Wd / 2 * math.cos(math.pi * (t + 1) / 6), 7.25 + 2.2 * math.sin(math.pi * (t + 1) / 6))
        a.hexa([(p0[0], -L / 2, p0[1]), (p1[0], -L / 2, p1[1]), (p1[0], L / 2, p1[1]), (p0[0], L / 2, p0[1]),
                (p0[0], -L / 2, p0[1] + 0.12), (p1[0], -L / 2, p1[1] + 0.12), (p1[0], L / 2, p1[1] + 0.12), (p0[0], L / 2, p0[1] + 0.12)], "glass")
    # 入口のわく（字なし・朱）
    for s in (-1, 1):
        a.box(s * (Wd / 2 + 0.2) - 0.6, s * (Wd / 2 + 0.2) + 0.6, -L / 2 - 1.2, -L / 2, 0, 11, "red_plain")
    a.box(-Wd / 2 - 1.2, Wd / 2 + 1.2, -L / 2 - 1.3, -L / 2 + 0.1, 9.4, 11.6, "eave")
    # 飾り山（入口の前: 台・段・岩の形・人形の形）
    ky = -L / 2 - 6
    a.box(-2.6, 2.6, ky - 2, ky + 2, 0, 1.8, "eave", "gold")
    for k, (r, z0, z1, c) in enumerate(((2.2, 1.8, 4.2, "teal_plain"), (1.8, 4.2, 6.6, "purple_plain"), (1.4, 6.6, 9.0, "ochre_plain"), (1.0, 9.0, 11.6, "red_plain"))):
        a.blob(0, ky, (z0 + z1) / 2, r * 1.3, r, (z1 - z0) * 0.6, c, 7, 4)
    for x, z, c in ((-1.4, 3.4, "white"), (1.3, 5.6, "gold"), (-0.9, 7.9, "white"), (0.8, 10.3, "gold"), (0.0, 12.2, "red_plain")):
        figure(a, x, ky - 1.4, z, 1.8, c, arm=True)
    a.box(-2.8, 2.8, ky - 0.2, ky + 0.2, 1.8, 13.5, "steel")  # うしろの柱（見え山の支え）
    cols = [kc(x=(-Wd / 2 - 10, -Wd / 2), y=(-L / 2, L / 2), z=(0, 7.5)), kc(x=(Wd / 2, Wd / 2 + 10), y=(-L / 2, L / 2), z=(0, 7.5)),
            kc(x=(-Wd / 2, Wd / 2), y=(-L / 2, L / 2), z=(7.2, 9.6)), kc(x=(-2.6, 2.6), y=(ky - 2, ky + 2), z=(0, 1.8))]
    return a, None, cols, "通りのはば 8 m・長さ 64 m（ほんとうは 400 m ほど・入口の 1 区画だけ）・屋根 9.5 m・飾り山 13 m"


def lm_asiaart():
    """アジア美術館（川ぞいの大きなビルの 7〜8 階）: 低い棟・ガラスの高い棟・角のガラスの吹きぬけ・前の広場の色の立体"""
    b = M("b", "station")
    b.box(-36, 36, -28, 28, 0, 22, "stone", "ledge", "stone", "shop")
    b.box(-36.3, 36.3, -28.3, 28.3, 22, 23, "ledge")
    b.box(-30, 4, -18, 20, 23, 30, "panel", "ledge")  # 美術館の階（7〜8 階のつもりの帯）
    b.box(-6, 30, -6, 22, 23, 62, "glass", "fin")
    b.box(-7, 31, -7, 23, 62, 63.5, "ledge")
    b.cyl(-30, -22, 9, 0, 26, "glass", "ledge", 12)  # 角の吹きぬけ
    b.box(-36, 36, -40, -28, 0, 0.2, "stone")
    ring = [(10 + 2.6 * math.cos(2 * math.pi * k / 12), -34, 4.0 + 2.6 * math.sin(2 * math.pi * k / 12)) for k in range(12)]
    for k in range(12):  # 赤い輪の立体（たての輪）
        b.bar(ring[k], ring[(k + 1) % 12], 0.9, 0.9, "red")
    b.box(9.2, 10.8, -34.6, -33.4, 0, 1.6, "red")
    b.box(18, 21, -36, -33, 0, 3, "paint")
    b.blob(24, -34, 1.8, 1.6, 1.6, 1.8, "leaf", 7, 4)
    cols = [kc(x=(-36, 36), y=(-28, 28), z=(0, 23)), kc(x=(-6, 30), y=(-6, 22), z=(23, 63.5)), kc(x=(-30, 4), y=(-18, 20), z=(23, 30)),
            kc(at=(-30, -22), d=18, z=(0, 26))]
    return None, b, cols, "低い棟 72×56 m・高い棟 63 m・美術館は 7〜8 階"


def lm_deaibashi():
    """中洲の出会い橋: 長さ 50 m・はば 6 m の歩く橋。下に白い鉄のアーチ・ゆるく上がる床・手すり・街灯。基準点 = 岸の地面のまん中"""
    a = M("a", "hakata")
    L, Wd = 50.0, 6.0
    n = 8
    zs = [0.0 + 1.2 * math.sin(math.pi * k / n) for k in range(n + 1)]
    for k in range(n):  # 床（少しずつ上がる板）
        x0, x1 = -L / 2 + L * k / n, -L / 2 + L * (k + 1) / n
        a.hexa([(x0, -Wd / 2, zs[k] - 0.6), (x1, -Wd / 2, zs[k + 1] - 0.6), (x1, Wd / 2, zs[k + 1] - 0.6), (x0, Wd / 2, zs[k] - 0.6),
                (x0, -Wd / 2, zs[k]), (x1, -Wd / 2, zs[k + 1]), (x1, Wd / 2, zs[k + 1]), (x0, Wd / 2, zs[k])], "white", "paving")
        for s in (-1, 1):  # 手すり
            a.bar((x0, s * (Wd / 2 - 0.1), zs[k] + 1.1), (x1, s * (Wd / 2 - 0.1), zs[k + 1] + 1.1), 0.15, 0.15, "metal")
            a.box(x0 - 0.06, x0 + 0.06, s * (Wd / 2 - 0.1) - 0.06, s * (Wd / 2 - 0.1) + 0.06, zs[k], zs[k] + 1.1, "metal")
    for s in (-1, 1):  # 下の白いアーチ（2 本）
        pts = [(-L / 2 + 2 + (L - 4) * t / 10, s * (Wd / 2 - 0.8), -2.6 + 2.0 * math.sin(math.pi * t / 10)) for t in range(11)]
        for p, q in zip(pts, pts[1:]):
            a.bar(p, q, 0.5, 0.7, "white")
    for x in (-L / 2, L / 2):  # 岸の台
        a.box(x - 2, x + 2, -Wd / 2 - 0.6, Wd / 2 + 0.6, -3.0, -0.03, "paving")
    for x in (-L / 4, L / 4):  # 街灯
        z = 1.2 * math.sin(math.pi * (x + L / 2) / L)
        for s in (-1, 1):
            a.cyl(x, s * (Wd / 2 - 0.1), 0.08, z, z + 3.8, "steel", "steel", 5)
            a.blob(x, s * (Wd / 2 - 0.1), z + 3.9, 0.3, 0.3, 0.3, "white", 6, 3)
    cols = [kc(x=(-L / 2, -L / 6), y=(-Wd / 2, Wd / 2), z=(-0.6, 0.6)), kc(x=(-L / 6, L / 6), y=(-Wd / 2, Wd / 2), z=(0.4, 1.2)),
            kc(x=(L / 6, L / 2), y=(-Wd / 2, Wd / 2), z=(-0.6, 0.6))]
    return a, None, cols, "長さ 50 m（中洲から川の向こうまで）・はば 6 m"


def lm_sennenmon():
    """博多千年門: 高さ 8 m・はば 8 m の木の四脚門（ひのき・瓦の入母屋の屋根）と、両わきの土塀・石の道"""
    a, b = M("a", "hakata"), M("b", "station")
    w, h, d = 5.6, 8.0, 4.4
    hp = 4.9
    for x in (-w / 2, w / 2):
        b.cyl(x, 0, 0.36, 0, hp, "wood", "wood", 10)
        for y in (-d / 2, d / 2):
            b.box(x - 0.2, x + 0.2, y - 0.2, y + 0.2, 0, hp - 0.3, "wood")
    b.box(-w / 2 - 0.5, w / 2 + 0.5, -0.32, 0.32, hp - 1.0, hp - 0.2, "wood")
    b.box(-w / 2 - 0.2, w / 2 + 0.2, -d / 2 - 0.25, d / 2 + 0.25, hp - 0.2, hp + 0.35, "wood")
    for x in (-w / 2, w / 2):  # 横の梁
        b.box(x - 0.2, x + 0.2, -d / 2 - 0.2, d / 2 + 0.2, hp - 1.0, hp - 0.5, "wood")
    for s in (-1, 1):  # 開いた扉（板の扉 2 枚・うちへ開く）
        b.box(s * (w / 2 - 0.4) - 0.07, s * (w / 2 - 0.4) + 0.07, 0.1, 0.1 + w / 2 - 0.5, 0.1, hp - 1.1, "wood")
    irimoya_roof_only(a, 0, 0, w / 2 + 0.6, d / 2, hp + 0.3, h)
    for s in (-1, 1):  # 土塀（両わき 9 m）
        mud_wall(a, s * (w / 2 + 0.6), 0, s * (w / 2 + 9.6), 0, 2.6, 0.7)
    a.box(-3.2, 3.2, -9, 9, 0, 0.12, "paving")
    a.box(-w / 2 - 0.6, w / 2 + 0.6, -d / 2 - 0.4, d / 2 + 0.4, 0, 0.25, "paving")
    cols = [kc(x=(-w / 2 - 2.8, w / 2 + 2.8), y=(-d / 2 - 2.2, d / 2 + 2.2), z=(hp + 0.3, h - 0.8)),
            kc(at=(-w / 2, 0), d=0.8, z=(0, hp)), kc(at=(w / 2, 0), d=0.8, z=(0, hp)),
            kc(x=(-w / 2 - 9.6, -w / 2 - 0.6), y=(-0.7, 0.7), z=(0, 2.9)), kc(x=(w / 2 + 0.6, w / 2 + 9.6), y=(-0.7, 0.7), z=(0, 2.9))]
    return a, b, cols, "高さ 8 m・はば 8 m（屋根）・ひのき・瓦の入母屋"


def lm_higashikoen():
    """東公園と元寇の像: 芝生・道・高い台の上の大きな像（10.7 m）・もう 1 つの像（台 5 m）・木・ベンチ"""
    a, b = M("a", "hakata"), M("b", "station")
    W, D = 90.0, 70.0
    b.box(-W / 2, W / 2, -D / 2, D / 2, 0, 0.1, "grass")
    a.box(-3, 3, -D / 2, 10, 0.1, 0.18, "paving")
    a.box(-W / 2, -3, -12, -8, 0.1, 0.18, "paving")
    a.box(3, W / 2, -12, -8, 0.1, 0.18, "paving")
    # 大きな像の台（3 段・14 m）と像
    a.frustum(-8, 8, 2, 18, 0.1, 4.0, 1.0, "paving", "paving")
    a.box(-5, 5, 5, 15, 4.0, 10.0, "paving", "paving")
    a.tbox(0, 10, 7, 7, 6, 6, 10.0, 14.0, "paving", "paving")
    figure(a, 0, 10, 14.0, 10.7, "teal_plain")
    # もう 1 つの像（台 5 m・像 4.8 m・かんむり）
    a.box(-28, -22, -24, -18, 0.1, 5.2, "paving", "paving")
    figure(a, -25, -21, 5.2, 4.8, "teal_plain", arm=False, hat=True)
    for (x, y) in ((-38, 20), (-30, 28), (30, 26), (38, 18), (-38, -28), (36, -26), (24, -18), (-14, 26), (16, 28)):
        tree(b, x, y, 9, 3.4)
    for x in (-18, 18):  # ベンチ
        b.box(x - 1.2, x + 1.2, -14.6, -13.8, 0.1, 0.55, "wood")
    cols = [kc(x=(-8, 8), y=(2, 18), z=(0, 4)), kc(x=(-5, 5), y=(5, 15), z=(4, 10)), kc(x=(-3.5, 3.5), y=(6.5, 13.5), z=(10, 14)),
            kc(at=(0, 10), d=4.4, z=(14, 23)), kc(x=(-28, -22), y=(-24, -18), z=(0, 5.2))]
    return a, b, cols, "公園の一部 90×70 m・大きな像 10.7 m（台をふくめ 25 m ほど）"


def torii(a, cx, cy, w, h, cell="red_plain"):
    for x in (cx - w / 2, cx + w / 2):
        a.cyl(x, cy, 0.3 * h / 6, 0, h * 0.9, cell, cell, 8, r1=0.26 * h / 6)
    a.box(cx - w / 2 - 0.7, cx + w / 2 + 0.7, cy - 0.3, cy + 0.3, h * 0.72, h * 0.78, cell)  # 貫
    a.box(cx - w / 2 - 1.2, cx + w / 2 + 1.2, cy - 0.4, cy + 0.4, h * 0.88, h * 0.96, cell)  # 島木
    prof = [(-w / 2 - 1.7, h * 1.02), (-w / 2 - 1.2, h * 0.96), (w / 2 + 1.2, h * 0.96), (w / 2 + 1.7, h * 1.02), (w / 2 + 1.6, h * 1.08), (-w / 2 - 1.6, h * 1.08)]
    a.extrude_y([(x + cx, z) for x, z in prof], cy - 0.45, cy + 0.45, "steel", "steel")  # 笠木（こい色）


def lm_toka():
    """十日恵比須神社: 朱の鳥居・参道の赤いちょうちん・入母屋の拝殿と本殿・お祭りの小さな出店"""
    a, b = M("a", "hakata"), M("b", "station")
    W, D = 40.0, 56.0
    a.box(-W / 2, W / 2, -D / 2, D / 2, 0, 0.12, "paving")
    torii(a, 0, -D / 2 + 3, 5.5, 6.5)
    torii(a, 0, -D / 2 + 16, 4.5, 5.0)
    for s in (-1, 1):  # ちょうちんの列（柱と横の線）
        x = s * 4.0
        for y in (-D / 2 + 5, -D / 2 + 15, -D / 2 + 25):
            a.cyl(x, y, 0.12, 0, 3.2, "steel", "steel", 5)
        a.box(x - 0.05, x + 0.05, -D / 2 + 5, -D / 2 + 25, 3.0, 3.1, "steel")
        for i in range(8):
            y = -D / 2 + 6 + 18 * i / 7
            a.blob(x, y, 2.5, 0.3, 0.3, 0.42, "red_plain", 6, 3)
    irimoya(a, 0, 10, 6.0, 4.5, 4.2, 9.5, wall="tera", post="red_plain")
    a.box(-4, 4, 15, 23, 0, 6.5, "tera", "tera")
    irimoya_roof_only(a, 0, 19, 4.0, 4.0, 6.3, 9.0)
    colors = ["red_plain", "ochre_plain", "teal_plain", "purple_plain"]
    for i, y in enumerate((-D / 2 + 8, -D / 2 + 14, -D / 2 + 20)):  # 出店（テントの屋根）
        for s in (-1, 1):
            x = s * 9
            b.box(x - 1.6, x + 1.6, y - 1.6, y + 1.6, 0, 1.0, "wood")
            a.roof(x - 2, x + 2, y - 2, y + 2, 2.2, 3.0, 0.1, 1.6, colors[(i + (s > 0)) % 4])
            for cx in (x - 1.8, x + 1.8):
                b.box(cx - 0.06, cx + 0.06, y - 1.8, y - 1.68, 0, 2.2, "paint")
    for (x, y) in ((-15, 18), (15, 20), (-15, -4), (15, -6)):
        tree(b, x, y, 9, 3.0)
    cols = hall_cols(0, 10, 6.0, 4.5, 4.2, 9.5) + [kc(x=(-4, 4), y=(15, 23), z=(0, 6.5)), kc(x=(-3, 3), y=(17, 21), z=(6.5, 8.4))]
    return a, b, cols, "境内 40×56 m・拝殿 12×9 m"


def lm_sofukuji():
    """崇福寺: 城の門を移した山門（2 階のやぐらの門・白かべ・こい色の板）・唐破風の門・仏殿・塀・松"""
    a, b = M("a", "hakata"), M("b", "station")
    W, D = 60.0, 80.0
    zen_site(a, b, W, D, 12.0, 11.0)
    gy = -D / 2 + 3
    # やぐらの門: 1 階は門（太い柱・扉）、2 階は白かべの部屋、入母屋の屋根
    for x in (-5.5, -2.0, 2.0, 5.5):
        b.box(x - 0.45, x + 0.45, gy - 0.45, gy + 0.45, 0, 5.0, "wood")
    a.box(-7.5, -5.5, gy - 3.0, gy + 3.0, 0, 5.0, "steel")
    a.box(5.5, 7.5, gy - 3.0, gy + 3.0, 0, 5.0, "steel")
    a.box(-8.0, 8.0, gy - 3.3, gy + 3.3, 5.0, 5.8, "steel")
    a.box(-7.6, 7.6, gy - 3.0, gy + 3.0, 5.8, 9.6, "white", "white")
    for x in (-5, -1.7, 1.7, 5):  # 2 階の窓（格子 = こい色）
        a.box(x - 0.8, x + 0.8, gy - 3.08, gy - 3.0, 7.0, 8.4, "steel")
    a.box(-7.65, 7.65, gy - 3.05, gy + 3.05, 5.8, 6.8, "steel")  # 下見板（こい色）
    irimoya_roof_only(a, 0, gy, 7.6, 3.0, 9.4, 12.6)
    # 唐破風の門（中）
    cy = 4.0
    for x in (-2.2, 2.2):
        b.cyl(x, cy, 0.3, 0, 4.0, "wood", "wood", 8)
    prof = []
    for k in range(9):
        u = -1 + 2 * k / 8
        prof.append((3.6 * u, 4.2 + 1.4 * math.cos(u * math.pi / 2) ** 2 + 0.3 * u ** 6))
    prof = prof + [(x, z - 0.4) for x, z in reversed(prof)]
    a.extrude_y(prof, cy - 2.4, cy + 2.4, "tile", "eave")
    irimoya(a, 0, 24, 8.0, 7.5, 6.0, 13.5)
    for (x, y) in ((-20, -24), (20, -24), (-20, 4), (20, 6), (-18, 32), (18, 30)):
        pine(b, x, y, 8.5)
    cols = [kc(x=(-8, 8), y=(gy - 3.3, gy + 3.3), z=(0, 9.6)), kc(x=(-4.5, 4.5), y=(gy - 1.4, gy + 1.4), z=(9.6, 11.8))] + \
        hall_cols(0, 24, 8.0, 7.5, 6.0, 13.5)
    return a, b, cols, "敷地 60×80 m・やぐらの門 16×6.6 m・高さ 12.6 m"


def lm_yoshizuka():
    """吉塚の市場: 平らな屋根の短いアーケード（明かり窓）・色とりどりの店のひさし・入口のわく・ちょうちん"""
    a = M("a", "hakata")
    L, Wd = 44.0, 6.0
    cells = ["teal_win", "red_win", "ochre_win", "purple_win"]
    hs = [6.5, 7.5, 6.0, 8.0, 7.0, 6.5]
    facade_row(a, -Wd / 2, Wd / 2, 1, -L / 2, L, 9, hs, cells)
    facade_row(a, -Wd / 2, Wd / 2, -1, -L / 2, L, 9, list(reversed(hs)), cells[1:] + cells[:1])
    a.box(-Wd / 2, Wd / 2, -L / 2, L / 2, 0, 0.1, "paving")
    a.box(-Wd / 2 - 0.3, Wd / 2 + 0.3, -L / 2, L / 2, 5.4, 5.8, "metal", "steel", "metal")  # 平らな屋根
    for k in range(5):  # 明かり窓
        y = -L / 2 + 4 + (L - 8) * k / 4
        a.box(-1.6, 1.6, y - 2, y + 2, 5.8, 6.4, "glass", "glass")
    colors = ["red_plain", "teal_plain", "ochre_plain", "purple_plain"]
    for side in (-1, 1):  # 店のひさし（ななめの板）
        for i in range(len(hs)):
            ya = -L / 2 + L * i / len(hs) + 0.4
            yb = -L / 2 + L * (i + 1) / len(hs) - 0.6
            xw = side * Wd / 2
            a.hexa([(xw, ya, 3.4), (xw, yb, 3.4), (xw - side * 1.4, yb, 2.9), (xw - side * 1.4, ya, 2.9),
                    (xw, ya, 3.55), (xw, yb, 3.55), (xw - side * 1.4, yb, 3.05), (xw - side * 1.4, ya, 3.05)], colors[(i + side) % 4])
    for s in (-1, 1):
        a.box(s * (Wd / 2 + 0.2) - 0.4, s * (Wd / 2 + 0.2) + 0.4, -L / 2 - 0.8, -L / 2, 0, 8, "teal_plain")
    a.box(-Wd / 2 - 0.8, Wd / 2 + 0.8, -L / 2 - 0.9, -L / 2 + 0.1, 6.4, 8.4, "white")
    for i in range(6):
        a.blob(-2 + 4 * (i % 2), -L / 2 + 4 + 7 * (i // 2) * 2, 4.6, 0.3, 0.3, 0.42, "red_plain", 6, 3)
    cols = [kc(x=(-Wd / 2 - 9, -Wd / 2), y=(-L / 2, L / 2), z=(0, 6)), kc(x=(Wd / 2, Wd / 2 + 9), y=(-L / 2, L / 2), z=(0, 6)),
            kc(x=(-Wd / 2, Wd / 2), y=(-L / 2, L / 2), z=(5.4, 5.8))]
    return a, None, cols, "通りのはば 6 m・長さ 44 m・屋根 5.8 m"


def lm_stadium():
    """博多の森の競技場（サッカー）: 芝のピッチ 105×68・4 面の客席（青）・メインとバックの屋根・4 本の照明塔"""
    a, b = M("a", "hakata"), M("b", "station")
    FX, FY = 60.0, 40.0  # 芝の半分（ピッチ + まわり）
    b.box(-FX, FX, -FY, FY, 0, 0.2, "grass")
    for (x0, x1, y0, y1) in ((-52.5, 52.5, -34.2, -33.8), (-52.5, 52.5, 33.8, 34.2), (-52.7, -52.3, -34, 34), (52.3, 52.7, -34, 34), (-0.2, 0.2, -34, 34)):
        a.box(x0, x1, y0, y1, 0.2, 0.26, "white")  # ライン
    a.ring_prism(0, 0, 9.0, 9.0, 9.4, 9.4, 0.2, 0.26, 12, "white", "white")
    # 客席（ななめのくさび）: メイン（-Y）とバック（+Y）は高く、ゴール裏は低い
    def stand(x0, x1, y0, y1, h, axis, sgn):
        if axis == "y":
            ya, yb = (y0, y1) if sgn > 0 else (y1, y0)
            pts = [(x0, ya, 0.2), (x1, ya, 0.2), (x1, yb, 0.2), (x0, yb, 0.2), (x0, ya, 1.5), (x1, ya, 1.5), (x1, yb, h), (x0, yb, h)]
        else:
            xa, xb = (x0, x1) if sgn > 0 else (x1, x0)
            pts = [(xa, y0, 0.2), (xa, y1, 0.2), (xb, y1, 0.2), (xb, y0, 0.2), (xa, y0, 1.5), (xa, y1, 1.5), (xb, y1, h), (xb, y0, h)]
        b.hexa(pts, "glass")
    stand(-FX, FX, FY, FY + 24, 18, "y", 1)
    stand(-FX, FX, -FY - 26, -FY, 20, "y", -1)
    stand(FX, FX + 18, -FY, FY, 12, "x", 1)
    stand(-FX - 18, -FX, -FY, FY, 12, "x", -1)
    # 外のかべ（コンクリート）
    a.box(-FX - 20, FX + 20, FY + 24, FY + 26, 0, 19, "paving", "white")
    a.box(-FX - 20, FX + 20, -FY - 28, -FY - 26, 0, 21, "paving", "white", "paving", "shop")
    a.box(FX + 18, FX + 20, -FY - 26, FY + 24, 0, 13, "paving", "white")
    a.box(-FX - 20, -FX - 18, -FY - 26, FY + 24, 0, 13, "paving", "white")
    # 屋根（メインとバック）: 前へ出た板と柱
    for (ya, yb, z, yc) in ((-FY - 28, -FY - 4, 26, -FY - 27), (FY + 4, FY + 26, 23, FY + 25)):
        a.hexa([(-FX - 4, ya, z - 1), (FX + 4, ya, z - 1), (FX + 4, yb, z - 1), (-FX - 4, yb, z - 1),
                (-FX - 4, ya, z), (FX + 4, ya, z), (FX + 4, yb, z), (-FX - 4, yb, z)], "metal", "white", "steel")
        for x in range(-56, 57, 16):
            a.box(x - 0.5, x + 0.5, yc - 0.5, yc + 0.5, 0, z - 1, "white")
    for (x, y) in ((-FX - 16, -FY - 22), (FX + 16, -FY - 22), (-FX - 16, FY + 20), (FX + 16, FY + 20)):  # 照明塔
        a.cyl(x, y, 1.0, 0, 42, "white", "white", 6, r1=0.6)
        a.box(x - 4, x + 4, y - 0.8, y + 0.8, 40, 45, "white", "white", "white", "shop")
    # 当たり: 客席は内がわ半分・外がわ半分の 2 段（ななめの面の中ほどの高さ）＋屋根 2 枚 = 10 こ
    cols = [kc(x=(-FX, FX), y=(FY, FY + 12), z=(0, 5.6)), kc(x=(-FX, FX), y=(FY + 12, FY + 26), z=(0, 14.0)),
            kc(x=(-FX, FX), y=(-FY - 13, -FY), z=(0, 6.1)), kc(x=(-FX, FX), y=(-FY - 28, -FY - 13), z=(0, 15.3)),
            kc(x=(FX, FX + 9), y=(-FY, FY), z=(0, 4.1)), kc(x=(FX + 9, FX + 20), y=(-FY, FY), z=(0, 9.4)),
            kc(x=(-FX - 9, -FX), y=(-FY, FY), z=(0, 4.1)), kc(x=(-FX - 20, -FX - 9), y=(-FY, FY), z=(0, 9.4)),
            kc(x=(-FX - 4, FX + 4), y=(-FY - 28, -FY - 4), z=(25, 26)), kc(x=(-FX - 4, FX + 4), y=(FY + 4, FY + 26), z=(22, 23))]
    return a, b, cols, "外まわり 160×134 m・ピッチ 105×68 m（144×80 の芝）・2 万 1 千席・屋根 26 m"


def lm_itazuke():
    """板付遺跡: たまご形の環濠（南北 110 m・東西 81 m）・土塁と木のさく・竪穴住居 4・高床倉庫・田んぼ"""
    a, b = M("a", "hakata"), M("b", "station")
    RX, RY = 81 / 2, 110 / 2
    b.box(-RX - 18, RX + 18, -RY - 22, RY + 6, 0, 0.1, "grass")
    a.ring_prism(0, 0, RX, RY, RX + 4.0, RY + 4.0, -0.6, 0.12, 24, "water", "water")  # 堀（はば 4 m）
    a.ring_prism(0, 0, RX - 2.5, RY - 2.5, RX, RY, 0.1, 1.4, 24, "paving", "ochre_plain")  # 土塁
    for k in range(20):  # 木のさく（板 20 枚）
        t0, t1 = 2 * math.pi * k / 20, 2 * math.pi * (k + 1) / 20
        p0 = ((RX - 1.2) * math.cos(t0), (RY - 1.2) * math.sin(t0))
        p1 = ((RX - 1.2) * math.cos(t1), (RY - 1.2) * math.sin(t1))
        if k == 15:  # 南の入口（-Y）
            continue
        b.bar((p0[0], p0[1], 2.1), (p1[0], p1[1], 2.1), 0.25, 1.8, "wood")
    b.box(-1.5, 1.5, -RY - 4.5, -RY + 0.5, 0.0, 0.3, "wood")  # 堀の橋
    huts = ((-12, -18, 3.5), (8, -24, 3.2), (-6, 10, 3.6), (16, 2, 3.0), (-20, -2, 3.3), (0, -6, 3.4))
    for (x, y, r) in huts:  # 竪穴住居（かやぶき）
        a.lathe(x, y, [(r + 0.3, 0.1), (r, 0.9), (r * 0.55, 3.2), (0.6, 4.6), (0.0, 4.9)], "ochre_plain", "ochre_plain", 10)
        b.box(x - 0.6, x + 0.6, y - r - 0.6, y - r + 0.8, 0.1, 1.4, "wood")  # 入口
    # 高床倉庫: 4 本の柱・床・かべ・切妻の屋根
    sx, sy = 4, 30
    for x in (sx - 1.6, sx + 1.6):
        for y in (sy - 1.2, sy + 1.2):
            b.cyl(x, y, 0.2, 0, 2.0, "wood", "wood", 6)
    b.box(sx - 2, sx + 2, sy - 1.6, sy + 1.6, 2.0, 2.3, "wood")
    b.box(sx - 1.6, sx + 1.6, sy - 1.2, sy + 1.2, 2.3, 4.0, "wood")
    a.extrude_x([(y + sy, z) for y, z in hk.gable_prof(2.4, 3.8, 6.6, 0.3, n=2, sori=0.0)], sx - 2.6, sx + 2.6, "ochre_plain", "ochre_plain")
    b.bar((sx, sy - 3.4, 0.1), (sx, sy - 1.6, 2.2), 0.6, 0.12, "wood")  # はしご
    # 田んぼ（堀の外の南・水をはった田 4 枚とあぜ）
    for i in range(4):
        x0 = -RX - 14 + (2 * RX + 28) * i / 4
        a.box(x0 + 0.6, x0 + (2 * RX + 28) / 4 - 0.6, -RY - 20, -RY - 7, 0.0, 0.16, "water")
    cols = [kc(x=(sx - 2, sx + 2), y=(sy - 1.6, sy + 1.6), z=(0, 5.2))]
    for (x, y, r) in huts:  # 竪穴住居: 屋根の中ほどの高さの円柱（かやの面に近い）
        cols.append(kc(at=(x, y), d=r * 1.3, z=(0, 3.0)))
    return a, b, cols, "環濠 南北 110 m・東西 81 m・竪穴住居 6・高床倉庫 1・田んぼ"


SITES = [
    ("bayside", lm_bayside), ("marinemesse", lm_marinemesse), ("kokusai", lm_kokusai), ("sunpalace", lm_sunpalace),
    ("cruise", lm_cruise), ("jotenji", lm_jotenji), ("shofukuji", lm_shofukuji), ("machiya", lm_machiya),
    ("kawabata", lm_kawabata), ("asiaart", lm_asiaart), ("deaibashi", lm_deaibashi), ("sennenmon", lm_sennenmon),
    ("higashikoen", lm_higashikoen), ("toka", lm_toka), ("sofukuji", lm_sofukuji), ("yoshizuka", lm_yoshizuka),
    ("stadium", lm_stadium), ("itazuke", lm_itazuke),
]
LIMIT = {"small": 2000, "large": 4000}
LARGE = {"bayside", "marinemesse", "kokusai", "sunpalace", "cruise", "stadium", "itazuke", "kawabata", "higashikoen", "shofukuji"}


def is_empty(m):
    return m is None or len(m.bm.faces) == 0


def build_site(sid, fn):
    """1 か所を作る。戻り値: [(名前, 画像の組, object)]・当たり・メモ"""
    if sid == "cruise":
        a, _, cols, note = fn()
        s, scols, snote = lm_cruise_ship()
        objs = []
        for n, st, m in (("lm_cruise_a", "hakata", a), ("lm_cruise_b", "station", s)):
            ob = m.done()
            ob.name = ob.data.name = n
            objs.append((n, st, ob))
        return objs, {"lm_cruise_a": cols, "lm_cruise_b": scols}, note + "／船 " + snote
    a, b, cols, note = fn()
    parts = [(st, m) for st, m in (("hakata", a), ("station", b)) if not is_empty(m)]
    if len(parts) == 1:
        named = [("lm_" + sid, parts[0][0], parts[0][1])]
    else:
        named = [("lm_%s_%s" % (sid, "ab"[i]), st, m) for i, (st, m) in enumerate(parts)]
    for m in (a, b):
        if m is not None and is_empty(m):
            m.bm.free()
    objs = []
    for n, st, m in named:
        ob = m.done()
        ob.name = n
        ob.data.name = n
        objs.append((n, st, ob))
    return objs, {"lm_" + sid: cols}, note


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = os.path.abspath(args[0] if args else "lm100_port_out")
    preview = len(args) > 1 and args[1] == "preview"
    only = set(args[2].split(",")) if len(args) > 2 else None
    os.makedirs(out, exist_ok=True)
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    report = {"_comment": "TOWN-LM100 port 組（lm100_port_kit.py が書く）。大きさは studs（1/13）。基準点 = 底のまん中・正面 -Y"
                          "（船 lm_cruise_b は水面のまん中・へさき +X）。colliders は Town13Colliders.json と同じ形（x = 横・y = 高さ・z = おく）",
              "scale_studs_per_m": round(K, 6), "sites": {}}
    built = {}
    for sid, fn in SITES:
        if only and sid not in only:
            continue
        objs, cols, note = build_site(sid, fn)
        files = []
        for name, setname, ob in objs:
            f = tk.export(out, name + ".fbx", [ob], setname, marker=False)
            for mm in f["meshes"]:
                assert mm["open_edges"] == 0 and mm["mixed_edges"] == 0 and mm["inside_out_shells"] == 0, "閉じていない・裏返しの形: %s %s" % (name, mm)
            assert f["uv_in_0_1"], "UV が 0〜1 の外: %s" % name
            files.append({"meshpart": name, "set": setname, "file": f["file"], "tris": f["tris"], "sha256": f["sha256"], "bytes": f["bytes"],
                          "bounds": f["bounds"], "size_studs": [round(f["bounds"]["x1"] - f["bounds"]["x0"], 2), round(f["bounds"]["y1"] - f["bounds"]["y0"], 2),
                                                                round(f["bounds"]["z1"] - f["bounds"]["z0"], 2)],
                          "shells": f["meshes"][0]["shells"]})
        tris = sum(f["tris"] for f in files)
        limit = LIMIT["large" if sid in LARGE else "small"]
        assert tris <= limit, "三角形が多すぎる: %s %d > %d" % (sid, tris, limit)
        for k, v in cols.items():
            assert len(v) <= 10, "当たりが 10 こをこえた: %s" % k
        report["sites"]["lm_" + sid] = {"note_m": note, "tris": tris, "limit": limit, "parts": files, "colliders": cols}
        built[sid] = objs
        print("%-12s %5d tris  %s" % (sid, tris, " / ".join("%s %s" % (f["meshpart"], f["size_studs"]) for f in files)))
    report["total_tris"] = sum(s["tris"] for s in report["sites"].values())
    if not only:
        json.dump(report, open(os.path.join(out, "lm100_port_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("TOTAL", report["total_tris"])
    if preview:
        sys.path.insert(0, os.path.join(REPO, "docs", "proposals", "town_lm100"))
        import lm100_port_preview  # noqa: E402（絵だけ）
        lm100_port_preview.render(hk, built, os.path.join(REPO, "docs", "proposals", "town_lm100", "preview"))


if __name__ == "__main__":
    main()
