"""HERO-GODS（3/3）: 前（今の FBX と画像）と後を、同じ光・同じカメラで描く。blender -b --factory-startup --python render.py -- <出力> <front,q,near> <幅> <名前|fbx|png> ..."""
import bpy, math, sys
from mathutils import Vector
A = sys.argv[sys.argv.index("--") + 1:]; OUT, VIEWS, WID = A[0], A[1].split(","), int(A[2])
for spec in A[3:]:
    name, fbx, png = spec.split("|"); bpy.ops.wm.read_factory_settings(use_empty=True); SC = bpy.context.scene; bpy.ops.import_scene.fbx(filepath=fbx)
    m = bpy.data.materials.new("g"); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"); t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(png)
    m.node_tree.links.new(t.outputs[0], b.inputs[0]); b.inputs["Roughness"].default_value = 0.8; pts = []; hd = []
    for o in SC.objects:
        if o.type == "MESH":
            o.data.materials.clear(); o.data.materials.append(m)
            q = [o.matrix_world @ v.co for v in o.data.vertices]; pts += q
            if o.name.startswith("Head"): hd += q
    lo = Vector([min(p[i] for p in pts) for i in range(3)]); hi = Vector([max(p[i] for p in pts) for i in range(3)])
    H = 1.0; hz = sorted(p.z for p in hd); hc = Vector((0, 0, hz[len(hz) // 2])); size = hi - lo
    g = bpy.data.meshes.new("gr"); g.from_pydata([(-99, -99, lo.z), (99, -99, lo.z), (99, 99, lo.z), (-99, 99, lo.z)], [], [(0, 1, 2, 3)]); SC.collection.objects.link(bpy.data.objects.new("gr", g))
    gm = bpy.data.materials.new("gm"); gm.use_nodes = True; next(n for n in gm.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs[0].default_value = (.3, .28, .25, 1); g.materials.append(gm)
    w = bpy.data.worlds.new("W"); SC.world = w; w.use_nodes = True; bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); bg.inputs[0].default_value = (.42, .58, .82, 1); bg.inputs[1].default_value = .8
    l = bpy.data.lights.new("S", "SUN"); l.energy = 3.2; l.angle = .02; l.color = (1, .95, .87); s = bpy.data.objects.new("S", l); s.rotation_euler = (math.radians(48), 0, math.radians(-32)); SC.collection.objects.link(s)
    cam = bpy.data.cameras.new("C"); co = bpy.data.objects.new("C", cam); SC.collection.objects.link(co); SC.camera = co; cam.type = "ORTHO"
    SC.render.engine = "CYCLES"; SC.cycles.device = "CPU"; SC.cycles.samples = 24; SC.cycles.use_denoising = True; SC.render.threads_mode = "FIXED"; SC.render.threads = 6; SC.view_settings.view_transform = "Standard"
    for v in VIEWS:
        ang, os_, c = dict(front=(0, None, None), q=(.6, None, None), back=(math.pi + .4, None, None), near=(.3, 1, hc))[v]
        c = c or (lo + hi) / 2; asp = 1.25 if v != "near" else 1; sc_ = max(size.z * 1.06, max(size.x, size.y) * 1.06 * asp) if os_ is None else max(1.6, (hz[-1] - hz[0]) * 1.25)
        cam.ortho_scale = sc_; d = Vector((math.sin(-ang), -math.cos(ang), .12)); co.location = c + d * 30; co.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        SC.render.resolution_x, SC.render.resolution_y = WID, int(WID * asp); SC.render.filepath = "%s/%s_%s.png" % (OUT, name, v); bpy.ops.render.render(write_still=True)
