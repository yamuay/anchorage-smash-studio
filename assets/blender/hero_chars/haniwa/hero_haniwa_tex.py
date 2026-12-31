"""HERO-HANIWA（2/3）: 焼いた絵から、種類ごとの色 5 枚（土・岩・かみなり・ボス・大王）と、共通のノーマル・ラフネス・メタルを作る。
使い方: python hero_haniwa_tex.py <焼いた絵のフォルダ> [出力の大きさ]
土の色は、本物のはにわの写真（ColBase J-21428）を測った色の範囲（明るい所 183,114,84・ふつう 157,96,70・こげ 119,83,67）に合わせる。
"""
import sys
import cv2
import numpy as np
D = sys.argv[1]
rd = lambda n: cv2.imread(f"{D}/haniwa_{n}.png", cv2.IMREAD_UNCHANGED).astype(np.float32)[..., ::-1] / 65535
nor, ident, pos, aux, wn = rd("normal") * 2 - 1, rd("id"), rd("pos"), rd("aux"), rd("wn") * 2 - 1
ao, th, big = rd("ao")[..., 0], rd("thick")[..., 0], np.minimum(rd("bigao")[..., 0] + (rd("id")[..., 0] >= 3 / 8) * 1.0, 1) * np.where(rd("id")[..., 0] >= 3 / 8, rd("bigao2")[..., 0], 1)
N = nor.shape[0]; OUT = int(sys.argv[2]) if len(sys.argv) > 2 else N
kind = np.clip((ident[..., 0] * 8).astype(int), 0, 6); rnd, chip = ident[..., 1], ident[..., 2]
mask = ident[..., 0] > 0.01
P = pos * 5.6 + np.array([-2.2, -0.2, -1.4], np.float32); up = wn[..., 2]  # Blender の z = 上
CR = aux[..., 1]
cur, gro = (aux[..., 0] - 0.5) * 4, aux[..., 1]
lin = lambda c: ((np.array(c, np.float32) / 255 + 0.055) / 1.055) ** 2.4
st = lambda a, lo, hi: np.clip((a - lo) / (hi - lo), 0, 1)
LAT = np.random.default_rng(23).random((64, 64, 64)).astype(np.float32)


def noise(f, seed=0, squash=(1, 1, 1)):
    q = P * f * np.array(squash, np.float32) + seed * 13.7; i = np.floor(q).astype(np.int32); t = q - i; t = t * t * (3 - 2 * t); o = np.zeros(P.shape[:2], np.float32)
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = np.abs(1 - dx - t[..., 0]) * np.abs(1 - dy - t[..., 1]) * np.abs(1 - dz - t[..., 2]); o += w * LAT[(i[..., 0] + dx) & 63, (i[..., 1] + dy) & 63, (i[..., 2] + dz) & 63]
    return o * 2 - 1


fbm = lambda f, n, s, sq=(1, 1, 1): sum(noise(f * 2 ** k, s + k, sq) * 0.5 ** k for k in range(n)) / sum(0.5 ** k for k in range(n))
mix = lambda a, c, t: a + (lin(c) - a) * t[..., None]
bl = lambda a, s: cv2.GaussianBlur(a, (0, 0), s * N / 1024)


KING_BAND = (kind == 1) & (P[..., 1] > 1.5) & (P[..., 1] < 1.95) & (np.hypot(P[..., 0], P[..., 2]) > 1.05)
n1, n2, n3, fine = fbm(1.1, 4, 1), fbm(5, 3, 5), fbm(18, 2, 9), noise(70, 12)
brush = fbm(26, 2, 14, (1, 0.05, 1)); streak = fbm(8, 3, 15, (1, 0.09, 1)); cloud = st(fbm(0.75, 3, 19), 0.12, 0.42)
is_ = lambda k: (kind == k).astype(np.float32)
main, trim, hole, rock, moss, crown, ring = (is_(k) for k in range(7)); clay = main + trim
wear = st(cur + 0.5 * n2 + 0.3 * n3, 0.35, 0.8); cav = np.clip(st(1 - ao, 0.2, 0.85) * 0.8 + CR * 1.0 + st(-cur, 0.35, 1.3) * 0.5, 0, 1)
dust = np.clip(st(up, 0.35, 0.95) * st(n1 + 0.5 * n2, -0.35, 0.8) * 0.34 + st(1.0 - P[..., 1], 0, 1.0) * st(n1 + 0.6 * n3, -0.6, 0.7) * 0.34, 0, 0.55) * st(big, 0.1, 0.6)
shade = (1 - 0.25 * (1 - ao)) * (1 - 0.32 * (1 - big))
lay = lambda c, col2, t: c + (lin(col2) - c) * t[..., None]
# 種類: 本体・おび・焼きこげ・中の土（欠け）・よごれ・ほこり・色ぬりの残り方
KINDS = dict(
    clay=((182, 112, 78), (128, 76, 52), (112, 80, 66), (206, 146, 108), (62, 44, 36), (186, 160, 130), None),
    stone=((140, 143, 146), (100, 110, 102), (98, 102, 104), (178, 178, 174), (48, 52, 48), (160, 158, 140), None),
    thunder=((226, 182, 66), (112, 84, 40), (150, 104, 50), (196, 132, 92), (62, 48, 34), (206, 184, 134), 0.55),
    boss=((214, 164, 74), (52, 80, 148), (136, 92, 56), (192, 128, 90), (56, 44, 38), (196, 172, 130), 0.5),
    king=((218, 166, 72), (148, 48, 42), (138, 88, 52), (192, 126, 88), (58, 40, 34), (200, 172, 128), 0.5))
OUTS = {}
for name, (cm, ct, cb, ci, cd, cu, coat) in KINDS.items():
    col = np.zeros(P.shape, np.float32); col = lay(col, cm, main); col = lay(col, ct, trim)
    col = col * (1 + 0.09 * n1 + 0.06 * brush + 0.05 * n3 + 0.03 * fine + 0.05 * (rnd - 0.5))[..., None]
    if coat: col = lay(col, ci, st(0.7 * n2 + 0.5 * n1 + 0.35 * brush + wear * 0.5, 0.42, 0.62) * main * 0.85)  # ぬった色がはげて、下の土が出る
    col = lay(col, cb, cloud * clay * (0.35 if name == "stone" else 0.8))  # 焼きこげ（黒斑）
    if name == "stone": col = lay(col, (92, 116, 66), st(n1 * 0.8 + 0.6 * n2 + 0.6 * up + 0.4 * (1 - ao), 0.50, 0.95) * clay * 0.7)
    col = lay(col, ci, np.maximum(chip, wear * 0.45) * clay)
    col = lay(col, (20, 16, 14), hole)
    rc = lin((112, 118, 114)) * (1 + 0.22 * n1 + 0.16 * n2 + 0.12 * n3)[..., None]; rc = lay(rc, (168, 168, 160), np.maximum(chip, wear * 0.5)); rc = lay(rc, (88, 112, 62), st(n1 + 0.6 * n2 + 0.7 * up, 0.45, 0.95) * 0.8)
    mc = lin((92, 128, 62)) * (1 + 0.35 * n2 + 0.3 * n3)[..., None]; mc = lay(mc, (140, 158, 84), st(cur, 0.0, 1.0) * 0.6)
    gc = lin((232, 184, 84)) * (1 + 0.05 * n2)[..., None]; gc = lay(gc, (250, 220, 140), wear * 0.6)
    yc = lin((236, 206, 96)) * (1 + 0.05 * n2)[..., None]
    for m, c in ((rock, rc), (moss, mc), (crown, gc), (ring, yc)): col = col + (c - col) * m[..., None]
    grime = np.clip(cav * (0.75 + 0.3 * n2) + st(streak, 0.4, 1.0) * st(1 - np.abs(up), 0.3, 0.9) * 0.25 + st(1 - big, 0.45, 0.95) * 0.3, 0, 1) * (1 - hole)
    col = lay(col, cd, grime * 0.62); col = lay(col, cu, dust * (1 - hole)); col = col * shade[..., None]; OUTS["color_" + name] = col
grime = np.clip(cav, 0, 1)
rough = 0.80 + 0.06 * n2 + 0.05 * brush - wear * 0.05 + rock * 0.04 + moss * 0.14 + dust * 0.15 + grime * 0.06
rough = rough * (1 - crown - ring) + crown * (0.32 + 0.08 * n2 + grime * 0.4 + dust * 0.4) + ring * 0.35; metal = crown * (1 - st(grime, 0.5, 0.9)) * (1 - dust)
r = np.random.default_rng(2).standard_normal((N, N)).astype(np.float32); h = bl(r, 0.55 * 1024 / N); h /= h.std(); a = 0.055 * clay + 0.05 * rock + 0.08 * moss + 0.01
nor = nor.copy(); nor[..., 0] -= (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * a; nor[..., 1] += (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * a
nor[..., 2] = np.maximum(nor[..., 2], 0.2); nor[~mask] = (0, 0, 1)
sm = lambda a, n: cv2.resize(a, (n, n), interpolation=cv2.INTER_AREA) if n != N else a
nor = sm(nor, OUT); nor /= np.linalg.norm(nor, axis=2, keepdims=True); H = OUT // 2
srgb = lambda c: np.where(c <= 0.0031308, c * 12.92, 1.055 * np.clip(c, 1e-6, 1) ** (1 / 2.4) - 0.055)
w = lambda n, a: cv2.imwrite(f"{D}/hero_haniwa_{n}.png", np.round(np.clip(a, 0, 255)).astype(np.uint8))
mo = sm(mask.astype(np.float32), OUT) > 0.99; body = sm(clay, OUT) > 0.99
for n, col in OUTS.items():
    col[~mask] = lin((120, 90, 64)); c = srgb(np.clip(sm(col, OUT), 0, 1)) * 255; w(n, c[..., ::-1]); print(n, "albedo 1/50/99%", [int(np.percentile(c[mo].max(1), k)) for k in (1, 50, 99)], "clay median", np.median(c[body], 0).astype(int))
w("normal", (nor * 0.5 + 0.5)[..., ::-1] * 255); w("roughness", np.clip(sm(rough, H), 0.2, 0.97) * 255); w("metalness", np.clip(sm(metal, H), 0, 1) * 255)
