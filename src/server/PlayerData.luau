-- 保存データ（FR-5.6）。保存するのは装備の選択・クリア回数・入場を見たかだけ。バッグの点は保存しない（設計 B-5）。
-- 本名・学校・SNS ID などは扱わない。キーは Roblox の UserId のみ。
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LoadoutTypes = require(Shared.LoadoutTypes)
local Remotes = require(Shared.Remotes)

local PlayerData = {}

local STORE_NAME = "SmashStudioProfile_v1"
local AUTOSAVE_SECONDS = 20

-- 未公開の Place などで取れなくても、遊べるようにする（その回は保存しない）
local storeOk, store = pcall(function()
	return DataStoreService:GetDataStore(STORE_NAME)
end)
if not storeOk then
	warn("[PlayerData] DataStore を取得できません: " .. tostring(store))
	store = nil
end
local profiles = {} -- [player] = data
local canSave = {} -- 読み込みに失敗したときは上書きしない
local dirty = {}

local loadedEvent = Instance.new("BindableEvent")
PlayerData.Loaded = loadedEvent.Event

local function defaults()
	return {
		version = 1,
		loadout = LoadoutTypes.default(),
		clears = 0, -- 試合（コーチとの練習も）を終えた回数（装備の解禁に使う）
		introSeen = false,
	}
end

local function keyOf(player)
	return "u_" .. player.UserId
end

-- 待っても直らない失敗（Studio の API Services が OFF・未公開の Place など）。リトライしない
local unavailable = (store == nil)
local warnedUnavailable = false
local function isPermanentFailure(err)
	local text = string.lower(tostring(err))
	return string.find(text, "studio access", 1, true) ~= nil
		or string.find(text, "studioaccesstoapis", 1, true) ~= nil
		or string.find(text, "publish", 1, true) ~= nil
		or string.find(text, "403", 1, true) ~= nil
end

local function load(player)
	local ok, data
	if unavailable then
		-- DataStore が使えないとわかっているときは、待たずにすぐ遊べる（保存はしない）
		ok, data = false, "DataStore が使えません"
	else
		for attempt = 1, 3 do
			ok, data = pcall(function()
				return store:GetAsync(keyOf(player))
			end)
			if ok then
				break
			end
			if isPermanentFailure(data) then
				unavailable = true
				break
			end
			if attempt < 3 then
				task.wait(1)
			end
		end
	end

	local profile = defaults()
	if ok then
		if type(data) == "table" then
			if type(data.clears) == "number" then
				profile.clears = math.max(0, math.floor(data.clears))
			end
			if type(data.introSeen) == "boolean" then
				profile.introSeen = data.introSeen
			end
			profile.loadout = LoadoutTypes.sanitize(data.loadout, profile.clears)
		end
		canSave[player] = true
	else
		canSave[player] = false
		if not warnedUnavailable then
			warnedUnavailable = true -- 警告は 1 回だけ
			warn(
				"[PlayerData] 保存データを読めません。この回は保存しません（Studio なら Game Settings の Security で"
					.. " Enable Studio Access to API Services を確認）: "
					.. tostring(data)
			)
		end
	end
	return profile
end

function PlayerData.get(player)
	return profiles[player]
end

function PlayerData.snapshot(player)
	local p = profiles[player]
	if not p then
		return nil
	end
	return {
		loadout = p.loadout,
		clears = p.clears,
		introSeen = p.introSeen,
	}
end

function PlayerData.sync(player)
	local snap = PlayerData.snapshot(player)
	if snap then
		Remotes.ProfileSync:FireClient(player, snap)
	end
end

function PlayerData.markDirty(player)
	dirty[player] = true
end

-- 試合を 1 回終えた。装備の解禁に使う回数を 1 増やして保存・同期する。戻り値: 新しい回数（保存データが無い人は nil）
function PlayerData.addClear(player)
	local p = profiles[player]
	if not p then
		return nil
	end
	p.clears += 1
	dirty[player] = true
	PlayerData.sync(player)
	return p.clears
end

-- 色の選択。許可リストにある解禁済みの色だけ受け付ける（クライアントを信じない）
function PlayerData.setPick(player, categoryId, colorId)
	local p = profiles[player]
	if not p or type(categoryId) ~= "string" or type(colorId) ~= "string" then
		return false
	end
	local entry = LoadoutTypes.getColor(categoryId, colorId)
	if not entry or not LoadoutTypes.isUnlocked(entry, p.clears) then
		return false
	end
	p.loadout[categoryId] = colorId
	dirty[player] = true
	return true
end

function PlayerData.save(player)
	local p = profiles[player]
	if not p or not canSave[player] then
		return
	end
	local ok, err = pcall(function()
		store:SetAsync(keyOf(player), p)
	end)
	if ok then
		dirty[player] = nil
	else
		warn("[PlayerData] 保存に失敗: " .. tostring(err))
	end
end

local function onAdded(player)
	local profile = load(player)
	if player.Parent ~= Players then
		return
	end
	profiles[player] = profile
	PlayerData.sync(player)
	loadedEvent:Fire(player)
end

function PlayerData.init()
	Players.PlayerAdded:Connect(function(player)
		task.spawn(onAdded, player)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onAdded, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		PlayerData.save(player)
		profiles[player] = nil
		canSave[player] = nil
		dirty[player] = nil
	end)

	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do
			PlayerData.save(player)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			local pending = {}
			for player in pairs(dirty) do
				table.insert(pending, player) -- 保存中に dirty が変わっても壊れないよう、先に写す
			end
			for _, player in ipairs(pending) do
				PlayerData.save(player)
			end
		end
	end)
end

return PlayerData
