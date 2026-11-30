"""TOWN-017: 見本の台。街に使う前に、素材（質感の画像・色・光）を小さな板の上で見くらべる（docs/harness/MINIATURE_PROMPT.md）。

使い方（街の .blend・街のシーンにはさわらない。書き出し・アップロードなし・保存なし）:
    blender --background --factory-startup --python assets/blender/sample_miniature.py -- <質感の画像.png> <出力.png>
板にのる物: 家・マンション・ガラスのビル・道・歩道・草・砂・木・水・看板（字なし）。街と同じ部品（fukuoka_town_lib.py）で作る。
水は、Roblox では Glass の板で作るので、ここではつやのある深い色の板（レジンの代わり）。
"""
import math
import os
import sys

import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(ROOT, "fukuoka_town_lib.py"), encoding="utf-8").read())

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ATLAS_PNG = ARGS[0] if len(ARGS) > 0 else os.path.normpath(os.path.join(ROOT, "..", "textures", "town", "town_atlas.png"))
OUT_PNG = ARGS[1] if len(ARGS) > 1 else os.path.join(os.environ.get("TEMP", "."), "sample_miniature.png")


def build():
    m = Acc("Sample_Main")
    box(m, -17, 17, -1.2, 0, -12, 12, (112, 84, 60), top=(176, 170, 154))  # 台（木のわく）
    tplane(m, -17, 17, -4, 0, 0.06, "asphalt", 4)  # 道
    for x in range(-15, 17, 4):
        plane(m, x, x + 1.6, -2.1, -1.9, 0.08, (236, 232, 220))
    tplane(m, -17, 17, 0, 1.6, 0.14, "paving", 1.6)  # 歩道（1 段上がる）
    box(m, -17, 17, 0, 0.14, -0.12, 0, (190, 186, 174))  # 縁石
    tplane(m, -17, 4, -12, -4.6, 0.05, "grass", 3)
    tplane(m, -17, 17, -4.6, -4, 0.05, "sand", 0.6)  # 道と草のさかいの砂の帯
    building_real(m, -12, 6.5, 7, 7, 10, (255, 246, 228), kind="apartment", seed=1)
    building_real(m, -3, 6.5, 7, 7, 13, (255, 255, 255), kind="office", seed=2)
    house(m, 5.5, 6.0, 5, 5, 5.2, (255, 248, 232), seed=3, old=True, real=True)
    tbox(m, 10, 16, 0, 6, 3, 9, "brick", 2.4, 1.7, top="rooftop", tcw=3, tch=3)
    box(m, 10.4, 15.6, 3.6, 4.6, 2.8, 3, (214, 70, 60))  # 看板（字なし・白い紙のふち）
    box(m, 10.6, 15.4, 3.75, 4.45, 2.72, 2.8, (240, 234, 218))
    for i, (x, z, kind) in enumerate(((-14, -8, "round"), (-9, -9.5, "dark"), (-4, -7.5, "round"), (1, -9.8, "pine"))):
        tree(m, x, z, kind, 0.8, seed=i)
    lamp(m, 8.5, 1.0)
    bench(m, -1, -6, 0)
    water = Acc("Sample_Water")
    water.ao = False
    plane(water, 5, 16.4, -11.4, -5.2, 0.04, (30, 92, 104))
    return m, water


def main():
    scene = bpy.data.scenes.new("MiniatureSample")
    if bpy.context.window:
        bpy.context.window.scene = scene
    m, water = build()
    emit(m, scene.collection)
    emit(water, scene.collection)
    mat = bpy.data.materials["TownVertexColor"]
    for n in mat.node_tree.nodes:
        if n.type == "TEX_IMAGE":
            n.image = bpy.data.images.load(os.path.abspath(ATLAS_PNG), check_existing=False)
            n.interpolation = "Linear"
    wet = bpy.data.materials.new("SampleResin")
    wet.use_nodes = True
    b = next(n for n in wet.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (0.012, 0.105, 0.135, 1)
    b.inputs["Roughness"].default_value = 0.06
    for ob in scene.objects:
        if ob.name.startswith("Sample_Water"):
            ob.data.materials[0] = wet

    world = bpy.data.worlds.new("SampleWorld")
    scene.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.86, 0.84, 0.80, 1)
    bg.inputs[1].default_value = 0.7
    sun = bpy.data.lights.new("Softbox", "SUN")  # 撮影スタジオの光（大きな面光源の代わり）
    sun.energy, sun.angle = 2.6, math.radians(14)
    so = bpy.data.objects.new("Softbox", sun)
    so.rotation_euler = (math.radians(34), math.radians(-22), 0)
    scene.collection.objects.link(so)
    cam = bpy.data.cameras.new("Macro")
    cam.angle = math.radians(38)
    co = bpy.data.objects.new("Macro", cam)
    co.location = (9, -38, 21)
    co.rotation_euler = (Vector((0, 0.5, 2.4)) - co.location).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(co)
    scene.camera = co
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 1600, 900
    scene.view_settings.view_transform = "Standard"
    scene.render.filepath = os.path.abspath(OUT_PNG)
    bpy.ops.render.render(write_still=True, scene=scene.name)
    print("sample:", scene.render.filepath)


main()
