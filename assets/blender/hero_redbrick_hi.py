"""HERO-REDBRICK-001（1/3）: 赤れんがの館の「ハイポリ」を作り、平らな板へ焼く（ノーマル・AO・厚み・部品の番号）。

使い方: blender --background --factory-startup --python hero_redbrick_hi.py -- <出力フォルダ> [brick|trim|both]
  brick = 4.4 × 4.2 m のくり返し（横 20 組・たて 60 段のイギリス積み。1024 px で約 233 px/m）
  trim  = 4.4 × 4.4 m の帯のシート（横だけくり返す: 屋根のスレート・石の帯・軒・なめらかな石、くり返さない: 窓・扉・銅板）
れんがと石は 1 こずつの立体で、角の欠け・かたむき・出っぱりのちがいを形で作る。目地と石の面は、16 bit の高さの画像で押し出す（Displace）。
写真・外の素材なし。寸法は一般的なれんが（210 × 100 × 60 mm・目地 10 mm）で、実物の館を測った数ではない。
"""
import math, os, random, sys
import bpy, bmesh
import numpy as np
from mathutils import Vector, noise

A = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(A[0]); WHICH = A[1] if len(A) > 1 else "both"
os.makedirs(OUT, exist_ok=True)
RES = 2048  # 2 倍で焼いて、あとで 1024 にちぢめる
W = 4.4


def periodic_noise(n, beta, seed):
    """上下左右がつながる、16 bit の高さ用のノイズ（周波数の強さ = 1/f^beta）"""
    rng = np.random.default_rng(seed)
    f = np.fft.fft2(rng.standard_normal((n, n)))
    k = np.hypot(np.fft.fftfreq(n)[:, None], np.fft.fftfreq(n)[None]) * n
    k[0, 0] = 1
    a = np.fft.ifft2(f / k ** beta * (k > 2)).real
    a = (a - a.min()) / (a.max() - a.min())
    return a


def height_image(name, a):
    """16 bit の高さの画像（PNG 16 bit で残し、Displace で使う）"""
    n = a.shape[0]
    im = bpy.data.images.new(name, n, n, alpha=False, float_buffer=True, is_data=True)
    px = np.ones((n, n, 4), np.float32); px[..., :3] = a[..., None]
    im.pixels.foreach_set(px.ravel())
    sc = bpy.context.scene; s = sc.render.image_settings
    s.file_format, s.color_mode, s.color_depth = "PNG", "BW", "16"
    p = os.path.join(OUT, name + "_16bit.png")
    sc.view_settings.view_transform = "Raw"
    im.save_render(p, scene=sc)
    im2 = bpy.data.images.load(p); im2.colorspace_settings.name = "Non-Color"
    return im2


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"
    return sc


def id_mat():
    """部品の番号（赤 = 種類・緑 = 1 こごとの乱数）を頂点の色から出す材質と、焼くための切りかえ"""
    m = bpy.data.materials.new("hi"); m.use_nodes = True
    return m


HI = None


class Hi:
    """ハイポリの入れ物（1 つのメッシュにまとめる）"""
    def __init__(self):
        self.v, self.f, self.c = [], [], []

    def block(self, cx, cy, sx, sy, top, kind, seed, bevel=0.006, chip=0.5, tilt=0.004, depth=0.09, cuts=(8, 4)):
        """中心 (cx, cy)・大きさ (sx, sy)・上の面の高さ top のかたまり。角を丸め、所どころ欠けさせる"""
        r = random.Random(seed)
        tx, ty = r.uniform(-tilt, tilt), r.uniform(-tilt, tilt)
        nx, ny = max(3, int(cuts[0])), max(3, int(cuts[1]))
        # 上の面の格子。ふちの 2 列は bevel の形に下げる
        def axis(n, s):
            h = s / 2
            inner = [-h + bevel * 1.0 + (2 * h - 2 * bevel) * i / n for i in range(n + 1)]
            return [(-h, 1.0), (-h + bevel * 0.35, 0.35)] + [(q, 0.0) for q in inner] + [(h - bevel * 0.35, 0.35), (h, 1.0)]
        ax, ay = axis(nx, sx), axis(ny, sy)
        off = Vector((r.uniform(0, 90), r.uniform(0, 90), r.uniform(0, 90)))
        base = len(self.v); kr = r.random()
        for (y, by) in ay:
            for (x, bx) in ax:
                edge = min(sx / 2 - abs(x), sy / 2 - abs(y))
                z = top - bevel * max(bx, by) * 1.0 + tx * x / sx * 2 + ty * y / sy * 2
                # 欠け: ふちの近くだけ、ノイズの大きい所をへこませる
                n1 = noise.noise(Vector((x * 26, y * 26, 0)) + off)
                e = max(0.0, 1 - edge / 0.028)
                z -= max(0.0, n1 - (0.42 - 0.25 * chip)) * 0.05 * e
                z += noise.noise(Vector((x * 60, y * 60, 3)) + off) * 0.0012
                jx = noise.noise(Vector((y * 20, 7, 0)) + off) * 0.002 * bx; jy = noise.noise(Vector((x * 20, 9, 0)) + off) * 0.002 * by
                self.v.append((cx + x + jx, cy + y + jy, z)); self.c.append((kind, kr))
        w, h = len(ax), len(ay)
        for j in range(h - 1):
            for i in range(w - 1):
                a = base + j * w + i
                self.f.append((a, a + 1, a + w + 1, a + w))
        # まわりの壁
        ring = [base + i for i in range(w)] + [base + j * w + w - 1 for j in range(1, h)] + [base + (h - 1) * w + i for i in range(w - 2, -1, -1)] + [base + j * w for j in range(h - 2, 0, -1)]
        lo = len(self.v)
        for q in ring:
            p = self.v[q]; self.v.append((p[0], p[1], top - depth)); self.c.append((kind, kr))
        for i in range(len(ring)):
            j = (i + 1) % len(ring)
            self.f.append((ring[i], lo + i, lo + j, ring[j]))

    def profile(self, y0, y1, pts, kind, seed, x0=-0.3, x1=W + 0.3, step=0.05, rough=0.0015):
        """横に長い繰形（軒の形）。pts = [(0〜1 の高さの位置, 出っぱり)]。横は W ごとに同じになるノイズ"""
        n = int(round((x1 - x0) / step)); base = len(self.v)
        for i in range(n + 1):
            x = x0 + (x1 - x0) * i / n; a = 2 * math.pi * x / W
            for t, z in pts:
                y = y0 + (y1 - y0) * t
                k = noise.noise(Vector((math.cos(a) * 9, math.sin(a) * 9, y * 14 + seed)))
                self.v.append((x, y, z + k * rough - max(0, k - 0.45) * 0.03)); self.c.append((kind, 0.5 + k * 0.4))
        m = len(pts)
        for i in range(n):
            for j in range(m - 1):
                a = base + i * m + j
                self.f.append((a, a + m, a + m + 1, a + 1))

    def obj(self, name):
        me = bpy.data.meshes.new(name); me.from_pydata(self.v, [], self.f)
        at = me.color_attributes.new("ID", "FLOAT_COLOR", "POINT")
        col = np.ones((len(self.v), 4), np.float32); col[:, :2] = np.array(self.c, np.float32); col[:, 2] = 0
        at.data.foreach_set("color", col.ravel())
        for p in me.polygons: p.use_smooth = True
        ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
        return ob


def sheet(name, hgt, z, kind, img, strength, y0=0.0, y1=None, n=520, tile=1.0):
    """16 bit の高さの画像で押し出した、目地や石の面"""
    y1 = hgt if y1 is None else y1
    ny = max(4, int(n * (y1 - y0) / W))
    xs = np.linspace(-0.2, W + 0.2, n); ys = np.linspace(y0, y1, ny)
    v = [(float(x), float(y), z) for y in ys for x in xs]
    f = [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for j in range(ny - 1) for i in range(n - 1)]
    me = bpy.data.meshes.new(name); me.from_pydata(v, [], f)
    uv = me.uv_layers.new(name="UVMap")
    li = np.array([l.vertex_index for l in me.loops]); vv = np.array(v)
    q = np.stack([vv[li, 0] / W * tile, vv[li, 1] / hgt * tile], 1).astype(np.float32); uv.data.foreach_set("uv", q.ravel())
    at = me.color_attributes.new("ID", "FLOAT_COLOR", "POINT")
    at.data.foreach_set("color", np.tile(np.array([kind, 0.5, 0, 1], np.float32), len(v)))
    for p in me.polygons: p.use_smooth = True
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    t = bpy.data.textures.new(name, "IMAGE"); t.image = img; t.extension = "REPEAT"
    d = ob.modifiers.new("disp16", "DISPLACE"); d.texture = t; d.texture_coords = "UV"; d.uv_layer = "UVMap"; d.strength = strength; d.mid_level = 0.5; d.direction = "Z"
    return ob


def bake(name, his, hgt, extrude=0.25):
    sc = bpy.context.scene
    me = bpy.data.meshes.new("low"); me.from_pydata([(0, 0, 0), (W, 0, 0), (W, hgt, 0), (0, hgt, 0)], [], [(0, 1, 2, 3)])
    uv = me.uv_layers.new(name="UVMap"); uv.data.foreach_set("uv", [0, 0, 1, 0, 1, 1, 0, 1])
    low = bpy.data.objects.new("low", me); sc.collection.objects.link(low)
    ml = bpy.data.materials.new("low"); ml.use_nodes = True; me.materials.append(ml)
    node = ml.node_tree.nodes.new("ShaderNodeTexImage"); ml.node_tree.nodes.active = node
    mh = bpy.data.materials.new("hi"); mh.use_nodes = True; nt = mh.node_tree
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"); em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(em.outputs[0], out.inputs[0])
    at = nt.nodes.new("ShaderNodeAttribute"); at.attribute_name = "ID"
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion"); ao.samples = 16; ao.inputs["Distance"].default_value = 0.12
    th = nt.nodes.new("ShaderNodeAmbientOcclusion"); th.samples = 8; th.inside = True; th.inputs["Distance"].default_value = 0.05
    geo = nt.nodes.new("ShaderNodeNewGeometry"); sep = nt.nodes.new("ShaderNodeSeparateXYZ"); mr = nt.nodes.new("ShaderNodeMapRange")
    nt.links.new(geo.outputs["Position"], sep.inputs[0]); nt.links.new(sep.outputs["Z"], mr.inputs["Value"])
    mr.inputs["From Min"].default_value, mr.inputs["From Max"].default_value = -0.15, 0.15
    for h in his:
        h.data.materials.clear(); h.data.materials.append(mh)
    bpy.ops.object.select_all(action="DESELECT")
    for h in his: h.select_set(True)
    low.select_set(True); bpy.context.view_layer.objects.active = low
    b = sc.render.bake; b.use_selected_to_active = True; b.cage_extrusion = extrude; b.max_ray_distance = extrude * 2; b.margin = 0
    s = sc.render.image_settings; s.file_format, s.color_mode, s.color_depth = "PNG", "RGB", "16"
    sc.view_settings.view_transform = "Raw"
    jobs = [("normal", None, 4), ("id", at.outputs["Color"], 1), ("ao", ao.outputs["AO"], 12), ("thick", th.outputs["AO"], 6), ("height", mr.outputs["Result"], 1)]
    for kind, sock, smp in jobs:
        im = bpy.data.images.new(name + kind, RES, RES, alpha=False, float_buffer=True, is_data=True)
        node.image = im; sc.cycles.samples = smp
        if sock: nt.links.new(sock, em.inputs["Color"])
        bpy.ops.object.bake(type="NORMAL" if kind == "normal" else "EMIT")
        im.save_render(os.path.join(OUT, "%s_%s.png" % (name, kind)), scene=sc)
        print("BAKED", name, kind, flush=True)


def brick():
    reset(); H = 4.2; h = Hi(); rows, C = 60, H / 60
    for r in range(rows):
        y = (r + 0.5) * C; stretcher = r % 2 == 0
        unit = 0.22 if stretcher else 0.11; n = int(round(W / unit)); shift = 0.0 if stretcher else 0.055
        for i in range(-1, n + 1):
            seed = r * 1000 + i % n; q = random.Random(seed * 7 + 1)
            top = q.uniform(-0.003, 0.0035)
            if q.random() < 0.025: top -= 0.004  # ひっこんだれんが
            jig = q.uniform(-0.0015, 0.0015)
            for wrap in ((0,) if 0 < r < rows - 1 else ((0, H) if r == 0 else (0, -H))):
                h.block(i * unit + unit / 2 + shift + jig, y + wrap, unit - 0.011, C - 0.011, top, 0.2, seed, bevel=0.0045, chip=0.6 if q.random() < 0.15 else 0.25,
                        tilt=0.0022, depth=0.05, cuts=(14 if stretcher else 7, 4))
    ob = h.obj("bricks")
    im = height_image("mortar_height", periodic_noise(1024, 1.0, 5))
    mo = sheet("mortar", H, -0.0125, 0.4, im, 0.008, -0.05, H + 0.05, 700)
    print("HI brick polys", len(h.f) + len(mo.data.polygons), flush=True)
    bake("brick", [ob, mo], H)


def trim():
    """下から: スレート 1.2・切石の帯 0.45・軒 0.45・なめらかな石 0.3・窓 1.1 × 2.0 ／扉 1.6 × 2.0 ／銅板 1.1 × 2.0（のこり 0.6 = 鉄）"""
    reset(); h = Hi(); H = 4.4
    # スレート: 0.2 m ごとの段・1 枚 0.22 m。下のふちほど手前に出る
    for r in range(-1, 7):
        n = 20
        for i in range(-1, n + 1):
            seed = 50000 + r * 100 + i % n; q = random.Random(seed)
            cy = r * 0.2 + 0.1
            x = (i + 0.5 + (0.5 if r % 2 else 0)) * 0.22; b = len(h.v)
            h.block(x, cy, 0.217, 0.2 + q.uniform(-0.004, 0.006), 0.0, 0.05, seed, bevel=0.003, chip=0.8 if q.random() < 0.2 else 0.3, tilt=0.001, depth=0.03, cuts=(9, 8))
            lift = q.uniform(0.012, 0.018)
            for k in range(b, len(h.v)):
                p = h.v[k]; h.v[k] = (p[0], p[1], p[2] + lift * (0.5 - (p[1] - cy) / 0.2))
    # はみ出したスレートをかくす次の帯は、手前（高い所）に置く
    # 切石の帯: 0.88 m の石 5 こ
    for i in range(-1, 6):
        s = 60000 + i % 5
        h.block((i + 0.5) * 0.88, 1.2 + 0.225, 0.872, 0.442, 0.05, 0.6, s, bevel=0.012, chip=0.8, tilt=0.002, depth=0.12, cuts=(60, 30))
    # 軒の繰形と歯の形の飾り
    h.profile(1.65, 2.10, [(0, 0.03), (0.02, 0.05), (0.18, 0.055), (0.22, 0.075), (0.30, 0.085), (0.36, 0.075), (0.38, 0.04), (0.62, 0.04), (0.64, 0.085),
                           (0.70, 0.10), (0.78, 0.125), (0.84, 0.135), (0.86, 0.15), (0.98, 0.15), (1.0, 0.13)], 0.62, 3)
    for i in range(-1, 21):
        h.block((i + 0.5) * 0.22, 1.65 + 0.45 * 0.5, 0.12, 0.10, 0.085, 0.62, 70000 + i % 20, bevel=0.006, chip=0.7, depth=0.06, cuts=(8, 7))
    # なめらかな石
    for i in range(-1, 5):
        h.block((i + 0.5) * 1.1, 2.1 + 0.15, 1.094, 0.294, 0.05, 0.64, 80000 + i % 4, bevel=0.008, chip=0.6, tilt=0.001, depth=0.12, cuts=(60, 18))
    # 窓（1.1 × 2.0・左下 (0, 2.4)）: 木のわく・よこの桟・ガラス 6 枚
    def bar(x0, x1, y0, y1, top, kind, seed, bv=0.006, dp=0.08):
        h.block((x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0, top, kind, seed, bevel=bv, chip=0.15, tilt=0.0, depth=dp, cuts=(max(4, int((x1 - x0) / 0.03)), max(4, int((y1 - y0) / 0.03))))
    y0 = 2.4
    bar(0, 1.1, y0, 4.4, -0.05, 0.8, 1, 0.002, 0.02)  # ガラス
    for a in ((0, 0.09, y0, 4.4), (1.01, 1.1, y0, 4.4), (0.09, 1.01, y0, y0 + 0.1), (0.09, 1.01, 4.3, 4.4)): bar(*a, 0.03, 0.7, int(a[0] * 100 + a[2] * 10) + 90000)
    bar(0.09, 1.01, y0 + 0.93, y0 + 1.03, 0.022, 0.7, 90101)
    bar(0.525, 0.575, y0 + 0.1, 4.3, 0.005, 0.7, 90102, 0.005)
    for y in (y0 + 0.5, y0 + 1.42): bar(0.09, 1.01, y, y + 0.035, 0.0, 0.7, 90103 + int(y * 10), 0.005)
    # 扉（1.6 × 2.0・左下 (1.1, 2.4)）: 板 2 枚 × 3 段の鏡板・真ちゅうの取っ手
    x0 = 1.1
    bar(x0, x0 + 1.6, y0, 4.4, -0.02, 0.74, 2, 0.002, 0.02)
    for a in ((0, 0.12, 0, 2.0), (1.48, 1.6, 0, 2.0), (0.12, 1.48, 1.88, 2.0)): bar(x0 + a[0], x0 + a[1], y0 + a[2], y0 + a[3], 0.05, 0.74, 91000 + int(a[0] * 100))
    for s in (0.14, 0.81):
        for (p, q_) in ((0.03, 0.17), (0.72, 0.84), (1.32, 1.42), (1.76, 1.86)): bar(x0 + s, x0 + s + 0.65, y0 + p, y0 + q_, 0.03, 0.74, 91100 + int(s * 100 + p * 10))
        for p in (0, 0.53): bar(x0 + s + p, x0 + s + p + 0.12, y0 + 0.03, y0 + 1.86, 0.031, 0.74, 91200 + int(s * 100 + p * 10))
        for (p, q_) in ((0.21, 0.68), (0.88, 1.28), (1.46, 1.72)): bar(x0 + s + 0.16, x0 + s + 0.49, y0 + p, y0 + q_, 0.012, 0.74, 91300 + int(s * 100 + p * 10), 0.03)
    for s in (0.72, 0.84): bar(x0 + s, x0 + s + 0.04, y0 + 0.95, y0 + 1.2, 0.075, 0.95, 91400 + int(s * 100), 0.015, 0.05)
    # 銅板（1.1 × 2.0・左下 (2.7, 2.4)）: たてのはぜ
    x0 = 2.7
    for i in range(4): bar(x0 + i * 0.275, x0 + (i + 1) * 0.275, y0, 4.4, 0.0, 0.9, 92000 + i, 0.004)
    for i in range(5): bar(max(x0, x0 + i * 0.275 - 0.014), min(x0 + 1.1, x0 + i * 0.275 + 0.014), y0, 4.4, 0.03, 0.9, 92100 + i, 0.008)
    for i in range(1, 4): bar(x0, x0 + 1.1, y0 + i * 0.5 - 0.006, y0 + i * 0.5 + 0.006, 0.008, 0.9, 92200 + i, 0.003)
    # 鉄（0.6 × 2.0・左下 (3.8, 2.4)）
    bar(3.8, 4.4, y0, 4.4, 0.0, 0.98, 93000, 0.004)
    for i in range(10): bar(3.83, 3.87, y0 + 0.08 + i * 0.2, y0 + 0.12 + i * 0.2, 0.02, 0.98, 93100 + i, 0.012)
    ob = h.obj("trim")
    im = height_image("stone_height", periodic_noise(1024, 1.15, 9))
    t = bpy.data.textures.new("st", "IMAGE"); t.image = im; t.extension = "REPEAT"
    base = sheet("under", H, -0.12, 0.0, im, 0.01, 0, H, 200)
    print("HI trim polys", len(h.f), flush=True)
    bake("trim", [ob, base], H)


if WHICH in ("brick", "both"): brick()
if WHICH in ("trim", "both"): trim()
