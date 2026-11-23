"""ANCHORAGE ジムの Blender シーンを、Studio の最新の配置（gym_layout_dump.txt）から作り直す。

使い方（Blender の Python / Blender MCP）:
    ROOT = r"<このフォルダ>"; exec(open(ROOT + r"\\build_gym_scene.py", encoding="utf-8").read())
    → 今のファイルの中身を消して作り直す（保存はしない。呼ぶ側が save_as する）。

座標: Roblox studs (x 東, y 上, z 南)・原点 = Config.GYM_PLAN.ORIGIN → Blender m (X 東, Y 北, Z 上) = (x, -z, y) * 0.28。
プロップ（リング・サンドバッグなど）は generate_gym_props.py の作り（プロップの局所: Blender (-東, 南, 上)）のまま
コレクションに作り、シーンにはコレクションのインスタンスで置く（局所 → シーンは Z まわり 180°）。
v2 のプロップ（リング・サンドバッグ・フレーム）は、ゲーム内の最終の大きさ（部屋の倍率 √2 こみ）で作る。
"""
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

try:
    ROOT
except NameError:
    ROOT = os.path.dirname(os.path.abspath(__file__))
M_PER_STUD = 0.28
PLAN_SCALE = math.sqrt(2)
TEX_DIR = os.path.normpath(os.path.join(ROOT, "..", "textures", "gym"))  # リポジトリの写真素材（CC0・assets/manifest.json）
PROPS_PY = os.path.normpath(os.path.join(ROOT, "..", "meshes", "gym", "generate_gym_props.py"))
TILE_STUDS = {"GymFloorTarp": 8, "GymPaintedWall": 10, "GymCeiling": 10, "GymConcreteWall": 8, "GymRingCanvas": 6, "GymLeather": 4, "GymMetalTrim": 8, "GymWoodLobby": 8}


# ------------------------------------------------------------ 掃除
def wipe():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for c in list(bpy.data.collections):
        bpy.data.collections.remove(c)
    for block in (bpy.data.meshes, bpy.data.materials, bpy.data.curves, bpy.data.lights, bpy.data.cameras):
        for b in list(block):
            if b.users == 0:
                block.remove(b)


def coll(name, parent=None):
    c = bpy.data.collections.new(name)
    (parent or bpy.context.scene.collection).children.link(c)
    return c


# ------------------------------------------------------------ 材質
def bsdf_of(m):
    return next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")


def sock(node, *names):
    for n in names:
        if n in node.inputs:
            return node.inputs[n]
    return None


def pbr(name, rgb, variant=None, rough=0.6, metal=0.0, alpha=1.0, emission=0.0):
    """rgb: 0-1 の sRGB 値（Roblox の Part.Color）。variant があれば写真素材（色 × 写真）。"""
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = bsdf_of(m)
    lin = tuple(c ** 2.2 for c in rgb)
    b.inputs["Base Color"].default_value = (*lin, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    m.diffuse_color = (*lin, alpha)
    if emission > 0:
        s = sock(b, "Emission Color", "Emission")
        if s:
            s.default_value = (*lin, 1.0)
        b.inputs["Emission Strength"].default_value = emission
    if alpha < 1.0:
        b.inputs["Alpha"].default_value = alpha
        b.inputs["Roughness"].default_value = 0.03
        for attr, val in (("surface_render_method", "BLENDED"), ("blend_method", "BLEND")):
            try:
                setattr(m, attr, val)
            except Exception:
                pass
    folder = variant and os.path.join(TEX_DIR, variant)
    if folder and os.path.isdir(folder):
        tile = TILE_STUDS.get(variant, 8) * M_PER_STUD
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (1 / tile, 1 / tile, 1 / tile)
        nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])

        def tex(fname, non_color):
            path = os.path.join(folder, fname)
            if not os.path.exists(path):
                return None
            n = nt.nodes.new("ShaderNodeTexImage")
            n.image = bpy.data.images.load(path, check_existing=True)
            n.projection = "BOX"
            n.projection_blend = 0.2
            if non_color:
                n.image.colorspace_settings.name = "Non-Color"
            nt.links.new(mp.outputs["Vector"], n.inputs["Vector"])
            return n

        alb, nor, rou, met = tex("albedo.jpg", False), tex("normal.jpg", True), tex("roughness.jpg", True), tex("metalness.jpg", True)
        if alb:
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs[0].default_value = 1.0
            nt.links.new(alb.outputs["Color"], mix.inputs[6])
            mix.inputs[7].default_value = (*lin, 1.0)
            nt.links.new(mix.outputs[2], b.inputs["Base Color"])
        if rou:
            nt.links.new(rou.outputs["Color"], b.inputs["Roughness"])
        if met:
            nt.links.new(met.outputs["Color"], b.inputs["Metallic"])
        if nor:
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nm.inputs["Strength"].default_value = 1.0
            nt.links.new(nor.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    return m


def shell_material(r, g, b, material, variant, transparency):
    name = "Shell_%s_%s_%02x%02x%02x" % (material, variant or "plain", r, g, b)
    rgb = (r / 255, g / 255, b / 255)
    if material == "Glass":
        return pbr(name, rgb, alpha=0.22)
    if material == "Neon":
        return pbr(name, rgb, emission=6.0)
    if material == "Metal":
        return pbr(name, rgb, "GymMetalTrim", rough=0.35, metal=0.9)
    rough = {"Plastic": 0.45, "SmoothPlastic": 0.4, "Concrete": 0.85, "Plaster": 0.8, "Wood": 0.6}.get(material, 0.6)
    return pbr(name, rgb, variant or None, rough=rough)


# ------------------------------------------------------------ 形
def to_m(x, y, z):
    return Vector((x * M_PER_STUD, -z * M_PER_STUD, y * M_PER_STUD))


def add_mesh(c, name, verts, faces, mat):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    ob = bpy.data.objects.new(name, me)
    me.materials.append(mat)
    c.objects.link(ob)
    return ob


def scene_box(c, name, pos, size, yaw_deg, mat):
    sx, sy, sz = size  # Roblox の大きさ（x, 上, z）
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= sx * M_PER_STUD
        v.co.y *= sz * M_PER_STUD
        v.co.z *= sy * M_PER_STUD
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.location = to_m(*pos)
    ob.rotation_euler = (0, 0, math.radians(yaw_deg))
    me.materials.append(mat)
    c.objects.link(ob)
    return ob


def scene_wedge(c, name, pos, size, mat):
    # GymShell.triSlab: 直角の頂点 P = 南西の角。辺 a = 北へ size.y、辺 b = 東へ size.z、厚み size.x（studs）
    x, y, z = pos
    t, a_len, b_len = size
    p = (x - b_len / 2, z + a_len / 2)
    pts = [p, (p[0], p[1] - a_len), (p[0] + b_len, p[1])]
    verts = [to_m(px, y - t / 2, pz) for px, pz in pts] + [to_m(px, y + t / 2, pz) for px, pz in pts]
    faces = [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)]
    return add_mesh(c, name, verts, faces, mat)


# ------------------------------------------------------------ プロップ（generate_gym_props.py の道具を借りる）
def load_prop_library(lib):
    src = open(PROPS_PY, encoding="utf-8").read()
    src = src.split('if __name__ == "__main__"')[0]  # 書き出し（main）は呼ばない
    ns = {"__name__": "gym_props_lib"}
    exec(compile(src, "generate_gym_props.py", "exec"), ns)
    made = {}
    for build in ns["BUILDERS"]:
        c, fbx = build(ns["M"]())
        made[fbx[:-4]] = c
    for c in made.values():
        bpy.context.scene.collection.children.unlink(c)
        lib.children.link(c)
    return ns, made


def beam(c, name, p0, p1, thick, mat, ns):
    """プロップの局所（図面の軸: X 東・Y 南・h 上）の 2 点を結ぶ角材。"""
    a = Vector((-p0[0], p0[1], p0[2]))
    b = Vector((-p1[0], p1[1], p1[2]))
    d = b - a
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= thick
        v.co.y *= thick
        v.co.z *= d.length
    bm.to_mesh(me)
    bm.free()
    ns["uv_box"](me)
    ob = bpy.data.objects.new(name, me)
    ob.location = (a + b) / 2
    ob.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    me.materials.append(mat)
    c.objects.link(ob)
    return ob


def v2_materials():
    return {
        "canvas": pbr("Gym_Canvas", (0.93, 0.93, 0.91), "GymRingCanvas", rough=0.8),
        "apron": pbr("Gym_Apron", (0.93, 0.93, 0.91), "GymLeather", rough=0.5),
        "trim": pbr("Gym_TrimDark", (0.12, 0.12, 0.14), rough=0.6),
        "post": pbr("Gym_PostSteel", (0.85, 0.86, 0.88), "GymMetalTrim", rough=0.35, metal=0.9),
        "rope": pbr("Gym_Rope", (0.95, 0.95, 0.95), rough=0.55),
        "red": pbr("Gym_PadRed", (0.85, 0.16, 0.16), "GymLeather", rough=0.45),
        "blue": pbr("Gym_PadBlue", (0.12, 0.25, 0.82), "GymLeather", rough=0.45),
        "white": pbr("Gym_PadWhite", (0.92, 0.92, 0.92), "GymLeather", rough=0.45),
        "bag": pbr("Gym_BagLeather", (0.11, 0.11, 0.12), "GymLeather", rough=0.4),
        "strap": pbr("Gym_Strap", (0.05, 0.05, 0.055), rough=0.7),
        "chain": pbr("Gym_Chain", (0.72, 0.74, 0.78), "GymMetalTrim", rough=0.3, metal=1.0),
        "frame": pbr("Gym_FramePaint", (0.74, 0.76, 0.78), "GymMetalTrim", rough=0.4, metal=0.8),
        "plate": pbr("Gym_BasePlate", (0.41, 0.43, 0.45), "GymMetalTrim", rough=0.45, metal=0.9),
    }


def build_ring_v2(ns, lib, m):
    c = coll("GYM_ring_v2", lib)
    box, cyl = ns["box"], ns["cylinder"]
    S = 4.5 * PLAN_SCALE  # ゲーム内のリング（約 6.36m 角）
    H = 0.47
    box(c, "Ring_Platform", (S, S, H - 0.06), (0, 0, 0.06 + (H - 0.06) / 2), m["apron"])
    box(c, "Ring_BaseTrim", (S + 0.02, S + 0.02, 0.06), (0, 0, 0.03), m["trim"])
    box(c, "Ring_Mat", (S - 0.2, S - 0.2, 0.03), (0, 0, H + 0.015), m["canvas"])
    box(c, "Ring_EdgeBand", (S, S, 0.012), (0, 0, H - 0.006), m["trim"])  # キャンバスのふちの帯
    half = S / 2 - 0.12
    posts = {"NW": (-1, -1), "NE": (1, -1), "SW": (-1, 1), "SE": (1, 1)}
    pad_mat = {"NW": m["red"], "SE": m["blue"], "NE": m["white"], "SW": m["white"]}
    rope_h = (0.82, 1.13, 1.45)
    for name, (sx, sy) in posts.items():
        px, py = sx * half, sy * half
        cyl(c, f"Ring_Post_{name}", 0.06, 1.58 - H, (px, py, H + (1.58 - H) / 2), m["post"], sides=16)
        cyl(c, f"Ring_PostCap_{name}", 0.07, 0.03, (px, py, 1.595), m["post"], sides=16)
        # コーナーパッド: ポストの内側に、リングの中心を向けて 45° で付く
        box(c, f"Ring_Pad_{name}", (0.30, 0.16, 0.78), (px - sx * 0.12, py - sy * 0.12, 1.13), pad_mat[name], rot_z_deg=45 * sx * sy)
        # ロープをポストにつなぐ金具のカバー（各ロープ・各辺に 1 つずつ）
        for h in rope_h:
            cyl(c, f"Ring_Buckle_{name}_x_{h}", 0.035, 0.26, (px - sx * 0.26, py, h), pad_mat[name], axis="x", sides=10)
            cyl(c, f"Ring_Buckle_{name}_y_{h}", 0.035, 0.26, (px, py - sy * 0.26, h), pad_mat[name], axis="y", sides=10)
    sides = {"N": ("x", 0, -half), "S": ("x", 0, half), "W": ("y", -half, 0), "E": ("y", half, 0)}
    for side, (ax, cx, cy) in sides.items():
        for t, h in enumerate(rope_h):
            cyl(c, f"Ring_Rope_{side}_{t}", 0.022, 2 * half, (cx, cy, h), m["rope"], axis=ax, sides=10)
        # ロープどうしをつなぐ縦のひも（各辺 2 本）
        for k in (-1, 1):
            off = k * half / 3
            px, py = (off, cy) if ax == "x" else (cx, off)
            box(c, f"Ring_Tie_{side}_{k}", (0.025, 0.025, rope_h[2] - rope_h[0]), (px, py, (rope_h[0] + rope_h[2]) / 2), m["rope"])
    return c


def build_sandbag_v2(ns, lib, m):
    c = coll("GYM_sandbag_v2", lib)
    cyl = ns["cylinder"]
    R, BH, Z0 = 0.19, 1.55, 0.38
    top = Z0 + BH
    cyl(c, "Bag", R, BH - 0.08, (0, 0, Z0 + BH / 2), m["bag"], sides=24)
    cyl(c, "Bag_CapTop", R - 0.025, 0.04, (0, 0, top - 0.02), m["bag"], sides=24)
    cyl(c, "Bag_CapBottom", R - 0.025, 0.04, (0, 0, Z0 + 0.02), m["bag"], sides=24)
    for i, h in enumerate((Z0 + 0.22, Z0 + BH / 2, top - 0.22)):
        cyl(c, f"Bag_Band_{i}", R + 0.004, 0.045, (0, 0, h), m["strap"], sides=24)
    hub = (0, 0, top + 0.32)
    for i in range(4):
        a = math.radians(45 + 90 * i)
        rim = (math.cos(a) * (R - 0.03), math.sin(a) * (R - 0.03), top - 0.01)
        beam(c, f"Bag_Strap_{i}", rim, hub, 0.022, m["strap"], ns)
    cyl(c, "Bag_Swivel", 0.03, 0.05, hub, m["chain"], sides=10)
    cyl(c, "Chain", 0.012, 2.55 - hub[2], (0, 0, (2.55 + hub[2]) / 2), m["chain"], sides=8)
    return c


def build_frame_v2(ns, lib, m):
    c = coll("GYM_sandbag_frame_v2", lib)
    box = ns["box"]
    span = 3.63 * PLAN_SCALE  # 柱から柱（図面の H 印の間 3.63m × 部屋の倍率）
    H = 2.7
    bag_off = 1.925 * PLAN_SCALE / 2  # バッグの間隔の半分
    for i, sx in enumerate((-span / 2, span / 2)):
        box(c, f"Frame_Post_{i}", (0.12, 0.12, H - 0.15), (sx, 0, (H - 0.15) / 2), m["frame"])
        box(c, f"Frame_Foot_{i}", (0.16, 1.1, 0.08), (sx, 0, 0.04), m["frame"])  # 前後に伸びる足（H 形の横棒）
        box(c, f"Frame_Plate_{i}", (0.3, 0.3, 0.012), (sx, 0, 0.086), m["plate"])
        for k in (-1, 1):
            beam(c, f"Frame_FootBrace_{i}_{k}", (sx, k * 0.5, 0.08), (sx, 0, 0.7), 0.05, m["frame"], ns)
        inward = -1 if sx > 0 else 1
        beam(c, f"Frame_Gusset_{i}", (sx, 0, H - 0.55), (sx + inward * 0.5, 0, H - 0.08), 0.06, m["frame"], ns)
    box(c, "Frame_Beam", (span + 0.12, 0.14, 0.15), (0, 0, H - 0.075), m["frame"])
    for i, sx in enumerate((-bag_off, bag_off)):
        box(c, f"Frame_Hanger_{i}", (0.1, 0.16, 0.01), (sx, 0, H - 0.155), m["plate"])
        box(c, f"Frame_Eye_{i}", (0.03, 0.03, 0.08), (sx, 0, H - 0.2), m["plate"])
    return c


def instance(c_scene, name, library, pos, yaw_deg, scale=(1, 1, 1)):
    e = bpy.data.objects.new(name, None)
    e.instance_type = "COLLECTION"
    e.instance_collection = library
    e.location = to_m(*pos)
    e.rotation_euler = (0, 0, math.radians(yaw_deg) + math.pi)
    e.scale = scale
    e.empty_display_size = 0.3
    c_scene.objects.link(e)
    return e


# ------------------------------------------------------------ 組み立て
def build():
    wipe()
    shell = coll("Gym_Shell")
    lights = coll("Gym_Lights")
    props = coll("Gym_Props")
    lib = coll("PropLibrary")
    ns, made = load_prop_library(lib)
    m = v2_materials()
    made["ring"] = build_ring_v2(ns, lib, m)
    made["sandbag"] = build_sandbag_v2(ns, lib, m)
    made["sandbag_frame"] = build_frame_v2(ns, lib, m)
    # 旧プロップの単色の材質にも写真素材を重ねる
    for old, variant, rough, metal in (("Gym_Steel", "GymMetalTrim", 0.35, 0.9), ("Gym_FrameGrey", "GymMetalTrim", 0.4, 0.8), ("Gym_WoodBrown", "GymWoodLobby", 0.6, 0.0), ("Gym_Black", "GymLeather", 0.45, 0.0)):
        om = bpy.data.materials.get(old)
        if om:
            rgb = tuple(c ** (1 / 2.2) for c in bsdf_of(om).inputs["Base Color"].default_value[:3])
            nm = pbr(old + "_PBR", rgb, variant, rough=rough, metal=metal)
            for me in bpy.data.meshes:
                for i, mat in enumerate(me.materials):
                    if mat == om:
                        me.materials[i] = nm

    counts = {"shell": 0, "props": 0}
    for line in open(os.path.join(ROOT, "gym_layout_dump.txt"), encoding="utf-8"):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        f = line.split("|")
        if f[0] == "P":
            name = f[1]
            kind = name.rsplit("_", 1)[0]
            pos = (float(f[2]), float(f[3]), float(f[4]))
            scale = (1.5, 1, 1) if kind == "reception_counter" else (1, 1, 1)
            instance(props, name, made[kind], pos, float(f[5]), scale)
            counts["props"] += 1
            continue
        kind, name = f[0], f[1]
        pos = tuple(float(v) for v in f[2:5])
        size = tuple(float(v) for v in f[5:8])
        yaw = float(f[9])
        mat = shell_material(int(f[11]), int(f[12]), int(f[13]), f[14], f[15], float(f[16]))
        target = lights if name.startswith(("Rail_", "LightSource_")) else shell
        if kind == "W":
            scene_wedge(target, name, pos, size, mat)
        else:
            scene_box(target, name, pos, size, yaw, mat)
        counts["shell"] += 1
        if name.startswith("LightSource_"):
            ld = bpy.data.lights.new(name + "_Spot", "SPOT")
            ld.energy = 1400
            ld.spot_size = math.radians(125)
            ld.spot_blend = 0.6
            ld.color = (1.0, 0.95, 0.87)
            ld.shadow_soft_size = 0.25
            lo = bpy.data.objects.new(name + "_Spot", ld)
            lo.location = to_m(pos[0], pos[1] - 0.6, pos[2])
            lights.objects.link(lo)

    # 「ANCHORAGE」の文字（正面の壁の外と中。ふつうのフォントの文字だけ）
    sign_mat = pbr("Sign_Text", (0.98, 0.96, 0.92), rough=0.5)
    for side, y_studs, rot in (("Out", 3.28 - 0.83, math.pi), ("In", 3.28 + 0.83, 0.0)):
        cu = bpy.data.curves.new("FacadeText_" + side, "FONT")
        cu.body = "ANCHORAGE"
        cu.size = 0.34
        cu.extrude = 0.006
        cu.align_x = "CENTER"
        cu.align_y = "CENTER"
        ob = bpy.data.objects.new("FacadeText_" + side, cu)
        ob.location = to_m(25.25, 11.07, y_studs)
        ob.rotation_euler = (math.pi / 2, 0, rot)
        cu.materials.append(sign_mat)
        shell.objects.link(ob)

    # 外の光（東のガラスから入る日ざし）と空
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy = 2.5
    sun.angle = math.radians(3)
    so = bpy.data.objects.new("Sun", sun)
    so.rotation_euler = (math.radians(55), 0, math.radians(-110))
    lights.objects.link(so)
    world = bpy.context.scene.world or bpy.data.worlds.new("World")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = next((n for n in world.node_tree.nodes if n.type == "BACKGROUND"), None)
    if bg:
        bg.inputs["Color"].default_value = (0.55, 0.72, 0.95, 1.0)
        bg.inputs["Strength"].default_value = 0.5

    # カメラ: 試合のカメラに近い位置と、南西からサンドバッグの方を見る位置
    def camera(name, eye_studs, look_studs, lens):
        cd = bpy.data.cameras.new(name)
        cd.lens = lens
        co = bpy.data.objects.new(name, cd)
        co.location = to_m(*eye_studs)
        d = to_m(*look_studs) - co.location
        co.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        bpy.context.scene.collection.objects.link(co)
        return co

    cam = camera("Cam_Match", (15.5, 13.0, 45.4), (15.5, 3.5, 18.4), 22)
    camera("Cam_Hero", (9.0, 9.0, 40.0), (33.0, 4.0, 14.0), 24)
    camera("Cam_Bags", (30.0, 6.0, 36.0), (40.0, 4.5, 20.0), 28)
    bpy.context.scene.camera = cam
    scene = bpy.context.scene
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    # 見え方（室内の写真に近いトーン）。使えない設定は飛ばす
    for target, attr, val in (
        (scene.view_settings, "view_transform", "AgX"),
        (scene.view_settings, "look", "AgX - Medium High Contrast"),
        (scene.view_settings, "exposure", -0.3),
        (scene.eevee, "use_raytracing", True),
        (scene.eevee, "taa_render_samples", 48),
    ):
        try:
            setattr(target, attr, val)
        except Exception:
            pass

    # ライブラリ（原点に置いた元のプロップ）は描かない。インスタンスは描かれる
    def find_layer(lc, name):
        if lc.collection.name == name:
            return lc
        for ch in lc.children:
            r = find_layer(ch, name)
            if r:
                return r

    lc = find_layer(bpy.context.view_layer.layer_collection, "PropLibrary")
    if lc:
        lc.exclude = True
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for c in (made["ring"], made["sandbag"], made["sandbag_frame"]) for o in c.objects)
    counts["v2_tris(ring+bag+frame)"] = tris
    for key in ("ring", "sandbag", "sandbag_frame"):
        counts[key + "_tris"] = sum(len(p.vertices) - 2 for o in made[key].objects for p in o.data.polygons)
        counts[key + "_meshes"] = len(made[key].objects)
    return counts


RESULT = build()
print(RESULT)
