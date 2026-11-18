-- 入場シーン（FR-6）。勝敗・スコアなし。最大 4 人が同時に入場できる（FR-6.4）。
-- 流れ: joined（合流の受付）→ walk → emote → spot → hero → finish。位置はサーバーが決める。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local Server = script.Parent
local PlayerState = require(Server.PlayerState)
local PlayerData = require(Server.PlayerData)
local GearService = require(Server.GearService)
local WorldBuilder = require(Server.WorldBuilder)

local EntranceShow = {}

local SHOW = Config.SHOW
local session = nil -- { state = "join" | "running", slots = {[i] = player}, joinEnd = number }
local skipFlags = {}
local charOf = {} -- 入場を始めたときのキャラクター（リスポーンで別人扱いにする）

local function notice(player, text)
	Remotes.Ui:FireClient(player, "notice", text)
end

local function getParts(player)
	local char = player.Character
	if not char then
		return nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if hum and root and hum.Health > 0 then
		return char, hum, root
	end
	return nil
end

local function laneX(slot)
	return (slot - (SHOW.MAX_PLAYERS + 1) / 2) * SHOW.LANE_SPACING
end

local function lanePoint(v, slot, y)
	return Vector3.new(v.X + laneX(slot), y or v.Y, v.Z)
end

local function alive(player)
	if player.Parent ~= Players or skipFlags[player] then
		return false
	end
	if PlayerState.get(player) ~= "show" then
		return false
	end
	local char = getParts(player)
	return char ~= nil and char == charOf[player]
end

local function waitSeconds(player, seconds)
	local untilT = os.clock() + seconds
	while os.clock() < untilT do
		if not alive(player) then
			return false
		end
		task.wait(0.1)
	end
	return true
end

-- まず Humanoid:MoveTo で歩かせる。本人のキャラは操作スクリプトに上書きされて動かないことがあるので、
-- 1 秒たっても進まなければ、サーバーが少しずつ運ぶ（歩く動きは出ないが、必ず着く）。
local function walkTo(player, target)
	local timeout = os.clock() + 25
	local lastCommand = 0
	local checkAt = os.clock() + 1
	local checkDist = math.huge
	local manual = false
	local lastStep = os.clock()
	while os.clock() < timeout do
		if not alive(player) then
			return false
		end
		local char, hum, root = getParts(player)
		local flat = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
		local dist = flat.Magnitude
		if dist < 3 then
			return true
		end
		local now = os.clock()
		if not manual then
			if now - lastCommand > 1 then
				hum:MoveTo(target)
				lastCommand = now
			end
			if now >= checkAt then
				if checkDist - dist < 1 then
					manual = true
				end
				checkDist = dist
				checkAt = now + 1
			end
		else
			local step = math.min(dist, SHOW.WALK_SPEED * (now - lastStep))
			local dir = flat.Unit
			local newPos = root.Position + dir * step
			char:PivotTo(CFrame.lookAt(newPos, newPos + dir))
		end
		lastStep = os.clock()
		task.wait(manual and 0.03 or 0.1)
	end
	return true
end

-- 入場の後始末。完走でも途中でやめても、必ずここを通る
local function finishPlayer(player, completed)
	skipFlags[player] = nil
	charOf[player] = nil
	if player.Parent ~= Players then
		return
	end
	if PlayerState.get(player) == "show" then
		PlayerState.set(player, "lobby")
	end
	local char, hum = getParts(player)
	if hum then
		hum.WalkSpeed = Config.NORMAL_WALK_SPEED
	end
	-- 終わったら戦闘装備へ戻す（既定）。入場装備のままにしたい人は、終わりのパネルで 1 タップ選ぶ（FR-5.10）
	GearService.setKeepEntrance(player, false)
	GearService.apply(player, false)
	if completed then
		local data = PlayerData.get(player)
		if data and not data.introSeen then
			data.introSeen = true
			PlayerData.markDirty(player)
			PlayerData.sync(player)
		end
		Remotes.ShowEvent:FireClient(player, "finish", {})
	else
		if char then
			char:PivotTo(WorldBuilder.lobbyCF())
		end
		Remotes.ShowEvent:FireClient(player, "skipped", {})
	end
end

local function runPlayer(player, slot)
	local wps = Config.SHOW_WAYPOINTS
	local _, hum = getParts(player)
	if not hum or not alive(player) then
		finishPlayer(player, false)
		return
	end
	hum.WalkSpeed = SHOW.WALK_SPEED
	Remotes.ShowEvent:FireClient(player, "walk", { slot = slot })

	local ok = walkTo(player, lanePoint(wps[2], slot)) and walkTo(player, lanePoint(wps[3], slot))
	if ok then
		Remotes.ShowEvent:FireClient(player, "emote", { seconds = SHOW.EMOTE_SECONDS })
		ok = waitSeconds(player, SHOW.EMOTE_SECONDS)
	end
	if ok then
		Remotes.ShowEvent:FireClient(player, "spot", {})
		ok = walkTo(player, lanePoint(Config.SHOW_SPOT, slot))
	end
	if ok then
		local char, hum2, root = getParts(player)
		if char then
			hum2.WalkSpeed = 0
			-- 観客（ロビー側）を向いて決めポーズ
			char:PivotTo(CFrame.lookAt(root.Position, root.Position + Vector3.new(0, 0, 1)))
			Remotes.ShowEvent:FireClient(player, "hero", { seconds = SHOW.HERO_SECONDS })
			ok = waitSeconds(player, SHOW.HERO_SECONDS)
		else
			ok = false
		end
	end
	finishPlayer(player, ok)
end

local function runSession(s)
	s.state = "running"
	local pending = 0
	for slot, player in pairs(s.slots) do
		pending += 1
		task.spawn(function()
			runPlayer(player, slot)
			pending -= 1
		end)
	end
	while pending > 0 do
		task.wait(0.5)
	end
	if session == s then
		session = nil
	end
end

function EntranceShow.request(player)
	if PlayerState.get(player) ~= "lobby" then
		notice(player, "いまは できないよ。おわってから ためしてね")
		return
	end
	if not PlayerData.get(player) then
		notice(player, "じゅんびちゅう。ちょっとまってね")
		return
	end
	if session and session.state ~= "join" then
		notice(player, "いま にゅうじょうちゅう。おわるまで ちょっとまってね")
		return
	end
	local char, hum, root = getParts(player)
	if not char then
		return
	end
	if not session then
		local s = { state = "join", slots = {}, joinEnd = os.clock() + SHOW.JOIN_SECONDS }
		session = s
		task.delay(SHOW.JOIN_SECONDS, function()
			runSession(s)
		end)
	end
	local slot
	for i = 1, SHOW.MAX_PLAYERS do
		if not session.slots[i] then
			slot = i
			break
		end
	end
	if not slot then
		notice(player, "いっぱいだよ。つぎのかいで あそぼう")
		return
	end

	session.slots[slot] = player
	PlayerState.set(player, "show")
	skipFlags[player] = nil
	charOf[player] = char
	GearService.apply(player, true) -- 入場ガウン・入場マスクを着る（FR-5.10）

	local wps = Config.SHOW_WAYPOINTS
	local start = lanePoint(wps[1], slot, 3.5)
	char:PivotTo(CFrame.lookAt(start, lanePoint(wps[2], slot, 3.5)))
	hum.WalkSpeed = 0
	Remotes.ShowEvent:FireClient(player, "joined", {
		slot = slot,
		seconds = math.max(0, session.joinEnd - os.clock()),
	})
end

-- 「ロビーへ」「スキップ」。合流の受付中なら席を空ける。進行中は旗を立てるだけ（後始末は runPlayer）
function EntranceShow.skip(player)
	if PlayerState.get(player) ~= "show" then
		return
	end
	skipFlags[player] = true
	if session and session.state == "join" then
		for i, p in pairs(session.slots) do
			if p == player then
				session.slots[i] = nil
			end
		end
		finishPlayer(player, false)
	end
end

return EntranceShow
