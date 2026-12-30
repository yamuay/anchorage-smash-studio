"""GODS-WATER-001: src/shared/WaterLeap.luau の確かめ（Roblox の外・luau CLI）。

動かし方: python scripts/test-water-leap.py [luau の場所]
数は src/shared/Config.luau の CHASE.WATER をそのまま読む。
"""
import pathlib
import re
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
STUB = """
local V = {}
V.__index = function(t, k)
	if k == "Magnitude" then return math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z) end
	return nil
end
local function v(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, V) end
V.__add = function(a, b) return v(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return v(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__mul = function(a, b) if type(a) == "number" then a, b = b, a end return v(a.X * b, a.Y * b, a.Z * b) end
local Vector3 = { new = v }
"""


def main() -> int:
    luau = sys.argv[1] if len(sys.argv) > 1 else "luau"
    config = (ROOT / "src/shared/Config.luau").read_text(encoding="utf-8")
    m = re.search(r"\n\t\t\tWATER = (\{.*?\n\t\t\t\})", config, re.S)
    if not m:
        print("FAIL: Config の CHASE.WATER が見つからない")
        return 1
    module = (ROOT / "src/shared/WaterLeap.luau").read_text(encoding="utf-8")
    module = module.replace("--!strict", "").replace("export type", "type")
    test = (ROOT / "scripts/test-water-leap.luau").read_text(encoding="utf-8")
    code = f"{STUB}\ntype Vector3 = any\nlocal W = {m.group(1)}\nlocal WaterLeap = (function()\n{module}\nend)()\n{test}"
    with tempfile.TemporaryDirectory() as d:
        path = pathlib.Path(d) / "water_leap.luau"
        path.write_text(code, encoding="utf-8")
        return subprocess.run([luau, str(path)]).returncode


if __name__ == "__main__":
    sys.exit(main())
