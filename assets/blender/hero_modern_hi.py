"""HERO-MODERN-001（1/3）: 今ふうのビルで共通に使う 1 枚のシートの「ハイポリ」を作り、平らな板へ焼く。
使い方: blender --background --factory-startup --python hero_modern_hi.py -- <出力フォルダ>
シート = 7.2 × 7.2 m（1024 px で約 142 px/m）。どの帯も横だけくり返す。下から:
  0.0〜3.6  カーテンウォール 1 階分（はば 1.2 m のガラス 6 枚・下 0.9 m は不透明な板・アルミのわく）
  3.6〜5.4  石タイル（0.9 × 0.6 m・3 段）
  5.4〜6.3  なめらかなコンクリートの板（1.8 m ごとの目地と、型わくの穴）
  6.3〜6.9  金属の板（0.6 m ごとのたてのはぜ）
  6.9〜7.2  細い石のふち
道具（Hi・焼き・16 bit の高さ）は hero_redbrick_hi.py と同じ物を使う。写真・外の素材なし。寸法は一般的なビルの数で、実物の建物を測った数ではない。
"""
import os, sys, random
A = sys.argv[sys.argv.index("--") + 1:]
OUT_ = os.path.abspath(A[0]); KIT = os.environ.get("HERO_KIT_DIR", os.path.dirname(os.path.abspath(__file__)))
sys.argv = ["x", "--", OUT_, "none"]
src = open(os.path.join(KIT, "hero_redbrick_hi.py"), encoding="utf-8").read()
exec(compile(src.replace("W = 4.4\n", "W = 7.2\n", 1), "hi", "exec"))
H = 7.2


def main():
    reset(); h = Hi()
    def bar(x0, x1, y0, y1, top, kind, seed, bv=0.008, dp=0.12, chip=0.1, tilt=0.0, wrap=False):
        for w in ((-W, 0, W) if wrap else (0,)):
            if x1 + w < -0.3 or x0 + w > W + 0.3: continue
            h.block((x0 + x1) / 2 + w, (y0 + y1) / 2, x1 - x0, y1 - y0, top, kind, seed, bevel=bv, chip=chip, tilt=tilt, depth=dp,
                    cuts=(min(60, max(4, int((x1 - x0) / 0.04))), min(60, max(4, int((y1 - y0) / 0.04)))))
    # カーテンウォール: ガラスは 1 枚ごとにほんの少しかたむく（映りこみが 1 枚ずつちがう）
    for i in range(6):
        x = i * 1.2
        bar(x, x + 1.2, 0.9, 3.6, -0.05, 0.80, 100 + i, 0.002, 0.03, 0, 0.004, True)
        bar(x + 0.02, x + 1.18, 0.05, 0.88, -0.01, 0.50, 200 + i, 0.006, 0.05, 0, 0.001, True)
        bar(x - 0.03, x + 0.03, 0.0, 3.6, 0.07, 0.70, 300 + i, 0.006, 0.12, 0, 0, True)
    for y, d in ((0.0, 0.06), (0.88, 0.05), (2.75, 0.03), (3.54, 0.06)): bar(-0.3, W + 0.3, y, y + 0.06, d, 0.70, 400 + int(y * 10), 0.006, 0.12)
    for r in range(3):
        for i in range(8):
            s = 1000 + r * 10 + i; q = random.Random(s)
            bar(i * 0.9 + 0.004 + (0.45 if r % 2 else 0), (i + 1) * 0.9 - 0.004 + (0.45 if r % 2 else 0), 3.6 + r * 0.6 + 0.004, 4.2 + r * 0.6 - 0.004, q.uniform(-0.002, 0.002), 0.60, s, 0.005, 0.05, 0.25, 0.001, True)
    for i in range(4):
        bar(i * 1.8 + 0.006, (i + 1) * 1.8 - 0.006, 5.406, 6.294, 0.0, 0.62, 2000 + i, 0.008, 0.06, 0.2, 0.001, True)
        for a in (0.45, 1.35):  # 型わくの穴のふた
            for b in (5.62, 6.08): bar(i * 1.8 + a - 0.03, i * 1.8 + a + 0.03, b - 0.03, b + 0.03, -0.006 + 0.012, 0.64, 2100 + i, 0.012, 0.03)
    for i in range(12):
        bar(i * 0.6, (i + 1) * 0.6, 6.3, 6.9, 0.0, 0.90, 3000 + i, 0.003, 0.05, 0, 0.001, True)
        bar(i * 0.6 - 0.02, i * 0.6 + 0.02, 6.3, 6.9, 0.045, 0.90, 3100 + i, 0.008, 0.06, 0, 0, True)
    for i in range(6): bar(i * 1.2 + 0.004, (i + 1) * 1.2 - 0.004, 6.904, 7.196, 0.02, 0.60, 4000 + i, 0.012, 0.08, 0.5, 0.001, True)
    ob = h.obj("modern")
    im = height_image("concrete_height", periodic_noise(1024, 1.15, 31))
    base = sheet("under", H, -0.10, 0.40, im, 0.006, -0.05, H + 0.05, 400)
    # 16 bit の高さで、コンクリートと石の面そのものも、ごく浅くでこぼこさせる
    print("HI modern polys", len(h.f), flush=True)
    bake("modern", [ob, base], H)


main()
