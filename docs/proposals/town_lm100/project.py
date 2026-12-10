import math, json, sys
import landmarks100 as m
PHI = 150.0  # 扉の正面の方角（北から時計まわり）。オーナーの見え方（左=市場・博多、正面=天神、奥=太宰府、右=大濠・百道）に合わせる
NEAR_KM, NEAR_K, FAR_K = 1.5, 95.0, 160.0
COMPACT_K = 60.0  # 案C（コンパクト・オーナー 2026-12-10「全体的にプレースをコンパクトに」）: 1.5 km より先を √ で強く縮める
def en(lat, lon):
    la0, lo0 = m.GYM
    return ((lon-lo0)*111.32*math.cos(math.radians(la0)), (lat-la0)*110.57)
def radius(d, mode):
    if mode == "linear": return NEAR_K*d
    if mode == "compact": return NEAR_K*d if d <= NEAR_KM else NEAR_K*NEAR_KM + COMPACT_K*math.sqrt(d-NEAR_KM)
    return NEAR_K*d if d <= NEAR_KM else NEAR_K*NEAR_KM + FAR_K*math.sqrt(d-NEAR_KM)
def game(lat, lon, mode="sqrt"):
    e, n = en(lat, lon); d = math.hypot(e, n)
    b = math.degrees(math.atan2(e, n)) % 360
    a = math.radians(b - PHI); r = radius(d, mode)
    # 街の座標: x = 扉を出て右が＋・z = 前が＋
    return d, b, r*math.sin(a), r*math.cos(a)
if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) > 1 else "sqrt"
    rows = []
    for (i, nm, ar, la, lo, st) in m.L:
        d, b, x, z = game(la, lo, mode)
        rows.append(dict(id=i, name=nm, area=ar, status=st, km=round(d, 2), bearing=round(b), x=round(x, 1), z=round(z, 1)))
    rows.sort(key=lambda r: r["km"])
    for r in rows: print(f'{r["km"]:6.2f}km {r["bearing"]:4d}° x{r["x"]:8.1f} z{r["z"]:8.1f} {r["status"]:5s} {r["name"]}')
    xs=[r["x"] for r in rows]; zs=[r["z"] for r in rows]
    print("x", min(xs), max(xs), "z", min(zs), max(zs))
    json.dump(rows, open(f"landmarks100_{mode}.json","w"), ensure_ascii=False, indent=1)
