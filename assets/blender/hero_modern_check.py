"""HERO-MODERN-001: 作った形が、地図の輪郭からどれだけ出るか・道路と、残すとなりの建物にかぶらないかを、上から見た面積で調べる。
使い方: python hero_modern_check.py（assets/meshes/hero_modern の FBX を直接読む。numpy と shapely がいる）
canal_footprint.json にはとなりの建物が入っていないので、運河のまちは「となり」を調べていない（資料なし と出る）。
"""
import importlib.util, json, os, sys
import numpy as np
from shapely.geometry import Polygon
from shapely.ops import unary_union
D, S = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'design', 'hero_modern'), 3.64
MAP = {'station': 'hakata_station', 'one': 'tenjin_one', 'kego_g': 'kego', 'shipgarden_g': 'shipgarden', 'canal_g': 'canal'}
TABLE = json.load(open(os.path.join(D, '..', '..', 'meshes', 'hero_modern', 'hero_modern_assets.json'), encoding='utf-8'))['kits']
spec = importlib.util.spec_from_file_location('check_hero_modern', os.path.join(D, '..', '..', '..', 'scripts', 'check-hero-modern.py')); FBX = importlib.util.module_from_spec(spec); spec.loader.exec_module(FBX)
def shipped(name):  # 上げた FBX を上から見た面（m）。たての面だけのぞく
    out = []
    with open(os.path.join(D, '..', '..', 'meshes', 'hero_modern', name + '.fbx'), 'rb') as f: data = f.read()
    for _, v, index in FBX.fbx_meshes(data).values():
        p, one = np.array(v).reshape(-1, 3)[:, :2] * S, []
        for i in index:
            one.append(i if i >= 0 else -i - 1)
            if i < 0:
                q = Polygon(p[one]); one = []
                if q.area > 1e-6: out.append(q.buffer(.001))
    return out
EDGE = .05  # m2。計算のずれだけをゆるす
ring = lambda q: [(x * S, y * S) for x, y in q]
poly = lambda g: Polygon(ring(g['outer']), [ring(h) for h in g['holes']]).buffer(0)
fail = 0
KEYS = ('station', 'one', 'museum', 'kokusai', 'dome', 'ezo', 'seatower', 'marizon', 'shipgarden', 'shipgarden_g', 'canal', 'canal_g', 'kego', 'kego_g')
for key in KEYS:
    d = json.load(open(f'{D}/{MAP.get(key, key)}_footprint.json', encoding='utf-8'))
    al = lambda b: b['aligned'] if 'aligned' in b else [{'outer': b['outline'][0], 'holes': []}]
    own = unary_union([poly(g) for b in d['buildings'].values() for g in al(b)])
    if key == 'one': own = own.buffer(4).buffer(-4)  # 地図の輪郭の細いみぞは、うめて作った
    road = unary_union([poly(g) for g in d['roads_aligned']] if 'roads_aligned' in d else [Polygon(ring(q)).buffer(0) for q in d['roads']])
    kept = [b for b in d['neighbors'].values() if not b.get('removed_now')] if 'neighbors' in d else None  # None = 資料が無い・[] = 残す建物が無い
    near = unary_union([poly(g) for b in kept or [] for g in al(b)])
    parts = shipped(f'hero_{key}')
    foot = unary_union(parts); r, n = foot.intersection(road).area, foot.intersection(near).area if kept else None
    fail += r > EDGE or (n or 0) > EDGE
    print(f"{key:13} 輪郭の外 {foot.difference(own).area:7.1f} m2  道路 {r:5.2f}  となり {'資料なし' if kept is None else '残す建物なし' if not kept else f'{n:5.2f}（{len(kept)} けん）'}")
print('輪郭の資料が無いので調べていない部品:', *[k for k in TABLE if k[5:] not in KEYS])
print('FAIL' if fail else 'OK'); sys.exit(1 if fail else 0)
