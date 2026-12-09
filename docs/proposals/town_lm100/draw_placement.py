# 段階 1 の置き場所の地図（warp.py の結果・今の区画・海岸線もずらす）
import json, re, matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import font_manager
import warp as W
import coast as D  # 海岸線の点（COAST など）
font_manager.fontManager.addfont("/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc")
plt.rcParams["font.family"] = "WenQuanYi Zen Hei"; plt.rcParams["axes.unicode_minus"] = False
data = json.load(open("placement_a.json"))
lay = open("../../../src/shared/Town13Layout.luau", encoding="utf-8").read()
lots = re.findall(r'(\w+) = \{ owner = "[^"]+", rect = \{ x0 = ([-\d.]+), x1 = ([-\d.]+), z0 = ([-\d.]+), z1 = ([-\d.]+) \}', lay)
fig, ax = plt.subplots(figsize=(14, 14), dpi=100)
ax.set_facecolor("#cfe6f5")
def wpoly(pts):
    xy = [W.place(a, b)[:2] for a, b in pts]
    return [p[0] for p in xy], [p[1] for p in xy]
for pts in (D.COAST, D.SHIKA, D.NOKO, D.GENKAI, D.ISLAND):
    xs, zs = wpoly(pts); ax.plot(xs, zs, color="#3d6a8a", lw=1.8)
ax.add_patch(plt.Rectangle((-285, -11), 625, 303, fill=False, ls="--", ec="#666", lw=1.2))
for name, x0, x1, z0, z1 in lots:
    x0, x1, z0, z1 = map(float, (x0, x1, z0, z1))
    ax.add_patch(plt.Rectangle((x0, z0), x1 - x0, z1 - z0, fill=True, fc="#00000010", ec="#999", lw=0.6))
col = {"have": "#2b6cb0", "new": "#d9480f", "other": "#2f9e44"}
for r in data["landmarks"]:
    ax.scatter([r["x"]], [r["z"]], s=24, c=col[r["status"]], zorder=3)
    ax.annotate(r["name"], (r["x"], r["z"]), fontsize=6.3, xytext=(3, 2), textcoords="offset points")
for k, v in data["outer"].items():
    ax.scatter([v["x"]], [v["z"]], s=40, marker="s", c="#7048e8", zorder=3)
    ax.annotate(v["name"] + "（地区ごと移動）", (v["x"], v["z"]), fontsize=7, xytext=(3, 2), textcoords="offset points", color="#5f3dc4")
ax.scatter([0], [0], s=160, marker="*", c="black", zorder=4); ax.annotate("長浜のジム", (0, 0), fontsize=10, xytext=(6, -12), textcoords="offset points")
ax.set_aspect("equal"); ax.grid(True, color="#ffffff", lw=0.6)
ax.set_title("段階1の置き場所（案A）: 今の街の中心はそのまま・新しい所は実際の距離と方角・市の外は地区ごと移動\n青=いまある・赤=新しく・緑=ららぽーと風・紫=市の外の地区／点線=今の陸・灰色=今の区画／上=扉の前・下=博多湾", fontsize=10.5)
fig.tight_layout(); fig.savefig("map_placement_a.png"); print("ok")
