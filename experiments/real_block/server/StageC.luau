--!strict
-- TOWN-018 段階 C: 約 50 m の通り（計画の 18 章の案 A）。7 階のビル 4 棟・バス 1・車 2・街路樹 8・街灯 3・向かい側の簡単な箱。
-- 置き場所は、Blender の絵（assets/blender/real_block_kit.py の通り）と同じ。ただし床は、両はしを歩けるように 2 枚ずつ（1 枚 3 m）長い。
-- 当たりは、見えない単純な箱だけ（向かい側の箱は、見える箱がそのまま当たり）。木と街灯は縁石の側に置き、点字ブロックと通り道をふさがない。

export type Tools = {
	spec: any,
	box: (string, Vector3, Vector3, Color3, Enum.Material, Instance) -> Part,
	put: (string, CFrame) -> boolean,
	shape: (string, Vector3, Vector3, Color3) -> (),
	colliders: Instance,
}

local StageC = {}

function StageC.build(tools: Tools)
	local Spec, C = tools.spec, tools.spec.STAGE_C
	local box, put, shape, colliders = tools.box, tools.put, tools.shape, tools.colliders
	local road, walk, curb, depth = Spec.ROAD_WIDTH, Spec.SIDEWALK_WIDTH, Spec.CURB_HEIGHT, Spec.BUILDING_DEPTH
	local length = C.GROUND_COUNT * Spec.GROUND_MODULE
	local thick = 4
	local white = Color3.new(1, 1, 1)

	local function hidden(name: string, size: Vector3, center: Vector3)
		local p = box(name, size, center, white, Enum.Material.SmoothPlastic, colliders)
		p.Transparency = 1
		p.CastShadow = false
	end

	-- 床の当たり（車道の上の面 = 0）。北がわ（-Z）は、建物の下まで 1 枚でのばす
	hidden("Road", Vector3.new(length, thick, road), Vector3.new(0, -thick / 2, 0))
	hidden("Sidewalk_North", Vector3.new(length, thick + curb, walk + depth), Vector3.new(0, (curb - thick) / 2, -(road / 2 + (walk + depth) / 2)))
	hidden("Sidewalk_South", Vector3.new(length, thick + curb, walk + depth), Vector3.new(0, (curb - thick) / 2, road / 2 + (walk + depth) / 2))

	local turn = CFrame.Angles(0, math.pi, 0)
	for k = 0, C.GROUND_COUNT - 1 do
		local x = (k + 0.5) * Spec.GROUND_MODULE - length / 2
		put("road_a", CFrame.new(x, 0, -road / 4))
		put("road_a", CFrame.new(x, 0, road / 4) * turn)
		put("sidewalk_a", CFrame.new(x, 0, -(road / 2 + walk / 2)))
		put("sidewalk_a", CFrame.new(x, 0, road / 2 + walk / 2) * turn)
	end

	-- ビル（-Z の側）。当たりは、全部で 1 つの箱（となりとの細いすき間に入れないように）
	local frontZ = -(road / 2 + walk)
	local faceZ = frontZ + Spec.MODULE_FRONT
	local height = Spec.GROUND_FLOOR + C.FLOORS * Spec.FLOOR
	local total = (#C.BUILDINGS - 1) * C.GAP
	for _, b in C.BUILDINGS do
		total += b.bays * Spec.BAY
	end
	hidden("Buildings", Vector3.new(total, height, depth), Vector3.new(0, curb + height / 2, frontZ - depth / 2))
	local left = -total / 2
	for index, b in C.BUILDINGS do
		local width = b.bays * Spec.BAY
		for bay = 0, b.bays - 1 do
			local x = left + (bay + 0.5) * Spec.BAY
			put(if bay == b.bays // 2 then "door_a" else "shop_a", CFrame.new(x, curb, faceZ))
			for floor = 0, C.FLOORS - 1 do
				put(b.wall, CFrame.new(x, curb + Spec.GROUND_FLOOR + floor * Spec.FLOOR, faceZ))
			end
			put("parapet_a", CFrame.new(x, curb + height, faceZ))
		end
		-- うしろの箱は、窓の面より奥から始める（重なってちらつかないように）
		local coreFront, coreBack = faceZ - b.coreBack, frontZ - depth
		shape("Core" .. index, Vector3.new(width - 0.02, height, coreFront - coreBack), Vector3.new(left + width / 2, curb + height / 2, (coreFront + coreBack) / 2), b.color)
		left += width + C.GAP
	end
	-- 建物の下と、両わきの地面（歩道の部品がない所）
	for _, side in { -1, 1 } do
		shape("Lot", Vector3.new(length, curb, depth), Vector3.new(0, curb / 2 - 0.02, side * (road / 2 + walk + depth / 2)), Color3.fromRGB(150, 146, 138))
	end

	-- 向かい側（+Z）は簡単な箱。見える箱が、そのまま当たり
	local far = -C.OPPOSITE_LENGTH / 2
	for index, o in C.OPPOSITE do
		box("Opposite" .. index, Vector3.new(o.width - C.OPPOSITE_GAP, o.height, depth), Vector3.new(far + (o.width - C.OPPOSITE_GAP) / 2, curb + o.height / 2, road / 2 + walk + depth / 2), o.color, Enum.Material.Concrete, colliders)
		far += o.width
	end

	-- 街路樹と街灯（縁石の側）。部品が置けたときだけ、幹と柱の当たりを作る
	local curbZ = -(road / 2 + C.FROM_CURB)
	for k = 0, C.TREES - 1 do
		local x = C.TREE_START + k * C.TREE_STEP
		if put("tree_a", CFrame.new(x, curb, curbZ) * CFrame.Angles(0, k * 1.9, 0)) then
			hidden("Trunk", Vector3.new(1.2, 9, 1.2), Vector3.new(x, curb + 4.5, curbZ))
		end
	end
	for _, x in C.LAMPS do
		if put("lamp_a", CFrame.new(x, curb, curbZ)) then
			hidden("LampPost", Vector3.new(0.9, 28, 0.9), Vector3.new(x, curb + 14, curbZ))
		end
	end

	-- バスと車（左側通行: 北の車線は +X、南の車線は -X へ進む。バスの扉は歩道の側）
	local busZ = -(road / 2 - C.BUS_FROM_CURB)
	if put("bus_a", CFrame.new(C.BUS_X, 0, busZ)) then
		hidden("Bus", Vector3.new(37.5, 9.8, 8.9), Vector3.new(C.BUS_X, 5.8, busZ))
	end
	for _, car in C.CARS do
		local z = car.side * (road / 2 - car.fromCurb)
		local cf = CFrame.new(car.x, 0, z) * (if car.side > 0 then turn else CFrame.identity)
		if put("car_a", cf) then
			hidden("CarBody", Vector3.new(14.1, 2.9, 6.0), Vector3.new(car.x, 1.95, z))
			hidden("CarCabin", Vector3.new(8.6, 1.9, 4.8), (cf * CFrame.new(-1.6, 4.35, 0)).Position)
		end
	end
end

return StageC
