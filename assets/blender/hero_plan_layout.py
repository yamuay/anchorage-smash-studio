"""ドームのとなり・海辺のタワー・マリゾン・船の庭の平面: 地図の輪郭（aligned）を少し内がわに整えて、かべの辺・屋根の三角形・当たりの帯を m で plans.json に書く"""
import json, math, os
from shapely.geometry import Polygon, LineString, box
from shapely.ops import unary_union
from shapely import constrained_delaunay_triangles as cdt
S = 3.64
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'design', 'hero_modern')  # 入力の輪郭（PLATEAU から作った *_footprint.json）と出力
def load(n):
    d = json.load(open(f'{D}/{n}_footprint.json', encoding='utf-8')); return {k: unary_union([Polygon([(x * S, y * S) for x, y in g['outer']]).buffer(0) for g in b['aligned']]) for k, b in d['buildings'].items()}
def roads(n):
    d = json.load(open(f'{D}/{n}_footprint.json', encoding='utf-8')); return unary_union([Polygon([(x * S, y * S) for x, y in g['outer']], [[(x * S, y * S) for x, y in h] for h in g['holes']]).buffer(0) for g in d['roads_aligned']])
big = lambda g: max(g.geoms, key=lambda q: q.area) if hasattr(g, 'geoms') else g
tidy = lambda o, e: big(big(o.buffer(-e, join_style=2)).simplify(e * .95))
def edges(p, m):
    c = list(p.exterior.coords); c = c if p.exterior.is_ccw else c[::-1]; out = []
    for a, b in zip(c, c[1:]):
        L = math.dist(a, b); n = max(1, round(L / m)); f = lambda t: [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]
        if L > .3: out += [[f(i / n), f((i + 1) / n)] for i in range(n)]
    return out
def tris(p, strip=12.0):
    x0, y0, x1, y1 = p.bounds; n = max(1, math.ceil((y1 - y0) / strip)); h = (y1 - y0) / n; out = []
    for i in range(n):
        for g in cdt(p.intersection(box(x0 - 1, y0 + h * i, x1 + 1, y0 + h * (i + 1))).buffer(0)).geoms:
            if g.area > .02: out.append([[q[0], q[1], (q[1] - y0 - h * i) / h] for q in g.exterior.coords[:3]])
    return out
def slices(p, h):
    x0, y0, x1, y1 = p.bounds; n = max(1, round((y1 - y0) / h)); q = (y1 - y0) / n; out = []
    for i in range(n):
        a, b = y0 + q * i, y0 + q * (i + 1); g = p.intersection(LineString([(x0 - 1, (a + b) / 2), (x1 + 1, (a + b) / 2)]))
        out += [[s.bounds[0], s.bounds[2], a, b] for s in (g.geoms if hasattr(g, 'geoms') else [g]) if s.length > .8]
    return out
def pack(p, m=12.0, strip=400.0, h=8.0): return dict(edges=edges(p, m), tris=tris(p, strip), hit=slices(p, h), box=list(p.bounds), area=p.area)
if __name__ == '__main__':
    out = {}
    e = load('ezo')['ezo_west']; e = tidy(big(e.intersection(box(-200, -200, 24, 32))), 1.0); out['ezo'] = pack(e, 12, 400, 9); out['ezo_top'] = pack(tidy(e, 7), 14, .58, 14)
    t = load('seatower'); out['tower'] = pack(tidy(t['47074129'], .5), 99, 99, 5); out['tower_in'] = pack(big(t['47074129'].buffer(-1.6, join_style=2)), 9, 99, 5); out['tower_side'] = pack(tidy(t['8ccba806'].difference(t['47074129'].buffer(.2)), .5), 7.2, 400, 6)
    m = load('marizon'); a = tidy(m['c44a115a'], .7); out['mari'] = pack(a, 9.6, 400, 8); out['mari_up'] = pack(tidy(a, 4), 9.6, 400, 9); out['mari_s'] = pack(tidy(m['2f2d9232'], .4), 9.6, 400, 7)
    out['mari_deck'] = pack(big(unary_union(list(m.values())).buffer(5, join_style=2).simplify(3).difference(roads('marizon').buffer(.4))), 40, 400, 9)
    s = tidy(list(load('shipgarden').values())[0], .4); out['ship'] = pack(s, 7.2, 400, 4); out['ship_up'] = pack(tidy(s, 2.6), 7.2, 400, 4)
    for k, v in out.items(): print(k, round(v['area']), len(v['edges']), len(v['tris']), len(v['hit']), [round(q, 1) for q in v['box']])
    json.dump(out, open(f'{D}/plans.json', 'w'))
