--!strict
-- TOWN-COLLIDE-001: 街を作ったあと、見えているのに体と当たらない（すりぬける）大きな物に当たりをつける。
-- 決まりと数は Config.FUKUOKA_TOWN.COLLIDE（上から格子で「見た目の面」と「体が立てる面」をくらべる）。
-- 残りを数える台本 assets/studio/check_town_collide.luau も同じ決まりで数える。
-- 呼ぶのは FukuokaTown.build（街を Workspace に入れたあと・TownSmashService.init より前）。
-- こわせる建物（Brk_<id>）のメッシュに当たりをつけたときは、TownSmashService がこわれている間の当たりも消す。
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local TownSolidify = {}

local BODY = "PlayerBodies"
local FAR = Vector3.new(0, -30000, 0) -- 大きな見た目の写しを置く所（測ったら消す）

local function skipName(name: string, list: { string }): boolean
	for _, k in list do
		if string.find(name, k, 1, true) then
			return true
		end
	end
	return false
end

local function underSkipFolder(d: Instance, town: Instance, folders: { [string]: boolean }): boolean
	local p = d.Parent
	while p and p ~= town do
		if folders[p.Name] then
			return true
		end
		p = p.Parent
	end
	return false
end

local function solid(d: BasePart): boolean
	return d.CanCollide and PhysicsService:CollisionGroupsAreCollidable(d.CollisionGroup, BODY)
end

-- 世界の向きにそろえた箱（AABB）の半分の大きさ
local function extentOf(cf: CFrame, size: Vector3): Vector3
	local half = size / 2
	return Vector3.new(
		math.abs(cf.RightVector.X) * half.X + math.abs(cf.UpVector.X) * half.Y + math.abs(cf.LookVector.X) * half.Z,
		math.abs(cf.RightVector.Y) * half.X + math.abs(cf.UpVector.Y) * half.Y + math.abs(cf.LookVector.Y) * half.Z,
		math.abs(cf.RightVector.Z) * half.X + math.abs(cf.UpVector.Z) * half.Y + math.abs(cf.LookVector.Z) * half.Z
	)
end
local function extent(p: BasePart): Vector3
	return extentOf(p.CFrame, p.Size)
end

-- 見えているのに当たらない部品（直す前の候補）と、2048 をこえる見た目の入れ物
function TownSolidify.candidates(town: Instance, C: any): ({ BasePart }, { BasePart })
	local parts, carriers = {}, {}
	for _, d in town:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 and not solid(d) and not skipName(d.Name, C.SKIP)
			and not underSkipFolder(d, town, C.SKIP_FOLDERS) then
			if d:GetAttribute("TownScaleMesh") then
				table.insert(carriers, d)
			elseif d:IsA("MeshPart") or d:IsA("Part") or d:IsA("WedgePart") or d:IsA("CornerWedgePart") then
				table.insert(parts, d)
			end
		end
	end
	return parts, carriers
end

-- 体が立てる面の高さ（上から）。レイはいつも RAY_TOP から（街の外の見えないかべ Barriers の中から始めると、かべに当たらないため）
local RAY_TOP = 5000
local GRIDS = { 1, 2, 0.5 } -- 部品を見る格子（STEP の何倍か）
local function solidTop(x: number, z: number, _top: number, bottom: number, params: RaycastParams): number
	local r = Workspace:Raycast(Vector3.new(x, RAY_TOP, z), Vector3.new(0, bottom - RAY_TOP, 0), params)
	return if r then r.Position.Y else -math.huge
end

-- 体が落ちる穴か: その点と、まわり 4 方向に gap ずらした点のどれでも、体が立てる面が vy - tol より低い
-- （当たりの箱と箱のつぎ目〔はば 0 の線〕にレイがちょうど当たらないだけの点は、体が落ちないので数えない）
local function gapHole(x: number, z: number, vy: number, tol: number, gap: number, bottom: number, params: RaycastParams): boolean
	for _, d in { Vector3.zero, Vector3.new(gap, 0, 0), Vector3.new(-gap, 0, 0), Vector3.new(0, 0, gap), Vector3.new(0, 0, -gap) } do
		if vy - solidTop(x + d.X, z + d.Z, 0, bottom, params) <= tol then
			return false
		end
	end
	return true
end
TownSolidify.gapHole = gapHole

local function bodyParams(): RaycastParams
	local pc = RaycastParams.new()
	pc.FilterType = Enum.RaycastFilterType.Exclude
	pc.FilterDescendantsInstances = {}
	pc.CollisionGroup = BODY
	pc.RespectCanCollide = true
	pc.IgnoreWater = true
	return pc
end

-- 見た目のふち（のき・ひさしの出っぱり）でない点か: まわり 4 方向に edge だけずらしても見た目に当たる
local function inside(x: number, z: number, top: number, bottom: number, edge: number, pv: RaycastParams): boolean
	for _, d in { Vector3.new(edge, 0, 0), Vector3.new(-edge, 0, 0), Vector3.new(0, 0, edge), Vector3.new(0, 0, -edge) } do
		if not Workspace:Raycast(Vector3.new(x, top, z) + d, Vector3.new(0, bottom - top, 0), pv) then
			return false
		end
	end
	return true
end
TownSolidify.inside = inside

-- 格子の点は世界にそろえる（x = (i + 0.5) × step）。数える台本と同じ点を見るので、台本で見つかる物は必ずここでも見つかる
-- （箱のつぎ目の整数の線の上にも乗りにくい）
local function gridFrom(lo: number, step: number): number
	return (math.floor(lo / step) + 0.5) * step
end
TownSolidify.gridFrom = gridFrom

-- 1 つの部品の、すりぬける広さ（上から step の格子・ふちの edge の帯はのぞく）
local function holesOf(p: BasePart, step: number, tol: number, pc: RaycastParams, edge: number, gap: number): (number, number)
	local q = p.CanQuery
	p.CanQuery = true
	local pv = RaycastParams.new()
	pv.FilterType = Enum.RaycastFilterType.Include
	pv.FilterDescendantsInstances = { p }
	local e = extent(p)
	local c = p.Position
	local top, bottom = c.Y + e.Y + 5, c.Y - e.Y - 5
	local holes, seen = 0, 0
	for x = gridFrom(c.X - e.X, step), c.X + e.X, step do
		for z = gridFrom(c.Z - e.Z, step), c.Z + e.Z, step do
			local r = Workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, bottom - top, 0), pv)
			if r then
				seen += 1
				if gapHole(x, z, r.Position.Y, tol, gap, bottom - 2000, pc) and inside(x, z, top, bottom, edge, pv) then
					holes += 1
				end
			end
		end
	end
	p.CanQuery = q
	return holes * step * step, seen
end

-- 2048 をこえる見た目の入れ物: すりぬける所に見えない箱を立てる。戻り値: 立てた箱の数
local function fillCarrier(carrier: BasePart, folder: Instance, S: number, C: any, pc: RaycastParams, index: number): number
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local src = assets and assets:FindFirstChild(carrier.Name, true)
	local mesh = carrier:FindFirstChildOfClass("SpecialMesh")
	if not (src and src:IsA("MeshPart") and mesh) then
		return 0
	end
	-- 元のメッシュを 1/S の大きさで遠くに置き、レイで見た目の面を測る（メッシュの形は CollisionFidelity）
	local k = S
	local proxy = src:Clone()
	for _, ch in proxy:GetChildren() do
		ch:Destroy()
	end
	proxy.Size = src.MeshSize * mesh.Scale / k
	proxy.CFrame = carrier.CFrame.Rotation + FAR + Vector3.new(index * 3000, 0, 0)
	proxy.Anchored, proxy.CanCollide, proxy.CanQuery, proxy.CanTouch, proxy.Transparency = true, false, true, false, 1
	proxy.Parent = Workspace
	local ip = RaycastParams.new()
	ip.FilterType = Enum.RaycastFilterType.Include
	ip.FilterDescendantsInstances = { proxy }

	-- 入れ物の Size は 2048 で止まっているので、本当の大きさ（写しの大きさ × k）で広さを出す
	local e = extentOf(carrier.CFrame, proxy.Size * k)
	local c = carrier.Position
	-- 格子: 山などの広い見た目（上から見た広さが BIG_AREA 以上）は CELL、町並みは CELL_FINE（建物のはばに合わせて細かく）
	local wide = (e.X * 2) * (e.Z * 2) * (13 / S) ^ 2 >= C.BIG_AREA
	local cell = (if wide then C.CELL else C.CELL_FINE) * S / 13
	local tol = C.TOL
	local mergeTol = C.MERGE_TOL * S / 13
	local sink = C.SINK * S / 13
	local top, bottom = c.Y + e.Y + 5, c.Y - e.Y - 2000
	local nx = math.max(1, math.ceil(e.X * 2 / cell))
	local nz = math.max(1, math.ceil(e.Z * 2 / cell))
	local half = cell / 2
	-- 半マスごとの点で、見た目の面（vy）と体が立てる面（sy）を測る（1 マス = 3×3 点）
	local function sample(x: number, z: number): (number?, number)
		local lp = carrier.CFrame:PointToObjectSpace(Vector3.new(x, top, z)) / k
		local h = Workspace:Raycast(proxy.CFrame:PointToWorldSpace(lp), Vector3.new(0, (bottom - top) / k, 0), ip)
		if not h then
			return nil, -math.huge
		end
		local vy = carrier.CFrame:PointToWorldSpace(proxy.CFrame:PointToObjectSpace(h.Position) * k).Y
		return vy, solidTop(x, z, top, bottom, pc)
	end
	local x0, z0 = c.X - e.X, c.Z - e.Z
	local function column(i: number): ({ number? }, { number })
		local vs, ss = {}, {}
		for j = 0, nz * 2 do
			local v, sy = sample(x0 + i * half, z0 + j * half)
			vs[j], ss[j] = v, sy
		end
		return vs, ss
	end
	-- マスごとの箱の高さ（すりぬける点があるマスだけ）。列（z の向き）で高さが近いマスをつなぎ、
	-- となりの列に同じはばで高さが近い箱があれば、横（x の向き）にもつなぐ
	local open = {} -- key "z0:z1" -> { x0, x1, z0, z1, top, low }（前の列で終わった箱）
	local boxes = {}
	local prevV, prevS = column(0)
	for ix = 0, nx - 1 do
		local midV, midS = column(ix * 2 + 1)
		local nextV, nextS = column(ix * 2 + 2)
		local cols = { { prevV, prevS }, { midV, midS }, { nextV, nextS } }
		local xa = x0 + ix * cell
		local runs = {}
		local run = nil
		for iz = 0, nz - 1 do
			-- このマスの 9 点: どこかがすりぬけるなら、9 点の見た目の一番高い面（から SINK 下）まで箱にする（ななめの山でも、どこも沈まない）
			local hole, want, low = false, -math.huge, math.huge
			for _, col in cols do
				for j = iz * 2, iz * 2 + 2 do
					local v, sy = col[1][j], col[2][j]
					if v then
						want = math.max(want, v - sink)
						if v - sy > tol then
							hole = true
						end
						low = math.min(low, if sy == -math.huge then v - e.Y * 2 else sy)
					end
				end
			end
			local za = z0 + iz * cell
			if hole and want > low then
				if run and math.abs(run.top - want) <= mergeTol then
					run.z1 = za + cell
					run.top = math.max(run.top, want)
					run.low = math.min(run.low, low)
				else
					run = { x0 = xa, x1 = xa + cell, z0 = za, z1 = za + cell, top = want, low = low }
					table.insert(runs, run)
				end
			else
				run = nil
			end
		end
		local nextOpen = {}
		for _, r in runs do
			local key = string.format("%.2f:%.2f", r.z0, r.z1)
			local o = open[key]
			if o and math.abs(o.top - r.top) <= mergeTol then
				o.x1 = r.x1
				o.top = math.max(o.top, r.top)
				o.low = math.min(o.low, r.low)
				nextOpen[key] = o
			else
				table.insert(boxes, r)
				nextOpen[key] = r
			end
		end
		open = nextOpen
		prevV, prevS = nextV, nextS
		if ix % 4 == 3 then
			task.wait()
		end
	end
	local made = 0
	for _, r in boxes do
		local h = r.top - r.low
		if h > 0.5 then
			local b = Instance.new("Part")
			b.Name = "CollideFill"
			b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch = true, true, true, false
			b.Transparency = 1
			b.CastShadow = false
			b.Size = Vector3.new(r.x1 - r.x0, h, r.z1 - r.z0)
			b.CFrame = CFrame.new((r.x0 + r.x1) / 2, (r.top + r.low) / 2, (r.z0 + r.z1) / 2)
			b:SetAttribute("TownCollide", carrier.Name)
			b.Parent = folder
			made += 1
		end
	end
	proxy:Destroy()
	return made
end

-- 街（Workspace に入れたあと）に当たりをつける。戻り値: { parts = 当たりをつけた部品の数, fill = 立てた箱の数, names = 直した物の名前 }
function TownSolidify.apply(town: Model)
	local C = Config.FUKUOKA_TOWN.COLLIDE
	if not (C and C.ENABLED == true) then
		return nil
	end
	local t0 = os.clock()
	local S = (town:GetAttribute("TownScale") :: number?) or 1
	local step = C.STEP * S / 13
	local minArea = (C.MIN_W * S / 13) ^ 2
	local pc = bodyParams()
	local parts, carriers = TownSolidify.candidates(town, C)
	local report = { parts = 0, fill = 0, names = {} :: { string } }
	for i, p in parts do
		-- 格子の点の取り方で広さがゆれるので、STEP の 2 倍・1 倍・半分の 3 つの格子の一番広い数で決める
		-- （数える台本がどの格子で見ても、直していない物が残りにくい。部品だけなら 3 つで 1 秒ほど）
		local area = 0
		for _, k in GRIDS do
			area = math.max(area, (holesOf(p, step * k, C.TOL, pc, C.EDGE * S / 13, C.GAP or 1)))
			if area >= minArea then
				break
			end
		end
		if area >= minArea then
			p.CanCollide = true
			p.CanQuery = true
			p:SetAttribute("TownCollide", true)
			report.parts += 1
			if #report.names < 200 then
				table.insert(report.names, p.Name)
			end
		end
		if i % 50 == 0 then
			task.wait()
		end
	end
	if #carriers > 0 then
		local folder = Instance.new("Folder")
		folder.Name = "CollideFill"
		folder.Parent = town
		for i, c in carriers do
			report.fill += fillCarrier(c, folder, S, C, pc, i)
		end
	end
	town:SetAttribute("CollideParts", report.parts)
	town:SetAttribute("CollideFill", report.fill)
	town:SetAttribute("CollideSeconds", math.floor((os.clock() - t0) * 10) / 10)
	return report
end

return TownSolidify
