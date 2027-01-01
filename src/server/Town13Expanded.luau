--!strict
-- EXPAND-AREAS-001: 春日市・那珂川市・糸島市・糟屋郡の基本エリアを追加する。
-- 現在のランドマーク中心の街を、住宅・商業エリアとして南・西・東に広げる。
-- メッシュ資産は後で追加可能。ここでは簡単な色つき箱のフィラーを置き、プレイヤーが歩けるようにする。
local Town13Expanded = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local HOUSE = rgb(220, 200, 170)
local ROOF = rgb(140, 120, 100)
local SHOP = rgb(180, 200, 220)

function Town13Expanded.build(K: any, parent: Folder): number
	local n = 0
	local function house(x: number, z: number, w: number, d: number, h: number, color: Color3)
		K.box(parent, "House", x - w/2, x + w/2, 0, h, z - d/2, z + d/2, color, { mat = Enum.Material.SmoothPlastic })
		K.box(parent, "Roof", x - w/2 - 0.3, x + w/2 + 0.3, h, h + 0.4, z - d/2 - 0.3, z + d/2 + 0.3, ROOF, { mat = Enum.Material.SmoothPlastic })
		n += 2
	end

	-- 春日市: 住宅街のグリッド
	for x = -110, -50, 12 do
		for z = 300, 360, 15 do
			house(x, z, 8, 10, 6, HOUSE)
		end
	end

	-- 那珂川市: やや密集した住宅と小さな店
	for x = -180, -120, 10 do
		for z = 320, 380, 12 do
			house(x, z, 7, 8, 5.5, if math.random() > 0.7 then SHOP else HOUSE)
		end
	end

	-- 糸島市: 海岸に沿った住宅地（西側拡張）
	for x = 360, 400, 14 do
		for z = 40, 160, 16 do
			house(x, z, 9, 11, 5, HOUSE)
		end
	end

	-- 糟屋郡: 東側の町並み
	for x = -300, -250, 11 do
		for z = 120, 220, 14 do
			house(x, z, 8, 9, 5.5, HOUSE)
		end
	end

	return n
end

return Town13Expanded
