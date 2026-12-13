-- ONBOARD-30S-001（オーナー 2026-12-12「中で」）: はじめて来た人を、すぐにコーチとの練習へ入れる（Config.ONBOARD）。
-- 保存の introSeen が false の人だけ（保存データを読めなかった人は「分からない」なので入れない）。
-- 出現して AUTO_DELAY 秒たったら、サーバーがモンコンを着けて（FightReadyService.request）、リングの中のコーチの正面へ運ぶ。
-- 練習が始まるまでの待ち（PRACTICE_DELAY）・コーチは攻めない（S4）は今までどおり。やめるのは今までと同じ「やめる」ボタン。
-- だれかがモンコンを着けている・試合や結果の画面のあいだ・街の中では何もしない。
-- 自動で入れた子がいるあいだ（その子がモンコンを外す・ぬける・その回の結果が出るまで）は、ほかの子はモンコンを着けられない
-- （自分で決めずに対戦に入れない・Codex P1。試合の入り口〔SmashMatchService〕は変えず、FightReadyService の確認を 1 つ足すだけ）。
-- 自動の前に自分で着けた・外した子には、自動では何もしない（Codex P2）。
-- introSeen は、コーチが出て練習が本当に始まったときに true にする（Codex P2）。
-- クライアントからは何も受け取らない（新しい Remote はない）。
-- ONBOARD-FIGHT-001（2026-12-14）: 1 戦目を、打ってこない練習から手かげんしたコーチとのスパー（Config.ONBOARD.SPAR_LEVEL）に変えた。
-- あわせて、はじめて来た人がどこまで進んだかを Roblox の解析のファネル（AnalyticsService）に出す。
-- 送るのは段の番号と名前だけ（Roblox が人数を数える。名前・ID・ほかの情報は送らない）。
local Players = game:GetService("Players")
local AnalyticsService = game:GetService("AnalyticsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)

local PlayerData = require(script.Parent.PlayerData)
local FightReadyService = require(script.Parent.FightReadyService)
local SmashMatchService = require(script.Parent.SmashMatchService)

local O = Config.ONBOARD
local M = Config.SMASH.MATCH
-- 練習が始まるのを見はる長さ（着けてから。コーチを待つ長さ〔SmashMatchService の COACH_WAIT 10 秒〕より長く・Codex P2）
local MARK_SECONDS = M.PRACTICE_DELAY + 20

local OnboardService = {}

-- ONBOARD-FIGHT-001: ファネルの段（1 人につき 1 回だけ数える）
local FUNNEL = {
	{ step = 1, name = "Spawned" }, -- はじめて来て、キャラが出た（保存で「はじめて」と分かった人だけ）
	{ step = 2, name = "FirstFightStarted" }, -- コーチとの 1 戦目が始まった
	{ step = 3, name = "FirstFightEnded" }, -- 1 戦目の結果まで遊んだ
	{ step = 4, name = "SecondRound" }, -- 2 回目の試合・練習を始めた
}
local funnelDone = {} -- [player] = { [step] = true }

local function funnel(player, index)
	if not (O.FUNNEL == true) or player.Parent ~= Players then
		return
	end
	local done = funnelDone[player]
	if not done then
		done = {}
		funnelDone[player] = done
	end
	-- 前の段を数えていない人は数えない（はじめての人だけを、順に数える）
	if done[index] or (index > 1 and not done[index - 1]) then
		return
	end
	done[index] = true
	local row = FUNNEL[index]
	local ok, err = pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, row.step, row.name)
	end)
	if not ok then
		warn("[OnboardService] ファネルを送れない: " .. tostring(err))
	end
end

-- 5 分遊び続けたかは、ファネルの段にしない（とばした段が「済み」と数えられるため・Codex #355 P2）。
-- ふつうのカスタムイベント OnboardPlayed5Min として 1 回だけ送る（はじめての人だけ）
local function logPlayed5Min(player)
	if not (O.FUNNEL == true) or player.Parent ~= Players then
		return
	end
	local done = funnelDone[player]
	if not done or not done[1] or done.played then
		return
	end
	done.played = true
	local ok, err = pcall(function()
		AnalyticsService:LogCustomEvent(player, "OnboardPlayed5Min", 1)
	end)
	if not ok then
		warn("[OnboardService] 5 分のイベントを送れない: " .. tostring(err))
	end
end

-- ファネルに入れた人（はじめて来た人）を、自動で始めたかどうかに関係なく見る（Codex #355 P2）。
-- 2 段目: 試合・練習に入った（自分で押した・ほかの子との対戦も数える）
-- 3 段目: その回の結果の画面まで行った（「やめる」やぬけで取り消された回は数えず、次の回を待つ・Codex #355 P2）
-- 4 段目: 結果のあと、もう 1 回 試合・練習に入った
local function watchFunnel(player)
	local deadline = os.clock() + 900
	local state = "wait"
	while player.Parent == Players and os.clock() < deadline do
		local phase = SmashMatchService.phase()
		if state == "wait" then
			if SmashMatchService.isInMatch(player) then
				funnel(player, 2)
				state = "fight"
			end
		elseif state == "fight" then
			if phase == "result" and SmashMatchService.blocksJobChange(player) then
				funnel(player, 3) -- 結果の画面に、この子が出ている
				state = "after"
			elseif phase ~= "running" or not SmashMatchService.isInMatch(player) then
				state = "wait" -- 取り消し・やめた・ぬけた。次の回を待つ
			end
		elseif state == "after" then
			if phase ~= "result" then
				state = "again"
			end
		elseif state == "again" then
			if SmashMatchService.isInMatch(player) then
				funnel(player, 4)
				return
			end
		end
		task.wait(0.5)
	end
end

local started = {} -- [player] = true（この回の遊びで 1 回だけ見る）
local firstChar = {} -- [player] = { char = Model, at = os.clock() }（この回の遊びで最初に出たキャラ）
local touched = {} -- [player] = true（自分でモンコンを着けた・外したことがある）
local auto = {} -- [player] = os.clock()（自動で着けた時刻。外す・結果が出るまで、ほかの子は着けられない）

-- リングの床（FightFloor の印のある部品）。無ければ nil
local function fightFloor()
	local world = Workspace:FindFirstChild("SmashWorld")
	for _, d in ipairs(world and world:GetDescendants() or {}) do
		if d:IsA("BasePart") and d:GetAttribute("FightFloor") == true then
			return d
		end
	end
	return nil
end

-- 今、自動で始めてよいか（だれも着けていない・試合がない・ジムのリングのそば）
local function canStart(player, char)
	if player.Parent ~= Players or player.Character ~= char or player:GetAttribute("StreetReady") == true then
		return false
	end
	if Workspace:GetAttribute("SpawnInGym") ~= true or Workspace:GetAttribute("GymPropsMissing") == true then
		return false
	end
	if SmashMatchService.phase() ~= "idle" or FightReadyService.readyCount() > 0 then
		return false -- ほかの子が遊んでいる・待っている（自動で対戦に入れない）
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not hrp or not humanoid or humanoid.Health <= 0 or Arena.inTown(hrp.Position) then
		return false
	end
	local d = hrp.Position - Arena.ringCenter()
	return Vector3.new(d.X, 0, d.Z).Magnitude <= Config.SMASH.READY_RADIUS_STUDS
end

-- リングの中、コーチの立ち位置の正面（西）へ運んで、東（コーチ）を向かせる（コーチの立ち位置と同じ式）
local function moveIntoRing(char)
	local floor = fightFloor()
	local at, face
	if floor then
		local top = floor.Position.Y + floor.Size.Y / 2
		at = Vector3.new(floor.Position.X - O.RING_SPOT_WEST, top + 3.2, floor.Position.Z)
		face = Vector3.new(floor.Position.X + M.COACH_SPOT_OFFSET, at.Y, floor.Position.Z)
	else
		local c = Arena.ringCenter()
		at = c + Vector3.new(-O.RING_SPOT_WEST, 4, 0)
		face = c + Vector3.new(M.COACH_SPOT_OFFSET, 4, 0)
	end
	char:PivotTo(CFrame.lookAt(at, face))
end

-- コーチが出て練習が本当に始まったら introSeen を true にする。始まらなければ false のまま（次に来たときにまた見る）
local function markWhenStarted(player, seconds)
	local deadline = os.clock() + seconds
	while os.clock() < deadline and player.Parent == Players and FightReadyService.isReady(player) do
		if SmashMatchService.isInMatch(player) and SmashMatchService.coachCharacter() ~= nil then
			PlayerData.setIntroSeen(player)
			return
		end
		task.wait(0.25)
	end
end

local function run(player)
	if started[player] then
		return
	end
	started[player] = true
	-- 最初のキャラ（CharacterAdded でつかまえたもの）。待つのも数えるのも、このキャラが出た時刻から。
	-- とちゅうで出直したら、やめる（Codex P2）
	local waitUntil = os.clock() + 15
	while not firstChar[player] and os.clock() < waitUntil and player.Parent == Players do
		task.wait(0.1)
	end
	local first = firstChar[player]
	if not first then
		return
	end
	local char, t0 = first.char, first.at
	-- 保存データが届くのを待つ（出現から PROFILE_WAIT 秒まで。届かない・読めなかったら、何もしない）
	local seen = PlayerData.introSeen(player)
	while seen == nil and os.clock() - t0 < O.PROFILE_WAIT and player.Parent == Players and player.Character == char do
		task.wait(0.25)
		seen = PlayerData.introSeen(player)
	end
	if seen ~= false or os.clock() - t0 > O.PROFILE_WAIT then
		return -- 読めなかった・前から遊んでいる・時間をすぎてから届いた（遅れて急に運ばない）
	end
	funnel(player, 1)
	if O.FUNNEL == true then
		task.spawn(watchFunnel, player)
	end
	task.delay(math.max(0, (tonumber(O.FUNNEL_PLAYED_SECONDS) or 300) - (os.clock() - t0)), logPlayed5Min, player)
	task.wait(math.max(0, O.AUTO_DELAY - (os.clock() - t0)))
	if player.Parent ~= Players or player.Character ~= char then
		return
	end
	if FightReadyService.isReady(player) then
		markWhenStarted(player, MARK_SECONDS) -- 先に自分で押した。練習が始まったら覚える
		return
	end
	if touched[player] then
		return -- 自分で着けて、もう外した（自動でまた着けない）
	end
	if not canStart(player, char) then
		return -- 次に来たときにまた見る（introSeen は false のまま）
	end
	moveIntoRing(char)
	if not FightReadyService.request(player, true) then
		return
	end
	auto[player] = os.clock()
	-- ONBOARD-FIGHT-001: 次に始まる 1 人の練習を、手かげんしたスパーにする（2 人目が来て対戦になったら、ふつうの対戦）
	local sparQueued = type(O.SPAR_LEVEL) == "string" and SmashMatchService.queueSpar(player, O.SPAR_LEVEL)
	task.delay(0.3, function()
		if player.Parent == Players and FightReadyService.isReady(player) and FightReadyService.readyCount() == 1 then
			Remotes.Ui:FireClient(player, "notice", sparQueued and O.TEXT.start_spar or O.TEXT.start)
		end
	end)
	markWhenStarted(player, MARK_SECONDS)
end

-- ほかの子が着けようとした。自動で入れた子が練習しているあいだは、待ってもらう
local function extraGate(player)
	local phase = SmashMatchService.phase()
	for other, at in pairs(auto) do
		if other ~= player then
			local alive = other.Parent == Players and FightReadyService.isReady(other) and phase ~= "result"
			-- 練習が始まらないまま待ちにもどった（コーチが出せなかったなど）ときは、ほかの子を止めない（Codex P2）
			if alive and phase == "idle" and os.clock() - at > M.PRACTICE_DELAY + 20 then
				alive = false
			end
			-- 待たせるのは自動で始めてから PROTECT_SECONDS まで。小5は 3 分は待てない（オーナーの決め方 2026-12-12）
			if alive and os.clock() - at > (tonumber(O.PROTECT_SECONDS) or 30) then
				alive = false
			end
			if alive then
				return false, O.TEXT.wait
			end
			auto[other] = nil
		end
	end
	return true
end

function OnboardService.init()
	if not (O and O.ENABLED == true) then
		return
	end
	FightReadyService.setExtraJoinGate(extraGate)
	FightReadyService.onReadyChanged(function(player, isOn)
		if typeof(player) ~= "Instance" then
			return -- コーチ
		end
		if not isOn then
			auto[player] = nil -- 外したら、ほかの子も着けられる
		end
		if not auto[player] then
			touched[player] = true
		end
	end)
	local function watch(player)
		local function onChar(char)
			if not firstChar[player] then
				firstChar[player] = { char = char, at = os.clock() }
			end
		end
		player.CharacterAdded:Connect(onChar)
		if player.Character then
			onChar(player.Character)
		end
		task.spawn(run, player)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in ipairs(Players:GetPlayers()) do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		started[player] = nil
		funnelDone[player] = nil
		firstChar[player] = nil
		touched[player] = nil
		auto[player] = nil
	end)
end

return OnboardService
