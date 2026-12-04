#!/usr/bin/env python3
"""TOWN-013: 博多の町を駆け巡る舁き山（かきやま）の道すじを作り、確かめる。

書き出すもの: src/shared/TownYamakasaLayout.json（クライアントの TownYamakasa が読む）。
座標は街の座標（TownKit と同じ）: x = ジムの扉を出て右（西）が＋・z = 扉から前（南）が＋・y = 高さ。単位は studs。

コース（1 周・博多のお祭りの神社のまわり）:
  お祭りの神社の東の清道旗（せいどうばた）を回る「櫛田入り」ふうの所 → 鳥居の前（昭和通りの歩道ぞい）を西へ →
  中洲の屋台の横を北へ → アーケード（川端の商店街ふう）の中を走る → 北の通りを東へ → 五重の塔（お寺）の横を南へ → 清道旗へもどる。
  車とバスの走る道（TownTrafficLayout.json）には入らない＝車とぶつからない・止める仕組みもいらない。

確かめること（--check。CI でも走らせる）:
  - JSON が、この台本から作ったものと同じか（手で直していないか）
  - 行列（鼻取り〜後押し・はば 2.9）が、コースのどこでも建物・お社・鳥居の柱・木・自販機・屋台・アーケードの柱・
    飾り山と舁き山の置物・五重の塔とぶつからないか。山（高さ 4.4）がアーケードの屋根（高さ 5）より低いか
  - 車とバスの走る道（PLATEAU の車道・手で作った道の板。車の走らない北の通りはのぞく）に入らないか
  - 先走りの子ども・勢い水の場所・清道旗が、物とぶつからないか。2 つの山が、いつでも十分はなれているか

使い方:
  python scripts/gen-town-yamakasa.py          # JSON を書き出す
  python scripts/gen-town-yamakasa.py --check  # 書き出さずに確かめる（問題があれば 1 で終わる）
外部のライブラリは使わない（CI の Windows ランナーでそのまま動く）。
"""
import importlib.util
import json
import math
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "src/shared/TownYamakasaLayout.json"

_spec = importlib.util.spec_from_file_location("gen_town_traffic", ROOT / "scripts/gen-town-traffic.py")
GT = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(GT)

# ---- コースの設計 -------------------------------------------------------------------------------------------------
# まがり角の点（反時計回り＝上から見て）。r = 角を丸める半径
COURSE = [
    (-70.0, 49.0),    # 鳥居の前の通りから北へ曲がった所（屋台の東・お祭りの神社の飾り山のかつぎ棒の西）
    (-70.0, 59.5),
    (-69.5, 64.0),    # アーケードの入口
    (-69.5, 97.5),    # アーケードの出口
    (-71.5, 104.0),   # 北の通り（車の走らない道の板）
    (-86.0, 104.0),
    (-89.6, 99.0),    # 五重の塔の東を南へ
    (-90.0, 82.0),
    (-88.8, 76.5),    # 2 つの建物の間
    (-88.8, 66.8),
    (-93.5, 64.8),    # お社のうら（東）を回る（木の葉にかからないように少し南へ）
    (-100.6, 62.0),
    (-101.0, 46.5),   # 清道旗の東と、神社の木の東を回って
    (-96.5, 44.8),    # 鳥居の前の通り（昭和通りの歩道ぞい）
    (-74.0, 44.8),
]
FILLET_R = 3.0
FLAG = (-95.6, 55.0)  # 清道旗（せいどうばた）。コースはこのまわりを回る

# 速さ（studs/秒）。本物は 5 km を 30 分ほど（秒速 3 m ほど）。この街の大きさで見て「駆けている」ように少し速く
V_RUN = 3.6
V_TURN = 2.4          # 清道旗のまわり（櫛田入り）はゆっくり、勢いよく回る
SLOW_NEAR_FLAG = 9.0  # 清道旗からこの距離の中は V_TURN
DT = 0.25             # 時刻表のきざみ
COUNT = 2             # 山の数（1 周の中に等間かくで。本物は 5 分おきに次の山が出る）

# 行列の形（山の向き: -Z が前。x = 横・z = 前後）。クライアントの TownYamakasa.luau と同じ数字
RIG = {
    "front": -2.85,   # 表の鼻取りの前のはし（YAMAKASA-SWAP: 舁き棒 4.8・鼻取り z -2.62）
    "back": 3.25,     # 後押しのいちばんうしろ（YAMAKASA-SWAP: 後押し 2 列目 z 3.0・ぬけた人が下がる z 3.1）
    "half": 1.55,     # 外の棒の舁き手の外のはし（YAMAKASA-SWAP: 交代で出入りする人の道すじ x ±1.33 ＋ 体のはば）
    "core": 0.75,     # 山（台の上の飾り）の半分のはば
    "top": 4.4,       # 山のいちばん上
    "span": 1.8,      # 山の向きを決める前後の点（道すじの s ± span）
}
LEAD = {"ahead": 5.6, "wave": 2.0, "half": 0.75}  # 先走りの子ども（招き板）。ahead = 山の前の距離・wave = ふり返って待つときに近づく距離

# 勢い水の場所（コースの s の位置に、コースの左/右へ dist はなれて立つ水係）
WATER = [
    {"s": 0.40, "side": 1, "dist": 2.55},   # 北の通り
    {"s": 0.53, "side": -1, "dist": 2.55},  # 五重の塔の東の道
    {"s": 0.95, "side": 1, "dist": 2.55},   # 鳥居の前の通り
]

# 車の走らない手で作った道の板（ここは行列が通ってよい）: 北の通り
FREE_ROAD = (-86, -50, 100, 108)

# ---- 形の計算 ----------------------------------------------------------------------------------------------------


def closed_fillet(pts, r, step_deg=12):
    """1 周する折れ線の角を、どこも半径 r の円弧で丸める"""
    n = len(pts)
    ext = [pts[-1]] + list(pts) + [pts[0]]
    out = []
    for i in range(1, n + 1):
        seg = GT.fillet([ext[i - 1], ext[i], ext[i + 1]], r, step_deg)
        out += seg[1:-1]
    return [(round(x, 3), round(z, 3)) for x, z in out]


def cumulative(pts):
    seq = list(pts) + [pts[0]]
    cum = [0.0]
    for i in range(1, len(seq)):
        cum.append(cum[-1] + math.hypot(seq[i][0] - seq[i - 1][0], seq[i][1] - seq[i - 1][1]))
    return seq, cum


def point_at(seq, cum, s):
    total = cum[-1]
    s %= total
    lo, hi = 0, len(cum) - 1
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if cum[mid] <= s:
            lo = mid
        else:
            hi = mid
    seg = cum[hi] - cum[lo]
    t = (s - cum[lo]) / seg if seg > 0 else 0
    a, b = seq[lo], seq[hi]
    return a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t


def frame(seq, cum, s, span):
    """クライアントの placeBetween と同じ: 前の点と後ろの点のまん中と向き（前 = 進む向き）"""
    fx, fz = point_at(seq, cum, s + span)
    bx, bz = point_at(seq, cum, s - span)
    cx, cz = (fx + bx) / 2, (fz + bz) / 2
    d = GT.norm(fx - bx, fz - bz)
    return cx, cz, d


def to_world(cx, cz, d, lx, lz):
    """山の向き（-Z が前・+X が右）の点 (lx, lz) → 街の座標。d = 進む向き（街の座標）"""
    # Roblox の CFrame.lookAt の右（+X）は、街の座標では進む向きの右（left_of の反対）
    l = GT.left_of(*d)
    right = (-l[0], -l[1])
    fwd = -lz
    return cx + d[0] * fwd + right[0] * lx, cz + d[1] * fwd + right[1] * lx


def speed_table(seq, cum):
    """1 周の時刻表: 山の位置 s（コースの始めからの距離）を DT ごとに"""
    total = cum[-1]
    fx, fz = FLAG
    s, t, out = 0.0, 0.0, []
    while s < total:
        out.append(round(s, 3))
        x, z = point_at(seq, cum, s)
        v = V_TURN if math.hypot(x - fx, z - fz) < SLOW_NEAR_FLAG else V_RUN
        s += v * DT
        t += DT
    period = len(out) * DT
    return out, round(period, 3)


# ---- ぶつかってはいけない物 ----------------------------------------------------------------------------------------


def extra_obstacles():
    """gen-town-traffic.py の一覧に無い物（式で場所を決めている部品）。[name, x0, x1, z0, z1, y0, y1, solid]"""
    out = []
    cfg = (ROOT / "src/shared/Config.luau").read_text(encoding="utf-8")
    import re

    m = re.search(r'id = "yamakasa".*?kazari = \{ (-?[\d.]+), (-?[\d.]+) \}, kaki = \{ (-?[\d.]+), (-?[\d.]+) \}', cfg)
    if not m:
        raise SystemExit("Config.luau の山笠（kazari・kaki）の場所が読めない")
    kx, kz, ax, az = map(float, m.groups())
    out.append(["event:Kazariyama", kx - 2.7, kx + 2.7, kz - 2.7, kz + 2.7, 0.0, 15.0, True])
    out.append(["event:Kakiyama", ax - 1.7, ax + 1.7, az - 1.7, az + 1.7, 0.0, 5.4, True])
    # 五重の塔（FukuokaAreas.hakata の for。1 段目の体と、屋根）
    for i in range(5):
        half = (5 - 0.6 * i) / 2
        out.append(["pagoda:body%d" % (i + 1), -84 - half, -84 + half, 86 - half, 86 + half, i * 3, i * 3 + 2.2, True])
        out.append(["pagoda:roof%d" % (i + 1), -84 - half - 1.1, -84 + half + 1.1, 86 - half - 1.1, 86 + half + 1.1, i * 3 + 2.2, i * 3 + 2.8, False])
    # アーケードの柱（for z）
    for z in (65, 81, 97):
        for x in (-72.5, -66.5):
            out.append(["arcade:post", x - 0.25, x + 0.25, z - 0.25, z + 0.25, 0.0, 5.0, False])
    # Blender のメッシュ（Hakata_Main_1・build_fukuoka_town.py）だけにある物。大きさは town_hakata.fbx の三角形で測った（2026-11-30）
    # お祭りの神社の飾り山: 台と、東西へのびるかつぎ棒 2 本（高さ 0.9・太さ 0.26）
    out.append(["mesh:KazariDai", -76.6, -73.4, 52.4, 55.6, 0.5, 11.0, False])
    for z in (52.9, 55.1):
        out.append(["mesh:KazariBar", -78.2, -71.8, z - 0.14, z + 0.14, 0.76, 1.04, False])
    # お祭りの神社の木 2 本: 葉の低い所（人の高さ）と、山の飾りの高さの葉
    for name, low_box, high_box in (
        ("mesh:ShrineTree48", (-96.2, -93.65, 47.08, 48.81), (-96.91, -93.03, 46.18, 49.85)),
        ("mesh:ShrineTree60", (-95.24, -94.1, 59.76, 60.3), (-97.18, -92.82, 57.99, 62.15)),
    ):
        out.append([name + ":low", *low_box, 0.0, 1.7, False])
        out.append([name + ":leaf", *high_box, 1.7, 5.1, False])
    # お祭りの神社の鳥居（K.torii・"z" = 柱は x ± 2.5・太さ 0.5）。gen-town-traffic.py は四角で大きめに取っているので、柱と横木に置きかえる
    tx, tz, w, h = -86.0, 47.0, 5.0, 5.0
    for sx in (-w / 2, w / 2):
        out.append(["torii:post", tx + sx - 0.3, tx + sx + 0.3, tz - 0.3, tz + 0.3, 0.0, h, True])
    out.append(["torii:kasagi", tx - w / 2 * 1.35, tx + w / 2 * 1.35, tz - 0.35, tz + 0.35, h * 0.74, h + 0.5, False])
    return out


def all_obstacles():
    drive, obs = GT.town()
    # 地面に敷いただけの板（高さ 0.3 まで）は、上を歩ける＝ぶつからない
    keep = [o for o in obs if o[0] != "torii:FestivalShrine_Torii" and o[6] > 0.3]
    return drive, keep + extra_obstacles()


def rect_hits_box(corners, box, margin):
    """向きのある四角（4 つの角）と、軸にそろった箱（x0, x1, z0, z1）が重なるか（分離軸）"""
    x0, x1, z0, z1 = box[0] - margin, box[1] + margin, box[2] - margin, box[3] + margin
    xs = [c[0] for c in corners]
    zs = [c[1] for c in corners]
    if max(xs) < x0 or min(xs) > x1 or max(zs) < z0 or min(zs) > z1:
        return False
    bc = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
    for i in range(2):
        ax = (corners[i + 1][0] - corners[i][0], corners[i + 1][1] - corners[i][1])
        p1 = [ax[0] * c[0] + ax[1] * c[1] for c in corners]
        p2 = [ax[0] * c[0] + ax[1] * c[1] for c in bc]
        if max(p1) < min(p2) or max(p2) < min(p1):
            return False
    return True


# ---- 作る -----------------------------------------------------------------------------------------------------------


def build():
    pts = closed_fillet(COURSE, FILLET_R)
    seq, cum = cumulative(pts)
    total = cum[-1]
    table, period = speed_table(seq, cum)
    water = []
    for w in WATER:
        s = w["s"] * total
        x, z = point_at(seq, cum, s)
        _, _, d = frame(seq, cum, s, 0.5)
        l = GT.left_of(*d)
        wx, wz = x + l[0] * w["dist"] * w["side"], z + l[1] * w["dist"] * w["side"]
        water.append({"x": round(wx, 2), "z": round(wz, 2), "s": round(s, 2), "face": [round(-l[0] * w["side"], 3), round(-l[1] * w["side"], 3)]})
    return {
        "_comment": "TOWN-013 舁き山の道すじ。scripts/gen-town-yamakasa.py が作る（手で直さない）",
        "course": [[x, z] for x, z in pts],
        "length": round(total, 2),
        "dt": DT,
        "period": period,
        "s": table,
        "count": COUNT,
        "span": RIG["span"],
        "lead": LEAD,
        "flag": list(FLAG),
        "water": water,
    }


def check(data):
    errors = []
    drive, obs = all_obstacles()
    seq, cum = cumulative([tuple(p) for p in data["course"]])
    total = cum[-1]
    span = data["span"]
    low = [o for o in obs if o[5] < 1.7]                      # 人の高さまで（行列のぜんぶ）
    high = [o for o in obs if 1.7 <= o[5] < RIG["top"] + 0.2]  # 山の飾りの高さ（まん中だけ）
    reported = set()

    def report(key, msg):
        if key not in reported:
            reported.add(key)
            errors.append(msg)

    step = 0.4
    n = int(total / step)
    for i in range(n):
        s = i * step
        cx, cz, d = frame(seq, cum, s, span)
        full = [to_world(cx, cz, d, lx, lz) for lx, lz in ((-RIG["half"], RIG["front"]), (RIG["half"], RIG["front"]), (RIG["half"], RIG["back"]), (-RIG["half"], RIG["back"]))]
        core = [to_world(cx, cz, d, lx, lz) for lx, lz in ((-RIG["core"], -RIG["core"]), (RIG["core"], -RIG["core"]), (RIG["core"], RIG["core"]), (-RIG["core"], RIG["core"]))]
        for o in low:
            if rect_hits_box(full, o[1:5], 0.15):
                report(("rig", o[0], tuple(o[1:5])), "行列が %s %s とぶつかる（s = %.1f・(%.1f, %.1f)）" % (o[0], [round(v, 1) for v in o[1:5]], s, cx, cz))
        for o in high:
            if rect_hits_box(core, o[1:5], 0.1):
                report(("core", o[0]), "山の飾りが %s とぶつかる（s = %.1f・(%.1f, %.1f)）" % (o[0], s, cx, cz))
        for (px, pz) in full + [(cx, cz)]:
            if drive.inside(px, pz) and not GT.in_window(px, pz, FREE_ROAD):
                report(("road", round(s)), "行列が車の走る道に入る（s = %.1f・(%.1f, %.1f)）" % (s, px, pz))
                break
        # 先走りの子ども（山の前・コースの上）
        for ahead in (LEAD["ahead"], LEAD["ahead"] - LEAD["wave"]):
            lx_, lz_ = point_at(seq, cum, s + ahead)
            box = [(lx_ - LEAD["half"], lz_ - LEAD["half"]), (lx_ + LEAD["half"], lz_ - LEAD["half"]), (lx_ + LEAD["half"], lz_ + LEAD["half"]), (lx_ - LEAD["half"], lz_ + LEAD["half"])]
            for o in low:
                if rect_hits_box(box, o[1:5], 0.1):
                    report(("lead", o[0]), "先走りが %s とぶつかる（s = %.1f）" % (o[0], s + ahead))
    # 山の飾りがアーケードの屋根より低いか
    for o in obs:
        if o[0] == "box:Arcade_Roof" and o[5] < RIG["top"] + 0.3:
            errors.append("山（高さ %.1f）がアーケードの屋根（%.1f）にとどく" % (RIG["top"], o[5]))
    # 清道旗: 物とぶつからない・コースが十分はなれて回る
    fx, fz = data["flag"]
    for o in obs:
        if o[1] - 0.3 < fx < o[2] + 0.3 and o[3] - 0.3 < fz < o[4] + 0.3 and o[5] < 6:
            errors.append("清道旗が %s とぶつかる" % o[0])
    dmin = min(math.hypot(x - fx, z - fz) for x, z in [point_at(seq, cum, i * 0.3) for i in range(int(total / 0.3))])
    if dmin < RIG["half"] + 0.4:
        errors.append("清道旗がコースに近すぎる（%.2f）" % dmin)
    if dmin > 7.0:
        errors.append("清道旗のまわりを回っていない（いちばん近くで %.1f）" % dmin)
    # 勢い水の場所: 物とぶつからない・行列とぶつからない・車の道でない
    for w in data["water"]:
        box = [(w["x"] - 0.4, w["z"] - 0.4), (w["x"] + 0.4, w["z"] - 0.4), (w["x"] + 0.4, w["z"] + 0.4), (w["x"] - 0.4, w["z"] + 0.4)]
        for o in low:
            if rect_hits_box(box, o[1:5], 0.1):
                errors.append("勢い水の場所 (%.1f, %.1f) が %s とぶつかる" % (w["x"], w["z"], o[0]))
        if drive.inside(w["x"], w["z"]) and not GT.in_window(w["x"], w["z"], FREE_ROAD):
            errors.append("勢い水の場所 (%.1f, %.1f) が車の走る道にある" % (w["x"], w["z"]))
        near = min(math.hypot(x - w["x"], z - w["z"]) for x, z in [point_at(seq, cum, i * 0.3) for i in range(int(total / 0.3))])
        if near < RIG["half"] + 0.6:
            errors.append("勢い水の場所 (%.1f, %.1f) がコースに近すぎる（%.2f）" % (w["x"], w["z"], near))
    # 2 つの山の間（時刻表で、いつでも）
    tab, dt, period, count = data["s"], data["dt"], data["period"], data["count"]
    if count > 1:
        gap_need = (RIG["back"] - RIG["front"]) + LEAD["ahead"] + 3.0
        worst = 1e9
        nn = len(tab)
        for k in range(nn):
            t = k * dt
            ss = []
            for j in range(count):
                tt = (t + period * j / count) % period
                ss.append(tab[int(tt / dt) % nn])
            ss.sort()
            for j in range(count):
                gap = (ss[(j + 1) % count] - ss[j]) % total
                worst = min(worst, gap)
        if worst < gap_need:
            errors.append("2 つの山が近づきすぎる（いちばん近くで %.1f・%.1f いる）" % (worst, gap_need))
    return errors


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")  # Windows の CI でも日本語を出せるように
    data = build()
    text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    errors = check(data)
    print("  舁き山のコース 1 周 %.1f studs・%.1f 秒・山 %d つ・勢い水 %d か所" % (data["length"], data["period"], data["count"], len(data["water"])))
    if "--check" in sys.argv:
        if not OUT.exists() or OUT.read_text(encoding="utf-8").strip() != text:
            errors.append("%s が台本と合っていない。python scripts/gen-town-yamakasa.py で書き出し直す" % OUT.relative_to(ROOT))
    else:
        OUT.write_text(text + "\n", encoding="utf-8")
        print("書き出した: %s（%d バイト）" % (OUT.relative_to(ROOT), len(text)))
    if errors:
        print("問題:")
        for e in errors:
            print("  - " + e)
        return 1
    print("OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
