--!strict
-- TOWN-018 段階 J: 1/13 の、福岡のランドマークとビルを飛び回る街の試作（計画の 20・21 章）。
-- ランドマークは、今の街のために作って上げてある部品（ReplicatedStorage.RealBlockLandmarks・assets/studio/build_real_landmarks.luau）。
-- 並びは、とび移るための設計で、実物の場所や向きとはちがう。名前・ロゴはない。
-- 間をうめるビルは 1 棟 = 1 つの軽い部品（lite_<種類>）。部品がまだないときは、同じ大きさの色の箱を出す。
-- 当たり: ランドマークは簡単な形（LandmarkColliders.json・見えない）。ビルは 1 棟に箱 1 つ（屋上の面 = 立てる面。屋上のふちの低い壁は見た目だけ）。

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type Tools = {
	spec: any,
	box: (string, Vector3, Vector3, Color3, Enum.Material, Instance) -> Part,
	put: (string, CFrame, number?) -> boolean,
	shape: (string, Vector3, Vector3, Color3) -> (),
	colliders: Instance,
	visual: Instance,
}

local StageJ = {}

-- ランドマーク 1 つ分の当たりを作る。shapes は街の座標。base = 置く所・向き、townX・townZ = 基準点の街の座標、scale = 何倍にするか
local function addColliders(name: string, shapes: { any }, base: CFrame, townX: number, townZ: number, scale: number, parent: Instance)
	local function at(x: number, y: number, z: number): Vector3
		return Vector3.new(x - townX, y, townZ - z) * scale
	end
	local function solid(part: BasePart, size: Vector3, cf: CFrame)
		part.Name = "Landmark_" .. name
		part.Anchored = true
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 1
		part.Size = size
		part.CFrame = base * cf
		part.Parent = parent
	end
	for _, s in shapes do
		if s.k == "box" then
			local size = Vector3.new(s.x[2] - s.x[1], s.y[2] - s.y[1], s.z[2] - s.z[1]) * scale
			local middle = at((s.x[1] + s.x[2]) / 2, (s.y[1] + s.y[2]) / 2, (s.z[1] + s.z[2]) / 2)
			solid(Instance.new("Part"), size, CFrame.new(middle) * CFrame.Angles(0, math.rad(s.yaw), 0))
		elseif s.k == "cyl" then
			local part = Instance.new("Part")
			part.Shape = Enum.PartType.Cylinder
			solid(part, Vector3.new(s.y[2] - s.y[1], s.d, s.d) * scale, CFrame.new(at(s.at[1], (s.y[1] + s.y[2]) / 2, s.at[2])) * CFrame.Angles(0, 0, math.pi / 2))
		elseif s.k == "prism" then -- 三角柱 = くさび 2 つ（FukuokaAreas の triPrism と同じ向き）
			for _, side in { 1, -1 } do
				-- yaw = 180 なら、とがった先が反対を向く
				local middle = CFrame.new(at(s.at[1], (s.y[1] + s.y[2]) / 2, s.at[2])) * CFrame.Angles(0, math.rad(s.yaw or 0), 0)
				local offset = Vector3.new(side * s.half / 2 * scale, 0, 0)
				local cf = middle * CFrame.fromMatrix(offset, Vector3.new(0, side, 0), Vector3.new(side, 0, 0), Vector3.new(0, 0, -1))
				solid(Instance.new("WedgePart"), Vector3.new(s.y[2] - s.y[1], s.half, s.depth) * scale, cf)
			end
		elseif s.k == "ramp" then
			local a, b = at(s.a[1], s.a[2], s.a[3]), at(s.b[1], s.b[2], s.b[3])
			solid(Instance.new("Part"), Vector3.new(s.w * scale, s.t * scale, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -s.t * scale / 2, 0))
		else
			error("知らない当たりの形: " .. tostring(s.k))
		end
	end
end

function StageJ.build(tools: Tools): ({ min: Vector3, max: Vector3 }, CFrame)
	local Spec, J = tools.spec, tools.spec.STAGE_J
	local box, put, shape, colliders = tools.box, tools.put, tools.shape, tools.colliders
	local bay, curb = Spec.BAY * J.SCALE, Spec.CURB_HEIGHT * J.SCALE
	local depth = J.DEPTH_BAYS * bay
	local ground = J.GROUND
	local nearZ = J.AVENUE / 2
	local roadHalf = nearZ - J.WALK
	local lengthX, centerX = ground.x1 - ground.x0, (ground.x0 + ground.x1) / 2
	local top = 0

	local function heightOf(floors: number): number
		return (Spec.GROUND_FLOOR + (floors - 1) * Spec.FLOOR) * J.SCALE
	end

	-- 床（上の面 = 0）は、すき間のない 1 枚。北と南の地面は、縁石の高さだけ高い 1 枚ずつ
	box("Ground", Vector3.new(lengthX, 4, ground.z1 - ground.z0), Vector3.new(centerX, -2, (ground.z0 + ground.z1) / 2), Color3.fromRGB(74, 76, 80), Enum.Material.Asphalt, colliders)
	for _, z in { { ground.z0, -roadHalf }, { roadHalf, ground.z1 } } do
		box("Sidewalk", Vector3.new(lengthX, curb, z[2] - z[1]), Vector3.new(centerX, curb / 2, (z[1] + z[2]) / 2), Color3.fromRGB(158, 156, 150), Enum.Material.Pavement, colliders)
	end
	-- 横の道は、地面の上の色だけ（当たりなし）
	for _, street in J.STREETS do
		local z0 = street.side * roadHalf
		local z1 = if street.side < 0 then ground.z0 else ground.z1
		shape("Street", Vector3.new(J.CROSS - 2 * J.WALK, 0.02, math.abs(z1 - z0)), Vector3.new(street.x, curb + 0.01, (z0 + z1) / 2), Color3.fromRGB(84, 86, 90))
	end

	-- 横断歩道と、大通りのまん中の線（横断歩道の所だけ引かない）
	local paint = Color3.fromRGB(236, 236, 230)
	for k = 0, math.floor(lengthX / (2 * J.DASH)) - 1 do
		local x = ground.x0 + (2 * k + 1) * J.DASH
		local clear = true
		for _, c in J.CROSSINGS do
			clear = clear and math.abs(x - c) > J.DASH / 2 + J.CROSSING_LENGTH / 2
		end
		if clear then
			shape("Line", Vector3.new(J.DASH, 0.02, 0.12), Vector3.new(x, 0.01, 0), paint)
		end
	end
	local stripes = math.floor(2 * roadHalf / (2 * J.STRIPE))
	for _, c in J.CROSSINGS do
		for k = 0, stripes - 1 do
			shape("Crossing", Vector3.new(J.CROSSING_LENGTH, 0.02, J.STRIPE), Vector3.new(c, 0.01, (k - (stripes - 1) / 2) * 2 * J.STRIPE), paint)
		end
	end

	-- 間をうめるビル。x = 区画のまん中・z = 大通りのまん中から、手前の面まで。front は大通り、back はその反対を向く
	local function row(keys: { string }, x: number, z: number, faceSouth: boolean)
		local width = (#keys - 1) * J.GAP
		for _, key in keys do
			width += J.TYPES[key].w * bay
		end
		local turn = if faceSouth then CFrame.identity else CFrame.Angles(0, math.pi, 0) -- lite_ の部品の正面は +Z（南）
		local left = x - width / 2
		for _, key in keys do
			local info = J.TYPES[key]
			local w, h = info.w * bay, heightOf(info.floors)
			local middle = left + w / 2
			local hit = box("Building_" .. key, Vector3.new(w, h, depth), Vector3.new(middle, curb + h / 2, z), info.color, Enum.Material.Concrete, colliders)
			if put("lite_" .. key, CFrame.new(middle, curb, z) * turn) then
				hit.Transparency = 1
				hit.CastShadow = false
			end
			top = math.max(top, curb + h)
			left += w + J.GAP
		end
	end
	for _, b in J.BLOCKS do
		row(b.front, b.x, b.side * (b.z + depth / 2), b.side < 0)
		row(b.back, b.x, b.side * (b.z + depth + J.LANE + depth / 2), b.side > 0)
	end

	for _, p in J.ROOFTOPS do
		local y = curb + heightOf(p.floors) + p.size.Y / 2
		box("Rooftop", p.size, Vector3.new(p.x, y, p.z), Color3.fromRGB(170, 172, 170), Enum.Material.Concrete, colliders)
	end

	-- ランドマーク。base = 下に置く石の台の大きさ（お城のやぐら。部品は高さ 5 から始まる）
	local Shapes = require(ReplicatedStorage:WaitForChild("RealBlock"):WaitForChild("LandmarkColliders")) :: any
	local library = ReplicatedStorage:FindFirstChild("RealBlockLandmarks")
	local landmarks = 0
	for _, l in J.LANDMARKS do
		local template = library and library:FindFirstChild(l.id)
		if l.kit then -- 作り直した部品。置けたときだけ、当たりを作る（当たりの数字は、部品の基準点から見た studs）
			local base = CFrame.new(l.x, curb, l.z) * CFrame.Angles(0, math.rad(l.turn), 0)
			if put(l.id, base) then
				addColliders(l.id, Shapes[l.id], base, 0, 0, 1, colliders)
				landmarks += 1
				top = math.max(top, curb + J.TALLEST)
				if l.water then -- 浮見堂のまわりの水（見た目だけ。上の面は、地面より少し高い）
					shape("Water", l.water.size, Vector3.new(l.water.x, curb + l.water.size.Y / 2, l.water.z), Color3.fromRGB(58, 120, 138))
				end
			end
		elseif template and template:IsA("Model") then
			local model = template:Clone()
			model:ScaleTo(l.scale)
			local base = CFrame.new(l.x, curb, l.z) * CFrame.Angles(0, math.rad(l.turn), 0)
			model:PivotTo(base)
			model.Parent = tools.visual
			addColliders(l.id, Shapes[l.id], base, template:GetAttribute("TownX") :: number, template:GetAttribute("TownZ") :: number, l.scale, colliders)
			landmarks += 1
			local cf, size = model:GetBoundingBox()
			top = math.max(top, cf.Position.Y + size.Y / 2)
			if l.base then
				box("Base_" .. l.id, l.base, Vector3.new(l.x, curb + l.base.Y / 2, l.z), Color3.fromRGB(150, 146, 136), Enum.Material.Cobblestone, colliders)
			end
		else
			warn(("[RealBlock] ReplicatedStorage.RealBlockLandmarks.%s がない（Edit で assets/studio/build_real_landmarks.luau を流す）"):format(l.id))
		end
	end
	print(("[RealBlock] ランドマーク %d / %d"):format(landmarks, #J.LANDMARKS))

	-- 乗り物。車とバス（kit）は、はじめから 1/13（kit でない物は、1/13 に縮める）。当たりは、簡単な箱 1 つ（左側通行: 北の車線は +X、南の車線は -X へ進む）
	for _, v in J.VEHICLES do
		local z = v.side * J.VEHICLE_Z
		local turn = if v.side > 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
		local scale = if v.kit then 1 else J.SCALE
		if put(v.name, CFrame.new(v.x, 0, z) * turn, scale) then
			local size = J.VEHICLE_HIT[v.name] * scale
			local hit = box("Vehicle", size, Vector3.new(v.x, size.Y / 2, z), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, colliders)
			hit.Transparency = 1
			hit.CastShadow = false
		end
	end

	local bounds = { min = Vector3.new(ground.x0, -20, ground.z0), max = Vector3.new(ground.x1, top + 40, ground.z1) }
	return bounds, CFrame.lookAt(Vector3.new(J.SPAWN_X, 0.1, 0), Vector3.new(0, 0.1, 0))
end

return StageJ
