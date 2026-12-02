"""TOWN-031 の確かめる絵。town13_kamado_kit.py が KAMADO_PREVIEW=1 のときに読む。Cycles・CPU。
まわりの宝満山は、今の town13_dazaifu.fbx（TOWN-026・上げ済み）を読みこみ、今の小さなお社のあたり（下宮の台・山頂の台の上）だけを絵の中で消す
（FBX は変えない）。地面・子ども（5 studs・大きさの目安）は絵のためだけ。画像は dazaifu の 4 枚（assets/meshes/town13）。
座標 = Blender の (x, y, z) = 新しい街の (x, z, 高さ)。"""
import math
import os

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
MESHDIR = os.path.join(REPO, "assets", "meshes", "town13")
SHOTS = (  # (名前, カメラ, 見る所, 画角, 大きさ)
    ("gegu_front", (31.0, 199.0, 14.0), (50.6, 206.0, 7.5), 52, (1400, 900)),  # 下宮を太宰府の側（-x）から
    ("gegu_close", (40.5, 210.5, 8.6), (52.0, 205.0, 7.2), 62, (1300, 900)),  # 下宮の拝殿・本殿の近く
    ("jogu_top", (93.0, 213.0, 51.0), (100.0, 224.5, 46.2), 56, (1300, 900)),  # 上宮（山頂）を石段の側から
    ("homan_far", (40.0, 150.0, 58.0), (82.0, 214.0, 22.0), 58, (1400, 900)),  # 山ぜんたいと、2 つの神社の場所
    ("phone_gegu", (35.0, 196.0, 12.5), (50.6, 206.0, 7.0), 70, (1170, 540)),  # スマホの横画面（19.5:9）のつもりの画角
)


def _mat(name, rgb, rough=0.85):
    mt = bpy.data.materials.new(name)
    mt.use_nodes = True
    b = next(n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in rgb) + (1.0,)
    b.inputs["Roughness"].default_value = rough
    return mt


def _box(scene, x0, x1, y0, y1, z0, z1, mt):
    q = bpy.data.meshes.new("show")
    v = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    q.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    q.materials.append(mt)
    ob = bpy.data.objects.new("show", q)
    scene.collection.objects.link(ob)


def _kid(scene, x, y, z=0.0):
    cols = {}
    for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, -0.04, 0, 2, (38, 52, 92)), (0.04, 1, 0, 2, (38, 52, 92)),
                                (-2, -1.04, 2, 4, (234, 190, 150)), (1.04, 2, 2, 4, (234, 190, 150)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
        mt = cols.get(col) or _mat("kid", col, 0.7)
        cols[col] = mt
        _box(scene, x + a * 0.5, x + b * 0.5, y - 0.5, y + 0.5, z + c0, z + d0, mt)


def _pbr_into(mat):
    """書き出し用の材質に、dazaifu の 4 枚をつなぐ（絵のためだけ・書き出しの後）"""
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(nd for nd in nt.nodes if nd.type == "BSDF_PRINCIPLED")
    imgs = {}
    for kind in ("color", "normal", "roughness", "metalness"):
        img = bpy.data.images.load(os.path.join(MESHDIR, "town13_dazaifu_%s.png" % kind))
        img.colorspace_settings.name = "sRGB" if kind == "color" else "Non-Color"
        imgs[kind] = img
    for kind, sock in (("color", "Base Color"), ("roughness", "Roughness"), ("metalness", "Metallic")):
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = imgs[kind]
        nt.links.new(tn.outputs["Color"], bsdf.inputs[sock])
    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = imgs["normal"]
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])


def _context(scene, pbr, spots):
    """今の宝満山（town13_dazaifu.fbx）を読み、今の小さなお社のあたりだけ消す"""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(MESHDIR, "town13_dazaifu.fbx"))
    holes = [((spots["gegu"]["x"], spots["gegu"]["z"]), 8.8, spots["gegu"]["y"] + 0.08),
             ((spots["jogu"]["x"], spots["jogu"]["z"]), 6.4, spots["jogu"]["y"] + 0.08)]
    for ob in set(bpy.data.objects) - before:
        if ob.type != "MESH" or ob.name.startswith("Origin_Marker"):
            bpy.data.objects.remove(ob)
            continue
        ob.scale = (ob.scale[0] * 100, ob.scale[1] * 100, ob.scale[2] * 100)
        ob.location = (ob.location[0] * 100, ob.location[1] * 100, ob.location[2] * 100)
        bpy.context.view_layer.update()
        mw = ob.matrix_world.copy()
        b = bmesh.new()
        b.from_mesh(ob.data)
        # つながった形ごとに、半分より多くの点が台の上にある物（今のお社・鳥居・灯ろう・木・岩）だけ消す。山の本体は消さない
        kill, seen = [], set()
        for v0 in b.verts:
            if v0.index in seen:
                continue
            island, todo = [], [v0]
            seen.add(v0.index)
            while todo:
                v = todo.pop()
                island.append(v)
                for e in v.link_edges:
                    w = e.other_vert(v)
                    if w.index not in seen:
                        seen.add(w.index)
                        todo.append(w)
            inside = 0
            for v in island:
                p = mw @ v.co
                if any(math.hypot(p.x - c[0], p.y - c[1]) < r and p.z > z - 0.6 for (c, r, z) in holes):
                    inside += 1
            if inside * 2 > len(island):
                kill += island
        bmesh.ops.delete(b, geom=kill, context="VERTS")
        b.to_mesh(ob.data)
        b.free()
        ob.data.materials.clear()
        ob.data.materials.append(pbr)
    # 下宮の台（地形のスレッドが作る、半径 8 の石がきの台のかわり。絵のためだけ）
    stone = _mat("terrace", (150, 146, 136), 0.9)
    gx, gz, gy = spots["gegu"]["x"], spots["gegu"]["z"], spots["gegu"]["y"]
    q = bpy.data.meshes.new("show")
    seg = 24
    ring = lambda r, z: [(gx + r * math.cos(2 * math.pi * k / seg), gz + r * math.sin(2 * math.pi * k / seg), z) for k in range(seg)]
    verts = ring(8.2, gy - 3) + ring(8.0, gy - 0.01)
    faces = [(k, (k + 1) % seg, seg + (k + 1) % seg, seg + k) for k in range(seg)] + [tuple(range(seg, 2 * seg)), tuple(reversed(range(seg)))]
    q.from_pydata(verts, [], faces)
    bm = bmesh.new()
    bm.from_mesh(q)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(q)
    bm.free()
    q.materials.append(stone)
    ob = bpy.data.objects.new("show", q)
    scene.collection.objects.link(ob)
    ground = _mat("ground", (120, 132, 100), 0.95)
    _box(scene, -60, 260, 120, 360, -1.0, -0.01, ground)


def shoot(scene, built, spots, flat_pbr, plain, outdir):
    os.makedirs(outdir, exist_ok=True)
    _pbr_into(flat_pbr)
    autumn = _mat("season_maple", (226, 92, 52), 0.9)  # 秋（Config.WORLD_CLOCK.SEASON_TINTS.autumn と同じ色）
    for model, obs in built.items():
        key = "jogu" if model.endswith("Jogu") else "gegu"
        s = spots[key]
        for ob in list(bpy.data.collections[model].objects):
            if ob.name.startswith("Origin_Marker"):
                ob.hide_render = True
                continue
            ob.location = (s["x"], s["z"], s["y"])
            ob.rotation_euler = (0.0, 0.0, math.radians(s["yaw"]))
            if model.endswith("Season"):
                ob.data.materials[0] = autumn
    _context(scene, flat_pbr, spots)
    # 子ども: 下宮の鳥居の前・山頂の石段の前
    g, j = spots["gegu"], spots["jogu"]
    _kid(scene, g["x"] - 6.0, g["z"] + 4.4, g["y"])
    _kid(scene, j["x"] + 1.4, j["z"] - 4.0, j["y"])
    # 光と空
    world = bpy.data.worlds.new("sky")
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.55, 0.68, 0.85, 1.0)
    bg.inputs[1].default_value = 0.9
    scene.world = world
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.2
    sun.data.angle = math.radians(3)
    sun.rotation_euler = (math.radians(50), math.radians(8), math.radians(-35))
    scene.collection.objects.link(sun)
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 40
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.quality = 88
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    only = os.environ.get("KAMADO_SHOTS")
    for (name, pos, look, fov, (w, h)) in SHOTS:
        if only and name not in only.split(","):
            continue
        cam.location = pos
        cam.rotation_euler = (Vector(look) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        cam.data.angle = math.radians(fov)
        scene.render.resolution_x, scene.render.resolution_y = w, h
        scene.render.filepath = os.path.join(outdir, "after_%s.jpg" % name)
        bpy.ops.render.render(write_still=True)
        print("SHOT", name)
