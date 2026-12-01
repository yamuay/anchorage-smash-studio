--!strict
-- TOWN-018 段階 A: 実物大の街の寸法（docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md の 2 章）。データだけ。
-- 1 stud = 0.28 m。座標は、通りの向き = X・歩道から建物の向き = -Z・高さ = Y（車道の上の面 = 0）
local STUD = 0.28

local function m(metres: number): number
	return metres / STUD
end

local Spec = {
	STUD_METRES = STUD,
	LENGTH = m(28), -- 測る台の長さの下限（通りの向き）。建物が長いときは、床もいっしょに長くする
	END_MARGIN = m(5), -- 建物の両はしの先に残す床の長さ（はしと角を歩いて確かめるため）
	ROAD_WIDTH = m(11.2), -- 車道（2 車線）
	SIDEWALK_WIDTH = m(3.8), -- 歩道
	CURB_HEIGHT = m(0.16), -- 歩道は車道より、この高さだけ高い
	GROUND_FLOOR = m(4.2), -- 1 階（店）の高さ。段階 A では箱だけ
	FLOOR = m(3.4), -- 2 階から上の高さ = 窓の部品の高さ
	BAY = m(2.6), -- 窓の部品の間口
	MODULE_FRONT = 0.05, -- 窓の部品の正面を、当たりの箱の面より少し手前に（重なってちらつかないように）
	BUILDING_DEPTH = m(9), -- 当たりの箱のおくゆき
	-- 段階 B（建物 1 棟・歩道と車道・車）
	GROUND_MODULE = m(3), -- 歩道と車道の部品の長さ（床の長さは、この倍数にする）
	MODULE_DEPTH = m(0.40), -- 窓・店の部品の厚み
	CORE_BACK = m(0.39), -- うしろの箱の正面（部品の正面から。窓の面より奥・Codex PR #128 P2 と同じ考え方）
	PARAPET = m(1.05), -- 屋上のふちの高さ（境界の高さに入れて数える）
	CAR_FROM_CURB = m(1.75), -- 車のまん中と縁石の間
	CAR_X = 18,
	-- 段階 C（約 50 m の通り・計画の 18 章の案 A）。置き場所は Blender の絵と同じ
	STAGE_C = {
		GROUND_COUNT = 20, -- 歩道と車道の部品（20 枚 = 60 m。建物の両はしの先に、約 5 m ずつ床を残す）
		FLOORS = 6, -- 1 階（店）の上の階。どのビルも 7 階
		GAP = m(0.2), -- となりのビルとのすき間（見た目だけ。当たりは 1 つの箱）
		-- wall = 2 階から上の部品・coreBack = うしろの箱の正面（部品の厚みより 0.01 m 手前）
		BUILDINGS = {
			{ wall = "window_b", bays = 6, coreBack = m(0.39), color = Color3.fromRGB(158, 142, 120) },
			{ wall = "stone_a", bays = 5, coreBack = m(0.39), color = Color3.fromRGB(196, 186, 168) },
			{ wall = "balcony_a", bays = 3, coreBack = m(0.39), color = Color3.fromRGB(206, 204, 196) },
			{ wall = "office_a", bays = 5, coreBack = m(0.29), color = Color3.fromRGB(70, 78, 86) },
		},
		OPPOSITE_LENGTH = m(50), -- 向かい側の箱の長さの合計
		OPPOSITE_GAP = m(0.3),
		OPPOSITE = {
			{ width = m(14), height = m(24), color = Color3.fromRGB(170, 160, 146) },
			{ width = m(11), height = m(22), color = Color3.fromRGB(148, 156, 162) },
			{ width = m(13), height = m(25), color = Color3.fromRGB(184, 176, 164) },
			{ width = m(12), height = m(23), color = Color3.fromRGB(160, 150, 142) },
		},
		FROM_CURB = m(0.75), -- 木と街灯の、縁石のはしからの長さ（点字ブロックは 2.05〜2.35 m の所）
		TREES = 8,
		TREE_START = m(-22.5),
		TREE_STEP = m(6.4),
		LAMPS = { m(-19.3), m(-0.1), m(19.1) },
		BUS_X = m(8),
		BUS_FROM_CURB = m(1.85),
		-- side = -1 は建物の側の車線（+X へ進む）、1 は向かい側の車線（-X へ進む）
		CARS = { { x = m(-12), side = -1, fromCurb = m(1.75) }, { x = m(-3), side = 1, fromCurb = m(1.85) } },
		BOUNDS = { min = Vector3.new(-110, -20, -90), max = Vector3.new(110, 140, 90) }, -- 段階 C だけ、通りの向きを広げる
	},
	-- 試作だけの境界（XYZ）。今の街の属性や Arena.inTown は使わない
	BOUNDS = { min = Vector3.new(-90, -20, -90), max = Vector3.new(90, 140, 90) },
	DEFAULT_COLUMNS = 10,
	DEFAULT_ROWS = 5,
	MAX_MODULES = 600, -- 計画 4 章の置く数の上限（仮定）
	MAX_ROWS = 10, -- 境界の高さ（140）に収まる行の上限（1 階 15 ＋ 12.1 × 10 = 136）
}

return Spec
