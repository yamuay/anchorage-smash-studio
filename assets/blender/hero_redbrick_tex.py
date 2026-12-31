"""HERO-REDBRICK-001（2/3）: 焼いた絵（ノーマル・AO・厚み・番号・高さ）から、色・ノーマル・ラフネス・メタルの 4 枚を作る。
使い方: python hero_redbrick_tex.py <焼いた絵のフォルダ>   出力: brick_* / trim_* の 4 枚ずつ（1024 px）
順番: 表面の細かい形（ノーマル）を先に決め、そこから「角のすれ」「くぼみのよごれ」「ほこり」を計算する。影は色に焼きこまない（AO は最大 22% だけ）。
値は物理の範囲（アルベド sRGB 50〜240 を目安・ガラスだけ 38〜・メタルは 0 か 1）。
"""
import sys
import cv2
import numpy as np
D = sys.argv[1]; N = 2048
rd = lambda n: cv2.imread(f"{D}/{n}.png", cv2.IMREAD_UNCHANGED).astype(np.float32)[..., ::-1] / 65535
lin = lambda c: (np.array(c, np.float32) / 255) ** 2.2
rng = np.random.default_rng(3)


def noise(beta, seed, sx=1, sy=1):
    r = np.random.default_rng(seed); f = np.fft.fft2(r.standard_normal((N, N)))
    k = np.hypot(np.fft.fftfreq(N)[:, None] * sy, np.fft.fftfreq(N)[None] * sx) * N; k[0, 0] = 1
    a = np.fft.ifft2(f / k ** beta).real; a -= a.mean(); return (a / a.std()).astype(np.float32)


blur = lambda a, s: cv2.GaussianBlur(np.pad(a, 64, mode="wrap"), (0, 0), s)[64:-64, 64:-64]
st = lambda a, lo, hi: np.clip((a - lo) / (hi - lo), 0, 1)
mix = lambda a, b, t: a + (b - a) * (t[..., None] if a.ndim == 3 else t)


def base(name):
    n = rd(name + "_normal") * 2 - 1; ao = rd(name + "_ao")[..., 0]; ident = rd(name + "_id"); th = rd(name + "_thick")[..., 0]
    # 曲率: ノーマルの広がり（＋ = とがった角、− = くぼみ）。画像の下向きは Y−
    cur = (np.roll(n[..., 0], -1, 1) - np.roll(n[..., 0], 1, 1)) - (np.roll(n[..., 1], -1, 0) - np.roll(n[..., 1], 1, 0))
    return n, ao, ident[..., 0], ident[..., 1], th, blur(cur, 1.2)


def finish(name, n, col, rough, metal, ao, micro):
    # マイクロノーマル: ごく細かいざらつきを、ノーマルに足す（粉っぽい面ほど強い）
    h = noise(0.35, 91) * micro
    n = n.copy(); n[..., 0] -= (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5; n[..., 1] += (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    n[..., 2] = np.maximum(n[..., 2], 0.25); n /= np.linalg.norm(n, axis=2, keepdims=True)
    small = lambda a: cv2.resize(a, (N // 2, N // 2), interpolation=cv2.INTER_AREA)
    n = small(n); n /= np.linalg.norm(n, axis=2, keepdims=True)
    col = col * (1 - 0.22 * (1 - ao))[..., None]
    c = np.clip(small(col), 0, 1) ** (1 / 2.2) * 255
    cv2.imwrite(f"{D}/hero_{name}_color.png", np.round(c)[..., ::-1].astype(np.uint8))
    cv2.imwrite(f"{D}/hero_{name}_normal.png", np.round((n * 0.5 + 0.5) * 255)[..., ::-1].astype(np.uint8))
    cv2.imwrite(f"{D}/hero_{name}_roughness.png", np.round(np.clip(small(rough), 0.05, 1) * 255).astype(np.uint8))
    cv2.imwrite(f"{D}/hero_{name}_metalness.png", np.round(small(metal) * 255).astype(np.uint8))
    print(name, "albedo sRGB 1%/50%/99%", [round(float(np.percentile(c.max(2), q))) for q in (1, 50, 99)], "rough", round(float(rough.min()), 2), round(float(rough.max()), 2))


def brick():
    n, ao, kind, rnd, th, cur = base("brick")
    b = (kind < 0.3).astype(np.float32); b = blur(b, 0.6)
    pal = np.array([lin(c) for c in ((168, 98, 78), (178, 106, 84), (154, 88, 72), (186, 118, 94), (138, 82, 72), (172, 100, 78), (162, 94, 76), (122, 78, 72))])
    i = np.clip((rnd * len(pal)).astype(int), 0, len(pal) - 1); col = pal[i]
    big, mid, fine = noise(1.3, 11), noise(0.9, 12), noise(0.4, 13)
    col = col * (1 + 0.10 * mid + 0.05 * fine)[..., None]
    mort = lin((168, 160, 146)) * (1 + 0.07 * mid + 0.05 * fine)[..., None]
    col = mix(mort, col, b)
    wear = st(cur, 0.10, 0.45) * b * st(mid, -0.6, 0.8)  # 角のすれ: 中の明るい土の色
    col = mix(col, np.broadcast_to(lin((186, 118, 90)), col.shape), wear * 0.55)
    dirt = np.clip(st(1 - ao, 0.12, 0.7) * 0.6 + st(-cur, 0.1, 0.5) * 0.3, 0, 1) * st(big, -1.2, 1.2)
    col = mix(col, np.broadcast_to(lin((78, 70, 62)), col.shape), dirt * 0.55)
    dust = st(big, 0.7, 2.2) * st(ao, 0.6, 1) * 0.10  # 白いほこり・白華
    col = mix(col, np.broadcast_to(lin((192, 180, 164)), col.shape), dust)
    rough = 0.86 + 0.04 * mid - 0.05 * wear + 0.05 * dust + 0.05 * (1 - b)
    finish("brick", n, col, np.clip(rough, 0.7, 0.98), np.zeros_like(ao), ao, 0.10)


def trim():
    n, ao, kind, rnd, th, cur = base("trim")
    big, mid, fine, streak = noise(1.3, 21), noise(0.9, 22), noise(0.4, 23), noise(1.0, 24, 1, 9)
    K = {"slate": (0.05, (86, 92, 100), 0.62, 0), "stone": (0.62, (196, 189, 176), 0.82, 0), "frame": (0.70, (208, 202, 186), 0.5, 0), "door": (0.74, (118, 82, 58), 0.55, 0),
         "glass": (0.80, (66, 82, 90), 0.08, 0), "copper": (0.90, (104, 146, 130), 0.68, 0), "brass": (0.95, (196, 158, 86), 0.34, 1), "iron": (0.98, (66, 68, 70), 0.55, 0)}
    ref = np.array([v[0] for v in K.values()]); which = np.abs(kind[..., None] - ref).argmin(2); names = list(K)
    col = np.array([lin(v[1]) for v in K.values()])[which]; rough = np.array([v[2] for v in K.values()], np.float32)[which]; metal = np.array([v[3] for v in K.values()], np.float32)[which]
    m = {k: (which == i).astype(np.float32) for i, k in enumerate(names)}
    glass = m["glass"]; solid = 1 - glass
    col = col * (1 + solid * (0.07 * mid + 0.04 * fine))[..., None] * (1 + (m["slate"] * 0.5 + m["stone"] * 0.12) * (rnd - 0.5))[..., None]
    wear = st(cur, 0.06, 0.35) * st(mid, -0.4, 0.9)
    for k, c, a in (("stone", (222, 216, 204), 0.5), ("slate", (128, 134, 140), 0.6), ("frame", (150, 124, 96), 0.7), ("door", (140, 100, 70), 0.6), ("copper", (150, 96, 66), 0.75), ("iron", (120, 116, 112), 0.4)):
        col = mix(col, np.broadcast_to(lin(c), col.shape), wear * a * m[k])
    dirt = np.clip(st(1 - ao, 0.15, 0.8) * 0.7 + st(streak, 0.6, 2.2) * 0.35, 0, 1) * solid
    col = mix(col, np.broadcast_to(lin((92, 84, 72)), col.shape), dirt * 0.45 * (1 - m["brass"]))
    moss = st(big, 0.9, 2.4) * m["slate"]
    col = mix(col, np.broadcast_to(lin((104, 110, 84)), col.shape), moss * 0.35)
    rust = st(big + 0.6 * mid, 0.5, 1.8) * m["iron"]  # さび: 鉄だけ
    col = mix(col, np.broadcast_to(lin((122, 74, 48)), col.shape), rust * 0.85)
    dust = st(noise(1.1, 27), 0.6, 2.4)
    rough = rough + solid * 0.05 * mid + dirt * 0.12 + rust * 0.3 - wear * 0.06 * solid + glass * dust * 0.22
    col = mix(col, np.broadcast_to(lin((120, 118, 110)), col.shape), glass * dust * 0.12)
    finish("trim", n, col, np.clip(rough, 0.07, 0.98), metal, ao, 0.05 * solid)


brick(); trim()
