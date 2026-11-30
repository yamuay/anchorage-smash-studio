--!strict
-- TOWN-018 段階 A: 実物大の街の寸法（docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md の 2 章）。データだけ。
-- 1 stud = 0.28 m。座標は、通りの向き = X・歩道から建物の向き = -Z・高さ = Y（車道の上の面 = 0）
local STUD = 0.28

local function m(metres: number): number
	return metres / STUD
end

local Spec = {
	STUD_METRES = STUD,
	LENGTH = m(28), -- 測る台の長さ（通りの向き）
	ROAD_WIDTH = m(11.2), -- 車道（2 車線）
	SIDEWALK_WIDTH = m(3.8), -- 歩道
	CURB_HEIGHT = m(0.16), -- 歩道は車道より、この高さだけ高い
	GROUND_FLOOR = m(4.2), -- 1 階（店）の高さ。段階 A では箱だけ
	FLOOR = m(3.4), -- 2 階から上の高さ = 窓の部品の高さ
	BAY = m(2.6), -- 窓の部品の間口
	MODULE_FRONT = 0.05, -- 窓の部品の正面を、当たりの箱の面より少し手前に（重なってちらつかないように）
	BUILDING_DEPTH = m(9), -- 当たりの箱のおくゆき
	-- 試作だけの境界（XYZ）。今の街の属性や Arena.inTown は使わない
	BOUNDS = { min = Vector3.new(-90, -20, -90), max = Vector3.new(90, 140, 90) },
	DEFAULT_COLUMNS = 10,
	DEFAULT_ROWS = 5,
	MAX_MODULES = 600, -- 計画 4 章の置く数の上限（仮定）
}

return Spec
