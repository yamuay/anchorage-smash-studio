#!/usr/bin/env python3
"""REAL-RAIL-HWY-001: 地図どおりの街の、西鉄・JR・新幹線・都市高速の中心線を作る。

    python scripts/gen-real-lines.py            src/shared/RealLinesData.luau を書く
    python scripts/gen-real-lines.py --check    表が新しいか・4 つの路線が街のはしからはしまであるか（CI）

もとは assets/geo/fukuoka_lines.geojson（国土交通省 国土数値情報 N02 鉄道・N06 高速道路。CC BY 4.0）。
PLATEAU から作った数字は使わない（Git に入れない決まり。assets/studio/real_city/README.md）。
出る数字は街の地図の m（x = 東・y = 北。起点は北緯 33.5945 東経 130.3895。src/shared/RealLinkMap.luau と同じ式）を 10 倍した整数。
点の間は STEP m。建物をよける細かいずらしは、ゲームが始まる時に src/shared/RealLines.luau がする。
"""
import json
import math
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "assets/geo/fukuoka_lines.geojson"
OUT = ROOT / "src/shared/RealLinesData.luau"
STEP = 20.0
# 街の四角（Config.FUKUOKA_TOWN.REALMAP.SIZE を m にした物）
M = 1 / 0.28
X0, X1, Y0, Y1 = -14285 / M - 400, 14285 / M - 400, -5714 / M - 400, 5714 / M - 400
# 街の壁の外へのばす長さ（m）。南と東は、となりの地区への道（壁から 140 m・224 m 先）の手前まで
OUT_N, OUT_S, OUT_E, OUT_W = 200, 100, 140, 200

LA0, LO0 = 33.5945, 130.3895
E2, A = 6.69437999014e-3, 6378137.0
_s = math.sin(math.radians(LA0))
_n = A / math.sqrt(1 - E2 * _s * _s)
_m = A * (1 - E2) / (1 - E2 * _s * _s) ** 1.5
KX = math.radians(1) * _n * math.cos(math.radians(LA0))
KY = math.radians(1) * _m


def xy(p):
    return ((p[0] - LO0) * KX, (p[1] - LA0) * KY)


def dist(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def join(parts):
    """切れた線をつなぐ（同じ端の点どうし）。いちばん長くつながった線を返す"""
    parts = [list(p) for p in parts]
    done = True
    while done:
        done = False
        for i in range(len(parts)):
            for j in range(len(parts)):
                if i == j or done:
                    continue
                a, b = parts[i], parts[j]
                for bb in (b, b[::-1]):
                    if dist(a[-1], bb[0]) < 1.5:
                        parts[i] = a + bb[1:]
                        del parts[j]
                        done = True
                        break
            if done:
                break
    return max(parts, key=lambda p: sum(dist(u, v) for u, v in zip(p, p[1:])))


def clean(p, least=6.0):
    out = [p[0]]
    for q in p[1:-1]:
        if dist(out[-1], q) >= least:
            out.append(q)
    return out + [p[-1]]


def curve(p, step=2.0):
    """点を全部通る、なめらかな線（centripetal Catmull-Rom）"""
    p = [(2 * p[0][0] - p[1][0], 2 * p[0][1] - p[1][1])] + p + [(2 * p[-1][0] - p[-2][0], 2 * p[-1][1] - p[-2][1])]
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1 : i + 3]
        t0 = 0.0
        t1 = t0 + math.sqrt(dist(a, b))
        t2 = t1 + math.sqrt(dist(b, c))
        t3 = t2 + math.sqrt(dist(c, d))
        n = max(1, int(dist(b, c) / step))
        for k in range(n):
            t = t1 + (t2 - t1) * k / n
            q = []
            for ax in (0, 1):
                a1 = (t1 - t) / (t1 - t0) * a[ax] + (t - t0) / (t1 - t0) * b[ax]
                a2 = (t2 - t) / (t2 - t1) * b[ax] + (t - t1) / (t2 - t1) * c[ax]
                a3 = (t3 - t) / (t3 - t2) * c[ax] + (t - t2) / (t3 - t2) * d[ax]
                b1 = (t2 - t) / (t2 - t0) * a1 + (t - t0) / (t2 - t0) * a2
                b2 = (t3 - t) / (t3 - t1) * a2 + (t - t1) / (t3 - t1) * a3
                q.append((t2 - t) / (t2 - t1) * b1 + (t - t1) / (t2 - t1) * b2)
            out.append(tuple(q))
    return out + [p[-2]]


def resample(p, step):
    cum = [0.0]
    for a, b in zip(p, p[1:]):
        cum.append(cum[-1] + dist(a, b))
    n = max(1, round(cum[-1] / step))
    out, j = [], 0
    for i in range(n + 1):
        s = cum[-1] * i / n
        while j < len(cum) - 2 and cum[j + 1] < s:
            j += 1
        t = (s - cum[j]) / max(1e-9, cum[j + 1] - cum[j])
        out.append((p[j][0] + (p[j + 1][0] - p[j][0]) * t, p[j][1] + (p[j + 1][1] - p[j][1]) * t))
    return out


def smooth(p, sigma, step):
    r = int(3 * sigma / step)
    w = [math.exp(-0.5 * (k * step / sigma) ** 2) for k in range(-r, r + 1)]
    out = []
    for i in range(len(p)):
        rr = min(r, i, len(p) - 1 - i)
        ws = w[r - rr : r + rr + 1]
        t = sum(ws)
        out.append(tuple(sum(ws[k] * p[i - rr + k][ax] for k in range(2 * rr + 1)) / t for ax in (0, 1)))
    return out


def trim(p, north=OUT_N):
    """街の四角（外へのばす分をふくむ）に入っている、いちばん長いつづき"""
    best, now = [], []
    for q in p:
        if X0 - OUT_W <= q[0] <= X1 + OUT_E and Y0 - OUT_S <= q[1] <= Y1 + north:
            now.append(q)
        else:
            best, now = max(best, now, key=len), []
    return max(best, now, key=len)


def load(kind, name=None):
    data = json.loads(SRC.read_text(encoding="utf-8"))
    return [[xy(c) for c in f["geometry"]["coordinates"]] for f in data["features"] if f["properties"]["kind"] == kind and name in (None, f["properties"]["name"])]


def build():
    out = {}
    # 西鉄: 天神（駅ビルの中）→ 南
    nishi = join(load("nishitetsu"))
    if nishi[0][1] < nishi[-1][1]:
        nishi.reverse()
    out["nishitetsu"] = (nishi, 20)
    # JR と新幹線: 北 → 南。博多駅で 2 本に分かれて数えてある所は、2 本のまん中
    jr = load("jr")
    north = max(jr, key=lambda p: min(q[1] for q in p) + (0 if len(p) > 10 else -9999))
    if north[0][1] < north[-1][1]:
        north.reverse()
    south = min((p for p in jr if len(p) > 10 and max(q[1] for q in p) < 0 and max(q[1] for q in p) > -2000), key=lambda p: min(q[1] for q in p))
    if south[0][1] < south[-1][1]:
        south.reverse()

    def strand(east):
        picks = [p if p[0][1] > p[-1][1] else p[::-1] for p in jr if len(p) in (6, 7, 9) and -1200 < p[0][1] < 50 and -1200 < p[-1][1] < 50]
        a = [p for p in picks if p[0][1] > -50]
        b = [p for p in picks if p[-1][1] < -1000]
        key = lambda p: sum(q[0] for q in p) / len(p)
        pick = max if east else min
        return pick(a, key=key) + pick(b, key=key)

    def at(p, y):
        for a, b in zip(p, p[1:]):
            if min(a[1], b[1]) <= y <= max(a[1], b[1]) and a[1] != b[1]:
                return a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1])
        return None

    e, w = strand(True), strand(False)
    mid = []
    for k in range(1, 27):
        y = north[-1][1] + (south[0][1] - north[-1][1]) * k / 27
        u, v = at(e, y), at(w, y)
        if u is not None and v is not None:
            mid.append(((u + v) / 2, y))
    out["jr"] = (north + mid + south, 30)
    shin = [p if p[0][1] > p[-1][1] else p[::-1] for p in load("shinkansen", "山陽新幹線")]
    hakata = [p if p[0][1] > p[-1][1] else p[::-1] for p in load("shinkansen", "博多南線")]
    out["shinkansen"] = (join(shin + [max(hakata, key=len)]), 30)
    if out["shinkansen"][0][0][1] < out["shinkansen"][0][-1][1]:
        out["shinkansen"][0].reverse()
    # 都市高速: 1 号線（西 → 千鳥橋）→ 2 号線（千鳥橋 → 豊）。分かれ道は、街の中を走る方だけをつなぐ
    one = join([p for p in load("expressway", "福岡高速1号線")])
    if one[0][0] > one[-1][0]:
        one.reverse()
    two = join([p for p in load("expressway", "福岡高速2号線")])
    if two[0][0] > two[-1][0]:
        two.reverse()
    cut = min(range(len(one)), key=lambda i: dist(one[i], two[0]))
    out["expressway"] = (one[:cut] + two, 25)
    result = {}
    for k, (p, sigma) in out.items():
        q = smooth(resample(curve(clean(p)), 5.0), sigma, 5.0)
        # 都市高速の千鳥橋（1 号線と 2 号線のつなぎ目）は、街の北の壁の約 280 m 外にある
        result[k] = resample(trim(q, 500 if k == "expressway" else OUT_N), STEP)
    return result


def coverage(lines):
    """4 つとも、街のはしからはしまであるか。だめな所の文の一覧を返す"""
    bad = []
    spans = {  # 路線: (どの向き, はじめ, おわり)
        "nishitetsu": (1, -560, Y0),
        "jr": (1, Y1, Y0),
        "shinkansen": (1, Y1, Y0),
        "expressway": (0, X0, X1),
    }
    for k, (ax, a, b) in spans.items():
        p = lines.get(k)
        if not p or len(p) < 20:
            bad.append("%s: 線が無い" % k)
            continue
        lo, hi = min(q[ax] for q in p), max(q[ax] for q in p)
        if lo > min(a, b) + 1 or hi < max(a, b) - 1:
            bad.append("%s: %.0f〜%.0f m しか無い（%.0f〜%.0f がいる）" % (k, lo, hi, min(a, b), max(a, b)))
        for u, v in zip(p, p[1:]):
            if not 15 < dist(u, v) < 25:
                bad.append("%s: 点の間が %.1f m" % (k, dist(u, v)))
                break
        for u, v, w in zip(p, p[1:], p[2:]):
            t = abs(math.remainder(math.atan2(w[1] - v[1], w[0] - v[0]) - math.atan2(v[1] - u[1], v[0] - u[0]), 2 * math.pi))
            if math.degrees(t) > 14:
                bad.append("%s: 急な曲がり %.0f 度（%.0f, %.0f）" % (k, math.degrees(t), *v))
                break
    return bad


def render(lines):
    rows = [
        "-- REAL-RAIL-HWY-001: scripts/gen-real-lines.py が作る表（手で直さない）。西鉄・JR・新幹線・都市高速の中心線。",
        "-- 国土交通省 国土数値情報（鉄道データ N02-24・高速道路時系列データ N06-24・CC BY 4.0）を加工して作成。もとは assets/geo/fukuoka_lines.geojson",
        "-- { x, y, x, y, … }。地図の m（x = 東・y = 北・RealLinkMap と同じ起点）の 10 倍。点の間は約 20 m",
        "return {",
    ]
    for k in ("nishitetsu", "jr", "shinkansen", "expressway"):
        v = [str(round(c * 10)) for q in lines[k] for c in q]
        rows.append("\t%s = {" % k)
        for i in range(0, len(v), 24):
            rows.append("\t\t" + ", ".join(v[i : i + 24]) + ",")
        rows.append("\t},")
    return "\n".join(rows + ["}", ""])


def main(argv):
    lines = build()
    bad = coverage(lines)
    for k in list(lines):  # 1 本ずつぬいて、ぬけが見つかることも確かめる
        if not any(b.startswith(k) for b in coverage({j: p for j, p in lines.items() if j != k})):
            bad.append("self-test: %s がぬけても気づかない" % k)
    text = render(lines)
    if "--check" in argv:
        if not OUT.exists() or OUT.read_text(encoding="utf-8") != text:
            bad.append("RealLinesData.luau が古い。python scripts/gen-real-lines.py を流す")
    elif not bad:
        OUT.write_text(text, encoding="utf-8", newline="\n")
    for b in bad:
        print("NG", b)
    if not bad:
        print("OK " + " / ".join("%s %d 点 %.1f km" % (k, len(p), sum(dist(a, b) for a, b in zip(p, p[1:])) / 1000) for k, p in lines.items()))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
