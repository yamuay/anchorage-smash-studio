"""HERO-GODS（2/3）: 焼いた絵から、神さま 1 柱 = 色の画像 1 枚（1024）を作る。重さをふやさないため、彫りこみ・しわ・織り目・金のつや・すれ・ほこりは全部この 1 枚に入れる。
python hero_god_tex.py <フォルダ> <id> ..."""
import sys, os
import cv2, numpy as np
D = sys.argv[1]; LAT = np.random.default_rng(23).random((64, 64, 64)).astype(np.float32)
st = lambda a, lo, hi: np.clip((a - lo) / (hi - lo), 0, 1)
bl = lambda a, s: cv2.GaussianBlur(a, (0, 0), s)
srgb = lambda c: np.where(c <= 0.0031308, c * 12.92, 1.055 * np.clip(c, 1e-6, 1) ** (1 / 2.4) - 0.055)


def noise(P, f, seed=0, sq=(1, 1, 1)):
    q = P * f * np.array(sq, np.float32) + seed * 13.7; i = np.floor(q).astype(np.int32); t = q - i; t = t * t * (3 - 2 * t); o = np.zeros(len(P), np.float32)
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = np.abs(1 - dx - t[:, 0]) * np.abs(1 - dy - t[:, 1]) * np.abs(1 - dz - t[:, 2]); o += w * LAT[(i[:, 0] + dx) & 63, (i[:, 1] + dy) & 63, (i[:, 2] + dz) & 63]
    return o * 2 - 1


fbm = lambda P, f, n, s, sq=(1, 1, 1): sum(noise(P, f * 2 ** k, s + k, sq) * 0.5 ** k for k in range(n)) / sum(0.5 ** k for k in range(n))


def fold(P):  # 布のしわ: たてに長い山と谷（下へ行くほど深い）
    w = fbm(P, 1.5, 2, 3, (1, 1, 0.5)); a = noise(P + 0.12 * w[:, None], 5.5, 6, (1, 1, 0.16)); b = noise(P, 11, 8, (1, 1, 0.22)); r = 1 - np.abs(a) * 2
    return 0.034 * r + 0.012 * b


def hammer(P): return 0.010 * noise(P, 14, 4) + 0.005 * noise(P, 30, 5)
def comb(P):  # 髪は、つむじから下へ流れる向きにそろえる
    a = np.arctan2(P[:, 0], P[:, 1] - 0.05); return np.stack([np.sin(a) * .55, np.cos(a) * .55, P[:, 2] * .10 + np.hypot(P[:, 0], P[:, 1]) * .10], 1).astype(np.float32)
def strand(P): Q = comb(P); return 0.010 * noise(Q, 38, 11) + 0.014 * noise(Q, 14, 12)
def soft(P): return 0.018 * fbm(P, 6, 3, 14)


def relief(h, P, Nn, e=0.012):  # 高さの絵のかたむきを、上と左前からの光で明暗にする（ハイポリの彫りこみのかわり）
    out = 0; h0 = h(P)
    for L, k in (((0, -0.25, 0.97), 1.0), ((-0.8, -0.6, 0), 0.75)):
        L = np.array(L, np.float32); T = L - Nn * (Nn @ L)[:, None]; out = out - k * (h(P + T * e) - h0) / e
    return out, h0


import json
SP = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'kit', 'god_specs.json'), encoding='utf8'))


def one(g):
    m = np.load(f"{D}/{g}_maps.npz"); mask = m["mask"]; full = m["col"].astype(np.float32); N = mask.shape[0]
    C = full[mask]; idm = np.round(m["ids"].astype(np.float32)[..., 0][mask] * 8).astype(int); P = m["pos"].astype(np.float32)[mask]; Nn = m["nor"].astype(np.float32)[mask]
    ax = m["aux"].astype(np.float32); w = bl(mask.astype(np.float32), 2.5) + 1e-4; ax = np.stack([bl(ax[..., k] * mask, 2.5) / w for k in range(3)], -1)[mask]
    ao, big, edge = ax[:, 0], ax[:, 1], st(1 - ax[:, 2], 0.03, 0.25) * st(ax[:, 0], 0.55, 0.9); up = Nn[:, 2]; z0, z1 = P[:, 2].min(), P[:, 2].max(); zz = P[:, 2] - z0
    is_ = lambda k: (idm == k).astype(np.float32); skin, hair, cloth, gold, prop, face = (is_(k) for k in range(1, 7)); flesh = np.maximum(skin, face)
    n1, n2 = fbm(P, 1.8, 3, 1), fbm(P, 9, 3, 5); wv = noise(P, 75, 21)
    def lay(c, k, t): return c + (np.asarray(k, np.float32) - c) * np.clip(t, 0, 1)[:, None]
    K = np.ones(len(P), np.float32)
    furry = SP.get(g, {}).get('animal') is not None
    for sel, fn, a, lim in (((skin if furry else skin * 0), strand, 0.5, .3), (cloth, fold, 0.95, .42), (gold, hammer, 0.50, .30), (hair, strand, 0.60, .45), (prop, soft, 0.32, .22)):
        i = sel > 0
        if i.any():
            r, h = relief(fn, P[i], Nn[i]); sc = {id(fold): 0.034, id(hammer): .012, id(strand): .018, id(soft): .014}[id(fn)]
            K[i] = 1 + np.clip(r * a, -lim, lim) + np.clip(h / sc, -1, 1) * 0.07
    fo = np.zeros(len(P), np.float32); i = cloth > 0
    if i.any(): fo[i] = np.clip(fold(P[i]) / 0.034, -1, 1)
    # 色のさかい目からの長さ → 布はぬい目と、金はほりこみの線（UV のつぎ目には出さない）
    q8 = cv2.GaussianBlur(full, (0, 0), 0.8); er = cv2.erode(mask.astype(np.uint8), np.ones((7, 7))) > 0
    dd = np.maximum(np.abs(np.diff(q8, axis=0, prepend=q8[:1])).max(2), np.abs(np.diff(q8, axis=1, prepend=q8[:, :1])).max(2)); bd = (dd > 0.03) & er & (np.round(m["ids"].astype(np.float32)[..., 0] * 8) != 6)
    d = cv2.distanceTransform((~bd).astype(np.uint8), cv2.DIST_L2, 5)[mask]; line = np.exp(-((d - 13) / 2.2) ** 2); lip = np.exp(-((d - 18) / 2.6) ** 2); near = np.exp(-(d / 9) ** 2)
    C = np.where((cloth + prop > 0)[:, None], C * np.minimum(1, 0.74 / np.maximum(C.max(1), 1e-4))[:, None], C)  # 白もまっ白にしない（しわが見えるように）
    c = C * (K * (1 - cloth * (0.30 * st(-fo, .1, 1) + 0.0)) * (1 + cloth * 0.10 * st(fo, .4, 1)))[:, None]
    c *= (1 - near * 0.16 * (1 - face) - line * (0.34 * gold + 0.20 * cloth) + lip * (0.16 * gold + 0.07 * cloth))[:, None]
    lum = C @ np.array([.21, .72, .07], np.float32)
    # 布: 織り目・色のゆらぎ・ふちの日やけ
    c *= (1 + cloth * (0.045 * wv + 0.05 * n1 + 0.03 * n2) + prop * (0.06 * n1 + 0.03 * n2) + skin * (0.03 * n1 + 0.012 * n2))[:, None]
    c = lay(c, c * 0.55 + 0.45 * np.maximum(lum, .25)[:, None], cloth * edge * 0.45)
    # 肌: 影は赤みをおびる。ひざ・ひじ・手足の先に血の色
    warm = C * np.array([.86, .56, .46], np.float32); c = lay(c, warm, flesh * st(1 - ao, 0.08, 0.8) * 0.75); c = lay(c, C * np.array([1.0, .80, .76], np.float32), skin * st(n1, -.1, .7) * 0.35)
    # 髪: 天使の輪のつや
    hz = P[:, 2] + 0.02 * n2; top = z1 if not hair.any() else np.percentile(P[hair > 0][:, 2], 97)
    band = np.exp(-((hz - (top - 0.17)) / 0.045) ** 2) * st(up, -0.1, 0.4); c = c + (hair * band * 0.02)[:, None] * np.array([.85, .95, 1.15], np.float32)
    Q = comb(P); s1 = noise(Q, 38, 11) + 0.7 * noise(Q, 14, 12); c = c + (hair * (st(s1, .0, .9) * 0.028 + band * st(s1, -.6, .8) * 0.10))[:, None] * np.array([.95, .97, 1.08], np.float32)
    # 金: うつりこみ（空・地平・地面）を色に入れる。すれた角は明るく、すみは古びた茶色
    if gold.any():
        t = up + 0.18 * n2; sky = st(t, 0.15, 0.85); hor = np.exp(-((t - 0.02) / 0.16) ** 2); gnd = st(-t, 0.1, 0.7)
        q = c * (0.80 + 0.42 * sky - 0.34 * hor - 0.14 * gnd)[:, None]; q = q + (np.exp(-((t - 0.34) / 0.10) ** 2) * 0.20)[:, None] * np.array([1, .86, .5], np.float32)
        q = lay(q, C * 1.25 + 0.10, edge * 0.75); q = lay(q, C * np.array([.34, .25, .20], np.float32), st(1 - ao, .15, .7) * 0.8 + st(n2, .25, .7) * 0.16); c = lay(c, q, gold)
    # かげ（近い・広い）。全身を上から下へ少し暗くして、立体に見せる
    sh = (0.42 + 0.58 * ao) * (0.76 + 0.24 * st(big, .1, .9)) * (0.93 + 0.09 * up); sh = np.where(face > 0, 0.55 + 0.45 * sh, sh); tint = 1 - (1 - sh)[:, None] * np.array([.92, 1.0, .94], np.float32); c = c * tint
    # 足もとのほこりと、上をむいた面のうすいほこり（顔・髪にはつけない）
    dust = (st(0.55 - zz, 0, .55) * st(n1 + .5 * n2, -.5, .7) * 0.42 + st(up, .5, 1) * st(n1, 0, .8) * 0.10) * (1 - face) * (1 - hair) * (1 - skin * .6); c = lay(c, (.42, .34, .24), dust * st(ao, .2, .7))
    fs = 1.0; c = np.clip(c, 0.004, 0.92); o = np.zeros((N, N, 3), np.float32); o[mask] = c
    small = cv2.resize(o, (N // 2, N // 2), interpolation=cv2.INTER_AREA); wm = cv2.resize(mask.astype(np.float32), (N // 2, N // 2), interpolation=cv2.INTER_AREA); H = N // 2
    a = small / np.maximum(wm, 1e-4)[..., None]; ok = wm > 0.02
    lvl = [(a * ok[..., None], ok.astype(np.float32))]  # すきまは近い色でうめる（遠くで見ても黒い線が出ない）
    while lvl[-1][0].shape[0] > 1: x, y = lvl[-1]; s = x.shape[0] // 2; lvl.append((cv2.resize(x, (s, s), interpolation=cv2.INTER_AREA).reshape(s, s, 3), cv2.resize(y, (s, s), interpolation=cv2.INTER_AREA).reshape(s, s)))
    f = lvl[-1][0] / np.maximum(lvl[-1][1], 1e-6)[..., None]
    for x, y in lvl[-2::-1]: s = x.shape[0]; f = cv2.resize(f, (s, s), interpolation=cv2.INTER_LINEAR).reshape(s, s, 3); f = np.where((y > 1e-3)[..., None], x / np.maximum(y, 1e-6)[..., None], f)
    s8 = srgb(np.clip(f, 0, 1)) * 255; s8 = s8 + (s8 - bl(s8, 1.0)) * 0.35
    cv2.imwrite(f"{D}/{g}_hero_1024.png", np.round(np.clip(s8, 0, 255)).astype(np.uint8)[..., ::-1]); print("TEX", g, {k: int((idm == v).sum() / len(idm) * 100) for k, v in dict(skin=1, hair=2, cloth=3, gold=4, prop=5, face=6).items()}, flush=True)


for g in sys.argv[2:]: one(g)
