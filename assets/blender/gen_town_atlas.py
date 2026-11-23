"""TOWN-003: 福岡の街の質感の画像（アトラス）を作る。1024×1024 に 256×256 の絵を 16 枚（4×4）並べる。

すべてこのスクリプトで描く（写真の取りこみ・ロゴ・文字・実物の看板なし）。同じ乱数の種なので、何度実行しても同じ画像になる。
使い方: python assets/blender/gen_town_atlas.py  → assets/textures/town/town_atlas.png

絵の番号（左上から右へ・上から下へ）。Blender 側（fukuoka_town_lib.py の TILE）と同じ番号を使う:
  0 ガラスのビル（青みのガラスと細い桟）      1 マンション（白い壁・窓・ベランダの線）
  2 店の 1 階（ガラスとシャッター）           3 れんが
  4 石垣（大きな石）                         5 瓦（なみの形の列）
  6 黒い格子とガラス（天神の新しい大きなビル）   7 白いしっくいの壁と木の柱（古い町なみ）
  8 アスファルト                             9 歩道のしき石
 10 芝                                      11 砂
 12 コンクリート                            13 細い縦の桟の鏡のようなガラス（天神の新しいオフィス）
 14 木の葉                                  15 屋上（砂利と継ぎ目）
色のついた絵（0・3・4・5・8・10・11・13・14）はそのままの色。白っぽい絵（1・2・6・7・9・12・15）は、
メッシュの頂点カラーで色をつける（頂点カラー × 画像）。
"""
import os
import random

import numpy as np
from PIL import Image, ImageFilter

T = 256  # 1 枚の大きさ
N = 4  # 4×4 枚
ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(ROOT, "..", "textures", "town", "town_atlas.png"))

rng = np.random.default_rng(2026)
rnd = random.Random(2026)


def noise(scale=1.0, octaves=3):
    """なめらかな雑音（0〜1）。小さな乱数を拡大して重ねる。端がつながるように、引きのばす前に端をそろえる"""
    out = np.zeros((T, T))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        n = max(2, int(4 * (2 ** o) * scale))
        small = rng.random((n, n))
        img = Image.fromarray((small * 255).astype(np.uint8)).resize((T, T), Image.BICUBIC)
        out += np.asarray(img, dtype=float) / 255.0 * amp
        total += amp
        amp *= 0.5
    return out / total


def rgb(c):
    return np.array(c, dtype=float)


def fill(c):
    return np.ones((T, T, 3)) * rgb(c)


def shade(img, n, k):
    """img の明るさを雑音 n で ±k 変える"""
    return img * (1 + (n[..., None] - 0.5) * 2 * k)


def rect(img, x0, y0, x1, y1, c):
    img[max(0, y0):min(T, y1), max(0, x0):min(T, x1)] = rgb(c)


def tile_glass():
    img = fill((120, 165, 205))
    grad = np.linspace(1.12, 0.86, T)[:, None, None]  # 上が明るい（空の写りこみ）
    img = img * grad
    img = shade(img, noise(0.6), 0.06)
    for x in range(0, T, 32):
        rect(img, x, 0, x + 3, T, (215, 225, 232))  # 縦の桟
    for y in range(0, T, 64):
        rect(img, 0, y, T, y + 5, (200, 210, 218))  # 階の帯
    return img


def tile_apartment():
    img = fill((238, 236, 230))
    img = shade(img, noise(1.5), 0.04)
    for fy in range(2):
        y0 = fy * 128
        for wx in range(2):
            x0 = wx * 128
            rect(img, x0 + 18, y0 + 26, x0 + 110, y0 + 92, (70, 96, 128))  # 窓
            rect(img, x0 + 18, y0 + 26, x0 + 110, y0 + 34, (54, 72, 96))  # 窓の上の影
            rect(img, x0 + 62, y0 + 26, x0 + 66, y0 + 92, (210, 214, 218))  # 窓の桟
        rect(img, 0, y0 + 96, T, y0 + 104, (205, 203, 198))  # ベランダの手すり
        rect(img, 0, y0 + 104, T, y0 + 108, (160, 158, 154))  # ベランダの影
    return img


def tile_shop():
    img = fill((232, 230, 226))
    rect(img, 0, 0, T, 40, (215, 212, 206))  # 上の帯（文字は入れない）
    rect(img, 10, 60, 120, 246, (96, 128, 158))  # ショーウィンドー
    rect(img, 10, 60, 120, 70, (70, 92, 116))
    rect(img, 136, 60, 246, 246, (176, 178, 180))  # シャッター
    for y in range(66, 246, 8):
        rect(img, 136, y, 246, y + 2, (150, 152, 154))
    rect(img, 0, 246, T, T, (150, 148, 144))  # 足もと
    return shade(img, noise(2), 0.03)


def tile_brick():
    img = fill((206, 200, 190))  # 目地
    rows = 16
    h = T // rows
    for r in range(rows):
        off = 0 if r % 2 == 0 else 16
        for x in range(-32 + off, T, 32):
            c = rgb((176, 86, 66)) * rnd.uniform(0.85, 1.12)
            rect(img, x + 2, r * h + 2, x + 30, r * h + h - 1, c)
    return shade(img, noise(3), 0.05)


def tile_stone():
    img = fill((120, 118, 112))  # 目地
    y = 0
    while y < T:
        h = rnd.randint(36, 60)
        x = -rnd.randint(0, 40)
        while x < T:
            w = rnd.randint(44, 84)
            c = rgb((156, 154, 146)) * rnd.uniform(0.82, 1.12)
            rect(img, x + 3, y + 3, x + w - 2, min(T, y + h - 2), c)
            x += w
        y += h
    img = shade(img, noise(4), 0.1)
    return img


def tile_kawara():
    img = np.zeros((T, T, 3))
    base = rgb((84, 86, 94))
    for y in range(T):
        for_row = (y % 32) / 32.0
        k = 0.7 + 0.45 * np.sin(np.pi * for_row)  # 列ごとの丸み
        img[y, :, :] = base * k
    xs = np.arange(T)
    wave = 0.85 + 0.2 * np.abs(np.sin(xs / 16.0 * np.pi))  # なみ（瓦の山と谷）
    img *= wave[None, :, None]
    return shade(img, noise(2), 0.05)


def tile_wood():
    img = fill((196, 156, 110))
    n = noise(0.5)
    stripes = np.sin((np.arange(T)[None, :] + n * 40) / 3.0) * 0.06
    img = img * (1 + stripes[..., None])
    for x in range(0, T, 32):
        rect(img, x, 0, x + 2, T, (140, 104, 70))  # 板の継ぎ目
    return img


def tile_plaster():
    img = fill((246, 242, 232))
    img = shade(img, noise(1), 0.03)
    rect(img, 0, 0, 14, T, (110, 80, 58))  # 柱
    rect(img, T - 14, 0, T, T, (110, 80, 58))
    rect(img, 0, 0, T, 12, (110, 80, 58))  # 梁
    rect(img, 0, 176, T, 188, (110, 80, 58))
    rect(img, 14, 188, T - 14, T, (150, 112, 80))  # 腰板
    for x in range(14, T - 14, 20):
        rect(img, x, 188, x + 2, T, (120, 88, 62))
    return img


def tile_asphalt():
    img = fill((108, 112, 120))
    grain = rng.random((T, T))
    img = img * (0.9 + 0.2 * grain[..., None])
    img = shade(img, noise(2), 0.05)
    return img


def tile_paving():
    img = fill((170, 166, 158))  # 目地
    for y in range(0, T, 32):
        off = 0 if (y // 32) % 2 == 0 else 32
        for x in range(-64 + off, T, 64):
            c = rgb((214, 208, 196)) * rnd.uniform(0.92, 1.06)
            rect(img, x + 2, y + 2, x + 62, y + 30, c)
    return shade(img, noise(3), 0.04)


def tile_grass():
    img = fill((112, 168, 86))
    img = shade(img, noise(2, 4), 0.18)
    blades = rng.random((T, T)) > 0.93
    img[blades] = img[blades] * 1.18
    return img


def tile_sand():
    img = fill((232, 214, 164))
    img = shade(img, noise(2, 4), 0.08)
    grain = rng.random((T, T))
    return img * (0.95 + 0.1 * grain[..., None])


def tile_concrete():
    img = fill((206, 204, 198))
    img = shade(img, noise(1.5, 4), 0.07)
    for x in range(0, T, 128):
        rect(img, x, 0, x + 2, T, (176, 174, 168))  # 型わくの継ぎ目
    for y in range(0, T, 64):
        rect(img, 0, y, T, y + 2, (182, 180, 174))
    return img


def tile_dark_grid():
    """黒い太い格子（縦横の枠）と、空を写す少し暗いガラス。格子の幅を少し変えて、規則的すぎないようにする"""
    img = fill((96, 118, 140))
    grad = np.linspace(1.15, 0.8, T)[:, None, None]
    img = img * grad
    img = shade(img, noise(0.8), 0.08)
    frame = (40, 42, 48)
    xs = [0, 30, 64, 92, 128, 160, 192, 222]
    for i, x in enumerate(xs):
        w = 7 if i % 2 == 0 else 4
        rect(img, x, 0, x + w, T, frame)
    for y in range(0, T, 64):
        rect(img, 0, y, T, y + 9, frame)  # 階の太い帯
        rect(img, 0, y + 9, T, y + 12, (70, 74, 82))
    return img


def tile_mirror_glass():
    """細い縦の桟（明るい銀）と、空と雲を写す明るい青のガラス（天神ビジネスセンター風）"""
    img = fill((150, 190, 222))
    yy = np.linspace(0, 1, T)[:, None]
    sky = 1.12 - 0.3 * yy
    img = img * sky[..., None]
    clouds = noise(0.7, 4)
    img = img + (clouds[..., None] - 0.5) * 70
    for x in range(0, T, 16):
        rect(img, x, 0, x + 2, T, (226, 232, 238))
    for y in range(0, T, 64):
        rect(img, 0, y, T, y + 3, (210, 218, 226))
    return img


def tile_vermilion():
    img = fill((206, 64, 50))
    n = noise(0.6)
    stripes = np.sin((np.arange(T)[:, None] + n * 30) / 4.0) * 0.04
    return img * (1 + stripes[..., None])


def tile_leaves():
    img = fill((86, 150, 82))
    img = shade(img, noise(3, 4), 0.25)
    spots = rng.random((T, T))
    img[spots > 0.9] *= 1.2
    img[spots < 0.08] *= 0.75
    return img


def tile_rooftop():
    img = fill((186, 186, 184))
    grain = rng.random((T, T))
    img = img * (0.88 + 0.24 * grain[..., None])
    for x in range(0, T, 64):
        rect(img, x, 0, x + 3, T, (150, 150, 150))
    return img


TILES = [
    tile_glass, tile_apartment, tile_shop, tile_brick,
    tile_stone, tile_kawara, tile_dark_grid, tile_plaster,
    tile_asphalt, tile_paving, tile_grass, tile_sand,
    tile_concrete, tile_mirror_glass, tile_leaves, tile_rooftop,
]


def main():
    atlas = np.zeros((T * N, T * N, 3))
    for i, fn in enumerate(TILES):
        tile = np.clip(fn(), 0, 255)
        r, c = divmod(i, N)
        atlas[r * T:(r + 1) * T, c * T:(c + 1) * T] = tile
    img = Image.fromarray(atlas.astype(np.uint8), "RGB").filter(ImageFilter.SMOOTH)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    img.save(OUT, optimize=True)
    print(OUT, os.path.getsize(OUT))


if __name__ == "__main__":
    main()
