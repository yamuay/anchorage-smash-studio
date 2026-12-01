"""TOWN-025: 1/13 の新しい街の車 3 種類・バス・飛行機の部品と、乗り物の画像の組 vehicle（TOWN-024 の電車も使う）。
docs/proposals/TOWN_REPLACE_2026-12-01.md の 7 章（乗り物のメッシュの約束・重さと画像の上限）。

使い方（街の .blend は使わない・保存しない・アップロードしない。アップロードと組みこみは TOWN-019 の PC のスレッド）:
    blender --background --factory-startup --python assets/blender/town13_vehicle_kit.py -- <出力フォルダ> [size] [what]
    （クラウドでは pip の bpy でも同じ: python -c "import bpy, runpy, sys; sys.argv=['x','--','out']; runpy.run_path('assets/blender/town13_vehicle_kit.py')"）
    size = 画像の大きさ（ふつう 1024。0 なら画像を作らない）。what = all（ふつう）/ tex（画像だけ）/ mesh（形だけ）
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

