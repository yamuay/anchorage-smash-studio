-- STORE-GYMS-001: 4 つのジムを街に入れる（自分の写しの編集画面だけ。もう組み立てずみの街に 1 回で入れる。何度流しても同じ）。
-- すること: ① キテラの建物と博多のビルを置き、前の建物を外す ② ジムがキテラの屋上に来るように、街をまるごと動かす（印 Root と扉の表も直す）
--          ③ 大橋・荒江のまわりの町を ServerStorage.RealCity.Areas に作る ④ 扉から遠いますを分け直す
-- 表は scripts/plateau/real_city/stores.py が作る stores.json（地図のデータなので Git に入れない）
assert(game.PlaceId == 0 and not game:GetService("RunService"):IsRunning(), "自分の写しの編集画面だけ")
local URL = "http://localhost:8798/data/stores.json"
local H, Ins = game:GetService("HttpService"), game:GetService("InsertService")
local V, CF = Vector3.new, CFrame.new
local D = H:JSONDecode(H:GetAsync(URL, true))
local city = assert(workspace:FindFirstChild("Fukuoka"), "街が無い")
local kit = assert(game:GetService("ServerStorage"):FindFirstChild("RealCity"), "RealCity が無い")
local lm, cells, far = city.Landmarks, city.Cells, kit.Far
local old = city:GetAttribute("Root") :: CFrame
assert(typeof(old) == "CFrame", "印 Root が無い")
local t0, out = os.clock(), {}

local function part(name: string, size: Vector3, cf: CFrame, parent: Instance): Part
	local b = Instance.new("Part")
	b.Name, b.Anchored, b.Transparency, b.CastShadow = name, true, 1, false
	b.TopSurface, b.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	b.Size, b.CFrame, b.Parent = size, cf, parent
	return b
end
local function skin(p: MeshPart)
	local a = Instance.new("SurfaceAppearance")
	a.ColorMap, a.NormalMap = "rbxassetid://" .. D.img[1], "rbxassetid://" .. D.img[2]
	a.RoughnessMap, a.MetalnessMap = "rbxassetid://" .. D.img[3], "rbxassetid://" .. D.img[4]
	a.Parent = p
end
-- 上げた部品から 1 まい取り出して置く。表の大きさ（作った時の 1/13）と合わない時は止める
local function mesh(from: Instance, q: any, base: CFrame, up: number?): MeshPart
	local s = from:FindFirstChild(q.n, true)
	if s and not s:IsA("MeshPart") then
		s = s:FindFirstChildWhichIsA("MeshPart", true)
	end
	s = s or (#from:GetDescendants() < 6 and from:FindFirstChildWhichIsA("MeshPart", true) or nil)
	assert(s, q.n .. " が部品の中に無い")
	local p = s:Clone()
	p:ClearAllChildren()
	p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = q.n, true, false, false, false
	p.Material, p.Color, p.TextureID = Enum.Material.SmoothPlastic, Color3.new(1, 1, 1), ""
	p.Size *= 13
	p.CFrame = base * CF(q.c[1] * 13, q.c[3] * 13 + (up or 0), -q.c[2] * 13) * CFrame.Angles(0, math.pi, 0) * s.CFrame.Rotation
	local e = p.ExtentsSize
	local _, yaw = base:ToOrientation()
	if math.abs(yaw) < 1e-3 then
		assert(math.abs(e.X - q.s[1] * 13) < 1.5 and math.abs(e.Z - q.s[2] * 13) < 1.5, q.n .. " の大きさがちがう")
	end
	return p
end

-- ① 建物（今の街の向きのまま置く。あとで街といっしょに動く）
local gone = {}
for _, id in D.remove do
	gone[id] = true
end
for _, n in { "hero_kitera", "hero_hakata" } do
	for _, p in lm:GetChildren() do
		if p.Name == n then
			p:Destroy()
		end
	end
end
-- 前の建物の部品（名前 = id）を外す
local nGone = 0
for _, top in { cells, kit:FindFirstChild("Later") or false } do
	for _, p in (if top then top:GetDescendants() else {}) do
		if p:IsA("BasePart") and (gone[p.Name] or gone[p:GetAttribute("B") or ""]) then
			p:Destroy()
			nGone += 1
		end
	end
end
out.removed = nGone
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Include
rp.FilterDescendantsInstances = { city.Ground }
local function groundY(world: Vector3): number
	local h = workspace:Raycast(V(world.X, world.Y + 1500, world.Z), V(0, -3000, 0), rp)
	assert(h, "地面が無い")
	return (old:PointToObjectSpace(h.Position)).Y
end
local rows = { "#lm" }
local kitera: CFrame -- 街の表の座標での、建物の基準
for _, k in D.heroes do
	local flat = CF(k.x, 0, k.z) * CFrame.Angles(0, math.rad(k.a), 0)
	local ys = {}
	local b = k.box[1]
	for _, o in { { 0, 0 }, { 0.9, 0.9 }, { -0.9, 0.9 }, { 0.9, -0.9 }, { -0.9, -0.9 } } do
		ys[#ys + 1] = groundY(old * (flat * V(b[1] + o[1] * b[4] / 2, 0, b[3] + o[2] * b[6] / 2)))
	end
	table.sort(ys)
	local by = ys[3]
	out[k.n] = ("地面 %.2f〜%.2f 基準 %.2f"):format(ys[1], ys[5], by)
	local base = CF(0, by, 0) * flat
	if k.n == "hero_kitera" then
		kitera = base
	end
	local c = Ins:LoadAsset(k.m)
	local p = mesh(c, k, old * base)
	skin(p)
	if k.brk then
		p:SetAttribute("B", k.n)
	end
	p.Parent = lm
	c:Destroy()
	for _, q in k.box do
		local cf = base * CF(q[1], q[2], q[3])
		local x = part(k.n, V(q[4], q[5], q[6]), old * cf, lm)
		x:SetAttribute("Col", true)
		if k.brk then
			x:SetAttribute("B", k.n)
			rows[#rows + 1] = ("%s|%.1f,%.1f,%.1f,%.1f,%.1f,%.1f,%.1f"):format(k.n, cf.X, cf.Z, q[4] / 2, q[6] / 2, k.a, cf.Y - q[5] / 2, cf.Y + q[5] / 2)
		end
	end
	task.wait()
end
-- 建物の四角の表: 前の建物を外し、博多のビルを名所（lm）として足す
for _, v in kit.Rows:GetChildren() do
	local keep = {}
	for line in string.gmatch(v.Value, "[^\n]+") do
		if not gone[string.match(line, "^([^|]+)|") or ""] then
			keep[#keep + 1] = line
		end
	end
	local s = table.concat(keep, "\n")
	if s ~= v.Value then
		v.Value = s
	end
end
local sv = kit.Rows:FindFirstChild("stores") or Instance.new("StringValue")
sv.Name, sv.Value, sv.Parent = "stores", table.concat(rows, "\n"), kit.Rows

-- ② 扉 = キテラの屋上。街をまるごと動かす
local G = D.gym
local function at(q: any, y: number): any
	local p = kitera * V(q.x, y, q.z)
	return { x = p.X, y = p.Y, z = p.Z, yaw = q.yaw }
end
local places = H:JSONDecode(kit.Places.Value)
places.door = at(G.door, G.deck + 0.05) -- 0.05: ジムの床と屋上の床がちらつかないように、屋上を少しだけ下げる
local function street(q: any): any
	local p = at(q, 0)
	p.y = groundY(old * V(p.x, 0, p.z))
	return p
end
places.street = street(G.street)
places.lift = { low = street(G.low), high = at(G.high, G.deck) }
local list = {}
for _, l in places.landmarks do
	if l.id ~= D.label.id then
		list[#list + 1] = l
	end
end
list[#list + 1] = D.label
places.landmarks = list
kit.Places.Value = H:JSONEncode(places)
local GP = require(game.ReplicatedStorage.Shared.GymPlan:Clone()) :: any
local C = require(game.ReplicatedStorage.Shared.Config:Clone()) :: any
local o, d = C.GYM_PLAN.ORIGIN, GP.FACADE.glass[1]
local N = places.door
local new = CF(o.X + GP.planVector((d[1] + d[2]) / 2, 0, 0).X, 0, o.Z + GP.planVector(0, 0, GP.HALL_STRIP.y0).Z) * CFrame.Angles(0, math.rad(N.yaw), 0) * CF(-N.x, -N.y, -N.z)
local move = new * old:Inverse()
local moved = 0
if not new:FuzzyEq(old, 1e-4) then
	for _, top in { city, far, kit:FindFirstChild("Later") or false } do
		local P, Q = {}, {}
		for _, p in (if top then top:GetDescendants() else {}) do
			if p:IsA("BasePart") then
				P[#P + 1], Q[#Q + 1] = p, move * p.CFrame
			end
		end
		for i = 1, #P, 5000 do
			workspace:BulkMoveTo(table.move(P, i, math.min(i + 4999, #P), 1, {}), table.move(Q, i, math.min(i + 4999, #P), 1, {}), Enum.BulkMoveMode.FireCFrameChanged)
			task.wait()
		end
		moved += #P
	end
	city:SetAttribute("Root", new)
end
out.moved, out.drop = moved, move.Position.Y

-- ③ 大橋・荒江。まん中 = ジムのビル・地面 0・北が −Z
local areas = kit:FindFirstChild("Areas")
if areas then
	areas:Destroy()
end
areas = Instance.new("Folder")
areas.Name = "Areas"
areas.Parent = kit
local ROAD = { car = Color3.fromRGB(72, 74, 78), walk = Color3.fromRGB(168, 164, 156), mark = Color3.fromRGB(236, 236, 232) }
for _, a in D.areas do
	local m = Instance.new("Model")
	m.Name = a.id
	m:SetAttribute("Half", a.half)
	m:SetAttribute("Far", a.far)
	m:SetAttribute("Front", V(a.front[1], 0, a.front[2]))
	m:SetAttribute("Radius", a.radius)
	m:SetAttribute("LabelY", a.label)
	local function building(p: MeshPart, id: string, base: CFrame, box: any, brk: boolean)
		p:SetAttribute("TownId", id)
		p:SetAttribute("Smashable", brk or nil)
		p.Parent = m
		for _, q in box do
			local x = part(id, V(q[4], q[5], q[6]), base * CF(q[1], q[2], q[3]) * CFrame.Angles(0, math.rad(q[7] or 0), 0), m)
			x:SetAttribute("TownId", id)
			x:SetAttribute("Smashable", brk or nil)
		end
	end
	local c = Ins:LoadAsset(a.hero.m)
	local base = CFrame.Angles(0, math.rad(a.yaw), 0)
	local hero = mesh(c, a.hero, base)
	skin(hero)
	building(hero, a.hero.n, base, a.hero.box, true)
	c:Destroy()
	c = Ins:LoadAsset(a.m)
	local n = 0
	for _, q in a.parts do
		local p = mesh(c, q, CF(), q.up)
		if ROAD[q.k] then
			p.Color, p.CastShadow = ROAD[q.k], false
			p.Material = if q.k == "car" then Enum.Material.Asphalt elseif q.k == "walk" then Enum.Material.Concrete else Enum.Material.SmoothPlastic
			p.Name = "Road_" .. q.k
			p.Parent = m
		else
			skin(p)
			if q.k == "b" then
				building(p, q.n, CF(), q.box, q.brk)
			else
				p.Name = "Ring"
				p.Parent = m
			end
		end
		n += 1
		if n % 40 == 0 then
			task.wait()
		end
	end
	c:Destroy()
	m.Parent = areas
	out["area_" .. a.id] = #m:GetDescendants()
end

-- ④ 扉から NEAR studs より遠いますを Later に（place.luau と同じ決まり。扉が動いたので分け直す）
local NEAR = 1500
local door = new * V(N.x, N.y, N.z)
local later = kit:FindFirstChild("Later") or Instance.new("Folder")
later.Name = "Later"
later.Parent = kit
local all = {}
for _, top in { cells, later } do
	for _, m in top:GetChildren() do
		all[#all + 1] = m
	end
end
local nLater = 0
for i, m in all do
	local p = m:FindFirstChildWhichIsA("BasePart", true)
	local isFar = p ~= nil and ((p.Position - door) * V(1, 0, 1)).Magnitude > NEAR
	local home = if isFar then later else cells
	if m.Parent ~= home then
		m.Parent = home
	end
	nLater += if isFar then 1 else 0
	if i % 40 == 0 then
		task.wait()
	end
end
out.near, out.later = #all - nLater, nLater
out.door, out.street, out.lift = N, places.street, places.lift
out.root, out.sec = tostring(new), os.clock() - t0
return out
