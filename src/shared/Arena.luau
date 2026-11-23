-- 今どちらのジムが「遊ぶ場所」か。図面ベースのジム（Config.GYM_PLAN・既定）か、Cluster 版（Config.WORLD_CLUSTER）か。
-- FightReadyService・WorldBuilder が同じ答えを使うための小さな置き場（データだけ・ロジックは持たない）。
-- TOWN-002: リングは 2 つ以上置ける（ジムのリング "gym" と、街のリング "town"）。試合は同時に 1 つだけで、
-- 使うリング（active）は FightReadyService が決める（だれもモンコンを着けていない試合前に、最初に着けた人のいちばん近いリング）。
-- 状態（どのリングを使うか）はサーバーの中だけ。クライアントは SmashState の ringCenter を見る。
local Config = require(script.Parent.Config)
local GymPlan = require(script.Parent.GymPlan)

local Arena = {}

-- [id] = { id, center = Vector3（床の上の中心）, floor = BasePart?（対戦床）, spectator = Vector3?, exit = Vector3?（試合のあとに戻す場所） }
local registry = {}
local order = {} -- 登録した順（ジムが先）
local activeId = "gym"

-- 図面ベースのジムが遊ぶ場所か（GYM_PLAN が有効で、出現場所もそこ）
function Arena.planPrimary()
	return Config.GYM_PLAN.ENABLED == true and Config.GYM_PLAN.SPAWN_HERE == true
end

-- ジムのリング中心（図面ベースか Cluster 版）。登録が無くても使える
local function gymCenter()
	if Arena.planPrimary() then
		return Config.GYM_PLAN.ORIGIN + GymPlan.planVector(GymPlan.RING_CENTER[1], 0, GymPlan.RING_CENTER[2])
	end
	local cck, k = Config.CCK, Config.WORLD_CLUSTER
	return cck.ORIGIN + Vector3.new(-k.RING_CENTER_M.X, k.RING_CENTER_M.Y, k.RING_CENTER_M.Z) / cck.METERS_PER_STUD
end

local function gymSpectator()
	if Arena.planPrimary() then
		return Config.GYM_PLAN.ORIGIN + GymPlan.planVector(GymPlan.SPECTATOR[1], 0, GymPlan.SPECTATOR[2])
	end
	return nil
end

-- リングを登録する（同じ id は上書き）。ジムのリングは登録しなくても "gym" として使える
function Arena.register(def)
	assert(type(def.id) == "string" and typeof(def.center) == "Vector3", "Arena.register: id と center が要る")
	if not registry[def.id] then
		table.insert(order, def.id)
	end
	registry[def.id] = def
end

-- 対戦床を登録したリングに結びつける（GymArena がジムのマットに使う）
function Arena.setFloor(id, part)
	local def = registry[id]
	if not def and id == "gym" then
		Arena.list() -- ジムを先頭に登録する
		def = registry.gym
	end
	if def then
		def.floor = part
	end
end

-- 登録したリングの一覧（ジムが無ければ先頭に足す）
function Arena.list()
	if not registry.gym then
		registry.gym = { id = "gym", center = gymCenter(), spectator = gymSpectator() }
		table.insert(order, 1, "gym")
	end
	local list = {}
	for _, id in ipairs(order) do
		table.insert(list, registry[id])
	end
	return list
end

function Arena.activeId()
	return activeId
end

-- 使うリングを変える（FightReadyService だけが呼ぶ）。登録の無い id は無視
function Arena.setActive(id)
	if id == "gym" or registry[id] then
		activeId = id
	end
end

-- pos からいちばん近いリング（水平の距離が maxDist 以内）。戻り値: id か nil
function Arena.nearest(pos, maxDist)
	local best, bestD = nil, maxDist
	for _, def in ipairs(Arena.list()) do
		local d = pos - def.center
		local h = Vector3.new(d.X, 0, d.Z).Magnitude
		if h <= bestD then
			best, bestD = def.id, h
		end
	end
	return best
end

-- 使っているリングの中心（Roblox 座標・studs）
function Arena.ringCenter()
	local def = registry[activeId]
	if def then
		return def.center
	end
	return gymCenter()
end

-- 使っているリングの対戦床（登録が無ければ nil。呼ぶ側が FightFloor 属性で探す）
function Arena.activeFloor()
	local def = registry[activeId]
	local floor = def and def.floor
	if floor and floor.Parent then
		return floor
	end
	return nil
end

-- 遊ぶ場所のスポーン（Roblox 座標・床の上）。図面ベースのとき GymPlan.SPAWN。ジムの出現場所（リングによらない）
function Arena.spawnPosition()
	if Arena.planPrimary() then
		return Config.GYM_PLAN.ORIGIN + GymPlan.planVector(GymPlan.SPAWN[1], 0, GymPlan.SPAWN[2])
	end
	return nil
end

-- 試合のあと・観戦席から戻す場所。街のリングならそのそば、ジムならジムの出現場所
function Arena.exitPosition()
	local def = registry[activeId]
	if def and def.exit then
		return def.exit
	end
	return Arena.spawnPosition()
end

-- 観戦席（床の上・Roblox 座標）。使っているリングのもの。無ければ nil
function Arena.spectatorPosition()
	local def = registry[activeId]
	if def and def.spectator then
		return def.spectator
	end
	if activeId == "gym" then
		return gymSpectator()
	end
	return nil
end

return Arena
