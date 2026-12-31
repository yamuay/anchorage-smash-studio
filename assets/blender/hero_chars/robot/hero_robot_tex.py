"""HERO-ROBOT（2/3）: 焼いた絵から、色・ノーマル・ラフネス・メタルの 4 枚を作る。
使い方: python hero_robot_tex.py <焼いた絵のフォルダ> [出力の大きさ]
順番: 形（ノーマル・曲率・厚み・AO）が先。そこから 塗りのはげ → 下ぬり → 地の鉄 → 錆 → すす・ほこり を計算する。
値: アルベドは sRGB 45〜235 の中・メタルは 0 か 1（ふちのぼかしだけ間）・ラフネス 0.25〜0.95。
模様は体の座標（pos）で作るので、UV の切れ目で模様が切れない。雨だれは体の上下の向きに流す。
"""
import sys
import cv2
import numpy as np
D = sys.argv[1]
rd = lambda n: cv2.imread(f"{D}/robot_{n}.png", cv2.IMREAD_UNCHANGED).astype(np.float32)[..., ::-1] / 65535
nor, ident, pos, aux, wn = rd("normal") * 2 - 1, rd("id"), rd("pos"), rd("aux"), rd("wn") * 2 - 1
ao, th, big = rd("ao")[..., 0], rd("thick")[..., 0], rd("bigao")[..., 0]
N = nor.shape[0]; OUT = int(sys.argv[2]) if len(sys.argv) > 2 else N
kind = np.clip((ident[..., 0] * 8).astype(int), 0, 6); rnd, chip = ident[..., 1], ident[..., 2]
mask = ident[..., 0] > 0.01
P = pos * 5.6 + np.array([-2.2, -0.2, -1.4], np.float32); up = wn[..., 2]  # Blender の z = 上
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

#        色               ラフネス メタル
MAT = [((224, 116, 38), 0.42, 0), ((66, 69, 75), 0.55, 0), ((168, 170, 174), 0.36, 1), ((226, 219, 202), 0.46, 0), ((240, 176, 62), 0.22, 0), ((52, 52, 54), 0.82, 0), ((110, 230, 205), 0.2, 0)]
col = np.array([lin(m[0]) for m in MAT])[kind]; rough = np.array([m[1] for m in MAT], np.float32)[kind]; metal = np.array([m[2] for m in MAT], np.float32)[kind]
paint = np.isin(kind, (0, 1, 3)).astype(np.float32); steel = (kind == 2).astype(np.float32); rub = (kind == 5).astype(np.float32); hard = paint + steel
n1, n2, n3, fine = fbm(1.1, 4, 1), fbm(5, 3, 5), fbm(18, 2, 9), noise(70, 12)
streak = fbm(9, 3, 15, (1, 0.09, 1))  # 上下にのびた模様（雨だれ）。pos の y = 上

# 塗りの色むら・日焼け（上の面ほど少し白い）・部品ごとの小さな色のちがい
col = col * (1 + 0.05 * n1 + 0.035 * n3 + 0.05 * (rnd - 0.5) * 2)[..., None]
fade = paint * st(up, 0.2, 1) * 0.10; col = mix(col, (240, 214, 186), fade)
# すり傷の光り方（ラフネスだけの指あと・ふきあと）
rough = rough + 0.07 * n2 * hard + 0.05 * n1

# 角のすれ: 下ぬり（灰色）→ 地の鉄
edge = st(cur + 0.5 * n2 + 0.3 * n3, 0.38, 0.75) * hard
prim = np.maximum(edge * 0.7, st(chip, 0.05, 0.35)) * paint
bare = np.maximum(st(chip, 0.45, 0.75), st(cur + 0.6 * n2 + 0.3 * n3, 0.70, 0.95) * 0.9) * paint
col = mix(col, (150, 142, 132), prim * 0.8); rough += prim * 0.12
col = mix(col, (158, 156, 154), bare); metal = np.maximum(metal, st(bare, 0.35, 0.65)); rough = rough * (1 - bare) + bare * (0.44 + 0.08 * n3)
shine = steel * st(cur, 0.3, 1.2); col = mix(col, (205, 206, 208), shine * 0.5); rough -= shine * 0.1

# 錆: はげた所の下がわ・くぼみ・ボルトのまわりから
near = bl(np.maximum(bare, steel * 0.35), 3)
rust = st(near * 1.1 + 0.55 * n2 + 0.45 * n1 + 0.35 * (1 - ao) + 0.15 * n3 - 0.12 * up, 0.50, 0.85) * np.clip(hard, 0, 1) * (1 - 0.35 * steel)
rust = np.maximum(rust, st(streak + bl(near, 9) * 2.6, 0.55, 1.15) * paint * st(1 - np.abs(up), 0.3, 0.8) * 0.6)
rcol = lin((118, 66, 38)) + (lin((158, 92, 50)) - lin((118, 66, 38))) * st(n3 + n2, -0.6, 0.8)[..., None]
col = col + (rcol - col) * (rust * 0.8)[..., None]; metal *= 1 - st(rust, 0.25, 0.6); rough = rough * (1 - rust) + rust * 0.88

# すす・油: くぼみ・すじ・大きな AO（影そのものは 25% までしか色に入れない）
cav = np.clip(st(1 - ao, 0.2, 0.85) * 0.8 + gro * 1.0 + st(-cur, 0.35, 1.3) * 0.45, 0, 1)
grime = np.clip(cav * (0.75 + 0.3 * n2) + st(streak, 0.35, 1.0) * st(1 - np.abs(up), 0.3, 0.9) * 0.22 + st(1 - big, 0.45, 0.95) * 0.3, 0, 1)
col = mix(col, (46, 41, 37), grime * 0.62 * (1 - 0.4 * rub)); rough = rough + grime * 0.16; metal *= 1 - st(grime, 0.75, 1) * 0.5
# ほこり: 上を向いた面・足もと。うすい所（厚みの画像）は光が回るので少し明るく
dust = np.clip(st(up, 0.35, 0.95) * st(n1 + 0.5 * n2, -0.35, 0.8) * 0.34 + st(1.05 - P[..., 1], 0, 1.0) * st(n1 + 0.6 * n3, -0.6, 0.7) * 0.42, 0, 0.6) * st(big, 0.1, 0.6) * (kind != 4)
col = mix(col, (176, 160, 136), dust); rough = rough + dust * 0.3; metal *= 1 - dust * 0.8
col = col * (1 + 0.06 * st(1 - th, 0.3, 0.9) * paint)[..., None]
shade = (1 - 0.25 * (1 - ao)) * (1 - 0.30 * (1 - big)); col = col * shade[..., None]

# マイクロノーマル: 鋳物のざらつき（ゴム・錆・ほこりで強い）。画像の上でつくる細かい粒
r = np.random.default_rng(2).standard_normal((N, N)).astype(np.float32); h = bl(r, 0.55 * 1024 / N); h /= h.std(); a = (0.018 + 0.05 * rust + 0.035 * dust + 0.04 * rub)
gx, gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * a, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * a
nor = nor.copy(); nor[..., 0] -= gx; nor[..., 1] += gy
step = np.maximum(bare, 0); s = bl(step, 0.7); nor[..., 0] += (np.roll(s, -1, 1) - np.roll(s, 1, 1)) * 0.25; nor[..., 1] -= (np.roll(s, -1, 0) - np.roll(s, 1, 0)) * 0.25  # 塗りの段差
nor[..., 2] = np.maximum(nor[..., 2], 0.2); nor[~mask] = (0, 0, 1)

sm = lambda a, n: cv2.resize(a, (n, n), interpolation=cv2.INTER_AREA) if n != N else a
nor = sm(nor, OUT); nor /= np.linalg.norm(nor, axis=2, keepdims=True)
col[~mask] = lin((120, 90, 60)); H = OUT // 2 if OUT >= 2048 else OUT
srgb = lambda c: np.where(c <= 0.0031308, c * 12.92, 1.055 * np.clip(c, 1e-6, 1) ** (1 / 2.4) - 0.055)
c = np.clip(srgb(np.clip(sm(col, OUT), 0, 1)) * 255, 0, 255); ro, me = np.clip(sm(rough, H), 0.2, 0.97), np.clip(sm(metal, H), 0, 1)
w = lambda n, a: cv2.imwrite(f"{D}/hero_robot_{n}.png", np.round(a).astype(np.uint8))
w("color", c[..., ::-1]); w("normal", (nor * 0.5 + 0.5)[..., ::-1] * 255); w("roughness", ro * 255); w("metalness", me * 255)
m = sm(mask.astype(np.float32), OUT) > 0.99; q = c[m].max(1); mh = sm(mask.astype(np.float32), H) > 0.99
print("albedo 1/50/99%", [int(np.percentile(q, k)) for k in (1, 50, 99)], "rough", [round(float(np.percentile(ro[mh], k)), 2) for k in (1, 50, 99)], "metal>0.5", round(float((me[mh] > 0.5).mean()), 3), "rust", round(float((rust[mask] > 0.4).mean()), 3), "fill", round(float(mask.mean()), 3))
