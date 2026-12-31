"""HERO-MODERN-001: たてにも横にもくり返せる画像 3 組（計算だけで作る・写真なし）。帯の画像は、広い面に貼ると引きのばされてすじになるので、広い屋根・床・地面にはこれを使う
heropave（1024 px = 7.2 m・60 cm の石の板）・herogravel（512 px = 2.4 m・玉砂利）・herometal（512 px = 3.6 m・はぜのある金属の屋根）。色 / ノーマル / ラフネス（herometal だけ メタルネス）
"""
import os, sys, cv2, numpy as np
OUT = sys.argv[1]
def fft(N, beta, seed, lo=1):
    g = np.random.default_rng(seed); f = np.hypot(*np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N)); a = np.where(f < lo, 0, 1 / np.maximum(f, 1) ** beta); n = np.fft.ifft2(np.fft.fft2(g.standard_normal((N, N))) * a).real; return ((n - n.mean()) / n.std()).astype(np.float32)
lin = lambda c: ((np.array(c, np.float32) / 255 + .055) / 1.055) ** 2.4
def save(name, h, px, col, rough, metal=None, ao=None):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * px); gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * px); n = np.stack([-gx, gy, np.ones_like(h)], 2); n /= np.linalg.norm(n, axis=2, keepdims=True)
    if ao is not None: col = col * ao[..., None]
    s = np.where(col <= .0031308, col * 12.92, 1.055 * np.clip(col, 0, 1) ** (1 / 2.4) - .055); w = lambda k, a: cv2.imwrite(f'{OUT}/{name}_{k}.png', np.round(np.clip(a, 0, 1) * 255).astype(np.uint8))
    w('color', s[..., ::-1]); w('normal', (n * .5 + .5)[..., ::-1]); w('roughness', rough)
    if metal is not None: w('metalness', metal)
    print(name, '平均の色', (s.mean((0, 1)) * 255).round(), 'ラフネス', round(float(rough.mean()), 2))
def pave():
    N, M, k = 1024, 7.2, 12; px = M / N; y, x = np.mgrid[0:N, 0:N].astype(np.float32); t = N / k; r = (y // t).astype(int); xs = (x + (r % 2) * t / 2) % N; c = (xs // t).astype(int); g = np.random.default_rng(3); R = g.uniform(-1, 1, (k, k, 3))[r, c].astype(np.float32)
    u, v = xs % t, y % t; d = np.minimum(np.minimum(u, t - u), np.minimum(v, t - v)) * px + .0012 * fft(N, .6, 5); j = np.clip((d - .003) / .006, 0, 1)
    h = j * .005 + R[..., 0] * .0008 + R[..., 1] * .0025 * (u / t - .5) * j + .00035 * fft(N, .5, 6, 20); big, fine = fft(N, 1.4, 7), fft(N, .4, 8, 30)
    col = lin((158, 154, 146)) * (1 + .13 * R[..., 2] + .05 * big + .05 * fine)[..., None]; col = col * (1 - (1 - j) * .55)[..., None]; st = np.clip(big - .9, 0, 1.5)[..., None] * .16; col = col * (1 - st)
    save('hero_pave', h, px, col, np.clip(.82 + .05 * fine + .05 * (1 - j) - .03 * big, .5, .98))
def gravel():
    N, M = 512, 2.4; px = M / N; g = np.random.default_rng(11); h = np.zeros((N, N), np.float32); cid = np.zeros((N, N), np.float32); yy, xx = np.mgrid[-9:10, -9:10].astype(np.float32)
    for i in range(15000):
        a, b, t, z0 = g.uniform(3.2, 7.5), 0, g.uniform(0, np.pi), g.uniform(0, 1.6); b = a * g.uniform(.6, .95); u, v = xx * np.cos(t) + yy * np.sin(t), -xx * np.sin(t) + yy * np.cos(t); q = 1 - (u / a) ** 2 - (v / b) ** 2; ok = q > 0
        Y, X = (g.integers(N) + yy[ok].astype(int)) % N, (g.integers(N) + xx[ok].astype(int)) % N; z = z0 + np.sqrt(q[ok]) * b * .55; m = z > h[Y, X]; h[Y[m], X[m]] = z[m]; cid[Y[m], X[m]] = g.uniform()
    hh = cv2.GaussianBlur(np.tile(h, (3, 3)), (0, 0), 7)[N:2 * N, N:2 * N]; ao = np.clip(.78 + (h - hh) * .16, .4, 1); pal = np.array([lin(c) for c in ((168, 163, 152), (150, 147, 140), (182, 176, 164), (134, 132, 128), (160, 150, 136))], np.float32)
    save('hero_gravel', h * px, px, pal[(cid * 4.999).astype(int)] * (1 + .10 * fft(N, 1.0, 13))[..., None], np.clip(.86 + .05 * fft(N, .5, 14, 10), .6, .98), ao=ao)
def metal():
    N, M, k = 512, 3.6, 6; px = M / N; y, x = np.mgrid[0:N, 0:N].astype(np.float32); t = N / k; u = x % t; d = np.minimum(u, t - u) * px; rib = np.clip(1 - d / .02, 0, 1); c = (x // t).astype(int); g = np.random.default_rng(21); R = g.uniform(-1, 1, (k, 2, 2)).astype(np.float32); off = (c % 2) * N / 2; row = (((y + off) % N) // N).astype(int); vj = np.minimum((y + off) % N, N - (y + off) % N) * px; lap = np.clip(1 - vj / .01, 0, 1)
    big, fine = fft(N, 1.6, 22), fft(N, .5, 23, 12); h = rib * .02 + lap * .003 + .0012 * big; col = lin((150, 156, 162)) * (1 + .07 * R[c, row, 0] + .05 * big + .02 * fine)[..., None]; dirt = np.clip(np.maximum(np.clip(1 - np.maximum(d - .02, 0) / .03, 0, 1) * (rib < .05), lap), 0, 1); col = col * (1 - .28 * dirt)[..., None]
    save('hero_metal', h, px, col, np.clip(.40 + .05 * big + .03 * fine + .2 * dirt, .2, .9), np.clip(.92 - .25 * dirt, 0, 1))
pave(); gravel(); metal()
