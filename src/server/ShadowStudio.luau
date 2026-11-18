-- SHADOW STUDIO（FR-2A）。ジャブ → キック → ガードを Config.SHADOW.ROUNDS 周（MVP は 3 周＝9 ステップ）見せ、ボタンで進む。
-- 精度ゲームではない。失敗演出なし（違うボタンを押しても「こっちだよ」と教えるだけ）。
-- サーバーが持つのは進み具合と完了だけ（スコア競争なし・FR-2A.3）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local LoadoutTypes = require(Shared.LoadoutTypes)

local Server = script.Parent
local PlayerState = require(Server.PlayerState)
local PlayerData = require(Server.PlayerData)
local BodyMotion = require(Server.BodyMotion)
local GearService = require(Server.GearService)

local ShadowStudio = {}

local SHADOW = Config.SHADOW
local sessions = {} -- [player] = { order, index, readyAt }
local VALID = { jab = true, kick = true, guard = true }

local function getParts(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and root and hum.Health > 0 then
		return char, root
	end
	return nil
end

local function notice(player, text)
	Remotes.Ui:FireClient(player, "notice", text)
end

local function beginStep(player, s)
	if sessions[player] ~= s then
		return
	end
	local index = s.index
	local technique = s.order[index]
	s.stepStart = Workspace:GetServerTimeNow()
	s.readyAt = s.stepStart + SHADOW.DEMO_SECONDS
	Remotes.ShadowEvent:FireClient(player, "step", {
		index = index,
		total = #s.order,
		technique = technique,
		readyIn = SHADOW.DEMO_SECONDS,
	})
	-- おてほん
	task.delay(0.6, function()
		if sessions[player] == s and s.index == index then
			local char = getParts(player)
			if char then
				BodyMotion.play(char, technique)
			end
		end
	end)
end

local function complete(player)
	sessions[player] = nil
	if PlayerState.get(player) == "shadow" then
		PlayerState.set(player, "lobby")
	end
	local unlocked = {}
	local data = PlayerData.get(player)
	if data then
		data.clears += 1 -- 完了フラグ（FR-2A.3）。装備の解禁を 1 つ進める
		unlocked = LoadoutTypes.newlyUnlocked(data.clears)
		PlayerData.markDirty(player)
		PlayerData.sync(player)
	end
	Remotes.ShadowEvent:FireClient(player, "complete", { unlocked = unlocked })
end

function ShadowStudio.start(player)
	if PlayerState.get(player) ~= "lobby" then
		notice(player, "いまは できないよ。おわってから ためしてね")
		return
	end
	if not PlayerData.get(player) then
		notice(player, "じゅんびちゅう。ちょっとまってね")
		return
	end
	local char, root = getParts(player)
	if not char then
		return
	end
	-- リングの近くにいること
	local ring = Config.WORLD.SHADOW_RING
	local flat = Vector3.new(root.Position.X - ring.X, 0, root.Position.Z - ring.Z)
	if flat.Magnitude > Config.WORLD.SHADOW_SIZE then
		notice(player, "リングの なかで はじめてね")
		return
	end

	local order = {}
	for _ = 1, SHADOW.ROUNDS do
		for _, step in ipairs(SHADOW.STEPS) do
			table.insert(order, step)
		end
	end
	local s = { order = order, index = 1, readyAt = math.huge }
	sessions[player] = s
	PlayerState.set(player, "shadow")
	GearService.setFull(player, false)
	Remotes.ShadowEvent:FireClient(player, "start", { total = #order })
	beginStep(player, s)
end

-- ボタン（ジャブ／キック／ガード）。時刻や点は受け取らない
function ShadowStudio.step(player, technique)
	local s = sessions[player]
	if not s or not VALID[technique] then
		return
	end
	if Workspace:GetServerTimeNow() < s.readyAt then
		return -- おてほんの間は押せない
	end
	local expected = s.order[s.index]
	if technique ~= expected then
		Remotes.ShadowEvent:FireClient(player, "hint", { technique = expected })
		return
	end
	s.readyAt = math.huge -- 二重に押されても進まないように
	local char = getParts(player)
	if char then
		BodyMotion.play(char, technique)
	end
	Remotes.ShadowEvent:FireClient(player, "stepDone", { index = s.index })
	s.index += 1
	-- 早く押しても、1 ステップは最短 MIN_STEP_SECONDS。合計の最短は ステップ数 × MIN_STEP_SECONDS
	local now = Workspace:GetServerTimeNow()
	local wait = math.max(SHADOW.STEP_GAP_SECONDS, s.stepStart + SHADOW.MIN_STEP_SECONDS - now)
	if s.index > #s.order then
		task.delay(wait, function()
			if sessions[player] == s then
				complete(player)
			end
		end)
	else
		task.delay(wait, function()
			beginStep(player, s)
		end)
	end
end

-- やめる／ロビーへ。テレポートは呼び出し側（Main）が行う
function ShadowStudio.leave(player)
	local s = sessions[player]
	sessions[player] = nil
	if PlayerState.get(player) == "shadow" then
		PlayerState.set(player, "lobby")
	end
	if s then
		Remotes.ShadowEvent:FireClient(player, "closed", {})
	end
end

Players.PlayerRemoving:Connect(function(player)
	sessions[player] = nil
end)

return ShadowStudio
