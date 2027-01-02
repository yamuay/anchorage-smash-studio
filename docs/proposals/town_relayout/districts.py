"""TOWN-RELAYOUT: 前からある地区を、地図どおりの場所へ地区ごと動かす案（配置図だけ・ゲームはまだ変えない）。
オーナー 2026-12-10「都市高速や既存の街並みの配置も見直してすべてのランドマークを再配置してください。」
- 距離と方角は TOWN-LM100 と同じ案C（project.py の compact）。ジム・扉の前の広場・港（魚市場）は動かさない。
- 地区の中の並び（建物どうしの場所）はそのまま、地区ごとに (dx, dz) だけ動かす（回さない）。
- 動かす量: 地区の名所の「地図どおりの場所 − 今の場所」に近く、ほかの地区・ジムと重ならない所を 4 studs きざみでさがす（近い地区から順に）。
使い方: python3 districts.py   → districts.json と map_districts.png
"""
import json, math, os, re, sys, warnings
warnings.filterwarnings("ignore")
import logging
logging.getLogger("matplotlib.font_manager").setLevel(logging.ERROR)
sys.stdout.reconfigure(encoding="utf-8")  # Windows の CI（cp1252）でも日本語を出せるように
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "town_lm100"))
import project as P
import landmarks100 as L
import warp as W
import coast as C

MODE = "compact"
STEP, MAXR, GAP = 4.0, 320.0, 8.0
LL = {i: (la, lo) for i, n, a, la, lo, s in L.L}
NAME = {i: n for i, n, a, la, lo, s in L.L}
LAND = (-285, 340, 0, 292)  # Town13Layout.LAND（動かす前の陸）
# 動かさない所（ジムの建物とホールの下の岸壁）
GYM = [(-100, 100, -140, 0), (-103, 18, -82, 0)]
# 天神・博多・大濠（那珂川・橋・大通り・山笠のコース・都市高速の環状線と電車がまたぐ街のまん中）は動かさない。
# 地図との差は 30〜50 studs（約 0.4 km）で、動かすと川・橋・道・高架がさかいで切れるため。
# KEEP = 動かさない陸（動かす前の座標）。これより外の、どの地区にも入らない陸（空き地）は作らない（海にする）
KEEP = [
    (-239, 182.5, 0, 163),  # 博多・中洲・那珂川・扉の前の広場と港・天神・大濠の池・広場の前の道と都市高速の西の辺
    (-239, -71.5, 163, 180),  # 博多駅のうしろの空港の滑走路（〜z 180）
    (-90, -82, 180, 256),  # MALL-MOVE-SE-001: モールへの歩道（南の道から都市高速の下をくぐる・柱 x −92.75・−78.75 の間）
    (-111, -90, 251, 256),  # MALL-MOVE-SE-001: 歩道のはしから東へ（太宰府への道の口。モールの広場を道が横切らないように）
    (-103, -66, 256, 334),  # ショッピングモール（TOWN-MALL-001・MALL-MOVE-SE-001 で南へ 92・西へ 8 動かした。太宰府〔x 〜−112〕と 8 あける）
    (182.5, 285, 157, 205),  # 大濠の南（美術館・友泉亭・南の道ぞいの家）
    (160, 182.5, 163, 205),
]
# 地区: key・名前・part = どの地区の物かを決める四角（動かす前）・body = 物がある所・名所。part の陸（LAND と重なる所）をそのまま持って動く
D = [
    ("momochi", "百道", [(182.5, 285, -11, 157)], [(182.5, 285, -11, 157)], ["lm_tower", "lm_dome", "lm_ezo", "lm_citymuseum", "lm_beach"]),
]
OUTER = [  # 市の外（part・body・地図の目安の場所の名前）
    # 太宰府は z 165 から（大濠公園ふうの線の駅のホーム〔高架 z 159.3・外がわのへり 〜z 164.4〕が太宰府の側に入って、のびないように。PC 確認 2026-12-10）
    ("dazaifu", "太宰府と宝満山", [(-46.5, 160, 165, 292)], [(-46, 160, 165, 284)], "dazaifu"),
    ("kasuga", "春日神社", [(-72, -46.5, 163, 292)], [(-72, -46.5, 163, 268)], "kasuga"),
    # 糸島: 二見ヶ浦（鳥居 x 300）と芥屋の大門（岬 x 312.5〜339.5・z −9.5〜20）は z 0 のあたりで横にならぶので、x 312 で分ける（Codex PR #322 P2）
    ("futami", "二見ヶ浦", [(285, 312, -11, 120)], [(285, 312, -11, 40)], "itoshima_futami"),
    ("keya", "芥屋の大門", [(312, 340, -11, 120)], [(312, 340, -11, 40)], "itoshima_keya"),
    ("shiraito", "白糸の滝", [(285, 340, 120, 292)], [(285, 340, 160, 220)], "itoshima_shiraito"),
    ("munakata", "宗像大社", [(-285, -239, 100, 292)], [(-285, -239, 150, 292)], "munakata"),
    ("miyajidake", "宮地嶽神社", [(-285, -239, -11, 100)], [(-285, -239, -11, 60)], "miyajidake"),
]

# 空き地へらし（2026-12-10 の残り・オーナー「プレースが広すぎるので空き地を限りなく減らして」）:
# 市の外の地区（OUTER）の陸を、物がある所だけにする。occupancy.json = Studio の Play 中に、地区ごとの見える部品の外わくを
# 4 studs のますに落とした表（docs/proposals/town_relayout/occupancy.json・草や砂の大きな平らな板はのぞく）。
# 1 ます広げて（物のまわりに歩ける所）、かこまれた穴をうめ、つながっていれば行ごとの帯を重ねた四角にする。つながらなければ外わく 1 枚。
# 動かす量 (dx, dz) は前と同じ（重なりは part の陸ぜんぶで調べる）ので、陸だけが小さくなる。百道は浜が板だけで切れるので、今のまま。
OCC = json.load(open(os.path.join(HERE, "occupancy.json"), encoding="utf-8"))
TRIM = {k for k, *_ in OUTER}

def trimmed_land(key, part):
    full = land_of(part)
    o = OCC["districts"].get(key)
    if key not in TRIM or not o:
        return full
    c, x0, z0, rows = OCC["cell"], o["x0"], o["z0"], o["rows"]
    nz, nx = len(rows), len(rows[0])
    on = [[rows[j][i] == "1" for i in range(nx)] for j in range(nz)]
    grow = [[any(on[jj][ii] for jj in range(max(0, j - 1), min(nz, j + 2)) for ii in range(max(0, i - 1), min(nx, i + 2))) for i in range(nx)] for j in range(nz)]
    # 外から届かない空き（かこまれた穴）をうめる
    out = [[False] * nx for _ in range(nz)]
    st = [(j, i) for j in range(nz) for i in range(nx) if (j in (0, nz - 1) or i in (0, nx - 1)) and not grow[j][i]]
    for j, i in st:
        out[j][i] = True
    while st:
        j, i = st.pop()
        for jj, ii in ((j + 1, i), (j - 1, i), (j, i + 1), (j, i - 1)):
            if 0 <= jj < nz and 0 <= ii < nx and not grow[jj][ii] and not out[jj][ii]:
                out[jj][ii] = True
                st.append((jj, ii))
    fill = [[not out[j][i] for i in range(nx)] for j in range(nz)]
    cells = [(j, i) for j in range(nz) for i in range(nx) if fill[j][i]]
    if not cells:
        return full
    seen, st = {cells[0]}, [cells[0]]
    while st:
        j, i = st.pop()
        for q in ((j + 1, i), (j - 1, i), (j, i + 1), (j, i - 1)):
            if q not in seen and 0 <= q[0] < nz and 0 <= q[1] < nx and fill[q[0]][q[1]]:
                seen.add(q)
                st.append(q)
    def rect(i0, i1, j0, j1):
        return (x0 + i0 * c, x0 + i1 * c, z0 + j0 * c, z0 + j1 * c)
    if len(seen) != len(cells):
        js = [j for j, _ in cells]; is_ = [i for _, i in cells]
        boxes = [rect(min(is_), max(is_) + 1, min(js), max(js) + 1)]
    else:
        boxes, cur = [], {}  # 行ごとの帯（左右の切れめ）を、同じ帯が続く行どうし重ねる
        for j in range(nz + 1):
            spans = set()
            if j < nz:
                i = 0
                while i < nx:
                    if fill[j][i]:
                        k = i
                        while k < nx and fill[j][k]:
                            k += 1
                        spans.add((i, k)); i = k
                    else:
                        i += 1
            for sp in list(cur):
                if sp not in spans:
                    boxes.append(rect(sp[0], sp[1], cur.pop(sp), j))
            for sp in spans:
                cur.setdefault(sp, j)
    res = []
    for b in boxes:
        for f in full:
            q = clip(b, f)
            if q:
                res.append(tuple(round(v, 1) for v in q))
    return sorted(res, key=lambda r: (r[2], r[0]))

def proj(la, lo):
    return P.game(la, lo, MODE)[2:4]

def over(a, b, g=0.0):
    return a[0] < b[1] + g and b[0] < a[1] + g and a[2] < b[3] + g and b[2] < a[3] + g

def moved(rects, dx, dz):
    return [(r[0] + dx, r[1] + dx, r[2] + dz, r[3] + dz) for r in rects]

def clip(r, c):
    q = (max(r[0], c[0]), min(r[1], c[1]), max(r[2], c[2]), min(r[3], c[3]))
    return q if q[0] < q[1] and q[2] < q[3] else None

def land_of(part, shore=False):
    """地区が持って動く陸（part と今の陸の重なり）。shore = true なら、重なりを調べるため浜の前の浅い海（z −11 まで）も入れる"""
    out = []
    for r in part:
        q = clip(r, (LAND[0], LAND[1], min(r[2], LAND[2]) if shore else LAND[2], LAND[3]))
        if q:
            out.append(q)
    return out

# 決めた動かす量（地区の key → (dx, dz)）。さがさずにこの量で置く（ほかと重なれば止める）
# MALL-MOVE-SE-001（Ryota 2026-12-12「モールごと南東へ移動させて」）: モールを南へ動かしたので、春日神社はモールのうしろ（さらに南）へ。
# 本物も 博多駅 → ららぽーと（約 2.3 km）→ 春日（さらに南）の並び。x は前と同じ（−31）なので、太宰府とも重ならず、太宰府は前のまま
FIX = {"kasuga": (-31, 179)}

def solve():
    items = []
    for key, name, part, rects, ids in D:
        pairs = [(W.NOW[i], proj(*LL[i])) for i in ids]
        items.append((key, name, part, rects, pairs, ids))
    for key, name, part, rects, ok in OUTER:
        n, la, lo, now = W.OUTER[ok]
        items.append((key, name, part, rects, [(now, proj(la, lo))], [n]))
    # 近い地区から（名所の地図の場所の平均の遠さ）
    items.sort(key=lambda it: sum(math.hypot(*t) for _, t in it[4]) / len(it[4]))
    placed = list(GYM) + list(KEEP)
    out = []
    for key, name, part, rects, pairs, ids in items:
        mx = sum(t[0] - n[0] for n, t in pairs) / len(pairs)
        mz = sum(t[1] - n[1] for n, t in pairs) / len(pairs)
        land = land_of(part, True)
        if key in FIX:
            dx, dz = FIX[key]
            assert not any(over(m, p, GAP) for m in moved(land, dx, dz) for p in placed), key
            err = sum((n[0] + dx - t[0]) ** 2 + (n[1] + dz - t[1]) ** 2 for n, t in pairs) / len(pairs)
            placed += moved(land, dx, dz)
            out.append({"key": key, "name": name, "dx": dx, "dz": dz, "part": part, "rects": rects, "land": trimmed_land(key, part), "err": round(math.sqrt(err), 1), "ids": ids})
            continue
        best = None
        r = 0.0
        while r <= MAXR and best is None:
            k = max(1, int(2 * math.pi * r / STEP)) if r else 1
            for j in range(k):
                a = 2 * math.pi * j / k
                dx, dz = round(mx + r * math.cos(a)), round(mz + r * math.sin(a))
                mr = moved(land, dx, dz)
                if any(over(m, p, GAP) for m in mr for p in placed):
                    continue
                err = sum((n[0] + dx - t[0]) ** 2 + (n[1] + dz - t[1]) ** 2 for n, t in pairs) / len(pairs)
                if best is None or err < best[0]:
                    best = (err, dx, dz)
            r += STEP
        assert best, key
        err, dx, dz = best
        placed += moved(land, dx, dz)
        out.append({"key": key, "name": name, "dx": dx, "dz": dz, "part": part, "rects": rects, "land": trimmed_land(key, part), "err": round(math.sqrt(err), 1), "ids": ids})
    return out

def draw(res, path):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    from matplotlib.patches import Rectangle, Polygon
    plt.rcParams["font.family"] = ["Noto Sans CJK JP", "WenQuanYi Zen Hei", "IPAGothic", "Yu Gothic", "sans-serif"]
    fig, ax = plt.subplots(figsize=(13, 13))
    ax.set_facecolor("#cfe6f3")
    for poly in (C.COAST, C.ISLAND, C.SHIKA, C.NOKO, C.GENKAI):
        pts = [proj(la, lo) for la, lo in poly]
        if poly is C.COAST:  # 海岸線は線だけ（目安・±300 m）
            ax.plot([p[0] for p in pts], [p[1] for p in pts], "-", color="#8a6d3b", lw=2, zorder=1, label="本物の海岸線（目安）")
        else:
            ax.add_patch(Polygon([(x, z) for x, z in pts], closed=True, fc="#efe7d2", ec="#8a6d3b", lw=1, zorder=1))
    for r in GYM[:1]:
        ax.add_patch(Rectangle((r[0], r[2]), r[1] - r[0], r[3] - r[2], fc="#888", ec="k", alpha=0.6, zorder=3))
    for r in KEEP:
        ax.add_patch(Rectangle((r[0], r[2]), r[1] - r[0], r[3] - r[2], fc="#e9e2cf", ec="#8a6d3b", alpha=0.9, zorder=3))
    ax.text(-60, 100, "動かさない街\n（博多・天神・大濠）", ha="center", fontsize=10, zorder=6)
    ax.text(0, -70, "ジム", ha="center", fontsize=10, zorder=6)
    cols = ["#e8590c", "#1971c2", "#2f9e44", "#9c36b5", "#c2255c", "#0c8599", "#5c940d", "#e67700", "#364fc7", "#a61e4d", "#087f5b", "#862e9c"]
    for k, d in enumerate(res):
        c = cols[k % len(cols)]
        for r in d["land"]:
            ax.add_patch(Rectangle((r[0], r[2]), r[1] - r[0], r[3] - r[2], fc="none", ec=c, ls=":", lw=0.8, zorder=2))
        for r in d["land"]:
            m = moved([r], d["dx"], d["dz"])[0]
            ax.add_patch(Rectangle((m[0], m[2]), m[1] - m[0], m[3] - m[2], fc=c, ec=c, alpha=0.35, zorder=4))
        m = moved(d["land"][:1], d["dx"], d["dz"])[0]
        ax.text((m[0] + m[1]) / 2, (m[2] + m[3]) / 2, "%s\n(%+d, %+d)" % (d["name"], d["dx"], d["dz"]), ha="center", va="center", fontsize=9, zorder=7)
    # 新しい名所の地図どおりの場所（点）
    for i, n, a, la, lo, st in L.L:
        if st == "new":
            x, z = proj(la, lo)
            ax.plot(x, z, "o", ms=3, color="#333", zorder=5)
    ax.set_xlim(-480, 520); ax.set_ylim(520, -480)  # 上 = 扉のうしろ（海）にならないよう、z を下向きに
    ax.set_aspect("equal"); ax.grid(alpha=0.3); ax.legend(loc="lower right")
    ax.set_title("前からある地区を地図どおりへ（点線 = 今・色 = 動かした所・黒い点 = 新しい名所の地図どおりの場所）\n上 = 扉のうしろ（博多湾）・下 = 扉の前", fontsize=11)
    fig.savefig(path, dpi=110, bbox_inches="tight")

OUT = os.path.join(HERE, "..", "..", "..", "src", "shared", "Town13Districts.json")

def expanded_land():
    """EXPAND-AREAS-001: 拡張エリアの陸と、今までの陸へつなぐ道（動かしたあとの座標）。
    solve() のあとで足すので、前からある地区の動かす量は変わらない。"""
    layout = os.path.join(HERE, "..", "..", "..", "src", "shared", "Town13Layout.luau")
    t = open(layout, encoding="utf-8").read()
    out = []
    for key in ("kasugaCity", "nakagawaCity", "itoshimaCity", "kasuyaDistrict"):
        pattern = r"(?m)^\s*" + key + r" = \{ owner = .EXPAND-AREAS-001., rect = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+) \} \}"
        m = re.search(pattern, t)
        assert m, key
        out.append(tuple(float(v) if "." in v else int(v) for v in m.groups()))
    out += [
        (-77.5, -50, 396, 404),     # 春日神社 → 那珂川市
        (150, 179.4, 386, 394),     # 春日市 → 背振山の台
        (334.6, 350, 245, 253),     # 油山の牧場の台 → 糸島市
        (-260, -239, 21, 27),       # 糟屋郡 → 街のまん中（都市高速の柱 z 18.41 と十日恵比須神社の台の間）
    ]
    return out


def game_json(res):
    rows = [{"key": d["key"], "name": d["name"], "dx": d["dx"], "dz": d["dz"], "part": d["part"], "body": d["rects"], "land": d["land"]} for d in res]
    out = {"_comment": "TOWN-RELAYOUT（docs/proposals/town_relayout/districts.py が作る・手で直さない）。前からある地区を地区ごと (dx, dz) だけ動かす。"
                       "part = 今の街の座標で、その地区の物かを決める四角（先に書いた地区が先）。どの part にも入らない所（ジム・扉の前の広場・港）は動かさない。"
                       "body = 物がある所（動かす前）。land = その地区が持って動く陸（動かす前）。keep = 動かさない陸（動かす前。これと地区の land のほかの陸は作らない）。"
                       "expanded = keep の中の拡張エリアの陸（EXPAND-AREAS-001）。", "keep": KEEP + expanded_land(), "expanded": expanded_land(), "districts": rows}
    return json.dumps(out, ensure_ascii=False, indent=1) + "\n"

if __name__ == "__main__":
    res = solve()
    text = game_json(res)
    if "--check" in sys.argv:
        same = os.path.exists(OUT) and open(OUT, encoding="utf-8").read() == text
        print("同じ" if same else "ちがう（python docs/proposals/town_relayout/districts.py で書き直す）")
        sys.exit(0 if same else 1)
    open(OUT, "w", encoding="utf-8").write(text)
    for d in res:
        print("%-10s %-10s d=(%+4d, %+4d) ずれ %.1f" % (d["key"], d["name"], d["dx"], d["dz"], d["err"]))
    json.dump(res, open(os.path.join(HERE, "districts.json"), "w"), ensure_ascii=False, indent=1)
    draw(res, os.path.join(HERE, "map_districts.png"))
