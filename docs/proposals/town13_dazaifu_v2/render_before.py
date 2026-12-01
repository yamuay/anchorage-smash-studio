"""TOWN-026: 作り直す前（TOWN-020 の版の FBX）を、preview_scene.py と同じ光・カメラでかく。
使い方: python3 docs/proposals/town13_dazaifu_v2/render_before.py -- <前の FBX のフォルダ> <出力フォルダ>
前の FBX は git の 3a541dc〜c2feee8 の assets/meshes/town13/town13_dazaifu*.fbx。画像は上げてある town_atlas（頂点カラーにかける）と LandmarksV4。"""
import os
import sys

import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
ARGS = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = os.path.abspath(ARGS[0]), os.path.abspath(ARGS[1])
os.makedirs(OUT, exist_ok=True)
sys.path.insert(0, HERE)
import preview_scene  # noqa: E402

for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob)
scene = bpy.context.scene


def img(path, color=True):
    im = bpy.data.images.load(path)
    if not color:
        im.colorspace_settings.name = "Non-Color"
    return im


def atlas_mat():
    mt = bpy.data.materials.new("old_atlas")
    mt.use_nodes = True
    nt = mt.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    va = nt.nodes.new("ShaderNodeVertexColor")
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = img(os.path.join(REPO, "assets", "textures", "town", "town_atlas.png"))
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    nt.links.new(va.outputs["Color"], mix.inputs[6])
    nt.links.new(tx.outputs["Color"], mix.inputs[7])
    nt.links.new(mix.outputs[2], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.85
    return mt


def baked_mat():
    mt = bpy.data.materials.new("old_baked")
    mt.use_nodes = True
    nt = mt.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    d = os.path.join(REPO, "assets", "textures", "town", "LandmarksV4")
    c = nt.nodes.new("ShaderNodeTexImage")
    c.image = img(os.path.join(d, "color.png"))
    nt.links.new(c.outputs["Color"], b.inputs["Base Color"])
    r = nt.nodes.new("ShaderNodeTexImage")
    r.image = img(os.path.join(d, "roughness.png"), False)
    nt.links.new(r.outputs["Color"], b.inputs["Roughness"])
    n = nt.nodes.new("ShaderNodeTexImage")
    n.image = img(os.path.join(d, "normal.png"), False)
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(n.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs[0], b.inputs["Normal"])
    return mt


def flat_mat(name, rgb):
    mt = bpy.data.materials.new(name)
    mt.use_nodes = True
    b = next(n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in rgb) + (1.0,)
    b.inputs["Roughness"].default_value = 0.9
    return mt


A, BK = atlas_mat(), baked_mat()
TINTS = {"Plum": (176, 160, 96), "Maple": (226, 92, 52), "Sakura": (214, 150, 84)}  # 秋（後の絵と同じ）
for fname, kind in (("town13_dazaifu.fbx", "atlas"), ("town13_dazaifu_landmark.fbx", "baked"), ("town13_dazaifu_season.fbx", "season"),
                    ("town13_dazaifu_breakables.fbx", "atlas")):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(SRC, fname))
    new = [o for o in bpy.data.objects if o not in before]
    marker = next(o for o in new if o.name.startswith("Origin_Marker"))
    for o in new:
        if o is marker:
            continue
        mw = o.matrix_world.copy()
        o.data.transform(mw)
        o.matrix_world.identity()
        o.data.transform(Matrix.Translation(-marker.matrix_world.translation))
        o.data.transform(Matrix.Scale(100.0, 4))  # 書き出しの global_scale 0.01 をもどす（studs）
        o.data.materials.clear()
        if kind == "season":
            group = o.name.split("_")[1]
            o.data.materials.append(flat_mat("s_" + group, TINTS.get(group, (120, 160, 90))))
        else:
            o.data.materials.append(A if kind == "atlas" else BK)
    bpy.data.objects.remove(marker)
xs = [v.co.x for o in bpy.data.objects if o.type == "MESH" for v in o.data.vertices]
ys = [v.co.y for o in bpy.data.objects if o.type == "MESH" for v in o.data.vertices]
print("BOUNDS x %.2f..%.2f y %.2f..%.2f" % (min(xs), max(xs), min(ys), max(ys)))
preview_scene.shoot(scene, OUT, "before")
