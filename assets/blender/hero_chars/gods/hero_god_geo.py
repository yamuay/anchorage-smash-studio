"""HERO-GODS（1/3）: god_kit.py の体（形・骨・三角形の数は同じ）に、顔を大きくした UV を開き直し、色・材質・位置・向き・かげ・ふちの絵を焼く。
blender -b --factory-startup --python hero_god_geo.py -- <kit> <出力> <id> ...   途中で止めても、できた体はとばして続きから始める"""
import sys, os, json, math, time, collections
A = sys.argv[sys.argv.index("--") + 1:]; KIT, OUTD, IDS_ = A[0], A[1], A[2:]
sys.argv = ["x", "--", KIT + "/god_specs.json", OUTD] + IDS_
src = open(KIT + "/god_kit.py", encoding="utf8").read().split('if __name__ == "__main__":')[0]
src = src.replace('TEX = 1024 if', 'TEX = 2048 if')
G = {"__name__": "kit"}; exec(compile(src, "god_kit", "exec"), G)
import bpy, bmesh, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
Atlas = G["Atlas"]; srgb = G["srgb"]; HC, HR = G["HEAD_C"], G["HEAD_R"]; N = 2048
CLS = dict(skin=1, hair=2, cloth=3, gold=4, prop=5, face=6)
CUR = {}
_tile = Atlas.tile


def goldish(c):
    import colorsys
    h, s, v = colorsys.rgb_to_hsv(*[x / 255 for x in srgb(c)]); return 0.09 < h < 0.155 and s > 0.42 and v > 0.6


def tile(self, color):
    fs = set(); f = sys._getframe(1)
    while f and f.f_code.co_name != "build": fs.add(f.f_code.co_name); f = f.f_back
    sp = CUR["sp"]; c = color.lower(); eq = lambda *k: any(str(sp.get(x, "")).lower() == c for x in k)
    if c == sp["skin"].lower(): k = "skin"
    elif eq("hair", "beard") and not fs & {"hold", "back"}: k = "hair"
    elif fs & {"body_skin", "body", "clothes"} and not (goldish(c) and (eq("gold", "armor") and not eq("top", "bottom", "sleeve", "skirt", "belt", "shoes"))): k = "cloth"
    elif goldish(c): k = "gold"
    else: k = "prop"
    key = c + k
    if key in self.slots: return self.slots[key]
    uv = _tile(self, color); del self.slots[color.lower()]; self.slots[key] = uv
    x0, y1 = int(uv[0] * G["TEX"]) // G["TILE"], int((1 - uv[3]) * G["TEX"]) // G["TILE"]; T = G["TILE"]
    if not hasattr(self, "idm"): self.idm = np.zeros((16, 16), np.float32); self.idm[:4, :4] = CLS["face"]
    self.idm[y1, x0] = CLS[k]; CUR["idm"] = self.idm; return uv


Atlas.tile = tile
G["Atlas"] = Atlas


def emit_mat(img, closest=False):
    m = bpy.data.materials.new("e"); m.use_nodes = True; t = m.node_tree; t.nodes.clear()
    o = t.nodes.new("ShaderNodeOutputMaterial"); e = t.nodes.new("ShaderNodeEmission"); i = t.nodes.new("ShaderNodeTexImage"); i.image = img
    if closest: i.interpolation = "Closest"
    t.links.new(i.outputs[0], e.inputs[0]); t.links.new(e.outputs[0], o.inputs[0]); return m


def islands(me, uvn):
    p = list(range(len(me.polygons)))
    def fd(a):
        while p[a] != a: p[a] = p[p[a]]; a = p[a]
        return a
    uv = me.uv_layers[uvn].data; seen = {}
    for f in me.polygons:
        for li in f.loop_indices:
            k = (me.loops[li].vertex_index, round(uv[li].uv[0], 5), round(uv[li].uv[1], 5))
            if k in seen: p[fd(f.index)] = fd(seen[k])
            else: seen[k] = f.index
    g = collections.defaultdict(list)
    for f in me.polygons: g[fd(f.index)].append(f.index)
    return list(g.values())


def reuv(low):
    me = low.data; pa = me.attributes["part"]; hd = G["R15"].index("Head")
    bvh = BVHTree.FromPolygons([v.co for v in me.vertices], [tuple(f.vertices) for f in me.polygons])
    rng = np.random.default_rng(3); D = rng.standard_normal((40, 3)); D /= np.linalg.norm(D, axis=1)[:, None]
    vis = []
    for f in me.polygons:
        o = f.center + f.normal * 0.004; hit = n = 0
        for d in D:
            v = Vector(d)
            if v.dot(f.normal) < 0.1: v = -v
            if v.dot(f.normal) < 0.1: continue
            n += 1; hit += bvh.ray_cast(o, v, 0.9)[0] is None
        vis.append(hit / max(n, 1))
    face = [pa.data[f.index].value == hd and f.center.y < HC.y - 0.12 and f.normal.y < -0.2 and abs(f.center.x) < HR * 0.95
            and abs(f.center.z - HC.z) < HR * 1.0 and f.center.y > HC.y - HR * 1.35 for f in me.polygons]
    bpy.context.view_layer.objects.active = low; bpy.ops.object.select_all(action="DESELECT"); low.select_set(True)
    def sel(fl):
        bpy.ops.object.mode_set(mode="OBJECT")
        for v in me.vertices: v.select = False
        for e in me.edges: e.select = False
        for f, s in zip(me.polygons, fl): f.select = s
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_mode(type="FACE")
    sel([not x for x in face]); bpy.ops.uv.smart_project(angle_limit=math.radians(72), island_margin=0.0)
    bpy.ops.object.mode_set(mode="OBJECT")
    u = me.uv_layers.active.data  # 顔は正面から写した 1 枚（つぎ目なし）
    for f in me.polygons:
        if face[f.index]:
            for li in f.loop_indices:
                c = me.vertices[me.loops[li].vertex_index].co - HC; a = math.atan2(c.x, -c.y); u[li].uv = (3 + a * HR * 0.92, 3 + c.z)
    # 1 枚ごとの大きさを、本当の面積 × 重みにそろえる
    nm = me.uv_layers.active.name; isl = islands(me, nm); u = me.uv_layers.active.data
    fa = sum(f.area for f in me.polygons if face[f.index]); ra = sum(f.area * (0.09 if vis[f.index] < 0.12 else 0.3 if vis[f.index] < 0.3 else 1.1) for f in me.polygons if not face[f.index]); fw = min(2.1, math.sqrt(0.17 * ra / max(fa, 1e-6)))
    for g in isl:
        ls = [li for f in g for li in me.polygons[f].loop_indices]; a3 = sum(me.polygons[f].area for f in g); a2 = 0
        for f in g:
            q = [u[li].uv for li in me.polygons[f].loop_indices]
            for i in range(1, len(q) - 1): a2 += abs((q[i] - q[0]).cross(q[i + 1] - q[0])) / 2
        v = sum(vis[f] * me.polygons[f].area for f in g) / max(a3, 1e-9)
        w = fw if face[g[0]] else (0.3 if v < 0.12 else 0.55 if v < 0.3 else 1.0)
        if not face[g[0]] and all(pa.data[f].value == hd for f in g) and w == 1: w = 1.25
        s = w * math.sqrt(a3 / max(a2, 1e-9)); c = sum((u[l].uv for l in ls), Vector((0, 0))) / len(ls)
        for l in ls: u[l].uv = c + (u[l].uv - c) * s
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(margin=0.004, rotate=True, scale=True, margin_method="FRACTION"); bpy.ops.object.mode_set(mode="OBJECT")
    ar = 0; u = me.uv_layers.active.data
    for f in me.polygons:
        q = [u[li].uv for li in f.loop_indices]; ar += abs((q[1] - q[0]).cross(q[2] - q[0])) / 2
    fx = [u[li].uv[0] for f in me.polygons if face[f.index] for li in f.loop_indices]
    CUR["stat"] = dict(islands=len(isl), use=round(ar, 3), face_px=int((max(fx) - min(fx)) * 1024) if fx else 0)


ksrc = src[src.index("def soften("):src.index("# ---- 書き出し")]
ksrc = ksrc.replace('    # 焼きこみ\n', '    return hero_bake(gid, low, src, src_mat)\n    # 焼きこみ\n')
ns = G; exec(compile(ksrc, "soften", "exec"), ns)


def hero_bake(gid, low, so, smat):
    sc = bpy.context.scene; reuv(low); sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.render.threads_mode = "FIXED"; sc.render.threads = 3
    idi = bpy.data.images.new("ids", 16, 16, float_buffer=True); idi.colorspace_settings.name = "Non-Color"
    px = np.ones((16, 16, 4), np.float32); px[..., :3] = (CUR["idm"] / 8)[::-1][..., None]; idi.pixels.foreach_set(px.ravel())
    img = next(n for n in smat.node_tree.nodes if n.type == "TEX_IMAGE").image
    mat = bpy.data.materials.new(gid + "_soft"); mat.use_nodes = True; nt = mat.node_tree; b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tex = nt.nodes.new("ShaderNodeTexImage"); low.data.materials.clear(); low.data.materials.append(mat); nt.nodes.active = tex
    em = nt.nodes.new("ShaderNodeEmission"); out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    geo = nt.nodes.new("ShaderNodeNewGeometry"); bv = nt.nodes.new("ShaderNodeBevel"); bv.samples = 8; bv.inputs[0].default_value = 0.05
    bk = sc.render.bake; bk.margin = 8; V = G["VOX"]; res = {}
    def new(n):
        i = bpy.data.images.new(n, N, N, float_buffer=True); i.colorspace_settings.name = "Non-Color"; tex.image = i; nt.nodes.active = tex; return i
    def grab(i):
        a = np.empty(N * N * 4, np.float32); i.pixels.foreach_get(a); return a.reshape(N, N, 4)[::-1, :, :3].copy()
    for nme, im, cl, sm in (("col", img, False, 4), ("ids", idi, True, 1)):
        so.data.materials.clear(); so.data.materials.append(emit_mat(im, cl)); i = new(nme); sc.cycles.samples = sm
        bpy.ops.object.select_all(action="DESELECT"); so.select_set(True); low.select_set(True); bpy.context.view_layer.objects.active = low
        bk.use_selected_to_active = True; bk.cage_extrusion = V * 4; bk.max_ray_distance = V * 12; bpy.ops.object.bake(type="EMIT"); res[nme] = grab(i)
    so.hide_render = True; bpy.ops.object.select_all(action="DESELECT"); low.select_set(True); bk.use_selected_to_active = False
    nt.links.new(em.outputs[0], out.inputs[0])
    vm = nt.nodes.new("ShaderNodeVectorMath"); vm.operation = "DOT_PRODUCT"; nt.links.new(bv.outputs[0], vm.inputs[0]); nt.links.new(geo.outputs["Normal"], vm.inputs[1])
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion"); ao.samples = 16
    big = nt.nodes.new("ShaderNodeAmbientOcclusion"); big.samples = 16; big.inputs["Distance"].default_value = 1.2; ao.inputs["Distance"].default_value = 0.22
    cb = nt.nodes.new("ShaderNodeCombineXYZ"); nt.links.new(ao.outputs["AO"], cb.inputs[0]); nt.links.new(big.outputs["AO"], cb.inputs[1]); nt.links.new(vm.outputs["Value"], cb.inputs[2])
    for nme, s, sm in (("pos", geo.outputs["Position"], 1), ("nor", geo.outputs["Normal"], 1), ("aux", cb.outputs[0], 6)):
        for l in list(em.inputs[0].links): nt.links.remove(l)
        nt.links.new(s, em.inputs[0]); i = new(nme); sc.cycles.samples = sm; bpy.ops.object.bake(type="EMIT"); res[nme] = grab(i)
    bk.margin = 0; m = new("mask"); em.inputs[0].default_value = (1, 1, 1, 1)
    for l in list(em.inputs[0].links): nt.links.remove(l)
    bpy.ops.object.bake(type="EMIT"); res["mask"] = grab(m)[..., 0] > 0.5
    np.savez(OUTD + "/" + gid + "_maps.npz", **{k: v.astype(np.float16) if v.dtype != bool else v for k, v in res.items()})
    for l in list(em.outputs[0].links): nt.links.remove(l)
    nt.links.new(b.outputs[0], out.inputs[0]); fin = bpy.data.images.new(gid + "_1024", 8, 8); tex.image = fin; nt.links.new(tex.outputs[0], b.inputs[0])
    me = low.data; bpy.data.objects.remove(so); bpy.data.objects.remove(low); return me, fin, mat


G["hero_bake"] = hero_bake
for gid in IDS_:
    if os.path.exists(OUTD + "/STOP"): print("STOPPED before", gid); break
    if os.path.exists(OUTD + "/" + gid + "_done.json"): continue
    t = time.time(); CUR.clear(); CUR["sp"] = G["SPECS"][gid]; tr = G["build"](gid, CUR["sp"])
    bpy.ops.wm.save_as_mainfile(filepath=OUTD + "/" + gid + "_low.blend", compress=True)
    for x in ("_1024.png",):
        if os.path.exists(OUTD + "/" + gid + x): os.remove(OUTD + "/" + gid + x)
    json.dump(dict(tris=tr, sec=round(time.time() - t, 1), **CUR["stat"]), open(OUTD + "/" + gid + "_done.json", "w")); print("HERO", gid, tr, CUR["stat"], round(time.time() - t, 1), flush=True)
