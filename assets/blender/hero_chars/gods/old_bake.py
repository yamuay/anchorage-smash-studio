"""HERO-GODS: 前からいる 10 体とコーチ。形と UV はそのまま、位置・向き・かげだけを焼く。-- <出力> <名前|fbx|png> ..."""
import bpy, sys, numpy as np
A = sys.argv[sys.argv.index("--") + 1:]; N = 2048
for sp in A[1:]:
    g, fbx, png = sp.split("|"); bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; bpy.ops.import_scene.fbx(filepath=fbx)
    ms = [o for o in sc.objects if o.type == "MESH"]; print(g, "tris", sum(len(p.vertices) - 2 for o in ms for p in o.data.polygons))
    m = bpy.data.materials.new("b"); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); nw = nt.nodes.new
    out, em, geo, tex, a1, a2, cb = nw("ShaderNodeOutputMaterial"), nw("ShaderNodeEmission"), nw("ShaderNodeNewGeometry"), nw("ShaderNodeTexImage"), nw("ShaderNodeAmbientOcclusion"), nw("ShaderNodeAmbientOcclusion"), nw("ShaderNodeCombineXYZ")
    nt.links.new(em.outputs[0], out.inputs[0]); a1.inputs["Distance"].default_value = .36; a2.inputs["Distance"].default_value = 2.0; nt.links.new(a1.outputs["AO"], cb.inputs[0]); nt.links.new(a2.outputs["AO"], cb.inputs[1])
    for o in ms: o.data.materials.clear(); o.data.materials.append(m)
    bpy.ops.object.select_all(action="DESELECT")
    for o in ms: o.select_set(True)
    bpy.context.view_layer.objects.active = ms[0]; sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.render.threads_mode = "FIXED"; sc.render.threads = 3; nt.nodes.active = tex; res = {}
    for n, s, k in (("pos", geo.outputs["Position"], 1), ("nor", geo.outputs["Normal"], 1), ("aux", cb.outputs[0], 6), ("mask", None, 1)):
        i = bpy.data.images.new(n, N, N, float_buffer=True); i.colorspace_settings.name = "Non-Color"; tex.image = i; sc.cycles.samples = k; sc.render.bake.margin = 0 if n == "mask" else 8
        for l in list(em.inputs[0].links): nt.links.remove(l)
        if s: nt.links.new(s, em.inputs[0])
        else: em.inputs[0].default_value = (1, 1, 1, 1)
        bpy.ops.object.bake(type="EMIT"); a = np.empty(N * N * 4, np.float32); i.pixels.foreach_get(a); res[n] = a.reshape(N, N, 4)[::-1, :, :3].astype(np.float16)
    res["mask"] = res["mask"][..., 0] > .5; np.savez(A[0] + "/" + g + "_maps.npz", **res); print("OLD", g, flush=True)
