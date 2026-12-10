# 段階 1 の結果の地図（scripts/gen-town13-lm100.py が書いた Town13LM100.json と Town13Land.json）
import json, re, sys, matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import font_manager
font_manager.fontManager.addfont("/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc")
plt.rcParams["font.family"] = "WenQuanYi Zen Hei"; plt.rcParams["axes.unicode_minus"] = False
S = "../../../src/shared/"
lm = json.load(open(S + "Town13LM100.json")); land = json.load(open(S + "Town13Land.json"))
town = json.load(open(S + "Town13Town.json"))
lay = open(S + "Town13Layout.luau", encoding="utf-8").read()
lots = re.findall(r'(\w+) = \{ owner = "[^"]+", rect = \{ x0 = ([-\d.]+), x1 = ([-\d.]+), z0 = ([-\d.]+), z1 = ([-\d.]+) \}', lay)
zoom = len(sys.argv) > 1
fig, ax = plt.subplots(figsize=(14, 14), dpi=100)
ax.set_facecolor("#cfe6f5")
for r in land["land"]:
    ax.add_patch(plt.Rectangle((r[0], r[2]), r[1] - r[0], r[3] - r[2], fc="#e9e4d4", ec="none"))
ax.add_patch(plt.Rectangle((-285, 0), 625, 292, fc="#e9e4d4", ec="#666", ls="--"))
for b in land.get("paths", []):
    ax.plot([b["a"][0], b["b"][0]], [b["a"][1], b["b"][1]], color="#e9e4d4", lw=b["w"] * 0.5, solid_capstyle="butt")
for b in land["bridges"]:
    ax.plot([b["a"][0], b["b"][0]], [b["a"][1], b["b"][1]], color="#8a6d3b", lw=3)
for r in land.get("walls", []):
    ax.add_patch(plt.Rectangle((r[0], r[2]), r[1] - r[0], r[3] - r[2], fc="none", ec="#7fa7c9", lw=0.3, hatch="..."))
for name, *v in lots:
    x0, x1, z0, z1 = map(float, v)
    ax.add_patch(plt.Rectangle((x0, z0), x1 - x0, z1 - z0, fc="#00000014", ec="#999", lw=0.5))
for k in ("landmarks", "fillers", "houses"):
    for b in town[k]:
        x0, x1, z0, z1 = b["rect"]
        ax.add_patch(plt.Rectangle((x0, z0), x1 - x0, z1 - z0, fc="#7a7a7a55", ec="none"))
for r in lm["landmarks"]:
    x0, x1, z0, z1 = r["rect"]
    c = {"tenjin": "#d9480f", "port": "#1971c2", "east": "#2f9e44", "west": "#9c36b5"}.get(r["group"], "#555")
    ax.add_patch(plt.Rectangle((x0, z0), x1 - x0, z1 - z0, fc=c, ec="k", lw=0.4, alpha=0.85))
    ax.annotate(r["label"], ((x0 + x1) / 2, z1), fontsize=6.5 if not zoom else 8, ha="center", va="bottom")
ax.scatter([0], [0], s=160, marker="*", c="black", zorder=4)
if zoom:
    ax.set_xlim(-320, 380); ax.set_ylim(-180, 320)
ax.set_aspect("equal"); ax.grid(True, color="#ffffff", lw=0.5)
ax.set_title("コンパクト版: 新しい名所の置き場所と台・道（上=扉の前・下=博多湾）\n赤=天神組・青=港と博多組・緑=東区と島組・紫=西がわ組／灰=今の建物と家", fontsize=11)
fig.tight_layout(); fig.savefig("map_stage1%s.png" % ("_zoom" if zoom else "")); print("ok")
