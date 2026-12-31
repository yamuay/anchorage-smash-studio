"""HERO-MODERN-001（3/3）: 今ふうのビルの名所を、実物の寸法（はば・おく行き・高さ）で作るローポリ。画像は 6 組（hero_modern・hero_brick・hero_trim・hero_pave・hero_gravel・hero_metal）を使い回す。
使い方: blender --background --factory-startup --python hero_modern_low.py -- <画像のフォルダ> <出力フォルダ> <名前,名前|all> [preview]
入力: 画像のフォルダ = assets/textures/hero_modern（hero_modern_hi.py → hero_modern_tex.py と、hero_ground_tex.py で作る）。平面 = assets/design/hero_modern/{plans,canal_layout,grounds}.json
      （hero_plan_layout.py・hero_canal_layout.py・hero_ground_layout.py が、PLATEAU の輪郭 *_footprint.json から作る）
出力: <名前>.fbx（1/13 の studs。画像の組ごとに 1 メッシュ: 本体・_brick・_pave・_gravel・_metal）・hero_modern_kit.json・<名前>.json（点と面。検査と Studio の試し用）・preview_<名前>_*.png
      preview の時は、環境変数 HERO_PREVIEW_HDR に空の .hdr の場所を入れる。上げた番号は assets/meshes/hero_modern/hero_modern_assets.json
・基準点 = 建物の外わくの底のまん中・正面 −Y。ゲームでは 13 倍で実物の大きさ（1 studs = 0.28 m）
・UV = 実物の長さ ÷ 7.2 m（約 142 px/m）。シートの帯は横だけくり返すので、高い柱は帯を立てて 1 枚で貼る（三角形をふやさない）
・形はよくある庁舎・ビルを自分の比で作ったもの。実物の特ちょうのある形・字・紋・ロゴは写さない。外わくの寸法だけを合わせる
"""
import hashlib, json, math, os, random, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector as V3
A = sys.argv[sys.argv.index("--") + 1:]
TEX, OUT, WANT = os.path.abspath(A[0]), os.path.abspath(A[1]), A[2]; PREVIEW = len(A) > 3
os.makedirs(OUT, exist_ok=True)
BRICK = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures", "hero_redbrick")  # れんがと石の画像は、赤れんがの館と同じ物を使う
DESIGN = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "design", "hero_modern")
T, K, FL, LIMIT = 7.2, (1 / 13) / 0.28, 3.6, 6000
TILE = {"pave": 7.2, "gravel": 2.4, "metal": 3.6}
BAND = {"wall": (0.0, 3.6), "tile": (3.6, 4.8), "leaf": (4.8, 5.4), "gravel": (0, 1), "conc": (5.4, 6.3), "metal": (6.3, 6.9), "trim": (6.9, 7.2), "glass": (0.98, 2.72)}


class B:
    def __init__(self, name): self.name, self.v, self.f, self.uv, self.c, self.key, self.R, self.second = name, [], [], [], [], {}, random.Random(name), None; self.more = {}
    def ext(self, k):
        """たてにも横にもくり返す画像の組（pave = 石の板・gravel = 玉砂利・metal = 金属の屋根）の、別のメッシュ"""
        if k not in self.more: self.more[k] = B(f"{self.name}_{k}")
        return self.more[k]
    def quad(self, pts, uvs, out, tone=1.0):
        pts = [V3(p) for p in pts]; n = (pts[1] - pts[0]).cross(pts[2] - pts[0])
        if n.length < 1e-9 and len(pts) > 3: n = (pts[2] - pts[0]).cross(pts[3] - pts[0])
        if n.length < 1e-9: return
        if n.dot(V3(out)) < 0: pts, uvs = pts[::-1], uvs[::-1]
        ix = []
        for p in pts:
            k = tuple(round(q, 4) for q in p)
            if k not in self.key: self.key[k] = len(self.v); self.v.append(k)
            ix.append(self.key[k])
        if len(set(ix)) < 3: return
        self.f.append(ix); self.uv.append([(a / T, b / T) for a, b in uvs]); self.c.append(tone)
    def face(self, o, r, u, w, h, band, out, stand=False, shift=None, tone=1.0):
        """o から r へ w・u へ h の長方形。stand = 帯を立てて使う（u の向きにくり返す）。帯より広い時は、帯のはばごとに分ける"""
        o, r, u = V3(o), V3(r), V3(u); lo, hi = BAND[band]; bh = hi - lo; e = 0.012
        long_, wide = (h, w) if stand else (w, h); n = max(1, math.ceil(wide / bh - 0.02)); s = self.R.randrange(6) * 1.2 if shift is None else shift
        for i in range(n):
            a, b = wide * i / n, wide * (i + 1) / n; q = min(bh - 2 * e, b - a); t = tone if isinstance(tone, tuple) else tone * (1 if band in ("wall", "glass") else self.R.uniform(.965, 1.0))
            uv = [(s, lo + e), (s + long_, lo + e), (s + long_, lo + e + q), (s, lo + e + q)]
            if band in ("wall", "glass"): uv = [(s, lo + e), (s + long_, lo + e), (s + long_, hi - e), (s, hi - e)]
            P = [o + r * a, o + r * a + u * h, o + r * b + u * h, o + r * b] if stand else [o + u * a, o + u * a + r * w, o + u * b + r * w, o + u * b]
            self.quad(P, uv, out, t)
    def box(self, x0, x1, y0, y1, z0, z1, band, skip="", bevel=0.0, chip=0.0, top=None, stand=None):
        """かたまり。skip = 作らない面（f b l r t d）。bevel = たての角を落とす。chip = 足もとの角の欠け（輪郭がくずれる）"""
        g = bevel; hgt = z1 - z0; st = (hgt > max(x1 - x0, y1 - y0)) if stand is None else stand
        Z, X, Y = (0, 0, 1), (1, 0, 0), (0, 1, 0)
        for k, o, r, w, out in (("f", (x0 + g, y0, z0), X, x1 - x0 - 2 * g, (0, -1, 0)), ("b", (x0 + g, y1, z0), X, x1 - x0 - 2 * g, (0, 1, 0)), ("l", (x0, y0 + g, z0), Y, y1 - y0 - 2 * g, (-1, 0, 0)), ("r", (x1, y0 + g, z0), Y, y1 - y0 - 2 * g, (1, 0, 0))):
            if k not in skip: self.face(o, r, Z, w, hgt, band, out, st)
        if g:
            for sx, sy, a, b in ((-1, -1, "l", "f"), (1, -1, "r", "f"), (1, 1, "r", "b"), (-1, 1, "l", "b")):
                if a in skip or b in skip: continue
                x, y = (x0 if sx < 0 else x1), (y0 if sy < 0 else y1); p, q = V3((x - sx * g, y, 0)), V3((x, y - sy * g, 0)); lo = BAND["trim"][0]; s = self.R.random() * 7
                m = g * self.R.uniform(1.5, 3.2) if self.R.random() < chip else 0  # 欠け: 足もとの角が大きくなくなる
                zc = z0 + (self.R.uniform(.5, 1.1) if m else 0)
                if m:
                    p2, q2 = V3((x - sx * (g + m), y, 0)), V3((x, y - sy * (g + m), 0)); lw = lo + .02
                    self.quad([p2 + V3((0, 0, z0)), q2 + V3((0, 0, z0)), q + V3((0, 0, zc)), p + V3((0, 0, zc))], [(s, lw), (s + g + m, lw), (s + g, lw + .25), (s, lw + .25)], (sx, sy, .2), .93)
                self.quad([p + V3((0, 0, zc)), q + V3((0, 0, zc)), q + V3((0, 0, z1)), p + V3((0, 0, z1))], [(s, lo + .02), (s, lo + .02 + g), (s + z1 - zc, lo + .02 + g), (s + z1 - zc, lo + .02)], (sx, sy, 0))
        if "t" not in skip: self.face((x0, y0, z1), X, Y, x1 - x0, y1 - y0, top or band, (0, 0, 1), y1 - y0 > x1 - x0)
        if "d" not in skip: self.face((x0, y0, z0), X, Y, x1 - x0, y1 - y0, "conc" if band == "wall" else band, (0, 0, -1), y1 - y0 > x1 - x0, tone=.8)
    def glazing(self, a, b, z0, n, bay=7.2, fh=FL):
        """a → b の向きに見て右がわが外。ガラスの壁を n 階分（階ごと・柱間ごとに 1 枚。明るさを少しずつ変える）"""
        a, b = V3((*a, 0)), V3((*b, 0)); L = (b - a).length; r = (b - a) / L; out = r.cross(V3((0, 0, 1))); k = max(1, round(L / bay))
        for i in range(n):
            for j in range(k):
                w = L / k; m = max(1, round(w / 1.2)) * 1.2; s = self.R.randrange(6) * 1.2; lo, hi = BAND["wall"]
                p = a + r * w * j + V3((0, 0, z0 + i * fh)); up = V3((0, 0, fh))
                self.quad([p, p + r * w, p + r * w + up, p + up], [(s, lo + .004), (s + m, lo + .004), (s + m, hi - .004), (s, hi - .004)], out, self.R.uniform(.84, 1.0))
    def brick(self, a, b, z0, z1, out=None):
        """れんがの壁（2 つ目のメッシュ。画像は赤れんがの館の brick: 4.4 × 4.2 m のくり返し）"""
        if self.second is None: self.second = B(self.name + "_brick")
        a, b = V3((*a, 0)), V3((*b, 0)); L = (b - a).length; r_ = (b - a) / L; s = (a.x * r_.x + a.y * r_.y) % 4.4; U = V3((0, 0, 1))
        self.second.quad([a + U * z0, b + U * z0, b + U * z1, a + U * z1], [((s + u) * T / 4.4, v * T / 4.2) for u, v in ((0, z0), (L, z0), (L, z1), (0, z1))], out or r_.cross(U))
    def solid(self, pts, band, out=None, tone=1.0):
        """4 つの点の面。帯の中にちぢめて貼る（ななめの屋根・まるい壁・木の葉）"""
        p = [V3(q) for q in pts]; e1, e2 = p[1] - p[0], p[-1] - p[0]; lo, hi = BAND[band]; w = e1.length; h = min(hi - lo - .04, e2.length); s = self.R.random() * 7
        uv = [(s, lo + .02), (s + w, lo + .02), (s + w, lo + .02 + h), (s, lo + .02 + h)]
        self.quad(p, uv if len(p) == 4 else [uv[0], uv[1], uv[2]], out or e1.cross(e2), tone)
    def slope(self, x0, x1, y0, y1, z0, z1, band, tone=1.0):
        """y の向きに上がる屋根（z0 → z1）。帯のはばごとに分ける"""
        n = max(1, math.ceil((x1 - x0) / 14.4)); L = math.hypot(y1 - y0, z1 - z0); lo, hi = BAND[band]; m = max(1, round(L / 2.4))
        for j in range(m):
            a, b = j / m, (j + 1) / m
            for i in range(n):
                p, q = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n; s = self.R.randrange(6) * 1.2
                self.quad([(p, y0 + (y1 - y0) * a, z0 + (z1 - z0) * a), (q, y0 + (y1 - y0) * a, z0 + (z1 - z0) * a), (q, y0 + (y1 - y0) * b, z0 + (z1 - z0) * b), (p, y0 + (y1 - y0) * b, z0 + (z1 - z0) * b)],
                          [(s, lo + .01), (s + q - p, lo + .01), (s + q - p, hi - .01), (s, hi - .01)], (0, 0, 1), tone)
    def hip(self, x0, x1, y0, y1, z0, z1, ix, iy, band, row=3.0):
        """四方へ下がる屋根。上のふちは x に ix・y に iy だけ内へ入る。段ごとに帯を 1 本貼る"""
        lo, hi = BAND[band]; n = max(1, math.ceil(math.hypot(min(ix, iy), z1 - z0) / row)); C = lambda t: [(x0 + ix * t, y0 + iy * t), (x1 - ix * t, y0 + iy * t), (x1 - ix * t, y1 - iy * t), (x0 + ix * t, y1 - iy * t)]
        for j in range(n):
            a, b = C(j / n), C((j + 1) / n); za, zb = z0 + (z1 - z0) * j / n, z0 + (z1 - z0) * (j + 1) / n
            for i in range(4):
                p, q, u, v = a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]; L = math.dist(p, q); f = (L - math.dist(u, v)) / 2; o = V3((q[1] - p[1], p[0] - q[0], L * .2))
                self.quad([(*p, za), (*q, za), (*u, zb), (*v, zb)], [(0, lo + .01), (L, lo + .01), (L - f, hi - .01), (f, hi - .01)], o)
        if x1 - x0 - 2 * ix > .1 and y1 - y0 - 2 * iy > .1: self.face((x0 + ix, y0 + iy, z1), (1, 0, 0), (0, 1, 0), x1 - x0 - 2 * ix, y1 - y0 - 2 * iy, band, (0, 0, 1))
    def ring(self, x0, x1, y0, y1, z0, n, fh=FL, bay=9.6, skip=""):
        """四角いガラスのかべ（4 面）"""
        for k, p, q in (("f", (x0, y0), (x1, y0)), ("r", (x1, y0), (x1, y1)), ("b", (x1, y1), (x0, y1)), ("l", (x0, y1), (x0, y0))):
            if k not in skip: self.glazing(p, q, z0, n, bay=bay, fh=fh)
    def deck(self, x0, x1, y0, y1, z, tone=.86): self.face((x0, y0, z), (1, 0, 0), (0, 1, 0), x1 - x0, y1 - y0, "conc", (0, 0, 1), tone=tone)
    def tower(self, cx, cy, r, z0, z1, band, seg=16, arc=(0, 360), fh=FL):
        """まるい壁。band = wall ならガラス（階ごと）、ほかは帯を階の高さごとに積む。上のふたも作る"""
        a0, a1 = map(math.radians, arc); P = [(cx + r * math.cos(a0 + (a1 - a0) * i / seg), cy + r * math.sin(a0 + (a1 - a0) * i / seg)) for i in range(seg + 1)]
        n = max(1, round((z1 - z0) / fh)); h = (z1 - z0) / n
        for i in range(seg):
            if band == "wall": self.glazing(P[i], P[i + 1], z0, n, bay=99, fh=h)
            else:
                m = V3(((P[i][0] + P[i + 1][0]) / 2 - cx, (P[i][1] + P[i + 1][1]) / 2 - cy, 0)); w = math.dist(P[i], P[i + 1])
                for k in range(n):
                    lo, hi = BAND[band]; s = i * w; za, zb = z0 + k * h, z0 + (k + 1) * h
                    self.quad([(*P[i], za), (*P[i + 1], za), (*P[i + 1], zb), (*P[i], zb)], [(s, lo + .01), (s + w, lo + .01), (s + w, hi - .01), (s, hi - .01)], m)
            self.solid([(cx, cy, z1), (*P[i], z1), (*P[i + 1], z1)], "conc", (0, 0, 1), .86)
    def leaf(self, x, y, z, rx, ry, rz, seg=6):
        """植えこみ（低い玉。色は画像の葉の帯）"""
        g = 1.0; sp = self.R.random(); top = (x, y, z + rz); R1 = []; R2 = []
        for i in range(seg):
            a = 2 * math.pi * (i + sp) / seg; k = self.R.uniform(.85, 1.12); R1.append((x + rx * k * math.cos(a), y + ry * k * math.sin(a), z)); R2.append((x + rx * .72 * k * math.cos(a), y + ry * .72 * k * math.sin(a), z + rz * .7))
        for i in range(seg):
            j = (i + 1) % seg; o = V3((R1[i][0] + R1[j][0] - 2 * x, R1[i][1] + R1[j][1] - 2 * y, .6)); self.solid([R1[i], R1[j], R2[j], R2[i]], "leaf", o, g); self.solid([R2[i], R2[j], top], "leaf", (0, 0, 1), g)
    def grid(self, a, b, z0, n, bay=7.3, fh=FL, pier=1.3, beam=1.0, dep=.55, back=0.0):
        """石の柱と梁のかべ: おくにガラス、前に柱と階ごとの梁"""
        a, b = V3((*a, 0)), V3((*b, 0)); L = (b - a).length; r = (b - a) / L; out = r.cross(V3((0, 0, 1))); U = V3((0, 0, 1)); H = n * fh; k = max(1, round(L / bay)); w = L / k
        g0, g1 = a - out * dep, b - out * dep; self.glazing((g0.x, g0.y), (g1.x, g1.y), z0, n, bay=14.6, fh=fh)
        for i in range(k + 1):
            lo_, hi_ = max(0, w * i - pier / 2), min(L, w * i + pier / 2); o = a + r * lo_ + U * z0
            self.face(o, r, U, hi_ - lo_, H, "tile", out, True)
            if lo_ > 0: self.face(o - out * dep, out, U, dep, H, "trim", -r, True, tone=.94)
            if hi_ < L: self.face(a + r * hi_ + U * z0 - out * dep, out, U, dep, H, "trim", r, True, tone=.94)
        for j in range(n + 1):
            z = z0 + j * fh; za, zb = max(z0, z - beam / 2), min(z0 + H, z + beam / 2); p = a - out * .06 + U * za
            self.face(p, r, U, L, zb - za, "conc", out, False)
            q = a - out * dep
            if za > z0: self.quad([q + U * za, q + r * L + U * za, p + r * L, p], [(0, 6.92), (L, 6.92), (L, 7.18), (0, 7.18)], -U, .85)
            if zb < z0 + H: self.quad([q + U * zb, q + r * L + U * zb, p + r * L + U * (zb - za), p + U * (zb - za)], [(0, 6.92), (L, 6.92), (L, 7.18), (0, 7.18)], U)
    def rail(self, x0, x1, y0, y1, z, h=1.1, t=0.25, band="trim"):
        """屋上のふち（パラペット）: 外・上・内の 3 面"""
        for (a, b, n) in (((x0, y0), (x1, y0), (0, -1)), ((x1, y0), (x1, y1), (1, 0)), ((x1, y1), (x0, y1), (0, 1)), ((x0, y1), (x0, y0), (-1, 0))):
            a, b, n = V3((*a, z)), V3((*b, z)), V3((*n, 0)); L = (b - a).length; r = (b - a) / L; U = V3((0, 0, 1))
            self.face(a, r, U, L, h, "conc", n, False); self.face(a - n * t + r * t, r, U, L - 2 * t, h, "conc", -n, False)
            self.quad([a + U * h, b + U * h, b - n * t - r * t + U * h, a - n * t + r * t + U * h], [(0, 6.92), (L, 6.92), (L - t, 7.17), (t, 7.17)], (0, 0, 1))
    def plant(self, x0, x1, y0, y1, z, h):
        """屋上の機械の囲い（たての羽根板）と、中のふた・小さな機械"""
        self.box(x0, x1, y0, y1, z, z + h, "metal", "d", stand=False); 
        for i in range(3):
            w = (x1 - x0) / 3; cx = x0 + w * (i + .5); self.box(cx - w * .28, cx + w * .28, (y0 + y1) / 2 - 1.3, (y0 + y1) / 2 + 1.3, z + h, z + h + .7, "metal", "d", stand=False)


def cityhall():
    """市役所（はば 117・おく行き 46・高さ 66.7 m）: 石の柱の低い台（3 階）の上に、たての石のひれがならぶ細長い高い棟"""
    b = B("hero_cityhall"); W, D, H = 117.0, 46.0, 66.7; X, Y = W / 2, D / 2; pz = 13.2
    # 低い台: 柱のおくに 1 m 引っこんだガラス。まん中の 21.6 m は大きな入口
    ix, iy = X - 1.4, Y - 1.4
    for p, q in (((-ix, -iy), (ix, -iy)), ((ix, -iy), (ix, iy)), ((ix, iy), (-ix, iy)), ((-ix, iy), (-ix, -iy))): b.glazing(p, q, 0.9, 3, fh=3.7)
    b.box(-ix - .25, ix + .25, -iy - .25, iy + .25, 0, .9, "tile", "td", stand=False)
    n = 15
    for i in range(n + 1):
        x = -X + .75 + (W - 1.5) * i / n
        for s in (-1, 1): b.box(x - .75, x + .75, *sorted((s * Y, s * iy)), 0, 12.0, "tile", "td" + ("b" if s < 0 else "f"), .10, .55)
    for i in range(1, 6):
        y = -Y + .75 + (D - 1.5) * i / 6
        for s in (-1, 1): b.box(*sorted((s * X, s * ix)), y - .75, y + .75, 0, 12.0, "tile", "td" + ("r" if s < 0 else "l"), .10, .55)
    b.box(-X, X, -Y, Y, 12.0, pz, "conc", "t", stand=False); b.rail(-X, X, -Y, Y, pz, 1.0)
    b.face((-X, -Y, pz + .02), (1, 0, 0), (0, 1, 0), W, D, "conc", (0, 0, 1), tone=.86)
    # 高い棟
    tx, ty0, ty1, z0, fl = 50.4, -9.0, 15.0, pz, 13; z1 = z0 + fl * FL
    b.glazing((-tx, ty0), (tx, ty0), z0, fl); b.glazing((tx, ty1), (-tx, ty1), z0, fl)
    for s in (-1, 1):  # 両はし: 石の壁と、まん中のたての窓
        for a, c in ((ty0 - .9, ty0 + 9), (ty1 - 9, ty1 + .9)): b.box(*sorted((s * tx, s * (tx + 1.6))), a, c, z0, z1 + 1.6, "tile", "d", .12, .3)
        b.glazing(*(((tx + .5, ty0 + 9), (tx + .5, ty1 - 9)) if s > 0 else ((-tx - .5, ty1 - 9), (-tx - .5, ty0 + 9))), z0, fl, bay=6)
    for k in range(29):  # 石のひれ（3.6 m ごと・4 本に 1 本は太い）
        x = -tx + 2 * tx * k / 28; big = k % 4 == 0; w, d = (.62, 1.05) if big else (.26, .62)
        if abs(x) > tx - .3: continue
        b.box(x - w / 2, x + w / 2, ty0 - d, ty0, z0, z1, "tile" if big else "trim", "tdb", .06 if big else 0); b.box(x - w / 2, x + w / 2, ty1, ty1 + d, z0, z1, "tile" if big else "trim", "tdf", .06 if big else 0)
    for i in (4, 9):  # 帯の階（設備の階の羽根板）
        z = z0 + i * FL
        for y, s in ((ty0, -1), (ty1, 1)): b.box(-tx, tx, *sorted((y, y + s * .34)), z - .35, z + .35, "metal", "b" if s < 0 else "f", stand=False)
    b.box(-tx - .6, tx + .6, ty0 - 1.25, ty1 + 1.25, z1, z1 + 1.1, "conc", "t", stand=False); b.rail(-tx - .6, tx + .6, ty0 - 1.25, ty1 + 1.25, z1 + 1.1, .9)
    b.face((-tx - .6, ty0 - 1.25, z1 + 1.12), (1, 0, 0), (0, 1, 0), 2 * tx + 1.2, ty1 - ty0 + 2.5, "conc", (0, 0, 1), tone=.86)
    b.plant(-26, 26, -3, 9, z1 + 1.1, H - z1 - 1.1 - .7)
    # 入口: 大きなひさし・丸い柱・階段・ガラスの箱
    b.box(-11.55, 11.55, -Y + .35, -iy + 0.2, 8.2, 9.0, "metal", "b", stand=False)
    b.glazing((-10.8, -Y + .8), (10.8, -Y + .8), .9, 2, fh=3.65)
    for i in range(4): b.box(-11.55 + i * .3, 11.55 - i * .3, -Y + .02 + i * .1, -iy, i * .225, (i + 1) * .225, "trim", "bd", stand=False)
    return b, [((-X, X), (0, pz), (-Y, Y)), ((-tx - 1.6, tx + 1.6), (pz, z1 + 2), (ty0 - 1.05, ty1 + 1.05)), ((-26, 26), (z1 + 2, H), (-3, 9))], (W, D, H)


def stepgreen():
    """階段の緑のビル（はば 119・おく行き 102・高さ 63 m）: うしろは高いガラスのビル、前は 1 階ごとに下がる庭。段の数と形は自分の比"""
    b = B("hero_stepgreen"); W, D, H = 119.0, 102.0, 63.0; X, Y = W / 2, D / 2; n, st = 13, 4.7; fh = (H - 3.0) / n; gx = X - 1.2
    for k in range(n):
        z, y = k * fh, -Y + st * k; zt = z + fh; y2 = y + st if k < n - 1 else Y - 1.2
        b.glazing((-gx, y + 1.0), (gx, y + 1.0), z, 1, bay=14.4, fh=fh)
        for s in (-1, 1): b.glazing(*(((gx, y + 1.0), (gx, Y - 1.2)) if s > 0 else ((-gx, Y - 1.2), (-gx, y + 1.0))), z, 1, bay=14.4, fh=fh)
        b.box(-X, X, y, y + .5, zt - .7, zt + .75, "conc", "", stand=False)  # 庭のふち（植木の箱）
        b.quad([(-X, y + .5, zt - .7), (X, y + .5, zt - .7), (X, y + 1.0, zt - .7), (-X, y + 1.0, zt - .7)], [(0, 6.92), (W, 6.92), (W, 7.18), (0, 7.18)], (0, 0, -1), .8)
        for s in (-1, 1): b.face((s * X, y + .5, zt - .7), (0, 1, 0), (0, 0, 1), Y - y - .5, .9, "conc", (s, 0, 0), False)
        for s in (-1, 1): b.quad([(s * X, y + .5, zt + .2), (s * X, Y, zt + .2), (s * gx, Y, zt + .2), (s * gx, y + .5, zt + .2)], [(0, 6.92), (90, 6.92), (90, 7.18), (0, 7.18)], (0, 0, 1))
        if k < n - 1:
            b.face((-gx, y + .5, zt + .45), (1, 0, 0), (0, 1, 0), 2 * gx, st + .5, "leaf", (0, 0, 1), False)
            c = 15 + k % 2
            for i in range(c): b.leaf(max(-gx + 6.5, min(gx - 6.5, -gx + 2 * gx * (i + .5 + b.R.uniform(-.25, .25)) / c)), y + 1.7 + b.R.uniform(0, .6), zt + .4, b.R.uniform(2.4, 5.6), 1.35, b.R.uniform(.9, 2.6), 5)
    b.glazing((gx, Y - 1.2), (-gx, Y - 1.2), 0, n, bay=14.4, fh=fh)
    for k in range(n): b.face((-X, Y, (k + 1) * fh - .7), (1, 0, 0), (0, 0, 1), W, .9, "conc", (0, 1, 0), False)
    yt = -Y + st * (n - 1); zt = n * fh; b.face((-X, yt + .5, zt + .21), (1, 0, 0), (0, 1, 0), W, Y - yt - .5, "conc", (0, 0, 1), tone=.86); b.plant(-30, 30, Y - 26, Y - 8, zt + .2, 2.1)
    for x in (-X + 1.0, X - 1.0):  # 庭の両わきの階段の壁（ななめ）
        for k in range(n - 1): b.box(x - 1.0, x + 1.0, -Y + st * k + .5, -Y + st * (k + 1) + .5, (k + 1) * fh + .2, (k + 1) * fh + 1.5, "tile", "d", stand=False)
    b.box(-9, 9, -Y + .02, -Y + 1.0, 0, fh - .7, "metal", "tdb", stand=False); b.glazing((-7.2, -Y + .01), (7.2, -Y + .01), 0, 1, fh=fh - 1.2)
    hits = [((-X, X), (k * fh, (k + 1) * fh + .2), (-Y + st * k, Y)) for k in range(0, n)]
    return b, hits, (W, D, H)


def asiaart():
    """川ぞいの美術館のビル（はば 88・おく行き 91・高さ 62 m）: 石の柱と梁の 6 階の台・ガラスの高い棟・角のまるいガラスの吹きぬけ"""
    b = B("hero_asiaart"); W, D, H = 88.0, 91.0, 62.0; X, Y = W / 2, D / 2; fl = 3.8; pz = 6 * fl; r = 11.0
    # 台: 正面の左の角は、まるい吹きぬけのために切る
    P = [(-X + r, -Y), (X, -Y), (X, Y), (-X, Y), (-X, -Y + r), (-X + r, -Y + r)]
    for i in (0, 1, 2, 3): b.grid(P[i], P[i + 1], 0, 6, fh=fl)
    b.tower(-X + r, -Y + r, r - .02, 0, pz + 3.4, "wall", 14, (90, 360), fh=fl)
    for zz in (0, pz + 3.4):
        for k in range(14):
            a, c = math.radians(90 + 270 * k / 14), math.radians(90 + 270 * (k + 1) / 14); h = 1.0 if zz else .6
            f = lambda t, z: (-X + r + r * math.cos(t), -Y + r + r * math.sin(t), z); b.solid([f(a, zz), f(c, zz), f(c, zz + h), f(a, zz + h)], "metal", (math.cos((a + c) / 2), math.sin((a + c) / 2), 0))
    b.face((-X, -Y + r, pz), (1, 0, 0), (0, 1, 0), W, D - r, "conc", (0, 0, 1), tone=.86); b.face((-X + r, -Y, pz), (1, 0, 0), (0, 1, 0), W - r, r, "conc", (0, 0, 1), tone=.86)
    for a, c, n in (((-X + r, -Y), (X, -Y), (0, -1, 0)), ((X, -Y), (X, Y), (1, 0, 0)), ((X, Y), (-X, Y), (0, 1, 0)), ((-X, Y), (-X, -Y + r), (-1, 0, 0))):
        a, c, n = V3((*a, pz)), V3((*c, pz)), V3(n); L = (c - a).length; q = (c - a) / L; U = V3((0, 0, 1)); b.face(a, q, U, L, 1.2, "conc", n, False); b.face(a - n * .3, q, U, L, 1.2, "conc", -n, False); b.quad([a + U * 1.2, c + U * 1.2, c - n * .3 + U * 1.2, a - n * .3 + U * 1.2], [(0, 6.92), (L, 6.92), (L, 7.18), (0, 7.18)], (0, 0, 1))
    # 美術館の 2 階分: 窓のない石の箱（光を入れない展示室）
    b.box(-X + 8, 0, -14, 30, pz, pz + 8.6, "tile", "d", .15, 0, stand=False, top="conc"); b.box(-X + 7.6, .4, -14.4, 30.4, pz + 8.6, pz + 9.4, "metal", "", stand=False)
    # 高い棟
    x0, x1, y0, y1 = -6.0, 36.0, -16.0, 26.0; n = 9; f2 = (H - 3.2 - pz) / n; zt = pz + n * f2
    for p, q in (((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0))): b.glazing(p, q, pz, n, fh=f2, bay=8.4)
    for i in range(1, 6):
        t = i / 6
        for y, s in ((y0, -1), (y1, 1)): b.box(x0 + (x1 - x0) * t - .2, x0 + (x1 - x0) * t + .2, *sorted((y, y + s * .7)), pz, zt, "metal", "td" + ("b" if s < 0 else "f"))
        for x, s in ((x0, -1), (x1, 1)): b.box(*sorted((x, x + s * .7)), y0 + (y1 - y0) * t - .2, y0 + (y1 - y0) * t + .2, pz, zt, "metal", "td" + ("r" if s < 0 else "l"))
    for x in (x0, x1):
        for y in (y0, y1): b.box(x - 1.1, x + 1.1, y - 1.1, y + 1.1, pz, zt + 1.4, "tile", "d", .12)
    b.box(x0 - .8, x1 + .8, y0 - .8, y1 + .8, zt, zt + 1.0, "conc", "", stand=False); b.plant(x0 + 8, x1 - 8, y0 + 10, y1 - 10, zt + 1.0, 1.5)
    b.box(2, 23, -Y + .28, -Y + 1.2, 4.4, 5.1, "metal", "", stand=False)  # 入口のひさし
    return b, [((-X + r, X), (0, pz + 1.2), (-Y, Y)), ((-X, -X + r), (0, pz + 1.2), (-Y + r, Y)), ("cyl", (-X + r, -Y + r), 2 * r, (0, pz + 4.4)), ((-X + 7.6, .4), (pz, pz + 9.4), (-14.4, 30.4)), ((x0 - .8, x1 + .8), (pz, zt + 1), (y0 - .8, y1 + .8))], (W, D, H)


def sunpalace():
    """港のコンサートホール（はば 92・おく行き 84・高さ 40 m）: 列柱とガラスのロビー・客席の形にそって上がる屋根のホール・うしろの 11 階のホテルの棟"""
    b = B("hero_sunpalace"); W, D, H = 92.0, 84.0, 40.0; X, Y = W / 2, D / 2; hx = 36.0; yl, yh, yb = -Y + 5, -Y + 16, 16.0
    # ロビー（ガラス 3 階分）と列柱・大きなひさし
    b.box(-hx - .2, hx + .2, yl - .2, yb, 0, .75, "tile", "bd", stand=False)
    for i in range(5): b.box(-hx + i * .3, hx - i * .3, yl - 2.2 + i * .4, yl, i * .15, (i + 1) * .15, "trim", "bd", stand=False)
    b.glazing((-hx + 1, yl), (hx - 1, yl), .75, 3, fh=3.75); b.glazing((hx - 1, yl), (hx - 1, yh), .75, 3, fh=3.75); b.glazing((-hx + 1, yh), (-hx + 1, yl), .75, 3, fh=3.75)
    b.box(-hx - 1.5, hx + 1.5, -Y, yh, 12.0, 13.6, "conc", "", stand=False)
    for i in range(11): x = -hx + 2 * hx * i / 10; b.box(x - .7, x + .7, -Y + .5, -Y + 1.9, 0, 12.0, "tile", "td", .16, .4)
    # ホール: 石の壁・ななめの金属の屋根
    z0, z1 = 16.0, 26.0
    b.box(-hx, hx, yh, yb, 0, z0, "tile", "td", .12, .4, stand=False)
    for s in (-1, 1):
        n = 6
        for i in range(n):
            a, c = i / n, (i + 1) / n; ya, yc = yh + (yb - yh) * a, yh + (yb - yh) * c; h0, h1 = (z1 - z0) * a, (z1 - z0) * c
            b.solid([(s * hx, ya, z0), (s * hx, yc, z0), (s * hx, yc, z0 + h1), (s * hx, ya, z0 + h0)] if h0 > 0 else [(s * hx, ya, z0), (s * hx, yc, z0), (s * hx, yc, z0 + h1)], "conc", (s, 0, 0))
        for i in range(1, 6):  # 壁のひかえの柱
            y = yh + (yb - yh) * i / 6; b.box(*sorted((s * hx, s * (hx + 1.2))), y - .6, y + .6, 0, z0 + (z1 - z0) * i / 6, "conc", "d" + ("r" if s < 0 else "l"))
    b.slope(-hx - .6, hx + .6, yh - .6, yb, z0 + .25, z1 + .25, "metal"); b.face((-hx - .6, yh - .6, z0 - .35), (1, 0, 0), (0, 0, 1), 2 * hx + 1.2, .6, "metal", (0, -1, 0), False)
    # ホテルの棟: 11 階・階ごとのバルコニー・両はしのまるい階段室
    r = 8.0; tx = X - r; y0, y1 = 24.0, Y; n = 11; fh = 3.3; zt = n * fh; b.box(-tx, tx, yb, y0, 0, 20.0, "conc", "fbd", stand=False)
    b.glazing((-tx, y0 + 1.3), (tx, y0 + 1.3), 0, n, fh=fh, bay=9.5); b.glazing((tx, y1 - 1.3), (-tx, y1 - 1.3), 0, n, fh=fh, bay=9.5)
    for k in range(1, n + 1):
        for a, c, o in ((y0, y0 + 1.3, "b"), (y1 - 1.3, y1, "f")): b.box(-tx, tx, a, c, k * fh - .25, k * fh + (.75 if k < n else .2), "trim" if k < n else "conc", o + "lr", stand=False)
    for i in range(1, 16):
        x = -tx + 2 * tx * i / 16
        for a, c, o in ((y0 + .15, y0 + 1.3, "b"), (y1 - 1.3, y1 - .15, "f")): b.box(x - .12, x + .12, a, c, 0, zt, "trim", "td" + o)
    for s in (-1, 1): b.tower(s * tx, (y0 + y1) / 2, r, 0, zt + 2.4, "tile", 16, fh=1.75)
    b.face((-tx, y0, zt + .2), (1, 0, 0), (0, 1, 0), 2 * tx, y1 - y0, "conc", (0, 0, 1), tone=.86); b.plant(-16, 16, y0 + 5, y1 - 4, zt + .2, H - zt - .9)
    return b, [((-hx - 1.5, hx + 1.5), (12.0, 13.6), (-Y, yh)), ((-hx, hx), (0, 12.0), (yl, yh)), ((-hx, hx), (0, 16.0), (yh, yb)), ((-hx, hx), (16.0, 21.0), (-4, yb)), ((-hx, hx), (21.0, 26.0), (8, yb)), ((-tx, tx), (0, zt + .2), (yb + 8, Y)), ((-tx, tx), (0, 20.0), (yb, y0))] + [("cyl", (s * tx, (y0 + y1) / 2), 2 * r, (0, zt + 2.4)) for s in (-1, 1)], (W, D, H)


CORNER = {}


def corners(lists):
    """辺のつながりから、角ごとに cot(内がわの角 ÷ 2) を覚える（奥へ d だけ引いた線は、角から d × cot だけ短くすると、となりの線とぴったり合う）"""
    st = {}
    for es in lists:
        for p, q in es: st.setdefault((round(p[0], 2), round(p[1], 2)), []).append(q)
    for es in lists:
        for p, q in es:
            for n in st.get((round(q[0], 2), round(q[1], 2)), []):
                a, b = V3((q[0] - p[0], q[1] - p[1], 0)).normalized(), V3((n[0] - q[0], n[1] - q[1], 0)).normalized(); t = math.atan2(a.x * b.y - a.y * b.x, a.dot(b)); CORNER[(round(q[0], 2), round(q[1], 2))] = max(-3, min(3, math.tan(t / 2)))


def cut(p, dep): return dep * CORNER.get((round(p[0], 2), round(p[1], 2)), 0)


def canal_plan():
    P = json.load(open(f"{DESIGN}/canal_layout.json"))
    corners([P["outer"] + P["tiers"][-1]]); corners([P["outer"] + t for t in P["tiers"][:-1]]); corners([P["hotel"]]); corners([P["slab"] + P["slab_hi"]]); corners([P["moon"]]); return P


UPV = V3((0, 0, 1)); TRIM = lambda L: [(0, 6.92), (L, 6.92), (L, 7.18), (0, 7.18)]


def plan_wall(b, e, z0, n, fh, dep=.6, sp=1.5, pier=1.0, brick=True, sof=99, top=0.0):
    """平面の 1 辺（反時計まわり・右が外）に、n 階のかべを立てる: 引っこんだガラス・階ごとの腰壁・両はしの柱。sof = のき裏と窓台を作る階の数。top = 屋上のふちの高さ"""
    p, q = V3((*e[0], 0)), V3((*e[1], 0)); L = (q - p).length; d = (q - p) / L; o = d.cross(UPV); zt = z0 + n * fh; g = o * -dep
    def wide(x):  # とがった角ほど柱を広くして、奥のガラスをとなりのかべの内がわに入れる
        c = CORNER.get((round(x[0], 2), round(x[1], 2)), 0); return min(max(min(pier, L * .3), dep * (c * c - 1) / (2 * c) + .15 if c > 1 else 0), L * .48)
    wp, wq = wide(p), wide(q)
    def put(a, c, za, zb, out):
        if brick: b.brick((a.x, a.y), (c.x, c.y), za, zb, out)
        else: b.face((a.x, a.y, za), (c - a).normalized(), UPV, (c - a).length, zb - za, "tile" if zb - za > 3 else "conc", out, zb - za > (c - a).length)
    gp, gq = p + d * wp, q - d * wq; b.glazing((gp + g)[:2], (gq + g)[:2], z0, n, bay=99, fh=fh)  # ガラスは柱の間だけ（とがった角ではみ出さない）
    for a, t in ((p, 1), (q, -1)):
        c = a + d * (wp if t > 0 else wq) * t; put(*((a, c) if t > 0 else (c, a)), z0, zt - sp, o); put(c, c + g, z0, zt - sp, d * t)
    for k in range(1, n + 1):
        z = z0 + k * fh; put(*((p, q) if k == n else (p + d * wp, q - d * wq)), z - sp, z + (top if k == n else 0), o)
        if k <= sof:
            b.quad([gp + g + UPV * (z - sp), gq + g + UPV * (z - sp), gq + UPV * (z - sp), gp + UPV * (z - sp)], TRIM(L), -UPV, .8)
            if k < n: b.quad([gp + g + UPV * z, gq + g + UPV * z, gq + UPV * z, gp + UPV * z], TRIM(L), UPV)
    if top:
        ip, iq = p - o * .4 + d * cut(p, .4), q - o * .4 - d * cut(q, .4); b.quad([p + UPV * (zt + top), q + UPV * (zt + top), iq + UPV * (zt + top), ip + UPV * (zt + top)], TRIM(L), UPV); put(ip, iq, zt, zt + top, -o)


def plan_top(b, tris, z, band="conc", tone=.88):
    lo, hi = BAND[band]; k = {"conc": "pave", "tile": "pave", "metal": "metal", "gravel": "gravel"}.get(band)
    if k:  # 広い面は、くり返せる画像を実寸で貼る（帯を引きのばすと、すじになる）
        m = T / TILE[k]
        for t in tris: b.ext(k).quad([(x, y, z) for x, y, _ in t], [(x * m, y * m) for x, y, _ in t], UPV)
        return
    for t in tris: b.quad([(x, y, z) for x, y, _ in t], [(x, lo + .02 + (hi - lo - .04) * min(1, max(0, v))) for x, y, v in t], UPV, tone)


def canal():
    """運河のまち（地図の 3 棟の輪郭の内がわ）: 曲がった水路にそって段になる長い建物と、その上のホテル・水路の内がわの三日月の館・道ぞいの細長い館。水は入れない"""
    b = B("hero_canal"); P = canal_plan(); n, fh = P["n"], 5.5; zt = n * fh; hits = []
    for e in P["outer"]: plan_wall(b, e, 0, n, fh, sof=0, pier=1.6, top=1.0)
    for k, es in enumerate(P["tiers"]):  # 水路の側: 段ごとに 1 階分
        for e in es: plan_wall(b, e, k * fh, 1, fh, top=.9)
        if k < n - 1: plan_top(b, P["terrace"][k], (k + 1) * fh)
        for e in es[k % 4::4]:
            if k == n - 1 or math.dist(*e) < 6: continue
            m = (V3((*e[0], 0)) + V3((*e[1], 0))) / 2; d = V3((e[1][0] - e[0][0], e[1][1] - e[0][1], 0)).normalized(); m -= d.cross(UPV) * 1.35; b.leaf(m.x, m.y, (k + 1) * fh, .85, .85, 1.7, 5)
    plan_top(b, P["roof"], zt)
    for x, y in ((-30, -120), (-20, -80), (30, 0), (-45, -100)): b.plant(x - 6, x + 6, y - 5, y + 5, zt, 2.6)
    f2 = 4.2
    for e in P["hotel"]: plan_wall(b, e, zt, 7, f2, sp=1.2, sof=0, top=1.1)
    plan_top(b, P["hotel_roof"], zt + 7 * f2)
    f3 = 4.3
    for e in P["slab"]: plan_wall(b, e, 0, 14, f3, sp=1.2, pier=2.0, sof=1, top=1.6)
    for e in P["slab_hi"]: plan_wall(b, e, 12 * f3, 2, f3, sp=1.2, sof=0, top=1.6)
    plan_top(b, P["slab_roof"], 14 * f3)
    f4 = 4.4
    for e in P["moon"]: plan_wall(b, e, 0, 12, f4, dep=.45, sp=.85, pier=.5, brick=False, sof=2, top=1.7)
    plan_top(b, P["moon_roof"], 12 * f4)
    for a, c in P["bridges"]:  # 2 階の橋
        a, c = V3((*a, 0)), V3((*c, 0)); d = (c - a).normalized(); s_ = d.cross(UPV) * 2.2; a -= d * .5; c += d * .3; L = (c - a).length; z = 2 * fh
        for t in (1, -1): b.brick((a + s_ * t)[:2], (c + s_ * t)[:2], z - .8, z + 1.0, s_ * t); b.brick((a + s_ * t * .86)[:2], (c + s_ * t * .86)[:2], z, z + 1.0, -s_ * t); b.quad([a + s_ * t + UPV * (z + 1), c + s_ * t + UPV * (z + 1), c + s_ * t * .86 + UPV * (z + 1), a + s_ * t * .86 + UPV * (z + 1)], TRIM(L), UPV)
        for zz, o in ((z, UPV), (z - .8, -UPV)): b.quad([a - s_ + UPV * zz, c - s_ + UPV * zz, c + s_ + UPV * zz, a + s_ + UPV * zz], [(0, 5.42), (L, 5.42), (L, 6.28), (0, 6.28)], o, .9)
    for key, z0, z1 in (("low", 0, 2 * fh), ("up", 2 * fh, zt), ("hotel", zt, 63.5), ("slab", 0, 61.8), ("moon", 0, 54.5)):
        hits += [((x0, x1), (z0, z1), (y0, y1)) for x0, x1, y0, y1 in P["hit"][key]]
    for a, c in P["bridges"]: hits.append((tuple(sorted((a[0], c[0]))) if abs(a[0] - c[0]) > 4 else (a[0] - 2, a[0] + 2), (2 * fh - .8, 2 * fh), (min(a[1], c[1]) - 2, max(a[1], c[1]) + 2)))
    return b, hits, None


def canal_g():
    """運河のまちの地面: 水路の両岸の石だたみ（高さ 0.45 m）。水路の所はあいていて、下に水の板を 1 枚置くと水路に見える"""
    b = B("hero_canal_g"); P = canal_plan(); plan_top(b, P["walk"], .45, "tile", 1.0)
    for p, q in P["walk_edge"]:
        p, q = V3((*p, 0)), V3((*q, 0)); L = (q - p).length
        if L > .05:
            o = (q - p).cross(UPV)
            for t in (1, -1): b.quad([p, q, q + UPV * .45, p + UPV * .45], [(0, 6.92), (L, 6.92), (L, 7.18), (0, 7.18)], o * t)
    return b, [], None


def moved(b, hits, dx, dy):
    """地図の輪郭の外わくの中心（基準点）に合わせて、形と当たりをずらす"""
    b.v = [(x + dx, y + dy, z) for x, y, z in b.v]; b.key = {}
    return b, [((h[0][0] + dx, h[0][1] + dx), h[1], (h[2][0] + dy, h[2][1] + dy)) for h in hits]


def station():
    """博多駅の駅ビル（はば 237・おく行き 109・高さ 63 m・地図の L 字の輪郭の内がわ）: 10 階の長いビル・まん中の大きなガラスと丸い時計・前の波の形の大屋根・右の半分は線路の上へせり出す"""
    b = B("hero_station"); W, D, H = 241.0, 109.4, 63.0; X, Y = W / 2, 54.2; F = -55.2; y0, y1 = F + 8.0, -3.7; XR = 93.2; XL = 116.2; xc = -30.0; f = 5.3; n = 10; zt = n * f; c = 30.0; sx = 18.8
    b.grid((-XL, y0), (xc - c, y0), 0, n, bay=9.4, fh=f, pier=2.0, beam=1.5, dep=.8); b.grid((xc + c, y0), (XR, y0), 0, n, bay=9.4, fh=f, pier=2.0, beam=1.5, dep=.8)
    b.glazing((xc - c, y0 + 2.2), (xc + c, y0 + 2.2), 0, n, bay=7.2, fh=f)  # まん中の大きなガラス
    for s_ in (-1, 1): b.box(*sorted((xc + s_ * c, xc + s_ * (c - 2.4))), y0 - .9, y0 + 2.2, 0, zt, "tile", "tdb", .2, .5)
    for i in range(1, 8): x = xc - c + 2 * c * i / 8; b.box(x - .22, x + .22, y0 + 1.4, y0 + 2.2, 0, zt, "metal", "tdb")
    b.box(xc - c, xc + c, y0 - .6, y0 + 2.2, zt - 2.6, zt, "conc", "tb", stand=False)
    # 時計: 石の丸い板・金属のわく・12 の印・2 本の針（字は入れない）
    cz, r_, yc = 25.0, 3.6, y0 + .4; P = [(xc + r_ * math.cos(2 * math.pi * k / 24), cz + r_ * math.sin(2 * math.pi * k / 24)) for k in range(25)]
    for k in range(24):
        a, e = P[k], P[k + 1]; m = V3((a[0] + e[0] - 2 * xc, 0, a[1] + e[1] - 2 * cz)); g = lambda p, q: (xc + (p[0] - xc) * q, cz + (p[1] - cz) * q)
        b.solid([(xc, yc, cz), (a[0], yc, a[1]), (e[0], yc, e[1])], "trim", (0, -1, 0)); A, E = g(a, 1.12), g(e, 1.12)
        b.solid([(a[0], yc - .35, a[1]), (e[0], yc - .35, e[1]), (E[0], yc - .35, E[1]), (A[0], yc - .35, A[1])], "metal", (0, -1, 0)); b.solid([(A[0], yc - .35, A[1]), (E[0], yc - .35, E[1]), (E[0], yc + 1.8, E[1]), (A[0], yc + 1.8, A[1])], "metal", m)
    def bar(t, r0, r1, w):
        u = V3((math.sin(t), 0, math.cos(t))); v = V3((u.z, 0, -u.x)); o = V3((xc, yc - .12, cz)); b.solid([o + u * r0 - v * w, o + u * r1 - v * w, o + u * r1 + v * w, o + u * r0 + v * w], "glass", (0, -1, 0))
    for k in range(12): bar(math.pi * k / 6, 2.75, 3.3, .16 if k % 3 == 0 else .09)
    bar(math.radians(305), -.4, 1.9, .16); bar(math.radians(60), -.4, 2.8, .10)
    # 横とうしろ。右はせり出す部分（下は線路なので、12 m より上だけ）
    b.grid((-XL, y1), (-XL, y0), 0, n, bay=9.6, fh=f, pier=2.0, beam=1.5, dep=.8); b.grid((sx, y1), (-XL, y1), 0, n, bay=13.4, fh=f, pier=2.4, beam=1.5, dep=.8); b.grid((XR, y0), (XR, y1), 0, n, bay=9.6, fh=f, pier=2.0, beam=1.5, dep=.8)
    z2 = 2 * f + 2.0; h2 = (zt - z2) / 8
    for p, q in (((XR, y1), (X, y1)), ((X, y1), (X, Y)), ((X, Y), (sx, Y)), ((sx, Y), (sx, y1))): b.grid(p, q, z2, 8, bay=13.0, fh=h2, pier=2.4, beam=1.5, dep=.8)
    b.face((sx, y1, z2), (1, 0, 0), (0, 1, 0), X - sx, Y - y1, "conc", (0, 0, -1), tone=.75); b.glazing((XR, y1), (sx, y1), 0, 2, bay=14.4, fh=z2 / 2)
    for i in range(6):
        for y in (y1 + 17, Y - 3): x = sx + 4 + (X - sx - 8) * i / 5; b.box(x - 1.1, x + 1.1, y - 1.1, y + 1.1, 0, z2, "conc", "td")
    # 屋上: ふち・庭・塔屋
    b.deck(-XL, XR, y0, y1, zt); b.deck(sx, X, y1, Y, zt)
    for a, e, o in (((-XL, y0), (XR, y0), (0, -1, 0)), ((XR, y0), (XR, y1), (1, 0, 0)), ((XR, y1), (X, y1), (0, -1, 0)), ((X, y1), (X, Y), (1, 0, 0)), ((X, Y), (sx, Y), (0, 1, 0)), ((sx, y1), (-XL, y1), (0, 1, 0)), ((-XL, y1), (-XL, y0), (-1, 0, 0)), ((sx, Y), (sx, y1), (-1, 0, 0))):
        a, e, o = V3((*a, zt)), V3((*e, zt)), V3(o); L = (e - a).length; d = (e - a) / L; U = V3((0, 0, 1)); b.face(a, d, U, L, 1.3, "conc", o, False); b.face(a - o * .4, d, U, L, 1.3, "conc", -o, False); b.quad([a + U * 1.3, e + U * 1.3, e - o * .4 + U * 1.3, a - o * .4 + U * 1.3], [(0, 6.92), (L, 6.92), (L, 7.18), (0, 7.18)], U)
    b.box(30, 90, y1 - 14, y1 + 12, zt, zt + 6.5, "tile", "d", stand=False, top="conc"); b.plant(-95, -60, y0 + 14, y0 + 30, zt, 4.0); b.plant(38, 80, y1 - 10, y1 + 6, zt + 6.5, H - zt - 7.2)
    b.face((-50, y0 + 10, zt + .3), (1, 0, 0), (0, 1, 0), 64, 30, "leaf", (0, 0, 1), False)
    for i in range(16): b.leaf(-46 + b.R.uniform(0, 56), y0 + 13 + b.R.uniform(0, 24), zt + .2, b.R.uniform(1.5, 3), b.R.uniform(1.5, 3), b.R.uniform(1.2, 3.0), 6)
    # 前の大屋根: ゆるい波（横に 3 つ）・細い金属の柱
    N = 24; cx = 58.0; xq = -54.0; zf = lambda t: 20.6 + 2.4 * math.sin(3 * math.pi * t) ** 2; Q = [(xq - cx + 2 * cx * i / N, zf(i / N)) for i in range(N + 1)]
    for (xa, za), (xb, zb) in zip(Q, Q[1:]):
        L = xb - xa
        for k in range(4):
            ya_, yb_ = F + 9.6 * k / 4, F + 9.6 * (k + 1) / 4
            for dz, o in ((.7, 1), (0, -1)): b.quad([(xa, ya_, za + dz), (xb, ya_, zb + dz), (xb, yb_, zb + dz), (xa, yb_, za + dz)], [(xa, 6.31), (xb, 6.31), (xb, 6.89), (xa, 6.89)], (0, 0, o), .95)
        b.quad([(xa, F, za), (xb, F, zb), (xb, F, zb + .7), (xa, F, za + .7)], [(xa, 6.31), (xb, 6.31), (xb, 6.89), (xa, 6.89)], (0, -1, 0))
    for x, z, o in ((Q[0][0], Q[0][1], -1), (Q[-1][0], Q[-1][1], 1)): b.face((x, F, z), (0, 1, 0), (0, 0, 1), 9.6, .7, "metal", (o, 0, 0), False)
    for i in range(7): x = xq - cx + 6 + (2 * cx - 12) * i / 6; b.box(x - .5, x + .5, F + 1.5, F + 2.5, 0, zf((x - xq + cx) / (2 * cx)) + .05, "metal", "td", .12)
    return b, [((-XL, XR), (0, zt + 1.3), (y0, y1)), ((sx, X), (z2, zt + 1.3), (y1, Y)), ((30, 90), (zt, zt + 6.5), (y1 - 14, y1 + 12)), ((xq - cx, xq + cx), (20.8, 22.8), (F, F + 9.6))], (XL + X, D, H)


def one():
    """天神の大きなビル（はば 102・おく行き 74・高さ 97 m）: 金属の格子の店の階・緑のテラス・格子のオフィスの棟・上の張り出した屋根"""
    b = B("hero_one"); W, D, H = 102.0, 74.0, 97.0; X, Y = W / 2, D / 2; f1 = 5.4; n1 = 6; z1 = n1 * f1; bx, by = X - 3, Y - 3
    def lattice(x0, x1, y0, y1, z, n, fh, bay, w, dep, floors):
        """ガラスの前の、金属のたてと横の格子"""
        b.ring(x0, x1, y0, y1, z, n, fh, bay=9.6); zt = z + n * fh
        for (a, e, o) in (((x0, y0), (x1, y0), (0, -1)), ((x1, y0), (x1, y1), (1, 0)), ((x1, y1), (x0, y1), (0, 1)), ((x0, y1), (x0, y0), (-1, 0))):
            a, e, o = V3((*a, 0)), V3((*e, 0)), V3((*o, 0)); L = (e - a).length; d = (e - a) / L; U = V3((0, 0, 1)); k = max(1, round(L / bay))
            for i in range(k + 1):
                p = a + d * (L * i / k) + o * dep + U * z; h = zt - z; b.face(p - d * w / 2, d, U, w, h, "metal", o, True)
                for t in (-1, 1): b.face(p + d * w / 2 * t - o * dep, o, U, dep, h, "metal", d * t, True)
            for j in range(0, n + 1, floors):
                zz = z + j * fh; q0 = a + o * (dep - .06); h = min(w * 1.3, 1.4); zb = min(max(zz - h / 2, z), zt - h); b.face(q0 + U * zb, d, U, L, h, "metal", o, False)
                for t, zq in ((1, zb + h), (-1, zb)): b.quad([a + U * zq, e + U * zq, e + o * (dep - .06) + U * zq, a + o * (dep - .06) + U * zq], [(0, 6.31), (L, 6.31), (L, 6.89), (0, 6.89)], U * t, .95)
    lattice(-bx, bx, -by, by, 0, n1, f1, 8.75, .9, 1.0, 1)
    b.box(-X + 1, X - 1, -Y + 1, Y - 1, z1, z1 + 1.0, "conc", "", stand=False)
    tx, ty0, ty1 = 45.0, -25.0, 31.0; z2 = z1 + 1.0 + 5.4; b.ring(-tx + 3, tx - 3, ty0 + 3, ty1 - 3, z1 + 1.0, 1, 5.4)  # へこんだロビーの階
    for x in (-tx + 2, -tx / 3, tx / 3, tx - 2):
        for y in (ty0 + 2, ty1 - 2): b.box(x - .9, x + .9, y - .9, y + .9, z1 + 1.0, z2, "tile", "td", .15)
    b.box(-tx, tx, ty0, ty1, z2 - .01, z2 + .8, "conc", "t", stand=False)
    for (x0, x1, y0, y1) in ((-X + 3, X - 3, -Y + 3, ty0 - 4), (-X + 3, -tx - 1, ty0 - 4, ty1), (tx + 1, X - 3, ty0 - 4, ty1)):  # 緑のテラス
        b.face((x0, y0, z1 + 1.25), (1, 0, 0), (0, 1, 0), x1 - x0, y1 - y0, "leaf", (0, 0, 1), False); k = round((x1 - x0) * (y1 - y0) / 80)
        for _ in range(k): b.leaf(b.R.uniform(x0 + 2.5, x1 - 2.5), b.R.uniform(y0 + 2, y1 - 2), z1 + 1.2, b.R.uniform(1.4, 2.5), b.R.uniform(1.4, 2.0), b.R.uniform(1.2, 3.2), 5)
    b.rail(-X + 1, X - 1, -Y + 1, Y - 1, z1 + 1.0, 1.1)
    n2 = 11; z3 = 91.5; lattice(-tx, tx, ty0, ty1, z2 + .8, n2, (z3 - z2 - .8) / n2, 7.5, .7, .9, 1)
    b.deck(-tx, tx, ty0, ty1, z3); b.box(-tx - 6, tx + 6, ty0 - 6, ty1 + 6, 94.0, 95.0, "metal", "", stand=False)  # 上の張り出した屋根
    for x in (-tx + 3, 0, tx - 3):
        for y in (ty0 + 3, ty1 - 3): b.box(x - .5, x + .5, y - .5, y + .5, z3, 94.0, "metal", "td")
    b.box(-30, 30, ty0 + 14, ty1 - 14, z3, 94.0, "conc", "td", stand=False); b.plant(-20, 20, 0, 12, 95.0, 1.3)
    b.box(-13.1, 13.1, -Y, -by + .5, 6.0, 6.9, "metal", "", stand=False); b.box(-13.1, 13.1, by - .5, Y, 6.0, 6.9, "metal", "", stand=False)
    for s_ in (-1, 1): b.box(*sorted((s_ * (bx - .5), s_ * X)), -10, 10, 6.0, 6.9, "metal", "", stand=False)
    hits = [((-X + 1, X - 1), (0, z1 + 1), (-Y + 1, Y - 1)), ((-tx + 3, tx - 3), (z1 + 1, z2), (ty0 + 3, ty1 - 3)), ((-tx - .9, tx + .9), (z2, z3), (ty0 - .9, ty1 + .9)), ((-tx - 6, tx + 6), (z3, 95.0), (ty0 - 6, ty1 + 6))]
    return *moved(b, hits, .6, 0), (W, D, H)


def museum():
    """市の博物館（はば 95・おく行き 101・高さ 29 m）: 石の壁の低い大きな館・前のガラスの玄関と石の列柱・まん中のガラスのとがった明かりとり"""
    b = B("hero_museum"); W, D, H = 95.4, 101.0, 29.0; X, Y = W / 2, D / 2; y0 = -Y + 14.0; z1 = 17.0; ex = 22.0
    b.box(-X + 1.2, X - 1.2, y0 + 1.2, Y - 1.2, 0, 1.2, "trim", "td", stand=False)
    # 石の壁: 7 m ごとの浅い柱と、上の細長い窓
    for a, e, o in (((-X + 1.2, y0 + 1.2), (-ex + 2, y0 + 1.2), (0, -1)), ((ex - 2, y0 + 1.2), (X - 1.2, y0 + 1.2), (0, -1)), ((X - 1.2, y0 + 1.2), (X - 1.2, Y - 1.2), (1, 0)), ((X - 1.2, Y - 1.2), (-X + 1.2, Y - 1.2), (0, 1)), ((-X + 1.2, Y - 1.2), (-X + 1.2, y0 + 1.2), (-1, 0))):
        a, e, o = V3((*a, 0)), V3((*e, 0)), V3((*o, 0)); L = (e - a).length; d = (e - a) / L; U = V3((0, 0, 1)); k = max(2, round(L / 7.2))
        b.face(a + U * 1.2, d, U, L, 11.6, "tile", o, False); b.face(a + U * 15.0, d, U, L, 2.0, "conc", o, False)
        g = a - o * .6; q = e - o * .6; b.glazing((g.x, g.y), (q.x, q.y), 12.8, 1, bay=14.4, fh=2.2)
        for z, w in ((12.8, 1), (15.0, -1)): b.quad([a + U * z, e + U * z, q + U * z, g + U * z], [(0, 6.92), (L, 6.92), (L, 7.18), (0, 7.18)], U * w, .9)
        for i in range(k + 1): p = a + d * max(.7, min(L - .7, L * i / k)); c0, c1 = p - d * .7 - o * .6, p + d * .7 + o * .75; b.box(min(c0.x, c1.x), max(c0.x, c1.x), min(c0.y, c1.y), max(c0.y, c1.y), 0, 15.0, "tile", "td", .08, .3)
    b.box(-X, X, y0, Y, z1, z1 + 1.6, "conc", "", stand=False); b.hip(-X + 1, X - 1, y0 + 1, Y - 1, z1 + 1.6, z1 + 3.2, 14, 14, "metal")
    # まん中の高い所と、ガラスのとがった屋根
    b.box(-16, 16, -6, 26, z1 + 2.4, 21.4, "tile", "td", stand=False); b.box(-17, 17, -7, 27, 21.4, 22.2, "conc", "", stand=False); b.hip(-13, 13, -3, 23, 22.2, H, 12.9, 12.9, "glass", 1.9)
    # 玄関: ガラスの広間・列柱・ひさし・石段
    b.glazing((-ex + 2, -Y + 9), (ex - 2, -Y + 9), 1.2, 3, bay=7.2, fh=4.6); b.glazing((ex - 2, -Y + 9), (ex - 2, y0 + 1.2), 1.2, 3, bay=12, fh=4.6); b.glazing((-ex + 2, y0 + 1.2), (-ex + 2, -Y + 9), 1.2, 3, bay=12, fh=4.6)
    b.box(-ex - 1, ex + 1, -Y + 4, y0 + 1.2, 15.0, 17.4, "conc", "b", stand=False); b.box(-ex, ex, -Y + 4, y0 + 1.2, .9, 1.2, "tile", "bd", stand=False, top="tile")
    for i in range(7): x = -ex + 1.2 + (2 * ex - 2.4) * i / 6; b.box(x - .9, x + .9, -Y + 4.6, -Y + 6.4, 1.2, 15.0, "tile", "td", .22, .4)
    for i in range(8): b.box(-ex - 2 + i * .15, ex + 2 - i * .15, -Y + i * .5, y0 + 1.2, i * .15, (i + 1) * .15, "trim", "bd", stand=False)
    b.box(-20, 20, Y - 1.4, Y - .4, 3.0, 11.6, "wall", "td", stand=False)  # うしろの展望の窓
    hits = [((-X, X), (0, 18.6), (y0, Y)), ((-16, 16), (18.6, 22.2), (-7, 27)), ((-7, 7), (22.2, 26.0), (3, 17)), ((-ex + 2, ex - 2), (0, 17.4), (-Y + 9, y0)), ((-ex - 1, ex + 1), (15.0, 17.4), (-Y + 4, -Y + 9)), ((-ex - 1, ex + 1), (0, .6), (-Y + 1.5, -Y + 9)), ((-ex, ex), (0, 1.2), (-Y + 3.6, -Y + 9))]
    return *moved(b, hits, 0, 1.7), (W, D, H)


def kokusai():
    """港の国際センター（はば 86・おく行き 94・高さ 34.8 m）: たての柱がならぶ大きな箱・四方へ下がる金属の屋根・入口の深いひさし"""
    b = B("hero_kokusai"); W, D, H = 86.0, 94.0, 34.8; X, Y = W / 2, D / 2; y0 = -Y + 9; x1, yb = X - 2.6, Y - 2.6; z1 = 22.0
    # 下は窓のある 1〜2 階、上は石の壁
    b.ring(-x1, x1, y0, yb, .9, 2, 4.2, bay=12.0); b.box(-x1 - .2, x1 + .2, y0 - .2, yb + .2, 0, .9, "tile", "td", stand=False)
    b.box(-x1, x1, y0, yb, 9.3, z1, "tile", "t", stand=False)
    for a, e, o in (((-x1, y0), (x1, y0), (0, -1)), ((x1, y0), (x1, yb), (1, 0)), ((x1, yb), (-x1, yb), (0, 1)), ((-x1, yb), (-x1, y0), (-1, 0))):
        a, e, o = V3((*a, 0)), V3((*e, 0)), V3((*o, 0)); L = (e - a).length; d = (e - a) / L; k = round(L / 7.4)
        for i in range(k + 1): p = a + d * max(.65, min(L - .65, L * i / k)); c0, c1 = p - d * .65, p + d * .65 + o * 1.5; b.box(min(c0.x, c1.x), max(c0.x, c1.x), min(c0.y, c1.y), max(c0.y, c1.y), 0, z1, "conc", "td", .14, .4)
    b.box(-X, X, y0 - 2.6, Y, z1, z1 + 1.7, "metal", "t", stand=False); b.hip(-X, X, y0 - 2.6, Y, z1 + 1.7, 32.4, 24.5, 27.0, "metal", 3.0)
    cy = (y0 - 2.6 + Y) / 2; b.box(-18, 18, cy - 12, cy + 12, 31.4, 33.8, "wall", "td", stand=False); b.hip(-19.2, 19.2, cy - 13.2, cy + 13.2, 33.8, H, 8, 8, "metal")  # 明かりとり
    b.box(-24, 24, -Y, y0 + .2, 6.4, 7.7, "metal", "b", stand=False)
    for x in (-21, -7, 7, 21): b.box(x - .6, x + .6, -Y + 1, -Y + 2.2, 0, 6.4, "tile", "td", .15, .4)
    for i in range(4): b.box(-24 + i * .3, 24 - i * .3, -Y + 3 + i * .4, y0, i * .2, (i + 1) * .2, "trim", "bd", stand=False)
    return b, [((-X, X), (0, z1 + 1.7), (y0 - 1.5, Y)), ((-X + 13, X - 13), (z1 + 1.7, 28.5), (y0 + 10, Y - 12.5)), ((-20, 20), (28.5, H), (cy - 13.2, cy + 13.2)), ((-24, 24), (6.4, 7.7), (-Y, y0)), ((-23, 23), (0, .8), (-Y + 4.2, y0))], (W, D, H)


def plans():
    Q = json.load(open(f"{DESIGN}/plans.json"))
    for v in Q.values(): corners([v["edges"]])
    return Q


def slab(b, P, z0, z1, band="conc", out=0.0):
    """平面の形の板（ふち・上・下）"""
    for p, q in P["edges"]:
        p, q = V3((*p, 0)), V3((*q, 0)); L = (q - p).length; b.face(p + UPV * z0, (q - p) / L, UPV, L, z1 - z0, band, (q - p).cross(UPV), False)
    plan_top(b, P["tris"], z1, band)


def hits_of(P, z0, z1): return [((x0, x1), (z0, z1), (y0, y1)) for x0, x1, y0, y1 in P["hit"]]


def dome():
    """ドーム（直径 250・高さ 84.8 m）: 石の台・ガラスと柱の丸いかべ・ふちの輪・放射の骨のある金属の屋根・正面の大階段"""
    b = B("hero_dome"); N = 40; zd, ze, H = 7.0, 40.0, 84.8; at = lambda r, i, z=0: V3((r * math.sin(2 * math.pi * i / N), -r * math.cos(2 * math.pi * i / N), z)); hits = []
    seg = lambda r0, z0, r1, z1, band, out, n=N, lo=0: [b.solid([at(r0, i + lo, z0), at(r0, i + 1 + lo, z0), at(r1, i + 1 + lo, z1), at(r1, i + lo, z1)], band, (at(1, i + .5 + lo) * out[0]) + UPV * out[1]) for i in range(n)]
    for k in range(4): seg(124.6, zd * k / 4, 124.6, zd * (k + 1) / 4, "tile", (1, 0))
    plan_top(b, [[(*at(r_, j)[:2], 0) for r_, j in t] for i in range(N) for t in (((124.4, i), (124.4, i + 1), (106, i + 1)), ((124.4, i), (106, i + 1), (106, i)))], zd); seg(124.6, zd, 124.6, zd + 1.1, "trim", (1, 0)); seg(124.2, zd, 124.2, zd + 1.1, "trim", (-1, 0)); seg(124.6, zd + 1.1, 124.2, zd + 1.1, "trim", (0, 1))
    for i in range(N): plan_wall(b, (at(108, i)[:2], at(108, i + 1)[:2]), zd, 6, 5.0, dep=.9, sp=1.1, pier=1.6, brick=False, sof=1)
    for z0, z1, r0, r1, o in ((37.0, 38.0, 108.0, 113.5, (0, -1)), (38.0, 39.6, 113.5, 113.5, (1, 0)), (39.6, 41.2, 113.5, 113.5, (1, 0)), (41.2, 41.2, 113.5, 110.0, (0, 1))): seg(r0, z0, r1, z1, "conc", o)
    cap = lambda r: 41.2 + (H - .8 - 41.2) * (math.sqrt(max(0, 1 - (r / 150) ** 2)) - math.sqrt(1 - (110 / 150) ** 2)) / (1 - math.sqrt(1 - (110 / 150) ** 2))
    R_ = [110, 101, 91, 80, 68, 55, 41, 27, 13]; m_, sl = T / TILE["metal"], 0
    for r0, r1 in zip(R_, R_[1:]):
        dl = math.hypot(r0 - r1, cap(r1) - cap(r0))
        for i in range(N): w = 2 * math.pi * r0 / N; g = w * (1 - r1 / r0) / 2; o_ = w / 2; b.ext("metal").quad([at(r0, i, cap(r0)), at(r0, i + 1, cap(r0)), at(r1, i + 1, cap(r1)), at(r1, i, cap(r1))], [(-o_ * m_, sl * m_), ((w - o_) * m_, sl * m_), ((w - g - o_) * m_, (sl + dl) * m_), ((g - o_) * m_, (sl + dl) * m_)], at(.4, i + .5) + UPV)
        sl += dl
    for i in range(N): b.solid([at(13, i, cap(13)), at(13, i + 1, cap(13)), (0, 0, H - .8)], "metal", UPV)
    for i in range(0, N, 4):  # 放射の骨
        a_ = 2 * math.pi * i / N; t = V3((math.cos(a_), math.sin(a_), 0)) * .9
        for r0, r1 in zip(R_, R_[1:]):
            p, q = at(r0, i, cap(r0)), at(r1, i, cap(r1)); L = (q - p).length; u = UPV * .8
            b.quad([p - t + u, p + t + u, q + t + u, q - t + u], [(0, 6.92), (0, 7.18), (L, 7.18), (L, 6.92)], UPV)
            for s_ in (-1, 1): b.quad([p + t * s_ - u * .3, q + t * s_ - u * .3, q + t * s_ + u, p + t * s_ + u], TRIM(L), t * s_)
    b.tower(0, 0, 14.0, cap(13) - .6, H, "conc", 20, fh=2.0)
    n = 14  # 大階段（はば 40 m・台の前。1 段 0.5 m）
    for k in range(n): b.box(-20, 20, -135.0 + k * .85, -122.0, zd * k / n, zd * (k + 1) / n, "trim", "bd", stand=False)
    for s_ in (-1, 1): b.box(*sorted((s_ * 20, s_ * 21.6)), -135.4, -122.0, 0, zd + 1.1, "tile", "bd", stand=False)
    b.box(-32, 32, -119.5, -104.0, 18.2, 19.4, "conc", "b", stand=False)
    for x in (-29, -14.5, 0, 14.5, 29): b.box(x - .8, x + .8, -118.6, -117.0, zd, 18.2, "tile", "td", .2)
    hits += [("cyl", (0, 0), 249.0, (0, zd)), ("cyl", (0, 0), 218.0, (zd, 41.0)), ("cyl", (0, 0), 190.0, (41.0, 57.0)), ("cyl", (0, 0), 136.0, (57.0, 72.0)), ("cyl", (0, 0), 70.0, (72.0, H - 2)), ((-32, 32), (18.2, 19.4), (-119.5, -104))]
    hits += [((-20, 20), (0, zd * (k + 2) / n), (-135.0 + (k + .5) * .85, -122.0)) for k in range(0, n - 1, 2)]
    return b, hits, None


def ezo():
    """ドームのとなりのビル（地図の輪郭の内がわ・高さ 40 m は設計値）: ガラスの低い階と、金属の板のかべの高い階・屋上の庭"""
    b = B("hero_ezo"); Q = plans(); P, T_ = Q["ezo"], Q["ezo_top"]; f = 5.4
    for e in P["edges"]:
        plan_wall(b, e, 0, 3, f, dep=.8, sp=1.3, pier=1.2, brick=False, sof=2); p, q = V3((*e[0], 0)), V3((*e[1], 0)); L = (q - p).length; d = (q - p) / L; o = d.cross(UPV)
        for k in range(4):
            z = (3 + k) * f; g = o * -.35
            b.face(p + UPV * (z + 1.0), d, UPV, L, f - 1.0, "metal", o, False); b.glazing((p + g + d * cut(p, .35))[:2], (q + g - d * cut(q, .35))[:2], z, 1, bay=99, fh=1.0)
        b.face(p + UPV * 7 * f, d, UPV, L, 1.4, "conc", o, False); ip, iq = p - o * .4 + d * cut(p, .4), q - o * .4 - d * cut(q, .4); b.quad([p + UPV * (7 * f + 1.4), q + UPV * (7 * f + 1.4), iq + UPV * (7 * f + 1.4), ip + UPV * (7 * f + 1.4)], TRIM(L), UPV); b.face(ip + UPV * 7 * f, d, UPV, (iq - ip).length, 1.4, "conc", -o, False)
    plan_top(b, P["tris"], 7 * f); plan_top(b, T_["tris"], 7 * f + .3, "leaf", 1.0)
    for e in T_["edges"]: m = (V3((*e[0], 0)) + V3((*e[1], 0))) / 2; b.leaf(m.x, m.y, 7 * f + .3, 1.6, 1.6, 2.2, 6)
    return b, hits_of(P, 0, 7 * f + 1.4), None


def seatower():
    """海辺のタワー（高さ 234 m）: 三角のガラスの塔・石の足もと・張り出した展望の階・細くなる金属の柱と先。となりの低い館"""
    b = B("hero_seatower"); Q = plans(); P, I_, S_ = Q["tower"], Q["tower_in"], Q["tower_side"]; f = 3.6; ga = 32 * f; H = 234.0
    c = V3((sum(e[0][0] for e in P["edges"]) / len(P["edges"]), sum(e[0][1] for e in P["edges"]) / len(P["edges"]), 0))
    for e in P["edges"]: plan_wall(b, e, 0, 1, 5.0, dep=.9, sp=1.2, pier=1.4, brick=False, sof=1)
    plan_top(b, P["tris"], 5.0)
    for e in I_["edges"]: b.glazing(e[0], e[1], 5.0, 31, bay=99, fh=(ga - 5) / 31); b.glazing(e[0], e[1], ga + 13.5, 5, bay=99)
    co = []  # 三角の角の金属の柱
    for i, e in enumerate(I_["edges"]):
        a, d1 = V3((*e[0], 0)), V3((e[1][0] - e[0][0], e[1][1] - e[0][1], 0)).normalized(); e0 = I_["edges"][i - 1]; d0 = V3((e0[1][0] - e0[0][0], e0[1][1] - e0[0][1], 0)).normalized()
        if d0.dot(d1) < .9: co.append((a, d0, d1))
    zt = ga + 13.5 + 5 * f
    for a, d0, d1 in co:
        n0, n1 = d0.cross(UPV) * .3, d1.cross(UPV) * .3
        b.face(a - d0 * 1.1 + n0 + UPV * 5, d0, UPV, 1.4, zt - 5, "metal", n0, True); b.face(a - d1 * .3 + n1 + UPV * 5, d1, UPV, 1.4, zt - 5, "metal", n1, True)
        b.face(a - d0 * 1.1 + UPV * 5, n0.normalized(), UPV, .3, zt - 5, "metal", -d0, True); b.face(a + d1 * 1.1 + UPV * 5, n1.normalized(), UPV, .3, zt - 5, "metal", d1, True)
    for k in range(3):  # 展望の 3 階（張り出し）
        z = ga + k * 4.5
        for e in P["edges"]: plan_wall(b, e, z, 1, 4.5, dep=.3, sp=.9, pier=.5, brick=False, sof=0)
    for z, o in ((ga, -1), (ga + 13.5, 1)):
        for t in P["tris"]: b.quad([(x, y, z) for x, y, _ in t], [(x, 5.42 + .86 * v) for x, y, v in t], UPV * o, .85)
    plan_top(b, I_["tris"], zt)
    z0 = zt
    for r0, r1, z1, sg in ((4.2, 3.4, zt + 14, 6), (2.4, 1.7, zt + 45, 6), (1.2, .7, zt + 75, 6), (.45, .15, H, 4)):  # 先へ細くなる柱
        A_ = [(c.x + math.cos(2 * math.pi * i / sg), c.y + math.sin(2 * math.pi * i / sg)) for i in range(sg)]; pt = lambda i, r, z: V3((c.x + (A_[i % sg][0] - c.x) * r, c.y + (A_[i % sg][1] - c.y) * r, z)); m_ = max(1, round((z1 - z0) / 8))
        for k in range(m_):
            t0, t1 = k / m_, (k + 1) / m_; ra, rb = r0 + (r1 - r0) * t0, r0 + (r1 - r0) * t1; za, zb = z0 + (z1 - z0) * t0, z0 + (z1 - z0) * t1
            for i in range(sg): b.solid([pt(i, ra, za), pt(i + 1, ra, za), pt(i + 1, rb, zb), pt(i, rb, zb)], "metal", pt(i, 1, 0) + pt(i + 1, 1, 0) - c * 2)
        for i in range(sg): b.solid([(c.x, c.y, z1), pt(i, r1, z1), pt(i + 1, r1, z1)], "metal", UPV)
        if sg == 6 and z1 < H - 1: b.tower(c.x, c.y, r1 + .9, z1 - .8, z1, "metal", 8, fh=.8)
        z0 = z1
    for e in S_["edges"]: plan_wall(b, e, 0, 4, 3.9, dep=.5, sp=1.0, pier=.9, brick=False, sof=2, top=1.2)
    plan_top(b, S_["tris"], 15.6)
    return b, hits_of(I_, 0, zt) + hits_of(P, ga, ga + 13.5) + [("cyl", (c.x, c.y), 5.0, (zt, zt + 45))] + hits_of(S_, 0, 16.8), None


def marizon():
    """海の上の白い館（高さ 25 m）: 石の台・大きなガラスの 2 階・内がわへ引いた上の階と金属の屋根。となりの低い館"""
    b = B("hero_marizon"); Q = plans(); z = 2.0; slab(b, Q["mari_deck"], 0, z, "tile"); f = 5.4
    for e in Q["mari"]["edges"]: plan_wall(b, e, z, 2, f, dep=.7, sp=1.2, pier=1.0, brick=False, sof=2, top=1.1)
    plan_top(b, Q["mari"]["tris"], z + 2 * f)
    for e in Q["mari_up"]["edges"]: plan_wall(b, e, z + 2 * f, 2, 5.0, dep=.5, sp=1.4, pier=.9, brick=False, sof=0, top=1.3)
    plan_top(b, Q["mari_up"]["tris"], z + 2 * f + 10.0, "metal", 1.0)
    for x, y in ((8, -22), (4, 12)): b.plant(x - 3.5, x + 3.5, y - 3, y + 3, z + 2 * f + 10.0, 1.6)
    for e in Q["mari_s"]["edges"]: plan_wall(b, e, z, 1, 4.0, dep=.5, sp=.9, pier=.8, brick=False, sof=1, top=.8)
    plan_top(b, Q["mari_s"]["tris"], z + 4.0)
    return b, hits_of(Q["mari_deck"], 0, z) + hits_of(Q["mari"], z, z + 2 * f) + hits_of(Q["mari_up"], z + 2 * f, z + 2 * f + 11.3) + hits_of(Q["mari_s"], z, z + 4.8), None


def shipgarden():
    """船の形の公園の館（高さ 12.2 m）: 先のとがったガラスの 2 階・屋上の庭と手すり・上の小さな部屋"""
    b = B("hero_shipgarden"); Q = plans(); P, U_ = Q["ship"], Q["ship_up"]; f = 4.1
    for e in P["edges"]: plan_wall(b, e, 0, 2, f, dep=.45, sp=.8, pier=.5, brick=False, sof=2, top=1.0)
    plan_top(b, P["tris"], 2 * f, "tile", 1.0)
    for e in U_["edges"]: plan_wall(b, e, 2 * f, 1, 3.4, dep=.3, sp=.7, pier=.4, brick=False, sof=1, top=.6)
    plan_top(b, U_["tris"], 2 * f + 3.4, "metal", 1.0)
    for p, q in P["edges"][::2]:
        p, q = V3((*p, 0)), V3((*q, 0)); o = (q - p).normalized().cross(UPV); m = (p + q) / 2 - o * 1.2
        if (q - p).length > 3: b.leaf(m.x, m.y, 2 * f, .6, .6, 1.2, 6)
    return b, hits_of(P, 0, 2 * f + 1.0) + hits_of(U_, 2 * f + 1.0, 12.2), None


TR = {"slate": (0, 1, .004, .270), "ashlar": (0, 1, .278, .372), "smooth": (0, 1, .482, .542), "copper": (.62, .858, .56, .99), "door": (.256, .608, .55, .995), "wood": (.2545, .2735, .56, .985)}


def trim_kit(b):
    """赤れんがの館の trim の組で、面・長方形・かたまりを作る道具"""
    W, S, U = 4.4, 4.4, UPV
    def q(p, uv, out, tone=1.0): b.quad(p, [(x * T, y * T) for x, y in uv], out, tone)
    def pan(o, r_, w, h, k, out, u=None, tone=1.0, rep=True):  # 長方形。slate・ashlar・smooth は横にくり返す
        o, r_, u = V3(o), V3(r_), V3(u or U); u0, u1, v0, v1 = TR[k]; bh = (v1 - v0) * S; n = max(1, round(h / bh)) if u1 - u0 == 1 else 1
        for i in range(n):
            a = b.R.random() if u1 - u0 == 1 else u0; c = a + w / W if u1 - u0 == 1 else u1; hh = h / n; vt = v0 + min(v1 - v0, hh / S) if u1 - u0 == 1 else v1
            q([o + u * hh * i, o + u * hh * i + r_ * w, o + u * hh * (i + 1) + r_ * w, o + u * hh * (i + 1)], [(a, v0), (c, v0), (c, vt), (a, vt)], out, tone)
    def bx(x0, x1, y0, y1, z0, z1, k, skip=""):
        for t, o, r_, w, out in (("f", (x0, y0, z0), (1, 0, 0), x1 - x0, (0, -1, 0)), ("b", (x0, y1, z0), (1, 0, 0), x1 - x0, (0, 1, 0)), ("l", (x0, y0, z0), (0, 1, 0), y1 - y0, (-1, 0, 0)), ("r", (x1, y0, z0), (0, 1, 0), y1 - y0, (1, 0, 0))):
            if t not in skip: pan(o, r_, w, z1 - z0, k, out)
        if "t" not in skip: pan((x0, y0, z1), (1, 0, 0), x1 - x0, y1 - y0, k, U, (0, 1, 0))
        if "d" not in skip: pan((x0, y0, z0), (1, 0, 0), x1 - x0, y1 - y0, k, -U, (0, 1, 0), .8)
    return q, pan, bx


def grounds(): return json.load(open(f"{DESIGN}/grounds.json"))


def kego_g():
    """神社の境内（地図の空き地の形）: 玉砂利・石の参道・石の鳥居・石の灯ろう・まわりの石の柵・手水の屋根。木は入れない（街の木を置く）"""
    b = B("hero_kego_g"); Q = grounds()["kego"]; q, pan, bx = trim_kit(b); U = UPV; z = .15; hits = [((x0, x1), (-.3, z), (a, c)) for x0, x1, a, c in Q["site"]["hit"]]
    plan_top(b, Q["gravel"], z, "gravel"); plan_top(b, Q["way"], z, "tile")
    SM = (.482, .542); col = lambda p, r0, r1, z0, z1, n=10: [q([(p[0] + r0 * math.cos(a), p[1] + r0 * math.sin(a), z0), (p[0] + r0 * math.cos(c), p[1] + r0 * math.sin(c), z0), (p[0] + r1 * math.cos(c), p[1] + r1 * math.sin(c), z1), (p[0] + r1 * math.cos(a), p[1] + r1 * math.sin(a), z1)], [(z0 / 4.4, SM[0]), (z0 / 4.4, SM[1]), (z1 / 4.4, SM[1]), (z1 / 4.4, SM[0])], (math.cos((a + c) / 2), math.sin((a + c) / 2), 0)) for a, c in ((2 * math.pi * i / n, 2 * math.pi * (i + 1) / n) for i in range(n))]
    for p, e in Q["site"]["edges"]: p, e = V3((*p, 0)), V3((*e, 0)); L = (e - p).length; pan(p - U * .3, (e - p) / L, L, z + .3, "smooth", (e - p).cross(U))
    # 鳥居（高さ 5.4 m・字は入れない）
    ty, tw, th = Q["y0"] + 4.2, 2.5, 4.5
    for s_ in (-1, 1): col((s_ * tw, ty), .52, .46, z, z + .45); col((s_ * tw, ty), .32, .27, z + .45, th, 12); hits.append(((s_ * tw - .3, s_ * tw + .3), (z, th), (ty - .3, ty + .3)))
    X_ = [-3.7, -2.6, -1.3, 0, 1.3, 2.6, 3.7]; up = lambda x: .34 * abs(x / 3.7) ** 2.4
    for z0, h, d, k in ((th - .05, .3, .26, .94), (th + .25, .34, .36, 1.0)):
        for a, c in zip(X_, X_[1:]):
            a, c = a * k, c * k; A_, C = [V3((a, ty + y, z0 + up(a) + v)) for y, v in ((-d, 0), (d, 0), (d + .05, h), (-d - .05, h))], [V3((c, ty + y, z0 + up(c) + v)) for y, v in ((-d, 0), (d, 0), (d + .05, h), (-d - .05, h))]
            for m, o in enumerate(((0, 0, -1), (0, 1, 0), (0, 0, 1), (0, -1, 0))): n = (m + 1) % 4; q([A_[m], C[m], C[n], A_[n]], [(a / 4.4, SM[0]), (c / 4.4, SM[0]), (c / 4.4, SM[1]), (a / 4.4, SM[1])], o)
            for P_, o, t in ((A_, -1, a == X_[0] * k), (C, 1, c == X_[-1] * k)):
                if t: q(P_, [(.1, SM[0]), (.2, SM[0]), (.2, SM[1]), (.1, SM[1])], (o, 0, 0))
    bx(-3.15, 3.15, ty - .16, ty + .16, 3.35, 3.7, "smooth"); bx(-.2, .2, ty - .14, ty + .14, 3.7, th, "smooth", "td")
    # 灯ろう（2 対）
    for y in (ty + 5.2, ty + 10.4):
        for s_ in (-1, 1):
            x = s_ * 3.1; p = (x, y); bx(x - .42, x + .42, y - .42, y + .42, z, z + .22, "smooth", "d"); col(p, .17, .15, z + .22, 1.45, 8); bx(x - .34, x + .34, y - .34, y + .34, 1.45, 1.62, "smooth"); bx(x - .23, x + .23, y - .23, y + .23, 1.62, 2.05, "ashlar", "td")
            for a, c, o in (((-1, -1), (1, -1), (0, -1)), ((1, -1), (1, 1), (1, 0)), ((1, 1), (-1, 1), (0, 1)), ((-1, 1), (-1, -1), (-1, 0))): q([(x + a[0] * .52, y + a[1] * .52, 2.08), (x + c[0] * .52, y + c[1] * .52, 2.08), (x + c[0] * .1, y + c[1] * .1, 2.42), (x + a[0] * .1, y + a[1] * .1, 2.42)], [(.1, SM[0]), (.336, SM[0]), (.24, SM[1]), (.19, SM[1])], (*o, 1))
            q([(x - .52, y - .52, 2.08), (x + .52, y - .52, 2.08), (x + .52, y + .52, 2.08), (x - .52, y + .52, 2.08)], [(.1, SM[0]), (.3, SM[0]), (.3, SM[1]), (.1, SM[1])], -U, .8); bx(x - .1, x + .1, y - .1, y + .1, 2.36, 2.62, "smooth", "d"); hits.append(((x - .42, x + .42), (z, 2.5), (y - .42, y + .42)))
    seen = set()  # 石の柵（低い台・柱・横の石）
    for p, e in Q["fence"]:
        p, e = V3((*p, 0)), V3((*e, 0)); L = (e - p).length
        if L < 1: continue
        d = (e - p) / L; o = d.cross(U); m = max(1, round(L / 2.4))
        for h0, h1, w in ((z, z + .3, .2), (.92, 1.08, .07)):
            for t in (1, -1): pan(p + o * w * t + U * h0, d, L, h1 - h0, "smooth", o * t)
            pan(p - o * w + U * h1, d, L, 2 * w, "smooth", U, o)
        for i in range(m + 1):
            c = p + d * L * i / m; end = i in (0, m); g_ = .22 if end else .13; key = (round(c.x, 1), round(c.y, 1))
            if key in seen: continue
            seen.add(key); bx(c.x - g_, c.x + g_, c.y - g_, c.y + g_, z if end else z + .3, 1.42 if end else 1.3, "smooth", "d")
        lo, hi = [min(p[i], e[i]) - .15 for i in (0, 1)], [max(p[i], e[i]) + .15 for i in (0, 1)]
        if min(hi[0] - lo[0], hi[1] - lo[1]) < 1.2: hits.append(((lo[0], hi[0]), (z, 1.3), (lo[1], hi[1])))
    # 手水の屋根と水ばち
    cx, cy = -9.5, ty + 7.5
    for sx in (-1, 1):
        for sy in (-1, 1): bx(cx + sx * 1.35 - .1, cx + sx * 1.35 + .1, cy + sy * .9 - .1, cy + sy * .9 + .1, z, 2.5, "wood", "td")
    for sy in (-1, 1): bx(cx - 1.6, cx + 1.6, cy + sy * .9 - .09, cy + sy * .9 + .09, 2.4, 2.6, "wood")
    for sy in (-1, 1): pan((cx - 2.0, cy + sy * 1.65, 2.42), (1, 0, 0), 4.0, math.hypot(1.65, 1.05), "slate", (0, sy, 1.5), V3((0, -sy * 1.65, 1.05)).normalized()); pan((cx - 2.0, cy + sy * 1.65, 2.36), (1, 0, 0), 4.0, math.hypot(1.65, 1.05), "wood", (0, -sy, -1.5), V3((0, -sy * 1.65, 1.05)).normalized(), .8)
    for sx in (-1, 1): q([(cx + sx * 1.6, cy - .95, 2.6), (cx + sx * 1.6, cy + .95, 2.6), (cx + sx * 1.6, cy, 3.32)], [(.2545, .56), (.2735, .56), (.264, .8)], (sx, 0, 0))
    bx(cx - 2.05, cx + 2.05, cy - .12, cy + .12, 3.38, 3.6, "copper", "d"); bx(cx - .9, cx + .9, cy - .45, cy + .45, z, .85, "ashlar", "d")
    hits += [((cx - .9, cx + .9), (z, .85), (cy - .45, cy + .45)), ((cx - 2, cx + 2), (2.4, 3.4), (cy - 1.6, cy + 1.6))]
    return b, hits, None


def shipgarden_g():
    """船の庭の地面（地図の中州の形）: 石の板の広場・川ぞいの手すり・ふち石のある芝生と低い植えこみ。館の先は、川の上へ張り出すデッキ"""
    b = B("hero_shipgarden_g"); Q = grounds()["shipgarden"]; z = .42; U = UPV; plan_top(b, Q["pave"], z, "tile")
    for p, e in Q["site"]["edges"]: p, e = V3((*p, 0)), V3((*e, 0)); L = (e - p).length; b.face(p - U * 3.2, (e - p) / L, U, L, z + 3.2, "conc", (e - p).cross(U), False)
    for F in Q["beds"]:
        plan_top(b, F["tris"], z + .22, "leaf", 1.0); corners([F["edges"]])
        for p, e in F["edges"]:
            p, e = V3((*p, 0)), V3((*e, 0)); L = (e - p).length
            if L < .05: continue
            d = (e - p) / L; o = d.cross(U); h = U * (z + .32); p1, e1 = p - o * .25 + d * cut(p, .25), e - o * .25 - d * cut(e, .25)  # 角は、となりのふち石とぴったり合わせる
            b.quad([p + U * z, e + U * z, e + h, p + h], TRIM(L), o); b.quad([p + h, e + h, e1 + h, p1 + h], TRIM(L), U); b.quad([p1 + U * (z + .1), e1 + U * (z + .1), e1 + h, p1 + h], TRIM(L), -o)
        for x, y in F["pts"]: b.leaf(x, y, z + .2, .75, .75, .8, 7)
    hits = [((x0, x1), (-3.2, z), (a, c)) for x0, x1, a, c in Q["site"]["hit"]]
    seen = set()
    for p, e in Q["rail"]:
        p, e = V3((*p, 0)), V3((*e, 0)); L = (e - p).length; d = (e - p) / L; o = d.cross(U); m = max(1, round(L / 2.0))
        for h0, h1, w in ((1.0, 1.1, .06), (.55, .6, .03), (.25, .3, .03)):
            for t in (1, -1): b.quad([p + o * w * t + U * (z + h0), e + o * w * t + U * (z + h0), e + o * w * t + U * (z + h1), p + o * w * t + U * (z + h1)], [(0, 6.4), (L, 6.4), (L, 6.5), (0, 6.5)], o * t)
            b.quad([p - o * w + U * (z + h1), e - o * w + U * (z + h1), e + o * w + U * (z + h1), p + o * w + U * (z + h1)], [(0, 6.4), (L, 6.4), (L, 6.5), (0, 6.5)], U)
        for i in range(m + 1):
            c = p + d * L * i / m; key = (round(c.x, 1), round(c.y, 1))
            if key in seen: continue
            seen.add(key); b.box(c.x - .05, c.x + .05, c.y - .05, c.y + .05, z, z + 1.02, "metal", "td", stand=True)
    return b, hits, None


def kego():
    """神社の社殿（外わく 14.6 × 13.1 m）: 石の台と石段・木の柱と戸・のきの反った入母屋のかわら屋根・銅の棟・正面の向拝。画像は赤れんがの館の trim の組。形は、よくある社殿を自分の比で作ったもの"""
    b = B("hero_kego"); W, S = 4.4, 4.4; U = UPV; q, pan, bx = trim_kit(b)
    def roof(P, k="slate", tone=1.0):  # P = 段ごとの点の列（下 → 上）。1 段に 1 回、かわらの帯を貼る
        u0, u1, v0, v1 = TR[k]
        for A_, C in zip(P, P[1:]):
            d = 0
            for i in range(len(A_) - 1):
                a, c, e, f = map(V3, (A_[i], A_[i + 1], C[i + 1], C[i])); w = (c - a).length; h = min(v1 - v0, ((e + f) / 2 - (a + c) / 2).length / S); n = (c - a).cross(f - a); n = n if n.length > 1e-6 else (c - a).cross(e - a); n = n if n.z > 0 else -n
                q([a, c, e, f], [(d, v0), (d + w / W, v0), (d + w / W, v0 + h), (d, v0 + h)] if u1 - u0 == 1 else [(u0, v0), (u0, v0 + .3), (u1, v0 + .3), (u1, v0)], n, tone); d += w / W
    X, Y0, Y1, ze = 7.3, -4.0, 6.55, 3.9; cy = (Y0 + Y1) / 2; D = Y1 - cy
    bx(-6.1, 6.1, Y0 + 1.0, Y1 - 1.0, 0, .75, "ashlar", "d")                                   # 石の台
    for i in range(4): bx(-2.2, 2.2, -5.9 + i * .72, Y0 + 1.0, .1875 * i, .1875 * (i + 1), "smooth", "bd")  # 石段
    wx, y0, y1 = 5.0, Y0 + 2.0, Y1 - 1.9; zt = ze + .5
    for o, r_, L, out in (((-wx, y0, .75), (1, 0, 0), 2 * wx, (0, -1, 0)), ((wx, y0, .75), (0, 1, 0), y1 - y0, (1, 0, 0)), ((wx, y1, .75), (-1, 0, 0), 2 * wx, (0, 1, 0)), ((-wx, y1, .75), (0, -1, 0), y1 - y0, (-1, 0, 0))):
        n = 5 if L > 8 else 3; w = L / n
        for i in range(n): pan(V3(o) + V3(r_) * w * i, r_, w, zt - .75, "door", out, tone=1.0 if out[1] < 0 else .82)
        for i in range(n):
            c = V3(o) + V3(r_) * w * i; bx(c.x - .17, c.x + .17, c.y - .17, c.y + .17, .75, zt, "wood", "td")
        a = V3(o) + V3(out) * .12 + U * (zt - 1.15); pan(a, r_, L, .3, "smooth", out)          # 白い横の帯（長押の上）
    N = 6; lift = lambda t: .55 * abs(2 * t - 1) ** 2.6
    def ring(ix, z, up):  # のきの四角の輪（角へ向かって反り上がる）
        c = [(-X + ix, Y0 + ix), (X - ix, Y0 + ix), (X - ix, Y1 - ix), (-X + ix, Y1 - ix), (-X + ix, Y0 + ix)]; out = []
        for (ax, ay), (bx_, by) in zip(c, c[1:]): out += [(ax + (bx_ - ax) * t / N, ay + (by - ay) * t / N, z + lift(t / N) * up) for t in range(N)]
        return out + [out[0]]
    e0, e1 = ring(0, ze - .22, 1), ring(0, ze, 1); roof([e0, e1], "wood")
    for i in range(4 * N): q([e0[i], e0[i + 1], (max(-wx, min(wx, e0[i + 1][0])), max(y0, min(y1, e0[i + 1][1])), ze + .1), (max(-wx, min(wx, e0[i][0])), max(y0, min(y1, e0[i][1])), ze + .1)], [(.2545, .56), (.2545, .8), (.2735, .8), (.2735, .56)], -U, .8)
    G = 2.9; roof([e1, ring(1.0, ze + .42, .55), ring(2.0, ze + .98, .2), ring(G, ze + 1.62, 0)])
    zg, zr, gx = ze + 1.62, 7.75, X - G + .5; prof = [(D - G, zg), ((D - G) * .62, zg + .62), ((D - G) * .3, zg + 1.3), (0, zr)]  # 上の切妻
    for s_ in (-1, 1): roof([[(-gx, cy + s_ * a, z), (0, cy + s_ * a, z), (gx, cy + s_ * a, z)] for a, z in prof])
    for s_ in (-1, 1):
        g = s_ * (X - G)
        for (a, z), (c, w) in zip(prof, prof[1:]): q([(g, cy - a, z), (g, cy + a, z), (g, cy + c, w), (g, cy - c, w)], [(.482, .56), (.56, .56), (.56, .7), (.482, .7)], (s_, 0, 0), .9)
        for t in (-1, 1):  # 破風の板
            for (a, z), (c, w) in zip(prof, prof[1:]):
                o = s_ * gx; q([(o, cy + t * a, z - .3), (o, cy + t * c, w - .3), (o, cy + t * c, w + .04), (o, cy + t * a, z + .04)], [(.2545, .56), (.2545, .8), (.2735, .8), (.2735, .56)], (s_, 0, 0))
                q([(o, cy + t * a, z - .3), (o, cy + t * c, w - .3), (g, cy + t * c, w - .3), (g, cy + t * a, z - .3)], [(.2545, .56), (.2545, .8), (.2735, .8), (.2735, .56)], -U, .8)
    bx(-gx - .1, gx + .1, cy - .22, cy + .22, zr - .15, zr + .3, "copper", "d")                # 銅の棟
    for s_ in (-1, 1): bx(*sorted((s_ * (gx - .1), s_ * (gx + .25))), cy - .32, cy + .32, zr - .25, zr + .62, "copper", "d")
    for sx in (-1, 1):  # すみ棟
        for sy in (-1, 1):
            R_ = [(0, ze + .55), (1, ze + .42 + .3), (2, ze + 1.09), (G, ze + 1.62)]
            for (a, z), (c, w) in zip(R_, R_[1:]):
                p, t = V3((sx * (X - a), cy + sy * (D - a), z)), V3((sx * (X - c), cy + sy * (D - c), w)); n = V3((sx, -sy, 0)).normalized() * .13; h = U * .2
                q([p - n + h, p + n + h, t + n + h, t - n + h], [(.63, .57), (.67, .57), (.67, .8), (.63, .8)], U)
                for m in (-1, 1): q([p + n * m - h * .5, t + n * m - h * .5, t + n * m + h, p + n * m + h], [(.63, .57), (.63, .8), (.67, .8), (.67, .57)], n * m)
                if a == 0: q([p - n - h * .5, p + n - h * .5, p + n + h, p - n + h], [(.63, .57), (.67, .57), (.67, .6), (.63, .6)], (sx, sy, 0))
    # 向拝: 正面へのびる小さな屋根（まん中が少し高い曲線）
    M = 8; cu = lambda t: .5 * math.cos(math.pi * t / 2) ** 2; row = lambda y, z: [(-2.9 + 5.8 * i / M, y, z + cu(2 * i / M - 1)) for i in range(M + 1)]
    P_ = [row(-6.55, 3.55), row(-5.3, 3.85), row(-3.9, 4.35), row(-2.6, 4.95)]; roof(P_); lo_ = row(-6.55, 3.33); roof([lo_, P_[0]], "wood")
    for i in range(M): q([lo_[i], lo_[i + 1], (lo_[i + 1][0], -2.6, 4.0), (lo_[i][0], -2.6, 4.0)], [(.2545, .56), (.2735, .56), (.2735, .8), (.2545, .8)], -U, .8)
    for s_ in (-1, 1): q([lo_[0 if s_ < 0 else M], (s_ * 2.9, -2.6, 4.0), P_[3][0 if s_ < 0 else M], P_[0][0 if s_ < 0 else M]], [(.2545, .56), (.2545, .8), (.2735, .8), (.2735, .56)], (s_, 0, 0))
    for x in (-2.45, 2.45): bx(x - .3, x + .3, -6.2, -5.6, 0, .22, "smooth", "d"); bx(x - .16, x + .16, -6.06, -5.74, .22, 3.55, "wood", "td")
    bx(-2.7, 2.7, -6.02, -5.78, 3.0, 3.3, "wood"); bx(-.55, .55, -2.75, -2.25, .75, 1.5, "wood", "d")
    h = [((-6.1, 6.1), (0, .75), (Y0 + 1, Y1 - 1)), ((-wx, wx), (.75, ze), (y0, y1)), ((-X, X), (ze - .2, ze + .9), (Y0, Y1)), ((-gx, gx), (ze + .9, 6.4), (cy - 2.6, cy + 2.6)), ((-gx, gx), (6.4, zr), (cy - .8, cy + .8)), ((-2.9, 2.9), (3.4, 4.2), (-6.55, Y0))]
    h += [((-2.2, 2.2), (0, .1875 * (i + 1)), (-5.9 + i * .72, Y0 + 1.0)) for i in range(4)] + [((x - .16, x + .16), (0, 3.5), (-6.06, -5.74)) for x in (-2.45, 2.45)]
    return b, h, None


KITS = {"kego": kego, "kego_g": kego_g, "shipgarden_g": shipgarden_g, "dome": dome, "ezo": ezo, "seatower": seatower, "marizon": marizon, "shipgarden": shipgarden, "station": station, "one": one, "museum": museum, "kokusai": kokusai, "canal": canal, "canal_g": canal_g, "cityhall": cityhall, "stepgreen": stepgreen, "asiaart": asiaart, "sunpalace": sunpalace}


def finish(b):
    me = bpy.data.meshes.new(b.name); me.from_pydata(b.v, [], b.f); uv = me.uv_layers.new(name="UVMap"); uv.data.foreach_set("uv", [c for f in b.uv for p in f for c in p])
    for p in me.polygons: p.use_smooth = True
    me.set_sharp_from_angle(angle=math.radians(30))
    ca = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER"); me.color_attributes.active_color = ca; col = []
    for f, t in zip(b.f, b.c):
        for i in f:
            z = b.v[i][2]; k = t if isinstance(t, tuple) else t * (1 - .16 * max(0, 1 - z / 1.2)); col += [k[0], k[1], k[2], 1] if isinstance(k, tuple) else [k, k * .995, k * .985, 1]  # 足もとのはね
    ca.data.foreach_set("color", np.array(col, np.float32)); ob = bpy.data.objects.new(b.name, me); bpy.context.scene.collection.objects.link(ob); return ob


def dump(ob):
    me = ob.data; N = np.empty(len(me.loops) * 3, np.float32); me.corner_normals.foreach_get("vector", N); N = N.reshape(-1, 3); c = me.color_attributes["Col"].data; vs, vl, tri = {}, [], []
    for t in me.loop_triangles:
        for l in t.loops:
            p = me.vertices[me.loops[l].vertex_index].co * K; q = me.uv_layers[0].data[l].uv; k = c[l].color_srgb
            key = (round(p.x, 4), round(p.z, 4), round(-p.y, 4), *[round(float(z), 3) for z in (N[l][0], N[l][2], -N[l][1])], round(q.x, 4), round(1 - q.y, 4), *[round(z, 2) for z in k[:3]])
            if key not in vs: vs[key] = len(vl) + 1; vl.append(key)
            tri.append(vs[key])
    json.dump({"v": [x for v in vl for x in v], "t": tri}, open(f"{OUT}/{ob.name}.json", "w"), separators=(",", ":"))


def material(ob):
    mt = bpy.data.materials.new("m"); mt.use_nodes = True; nt = mt.node_tree; p = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    def tx(k):
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(f"{BRICK}/hero_brick_{k}.png" if ob.name.endswith("_brick") else f"{BRICK}/hero_trim_{k}.png" if ob.name in ("hero_kego", "hero_kego_g") else f"{TEX}/hero_{ob.name.rsplit('_', 1)[1]}_{k}.png" if ob.name.rsplit("_", 1)[1] in TILE else f"{TEX}/hero_modern_{k}.png"); t.image.colorspace_settings.name = "sRGB" if k == "color" else "Non-Color"; return t.outputs[0]
    at = nt.nodes.new("ShaderNodeVertexColor"); at.layer_name = "Col"; mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; mx.inputs[0].default_value = 1
    nt.links.new(tx("color"), mx.inputs[6]); nt.links.new(at.outputs[0], mx.inputs[7]); nt.links.new(mx.outputs[2], p.inputs["Base Color"]); nt.links.new(tx("roughness"), p.inputs["Roughness"]); ob.name.rsplit("_", 1)[1] in ("brick", "pave", "gravel") or nt.links.new(tx("metalness"), p.inputs["Metallic"])
    nm = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(tx("normal"), nm.inputs["Color"]); nt.links.new(nm.outputs[0], p.inputs["Normal"]); ob.data.materials.clear(); ob.data.materials.append(mt)


kit = {}
for key in (KITS if WANT == "all" else WANT.split(",")):
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
    b, hits, want = KITS[key](); obs = [finish(q) for q in (b, b.second, *b.more.values()) if q and q.f]; tris = 0
    for o in obs:
        o.data.calc_loop_triangles(); tris += len(o.data.loop_triangles); dump(o); o.data.materials.append(bpy.data.materials.new(o.name)); o.data.transform(Matrix.Scale(K, 4)); o.select_set(True); bpy.context.view_layer.objects.active = o
    ob = obs[0]; each = {o.name: {"triangles": len(o.data.polygons and o.data.loop_triangles), "min_studs": np.array([v.co[:] for v in o.data.vertices]).min(0).round(3).tolist(), "max_studs": np.array([v.co[:] for v in o.data.vertices]).max(0).round(3).tolist()} for o in obs}
    fbx = f"{OUT}/{ob.name}.fbx"
    bpy.ops.export_scene.fbx(filepath=fbx, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z", global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE", use_tspace=False, colors_type="SRGB", add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
    co = np.array([v.co[:] for o in obs for v in o.data.vertices]); lo, hi = co.min(0), co.max(0); size = (hi - lo) / K
    print("TRIS", key, tris, size.round(2)); assert tris <= (9000 if key == "canal" else LIMIT), (key, tris); assert want is None or np.allclose(size, want, atol=.05), (key, size, want)
    kit[ob.name] = {"triangles": tris, "meshes": each, "size_m": size.round(2).tolist(), "min_studs": lo.round(3).tolist(), "max_studs": hi.round(3).tolist(), "sha256": hashlib.sha256(open(fbx, "rb").read()).hexdigest(),
                    "colliders": [{"k": "cyl", "at": [round(v * K, 4) for v in h[1]], "d": round(h[2] * K, 4), "y": [round(v * K, 4) for v in h[3]]} if h[0] == "cyl" else {"k": "box", **{a: [round(v * K, 4) for v in q] for a, q in zip("xyz", h)}, "yaw": 0} for h in hits]}
    print("REPORT", key, tris, size.round(2), flush=True)
    if PREVIEW and key != "canal_g":
        [(o.data.transform(Matrix.Scale(1 / K, 4)), material(o)) for o in obs]; world = bpy.data.worlds.new("w"); sc.world = world; world.use_nodes = True; nt = world.node_tree; bg = next(n for n in nt.nodes if n.type == "BACKGROUND")
        e = nt.nodes.new("ShaderNodeTexEnvironment"); e.image = bpy.data.images.load(os.environ["HERO_PREVIEW_HDR"]); mp = nt.nodes.new("ShaderNodeMapping"); tc = nt.nodes.new("ShaderNodeTexCoord"); mp.inputs["Rotation"].default_value[2] = math.radians(150)
        nt.links.new(tc.outputs["Generated"], mp.inputs[0]); nt.links.new(mp.outputs[0], e.inputs[0]); nt.links.new(e.outputs[0], bg.inputs[0]); bg.inputs[1].default_value = .6
        g = bpy.data.meshes.new("g"); g.from_pydata([(-900, -900, 0), (900, -900, 0), (900, 900, 0), (-900, 900, 0)], [], [(0, 1, 2, 3)]); sc.collection.objects.link(bpy.data.objects.new("g", g))
        sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 12; sc.cycles.use_denoising = True; sc.view_settings.view_transform = "AgX"; cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
        W, D, H = want or tuple(size)
        for nme, loc, at, fov in (("far", (-W * .8, -D * .5 - W * .95, H * .35), (0, 0, H * .42), 50), ("near", (W * .16, -D / 2 - 16, 1.7), (-W * .06, -D / 2, 8), 65)) + ((("mid", (-17, 24, 1.9), (-19, -8, 7), 80), ("slit", (-14, 52, 13), (-34, -10, 8), 70), ("top", (210, -260, 190), (0, 0, 5), 50), ("west", (-190, 60, 90), (-20, 20, 15), 60)) if key == "canal" else (("whole", (150, -330, 90), (0, 0, 112), 48),) if key == "seatower" else (("front", (-9, -17, 1.7), (0, 0, 3.4), 60), ("back", (16, 15, 9), (0, 1, 3), 50)) if key == "kego" else (("front", (-17, -46, 9), (0, -8, 1), 50), ("gate", (1.5, -36, 1.7), (0, -10, 3), 60)) if key == "kego_g" else (("top", (45, -55, 45), (8, 2, 0), 45), ("low", (24, -14, 2.4), (4, 6, .5), 65)) if key == "shipgarden_g" else (("top", (W * .7, -D * 1.5, H * 2.6), (0, 0, H * .3), 55),) if key in ("ezo", "marizon", "shipgarden", "dome", "station") else ()):
            cam.location = loc; cam.rotation_euler = (V3(at) - V3(loc)).to_track_quat("-Z", "Y").to_euler(); cam.data.angle = math.radians(fov); cam.data.clip_end = 4000; sc.render.resolution_x, sc.render.resolution_y = 1000, 640
            sc.render.filepath = f"{OUT}/preview_{key}_{nme}.png"; bpy.ops.render.render(write_still=True)
kp = f"{OUT}/hero_modern_kit.json"; kit = {**(json.load(open(kp, encoding="utf-8")) if os.path.exists(kp) and WANT != "all" else {}), **kit}
json.dump(kit, open(f"{OUT}/hero_modern_kit.json", "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1)
