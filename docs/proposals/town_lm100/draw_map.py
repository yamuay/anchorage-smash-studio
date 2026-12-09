# 候補 100 か所を「街の座標」に置いた地図（案）を描く。python3 draw_map.py sqrt|linear
import sys, json, matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import font_manager
import project as P
font_manager.fontManager.addfont("/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc")
plt.rcParams["font.family"] = "WenQuanYi Zen Hei"; plt.rcParams["axes.unicode_minus"] = False
mode = sys.argv[1] if len(sys.argv) > 1 else "sqrt"
from coast import COAST, ISLAND, SHIKA, NOKO, GENKAI  # noqa: E402
def poly(pts):
    xy = [P.game(a, b, mode)[2:] for a, b in pts]
    return [p[0] for p in xy], [p[1] for p in xy]
fig, ax = plt.subplots(figsize=(13, 13), dpi=110)
ax.set_facecolor("#cfe6f5")
for pts, c in ((COAST, "#5a7d9a"), (SHIKA, "#5a7d9a"), (NOKO, "#5a7d9a"), (GENKAI, "#5a7d9a"), (ISLAND, "#5a7d9a")):
    xs, zs = poly(pts); ax.plot(xs, zs, color=c, lw=1.6)
# いまの陸（Town13Layout.LAND）
ax.add_patch(plt.Rectangle((-285, 0), 625, 292, fill=False, ls="--", ec="#888", lw=1.2))
ax.text(-280, 305, "いまの街の広さ 625×292", color="#666", fontsize=9)
col = {"have": "#2b6cb0", "new": "#d9480f", "other": "#2f9e44"}
for (i, nm, ar, la, lo, st) in P.m.L:
    d, b, x, z = P.game(la, lo, mode)
    ax.scatter([x], [z], s=26, c=col[st], zorder=3)
    ax.annotate(nm, (x, z), fontsize=6.5, xytext=(3, 2), textcoords="offset points", color="#222")
ax.scatter([0], [0], s=160, marker="*", c="black", zorder=4); ax.annotate("長浜のジム", (0, 0), fontsize=10, xytext=(6, -12), textcoords="offset points")
ax.set_aspect("equal")  # 画面の上 = 扉の前、下 = 扉のうしろ（博多湾）、右 = 扉を出て右
ax.set_title(f"福岡市のランドマーク100（案）{'近くは今のまま・遠くは縮める' if mode=='sqrt' else '同じ割合（1 km = 95 studs）'}\n青=いまある 25・赤=新しく 74・緑=ほかのスレッド（ららぽーと風）／上=扉の前・下=扉のうしろ（博多湾）・右=扉を出て右", fontsize=11)
ax.grid(True, color="#ffffff", lw=0.6); ax.set_xlabel("x（扉を出て右が＋）studs"); ax.set_ylabel("z（扉の前が＋）studs")
fig.tight_layout(); fig.savefig(f"map_{mode}.png")
print("ok")
