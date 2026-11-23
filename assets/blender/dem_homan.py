"""TOWN-003: 宝満山の段々の形を、国土地理院の標高タイル（DEM10B）の等高線から作る。

出典: 国土地理院 標高タイル（https://maps.gsi.go.jp/development/ichiran.html#dem）。国土地理院コンテンツ利用規約に従い、出典を示して加工・利用している。

使い方（ふつうの Python・Blender は使わない）:
    python -I assets/blender/dem_homan.py <標高タイルのフォルダ（dem_14_<x>_<y>.txt）>
    → src/shared/HomanShape.json（Luau の当たりと Blender の見た目が同じ表を使う）

しくみ: 山頂から DIRS 方向に線をのばし、各段の標高（LEVELS）より低くなる所までの長さを測る。
段ごとに、その長さを中央値でわった比（実物の山のでこぼこ）を、ゲームの段の半径 R にかける。
実物の高さ（約 860 m ＝ 230 studs）はそのままでは高すぎるので、高さは 1 段 5 studs・9 段のまま（のぼれる山）。
向き: 街の座標は x = -東・z = -北 なので、実物の方角 a（東 0 度・北 90 度）は街の角度 a + 180 度になる。
"""
import glob
import json
import math
import os
import random
import sys

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(ROOT, "..", "..", "src", "shared", "HomanShape.json"))
SOURCE = "国土地理院 標高タイル（DEM10B）を加工して作成"

SUMMIT = (33.5424, 130.57224)  # 宝満山の山頂（標高タイルでいちばん高い点の近く）
ZOOM = 14
DIRS = 24
LEVELS = [200, 270, 340, 410, 480, 550, 620, 690, 760]  # 段ごとの標高（m）。下の段ほど低い等高線
CX, CZ, STEP = 100, 200, 5  # 街での山の中心・1 段の高さ
R = [50, 38, 33, 28.5, 24, 19.5, 15, 11, 7]  # 前の円柱の山の半径（段ごとの大きさの目安）
CLAMP = (0.8, 1.22)  # 実物の比をこの範囲におさえる（細長い尾根で山が街からはみ出さないように）
BOUNDS = (42.0, 188.0, 152.0, 248.0)  # 山が入ってよい範囲（太宰府の回廊・道・陸のはしをよける）
MIN_LEDGE = 2.6  # 段のふちの幅の最小（歩ける）
SUMMIT_MIN = 7.0  # てっぺんの段の半径の最小（岩・お社・看板）
STAIR = 250  # 石段の向き（街の角度）
SHRINE = 200  # ふもとのお社の向き
ENTRY = 225  # 登り口の坂・鳥居の向き


def load(folder):
    n = 2 ** ZOOM
    H = {}
    for f in glob.glob(os.path.join(folder, "dem_%d_*.txt" % ZOOM)):
        _, _, tx, ty = os.path.basename(f)[:-4].split("_")
        tx, ty = int(tx), int(ty)
        for j, line in enumerate(open(f).read().strip().split("\n")):
            for i, v in enumerate(line.split(",")):
                if v != "e":
                    H[(tx * 256 + i, ty * 256 + j)] = float(v)

    def elev(lat, lon):
        X = (lon + 180) / 360 * n * 256
        Y = (1 - math.log(math.tan(math.radians(lat)) + 1 / math.cos(math.radians(lat))) / math.pi) / 2 * n * 256
        i, j = int(X), int(Y)
        fx, fy = X - i, Y - j
        try:
            a, b, c, d = H[(i, j)], H[(i + 1, j)], H[(i, j + 1)], H[(i + 1, j + 1)]
        except KeyError:
            return None
        return a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy

    return elev


def rays(elev):
    lat0, lon0 = SUMMIT
    kx = 111320 * math.cos(math.radians(lat0))
    ky = 110940.0
    out = []
    for lev in LEVELS:
        row = []
        for k in range(DIRS):
            theta = 360.0 * k / DIRS  # 街の角度
            a = math.radians(theta - 180.0)  # 実物の方角（東 0・北 90）
            r = 0.0
            while r < 6000:
                e = elev(lat0 + math.sin(a) * r / ky, lon0 + math.cos(a) * r / kx)
                if e is None or e < lev:
                    break
                r += 10.0
            row.append(r)
        out.append(row)
    return out


def max_r_in_bounds(theta):
    a = math.radians(theta)
    c, s = math.cos(a), math.sin(a)
    lim = 1e9
    if c > 1e-6:
        lim = min(lim, (BOUNDS[1] - CX) / c)
    if c < -1e-6:
        lim = min(lim, (BOUNDS[0] - CX) / c)
    if s > 1e-6:
        lim = min(lim, (BOUNDS[3] - CZ) / s)
    if s < -1e-6:
        lim = min(lim, (BOUNDS[2] - CZ) / s)
    return lim


def r_at(row, deg):
    """方向ごとの半径の表から、角度 deg の半径（となりの方向の間は直線でつなぐ＝多角形の辺の上）"""
    t = (deg % 360) / (360.0 / DIRS)
    i = int(t) % DIRS
    f = t - int(t)
    a0 = math.radians(360.0 * i / DIRS)
    a1 = math.radians(360.0 * (i + 1) / DIRS)
    p0 = (row[i] * math.cos(a0), row[i] * math.sin(a0))
    p1 = (row[(i + 1) % DIRS] * math.cos(a1), row[(i + 1) % DIRS] * math.sin(a1))
    # 角度 deg の線と、辺 p0-p1 の交わる点までの長さ
    d = (math.cos(math.radians(deg)), math.sin(math.radians(deg)))
    ex, ez = p1[0] - p0[0], p1[1] - p0[1]
    den = d[0] * ez - d[1] * ex
    if abs(den) < 1e-9:
        return row[i] * (1 - f) + row[(i + 1) % DIRS] * f
    return (p0[0] * ez - p0[1] * ex) / den


def shape(real):
    tiers = []
    for k, row in enumerate(real):
        med = sorted(row)[len(row) // 2]
        f = [min(CLAMP[1], max(CLAMP[0], (v / med) if med > 0 else 1.0)) for v in row]
        # となりとならして、とげを小さくする
        f = [(f[i - 1] + 2 * f[i] + f[(i + 1) % DIRS]) / 4 for i in range(DIRS)]
        tiers.append([R[k] * f[i] for i in range(DIRS)])
    for i in range(DIRS):
        theta = 360.0 * i / DIRS
        tiers[0][i] = min(tiers[0][i], max_r_in_bounds(theta) - 1.0)
    # 上の段は下の段より MIN_LEDGE 以上内側。てっぺんは SUMMIT_MIN 以上
    for k in range(1, len(tiers)):
        for i in range(DIRS):
            tiers[k][i] = min(tiers[k][i], tiers[k - 1][i] - MIN_LEDGE)
    for i in range(DIRS):
        tiers[-1][i] = max(tiers[-1][i], SUMMIT_MIN)
        for k in range(len(tiers) - 2, -1, -1):
            tiers[k][i] = max(tiers[k][i], tiers[k + 1][i] + MIN_LEDGE)
    return [[round(v, 2) for v in row] for row in tiers]


def polar(r, deg):
    a = math.radians(deg)
    return CX + r * math.cos(a), CZ + r * math.sin(a)


def trees(tiers):
    """山の木（前の Luau と同じ数・同じ決め方。乱数は Python の種つき）。石段とお社のまわりは空ける"""
    rng = random.Random(20261123)
    counts = [9, 6, 5, 4, 3, 3, 2]
    out = []
    for k, n in enumerate(counts):
        placed, tries = 0, 0
        while placed < n and tries < 80:
            tries += 1
            deg = rng.uniform(0, 360)
            ro, ri = r_at(tiers[k], deg), r_at(tiers[k + 1], deg)
            if ro - ri < 3.2:
                continue
            r = ri + rng.uniform(1.4, ro - ri - 1.2)
            px, pz = polar(r, deg)
            sa = math.radians(STAIR)
            dx, dz = px - CX, pz - CZ
            along = dx * math.cos(sa) + dz * math.sin(sa)
            side = abs(dx * math.sin(sa) - dz * math.cos(sa))
            if along > 0 and side < 5.5:
                continue
            if k == 0 and 170 < deg < 240:
                continue
            s = rng.uniform(3.4, 4.6)
            out.append({"x": round(px, 2), "z": round(pz, 2), "k": k + 1, "s": round(s, 2), "maple": rng.random() < 0.2, "g": rng.randint(0, 20)})
            placed += 1
    return out


def main():
    elev = load(sys.argv[1])
    real = rays(elev)
    for lev, row in zip(LEVELS, real):
        print(lev, row)
    tiers = shape(real)
    r1s, r2s = r_at(tiers[0], SHRINE), r_at(tiers[1], SHRINE)
    data = {
        "source": SOURCE, "summit_latlon": list(SUMMIT), "levels_m": LEVELS,
        "cx": CX, "cz": CZ, "step": STEP, "dirs": DIRS, "tiers": tiers,
        "stair": STAIR, "shrine": SHRINE, "entry": ENTRY,
        "shrine_r": round((r1s + r2s) / 2, 2),  # ふもとのお社（1 段目の棚の真ん中）
        "entry_r": round(r_at(tiers[0], ENTRY), 2),
        "trees": trees(tiers),
    }
    print("shrine shelf", round(r1s, 2), round(r2s, 2), "entry r", data["entry_r"])
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(data, ensure_ascii=False, indent=1) + "\n")
    print("wrote", OUT)


if __name__ == "__main__":
    main()
