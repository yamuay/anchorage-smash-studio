-- サーバーの起動。ここでは配線だけをする。ゲームの真実は各サービスにある。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local CombatMotionConfig = require(Shared.CombatMotionConfig)

local Server = script.Parent
local SafetyService = require(Server.SafetyService)
local PlayerState = require(Server.PlayerState)
local PlayerData = require(Server.PlayerData)
local GearService = require(Server.GearService)
local WorldBuilder = require(Server.WorldBuilder)
local EntranceShow = require(Server.EntranceShow)
local BagGame = require(Server.BagGame)
local ShadowStudio = require(Server.ShadowStudio)
local FightReadyService = require(Server.FightReadyService)
local SmashCombatService = require(Server.SmashCombatService)
local SmashMatchService = require(Server.SmashMatchService)

SafetyService.apply()
PlayerData.init()
GearService.init()

-- クライアントから届くものは名前と文字列だけ。許可リストにないものは捨てる
local ACTIONS = {
	sync = true,
	enterShow = true,
	startShadow = true,
	goShadow = true,
	goBag = true,
	toLobby = true,
	lockerOpen = true,
	lockerClose = true,
	coach = true,
	keepGear = true, -- 入場のあと、入場装備のまま（FR-5.10）
	fightGear = true, -- 入場のあと、戦闘装備に戻す（既定）
}

local lastCall = {} -- [player][key] = os.clock()
local function allow(player, key, minInterval)
	local t = lastCall[player]
	if not t then
		t = {}
		lastCall[player] = t
	end
	local now = os.clock()
	if t[key] and now - t[key] < minInterval then
		return false
	end
	t[key] = now
	return true
end

local coachIndex = {} -- [player] = 次に言うことばの番号

local function teleport(player, cf)
	if player.Character then
		player.Character:PivotTo(cf)
	end
end

-- 旧ロビー（シャドー・バッグ・入場）が無いとき（Config.WORLD_CLUSTER.LEGACY_LOBBY=false）は、その行き先が無いので受け付けない
local LEGACY_ONLY_ACTIONS = { goShadow = true, goBag = true, startShadow = true, enterShow = true }

local function handleAction(player, action)
	if LEGACY_ONLY_ACTIONS[action] and not WorldBuilder.legacyActive() then
		Remotes.Ui:FireClient(player, "notice", "いまは つかえないよ")
		return
	end
	local state = PlayerState.get(player)
	if action == "sync" then
		PlayerData.sync(player)
	elseif action == "enterShow" then
		EntranceShow.request(player)
	elseif action == "startShadow" then
		ShadowStudio.start(player)
	elseif action == "goShadow" then
		-- 「シャドー」ボタン: リングの開始パッドの近くへ
		if state == "lobby" then
			local p = Config.WORLD.GO_SHADOW
			teleport(player, CFrame.lookAt(p, p + Vector3.new(0, 0, -1)))
		end
	elseif action == "goBag" then
		-- 「パワーバッグ」ボタン: バッグの前へ（近づくと UI が出る）
		if state == "lobby" then
			local p = Config.WORLD.GO_BAG
			local b = Config.WORLD.BAG_POS
			teleport(player, CFrame.lookAt(p, Vector3.new(b.X, p.Y, b.Z)))
		end
	elseif action == "toLobby" then
		-- 「ロビーへ」はいつでも 1 タップで戻れる（FR-1.4）
		if state == "show" then
			EntranceShow.skip(player) -- 後始末とテレポートは EntranceShow が行う
		else
			if state == "bag" then
				BagGame.leave(player)
			elseif state == "shadow" then
				ShadowStudio.leave(player)
			end
			teleport(player, WorldBuilder.lobbyCF())
		end
	elseif action == "lockerOpen" then
		if state == "lobby" then
			GearService.setFull(player, true) -- ロッカールームでは 6 カテゴリすべてを見せる
		end
	elseif action == "lockerClose" then
		if state == "lobby" then
			GearService.setFull(player, false)
		end
	elseif action == "keepGear" then
		if state == "lobby" then
			GearService.setKeepEntrance(player, true)
		end
	elseif action == "fightGear" then
		if state == "lobby" then
			GearService.setKeepEntrance(player, false)
		end
	elseif action == "coach" then
		local i = (coachIndex[player] or 0) % #Config.COACH_LINES + 1
		coachIndex[player] = i
		Remotes.Ui:FireClient(player, "notice", Config.COACH_LINES[i])
	end
end

local world = WorldBuilder.build(function(player, action)
	-- ProximityPrompt から（受付・シャドー開始パッド・ゲート）
	if action == "openLocker" then
		if PlayerState.get(player) == "lobby" then
			Remotes.Ui:FireClient(player, "openLocker")
		end
	else
		handleAction(player, action)
	end
end)
BagGame.init(world.bag)
FightReadyService.init() -- P1-SMASH-001。Config.WORLD_CLUSTER.ENABLED が false なら何もしない
SmashCombatService.init() -- P1-SMASH-002。FightReady 同士のヒット・ふっとび・リングアウト・ストック
SmashMatchService.init() -- P1-SMASH-003。FightReady 2 人で 180 秒・FFA・観戦席・順位

Remotes.RequestAction.OnServerEvent:Connect(function(player, action)
	if typeof(action) ~= "string" or not ACTIONS[action] then
		return
	end
	if not allow(player, "action_" .. action, 0.3) then
		return
	end
	handleAction(player, action)
end)

Remotes.SetLoadout.OnServerEvent:Connect(function(player, categoryId, colorId)
	if typeof(categoryId) ~= "string" or typeof(colorId) ~= "string" then
		return
	end
	if not allow(player, "loadout", 0.15) then
		return
	end
	if PlayerData.setPick(player, categoryId, colorId) then
		GearService.apply(player)
		PlayerData.sync(player)
	else
		PlayerData.sync(player) -- 受け付けなかったときは、画面を正しい状態に戻す
	end
end)

Remotes.SkipShow.OnServerEvent:Connect(function(player)
	if allow(player, "skip", 0.3) then
		EntranceShow.skip(player)
	end
end)

Remotes.BagHit.OnServerEvent:Connect(function(player, technique, gestureId)
	if typeof(technique) ~= "string" or not CombatMotionConfig.isGesture(gestureId) then
		return -- gestureId は許可リストの検査だけ（技の名前 technique が正）
	end
	if not WorldBuilder.legacyActive() or not allow(player, "hit", 0.1) then
		return
	end
	BagGame.hit(player, technique)
end)

Remotes.ShadowStep.OnServerEvent:Connect(function(player, technique, gestureId)
	if typeof(technique) ~= "string" or not CombatMotionConfig.isGesture(gestureId) then
		return
	end
	if not WorldBuilder.legacyActive() or not allow(player, "shadowStep", 0.2) then
		return
	end
	ShadowStudio.step(player, technique)
end)

local function onPlayerAdded(player)
	player.CharacterAdded:Connect(function()
		-- リスポーンしたら、バッグ・シャドーの途中でもロビーの状態に戻す（入場は EntranceShow が見張る）
		BagGame.abort(player, true)
		ShadowStudio.leave(player)
	end)
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player)
	lastCall[player] = nil
	coachIndex[player] = nil
	PlayerState.clear(player)
end)

print("[SmashStudio] サーバー起動")
