--!strict
-- TOWN-018 段階 J: 1/13 の、ビルを飛び回る街の試作（計画の 20 章）。実在の場所の写しではない、オリジナルの並び。
-- ビルは 1 棟 = 1 つの軽い部品（lite_<種類>）。部品がまだないときは、同じ大きさの色の箱を出す。
-- 当たりは、ビル 1 棟に箱 1 つ（屋上の面 = 立てる面）。屋上のふちの低い壁は見た目だけにして、とび移るじゃまをしない。

export type Tools = {
	spec: any,
	box: (string, Vector3, Vector3, Color3, Enum.Material, Instance) -> Part,
	put: (string, CFrame, number?) -> boolean,
	shape: (string, Vector3, Vector3, Color3) -> (),
	colliders: Instance,
}

local StageJ = {}

function StageJ.build(tools: Tools): ({ min: Vector3, max: Vector3 }, CFrame)
	local Spec, J = tools.spec, tools.spec.STAGE_J
	local box, put, shape, colliders = tools.box, tools.put, tools.shape, tools.colliders
	local bay, curb = Spec.BAY * J.SCALE, Spec.CURB_HEIGHT * J.SCALE
	local depth = J.DEPTH_BAYS * bay

	local function heightOf(floors: number): number
		return (Spec.GROUND_FLOOR + (floors - 1) * Spec.FLOOR) * J.SCALE
	end
	local function widthOf(block: { string }): number
		local width = (#block - 1) * J.GAP
		for _, key in block do
			width += J.TYPES[key].w * bay
		end
		return width
	end

	-- 区画のはば（いちばん長いもの）に合わせて、街の大きさを決める
	local blockWidth = 0
	for _, row in J.ROWS do
		for _, block in row do
			blockWidth = math.max(blockWidth, widthOf(block))
		end
	end
	local blocks = #J.ROWS[1]
	local nearZ = J.AVENUE / 2
	local halfZ = 2 * depth + J.LANE
	local townX = blocks * blockWidth + (blocks - 1) * J.CROSS
	local floorX, floorZ = townX + 2 * J.EDGE, 2 * (nearZ + halfZ) + 2 * J.EDGE

	-- 床（上の面 = 0）は、すき間のない 1 枚
	box("Ground", Vector3.new(floorX, 4, floorZ), Vector3.new(0, -2, 0), Color3.fromRGB(74, 76, 80), Enum.Material.Asphalt, colliders)

	-- 区画の台（歩道。縁石の高さだけ高い）と、大通りのまん中の線
	for b = 1, blocks do
		local centerX = (b - (blocks + 1) / 2) * (blockWidth + J.CROSS)
		for _, side in { -1, 1 } do
			local size = Vector3.new(blockWidth + 2 * J.WALK, curb, halfZ + 2 * J.WALK)
			box("Sidewalk", size, Vector3.new(centerX, curb / 2, side * (nearZ + halfZ / 2)), Color3.fromRGB(158, 156, 150), Enum.Material.Pavement, colliders)
		end
	end
	-- 横断歩道（大通りをわたる。横の道の両わき）。まん中の線は、横断歩道の所だけ引かない
	local paint = Color3.fromRGB(236, 236, 230)
	local crossings: { number } = {}
	for b = 1, blocks - 1 do
		local streetX = (b - blocks / 2) * (blockWidth + J.CROSS)
		for _, side in { -1, 1 } do
			table.insert(crossings, streetX + side * (J.CROSS / 2 - J.WALK + J.CROSSING_OFFSET))
		end
	end
	for k = 0, math.floor(floorX / (2 * J.DASH)) - 1 do
		local x = -floorX / 2 + (2 * k + 1) * J.DASH
		local clear = true
		for _, c in crossings do
			clear = clear and math.abs(x - c) > J.DASH / 2 + J.CROSSING_LENGTH / 2
		end
		if clear then
			shape("Line", Vector3.new(J.DASH, 0.02, 0.12), Vector3.new(x, 0.01, 0), paint)
		end
	end
	local stripes = math.floor(2 * (nearZ - J.WALK) / (2 * J.STRIPE))
	for _, c in crossings do
		for k = 0, stripes - 1 do
			shape("Crossing", Vector3.new(J.CROSSING_LENGTH, 0.02, J.STRIPE), Vector3.new(c, 0.01, (k - (stripes - 1) / 2) * 2 * J.STRIPE), paint)
		end
	end

	-- ビル。rowFront = 正面の向き（Z）。どれも、大通りか、いちばん外の道を向く
	local rowZ = {
		-(nearZ + depth + J.LANE + depth / 2),
		-(nearZ + depth / 2),
		nearZ + depth / 2,
		nearZ + depth + J.LANE + depth / 2,
	}
	local rowFront = { -1, 1, -1, 1 }
	local tallest = 0
	for r, row in J.ROWS do
		local turn = if rowFront[r] > 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0)
		for b, block in row do
			local left = (b - (blocks + 1) / 2) * (blockWidth + J.CROSS) - widthOf(block) / 2
			for _, key in block do
				local info = J.TYPES[key]
				local w, h = info.w * bay, heightOf(info.floors)
				local x = left + w / 2
				local hit = box("Building_" .. key, Vector3.new(w, h, depth), Vector3.new(x, curb + h / 2, rowZ[r]), info.color, Enum.Material.Concrete, colliders)
				-- lite_ の部品の基準点 = 底のまん中・正面は +Z
				if put("lite_" .. key, CFrame.new(x, curb, rowZ[r]) * turn) then
					hit.Transparency = 1
					hit.CastShadow = false
				end
				tallest = math.max(tallest, curb + h)
				left += w + J.GAP
			end
		end
	end

	-- 乗り物は、上げてある部品を 1/13 に縮めて使う。当たりは、簡単な箱 1 つ（左側通行: 北の車線は +X、南の車線は -X へ進む）
	for _, v in J.VEHICLES do
		local z = v.side * J.VEHICLE_Z
		local turn = if v.side > 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
		if put(v.name, CFrame.new(v.x, 0, z) * turn, J.SCALE) then
			local size = J.VEHICLE_HIT[v.name] * J.SCALE
			local hit = box("Vehicle", size, Vector3.new(v.x, size.Y / 2, z), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, colliders)
			hit.Transparency = 1
			hit.CastShadow = false
		end
	end

	local bounds = { min = Vector3.new(-floorX / 2, -20, -floorZ / 2), max = Vector3.new(floorX / 2, tallest + 40, floorZ / 2) }
	-- 大通りの西のはしから、街の中を向いて出る
	local spawnX = -townX / 2 - J.EDGE / 2
	return bounds, CFrame.lookAt(Vector3.new(spawnX, 0.1, 0), Vector3.new(0, 0.1, 0))
end

return StageJ
