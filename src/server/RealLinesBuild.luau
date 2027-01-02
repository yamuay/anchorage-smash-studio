--!strict
-- REAL-RAIL-HWY-001: 地図どおりの街に、西鉄・JR・新幹線のつぎ足し・都市高速の高架を置く（計算は src/shared/RealLines.luau）。
-- オーナー 2027-01-02「西鉄電車やJR、新幹線、都市高速が新しい街並みにないので、新しい町並みと同様に再現してください」
--   Workspace.RealLines.Far        橋げた・手すり・柱・門。いつも全員に全部届ける（Persistent）。遠くからも見える
--   Workspace.RealLines.Near_<n>   線路・じゃり・架線の柱・車線・灯り。200 m ごと（近くだけ届く）
--   ReplicatedStorage.RealLinesLayout  電車と車の表（JSON・RealTraffic.read が読む）
-- 会社の名前・マーク・本物の車両の色は使わない。線の形は国土数値情報（CC BY 4.0）で、建物の数字（PLATEAU）は place の中だけにある
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local RealLines = require(Shared.RealLines)
local RealLinesData = require(Shared.RealLinesData)
local RealTraffic = require(Shared.RealTraffic)
local TownScale = require(Shared.TownScale)
local RealCity = require(script.Parent.RealCity)

local RealLinesBuild = {}

local M = 1 / 0.28 -- 1 m = 3.5714 studs
local CHUNK = 200 -- 近くだけ見せる部品のくぎり（m）
local CONCRETE = { Enum.Material.Concrete, Color3.fromRGB(186, 184, 178) } -- 博多駅の高架（assets/studio/real_city/rail.luau）と同じ
local BALLAST = { Enum.Material.Pebble, Color3.fromRGB(122, 112, 102) }
local STEEL = { Enum.Material.Metal, Color3.fromRGB(112, 116, 122) }
local ASPHALT = { Enum.Material.Asphalt, Color3.fromRGB(70, 72, 76) }
local WHITE = { Enum.Material.SmoothPlastic, Color3.fromRGB(232, 232, 228) }
local DARK = { Enum.Material.SmoothPlastic, Color3.fromRGB(18, 18, 20) }
local LAMP = { Enum.Material.SmoothPlastic, Color3.fromRGB(255, 244, 214) }
local TRACKS = { nishitetsu = { -2, 2 }, jr = { -2, 2 }, shinkansen = { -2.2, 2.2 }, rail3 = { -4.5, 0, 4.5 } }

-- 建物の四角（街の表の studs → 地図の m）
local function readBoxes(rows: Instance): { any }
	local out = {}
	for _, v in ipairs(rows:GetChildren()) do
		if v:IsA("StringValue") then
			for line in string.gmatch(v.Value, "[^\n]+") do
				RealCity.breathe()
				local x, z, hx, hz, a, y0, y1 = string.match(line, "^[^|]+|([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+)$")
				local n = { tonumber(x), tonumber(z), tonumber(hx), tonumber(hz), tonumber(a), tonumber(y0), tonumber(y1) }
				if x and #n == 7 then
					local r = math.rad(n[5] :: number)
					table.insert(out, {
						x = n[1] :: number / M - 400, y = -(n[2] :: number) / M - 400, hx = n[3] :: number / M, hy = n[4] :: number / M,
						c = math.cos(r), s = math.sin(r), y0 = n[6] :: number / M, y1 = n[7] :: number / M,
					})
				end
			end
		end
	end
	return out
end

local function plan(city: Instance, kit: Instance): any
	local traffic = kit:FindFirstChild("Traffic") :: StringValue
	local raw = HttpService:JSONDecode(traffic.Value)
	local root = RealCity.root()
	local Z = (Config.FUKUOKA_TOWN :: any).REALMAP.SIZE
	local result = RealLines.plan({
		rect = { x0 = Z.x0 / M - 400, x1 = Z.x1 / M - 400, y0 = -Z.z1 / M - 400, y1 = -Z.z0 / M - 400 },
		data = RealLinesData,
		rails = raw.rails,
		roads = raw.roads,
		hasRail = city:FindFirstChild("Rail") ~= nil,
		boxes = readBoxes(kit:FindFirstChild("Rows") :: Instance),
		ground = function(x: number, y: number): (number?, boolean)
			local p = root * Vector3.new((x + 400) * M, 0, -(y + 400) * M)
			local h, wet = RealCity.ground(p.X, p.Z)
			return if h then (h - root.Y) / M else nil, wet
		end,
		unit = TownScale.S / M,
		fit = { train = TownScale.vehicleFit("train").Z, shinkansen = TownScale.vehicleFit("shinkansen").Z },
		kmh = 16,
		breathe = RealCity.breathe,
	})
	local missing = RealLines.missing(result.layout)
	if #missing > 0 then
		error("足りない路線: " .. table.concat(missing, ", "))
	end
	if not RealTraffic.valid(RealTraffic.merge(raw, result.layout)) then
		error("乗り物の表の形がおかしい")
	end
	return result
end

local function make(out: any, holder: Instance)
	local root = RealCity.root()
	local far = Instance.new("Model")
	far.Name = "Far"
	far.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local near: { [string]: Model } = {}
	local count = 0

	local function at(q: any, h: number): Vector3
		return root * Vector3.new((q.x + 400) * M, h * M, -(q.y + 400) * M)
	end
	local function part(parent: Instance, name: string, look: any, size: Vector3, cf: CFrame, solid: boolean): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanTouch = false
		p.CanCollide = solid
		p.CanQuery = solid
		p.CastShadow = name == "Deck" or name == "Pillar" -- 影は大きい 2 つだけ（スマホの重さ）
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Material, p.Color = look[1], look[2]
		p.Size = size
		p.CFrame = cf
		p.Parent = parent
		count += 1
		if count % 50 == 0 then
			RealCity.breathe()
		end
		return p
	end
	-- a から b への棒（はば w・厚さ t m・上の面が a と b の高さ）。ext = 両はしをのばす長さ（m）
	local function bar(parent: Instance, name: string, look: any, a: Vector3, b: Vector3, w: number, t: number, ext: number, solid: boolean)
		local d = (b - a).Magnitude
		if d > 0.05 then
			local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -t * M / 2, 0)
			part(parent, name, look, Vector3.new(w * M, t * M, d + 2 * ext * M), cf, solid)
		end
	end
	local function chunk(id: string, q: any): Model
		local k = ("%s_%d_%d"):format(id, math.floor(q.x / CHUNK), math.floor(q.y / CHUNK))
		local m = near[k]
		if not m then
			m = Instance.new("Model")
			m.Name = "Near_" .. k
			m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			near[k] = m
		end
		return m
	end

	for _, w in ipairs(out.ways) do
		local way, p, hs, nodes = w.way, w.p, w.hs, w.nodes
		local road = w.kind == "expressway"
		local cum = RealLines.lengths(p)
		-- 線にそって o m 右・上へ up m の線を、くぎりごとに棒でつなぐ
		local function strip(id: string, parent: Instance?, look: any, o: number, up: number, width: number, t: number, solid: boolean)
			local line = RealLines.offset(p, o)
			for i = 2, #nodes do
				local a, b = nodes[i - 1], nodes[i]
				bar(parent or chunk(w.id, p[a]), id, look, at(line[a], hs[a] + up), at(line[b], hs[b] + up), width, t, 0.05, solid)
			end
		end
		-- 橋げた: 床と、下のはり。曲がり角の外がわにすき間ができないよう、角の大きさだけのばす。1 つおきに 6 mm 下げて、重なる面のちらつきを止める
		for i = 2, #nodes do
			local a, b = nodes[i - 1], nodes[i]
			local function turn(j: number): number
				if j <= 1 or j >= #nodes then
					return 0
				end
				local u, v, n = p[nodes[j - 1]], p[nodes[j]], p[nodes[j + 1]]
				local d = math.atan2(n.y - v.y, n.x - v.x) - math.atan2(v.y - u.y, v.x - u.x)
				d = math.abs((d + math.pi) % (2 * math.pi) - math.pi)
				return way.half * math.tan(math.min(d, 1) / 2)
			end
			local ext = math.max(turn(i - 1), turn(i)) + 0.05
			local dip = if i % 2 == 0 then 0 else 0.006
			bar(far, "Deck", CONCRETE, at(p[a], hs[a] - dip), at(p[b], hs[b] - dip), way.half * 2, 0.5, ext, true)
			bar(far, "Girder", CONCRETE, at(p[a], hs[a] - 0.5 - dip), at(p[b], hs[b] - 0.5 - dip), way.half * 1.25, way.deep - 0.5, ext * 0.6, true)
		end
		for _, side in ipairs({ -1, 1 }) do
			strip("Parapet", far, CONCRETE, side * (way.half - 0.15), 1.05, 0.3, 1.05, true)
		end
		for _, q in ipairs(w.pillars) do
			local dir = Vector3.new(q.tx, 0, q.ty)
			local function spot(o: number, h: number): CFrame
				local c = at({ x = q.x + q.ty * o, y = q.y - q.tx * o }, h)
				return CFrame.lookAt(c, c + root:VectorToWorldSpace(Vector3.new(dir.X, 0, -dir.Z)))
			end
			local cap = 1.2
			local span = if #q.legs > 1 then 2 * (way.half + 1.2) + way.pillar else way.half * 1.6
			part(far, "PillarCap", CONCRETE, Vector3.new(span, cap, way.pillar) * M, spot(0, q.top - cap / 2), true)
			for _, o in ipairs(q.legs) do
				local h = math.max(1, q.top - cap - q.base)
				part(far, "Pillar", CONCRETE, Vector3.new(way.pillar, h, way.pillar) * M, spot(o, q.top - cap - h / 2), true)
			end
		end
		-- 街のはしの門: 線のはしと、電車や車が出入りする所をかくす
		for e, on in ipairs(w.ends) do
			if on then
				local q0 = RealLines.at(p, cum, if e == 1 then 0 else cum[#cum])
				local q1 = RealLines.at(p, cum, if e == 1 then w.portal else cum[#cum] - w.portal)
				local h0, h1 = if e == 1 then hs[1] else hs[#hs], nil
				h1 = h0
				local tall = if road then 6.2 else 7.4
				local len = math.sqrt((q1.x - q0.x) ^ 2 + (q1.y - q0.y) ^ 2)
				local tx, ty = (q1.x - q0.x) / len, (q1.y - q0.y) / len
				for _, side in ipairs({ -1, 1 }) do
					local o = side * (way.half + 0.3)
					bar(far, "Portal", CONCRETE, at({ x = q0.x + ty * o, y = q0.y - tx * o }, h0 + tall), at({ x = q1.x + ty * o, y = q1.y - tx * o }, h1 + tall), 0.6, tall + way.deep, 0, true)
				end
				bar(far, "Portal", CONCRETE, at(q0, h0 + tall + 0.6), at(q1, h1 + tall + 0.6), way.half * 2 + 1.8, 0.6, 0, true)
				local c = at({ x = q0.x + tx * 0.4, y = q0.y + ty * 0.4 }, h0 + tall / 2)
				part(far, "PortalEnd", DARK, Vector3.new(way.half * 2 * M, tall * M, 0.4 * M), CFrame.lookAt(c, at(q1, h0 + tall / 2)), true)
			end
		end
		if road then
			strip("Asphalt", nil, ASPHALT, 0, 0.06, way.half * 2 - 0.7, 0.06, false)
			strip("Median", nil, CONCRETE, 0, 0.85, 0.5, 0.85, false)
			for _, side in ipairs({ -1, 1 }) do
				strip("Line", nil, WHITE, side * 1.0, 0.075, 0.15, 0.02, false)
				strip("Line", nil, WHITE, side * 8.4, 0.075, 0.15, 0.02, false)
				local lane = RealLines.offset(p, side * 4.7)
				for i = 1, #lane - 1 do -- 点の間は約 20 m なので、白い点線は 1 つずつ
					local a, b = lane[i], lane[i + 1]
					local n = { x = a.x + (b.x - a.x) * 0.4, y = a.y + (b.y - a.y) * 0.4 }
					bar(chunk(w.id, p[i]), "Dash", WHITE, at(a, hs[i] + 0.075), at(n, hs[i] + (hs[i + 1] - hs[i]) * 0.4 + 0.075), 0.15, 0.02, 0, false)
				end
			end
			for i = 3, #p - 2, 3 do -- 約 60 m ごとの灯り
				local a = p[i]
				local cf = CFrame.lookAt(at(a, hs[i]), at(p[i + 1], hs[i]))
				part(chunk(w.id, a), "LampPost", STEEL, Vector3.new(0.2, 9, 0.2) * M, cf * CFrame.new(0, 4.5 * M, 0), false)
				part(chunk(w.id, a), "LampArm", STEEL, Vector3.new(5, 0.14, 0.2) * M, cf * CFrame.new(0, 9 * M, 0), false)
				for _, side in ipairs({ -1, 1 }) do
					part(chunk(w.id, a), "Lamp", LAMP, Vector3.new(0.9, 0.12, 0.35) * M, cf * CFrame.new(side * 2.4 * M, 8.9 * M, 0), false)
				end
			end
		else
			for _, o in ipairs(TRACKS[w.kind]) do
				strip("Ballast", nil, BALLAST, o, 0.25, 2.9, 0.25, false)
				local half = if w.kind == "shinkansen" or o == -4.5 then 0.72 else 0.54
				strip("Rail", nil, STEEL, o - half, 0.4, 0.08, 0.15, false)
				strip("Rail", nil, STEEL, o + half, 0.4, 0.08, 0.15, false)
			end
			for i = 2, #p - 1, 2 do -- 約 40 m ごとの架線の柱
				local a = p[i]
				local cf = CFrame.lookAt(at(a, hs[i]), at(p[i + 1], hs[i]))
				local x = way.half - 0.5
				for _, side in ipairs({ -1, 1 }) do
					part(chunk(w.id, a), "WirePost", STEEL, Vector3.new(0.25, 6.6, 0.25) * M, cf * CFrame.new(side * x * M, 3.3 * M, 0), false)
				end
				part(chunk(w.id, a), "WireBeam", STEEL, Vector3.new(2 * x, 0.25, 0.25) * M, cf * CFrame.new(0, 6.3 * M, 0), false)
			end
		end
	end
	far.Parent = holder
	for _, m in pairs(near) do
		m.Parent = holder
		RealCity.breathe()
	end
	holder:SetAttribute("Parts", count)
end

-- 戻り値: 表まで用意できたか。だめなら何も残さず、乗り物は今までのまま（街はそのまま出す）
function RealLinesBuild.build(city: Instance): boolean
	local kit = ServerStorage:FindFirstChild("RealCity")
	if not RealLines.ENABLED or not kit or not kit:FindFirstChild("Rows") or not kit:FindFirstChild("Traffic") then
		return false
	end
	local t0 = os.clock()
	local holder = Instance.new("Folder")
	holder.Name = "RealLines"
	local ok, err = pcall(function()
		local result = plan(city, kit)
		make(result, holder)
		local v = Instance.new("StringValue")
		v.Name = RealLines.NAME
		v.Value = HttpService:JSONEncode(result.layout)
		v.Parent = ReplicatedStorage
		-- 組み立てた博多駅の高架も、遠くから見えるようにする（前は近くの子にしか届かなかった）
		local baked = city:FindFirstChild("Rail")
		if baked then
			local all = Instance.new("Model")
			all.Name = "RailFar"
			all.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			all.Parent = city
			baked.Parent = all
		end
		holder:SetAttribute("Report", HttpService:JSONEncode(result.report))
	end)
	if not ok then
		warn("[RealLines] 線路と都市高速を作れない。今までの乗り物だけにする: " .. tostring(err))
		holder:Destroy()
		local v = ReplicatedStorage:FindFirstChild(RealLines.NAME)
		if v then
			v:Destroy()
		end
		return false
	end
	holder.Parent = Workspace
	holder:SetAttribute("BuildSeconds", os.clock() - t0)
	return true
end

return RealLinesBuild
