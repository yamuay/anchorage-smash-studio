-- GYM-003: ジムの照明。天井伏図のライティングレール（格子）とスポット（発光する小さな円柱＝見た目）を置き、
-- 実光源は SpotLight 8 灯だけ（影つきは Config.GYM_PLAN.LIGHT_SHADOWS_MAX＝3 灯まで。モバイル配慮・Vault 52 の B5）。
-- 座標: Roblox 位置 = ORIGIN + GymPlan.planVector(X, 高さ, Y)（水平は √2 倍）。Config.GYM_PLAN.ENABLED が true のとき WorldBuilder が呼ぶ。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GymPlan = require(Shared.GymPlan)

local MPS = GymPlan.METERS_PER_STUD
local L = GymPlan.LIGHTING
local H = GymPlan.HEIGHTS

local GymLights = {}

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function ceilingY(kind)
	return H[kind] or H.gym
end

local function fixture(parent, name, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false -- 器具が自分の光をさえぎらないように
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- parent: SmashWorld。戻り値: GymLights の Folder
function GymLights.build(parent)
	local origin = Config.GYM_PLAN.ORIGIN
	local folder = Instance.new("Folder")
	folder.Name = "GymLights"
	local function pos(X, h, Y)
		return origin + GymPlan.planVector(X, h, Y)
	end

	local railColor, lightColor = rgb(L.railColor), rgb(L.color)
	local spots = 0
	local seen = {} -- 同じ位置のスポット（レールの交点）を重ねない
	-- 仕切りの壁に埋まる位置のスポットは置かない（壁の厚みの ±0.12m）
	local function insidePartition(X, Y)
		for _, p in ipairs(GymPlan.PARTITIONS) do
			if p.axis == "x" and math.abs(X - p.at) < 0.12 and Y > p.from - 0.1 and Y < p.to + 0.1 then
				return true
			elseif p.axis == "y" and math.abs(Y - p.at) < 0.12 and X > p.from - 0.1 and X < p.to + 0.1 then
				return true
			end
		end
		return false
	end
	for i, r in ipairs(L.rails) do
		local h = ceilingY(r.ceiling) - L.railDrop
		local dx, dy = r.x1 - r.x0, r.y1 - r.y0
		local len = math.sqrt(dx * dx + dy * dy) -- 図面の長さ（m）
		local mid = pos((r.x0 + r.x1) / 2, h, (r.y0 + r.y1) / 2)
		local alongX = math.abs(dx) >= math.abs(dy)
		local worldLen = len * GymPlan.PLAN_SCALE -- GYM-101: 水平は倍率で伸びる
		local size = alongX and Vector3.new(worldLen, 0.04, 0.05) / MPS or Vector3.new(0.05, 0.04, worldLen) / MPS
		fixture(folder, "Rail_" .. i, size, CFrame.new(mid), railColor)
		-- スポットの見た目（レールに沿って等間隔・下向きの小さな発光円柱）
		local n = math.max(1, math.floor(worldLen / L.spotSpacing))
		for k = 0, n do
			local t = n == 0 and 0 or k / n
			local X, Y = r.x0 + dx * t, r.y0 + dy * t
			local key = ("%.2f,%.2f"):format(X, Y)
			if seen[key] or insidePartition(X, Y) then
				continue
			end
			seen[key] = true
			-- FIX-NATURAL-001: 円柱の上の面をレールの下の面（h - 0.02）にくっつける（前は 1.5cm すき間があいて浮いていた）
			local spotY = h - 0.02 - 0.06
			local can = fixture(
				folder,
				"Spot",
				Vector3.new(0.12, 0.09, 0.09) / MPS, -- Roblox の円柱は軸が X 方向（長さ 0.12・直径 0.09）
				CFrame.new(pos(X, spotY, Y)),
				lightColor,
				Enum.Material.Neon
			)
			can.Shape = Enum.PartType.Cylinder
			can.CFrame = CFrame.new(pos(X, spotY, Y)) * CFrame.Angles(0, 0, math.rad(90)) -- 円柱の軸を鉛直に
			spots += 1
		end
	end

	-- 実光源（SpotLight・真下向き）。影つきは Config.GYM_PLAN.LIGHT_SHADOWS_MAX 灯まで
	-- FIX-NATURAL-001（オーナー 2026-12-04「照明が多かったり、浮いているところが散見」）: 前は光る四角い器具（0.18m）を
	-- 天井から約 0.1m 下に置いていたので、レールにもつかず宙に浮いて見え、スポットとは別の照明が 8 つ増えて見えた。
	-- 光源は見えない小さな入れ物にして天井にくっつける（光はスポットの列から出ているように見える）
	local shadowed = 0
	for i, l in ipairs(L.lights) do
		local holderH = 0.04 -- 入れ物の高さ（m）
		local h = ceilingY(l.ceiling) - holderH / 2
		local lamp = fixture(
			folder,
			"LightSource_" .. i,
			Vector3.new(0.1, holderH, 0.1) / MPS,
			CFrame.new(pos(l.x, h, l.y)),
			lightColor,
			Enum.Material.SmoothPlastic
		)
		lamp.Transparency = 1
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Angle = L.angle
		light.Range = L.range
		light.Brightness = L.brightness
		light.Color = lightColor
		local wantShadow = l.shadows == true and shadowed < Config.GYM_PLAN.LIGHT_SHADOWS_MAX
		light.Shadows = wantShadow
		if wantShadow then
			shadowed += 1
		end
		light.Parent = lamp
	end

	folder:SetAttribute("SpotFixtures", spots)
	folder:SetAttribute("RealLights", #L.lights)
	folder:SetAttribute("ShadowedLights", shadowed)
	folder.Parent = parent
	return folder
end

return GymLights
