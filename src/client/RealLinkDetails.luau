--!strict
-- EXPAND-AREAS-003: 歩いて近づいた時だけ見える飾り。地面・当たりはサーバーのものを使う。
local Details = {}
local rgb = Color3.fromRGB
local steel = rgb(83, 91, 93)
local glass = rgb(60, 85, 99)
local trim = rgb(196, 194, 182)
local wood = rgb(114, 78, 55)
local V = Vector3.new
local FLOOR = 3.2 / 0.28 -- 階の高さ

local function decorate(p: BasePart): Folder
	local folder = Instance.new("Folder")
	folder.Name = "NearDetails"
	local size = p.Size
	local function add(name: string, at: Vector3, extent: Vector3, color: Color3, material: Enum.Material)
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.CFrame = p.CFrame * CFrame.new(at)
		part.Size = extent
		part.Color = color
		part.Material = material
		part.Parent = folder
	end

	local side = p:GetAttribute("StreetSide")
	local base = p:GetAttribute("Base") -- 坂で地面の下にかくれる高さ
	if typeof(base) == "number" then
		-- 実際の並びの建物。道の側（+X）だけに、階ごとの窓と戸を付ける
		local x = size.X / 2
		local ground = base - size.Y / 2
		local floors = math.clamp(math.round((size.Y - base) / FLOOR), 1, 8)
		local pitch = (size.Y - base) / floors
		for i = 1, floors do
			local y = ground + (i - 0.45) * pitch
			if p.Name == "TownBlock" and i > 1 then
				add("Window", V(x, y, 0), V(0.45, pitch * 0.5, size.Z * 0.86), glass, Enum.Material.SmoothPlastic)
			else
				add("Window", V(x, y, size.Z * 0.24), V(0.45, pitch * 0.42, size.Z * 0.3), glass, Enum.Material.SmoothPlastic)
				if i > 1 then
					add("Window", V(x, y, -size.Z * 0.24), V(0.45, pitch * 0.42, size.Z * 0.3), glass, Enum.Material.SmoothPlastic)
				end
			end
		end
		add("Door", V(x, ground + 3.7, -size.Z * 0.22), V(0.5, 7.4, math.min(4, size.Z * 0.4)), wood, Enum.Material.Wood)
	elseif typeof(side) == "number" then
		local x = side * size.X / 2
		local shop = p.Name == "Shop"
		for _, sign in ipairs({ -1, 1 }) do
			local z = sign * size.Z * 0.27
			local y = if shop then -size.Y * 0.14 else size.Y * 0.21
			local width = size.Z * (if shop then 0.33 else 0.24)
			add("Window", V(x, y, z), V(0.45, size.Y * 0.34, width), glass, Enum.Material.SmoothPlastic)
			add("Mullion", V(x + side * 0.25, y, z), V(0.2, size.Y * 0.34, 0.23), trim, Enum.Material.Metal)
		end
		if not shop then
			add("Sill", V(x, size.Y * 0.03, 0), V(1.65, 0.5, size.Z * 0.85), trim, Enum.Material.Concrete)
			add("SideWindow", V(0, size.Y * 0.18, size.Z / 2), V(size.X * 0.5, size.Y * 0.26, 0.4), glass, Enum.Material.SmoothPlastic)
		end
	elseif p.Name == "Landmark_Gym" then
		local floors = math.max(2, math.round(size.Y / 12))
		local pitch = size.Y / floors
		for i = 1, floors do
			local y = (i - 0.5) * pitch - size.Y / 2
			add("Glazing", V(0, y, size.Z / 2), V(size.X * 0.84, pitch * 0.56, 0.55), glass, Enum.Material.SmoothPlastic)
			add("Balcony", V(0, y + pitch * 0.4, size.Z / 2), V(size.X, 0.75, 4), trim, Enum.Material.Concrete)
		end
		for _, x in ipairs({ -0.28, 0, 0.28 }) do
			add("Pier", V(x * size.X, 0, size.Z / 2), V(0.8, size.Y, 1), steel, Enum.Material.Metal)
		end
	elseif p.Name == "Landmark_Field" then
		for i = -2, 2 do
			add("Row", V(size.X * i * 0.18, size.Y / 2, 0), V(size.X * 0.1, 1.4, size.Z * 0.96), p.Color:Lerp(rgb(65, 93, 48), 0.4), Enum.Material.Grass)
		end
	elseif p.Name == "Landmark_Well" then
		for _, sign in ipairs({ -1, 1 }) do
			add("Rim", V(0, size.Y / 2, sign * (size.Z / 2 - 1)), V(size.X, 1.9, 2), trim, Enum.Material.Slate)
			add("Rim", V(sign * (size.X / 2 - 1), size.Y / 2, 0), V(2, 1.9, size.Z - 4), trim, Enum.Material.Slate)
		end
		add("Spindle", V(0, 8, 0), V(size.X * 1.5, 1, 1), wood, Enum.Material.Wood)
		add("Rope", V(0, 5, 0), V(0.23, 6, 0.23), wood, Enum.Material.Fabric)
	elseif p.Name == "Landmark_Rail" then
		add("Rail", V(0, -2.3, 0), V(0.8, 0.65, size.Z), wood, Enum.Material.Wood)
	elseif p.Name == "Landmark_Pillar" then
		add("Foot", V(0, -size.Y / 2 + 1, 0), V(size.X + 1, 2, size.Z + 1), steel, Enum.Material.Slate)
	elseif p.Name == "Landmark_GateBeam" then
		for i = -2, 2 do
			local drop = 1.9 - 0.25 * math.abs(i)
			add("Rope", V(i * 8, -drop, 0), V(8.2, 0.52, 0.52), rgb(170, 143, 98), Enum.Material.Fabric)
			add("Tassel", V(i * 8, -drop - 1.5, 0), V(0.86, 3, 0.86), trim, Enum.Material.Fabric)
		end
	elseif p.Name == "TownRoad" then
		local edge, from, to = p:GetAttribute("Edge"), p:GetAttribute("Walk0"), p:GetAttribute("Walk1")
		if typeof(from) == "number" and typeof(to) == "number" and to - from > 4 then
			for _, sign in ipairs({ -1, 1 }) do
				if edge == 0 or edge == sign then
					local x, z = sign * size.X / 2, (from + to) / 2
					add("Edge", V(x - sign * 1.2, size.Y / 2, z), V(0.54, 0.09, to - from), trim, Enum.Material.SmoothPlastic)
					add("Walk", V(x + sign * 3.5, 0.2, z), V(7, size.Y, to - from), rgb(162, 159, 151), Enum.Material.Concrete)
				end
			end
		end
	elseif p.Name == "LinkRoad" then
		for _, sign in ipairs({ -1, 1 }) do
			add("Edge", V(sign * (size.X / 2 - 1.2), size.Y / 2, 0), V(0.54, 0.09, size.Z), trim, Enum.Material.SmoothPlastic)
			add("Walk", V(sign * (size.X / 2 + 5), 0, 0), V(10, 0.48, size.Z), rgb(162, 159, 151), Enum.Material.Concrete)
		end
	end
	folder.Parent = p
	return folder
end

local active: { [BasePart]: Folder } = {}
local targets: { [string]: boolean } = {
	Landmark_Gym = true, Landmark_Field = true, Landmark_Well = true, Landmark_Rail = true,
	Landmark_Pillar = true, Landmark_GateBeam = true, LinkRoad = true,
}

local lists: { [Model]: { count: number, parts: { BasePart } } } = {} -- 近くのますの、付ける物の表

local function target(p: BasePart): boolean
	-- せまい道（Edge が無い）には何も付けない
	return targets[p.Name] or p:GetAttribute("StreetSide") ~= nil or p:GetAttribute("Edge") ~= nil
end

-- 呼び出しは既存の 0.25 秒ごとの走査から。大きな路面は端までの距離を使う。
local function distance(p: BasePart, at: Vector3): number
	if p.Name == "LinkRoad" or p.Name == "TownRoad" then
		local q = p.CFrame:PointToObjectSpace(at)
		return V(q.X, q.Y, math.max(0, math.abs(q.Z) - p.Size.Z / 2)).Magnitude
	end
	return (at - p.Position).Magnitude
end

function Details.update(near: { [Model]: boolean }, at: Vector3, metresToStuds: number)
	for p, f in pairs(active) do
		if not p.Parent or not near[p.Parent :: Model] or distance(p, at) > 105 * metresToStuds then
			f:Destroy()
			active[p] = nil
		end
	end
	for m in pairs(lists) do
		if not near[m] then
			lists[m] = nil
		end
	end
	-- 家が多い所でも目の前から出るように、近い順に 4 つずつ
	local waiting: { { p: BasePart, d: number } } = {}
	for m in pairs(near) do
		local children = m:GetChildren()
		local list = lists[m]
		if not list or list.count ~= #children then
			-- 付ける物だけを 1 回えらぶ。部品があとから届いたら、えらび直す
			list = { count = #children, parts = {} }
			for _, p in ipairs(children) do
				if p:IsA("Part") and target(p) then
					table.insert(list.parts, p)
				end
			end
			lists[m] = list
		end
		for _, p in ipairs(list.parts) do
			if not active[p] and p.Parent == m then
				local d = distance(p, at)
				if d <= 80 * metresToStuds and (#waiting < 4 or d < waiting[4].d) then
					local slot = math.min(4, #waiting + 1)
					while slot > 1 and waiting[slot - 1].d > d do
						waiting[slot] = waiting[slot - 1]
						slot -= 1
					end
					waiting[slot] = { p = p, d = d }
				end
			end
		end
	end
	for _, item in ipairs(waiting) do
		active[item.p] = decorate(item.p)
	end
end

return Details
