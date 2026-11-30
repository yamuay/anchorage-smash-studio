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
import math
import os
import random

import numpy as np
from PIL import Image

T = 256  # 1 枚の大きさ
N = 4  # 4×4 枚
ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.environ.get("TOWN_ATLAS_OUT") or os.path.normpath(os.path.join(ROOT, "..", "textures", "town", "town_atlas.png"))

rng = np.random.default_rng(2026)
rnd = random.Random(2026)


def wrap_blur(a, sigma):
    """端がつながったままぼかす（ガウス・FFT）。絵は横にも縦にもくり返してならぶので、ふちに線が出ないようにする"""
    f = np.fft.fftfreq(T)
    k = np.exp(-2 * (np.pi * sigma) ** 2 * (f[None, :] ** 2 + f[:, None] ** 2))
    if a.ndim == 3:
        return np.stack([wrap_blur(a[..., i], sigma) for i in range(a.shape[2])], axis=2)
    return np.real(np.fft.ifft2(np.fft.fft2(a) * k))


def noise(scale=1.0, octaves=3):
    """なめらかな雑音（0〜1・端がつながる）。ぼかした乱数を、細かさを変えて重ねる"""
    out = np.zeros((T, T))
    amp = 1.0
    for o in range(octaves):
        n = wrap_blur(rng.random((T, T)), 26.0 / scale / (2 ** o))
        n = (n - n.mean()) / (n.std() + 1e-9)
        out += n * amp
        amp *= 0.5
    out = out / (out.std() + 1e-9)
    return np.clip(0.5 + out * 0.18, 0, 1)


def grain(img, k=0.03, sigma=0.7):
    """塗料や紙のつぶ（ごく細かい・つや消しに見せる）"""
    n = wrap_blur(rng.random((T, T)), sigma)
    n = (n - n.mean()) / (n.std() + 1e-9)
    return img * (1 + n[..., None] * k)


def model_finish(img, ink=0.55, edge=0.35, sigma=2.6, g=0.018):
    """模型の仕上げ（MINIATURE_PROMPT のしるし 1〜3）: すきまの墨入れ（暗い線のまわりを暗く）と、
    角のドライブラシ（明るい形のふちを明るく）。明るさの細かい差を、暗い側と明るい側で別の強さで強める"""
    img = np.clip(img, 0, 255)
    lum = img.mean(axis=2)
    d = (lum - wrap_blur(lum, sigma)) / 255.0
    k = np.where(d < 0, d * ink * 2, d * edge * 2)
    halo = wrap_blur(np.minimum(d, 0), sigma * 1.6)  # 墨が、線の外へ少しにじむ
    img = img * (1 + k + halo * ink * 2)[..., None]
    return grain(img, g)


def rgb(c):
    return np.array(c, dtype=float)


def fill(c):
    return np.ones((T, T, 3)) * rgb(c)


def shade(img, n, k):
    """img の明るさを雑音 n で ±k 変える"""
    return img * (1 + (n[..., None] - 0.5) * 2 * k)


def rect(img, x0, y0, x1, y1, c):
    img[max(0, y0):min(T, y1), max(0, x0):min(T, x1)] = rgb(c)


def window_pane(img, x0, y0, x1, y1, c):
    """模型の窓（透明な板の向こうが暗い）: 上ほど暗く、ななめの弱い光のすじを 1 本"""
    h, w = y1 - y0, x1 - x0
    yy, xx = np.mgrid[0:h, 0:w]
    k = 0.82 + 0.26 * (yy / max(1, h))
    k = k + 0.12 * np.exp(-(((xx + yy * 0.6) - w * 0.75) / max(2.0, w * 0.16)) ** 2)
    img[y0:y1, x0:x1] = rgb(c) * k[..., None]


def tile_glass():
    img = fill((206, 208, 204))  # 桟と階の帯（つや消しの明るい灰色）
    for r in range(4):
        tone = (1.04, 0.97, 1.0, 0.94)[r]
        for c in range(8):
            k = tone * rnd.uniform(0.95, 1.05)
            window_pane(img, c * 32 + 3, r * 64 + 8, c * 32 + 32, r * 64 + 64, tuple(v * k for v in (116, 146, 160)))
    return model_finish(img)


def tile_apartment():
    img = fill((232, 228, 218))
    img = shade(img, noise(1.5), 0.04)
    for fy in range(2):
        y0 = fy * 128
        for wx in range(2):
            x0 = wx * 128
            rect(img, x0 + 15, y0 + 23, x0 + 113, y0 + 95, (206, 203, 194))  # 窓わく
            window_pane(img, x0 + 18, y0 + 26, x0 + 110, y0 + 92, (78, 96, 108))
            rect(img, x0 + 62, y0 + 26, x0 + 66, y0 + 92, (214, 212, 204))  # 窓の桟
            rect(img, x0 + 12, y0 + 92, x0 + 116, y0 + 96, (240, 237, 228))  # 窓の下の台
        rect(img, 0, y0 + 98, T, y0 + 105, (214, 210, 200))  # ベランダの手すり
        for x in range(0, T, 8):
            rect(img, x, y0 + 105, x + 2, y0 + 116, (188, 184, 176))  # 手すりの子柱（細かい）
        rect(img, 0, y0 + 116, T, y0 + 120, (150, 147, 140))  # ベランダの影
    return model_finish(img)


def tile_shop():
    img = fill((226, 222, 212))
    rect(img, 0, 0, T, 40, (212, 207, 196))  # 上の帯（文字は入れない）
    rect(img, 0, 38, T, 41, (156, 152, 144))
    rect(img, 8, 56, 122, 246, (170, 166, 158))  # ショーウィンドーのわく
    window_pane(img, 13, 61, 63, 243, (94, 118, 128))
    window_pane(img, 67, 61, 117, 243, (94, 118, 128))
    rect(img, 136, 58, 246, 246, (172, 171, 166))  # シャッター
    for y in range(62, 246, 6):
        rect(img, 136, y, 246, y + 2, (140, 139, 134))
    rect(img, 0, 246, T, T, (138, 134, 126))  # 足もと
    # よごし: 1 階の足もとだけ（この絵は 1 階にしか使わない）。下へ行くほど少し暗い土の色
    img = shade(img, noise(2), 0.03)
    yy = np.linspace(0, 1, T)[:, None]
    dirt = np.clip((yy - 0.72) / 0.28, 0, 1) ** 1.6 * (0.35 + 0.65 * noise(2.4))
    img = img * (1 - 0.30 * dirt[..., None]) + rgb((104, 92, 74)) * (0.10 * dirt[..., None])
    return model_finish(img)


def bricks(bw, bh, mortar, base, lo=0.86, hi=1.1):
    """細かいれんが・タイル（bw × bh px）。1 枚ずつ明るさを変える"""
    img = fill(mortar)
    for r in range(T // bh):
        off = 0 if r % 2 == 0 else bw // 2
        for x in range(off, T + off, bw):
            c = rgb(base) * rnd.uniform(lo, hi)
            rect(img, x + 1, r * bh + 1, x + bw - 1, r * bh + bh - 1, c)
            if x + bw > T:  # 右のはしをはみ出した分は、左のはしへ（端をつなぐ）
                rect(img, 0, r * bh + 1, x + bw - 1 - T, r * bh + bh - 1, c)
    return img


def tile_brick():
    img = bricks(16, 8, (178, 170, 158), (158, 88, 70), 0.82, 1.14)
    return model_finish(shade(img, noise(2), 0.07), 0.4, 0.3, 1.6)


def tile_stone():
    img = bricks(32, 16, (104, 100, 92), (150, 146, 134), 0.8, 1.14)
    img = shade(img, noise(5, 4), 0.14)
    return model_finish(img, 0.6, 0.45, 2.0)


def tile_kawara():
    base = rgb((92, 94, 98))
    ys, xs = np.mgrid[0:T, 0:T]
    row = (ys % 16) / 16.0
    k = 0.66 + 0.46 * np.sqrt(np.clip(1 - row, 0, 1))  # 段ごとの重なり（下のはしが影）
    wave = 0.80 + 0.30 * np.abs(np.sin(xs / 16.0 * np.pi))  # 瓦の山と谷
    img = base * (k * wave)[..., None]
    for r in range(T // 16):  # 1 枚ずつ、少しだけ色がちがう
        for c in range(T // 16):
            img[r * 16:r * 16 + 16, c * 16:c * 16 + 16] *= rnd.uniform(0.9, 1.1)
    return model_finish(shade(img, noise(2), 0.06), 0.5, 0.5, 1.6)


def tile_plaster():
    img = fill((244, 239, 228))
    img = shade(img, noise(1), 0.02)
    rect(img, 0, 0, 14, T, (104, 80, 60))  # 柱
    rect(img, T - 14, 0, T, T, (104, 80, 60))
    rect(img, 0, 0, T, 12, (104, 80, 60))  # 梁
    rect(img, 0, 176, T, 188, (104, 80, 60))
    rect(img, 14, 188, T - 14, T, (138, 106, 78))  # 腰板
    for x in range(14, T - 14, 10):
        rect(img, x, 188, x + 1, T, (92, 70, 52))
    return model_finish(img, 0.5, 0.3, 2.6, 0.01)


def scatter(img, colors, density):
    """細かい粒をまく（砂・バラスト）"""
    n = int(T * T * density)
    ys, xs = rng.integers(0, T, n), rng.integers(0, T, n)
    cs = np.array(colors, dtype=float)[rng.integers(0, len(colors), n)]
    img[ys, xs] = cs
    return img


def tile_asphalt():
    # 模型の道路: 細かい紙やすりのような、あたたかい灰色（青く見えないように赤と緑を少し強く）
    img = fill((118, 115, 110))
    img = scatter(img, [(136, 133, 127), (101, 98, 94), (126, 122, 115)], 0.30)
    img = shade(img, noise(1.2), 0.05)
    return grain(wrap_blur(img, 0.5), 0.03)


def tile_paving():
    img = bricks(32, 16, (150, 145, 134), (210, 204, 190), 0.9, 1.06)
    return model_finish(shade(img, noise(3), 0.04), 0.5, 0.35, 1.8)


def fibers(img, colors, count, lmin, lmax):
    """植毛（短い毛をたくさん植える）。1 本ずつ、根もとは暗く先は明るい"""
    for _ in range(count):
        x, y = rnd.uniform(0, T), rnd.uniform(0, T)
        ang = rnd.gauss(-math.pi / 2, 0.6)
        c = rgb(colors[rnd.randrange(len(colors))])
        steps = int(rnd.uniform(lmin, lmax))
        for i in range(steps):
            px, py = int(x + math.cos(ang) * i) % T, int(y + math.sin(ang) * i) % T
            img[py, px] = c * (0.78 + 0.34 * i / max(1, steps))
    return img


def tile_grass():
    img = fill((92, 112, 62))
    img = shade(img, noise(1.5, 4), 0.10)
    img = fibers(img, [(112, 138, 72), (128, 150, 84), (98, 126, 64), (146, 156, 96)], 9000, 4, 9)
    return grain(wrap_blur(img, 0.45), 0.02)


def tile_sand():
    img = fill((222, 206, 164))
    img = scatter(img, [(236, 222, 184), (206, 188, 146), (228, 214, 176), (190, 172, 134)], 0.35)
    return grain(wrap_blur(shade(img, noise(1.2, 4), 0.05), 0.5), 0.02)


def tile_concrete():
    img = fill((206, 203, 194))
    img = shade(img, noise(1.5, 4), 0.05)
    for x in range(0, T, 64):
        rect(img, x, 0, x + 2, T, (168, 164, 154))  # 型わくの継ぎ目
    for y in range(0, T, 64):
        rect(img, 0, y, T, y + 2, (168, 164, 154))
    for x in range(16, T, 32):  # 型わくの小さな穴（縮尺に合う大きさ）
        for y in range(16, T, 32):
            rect(img, x, y, x + 2, y + 2, (160, 156, 146))
    return model_finish(img, 0.5, 0.3, 2.2)


def tile_dark_grid():
    """こい灰色の太い格子（縦横の枠）と、少し暗いガラス。真っ黒にしない（模型のつや消しの黒）"""
    img = fill((62, 62, 62))
    xs = [0, 30, 64, 92, 128, 160, 192, 222, T]
    for r in range(4):
        for i in range(8):
            w = 7 if i % 2 == 0 else 4
            k = rnd.uniform(0.92, 1.08)
            window_pane(img, xs[i] + w, r * 64 + 10, xs[i + 1], r * 64 + 64, tuple(v * k for v in (96, 116, 126)))
        rect(img, 0, r * 64, T, r * 64 + 2, (112, 111, 108))  # 階の帯の上の角（ドライブラシ）
    return model_finish(img, 0.45, 0.6)


def tile_mirror_glass():
    """細い縦の桟（明るい灰色）と、空を写す落ちついた青のガラス"""
    img = fill((208, 212, 210))
    cloud = noise(0.8, 4)
    for r in range(4):
        for c in range(16):
            k = rnd.uniform(0.97, 1.03)
            window_pane(img, c * 16 + 2, r * 64 + 5, c * 16 + 16, r * 64 + 64, tuple(v * k for v in (142, 170, 182)))
    img = img + (cloud[..., None] - 0.5) * 34
    return model_finish(img, 0.5, 0.3, 2.0)


def tile_leaves():
    """フォーム（スポンジ）の木: 小さなかたまりがたくさん集まって、すきまが暗い"""
    best = np.full((T, T), 1e9)
    second = np.full((T, T), 1e9)
    tone = np.zeros((T, T))
    ys, xs = np.mgrid[0:T, 0:T]
    for _ in range(900):
        cx, cy, t = rnd.uniform(0, T), rnd.uniform(0, T), rnd.uniform(0.84, 1.16)
        dx = np.abs(xs - cx)
        dy = np.abs(ys - cy)
        d = np.hypot(np.minimum(dx, T - dx), np.minimum(dy, T - dy))
        closer = d < best
        second = np.where(closer, best, np.minimum(second, d))
        tone = np.where(closer, t, tone)
        best = np.where(closer, d, best)
    gap = np.clip((second - best) / 3.5, 0, 1)  # かたまりのさかいで 0
    img = rgb((116, 148, 84)) * (tone * (0.74 + 0.30 * gap))[..., None]
    return grain(wrap_blur(img, 0.8), 0.10, 0.9)


def tile_rooftop():
    img = fill((192, 188, 178))
    img = scatter(img, [(208, 204, 194), (174, 170, 160)], 0.22)
    for x in range(0, T, 64):
        rect(img, x, 0, x + 2, T, (138, 135, 127))
    for y in range(0, T, 128):
        rect(img, 0, y, T, y + 2, (138, 135, 127))
    return model_finish(wrap_blur(img, 0.5), 0.5, 0.25, 2.2)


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
    img = Image.fromarray(atlas.astype(np.uint8), "RGB")
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    img.save(OUT, optimize=True)
    print(OUT, os.path.getsize(OUT))


if __name__ == "__main__":
    main()
