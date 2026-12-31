"""運河のまちの平面: 地図の 3 棟の輪郭（1/13 studs・読むだけ）から、段・水路・遊歩道・当たりの形を m で計算して canal_layout.json に書く"""
import json, math, os
from shapely.geometry import Polygon, LineString, Point, box, MultiPolygon
from shapely.ops import unary_union, nearest_points, linemerge
from shapely import constrained_delaunay_triangles as cdt
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'design', 'hero_modern')
S = 3.64; d = json.load(open(f'{D}/canal_footprint.json', encoding='utf-8'))
O = {k: Polygon([(x * S, y * S) for x, y in b['outline'][0]]).buffer(0) for k, b in d['buildings'].items()}
roads = unary_union([Polygon([(x * S, y * S) for x, y in r]).buffer(0) for r in d['roads']])
big = lambda g: max(g.geoms, key=lambda q: q.area) if hasattr(g, 'geoms') else g
def tidy(o, e=1.2): return big(o.buffer(-e, join_style=2).simplify(e * .95))
main, slab, moon = (O[k] for k in ('31d9ffc6', '68f7f3c3', '8a245454'))
slit = unary_union([main.buffer(4.6).buffer(-4.6).intersection(box(18.5, -46, 31, -18))])  # 建物の中の細いみぞだけうめる
P = tidy(big(unary_union([main, slit.buffer(.05)]))); C0 = unary_union([slab, moon]).buffer(.3).buffer(-.3)
A, M = tidy(slab), tidy(moon)
Cs = big(C0).simplify(1.5)
print('gap', main.distance(C0), 'area', round(sum(o.area for o in O.values())), round(P.area + A.area + M.area))
N, G, ST = 6, 11.5, 2.8
T = [big(P.difference(Cs.buffer(G + ST * k, quad_segs=2).simplify(1.4)).buffer(-.6, join_style=2).buffer(.6, join_style=2)) for k in range(N)]
T = [big(t.intersection(P)) for t in T]
print('tiers', [round(t.area) for t in T], [len(t.exterior.coords) for t in T])
hotel = tidy(big(T[-1].intersection(box(-200, 104, 200, 400))), 2.5)
hull = unary_union([P, A, M]).buffer(15).buffer(-15)
solid = unary_union([T[0], A, M])
W = Cs.buffer(8.2, quad_segs=3).difference(Cs.buffer(3.2, quad_segs=3)).intersection(box(-58, -200, 200, 200)).difference(T[0].buffer(1.2))
W = big(W.buffer(-.4).buffer(.4)).simplify(.4)
R = hull.union(Cs.buffer(10).intersection(box(-60, -60, 10, 105))).difference(roads.buffer(.5)).difference(solid.buffer(-.4)).difference(W)
R = [q for q in (R.geoms if hasattr(R, 'geoms') else [R]) if q.area > 25 and q.distance(W) < 1]
print('water', W.area, W.bounds, 'walk', [round(q.area) for q in R])
def edges(poly):
    c = list(poly.exterior.coords); c = c if poly.exterior.is_ccw else c[::-1]; return list(zip(c, c[1:]))
def split(es, m=16.0):
    out = []
    for a, b in es:
        L = math.dist(a, b); n = max(1, round(L / m))
        if L > .4: out += [[[a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n], [a[0] + (b[0] - a[0]) * (i + 1) / n, a[1] + (b[1] - a[1]) * (i + 1) / n]] for i in range(n)]
    return out
def lines(poly, cut):
    """poly のふちのうち cut に重ならない所（向きは反時計まわりのまま）"""
    out = []
    for a, b in edges(poly):
        g = LineString([a, b]).difference(cut)
        for s in (g.geoms if hasattr(g, 'geoms') else [g]):
            if s.length > .5:
                q = list(s.coords); q = q if (q[-1][0] - q[0][0]) * (b[0] - a[0]) + (q[-1][1] - q[0][1]) * (b[1] - a[1]) > 0 else q[::-1]; out.append((q[0], q[-1]))
    return out
def tris(poly, strip=400.0):
    """屋根・床: y の帯ごとに切って三角形に（画像の帯を 1 本ずつ貼る）"""
    x0, y0, x1, y1 = poly.bounds; n = max(1, math.ceil((y1 - y0) / strip)); h = (y1 - y0) / n; out = []
    for i in range(n):
        for g in cdt(poly.intersection(box(x0 - 1, y0 + h * i, x1 + 1, y0 + h * (i + 1))).buffer(0)).geoms:
            if g.area > .05: out.append([[p[0], p[1], (p[1] - y0 - h * i) / h] for p in g.exterior.coords[:3]])
    return out
top = T[-1].boundary.buffer(.06)
outer = [e for e in edges(T[-1]) if LineString(e).distance(P.boundary) < .05 and LineString(e).interpolate(.5, True).distance(P.boundary) < .05]
inner_top = [e for e in edges(T[-1]) if e not in outer]
def slices(poly, h):
    x0, y0, x1, y1 = poly.bounds; n = max(1, round((y1 - y0) / h)); q = (y1 - y0) / n; out = []
    for i in range(n):
        a, b = y0 + q * i, y0 + q * (i + 1); g = poly.intersection(LineString([(x0 - 1, (a + b) / 2), (x1 + 1, (a + b) / 2)]))
        for s in (g.geoms if hasattr(g, 'geoms') else [g]):
            if s.length > 1.5: out.append([s.bounds[0], s.bounds[2], a, b])
    return out
def bridge(y, k):
    m = min((Point(p) for p in M.exterior.coords), key=lambda p: abs(p.y - y) + (100 if p.x < -45 else 0)); q = nearest_points(m, T[k])[1]; return [[m.x, m.y], [q.x, q.y]]
L = dict(n=N, outer=split(outer), tiers=[split(lines(T[k], top)) for k in range(N - 1)] + [split(inner_top)],
  terrace=[tris(big(T[k]).difference(T[k + 1]).buffer(-.02).buffer(.02), 400) if False else [t for g in (lambda u: (u.geoms if hasattr(u, 'geoms') else [u]))(T[k].difference(T[k + 1])) if g.area > 2 for t in tris(g, 400)] for k in range(N - 1)],
  roof=tris(T[-1].difference(hotel)), hotel=split(edges(hotel), 15), hotel_roof=tris(hotel),
  slab=[e for e in split(edges(A), 18) if LineString(e).interpolate(.5, True).distance(M) > 2.5], slab_hi=[e for e in split(edges(A), 18) if LineString(e).interpolate(.5, True).distance(M) <= 2.5], slab_roof=tris(A),
  moon=[e for e in split(edges(M), 14) if LineString(e).interpolate(.5, True).distance(A) > 2.5], moon_roof=tris(M),
  walk=[t for q in R for t in tris(q, 400)], walk_edge=[e for q in R for r in [q.exterior] + list(q.interiors) for e in (list(zip(r.coords, r.coords[1:])))if LineString(e).interpolate(.5, True).distance(W) < .2],
  water=[t[:3] for t in tris(W, 400)], water_box=list(W.buffer(.5).bounds), bridges=[bridge(34, 1), bridge(-12, 1)],
  hit=dict(low=slices(T[0], 10), up=slices(T[3], 18), hotel=slices(hotel, 20), slab=slices(A, 43), moon=slices(M, 11)))
for a in ('outer', 'hotel', 'slab', 'slab_hi', 'moon', 'roof', 'walk'): print(a, len(L[a]))
print('tiers', [len(t) for t in L['tiers']], 'terr', [len(t) for t in L['terrace']], 'hits', {k: len(v) for k, v in L['hit'].items()}, L['bridges'], L['water_box'])
wb = box(*L['water_box']); print('水の板が道路にかかる', wb.intersection(roads).area, '外に見える', wb.difference(unary_union([solid, *R, W])).area)
print('輪郭の外', unary_union([T[0], A, M]).difference(unary_union(list(O.values()) + [slit])).area, '道路', unary_union([solid, *R]).intersection(roads).area)
json.dump(L, open(f'{D}/canal_layout.json', 'w'))
