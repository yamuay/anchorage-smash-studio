# TOWN-LM100 段階 1: 「今の街の中心はそのまま・新しい所は実際の距離と方角で」置く式（案A ＋ なめらかなずらし）。
# 1) どの所も project.py（案A）で街の座標に直す（proj）。
# 2) 今ある市内の 24 か所（海の中道の遠景を除く）は、今の場所のまま（オーナーが TOWN-038/039 で決めた見え方）。
#    その「今の場所 − proj」のずれを、近い所ほど強く、新しい所にもなめらかに足す（逆距離の重み）。
# 3) 中心から遠いほどずれを弱め（FADE_IN〜FADE_OUT studs）、遠い所は proj のまま（実際の距離と方角どおり）。
# 4) 市の外の地区（太宰府・宝満山・春日・糸島・宗像）は、地区ごと proj の場所へ動かす（まとまりのまま・回さない）。
import json, math
import landmarks100 as m
import project as P

MODE = "compact"  # 2026-12-10: 案A（sqrt）→ 案C（compact）。オーナー「全体的にプレースをコンパクトに」
FADE_IN, FADE_OUT = 200.0, 380.0
# 今の街の場所（LandmarkBook の at の 1 つ目）
NOW = {"lm_station": (-155.4, 90), "lm_canal": (-104.7, 79), "lm_yatai": (-86.6, 14), "lm_kushida": (-150, 26), "lm_sumiyoshi": (-215.5, 98),
       "lm_rakusui": (-199, 96.75), "lm_tochoji": (-99.5, 140), "lm_redbrick": (-93.2, 124), "lm_hakozaki": (-208, 35), "lm_airport": (-153, 135),
       "lm_fishmarket": (-48, 18), "lm_porttower": (-62, 6), "lm_yanagibashi": (-60, 59.25), "lm_tenjin": (5, 115), "lm_chikagai": (-10.3, 110),
       "lm_castle": (62.5, 140), "lm_ohori": (130, 103), "lm_artmuseum": (205, 175), "lm_yusentei": (240, 184), "lm_tower": (269, 100.9),
       "lm_dome": (219, 69), "lm_ezo": (268.5, 58), "lm_citymuseum": (265.9, 138), "lm_beach": (232, 10)}
# 市の外の地区（緯度経度は目安）と、今の基準の場所（地区を動かす量 = proj − 今）
OUTER = {
    "dazaifu": ("太宰府天満宮", 33.5196, 130.5352, (20, 205)),
    "homan": ("宝満山", 33.5424, 130.5722, (100, 224)),
    "kasuga": ("春日神社", 33.5300, 130.4700, (-59, 207)),
    "itoshima_futami": ("二見ヶ浦", 33.6440, 130.1950, (300, -4)),
    "itoshima_keya": ("芥屋の大門", 33.6000, 130.1220, (326, 0)),
    "itoshima_shiraito": ("白糸の滝", 33.4990, 130.2010, (330, 190)),
    "munakata": ("宗像大社", 33.8300, 130.5150, (-262, 175)),
    "miyajidake": ("宮地嶽神社", 33.7790, 130.4890, (-262, 10)),
}

def proj(la, lo):
    _, _, x, z = P.game(la, lo, MODE)
    return x, z

LL = {i: (la, lo) for i, n, a, la, lo, s in m.L}
ANCH = [(proj(*LL[i]), (NOW[i][0] - proj(*LL[i])[0], NOW[i][1] - proj(*LL[i])[1])) for i in NOW]

def place(la, lo):
    px, pz = proj(la, lo)
    sw = sx = sz = 0.0
    for (ax, az), (dx, dz) in ANCH:
        w = 1.0 / ((px - ax) ** 2 + (pz - az) ** 2 + 400.0)
        sw += w; sx += w * dx; sz += w * dz
    r = math.hypot(px, pz)
    f = 1.0 if r <= FADE_IN else max(0.0, 1.0 - (r - FADE_IN) / (FADE_OUT - FADE_IN))
    return px + f * sx / sw, pz + f * sz / sw, f

if __name__ == "__main__":
    rows = []
    for (i, n, a, la, lo, st) in m.L:
        if i in NOW:
            x, z, f = NOW[i][0], NOW[i][1], None
        elif i == "lm_uminaka":
            x, z = proj(la, lo); f = 0.0
        else:
            x, z, f = place(la, lo)
        d, b, _, _ = P.game(la, lo, MODE)
        rows.append(dict(id=i, name=n, area=a, status=st, km=round(d, 2), x=round(x, 1), z=round(z, 1), fade=None if f is None else round(f, 2)))
    outer = {}
    for k, (n, la, lo, now) in OUTER.items():
        x, z = proj(la, lo)
        outer[k] = dict(name=n, x=round(x, 1), z=round(z, 1), move=[round(x - now[0], 1), round(z - now[1], 1)])
    json.dump({"landmarks": rows, "outer": outer, "fade": [FADE_IN, FADE_OUT]}, open("placement_a.json", "w"), ensure_ascii=False, indent=1)
    for r in sorted(rows, key=lambda r: r["km"]):
        print(f'{r["km"]:6.2f} {r["status"]:5s} x{r["x"]:8.1f} z{r["z"]:8.1f} f={r["fade"]} {r["name"]}')
    for k, v in outer.items(): print(k, v)
