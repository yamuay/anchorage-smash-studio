"""TOWN-028: 1/13 の新しい街の山笠の見た目の部品（飾り山・走る舁き山）。人形（武者人形）も、ここでメッシュにする。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/town13_yamakasa_kit.py -- <出力フォルダ> [preview]
    （クラウドでは pip の bpy 5.3.0 で: python3 -c "import bpy, runpy, sys; sys.argv = ['x', '--', '<出力>']; runpy.run_path('assets/blender/town13_yamakasa_kit.py', run_name='__main__')"）
出力: t13h_kazariyama.fbx・t13h_kakiyama.fbx（本体と _Paint の 2 つの部品）・town13_yamakasa_kit.json・preview の絵（前と後）。

- 形の作り方（Mesh・画像の置き場所）は assets/blender/town13_hakata_kit.py を読んで使う。画像は上げてある「hakata」の組だけ（新しい画像なし）
- t13h_kazariyama（飾り山）: TownEvents の飾り山の当たり（まん中の箱 5.4 × 5.4・高さ 15）の中に収める。基準点 = 足もとのまん中・正面 -Y。
  本物の飾り山の「よくある形」: 台（紅白の水引の幕）・岩山の段・波と雲・武者人形が何人も（表）・お城の屋根・松・てっぺんの金の飾り。
  うしろ（見送り）にも、別の場面（たきと子どもの武者）を作る。**本物の山の題材・人形の顔・流の名前や紋はまねない**（この街だけの場面）
- t13h_kakiyama（走る舁き山）: src/client/TownYamakasa.luau の舁き棒（左右 3 本ずつ・x ±1.0 ±0.65 ±0.3・高さ 1.2・長さ 3.6）と
  山台（1.45 × 1.45）に合わせる。台上がり（表と見送りに 3 人ずつ・y ±0.58 にすわる）にかからないように、高さ 2.9 より下の山は y ±0.35 の中だけ。
  基準点 = 足もとのまん中（行列の基準と同じ）・正面 -Y（進む向き）。
  t13h_kakiyama_Paint = 水引の幕（山ごとの色をコードで付ける所・画像なし）。本体から 0.01 はなす（ちらつかない）
- 人形の顔は、白い顔（博多の人形ふう）の玉だけ。目や口は作らない（だれかの顔に似せない）
"""
import importlib.util
import json
import math
import os
import sys

import bpy  # noqa: I001（pip の bpy は、bmesh より先に読む）

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location("town13_hakata_kit", os.path.join(HERE, "town13_hakata_kit.py"))
H = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(H)  # __main__ ではないので、博多の部品は書き出さない
Mesh = H.Mesh


def doll(m, x, y, z, s, armor, turn=0.0, weapon=True, crest=True):
    """武者人形 1 人（高さ 約 1.2 × s・足もと (x, y, z)・正面 -Y を turn 度まわす）。はかま・草ずり・胴・大そで・うで・白い顔・金のかぶと・長い武器"""
    c, sn = math.cos(math.radians(turn)), math.sin(math.radians(turn))

    def P(dx, dy, dz):
        return (x + (dx * c - dy * sn) * s, y + (dx * sn + dy * c) * s, z + dz * s)

    def tb(w0, d0, w1, d1, z0, z1, cell, cx=0.0, cy=0.0):
        pts = []
        for w, d, zz in ((w0, d0, z0), (w1, d1, z1)):
            pts += [P(cx - w / 2, cy - d / 2, zz), P(cx + w / 2, cy - d / 2, zz), P(cx + w / 2, cy + d / 2, zz), P(cx - w / 2, cy + d / 2, zz)]
        m.hexa(pts, cell)

    tb(0.56, 0.38, 0.4, 0.3, 0.0, 0.42, "purple_plain")  # はかま（すそが広い）
    tb(0.52, 0.36, 0.42, 0.3, 0.38, 0.62, "gold")  # 草ずり
    tb(0.4, 0.27, 0.48, 0.3, 0.6, 0.96, armor)  # 胴（よろい）
    for sx in (-1, 1):  # 大そで（肩の板）と、うで
        tb(0.2, 0.26, 0.2, 0.24, 0.72, 0.96, "gold", sx * 0.33, 0.0)
        m.bar(P(sx * 0.3, 0.0, 0.9), P(sx * 0.22, -0.32, 0.72), 0.12 * s, 0.12 * s, armor)
    m.blob(*P(0, -0.02, 1.1), 0.16 * s, 0.15 * s, 0.17 * s, "white", 6, 4)  # 白い顔（大きめ・博多の人形ふう）
    m.blob(*P(0, 0.03, 1.24), 0.2 * s, 0.19 * s, 0.1 * s, "gold", 6, 3)  # かぶと
    tb(0.42, 0.06, 0.34, 0.06, 1.02, 1.14, "gold", 0.0, 0.12)  # しころ（うしろの板）
    if crest:  # くわ形（V の金の角。本物の家の前立てはまねない）
        for sx in (-1, 1):
            m.bar(P(sx * 0.04, -0.16, 1.28), P(sx * 0.22, -0.22, 1.56), 0.04 * s, 0.025 * s, "gold")
    if weapon:  # なぎなた（長い柄と刃）
        m.bar(P(0.22, -0.34, 0.1), P(0.22, -0.34, 1.75), 0.05 * s, 0.05 * s, "steel")
        m.bar(P(0.22, -0.34, 1.75), P(0.24, -0.38, 2.1), 0.03 * s, 0.1 * s, "metal")


def wave(m, x, y, z, r, rot=0.0):
    """波（水色の玉と、白い波がしらの玉）"""
    m.blob(x, y, z, r, r * 0.7, r * 0.55, "water", 6, 3, flat=0.4)
    m.blob(x + r * 0.35 * math.cos(rot), y - r * 0.2, z + r * 0.45, r * 0.55, r * 0.4, r * 0.35, "white", 6, 3)


def make_kazariyama():
    """飾り山（高さ 約 14.6・台 4.8 角）。正面 -Y = 表・+Y = 見送り"""
    m = Mesh("t13h_kazariyama")
    # 台: 足・紅白の水引の幕（eave の絵の朱の板とクリームの帯）・金のふち
    for sx in (-2.1, 2.1):
        for sy in (-2.1, 2.1):
            m.box(sx - 0.25, sx + 0.25, sy - 0.25, sy + 0.25, 0.0, 0.5, "ochre_plain")
    m.box(-2.4, 2.4, -2.4, 2.4, 0.5, 1.7, "red", "steel")
    m.box(-2.45, 2.45, -2.45, 2.45, 1.45, 1.75, "cream")
    m.box(-2.5, 2.5, -2.5, 2.5, 1.75, 1.95, "gold")
    for sx in (-1.2, 1.2):  # 台の下の短い舁き棒の頭（飾り山は動かないので、当たりの中に収める）
        m.box(sx - 0.2, sx + 0.2, -2.68, 2.68, 0.6, 0.95, "ochre_plain", None, None, "gold")
    # 岩山の段（下が広い）
    m.tbox(0, 0.3, 4.4, 4.0, 3.2, 3.0, 1.95, 4.2, "paving")
    m.tbox(0, 0.5, 3.0, 2.8, 2.0, 2.0, 4.2, 7.4, "paving")
    m.tbox(0, 0.6, 2.0, 1.9, 1.2, 1.2, 7.4, 9.6, "paving")
    # 表の波（台の上のふち）
    for i, x in enumerate((-1.8, -0.6, 0.6, 1.8)):
        wave(m, x, -1.7, 2.3 + 0.15 * (i % 2), 0.75)
    # 表の武者人形 3 人（まん中が大きい）・左右の上にもう 2 人
    doll(m, 0.0, -1.55, 2.3, 2.6, "red_plain")
    doll(m, -1.45, -1.05, 4.2, 1.9, "teal_plain", turn=18)
    doll(m, 1.45, -1.05, 4.2, 1.9, "purple_plain", turn=-18, weapon=False)
    doll(m, 0.0, -0.4, 7.4, 1.6, "ochre_plain")
    # 松（左右）と雲（上の段のまわり）
    for x, z, r in ((-1.9, 4.6, 0.7), (1.9, 4.9, 0.65), (-1.2, 7.8, 0.55), (1.25, 8.0, 0.5)):
        m.blob(x, 0.9, z, r * 1.2, r, r * 0.6, "teal_plain", 6, 3)
        m.cyl(x, 0.9, 0.09, z - r - 0.4, z - 0.1, "steel", None, 5)
    for x, y, z, r in ((-1.6, -0.6, 9.4, 0.8), (1.6, -0.5, 9.6, 0.75), (0.0, -0.9, 10.0, 0.7), (-0.9, 0.9, 10.3, 0.6), (0.9, 1.0, 10.1, 0.6)):
        m.blob(x, y, z, r * 1.3, r, r * 0.6, "white", 8, 4)
    # お城の屋根（上の段の上・小さな入母屋）と金のしゃちほこふうの飾り（形は自分で作った玉）
    m.box(-0.9, 0.9, 0.0, 1.4, 9.6, 10.7, "white", None, None, "tera")
    m.hip_roof(0, 0.7, 1.4, 1.2, 0.6, 10.6, 11.5, 0.15, "tile", "eave", "steel", nx=(1, 1), ny=2, lift=0.18)
    m.box(-0.7, 0.7, 0.2, 1.2, 11.4, 12.2, "white", None, None, "tera")
    m.hip_roof(0, 0.7, 1.05, 0.85, 0.4, 12.1, 12.9, 0.12, "tile", "eave", "steel", nx=(1, 1), ny=2, lift=0.14)
    for x in (-0.42, 0.42):
        m.blob(x, 0.7, 13.05, 0.12, 0.1, 0.2, "gold", 5, 3)
    # てっぺん: 金の日輪と、のぼり 2 本（字なし・白と朱）
    m.cyl(0, 0.2, 0.06, 12.9, 14.1, "steel", None, 5)
    m.lathe(0, 0.2, [(0.0, 13.75), (0.42, 13.9), (0.42, 14.0), (0.0, 14.15)], "gold", None, 8, phase=0.4)
    for x in (-1.6, 1.6):
        m.cyl(x, 1.6, 0.05, 1.95, 13.4, "steel", None, 5)
        m.box(x - 0.02, x + 0.02, 1.62, 2.3, 10.6, 13.2, "white")
        m.box(x - 0.025, x + 0.025, 1.62, 2.3, 12.6, 13.2, "red_plain")
    # 見送り（うしろ）: たき（白い水の板と水色の水）と、子どもの武者
    m.box(-0.9, 0.9, 2.1, 2.25, 2.0, 6.6, "white")
    m.box(-0.6, 0.6, 2.24, 2.32, 2.0, 6.2, "water")
    doll(m, 1.2, 1.9, 2.0, 1.5, "teal_plain", turn=180, crest=False)
    wave(m, -1.5, 2.0, 2.2, 0.6)
    return m.done()


# 走る舁き山（TownYamakasa.luau と同じ数）
BAR_X = (1.0, 0.65, 0.3)
BAR_Z = 1.2
BAR_LEN = 3.6


def make_kakiyama():
    m = Mesh("t13h_kakiyama")
    for side in (-1, 1):  # 舁き棒 6 本（一番棒は 0.012 高い）と棒鼻の金の口金
        for i, bx in enumerate(BAR_X):
            up = 0.012 if i == 0 else 0.0
            m.box(side * bx - 0.06, side * bx + 0.06, -BAR_LEN / 2, BAR_LEN / 2, BAR_Z + up - 0.06, BAR_Z + up + 0.06, "ochre_plain")
        for e in (-1, 1):
            y = e * (BAR_LEN / 2 + 0.04)
            m.box(side * BAR_X[0] - 0.07, side * BAR_X[0] + 0.07, y - 0.06, y + 0.06, BAR_Z + 0.012 - 0.07, BAR_Z + 0.012 + 0.07, "gold")
    # 山台（木）と、台のふちの金
    m.box(-0.725, 0.725, -0.725, 0.725, BAR_Z + 0.06, BAR_Z + 0.34, "ochre_plain")
    for e in (-1, 1):  # 台のふちの金（わくだけ・上の面は木のまま）
        m.box(-0.74, 0.74, e * 0.74 - 0.05, e * 0.74 + 0.05, BAR_Z + 0.28, BAR_Z + 0.35, "gold")
        m.box(e * 0.74 - 0.05, e * 0.74 + 0.05, -0.69, 0.69, BAR_Z + 0.28, BAR_Z + 0.35, "gold")
    # 山（水引の幕は _Paint・ここは中の芯と上の場面）。高さ 2.9 より下は y -0.3〜0.4 の中
    m.box(-0.58, 0.58, -0.27, 0.37, 1.54, 1.86, "steel")  # 幕の芯（幕に少しかくれる）
    m.tbox(0, 0.05, 1.0, 0.6, 0.8, 0.5, 1.86, 2.3, "gold")  # 段（金の台）
    m.tbox(0, 0.1, 0.8, 0.5, 0.5, 0.4, 2.3, 2.75, "paving")  # 岩
    wave(m, -0.42, -0.08, 2.4, 0.3)
    wave(m, 0.44, -0.02, 2.36, 0.28)
    doll(m, 0.0, -0.05, 2.62, 0.95, "red_plain")  # 武者人形（色は本体の画像。山ごとの色は幕）
    m.blob(0.05, 0.42, 3.15, 0.5, 0.32, 0.45, "teal_plain", 6, 3)  # 松（うしろ）
    m.blob(-0.25, 0.35, 3.6, 0.35, 0.25, 0.3, "white", 7, 4)  # 雲
    for sx in (-1, 1):  # 人形の左右にうずまく雲と波（高さ 2.9 より上は、台上がりの頭より上なので広げてよい）
        m.blob(sx * 0.62, 0.05, 3.25, 0.32, 0.38, 0.24, "white", 7, 4)
        m.blob(sx * 0.7, 0.15, 2.98, 0.26, 0.3, 0.16, "water", 6, 3)
    m.cyl(0.36, 0.3, 0.03, 2.3, 4.3, "steel", None, 5)  # のぼりの竿と金の玉
    m.blob(0.36, 0.3, 4.36, 0.09, 0.09, 0.09, "gold", 5, 3)
    m.box(0.385, 0.405, 0.3, 0.62, 3.2, 4.2, "white")  # のぼり（字なし）
    ob = m.done()
    p = Mesh("t13h_kakiyama_Paint")
    p.box(-0.6, 0.6, -0.29, 0.39, 1.55, 1.85, "white")  # 水引の幕（山ごとの色）
    p.box(-0.52, 0.52, -0.33, 0.43, 1.6, 1.68, "white")  # 幕のすその房（前とうしろに少し出る）
    return [ob, p.done()]


GROUPS = {"t13h_kazariyama": ["t13h_kazariyama"], "t13h_kakiyama": ["t13h_kakiyama", "t13h_kakiyama_Paint"]}


def old_scene():
    """作り直す前（今のコードの部品）を、絵のためだけに同じ大きさの箱と玉で並べる（TownEvents.kazariyama・kakiyama と TownYamakasa.makeYama）"""
    def bx(x0, x1, y0, y1, z0, z1, col):
        q = bpy.data.meshes.new("old")
        v = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
        q.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
        q.materials.append(H.flat_material(col))
        bpy.context.scene.collection.objects.link(bpy.data.objects.new("old", q))

    def ball(x, y, z, rx, ry, rz, col):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, location=(x, y, z))
        o = bpy.context.active_object
        o.scale = (rx, ry, rz)
        o.data.materials.append(H.flat_material(col))

    # 飾り山（x = -8 に置く）
    cx = -8.0
    WOOD, RED, WHITE, GOLD, PINE = (150, 110, 76), (206, 62, 50), (250, 246, 236), (226, 184, 80), (60, 128, 78)
    for sx in (-2.1, 2.1):
        for sy in (-2.1, 2.1):
            bx(cx + sx - 0.25, cx + sx + 0.25, sy - 0.25, sy + 0.25, 0, 1.2, WOOD)
    for i in range(4):
        x = cx - 2.0 + i * 4.0 / 3
        bx(x - 0.21, x + 0.21, -4.75, 4.75, 0.79, 1.21, WOOD)
    bx(cx - 2.6, cx + 2.6, -2.6, 2.6, 1.2, 2.0, WOOD)
    tiers = ((2.0, 4.8, 2.3, RED), (5.1, 7.7, 1.9, (122, 76, 164)), (8.0, 10.3, 1.5, (60, 112, 190)), (10.6, 12.4, 1.1, (84, 160, 112)))
    deco = (WHITE, (120, 190, 226), PINE, GOLD)
    for i, (z0, z1, hw, col) in enumerate(tiers, 1):
        bx(cx - hw, cx + hw, -hw, hw, z0, z1, col)
        bx(cx - hw - 0.2, cx + hw + 0.2, -hw - 0.2, hw + 0.2, z1, z1 + 0.3, WHITE if i % 2 == 1 else GOLD)
        for j, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1)), 1):
            d = 1.5 - i * 0.18
            ball(cx + sx * hw, sy * hw, z0 + (z1 - z0) * (0.35 + 0.1 * j), d / 2, d / 2, d * 0.4, deco[(i + j) % 4])
    bx(cx - 0.15, cx + 0.15, -0.15, 0.15, 12.7, 14.4, GOLD)
    ball(cx, 0, 14.8, 0.5, 0.5, 0.5, GOLD)
    # 走る舁き山（x = 8 に置く・TownYamakasa の fixed の部品）
    kx = 8.0
    for side in (-1, 1):
        for i, b in enumerate(BAR_X):
            up = 0.012 if i == 0 else 0
            bx(kx + side * b - 0.06, kx + side * b + 0.06, -1.8, 1.8, 1.14 + up, 1.26 + up, (226, 200, 150))
    bx(kx - 0.725, kx + 0.725, -0.725, 0.725, 1.26, 1.54, (140, 96, 60))
    # Roblox の局所の +Z（うしろ）= Blender の +Y
    bx(kx - 0.6, kx + 0.6, -0.28, 0.38, 1.5, 1.82, (196, 32, 40))
    bx(kx - 0.43, kx + 0.43, -0.22, 0.38, 1.82, 2.32, (232, 188, 76))
    ball(kx - 0.36, -0.02, 2.45, 0.275, 0.25, 0.21, (236, 246, 252))
    ball(kx + 0.38, 0.0, 2.42, 0.25, 0.23, 0.19, (120, 190, 230))
    ball(kx, 0.3, 3.05, 0.45, 0.3, 0.475, (70, 132, 74))
    bx(kx - 0.22, kx + 0.22, -0.24, 0.08, 2.58, 3.18, (186, 40, 40))
    ball(kx, -0.08, 3.35, 0.15, 0.15, 0.15, (232, 190, 150))
    bx(kx - 0.19, kx + 0.19, -0.27, 0.11, 3.47, 3.6, (232, 188, 76))
    bx(kx + 0.29, kx + 0.35, -0.11, -0.05, 2.73, 4.28, (70, 56, 44))
    ball(kx + 0.32, -0.08, 4.3, 0.1, 0.1, 0.1, (214, 170, 70))


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = os.path.abspath(args[0] if args else "town13_yamakasa_out")
    preview = len(args) > 1 and args[1] == "preview"
    os.makedirs(out, exist_ok=True)
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    parts = [make_kazariyama()] + make_kakiyama()
    report = H.report_parts(parts)
    report["t13h_kakiyama_Paint"]["set"] = None  # 画像なし（山ごとの色をコードで付ける）
    H.export_groups(out, GROUPS)
    json.dump(report, open(os.path.join(out, "town13_yamakasa_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("WROTE", out)
    if not preview:
        return
    scene = bpy.context.scene
    mat = H.show_material()
    paint = H.flat_material((196, 32, 40), 0.6)
    for ob in parts:
        ob.data.materials[0] = paint if ob.name.endswith("_Paint") else mat
    # 後: 飾り山は x = -8、舁き山は x = 8（正面 -Y をカメラへ）。前: 同じ場所を y = 30 に
    for ob in parts:
        ob.location = (-8.0, 0, 0) if ob.name == "t13h_kazariyama" else (8.0, 0, 0)
    gq = bpy.data.meshes.new("g")
    gq.from_pydata([(-30, -30, 0), (30, -30, 0), (30, 60, 0), (-30, 60, 0)], [], [(0, 1, 2, 3)])
    gq.materials.append(H.flat_material((222, 214, 198)))
    scene.collection.objects.link(bpy.data.objects.new("g", gq))
    H.setup_render()
    after = (("yamakasa_after.png", (-8, -21, 8.0), (-8, 0, 7.0), 46, (1000, 1000)),
             ("kakiyama_after.png", (5.2, -4.6, 3.6), (8, 0, 2.6), 50, (1200, 800)),
             ("kazariyama_back_after.png", (-4, 16, 6.5), (-8, 0, 6.5), 55, (1200, 800)))
    H.shoot(out, after)
    for ob in parts:
        ob.hide_render = True
    old_scene()
    H.shoot(out, (("yamakasa_before.png", (-8, -21, 8.0), (-8, 0, 7.0), 46, (1000, 1000)),
                  ("kakiyama_before.png", (5.2, -4.6, 3.6), (8, 0, 2.6), 50, (1200, 800))))


if __name__ == "__main__":
    main()
