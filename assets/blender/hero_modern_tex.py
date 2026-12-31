"""HERO-MODERN-001（2/3）: 焼いた絵から、今ふうのビルで共通に使う色・ノーマル・ラフネス・メタルの 4 枚を作る（1024 px）。
使い方: python hero_modern_tex.py <焼いた絵のフォルダ>
順番と値の決まりは hero_redbrick_tex.py と同じ（形を先に・影は最大 22% だけ色に入れる・メタルは 0 か 1）。
"""
import os
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "hero_redbrick_tex.py"), encoding="utf-8").read()
exec(compile(src[:src.rindex("brick(); trim()")], "tex", "exec"))


def modern():
    n, ao, kind, rnd, th, cur = base("modern")
    big, mid, fine, streak = noise(1.3, 41), noise(0.9, 42), noise(0.4, 43), noise(1.0, 44, 1, 9)
    K = {"joint": (0.40, (112, 110, 106), 0.9, 0), "spandrel": (0.50, (92, 108, 116), 0.22, 0), "stone": (0.60, (198, 192, 182), 0.7, 0), "concrete": (0.62, (186, 184, 178), 0.85, 0),
         "cap": (0.64, (150, 148, 144), 0.85, 0), "frame": (0.70, (196, 200, 204), 0.38, 1), "glass": (0.80, (62, 82, 94), 0.07, 0), "metal": (0.90, (188, 192, 194), 0.42, 1)}
    ref = np.array([v[0] for v in K.values()]); which = np.abs(kind[..., None] - ref).argmin(2); names = list(K)
    col = np.array([lin(v[1]) for v in K.values()], np.float32)[which]; rough = np.array([v[2] for v in K.values()], np.float32)[which]; metal = np.array([v[3] for v in K.values()], np.float32)[which]
    m = {k: (which == i).astype(np.float32) for i, k in enumerate(names)}
    glass = m["glass"]; solid = 1 - glass
    col = col * (1 + solid * (0.04 * mid + 0.025 * fine))[..., None] * (1 + (m["stone"] * 0.16 + m["concrete"] * 0.08 + m["glass"] * 0.30 + m["spandrel"] * 0.06) * (rnd - 0.5))[..., None]
    wear = st(cur, 0.06, 0.35) * st(mid, -0.4, 0.9) * (m["stone"] + m["concrete"])
    col = mix(col, np.broadcast_to(lin((224, 220, 210)), col.shape), wear * 0.5)
    dirt = np.clip(st(1 - ao, 0.2, 0.85) * 0.5 + st(streak, 0.5, 2.4) * 0.35, 0, 1) * solid  # 雨だれは、たてに長い
    col = mix(col, np.broadcast_to(lin((96, 92, 84)), col.shape), dirt * 0.32)
    dust = st(noise(1.1, 47), 0.6, 2.4)
    rough = rough + solid * 0.05 * mid + dirt * 0.12 + (glass + m["spandrel"]) * dust * 0.12
    metal = np.where(dirt > 0.75, 0, metal).astype(np.float32)
    # 植えこみの葉（石タイルのいちばん上の段 4.8〜5.4 m をぬりかえる）。Roblox は SurfaceAppearance があると点の色を出さないので、画像に入れる
    y0, y1 = N - int(5.4 / 7.2 * N), N - int(4.8 / 7.2 * N); g = np.random.default_rng(51); pad = 24; h = np.full((y1 - y0, N), -9, np.float32); cid = np.zeros((y1 - y0, N), np.float32)
    yy, xx = np.mgrid[-14:15, -14:15].astype(np.float32)
    for i in range(16000):  # 葉 1 まい = 約 4 × 8 cm のだ円。手前の葉がおくの葉をかくす
        cx, cy, t, top = g.integers(0, N), g.integers(0, y1 - y0), g.uniform(0, np.pi), g.uniform(0, 1); u, v = xx * np.cos(t) + yy * np.sin(t), -xx * np.sin(t) + yy * np.cos(t)
        L = 1 - (u / 12) ** 2 - (v / 5.5) ** 2; X = (cx + xx.astype(int)) % N; Y = cy + yy.astype(int); ok = (L > 0) & (Y >= 0) & (Y < y1 - y0); z = top * 5 + u * g.uniform(-.12, .12) + v * g.uniform(-.2, .2) - np.abs(v) * .15
        a, b = Y[ok], X[ok]; q = z[ok] > h[a, b]; h[a[q], b[q]] = z[ok][q]; cid[a[q], b[q]] = g.uniform(0, 1)
    h = np.maximum(h, -1); gx, gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .5, np.gradient(h, axis=0); nn = np.stack([-np.clip(gx, -1, 1), np.clip(gy, -1, 1), np.ones_like(h)], 2); n[y0:y1] = nn / np.linalg.norm(nn, axis=2, keepdims=True)
    deep = st(h, -1, 4.5); leaf = mix(np.broadcast_to(lin((78, 98, 52)), (*h.shape, 3)), np.broadcast_to(lin((118, 138, 72)), (*h.shape, 3)), cid) * (.45 + .55 * deep)[..., None]
    col[y0:y1] = leaf * (1 + .10 * big[y0:y1])[..., None]; rough[y0:y1] = .62 + .2 * (1 - deep); metal[y0:y1] = 0; ao[y0:y1] = 1
    finish("modern", n, col, np.clip(rough, 0.06, 0.98), metal, ao, 0.04 * solid)


modern()
