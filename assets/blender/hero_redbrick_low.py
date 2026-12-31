"""HERO-REDBRICK-001（3/3）: 赤れんがの館のローポリ（ゲームに入れる形）。大きさ・向き・基準点は今の redbrick_b と同じ（平面 22 × 13 m・のき 10.2 m・塔の先 18.5 m・正面 -Y）。
使い方: blender --background --factory-startup --python hero_redbrick_low.py -- <画像のフォルダ> <出力フォルダ> [preview]
出力: hero_redbrick.fbx（2 メッシュ: 壁 = れんがの画像・飾り = 帯のシート。1/13 の studs）・.json（点と面。Studio の試し用）・preview_*.png
・テクセル密度: 全部の面で約 233 px/m（1024 px = 4.4 m）。UV は「実物の長さ ÷ 4.4 m」で決めるので、面ごとに変わらない
・窓は壁から 0.18 m おくへ入る。角の石・帯は 1 こずつ欠けや出入りがあり、輪郭がまっすぐな線にならない
・AO は点の色に焼き、雨だれと足もとのよごれをかける（頂点カラー = 画像をふやさずに、くり返しを目立たなくする）
"""
import hashlib, json, math, os, random, sys
import bpy
import numpy as np
from mathutils import Vector, noise
A = sys.argv[sys.argv.index("--") + 1:]
TEX, OUT = os.path.abspath(A[0]), os.path.abspath(A[1]); PREVIEW = len(A) > 2
os.makedirs(OUT, exist_ok=True)
T, BH = 4.4, 4.2
K = (1 / 13) / 0.28
HX, HY, F1, F2, EAVE = 11.0, 6.5, 4.8, 9.4, 10.2
STEPS = ((3.9, 1.9), (3.7, 1.62), (3.5, 1.34), (3.3, 1.06), (3.1, 0.78))  # 入口の石段: はば・前への出（m）
bpy.ops.wm.read_factory_settings(use_empty=True)
R = random.Random(7)
V3 = Vector


class M:
    def __init__(self): self.v, self.f, self.uv, self.key = [], [], [], {}
    def vert(self, p):
        k = (round(p[0], 4), round(p[1], 4), round(p[2], 4))
        if k not in self.key: self.key[k] = len(self.v); self.v.append(k)
        return self.key[k]
    def poly(self, pts, uvs, out):
        pts = [V3(p) for p in pts]
        n = V3((0, 0, 0))
        for i in range(len(pts)): n += (pts[i] - pts[0]).cross(pts[(i + 1) % len(pts)] - pts[0])
        if n.length < 1e-7: return
        if n.dot(V3(out)) < 0: pts, uvs = pts[::-1], uvs[::-1]
        idx = [self.vert(p) for p in pts]
        keep = [i for i in range(len(idx)) if idx[i] != idx[i - 1]]
        if len(keep) < 3: return
        self.f.append([idx[i] for i in keep]); self.uv.append([uvs[i] for i in keep])


W, D = M(), M()  # W = れんがの壁・D = 帯のシート
STRIP = {"slate": (0.0, 1.2), "ashlar": (1.2, 1.65), "cornice": (1.65, 2.10), "smooth": (2.10, 2.40)}
CELL = {"window": (0.0, 2.4, 1.1, 2.0), "door": (1.1, 2.4, 1.6, 2.0), "copper": (2.7, 2.4, 1.1, 2.0), "iron": (3.88, 2.4, 0.5, 2.0)}


def cell_uv(c, a, b):
    x, y, w, h = CELL[c]; e = 0.004
    return ((x + e + a * (w - 2 * e)) / T, (y + e + b * (h - 2 * e)) / T)


def frame(n):
    """外向き n の面の、横の向き"""
    n = V3(n).normalized()
    if abs(n.z) > 0.9: return V3((1, 0, 0)), V3((0, 1, 0))
    r = V3((0, 0, 1)).cross(n).normalized(); return r, n.cross(r)


def brick_poly(pts, n):
    r, u = frame(n)
    W.poly(pts, [(V3(p).dot(r) / T, V3(p).dot(u) / BH) for p in pts], n)


def stone_poly(pts, n, strip=None, shift=0.0):
    """石の面。幅が 0.87 m より小さい石は、シートの 1 この石の中におさめる（目地が石のまん中に来ない）"""
    r, u = frame(n); a = [V3(p).dot(r) for p in pts]; b = [V3(p).dot(u) for p in pts]
    h, w = max(b) - min(b), max(a) - min(a)
    strip = strip or ("smooth" if h <= 0.31 else "ashlar")
    lo, hi = STRIP[strip]; s = min(1.0, (hi - lo - 0.012) / max(h, 1e-6))
    unit = 1.1 if strip == "smooth" else 0.88
    u0 = (R.randrange(4) * unit + (unit - w) / 2 - min(a)) if w < unit else shift
    D.poly(pts, [((x + u0) / T, (lo + 0.006 + (y - min(b)) * s) / T) for x, y in zip(a, b)], n)


def cut_box(x0, x1, y0, y1, z0, z1, c=0.012, chip=0.0, skip=(), strip=None, poly=None):
    """角を小さく落とした石。chip = 角が大きく欠ける見こみ（輪郭がくずれる）"""
    X, Y, Z = (x0, x1), (y0, y1), (z0, z1); lim = 0.45 * min(x1 - x0, y1 - y0, z1 - z0)
    cut = {}
    for i in range(8): cut[i] = [min(lim, c * R.uniform(0.7, 1.5) if R.random() > chip else R.uniform(0.035, 0.085)) for _ in range(3)]
    def P(i, ax):
        s = (i & 1, i >> 1 & 1, i >> 2 & 1); p = [X[s[0]], Y[s[1]], Z[s[2]]]
        p[ax] += cut[i][ax] * (1 if s[ax] == 0 else -1); return tuple(p)
    fn = poly or stone_poly
    for ax in range(3):
        o1, o2 = [a for a in range(3) if a != ax]
        for s in (0, 1):
            n = [0, 0, 0]; n[ax] = 1 if s else -1
            if tuple(n) in skip: continue
            ring = []
            for (a, b) in ((0, 0), (1, 0), (1, 1), (0, 1)):
                i = (s << ax) | (a << o1) | (b << o2)
                e1, e2 = P(i, o1), P(i, o2)  # 角の 2 点
                ring += [e2, e1] if (a, b) in ((0, 0), (1, 1)) else [e1, e2]
            fn(ring, n) if strip is None else stone_poly(ring, n, strip)
    for i in range(8):
        n = tuple(1 if i >> k & 1 else -1 for k in range(3))
        if any(all(q == 0 or q == n[k] for k, q in enumerate(sk)) for sk in skip): continue
        fn([P(i, 0), P(i, 1), P(i, 2)], n)


def splits(a, b, step, extra=()):
    n = max(1, math.ceil((b - a) / step - 1e-6)); q = sorted(set([round(a + (b - a) * i / n, 4) for i in range(n + 1)]))
    ex = [round(e, 4) for e in extra if a < e < b]
    return sorted(set([k for k in q if all(abs(k - e) > 0.25 for e in ex) or k in (round(a, 4), round(b, 4))] + ex))


def wall(o, n, length, z0, z1, opens, depth=0.18):
    """o = 左下（外から見て左）・n = 外向き。opens = [(横のまん中, 下, 幅, 高さ, 種類)]"""
    n = V3(n); r, _ = frame(n); o = V3(o)
    at = lambda s, z, d=0.0: tuple(o + r * s + V3((0, 0, z)) - n * d)
    ss = splits(0, length, 1.1, [e for c, _, w, _, _ in opens for e in (c - w / 2, c + w / 2)])
    zs = splits(z0, z1, 1.0, [e for _, b, _, h, _ in opens for e in (b, b + h)])
    for i in range(len(ss) - 1):
        for j in range(len(zs) - 1):
            ms, mz = (ss[i] + ss[i + 1]) / 2, (zs[j] + zs[j + 1]) / 2
            if any(abs(ms - c) < w / 2 and b < mz < b + h for c, b, w, h, _ in opens): continue
            brick_poly([at(ss[i], zs[j]), at(ss[i + 1], zs[j]), at(ss[i + 1], zs[j + 1]), at(ss[i], zs[j + 1])], n)
    for c, b, w, h, kind in opens:
        a0, a1, t = c - w / 2, c + w / 2, b + h
        brick_poly([at(a0, b), at(a0, t), at(a0, t, depth), at(a0, b, depth)], r)
        brick_poly([at(a1, b), at(a1, t), at(a1, t, depth), at(a1, b, depth)], -r)
        stone_poly([at(a0, t), at(a1, t), at(a1, t, depth), at(a0, t, depth)], (0, 0, -1), "smooth")
        stone_poly([at(a0, b), at(a1, b), at(a1, b, depth), at(a0, b, depth)], (0, 0, 1), "smooth")
        D.poly([at(a0, b, depth), at(a1, b, depth), at(a1, t, depth), at(a0, t, depth)], [cell_uv(kind, 0, 0), cell_uv(kind, 1, 0), cell_uv(kind, 1, 1), cell_uv(kind, 0, 1)], n)
        def slab(s0, s1, za, zb, pr, chip):
            p, q = V3(at(s0, za, 0.03)), V3(at(s1, zb, -pr))
            back = tuple(int(round(-k)) for k in n)
            cut_box(min(p.x, q.x), max(p.x, q.x), min(p.y, q.y), max(p.y, q.y), za, zb, 0.01, chip, (back,))
        if kind == "window":
            slab(a0 - 0.12, a1 + 0.12, b - 0.16, b, 0.13, 0.25)  # 窓台
            m = (a1 - a0 + 0.36) / 5  # まぐさ: 5 この石・まん中の要石だけ大きい
            for k in range(5):
                s0 = a0 - 0.18 + m * k
                slab(s0 + 0.004, s0 + m - 0.004, t, t + (0.42 if k == 2 else 0.30), 0.09 if k == 2 else 0.045, 0.18)


def band(x0, x1, y0, y1, z0, z1, out, strip, sides="fblr", step=1.76):
    """建物をまわる帯。石の長さごとに、出っぱりが少しずつちがう"""
    c = {"f": ((x0, y0), (x1, y0), (0, -1)), "b": ((x1, y1), (x0, y1), (0, 1)), "r": ((x1, y0), (x1, y1), (1, 0)), "l": ((x0, y1), (x0, y0), (-1, 0))}
    for s in sides:
        (ax, ay), (bx, by), n = c[s]; L = math.hypot(bx - ax, by - ay); k = max(1, round(L / step)); d = ((bx - ax) / L, (by - ay) / L)
        prev = None
        for i in range(k):
            o = out + R.uniform(-0.008, 0.008); a = -out if i == 0 else L * i / k; b = L + out if i == k - 1 else L * (i + 1) / k
            p = lambda t, q, z: (ax + d[0] * t + n[0] * q, ay + d[1] * t + n[1] * q, z)
            nn = (n[0], n[1], 0); ch = 0.03
            stone_poly([p(a, o, z0), p(b, o, z0), p(b, o, z1 - ch), p(a, o, z1 - ch)], nn, strip, 0.44 * i)
            stone_poly([p(a, o, z1 - ch), p(b, o, z1 - ch), p(b, o - ch, z1), p(a, o - ch, z1)], (n[0], n[1], 1), "smooth")
            stone_poly([p(a, o - ch, z1), p(b, o - ch, z1), p(b, -0.02, z1), p(a, -0.02, z1)], (0, 0, 1), "smooth")
            stone_poly([p(a, o, z0), p(b, o, z0), p(b, -0.02, z0), p(a, -0.02, z0)], (0, 0, -1), "smooth")


def cornice(x0, x1, y0, y1, z, sides="fblr"):
    band(x0, x1, y0, y1, z - 0.62, z - 0.45, 0.10, "smooth", sides)
    band(x0, x1, y0, y1, z - 0.45, z, 0.30, "cornice", sides)


def quoins(x, y, sx, sy, z0, z1):
    z, k = z0, 0
    while z < z1 - 0.2:
        h = min(0.42, z1 - z); a, b = (0.62, 0.36) if k % 2 == 0 else (0.36, 0.62); o = 0.05 + R.uniform(-0.012, 0.015)
        xs, ys = sorted((x + sx * o, x - sx * a)), sorted((y + sy * o, y - sy * b))
        cut_box(xs[0], xs[1], ys[0], ys[1], z + 0.006, z + h - 0.006, 0.014, 0.22, ((-sx, 0, 0), (0, -sy, 0)))
        z += h; k += 1


def slate(a0, a1, b0, b1, n, rows):
    """屋根の 1 面。a0-a1 = 下の辺・b0-b1 = 上の辺。段ごとに下のふちが 2 cm 浮く"""
    a0, a1, b0, b1, n = V3(a0), V3(a1), V3(b0), V3(b1), V3(n).normalized()
    r = (a1 - a0).normalized(); up = ((b0 + b1) / 2 - (a0 + a1) / 2); up = (up - r * up.dot(r)); L = up.length; up.normalize()
    for i in range(rows):
        t0, t1 = i / rows, (i + 1) / rows
        l0, l1, h0, h1 = a0.lerp(b0, t0) + n * 0.03, a1.lerp(b1, t0) + n * 0.03, a0.lerp(b0, t1), a1.lerp(b1, t1)
        sh = i * 0.77
        U = lambda p, v: (((p - a0).dot(r) + sh) / T, v / T)
        w = (l1 - l0).length; k = max(1, round(w / 2.2)); q = min(L / rows, 1.19)
        for j in range(k):
            p, s, g, e = l0.lerp(l1, j / k), l0.lerp(l1, (j + 1) / k), h0.lerp(h1, (j + 1) / k), h0.lerp(h1, j / k)
            wob = n * R.uniform(-0.008, 0.012)
            D.poly([p + wob, s + wob, g, e], [U(p, 0.005), U(s, 0.005), U(g, q), U(e, q)], n)
        D.poly([l0, l1, l1 - n * 0.03, l0 - n * 0.03], [U(l0, 0.0), U(l1, 0.0), U(l1, 0.03), U(l0, 0.03)], -up)


def beam(p, q, w, h, cell="copper"):
    """屋根のむねと角の金物（かまぼこ形）"""
    p, q = V3(p), V3(q); d = (q - p); L = d.length; d.normalize(); s = d.cross(V3((0, 0, 1))).normalized(); u = s.cross(d)
    pr = [(-w, -h), (-w * 0.6, h * 0.4), (0, h), (w * 0.6, h * 0.4), (w, -h)]
    k = max(1, round(L / 1.9))
    for i in range(k):
        a, b = p + d * L * i / k, p + d * L * (i + 1) / k
        for j in range(4):
            c0, c1 = pr[j], pr[j + 1]; P = [a + s * c0[0] + u * c0[1], b + s * c0[0] + u * c0[1], b + s * c1[0] + u * c1[1], a + s * c1[0] + u * c1[1]]
            m = (s * (c0[0] + c1[0]) + u * (c0[1] + c1[1] + h))
            D.poly(P, [cell_uv(cell, j / 4, 0), cell_uv(cell, j / 4, 1), cell_uv(cell, (j + 1) / 4, 1), cell_uv(cell, (j + 1) / 4, 0)], m)


def lathe(cx, cy, prof, seg, cell, spin=0.0):
    """回した形。prof = [(半径, 高さ)]"""
    for i in range(len(prof) - 1):
        (r0, z0), (r1, z1) = prof[i], prof[i + 1]
        for k in range(seg):
            a, b = 2 * math.pi * k / seg + spin, 2 * math.pi * (k + 1) / seg + spin
            P = [(cx + r0 * math.cos(a), cy + r0 * math.sin(a), z0), (cx + r0 * math.cos(b), cy + r0 * math.sin(b), z0), (cx + r1 * math.cos(b), cy + r1 * math.sin(b), z1), (cx + r1 * math.cos(a), cy + r1 * math.sin(a), z1)]
            m = (a + b) / 2; n = (math.cos(m) * (abs(z1 - z0) + 1e-3), math.sin(m) * (abs(z1 - z0) + 1e-3), (r0 - r1))
            if cell in STRIP: stone_poly(P, n, cell)
            else:
                e = (k % 4) / 4; f = i / max(1, len(prof) - 1); g = (i + 1) / max(1, len(prof) - 1)
                D.poly(P, [cell_uv(cell, e, f), cell_uv(cell, e + 0.25, f), cell_uv(cell, e + 0.25, g), cell_uv(cell, e, g)], n)


def build():
    tx, ty, ts, th = -HX - 0.3, -HY - 0.3, 5.5, 13.0  # 角の塔
    w1, w2 = (1.55, 2.2), (F1 + 0.95, 2.2)  # 窓の下・高さ
    WW = 1.21
    def rowx(xs, o): return [(x - o, b, WW, h, "window") for x in xs for b, h in (w1, w2)]
    # 正面（-Y・塔の右から）・右・うしろ・左
    fx = tx + ts
    front = [f for f in rowx([-3.6, -1.2, 1.2, 6.9, 9.3], fx)] + [(3.9 - fx, w2[0], WW, w2[1], "window"), (3.9 - fx, 0.9, 2.0, 2.45, "door")]
    wall((fx, -HY, 0), (0, -1, 0), HX - fx, 0, EAVE - 0.5, front)
    wall((HX, -HY, 0), (1, 0, 0), 2 * HY, 0, EAVE - 0.5, [(y + HY, b, WW, h, "window") for y in (-4.3, -1.45, 1.45, 4.3) for b, h in (w1, w2)])
    wall((HX, HY, 0), (0, 1, 0), 2 * HX, 0, EAVE - 0.5, [(HX - x, b, WW, h, "window") for x in (-9, -6, -3, 0, 3, 6, 9) for b, h in (w1, w2)])
    wall((-HX, HY, 0), (-1, 0, 0), HY - ty - ts, 0, EAVE - 0.5, [(HY - y, b, WW, h, "window") for y in (1.0, 4.2) for b, h in (w1, w2)])
    # 塔
    t3 = (EAVE + 0.75, 1.55)
    for o, n, full in (((tx, ty, 0), (0, -1, 0), 1), ((tx, ty + ts, 0), (-1, 0, 0), 1), ((tx + ts, ty, 0), (1, 0, 0), 0), ((tx + ts, ty + ts, 0), (0, 1, 0), 0)):
        rows = (w1, w2, t3) if full else (t3,)
        wall(o, n, ts, 0 if full else EAVE - 0.6, th, [(ts * q, b, WW * 0.9, h, "window") for q in (0.3, 0.7) for b, h in rows])
    # 台石・帯・軒
    band(-HX, HX, -HY, HY, 0, 0.45, 0.16, "ashlar"); band(-HX, HX, -HY, HY, 0.45, 0.9, 0.11, "ashlar")
    band(-HX, HX, -HY, HY, F1 - 0.12, F1 + 0.18, 0.08, "smooth")
    cornice(-HX, HX, -HY, HY, EAVE)
    X0, X1, Y0, Y1 = tx, tx + ts, ty, ty + ts
    band(X0, X1, Y0, Y1, 0, 0.45, 0.17, "ashlar", "fl"); band(X0, X1, Y0, Y1, 0.45, 0.9, 0.12, "ashlar", "fl")
    band(X0, X1, Y0, Y1, F1 - 0.12, F1 + 0.18, 0.09, "smooth", "fl"); band(X0, X1, Y0, Y1, EAVE - 0.35, EAVE, 0.12, "ashlar", "fl")
    cornice(X0, X1, Y0, Y1, th + 0.25)
    stone_poly([(X0 - .3, Y0 - .3, th + .25), (X1 + .3, Y0 - .3, th + .25), (X1 + .3, Y1 + .3, th + .25), (X0 - .3, Y1 + .3, th + .25)], (0, 0, 1), "smooth")
    for sx, sy in ((1, -1), (1, 1), (-1, 1)): quoins(sx * HX, sy * HY, sx, sy, 0.9, EAVE - 0.62)
    for x, y, sx, sy, z in ((X0, Y0, -1, -1, 0.9), (X1, Y0, 1, -1, 0.9), (X0, Y1, -1, 1, 0.9), (X1, Y1, 1, 1, EAVE + 0.5)): quoins(x, y, sx, sy, z, th - 0.37)
    # 屋根（寄棟）・むね・角
    e = 0.42; z = EAVE - 0.02; q = [(-HX - e, -HY - e, z), (HX + e, -HY - e, z), (HX + e, HY + e, z), (-HX - e, HY + e, z)]; g0, g1 = (-HX + 4.6, 0, EAVE + 5.0), (HX - 4.6, 0, EAVE + 5.0)
    slate(q[0], q[1], g0, g1, (0, -5, 6.9), 7); slate(q[2], q[3], g1, g0, (0, 5, 6.9), 7)
    slate(q[1], q[2], g1, g1, (5, 0, 5), 7); slate(q[3], q[0], g0, g0, (-5, 0, 5), 7)
    beam(g0, g1, 0.17, 0.10)
    for a, b in ((q[0], g0), (q[1], g1), (q[2], g1), (q[3], g0)): beam(a, b, 0.13, 0.08)
    # 屋根窓・えんとつ
    for x in (-1.2, 3.9, 8.0):
        y0, zb = -HY + 1.0, EAVE + 0.9
        cut_box(x - 0.85, x + 0.85, y0, y0 + 3.0, zb, zb + 1.75, 0.012, 0.2, ((0, 1, 0), (0, 0, 1), (0, 0, -1)), "smooth")
        D.poly([(x - .6, y0 - .02, zb + .12), (x + .6, y0 - .02, zb + .12), (x + .6, y0 - .02, zb + 1.6), (x - .6, y0 - .02, zb + 1.6)], [cell_uv("window", 0, .48), cell_uv("window", 1, .48), cell_uv("window", 1, 1), cell_uv("window", 0, 1)], (0, -1, 0))
        a, t = zb + 1.7, zb + 2.75
        stone_poly([(x - .95, y0 - .03, a), (x + .95, y0 - .03, a), (x, y0 - .03, t)], (0, -1, 0), "ashlar")
        for s in (-1, 1): slate(*(((x - 1.1, y0 + 3.9, a - .12), (x - 1.1, y0 - .22, a - .12), (x, y0 + 3.9, t), (x, y0 - .22, t)) if s < 0 else ((x + 1.1, y0 - .22, a - .12), (x + 1.1, y0 + 3.9, a - .12), (x, y0 - .22, t), (x, y0 + 3.9, t))), (s, 0, 1), 1)
        beam((x, y0 - .24, t), (x, y0 + 3.4, t), 0.09, 0.06)
    for x, y in ((3.4, 2.2), (-5.2, 1.6), (7.4, -0.2)):
        cut_box(x - .5, x + .5, y - .42, y + .42, EAVE + 2.0, EAVE + 6.3, 0.015, 0.3, ((0, 0, -1), (0, 0, 1)), None, brick_poly)
        cut_box(x - .62, x + .62, y - .54, y + .54, EAVE + 6.0, EAVE + 6.3, 0.02, 0.35, (), "smooth"); cut_box(x - .56, x + .56, y - .48, y + .48, EAVE + 6.3, EAVE + 6.5, 0.03, 0.3, ((0, 0, -1),), "smooth")
        for s in (-.24, .24): lathe(x + s, y, [(0.15, EAVE + 6.48), (0.13, EAVE + 7.0), (0.0, EAVE + 7.0)], 6, "iron")
    # 塔の上: 八角の台・ドーム・灯り台・先
    cx, cy, s8 = (X0 + X1) / 2, (Y0 + Y1) / 2, math.pi / 8; zt = th + 0.25
    lathe(cx, cy, [(2.75, zt), (2.75, zt + 0.35), (2.6, zt + 0.4), (2.6, zt + 0.95), (2.78, zt + 1.0), (2.78, zt + 1.15), (2.6, zt + 1.18)], 8, "smooth", s8)
    zd = zt + 1.18; lathe(cx, cy, [(2.6 * math.cos(a) ** 0.9, zd + 2.6 * math.sin(a)) for a in (0, .25, .5, .75, 1.0, 1.25)], 16, "copper", s8)
    zl = zd + 2.6 * math.sin(1.25)
    lathe(cx, cy, [(0.95, zl - .05), (0.95, zl + .12), (0.55, zl + .14), (0.55, zl + .55), (0.72, zl + .6), (0.45, zl + .8), (0.12, zl + .95), (0.06, zl + 1.2), (0.0, 18.5)], 8, "copper", s8)
    # 入口: 石段・柱・三角の飾り
    ex = 3.9
    for i, (w, dp) in enumerate(STEPS): cut_box(ex - w / 2, ex + w / 2, -HY - dp, -HY, i * .18, (i + 1) * .18, 0.012, 0.35, ((0, 0, -1), (0, 1, 0)), "smooth")
    for s in (-1, 1):
        x = ex + s * 1.28; zz = 0.9
        for k in range(5): h = 0.47; cut_box(x - .24, x + .24, -HY - .34 - R.uniform(0, .012), -HY, zz + .004, zz + h - .004, 0.015, 0.2, ((0, 1, 0),)); zz += h
        cut_box(x - .32, x + .32, -HY - .42, -HY, zz, zz + .22, 0.015, 0.25, ((0, 1, 0),), "smooth")
    z0 = zz + .22; cut_box(ex - 1.75, ex + 1.75, -HY - .46, -HY, z0, z0 + .4, 0.015, 0.2, ((0, 1, 0),), "cornice")
    P = lambda x, y, z: (ex + x, -HY + y, z0 + .4 + z)
    stone_poly([P(-1.6, -.3, 0), P(1.6, -.3, 0), P(0, -.3, .75)], (0, -1, 0), "ashlar")
    for s in (-1, 1):
        a, b = (s * 1.85, 0.0), (0, .87)
        stone_poly([P(a[0], -.5, a[1]), P(a[0], 0, a[1]), P(b[0], 0, b[1]), P(b[0], -.5, b[1])], (s * .4, 0, 1), "smooth")
        stone_poly([P(a[0], -.5, a[1]), P(b[0], -.5, b[1]), P(b[0], -.5, b[1] - .13), P(a[0] - s * .27, -.5, a[1])], (0, -1, 0), "smooth")
    # 雨どい（さびた鉄）
    for x, y, n in ((HX - .75, -HY - .09, -1), (HX - .75, HY + .09, 1), (-HX + .75, HY + .09, 1)):
        lathe(x, y, [(0.07, 0.1), (0.07, 3.3), (0.09, 3.32), (0.09, 3.44), (0.07, 3.46), (0.07, 6.6), (0.09, 6.62), (0.09, 6.74), (0.07, 6.76), (0.07, EAVE - .5)], 6, "iron")


def mesh(m, name):
    me = bpy.data.meshes.new(name); me.from_pydata(m.v, [], m.f)
    uv = me.uv_layers.new(name="UVMap"); uv.data.foreach_set("uv", [c for f in m.uv for p in f for c in p])
    # 屋根・ドームだけなめらか、石とれんがは角を立てる（30 度より大きい角 = ハードエッジ）
    for p in me.polygons: p.use_smooth = True
    me.set_sharp_from_angle(angle=math.radians(30))
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob); return ob


def material(ob, setname):
    mt = bpy.data.materials.new("hero_" + setname); mt.use_nodes = True; nt = mt.node_tree; b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    def tx(k):
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(f"{TEX}/hero_{setname}_{k}.png"); t.image.colorspace_settings.name = "sRGB" if k == "color" else "Non-Color"; return t.outputs[0]
    at = nt.nodes.new("ShaderNodeVertexColor"); at.layer_name = "Col"; mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; mx.inputs[0].default_value = 1
    nt.links.new(tx("color"), mx.inputs[6]); nt.links.new(at.outputs[0], mx.inputs[7]); nt.links.new(mx.outputs[2], b.inputs["Base Color"])
    nt.links.new(tx("roughness"), b.inputs["Roughness"]); nt.links.new(tx("metalness"), b.inputs["Metallic"])
    nm = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(tx("normal"), nm.inputs["Color"]); nt.links.new(nm.outputs[0], b.inputs["Normal"])
    ob.data.materials.clear(); ob.data.materials.append(mt)


build()
obs = [mesh(W, "hero_redbrick_wall"), mesh(D, "hero_redbrick_trim")]
sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"
# 点の色: AO（1.5 m）を焼いて、足もとのはね・軒の下の雨だれをかける
gp = bpy.data.meshes.new("g"); gp.from_pydata([(-40, -40, 0), (40, -40, 0), (40, 40, 0), (-40, 40, 0)], [], [(0, 1, 2, 3)]); ground = bpy.data.objects.new("g", gp); sc.collection.objects.link(ground)
world = bpy.data.worlds.new("w"); sc.world = world; world.light_settings.distance = 1.5
sc.cycles.samples = 48; sc.render.bake.target = "VERTEX_COLORS"
for ob in obs:
    ca = ob.data.color_attributes.new("Col", "BYTE_COLOR", "CORNER"); ob.data.color_attributes.active_color = ca; ob.data.color_attributes.render_color_index = 0
    mt = bpy.data.materials.new("t"); mt.use_nodes = True; ob.data.materials.append(mt)
    bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.bake(type="AO")
    n = len(ob.data.loops); c = np.empty(n * 4, np.float32); ca.data.foreach_get("color", c); ao = c.reshape(-1, 4)[:, 0]
    co = np.empty(len(ob.data.vertices) * 3, np.float32); ob.data.vertices.foreach_get("co", co); li = np.empty(n, np.int32); ob.data.loops.foreach_get("vertex_index", li); P = co.reshape(-1, 3)[li]
    nz = np.array([noise.noise(V3((p[0] * .45, p[1] * .45, p[2] * .3))) + .5 * noise.noise(V3((p[0] * 1.6, p[1] * 1.6, p[2] * .35))) for p in P], np.float32)
    foot = np.clip(1 - P[:, 2] / 1.1, 0, 1) * .22; eave = np.clip((P[:, 2] - EAVE + 2.6) / 2.2, 0, 1) * (P[:, 2] < EAVE - .3) * .10
    g = (0.66 + 0.34 * np.clip(ao, 0, 1) ** .8) * (1 - foot - eave) * (1 + .13 * nz)
    # 窓と扉はおくにあるので AO が強く出る。ガラスの映りこみが消えないように、よごれも影もかけすぎない
    uvs = np.empty(n * 2, np.float32); ob.data.uv_layers[0].data.foreach_get("uv", uvs); q = uvs.reshape(-1, 2) * T
    if ob is obs[1]: g = np.where((q[:, 0] < 2.7) & (q[:, 1] > 2.4), np.maximum(g, .92), g)
    col = np.stack([g, g * (1 - .06 * foot / .22), g * (1 - .12 * foot / .22), np.ones(n)], 1); col[:, :3] = np.clip(col[:, :3], .25, 1)
    ca.data.foreach_set("color", col.astype(np.float32).ravel())
rep = {}
for ob, st_ in zip(obs, ("brick", "trim")):
    me = ob.data; me.calc_loop_triangles(); a3 = au = 0
    uvl = me.uv_layers[0].data
    dens = []
    for t in me.loop_triangles:
        p = [me.vertices[i].co for i in t.vertices]; q = [uvl[i].uv for i in t.loops]
        A3 = (p[1] - p[0]).cross(p[2] - p[0]).length / 2; d1, d2 = q[1] - q[0], q[2] - q[0]; AU = abs(d1.x * d2.y - d1.y * d2.x) / 2
        if A3 > 1e-3: dens.append((math.sqrt(AU / A3) * 1024, A3))
    d = np.array(dens); o = np.argsort(d[:, 0]); cs = np.cumsum(d[o, 1]) / d[:, 1].sum()
    rep[ob.name] = {"set": st_, "triangles": len(me.loop_triangles), "vertices": len(me.vertices), "texel_px_per_m_area_10_50_90": [round(float(d[o, 0][np.searchsorted(cs, q)]), 1) for q in (.1, .5, .9)]}
# Studio の試し用（EditableMesh）: 1/13 の studs・三角ごと
for ob in obs:
    me = ob.data; N = np.empty(len(me.loops) * 3, np.float32); me.corner_normals.foreach_get("vector", N); N = N.reshape(-1, 3); c = me.color_attributes["Col"].data
    tri = []; vs = {}; vl = []
    for t in me.loop_triangles:
        ix = []
        for l in t.loops:
            p = me.vertices[me.loops[l].vertex_index].co * K; q = me.uv_layers[0].data[l].uv; k = c[l].color_srgb
            key = (round(p.x, 4), round(p.z, 4), round(-p.y, 4), *[round(float(z), 3) for z in (N[l][0], N[l][2], -N[l][1])], round(q.x, 4), round(1 - q.y, 4), *[round(z, 2) for z in k[:3]])
            if key not in vs: vs[key] = len(vl); vl.append(key)
            ix.append(vs[key] + 1)
        tri.append(ix)
    json.dump({"v": [x for v in vl for x in v], "t": [x for t in tri for x in t]}, open(f"{OUT}/{ob.name}.json", "w"), separators=(",", ":"))
bpy.data.objects.remove(ground)
for ob in obs: ob.data.materials.clear(); ob.data.materials.append(bpy.data.materials.new(ob.name))
from mathutils import Matrix
for ob in obs: ob.data.transform(Matrix.Scale(K, 4))
bpy.ops.object.select_all(action="DESELECT")
for ob in obs: ob.select_set(True)
fbx = f"{OUT}/hero_redbrick.fbx"
bpy.ops.export_scene.fbx(filepath=fbx, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z", global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                         mesh_smooth_type="FACE", use_tspace=False, colors_type="SRGB", add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
co = np.array([v.co[:] for ob in obs for v in ob.data.vertices]); rep["min"], rep["max"] = co.min(0).round(3).tolist(), co.max(0).round(3).tolist(); rep["sha256"] = hashlib.sha256(open(fbx, "rb").read()).hexdigest()
# 当たり（1/13 の studs・x = 横・y = 高さ・z = おく）。はじめの 5 つは前の館と同じ。石段は、かざりのメッシュがある時だけ使う（with）
hits = [{"k": "box", "x": x, "y": y, "z": z, "yaw": 0} for x, y, z in (([-3.02, 3.02], [0, 2.8], [-1.785, 1.785]), ([-3.02, 3.02], [2.8, 3.5], [-1.785, 1.785]),
        ([-1.95, 1.95], [3.5, 4.18], [-0.8, 0.8]), ([-3.1, -1.59], [0, 3.57], [-1.87, -0.36]))] + [{"k": "cyl", "at": [-2.345, -1.115], "y": [3.57, 4.7], "d": 1.2}]
hits += [{"k": "box", "x": [round((3.9 - w / 2) * K, 4), round((3.9 + w / 2) * K, 4)], "y": [0, round((i + 1) * .18 * K, 4)], "z": [round((-HY - dp) * K, 4), -1.785], "yaw": 0, "with": "Trim_redbrick_b"} for i, (w, dp) in enumerate(STEPS)]
kit = {"hero_redbrick": {"min_studs": rep["min"], "max_studs": rep["max"], "colliders": hits, "meshes": {ob.name: rep[ob.name] for ob in obs}}}
json.dump(kit, open(f"{OUT}/hero_redbrick_kit.json", "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1); print("REPORT", json.dumps(rep))
if PREVIEW:
    for ob, s in zip(obs, ("brick", "trim")): ob.data.transform(Matrix.Scale(1 / K, 4)); material(ob, s)
    world.use_nodes = True; nt = world.node_tree; bg = next(n for n in nt.nodes if n.type == "BACKGROUND"); e = nt.nodes.new("ShaderNodeTexEnvironment"); e.image = bpy.data.images.load(os.environ["HERO_PREVIEW_HDR"])
    mp = nt.nodes.new("ShaderNodeMapping"); tc = nt.nodes.new("ShaderNodeTexCoord"); mp.inputs["Rotation"].default_value[2] = math.radians(150); nt.links.new(tc.outputs["Generated"], mp.inputs[0]); nt.links.new(mp.outputs[0], e.inputs[0]); nt.links.new(e.outputs[0], bg.inputs[0]); bg.inputs[1].default_value = .6
    g = bpy.data.meshes.new("g"); g.from_pydata([(-80, -80, 0), (80, -80, 0), (80, 80, 0), (-80, 80, 0)], [], [(0, 1, 2, 3)]); sc.collection.objects.link(bpy.data.objects.new("g", g))
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; sc.cycles.samples = 12; sc.cycles.use_denoising = True; sc.view_settings.view_transform = "AgX"
    for nme, loc, at, fov in (("front", (-20, -26, 5), (-1, 0, 6.5), 50), ("near", (0.2, -11.5, 1.6), (4.5, -6.5, 2.6), 60), ("back", (22, 20, 9), (0, 0, 6), 50)):
        cam.location = loc; cam.rotation_euler = (V3(at) - V3(loc)).to_track_quat("-Z", "Y").to_euler(); cam.data.angle = math.radians(fov); sc.render.resolution_x, sc.render.resolution_y = 1000, 640
        sc.render.filepath = f"{OUT}/preview_{nme}.png"; bpy.ops.render.render(write_still=True)
