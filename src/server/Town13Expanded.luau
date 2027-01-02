--!strict
-- EXPAND-AREAS-001: 春日市・那珂川市・糸島市・糟屋郡の基本エリアを追加する。
-- 現在のランドマーク中心の街を、住宅・商業エリアとして南・西・東に広げる。
-- メッシュ資産は後で追加可能。ここでは簡単な色つき箱のフィラーを置き、プレイヤーが歩けるようにする。
-- LOTS の位置に合わせて配置（重ならない区画内）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Landmarks = require(Shared:WaitForChild("Town13LM100")) :: any

local Town13Expanded = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local HOUSE = rgb(220, 200, 170)
local ROOF = rgb(140, 120, 100)
local SHOP = rgb(180, 200, 220)

function Town13Expanded.build(K: any, parent: Folder): number
	local n = 0
	-- 区画は動かしたあとの座標なので、地区のずれをかけない（糟屋郡の一部は、動かす前の宮地嶽神社の範囲と数字が重なる）
	local options = { mat = Enum.Material.SmoothPlastic, raw = true }
	local function house(x: number, z: number, w: number, d: number, h: number, color: Color3)
		-- 前からある名所にかかる家は置かない（名所は動かさない）
		for _, place in ipairs(Landmarks.landmarks or {}) do
			local r = place.rect
			if x - w/2 - 0.3 < r[2] and r[1] < x + w/2 + 0.3 and z - d/2 - 0.3 < r[4] and r[3] < z + d/2 + 0.3 then
				return
			end
		end
		K.box(parent, "House", x - w/2, x + w/2, 0, h, z - d/2, z + d/2, color, options)
		K.box(parent, "Roof", x - w/2 - 0.3, x + w/2 + 0.3, h, h + 0.4, z - d/2 - 0.3, z + d/2 + 0.3, ROOF, options)
		n += 2
	end

	-- 春日市: 住宅街のグリッド（x 50~150, z 360~420）
	for x = 60, 140, 15 do
		for z = 370, 410, 12 do
			house(x, z, 8, 10, 6, HOUSE)
		end
	end

	-- 那珂川市: やや密集した住宅と小さな店（x -50~50, z 380~420）
	for x = -40, 40, 12 do
		for z = 385, 410, 10 do
			house(x, z, 7, 8, 5.5, if math.random() > 0.7 then SHOP else HOUSE)
		end
	end

	-- 糸島市: 海岸に沿った住宅地（西側拡張・x 350~420, z 220~350）
	for x = 360, 410, 14 do
		for z = 240, 340, 16 do
			house(x, z, 9, 11, 5, HOUSE)
		end
	end

	-- 糟屋郡: 東側の町並み（x -320~-260, z 20~90）
	for x = -310, -270, 12 do
		for z = 30, 80, 14 do
			house(x, z, 8, 9, 5.5, HOUSE)
		end
	end

	return n
end

-- EXPAND-AREAS-001: 地図どおりの街の別エリア。中心が (0, 0) の 1/13 の座標で作り、RealAreas が実寸にする。
-- 前の街の家は実寸にすると大きいので、ここでは実寸の住宅に近い大きさにする。
Town13Expanded.REAL_RECT = { x0 = -20, x1 = 20, z0 = -22, z1 = 22 }

local THEMES: { [string]: { house: Color3, roof: Color3 } } = {
	kasugaCity = { house = HOUSE, roof = ROOF },
	nakagawaCity = { house = rgb(210, 218, 190), roof = rgb(100, 110, 100) },
	itoshimaCity = { house = rgb(232, 230, 218), roof = rgb(80, 120, 150) },
	kasuyaDistrict = { house = rgb(196, 160, 126), roof = rgb(110, 84, 70) },
	ohashi = { house = rgb(224, 224, 218), roof = rgb(120, 120, 125) },
	arae = { house = rgb(204, 210, 216), roof = rgb(100, 110, 125) },
}

-- 実際の道と建物を置く時（EXPAND-AREAS-003）に、あけておく四角。同じ 1/13 の座標
Town13Expanded.REAL_KEEP = {
	{ x0 = -19.5, x1 = 19.5, z0 = 7, z1 = 21.5, plaza = true }, -- 広場と主役・まわりの木
	{ x0 = -3, x1 = 3, z0 = -30, z1 = 10, plaza = false }, -- 着く所から広場までの道
}

function Town13Expanded.theme(id: string): { house: Color3, roof: Color3 }
	return THEMES[id]
end

-- bare = true: まわりに実際の道と建物を置くので、仮の家・横道・道ばたの木は作らない
function Town13Expanded.buildReal(K: any, parent: Folder, id: string, bare: boolean?): number
	local theme = THEMES[id]
	if not theme then
		error("Town13Expanded: unknown area " .. id)
	end
	local n = 0
	local function box(name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, color: Color3, mat: Enum.Material?, collide: boolean?)
		local part = K.box(parent, name, x0, x1, y0, y1, z0, z1, color, {
			raw = true, mat = mat or Enum.Material.SmoothPlastic, collide = collide ~= false, keep = true,
		})
		n += 1
		return part
	end
	local r = Town13Expanded.REAL_RECT
	local asphalt = rgb(72, 74, 80)
	local stone = rgb(190, 184, 168)
	local wood = rgb(130, 96, 66)
	local green = rgb(76, 126, 70)

	-- 着く所からおくの広場までの道と、横の道
	box("Road_Main", -2, 2, 0, 0.06, r.z0 - 8, 10, asphalt, Enum.Material.Asphalt, false)
	if not bare then
		box("Road_Cross", r.x0, r.x1, 0, 0.05, -7, -4.5, asphalt, Enum.Material.Asphalt, false)
	end
	box("Plaza", -19, 19, 0, 0.04, 10, 21, stone, Enum.Material.Concrete, false)

	local index = 0
	for _, z in ipairs(if bare then {} else { -17, -11, -1, 5 }) do
		for _, side in ipairs({ -1, 1 }) do
			index += 1
			local x = side * 6
			local shop = index % 4 == 1 or index % 4 == 0
			local w = if shop then 4 else 2.8
			local d = 2.8
			local h = if shop then 1.3 else 1.65 + (index % 3) * 0.08
			local wall = theme.house:Lerp(stone, (index % 4) * 0.15)
			local inner = box(if shop then "Shop" else "House", x - w / 2, x + w / 2, 0, h, z - d / 2, z + d / 2, if shop then SHOP else wall, Enum.Material.Concrete)
			inner:SetAttribute("StreetSide", -side)
			box("Roof", x - w / 2 - 0.15, x + w / 2 + 0.15, h, h + 0.15, z - d / 2 - 0.15, z + d / 2 + 0.15, theme.roof, Enum.Material.Metal)
			local face = x - side * w / 2
			local door = face - side * 0.03
			box("Door", math.min(face, door), math.max(face, door), 0, 0.65, z - 0.2, z + 0.2, wood, Enum.Material.Wood, false)
			if shop then
				local a, b = face, face - side * 0.65
				box("Awning", math.min(a, b), math.max(a, b), 0.85, 0.95, z - d / 2, z + d / 2, rgb(160, 90, 72), Enum.Material.Fabric, false)
			end

			-- 外側の住宅
			local ox = side * 14
			local outer = box("House", ox - 1.4, ox + 1.4, 0, 1.7, z - 1.4, z + 1.4, wall, Enum.Material.Brick)
			outer:SetAttribute("StreetSide", -side)
			box("Roof", ox - 1.55, ox + 1.55, 1.7, 1.85, z - 1.55, z + 1.55, theme.roof, Enum.Material.Metal)
		end
	end

	-- 既存の広場の主役。遠くからも見える輪郭と足場はサーバー側で作る。
	local lz = 16
	local function pitchedRoof(name: string, width: number, depth: number, y: number, rise: number, color: Color3)
		local angle = math.atan2(rise, depth / 2)
		local length = math.sqrt((depth / 2) ^ 2 + rise ^ 2)
		for _, side in ipairs({ -1, 1 }) do
			local z = lz + side * depth / 4
			local panel = box(name, -width / 2, width / 2, y - 0.05, y + 0.05, z - length / 2, z + length / 2, color, Enum.Material.Metal, false)
			panel.CFrame *= CFrame.Angles(-side * angle, 0, 0)
		end
		box("Landmark_Ridge", -width / 2, width / 2, y + rise / 2, y + rise / 2 + 0.1, lz - 0.09, lz + 0.09, color, Enum.Material.Metal, false)
	end
	if id == "kasugaCity" then
		box("Landmark_Floor", -2.5, 2.5, 0.04, 0.12, lz - 2, lz + 2, wood, Enum.Material.WoodPlanks)
		for _, dx in ipairs({ -2, 2 }) do
			for _, dz in ipairs({ -1.5, 1.5 }) do
				box("Landmark_Pillar", dx - 0.1, dx + 0.1, 0.12, 1.35, lz + dz - 0.1, lz + dz + 0.1, wood, Enum.Material.Wood)
			end
			box("Landmark_Bench", dx - 0.22, dx + 0.22, 0.22, 0.29, lz - 1.3, lz + 1.3, wood, Enum.Material.WoodPlanks)
		end
		for _, z in ipairs({ 14.5, 17.5 }) do
			box("Landmark_Beam", -2.6, 2.6, 1.18, 1.32, z - 0.1, z + 0.1, wood, Enum.Material.Wood)
		end
		pitchedRoof("Landmark_PavilionRoof", 5.8, 4.8, 1.48, 0.64, rgb(63, 104, 96))
	elseif id == "nakagawaCity" then
		box("Landmark_River", -18, 18, 0.04, 0.1, 18, 21, rgb(63, 120, 134), Enum.Material.Glass, false)
		box("Landmark_Bridge", -1.5, 1.5, 0.04, 0.16, 17.5, 21.5, wood, Enum.Material.WoodPlanks)
		for _, side in ipairs({ -1, 1 }) do
			local x = side * 1.46
			box("Landmark_Rail", x - 0.07, x + 0.07, 0.5, 0.58, 17.5, 21.5, wood, Enum.Material.Wood)
			for _, z in ipairs({ 17.6, 19.5, 21.4 }) do
				box("Landmark_Post", x - 0.08, x + 0.08, 0.16, 0.62, z - 0.08, z + 0.08, wood, Enum.Material.Wood)
			end
			local lo, hi = if side < 0 then -18 else 1.55, if side < 0 then -1.55 else 18
			box("Landmark_Bank", lo, hi, 0.04, 0.18, 17.65, 18.1, rgb(124, 129, 122), Enum.Material.Cobblestone)
		end
	elseif id == "itoshimaCity" then
		box("Landmark_Sand", -18, 18, 0.04, 0.08, 10.5, 21, rgb(222, 207, 166), Enum.Material.Sand, false)
		local white = rgb(231, 231, 221)
		for _, side in ipairs({ -1, 1 }) do
			local x = side * 1.8
			for _, foot in ipairs({ false, true }) do
				local r = if foot then 0.29 else 0.18
				local p = box(if foot then "Landmark_Base" else "Landmark_GatePillar", x - r, x + r, 0.08, if foot then 0.32 else 2.6, lz - r, lz + r, if foot then stone else white, Enum.Material.Concrete)
				p.Shape = Enum.PartType.Cylinder
				p.Size = Vector3.new(p.Size.Y, 2 * r, 2 * r)
				p.CFrame *= CFrame.Angles(0, 0, math.pi / 2)
			end
		end
		box("Landmark_GateTop", -3, 3, 2.55, 2.78, lz - 0.28, lz + 0.28, white, Enum.Material.Concrete)
		box("Landmark_GateCap", -3.17, 3.17, 2.78, 2.9, lz - 0.37, lz + 0.37, white, Enum.Material.Concrete, false)
		box("Landmark_GateBeam", -2.4, 2.4, 1.9, 2.1, lz - 0.15, lz + 0.15, white, Enum.Material.Concrete, false)
		box("Landmark_GateStrut", -0.18, 0.18, 2.1, 2.55, lz - 0.1, lz + 0.1, white, Enum.Material.Concrete, false)
	elseif id == "ohashi" or id == "arae" then
		-- Areas のない旧版でも店の位置と建物の高さを見分けられるようにする。
		local height = if id == "ohashi" then 4.12 else 5.55
		box("Landmark_Gym", -2.5, 2.5, 0, height, lz - 2, lz + 2, theme.house, Enum.Material.Concrete)
		box("Landmark_GymRoof", -2.6, 2.6, height, height + 0.15, lz - 2.1, lz + 2.1, theme.roof, Enum.Material.Metal)
		box("Landmark_GymSign", -1.8, 1.8, 0.92, 1.15, lz - 2.16, lz - 2, rgb(207, 92, 38), Enum.Material.Metal, false)
	elseif id == "kasuyaDistrict" then
		for _, side in ipairs({ -1, 1 }) do
			for i = 0, 2 do
				local x = side * (9 + i * 3)
				box("Landmark_Field", x - 1, x + 1, 0.04, 0.12, 12, 20, if i == 1 then rgb(133, 102, 75) else rgb(118, 145, 71), Enum.Material.Ground, false)
			end
			box("Landmark_WellPost", side * 1.1 - 0.08, side * 1.1 + 0.08, 0, 1.35, lz - 0.08, lz + 0.08, wood, Enum.Material.Wood)
		end
		box("Landmark_Well", -0.76, 0.76, 0.04, 0.43, lz - 0.76, lz + 0.76, rgb(130, 126, 110), Enum.Material.Cobblestone)
		box("Landmark_Water", -0.6, 0.6, 0.43, 0.44, lz - 0.6, lz + 0.6, rgb(40, 65, 63), Enum.Material.Glass, false)
		pitchedRoof("Landmark_WellRoof", 3, 2.4, 1.44, 0.52, theme.roof)
	end

	for _, side in ipairs({ -1, 1 }) do
		for _, z in ipairs(if bare then { 8, 12 } else { -20, 8, 12 }) do
			local x = side * 18.5
			if z ~= 12 or id == "kasugaCity" or id == "nakagawaCity" then
				box("TreeTrunk", x - 0.15, x + 0.15, 0, 1.2, z - 0.15, z + 0.15, wood, Enum.Material.Wood)
				local crown = box("TreeCrown", x - 0.8, x + 0.8, 0.95, 2.85, z - 0.8, z + 0.8, green, Enum.Material.Grass, false)
				crown.Shape = Enum.PartType.Ball
			end
		end
	end
	return n
end

return Town13Expanded
