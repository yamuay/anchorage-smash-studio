"""TOWN-RELAYOUT: 置き直したあとの街の上から見た図（動かしたあとの座標）。python3 plot_result.py [出力.png]
陸（動かさない陸＝茶・動かした地区＝色）・名所の台（うすい茶）・道と橋・見えない壁（灰）・新しい名所（赤い四角と名前）・都市高速（灰色の太い線）"""
import json, os, sys, warnings, logging
warnings.filterwarnings("ignore")
logging.getLogger("matplotlib.font_manager").setLevel(logging.ERROR)
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle, Polygon
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
S = os.path.join(ROOT, "src", "shared")
D = json.load(open(os.path.join(S, "Town13Districts.json"), encoding="utf-8"))
LM = json.load(open(os.path.join(S, "Town13LM100.json"), encoding="utf-8"))
LA = json.load(open(os.path.join(S, "Town13Land.json"), encoding="utf-8"))
plt.rcParams["font.family"] = ["WenQuanYi Zen Hei", "IPAGothic", "Yu Gothic", "sans-serif"]
fig, ax = plt.subplots(figsize=(14, 14))
ax.set_facecolor("#cfe6f3")
for r in LA["walls"]:
    ax.add_patch(Rectangle((r[0], r[2]), r[1] - r[0], r[3] - r[2], fc="#9aa", ec="none", alpha=0.35, zorder=1))
for r in D["keep"]:
    ax.add_patch(Rectangle((r[0], r[2]), r[1] - r[0], r[3] - r[2], fc="#e4dcc4", ec="#8a6d3b", zorder=2))
cols = ["#e8590c", "#1971c2", "#2f9e44", "#9c36b5", "#c2255c", "#0c8599", "#5c940d", "#e67700", "#364fc7"]
for k, d in enumerate(D["districts"]):
    c = cols[k % len(cols)]
    for r in d["land"]:
        x0, z0 = r[0] + d["dx"], r[2] + d["dz"]
        ax.add_patch(Rectangle((x0, z0), r[1] - r[0], r[3] - r[2], fc=c, ec=c, alpha=0.45, zorder=2))
    r = d["land"][0]
    ax.text((r[0] + r[1]) / 2 + d["dx"], (r[2] + r[3]) / 2 + d["dz"], d["name"], ha="center", va="center", fontsize=10, weight="bold", zorder=8)
ax.add_patch(Rectangle((-100, -140), 200, 140, fc="#777", ec="k", zorder=3))
ax.text(0, -70, "ジム", ha="center", color="w", fontsize=11, zorder=8)
for r in LA["land"]:
    ax.add_patch(Rectangle((r[0], r[2]), r[1] - r[0], r[3] - r[2], fc="#efe7d2", ec="#b59c6b", lw=0.5, zorder=3))
for key, col in (("paths", "#c9b98f"), ("bridges", "#7a7a7a")):
    for b in LA[key]:
        ax.plot([b["a"][0], b["b"][0]], [b["a"][1], b["b"][1]], "-", color=col, lw=max(1.0, b["w"] / 3), zorder=4, solid_capstyle="butt")
for row in LM["landmarks"]:
    r = row["rect"]
    ax.add_patch(Rectangle((r[0], r[2]), r[1] - r[0], r[3] - r[2], fc="#d9480f", ec="k", lw=0.3, alpha=0.8, zorder=5))
    ax.text(row["x"], row["z"], row["label"], fontsize=5, ha="center", va="center", zorder=9)
# 都市高速の環状線（Town13HighwayLayout.json・動かしたあとの座標）と坂・のびる高架
HW = json.load(open(os.path.join(S, "Town13HighwayLayout.json"), encoding="utf-8"))
ring = HW["ring"] + HW["ring"][:1]
ax.plot([p[0] for p in ring], [p[1] for p in ring], "-", color="#495057", lw=4, alpha=0.75, zorder=6, label="都市高速の環状線")
for r in HW["ramps"]:
    ax.plot([r["a"][0], r["c"][0]], [r["a"][1], r["c"][1]], "-", color="#495057", lw=2.5, alpha=0.75, zorder=6)
for sp in HW["spurs"]:
    ax.plot([p[0] for p in sp["pts"]], [p[1] for p in sp["pts"]], "-", color="#495057", lw=4, alpha=0.75, zorder=6)
ax.legend(loc="lower right")
b = LA["bounds"]
ax.set_xlim(b[0] - 30, b[1] + 30); ax.set_ylim(b[3] + 30, b[2] - 30)
ax.set_aspect("equal"); ax.grid(alpha=0.25)
ax.set_title("置き直したあとの街（上 = 扉のうしろの海・下 = 扉の前）。茶 = 動かさない街（博多・天神・大濠）・色 = 地区ごとに動かした所・赤 = 新しい名所・灰 = 見えない壁", fontsize=10)
out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "map_result.png")
fig.savefig(out, dpi=100, bbox_inches="tight")
print(out)
