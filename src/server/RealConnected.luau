-- EXPAND-AREAS-002: 大橋・荒江・春日市・那珂川市・糸島市・糟屋郡を、地図の位置に置いて道でつなぐ。
-- 当たりもサーバーが決める。人から 1 km 以内のますを近い順に少しずつ Workspace へ出し、離れたら ServerStorage へしまう。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local LandmarkBook = require(Shared.LandmarkBook)
local TownScale = require(Shared.TownScale)
local Map = require(Shared.RealLinkMap)
local RealCity = require(script.Parent.RealCity)
local Ground = require(script.Parent.RealLinkGround)
local LinkTown = require(script.Parent.RealLinkTown)
local TownKit = require(script.Parent.TownKit)
local TownScaler = require(script.Parent.TownScaler)
local Town13Expanded = require(script.Parent.Town13Expanded)

local RealConnected = {}

local S = TownScale.S
local HW = Map.HALF_WIDTH
local CHUNK = Map.CHUNK
local WALL = 900
local GRASS = Color3.fromRGB(118, 142, 92)
local ASPHALT = Color3.fromRGB(72, 74, 80)
local PAVE = Color3.fromRGB(170, 166, 158)

local chunks: { any } = {}
local storage: Folder? = nil
local groundHome: Folder? = nil
local roadHome: Folder? = nil

local function part(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, solid: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.CanCollide = solid
	p.CanQuery = solid
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if solid then
		p:SetAttribute("TownCollide", "RealGround")
	end
	p.Parent = parent
	return p
end

local function model(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	-- 出す・しまうはサーバーが決める。出す時は、place の先読みの遠さ（1024 studs）にかかわらず 1 km 先まで届ける
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	return m
end

local function boundsOf(points: { { x: number, z: number } }, pad: number): { x0: number, z0: number, x1: number, z1: number }
	local b = { x0 = math.huge, z0 = math.huge, x1 = -math.huge, z1 = -math.huge }
	for _, p in ipairs(points) do
		b.x0 = math.min(b.x0, p.x - pad)
		b.z0 = math.min(b.z0, p.z - pad)
		b.x1 = math.max(b.x1, p.x + pad)
		b.z1 = math.max(b.z1, p.z + pad)
	end
	return b
end

local function addChunk(name: string, b: any, home: Instance, ground: Model?, content: Model?, create: any?): any
	local c = { name = name, b = b, home = home, ground = ground, content = content, create = create, loaded = false, hold = 0 }
	table.insert(chunks, c)
	if ground then
		ground.Parent = storage
	end
	if content then
		content.Parent = storage
	end
	return c
end

local function tag(m: Model?, c: any)
	if m then
		m:SetAttribute("LinkBounds", Vector3.new(c.b.x0, 0, c.b.z0))
		m:SetAttribute("LinkMax", Vector3.new(c.b.x1, 0, c.b.z1))
	end
end

local function load(c: any)
	if c.loaded then
		return
	end
	if c.create then
		-- 1 つのますが作れなくても、ほかのますの出し入れは続ける
		local ok, err = pcall(c.create, c)
		c.create = nil
		if not ok then
			warn("[RealLinks] " .. c.name .. ": " .. tostring(err))
		end
	end
	tag(c.ground, c)
	tag(c.content, c)
	if c.ground then
		c.ground.Parent = groundHome
	end
	if c.content then
		c.content.Parent = c.home
	end
	c.loaded = true
end

local function unload(c: any)
	if not c.loaded then
		return
	end
	if c.ground then
		c.ground.Parent = storage
	end
	if c.content then
		if c.rebuild then
			c.content:Destroy()
			c.content = nil
			c.create = c.rebuild
		else
			c.content.Parent = storage
		end
	end
	c.loaded = false
end

local function distance(c: any, position: Vector3): number
	local p = RealCity.root():PointToObjectSpace(position)
	local b = c.b
	return Map.rectDistance(p.X, p.Z, b.x0, b.z0, b.x1, b.z1)
end

-- ワープの前に、行き先のすぐ近くだけは今すぐ出す（地面が無い所へ落ちないように）
function RealConnected.bringNear(at: Vector3)
	local changed = false
	for _, c in ipairs(chunks) do
		if distance(c, at) <= 400 then
			c.hold = os.clock() + 15
			if not c.loaded then
				load(c)
				changed = true
			end
		end
	end
	if changed then
		RealCity.clearGroundCache()
	end
end

local function run(holder: Folder)
	while holder.Parent do
		local positions = {}
		for _, player in ipairs(Players:GetPlayers()) do
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") then
				table.insert(positions, hrp.Position)
			end
		end
		local queue = {}
		local changed = false
		local now = os.clock()
		for _, c in ipairs(chunks) do
			local d = math.huge
			for _, pos in ipairs(positions) do
				d = math.min(d, distance(c, pos))
			end
			if c.loaded then
				if d > (c.unloadDistance or Map.UNLOAD) and now >= c.hold then
					unload(c)
					changed = true
				end
			elseif d <= (c.loadDistance or Map.RADIUS) then
				table.insert(queue, { c = c, d = d })
			end
		end
		table.sort(queue, function(a, b)
			if a.d == b.d then
				return a.c.ground ~= nil and b.c.ground == nil
			end
			return a.d < b.d
		end)
		if changed then
			RealCity.clearGroundCache()
		end
		local i = 1
		while i <= #queue do
			local started = os.clock()
			local count = 0
			while i <= #queue and count < 3 do
				local c = queue[i].c
				i += 1
				if not c.loaded then
					load(c)
					count += 1
					changed = true
				end
				if os.clock() - started > 0.008 then
					break
				end
			end
			if changed then
				RealCity.clearGroundCache()
				changed = false
			end
			task.wait()
			if not holder.Parent then
				return
			end
		end
		local loaded = 0
		for _, c in ipairs(chunks) do
			if c.loaded then
				loaded += 1
			end
		end
		holder:SetAttribute("LoadedChunks", loaded)
		holder:SetAttribute("Chunks", #chunks)
		task.wait(0.25)
	end
end

-- 見た目は従来の 1 km。新たに歩ける遠景の当たりだけを近距離で出す。
local function ringCollisions(area, shell, frame)
	for key, group in pairs(area.grid.groups) do
		local bounds = {
			x0 = area.x + group.x0 * Map.M, z0 = area.z + group.z0 * Map.M,
			x1 = area.x + group.x1 * Map.M, z1 = area.z + group.z1 * Map.M,
		}
		local name = "RingBoxes_" .. area.id .. "_" .. key
		local chunk = addChunk(name, bounds, shell, nil, nil, function(c)
			local content = model(name)
			for _, box in ipairs(group.boxes) do
				local x, z, w, d, h, yaw = table.unpack(box)
				local base = frame * Ground.incline(area.grid, x, z)
				local cf = base * CFrame.new(Vector3.new(x, h / 2, z) * Map.M) * CFrame.Angles(0, math.rad(yaw), 0)
				local p = part(content, "RingBox", cf, Vector3.new(w, h, d) * Map.M, PAVE, Enum.Material.Concrete, true)
				p.Transparency = 1
				p:SetAttribute("TownCollide", nil)
			end
			c.content = content
		end)
		chunk.loadDistance = 120 * Map.M
		chunk.unloadDistance = 160 * Map.M
	end
end

-- 街の地面の高さ（街の Ground だけを見る）
local function cityY(x: number, z: number): (number?, boolean)
	local city = Workspace:FindFirstChild("Fukuoka")
	local ground = city and city:FindFirstChild("Ground")
	if not ground then
		return nil, false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { ground }
	params.RespectCanCollide = true
	local p = RealCity.root() * Vector3.new(x, 0, z)
	local hit = Workspace:Raycast(Vector3.new(p.X, 2000, p.Z), Vector3.new(0, -5000, 0), params)
	if not hit then
		return nil, false
	end
	return hit.Position.Y, string.find(string.lower(hit.Instance.Name), "water", 1, true) ~= nil
end

-- Ground raycasts miss buildings in the last few studs of the city.
-- Include deferred cells before they enter Workspace, and reserve an approach
-- on both sides of the seam for a character walking in either direction.
local function southObstacles(root: CFrame, edge: number)
	local city = Workspace:FindFirstChild("Fukuoka")
	local kit = ServerStorage:FindFirstChild("RealCity")
	local obstacles = {}
	local function scan(folder: Instance?)
		if not folder then
			return
		end
		for _, cell in ipairs(folder:GetChildren()) do
			if cell:IsA("Model") then
				local cf, size = cell:GetBoundingBox()
				if math.abs(root:PointToObjectSpace(cf.Position).Z - edge) > size.Magnitude / 2 + 64 then
					continue
				end
			end
			local parts = if cell:IsA("BasePart") then { cell } else cell:GetDescendants()
			for _, p in ipairs(parts) do
				if not p:IsA("BasePart") or not p.CanCollide then
					continue
				end
				local cf, half = root:ToObjectSpace(p.CFrame), p.Size / 2
				local dx = cf.RightVector:Abs() * half.X + cf.UpVector:Abs() * half.Y + cf.LookVector:Abs() * half.Z
				local q = cf.Position
				if q.Z + dx.Z >= edge - 64 and q.Z - dx.Z <= edge + 16 then
					table.insert(obstacles, { x = q.X, half = dx.X, top = p.Position.Y + dx.Y, bottom = p.Position.Y - dx.Y, cf = p.CFrame, extent = half })
				end
			end
		end
	end
	scan(city and city:FindFirstChild("Cells"))
	scan(kit and kit:FindFirstChild("Later"))
	scan(city and city:FindFirstChild("Landmarks"))
	-- REAL-RAIL-HWY-001: 線路と都市高速の柱の前に、入口を開けない
	scan(Workspace:FindFirstChild("RealLines"))
	scan(city and city:FindFirstChild("RailFar"))
	return obstacles
end

-- Broad-phase axis-aligned boxes include corners that are not occupied by
-- rotated buildings. Test the short walking approach in each part's own frame.
local function blockedApproach(obstacles, root: CFrame, edge: number, x: number, y: number, pad: number)
	local from = root * Vector3.new(x, 0, edge - 30)
	local to = root * Vector3.new(x, 0, edge + 16)
	local start = Vector3.new(from.X, y + 2.5, from.Z)
	local finish = Vector3.new(to.X, y + 2.5, to.Z)
	for _, box in ipairs(obstacles) do
		if math.abs(x - box.x) < box.half + 18 and box.top > y + 0.5 and box.bottom < y + 9 then
			local a = box.cf:PointToObjectSpace(start)
			local d = box.cf:PointToObjectSpace(finish) - a
			local h = box.extent + Vector3.new(pad, 1.5, pad)
			local lo, hi = 0, 1
			for _, axis in ipairs({ "X", "Y", "Z" }) do
				if math.abs(d[axis]) < 1e-6 then
					if math.abs(a[axis]) > h[axis] then
						lo, hi = 1, 0
						break
					end
				else
					local t1 = (-h[axis] - a[axis]) / d[axis]
					local t2 = (h[axis] - a[axis]) / d[axis]
					lo, hi = math.max(lo, math.min(t1, t2)), math.min(hi, math.max(t1, t2))
					if lo > hi then break end
				end
			end
			if lo <= hi then
				return true
			end
		end
	end
	return false
end

-- Reserve the same clear width at both barriers and on the sloped deck.
-- Test overlapping lanes from the middle out to avoid opening into a facade.
local function clearWidth(obstacles, root: CFrame, edge: number, x: number, y: number): number
	if blockedApproach(obstacles, root, edge, x, y, 4) then
		return 0
	end
	local half = 4
	for offset = 8, HW, 8 do
		for _, side in ipairs({ -1, 1 }) do
			local at = x + side * offset
			if blockedApproach(obstacles, root, edge, at, y, 4) then
				return half
			end
			local ground, wet = cityY(at, edge - 12)
			if not ground or wet or math.abs(ground - y) >= 3 then
				return half
			end
		end
		half = offset + 4
	end
	return math.min(half, HW)
end

local function storeSource(id: string): (Model?, any?)
	local kit = ServerStorage:FindFirstChild("RealCity")
	local all = kit and kit:FindFirstChild("Areas")
	local src = all and all:FindFirstChild(id)
	if not src then
		return nil, nil
	end
	if src:IsA("Model") then
		local half, front = src:GetAttribute("Half"), src:GetAttribute("Front")
		local radius, labelY = src:GetAttribute("Radius"), src:GetAttribute("LabelY")
		if type(half) == "number" and half > 0 and typeof(front) == "Vector3" and type(radius) == "number" and type(labelY) == "number" then
			return src, { half = half, far = src:GetAttribute("Far"), front = front, radius = radius, labelY = labelY }
		end
	end
	warn("[RealAreas] " .. id .. ": ServerStorage.RealCity.Areas の形がおかしいので、仮の町を作る")
	return nil, nil
end

-- Keep the four original store planes in the centre and tile the new perimeter.
local function expandStore(a, district)
	local grid = a.grid
	local core = 250 * Map.M
	local axis, rows = {}, {}
	for i = -4, 4 do
		table.insert(axis, i * core)
	end
	for j, z in ipairs(axis) do
		local row = {}
		for _, x in ipairs(axis) do
			local y = Ground.height(grid, math.clamp(x, -core, core), math.clamp(z, -core, core))
			table.insert(row, y)
		end
		rows[j] = row
	end
	grid.x, grid.z, grid.rows, grid.groups = axis, table.clone(axis), rows, nil
	a.district = district
	a.entries = {}
	a.hx, a.hz = 1000 * Map.M, 1000 * Map.M
	a.info.far = nil
	a.trimFar = true
end

-- An interrupted/manual import can leave a folder or cell without the
-- metadata produced by preview.luau. Check both packs before moving either
-- district; a bad pack must not abort the connected-area build.
local function districtReady(district: Instance?): boolean
	if not district or not district:IsA("Folder") then
		return false
	end
	local cells = district:GetChildren()
	if #cells == 0 then
		return false
	end
	for _, cell in ipairs(cells) do
		local lo, hi = cell:GetAttribute("Min"), cell:GetAttribute("Max")
		if not cell:IsA("StringValue") or typeof(lo) ~= "Vector3" or typeof(hi) ~= "Vector3" then
			return false
		end
		for _, value in ipairs({ lo.X, lo.Z, hi.X, hi.Z }) do
			if value ~= value or math.abs(value) == math.huge then
				return false
			end
		end
		if lo.X > hi.X or lo.Z > hi.Z then
			return false
		end
	end
	return true
end

local function canExpandStore(a, district)
	return a and a.info and a.elevation and a.grid and a.grid.packed and districtReady(district)
end

local function districtChunks(a, shell, frame)
	for _, cell in ipairs(a.district:GetChildren()) do
		local lo, hi = cell:GetAttribute("Min"), cell:GetAttribute("Max")
		local bounds = { x0 = a.x + lo.X * Map.M, z0 = a.z + lo.Z * Map.M,
			x1 = a.x + hi.X * Map.M, z1 = a.z + hi.Z * Map.M }
		local name = "Plateau_" .. a.id .. "_" .. cell.Name
		local chunk = addChunk(name, bounds, shell, nil, nil, function(c)
			local content = model(name)
			content:SetAttribute("NearDetails", true)
			for _, row in ipairs(HttpService:JSONDecode(cell.Value)) do
				local x, z, w, d, h, yaw = table.unpack(row)
				local sx, sz = Ground.slope(a.grid, x * Map.M, z * Map.M)
				local origin = Vector3.new(x * Map.M, Ground.height(a.grid, x * Map.M, z * Map.M), z * Map.M)
				local turn = CFrame.Angles(0, math.rad(yaw), 0)
				if h == 0 then
					local east = Vector3.new(1, sx, 0).Unit
					local up = Vector3.new(-sx, 1, -sz).Unit
					local cf = frame * CFrame.fromMatrix(origin, east, up, east:Cross(up)) * turn
					part(content, "PlateauRoad", cf * CFrame.new(0, 0.08, 0),
						Vector3.new(w * Map.M, 0.12, d * Map.M), ASPHALT, Enum.Material.Asphalt, false)
				else
					local color = if h > 15 then Color3.fromRGB(175, 183, 188) else Color3.fromRGB(200, 191, 174)
					-- Keep walls vertical and extend the foundation to the downhill edge.
					local rise = turn.RightVector:Dot(Vector3.new(sx, 0, sz))
					local run = turn.LookVector:Dot(Vector3.new(sx, 0, sz))
					local footing = (math.abs(rise) * w + math.abs(run) * d) * Map.M / 2
					local cf = frame * CFrame.new(origin + Vector3.new(0, (h * Map.M - footing) / 2, 0)) * turn
					local size = Vector3.new(w * Map.M, h * Map.M + footing, d * Map.M)
					local p = part(content, "PlateauBuilding", cf, size, color, Enum.Material.Concrete, true)
					p:SetAttribute("TownCollide", nil)
					if math.min(w, d) >= 5 then
						p:SetAttribute("StreetSide", 1)
						p:SetAttribute("Base", footing)
					end
				end
			end
			c.content = content
		end)
		chunk.rebuild = chunk.create
		chunk.loadDistance = 230 * Map.M
		chunk.unloadDistance = 285 * Map.M
	end
end

local function layout(rows: { any }): ({ [string]: any }, { any })
	local areas = {}
	local order = {}
	local kit = ServerStorage:FindFirstChild("RealCity")
	for _, row in ipairs(rows) do
		local geo = Map.GEO[row.id]
		if geo and Map.has(row.id) then
			local x, z = Map.toTable(geo.lat, geo.lon)
			-- 組み立て時に写しへ入れた緯度・標高 m・経度。古いパックは従来の位置と高さ。
			local point = kit and kit:GetAttribute("Link_" .. row.id)
			local elevation = nil
			if typeof(point) == "Vector3" then
				x, z = Map.toTable(point.X, point.Z)
				elevation = point.Y * Map.M
			end
			local src, info = nil, nil
			if row.store then
				src, info = storeSource(row.id)
			end
			local a: any = { id = row.id, row = row, x = x, z = z, elevation = elevation, src = src, info = info, open = {} }
			if info then
				a.hx, a.hz = info.half + 160, info.half + 160
				a.rx, a.rz = info.half + 80, info.half + 80
			else
				a.hx, a.hz = 30 * S, 32 * S
				a.rx, a.rz = 25 * S, 27 * S
			end
			a.grid = Ground.read(kit, row.id, src ~= nil, Map.M)
			if a.grid then
				a.hx, a.hz = 250 * Map.M, 250 * Map.M
				if not row.store then
					a.town = LinkTown.read(kit, row.id, Map.M)
				end
			end
			areas[row.id] = a
			table.insert(order, a)
		end
	end
	local ohashi, arae = ServerStorage:FindFirstChild("Plateau_ohashi"), ServerStorage:FindFirstChild("Plateau_arae")
	if canExpandStore(areas.ohashi, ohashi) and canExpandStore(areas.arae, arae) then
		expandStore(areas.ohashi, ohashi)
		expandStore(areas.arae, arae)
	elseif ohashi or arae then
		warn("[RealAreas] PLATEAU district pair incomplete: use original store layout")
	end
	Map.placeAdjacent(areas)
	-- In a compact row, distant decorative meshes from an old store pack
	-- may overlap an actual neighbouring district. Keep the core intact.
	for _, a in ipairs(order) do
		if a.info and type(a.info.far) == "number" and a.info.far > math.max(a.hx, a.hz) then
			a.trimFar = true
			a.info.far = nil
			if a.grid then a.grid.groups = nil end
		end
		-- All district edges meet at a common playing height. Interior samples
		-- (including the gym's local terrain) retain their original relief.
		local grid = a.grid
		if grid then
			for j, row in ipairs(grid.rows) do
				for i = 1, #row do
					if i == 1 or i == #row or j == 1 or j == #grid.rows then
						row[i] = 0
					end
				end
			end
		end
	end
	return areas, order
end

-- 今までのワープだけのエリア（太宰府など）は、つないだ地域より東へ動かす
function RealConnected.legacyHi(rows: { any }, hi: Vector3): Vector3
	if not Map.enabled() then
		return hi
	end
	local areas = layout(rows)
	local root = RealCity.root()
	local maxX = hi.X
	for _, a in pairs(areas) do
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				local p = root * Vector3.new(a.x + sx * a.hx, 0, a.z + sz * a.hz)
				maxX = math.max(maxX, p.X)
			end
		end
	end
	return Vector3.new(maxX + 3000, hi.Y, hi.Z)
end

function RealConnected.build(rows: { any }, parent: Instance, fit: (Model, number, number) -> (), collect: (Instance, string) -> ()): number
	if not Map.enabled() then
		return 0
	end
	local root = RealCity.root()
	local rot = root.Rotation
	local Z = Config.FUKUOKA_TOWN.REALMAP.SIZE
	local areas, order = layout(rows)

	local st = Instance.new("Folder")
	st.Name = "RealLinksStored"
	st.Parent = ServerStorage
	storage = st
	local holder = Instance.new("Folder")
	holder.Name = "RealLinks"
	holder.Parent = Workspace
	local gh = Instance.new("Folder")
	gh.Name = "Ground"
	gh.Parent = holder
	groundHome = gh
	local rh = Instance.new("Folder")
	rh.Name = "Roads"
	rh.Parent = holder
	roadHome = rh

	local function world(x: number, y: number, z: number): Vector3
		local p = root * Vector3.new(x, 0, z)
		return Vector3.new(p.X, y, p.Z)
	end
	local function flat(x: number, y: number, z: number): CFrame
		return CFrame.new(world(x, y, z)) * rot
	end

	-- 街を出る所。水の上や地面の無い所なら、ぎわに沿ってずらす
	local heights = {}
	local obstacles = southObstacles(root, Z.z1)
	for _, id in ipairs(Map.ORDER) do
		local a = areas[id]
		if a then
			local shifts = if a.district then { -a.hx * 0.48, 0, a.hx * 0.48 } else { 0 }
			for _, shift in ipairs(shifts) do
				local best = nil
				for _, offset in ipairs({ 0, 40, -40, 80, -80, 120, -120, 20, -20, 60, -60, 100, -100, 160, -160 }) do
					local x = a.x + shift + offset * Map.M
					if math.abs(x-a.x) > a.hx-HW-12 or x < Z.x0+HW+4 or x > Z.x1-HW-4 then
						continue
					end
					local nearY, water = cityY(x, Z.z1 - 12)
					local innerY, wet = cityY(x, Z.z1 - 60)
					if not nearY or not innerY or water or wet or math.abs(nearY-innerY) >= 5 then
						continue
					end
					local clear = clearWidth(obstacles, root, Z.z1, x, nearY)
					if clear >= 12 and (not best or clear > best.half) then
						best = { x = x, y = nearY, half = clear }
						if clear == HW then break end
					end
				end
				if best then
					table.insert(a.entries, best)
					table.insert(heights, best.y)
				end
			end
		end
	end
	table.sort(heights)
	local baseY = if #heights > 0 then heights[math.ceil(#heights/2)] else root.Position.Y
	-- Use a shared edge height so neighbour crossings stay level. A city
	-- entrance that would need a long/steep ramp is not opened; the short
	-- east-west neighbourhood network is still available.
	for _, a in ipairs(order) do
		local safe = {}
		for _, gate in ipairs(a.entries) do
			if math.abs(gate.y - baseY) <= Map.SEAM * 0.3 then
				table.insert(safe, gate)
			end
		end
		a.entries = safe
		if #safe == 0 then warn("[RealAreas] compact layout: no dry city entrance for " .. a.id) end
	end
	local routes = Map.routes(areas)

	local built: { [string]: any } = {}
	local n = 0
	local towns = 0
	for _, a in ipairs(order) do
		local ok, err = pcall(function()
			local row = a.row
			local id = a.id
			local areaY = baseY
			local frame = flat(a.x, areaY, a.z)
			local content = Instance.new("Model")
			local frontLocal: Vector3
			local lookLocal: Vector3
			if a.src then
				content = (a.src :: Model):Clone()
				if a.district or a.trimFar then
					for _, child in ipairs(content:GetChildren()) do
						if child.Name == "Ring" then
							child:Destroy()
						end
					end
				end
				frontLocal = a.info.front
				lookLocal = if frontLocal.Magnitude > 0.01 then -frontLocal.Unit else Vector3.new(0, 0, -1)
			else
				local K = TownKit.new(0, 0)
				local folder = K.folder(content, "Town13Expanded")
				local made = Town13Expanded.buildReal(K, folder, id, a.town ~= nil)
				TownScaler.apply(content, 0, 0)
				fit(content, 0, 0)
				frontLocal = Vector3.new(0, 0, 26 * S)
				lookLocal = Vector3.new(0, 0, -1)
				a.made = made
				if row.store then
					print("[RealAreas] " .. id .. ": 組み立てた形が無いので、コードで仮の町を作った")
				end
			end

			-- エリアのまわりを一周する道。4 方の口と、中の道をつなぐ
			local ring = Instance.new("Folder")
			ring.Name = "RingRoad"
			ring.Parent = content
			local function ringRoad(x0: number, z0: number, x1: number, z1: number)
				local len = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
				local count = math.max(1, math.ceil(len / 2000))
				for i = 1, count do
					local t0, t1 = (i - 1) / count, i / count
					local ax, az = x0 + (x1 - x0) * t0, z0 + (z1 - z0) * t0
					local bx, bz = x0 + (x1 - x0) * t1, z0 + (z1 - z0) * t1
					local alongX = math.abs(x1 - x0) > math.abs(z1 - z0)
					local l = len / count + 40
					part(ring, "Road_Ring", CFrame.new((ax + bx) / 2, 0.45, (az + bz) / 2),
						if alongX then Vector3.new(l, 0.5, 40) else Vector3.new(40, 0.5, l), ASPHALT, Enum.Material.Asphalt, false)
				end
			end
			local rx, rz = a.rx, a.rz
			if not a.district then
				ringRoad(-rx, -rz, rx, -rz)
				ringRoad(-rx, rz, rx, rz)
				ringRoad(-rx, -rz, -rx, rz)
				ringRoad(rx, -rz, rx, rz)
				ringRoad(0, -a.hz, 0, -rz)
			ringRoad(0, rz, 0, a.hz)
				ringRoad(-a.hx, 0, -rx, 0)
				ringRoad(rx, 0, a.hx, 0)
			end
			if not a.src then
				-- 中の横道（街の座標 z = -7〜-4.5）と中央の道へ
				if not a.town then
					local cross = 5.75 * S
					ringRoad(-rx, cross, -19 * S, cross)
					ringRoad(19 * S, cross, rx, cross)
				end
				ringRoad(0, rz, 0, 26 * S)
			end

			if row.store then
				local card = LandmarkBook.get(row.store) :: any
				assert(card, "名所の文が無い")
				local at = if a.info then frontLocal * 0.62 + Vector3.new(0, a.info.labelY, 0) else Vector3.new(0, 12, -14 * S + 40)
				local label = part(content, "RealLabel_" .. row.store, CFrame.new(at), Vector3.one * 0.2, PAVE, Enum.Material.SmoothPlastic, false)
				label.Transparency = 1
				label:SetAttribute("LandmarkId", row.store)
				label:SetAttribute("LabelText", card.name)
				CollectionService:AddTag(label, "LandmarkTag")
			end

			-- エリアのまわりの壁。道がつながる口だけ開ける
			a.openings = {}
			local function open(side, point, half)
				a.open[side] = true
				local at = if side == "N" or side == "S" then point.x-a.x else point.z-a.z
				a.openings[side] = a.openings[side] or {}
				table.insert(a.openings[side], { at = at, half = half or HW })
			end
			for _, r in ipairs(routes) do
				if r.a == id then open(r.aside, r.points[1], r.entryHalf) end
				if r.b == id then open(r.bside, r.points[#r.points], r.entryHalf) end
			end
			-- A short paved approach into the existing ring road marks each
			-- actual opening in the smaller towns. Full PLATEAU districts
			-- retain their original street meshes instead.
			if not a.district then
				for side, openings in pairs(a.openings) do
					for _, gate in ipairs(openings) do
						if side == "N" or side == "S" then
							local sign = if side == "N" then -1 else 1
							local inner = sign * math.min(rz, a.hz - 4)
							ringRoad(gate.at, sign * a.hz, gate.at, inner)
							local x = math.clamp(gate.at, -rx, rx)
							if math.abs(x-gate.at) > 1 then ringRoad(gate.at, inner, x, inner) end
						else
							local sign = if side == "W" then -1 else 1
							local inner = sign * math.min(rx, a.hx - 4)
							ringRoad(sign * a.hx, gate.at, inner, gate.at)
							local z = math.clamp(gate.at, -rz, rz)
							if math.abs(z-gate.at) > 1 then ringRoad(inner, gate.at, inner, z) end
						end
					end
				end
			end
			local wallsFolder = Instance.new("Folder")
			wallsFolder.Name = "AreaAround"
			wallsFolder.Parent = content
			local function wallSide(side: string)
				local horizontal = side == "N" or side == "S"
				local half = if horizontal then a.hx + 4 else a.hz + 4
				local intervals = {}
				local left = -half
				local openings = a.openings[side] or {}
				table.sort(openings, function(a,b) return a.at < b.at end)
				for _, gate in ipairs(openings) do
					local lo, hi = math.max(-half, gate.at-gate.half), math.min(half, gate.at+gate.half)
					if lo > left then table.insert(intervals, { left, lo }) end
					left = math.max(left, hi)
				end
				if left < half then table.insert(intervals, { left, half }) end
				for _, iv in ipairs(intervals) do
					local len = iv[2] - iv[1]
					local count = math.max(1, math.ceil(len / 2000))
					for i = 1, count do
						local l = len / count
						local t = iv[1] + (i - 0.5) * l
						local x = if horizontal then t else (if side == "E" then a.hx + 2 else -a.hx - 2)
						local z = if horizontal then (if side == "S" then a.hz + 2 else -a.hz - 2) else t
						local w = part(wallsFolder, "AreaWall", CFrame.new(x, WALL / 2 - 20, z),
							if horizontal then Vector3.new(l, WALL, 4) else Vector3.new(4, WALL, l), GRASS, Enum.Material.SmoothPlastic, true)
						w.Transparency = 1
						w.CanQuery = false
						w:SetAttribute("TownCollide", nil)
					end
				end
			end
			for _, side in ipairs({ "N", "S", "W", "E" }) do
				wallSide(side)
			end

			if a.grid then
				Ground.fit(a.grid, content)
				frontLocal += Vector3.new(0, Ground.height(a.grid, frontLocal.X, frontLocal.Z), 0)
			end
			if a.town then
				-- 広場・着く所の道・一周の道・4 つの出口への道には、建物を置かない
				local keep = {}
				for _, k in ipairs(Town13Expanded.REAL_KEEP) do
					table.insert(keep, { x0 = k.x0 * S, x1 = k.x1 * S, z0 = -k.z1 * S, z1 = -k.z0 * S, plaza = k.plaza })
				end
				local function clear(x0: number, z0: number, x1: number, z1: number)
					table.insert(keep, { x0 = x0 - 28, x1 = x1 + 28, z0 = z0 - 28, z1 = z1 + 28 })
				end
				clear(-rx, -rz, rx, -rz)
				clear(-rx, rz, rx, rz)
				clear(-rx, -rz, -rx, rz)
				clear(rx, -rz, rx, rz)
				clear(0, -a.hz, 0, -rz)
				clear(0, rz, 0, a.hz)
				clear(-a.hx, 0, -rx, 0)
				clear(rx, 0, a.hx, 0)
				for side, openings in pairs(a.openings) do
					for _, gate in ipairs(openings) do
						local t, pad = gate.at, gate.half + 8
						if side == "N" then
							clear(t-pad, -a.hz, t+pad, -a.hz+96)
						elseif side == "S" then
							clear(t-pad, a.hz-96, t+pad, a.hz)
						elseif side == "W" then
							clear(-a.hx, t-pad, -a.hx+96, t+pad)
						else
							clear(a.hx-96, t-pad, a.hx, t+pad)
						end
					end
				end
				local parts, placed = LinkTown.build(a.town, a.grid, content, keep, Town13Expanded.theme(id), RealCity.breathe)
				print(("[RealLinks] %s: 道と建物 %d 部品（建物 %d）"):format(id, parts, placed))
				towns += 1
			end
			content.WorldPivot = CFrame.new()
			content:PivotTo(frame)

			local shell = Instance.new("Model")
			shell.Name = "Area_" .. id
			shell.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			shell:SetAttribute("AreaId", id)
			shell:SetAttribute("Connected", true)
			shell:SetAttribute("Fallback", row.store ~= nil and a.src == nil)
			collect(content, id)
			local boxes = content:FindFirstChild("Boxes")
			if boxes then
				boxes.Parent = shell
			end

			local ab = { x0 = a.x - a.hx, z0 = a.z - a.hz, x1 = a.x + a.hx, z1 = a.z + a.hz }
			local color = if a.src then PAVE else GRASS
			local material = if a.src then Enum.Material.Concrete else Enum.Material.Grass
			if a.grid then
				local cells = {}
				local function groupAt(x0: number, z0: number, x1: number, z1: number)
					local key = math.floor((x0 + x1) / (2 * CHUNK) + 0.5) .. "_" .. math.floor((z0 + z1) / (2 * CHUNK) + 0.5)
					local cell = cells[key]
					if not cell then
						cell = { ground = model("Ground_" .. id .. "_" .. key),
							b = { x0 = math.huge, z0 = math.huge, x1 = -math.huge, z1 = -math.huge } }
						cells[key] = cell
					end
					local b = cell.b
					b.x0, b.z0 = math.min(b.x0, a.x + x0), math.min(b.z0, a.z + z0)
					b.x1, b.z1 = math.max(b.x1, a.x + x1), math.max(b.z1, a.z + z1)
					return cell.ground
				end
				Ground.build(a.grid, frame, groupAt, color, material)
				for key, cell in pairs(cells) do
					addChunk("AreaGround_" .. id .. "_" .. key, cell.b, shell, cell.ground, nil, nil)
				end
				if a.district then
					districtChunks(a, shell, frame)
				elseif a.grid.groups then
					ringCollisions(a, shell, frame)
				end
			else
				local ground = model("Ground_" .. id)
				local nx, nz = math.ceil(a.hx * 2 / 2000), math.ceil(a.hz * 2 / 2000)
				local gw, gd = a.hx * 2 / nx, a.hz * 2 / nz
				for i = 1, nx do
					for j = 1, nz do
						part(ground, "AreaLand", frame * CFrame.new(-a.hx + (i - 0.5) * gw, -2, -a.hz + (j - 0.5) * gd),
							Vector3.new(gw, 4, gd), color, material, true)
					end
				end
				addChunk("AreaGround_" .. id, ab, shell, ground, nil, nil)
			end

			-- パックの遠景は歩ける範囲より広い。外周の道路と建物の下にも地面を敷く。
			-- 接続路の幅は空け、下り坂をふさがない。境界の外は見た目だけ。
			local far = a.info and a.info.far
			if type(far) == "number" and far > math.max(a.hx, a.hz) then
				local function apron(x0: number, z0: number, x1: number, z1: number)
					local nx = math.ceil((x1 - x0) / 2000)
					local nz = math.ceil((z1 - z0) / 2000)
					local w, d = (x1 - x0) / nx, (z1 - z0) / nz
					for i = 1, nx do
						for j = 1, nz do
							local at = CFrame.new(x0 + (i - 0.5) * w, -0.5, z0 + (j - 0.5) * d)
							if a.grid then
								at = Ground.incline(a.grid, at.X, at.Z) * at
							end
							part(content, "AreaBackdrop", frame * at, Vector3.new(w, 1, d), PAVE, Enum.Material.Concrete, false)
						end
					end
				end
				for _, sign in ipairs({ -1, 1 }) do
					local northSouth = if sign < 0 then "N" else "S"
					local eastWest = if sign < 0 then "W" else "E"
					local gapX = if a.open[northSouth] then HW else 0
					local gapZ = if a.open[eastWest] then HW else 0
					local lo = if sign < 0 then -far else a.hz
					local hi = if sign < 0 then -a.hz else far
					apron(-far, lo, -gapX, hi)
					apron(gapX, lo, far, hi)
					lo = if sign < 0 then -far else a.hx
					hi = if sign < 0 then -a.hx else far
					apron(lo, -a.hz, hi, -gapZ)
					apron(lo, gapZ, hi, a.hz)
				end
			end

			-- 中身をますに分ける。同じ建物の部品は同じますに入れる
			local groups: { [string]: any } = {}
			local byBuilding: { [string]: string } = {}
			local list = {}
			for _, d in ipairs(content:GetDescendants()) do
				if d:IsA("BasePart") then
					local nested = false
					local up = d.Parent
					while up and up ~= content do
						if up:IsA("BasePart") then
							nested = true
							break
						end
						up = up.Parent
					end
					if not nested then
						table.insert(list, d)
					end
				end
			end
			-- 壁は、その口や長さにかかわらず、エリア全体と同じますにする
			for _, d in ipairs(list) do
				local p = d :: BasePart
				local q = root:PointToObjectSpace(p.Position)
				local idTown = p:GetAttribute("TownId")
				local key = math.floor((q.X - ab.x0) / CHUNK) .. "_" .. math.floor((q.Z - ab.z0) / CHUNK)
				if p.Name == "AreaWall" then
					key = "walls"
				elseif type(idTown) == "string" then
					key = byBuilding[idTown] or key
					byBuilding[idTown] = key
				end
				local g = groups[key]
				if not g then
					g = { m = model("Content_" .. id .. "_" .. key), parts = {}, b = { x0 = math.huge, z0 = math.huge, x1 = -math.huge, z1 = -math.huge } }
					groups[key] = g
				end
				p.Parent = g.m
				local radius = p.Size.Magnitude / 2
				g.b.x0 = math.min(g.b.x0, q.X - radius)
				g.b.x1 = math.max(g.b.x1, q.X + radius)
				g.b.z0 = math.min(g.b.z0, q.Z - radius)
				g.b.z1 = math.max(g.b.z1, q.Z + radius)
			end
			for key, g in pairs(groups) do
				if key == "walls" then
					g.b = ab
				elseif not a.src then
					g.m:SetAttribute("NearDetails", true)
				end
				addChunk("Area_" .. id .. "_" .. key, g.b, shell, nil, g.m, nil)
			end
			content:Destroy()
			shell.Parent = parent

			local wx0, wz0, wx1, wz1 = math.huge, math.huge, -math.huge, -math.huge
			for _, sx in ipairs({ -1, 1 }) do
				for _, sz in ipairs({ -1, 1 }) do
					local p = frame * Vector3.new(sx * a.hx, 0, sz * a.hz)
					wx0, wx1 = math.min(wx0, p.X), math.max(wx1, p.X)
					wz0, wz1 = math.min(wz0, p.Z), math.max(wz1, p.Z)
				end
			end
			local center = frame.Position
			local spots = {}
			if row.store then
				table.insert(spots, { id = row.store, x = center.X, z = center.Z, r = if a.info then a.info.radius else 90 })
			end
			RealCity.addArea({
				id = id, rect = { x0 = wx0, x1 = wx1, z0 = wz0, z1 = wz1 },
				link = ab, front = frame * frontLocal, look = rot * lookLocal, spots = spots, district = nil,
			}, {})
			a.frame = frame
			built[id] = a
		end)
		if ok then
			n += 1
			Workspace:SetAttribute("RealArea_" .. a.id, true)
		else
			warn("[RealAreas] " .. a.id .. ": " .. tostring(err))
		end
		RealCity.breathe()
	end

	-- 道。作れなかったエリアへは作らない
	local finalRoutes = Map.routes(built)
	local shapes: any = { areas = {}, roads = {} }
	for _, a in ipairs(order) do
		if built[a.id] then
			table.insert(shapes.areas, { a.x, a.z, a.hx, a.hz })
		end
	end
	local openings = {}

	local function beam(parent: Instance, name: string, a: Vector3, b: Vector3, width: number, thick: number, offset: number, color: Color3, material: Enum.Material, solid: boolean): Part
		local mid = (a + b) / 2
		local cf = CFrame.lookAt(mid, b, Vector3.yAxis)
		return part(parent, name, cf * CFrame.new(0, offset, 0), Vector3.new(width, thick, (b - a).Magnitude), color, material, solid)
	end
	local function invisible(p: Part)
		p.Transparency = 1
		p.CanQuery = false
		p:SetAttribute("TownCollide", nil)
	end

	for ri, r in ipairs(finalRoutes) do
		local roadHalf = r.entryHalf or HW
		local asphaltHalf = math.min(20, roadHalf - 2)
		-- まっすぐ続く点をまとめる
		local pts = {}
		local raw = r.points
		for i, p in ipairs(raw) do
			if i > 1 and i < #raw then
				local prev, nextp = pts[#pts], raw[i + 1]
				local cross = (p.x - prev.x) * (nextp.z - p.z) - (p.z - prev.z) * (nextp.x - p.x)
				if math.abs(cross) < 0.01 then
					continue
				end
			end
			table.insert(pts, { x = p.x, z = p.z })
		end
		local total = 0
		local along = { 0 }
		for i = 1, #pts - 1 do
			total += math.sqrt((pts[i + 1].x - pts[i].x) ^ 2 + (pts[i + 1].z - pts[i].z) ^ 2)
			along[i + 1] = total
		end
		local function portY(area: any, point: any): number
			return area.frame.Position.Y + Ground.height(area.grid, point.x - area.x, point.z - area.z)
		end
		local startY = if r.a == "city" then (r.entryY or baseY) else portY(built[r.a], pts[1])
		local endY = portY(built[r.b], pts[#pts])
		local function yAt(s: number): number
			return startY + (endY - startY) * (if total > 0 then math.clamp(s / total, 0, 1) else 0)
		end

		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local len = along[i + 1] - along[i]
			local ux, uz = (b.x - a.x) / len, (b.z - a.z) / len
			local px, pz = -uz, ux
			table.insert(shapes.roads, { a.x, a.z, b.x, b.z, r.entryHalf })
			local count = math.max(1, math.ceil(len / CHUNK))
			for j = 1, count do
				local s0 = (j - 1) / count * len
				local s1 = j / count * len
				local function at(s: number, side: number?): { x: number, z: number, y: number }
					local o = side or 0
					return { x = a.x + ux * s + px * o, z = a.z + uz * s + pz * o, y = yAt(along[i] + s) }
				end
				local p0, p1 = at(s0), at(s1)
				local bnds = boundsOf({ at(s0, -roadHalf), at(s0, roadHalf), at(s1, -roadHalf), at(s1, roadHalf) }, roadHalf)
				addChunk("Road_" .. ri .. "_" .. i .. "_" .. j, bnds, rh, nil, nil, function(c: any)
					local g = model("Ground_" .. c.name)
					local m = model(c.name)
					m:SetAttribute("NearDetails", true)
					local e0 = if j == 1 then (if i == 1 then 3 else roadHalf) else 1
					local e1 = if j == count then (if i == #pts - 1 then 3 else roadHalf) else 1
					-- 店の地形は道路の幅方向にも傾く。端の短い区間で左右の高さを合わせる。
					local function landing(area: any, edge: number, inner: number)
						local t, u = at(edge), at(inner)
						local function delta(side: number): number
							return portY(area, at(edge, side)) - t.y
						end
						Ground.landing(g, world(t.x, t.y, t.z), rot * Vector3.new(px * roadHalf, 0, pz * roadHalf),
							world(u.x, u.y, u.z), delta(-roadHalf), delta(roadHalf), asphaltHalf, GRASS, ASPHALT)
					end
					-- The exact grid seams at a new side entrance can make
					-- a vertical ray miss between otherwise touching terrain
					-- tiles. Extend the short street into the district, with a
					-- continuous collision deck at the actual local height.
					local function approach(area: any, inside: number, outside: number)
						local t, u = at(inside), at(outside)
						local y = portY(area, t) + 0.08
						local v = u.y + 0.08
						beam(g, "LinkApproach", world(t.x, y, t.z), world(u.x, v, u.z),
							asphaltHalf * 2, 2, -1, ASPHALT, Enum.Material.Asphalt, true)
					end
					local transition = math.min(48, (s1 - s0) / 4)
					local from = built[r.a]
					if i == 1 and j == 1 and from then
						approach(from, s0 - 36, s0 + 4)
					end
					if i == 1 and j == 1 and from and from.grid then
						e0 = 0
						if from.grid.packed then
							landing(from, s0, s0 + transition)
							e0 = -transition
						end
					end
					local to = built[r.b]
					if i == #pts - 1 and j == count and to then
						approach(to, s1 + 36, s1 - 4)
					end
					if i == #pts - 1 and j == count and to.grid then
						e1 = 0
						if to.grid.packed then
							landing(to, s1, s1 - transition)
							e1 = -transition
						end
					end
					local g0, g1 = at(s0 - e0), at(s1 + e1)
					beam(g, "LinkLand", world(g0.x, g0.y, g0.z), world(g1.x, g1.y, g1.z), roadHalf * 2, 4, -2, GRASS, Enum.Material.Grass, true)
					local r0, r1 = at(s0 - math.min(e0, 20)), at(s1 + math.min(e1, 20))
					beam(m, "LinkRoad", world(r0.x, r0.y, r0.z), world(r1.x, r1.y, r1.z), asphaltHalf * 2, 0.3, 0.2, ASPHALT, Enum.Material.Asphalt, false)
					local w0 = if j == 1 and i > 1 then s0 + roadHalf + 4 else s0
					local w1 = if j == count and i < #pts - 1 then s1 - roadHalf - 4 else s1
					if w1 > w0 + 0.1 then
						for _, side in ipairs({ -1, 1 }) do
							local q0, q1 = at(w0, side * (roadHalf + 2)), at(w1, side * (roadHalf + 2))
							invisible(beam(m, "LinkWall", world(q0.x, q0.y, q0.z), world(q1.x, q1.y, q1.z), 4, WALL, WALL / 2 - 20, GRASS, Enum.Material.SmoothPlastic, true))
						end
					end
					c.ground, c.content = g, m
				end)
			end

			-- 曲がり角の外側の壁
			if i < #pts - 1 then
				local prev, cur, nextp = pts[i], pts[i + 1], pts[i + 2]
				local function dir(p: any, q: any): string
					if math.abs(q.x - p.x) > math.abs(q.z - p.z) then
						return if q.x > p.x then "E" else "W"
					end
					return if q.z > p.z then "S" else "N"
				end
				local open1, open2 = dir(cur, prev), dir(cur, nextp)
				local y = yAt(along[i + 1])
				local jb = { x0 = cur.x - roadHalf, z0 = cur.z - roadHalf, x1 = cur.x + roadHalf, z1 = cur.z + roadHalf }
				addChunk("Joint_" .. ri .. "_" .. i, jb, rh, nil, nil, function(c: any)
					local g = model("Ground_" .. c.name)
					local m = model(c.name)
					part(g, "LinkLand", flat(cur.x, y - 2.02, cur.z), Vector3.new(roadHalf * 2, 4, roadHalf * 2), GRASS, Enum.Material.Grass, true)
					local sides: { [string]: { number } } = {
						N = { 0, -1 }, S = { 0, 1 }, W = { -1, 0 }, E = { 1, 0 },
					}
					for side, d in pairs(sides) do
						if side ~= open1 and side ~= open2 then
							local horizontal = side == "N" or side == "S"
							local size = if horizontal then Vector3.new(roadHalf * 2 + 8, WALL, 4) else Vector3.new(4, WALL, roadHalf * 2 + 8)
							invisible(part(m, "LinkWall", flat(cur.x + d[1] * (roadHalf + 2), y + WALL / 2 - 20, cur.z + d[2] * (roadHalf + 2)),
								size, GRASS, Enum.Material.SmoothPlastic, true))
						end
					end
					c.ground, c.content = g, m
				end)
			end
		end
		if r.a == "city" then
			local first = pts[1]
			table.insert(openings, { side = r.aside, at = if r.aside == "S" then first.x else first.z, half = roadHalf })
		end
		RealCity.breathe()
	end

	Workspace:SetAttribute("RealLinkTowns", towns) -- 「遊び方」の出典が見る
	RealCity.addLinkedGround(gh)
	RealCity.openGates(openings)

	local data = Instance.new("Folder")
	data.Name = "RealLinkData"
	data:SetAttribute("Root", root)
	local v = Instance.new("StringValue")
	v.Name = "Shapes"
	v.Value = HttpService:JSONEncode(shapes)
	v.Parent = data
	data.Parent = ReplicatedStorage

	RealCity.onBringNear(RealConnected.bringNear)
	task.spawn(run, holder)
	return n
end

return RealConnected
