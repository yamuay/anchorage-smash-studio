-- サーバーの起動。ここでは配線だけをする。ゲームの真実は各サービスにある。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local Server = script.Parent
local SafetyService = require(Server.SafetyService)
local PlayerState = require(Server.PlayerState)
local PlayerData = require(Server.PlayerData)
local GearService = require(Server.GearService)
local WorldBuilder = require(Server.WorldBuilder)
local EntranceShow = require(Server.EntranceShow)
local BagGame = require(Server.BagGame)

SafetyService.apply()
PlayerData.init()
GearService.init()

-- クライアントから届くものは名前と文字列だけ。許可リストにないものは捨てる
local ACTIONS = {
	sync = true,
	enterShow = true,
	startBag = true,
	retryBag = true,
	toLobby = true,
	goLobby = true,
	lockerOpen = true,
	lockerClose = true,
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

local function handleAction(player, action)
	if action == "sync" then
		PlayerData.sync(player)
	elseif action == "enterShow" then
		EntranceShow.request(player)
	elseif action == "startBag" then
		BagGame.start(player)
	elseif action == "retryBag" then
		BagGame.retry(player)
	elseif action == "toLobby" then
		local state = PlayerState.get(player)
		if state == "bag" then
			BagGame.leave(player)
		elseif state == "show" then
			EntranceShow.skip(player)
		elseif player.Character then
			-- ロビーの状態でも「ロビーへ」はいつでも 1 タップで戻れる（FR-1.4）
			player.Character:PivotTo(WorldBuilder.lobbyCF())
		end
	elseif action == "goLobby" then
		-- 入場シーンが終わってリングの上にいるときの「ロビーへ」
		if PlayerState.get(player) == "lobby" and player.Character then
			player.Character:PivotTo(WorldBuilder.lobbyCF())
		end
	elseif action == "lockerOpen" then
		if PlayerState.get(player) == "lobby" then
			GearService.apply(player, true) -- ロッカールームでは 6 カテゴリすべてを見せる
		end
	elseif action == "lockerClose" then
		if PlayerState.get(player) == "lobby" then
			GearService.apply(player, false)
		end
	end
end

local world = WorldBuilder.build(function(player, action)
	-- ゲートの ProximityPrompt から
	if action == "openLocker" then
		if PlayerState.get(player) == "lobby" then
			Remotes.Ui:FireClient(player, "openLocker")
		end
	else
		handleAction(player, action)
	end
end)
BagGame.init(world.stations)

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

Remotes.BagHit.OnServerEvent:Connect(function(player, technique)
	if typeof(technique) ~= "string" then
		return
	end
	if not allow(player, "hit", 0.05) then
		return
	end
	BagGame.hit(player, technique)
end)

local function onPlayerAdded(player)
	player.CharacterAdded:Connect(function()
		-- リスポーンしたら、ミニゲームの途中でもロビーの状態に戻す（入場は EntranceShow が見張る）
		BagGame.abort(player, true)
	end)
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player)
	lastCall[player] = nil
	PlayerState.clear(player)
end)

print("[SmashStudio] サーバー起動")
