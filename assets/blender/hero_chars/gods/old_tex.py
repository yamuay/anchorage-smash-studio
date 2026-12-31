import sys, cv2, numpy as np
sys.argv, args = [sys.argv[0], sys.argv[1]], sys.argv[2:]
import hero_god_tex as H
st, bl, noise, fbm = H.st, H.bl, H.noise, H.fbm
D = sys.argv[1]


def dark_map(mask, d):
    o = np.zeros(mask.shape, np.float32); o[mask] = d; return o


for sp in args:
    g, png = sp.split("|"); m = np.load(f"{D}/{g}_maps.npz"); mask = m["mask"]; N = mask.shape[0]; s0 = cv2.imread(png)[..., ::-1].astype(np.float32) / 255; h = s0.shape[0]
    src = cv2.resize(s0, (N, N), interpolation=cv2.INTER_CUBIC); src = np.clip(src, 0, 1); src = np.where(src <= .04045, src / 12.92, ((src + .055) / 1.055) ** 2.4)
    C = src[mask]; P = m["pos"].astype(np.float32)[mask]; Nn = m["nor"].astype(np.float32)[mask]; P = (P - [0, 0, P[:, 2].min()]).astype(np.float32) * (3.2 / (np.percentile(P[:, 2], 99.5) - P[:, 2].min()))
    ax = m["aux"].astype(np.float32); w = bl(mask.astype(np.float32), 2.5) + 1e-4; ao, big = (bl(ax[..., k] * mask, 2.5)[mask] / w[mask] for k in (0, 1)); up = Nn[:, 2]
    hsv = cv2.cvtColor(np.clip(H.srgb(C), 0, 1)[None].astype(np.float32), cv2.COLOR_RGB2HSV)[0]; hue, sat, val = hsv.T
    gold = st(sat, .45, .65) * st(val, .55, .7) * st(hue, 34, 40) * (1 - st(hue, 54, 60)); dark = 1 - st(val, .12, .3); ink = dark if g not in ("kali",) else dark * 0
    if g in ("garuda",): gold = gold * 0.35
    n1, n2 = fbm(P, 1.8, 3, 1), fbm(P, 9, 3, 5); K = np.ones(len(P), np.float32)
    ro, _ = H.relief(H.soft, P, Nn); rf, hf = H.relief(H.fold, P, Nn); rg, _ = H.relief(H.hammer, P, Nn); low = 1 - st(P[:, 2], 1.7, 2.0)
    K += (np.clip(ro * .42, -.24, .24) * (1 - gold) + np.clip(rg * .8, -.4, .4) * gold + np.clip(rf * .95, -.36, .36) * low * (1 - gold)) * (1 - ink); K *= (1 - .22 * st(-hf / .034, .1, 1) * low * (1 - gold) * (1 - ink)) * (1 + (.04 * n1 + .02 * n2 + .02 * noise(P, 75, 21)) * (1 - ink))
    c = C * K[:, None]; t = up + .18 * n2; q = c * (0.82 + .42 * st(t, .15, .85) - .22 * np.exp(-((t - .02) / .16) ** 2))[:, None]; q += (np.exp(-((t - .34) / .1) ** 2) * .12)[:, None] * np.array([1, .86, .5], np.float32); q = np.maximum(q, c * .84); c = c + (q - c) * gold[:, None]
    sh = (.32 + .68 * ao) * (.72 + .28 * st(big, .1, .9)) * (.94 + .08 * up); sh = np.where(gold > .3, np.maximum(sh, .72), sh); c = c * (1 - (1 - sh)[:, None] * np.array([.88, 1, .95], np.float32))
    Q = H.comb(P); s1 = noise(Q, 38, 11) + .7 * noise(Q, 14, 12); hr = ink * st(P[:, 2], 1.6, 1.9) * (1 if g not in ("garuda", "ganesha", "coach", "brahma") else 0) * st(bl(cv2.resize((dark_map(mask, dark)), (N, N)), 9)[mask], .75, .95)
    c = c + (hr * (st(s1, 0, .9) * .035 + st(up, .3, .8) * .02))[:, None] * np.array([.95, .97, 1.08], np.float32)
    z = P[:, 2]; dust = st(.5 - z, 0, .5) * st(n1 + .5 * n2, -.5, .7) * .32; c = c + (np.array([.42, .34, .24], np.float32) - c) * (dust * (1 - ink))[:, None]
    o = src.copy(); o[mask] = np.clip(c, .003, .92); f = cv2.resize(o, (h, h), interpolation=cv2.INTER_AREA); wm = cv2.resize(mask.astype(np.float32), (h, h), interpolation=cv2.INTER_AREA)
    # 縮めた時に、つぎ目の外の明るい色がまざらないようにする
    a = np.zeros_like(src); a[mask] = o[mask]; a = cv2.resize(a, (h, h), interpolation=cv2.INTER_AREA) / np.maximum(wm, 1e-4)[..., None]; f = np.where(wm[..., None] > .02, a, f)
    e = f.copy(); k = wm > .02
    for _ in range(6): b = cv2.blur(e * k[..., None], (3, 3)); kk = cv2.blur(k.astype(np.float32), (3, 3)); nk = (kk > 0) & ~k; e[nk] = b[nk] / kk[nk][:, None]; k = k | nk
    cv2.imwrite(f"{D}/{g}_hero_1024.png", np.round(np.clip(H.srgb(np.clip(e, 0, 1)) * 255, 0, 255)).astype(np.uint8)[..., ::-1]); print("OLDTEX", g, h, "cover", round(float(mask.mean()), 2), "gold", round(float(gold.mean()), 2), flush=True)
