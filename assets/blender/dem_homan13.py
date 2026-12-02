"""TOWN-030: 1/13 の新しい街の宝満山を、段々（9 段のケーキの形）から、標高データどおりの「続いた山はだ」に作り直すための表を作る。

出典: 標高 = AWS Open Data「Terrain Tiles」（Mapzen / Tilezen の terrarium 形式・ズーム 14・1 画素 約 8 m）。
  元のデータの出典は https://github.com/tilezen/joerd/blob/master/docs/attribution.md （日本の山は SRTM・GMTED など）。
  国土地理院の標高タイル（前の dem_homan.py が使った物）は、クラウドからも PC の作業場からも届かなかった（2026-12-02）ので、こちらを使う。
  数字は高さの形だけに使い、絵や写真は使わない。

使い方（ふつうの Python 3 + numpy + Pillow・Blender は使わない）:
    python3 -I assets/blender/dem_homan13.py <terrarium の PNG のフォルダ（t_<x>_<y>.png・ズーム 14）>
    PNG は https://s3.amazonaws.com/elevation-tiles-prod/terrarium/14/<x>/<y>.png （x 14132〜14136・y 6567〜6571 の 25 枚）
出力:
    src/shared/HomanShape13.json       当たり（Luau の Town13Dazaifu）と見た目（Blender の town13_dazaifu_kit.py）が同じ表を使う
    assets/blender/homan13_fine.json   見た目だけの細かい高さ（当たりの面から -0.35〜+0.6 の中におさえてある）

座標は今の街の座標（Luau の Town13Dazaifu と同じ。新しい街では z に +24）。山の中心 (100, 200)・てっぺんの高さ 45 は前と同じ。
しくみ:
  1. 山の中心から DIRS 方向・RINGS の輪の点（当たりの点）で、標高を読む。街の 1 stud = 実物 S m（よこ）。
     向き: 実物の「山頂 → 竈門神社の下宮」の向き（南西）が、街のふもとのお社の向き（200 度）に来るように回す（太宰府の側から、実物と同じ顔が見える）。
  2. 高さ = 45 ×（標高 − E0）/（山頂 − E0）。たては実物の約 3 倍（よこの大きさが区画に入らないため。段々の山のときと同じ高さ）。
     山頂より高い所（となりの仏頂山の尾根）は「肩」にする: 中心から外へ向かって高さが上がらない（くぼみ・穴を作らない）。
  3. ふもとのふち（高さ 0）は、前の 1 段目の形（HomanShape.json の tiers[1]）より外へ出さない（電車・車の道がそれを使っているため）。
  4. てっぺんの平ら（半径 SUMMIT_R・高さ 45）と、下宮の平らな台（前のふもとのお社の場所・高さ 5）を作る。
  5. 石段: 下宮の台のうしろから、南西の尾根をてっぺんの -z の側まで（板の点の列）。登り口の坂: 下宮の台の前（-z）から地面へ。
"""
import glob
import json
import math
import os
import random
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(ROOT, "..", ".."))
OUT = os.path.join(REPO, "src", "shared", "HomanShape13.json")
OUT_FINE = os.path.join(ROOT, "homan13_fine.json")
OLD = json.load(open(os.path.join(REPO, "src", "shared", "HomanShape.json"), encoding="utf-8"))
SOURCE = "AWS Open Data Terrain Tiles（Mapzen terrarium・ズーム 14）の標高を加工して作成"

ZOOM, TX0, TY0, NT = 14, 14132, 6567, 5
SUMMIT = (33.5424, 130.57224)  # 宝満山の山頂（この近くのいちばん高い点に合わせ直す）
SHIMOGU = (33.5325, 130.5456)  # 竈門神社 下宮のあたり（向きを決めるだけ）
CX, CZ, TOP = 100.0, 200.0, 45.0
DIRS = 24
RINGS = [0.0, 0.09, 0.2, 0.32, 0.45, 0.58, 0.71, 0.84, 1.0]  # てっぺんの平らのふち（0）→ ふもとのふち（1）
SUMMIT_R = 6.5  # てっぺんの平らの半径
S = 50.0  # 1 stud = 実物 50 m（よこ）
E0 = 160.0  # この標高を高さ 0 にする（下宮のあたりの高さ）
SHIMO = {"x": 50.62, "z": 182.03, "r": 8.6, "y": 5.0}  # 下宮の台（前のふもとのお社 MountainShrine と同じ場所・高さ）
SHIMO_ANGLE = 200.0  # 街での、山の中心 → 下宮の角度
STAIR_END = 250.0  # 石段がてっぺんに着く角度（前の石段と同じ・-z の側）
FACE_LIMIT = 54.0  # 当たりの三角形のいちばん急な角度（度）
MAX_SLOPE = 46.0  # 山はだのいちばん急な角度（度）
RATIO = (0.8, 1.12)  # 方向ごとの高さの比の範囲
CAP_POW = 1.1  # 上の線 TOP × (1 − t) ^ CAP_POW
FINE_DIRS, FINE_RINGS = 84, 28
FINE_UP, FINE_DOWN = 0.6, 0.35  # 見た目が当たりの面から出てよい長さ（上・下）


# ---------------------------------------------------------------- 標高
def load_dem(folder):
    H = np.zeros((NT * 256, NT * 256))
    for i in range(NT):
        for j in range(NT):
            a = np.asarray(Image.open(os.path.join(folder, "t_%d_%d.png" % (TX0 + i, TY0 + j))).convert("RGB")).astype(float)
            H[j * 256:(j + 1) * 256, i * 256:(i + 1) * 256] = a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768
    return H


def to_px(lat, lon):
    n = 2 ** ZOOM
    X = ((lon + 180) / 360 * n - TX0) * 256
    Y = ((1 - math.log(math.tan(math.radians(lat)) + 1 / math.cos(math.radians(lat))) / math.pi) / 2 * n - TY0) * 256
    return X, Y


def sampler(H):
    def at(X, Y):
        i, j = int(X), int(Y)
        fx, fy = X - i, Y - j
        return float(H[j, i] * (1 - fx) * (1 - fy) + H[j, i + 1] * fx * (1 - fy) + H[j + 1, i] * (1 - fx) * fy + H[j + 1, i + 1] * fx * fy)
    return at


# ---------------------------------------------------------------- 前の形（ふもとのふちの上限）
def old_r0(deg):
    row, n = OLD["tiers"][0], OLD["dirs"]
    t = (deg % 360) / (360.0 / n)
    i = int(t) % n
    a0, a1 = math.radians(360.0 * i / n), math.radians(360.0 * (i + 1) / n)
    p0 = (row[i] * math.cos(a0), row[i] * math.sin(a0))
    ex, ez = row[(i + 1) % n] * math.cos(a1) - p0[0], row[(i + 1) % n] * math.sin(a1) - p0[1]
    d = (math.cos(math.radians(deg)), math.sin(math.radians(deg)))
    den = d[0] * ez - d[1] * ex
    return (row[i] + row[(i + 1) % n]) / 2 if abs(den) < 1e-9 else (p0[0] * ez - p0[1] * ex) / den


def polar(r, deg):
    a = math.radians(deg)
    return CX + r * math.cos(a), CZ + r * math.sin(a)


# ---------------------------------------------------------------- 当たりの面（Luau と同じ三角形の分け方）
class Surface:
    """点 P[j][i]（輪 j・方向 i）。四角 (j,i)-(j,i+1)-(j+1,i+1)-(j+1,i) は、対角線 (j,i)-(j+1,i+1) で 2 つの三角形に分ける。
    輪 0 の内側は、てっぺんの平ら（高さ TOP の多角形）"""

    def __init__(self, edge, heights):
        self.edge, self.h = edge, heights
        self.P = [[(polar(SUMMIT_R + RINGS[j] * (edge[i] - SUMMIT_R), 360.0 * i / DIRS), heights[j][i]) for i in range(DIRS)] for j in range(len(RINGS))]

    def tris(self):
        out = []
        for j in range(len(RINGS) - 1):
            for i in range(DIRS):
                i1 = (i + 1) % DIRS
                a, b, c, d = self.P[j][i], self.P[j][i1], self.P[j + 1][i1], self.P[j + 1][i]
                out.append((a, b, c))
                out.append((a, c, d))
        return out

    def height(self, x, z):
        """(x, z) の当たりの面の高さ（山の外なら None）"""
        if math.hypot(x - CX, z - CZ) <= SUMMIT_R - 0.01:
            return TOP
        for (a, b, c) in self.tris_cache:
            (ax, az), (bx, bz), (qx, qz) = a[0], b[0], c[0]
            den = (bz - qz) * (ax - qx) + (qx - bx) * (az - qz)
            if abs(den) < 1e-12:
                continue
            u = ((bz - qz) * (x - qx) + (qx - bx) * (z - qz)) / den
            v = ((qz - az) * (x - qx) + (ax - qx) * (z - qz)) / den
            w = 1 - u - v
            if u >= -1e-6 and v >= -1e-6 and w >= -1e-6:
                return u * a[1] + v * b[1] + w * c[1]
        # てっぺんの平らの多角形のすき間（輪 0 の辺の内側）
        if math.hypot(x - CX, z - CZ) < SUMMIT_R + 0.5:
            return TOP
        return None

    def finish(self):
        self.tris_cache = self.tris()
        return self


def steepest(surf):
    """当たりの面で、いちばん急な三角形の角度（度）"""
    st = 0.0
    for (a, b, c) in surf.tris_cache:
        A = np.array([a[0][0], a[1], a[0][1]])
        B = np.array([b[0][0], b[1], b[0][1]])
        C = np.array([c[0][0], c[1], c[0][1]])
        n = np.cross(B - A, C - A)
        if np.linalg.norm(n) > 1e-9:
            st = max(st, float(math.degrees(math.acos(abs(n[1]) / np.linalg.norm(n)))))
    return st


def smooth_dirs(row, k=1):
    for _ in range(k):
        row = [(row[i - 1] + 2 * row[i] + row[(i + 1) % len(row)]) / 4 for i in range(len(row))]
    return row


def main():
    H = load_dem(sys.argv[1])
    at = sampler(H)
    # 山頂の画素を、近くのいちばん高い点に合わせる
    X0, Y0 = to_px(*SUMMIT)
    win = H[int(Y0) - 10:int(Y0) + 11, int(X0) - 10:int(X0) + 11]
    jj, ii = np.unravel_index(np.argmax(win), win.shape)
    PX, PY = int(X0) - 10 + ii, int(Y0) - 10 + jj
    ET = float(H[PY, PX])
    mpp = 40075016.686 * math.cos(math.radians(SUMMIT[0])) / (2 ** ZOOM) / 256  # 1 画素の長さ（m）
    sx, sy = to_px(*SHIMOGU)
    real_bearing = math.degrees(math.atan2(-(sy - PY), sx - PX))  # 東 0・北 90
    PHI = SHIMO_ANGLE - real_bearing  # 実物の方角 + PHI = 街の角度
    print("summit px", PX, PY, "elev", round(ET, 1), "m/px", round(mpp, 2), "shimogu bearing", round(real_bearing, 1), "rotate", round(PHI, 1))

    def elev_game(r, deg):
        a = math.radians(deg - PHI)
        d = r * S / mpp
        return at(PX + d * math.cos(a), PY - d * math.sin(a))

    def h_of(e):
        return TOP * min(1.0, max(0.0, (e - E0) / (ET - E0)))

    # ふもとのふち = 前の 1 段目の形（これも標高から作った形）の少し内側。山の大きさは前と同じ（電車・車の道がこの形をよけている）
    edge = [old_r0(360.0 * i / DIRS) - 0.6 for i in range(DIRS)]

    def raw_col(ts, edge_i, deg):
        """方向 deg の、標高そのままの高さの列（外へ向かって上がらない＝仏頂山の尾根は肩になる）"""
        out, prev = [], TOP
        for t in ts:
            r = SUMMIT_R + t * (edge_i - SUMMIT_R)
            prev = min(prev, h_of(elev_game(r, deg))) if t > 0 else TOP
            out.append(prev)
        return out

    # 全部の方向の平均の断面。方向ごとの比（その方向の標高 ÷ 平均）で、尾根を高く・谷を低くする
    TT = [k / 200 for k in range(201)]
    raws = [raw_col(TT, edge[i], 360.0 * i / DIRS) for i in range(DIRS)]
    P = [sum(r[k] for r in raws) / DIRS for k in range(len(TT))]

    def interp(arr, t):
        x = min(len(TT) - 1.0, max(0.0, t * 200))
        k = min(len(TT) - 2, int(x))
        return arr[k] * (k + 1 - x) + arr[k + 1] * (x - k)

    def column(i, ts, edge_i, deg):
        """方向 deg の高さの列 = 三角の山の断面 TOP ×（1 − t）^ CAP_POW ×（その方向の標高 ÷ 平均の標高。RATIO の中）。
        実物も、南（太宰府）から見ると三角に近い山。高さ 45・ふもとまで約 40 studs なので、平均 約 48 度の山はだになる"""
        raw = raw_col(ts, edge_i, deg)
        hs, prev = [], TOP
        for t, rv in zip(ts, raw):
            if t <= 0:
                h = TOP
            elif t >= 1:
                h = 0.0
            else:
                ratio = min(RATIO[1], max(RATIO[0], rv / max(0.5, interp(P, t))))
                # ratio の効きは、てっぺんとふもとで小さく、中ほどで大きく（てっぺんの平らとふちの高さ 0 は動かさない）
                k = math.sin(math.pi * min(1.0, t * 1.4)) if t < 1 / 1.4 else 1.0
                k = min(1.0, max(0.0, k)) if t < 0.36 else 1.0
                h = min(prev, TOP * (1 - t) ** CAP_POW * (1 + (ratio - 1) * k))
            hs.append(max(0.0, h))
            prev = h
        return hs

    cols = [column(i, RINGS, edge[i], 360.0 * i / DIRS) for i in range(DIRS)]
    heights = [[cols[i][j] for i in range(DIRS)] for j in range(len(RINGS))]
    for j in range(1, len(RINGS) - 1):
        heights[j] = smooth_dirs(heights[j])
    # 下宮の台: 台の中と、まわり 3 studs の当たりの点は、台より高くしない（台の上に山はだが出ない）
    def carve(hs, pts):
        for j in range(1, len(RINGS)):
            for i in range(DIRS):
                (x, z) = pts[j][i]
                if math.hypot(x - SHIMO["x"], z - SHIMO["z"]) < SHIMO["r"] + 6.5:
                    hs[j][i] = min(hs[j][i], SHIMO["y"] - 0.6)
    surf = Surface(edge, heights)
    carve(heights, [[p[0] for p in row] for row in surf.P])
    surf = Surface(edge, [[round(v, 2) for v in row] for row in heights]).finish()
    # 台のふちまで（半径 + 0.2）、三角形が台の上に出る所があれば、その三角形の点を下げる（遠い点をふくむ大きな三角形のため）
    pts2 = [[p[0] for p in row] for row in surf.P]
    for _ in range(40):
        bad = set()
        for k in range(720):
            a = 2 * math.pi * k / 720
            for rr in (SHIMO["r"] + 0.2, SHIMO["r"] * 0.75, SHIMO["r"] * 0.4):
                x, z = SHIMO["x"] + rr * math.cos(a), SHIMO["z"] + rr * math.sin(a)
                h = surf.height(x, z)
                if h is not None and h > SHIMO["y"] - 0.02:
                    for j in range(len(RINGS)):
                        for i in range(DIRS):
                            if math.hypot(pts2[j][i][0] - x, pts2[j][i][1] - z) < 16 and heights[j][i] > SHIMO["y"] - 0.6 and j > 0:
                                bad.add((j, i))
        if not bad:
            break
        for (j, i) in bad:
            heights[j][i] = max(0.0, heights[j][i] - 0.8)
        surf = Surface(edge, [[round(v, 2) for v in row] for row in heights]).finish()

    # 下宮の台の中は、当たりの面が台の上の面（5）より上に出ないこと
    worst = 0.0
    for k in range(400):
        a = random.Random(k).uniform(0, 2 * math.pi)
        rr = math.sqrt(random.Random(k + 999).random()) * (SHIMO["r"] - 0.5)
        h = surf.height(SHIMO["x"] + rr * math.cos(a), SHIMO["z"] + rr * math.sin(a))
        if h is not None:
            worst = max(worst, h - SHIMO["y"])
    print("shimogu pad: terrain above pad top by", round(worst, 2))

    # ---- 石段の点（下宮の台のうしろ → 南西の尾根 → てっぺんの -z の側）
    sh_r = math.hypot(SHIMO["x"] - CX, SHIMO["z"] - CZ)
    start = polar(sh_r - SHIMO["r"] + 0.8, SHIMO_ANGLE)
    stair = [{"x": round(start[0], 2), "z": round(start[1], 2), "y": SHIMO["y"]}]
    N = 16
    for q in range(1, N + 1):
        s = q / N
        deg = SHIMO_ANGLE + (STAIR_END - SHIMO_ANGLE) * (1 - (1 - s) ** 1.6)
        r = (sh_r - SHIMO["r"] - 1.5) * (1 - s) + (SUMMIT_R - 1.0) * s
        x, z = polar(r, deg)
        y = surf.height(x, z)
        # 石段は少し浮かせる（面の上 0.15）。板と板の間で面がふくらむ所は、面が床になる
        stair.append({"x": round(x, 2), "z": round(z, 2), "y": round((y if y is not None else 0) + 0.15, 2)})
    stair[-1]["y"] = TOP
    # 石段の点のあいだで、当たりの面が板の上に何 studs 出るか（大きいと石段がうまる）／板が面から何 studs 浮くか
    bury, float_ = 0.0, 0.0
    for a, b in zip(stair, stair[1:]):
        for k in range(1, 20):
            u = k / 20
            x, z, y = a["x"] + (b["x"] - a["x"]) * u, a["z"] + (b["z"] - a["z"]) * u, a["y"] + (b["y"] - a["y"]) * u
            h = surf.height(x, z)
            if h is not None:
                bury, float_ = max(bury, h - y), max(float_, y - h)
    slopes = [math.degrees(math.atan2(b["y"] - a["y"], math.hypot(b["x"] - a["x"], b["z"] - a["z"]))) for a, b in zip(stair, stair[1:])]
    print("stair bury", round(bury, 2), "float", round(float_, 2), "slopes", [round(s) for s in slopes])

    # ---- 登り口の坂（下宮の台の前 -z → 地面）。前の登り口（太宰府への道 z 153.5〜159.5）につながる
    entry = {"a": {"x": SHIMO["x"], "z": round(SHIMO["z"] - SHIMO["r"] - 12.0, 2), "y": 0.0},
             "b": {"x": SHIMO["x"], "z": round(SHIMO["z"] - SHIMO["r"] + 0.6, 2), "y": SHIMO["y"]}}

    # ---- 面のかたむき（いちばん急な三角形）
    steep = steepest(surf)
    print("steepest face", round(steep, 1), "deg")

    # ---- 木と、やぶ（石段・台のまわりはあける）
    def near_stair(x, z, m):
        for a, b in zip(stair, stair[1:]):
            ax, az, bx, bz = a["x"], a["z"], b["x"], b["z"]
            L2 = (bx - ax) ** 2 + (bz - az) ** 2
            u = max(0.0, min(1.0, ((x - ax) * (bx - ax) + (z - az) * (bz - az)) / L2)) if L2 > 0 else 0
            if math.hypot(x - (ax + (bx - ax) * u), z - (az + (bz - az) * u)) < m:
                return True
        return False

    def free(x, z, m):
        if near_stair(x, z, m) or math.hypot(x - SHIMO["x"], z - SHIMO["z"]) < SHIMO["r"] + m:
            return False
        if math.hypot(x - CX, z - CZ) < SUMMIT_R + 2:
            return False
        if abs(x - entry["a"]["x"]) < 3 + m and entry["a"]["z"] - 1 < z < entry["b"]["z"] + 1:
            return False
        return True

    rng = random.Random(20261202)
    trees = []
    tries = 0
    while len(trees) < 54 and tries < 8000:
        tries += 1
        i = rng.uniform(0, DIRS)
        deg = 360.0 * i / DIRS
        e = old_r0(deg)
        r = rng.uniform(SUMMIT_R + 6, e - 3)
        x, z = polar(r, deg)
        y = surf.height(x, z)
        if y is None or y < 1.0 or y > TOP - 6 or not free(x, z, 4.5):
            continue
        if any(math.hypot(x - t["x"], z - t["z"]) < 4.6 for t in trees):
            continue
        # 幹の当たり（直径 0.7）の下: まわり 0.6 の面のいちばん低い所（浮かないように）
        ys = [surf.height(x + 0.6 * math.cos(q), z + 0.6 * math.sin(q)) for q in (0, 1.6, 3.1, 4.7)]
        y0 = min([y] + [v for v in ys if v is not None])
        trees.append({"x": round(x, 2), "z": round(z, 2), "y": round(y0, 2), "s": round(rng.uniform(3.4, 4.6) * (1.0 if y < 25 else 0.8), 2),
                      "maple": bool(y < 22 and rng.random() < 0.3), "g": rng.randint(0, 20)})
    bushes = []
    tries = 0
    while len(bushes) < 50 and tries < 6000:
        tries += 1
        deg = rng.uniform(0, 360)
        r = rng.uniform(SUMMIT_R + 2, old_r0(deg) - 1)
        x, z = polar(r, deg)
        y = surf.height(x, z)
        if y is None or y < 0.3 or not free(x, z, 2.5):
            continue
        if any(math.hypot(x - b[1], z - b[2]) < 4.0 for b in bushes) or any(math.hypot(x - t["x"], z - t["z"]) < 3.0 for t in trees):
            continue
        yaw = math.degrees(math.atan2(-(z - CZ), x - CX))
        bushes.append(["bush", round(x, 2), round(z, 2), round(yaw, 1), round(rng.uniform(0.85, 1.05), 2), round(y - 0.15, 2)])

    data = {
        "_comment": "TOWN-030 宝満山（assets/blender/dem_homan13.py が書く）。座標 = 今の街の座標（新しい街は z + 24）。"
                    "当たり = 点 points[輪][方向] = [x, z, 高さ] の三角形（四角 (j,i)-(j,i+1)-(j+1,i+1)-(j+1,i) を対角線 (j,i)-(j+1,i+1) で分ける）＋てっぺんの平ら（輪 0 の多角形・高さ top）",
        "source": SOURCE, "summit_latlon": list(SUMMIT), "summit_elev_m": round(float(ET), 1), "zero_elev_m": E0, "m_per_stud": S, "rotate_deg": round(PHI, 1),
        "cx": CX, "cz": CZ, "top": TOP, "summit_r": SUMMIT_R, "dirs": DIRS, "rings": RINGS,
        "edge": [round(e, 2) for e in edge],
        "points": [[[round(p[0][0], 2), round(p[0][1], 2), p[1]] for p in row] for row in surf.P],
        "shimogu": SHIMO, "shimogu_angle": SHIMO_ANGLE,
        "stair": stair, "stair_width": 5.0, "entry": entry,
        "trees": trees, "bushes": bushes,
        "for_shrines_new_town": {
            "_comment": "竈門神社のスレッド用（新しい街の座標 = z + 24）",
            "upper_summit": {"x": CX, "z": CZ + 24, "y": TOP, "flat_r": SUMMIT_R, "front": "-z（石段が着く側）"},
            "lower_pad": {"x": SHIMO["x"], "z": round(SHIMO["z"] + 24, 2), "y": SHIMO["y"], "r": SHIMO["r"], "front": "-x（太宰府の側）"},
        },
        "checks": {"steepest_face_deg": round(steep, 1), "stair_slopes_deg": [round(s, 1) for s in slopes], "stair_bury": round(bury, 2), "stair_float": round(float_, 2),
                   "pad_terrain_above_top": round(worst, 2)},
    }
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(data, ensure_ascii=False, indent=1) + "\n")
    print("wrote", OUT, "trees", len(trees), "bushes", len(bushes))

    # ---- 見た目だけの細かい高さ（当たりの面から -FINE_DOWN〜+FINE_UP）
    fine_edge = []
    for q in range(FINE_DIRS):
        deg = 360.0 * q / FINE_DIRS
        t = deg / (360.0 / DIRS)
        i = int(t) % DIRS
        f = t - int(t)
        fine_edge.append(edge[i] * (1 - f) + edge[(i + 1) % DIRS] * f)
    fine = []
    ft = [k / (FINE_RINGS - 1) for k in range(FINE_RINGS)]
    raw = []
    for q in range(FINE_DIRS):
        deg = 360.0 * q / FINE_DIRS
        raw.append(column(q, ft, fine_edge[q], deg))
    for k in range(FINE_RINGS):
        row = []
        for q in range(FINE_DIRS):
            deg = 360.0 * q / FINE_DIRS
            r = SUMMIT_R + ft[k] * (fine_edge[q] - SUMMIT_R)
            x, z = polar(r, deg)
            hc = surf.height(x, z)
            if hc is None:
                # ふちの多角形の外（当たりの点の間）＝ 0
                hc = 0.0
            h = raw[q][k]
            h = max(hc - FINE_DOWN, min(hc + FINE_UP, h))
            if k == FINE_RINGS - 1:
                h = 0.0
            if math.hypot(x - SHIMO["x"], z - SHIMO["z"]) < SHIMO["r"] + 0.3:
                h = min(h, SHIMO["y"] - 0.1)
            row.append([round(x, 3), round(z, 3), round(h, 3), round(hc, 3)])
        fine.append(row)
    with open(OUT_FINE, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"_comment": "TOWN-030 宝満山の見た目の細かい高さ（dem_homan13.py が書く）。fine[輪][方向] = [x, z, 見た目の高さ, 当たりの高さ]",
                   "dirs": FINE_DIRS, "rings": FINE_RINGS, "fine": fine}, f, ensure_ascii=False)
        f.write("\n")
    print("wrote", OUT_FINE)


if __name__ == "__main__":
    main()
