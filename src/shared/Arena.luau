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
		return Config.GYM_PLAN.ORIGIN + Vector3.new(GymPlan.RING_CENTER[1], 0, GymPlan.RING_CENTER[2]) / GymPlan.METERS_PER_STUD
	end
	local cck, k = Config.CCK, Config.WORLD_CLUSTER
	return cck.ORIGIN + Vector3.new(-k.RING_CENTER_M.X, k.RING_CENTER_M.Y, k.RING_CENTER_M.Z) / cck.METERS_PER_STUD
end

-- 遊ぶ場所のスポーン（Roblox 座標・床の上）。図面ベースのとき GymPlan.SPAWN
function Arena.spawnPosition()
	if Arena.planPrimary() then
		return Config.GYM_PLAN.ORIGIN + Vector3.new(GymPlan.SPAWN[1], 0, GymPlan.SPAWN[2]) / GymPlan.METERS_PER_STUD
	end
	return nil
end

-- 観戦席（床の上・Roblox 座標）。図面ベースのジムのとき GymPlan.SPECTATOR、そうでなければ nil
function Arena.spectatorPosition()
	if Arena.planPrimary() then
		return Config.GYM_PLAN.ORIGIN + Vector3.new(GymPlan.SPECTATOR[1], 0, GymPlan.SPECTATOR[2]) / GymPlan.METERS_PER_STUD
	end
	return nil
end

return Arena
