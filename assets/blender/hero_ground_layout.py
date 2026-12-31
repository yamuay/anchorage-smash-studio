"""神社の境内と、船の庭の地面の平面: 地図の道・水・となりの建物をよけた、置ける所だけの形を grounds.json に m で書く"""
import json, math, sys
import numpy as np
from shapely.geometry import Polygon, Point, box
from shapely.ops import unary_union
from shapely import affinity as af
import hero_plan_layout as PL
from hero_plan_layout import load, tris, edges, tidy, big, S, D
TILES = sys.argv[1]  # 街の地面のメッシュ geo_<i>_<j>.json のフォルダ（PLATEAU の街を作る道具の出力。大きいのでリポジトリには入れない）
G = {f'{k}_{i}{j}': m for i in (6, 7) for j in (1, 2) for k, m in json.load(open(f'{TILES}/geo_{i}_{j}.json', encoding='utf-8')).items()}
def layer(pre, ox, oy, yaw, R=70):
    out, zs = [], []
    for k, m in G.items():
        if not k.startswith(pre): continue
        v = np.array(m['v']).reshape(-1, 3) * .01 * .28 + (-400, 0, 400); t = np.array(m['t']).reshape(-1, 3); t = t if t.min() == 0 else t - 1; c = v[t].mean(1)
        for i in np.where((abs(c[:, 0] - ox) < R + 60) & (abs(-c[:, 2] - oy) < R + 60))[0]:
            p = Polygon([(q[0] - ox, -q[2] - oy) for q in v[t[i]]])
            if p.area > .05: out.append(p.buffer(.01)); zs += [(q[0] - ox, -q[2] - oy, q[1]) for q in v[t[i]]]
    return af.rotate(unary_union(out), -yaw, origin=(0, 0)), zs
if __name__ == '__main__':
    out = {}
    for n, cx, cy, w, h in (('kego', 0, -6, 40, 44), ('shipgarden', 0, 0, 66, 46)):
        d = json.load(open(f'{D}/{n}_footprint.json', encoding='utf-8')); ox, oy = d['origin_m']; yaw = d['yaw_deg']
        L = {k: layer(k, ox, oy, yaw) for k in ('water', 'road', 'walk', 'block')}
        nb = unary_union([Polygon([(x * S, y * S) for x, y in g['outer']]) for b in d['neighbors'].values() if not b['removed_now'] for g in b['aligned']] or [Point(999, 999)])
        nb_old = unary_union([Polygon([(x * S, y * S) for x, y in g['outer']]) for b in d['neighbors'].values() if b['removed_now'] for g in b['aligned']] or [Point(999, 999)])
        me = unary_union(list(load(n).values())); W = box(cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2)
        free = W.difference(unary_union([L['water'][0].buffer(1.0), L['road'][0].buffer(.3), L['walk'][0].buffer(.2), nb.buffer(1.0)]))
        free = max(free.geoms, key=lambda g: g.area) if hasattr(free, 'geoms') else free; free = big(free.buffer(-1).buffer(1).simplify(.4))
        z = [q[2] for q in L['block'][1] if math.hypot(q[0], q[1]) < 30]; print(n, 'free', round(free.area), [round(q, 1) for q in free.bounds], '地面の高さ', (round(min(z), 2), round(max(z), 2)) if z else None, '建物が入る', free.contains(me), round(me.difference(free).area, 1))
        from scipy.interpolate import griddata
        zz = np.array([(q[0], q[1], q[2]) for q in L['block'][1]]); c, sn = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
        hz = lambda x, y: float(griddata(zz[:, :2], zz[:, 2], (x * c - y * sn, x * sn + y * c), 'linear')); h0 = hz(0, 0)
        x0, y0, x1, y1 = free.bounds; hs = [hz(x, y) - h0 for x in np.arange(x0, x1, 4) for y in np.arange(y0, y1, 4) if free.contains(Point(x, y))]; hs = [h for h in hs if h == h]; print('  中心との地面の差', round(min(hs), 2), round(max(hs), 2))
        if n == 'kego':
            site = big(free.buffer(-.4)); way = box(-2, y0 + .6, 2, -5.2); pod = box(-6.0, -2.9, 6.0, 5.4)
            gate = box(-3.2, y0 - 5, 3.2, y0 + 5); fence = [e for a in [site.exterior.difference(gate)] for g in getattr(a, 'geoms', [a]) for e in zip(g.coords, g.coords[1:])]
            o = dict(site=dict(edges=edges(site, 40), hit=PL.slices(site, 10)), gravel=tris(site.difference(unary_union([way, pod])), 400), way=tris(way.intersection(site), 400), fence=fence, y0=site.bounds[1])
        else:
            land = big(W.difference(unary_union([L['water'][0].buffer(-.6), L['road'][0].buffer(.3), L['walk'][0].buffer(.2)])).buffer(-1).buffer(1)); land = land if land.contains(Point(8, 0)) else free
            land = big(unary_union([land.intersection(box(-60, -60, 60, 24)), me.buffer(2.6, join_style=2)]).difference(unary_union([L['road'][0].buffer(.3), L['walk'][0].buffer(.2)])).buffer(-1).buffer(1).simplify(.5))
            wet = L['water'][0].buffer(1.2); rail = [e for e in edges(big(land.buffer(-.35)), 40) if wet.contains(Point((e[0][0] + e[1][0]) / 2, (e[0][1] + e[1][1]) / 2))]
            sh = PL; beds = big(land.buffer(-2.4)).difference(unary_union([me.buffer(3.6), box(-60, -4.6, 60, -1.2)])); beds = [big(big(g.buffer(-.6, join_style=2).buffer(.6, join_style=2)).simplify(.35)) for g in getattr(beds, 'geoms', [beds]) if g.buffer(-.6).area > 14]
            o = dict(site=dict(edges=edges(land, 40), hit=sh.slices(land, 5)), pave=tris(land.difference(unary_union([b.buffer(-.02) for b in beds] + [me.buffer(-.8)])), 400), rail=rail, beds=[dict(edges=edges(b, 40), tris=tris(b, .56), pts=[[p.x, p.y] for p in [b.buffer(-1.3).exterior.interpolate(t) for t in np.arange(0, b.buffer(-1.3).exterior.length, 6.5)]] if not b.buffer(-1.3).is_empty and b.buffer(-1.3).geom_type == 'Polygon' else []) for b in beds]); free = land; print('  花だん', [round(b.area) for b in beds], 'てすり', len(rail))
        out[n] = o
    json.dump(out, open(f'{D}/grounds.json', 'w'))
