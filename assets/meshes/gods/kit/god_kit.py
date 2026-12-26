# GODS-UNIQUE-KIT-001: 新しい神さま（ヒンドゥー教・神道）の体を Blender だけで作る台本。
# オーナー 2026-12-26「Blenderだけで作る」「デザインタッチはいまのヒンズー教の神々をベースにして、作り始めて下さい」。
# 今の 10 体（Meshy 製・二頭身半・大きな頭・まるい目・ぬりの色）に合わせて、
#   共通の体（頭が全体の約 1/3 の二頭身半）＋ 部品（髪・冠・光の輪・腕の数・動物の頭・服・持ち物）を
#   god_specs.json の 1 行から組み立て、make_god_r15.py と同じ形（15 部品・骨 Rig・関節の json）で書き出す。
# 持ち物に武器は入れない（凍結仕様 SPEC §NG「武器」）。こわい姿は作らない。
#
# 使い方（クラウドでも PC でも同じ）:
#   python3 god_kit.py <god_specs.json> <書き出し先のフォルダ> <id> [<id> ...]   （pip の bpy モジュール）
#   blender -b --factory-startup --python god_kit.py -- <god_specs.json> <書き出し先> <id> ...
# 書き出すもの: <id>_r15_skin.fbx・<id>_r15_skin.json（joints/centers）・<id>_512.png（色の画像）・<id>_front.png（見本）
import bpy, bmesh, math, json, sys, os, collections, mathutils
from mathutils import Vector, Matrix

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
SPECS = json.load(open(ARGS[0], encoding="utf-8"))
OUT = ARGS[1]
IDS = ARGS[2:]
HEIGHT = SPECS.get("_height", 5.2)  # 書き出す高さ（studs。今の 10 体は 5.0〜5.8）
TEX = 512
TILE = 32  # 色のマス（16 × 16 マス。左上 4 × 4 マス = 128 px は顔）
R15 = ["LowerTorso", "UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm",
       "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]

# ---- 体の寸法（作るときの単位。最後に HEIGHT へ縮める）。前は -Y、上は +Z、左手は +X（make_god_r15 と同じ向き）----
J = {
    "Root": Vector((0, 0, 1.12)), "Waist": Vector((0, 0, 1.45)), "Neck": Vector((0, 0, 2.02)),
    "LeftShoulder": Vector((0.42, 0, 1.92)), "LeftElbow": Vector((0.56, 0, 1.55)), "LeftWrist": Vector((0.68, 0, 1.2)),
    "RightShoulder": Vector((-0.42, 0, 1.92)), "RightElbow": Vector((-0.56, 0, 1.55)), "RightWrist": Vector((-0.68, 0, 1.2)),
    "LeftHip": Vector((0.2, 0, 1.08)), "LeftKnee": Vector((0.22, 0, 0.58)), "LeftAnkle": Vector((0.23, 0, 0.12)),
    "RightHip": Vector((-0.2, 0, 1.08)), "RightKnee": Vector((-0.22, 0, 0.58)), "RightAnkle": Vector((-0.23, 0, 0.12)),
}
HEAD_C = Vector((0, -0.02, 2.62))
HEAD_R = 0.62


def srgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


# ---- 色の画像（PIL がなくても動くように、bpy の Image に直接ぬる）------------------------------------------
class Atlas:
    def __init__(self):
        self.px = [0.0] * (TEX * TEX * 4)
        self.slots = {}
        self.next = 0

    def put(self, x, y, rgb, a=1.0):
        if 0 <= x < TEX and 0 <= y < TEX:
            i = ((TEX - 1 - y) * TEX + x) * 4  # y は上から
            self.px[i:i + 4] = [rgb[0] / 255, rgb[1] / 255, rgb[2] / 255, a]

    def tile(self, color):
        """色のマス。上が明るく下が少し暗い（今の神さまの、ぬりのかげ）。UV の (u0,v0,u1,v1) を返す"""
        key = color.lower()
        if key in self.slots:
            return self.slots[key]
        while True:
            n = self.next
            self.next += 1
            cx, cy = n % 16, n // 16
            if not (cx < 4 and cy < 4):
                break
        r, g, b = srgb(color)
        for yy in range(TILE):
            k = 1.08 - 0.22 * (yy / (TILE - 1))
            c = tuple(max(0, min(255, int(v * k))) for v in (r, g, b))
            for xx in range(TILE):
                self.put(cx * TILE + xx, cy * TILE + yy, c)
        u0 = (cx * TILE + 2) / TEX
        u1 = ((cx + 1) * TILE - 2) / TEX
        v1 = 1 - (cy * TILE + 2) / TEX
        v0 = 1 - ((cy + 1) * TILE - 2) / TEX
        self.slots[key] = (u0, v0, u1, v1)
        return self.slots[key]

    def disc(self, cx, cy, rx, ry, rgb):
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1:
                    self.put(x, y, rgb)

    def face(self, sp):
        """左上 128 × 128 = 顔（頭の前半分を正面から写す）。肌・目・まゆ・口・ほお・額のしるし"""
        skin = srgb(sp["skin"])
        for y in range(128):
            for x in range(128):
                self.put(x, y, skin)
        eye = srgb(sp.get("eye", "#2a1b14"))
        style = sp.get("eyes", "round")
        for side in (-1, 1):
            ex, ey = 64 + side * 21, 70
            if style == "lashes":  # まつげのある目（女神）
                self.disc(ex, ey, 8, 11, eye)
                self.disc(ex - 2, ey - 4, 3, 3.5, (255, 255, 255))
                for t in range(-10, 11):
                    for w in range(3):
                        self.put(ex + t, ey - 11 - int(2 * (1 - (t / 10) ** 2)) + w, eye)
            elif style == "smile":  # にっこり閉じた目（線の弧）
                for t in range(-9, 10):
                    yy = ey - int(5 * (1 - (t / 9) ** 2))
                    for w in range(3):
                        self.put(ex + t, yy + w, eye)
            else:
                self.disc(ex, ey, 8, 11, eye)
                self.disc(ex - 2, ey - 4, 3, 3.5, (255, 255, 255))
                self.disc(ex + 3, ey + 4, 1.5, 1.5, (255, 255, 255))
            bc = srgb(sp.get("brow") or sp.get("hair") or "#2a1b14")
            for t in range(-8, 9):  # まゆ
                for w in range(2):
                    self.put(ex + t, 52 - int(abs(t) * 0.15) + w, bc)
            blush = tuple(min(255, int(c * 0.55 + v * 0.45)) for c, v in zip(skin, (255, 120, 130)))
            self.disc(ex + side * 4, 86, 7, 4, blush)
        mc = (150, 50, 50)
        for t in range(-6, 7):  # にっこりの口
            yy = 92 + int(3 * (1 - (t / 6) ** 2))
            for w in range(2):
                self.put(64 + t, yy + w, mc)
        mark = sp.get("mark")
        if mark == "third_eye":
            self.disc(64, 40, 3, 6, (200, 40, 40))
            self.disc(64, 40, 1.5, 3.5, (40, 20, 20))
        elif mark == "bindi":
            self.disc(64, 44, 3, 3, (210, 30, 40))
        elif mark == "tilak":
            for y in range(30, 48):
                for x in range(62, 67):
                    self.put(x, y, (230, 200, 60) if abs(x - 64) > 1 else (210, 30, 40))
        elif mark == "dots":
            for side in (-1, 0, 1):
                self.disc(64 + side * 7, 42, 2, 2, (240, 240, 240))

    def image(self, name):
        img = bpy.data.images.new(name, TEX, TEX, alpha=False)
        img.pixels = self.px
        return img


# ---- 形を作る道具（1 つの bmesh に、部品名 part と色 color をつけて足していく）-------------------------------
class Builder:
    def __init__(self, atlas):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.part = self.bm.faces.layers.int.new("part")
        self.atlas = atlas

    def _finish(self, faces, part, color, face_uv=False):
        u0, v0, u1, v1 = self.atlas.tile(color) if not face_uv else (0, 0, 0, 0)
        zs = [v.co.z for f in faces for v in f.verts]
        zlo, zhi = min(zs), max(zs) + 1e-6
        for f in faces:
            f[self.part] = R15.index(part)
            f.smooth = True
            for l in f.loops:
                if face_uv:
                    continue
                t = (l.vert.co.z - zlo) / (zhi - zlo)
                l[self.uv].uv = (u0 + (u1 - u0) * 0.5, v0 + (v1 - v0) * t)
        return faces

    def ellipsoid(self, center, rad, part, color, seg=12, ring=8, rot=None):
        g = bmesh.ops.create_uvsphere(self.bm, u_segments=seg, v_segments=ring, radius=1.0)
        vs = g["verts"]
        m = Matrix.Translation(center) @ (rot.to_4x4() if rot else Matrix()) @ Matrix.Diagonal((rad[0], rad[1], rad[2], 1))
        bmesh.ops.transform(self.bm, matrix=m, verts=vs)
        faces = list({f for v in vs for f in v.link_faces})
        return self._finish(faces, part, color)

    def tube(self, a, b, ra, rb, part, color, seg=10, cap=True):
        a, b = Vector(a), Vector(b)
        g = bmesh.ops.create_cone(self.bm, cap_ends=cap, cap_tris=False, segments=seg, radius1=ra, radius2=rb, depth=1.0)
        vs = g["verts"]
        d = b - a
        rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        m = Matrix.Translation((a + b) / 2) @ rot @ Matrix.Diagonal((1, 1, d.length, 1))
        bmesh.ops.transform(self.bm, matrix=m, verts=vs)
        faces = list({f for v in vs for f in v.link_faces})
        return self._finish(faces, part, color)

    def box(self, center, size, part, color, rot=None):
        g = bmesh.ops.create_cube(self.bm, size=1.0)
        vs = g["verts"]
        m = Matrix.Translation(center) @ (rot.to_4x4() if rot else Matrix()) @ Matrix.Diagonal((size[0], size[1], size[2], 1))
        bmesh.ops.transform(self.bm, matrix=m, verts=vs)
        faces = list({f for v in vs for f in v.link_faces})
        for f in faces:
            f.smooth = False
        out = self._finish(faces, part, color)
        for f in faces:
            f.smooth = False
        return out

    def torus(self, center, R, r, part, color, rot=None, seg=20, sseg=6, arc=1.0):
        verts = []
        rings = []
        n = seg if arc >= 1 else seg + 1
        for i in range(n):
            a = 2 * math.pi * arc * i / seg - (math.pi * arc if arc < 1 else 0)
            ring_ = []
            for j in range(sseg):
                b = 2 * math.pi * j / sseg
                p = Vector(((R + r * math.cos(b)) * math.cos(a), r * math.sin(b), (R + r * math.cos(b)) * math.sin(a)))
                if rot:
                    p = rot @ p
                ring_.append(self.bm.verts.new(center + p))
            rings.append(ring_)
        faces = []
        for i in range(n if arc >= 1 else n - 1):
            r0, r1 = rings[i], rings[(i + 1) % n]
            for j in range(sseg):
                faces.append(self.bm.faces.new((r0[j], r0[(j + 1) % sseg], r1[(j + 1) % sseg], r1[j])))
        return self._finish(faces, part, color)

    def disc(self, center, rad, part, color, normal=Vector((0, -1, 0)), seg=16, thick=0.03):
        rot = Vector((0, 0, 1)).rotation_difference(normal)
        a = center - normal * thick / 2
        b = center + normal * thick / 2
        return self.tube(a, b, rad, rad, part, color, seg=seg)

    def head(self, sp):
        """頭: 前半分の UV は顔のマス（左上 128 px）へ正面から写す。後ろ半分は肌の色"""
        g = bmesh.ops.create_uvsphere(self.bm, u_segments=20, v_segments=14, radius=1.0)
        vs = g["verts"]
        m = Matrix.Translation(HEAD_C) @ Matrix.Diagonal((HEAD_R * 1.08, HEAD_R * 0.98, HEAD_R, 1))
        bmesh.ops.transform(self.bm, matrix=m, verts=vs)
        faces = list({f for v in vs for f in v.link_faces})
        skin_t = self.atlas.tile(sp["skin"])
        for f in faces:
            f[self.part] = R15.index("Head")
            f.smooth = True
            front = f.calc_center_median().y < HEAD_C.y + 0.05
            for l in f.loops:
                p = l.vert.co - HEAD_C
                if front:
                    u = 0.5 - p.x / (HEAD_R * 2.2)  # 左手 +X は画面の右（前から見るので反転）
                    w = 0.5 + p.z / (HEAD_R * 2.0)
                    l[self.uv].uv = (u * 128 / TEX, 1 - (1 - w) * 128 / TEX)
                else:
                    l[self.uv].uv = ((skin_t[0] + skin_t[2]) / 2, (skin_t[1] + skin_t[3]) / 2)
        return faces


# ---- 体と部品 ---------------------------------------------------------------------------------------------
def body(B, sp):
    skin, top, bottom = sp["skin"], sp.get("top", sp["skin"]), sp.get("bottom", "#f2efe6")
    belt, gold = sp.get("belt", "#e8b83a"), sp.get("gold", "#e8b83a")
    shoes = sp.get("shoes", skin)
    # 胴（上は服の色・下は帯とはかま）
    B.ellipsoid(Vector((0, 0, 1.72)), (0.4, 0.28, 0.36), "UpperTorso", top)
    B.tube(J["Neck"] + Vector((0, 0, -0.12)), J["Neck"] + Vector((0, 0, 0.12)), 0.12, 0.11, "Head", skin, seg=8)
    B.torus(Vector((0, 0, 1.43)), 0.31, 0.06, "LowerTorso", belt, rot=Matrix.Rotation(math.pi / 2, 3, "X"), seg=16)
    B.ellipsoid(Vector((0, 0, 1.25)), (0.34, 0.25, 0.22), "LowerTorso", bottom)
    if sp.get("necklace", True):
        B.torus(Vector((0, -0.03, 1.95)), 0.24, 0.035, "UpperTorso", gold, rot=Matrix.Rotation(math.pi / 2 - 0.25, 3, "X"), seg=16)
    # 足（ゆったりしたはかま＝今の神さまと同じ）
    for s, side in ((1, "Left"), (-1, "Right")):
        hip, knee, ank = J[side + "Hip"], J[side + "Knee"], J[side + "Ankle"]
        B.tube(hip + Vector((0, 0, 0.05)), knee, 0.23, 0.21, side + "UpperLeg", bottom, seg=10)
        B.tube(knee, ank + Vector((0, 0, 0.06)), 0.21, 0.16, side + "LowerLeg", sp.get("leg", bottom), seg=10)
        B.torus(ank + Vector((0, 0, 0.08)), 0.11, 0.03, side + "LowerLeg", gold, rot=Matrix.Rotation(math.pi / 2, 3, "X"), seg=12)
        B.ellipsoid(ank + Vector((0, -0.08, -0.05)), (0.14, 0.22, 0.09), side + "Foot", shoes, seg=10, ring=6)
    # 腕
    for s, side in ((1, "Left"), (-1, "Right")):
        sh, el, wr = J[side + "Shoulder"], J[side + "Elbow"], J[side + "Wrist"]
        sleeve = sp.get("sleeve", skin)
        B.ellipsoid(sh, (0.14, 0.14, 0.14), side + "UpperArm", sleeve, seg=8, ring=6)
        B.tube(sh, el, 0.125, 0.105, side + "UpperArm", sleeve, seg=8) if not sp.get("wide_sleeve") else B.tube(sh, el + (el - sh) * 0.25, 0.14, 0.24, side + "UpperArm", sleeve, seg=10)
        B.tube(el, wr, 0.105, 0.09, side + "LowerArm", skin, seg=8)
        B.torus(wr + (el - wr) * 0.18, 0.08, 0.025, side + "LowerArm", gold, rot=Matrix.Rotation(math.pi / 2, 3, "X"), seg=10)
        B.ellipsoid(wr + (wr - el).normalized() * 0.1, (0.12, 0.09, 0.13), side + "Hand", skin, seg=8, ring=6)
    # 頭と髪
    B.head(sp)
    if sp.get("beard"):  # あごひげ（年をとった神さま）
        B.ellipsoid(HEAD_C + Vector((0, -HEAD_R * 0.62, -HEAD_R * 0.95)), (0.28, 0.16, 0.24), "Head", sp["beard"], seg=10, ring=6)
    hair = sp.get("hair")
    hs = sp.get("hair_style", "short")
    if hair and hs != "none":
        # 頭の上と後ろをおおう髪（前は額まで）
        g = bmesh.ops.create_uvsphere(B.bm, u_segments=20, v_segments=12, radius=1.0)
        vs = g["verts"]
        m = Matrix.Translation(HEAD_C + Vector((0, 0.04, 0.05))) @ Matrix.Diagonal((HEAD_R * 1.13, HEAD_R * 1.05, HEAD_R * 1.06, 1))
        bmesh.ops.transform(B.bm, matrix=m, verts=vs)
        kill = [v for v in vs if (v.co.y < HEAD_C.y - 0.15 and v.co.z < HEAD_C.z + 0.22) or v.co.z < HEAD_C.z - (0.5 if hs == "long" else 0.2)]
        bmesh.ops.delete(B.bm, geom=kill, context="VERTS")
        faces = list({f for v in vs if v.is_valid for f in v.link_faces})
        B._finish(faces, "Head", hair)
        if hs == "long":
            B.ellipsoid(HEAD_C + Vector((0, 0.38, -0.7)), (0.42, 0.16, 0.5), "UpperTorso", hair, seg=10, ring=6)
        if hs == "bun":
            B.ellipsoid(HEAD_C + Vector((0, 0.2, HEAD_R * 1.02)), (0.22, 0.22, 0.2), "Head", hair, seg=10, ring=6)
        if hs == "mizura":  # 古い日本の神さまの、耳の横で輪にした髪
            for s_ in (1, -1):
                B.torus(HEAD_C + Vector((s_ * HEAD_R * 1.12, 0.05, -0.32)), 0.13, 0.06, "Head", hair, rot=Matrix.Rotation(math.pi / 2, 3, "Z"), seg=12, sseg=6)
        if hs == "hime":  # 長いまっすぐな髪（女神）
            B.ellipsoid(HEAD_C + Vector((0, 0.36, -0.75)), (0.5, 0.18, 0.62), "UpperTorso", hair, seg=10, ring=6)
            for s_ in (1, -1):
                B.ellipsoid(HEAD_C + Vector((s_ * HEAD_R * 0.98, -0.05, -0.45)), (0.1, 0.12, 0.38), "Head", hair, seg=8, ring=6)
        if hs == "spiky":  # 火・風の神さまの、はねた髪
            for i in range(7):
                ang = math.pi * (0.15 + 0.7 * i / 6)
                base = HEAD_C + Vector((math.cos(ang) * HEAD_R * 0.8, 0.12, math.sin(ang) * HEAD_R * 0.85))
                B.tube(base, base + Vector((math.cos(ang) * 0.35, 0.05, math.sin(ang) * 0.35)), 0.13, 0.0, "Head", hair, seg=6, cap=False)
        if hs == "twin":  # 左右に結んだ髪
            for s_ in (1, -1):
                B.ellipsoid(HEAD_C + Vector((s_ * HEAD_R * 1.15, 0.15, -0.35)), (0.14, 0.14, 0.32), "Head", hair, seg=8, ring=6)
        if hs == "pony":  # うしろでひとつに結んだ髪
            B.ellipsoid(HEAD_C + Vector((0, HEAD_R * 1.05, -0.15)), (0.16, 0.16, 0.42), "Head", hair, seg=8, ring=6)
        if hs == "braid":
            for k in range(5):
                B.ellipsoid(HEAD_C + Vector((-0.45, 0.25, -0.35 - k * 0.2)), (0.09, 0.09, 0.11), "UpperTorso", hair, seg=8, ring=5)


def crown(B, sp):
    gold = sp.get("gold", "#e8b83a")
    kind = sp.get("crown")
    top = HEAD_C.z + HEAD_R * 0.8
    if kind == "tall":  # ヴィシュヌ系の高い冠
        B.tube(Vector((0, 0.03, top - 0.05)), Vector((0, 0.03, top + 0.45)), 0.4, 0.16, "Head", gold, seg=12)
        B.ellipsoid(Vector((0, 0.03, top + 0.5)), (0.1, 0.1, 0.14), "Head", gold, seg=8, ring=6)
        B.ellipsoid(Vector((0, -0.34, top + 0.1)), (0.08, 0.04, 0.1), "Head", sp.get("jewel", "#d23a3a"), seg=8, ring=6)
    elif kind == "tiara":  # 女神の冠（前に飾り）
        B.torus(Vector((0, 0.04, top - 0.02)), HEAD_R * 0.72, 0.05, "Head", gold, rot=Matrix.Rotation(math.pi / 2 - 0.2, 3, "X"), seg=18)
        for a in (-0.5, 0, 0.5):
            p = Vector((math.sin(a) * HEAD_R * 0.7, -math.cos(a) * HEAD_R * 0.62 + 0.04, top + 0.12 - abs(a) * 0.08))
            B.ellipsoid(p, (0.08, 0.04, 0.13), "Head", gold, seg=8, ring=6)
        B.ellipsoid(Vector((0, -HEAD_R * 0.66, top + 0.06)), (0.05, 0.03, 0.05), "Head", sp.get("jewel", "#d23a3a"), seg=6, ring=4)
    elif kind == "band":  # 細い輪
        B.torus(Vector((0, 0.02, HEAD_C.z + HEAD_R * 0.45)), HEAD_R * 1.02, 0.045, "Head", gold, rot=Matrix.Rotation(math.pi / 2 - 0.12, 3, "X"), seg=18)
    elif kind == "sun":  # 光のとげの冠（太陽の神）
        B.tube(Vector((0, 0.03, top - 0.05)), Vector((0, 0.03, top + 0.15)), 0.36, 0.3, "Head", gold, seg=12)
        for i in range(9):
            a = math.pi * (i / 8 - 0.5) * 1.2
            base = Vector((math.sin(a) * 0.3, 0.03 - math.cos(a) * 0.12, top + 0.12))
            B.tube(base, base + Vector((math.sin(a) * 0.15, 0, 0.32)), 0.06, 0.0, "Head", gold, seg=6, cap=False)
    elif kind == "helm":  # インドラの宝の冠（丸い山形）
        B.ellipsoid(Vector((0, 0.03, top + 0.12)), (0.42, 0.4, 0.3), "Head", gold, seg=14, ring=8)
        B.tube(Vector((0, 0.03, top + 0.38)), Vector((0, 0.03, top + 0.62)), 0.08, 0.02, "Head", gold, seg=8)
        for a in (-0.6, 0, 0.6):
            B.ellipsoid(Vector((math.sin(a) * 0.4, 0.03 - math.cos(a) * 0.38, top + 0.08)), (0.06, 0.04, 0.06), "Head", sp.get("jewel", "#3a6fd2"), seg=6, ring=4)
    if kind == "kanmuri":  # 日本の冠（黒い冠とうしろの纓）
        B.ellipsoid(Vector((0, 0.08, top + 0.14)), (0.42, 0.4, 0.2), "Head", "#1e1e24", seg=12, ring=6)
        B.tube(Vector((0, 0.16, top + 0.22)), Vector((0, 0.2, top + 0.75)), 0.15, 0.12, "Head", "#1e1e24", seg=8)
        B.box(Vector((0, 0.55, top + 0.05)), (0.14, 0.03, 0.6), "Head", "#1e1e24", rot=Matrix.Rotation(0.5, 3, "X"))
    elif kind == "hachimaki":  # 白いはちまき
        B.torus(Vector((0, 0.02, HEAD_C.z + HEAD_R * 0.42)), HEAD_R * 1.03, 0.05, "Head", sp.get("band_color", "#f7f3e8"), rot=Matrix.Rotation(math.pi / 2 - 0.1, 3, "X"), seg=18)
        B.box(Vector((0, HEAD_R + 0.08, HEAD_C.z + 0.1)), (0.08, 0.03, 0.4), "Head", sp.get("band_color", "#f7f3e8"))
    elif kind == "flower":  # 花かざり
        for a_ in (-0.6, -0.2, 0.2, 0.6):
            B.ellipsoid(HEAD_C + Vector((math.sin(a_) * HEAD_R * 0.95, -math.cos(a_) * HEAD_R * 0.5 + 0.1, HEAD_R * 0.72)), (0.1, 0.1, 0.08), "Head", sp.get("flower_color", "#f4a6c0"), seg=8, ring=5)
    elif kind == "moon":  # 三日月のかざり
        B.torus(Vector((0.18, -0.2, top + 0.15)), 0.16, 0.04, "Head", "#f6f1d0", seg=12, sseg=5, arc=0.6)
    elif kind == "star":  # 星のかざり
        B.ellipsoid(Vector((0, -0.25, top + 0.15)), (0.14, 0.05, 0.14), "Head", sp.get("star_color", "#f3e04b"), seg=8, ring=5)
    if sp.get("magatama"):  # まが玉の首かざり
        for i in range(7):
            ang = math.pi * (0.2 + 0.6 * i / 6)
            p = Vector((math.cos(ang) * 0.3, -math.sin(ang) * 0.22 - 0.05, 1.9 - math.sin(ang) * 0.12))
            B.ellipsoid(p, (0.04, 0.03, 0.05), "UpperTorso", sp["magatama"] if i % 2 == 0 else "#f7f3e8", seg=6, ring=4)
    if sp.get("earrings", True):
        for s in (1, -1):
            B.ellipsoid(HEAD_C + Vector((s * HEAD_R * 1.05, 0.02, -0.28)), (0.05, 0.05, 0.07), "Head", gold, seg=6, ring=4)


def animal(B, sp):
    kind = sp.get("animal")
    skin = sp["skin"]
    if kind == "monkey":  # ハヌマーン: 口のまわりのふくらみ・まるい耳・しっぽ
        muzzle = sp.get("muzzle", "#f1d3a8")
        B.ellipsoid(HEAD_C + Vector((0, -HEAD_R * 0.88, -0.27)), (0.24, 0.13, 0.15), "Head", muzzle, seg=12, ring=6)
        for s in (1, -1):
            B.ellipsoid(HEAD_C + Vector((s * HEAD_R * 1.08, 0.05, 0.0)), (0.08, 0.16, 0.16), "Head", skin, seg=8, ring=6)
            B.ellipsoid(HEAD_C + Vector((s * HEAD_R * 1.11, 0.03, 0.0)), (0.05, 0.1, 0.1), "Head", muzzle, seg=8, ring=6)
        pts = [Vector((0, 0.24, 1.2)), Vector((0, 0.55, 1.05)), Vector((0, 0.8, 1.2)), Vector((0, 0.85, 1.55)), Vector((0, 0.7, 1.8))]
        for a, b in zip(pts, pts[1:]):
            B.tube(a, b, 0.06, 0.055, "LowerTorso", skin, seg=6)
        B.ellipsoid(pts[-1], (0.07, 0.07, 0.07), "LowerTorso", skin, seg=6, ring=4)
    if kind == "lion":  # ナラシンハ: たてがみ（やさしい顔のまま）
        mane = sp.get("mane", "#e0a030")
        for i in range(12):
            ang = 2 * math.pi * i / 12
            p = HEAD_C + Vector((math.cos(ang) * HEAD_R * 1.02, 0.12, math.sin(ang) * HEAD_R * 0.98))
            B.ellipsoid(p, (0.2, 0.16, 0.2), "Head", mane, seg=8, ring=5)
        B.ellipsoid(HEAD_C + Vector((0, -HEAD_R * 0.88, -0.27)), (0.22, 0.12, 0.13), "Head", sp.get("muzzle", "#f6e2b8"), seg=10, ring=6)
        B.ellipsoid(HEAD_C + Vector((0, -HEAD_R * 1.0, -0.2)), (0.07, 0.05, 0.05), "Head", "#5a3a2a", seg=6, ring=4)
        for s_ in (1, -1):
            B.ellipsoid(HEAD_C + Vector((s_ * HEAD_R * 0.62, 0.05, HEAD_R * 0.82)), (0.12, 0.08, 0.12), "Head", sp["skin"], seg=8, ring=5)
    if kind == "boar":  # ヴァラーハ: はなと小さなきば・耳
        B.tube(HEAD_C + Vector((0, -HEAD_R * 0.7, -0.2)), HEAD_C + Vector((0, -HEAD_R * 1.15, -0.24)), 0.2, 0.16, "Head", sp.get("muzzle", "#e8a0a0"), seg=10)
        for s_ in (1, -1):
            B.ellipsoid(HEAD_C + Vector((s_ * 0.06, -HEAD_R * 1.16, -0.24)), (0.03, 0.02, 0.04), "Head", "#6a3a3a", seg=6, ring=4)
            B.tube(HEAD_C + Vector((s_ * 0.13, -HEAD_R * 1.05, -0.33)), HEAD_C + Vector((s_ * 0.18, -HEAD_R * 1.1, -0.18)), 0.03, 0.0, "Head", "#fbf4ea", seg=6, cap=False)
            B.ellipsoid(HEAD_C + Vector((s_ * HEAD_R * 0.8, 0.05, HEAD_R * 0.7)), (0.14, 0.06, 0.18), "Head", sp["skin"], seg=8, ring=5, rot=Matrix.Rotation(s_ * 0.5, 3, "Y"))
    if kind == "bull":  # ナンディ: まるい角と口
        B.ellipsoid(HEAD_C + Vector((0, -HEAD_R * 0.88, -0.27)), (0.26, 0.14, 0.16), "Head", sp.get("muzzle", "#f0d8c8"), seg=10, ring=6)
        for s_ in (1, -1):
            B.tube(HEAD_C + Vector((s_ * HEAD_R * 0.7, 0, HEAD_R * 0.75)), HEAD_C + Vector((s_ * HEAD_R * 1.05, 0, HEAD_R * 1.15)), 0.08, 0.03, "Head", "#f3ead2", seg=8)
            B.ellipsoid(HEAD_C + Vector((s_ * HEAD_R * 1.12, 0.05, 0.15)), (0.16, 0.06, 0.08), "Head", sp["skin"], seg=8, ring=5)
    if kind == "fish":  # マツヤ: 魚の形の冠と、背中の尾びれ
        fc = sp.get("fin", "#4bb0d8")
        B.ellipsoid(HEAD_C + Vector((0, 0.05, HEAD_R * 1.05)), (0.22, 0.45, 0.2), "Head", fc, seg=12, ring=6)
        B.tube(HEAD_C + Vector((0, 0.45, HEAD_R * 1.05)), HEAD_C + Vector((0, 0.7, HEAD_R * 1.25)), 0.12, 0.02, "Head", fc, seg=6)
        B.ellipsoid(HEAD_C + Vector((0.12, -0.25, HEAD_R * 1.12)), (0.04, 0.04, 0.04), "Head", "#1e1612", seg=6, ring=4)
        B.ellipsoid(HEAD_C + Vector((-0.12, -0.25, HEAD_R * 1.12)), (0.04, 0.04, 0.04), "Head", "#1e1612", seg=6, ring=4)
        B.box(Vector((0, 0.42, 1.0)), (0.5, 0.05, 0.3), "LowerTorso", fc, rot=Matrix.Rotation(0.3, 3, "X"))
    if kind == "tortoise":  # クールマ: 背中のこうら
        B.ellipsoid(Vector((0, 0.32, 1.62)), (0.48, 0.2, 0.5), "UpperTorso", sp.get("shell", "#6a8a3a"), seg=12, ring=8)
        for z in (1.4, 1.62, 1.84):
            B.ellipsoid(Vector((0, 0.5, z)), (0.14, 0.05, 0.08), "UpperTorso", "#9ab05a", seg=8, ring=5)
    n = sp.get("side_heads", 0)  # 顔がいくつもある神さま（小さな顔を左右に）
    for k in range(n):
        s_ = 1 if k % 2 == 0 else -1
        c = HEAD_C + Vector((s_ * HEAD_R * (1.25 + 0.4 * (k // 2)), 0.12 + 0.1 * (k // 2), -0.12 + 0.15 * (k // 2)))
        B.ellipsoid(c, (0.3, 0.3, 0.3), "Head", sp["skin"], seg=10, ring=7)
        B.ellipsoid(c + Vector((0, 0.05, 0.12)), (0.31, 0.29, 0.22), "Head", sp.get("hair") or "#2a1b14", seg=10, ring=6)
        for e in (-1, 1):
            B.ellipsoid(c + Vector((e * 0.09 - s_ * 0.06, -0.27, -0.02)), (0.035, 0.02, 0.05), "Head", "#2a1b14", seg=6, ring=4)


def extra_arms(B, sp):
    n = sp.get("arms", 2)
    if n <= 2:
        return
    skin, gold = sp["skin"], sp.get("gold", "#e8b83a")
    sleeve = sp.get("sleeve", skin)
    pairs = (n - 2) // 2
    for k in range(pairs):
        for s in (1, -1):
            sh = Vector((s * 0.36, 0.08, 1.86 - k * 0.06))
            el = Vector((s * (0.66 + k * 0.05), 0.12, 1.98 + k * 0.12))
            wr = Vector((s * (0.8 + k * 0.05), 0.08, 2.3 + k * 0.14))
            B.tube(sh, el, 0.085, 0.075, "UpperTorso", sleeve, seg=8)
            B.tube(el, wr, 0.075, 0.065, "UpperTorso", skin, seg=8)
            B.torus(wr + (el - wr) * 0.2, 0.07, 0.022, "UpperTorso", gold, rot=Matrix.Rotation(math.pi / 2, 3, "X"), seg=8)
            B.ellipsoid(wr + (wr - el).normalized() * 0.08, (0.08, 0.06, 0.09), "UpperTorso", skin, seg=8, ring=6)
            item = (sp.get("upper_items") or [None, None])[0 if s > 0 else 1]
            if item:
                hold(B, item, wr + (wr - el).normalized() * 0.18, "UpperTorso", sp)


def hold(B, item, at, part, sp):
    """持ち物（武器は作らない）"""
    if item == "lotus":
        B.ellipsoid(at, (0.13, 0.13, 0.08), part, "#f4a6c0", seg=10, ring=6)
        B.ellipsoid(at + Vector((0, 0, 0.06)), (0.06, 0.06, 0.06), part, "#ffe36e", seg=8, ring=4)
    elif item == "book":
        B.box(at, (0.16, 0.06, 0.2), part, "#b8433a")
        B.box(at + Vector((0, -0.032, 0)), (0.14, 0.01, 0.18), part, "#f6eed8")
    elif item == "pot":
        B.ellipsoid(at, (0.13, 0.13, 0.12), part, sp.get("gold", "#e8b83a"), seg=10, ring=6)
        B.tube(at + Vector((0, 0, 0.08)), at + Vector((0, 0, 0.16)), 0.06, 0.08, part, sp.get("gold", "#e8b83a"), seg=8)
    elif item == "beads":
        B.torus(at, 0.11, 0.025, part, "#c98a4a", rot=Matrix.Rotation(math.pi / 2, 3, "X"), seg=14)
    elif item == "conch":
        B.ellipsoid(at, (0.08, 0.08, 0.13), part, "#fbf4ea", seg=10, ring=6)
    elif item == "flower":
        B.ellipsoid(at, (0.09, 0.09, 0.09), part, "#ff8c3a", seg=8, ring=6)
    elif item == "mountain":  # ハヌマーンの山（薬草の山）
        B.tube(at, at + Vector((0, 0, 0.34)), 0.2, 0.03, part, "#5c9a4a", seg=8)
        B.ellipsoid(at + Vector((0.05, -0.05, 0.1)), (0.06, 0.06, 0.06), part, "#f6eed8", seg=6, ring=4)
    elif item == "cloud":  # インドラの雲
        for d in (Vector((0, 0, 0)), Vector((0.12, 0, 0.05)), Vector((-0.12, 0, 0.03)), Vector((0.04, 0, 0.12))):
            B.ellipsoid(at + d, (0.12, 0.1, 0.09), part, "#ffffff", seg=8, ring=5)
    elif item == "mirror":  # 鏡（丸い銅の鏡）
        B.disc(at, 0.15, part, "#d9c27a", seg=14, thick=0.04)
        B.disc(at + Vector((0, -0.025, 0)), 0.11, part, "#eef4f8", seg=14, thick=0.01)
    elif item == "sakaki":  # さかきの枝と紙垂
        B.tube(at - Vector((0, 0, 0.1)), at + Vector((0, 0, 0.3)), 0.02, 0.015, part, "#7a5230", seg=5)
        for d in (Vector((0.07, 0, 0.18)), Vector((-0.07, 0, 0.24)), Vector((0.05, 0, 0.3))):
            B.ellipsoid(at + d, (0.07, 0.03, 0.04), part, "#3f8a3a", seg=6, ring=4)
        B.box(at + Vector((0, -0.02, 0.08)), (0.05, 0.01, 0.12), part, "#ffffff")
    elif item == "rice":  # 稲穂
        for d in (-0.05, 0, 0.05):
            B.tube(at + Vector((d, 0, -0.1)), at + Vector((d * 2, 0, 0.25)), 0.012, 0.01, part, "#8aa040", seg=4)
            B.ellipsoid(at + Vector((d * 2.4, 0, 0.3)), (0.04, 0.04, 0.1), part, "#e8c44a", seg=6, ring=4)
    elif item == "fan":
        B.torus(at + Vector((0, 0, 0.0)), 0.14, 0.07, part, sp.get("fan_color", "#e8453a"), arc=0.5, seg=8, sseg=4)
    elif item == "rod":  # つりざお
        B.tube(at - Vector((0, 0, 0.15)), at + Vector((0.25, -0.1, 0.55)), 0.02, 0.01, part, "#8a6a3a", seg=5)
    elif item == "tai":  # たい（えびすさま）
        B.ellipsoid(at + Vector((0, -0.05, 0)), (0.22, 0.07, 0.12), part, "#e85a4a", seg=10, ring=6)
        B.tube(at + Vector((0.2, -0.05, 0)), at + Vector((0.32, -0.05, 0)), 0.1, 0.0, part, "#e85a4a", seg=4)
    elif item == "mallet":  # うちでのこづち
        B.tube(at - Vector((0, 0, 0.1)), at + Vector((0, 0, 0.15)), 0.025, 0.025, part, "#a0522d", seg=6)
        B.tube(at + Vector((-0.12, 0, 0.2)), at + Vector((0.12, 0, 0.2)), 0.08, 0.08, part, "#e8b83a", seg=10)
    elif item == "bag":  # 大きなふくろ（背中）
        B.ellipsoid(Vector((0.1, 0.42, 1.75)), (0.36, 0.26, 0.4), "UpperTorso", "#e9dcc0", seg=12, ring=8)
        B.tube(Vector((0.1, 0.42, 2.1)), Vector((0.1, 0.42, 2.25)), 0.08, 0.12, "UpperTorso", "#e9dcc0", seg=8)
    elif item == "plum":  # 梅の枝
        B.tube(at - Vector((0, 0, 0.1)), at + Vector((0.05, 0, 0.3)), 0.02, 0.012, part, "#5a3a2a", seg=5)
        for d in (Vector((0.06, 0, 0.12)), Vector((-0.05, 0, 0.2)), Vector((0.07, 0, 0.28))):
            B.ellipsoid(at + d, (0.045, 0.03, 0.045), part, "#f08ab0", seg=6, ring=4)
    elif item == "scroll":  # まきもの
        B.tube(at + Vector((-0.12, 0, 0)), at + Vector((0.12, 0, 0)), 0.05, 0.05, part, "#f6eed8", seg=8)
    elif item == "bell":  # すず
        for d in (Vector((0, 0, 0)), Vector((0.06, 0, 0.08)), Vector((-0.06, 0, 0.08)), Vector((0, 0, 0.16))):
            B.ellipsoid(at + d, (0.045, 0.045, 0.045), part, "#e8b83a", seg=6, ring=4)
        B.tube(at - Vector((0, 0, 0.1)), at - Vector((0, 0, 0.3)), 0.015, 0.015, part, "#7a5230", seg=4)
    elif item == "sun":  # 太陽の円盤
        B.disc(at + Vector((0, 0, 0.05)), 0.16, part, "#f39b2b", seg=14, thick=0.04)
        B.disc(at + Vector((0, -0.03, 0.05)), 0.1, part, "#f3e04b", seg=14, thick=0.01)
    elif item == "moon":
        B.torus(at, 0.13, 0.04, part, "#f6f1d0", seg=12, sseg=5, arc=0.6)
    elif item == "fire":  # 炎（手の上の小さな火）
        B.tube(at, at + Vector((0, 0, 0.3)), 0.11, 0.0, part, "#f37a2b", seg=8, cap=False)
        B.tube(at + Vector((0, -0.02, 0)), at + Vector((0, -0.02, 0.2)), 0.07, 0.0, part, "#f3e04b", seg=8, cap=False)
    elif item == "drum":  # でんでん太鼓のような小さな太鼓
        B.tube(at + Vector((-0.08, 0, 0)), at + Vector((0.08, 0, 0)), 0.1, 0.06, part, "#c8743a", seg=10)
    elif item == "feather":  # クジャクのはね
        B.tube(at - Vector((0, 0, 0.1)), at + Vector((0, 0, 0.3)), 0.015, 0.01, part, "#3a8a5a", seg=4)
        B.ellipsoid(at + Vector((0, 0, 0.32)), (0.06, 0.02, 0.09), part, "#2a7ac8", seg=6, ring=4)
    elif item == "sugarcane":
        B.tube(at - Vector((0, 0, 0.3)), at + Vector((0, 0, 0.45)), 0.03, 0.03, part, "#7ab04a", seg=6)
    elif item == "hammer":  # 大工の木づち（道具）
        B.tube(at - Vector((0, 0, 0.1)), at + Vector((0, 0, 0.2)), 0.025, 0.025, part, "#a0522d", seg=6)
        B.box(at + Vector((0, 0, 0.24)), (0.2, 0.09, 0.09), part, "#8a6a4a")
    elif item == "jewel":  # 宝の玉
        B.ellipsoid(at + Vector((0, 0, 0.05)), (0.1, 0.1, 0.12), part, sp.get("jewel", "#4bc0e0"), seg=10, ring=6)
    elif item == "coin":  # 宝のふくろ（クベーラ）
        B.ellipsoid(at, (0.14, 0.12, 0.13), part, "#c84a3a", seg=10, ring=6)
        B.ellipsoid(at + Vector((0, 0, 0.12)), (0.05, 0.05, 0.05), part, "#e8b83a", seg=6, ring=4)
    elif item == "magatama":
        B.ellipsoid(at, (0.07, 0.05, 0.1), part, sp.get("jewel", "#3aa06a"), seg=8, ring=5)
    elif item == "rainbow":
        cols = ["#e8453a", "#f39b2b", "#f3e04b", "#4bbf5a", "#4b8be0"]
        for i, c in enumerate(cols):
            B.torus(at + Vector((0, 0, 0)), 0.3 - i * 0.04, 0.02, part, c, rot=None, arc=0.5, seg=12, sseg=4)


def veena(B, sp):
    """サラスヴァティーの楽器ヴィーナ（体の前にななめに持つ）"""
    wood = "#a0522d"
    a = Vector((0.45, -0.3, 1.05))
    b = Vector((-0.5, -0.3, 2.05))
    B.tube(a, b, 0.05, 0.04, "UpperTorso", wood, seg=8)
    B.ellipsoid(a + (b - a) * 0.08, (0.2, 0.17, 0.2), "UpperTorso", "#c8743a", seg=10, ring=6)
    B.ellipsoid(a + (b - a) * 0.82, (0.13, 0.12, 0.13), "UpperTorso", "#c8743a", seg=8, ring=6)
    B.ellipsoid(b, (0.05, 0.05, 0.07), "UpperTorso", sp.get("gold", "#e8b83a"), seg=6, ring=4)


def clothes(B, sp):
    if sp.get("sash"):
        a = Vector((0.36, -0.2, 2.0))
        b = Vector((-0.3, -0.27, 1.45))
        B.tube(a, b, 0.06, 0.06, "UpperTorso", sp["sash"], seg=6)
        B.tube(Vector((0.36, 0.2, 2.0)), Vector((-0.3, 0.27, 1.45)), 0.06, 0.06, "UpperTorso", sp["sash"], seg=6)
    if sp.get("skirt"):  # 女神の長いすそ（腰から下へ広がる）
        B.tube(Vector((0, 0, 1.4)), Vector((0, 0, 0.35)), 0.34, 0.5, "LowerTorso", sp["skirt"], seg=14)
        B.torus(Vector((0, 0, 0.36)), 0.5, 0.035, "LowerTorso", sp.get("gold", "#e8b83a"), rot=Matrix.Rotation(math.pi / 2, 3, "X"), seg=18)
    if sp.get("cape"):  # 背中の布（スカーフ）
        B.box(Vector((0, 0.3, 1.55)), (0.62, 0.05, 0.75), "UpperTorso", sp["cape"], rot=Matrix.Rotation(-0.12, 3, "X"))


# ---- 体つきを今の 10 体に近づける: 腰から下を LEG_K 倍に長く、首から上を HEAD_K 倍に小さく（頭がやや大きい二頭身半→三頭身）----
LEG_K = 1.3
HEAD_K = 0.86
WAIST_Z = 1.45
NECK_Z = 2.02


def reshape(p):
    p = Vector(p)
    if p.z < WAIST_Z:
        p.z = p.z * LEG_K
    else:
        p.z = p.z + WAIST_Z * (LEG_K - 1)
    nz = NECK_Z + WAIST_Z * (LEG_K - 1)
    if p.z > nz:
        q = p - Vector((0, 0, nz))
        p = Vector((0, 0, nz)) + q * HEAD_K
    return p


# ---- 書き出し（make_god_r15.py と同じ骨・部品・向き）---------------------------------------------------------
def build(gid, sp):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    atlas = Atlas()
    atlas.face(sp)
    B = Builder(atlas)
    body(B, sp)
    clothes(B, sp)
    crown(B, sp)
    animal(B, sp)
    extra_arms(B, sp)
    for side, key in (("Left", "left_item"), ("Right", "right_item")):
        if sp.get(key):
            wr, el = J[side + "Wrist"], J[side + "Elbow"]
            hold(B, sp[key], wr + (wr - el).normalized() * 0.2 + Vector((0, -0.08, 0)), side + "Hand", sp)
    if sp.get("veena"):
        veena(B, sp)
    if sp.get("halo"):
        B.torus(HEAD_C + Vector((0, 0.5, 0.15)), HEAD_R * 1.4, 0.05, "Head", sp.get("halo_color", sp.get("gold", "#e8b83a")), seg=28)
    me = bpy.data.meshes.new(gid)
    for v in B.bm.verts:
        v.co = reshape(v.co)
    bmesh.ops.recalc_face_normals(B.bm, faces=B.bm.faces)
    B.bm.to_mesh(me)
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    MAXT = SPECS.get("_max_tris", 4000)  # 今の 10 体と同じ 4,000 三角形まで
    if tris > MAXT:
        tmp = bpy.data.objects.new("tmp", me)
        bpy.context.scene.collection.objects.link(tmp)
        bpy.context.view_layer.objects.active = tmp
        d = tmp.modifiers.new("dec", "DECIMATE"); d.ratio = MAXT / tris * 0.98
        bpy.ops.object.modifier_apply(modifier="dec")
        bpy.data.objects.remove(tmp)
        tris = sum(len(p.vertices) - 2 for p in me.polygons)
    attr = me.attributes["part"]
    fpart = {i: R15[attr.data[i].value] for i in range(len(me.polygons))}
    img = atlas.image(gid + "_512")
    mat = bpy.data.materials.new(gid)
    mat.use_nodes = True
    nt = mat.node_tree
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.links.new(tex.outputs[0], nt.nodes["Principled BSDF"].inputs[0])
    nt.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.85
    me.materials.append(mat)
    # 高さをそろえる
    S = HEIGHT / max(v.co.z for v in me.vertices)
    X = Matrix.Scale(S, 4)
    me.transform(X)
    joints = {k: X @ reshape(v) for k, v in J.items()}
    # 骨
    JP = {"LowerTorso": "Root", "UpperTorso": "Waist", "Head": "Neck", "LeftUpperArm": "LeftShoulder", "LeftLowerArm": "LeftElbow",
          "LeftHand": "LeftWrist", "RightUpperArm": "RightShoulder", "RightLowerArm": "RightElbow", "RightHand": "RightWrist",
          "LeftUpperLeg": "LeftHip", "LeftLowerLeg": "LeftKnee", "LeftFoot": "LeftAnkle", "RightUpperLeg": "RightHip",
          "RightLowerLeg": "RightKnee", "RightFoot": "RightAnkle"}
    PARENT = {"LowerTorso": "HumanoidRootNode", "UpperTorso": "LowerTorso", "Head": "UpperTorso", "LeftUpperArm": "UpperTorso",
              "LeftLowerArm": "LeftUpperArm", "LeftHand": "LeftLowerArm", "RightUpperArm": "UpperTorso", "RightLowerArm": "RightUpperArm",
              "RightHand": "RightLowerArm", "LeftUpperLeg": "LowerTorso", "LeftLowerLeg": "LeftUpperLeg", "LeftFoot": "LeftLowerLeg",
              "RightUpperLeg": "LowerTorso", "RightLowerLeg": "RightUpperLeg", "RightFoot": "RightLowerLeg"}
    ad = bpy.data.armatures.new("Rig")
    ao = bpy.data.objects.new("Rig", ad)
    bpy.context.scene.collection.objects.link(ao)
    bpy.context.view_layer.objects.active = ao
    bpy.ops.object.mode_set(mode="EDIT")
    eb = {}
    r = ad.edit_bones.new("Root"); r.head = (0, 0, 0); r.tail = (0, 0, 0.3); eb["Root"] = r
    hr = ad.edit_bones.new("HumanoidRootNode"); hr.head = joints["Root"]; hr.tail = joints["Root"] + Vector((0, 0, 0.3)); hr.parent = r
    eb["HumanoidRootNode"] = hr
    for n in R15:
        b = ad.edit_bones.new(n); b.head = joints[JP[n]]; b.tail = joints[JP[n]] + Vector((0, 0, 0.3)); eb[n] = b
    for n in R15:
        eb[n].parent = eb[PARENT[n]]
    bpy.ops.object.mode_set(mode="OBJECT")
    objs = []
    base = bpy.data.objects.new("base", me)
    bpy.context.scene.collection.objects.link(base)
    for pn in R15:
        o = base.copy(); o.data = me.copy(); o.name = pn; o.data.name = pn
        bpy.context.scene.collection.objects.link(o)
        bm = bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if fpart[f.index] != pn], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.to_mesh(o.data); bm.free()
        if len(o.data.polygons) == 0:
            raise SystemExit("面のない部品: " + pn)
        vg = o.vertex_groups.new(name=pn)
        vg.add([v.index for v in o.data.vertices], 1.0, "REPLACE")
        o.parent = ao
        md = o.modifiers.new("Armature", "ARMATURE"); md.object = ao
        objs.append(o)
    bpy.data.objects.remove(base)
    os.makedirs(OUT, exist_ok=True)
    img.filepath_raw = os.path.join(OUT, gid + "_512.png"); img.file_format = "PNG"; img.save()
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    ao.select_set(True)
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, gid + "_r15_skin.fbx"), use_selection=True, path_mode="STRIP",
                             embed_textures=False, bake_anim=False, add_leaf_bones=False, axis_forward="-Z", axis_up="Y",
                             apply_scale_options="FBX_SCALE_ALL", object_types={"MESH", "ARMATURE"}, use_armature_deform_only=True,
                             armature_nodetype="NULL", primary_bone_axis="Y", secondary_bone_axis="X")
    centers = {}
    for o in objs:
        bbw = [o.matrix_world @ Vector(c) for c in o.bound_box]
        centers[o.name] = [(min(v[i] for v in bbw) + max(v[i] for v in bbw)) / 2 for i in range(3)]
    json.dump({"joints": {k: list(v) for k, v in joints.items()}, "centers": centers, "tris": tris},
              open(os.path.join(OUT, gid + "_r15_skin.json"), "w"), indent=1)
    print("BUILT", gid, "tris", tris)
    return tris


def render(gid, views=("front",)):
    """見本の絵（Cycles・CPU）。front = 正面・side = ななめ"""
    sc = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = "ORTHO"; cam.data.ortho_scale = HEIGHT * 1.25
    for r, e in (((0.9, 0, 0.3), 3.5), ((0.6, 0, -2.4), 1.5)):
        l = bpy.data.objects.new("L", bpy.data.lights.new("L", "SUN")); l.data.energy = e; l.rotation_euler = r
        sc.collection.objects.link(l)
    sc.world = bpy.data.worlds.new("W"); sc.world.color = (0.55, 0.55, 0.6)
    sc.render.engine = "CYCLES"; sc.cycles.samples = 12; sc.cycles.device = "CPU"
    sc.render.resolution_x = 420; sc.render.resolution_y = 560
    for v in views:
        ang = {"front": 0.0, "side": 0.6, "back": math.pi}[v]
        c = Vector((0, 0, HEIGHT * 0.52))
        d = Vector((math.sin(ang), -math.cos(ang), 0))
        cam.location = c + d * HEIGHT * 3
        cam.rotation_euler = (math.pi / 2, 0, ang)
        sc.render.filepath = os.path.join(OUT, gid + "_" + v + ".png")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    for gid in IDS:
        build(gid, SPECS[gid])
        render(gid, ("front",))
