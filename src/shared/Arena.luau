-- 今どちらのジムが「遊ぶ場所」か。図面ベースのジム（Config.GYM_PLAN・既定）か、Cluster 版（Config.WORLD_CLUSTER）か。
-- FightReadyService・WorldBuilder が同じ答えを使うための小さな置き場（データだけ・ロジックは持たない）。
local Config = require(script.Parent.Config)
local GymPlan = require(script.Parent.GymPlan)

local Arena = {}

-- 図面ベースのジムが遊ぶ場所か（GYM_PLAN が有効で、出現場所もそこ）
function Arena.planPrimary()
	return Config.GYM_PLAN.ENABLED == true and Config.GYM_PLAN.SPAWN_HERE == true
end

-- リング中心の Roblox 座標（studs）。planPrimary のときは図面ベース、そうでなければ Cluster 版
function Arena.ringCenter()
	if Arena.planPrimary() then
		return Config.GYM_PLAN.ORIGIN + GymPlan.planVector(GymPlan.RING_CENTER[1], 0, GymPlan.RING_CENTER[2])
	end
	local cck, k = Config.CCK, Config.WORLD_CLUSTER
	return cck.ORIGIN + Vector3.new(-k.RING_CENTER_M.X, k.RING_CENTER_M.Y, k.RING_CENTER_M.Z) / cck.METERS_PER_STUD
end

-- 遊ぶ場所のスポーン（Roblox 座標・床の上）。図面ベースのとき GymPlan.SPAWN
function Arena.spawnPosition()
	if Arena.planPrimary() then
		return Config.GYM_PLAN.ORIGIN + GymPlan.planVector(GymPlan.SPAWN[1], 0, GymPlan.SPAWN[2])
	end
	return nil
end

-- 観戦席（床の上・Roblox 座標）。図面ベースのジムのとき GymPlan.SPECTATOR、そうでなければ nil
function Arena.spectatorPosition()
	if Arena.planPrimary() then
		return Config.GYM_PLAN.ORIGIN + GymPlan.planVector(GymPlan.SPECTATOR[1], 0, GymPlan.SPECTATOR[2])
	end
	return nil
end

-- TOWN-002: 街の中か（リングなしで戦える場所）。FukuokaTown.build が Workspace に範囲（TownMinX など）を書く。
-- 属性なのでクライアントからも同じ答えが出る（HUD のボタン）。街が無い place では常に false
function Arena.inTown(pos)
	local x0 = workspace:GetAttribute("TownMinX")
	local x1 = workspace:GetAttribute("TownMaxX")
	local z0 = workspace:GetAttribute("TownMinZ")
	local z1 = workspace:GetAttribute("TownMaxZ")
	if type(x0) ~= "number" or type(x1) ~= "number" or type(z0) ~= "number" or type(z1) ~= "number" then
		return false
	end
	if not (pos.X >= x0 and pos.X <= x1 and pos.Z >= z0 and pos.Z <= z1) then
		-- TOWN-REALMAP-001: 地図どおりの街の別エリア（太宰府・モールなど。属性 TownArea1〜）も街の中。今までの街には属性が無い
		-- EXPAND-AREAS-002: つないだ地域と、その間の道
		if workspace:GetAttribute("RealMapLive") == true then
			local links = require(script.Parent.RealLinkMap)
			if links.contains(pos) then
				return true
			end
		end
		for i = 1, 16 do
			local r = workspace:GetAttribute("TownArea" .. i)
			if typeof(r) ~= "Rect" then
				break
			end
			if pos.X >= r.Min.X and pos.X <= r.Max.X and pos.Z >= r.Min.Y and pos.Z <= r.Max.Y then
				return true
			end
		end
		return false
	end
	-- TOWN-LM100: 湾の形に陸を広げたとき、海の壁（z −11）より奥のジムの下は街ではない
	local seaZ = workspace:GetAttribute("TownSeaZ")
	local gx0 = workspace:GetAttribute("GymMinX")
	local gx1 = workspace:GetAttribute("GymMaxX")
	if type(seaZ) == "number" and type(gx0) == "number" and type(gx1) == "number" then
		-- FIX-AQUA-BTN-001: ジムの下は奥のはし（GymFarZ）まで。その先の沖（海の水族館など）は街。属性が無い place は前と同じ
		local farZ = workspace:GetAttribute("GymFarZ")
		if pos.Z > seaZ and pos.X >= gx0 and pos.X <= gx1 and (type(farZ) ~= "number" or pos.Z <= farZ) then
			return false
		end
	end
	-- ホール（扉の前の床）とジムは街ではない
	local hx0 = workspace:GetAttribute("HallMinX")
	local hx1 = workspace:GetAttribute("HallMaxX")
	local hz = workspace:GetAttribute("TownHallZ")
	if type(hx0) == "number" and type(hx1) == "number" and type(hz) == "number" then
		-- FIX-TOWN-GATES-001: ホールとジムは奥のはし（HallFarZ）まで。その先の沖は街。属性が無い place は前と同じ
		local hallFar = workspace:GetAttribute("HallFarZ")
		if pos.X >= hx0 and pos.X <= hx1 and pos.Z > hz and (type(hallFar) ~= "number" or pos.Z <= hallFar) then
			return false
		end
	end
	return true
end

-- NAV-10MIN-001（Codex A8 P1）: ジムの正面の壁より外のホールか（とびらを出て、街に入る手前）。図面のジムのときだけ
function Arena.inHall(pos)
	if not Arena.planPrimary() or Arena.inTown(pos) then
		return false
	end
	local wall = (GymPlan.FACADE.y0 + GymPlan.FACADE.y1) / 2
	return pos.Z < (Config.GYM_PLAN.ORIGIN + GymPlan.planVector(0, 0, wall)).Z
end

return Arena
