"""PLAY-STEPS-003: scripts/test-playsteps.luau に PlayTrackService.luau の中身を入れて luau CLI で動かす（test-playlog.py と同じ作り）。
使い方: python scripts/test-playsteps.py [luau の場所]（既定は PATH の luau）
"""
import pathlib
import subprocess
import sys
import tempfile

root = pathlib.Path(__file__).resolve().parent.parent

# Codex A2 P2: 受け口（scripts/playlog/Code.gs）の英字の表が、ゲームの表とそろっているか（luau なしで先に見る）
import re

cfg = (root / "src" / "shared" / "Config.luau").read_text(encoding="utf-8")
gs = (root / "scripts" / "playlog" / "Code.gs").read_text(encoding="utf-8")
i = cfg.index("ACTS = {", cfg.index("Config.PLAY_TRACK"))
acts = re.findall(r"^\s*(\w+) = true", cfg[i : cfg.index("\n\t}", i)], re.M)
def gs_list(name):
    m = re.search(r"var " + name + r" = \[(.*?)\];", gs, re.S)
    return re.findall(r"'(\w+)'", m.group(1))
def cfg_list(name):
    m = re.search(name + r" = \{(.*?)\}", cfg[cfg.index("Config.PLAY_LOG = {") :], re.S)
    return re.findall(r'"(\w+)"', m.group(1))
pairs = [
    ("STEPS_ACTS = PLAY_TRACK.ACTS", gs_list("STEPS_ACTS"), acts),
    ("STEPS_FLOW_STATES", gs_list("STEPS_FLOW_STATES"), cfg_list("STEPS_FLOW_STATES")),
    ("STEPS_RUSH_END", gs_list("STEPS_RUSH_END"), cfg_list("STEPS_RUSH_END")),
    ("STEPS_LAST_STATES = FLOW_STATES - other", gs_list("STEPS_LAST_STATES"), [x for x in cfg_list("STEPS_FLOW_STATES") if x != "other"]),
]
for name, a, b in pairs:
    if sorted(a) != sorted(b) or not a:
        print("FAIL: Code.gs と Config の表がちがう: " + name, a, b)
        sys.exit(1)
    print("ok  Code.gs と Config の表が同じ: " + name)
if "--tables" in sys.argv:  # PLAY-STEPS-ST-001: CI 用。luau のいらない表のくらべだけで終わる
    sys.exit(0)
test = (root / "scripts" / "test-playsteps.luau").read_text(encoding="utf-8")
mod = (root / "src" / "server" / "PlayTrackService.luau").read_text(encoding="utf-8")
assert "--@@MODULE@@" in test
src = test.replace("--@@MODULE@@", mod)
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "test_playsteps_all.luau"
    f.write_text(src, encoding="utf-8")
    luau = sys.argv[1] if len(sys.argv) > 1 else "luau"
    sys.exit(subprocess.run([luau, str(f)]).returncode)
