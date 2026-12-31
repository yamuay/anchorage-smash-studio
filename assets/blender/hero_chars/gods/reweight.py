"""HERO-GODS さけ目の直し: 焼いた体（f/<id>_low.blend）の形・UV・関節・三角形はそのままで、つぎ目のまわりの骨の重みだけをなめらかにして書き出す。
blender -b --factory-startup --python reweight.py -- <出力> <絵をかく 0/1> <id> ..."""
import bpy, sys, os, json, math, collections
import numpy as np
from mathutils import Vector, Matrix
A = sys.argv[sys.argv.index("--") + 1:]; OUT, REN, IDS = A[0], A[1] != "0", A[2:]
F = "C:/tmp/hero-chars/gods/f/"
R15 = ["LowerTorso", "UpperTorso", "Head"] + [s + p for s in ("Left", "Right") for p in ("UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot")]
PAR = {"UpperTorso": "LowerTorso", "Head": "UpperTorso"}
for s in ("Left", "Right"): PAR.update({s + "UpperArm": "UpperTorso", s + "LowerArm": s + "UpperArm", s + "Hand": s + "LowerArm", s + "UpperLeg": "LowerTorso", s + "LowerLeg": s + "UpperLeg", s + "Foot": s + "LowerLeg"})
IX = {n: i for i, n in enumerate(R15)}; ADJ = {frozenset((a, b)) for a, b in PAR.items()} | {frozenset(("LeftUpperLeg", "RightUpperLeg"))}
SEAM, RAD = 0.2, 0.5


def weights(objs):
    """つぎ目（開いたふち）の頂点は、となりの部品と同じ重みにする（形が少しちがっても、曲げた時にいっしょに動く）。そこから部品の中へ R かけて元の重みへもどす"""
    from mathutils.bvhtree import BVHTree
    import heapq
    O = {o.name: o for o in objs}; T = {}
    for n, o in O.items():  # 相手の「面」ではなく「切り口のふち」との近さで見る（ひじが胴に・ひざがスカートに近いだけで混ざらないように）
        c = collections.Counter(k for f in o.data.polygons for k in f.edge_keys); T[n] = [(o.data.vertices[k[0]].co, o.data.vertices[k[1]].co) for k, x in c.items() if x == 1]

    def edist(m, p):
        r = 9.0
        for a, b in T[m]:
            ab = b - a; t = min(1, max(0, (p - a).dot(ab) / max(ab.length_squared, 1e-12))); r = min(r, (a + ab * t - p).length)
        return r
    res = {}; ns = 0; far = 0
    for n, o in O.items():
        me = o.data; nv = len(me.vertices); hard = np.zeros(15); hard[IX[n]] = 1; W = np.tile(hard, (nv, 1)); cnt = collections.Counter(); adj = [[] for _ in range(nv)]
        for f in me.polygons:
            for k in f.edge_keys: cnt[k] += 1
        for (a, b) in cnt:
            d = (me.vertices[a].co - me.vertices[b].co).length; adj[a].append((b, d)); adj[b].append((a, d))
        bd = {v for k, c in cnt.items() if c == 1 for v in k}; src = {}
        near = [m for m in R15 if m != n and frozenset((m, n)) in ADJ]
        for v in bd:
            w = hard.copy()
            for m in near:
                d = edist(m, me.vertices[v].co); k = min(1, max(0, (SEAM + 0.1 - d) / 0.1))
                if k > 0:
                    # 肩: 胴 9 : 腕 1（腕を上げても胸の服がつれないように、のびは腕の側で受ける）
                    if n == "UpperTorso" and "Arm" in m: w[IX[m]] += k / 9
                    elif m == "UpperTorso" and "Arm" in n: w[IX[m]] += k * 9
                    else: w[IX[m]] += k
            if w.sum() > 1: src[v] = w / w.sum(); ns += 1
            else: far += 1
        zs = [v.co for v in me.vertices]; L = max(max(c[i] for c in zs) - min(c[i] for c in zs) for i in range(3)); R = min(RAD, 0.45 * L)
        D = {v: 0.0 for v in src}; who = {v: v for v in src}; h = [(0.0, v) for v in src]; heapq.heapify(h)
        while h:
            d, v = heapq.heappop(h)
            if d > D[v]: continue
            for u, l in adj[v]:
                if d + l < min(D.get(u, 9e9), R): D[u] = d + l; who[u] = who[v]; heapq.heappush(h, (d + l, u))
        for v, d in D.items(): t = d / R; t = t * t * (3 - 2 * t); W[v] = src[who[v]] * (1 - t) + hard * t
        # 中を 2 回ならす（つぎ目はそのまま）
        for _ in range(2):
            Q = W.copy()
            for v in D:
                if v not in src and adj[v]: Q[v] = 0.5 * W[v] + 0.5 * np.mean([W[u] for u, _ in adj[v]], 0)
            W = Q
        # 上に重ねた物（閉じた形）は、下の体の重みに合わせる（頭・手の物はかたいまま）
        comp = [-1] * nv; c = 0
        for i in range(nv):
            if comp[i] < 0:
                st = [i]; comp[i] = c
                while st:
                    x = st.pop()
                    for u, _ in adj[x]:
                        if comp[u] < 0: comp[u] = c; st.append(u)
                c += 1
        body = {comp[v] for v in src}
        if body and n != "Head" and "Hand" not in n:
            fs = [f for f in me.polygons if comp[f.vertices[0]] in body]; t = BVHTree.FromPolygons([v.co for v in me.vertices], [tuple(f.vertices) for f in fs])
            for v in range(nv):
                if comp[v] in body: continue
                loc, _, fi, d = t.find_nearest(me.vertices[v].co)
                if d < 0.25:
                    vs = fs[fi].vertices; q = np.array([1 / ((me.vertices[u].co - loc).length + 1e-4) for u in vs]); b = (q[:, None] * W[list(vs)]).sum(0) / q.sum()
                    if n == "UpperTorso": b[[IX["LeftUpperArm"], IX["RightUpperArm"]]] = 0; b /= max(b.sum(), 1e-6)
                    k = min(1, (0.25 - d) / 0.15); W[v] = b * k + hard * (1 - k)
        o4 = np.sort(W, 1)[:, -4][:, None]; W[(W < o4) | (W < 0.02)] = 0; W /= W.sum(1, keepdims=True); res[n] = W
    return res, dict(seam=ns, open=far)


def apply(objs, W):
    for o in objs:
        o.vertex_groups.clear(); w = W[o.name]
        for j, n in enumerate(R15):
            if w[:, j].any():
                g = o.vertex_groups.new(name=n)
                for v in np.nonzero(w[:, j])[0]: g.add([int(v)], float(w[v, j]), "REPLACE")


def clip(name, t):
    import re
    L = open("C:/tmp/hero-chars/gods/w/strikes.luau", encoding="utf8").read().split("\n"); i = next(k for k, l in enumerate(L) if l.startswith("\t" + name + " = {")); parts = L[i].split('"')[1].split(); best = None
    for l in L[i + 1:]:
        if not l.startswith("\t\t{"): break
        v = [float(x) for x in re.findall(r"-?[0-9.]+(?:e-?[0-9]+)?", l)]
        if best is None or abs(v[0] - t) < abs(best[0] - t): best = v
    out = {}; k = 1
    for p in parts: out[p] = best[k:k + 3]; k += 6 if p == "LowerTorso" else 3
    return out


MR = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))
def pose(ao, P):
    """P = { 部品: ゲームの角度（度・CFrame.Angles と同じ順） }。親から順に、関節のまわりで回す（ゲームの Motor6D と同じ）"""
    M = {}
    for n in R15:
        r = [math.radians(x) for x in P.get(n, (0, 0, 0))]; R = Matrix.Rotation(r[0], 3, "X") @ Matrix.Rotation(r[1], 3, "Y") @ Matrix.Rotation(r[2], 3, "Z"); R = (MR @ R @ MR.transposed()).to_4x4()
        b = ao.data.bones[n]; J = b.head_local; M[n] = (M[PAR[n]] if n in PAR else Matrix()) @ Matrix.Translation(J) @ R @ Matrix.Translation(-J)
    for n in ["LowerTorso", "UpperTorso", "Head"] + [s + p for s in ("Left", "Right") for p in ("UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot")]:
        ao.pose.bones[n].matrix = M[n] @ ao.data.bones[n].matrix_local; bpy.context.view_layer.update()


def merge(*c):
    d = {}
    for x in c: d.update(x)
    return d


if REN: POSES = {"high": clip("highKick", 0.24), "knee": clip("knee", 0.2), "upper": merge(clip("uppercut", 0.15), clip("uppercutLegs", 0.15)), "tuck": clip("flyTuck", 0.4)}


def shot(path, img):
    sc = bpy.context.scene
    if not sc.camera:
        c = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(c); sc.camera = c; c.data.type = "ORTHO"; c.data.ortho_scale = 8.2
        for r, e in (((0.9, 0, 0.3), 3.0), ((0.6, 0, -2.4), 1.2)):
            l = bpy.data.objects.new("L", bpy.data.lights.new("L", "SUN")); l.data.energy = e; l.rotation_euler = r; sc.collection.objects.link(l)
        sc.world = bpy.data.worlds.new("W"); sc.world.use_nodes = True; next(x for x in sc.world.node_tree.nodes if x.type == "BACKGROUND").inputs[0].default_value = (0.25, 0.75, 0.95, 1)
        sc.render.engine = "CYCLES"; sc.cycles.samples = 16; sc.cycles.device = "CPU"; sc.render.threads_mode = "FIXED"; sc.render.threads = 4; sc.render.resolution_x = 520; sc.render.resolution_y = 560; sc.view_settings.view_transform = "Standard"
    a = 0.35; d = Vector((math.sin(a), -math.cos(a), 0)); sc.camera.location = Vector((0, 0, 3.1)) + d * 20; sc.camera.rotation_euler = (math.pi / 2, 0, a); sc.render.filepath = path; bpy.ops.render.render(write_still=True)


if A[1] == "2": POSES = {k: POSES[k] for k in ("high", "upper")}
os.makedirs(OUT, exist_ok=True)
for gid in IDS:
    bpy.ops.wm.open_mainfile(filepath=F + gid + "_low.blend")
    objs = [o for o in bpy.data.objects if o.type == "MESH" and o.name in IX]; ao = next(o for o in bpy.data.objects if o.type == "ARMATURE"); assert len(objs) == 15
    if REN:
        im = bpy.data.images.load(F + gid + "_hero_1024.png")
        for m in {m for o in objs for m in o.data.materials}:
            for t in m.node_tree.nodes:
                if t.type == "TEX_IMAGE": t.image = im
        for k, P in POSES.items():
            if A[1] == "1": pose(ao, P); shot(OUT + "/" + gid + "_" + k + "_a.png", im)
        pose(ao, {})
    W, st = weights(objs); apply(objs, W)
    if REN:
        for k, P in POSES.items(): pose(ao, P); shot(OUT + "/" + gid + "_" + k + "_b.png", im)
        pose(ao, {})
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    ao.select_set(True)
    bpy.ops.export_scene.fbx(filepath=OUT + "/" + gid + "_r15_skin.fbx", use_selection=True, path_mode="STRIP", embed_textures=False, bake_anim=False, add_leaf_bones=False, axis_forward="-Z", axis_up="Y",
                             apply_scale_options="FBX_SCALE_ALL", object_types={"MESH", "ARMATURE"}, use_armature_deform_only=True, armature_nodetype="NULL", primary_bone_axis="Y", secondary_bone_axis="X")
    json.dump(st, open(OUT + "/" + gid + "_w.json", "w")); print("RW", gid, st, flush=True)
