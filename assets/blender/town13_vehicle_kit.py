"""TOWN-025: 1/13 の新しい街の車 3 種類・バス・飛行機の部品と、乗り物の画像の組 vehicle（TOWN-024 の電車も使う）。
docs/proposals/TOWN_REPLACE_2026-12-01.md の 7 章（乗り物のメッシュの約束・重さと画像の上限）。

使い方（街の .blend は使わない・保存しない・アップロードしない。アップロードと組みこみは TOWN-019 の PC のスレッド）:
    blender --background --factory-startup --python assets/blender/town13_vehicle_kit.py -- <出力フォルダ> [size] [what]
    （クラウドでは pip の bpy でも同じ: python -c "import bpy, runpy, sys; sys.argv=['x','--','out']; runpy.run_path('assets/blender/town13_vehicle_kit.py')"）
    size = 画像の大きさ（ふつう 1024。0 なら画像を作らない）。what = all（ふつう）/ tex（画像だけ）/ mesh（形・FBX・vehicle_kit.json まで。画像と絵は作らない）/ check（形を確かめるだけ・何も書き出さない）
出力: vehicle_color/_normal/_roughness/_metalness.png・veh_<名前>.fbx（1 台 = 本体・_Paint・_Window の最大 3 つ）・vehicle_kit.json

画像の組 vehicle:
- 1024 × 1024 の 4 枚（color・normal・roughness・metalness）。置き場所は下の CELLS（1024 のときの画素・左下が 0 = Blender の UV と同じ向き）
- まわりを GUTTER（16 画素）だけ、となりの色でのばす。だから置き場所どうしは 32 画素以上はなれている。使わない所は、つやなしの灰色でうめる
- TILED の置き場所は、くり返してはってよい絵（はしが反対がわとつながる）。ほかは 1 回だけはる（UV を置き場所の中におさめる）
- 写真・文字・ロゴ・外の素材なし。全部このスクリプトの計算のもよう。会社ならではの模様は写さない（バスの波は、このゲームのオリジナル）

形（正面 = Blender の -Y・1 stud = 1 Blender 単位で作り、書き出しで 0.01 倍 × 単位の 100 倍 = Roblox の studs）:
- 車とバス: 基準点 = 道に着く面のまん中（タイヤの下が z = 0）。飛行機: 基準点 = 胴体のまん中（地面は 1.7 下）
- 大きさ（横はば × 長さ）: 車 1.4 × 2.6・バス 1.7 × 4.4・飛行機 長さ 20・つばさ 18。小さな出っぱり（ミラー）は 0.1 まで
- veh_○○ = 画像つきの本体、veh_○○_Paint = 色をコードで付ける所（車の車体・飛行機のしっぽ。画像なし）、veh_○○_Window = 夜に光る窓（画像なし）
"""
import hashlib
import json
import math
import os
import sys

import bpy  # pip の bpy では、bmesh より先に読む
import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(ARGS[0] if ARGS else "town13_vehicle_out")
SIZE = int(ARGS[1]) if len(ARGS) > 1 else 1024
WHAT = ARGS[2] if len(ARGS) > 2 else "all"
os.makedirs(OUT, exist_ok=True)

# ---- 画像の置き場所（1024 のときの画素 x, y, はば, 高さ・左下が 0）----
# TOWN-024（電車・新幹線・駅）も、この表を読んで同じ画像を使う。置き場所を動かすときは、024 と 019 に知らせる
GUTTER = 16
TILED = {"silver", "roof", "plane_skin", "wing", "rubber", "under"}
CELLS = {
    # 大きな絵（1 行目）
    "silver": (16, 16, 240, 240),      # ステンレスの車体（電車）。横のすじ。くり返し
    "bus_side": (288, 16, 448, 208),   # バスの横: 白に、このゲームのオリジナルの赤い波（下）と細い赤の線。左が前・1 枚を片がわに 1 回
    "roof": (768, 16, 240, 240),       # 屋根（灰色・板のつぎ目）。くり返し
    # 2 行目
    "plane_skin": (16, 288, 320, 160), # 飛行機の胴体（白・板のつぎ目）。くり返し
    "wing": (368, 288, 320, 160),      # つばさ（うすい灰色・つぎ目はつばさの長さの向き）。くり返し
    "grille": (720, 288, 160, 80),     # 車の前のあみ（黒・横の板）
    "plate": (912, 288, 96, 48),       # ナンバーの板（白・ふちだけ。字なし）
    "sign": (720, 400, 160, 48),       # 行き先の表示（オレンジの点。字なし）
    "step": (912, 368, 96, 80),        # 足元の黒いゴム（バスのステップ・電車の連結の幌）
    # 3 行目: 1 色の塗り（112 × 112）
    "white": (16, 480, 112, 112),
    "ivory": (160, 480, 112, 112),
    "green": (304, 480, 112, 112),     # うすいグリーン（大牟田線ふう）
    "red": (448, 480, 112, 112),
    "navy": (592, 480, 112, 112),
    "blue": (736, 480, 112, 112),
    "black": (880, 480, 112, 112),     # 黒い樹脂（バンパー・ふち）
    # 4 行目: 部品
    "rubber": (16, 624, 112, 112),     # タイヤのみぞ。くり返し
    "wheel": (160, 624, 112, 112),     # ホイール（まるい面に 1 回。まん中が軸）
    "chrome": (304, 624, 112, 112),    # めっき
    "under": (448, 624, 112, 112),     # 床下・台車（こい灰色）。くり返し
    "engine": (592, 624, 112, 112),    # 飛行機のエンジンの外がわ（金属の灰色）
    "headlamp": (736, 624, 112, 112),  # 前の明かり（すき通ったレンズと反射板）
    "taillamp": (880, 624, 112, 112),  # うしろの明かり（赤いレンズ）
    # 5 行目
    "glass_dark": (16, 768, 112, 112), # こい色のガラス（窓のメッシュを分けない所・電車の顔）
    "metal": (160, 768, 112, 112),     # 灰色の金属（パンタグラフ・脚・台車のわく）
    "yellow": (304, 768, 112, 112),    # 黄色（注意の線）
    "intake": (448, 768, 112, 112),    # エンジンの入口（まん中のファンの羽。まるい面に 1 回）
    "silver_paint": (592, 768, 112, 112),  # 銀色の塗り（ホイールのふた・車のふち）
}
for _n, (_x, _y, _w, _h) in CELLS.items():
    assert _x >= GUTTER and _y >= GUTTER and _x + _w + GUTTER <= 1024 and _y + _h + GUTTER <= 1024, _n
for _a in CELLS:
    for _b in CELLS:
        (ax, ay, aw, ah), (bx, by, bw, bh) = CELLS[_a], CELLS[_b]
        _g = 2 * GUTTER
        assert _a >= _b or ax + aw + _g <= bx or bx + bw + _g <= ax or ay + ah + _g <= by or by + bh + _g <= ay, (_a, _b)


def sha(path):
    return hashlib.sha256(open(path, "rb").read()).hexdigest()


# =====================================================================================
# 画像（全部、計算のもよう）。1024 画素のときの大きさで作り、SIZE に合わせる
# =====================================================================================
def make_textures():
    PX = SIZE / 1024
    rng = np.random.default_rng(1313)
    FLAT = np.array((0.5, 0.5, 1.0), dtype=np.float32)

    def noise(h, w, cell=24):
        g = rng.random((max(2, h // cell) + 2, max(2, w // cell) + 2)).astype(np.float32)
        yy, xx = np.linspace(0, g.shape[0] - 1.001, h), np.linspace(0, g.shape[1] - 1.001, w)
        y0, x0 = yy.astype(int), xx.astype(int)
        fy, fx = (yy - y0)[:, None], (xx - x0)[None, :]
        return g[y0][:, x0] * (1 - fy) * (1 - fx) + g[y0 + 1][:, x0] * fy * (1 - fx) + g[y0][:, x0 + 1] * (1 - fy) * fx + g[y0 + 1][:, x0 + 1] * fy * fx

    def base(name, rgb, rough, metal=0.0, amount=0.03):
        _, _, w, h = CELLS[name]
        w, h = round(w * PX), round(h * PX)
        shade = 1 + (noise(h, w) - 0.5) * 2 * amount + (rng.random((h, w)) - 0.5) * amount * 0.4
        return {"color": np.clip(np.array(rgb, dtype=np.float32)[None, None] / 255 * shade[..., None], 0, 1).astype(np.float32),
                "normal": np.tile(FLAT, (h, w, 1)), "roughness": np.full((h, w, 3), rough, dtype=np.float32),
                "metalness": np.full((h, w, 3), metal, dtype=np.float32)}

    def groove(c, mask, depth=0.55, axis=0, rough=None):
        """mask の所を、みぞ（暗い線と、へこみの normal）にする。axis は前の版の名残（使わない）"""
        c["color"][mask] *= depth
        # 行（y）の向きの傾き → 緑（Y）・列（x）の向きの傾き → 赤（X）。どちらの向きのみぞも、両方を入れる（ます目のみぞもある）。
        # みぞ = へこみ（高さ = -mask）なので、法線は mask がふえる向きへ傾く（OpenGL の向き・Roblox と同じ）。PR #189 の Codex P2 で直した
        gy, gx = np.gradient(mask.astype(np.float32))
        n = c["normal"]
        n[..., 0] = np.clip(n[..., 0] + gx * 0.8, 0, 1)
        n[..., 1] = np.clip(n[..., 1] + gy * 0.8, 0, 1)
        if rough is not None:
            c["roughness"][mask] = rough

    def yx(c):
        h, w = c["color"].shape[:2]
        return np.mgrid[0:h, 0:w].astype(np.float32), h, w

    cells = {}
    # ステンレス: 横のすじ（ビード）を 12 本。すこし青みの銀
    c = base("silver", (196, 200, 206), 0.32, 1.0, 0.04)
    (yy, xx), h, w = yx(c)
    rib = np.sin(yy / h * 12 * 2 * np.pi)
    c["color"] *= (1 + rib * 0.06)[..., None]
    c["normal"][..., 1] = 0.5 + np.cos(yy / h * 12 * 2 * np.pi) * 0.18
    c["roughness"] += (noise(h, w, 8) * 0.12)[..., None]
    cells["silver"] = c

    # バスの横: 白。下に赤い波の帯（2 つの山・うしろへ高くなる）と、その上の細い赤の線。このゲームのオリジナル
    c = base("bus_side", (246, 246, 243), 0.32, 0.0, 0.015)
    (yy, xx), h, w = yx(c)
    u, v = xx / w, yy / h  # u = 0 が前（左）
    wave = 0.27 + 0.05 * np.sin(u * 2 * np.pi * 2.0 + 0.6) + 0.06 * u
    band = (v > 0.07) & (v < wave)
    line_c = wave + 0.07
    line = np.abs(v - line_c) < 0.013
    red = np.array((206, 32, 42), dtype=np.float32) / 255
    c["color"][band | line] = red
    c["color"][v <= 0.07] = np.array((54, 56, 60), dtype=np.float32) / 255  # すその黒いふち
    seams = np.zeros((h, w), bool)
    for k in range(1, 7):
        seams |= np.abs(xx - w * k / 7) < 1.2 * PX  # 板のつぎ目（たて）
    groove(c, seams & (v > 0.07), 0.92, axis=1)
    c["roughness"][band | line] = 0.28
    cells["bus_side"] = c

    # 屋根: 灰色に板のつぎ目（ます目）
    c = base("roof", (150, 154, 158), 0.6, 0.1, 0.05)
    (yy, xx), h, w = yx(c)
    m = (np.abs((yy % (h / 4)) - 1) < 1.2 * PX) | (np.abs((xx % (w / 2)) - 1) < 1.2 * PX)
    groove(c, m, 0.8)
    cells["roof"] = c

    # 飛行機の胴体: 白に板のつぎ目（たて 4・横 2）
    c = base("plane_skin", (243, 244, 246), 0.3, 0.0, 0.015)
    (yy, xx), h, w = yx(c)
    m = (np.abs(xx - w * 0.5) < 0.8 * PX) | (np.abs(yy - h * 0.5) < 0.8 * PX)  # 1 枚の面に、たて 1 本・横 1 本だけ（多いと、遠くで灰色になる）
    groove(c, m, 0.95)
    cells["plane_skin"] = c

    # つばさ: うすい灰色。つばさの長さの向き（横）のつぎ目と、前のふちの銀
    c = base("wing", (204, 207, 212), 0.4, 0.2, 0.02)
    (yy, xx), h, w = yx(c)
    m = (np.abs((yy % (h / 3)) - 1) < 0.8 * PX) | (np.abs(xx - w * 0.5) < 0.8 * PX)
    groove(c, m, 0.94)
    cells["wing"] = c

    # 前のあみ: 黒に横の板 5 本
    c = base("grille", (26, 27, 30), 0.5, 0.2, 0.03)
    (yy, xx), h, w = yx(c)
    slat = (yy % (h / 5)) < h / 10
    c["color"][slat] *= 2.2
    c["normal"][..., 1] = 0.5 + np.where(slat, 0.15, -0.15)
    edge = (xx < 4 * PX) | (xx > w - 4 * PX) | (yy < 4 * PX) | (yy > h - 4 * PX)
    c["color"][edge] = np.array((200, 202, 206), dtype=np.float32) / 255
    c["metalness"][edge] = 1.0
    cells["grille"] = c

    # ナンバーの板: 白・みどりがかったふち。字なし
    c = base("plate", (240, 240, 236), 0.4, 0.0, 0.01)
    (yy, xx), h, w = yx(c)
    edge = (xx < 4 * PX) | (xx > w - 4 * PX) | (yy < 4 * PX) | (yy > h - 4 * PX)
    c["color"][edge] = np.array((60, 110, 70), dtype=np.float32) / 255
    cells["plate"] = c

    # 行き先の表示: こい板に、オレンジの点を全部（字なし）
    c = base("sign", (22, 20, 18), 0.3, 0.0, 0.01)
    (yy, xx), h, w = yx(c)
    d = 6 * PX
    dot = ((xx % d) - d / 2) ** 2 + ((yy % d) - d / 2) ** 2 < (d * 0.32) ** 2
    inner = (xx > 6 * PX) & (xx < w - 6 * PX) & (yy > 6 * PX) & (yy < h - 6 * PX)
    c["color"][dot & inner] = np.array((255, 120, 20), dtype=np.float32) / 255
    cells["sign"] = c

    c = base("step", (36, 36, 38), 0.85, 0.0, 0.04)
    (yy, xx), h, w = yx(c)
    groove(c, (yy % (8 * PX)) < 2 * PX, 0.7)
    cells["step"] = c

    for name, rgb, rough in (("white", (246, 246, 244), 0.32), ("ivory", (242, 238, 224), 0.34), ("green", (186, 226, 204), 0.34),
                             ("red", (204, 32, 42), 0.3), ("navy", (34, 52, 120), 0.3), ("blue", (40, 92, 190), 0.3),
                             ("black", (30, 30, 34), 0.55), ("yellow", (240, 192, 40), 0.4)):
        cells[name] = base(name, rgb, rough)

    # タイヤ: 黒いゴムにみぞ（横に 4 本・ななめのきざみ）
    c = base("rubber", (30, 30, 32), 0.9, 0.0, 0.05)
    (yy, xx), h, w = yx(c)
    m = ((yy % (h / 4)) < 3 * PX) | (((xx + yy * 0.5) % (w / 6)) < 2.5 * PX)
    groove(c, m, 0.55)
    cells["rubber"] = c

    # ホイール: まん中から 外がわはタイヤの横（黒）・その内がわに銀のリムと 5 本のスポーク
    c = base("wheel", (32, 32, 34), 0.85, 0.0, 0.03)
    (yy, xx), h, w = yx(c)
    r = np.hypot(xx - w / 2, yy - h / 2) / (w / 2)
    ang = np.arctan2(yy - h / 2, xx - w / 2)
    rim = (r < 0.68) & (r > 0.58)
    spoke = (r < 0.6) & (np.cos(ang * 5) > 0.55)
    hub = r < 0.18
    disk = (r < 0.6) & ~spoke & ~hub
    silver = np.array((200, 203, 208), dtype=np.float32) / 255
    c["color"][rim | spoke | hub] = silver
    c["color"][disk] = np.array((50, 52, 56), dtype=np.float32) / 255
    c["metalness"][rim | spoke | hub] = 1.0
    c["roughness"][rim | spoke | hub] = 0.25
    cells["wheel"] = c

    cells["chrome"] = base("chrome", (214, 216, 220), 0.14, 1.0, 0.02)
    c = base("under", (58, 60, 63), 0.8, 0.2, 0.06)
    (yy, xx), h, w = yx(c)
    groove(c, ((yy % (h / 3)) < 2 * PX) | ((xx % (w / 3)) < 2 * PX), 0.7)
    cells["under"] = c

    c = base("engine", (176, 180, 186), 0.35, 0.6, 0.03)
    (yy, xx), h, w = yx(c)
    groove(c, (np.abs(yy - h * 0.3) < 1.5 * PX) | (np.abs(yy - h * 0.75) < 1.5 * PX), 0.8)
    cells["engine"] = c

    # 前の明かり: 両はしに 1 つずつ（0.03〜0.37・0.63〜0.97）。青白のレンズと丸い反射板・まわりは黒い樹脂。
    # 1 つの帯の部品を顔の横いっぱいにはると、左右の明かりに見える（車・バス・電車で同じ）
    c = base("headlamp", (30, 30, 34), 0.5, 0.0, 0.02)
    (yy, xx), h, w = yx(c)
    for x0 in (0.03, 0.63):
        lens = (xx > w * x0) & (xx < w * (x0 + 0.34)) & (yy > h * 0.14) & (yy < h * 0.86)
        c["color"][lens] = np.array((222, 228, 236), dtype=np.float32) / 255
        c["metalness"][lens] = 0.7
        c["roughness"][lens] = 0.08
        for cx in (x0 + 0.1, x0 + 0.24):
            r = np.hypot(xx - w * cx, yy - h * 0.5) / (w * 0.07)
            m = lens & (r < 1)
            c["color"][m] *= (0.72 + 0.28 * r[m])[..., None]
            c["color"][lens & (r < 0.4)] = np.array((255, 255, 250), dtype=np.float32) / 255
    mid = (xx > w * 0.41) & (xx < w * 0.59) & (yy > h * 0.2) & (yy < h * 0.8)  # まん中: 黒い横の板（車の前のあみに見える）
    c["color"][mid & ((yy % (h / 6)) < h / 12)] = np.array((70, 72, 76), dtype=np.float32) / 255
    cells["headlamp"] = c

    # うしろの明かり: 両はしに赤いレンズ（横のすじ・内がわに白いバックの明かり）・まん中は暗い赤
    c = base("taillamp", (70, 12, 14), 0.2, 0.1, 0.02)
    (yy, xx), h, w = yx(c)
    for x0 in (0.02, 0.66):
        lens = (xx > w * x0) & (xx < w * (x0 + 0.32)) & (yy > h * 0.1) & (yy < h * 0.9)
        c["color"][lens] = np.array((200, 24, 28), dtype=np.float32) / 255
        back = lens & (np.abs(xx - w * (x0 + (0.26 if x0 < 0.5 else 0.06))) < w * 0.04)
        c["color"][back] = np.array((236, 236, 232), dtype=np.float32) / 255
    groove(c, (yy % (h / 6)) < 2 * PX, 0.8)
    cells["taillamp"] = c

    cells["glass_dark"] = base("glass_dark", (22, 28, 36), 0.08, 0.3, 0.02)
    cells["metal"] = base("metal", (128, 132, 138), 0.4, 0.7, 0.04)
    c = base("intake", (40, 42, 46), 0.4, 0.7, 0.02)
    (yy, xx), h, w = yx(c)
    r = np.hypot(xx - w / 2, yy - h / 2) / (w / 2)
    ang = np.arctan2(yy - h / 2, xx - w / 2)
    blade = (r < 0.82) & (r > 0.2) & (np.sin(ang * 18 + r * 3) > 0.2)
    c["color"][blade] = np.array((150, 154, 160), dtype=np.float32) / 255
    c["color"][r < 0.2] = np.array((220, 222, 226), dtype=np.float32) / 255  # まん中のとがった帽子
    c["color"][r > 0.9] = np.array((200, 203, 208), dtype=np.float32) / 255  # 入口のふち
    cells["intake"] = c
    cells["silver_paint"] = base("silver_paint", (186, 190, 196), 0.3, 0.8, 0.02)

    paths = {}
    for kind, fill in (("color", (0.55, 0.56, 0.57)), ("normal", None), ("roughness", (0.8,) * 3), ("metalness", (0.0,) * 3)):
        a = np.ones((SIZE, SIZE, 4), dtype=np.float32)
        a[..., :3] = FLAT if fill is None else fill
        for name, (x, y, _, _) in CELLS.items():
            g = round(GUTTER * PX)
            src = np.pad(np.clip(cells[name][kind], 0, 1), ((g, g), (g, g), (0, 0)), mode="wrap" if name in TILED else "edge")
            x0, y0 = round(x * PX) - g, round(y * PX) - g
            a[y0:y0 + src.shape[0], x0:x0 + src.shape[1], :3] = src
        img = bpy.data.images.new("vehicle_" + kind, SIZE, SIZE, alpha=False)
        img.colorspace_settings.name = "sRGB" if kind == "color" else "Non-Color"
        img.pixels.foreach_set(a.reshape(-1))
        img.update()
        p = os.path.join(OUT, "vehicle_%s.png" % kind)
        img.filepath_raw = p
        img.file_format = "PNG"
        img.save()
        paths[kind] = p
    return paths


REPORT = {"set": "vehicle", "size": SIZE, "gutter": GUTTER, "cells": {k: list(v) for k, v in CELLS.items()}, "tiled": sorted(TILED)}
if SIZE and WHAT in ("all", "tex"):
    TEX = make_textures()
    REPORT["textures"] = {os.path.basename(p): sha(p) for p in TEX.values()}

if WHAT == "tex":
    json.dump(REPORT, open(os.path.join(OUT, "vehicle_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("TEX", REPORT["textures"])
    sys.exit(0)


# =====================================================================================
# 形
# =====================================================================================
scene = bpy.data.scenes.new("Town13VehicleKit")
bpy.context.window.scene = scene


class Mesh:
    """1 つのメッシュ。shell() ごとに 1 つの閉じた形を作り、最後に面の向きを外にそろえる"""

    def __init__(self, name):
        self.name, self.bm, self.cache = name, bmesh.new(), {}
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.shells = []  # 形ごとの面の一覧（向きをそろえるため）

    def shell(self):
        self.cache = {}
        self.shells.append([])

    def vert(self, p):
        key = tuple(round(v, 5) for v in p)
        if key not in self.cache:
            self.cache[key] = self.bm.verts.new(p)
        return self.cache[key]

    def poly(self, pts, cell=None, uvs=None):
        """cell = 画像の置き場所（None = 画像なしのメッシュ）。uvs は置き場所の中の位置（なければ、面の形に合わせて 1 枚にはる）"""
        f = self.bm.faces.new([self.vert(p) for p in pts])
        self.shells[-1].append(f)
        if cell is None:
            for lp in f.loops:
                lp[self.uv].uv = (0.5, 0.5)
            return f
        x, y, w, h = CELLS[cell]
        if uvs is None:
            f.normal_update()
            n = f.normal
            right = Vector((0, 0, 1)).cross(n)
            right = right.normalized() if right.length > 1e-3 else Vector((1, 0, 0))
            up = n.cross(right)
            a = [Vector(p).dot(right) for p in pts]
            b = [Vector(p).dot(up) for p in pts]
            uvs = [((u - min(a)) / max(max(a) - min(a), 1e-6), (v - min(b)) / max(max(b) - min(b), 1e-6)) for u, v in zip(a, b)]
        for lp, (u, v) in zip(f.loops, uvs):
            u, v = min(max(u, 0.0), 1.0), min(max(v, 0.0), 1.0)
            lp[self.uv].uv = ((x + u * w) / 1024, (y + v * h) / 1024)
        return f

    def loft(self, rings, side, cap0=None, cap1=None, smooth=False):
        """rings = 同じ数の点の輪。side(i, k, pts) → (cell, uvs) か cell。両はしを閉じる。smooth = 横の面をなめらかに見せる（丸い物）"""
        self.shell()
        n = len(rings[0])
        for i in range(len(rings) - 1):
            for k in range(n):
                q = [rings[i][k], rings[i][(k + 1) % n], rings[i + 1][(k + 1) % n], rings[i + 1][k]]
                s = side(i, k, q) if callable(side) else side
                cell, uvs = s if isinstance(s, tuple) else (s, None)
                self.poly(q, cell, uvs).smooth = smooth
        self.poly(list(reversed(rings[0])), cap0 if cap0 is not None else (side if not callable(side) else None))
        self.poly(rings[-1], cap1 if cap1 is not None else (side if not callable(side) else None))

    def box(self, x0, x1, y0, y1, z0, z1, cell, faces=None):
        """faces = {"-y": cell, "+y": …} で面ごとに置き場所を変える"""
        self.shell()
        faces = faces or {}
        P = lambda i, j, k: ((x0, x1)[i], (y0, y1)[j], (z0, z1)[k])
        for key, q in (("-y", [P(0, 0, 0), P(1, 0, 0), P(1, 0, 1), P(0, 0, 1)]), ("+y", [P(1, 1, 0), P(0, 1, 0), P(0, 1, 1), P(1, 1, 1)]),
                       ("-x", [P(0, 1, 0), P(0, 0, 0), P(0, 0, 1), P(0, 1, 1)]), ("+x", [P(1, 0, 0), P(1, 1, 0), P(1, 1, 1), P(1, 0, 1)]),
                       ("-z", [P(0, 1, 0), P(1, 1, 0), P(1, 0, 0), P(0, 0, 0)]), ("+z", [P(0, 0, 1), P(1, 0, 1), P(1, 1, 1), P(0, 1, 1)])):
            self.poly(q, faces.get(key, cell))

    def bar(self, a, b, w, cell, d=None):
        """a → b の四角い棒（はば w・あつさ d）"""
        self.shell()
        a, b = Vector(a), Vector(b)
        t = (b - a).normalized()
        s = t.cross(Vector((0, 0, 1)) if abs(t.z) < 0.95 else Vector((1, 0, 0))).normalized()
        u = t.cross(s).normalized()
        s, u = s * (w / 2), u * ((d if d else w) / 2)
        q0 = [tuple(a + k) for k in (s + u, -s + u, -s - u, s - u)]
        q1 = [tuple(b + k) for k in (s + u, -s + u, -s - u, s - u)]
        for k in range(4):
            self.poly([q0[k], q0[(k + 1) % 4], q1[(k + 1) % 4], q1[k]], cell)
        self.poly(list(reversed(q0)), cell)
        self.poly(q1, cell)

    def wheel(self, x0, x1, y, z, r, n=8, side="rubber", cap="wheel"):
        """x の向きの円柱（タイヤ）。両はしの丸い面にホイールの絵"""
        a0 = 1.5 * math.pi + math.pi / n  # 下の辺が平ら（z - r·cos(π/n)）
        ring = lambda x: [(x, y + r * math.cos(a0 + 2 * math.pi * k / n), z + r * math.sin(a0 + 2 * math.pi * k / n)) for k in range(n)]
        self.loft([ring(x0), ring(x1)], side, cap, cap, smooth=True)

    def done(self):
        for faces in self.shells:
            bmesh.ops.recalc_face_normals(self.bm, faces=[f for f in faces if f.is_valid])
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        ob = bpy.data.objects.new(self.name, me)
        scene.collection.objects.link(ob)
        return ob


def check_solid(ob):
    """つながった形ごとに、閉じていること・面の向きがそろっていること・外を向いていることを確かめる（だめなら止める）"""
    b = bmesh.new()
    b.from_mesh(ob.data)
    bmesh.ops.triangulate(b, faces=b.faces[:])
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


# ---------------------------------------------------------------- 車 ----------------------------------------------------------------
# 3 種類（どれも 1.4 × 2.6・ふつうの乗用車の形。特定の車種はまねない）:
#   car_a = 小さなハッチバック（高さ 1.2）・car_b = セダン（低く、うしろにトランク・高さ 1.1）・car_c = ミニバン（背が高い箱・高さ 1.45）
# 本体（画像つき）= タイヤ・前と後ろの明かり・あみ・バンパー・ナンバー・ミラー。_Paint = 車体と屋根と柱。_Window = ガラス（車体の中から少し外へ）
CAR_HW = 0.67      # 車体の半分のはば（1.34。ミラーを入れて 1.46 以下）
CAR_L = 1.26       # 車体の長さの半分（バンパーとナンバーを入れて 2.6）
WHEEL_R, AXLE = 0.25, 0.85

CARS = {
    # lower = 車体の輪の (y, 下の z, 上の z, 半分のはば)。glass = ガラスの (y, 上の z)。ガラスの下は belt
    "car_a": {"lower": [(-1.30, 0.24, 0.50, 0.60), (-1.22, 0.17, 0.62, 0.66), (-0.55, 0.16, 0.70, 0.67), (1.12, 0.16, 0.72, 0.67), (1.30, 0.22, 0.70, 0.62)],
              "belt": 0.68, "glass": [(-0.62, 0.70), (-0.12, 1.16), (1.02, 1.17), (1.24, 0.92)], "top": (0.50, 0.60)},
    "car_b": {"lower": [(-1.30, 0.24, 0.48, 0.60), (-1.22, 0.17, 0.58, 0.66), (-0.45, 0.16, 0.64, 0.67), (0.80, 0.16, 0.66, 0.67), (1.30, 0.22, 0.64, 0.62)],
              "belt": 0.62, "glass": [(-0.48, 0.64), (-0.02, 1.06), (0.46, 1.06), (0.84, 0.70)], "top": (0.50, 0.60)},
    "car_c": {"lower": [(-1.30, 0.24, 0.56, 0.62), (-1.22, 0.17, 0.66, 0.66), (-0.92, 0.16, 0.72, 0.67), (1.20, 0.16, 0.74, 0.67), (1.30, 0.20, 0.72, 0.64)],
              "belt": 0.72, "glass": [(-1.00, 0.74), (-0.58, 1.40), (1.18, 1.41), (1.27, 1.30)], "top": (0.56, 0.63)},
}


def make_car(name):
    spec = CARS[name]
    paint, body, glass = Mesh("veh_" + name + "_Paint"), Mesh("veh_" + name), Mesh("veh_" + name + "_Window")
    # 車体: 8 点の輪（下の面・すそ・横・肩）を前から後ろへ
    rings = []
    for y, zb, zt, hw in spec["lower"]:
        y *= CAR_L / 1.30  # 表は ±1.30 で書いた。バンパーの分だけちぢめる
        rings.append([(-hw * 0.86, y, zb), (hw * 0.86, y, zb), (hw, y, zb + 0.10), (hw, y, zt - 0.10), (hw * 0.93, y, zt), (-hw * 0.93, y, zt), (-hw, y, zt - 0.10), (-hw, y, zb + 0.10)])
    paint.loft(rings, None)
    belt = spec["belt"]
    hb, ht = spec["top"][1], spec["top"][0]
    g = [(y * CAR_L / 1.30, z) for y, z in spec["glass"]]
    roof_z = max(z for _, z in g)
    # ガラス: 台形の輪（下 = 車体の中・上 = 屋根）。屋根の高さに着かない所（前とうしろのはし）は、坂のガラス
    grings = []
    for y, zt in g:
        k = (zt - belt) / max(roof_z - belt, 1e-6)  # 上へ行くほど、はばをせまく
        w_top = hb + (ht - hb) * k
        grings.append([(-hb, y, belt - 0.03), (hb, y, belt - 0.03), (w_top, y, zt), (-w_top, y, zt)])
    glass.loft(grings, None)
    # 屋根: ガラスの上を、少し大きな板でかぶせる（ガラスの上の面は板の中）
    flat = [y for y, z in g if z >= roof_z - 0.02]
    ry0, ry1 = min(flat) - 0.03, max(flat) + 0.03
    paint.box(-ht - 0.025, ht + 0.025, ry0, ry1, roof_z - 0.012, roof_z + 0.035, None)
    # 柱: ガラスの角の線の上（半分が外に出る）。前（A）・まん中（B）・うしろ（C）
    yb = (ry0 + ry1) / 2 - 0.05
    for sx in (-1, 1):
        a0, a1 = g[0], g[1]
        paint.bar((sx * hb, a0[0], belt), (sx * ht, a1[0], roof_z), 0.06, None)
        c0, c1 = g[-2], g[-1]
        paint.bar((sx * ht, c0[0], roof_z), (sx * hb, c1[0] + 0.02, max(c1[1], belt + 0.02)), 0.07, None)
        paint.bar((sx * hb, yb, belt - 0.01), (sx * ht, yb, roof_z), 0.05, None)
    # タイヤ: 1 本の軸に左右のタイヤ（両はしの丸い面がホイール）
    for y in (-AXLE, AXLE):
        body.wheel(-0.66, 0.66, y, WHEEL_R * math.cos(math.pi / 8), WHEEL_R)  # 平らな所が z = 0
    fy0, by1 = spec["lower"][0], spec["lower"][-1]
    # 前: 明かりの帯（両はしに反射板）・あみ・バンパー・ナンバー
    zf = fy0[2]  # 前の面の上
    body.box(-0.56, 0.56, -CAR_L - 0.015, -CAR_L + 0.06, zf - 0.15, zf - 0.03, "black", {"-y": "headlamp"})  # 両はしの明かりと、まん中のあみ
    body.box(-0.64, 0.64, -CAR_L - 0.03, -CAR_L + 0.10, 0.17, 0.30, "black")
    body.box(-0.15, 0.15, -CAR_L - 0.045, -CAR_L, 0.19, 0.28, "black", {"-y": "plate"})
    # うしろ: 赤い明かりの帯・バンパー・ナンバー
    zr = by1[2]
    body.box(-0.58, 0.58, CAR_L - 0.06, CAR_L + 0.015, zr - 0.17, zr - 0.07, "black", {"+y": "taillamp"})
    body.box(-0.62, 0.62, CAR_L - 0.10, CAR_L + 0.03, 0.17, 0.30, "black")
    body.box(-0.15, 0.15, CAR_L, CAR_L + 0.04, 0.32, 0.41, "black", {"+y": "plate"})
    # ミラー（はばは 1.46 まで）
    my = g[0][0] + 0.12
    for sx in (-1, 1):
        body.box(sx * 0.62 if sx > 0 else -0.73, 0.73 if sx > 0 else -0.62, my, my + 0.08, belt + 0.02, belt + 0.12, "black")
    return [body.done(), paint.done(), glass.done()]


# ---------------------------------------------------------------- バス ----------------------------------------------------------------
# 路線バス（低い床・前と中の 2 つの扉は左がわ = Blender の +X・屋根のエアコン・前の大きな窓・行き先の表示）。
# 色は白とオリジナルの赤い波（bus_side）。会社の名前・マーク・帯の形はまねない。_Paint はなし（色は画像）
BUS_HW, BUS_L, BUS_Z0, BUS_Z1 = 0.85, 2.13, 0.14, 2.02  # 長さの半分は、バンパー・ミラーを入れて 2.2
BUS_WIN = (1.10, 1.78)        # 横の窓の下と上
BUS_DOORS = ((-1.98, -1.50), (0.02, 0.60))  # 前の扉（前輪より前）・中の扉（y の範囲）
BUS_AXLES = (-1.20, 1.45)


def make_bus():
    body, glass = Mesh("veh_bus"), Mesh("veh_bus_Window")
    hw, z0, z1 = BUS_HW, BUS_Z0, BUS_Z1
    # 車体: 10 点の輪（屋根の角は丸く）。前の顔は少しだけ後ろへたおす
    def ring(y, top, lean=0.0):
        r = 0.16
        pts = [(-hw + 0.04, y, z0), (hw - 0.04, y, z0), (hw, y, z0 + 0.06), (hw, y + lean * 0.5, top - r)]
        pts += [(hw - r * 0.3, y + lean * 0.8, top - r * 0.3), (hw - r, y + lean, top)]
        pts += [(-hw + r, y + lean, top), (-hw + r * 0.3, y + lean * 0.8, top - r * 0.3), (-hw, y + lean * 0.5, top - r), (-hw, y, z0 + 0.06)]
        return pts

    rings = [ring(-BUS_L, z1, 0.06), ring(-BUS_L + 0.12, z1), ring(BUS_L - 0.10, z1), ring(BUS_L, z1 - 0.02, -0.04)]
    ys = [-BUS_L, BUS_L]

    def side(i, k, q):
        nx = q[1][0] - q[0][0]
        c = [sum(p[j] for p in q) / 4 for j in range(3)]
        if abs(c[0]) > hw - 0.02 and min(p[2] for p in q) < z1 - 0.2:  # 横の面: 前（-Y）から後ろへ 1 枚の絵
            return ("bus_side", [((p[1] - ys[0]) / (ys[1] - ys[0]), (p[2] - z0) / (z1 - 0.16 - z0)) for p in q])
        if c[2] > z1 - 0.2:
            return "roof"
        return "white"

    body.loft(rings, side, "white", "white")
    # 前の顔: 赤い帯（下）・行き先の表示・明かり・バンパー・ナンバー
    fy = -BUS_L
    body.box(-hw + 0.02, hw - 0.02, fy - 0.03, fy + 0.10, z0 + 0.10, 0.52, "red")
    body.box(-0.62, 0.62, fy - 0.035, fy + 0.10, 1.80, 1.96, "black", {"-y": "sign"})
    for sx in (-1, 1):
        body.box(sx * 0.48 - 0.16, sx * 0.48 + 0.16, fy - 0.045, fy + 0.05, 0.56, 0.68, "black", {"-y": "headlamp"})
    body.box(-hw, hw, fy - 0.06, fy + 0.12, 0.16, 0.34, "black")
    body.box(-0.16, 0.16, fy - 0.075, fy - 0.03, 0.20, 0.30, "black", {"-y": "plate"})
    # うしろ: 赤い明かり 2 つ・バンパー・ナンバー・エンジンのあみ
    ry = BUS_L
    body.box(-hw + 0.04, hw - 0.04, ry - 0.06, ry + 0.035, 0.58, 0.74, "black", {"+y": "taillamp"})  # 両はしが赤い明かり
    body.box(-0.40, 0.40, ry - 0.06, ry + 0.035, 0.80, 1.04, "black", {"+y": "grille"})
    body.box(-hw, hw, ry - 0.10, ry + 0.06, 0.16, 0.34, "black")
    body.box(-0.16, 0.16, ry, ry + 0.045, 0.40, 0.50, "black", {"+y": "plate"})
    # 横: 行き先の表示（左がわ = +X・前の扉のうしろ）・扉（こい色のガラス）
    body.box(hw - 0.05, hw + 0.035, -1.40, -0.60, 1.82, 1.94, "black", {"+x": "sign"})
    for a, b in BUS_DOORS:
        body.box(hw - 0.05, hw + 0.03, a, b, z0 + 0.06, 1.86, "glass_dark")
        body.box(hw - 0.05, hw + 0.04, (a + b) / 2 - 0.012, (a + b) / 2 + 0.012, z0 + 0.06, 1.86, "black")  # 2 枚の扉のさかい
    # 屋根のエアコン
    body.box(-0.50, 0.50, -0.30, 1.10, z1 - 0.02, z1 + 0.16, "roof", {"+z": "grille"})
    # ミラー（前へのびる腕と鏡。はばは 1.7 + 0.1 まで）
    for sx in (-1, 1):
        body.bar((sx * (hw - 0.05), fy + 0.14, 1.70), (sx * (hw + 0.02), fy - 0.03, 1.66), 0.04, "black")
        body.box(sx * (hw + 0.02) - 0.025, sx * (hw + 0.02) + 0.025, fy - 0.07, fy + 0.0, 1.30, 1.66, "black")
    # タイヤ（10 角）
    for y in BUS_AXLES:
        body.wheel(-hw + 0.06, hw - 0.06, y, 0.30 * math.cos(math.pi / 10), 0.30, n=10)
    # ガラス（_Window）: 前の大きな窓・うしろの窓・横の窓（扉の所はあける）。車体の面から 0.012 外
    glass.box(-hw + 0.06, hw - 0.06, fy - 0.025, fy + 0.10, 0.74, 1.76, None)
    glass.box(-hw + 0.12, hw - 0.12, ry - 0.06, ry + 0.012, 1.18, 1.76, None)
    out = 0.012
    spans = {1: [(-1.42, -0.06), (0.66, 1.96)], -1: [(-1.94, 1.96)]}
    for sx, segs in spans.items():
        for a, b in segs:
            glass.box(min(sx * (hw - 0.04), sx * (hw + out)), max(sx * (hw - 0.04), sx * (hw + out)), a, b, BUS_WIN[0], BUS_WIN[1], None)
            # 窓の柱（白・ガラスより外）
            n = max(1, round((b - a) / 0.62))
            for k in range(1, n):
                yk = a + (b - a) * k / n
                body.box(min(sx * (hw - 0.02), sx * (hw + out + 0.012)), max(sx * (hw - 0.02), sx * (hw + out + 0.012)), yk - 0.03, yk + 0.03, BUS_WIN[0] - 0.01, BUS_WIN[1] + 0.01, "white")
    return [body.done(), glass.done()]


# ---------------------------------------------------------------- 飛行機 ----------------------------------------------------------------
# ふつうの 2 つのエンジンの旅客機（長さ 20・つばさ 18・胴体の太さ 2.3）。特定の会社の塗り・マーク・字なし。
# 本体 = 胴体・つばさ・水平のしっぽ・エンジン・脚。_Paint = たてのしっぽ（2 機で色がちがう）。_Window = 前の窓と横の窓の列
PL_L, PL_SPAN, PL_R = 20.0, 18.0, 1.15
PL_GROUND = -1.7


def fuselage_rings(n=12):
    # (y, 半径の倍率, 中心の z)。前（-Y）がとがり、うしろはしっぽへ上がる
    prof = [(-10.0, 0.06, -0.18), (-9.75, 0.36, -0.12), (-9.3, 0.62, -0.06), (-8.5, 0.85, -0.02), (-7.3, 0.98, 0.0), (-5.6, 1.0, 0.0),
            (4.2, 1.0, 0.0), (6.4, 0.86, 0.18), (8.2, 0.58, 0.42), (9.4, 0.34, 0.6), (10.0, 0.14, 0.66)]
    rings = []
    for y, s, zc in prof:
        r = PL_R * s
        rings.append([(r * math.cos(2 * math.pi * k / n + math.pi / 2), y, zc + r * 1.04 * math.sin(2 * math.pi * k / n + math.pi / 2)) for k in range(n)])
    return prof, rings


def make_plane():
    body, paint, glass = Mesh("veh_plane"), Mesh("veh_plane_Paint"), Mesh("veh_plane_Window")
    prof, rings = fuselage_rings()
    # 胴体: 前のはしの小さな輪から。前の 2 つは、こい色のレドーム（鼻）
    body.loft(rings, lambda i, k, q: "plane_skin", "white", "white", smooth=True)

    # つばさ（低い位置・後ろへ 25 度・上へ 5 度）。6 点の断面を根元と先で
    def wing(sx, root_y, root_z, half, c0, c1, t0, t1, sweep, dih, cell):
        def sec(x, yle, z, c, t):
            return [(x, yle, z), (x, yle + 0.12 * c, z + t * 0.5), (x, yle + 0.55 * c, z + t * 0.38), (x, yle + c, z), (x, yle + 0.55 * c, z - t * 0.22), (x, yle + 0.12 * c, z - t * 0.3)]
        tip_x = sx * half
        r0 = sec(sx * 0.4, root_y, root_z, c0, t0)
        r1 = sec(tip_x, root_y + (half - 0.4) * math.tan(math.radians(sweep)), root_z + (half - 0.4) * math.tan(math.radians(dih)), c1, t1)
        body.loft([r0, r1] if sx > 0 else [r1, r0], cell)
        return r1

    for sx in (-1, 1):
        tip = wing(sx, -1.2, -0.62, PL_SPAN / 2 - 0.12, 3.6, 1.0, 0.34, 0.10, 25, 5, "wing")
        # つばさの先の小さな立った羽（ウイングレット）
        tx, ty, tz = tip[0]
        body.bar((tx, ty + 0.55, tz), (tx + sx * 0.1, ty + 0.95, tz + 0.75), 0.1, "wing", 0.4)
        # 水平のしっぽ
        wing(sx, 7.0, 0.55, 3.6, 2.0, 0.8, 0.18, 0.06, 30, 6, "wing")
        # エンジン（つばさの下・前）。10 角の筒を 4 つの輪で。前は入口の絵
        ex, ey, ez = sx * 3.3, -2.9, -0.98
        er = [(0.0, 0.58), (0.25, 0.64), (1.7, 0.6), (2.6, 0.36)]
        erings = [[(ex + r * math.cos(2 * math.pi * k / 10), ey + y, ez + r * math.sin(2 * math.pi * k / 10)) for k in range(10)] for y, r in er]
        body.loft(erings, "engine", "intake", "metal", smooth=True)
        # エンジンをつばさにつなぐ柱
        body.box(ex - 0.08, ex + 0.08, ey + 0.6, ey + 2.4, ez + 0.5, -0.7 + abs(ex) * math.tan(math.radians(5)), "white")
    # たてのしっぽ（_Paint）: 後ろへたおれた 4 角の板（あつさ 0.24〜0.08）
    root, tip = (6.0, 9.6, 0.9), (8.5, 9.95, 4.6)
    def fin_sec(y0, y1, z, t):
        return [(0, y0, z), (t / 2, y0 + (y1 - y0) * 0.3, z), (0, y1, z), (-t / 2, y0 + (y1 - y0) * 0.3, z)]
    paint.loft([fin_sec(root[0], root[1], root[2], 0.28), fin_sec(tip[0], tip[1], tip[2], 0.1)], None)
    # 脚（前 1 本・つばさの下 2 本）と車輪。地面は胴体のまん中から 1.7 下
    wr = 0.26
    for x, y, top in ((0.0, -7.4, -0.95), (-1.25, 0.3, -0.85), (1.25, 0.3, -0.85)):
        body.bar((x, y, top), (x, y, PL_GROUND + wr), 0.12, "metal")
        w = 0.14 if x == 0 else 0.22
        body.wheel(x - w, x + w, y, PL_GROUND + wr * math.cos(math.pi / 8), wr)
    # 窓（_Window）: 前の窓は、鼻の 3 つ目と 4 つ目の輪のあいだの、上半分の細い帯（4 まい・まん中の柱でわける）。
    # 胴体の面から 0.03 外・0.06 内の、閉じた板。横の窓は扉の所で 3 つに分けた列
    def surf(t, deg, off):
        y = prof[2][0] + (prof[3][0] - prof[2][0]) * t
        r = PL_R * (prof[2][1] + (prof[3][1] - prof[2][1]) * t)
        zc = prof[2][2] + (prof[3][2] - prof[2][2]) * t
        a = math.radians(deg)
        return ((r + off) * math.cos(a), y, zc + (r + off) * 1.04 * math.sin(a))

    for d0, d1 in ((24, 52), (56, 88), (92, 124), (128, 156)):
        glass.shell()
        quad = lambda off: [surf(0.35, d0, off), surf(0.35, d1, off), surf(0.85, d1, off), surf(0.85, d0, off)]
        out, inn = quad(0.03), quad(-0.06)
        glass.poly(out)
        glass.poly(list(reversed(inn)))
        for k in range(4):
            glass.poly([inn[k], inn[(k + 1) % 4], out[(k + 1) % 4], out[k]])
    for sx in (-1, 1):
        x = sx * (PL_R * math.cos(math.radians(28)) + 0.01)
        z = PL_R * 1.04 * math.sin(math.radians(28))
        for a, b in ((-6.9, -2.6), (-2.0, 3.0), (3.5, 5.6)):
            glass.box(min(x, x - sx * 0.12), max(x, x - sx * 0.12), a, b, z - 0.08, z + 0.08, None)
    return [body.done(), paint.done(), glass.done()]


# =====================================================================================
# 作る・確かめる・書き出す
# =====================================================================================
LIMITS = {"car_a": 350, "car_b": 350, "car_c": 350, "bus": 600, "plane": 1000}  # 計画 7 章の上限（1 台の 3 つのメッシュの合計）
SIZES = {"car_a": (1.4, 2.6), "car_b": (1.4, 2.6), "car_c": (1.4, 2.6), "bus": (1.7, 4.4), "plane": (18.0, 20.0)}  # 横はば × 長さ
BUILD = {"car_a": lambda: make_car("car_a"), "car_b": lambda: make_car("car_b"), "car_c": lambda: make_car("car_c"), "bus": make_bus, "plane": make_plane}

made = {}
for key, fn in BUILD.items():
    obs = fn()
    facts = {}
    tri = 0
    for ob in obs:
        facts[ob.name] = check_solid(ob)
        ob.data.calc_loop_triangles()
        n = len(ob.data.loop_triangles)
        tri += n
        lo = [min(v.co[k] for v in ob.data.vertices) for k in range(3)]
        hi = [max(v.co[k] for v in ob.data.vertices) for k in range(3)]
        c = [(lo[k] + hi[k]) / 2 for k in range(3)]
        facts[ob.name].update({
            "triangles": n, "min": [round(v, 3) for v in lo], "max": [round(v, 3) for v in hi],
            "size_blender_xyz": [round(hi[k] - lo[k], 3) for k in range(3)],
            # Roblox は読みこんだメッシュを四角のまん中に置くので、基準点 = 乗り物の基準点（Blender の 0,0,0）にするための PivotOffset。
            # Blender (x, y, z) → Roblox (x, z, -y)（正面 -Y → +Z）
            "pivot_offset_roblox": [round(-c[0], 3), round(-c[2], 3), round(c[1], 3)],
        })
    allv = [v.co for ob in obs for v in ob.data.vertices]
    wid = max(abs(v.x) for v in allv) * 2
    length = max(v.y for v in allv) - min(v.y for v in allv)
    print("VEHICLE", key, "tri", tri, "limit", LIMITS[key], "width %.3f length %.3f height %.3f..%.3f" % (wid, length, min(v.z for v in allv), max(v.z for v in allv)))
    assert tri <= LIMITS[key], key + " の三角形が上限をこえた"
    sw, sl = SIZES[key]
    assert abs(length - sl) < 0.06, key + " の長さが約束とちがう"
    assert wid <= sw + 0.21, key + " のはばが約束より大きい"
    made[key] = {"objects": obs, "triangles": tri, "width": round(wid, 3), "length": round(length, 3),
                 "height": [round(min(v.z for v in allv), 3), round(max(v.z for v in allv), 3)], "meshes": facts}

if WHAT == "check":  # PR #192 の Codex P2: mesh は書き出しまで進む。確かめるだけのときは check
    print("SHAPES OK", {k: v["triangles"] for k, v in made.items()})
    sys.exit(0)

MESH_OUT = os.path.join(OUT, "meshes")
os.makedirs(MESH_OUT, exist_ok=True)
plain = bpy.data.materials.new("vehicle")  # 書き出しのあいだは画像なし（画像の場所が FBX に入らないように）
flat = bpy.data.materials.new("vehicle_flat")
for key, info in made.items():
    for ob in info["objects"]:
        ob.data.materials.append(plain if ob.name == "veh_" + key else flat)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in info["objects"]:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = info["objects"][0]
    path = os.path.join(MESH_OUT, "veh_road_%s.fbx" % key)
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_tspace=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
    raw = open(path, "rb").read()
    for bad in (b"/root", b"/home", b"/tmp", b"C:\\", b".png"):
        assert bad not in raw, "FBX に場所の字が入った: %r" % bad
    info["fbx"] = os.path.basename(path)
    info["fbx_sha256"] = sha(path)

# 書き出した FBX を読み直して、三角形を数える
for key, info in made.items():
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(MESH_OUT, info["fbx"]))
    new = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    cnt = 0
    for o in new:
        o.data.calc_loop_triangles()
        cnt += len(o.data.loop_triangles)
    info["fbx_reread_triangles"] = cnt
    info["fbx_objects"] = sorted(o.name.split(".")[0] for o in new)
    assert cnt == info["triangles"], key + " の FBX の三角形の数がちがう"
    for o in new:
        bpy.data.objects.remove(o)

REPORT["vehicles"] = {k: {kk: vv for kk, vv in v.items() if kk != "objects"} for k, v in made.items()}
json.dump(REPORT, open(os.path.join(OUT, "vehicle_kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("REPORT written")
if not SIZE or WHAT != "all" or os.environ.get("NO_RENDER"):
    sys.exit(0)

# =====================================================================================
# 確かめる絵（作り直す前 = 今の箱・後 = 新しい部品）。書き出した後なので、画像をつないでよい
# =====================================================================================
nt = plain.node_tree if plain.use_nodes else None
plain.use_nodes = True
nt = plain.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
imgs = {k: bpy.data.images.load(p) for k, p in TEX.items()}
for k in ("normal", "roughness", "metalness"):
    imgs[k].colorspace_settings.name = "Non-Color"


def tex(kind):
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = imgs[kind]
    return t.outputs["Color"]


nt.links.new(tex("color"), bsdf.inputs["Base Color"])
nt.links.new(tex("roughness"), bsdf.inputs["Roughness"])
nt.links.new(tex("metalness"), bsdf.inputs["Metallic"])
nm = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(tex("normal"), nm.inputs["Color"])
nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])


def color_mat(name, rgb, rough=0.4, metal=0.0, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in rgb) + (1.0,)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


GLASS = color_mat("glass", (58, 70, 86), 0.1, 0.2)  # TownTraffic の GLASS_DAY
CAR_COLORS = [(220, 80, 70), (70, 130, 200), (250, 250, 250), (240, 190, 70), (90, 170, 120), (60, 62, 70), (230, 120, 160)]
TAILS = [(60, 124, 204), (214, 70, 60)]


def place(obs, loc, rz=0.0, paint=None):
    """書き出した形をコピーして、絵のための場所に置く"""
    out = []
    for ob in obs:
        c = ob.copy()
        c.data = ob.data.copy()
        c.data.materials.clear()
        if ob.name.endswith("_Window"):
            c.data.materials.append(GLASS)
        elif ob.name.endswith("_Paint"):
            c.data.materials.append(color_mat("p", paint or (220, 80, 70), 0.3))
        else:
            c.data.materials.append(plain)
        c.location, c.rotation_euler = loc, (0, 0, rz)
        c.hide_render = False
        scene.collection.objects.link(c)
        out.append(c)
    return out


def boxes(kind, loc, color=None):
    """作り直す前: 今の TownTraffic.luau の箱の車。乗り物の (X, Y, Z)（-Z が前）→ 部品と同じ Blender の向き (-X, Z, Y)（-Y が前・左 = +X）"""
    def bx(size, off, rgb, rough=0.5, cyl=False, ball=False, mat=None):
        sx, sy, sz = size
        ox, oy, oz = off
        if cyl:
            bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=sy / 2, depth=sx, location=(loc[0] - ox, loc[1] + oz, loc[2] + oy), rotation=(0, math.pi / 2, 0))
        elif ball:
            bpy.ops.mesh.primitive_uv_sphere_add(radius=sx / 2, location=(loc[0] - ox, loc[1] + oz, loc[2] + oy))
        else:
            bpy.ops.mesh.primitive_cube_add(size=1, location=(loc[0] - ox, loc[1] + oz, loc[2] + oy))
            bpy.context.object.scale = (sx, sz, sy)
        bpy.context.object.data.materials.append(mat or color_mat("b", rgb, rough))

    dark = (34, 34, 38)
    if kind.startswith("car"):
        c = color
        bx((1.4, 0.55, 2.6), (0, 0.5, 0), c)
        bx((1.26, 0.5, 1.4), (0, 1.0, 0.15), tuple(v + (255 - v) * 0.25 for v in c))
        bx((1.46, 0.5, 0.5), (0, 0.3, -0.85), dark, cyl=True)
        bx((1.46, 0.5, 0.5), (0, 0.3, 0.85), dark, cyl=True)
    elif kind == "bus":
        iv, red = (246, 242, 228), (200, 30, 40)
        bx((1.7, 1.65, 4.4), (0, 1.175, 0), iv)
        bx((1.72, 0.32, 4.42), (0, 0.55, 0), red)
        bx((1.72, 0.07, 4.42), (0, 0.84, 0), red)
        bx((1.72, 0.55, 3.7), (0, 1.5, 0.25), (58, 70, 86), mat=GLASS)
        bx((1.5, 1.0, 0.06), (0, 1.32, -2.21), (58, 70, 86), mat=GLASS)
        bx((1.2, 0.2, 0.06), (0, 1.88, -2.215), (255, 92, 0))
        bx((0.06, 1.25, 0.5), (-0.865, 0.98, -1.86), dark)
        bx((0.06, 1.25, 0.6), (-0.865, 0.98, 0.25), dark)
        bx((1.1, 0.2, 1.4), (0, 2.1, 0.4), (214, 216, 218))
        bx((1.68, 0.22, 0.12), (0, 0.46, -2.2), dark)
        bx((1.76, 0.6, 0.6), (0, 0.3, -1.2), dark, cyl=True)
        bx((1.76, 0.6, 0.6), (0, 0.3, 1.45), dark, cyl=True)
    else:
        w = (250, 250, 250)
        bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=1.2, depth=17.4, location=loc, rotation=(math.pi / 2, 0, 0))
        bpy.context.object.data.materials.append(color_mat("b", w))
        bx((2.4, 2.4, 2.4), (0, 0, -8.7), w, ball=True)
        bx((18, 0.3, 3.6), (0, -0.4, 0.4), (240, 242, 246))
        bx((7.2, 0.22, 2.0), (0, 0.5, 8.6), (240, 242, 246))
        bpy.ops.mesh.primitive_cube_add(size=1, location=(loc[0], loc[1] + 8.4, loc[2] + 2.4), rotation=(math.radians(-18), 0, 0))
        bpy.context.object.scale = (0.28, 2.8, 3.2)
        bpy.context.object.data.materials.append(color_mat("t", color))
        for x in (-4.2, 4.2):
            bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.5, depth=2.6, location=(loc[0] + x, loc[1] - 0.6, loc[2] - 1.0), rotation=(math.pi / 2, 0, 0))
            bpy.context.object.data.materials.append(color_mat("e", (196, 200, 208)))


def ground(x0, x1, y0, y1, z, rgb):
    bpy.ops.mesh.primitive_plane_add(size=1, location=((x0 + x1) / 2, (y0 + y1) / 2, z))
    bpy.context.object.scale = (x1 - x0, y1 - y0, 1)
    bpy.context.object.data.materials.append(color_mat("g", rgb, 0.9))


for o in list(scene.collection.objects):
    o.hide_render = True  # 書き出した元の形は、絵に出さない（コピーを置く）
ground(-80, 80, -80, 80, 0, (96, 98, 100))  # 道
ground(-80, 80, 3.2, 80, 0.02, (150, 150, 146))  # 歩道
world = bpy.data.worlds.new("W")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.74, 0.9, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
sun = bpy.data.lights.new("Sun", "SUN")
sun.energy, sun.angle, sun.color = 3.6, math.radians(1.5), (1.0, 0.95, 0.86)
so = bpy.data.objects.new("Sun", sun)
so.rotation_euler = (math.radians(50), 0, math.radians(-40))
scene.collection.objects.link(so)
cam = bpy.data.cameras.new("C")
co = bpy.data.objects.new("C", cam)
scene.collection.objects.link(co)
scene.camera = co
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = int(os.environ.get("SAMPLES", "48"))
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "AgX"
child = color_mat("kid", (214, 64, 56))

# 置く: 前（作り直す前）を x < 0、後を x > 0。正面（-Y）をカメラに向けて、ななめに
for i, k in enumerate(("car_a", "car_b", "car_c")):
    col = CAR_COLORS[i]
    boxes(k, (-9.0 + i * 2.2, 0, 0), col)
    place(made[k]["objects"], (2.0 + i * 2.2, 0, 0), 0, col)
boxes("bus", (-11.2, 0, 0))
place(made["bus"]["objects"], (9.0, 0, 0))
boxes("plane", (-14, 30, 1.7), TAILS[0])
place(made["plane"]["objects"], (14, 30, 1.7), 0, TAILS[0])
# 大きさの目安: 5 studs の子（PC のスレッドの絵と同じ形）
for x in (-4.0, 12.5):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, -2.0, 1.5))
    bpy.context.object.scale = (1.0, 0.5, 3.0)
    bpy.context.object.data.materials.append(child)


def shot(fn, loc, look, fov, size=(1400, 860)):
    scene.render.resolution_x, scene.render.resolution_y = size
    cam.angle = math.radians(fov)
    co.location = loc
    co.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, fn)
    bpy.ops.render.render(write_still=True, scene=scene.name)
    print("saved", fn)


SHOTS = [
    ("cars_before_near.png", (-9.5, -6.5, 2.6), (-6.8, 0, 0.6), 46), ("cars_after_near.png", (1.5, -6.5, 2.6), (4.2, 0, 0.6), 46),
    ("cars_after_rear.png", (7.5, 5.8, 2.4), (4.2, 0, 0.6), 46),
    ("bus_before_near.png", (-14.5, -6.0, 3.0), (-11.2, 0, 1.0), 48), ("bus_after_near.png", (12.3, -6.0, 3.0), (9.0, 0, 1.0), 48),
    ("bus_after_left_rear.png", (13.5, 5.0, 2.6), (9.0, 0, 1.0), 50),
    ("plane_before_near.png", (-27, 14, 7.5), (-14, 30, 1.7), 50), ("plane_after_near.png", (1, 14, 7.5), (14, 30, 1.7), 50),
    ("plane_after_rear.png", (26, 44, 6), (14, 30, 2.4), 50),
    ("all_far.png", (0, -42, 26), (0, 10, 0), 50),
]
only = os.environ.get("SHOTS")
for fn, loc, look, fov in SHOTS:
    if only and not any(s in fn for s in only.split(",")):
        continue
    shot(fn, loc, look, fov)
