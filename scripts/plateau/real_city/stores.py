"""STORE-GYMS-001: 4 つのジムの組み立ての表（DATA/stores.json・地図のデータなので Git に入れない）を作る。assets/studio/real_city/stores.luau が読む。
使い方: python stores.py <blender の作業フォルダ> <出力 stores.json> <stores_ids.json>
stores_ids.json = 上げた部品の番号と、remove（新しい形に入れかえる建物の、地図のデータの番号）。Git に入れない"""
import json, math, sys
W, OUT, IDS = sys.argv[1:4]
HS = 1 / .28
J = lambda p: json.load(open(p, encoding="utf-8"))
kit, plan, ids = J(f"{W}/out/hero_stores_kit.json"), J(f"{W}/stores_plan.json"), J(IDS)
R = lambda v, n=3: round(float(v), n)
DECK, DOOR = 18.0, (-3.2, -18.0)                       # キテラの屋上の床・ジムの扉の前（建物の m・x = 右・y = 奥）
LIFT_LOW, LOW_OUT = (18.785, -29.3), (.768, -.640)     # 1 階の赤い戸（戸のまん中・外向き）
LIFT_HIGH, HIGH_OUT = (12.6, -24.1), (-1.0, 0.0)       # 屋上の小屋の戸
STEP = 3.9 * .28                                       # 戸から、立つ所のまん中まで（m）


def boxes(k):
    """当たりの箱（建物の studs: まん中 x,y,z と 大きさ）"""
    return [[R((a + b) / 2 * HS), R((c + d) / 2 * HS), R(-(e + f) / 2 * HS), R((b - a) * HS), R((d - c) * HS), R((f - e) * HS)] for a, b, c, d, e, f in kit[k]["hits_m"]]


def spot(p, out, yaw):
    """建物の中の点 → { x, z（建物の studs）, yaw（北から右回りの度・外向き）}"""
    return dict(x=R(p[0] * HS), z=R(-p[1] * HS), yaw=R((math.degrees(math.atan2(*out)) - yaw) % 360, 2))


def mesh(name, key):
    m = kit[name]
    return dict(n=name, m=ids[key], c=[R((a + b) / 2, 4) for a, b in zip(m["min_studs"], m["max_studs"])], s=[R(b - a, 4) for a, b in zip(m["min_studs"], m["max_studs"])])


out = dict(img=ids["images"], remove=ids["remove"], heroes=[], areas=[])
for k, brk in (("kitera", False), ("hakata", True)):
    (x, y), a = plan[k]["origin"], plan[k]["yaw"]
    out["heroes"].append(dict(mesh("hero_" + k, k), x=R((x + 400) * HS), z=R(-(y + 400) * HS), a=a, box=boxes("hero_" + k), brk=brk))
a = plan["kitera"]["yaw"]
at = lambda p, o, d: (p[0] + o[0] * d, p[1] + o[1] * d)
out["gym"] = dict(deck=R(DECK * HS), door=spot(DOOR, (0, -1), a), street=spot(at(LIFT_LOW, LOW_OUT, 5.0), LOW_OUT, a),
                  low=spot(at(LIFT_LOW, LOW_OUT, STEP), LOW_OUT, a), high=spot(at(LIFT_HIGH, HIGH_OUT, STEP), HIGH_OUT, a))
(x, y) = plan["hakata"]["origin"]
out["label"] = dict(id="lm_anc_hakata", hero="hero_hakata", x=x, y=y, r=35.0)  # m（RealLandmarks と同じ形）
UP = dict(car=.05, walk=.09, mark=.13)                 # 道の面: 地面の板からの高さ（studs・ちらつき防止）
for k in ("ohashi", "arae"):
    d = J(f"{W}/out/store_area_{k}.json")
    P = []
    for q in d["near"]:
        b = [[R(x_ * HS), R(q["h"] / 2 * HS), R(-y_ * HS), R(l * HS), R(q["h"] * HS), R(w * HS), R(ang, 2)] for x_, y_, l, w, ang in q["box"]]
        P.append(dict(n=q["n"], c=q["c"], s=q["s"], k="b", box=b, brk=not q["safe"]))
    P += [dict(n=q["n"], c=q["c"], s=q["s"], k="ring") for q in d["ring"]]
    P += [dict(n=q["n"], c=q["c"], s=q["s"], k=q["kind"], up=UP[q["kind"]]) for q in d["ground"]]
    out["areas"].append(dict(id=k, m=ids["area_" + k], half=R(d["half"] * HS), far=R(d["far"] * HS), front=[R(d["front"][0] * HS), R(-d["front"][1] * HS)],
                             radius=90, label=12, yaw=d["yaw"], hero=dict(mesh("hero_" + k, k), box=boxes("hero_" + k)), parts=P))
s = json.dumps(out, separators=(",", ":"))
open(OUT, "w", encoding="utf-8", newline="\n").write(s)
print(len(s), {q["id"]: (len(q["parts"]), sum(len(p.get("box", [])) for p in q["parts"])) for q in out["areas"]}, out["gym"], out["label"])
