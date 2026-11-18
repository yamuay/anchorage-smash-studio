-- スキルミニゲーム（POWER BAG 型・FR-2）。スコアと判定はすべてサーバーで決める。
-- クライアントは「パンチ／キックを押した」という意図だけを送る。時間・点・コンボはここで数える。
-- 失敗しても損失・罵倒はなし。ミスは 0 点でコンボが途切れるだけ。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local LoadoutTypes = require(Shared.LoadoutTypes)

local Server = script.Parent
local PlayerState = require(Server.PlayerState)
local PlayerData = require(Server.PlayerData)
local GearService = require(Server.GearService)
local WorldBuilder = require(Server.WorldBuilder)

local BagGame = {}

local rng = Random.new()
local stations = {}
local stationOwner = {} -- [index] = player
local sessions = {} -- [player] = session

local GRADE_COLORS = {
	perfect = Color3.fromRGB(255, 220, 60),
	great = Color3.fromRGB(110, 230, 120),
	good = Color3.fromRGB(120, 190, 255),
	miss = Color3.fromRGB(200, 200, 210),
}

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

local function randomTarget()
	return rng:NextInteger(1, 2) == 1 and "punch" or "kick"
end

-- サンドバッグのゆれと火花
local function swingBag(st, strong, grade)
	local angle = -(strong and 0.5 or 0.3)
	local out = st.pivot * CFrame.Angles(0, 0, angle) * CFrame.new(0, -st.len / 2, 0) * CFrame.Angles(0, 0, math.rad(90))
	TweenService:Create(st.bag, TweenInfo.new(0.07), { CFrame = out }):Play()
	task.delay(0.07, function()
		TweenService
			:Create(
				st.bag,
				TweenInfo.new(0.4, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out),
				{ CFrame = st.rest }
			)
			:Play()
	end)
	st.emitter.Color = ColorSequence.new(GRADE_COLORS[grade] or GRADE_COLORS.good)
	st.emitter:Emit(strong and 14 or 6)
end

-- パンチ・キックの体の動き（Motor6D の C0 を一瞬回す。R15 のみ。なければ何もしない）
local originalC0 = setmetatable({}, { __mode = "k" })
local function poke(char, motorName, angle)
	local motor
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("Motor6D") and d.Name == motorName then
			motor = d
			break
		end
	end
	if not motor then
		return
	end
	if not originalC0[motor] then
		originalC0[motor] = motor.C0
	end
	local base = originalC0[motor]
	TweenService:Create(motor, TweenInfo.new(0.06), { C0 = base * CFrame.Angles(angle, 0, 0) }):Play()
	task.delay(0.12, function()
		if motor.Parent then
			TweenService:Create(motor, TweenInfo.new(0.15), { C0 = base }):Play()
		end
	end)
end

local function bodyMotion(player, technique)
	local char = player.Character
	if not char then
		return
	end
	if technique == "punch" then
		poke(char, "RightShoulder", math.rad(90))
	else
		poke(char, "RightHip", math.rad(75))
	end
end

local function gradeOf(dist)
	local z = Config.ZONES
	if dist <= z.perfect then
		return "perfect"
	elseif dist <= z.great then
		return "great"
	elseif dist <= z.good then
		return "good"
	end
	return "miss"
end

local function releaseStation(player)
	local s = sessions[player]
	if s and stationOwner[s.station] == player then
		stationOwner[s.station] = nil
	end
	sessions[player] = nil
end

local function finishRound(player, s)
	if s.finished then
		return
	end
	s.finished = true
	local data = PlayerData.get(player)
	local best = data and data.bestScore or 0
	local newBest = false
	local cleared = s.score >= Config.CLEAR_SCORE
	local unlocked = {}
	if data then
		if s.score > data.bestScore then
			data.bestScore = s.score
			best = s.score
			newBest = true
		end
		if cleared then
			data.clears += 1
			unlocked = LoadoutTypes.newlyUnlocked(data.clears)
		end
		PlayerData.markDirty(player)
		PlayerData.sync(player)
	end
	Remotes.BagEvent:FireClient(player, "end", {
		score = s.score,
		best = best,
		newBest = newBest,
		cleared = cleared,
		need = math.max(0, Config.CLEAR_SCORE - s.score),
		clearScore = Config.CLEAR_SCORE,
		unlocked = unlocked,
		hits = s.hits,
	})
	-- 結果画面のまま放っておかれても、サンドバッグを独り占めしない
	local token = s.token
	task.delay(Config.RESULT_IDLE_SECONDS, function()
		if sessions[player] == s and s.token == token and s.finished then
			BagGame.leave(player)
		end
	end)
end

local function startRound(player)
	local s = sessions[player]
	if not s then
		return
	end
	s.token += 1
	local token = s.token
	s.finished = false
	s.score = 0
	s.combo = 0
	s.hits = 0
	s.lastHit = -math.huge
	s.target = randomTarget()
	local now = Workspace:GetServerTimeNow()
	s.t0 = now + Config.COUNTDOWN_SECONDS
	s.endT = s.t0 + Config.ROUND_SECONDS
	Remotes.BagEvent:FireClient(player, "ready", {
		station = s.station,
		t0 = s.t0,
		endT = s.endT,
		period = Config.GAUGE_PERIOD,
		round = Config.ROUND_SECONDS,
		target = s.target,
	})
	task.delay(Config.COUNTDOWN_SECONDS + Config.ROUND_SECONDS, function()
		if sessions[player] == s and s.token == token then
			finishRound(player, s)
		end
	end)
end

function BagGame.init(builtStations)
	stations = builtStations
end

function BagGame.start(player)
	if PlayerState.get(player) ~= "lobby" then
		return
	end
	if not PlayerData.get(player) then
		notice(player, "じゅんびちゅう。ちょっとまってね")
		return
	end
	local char = getParts(player)
	if not char then
		return
	end
	local index
	for i = 1, #stations do
		if not stationOwner[i] then
			index = i
			break
		end
	end
	if not index then
		notice(player, "ぜんぶ つかっているよ。ちょっとまってね")
		return
	end
	stationOwner[index] = player
	sessions[player] = { station = index, token = 0, finished = true }
	PlayerState.set(player, "bag")
	GearService.apply(player, false)
	char:PivotTo(stations[index].stand)
	startRound(player)
end

function BagGame.retry(player)
	local s = sessions[player]
	if s and PlayerState.get(player) == "bag" and s.finished then
		startRound(player)
	end
end

-- ロビーへ（ボタン）。ステーションを空けて、ロビーの入口へ戻す
function BagGame.leave(player)
	if PlayerState.get(player) ~= "bag" then
		return
	end
	releaseStation(player)
	PlayerState.set(player, "lobby")
	local char = getParts(player)
	if char then
		char:PivotTo(WorldBuilder.lobbyCF())
	end
	Remotes.BagEvent:FireClient(player, "closed", {})
end

-- リスポーン・退出のとき。テレポートはしない
function BagGame.abort(player, notify)
	if not sessions[player] then
		return
	end
	releaseStation(player)
	if PlayerState.get(player) == "bag" then
		PlayerState.set(player, "lobby")
	end
	if notify then
		Remotes.BagEvent:FireClient(player, "closed", {})
	end
end

function BagGame.hit(player, technique)
	local s = sessions[player]
	if not s or s.finished then
		return
	end
	if technique ~= "punch" and technique ~= "kick" then
		return
	end
	local now = Workspace:GetServerTimeNow()
	if now < s.t0 or now > s.endT + 0.25 then
		return
	end
	if now - s.lastHit < Config.HIT_MIN_INTERVAL then
		return
	end
	s.lastHit = now

	if technique ~= s.target then
		Remotes.BagEvent:FireClient(player, "wrong", { target = s.target })
		return
	end

	-- 通信の遅れを補正する（クライアントの時刻は信じない）
	local latency = math.clamp(player:GetNetworkPing(), 0, Config.MAX_LATENCY_COMP)
	local t = math.max(s.t0, now - latency)
	local pos = Config.gaugePos(t - s.t0, Config.GAUGE_PERIOD)
	local grade = gradeOf(math.abs(pos - 0.5))

	local points = Config.POINTS[grade]
	if grade == "miss" then
		s.combo = 0
	else
		points += math.min(s.combo, Config.COMBO_CAP) * Config.COMBO_STEP
		s.combo += 1
		s.target = randomTarget()
	end
	s.score += points
	s.hits += 1

	local st = stations[s.station]
	if st then
		swingBag(st, grade == "perfect" or grade == "great", grade)
	end
	bodyMotion(player, technique)

	Remotes.BagEvent:FireClient(player, "result", {
		grade = grade,
		points = points,
		score = s.score,
		combo = s.combo,
		target = s.target,
	})
end

Players.PlayerRemoving:Connect(function(player)
	BagGame.abort(player, false)
end)

return BagGame
