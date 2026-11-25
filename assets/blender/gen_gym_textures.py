"""TOWN-007 段階 4: ジムの目立つ物の質感の画像を、計算で描く（写真・外の素材・ロゴ・文字なし）。

使い方: python assets/blender/gen_gym_textures.py
  → assets/textures/gym/SandbagV3/color.png・normal.png・roughness.png（512×512）

サンドバッグ（つつの形）用。横 = つつのまわり（1 周）・縦 = 高さ。左右のはしがつながる。
  色: 黒い革。たたかれる高さ（まん中）は少しすれて明るい。ぬい目（縦 1 本・横 2 本）は少し暗い
  でこぼこ（法線・OpenGL の向き＝緑が上）: 革のしぼ（細かいざらざら）・ゆるいしわ・ぬい目のみぞと糸の点
  つや（粗さ・白いほどつやが無い）: すれた所はつやがあり、ぬい目はつやが無い
同じ乱数の種なので、何度実行しても同じ絵になる。
"""
import os

import numpy as np
from PIL import Image, ImageFilter

S = 512
ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(ROOT, "..", "textures", "gym", "SandbagV3"))
rng = np.random.default_rng(20261125)


def blur_wrap(a, radius):
    """左右がつながるように、横に回りこませてからぼかす"""
    wide = np.concatenate([a, a, a], axis=1)
    img = Image.fromarray(np.clip(wide * 255, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius))
    return np.asarray(img).astype(np.float64)[:, S:2 * S] / 255.0


def noise(cells, radius):
    small = rng.random((cells, cells))
    img = Image.fromarray((small * 255).astype(np.uint8)).resize((S, S), Image.BICUBIC)
    return blur_wrap(np.asarray(img).astype(np.float64) / 255.0, radius)


def main():
    os.makedirs(OUT, exist_ok=True)
    yy, xx = np.mgrid[0:S, 0:S] / S  # 0〜1（yy = 上から下）
    grain = rng.random((S, S))
    grain = blur_wrap(grain, 0.8)
    grain = (grain - grain.mean()) / max(1e-6, grain.std())  # 革のしぼ
    wrinkle = noise(10, 6.0) - 0.5  # ゆるいしわ
    blotch = noise(6, 10.0)  # すれのむら

    # ぬい目: 縦 1 本（x = 0.5）・横 2 本（y = 0.30・0.70）
    def line(d, width):
        return np.exp(-(d / width) ** 2)
    seam = np.maximum(line(np.abs(xx - 0.5), 0.006), np.maximum(line(np.abs(yy - 0.30), 0.006), line(np.abs(yy - 0.70), 0.006)))
    # 糸の点（ぬい目の両わきに、等間かくで）
    stitch = np.zeros((S, S))
    for off in (-0.014, 0.014):
        stitch = np.maximum(stitch, line(np.abs(xx - 0.5 - off), 0.003) * (np.sin(yy * np.pi * 2 * 64) > 0.3))
        for y0 in (0.30, 0.70):
            stitch = np.maximum(stitch, line(np.abs(yy - y0 - off), 0.003) * (np.sin(xx * np.pi * 2 * 64) > 0.3))
    # たたかれる高さ（まん中）のすれ
    worn = np.clip(1.0 - np.abs(yy - 0.5) / 0.22, 0, 1) * (0.45 + 0.55 * blotch)

    # 色
    base = np.array([46.0, 44.0, 46.0])  # まっ黒だと、ゲームの中でしぼもぬい目も見えなかった（Studio で確認 2026-11-25）
    col = np.ones((S, S, 3)) * base
    col += grain[..., None] * 2.2
    col += worn[..., None] * np.array([28.0, 26.0, 24.0])
    col -= seam[..., None] * 16.0
    col += stitch[..., None] * np.array([36.0, 34.0, 30.0])  # 糸は少し明るい
    Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "color.png"))

    # 高さ → 法線
    h = grain * 0.010 + wrinkle * 0.10 - seam * 0.06 + stitch * 0.035
    hb = blur_wrap((h - h.min()) / (h.max() - h.min()), 0.6) * (h.max() - h.min())
    dx = (np.roll(hb, -1, axis=1) - np.roll(hb, 1, axis=1)) * 14.0
    dy = (np.roll(hb, -1, axis=0) - np.roll(hb, 1, axis=0)) * 14.0
    dy[0, :] = 0
    dy[-1, :] = 0
    nx, ny, nz = -dx, dy, np.ones_like(dx)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    nrm = np.stack([nx / ln * 0.5 + 0.5, ny / ln * 0.5 + 0.5, nz / ln * 0.5 + 0.5], axis=-1)
    Image.fromarray(np.clip(nrm * 255, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "normal.png"))

    # 粗さ
    rough = 0.52 + grain * 0.03 - worn * 0.2 + seam * 0.25
    Image.fromarray((np.clip(rough, 0.05, 1) * 255).astype(np.uint8)).convert("RGB").save(os.path.join(OUT, "roughness.png"))
    print("wrote", OUT, [os.path.getsize(os.path.join(OUT, f)) for f in ("color.png", "normal.png", "roughness.png")])


def pad():
    """コーナーパッド（ビニールレザーのクッション）。白に近い色で描き、Roblox で SurfaceAppearance.Color（赤・青・白）をかける。
    上下左右がつながる（くり返して貼れる）。細かいしぼ・ゆるいへこみ・横のぬい目（4 本）"""
    out = os.path.normpath(os.path.join(ROOT, "..", "textures", "gym", "RingPadV3"))
    os.makedirs(out, exist_ok=True)
    yy, xx = np.mgrid[0:S, 0:S] / S
    g = rng.random((S, S))
    g = blur_wrap(g, 0.9)
    g = (g - g.mean()) / max(1e-6, g.std())
    puff = np.cos(yy * np.pi * 2 * 4) * 0.5 + 0.5  # ぬい目の間がふくらむ（0 = ぬい目・1 = ふくらみのてっぺん）
    seam = np.exp(-((1 - puff) * 0 + (np.abs(((yy * 4) % 1.0) - 0.5) - 0.5) ** 2) / 0.0006)
    stitch = np.exp(-((np.abs(((yy * 4) % 1.0) - 0.5) - 0.46) ** 2) / 0.00008) * (np.sin(xx * np.pi * 2 * 48) > 0.2)
    soft = noise(8, 8.0) - 0.5
    col = np.ones((S, S, 3)) * 232.0
    col += g[..., None] * 3.0
    col -= (1 - puff)[..., None] * 16.0
    col -= seam[..., None] * 40.0
    col += stitch[..., None] * 14.0
    col += soft[..., None] * 10.0
    Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)).save(os.path.join(out, "color.png"))
    h = puff * 0.5 + g * 0.006 + soft * 0.06 - seam * 0.08 + stitch * 0.03
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 10.0
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 10.0
    nx, ny, nz = -dx, dy, np.ones_like(dx)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    nrm = np.stack([nx / ln * 0.5 + 0.5, ny / ln * 0.5 + 0.5, nz / ln * 0.5 + 0.5], axis=-1)
    Image.fromarray(np.clip(nrm * 255, 0, 255).astype(np.uint8)).save(os.path.join(out, "normal.png"))
    rough = 0.38 + g * 0.03 + seam * 0.35 + (1 - puff) * 0.1
    Image.fromarray((np.clip(rough, 0.05, 1) * 255).astype(np.uint8)).convert("RGB").save(os.path.join(out, "roughness.png"))
    print("wrote", out, [os.path.getsize(os.path.join(out, f)) for f in ("color.png", "normal.png", "roughness.png")])


if __name__ == "__main__":
    main()
    pad()
