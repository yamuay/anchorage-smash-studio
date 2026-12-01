"""TOWN-027: 作り直す前と後の絵（大濠の池・百道の浜）を、同じカメラでかく（Cycles の CPU・GPU なしで動く）。

使い方:
    python docs/proposals/town13_ohori_v2/render_compare.py -- <前の FBX のフォルダ> <後の FBX のフォルダ> <絵のフォルダ> <ohori|beach> [before|after|both]
- 大濠: 前 = v1 の town13_ohori*.fbx（頂点カラー × town_atlas）・後 = v2（station / lite の組）
- 浜: 前 = 今の Town13Play.luau の Luau の部品を同じ大きさの箱でかいた物（メッシュが無いため）・後 = t13b_*.fbx を Town13Play.luau の BEACH_MESHES と同じ場所に置いた物
- 地面・池と海の水・砂は、どちらにも同じ物を置く（TOWN-019 の物の代わり。色の目安だけ）
写真・外の素材は使わない。画像は assets/textures の上げ済みの物だけ。
"""
import math
import os
import re
import sys

import bpy
from mathutils import Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
OLD, NEW, OUT, AREA = (os.path.abspath(a) for a in ARGS[:3]) + (ARGS[3],) if False else (os.path.abspath(ARGS[0]), os.path.abspath(ARGS[1]), os.path.abspath(ARGS[2]), ARGS[3])
WHICH = ARGS[4] if len(ARGS) > 4 else "both"
os.makedirs(OUT, exist_ok=True)
REPO = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
TEX = os.path.join(REPO, "assets", "textures", "real_block", "stage_j")
ATLAS = os.path.join(REPO, "assets", "textures", "town", "town_atlas.png")
SAMPLES = int(os.environ.get("SAMPLES", "48"))

CAMS = {
    "ohori": [
        ("overview", (300.0, 168.0, 62.0), (232.0, 100.0, 0.0), 50),
        ("ukimido", (208.0, 101.0, 5.5), (221.0, 88.0, 2.0), 55),
        ("bridge", (241.0, 66.0, 4.2), (234.0, 92.0, 0.5), 55),
        ("houses", (214.0, 80.0, 3.2), (226.0, 61.5, 3.0), 60),
        ("pier", (262.0, 120.0, 4.5), (251.0, 136.0, 1.5), 55),
    ],
    "beach": [
        ("overview", (150.0, -42.0, 30.0), (146.0, 2.0, 0.0), 58),
        ("seahouse", (152.0, -16.0, 4.5), (166.0, -6.0, 2.2), 55),
        ("photo", (127.0, -3.4, 5.0), (121.0, 7.0, 2.2), 60),
        ("boardwalk", (90.0, 2.0, 3.2), (110.0, 12.0, 1.5), 60),
    ],
}


def lin(c):
    return tuple((v / 255) ** 2.2 for v in c) + (1.0,)


def mat_color(name, col, rough=0.85):
    mt = bpy.data.materials.get(name)
    if mt:
        return mt
    mt = bpy.data.materials.new(name)
    mt.use_nodes = True
    b = next(n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = lin(col)
    b.inputs["Roughness"].default_value = rough
    return mt


def mat_set(set_name):
    name = "show_" + set_name
    mt = bpy.data.materials.get(name)
    if mt:
        return mt
    mt = bpy.data.materials.new(name)
    mt.use_nodes = True
    nt = mt.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")

    def tex(kind):
        img = bpy.data.images.load(os.path.join(TEX, "%s_%s.png" % (set_name, kind)))
        img.colorspace_settings.name = "sRGB" if kind == "color" else "Non-Color"
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = img
        return t.outputs["Color"]

    for kind, sock in (("color", "Base Color"), ("roughness", "Roughness"), ("metalness", "Metallic")):
        nt.links.new(tex(kind), bsdf.inputs[sock])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex("normal"), nm.inputs["Color"])
    nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
    return mt


def mat_atlas():
    mt = bpy.data.materials.get("show_atlas")
    if mt:
        return mt
    mt = bpy.data.materials.new("show_atlas")
    mt.use_nodes = True
    nt = mt.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(ATLAS)
    va = nt.nodes.new("ShaderNodeVertexColor")
    va.layer_name = "Col"
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
    mix.inputs[0].default_value = 1.0
    nt.links.new(va.outputs["Color"], mix.inputs[6])
    nt.links.new(t.outputs["Color"], mix.inputs[7])
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.85
    return mt


def block(name, x0, x1, y0, y1, z0, z1, mt):
    q = bpy.data.meshes.new(name)
    v = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    q.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    q.materials.append(mt)
    o = bpy.data.objects.new(name, q)
    bpy.context.scene.collection.objects.link(o)
    return o


def cylinder(name, x, y, z0, z1, r, mt, n=12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=n, radius=r, depth=z1 - z0, location=(x, y, (z0 + z1) / 2))
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mt)
    return o


def import_fbx(path, mt_for):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    made = [o for o in bpy.data.objects if o not in before]
    for o in made:
        o.scale = (o.scale[0] * 100, o.scale[1] * 100, o.scale[2] * 100)
        o.location = o.location * 100
        if o.name.startswith("Origin_Marker"):
            o.hide_render = True
            continue
        if o.type == "MESH":
            o.data.materials.clear()
            o.data.materials.append(mt_for(o))
    return made


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)


def world_and_sun():
    sc = bpy.context.scene
    world = bpy.data.worlds.new("W")
    sc.world = world
    world.use_nodes = True
    wn = world.node_tree
    bg = next(n for n in wn.nodes if n.type == "BACKGROUND")
    tc, sp, mr, rp = (wn.nodes.new(k) for k in ("ShaderNodeTexCoord", "ShaderNodeSeparateXYZ", "ShaderNodeMapRange", "ShaderNodeValToRGB"))
    mr.inputs["From Min"].default_value, mr.inputs["From Max"].default_value = -1, 1
    rp.color_ramp.elements[0].position, rp.color_ramp.elements[0].color = 0.47, (0.30, 0.29, 0.27, 1)
    rp.color_ramp.elements[1].position, rp.color_ramp.elements[1].color = 0.95, (0.16, 0.34, 0.66, 1)
    rp.color_ramp.elements.new(0.52).color = (0.82, 0.88, 0.94, 1)
    wn.links.new(tc.outputs["Generated"], sp.inputs[0])
    wn.links.new(sp.outputs["Z"], mr.inputs["Value"])
    wn.links.new(mr.outputs["Result"], rp.inputs[0])
    wn.links.new(rp.outputs[0], bg.inputs[0])
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy, sun.angle, sun.color = 3.6, math.radians(1.0), (1.0, 0.95, 0.86)
    so = bpy.data.objects.new("Sun", sun)
    so.rotation_euler = (math.radians(50), 0, math.radians(-150))
    sc.collection.objects.link(so)
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = SAMPLES
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = "AgX"
    sc.render.resolution_x, sc.render.resolution_y = 1280, 720


def ground_ohori():
    g = mat_color("ground", (150, 162, 128))
    for (x0, x1, y0, y1) in ((150, 198, 40, 160), (270, 320, 40, 160), (198, 270, 40, 75), (198, 270, 131, 160)):
        block("Ground", x0, x1, y0, y1, -1.0, 0.0, g)
    block("Water", 198, 270, 75, 131, -2.4, -0.35, mat_color("water", (58, 112, 128), 0.08))
    block("Road", 150, 320, 47, 54, -0.98, 0.02, mat_color("road", (96, 98, 104)))


def ground_beach():
    block("Ground", 70, 200, 14, 60, -1.0, 0.0, mat_color("ground", (150, 162, 128)))
    block("Sea", 40, 230, -80, 0.3, -3.0, -0.6, mat_color("water", (52, 118, 150), 0.08))
    sand = mat_color("sand", (238, 222, 172))
    block("Beach_Sand", 84, 188, 0, 14, -0.5, 0.07, sand)
    q = bpy.data.meshes.new("Slope")  # 海へ下る砂の坂（今の Beach_Slope と同じ向き）
    v = [(84, 0.3, 0.0), (188, 0.3, 0.0), (188, -10, -2.4), (84, -10, -2.4)]
    q.from_pydata(v, [], [(0, 1, 2, 3)])
    q.materials.append(sand)
    bpy.context.scene.collection.objects.link(bpy.data.objects.new("Slope", q))


def render(prefix):
    sc = bpy.context.scene
    cam = bpy.data.cameras.new("C")
    co = bpy.data.objects.new("C", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    for (name, loc, look, fov) in CAMS[AREA]:
        cam.angle = math.radians(fov)
        co.location = loc
        co.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(OUT, "%s_%s_%s.png" % (AREA, name, prefix))
        bpy.ops.render.render(write_still=True)
        print("saved", sc.render.filepath)


SAKURA = (250, 200, 214)


def ohori(prefix, folder):
    clear()
    world_and_sun()
    ground_ohori()
    if prefix == "before":
        for f in ("town13_ohori", "town13_ohori_season", "town13_ohori_breakables"):
            import_fbx(os.path.join(folder, f + ".fbx"), lambda o: mat_color("sakura", SAKURA) if o.name.startswith("Season") else mat_atlas())
    else:
        sets = {"town13_ohori": "station", "town13_ohori_breakables": "lite"}
        for f in ("town13_ohori", "town13_ohori_season", "town13_ohori_breakables"):
            import_fbx(os.path.join(folder, f + ".fbx"), (lambda s: (lambda o: mat_set(s)))(sets[f]) if f in sets else (lambda o: mat_color("sakura", SAKURA)))
    render(prefix)


# ---- 浜: 前 = Town13Play.luau の部品（箱・円柱）。後 = t13b_* を置く ----
def beach_before():
    wood, rail, blue = mat_color("wood", (190, 150, 110)), mat_color("rail", (236, 236, 232)), mat_color("blue", (70, 150, 210))
    block("Boardwalk", 84, 188, 11.4, 14, 0.07, 0.12, wood)
    for i, (px, pz) in enumerate(((100, 4), (116, 5), (142, 4), (160, 5), (176, 4))):
        x, z = px + 1.9, pz + 0.4
        block("LF", x - 0.5, x + 0.5, z - 1.1, z + 0.5, 0.07, 0.42, rail)
        block("LM", x - 0.45, x + 0.45, z - 1.05, z + 0.45, 0.42, 0.5, blue)
        o = block("LB", x - 0.45, x + 0.45, z + 0.45 - 0.05, z + 0.45 + 0.05, 0.5, 1.5, blue)
    block("SeaWalk", 164, 168, -4, 1.2, -0.3, 0.45, wood)
    block("SeaDeck", 158, 174, -10.4, -4, -0.3, 0.45, wood)
    for (x0, x1, z0, z1) in ((158, 174, -10.4, -10.2), (158, 158.2, -10.4, -4), (173.8, 174, -10.4, -4), (158, 164, -4.2, -4), (168, 174, -4.2, -4), (163.8, 164, -4, 0.5), (168, 168.2, -4, 0.5)):
        block("FenceTop", x0, x1, z0, z1, 1.3, 1.42, rail)
        block("FenceMid", x0, x1, z0, z1, 0.86, 0.94, rail)
        alongx = (x1 - x0) > (z1 - z0)
        L = (x1 - x0) if alongx else (z1 - z0)
        n = max(1, int(L // 2))
        for k in range(n + 1):
            t = k / n
            px = x0 + (x1 - x0) * t if alongx else (x0 + x1) / 2
            pz = (z0 + z1) / 2 if alongx else z0 + (z1 - z0) * t
            block("FencePost", px - 0.08, px + 0.08, pz - 0.08, pz + 0.08, 0.45, 1.42, rail)
    white, roofc = mat_color("white", (248, 248, 244)), mat_color("roofblue", (70, 120, 190))
    block("SeaHouse", 162.5, 169.5, -9.4, -5.4, 0.45, 3.6, white)
    gable("SeaHouseRoof", 166, -7.4, 3.6, 7.6, 4.8, 1.2, roofc, "x")
    block("SeaHouseTower", 167.2, 169, -8.3, -6.5, 3.6, 5.6, white)
    gable("SeaHouseTowerRoof", 168.1, -7.4, 5.6, 2.2, 2.2, 1.1, roofc, "z")
    trunk, leaf = mat_color("trunk", (170, 140, 100)), mat_color("leaf", (70, 160, 90))
    for i, x in enumerate((92, 108, 150, 168, 184)):
        h = 5.5 + ((i + 1) % 3) * 0.6
        cylinder("PalmTrunk", x, 8, 0, h, 0.3, trunk)
        block("PalmLeaf", x - 2.6, x + 2.6, 7.4, 8.6, h, h + 0.3, leaf)
        block("PalmLeaf", x - 0.6, x + 0.6, 5.4, 10.6, h + 0.1, h + 0.4, leaf)
    red = mat_color("red", (214, 64, 52))
    tx, tz, tw, th = 114, 4, 5, 6  # 浜の鳥居（Town13Play.PHOTO.TORII・Config の幅 5・高さ 6）
    t = 0.45
    hz = tw / 2
    for s in (-1, 1):
        cylinder("ToriiPillar", tx, tz + s * hz, 0, th, t * 1.1 / 2, red)
    block("Kasagi", tx - t * 0.7, tx + t * 0.7, tz - hz * 1.35, tz + hz * 1.35, th, th + t, red)
    block("Nuki", tx - t * 0.4, tx + t * 0.4, tz - hz * 1.12, tz + hz * 1.12, th * 0.74, th * 0.74 + t * 0.7, red)
    cylinder("PhotoStand", 121, 7, 0, 0.2, 1.8, mat_color("stand", (240, 236, 226)), 24)
    cylinder("PhotoRing", 121, 7, 0.2, 0.24, 1.65, red, 24)


def gable(name, cx, cy, z0, w, d, h, mt, ridge):
    if ridge == "x":
        v = [(cx - w / 2, cy - d / 2, z0), (cx + w / 2, cy - d / 2, z0), (cx + w / 2, cy + d / 2, z0), (cx - w / 2, cy + d / 2, z0), (cx - w / 2, cy, z0 + h), (cx + w / 2, cy, z0 + h)]
        f = [(0, 1, 5, 4), (2, 3, 4, 5), (0, 4, 3), (1, 2, 5), (3, 2, 1, 0)]
    else:
        v = [(cx - w / 2, cy - d / 2, z0), (cx + w / 2, cy - d / 2, z0), (cx + w / 2, cy + d / 2, z0), (cx - w / 2, cy + d / 2, z0), (cx, cy - d / 2, z0 + h), (cx, cy + d / 2, z0 + h)]
        f = [(1, 2, 5, 4), (3, 0, 4, 5), (0, 1, 4), (2, 3, 5), (3, 2, 1, 0)]
    q = bpy.data.meshes.new(name)
    q.from_pydata(v, [], f)
    q.materials.append(mt)
    bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, q))


def beach_after(folder):
    """Town13Play.luau の BEACH_MESHES（名前・場所・向き）を読んで、t13b_*.fbx を置く"""
    src = open(os.path.join(REPO, "src", "server", "Town13Play.luau"), encoding="utf-8").read()
    rows = re.findall(r'\{\s*kit\s*=\s*"(t13b_\w+)",\s*x\s*=\s*([-\d.]+),\s*y\s*=\s*([-\d.]+),\s*z\s*=\s*([-\d.]+),\s*turn\s*=\s*([-\d.]+)', src)
    assert rows, "Town13Play.luau の BEACH_MESHES が読めない"
    lib = {}
    for kit in sorted({r[0] for r in rows}):
        made = import_fbx(os.path.join(folder, kit + ".fbx"), lambda o: mat_set("station"))
        lib[kit] = [o for o in made if o.type == "MESH" and not o.name.startswith("Origin")]
    used = {}
    for (kit, x, y, z, turn) in rows:
        for o in lib[kit]:
            c = o if not used.get(o.name) else o.copy()
            if c is not o:
                bpy.context.scene.collection.objects.link(c)
            used[o.name] = True
            # Roblox: CFrame.new(K.w(x, y, z)) * Angles(0, turn) / Blender: X = 街の x・Y = 街の z（turn の向きは 0 と 180 しか使わない）
            c.location = (float(x), float(z), float(y))
            c.rotation_euler = (0, 0, math.radians(float(turn)))
    # TownPhotoSpot の鳥居と台（ここでは置かず、t13b_torii・t13b_stand をその場所に）
    for kit, (x, z, turn) in (("t13b_torii", (114, 4, 0)), ("t13b_stand", (121, 7, 0))):
        p = os.path.join(folder, kit + ".fbx")
        if os.path.exists(p):
            for o in import_fbx(p, lambda o: mat_set("station")):
                if o.type == "MESH" and not o.name.startswith("Origin"):
                    o.location = (x, z, 0.0)
                    o.rotation_euler = (0, 0, math.radians(turn))


def beach(prefix, folder):
    clear()
    world_and_sun()
    ground_beach()
    if prefix == "before":
        beach_before()
    else:
        beach_after(folder)
    render(prefix)


for prefix, folder in (("before", OLD), ("after", NEW)):
    if WHICH in (prefix, "both"):
        (ohori if AREA == "ohori" else beach)(prefix, folder)
