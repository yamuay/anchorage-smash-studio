"""BADGE-001: バッジの絵（512x512）を図形だけで描く。写真・ロゴ・文字・ほかの人の絵は使わない。

使い方:  python assets/badges/gen_badges.py   （assets/badges/*.png を作る）
Roblox はバッジの絵を丸く切りぬくので、丸の中に収めている。
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent
S = 1024  # 大きく描いて、半分にちぢめる（ふちがなめらかになる）

NAVY = (30, 40, 70)
GOLD = (250, 200, 40)
WHITE = (255, 255, 255)
TEAL = (64, 204, 192)
ORANGE = (255, 140, 40)
BLUE = (60, 130, 230)
GREEN = (70, 190, 100)
RED = (230, 70, 70)


def star(d: ImageDraw.ImageDraw, cx: float, cy: float, r: float, fill, outline=None, width=0) -> None:
    pts = []
    for i in range(10):
        ang = -math.pi / 2 + i * math.pi / 5
        rr = r if i % 2 == 0 else r * 0.45
        pts.append((cx + rr * math.cos(ang), cy + rr * math.sin(ang)))
    d.polygon(pts, fill=fill, outline=outline, width=width)


def base(bg) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((8, 8, S - 8, S - 8), fill=GOLD)
    d.ellipse((48, 48, S - 48, S - 48), fill=WHITE)
    d.ellipse((72, 72, S - 72, S - 72), fill=bg)
    return img, d


def clip(img: Image.Image, bg) -> Image.Image:
    """丸の外にはみ出した分を消す。"""
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).ellipse((72, 72, S - 72, S - 72), fill=255)
    ring, _ = base(bg)
    ring.paste(img, (0, 0), mask)
    return ring


def first_match() -> Image.Image:
    """リング（マット・ロープ・柱）と金の星。"""
    img, d = base(NAVY)
    # マット
    d.polygon([(230, 640), (794, 640), (870, 780), (154, 780)], fill=TEAL)
    d.polygon([(154, 780), (870, 780), (870, 830), (154, 830)], fill=(40, 150, 142))
    # 柱とロープ
    for x in (230, 794):
        d.rectangle((x - 16, 420, x + 16, 660), fill=WHITE)
    for y, c in ((460, RED), (520, WHITE), (580, BLUE)):
        d.line((230, y, 794, y), fill=c, width=14)
    star(d, 512, 330, 150, GOLD, WHITE, 10)
    return clip(img, NAVY)


def town_walk() -> Image.Image:
    """街のビルとタワー、道。"""
    img, d = base((120, 190, 240))
    d.ellipse((650, 190, 790, 330), fill=(255, 235, 150))  # 太陽
    ground = 730
    blocks = [(190, 470, 110, ORANGE), (310, 380, 120, BLUE), (440, 520, 100, GREEN), (640, 430, 130, RED), (780, 540, 80, ORANGE)]
    for x, top, w, c in blocks:
        d.rectangle((x, top, x + w, ground), fill=c)
        for wy in range(top + 30, ground - 30, 60):
            for wx in range(x + 18, x + w - 30, 40):
                d.rectangle((wx, wy, wx + 20, wy + 28), fill=WHITE)
    # タワー（細い三角と丸い展望台。実物の形は写していない）
    d.polygon([(560, 240), (600, 240), (615, ground), (545, ground)], fill=WHITE)
    d.ellipse((540, 300, 620, 350), fill=GOLD)
    d.polygon([(572, 150), (588, 150), (596, 240), (564, 240)], fill=RED)
    d.rectangle((90, ground, S - 90, ground + 120), fill=(90, 100, 120))
    for x in range(180, 860, 120):
        d.rectangle((x, ground + 52, x + 60, ground + 68), fill=WHITE)
    return clip(img, (120, 190, 240))


def all_moves() -> Image.Image:
    """9 つの星（3×3）。"""
    img, d = base(NAVY)
    colors = [BLUE, BLUE, BLUE, BLUE, ORANGE, ORANGE, ORANGE, ORANGE, GOLD]
    i = 0
    for row in range(3):
        for col in range(3):
            cx = 512 + (col - 1) * 210
            cy = 512 + (row - 1) * 210
            star(d, cx, cy, 92, colors[i], WHITE, 8)
            i += 1
    return img


def main() -> None:
    for name, fn in (("first_match", first_match), ("town_walk", town_walk), ("all_moves", all_moves)):
        img = fn().resize((512, 512), Image.LANCZOS)
        img.save(OUT / f"badge_{name}.png")
        print("badge_" + name + ".png")


if __name__ == "__main__":
    main()
