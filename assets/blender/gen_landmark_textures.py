"""TOWN-007 段階 4: 街の目立つ物（港のタワー・屋台）の質感の画像を、計算で描く（写真・外の素材・ロゴ・文字なし）。

使い方: python assets/blender/gen_landmark_textures.py
  → assets/textures/town/LandmarksV4/color.png・normal.png・roughness.png（1024×512）

区画は assets/design/landmark_atlas.json（build_fukuoka_town.py と共有）:
  lattice = 赤い鉄骨の格子（すじかい）／planks = 木の板／canvas = 屋根の赤い布／noren = のれん（あい色・白い帯。文字なし）
  windows = 展望台の窓の列／panel = 白い板のつなぎ目／lantern = ちょうちんの紙（横の骨）／stonebase = 石の土台
  brocade_red・brocade_purple・brocade_blue = 山笠のにしきの布（金のひし形のもよう。実物の図がらではない）／wave = 波のもよう（青海波）
  kawara = 瓦（丸い瓦のすじと段）／temple_wall = 寺の壁（こい朱の柱と梁・明るい朱の板・格子の戸。横に 2 面ぶん）
  その上の 1 段 = 無地の色見本 32 色（16px・質感を貼らない面は、ここの 1 点を指す）
v2（2026-11-25）: 色見本を 32px に・にしきと波を足した。v3: 色見本を 16px に・瓦と寺の壁を足した。
v4（2026-11-30・TOWN-014）: 右へ 512px ひろげて、titan = ドームの茶色い金属の屋根／domewall = ドームの壁（上に細い窓の列）／
  balcony = ドームの正面の 3 階の窓／fins = 商業施設のたての細い板／mallglass = くもりガラス（中は見えない）／mallwall = 商業施設の壁／
  deckside = デッキの横の面（駐車場のすき間）と、色見本 palette2 を足した
前からある区画の絵は前の版と同じ（乱数の順番を変えないよう、新しい絵はあとで描く）
色は画像に焼いてある（Roblox の SurfaceAppearance は頂点カラーを使わないため）。同じ乱数の種なので、何度実行しても同じ絵になる。
"""
import json
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.abspath(__file__))
LAYOUT = json.load(open(os.path.normpath(os.path.join(ROOT, "..", "design", "landmark_atlas.json")), encoding="utf-8"))
S = LAYOUT["size"]
W = LAYOUT.get("width", S)  # v4 から横だけ 1024
OUT = os.path.normpath(os.path.join(ROOT, "..", "textures", "town", "LandmarksV4"))
rng = np.random.default_rng(20261126)

COL = np.zeros((S, W, 3))
HGT = np.zeros((S, W))
RGH = np.full((S, W), 0.7)


def blur(a, radius):
    lo, hi = float(a.min()), float(a.max())
    if hi - lo < 1e-9:
        return a
    img = Image.fromarray(((a - lo) / (hi - lo) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius))
    return np.asarray(img).astype(np.float64) / 255.0 * (hi - lo) + lo


def grain(h, w, radius=0.8):
    g = blur(rng.random((h, w)), radius)
    return (g - g.mean()) / max(1e-6, g.std())


def mask(h, w, draw_fn, radius=0.8):
    """PIL で白黒の形を描いて、0〜1 の配列にする（少しぼかして、ぎざぎざを消す）"""
    img = Image.new("L", (w, h), 0)
    draw_fn(ImageDraw.Draw(img))
    return blur(np.asarray(img).astype(np.float64) / 255.0, radius)


def put(name, col, hgt, rough):
    x0, y0, x1, y1 = LAYOUT["regions"][name]
    COL[y0:y1, x0:x1] = col
    HGT[y0:y1, x0:x1] = hgt
    RGH[y0:y1, x0:x1] = rough


def size(name):
    x0, y0, x1, y1 = LAYOUT["regions"][name]
    return y1 - y0, x1 - x0


def rgbmix(a, b, t):
    return np.asarray(a, dtype=np.float64) * (1 - t[..., None]) + np.asarray(b, dtype=np.float64) * t[..., None]


def lattice():
    """赤い鉄骨。左右のはし = 柱（となりの面とつながる）・上下とまん中 = 横の梁・その間に、すじかい（×）が 2 段"""
    h, w = size("lattice")
    def draw(d):
        d.rectangle([0, 0, 15, h], fill=255)
        d.rectangle([w - 16, 0, w, h], fill=255)
        for y in (0, h // 2 - 7, h - 13):
            d.rectangle([0, y, w, y + 13], fill=255)
        for y0, y1 in ((6, h // 2), (h // 2, h - 6)):
            d.line([(8, y0), (w - 8, y1)], fill=255, width=11)
            d.line([(w - 8, y0), (8, y1)], fill=255, width=11)
    steel = mask(h, w, draw, 0.9)
    g = grain(h, w)
    col = rgbmix((70, 22, 20), (206, 62, 50), steel) + g[..., None] * 2.0
    # ボルトの点（柱と梁の交わる所）
    def bolts(d):
        for x in (8, w - 8):
            for y in (7, h // 2, h - 7):
                d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=255)
    b = mask(h, w, bolts, 0.6)
    col = col + b[..., None] * 26.0
    put("lattice", col, steel * 1.0 + b * 0.3 + g * 0.01, 0.42 + (1 - steel) * 0.4 + g * 0.02)


def planks():
    """木の板（横に 4 枚）。木目のすじ・板のすき間・くぎの点"""
    h, w = size("planks")
    yy, xx = np.mgrid[0:h, 0:w]
    row = h // 4
    gap = np.exp(-(((yy % row) - 0.0) / 1.6) ** 2) + np.exp(-(((yy % row) - row) / 1.6) ** 2)
    streak = blur(np.repeat(rng.random((h, 1)), w, axis=1) + rng.random((h, w)) * 0.35, 0.0)
    img = Image.fromarray((np.clip(streak / streak.max(), 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(1)).resize((w, h))
    streak = np.asarray(img).astype(np.float64) / 255.0
    streak = np.asarray(Image.fromarray((streak * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.7))).astype(np.float64) / 255.0
    # 横に長くのばす（木目）
    wide = np.asarray(Image.fromarray((streak * 255).astype(np.uint8)).resize((w // 8, h)).resize((w, h), Image.BICUBIC)).astype(np.float64) / 255.0
    tone = np.repeat(rng.random((4, 1)) * 0.5 + 0.75, row, axis=0)[:h]  # 板ごとの色のちがい
    base = np.asarray((176, 130, 88), dtype=np.float64)
    col = base[None, None, :] * (tone[..., None] * (0.82 + 0.3 * wide[..., None]))
    col -= gap[..., None] * 70.0
    def nails(d):
        for r in range(4):
            for x in (10, w // 2, w - 10):
                y = r * row + row // 2
                d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=255)
    n = mask(h, w, nails, 0.5)
    col -= n[..., None] * 60.0
    put("planks", col, -gap * 0.8 + wide * 0.12 - n * 0.2, 0.72 + gap * 0.15 - n * 0.3)


def cloth(name, base, band=None):
    """布（織り目・ゆるいしわ）。band = (上からの割合 0〜1 の範囲, 色) で、横の帯を入れる"""
    h, w = size(name)
    yy, xx = np.mgrid[0:h, 0:w]
    weave = (np.sin(xx * np.pi * 2 / 3.0) * 0.5 + np.sin(yy * np.pi * 2 / 3.0) * 0.5)
    fold = np.sin(xx / w * np.pi * 2 * 3 + 0.6) * 0.5 + 0.5  # 縦のしわ（3 本）
    g = grain(h, w)
    col = np.ones((h, w, 3)) * np.asarray(base, dtype=np.float64)
    if band:
        (t0, t1), bc = band
        t = np.clip(1 - np.abs((yy / h - (t0 + t1) / 2) / ((t1 - t0) / 2)) ** 6, 0, 1)
        col = rgbmix(base, bc, t)
    col = col * (0.9 + 0.1 * fold[..., None]) + weave[..., None] * 3.0 + g[..., None] * 2.0
    hem = np.exp(-((yy - (h - 5)) / 2.0) ** 2)  # すその折り返し
    col -= hem[..., None] * 22.0
    put(name, col, fold * 0.5 + weave * 0.05 - hem * 0.2, 0.82 + weave * 0.02)


def windows():
    """展望台の窓（4 枚ならび）。白い枠・あい色のガラス・うつりこみのななめの明るい帯"""
    h, w = size("windows")
    yy, xx = np.mgrid[0:h, 0:w]
    pane = w // 4
    frame = ((xx % pane < 4) | (xx % pane >= pane - 4) | (yy < 6) | (yy >= h - 6)).astype(np.float64)
    frame = blur(frame, 0.7)
    glare = np.clip(np.sin(((xx % pane) + yy * 0.8) / pane * np.pi * 2) * 0.5, 0, 1)
    glass = np.asarray((46, 86, 132), dtype=np.float64)[None, None, :] * (0.8 + 0.5 * glare[..., None])
    col = glass * (1 - frame[..., None]) + np.asarray((246, 242, 236))[None, None, :] * frame[..., None]
    put("windows", col, frame * 0.6, 0.12 + frame * 0.45)


def panel():
    """白い板（つなぎ目のみぞ・びょうの点）"""
    h, w = size("panel")
    yy, xx = np.mgrid[0:h, 0:w]
    seam = np.exp(-(((xx % 64) - 32) / 1.3) ** 2)
    g = grain(h, w)
    def rivets(d):
        for x in range(0, w, 64):
            for y in (10, h - 10):
                d.ellipse([x + 22, y - 2, x + 26, y + 2], fill=255)
                d.ellipse([x + 38, y - 2, x + 42, y + 2], fill=255)
    r = mask(h, w, rivets, 0.5)
    col = np.ones((h, w, 3)) * np.asarray((246, 242, 236)) + g[..., None] * 1.5 - seam[..., None] * 60.0 - r[..., None] * 30.0
    put("panel", col, -seam * 0.7 + r * 0.4, 0.5 + seam * 0.3)


def lantern():
    """ちょうちん（赤い紙・横の骨 9 本・上下の黒い輪）。左右がつながる"""
    h, w = size("lantern")
    yy, xx = np.mgrid[0:h, 0:w]
    t = yy / h
    rib = np.cos(t * np.pi * 2 * 9) * 0.5 + 0.5  # 1 = 骨の間のふくらみ
    glow = 1 - np.abs(t - 0.5) * 1.1  # まん中が明るい（中の灯り）
    g = grain(h, w)
    col = np.ones((h, w, 3)) * np.asarray((232, 60, 44)) * (0.72 + 0.4 * glow[..., None])
    col += (rib[..., None] - 0.5) * 26.0 + g[..., None] * 2.0
    cap = ((yy < 12) | (yy >= h - 12)).astype(np.float64)
    cap = blur(cap, 0.7)
    col = col * (1 - cap[..., None]) + np.asarray((38, 36, 40))[None, None, :] * cap[..., None]
    put("lantern", col, rib * 0.6 * (1 - cap) + cap * 0.7, 0.78 - cap * 0.3)


def stonebase():
    """石の土台（4 段・半分ずらして積む）。左右がつながる"""
    h, w = size("stonebase")
    yy, xx = np.mgrid[0:h, 0:w]
    rh, bw = h // 4, w // 2
    r = yy // rh
    xs = (xx + (r % 2) * (bw // 2)) % bw
    joint = np.maximum(np.exp(-((yy % rh) / 1.6) ** 2), np.exp(-(xs / 1.6) ** 2))
    tone = rng.random((4, 4)) * 0.16 + 0.92
    block = tone[np.clip(r, 0, 3), ((xx + (r % 2) * (bw // 2)) // bw) % 2 + (r % 2) * 2]
    g = grain(h, w, 1.2)
    col = np.ones((h, w, 3)) * np.asarray((188, 184, 174)) * block[..., None] + g[..., None] * 5.0 - joint[..., None] * 70.0
    put("stonebase", col, -joint * 0.9 + g * 0.06, 0.86)


def brocade(name, base):
    """にしきの布（地の色に、金のひし形のこうしと小さな花の点）。自分で作った一般のもよう"""
    h, w = size(name)
    yy, xx = np.mgrid[0:h, 0:w]
    cell = 32.0
    u, v = (xx + yy) / cell, (xx - yy) / cell
    line = np.maximum(np.exp(-(((u % 1.0) - 0.5) / 0.07) ** 2), np.exp(-(((v % 1.0) - 0.5) / 0.07) ** 2))
    dot = np.exp(-((((u % 1.0) - 0.0 + 0.5) % 1.0 - 0.5) ** 2 + (((v % 1.0) + 0.5) % 1.0 - 0.5) ** 2) / 0.012)
    gold = np.clip(line + dot, 0, 1)
    weave = np.sin(xx * np.pi * 2 / 3.0) * 0.5 + np.sin(yy * np.pi * 2 / 3.0) * 0.5
    g = grain(h, w)
    col = rgbmix(base, (232, 190, 84), gold) + weave[..., None] * 3.0 + g[..., None] * 2.0
    put(name, col, gold * 0.5 + weave * 0.04, 0.8 - gold * 0.4)


def wave():
    """波のもよう（青海波）。白い地に、青い半円のうろこ"""
    h, w = size("wave")
    yy, xx = np.mgrid[0:h, 0:w]
    r0 = 16.0
    out = np.zeros((h, w))
    for row in range(-1, int(h / (r0 / 2)) + 2):
        cy = row * (r0 / 2) + r0
        for k in range(-1, int(w / (2 * r0)) + 2):
            cx = k * 2 * r0 + (r0 if row % 2 else 0)
            d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
            inside = (d < r0) & (yy <= cy)
            rings = (np.sin(d / r0 * np.pi * 3) > 0.2) & inside
            out = np.where(inside, rings.astype(np.float64), out)
    out = blur(out, 0.7)
    col = rgbmix((246, 244, 238), (60, 120, 196), out)
    put("wave", col, out * 0.3, 0.7)


def kawara():
    """瓦。たての丸い瓦のすじ（8px ごと）と、横の段（12px ごと）のかげ。こい灰色"""
    h, w = size("kawara")
    yy, xx = np.mgrid[0:h, 0:w]
    ridge = np.cos(((xx % 8) / 8.0 - 0.5) * np.pi) ** 2  # 丸い瓦のふくらみ
    row = (yy % 12) / 12.0
    step = np.clip(1 - row * 1.6, 0, 1)  # 段の下ほど、かげ
    g = grain(h, w)
    tone = 0.85 + 0.15 * ridge - 0.25 * step
    col = np.ones((h, w, 3)) * np.asarray((84, 82, 90)) * tone[..., None] + g[..., None] * 2.0
    put("kawara", col, ridge * 0.6 - step * 0.5 + g * 0.02, 0.55 - ridge * 0.15)


def temple_wall():
    """寺の壁（1 面 = 横 128 × たて 48 を 2 つ）。こい朱の柱と梁・明るい朱の板・まん中に、こい茶の格子の戸"""
    h, w = size("temple_wall")
    face = w // 2
    yy, xx = np.mgrid[0:h, 0:w]
    fx = xx % face
    post = ((fx < 7) | (fx >= face - 7)).astype(np.float64)
    beam = ((yy < 6) | (yy >= h - 5)).astype(np.float64)
    door = ((fx >= face * 0.34) & (fx < face * 0.66) & (yy >= 8) & (yy < h - 5)).astype(np.float64)
    lattice = door * (((fx - int(face * 0.34)) % 5 < 1.5) | ((yy - 8) % 6 < 1.5)).astype(np.float64)
    frame = np.clip(post + beam, 0, 1)
    g = grain(h, w)
    # 板は明るい朱・柱と梁はこい朱（前の塔の赤い見た目に合わせた。白い板だと、遠くから白い塔に見えた＝Blender で確認）
    col = np.ones((h, w, 3)) * np.asarray((210, 74, 60))
    col = rgbmix(col, (156, 44, 38), blur(frame, 0.6))
    col = rgbmix(col, (74, 46, 34), blur(door, 0.6))
    col = rgbmix(col, (40, 26, 20), blur(lattice, 0.4))
    col = col + g[..., None] * 2.0
    put("temple_wall", col, frame * 0.5 - door * 0.4 + lattice * 0.2, 0.75 - frame * 0.15)


def palette():
    x0, y0, x1, y1 = LAYOUT["palette_rect"]
    cell = LAYOUT["palette_cell"]
    per_row = (x1 - x0) // cell
    for i, c in enumerate(LAYOUT["palette"]):
        r, k = divmod(i, per_row)
        ys, xs = slice(y0 + r * cell, y0 + (r + 1) * cell), slice(x0 + k * cell, x0 + (k + 1) * cell)
        COL[ys, xs] = np.asarray(c, dtype=np.float64)
        HGT[ys, xs] = 0.0
        RGH[ys, xs] = 0.3 if i in (7, 13) else 0.7  # 金属の色だけ、つやを強く


def titan():
    """ドームの屋根（茶色い金属の板）。たての立ち上がりのつなぎ目・横のつなぎ目・板ごとの少しの色のちがい"""
    h, w = size("titan")
    yy, xx = np.mgrid[0:h, 0:w]
    cw, ch = 32, 64
    tone = rng.random((h // ch, w // cw)) * 0.16 + 0.92
    t = np.repeat(np.repeat(tone, ch, axis=0), cw, axis=1)
    dx = np.minimum(xx % cw, cw - xx % cw)
    dy = np.minimum(yy % ch, ch - yy % ch)
    rib, joint = np.exp(-(dx / 1.5) ** 2), np.exp(-(dy / 1.1) ** 2)
    g = grain(h, w)
    col = np.asarray((142, 104, 84), dtype=np.float64)[None, None, :] * t[..., None] + g[..., None] * 2.0
    col = col + rib[..., None] * 24.0 - joint[..., None] * 24.0
    put("titan", col, rib * 0.8 - joint * 0.4 + g * 0.01, 0.4 + joint * 0.2 + g * 0.02)


def domewall():
    """ドームの壁（うす茶の大きな板）。上のほうに、太めの細長い窓が 8 本ならぶ（遠くからは 1 本の帯に見える）"""
    h, w = size("domewall")
    yy, xx = np.mgrid[0:h, 0:w]
    dx = np.minimum(xx % 32, 32 - xx % 32)
    joint = np.maximum(np.exp(-(dx / 0.9) ** 2), np.exp(-(np.minimum(abs(yy - 56), abs(yy - 92)) / 0.9) ** 2))
    def slits(d):
        for k in range(8):
            x = 16 + k * 32
            d.rectangle([x - 8, 12, x + 7, 42], fill=255)
    sl = mask(h, w, slits, 0.7)
    g = grain(h, w)
    col = np.ones((h, w, 3)) * np.asarray((171, 147, 125)) + g[..., None] * 2.5 - joint[..., None] * 26.0
    col = col * (1 - sl[..., None]) + np.asarray((46, 40, 38)) * sl[..., None]
    put("domewall", col, -joint * 0.4 - sl * 0.9, 0.78 - sl * 0.3)


def balcony():
    """ドームの正面の窓（横 8・たて 3 階）。うすい色のわくと、こい青のガラス"""
    h, w = size("balcony")
    yy, xx = np.mgrid[0:h, 0:w]
    fh = h / 3.0
    px, py = xx % 32, (yy % fh)
    frame = ((px < 3) | (px >= 29) | (py < 5) | (py > fh - 5)).astype(np.float64)
    bar = (abs(px - 16) < 1.2).astype(np.float64)
    frame = blur(np.maximum(frame, bar * 0.8), 0.6)
    glare = np.clip(np.sin((px + yy * 0.7) / 32 * np.pi * 2) * 0.5, 0, 1)
    glass = np.asarray((58, 80, 102), dtype=np.float64)[None, None, :] * (0.85 + 0.45 * glare[..., None])
    col = glass * (1 - frame[..., None]) + np.asarray((227, 219, 205))[None, None, :] * frame[..., None]
    put("balcony", col, frame * 0.6, 0.15 + frame * 0.5)


def fins():
    """商業施設の正面の、たての細い板（銀色）と、そのうしろの暗いすき間。1 枚 16px（細かすぎるとスマホでちらつく）"""
    h, w = size("fins")
    yy, xx = np.mgrid[0:h, 0:w]
    px = xx % 16
    fin = blur((px < 9).astype(np.float64), 0.8)
    side = blur(((px >= 7) & (px < 9)).astype(np.float64), 0.6)
    g = grain(h, w)
    col = rgbmix((104, 108, 114), (206, 210, 216), fin) - side[..., None] * 34.0 + g[..., None] * 1.5
    put("fins", col, fin * 0.9, 0.62 - fin * 0.22)


def mallglass():
    """商業施設の 1 階と 2 階のくもりガラス。中は見えない・戸や取っ手は無い（入れると思わせない）"""
    h, w = size("mallglass")
    yy, xx = np.mgrid[0:h, 0:w]
    frame = blur(((xx % 64 < 4) | (xx % 64 >= 60) | (yy < 7) | (yy >= h - 9)).astype(np.float64), 0.7)
    grad = yy / h
    glass = rgbmix((168, 196, 208), (126, 158, 176), grad)
    col = glass * (1 - frame[..., None]) + np.asarray((92, 94, 98))[None, None, :] * frame[..., None]
    put("mallglass", col, frame * 0.5, 0.22 + frame * 0.35)


def mallwall():
    """商業施設の壁（明るい灰色がかったベージュの横長の板）"""
    h, w = size("mallwall")
    yy, xx = np.mgrid[0:h, 0:w]
    row = 16
    dy = np.minimum(yy % row, row - yy % row)
    off = ((yy // row) % 2) * 32
    dx = np.minimum((xx + off) % 64, 64 - (xx + off) % 64)
    joint = np.maximum(np.exp(-(dy / 0.8) ** 2), np.exp(-(dx / 0.8) ** 2) * 0.7)
    g = grain(h, w)
    col = np.ones((h, w, 3)) * np.asarray((208, 202, 190)) + g[..., None] * 2.0 - joint[..., None] * 30.0
    put("mallwall", col, -joint * 0.5, 0.75 + g * 0.02)


def deckside():
    """デッキの横の面（コンクリート・駐車場の暗い横長のすき間）"""
    h, w = size("deckside")
    def gaps(d):
        for k in range(4):
            x = k * 64
            d.rectangle([x + 6, 20, x + 57, 30], fill=255)
            d.rectangle([x + 6, 38, x + 57, 48], fill=255)
    gp = mask(h, w, gaps, 0.7)
    g = grain(h, w)
    col = (np.ones((h, w, 3)) * np.asarray((177, 171, 161)) + g[..., None] * 3.0) * (1 - gp[..., None]) + np.asarray((62, 60, 60)) * gp[..., None]
    put("deckside", col, -gp * 0.9 + g * 0.02, 0.85)


def palette2():
    x0, y0, _, _ = LAYOUT["palette2_rect"]
    cell = LAYOUT["palette_cell"]
    for i, c in enumerate(LAYOUT["palette2"]):
        COL[y0:y0 + cell, x0 + i * cell:x0 + (i + 1) * cell] = np.asarray(c, dtype=np.float64)
        RGH[y0:y0 + cell, x0 + i * cell:x0 + (i + 1) * cell] = 0.4 if i in (5, 6) else 0.75


def main():
    os.makedirs(OUT, exist_ok=True)
    lattice()
    planks()
    cloth("canvas", (206, 70, 60))
    cloth("noren", (44, 62, 118), band=((0.18, 0.34), (236, 232, 222)))
    windows()
    panel()
    lantern()
    stonebase()
    palette()
    brocade("brocade_red", (198, 52, 44))
    brocade("brocade_purple", (112, 66, 156))
    brocade("brocade_blue", (48, 96, 176))
    wave()
    kawara()
    temple_wall()
    # v4（右の半分。前の絵の乱数の順番を変えないよう、あとで描く）
    titan()
    domewall()
    balcony()
    fins()
    mallglass()
    mallwall()
    deckside()
    palette2()
    Image.fromarray(np.clip(COL, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "color.png"))
    # 区画ごとに、かたむきを出す（となりの区画の高さをまたがない）
    gx, gy = np.zeros((S, W)), np.zeros((S, W))
    for (x0, y0, x1, y1) in LAYOUT["regions"].values():
        dgy, dgx = np.gradient(blur(HGT[y0:y1, x0:x1], 0.6))
        gx[y0:y1, x0:x1], gy[y0:y1, x0:x1] = dgx * 4.0, dgy * 4.0
    nx, ny, nz = -gx, gy, np.ones_like(gx)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    nrm = np.stack([nx / ln * 0.5 + 0.5, ny / ln * 0.5 + 0.5, nz / ln * 0.5 + 0.5], axis=-1)
    Image.fromarray(np.clip(nrm * 255, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "normal.png"))
    Image.fromarray((np.clip(RGH, 0.05, 1) * 255).astype(np.uint8)).convert("RGB").save(os.path.join(OUT, "roughness.png"))
    print("wrote", OUT, [os.path.getsize(os.path.join(OUT, f)) for f in ("color.png", "normal.png", "roughness.png")])


if __name__ == "__main__":
    main()
