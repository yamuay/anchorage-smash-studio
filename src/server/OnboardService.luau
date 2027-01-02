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
-- ONBOARD-GIANT-001（2026-12-14・Config.ONBOARD.GIANT）: 1 戦目の前に「街で大きくなって ビルをドカーン！」「ガネーシャと対戦」の 2 つを出す。
-- クライアントから受け取るのは、今たずねている問いの答えの 1 語（Remotes.OnboardChoice）だけ。運ぶ所・大きさ・ねらうビル・終わりはサーバーが決める。
-- 体験に入ったら introSeen を true にする（次からは出さない）。解析にはカスタムイベント（OnboardGiantChosen・OnboardGiantSmash・OnboardGiantToGym）を 1 回ずつ。
-- ONBOARD-FIRST10-001（2026-12-16・Config.ONBOARD.GIANT.FIRST / COMBO）: FIRST = "giant" のときは問いを出さず、すぐ街の体験へ運ぶ。
-- 体験は COMBO こまで続け（1 こごとに次に近いビルへ光る輪）、終わりの問いも出さない。クライアントから受け取る物はふえない。
-- 解析: OnboardGiantCombo（COMBO こ全部）と、遊び続けた長さ（Config.ONBOARD.PLAYED_EVENTS）を 1 回ずつ。
local Players = game:GetService("Players")
local AnalyticsService = game:GetService("AnalyticsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)
local TownSmashGeom = require(Shared.TownSmashGeom) -- TOWN-REALMAP-001
local SizeRules = require(Shared.SizeRules) -- ONBOARD-GIANT-001

local PlayerData = require(script.Parent.PlayerData)
local FightReadyService = require(script.Parent.FightReadyService)
local SmashMatchService = require(script.Parent.SmashMatchService)
local StreetFightService = require(script.Parent.StreetFightService) -- ONBOARD-GIANT-001
local SizeService = require(script.Parent.SizeService)
local SmashCombatService = require(script.Parent.SmashCombatService) -- ONBOARD-EARLY-001（街の勝負の間かどうかだけ）
local TownSmashService = require(script.Parent.TownSmashService)
local PlayTrackService = require(script.Parent.PlayTrackService) -- PLAY-TRACK-001（行動の記録・Roblox の解析だけ）
local TownGiantService = require(script.Parent.TownGiantService) -- NEXT-FOE-001
local RealCity = require(script.Parent.RealCity) -- STORE-GYMS-001
local RankService = require(script.Parent.RankService) -- TRY-STAY-001（RankService は OnboardService を読まない＝輪にならない）
local RushService = require(script.Parent.RushService) -- NEXT-GOAL-001（RushService は OnboardService を読まない＝輪にならない）
local GuideRingService = require(script.Parent.GuideRingService) -- FIRST-SMASH-001（ほかの子の輪のビルをお手本でこわさない）
local TRACK_ACT = { OnboardGiantChosen = "tryStart", OnboardGiantSmash = "trySmash", OnboardGiantCombo = "tryCombo" }
local TownScale = require(Shared.TownScale)

local O = Config.ONBOARD
local G = O and O.GIANT

-- NEXT-GOAL-001: 体験のあとの目当てを「次の光るビル」1 つにするか
local function nextGoalOn(): boolean
	local N = G and G.NEXT_GOAL
	return type(N) == "table" and N.ENABLED == true and type(G.TEXT.combo_done_next) == "string"
end
-- FIRST-STEPS-001: 体験のあとの目当てを「神さま」にするか（画面の矢印〔NavGuide〕と同じ条件）
local function godGoalOn(): boolean
	local NG, TG = Config.NAV_GUIDE, Config.TOWN_GODS
	return type(NG) == "table" and NG.ENABLED == true and type(NG.STEPS) == "table" and NG.STEPS.ENABLED == true
		and type(TG) == "table" and TG.ENABLED == true and type(TG.GIANT) == "table" and TG.GIANT.ENABLED == true
		and TownGiantService.active() and type(G.TEXT.combo_done_god) == "string"
end
-- 今、戦える神さまが 1 体でもいるか（たおれている神さましかいない時に「次は 神さまと」と言わない・Codex A2 P1）
local function anyGodUp(): boolean
	local folder = workspace:FindFirstChild("TownGiants")
	for _, node in ipairs(if folder then folder:GetChildren() else {}) do
		local hp = node:GetAttribute("Hp")
		if node:GetAttribute("Kind") == "god" and node:GetAttribute("State") ~= "down" and type(hp) == "number" and hp > 0 then
			return true
		end
	end
	return false
end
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

-- ONBOARD-FIRST10-001: 遊び続けた長さ（Config.ONBOARD.PLAYED_EVENTS の { 秒, 名前 }）を 1 回ずつ送る。t0 = 最初のキャラが出た時刻
local logGiant
local function watchPlayed(player, t0)
	for _, row in ipairs(type(O.PLAYED_EVENTS) == "table" and O.PLAYED_EVENTS or {}) do
		local seconds, name = tonumber(row[1]), row[2]
		if seconds and type(name) == "string" then
			task.delay(math.max(0, seconds - (os.clock() - t0)), function()
				logGiant(player, name)
			end)
		end
	end
end

-- ONBOARD-GIANT-001: 体験の進み（カスタムイベント・1 人 1 回ずつ。名前や ID は送らない）
function logGiant(player, name, value)
	if TRACK_ACT[name] then
		PlayTrackService.mark(player, TRACK_ACT[name])
	end
	if not (O.FUNNEL == true) or player.Parent ~= Players then
		return
	end
	local done = funnelDone[player]
	if not done or not done[1] or done[name] then
		return
	end
	done[name] = true
	local ok, err = pcall(function()
		AnalyticsService:LogCustomEvent(player, name, tonumber(value) or 1)
	end)
	if not ok then
		warn("[OnboardService] イベントを送れない: " .. tostring(err))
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
local joinAt = {} -- [player] = os.clock()（入った時刻・ONBOARD-LOAD-001）
local readyAt = {} -- [player] = os.clock()（画面の読みこみが終わった合図が来た時刻・1 回だけ）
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

-- ONBOARD-FIRST10-001: 街の体験へ運んでよいか（ジムの中に元気でいる・モンコンなし）。リングが空いているかは見ない
local function canTry(player, char)
	if player.Parent ~= Players or player.Character ~= char or player:GetAttribute("StreetReady") == true then
		return false
	end
	if Workspace:GetAttribute("SpawnInGym") ~= true or FightReadyService.isReady(player) then
		return false
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	return hrp ~= nil and humanoid ~= nil and humanoid.Health > 0 and not Arena.inTown(hrp.Position)
end

-- ONBOARD-EARLY-001: 自動で始まる前に、自分で動いた子を体験へつないでよいか（Config.ONBOARD.GIANT.EARLY）
local function earlyOn(): boolean
	return G ~= nil and G.EARLY == true and G.FIRST == "giant"
end

-- (1) ジムのモンコンを着けた子: 練習・試合がまだ始まっていなくて、着けているのがその子だけの時
local function canTakeFromRing(player): boolean
	if not earlyOn() or SmashMatchService.phase() ~= "idle" or SmashMatchService.isInMatch(player) or StreetFightService.growWaiting(player) then
		return false
	end
	for _, other in ipairs(FightReadyService.readyPlayers()) do
		if other ~= player and typeof(other) == "Instance" then
			return false -- ほかの子と対戦になる所: じゃましない
		end
	end
	return true
end

-- (2) もう街にいる子: 元気で、1 倍で、勝負の間でも、たおされて待つ間でもない時
local function canTryInTown(player, char): boolean
	if not earlyOn() or player.Parent ~= Players or player.Character ~= char or FightReadyService.isReady(player) then
		return false
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not hrp or not humanoid or humanoid.Health <= 0 or humanoid.PlatformStand or not Arena.inTown(hrp.Position) then
		return false
	end
	local scale, busy = SizeService.scaleOf(player)
	return scale == 1 and not busy and not StreetFightService.growWaiting(player) and not StreetFightService.isDown(player) and not SmashCombatService.inTownPair(player)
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

-- ガネーシャ（手かげんしたスパー）との 1 戦目を始める: リングの中へ運び、モンコンを着け、スパーを予約する
-- fallback = true: はじめての体験が始まらなかったかわり（PLAY-TRACK-001 の印 tryToGym を、モンコンが着いたその時に付ける）
local function startSpar(player, char, fallback: boolean?)
	moveIntoRing(char)
	if not FightReadyService.request(player, true) then
		return false
	end
	if fallback then
		PlayTrackService.mark(player, "tryToGym")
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
	return true
end

-- ---- ONBOARD-GIANT-001 ----------------------------------------------------------------------------------
local asking = {} -- [player] = { kind, allowed = { [1 語] = true }, answer }（今たずねている問い。答えは 1 回だけ）
local trying = {} -- [player] = true（体験の最中）
-- ONBOARD-CROWD-001（Codex A3 P1）: 体験を始める待ちの間に、街のモンコンが外れた（自分で外した・たおされた）。
-- 0.5 秒おきの見直しのすき間で「着けて外す」をされても見のがさないように、外れた時に StreetFightService.onOff から印を付ける
local cancelled = {} -- [player] = true
local smashedBy = {} -- [player] = 体験の最中にその子が吹っ飛ばした建物の id
local smashedN = {} -- FIRST-COMBO-001: [player] = 前の輪からその子が吹っ飛ばした建物の数（1 発で 2 けん以上のことがある。つながったビルは数えない）

-- ONBOARD-START-001: 読みこみの合図を待つ秒（Config.ONBOARD.READY.START_AFTER）。使わない時は nil
local function startAfter(): number?
	local R = O.READY
	local s = if type(R) == "table" and R.ENABLED == true then tonumber(R.START_AFTER) else nil
	return if s and s > 0 then math.min(s, tonumber(R.WAIT_SECONDS) or 60) else nil
end

-- FIRST-SMASH-001: [player] = 体験の今の輪のビルの id（ほかの子のお手本でこわさない）
local tryRing = {}

-- FIRST-SMASH-001: お手本。まだ一度も技を出していない子の前の方で、輪のビルのとなりのビルを 1 けんだけ吹っ飛ばす。
-- だれの手がらにもならない（ランク・ラッシュ・体験の数・記録の trySmash に数えない）。輪のビル curId と、体験中のほかの子のそばのビルはえらばない。
-- 吹っ飛ばせたら true、ちょうどよいビルが無ければ false（何もしない）
local function showSmash(player, root: BasePart, center: Vector3, curId: string): boolean
	local SF = G.SHOW_FIRST
	local ahead = Vector3.new(center.X - root.Position.X, 0, center.Z - root.Position.Z)
	if ahead.Magnitude < 0.01 then
		return false
	end
	ahead = ahead.Unit
	local function skip(at: Vector3): boolean
		for other in pairs(trying) do
			local oChar = if other ~= player then other.Character else nil
			local oRoot = oChar and oChar:FindFirstChild("HumanoidRootPart")
			if oRoot and Vector3.new(oRoot.Position.X - at.X, 0, oRoot.Position.Z - at.Z).Magnitude < SF.CLEAR then
				return true
			end
		end
		return false
	end
	-- ほかの子が今ねらっている輪のビル（体験の輪・いつもの輪）は、遠くてもえらばない（Codex A1 P1）
	local taken = {}
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			if tryRing[other] then
				taken[tryRing[other]] = true
			end
			local ring = GuideRingService.current(other)
			if ring then
				taken[ring] = true
			end
		end
	end
	-- 先に、少し横のビル（向きの内積が FRONT〜SIDE）を近い順に。まん前のビルは大きな体のうしろにかくれて見えないので、横に無い時だけ（Studio 12/27）
	local list = TownSmashService.standingNear(root.Position, SF.DIST)
	for pass = 1, 2 do
		for _, b in ipairs(list) do
			local to = Vector3.new(b.center.X - root.Position.X, 0, b.center.Z - root.Position.Z)
			local dot = if to.Magnitude > 0.01 then to.Unit:Dot(ahead) else -1
			local fits = if pass == 1 then dot >= SF.FRONT and dot <= SF.SIDE else dot > SF.SIDE
			-- 輪のビルから外への向きに飛ぶ
			if fits and b.id ~= curId and not taken[b.id] and TownSmashService.blastOne(b.id, curId, SF.RESPAWN, skip) then
				return true
			end
		end
	end
	return false
end

-- 体験を出せる place か（実寸の街の大きさの切りかえと、こわせる建物がある）
local function giantReady()
	return G ~= nil and G.ENABLED == true and TownScale.SIZE ~= nil and SizeService.enabled()
		and ReplicatedStorage:FindFirstChild("TownSmashState") ~= nil
end

-- 本人に問いを出し、答え（allowed の 1 語）を待つ。seconds 秒で答えがなければ allowed[2]（先に決めた方）。
-- still() が false になったら（自分でモンコンを着けた・ぬけたなど）、問いを消して nil
local function ask(player, kind, allowed, seconds, still)
	local set = {}
	for _, a in ipairs(allowed) do
		set[a] = true
	end
	local q = { kind = kind, allowed = set, answer = nil }
	asking[player] = q
	Remotes.Ui:FireClient(player, kind, { seconds = seconds })
	local deadline = os.clock() + seconds
	while player.Parent == Players and asking[player] == q and q.answer == nil and os.clock() < deadline do
		if not still() then
			asking[player] = nil
			Remotes.Ui:FireClient(player, "giantClose")
			return nil
		end
		task.wait(0.1)
	end
	if asking[player] == q then
		asking[player] = nil
	end
	if player.Parent ~= Players then
		return nil
	end
	Remotes.Ui:FireClient(player, "giantClose")
	return q.answer or allowed[2]
end

local function onChoice(player, choice)
	local q = asking[player]
	if q and q.answer == nil and type(choice) == "string" and q.allowed[choice] then
		q.answer = choice
	end
end

-- 足もとの地面（体・こわれた建物は当たりなしなので、レイは当たらない）
local function groundAt(x, z, fromY, char)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(Vector3.new(x, fromY + 400, z), Vector3.new(0, -900, 0), params)
	return hit and hit.Position or nil
end

-- 扉の前の通り（ホールのすぐ外）。属性が無ければ nil
local function doorPoint()
	local street = RealCity.streetDoor() -- STORE-GYMS-001: 屋上のジムでは、下の道の入口の前から始める
	if street then
		return street
	end
	local x0, x1, hz = Workspace:GetAttribute("HallMinX"), Workspace:GetAttribute("HallMaxX"), Workspace:GetAttribute("TownHallZ")
	if type(x0) ~= "number" or type(x1) ~= "number" or type(hz) ~= "number" then
		return nil
	end
	return Vector3.new((x0 + x1) / 2, Arena.ringCenter().Y, hz - 8)
end

-- ねらうビルと、その前の立つ所をさがす。見つけたら体をそこへ置いて（ビルを向かせて）ビルの表を返す。無ければ nil（体はもとの所へもどす）
-- ONBOARD-CROWD-001（Codex P1）: 運んでいる途中の子の立つ所（[player] = { pos, untilAt }）。街のモンコンに数えられる前でも、次の子をそこへ運ばない
local reserved = {}
-- 予約の長さ: 読みこみ待ち＋街に入ったのを見る待ち（〜4.6 秒）＋大きくなるやり直し（5 秒）を 2 回ぶん入れても切れない長さ。
-- 大きくなれた・だめだった・体が変わった・出て行った、のどれでも、その場で消す（Codex A2 P1: 12 秒では先に切れることがあった）
local RESERVE_SECONDS = 30
local RESERVE_AFTER_GROW = 3 -- 大きくなれたあと、体が 13 倍になり終わるまで（この間は今の体の大きさでは近く見える）
local CROWD_PAD = 12 -- 「大きくなれない距離」に足すゆとり（studs・相手が少し歩いても止められないように）

local function placeForTry(player, char)
	local root = char:FindFirstChild("HumanoidRootPart")
	local door = doorPoint()
	if not root or not door then
		return nil
	end
	local ground = groundAt(door.X, door.Z, door.Y, char)
	if not ground then
		return nil
	end
	local home = char:GetPivot()
	local moved = false -- ONBOARD-RETRY-001: くり返しさがす間に、動かしていない体を引きもどさない
	local lift = root.Position.Y - (char:GetPivot().Position.Y) -- 体の基準点と HumanoidRootPart の差（ふつうは 0）
	local hip = (char:FindFirstChildOfClass("Humanoid") :: Humanoid).HipHeight + root.Size.Y / 2
	local list = TownSmashService.standingNear(ground, G.SEARCH_DIST)
	-- ONBOARD-CROWD-001: 街のモンコンを着けたほかの子（先に来た はじめての子・大きい子）の近くには立たせない。
	-- 近いと「大きく」が止められて（StreetFightService の growGuard・相手の技がとどく所では大きくなれない）、体験が始まらない。
	-- Codex P1: 運んでいる途中の子（まわりの読みこみを待っていて、まだ街のモンコンに数えられていない）の予約した場所も数える。
	-- others の 1 つ = { pos, reach = その子のまわりで本当に大きくなれない距離 }
	local others = {}
	local gap = tonumber(G.CROWD_GAP) or 0
	local seen = {}
	if gap > 0 then
		for _, other in ipairs(StreetFightService.players()) do
			local oChar = other.Character
			local oRoot = oChar and oChar:FindFirstChild("HumanoidRootPart")
			if other ~= player and oRoot and oRoot:IsA("BasePart") then
				seen[other] = true
				table.insert(others, { pos = oRoot.Position, reach = StreetFightService.growBlockDist(other) })
			end
		end
		local t = os.clock()
		for other, r in pairs(reserved) do
			if t >= r.untilAt or other.Parent ~= Players or other.Character ~= r.char then
				reserved[other] = nil -- 切れた・出て行った・体が変わった（出直した）予約は消す
			elseif other ~= player then
				-- 予約の子は、これから 13 倍になる
				table.insert(others, { pos = r.pos, reach = StreetFightService.growBlockDist(other, SizeService.GIANT), hold = true })
			end
		end
	end
	-- pass 1: CROWD_GAP 以上はなれた所だけ。pass 2: 本当に大きくなれない距離＋ CROWD_PAD の外。
	-- pass 3: 今いる相手は growGuard と同じ距離ぎりぎりの外まで（Codex A2 P1: 前なら始められた所を断らない）。予約の相手はゆとりを残す
	local function crowded(at: Vector3, pass: number): boolean
		for _, o in ipairs(others) do
			local limit = o.reach + (if pass == 3 and not o.hold then 0.5 else CROWD_PAD)
			if pass == 1 then
				limit = math.max(gap, limit)
			end
			if Vector3.new(o.pos.X - at.X, 0, o.pos.Z - at.Z).Magnitude < limit then
				return true
			end
		end
		return false
	end
	-- さがすビルの数: ほかの子をよけるときだけ広げる（CROWD_GAP = 0 なら前と同じ TRY_BUILDINGS）
	local cap = if #others > 0 then math.max(G.TRY_BUILDINGS, tonumber(G.TRY_BUILDINGS_CROWD) or G.TRY_BUILDINGS) else G.TRY_BUILDINGS
	-- 1 回目は CROWD_GAP 以上はなれた所、無ければ 2・3 回目は「大きくなれる」ぎりぎりの外まで（Codex P1: 前なら始められた所まで断らない）
	for pass = 1, if #others > 0 then 3 else 1 do
	for i = 1, math.min(#list, cap) do
		local b = list[i]
		for _, q in ipairs(b.boxes) do
			-- 扉の側のかべの前に立つ（かべまでの道のりは、四角の中心から扉の向きへ、はしまで）
			local dir = Vector3.new(ground.X - q.center.X, 0, ground.Z - q.center.Z)
			if dir.Magnitude > 0.1 then
				dir = dir.Unit
				local du, dv = TownSmashGeom.toBox(q, dir.X, dir.Z) -- TOWN-REALMAP-001: ななめの四角でも、はしまでの道のり
				local edge = math.min(
					if math.abs(du) > 1e-3 then q.hx / math.abs(du) else math.huge,
					if math.abs(dv) > 1e-3 then q.hz / math.abs(dv) else math.huge
				)
				local spot = q.center + dir * (edge + G.STAND_GAP)
				local g = groundAt(spot.X, spot.Z, ground.Y, char)
				if g and math.abs(g.Y - ground.Y) <= G.GROUND_DIFF and Arena.inTown(g) and not crowded(g, pass) then
					local at = Vector3.new(g.X, g.Y + hip - lift, g.Z)
					moved = true
					char:PivotTo(CFrame.lookAt(at, Vector3.new(q.center.X, at.Y, q.center.Z)))
					if SizeRules.fits(char, SizeService.GIANT, TownScale.SIZE) then
						-- 予約: この子が 13 倍になり終わるまで、次に来る子をここへ運ばない（CROWD_GAP = 0 なら予約もしない＝前と同じ）
						if gap > 0 then
							reserved[player] = { pos = at, char = char, untilAt = os.clock() + RESERVE_SECONDS }
						end
						return { id = b.id, center = q.center, hx = q.hx, hz = q.hz, top = q.top, stand = at, ground = g.Y }
					end
				end
			end
		end
	end
	end -- pass
	if moved then
		char:PivotTo(home)
	end
	return nil
end

-- TRY-STAY-001: はじめての体験の間に街の外（ジムの中・街のはし）へ出た子を、体験を始めた所へもどす（輪のビルの方を向かせる）。
-- 大きい体は 1 秒でとても遠くへ進み、体験を始める所はジムの扉の近くなので、向きをまちがえるとすぐ外に出て、体験が切れていた。
-- もどすのは 1 回の体験で Config の MAX 回まで。そのあとは今までどおり（街を出たらモンコンが外れて、体験は終わる）。
-- もどせたら true。「やめる」をおした子は、もうモンコンが外れているのでここへは来ない。
-- 前へ進むスティックをおしたままでも、また同じ方へ出ないように、カメラも輪のビルの方へ向け（giantFace）、HOLD 秒だけ体を止める（Claude レビュー P2）
local function faceRing(player: Player, from: Vector3, to: Vector3)
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if flat.Magnitude > 1 then
		Remotes.Ui:FireClient(player, "giantFace", { dir = flat.Unit })
	end
end
-- もどす所の近くに、ほかの子がいる・これから来る（予約）なら、もどさない（大きい体どうしを重ねない・Claude レビュー P2）
local function standTaken(player: Player, stand: Vector3): boolean
	local function near(pos: Vector3, reach: number): boolean
		return Vector3.new(pos.X - stand.X, 0, pos.Z - stand.Z).Magnitude < reach
	end
	for _, other in ipairs(StreetFightService.players()) do
		local oRoot = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if oRoot and oRoot:IsA("BasePart") and near(oRoot.Position, StreetFightService.growBlockDist(other)) then
			return true
		end
	end
	local t = os.clock()
	for other, res in pairs(reserved) do
		if other ~= player and other.Parent == Players and t < res.untilAt and near(res.pos, StreetFightService.growBlockDist(other, SizeService.GIANT)) then
			return true
		end
	end
	return false
end
local stay: { [Player]: { char: Model, stand: Vector3, ground: number, look: Vector3, left: number } } = {}
local function stayInTown(player: Player): boolean
	local s = stay[player]
	if not s or s.left <= 0 or player:GetAttribute("GiantTry") ~= true or player.Character ~= s.char then
		return false
	end
	local root = s.char:FindFirstChild("HumanoidRootPart")
	local humanoid = s.char:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 or root.Anchored then
		return false
	end
	if standTaken(player, s.stand) then
		return false
	end
	s.left -= 1
	SmashCombatService.stopFlight(player) -- ふっとんでいるとちゅうなら止める（もどした先から、また飛び出さない・Claude レビュー P3）
	local lift = root.Position.Y - s.char:GetPivot().Position.Y
	local at = Vector3.new(s.stand.X, s.ground + humanoid.HipHeight + root.Size.Y / 2 - lift + 0.5, s.stand.Z) -- 今の体の大きさで、足を地面に合わせる
	local face = Vector3.new(s.look.X, at.Y, s.look.Z)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	s.char:PivotTo(if (face - at).Magnitude > 1 then CFrame.lookAt(at, face) else CFrame.new(at))
	RankService.moved(player, at) -- サーバーが動かした分を、とびうつりに数えない
	faceRing(player, at, s.look)
	-- お知らせは出さない（上の帯がずっと「光る輪のビルを…」を出している。くり返しの上限 NUDGE_MAX をこえない）
	-- 体の動きを本人にもどす（ふっとびを止めると、本人へもどす後始末が走らないため）。
	-- たおされて出直しを待つ体・大きさを変えている体は、それぞれの流れが止めているので、とかない（Claude レビュー 2 回目 P2・P3）
	local char = s.char
	local function release()
		if player.Parent ~= Players or player.Character ~= char or not root.Parent or StreetFightService.isDown(player)
			or player:GetAttribute("BodySizing") == true then
			return
		end
		root.Anchored = false
		pcall(function()
			root:SetNetworkOwner(player)
		end)
	end
	local hold = tonumber(G.TRY_STAY.HOLD) or 0
	if hold > 0 then
		root.Anchored = true
		task.delay(hold, release)
	else
		release()
	end
	return true
end

-- 体験（約 20 秒）。始められたら true（終わるまで待つ）、始められなければ false（体はジムのまま）
-- fromRing = true（ONBOARD-EARLY-001）: ジムのモンコンを着けて待っている子。立つ所が見つかってから外す
local function giantTry(player, char, fromRing: boolean?): (boolean, boolean?)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root or trying[player] then
		return false
	end
	if player.Parent ~= Players or player.Character ~= char or FightReadyService.isReady(player) ~= (fromRing == true) then
		return false
	end
	-- ONBOARD-EARLY-001（Codex A1 P1）: 始められなかったら、体験が変えた物だけをもどす。もとから着けていた街のモンコンは、そのまま
	local wasStreet = StreetFightService.isActive(player)
	StreetFightService.skipWelcome(player) -- 運ぶ前に（見回りが先に案内を出さないように）
	local home = char:GetPivot() -- 大きくなれなかったら、ここ（ジムのリングのそば）へもどしてガネーシャ戦へ
	local target = placeForTry(player, char)
	if not target then
		return false, true -- ONBOARD-RETRY-001: 2 つ目の true = 立つ所が無かった（体は動かしていない。少し待てば見つかることがある）
	end
	trying[player] = true
	cancelled[player] = nil
	-- ONBOARD-EARLY-001（Codex A2 P1）: 体験が始まる（GiantTry）か、やめるまで、ドカーン・ランクのワープを受けない（RankService の busy が見る）
	player:SetAttribute("OnboardMoving", true)
	if fromRing then
		FightReadyService.setReady(player, false) -- 街へ運べると分かってから、ジムの待ちをやめる（ここまで待ち（yield）はない）
	end
	root.Anchored = true -- 見回りが街の中と分かるまで止めておく（地面がとどく前に落ちない・歩いて行かない）
	-- Codex A2 P1: 待ち（yield）のあとは、毎回たしかめ直す。alive = 同じ体でまだいる。on = その上で、街のモンコンを着けたまま
	local function alive(): boolean
		return player.Parent == Players and player.Character == char
	end
	local function on(): boolean
		return alive() and not cancelled[player] and StreetFightService.isActive(player)
	end
	-- 体験を始めずに終わる。体が変わった・出て行ったときは、新しい体にはさわらない（true = 1 戦目へも進まない）。
	-- 同じ体のままなら、ジムへもどしてガネーシャ戦へ（false）。どちらも予約を消し、introSeen は立てない
	local function giveUp(): boolean
		reserved[player] = nil
		trying[player] = nil
		player:SetAttribute("OnboardMoving", nil)
		if not alive() then
			return true
		end
		if StreetFightService.isDown(player) then
			-- 街でたおされて出直しを待っている: かくれた体を動かさず、街のひと休みの流れ（2 秒後に新しい体）にまかせる
			return true
		end
		-- 自分で街のモンコンを外した子（Codex A4 P1）: ジムへもどすが、ジムのモンコンを自動で着けてガネーシャ戦を始めない（true）
		local byKid = cancelled[player] == true
		cancelled[player] = nil
		local keepStreet = wasStreet and not byKid
		if StreetFightService.isActive(player) and not keepStreet then
			StreetFightService.set(player, false, nil)
			cancelled[player] = nil
		end
		SizeService.resetNow(player)
		char:PivotTo(home)
		root.Anchored = false
		if byKid or keepStreet then
			return true
		end
		if fromRing then
			-- ジムで着けて待っていた子: もとの待ちにもどす（自動のガネーシャ戦にはしない・ほかの子も止めない）
			-- 待つ間に、ほかの子が着けた・練習や試合が始まっていたら、着けない（その子の練習を対戦に変えない・Codex A2 P1）。ボタンはいつでもおせる
			-- 着けたあと少し歩いた子も、もとの待ちにもどす（着ける時の 20 studs でなく、着けたままでいられる広さ。はなれすぎなら FightReadyService の見張りが外す・Codex A3 P1）
			if SmashMatchService.phase() == "idle" and FightReadyService.readyCount() == 0 and not Arena.inTown(root.Position) then
				FightReadyService.setReady(player, true)
				markWhenStarted(player, MARK_SECONDS)
			end
			return true
		end
		return false -- run が「今は街に行けないので、ガネーシャと対戦しよう！」と 1 戦目へ
	end
	pcall(function()
		player:RequestStreamAroundAsync(target.stand, 3) -- 立つ所のまわりを先にとどける（StreamingEnabled の place）
	end)
	-- 読みこみ待ちの間に自分で着けて外した子に、もう一度着けない（Codex A3 P1）
	if not alive() or cancelled[player] or FightReadyService.isReady(player) then
		return giveUp()
	end
	StreetFightService.set(player, true, nil) -- 街のモンコン（ビルをなぐれるのは着けている間だけ）
	-- 見回り（0.5 秒ごと）が街に入ったのを見るまで待つ。見る前に大きくすると、ジムを出た所の 1 倍もどしで消える
	local waitUntil = os.clock() + 4
	while os.clock() < waitUntil and on() and not StreetFightService.townSeen(player) do
		task.wait(0.1)
	end
	if on() then
		task.wait(0.6)
	end
	-- Codex PR #365 P2: 近くに街のモンコンの子がいると growGuard が "wait" を返す。少しの間やり直し、
	-- それでもだめなら、ふつうの大きさのまま残さず（1 発でこわせない・introSeen も立てない）、ジムへもどしてガネーシャ戦へ。
	-- 待つたびに on() を見る: モンコンを外した・出直した子を大きくしない（Codex A2 P1）
	local function growFor(seconds: number): string?
		local untilAt = os.clock() + seconds
		while true do
			if not on() then
				return "gone"
			end
			local why = SizeService.grow(player)
			if why == nil or os.clock() >= untilAt then
				return why
			end
			task.wait(0.5)
		end
	end
	local retry = tonumber(G.GROW_RETRY_SECONDS) or 5
	local why = growFor(retry)
	-- ONBOARD-CROWD-001（Codex P1）: だめなら 1 回だけ、立つ所をえらび直す（待っている間に、ほかの子が近くへ来た・同じ所に運ばれた）。
	-- CROWD_GAP = 0 なら、えらび直さない（前と同じ）
	if why ~= nil and on() and (tonumber(G.CROWD_GAP) or 0) > 0 then
		local again = placeForTry(player, char)
		if again then
			target = again
			pcall(function()
				player:RequestStreamAroundAsync(target.stand, 3)
			end)
			why = growFor(retry)
		end
	end
	if why ~= nil then
		if why ~= "gone" then
			warn("[OnboardService] 大きくなれない: " .. tostring(why))
		end
		return giveUp()
	end
	-- 大きくなれた: 体が 13 倍になり終わるまでだけ、今いる所を予約に残す（そのあとは街のモンコンの子として数えられる）
	if reserved[player] then
		reserved[player] = { pos = root.Position, char = char, untilAt = os.clock() + RESERVE_AFTER_GROW }
	end
	PlayerData.setIntroSeen(player) -- 大きくなれた＝体験が始まった（次からは出さない）
	logGiant(player, "OnboardGiantChosen")
	smashedBy[player] = nil
	smashedN[player] = nil
	-- ONBOARD-FIRST10-001: COMBO こまで続ける。1 こ目は運んだ先のビル、2 こ目からは、今いる所にいちばん近いビル
	local total = math.clamp(math.floor(tonumber(G.COMBO) or 1), 1, 20)
	local done = 0
	local ringCenter: Vector3 = target.center -- FIRST-SMASH-001: 今の輪のまん中（輪を付けかえたら変わる）
	local function point(t)
		ringCenter = t.center
		tryRing[player] = t.id
		local st = stay[player]
		if st then
			st.look = t.center -- TRY-STAY-001: もどす時は、今の輪のビルの方を向かせる
		end
		Remotes.Ui:FireClient(player, "giantTarget", {
			center = t.center,
			radius = math.sqrt(t.hx * t.hx + t.hz * t.hz) + 6,
			top = t.top,
			id = t.id,
			try = true, -- ONBOARD-SEE-001: 体験の輪（クライアントは この印の輪だけ、体ごしに見える光を付ける。属性より先に届いても分かる）
		})
	end
	local TS = G.TRY_STAY
	stay[player] = if type(TS) == "table" and TS.ENABLED == true
		then { char = char, stand = target.stand, ground = target.ground, look = target.center, left = TS.MAX }
		else nil
	player:SetAttribute("GiantTryTotal", total)
	player:SetAttribute("GiantTryN", 1)
	player:SetAttribute("OnboardMoving", nil)
	player:SetAttribute("GiantTry", true) -- ONBOARD-GIANT-003: 上の帯（SmashHud）が「光る輪のビルを…」を出しつづける。13 倍の時間も数えない
	point(target)
	if stay[player] then
		faceRing(player, target.stand, target.center) -- TRY-STAY-001: 始まる時も、カメラを輪のビルの方へ（前へ進むとジムへもどってしまわないように）
	end
	local curId = target.id -- 今の輪のビル（案内のくり返しの前に、まだ立っているかを見る）
	Remotes.Ui:FireClient(player, "notice", G.TEXT.target)
	local left = false -- 自分で外した・ふっとばされた・出直した・ぬけた
	-- FIRST-SMASH-001: 1 こ目の間に 1 回だけ、まだ技を出していない子（属性 OnboardNew）にお手本を見せる時刻
	local SF = G.SHOW_FIRST
	local showAt = if type(SF) == "table" and SF.ENABLED == true then os.clock() + SF.AFTER else math.huge
	-- ONBOARD-START-001: 合図が来る前に始めた子には、画面が見えるまで（長くても入って WAIT_SECONDS 秒まで）お手本と案内のくり返しを使わない。
	-- 見えたら（合図・最初の技）、お手本の秒を数え直し、案内をすぐ出す（回数は NUDGE_MAX の中）
	local seen = startAfter() == nil or readyAt[player] ~= nil
	local holdUntil = (joinAt[player] or os.clock()) + (tonumber(O.READY and O.READY.WAIT_SECONDS) or 60)
	while done < total do
		-- ONBOARD-WAIT-001: 1 こ目だけは長く待つ（TRY_SECONDS_FIRST）。2 こ目からは前と同じ TRY_SECONDS。1 こごとに数え直す。
		-- のばした分（TRY_SECONDS をすぎたあと）は、属性 GiantTryLong を立てる（みんなのウェーブを待たせない・TownGiantService）。
		-- のばした分に入れるのは、街のモンコンの子がほかにいない間だけ（13 倍の時間が止まったまま、ほかの子と打ち合う時間をのばさない・Codex P1）
		local first = tonumber(G.TRY_SECONDS_FIRST)
		-- PEACE-GIANT-001: ほかの子がいても、この子が人どうしで打ち合っていなければ「1 人」と同じに待つ（打ち合ったら、すぐ前と同じ終わり方）
		local function aloneInStreet(): boolean
			if StreetFightService.peaceOn() then
				return StreetFightService.isPeaceful(player)
			end
			for _, other in ipairs(StreetFightService.players()) do
				if other ~= player then
					return false
				end
			end
			return true
		end
		local startAt = os.clock()
		local baseEnd = startAt + G.TRY_SECONDS
		local deadline = if done == 0 and first and first > G.TRY_SECONDS then startAt + first else baseEnd
		-- ONBOARD-SEE-001: その輪のビルをまだこわしていない子に、NUDGE 秒ごとに同じ案内をもう一度出す。0 なら出さない。
		-- 1 つの輪で NUDGE_MAX 回まで（docs/SAFETY_MATRIX.md の決まり。待つ時間をのばしても回数はふやさない）
		local nudge = tonumber(G.NUDGE) or 0
		local nudgeAt = if nudge > 0 then os.clock() + nudge else math.huge
		local nudgeLeft = math.max(0, math.floor(tonumber(G.NUDGE_MAX) or 3))
		local checkAt = os.clock() + 1
		while os.clock() < deadline and player.Parent == Players and player.Character == char and smashedBy[player] == nil do
			if not StreetFightService.isActive(player) then
				left = true
				break
			end
			local t = os.clock()
			-- PEACE-GIANT-001（Codex A1 P1）: のばした分を使った体験では、次のビルでも打ち合いを見る（始まったら、すぐ体験を終える）
			if t < baseEnd and player:GetAttribute("GiantTryLong") == true and StreetFightService.peaceOn() and not aloneInStreet() then
				break
			end
			if t >= baseEnd then
				-- のばした分は 1 人の間だけ（毎回見る。ほかの子が着けたら、すぐ前と同じ「時間切れ」で終わる）
				if not aloneInStreet() then
					break
				end
				if player:GetAttribute("GiantTryLong") ~= true then
					player:SetAttribute("GiantTryLong", true) -- この体験の終わりまで立てたまま（ウェーブの待ちに数えない）
				end
			end
			if t >= checkAt then
				checkAt = t + 1
				-- 13 倍でなくなった（自分で小さくした・足をふまれた）: 1 発でこわせないので、輪を出しつづけない（時間切れと同じ終わり方）
				local scale, busy = SizeService.scaleOf(player)
				if not busy and scale < 2 and t - startAt > 2 then
					break
				end
				-- 輪のビルが、ほかの子や大はにわにこわされていたら、近くの立っているビルへ輪を移す（こわせない物を指しつづけない・Codex P1）
				if curId ~= nil and TownSmashService.isBuildingDown(curId) and smashedBy[player] == nil then
					local alt = TownSmashService.standingNear(root.Position, G.SEARCH_DIST)[1]
					local qa = alt and alt.boxes[1]
					if not qa then
						break -- 移す先が無い: こわせない輪を出しつづけない（時間切れと同じ終わり方）
					end
					point({ id = alt.id, center = qa.center, hx = qa.hx, hz = qa.hz, top = qa.top })
					curId = alt.id
					-- 新しい輪なので、案内のくり返しも数え直す
					nudgeAt = if nudge > 0 then os.clock() + nudge else math.huge
					nudgeLeft = math.max(0, math.floor(tonumber(G.NUDGE_MAX) or 3))
				end
			end
			if not seen and (readyAt[player] ~= nil or player:GetAttribute("OnboardNew") ~= true or os.clock() >= holdUntil) then
				seen = true
				if showAt < math.huge then
					showAt = os.clock() + SF.AFTER
				end
				if nudge > 0 then
					nudgeAt = os.clock() + 1
				end
			end
			if seen and done == 0 and os.clock() >= showAt then
				showAt = math.huge
				if player:GetAttribute("OnboardNew") == true and not TownSmashService.isBuildingDown(curId) and showSmash(player, root, ringCenter, curId) then
					-- 吹っ飛んだのを見たすぐあとに、今ある案内を出す（くり返しの回数に数える＝決めた上限をこえない）
					nudgeAt = if nudge > 0 then os.clock() + SF.SAY else math.huge
				end
			end
			if seen and os.clock() >= nudgeAt then
				nudgeAt = os.clock() + nudge
				-- 輪のビルが、ほかの子や大はにわにこわされていたら出さない（こわせない物をなぐろうと言わない。Codex P2）
				if nudgeLeft > 0 and (curId == nil or not TownSmashService.isBuildingDown(curId)) then
					nudgeLeft -= 1
					Remotes.Ui:FireClient(player, "notice", G.TEXT.target)
				end
			end
			task.wait(0.1)
		end
		if left or player.Parent ~= Players or player.Character ~= char or smashedBy[player] == nil then
			break -- やめた・時間切れ
		end
		-- 25 秒をすぎてからこわした 1 こ目: その時ほかに街のモンコンの子がいたら、ここで終える
		-- （見張りの間のすきまに着けた子がいても、13 倍の時間が止まったまま次の 25 秒へ進まない・Codex A2 P1）
		local late = os.clock() >= baseEnd
		-- PEACE-GIANT-001（Codex A2 P2）: のばした分を使った体験では、2 こ目からも同じ（こわしたのと打ち合いが同時でも、次の輪へ進まない）
		local long = StreetFightService.peaceOn() and player:GetAttribute("GiantTryLong") == true
		local lateCrowd = (late or long) and not aloneInStreet()
		if late and deadline > baseEnd then
			-- のばした分でこわした 1 こ目: 見張りが印を立てる前（25 秒のすぐあと）でも、ここで必ず立てる（Codex A3 P1）
			player:SetAttribute("GiantTryLong", true)
		end
		-- FIRST-COMBO-001: 1 発で 2 けん以上こわしたら、こわした数だけ進める（画面の「何こ目」と、見えた数を合わせる）。COUNT_ALL = false で前と同じ
		local wasFirst = done == 0
		local add = if G.COUNT_ALL == true then math.max(1, smashedN[player] or 1) else 1
		smashedBy[player] = nil
		smashedN[player] = nil
		done = math.min(total, done + add)
		if wasFirst then
			logGiant(player, "OnboardGiantSmash")
		end
		if lateCrowd then
			break -- こわした 1 こは数える（ほめる文も出る）。次の輪へは進まない
		end
		if done >= total then
			break
		end
		-- 次のビル（こわれていない・今いる所から近い順）。無ければ、ここまで
		local list = TownSmashService.standingNear(root.Position, G.SEARCH_DIST)
		local nextOne = list[1]
		local q = nextOne and nextOne.boxes[1]
		if not q then
			break
		end
		player:SetAttribute("GiantTryN", done + 1)
		point({ id = nextOne.id, center = q.center, hx = q.hx, hz = q.hz, top = q.top })
		curId = nextOne.id
		Remotes.Ui:FireClient(player, "notice", string.format(G.TEXT.combo, done, total))
	end
	-- ONBOARD-SIZE-001: 最後のビルと「やめる」が同じ見回りの間に重なったら、やめた方をとる（13 倍のまま残さない・Codex P2）
	if not left and player.Parent == Players and player.Character == char and not StreetFightService.isActive(player) then
		left = true
	end
	if G.FIRST == "giant" and not left and player.Parent == Players and player.Character == char and not cancelled[player]
		and Config.TOWN_GIANTS and Config.TOWN_GIANTS.FIRST_FOE then
		-- NEXT-FOE-002: 体験の守り（GiantTry）を外す前に、はじめての 1 体が出るまでの短い守りを入れる
		pcall(TownGiantService.introBridge, player, Config.TOWN_GIANTS.FIRST_FOE.BRIDGE or 0)
	end
	-- NEXT-GOAL-001（Codex A1 P1・A2 P1/P2）: 同じ体で、やめずに体験を終えた子（1 こもこわせず時間切れの子もふくむ）にだけ、
	-- RushService に「次の光るビル」の案内を始めてもらう（属性 FirstGoal。立てる・外すのは RushService だけ。まだラッシュを
	-- していない・ラッシュが有効、を見て決める）。始まった時だけ、ほめる文も新しい方にする。
	-- GiantTry を外す前に始める（左上のミッションの行を、ほめる文の間もちらっと出さない）
	local goal = false
	if G.FIRST == "giant" and not left and player.Parent == Players and player.Character == char and not cancelled[player] and nextGoalOn() then
		local okGoal, began = pcall(RushService.beginFirstGoal, player)
		goal = okGoal and began == true
	end
	player:SetAttribute("GiantTryLong", nil)
	player:SetAttribute("GiantTry", nil)
	player:SetAttribute("GiantTryN", nil)
	player:SetAttribute("GiantTryTotal", nil)
	tryRing[player] = nil
	stay[player] = nil
	Remotes.Ui:FireClient(player, "giantTargetOff")
	if player.Parent ~= Players or player.Character ~= char then
		pcall(TownGiantService.introClear, player)
		trying[player] = nil
		return true
	end
	smashedBy[player] = nil
	if done >= total and total > 1 then
		logGiant(player, "OnboardGiantCombo")
	end
	if left then
		-- 自分で「やめる」を押した: ほめる文は出さず、13 倍のまま残さない（街のモンコンを外すと 25 秒を数えなくなるため）。
		-- 街でたおされて出直しを待っている体（かくして固めてある）はさわらない（新しい体は 1 倍で出る・Codex A2 P2）
		if not StreetFightService.isDown(player) then
			SizeService.resetNow(player)
		end
		trying[player] = nil
		return true
	end
	if done > 0 then
		-- FIRST-STEPS-001（Codex A1 P2・A2 P1）: ほめる文の「次」は、画面の案内（NavGuide）と同じ行き先にする。
		-- まだ 13 倍で戦える神さまがいる → 神さま／はじめてのラッシュの案内が始まった → 次の光るビル。
		-- 案内の間は左上のミッションの行をかくしているので、どちらでもない子（1 倍にもどった子など）には「左上のミッション」と言わず、ほめるだけ
		-- 1 倍へ縮んでいる最中（busy）も、神さまへはさそわない（Codex A3 P1）
		local text = G.TEXT.smashed
		local scaleNow, busy = SizeService.scaleOf(player)
		if total > 1 then
			if not godGoalOn() then
				text = string.format(if goal then G.TEXT.combo_done_next else G.TEXT.combo_done, done)
			elseif not busy and scaleNow >= 2 and anyGodUp() then
				text = string.format(G.TEXT.combo_done_god, done)
			elseif goal then
				text = string.format(G.TEXT.combo_done_next, done)
			end
		end
		Remotes.Ui:FireClient(player, "notice", text)
		task.wait(2)
	end
	trying[player] = nil
	if player.Parent ~= Players or player.Character ~= char then
		pcall(TownGiantService.introClear, player) -- NEXT-FOE-002: 出直した・ぬけた子に守りを残さない
		if player.Parent == Players then
			pcall(RushService.endFirstGoal, player) -- NEXT-GOAL-001: 出直した子には残さない
		end
		return true
	end
	if G.FIRST == "giant" then
		-- NEXT-FOE-001: 体験が終わったら、すぐ目の前に弱い土はにわを 1 体（出せないときは何もしない＝前と同じ。あとでウェーブが来る）
		local okFoe, errFoe = true, nil
		if not cancelled[player] then -- ほめる文の 2 秒の間に自分で外した子には出さない（Codex P1）
			okFoe, errFoe = pcall(TownGiantService.firstFoe, player)
		else
			pcall(TownGiantService.introClear, player) -- 守りも残さない
			pcall(RushService.endFirstGoal, player) -- NEXT-GOAL-001: ほめる文の間に「やめる」を押した子には残さない
			-- ONBOARD-SIZE-001: ほめる文の間に「やめる」を押した子も、13 倍のまま残さない（Codex A2 P2）
			if not StreetFightService.isActive(player) and not StreetFightService.isDown(player) then
				SizeService.resetNow(player)
			end
		end
		if not okFoe then
			warn("[OnboardService] firstFoe " .. tostring(errFoe))
		end
		return true -- ONBOARD-FIRST10-001: 問いを出さず、そのまま街で左上のミッションへ（ジムへはランクの板のワープ・扉からもどれる）
	end
	local after = ask(player, "giantAfter", { "gym", "walk" }, G.AFTER_SECONDS, function()
		return player.Character == char
	end)
	if after == "gym" then
		logGiant(player, "OnboardGiantToGym")
		StreetFightService.set(player, false, nil)
		SizeService.resetNow(player)
		if SmashMatchService.phase() == "idle" and FightReadyService.readyCount() == 0 and Workspace:GetAttribute("SpawnInGym") == true then
			startSpar(player, char)
		else
			local spot = Arena.spawnPosition() -- ほかの子が遊んでいる。ジムのスポーン（リングの前）で待ってもらう
			if spot then
				char:PivotTo(CFrame.new(spot + Vector3.new(0, 4, 0)))
			end
			Remotes.Ui:FireClient(player, "notice", G.TEXT.ring_busy)
		end
	end
	return true
end

-- ONBOARD-LOAD-001: 本人の画面の読みこみが終わるまで待つ（Config.ONBOARD.READY）。ONBOARD-START-001 で START_AFTER 秒まで
-- 合図（Remotes.ClientReady）が来た時刻を返す。来ないまま WAIT_SECONDS 秒（最初のキャラが出てから）たったら nil。
-- 待つ間に自分でモンコンを着けた・外したら、すぐやめる（run が今までどおり、始まった練習を覚える・Codex #388 P2）
local function waitReady(player, char, t0)
	local R = O.READY
	if not (type(R) == "table" and R.ENABLED == true) then
		return nil
	end
	-- ONBOARD-START-001: 合図がまだでも START_AFTER 秒で始める（0 なら前と同じ WAIT_SECONDS 秒まで待つ）
	local limit = t0 + (startAfter() or tonumber(R.WAIT_SECONDS) or 60)
	while
		not readyAt[player]
		and os.clock() < limit
		and player.Parent == Players
		and player.Character == char
		and not FightReadyService.isReady(player)
		and not touched[player]
	do
		task.wait(0.25)
	end
	return readyAt[player]
end

-- 読みこみの合図を解析に 1 回ずつ送る（はじめての人と分かっていて、合図が来ているときだけ。logGiant が 1 人 1 回にする）。
-- 合図が来たときと、はじめての人と分かったときの両方からよぶ: 60 秒の待ちが終わったあと・出直したあとに来た合図も数える（Codex #388 P2）
local function logReady(player)
	local R = O.READY
	local at = readyAt[player]
	if not (type(R) == "table" and R.ENABLED == true) or not at then
		return
	end
	if type(R.EVENT) == "string" then
		logGiant(player, R.EVENT)
	end
	if type(R.SECONDS_EVENT) == "string" then
		local seconds = math.clamp(math.floor(at - (joinAt[player] or at) + 0.5), 1, tonumber(R.SECONDS_MAX) or 120)
		logGiant(player, R.SECONDS_EVENT, seconds)
	end
end

-- ONBOARD-EARLY-001: ジムのモンコンを着けた子を、体験へつなぐ。すぐ外せるように少し待ってから（Codex A1 P1）。
-- true = ここで終わり（体験をした・出直した・ぬけた）。false = 体験は始まっていない
local function takeFromRing(player, char): boolean
	if giantReady() and canTakeFromRing(player) then
		local untilAt = os.clock() + (tonumber(G.EARLY_GRACE) or 1.5)
		while os.clock() < untilAt and player.Character == char and FightReadyService.isReady(player) do
			task.wait(0.1)
		end
		if player.Parent ~= Players or player.Character ~= char then
			return true
		end
		if canTakeFromRing(player) and FightReadyService.isReady(player) and (giantTry(player, char, true)) then
			return true
		end
	end
	return false
end

-- ONBOARD-RETRY-001: 街の体験を始める。サーバーができたばかりで街の用意が終わっていない・立つ所が空いていない時は、
-- START_WAIT 秒まで 1 秒ごとにやり直す（0 なら 1 回だけ＝前と同じ）。始められたら true（終わるまで待つ）
local function tryInTown(player, char): boolean
	local untilAt = os.clock() + (tonumber(G.START_WAIT) or 0)
	while true do
		if giantReady() then
			if not (canTry(player, char) or canTryInTown(player, char)) then
				return false
			end
			local ok, noSpot = giantTry(player, char)
			if ok then
				return true
			end
			if not noSpot then
				return false -- 運んだが大きくなれなかった: 何度も運ばない
			end
		end
		if os.clock() >= untilAt then
			return false
		end
		task.wait(1)
		if player.Parent ~= Players or player.Character ~= char or FightReadyService.isReady(player) or touched[player] then
			return false
		end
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
	if seen ~= nil then
		PlayTrackService.setNew(player, seen == false) -- PLAY-TRACK-001: はじめての人かどうか（集計の分け方だけ）
	end
	if seen ~= false or os.clock() - t0 > O.PROFILE_WAIT then
		return -- 読めなかった・前から遊んでいる・時間をすぎてから届いた（遅れて急に運ばない）
	end
	funnel(player, 1)
	logReady(player) -- ONBOARD-LOAD-001: 合図が先に来ていた人
	player:SetAttribute("OnboardNew", true) -- ONBOARD-HIT-001: はじめての人。最初の技を出すまで、技のボタンを指し示す（FirstHitGuide）
	if O.FUNNEL == true then
		task.spawn(watchFunnel, player)
	end
	task.delay(math.max(0, (tonumber(O.FUNNEL_PLAYED_SECONDS) or 300) - (os.clock() - t0)), logPlayed5Min, player)
	watchPlayed(player, t0)
	-- ONBOARD-LOAD-001: 画面の読みこみが終わってから AUTO_DELAY 秒を数える（合図が来なければ、今までどおりキャラが出てから）
	local ready = waitReady(player, char, t0)
	-- ONBOARD-EARLY-001: もう自分で着けた子は、画面が見えている。待たずに体験へ
	if not (earlyOn() and FightReadyService.isReady(player)) then
		task.wait(math.max(0, O.AUTO_DELAY - (os.clock() - (ready or t0))))
	end
	if player.Parent ~= Players or player.Character ~= char then
		return
	end
	if FightReadyService.isReady(player) then
		if takeFromRing(player, char) then
			return
		end
		if FightReadyService.isReady(player) then
			markWhenStarted(player, MARK_SECONDS) -- 先に自分で押した。練習が始まったら覚える
			return
		end
	end
	if touched[player] then
		return -- 自分で着けて、もう外した（自動でまた着けない）
	end
	-- ONBOARD-FIRST10-001: 問いを出さずに、すぐ街の体験へ。リングは使わないので、ほかの子が遊んでいても始められる
	-- ONBOARD-RETRY-001: START_WAIT がある時は、街の用意（giantReady）がまだでも待つ
	local wait = G ~= nil and G.ENABLED == true and TownScale.SIZE ~= nil and (tonumber(G.START_WAIT) or 0) > 0
	if (giantReady() or wait) and G.FIRST == "giant" and (canTry(player, char) or canTryInTown(player, char)) then
		if tryInTown(player, char) then
			return
		end
		if player.Parent ~= Players or player.Character ~= char then
			return
		end
		-- ONBOARD-RETRY-001: 待つ間に自分でジムのモンコンを着けた・外した
		if FightReadyService.isReady(player) then
			if not takeFromRing(player, char) and FightReadyService.isReady(player) then
				markWhenStarted(player, MARK_SECONDS)
			end
			return
		end
		if touched[player] then
			return
		end
		if canStart(player, char) then
			Remotes.Ui:FireClient(player, "notice", G.TEXT.no_spot) -- 立つ所がない・大きくなれない。ガネーシャとの 1 戦目へ
			startSpar(player, char, true)
		end
		return -- リングがふさがっている: 何もしない（introSeen は false のまま・次に来たときにまた見る）
	end
	if not canStart(player, char) then
		return -- 次に来たときにまた見る（introSeen は false のまま）
	end
	local fellBack = false -- PLAY-TRACK-001: 体験をえらんだが始まらなかった
	-- ONBOARD-GIANT-001: ガネーシャとの 1 戦目の前に、2 つからえらぶ
	if giantReady() and G.FIRST ~= "giant" then
		local choice = ask(player, "giantChoice", { "giant", "ganesha" }, G.CHOICE_SECONDS, function()
			return player.Character == char and not FightReadyService.isReady(player) and not touched[player]
		end)
		if choice == nil then
			if FightReadyService.isReady(player) then
				markWhenStarted(player, MARK_SECONDS) -- えらぶ間に自分で着けた
			end
			return -- 自分で着けた・外した・出直した・ぬけた
		end
		if choice == "giant" then
			if giantTry(player, char) then
				return
			end
			Remotes.Ui:FireClient(player, "notice", G.TEXT.no_spot) -- 立つ所がない・大きくなれない。ガネーシャとの 1 戦目へ
			fellBack = true
		end
		if not canStart(player, char) then
			return
		end
	end
	startSpar(player, char, fellBack)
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
	StreetFightService.onOff(function(player)
		if trying[player] then
			cancelled[player] = true
		end
	end)
	-- ONBOARD-EARLY-001（Codex A1 P1・P2）: 本人が「外す」をおした時だけ。じゅんび中なら取り消し、体験の前なら始めない
	StreetFightService.onDeclined(function(player)
		if trying[player] then
			cancelled[player] = true
		elseif earlyOn() then
			touched[player] = true
		end
	end)
	if not (O and O.ENABLED == true) then
		return
	end
	FightReadyService.setExtraJoinGate(extraGate)
	StreetFightService.setTryStay(stayInTown) -- TRY-STAY-001
	Remotes.OnboardChoice.OnServerEvent:Connect(onChoice) -- ONBOARD-GIANT-001
	-- ONBOARD-LOAD-001: 画面の読みこみが終わった合図。値は見ない・1 人 1 回だけ覚える・時刻はサーバーの時計
	Remotes.ClientReady.OnServerEvent:Connect(function(player)
		if joinAt[player] and not readyAt[player] then
			readyAt[player] = os.clock()
			logReady(player) -- はじめての人と分かっていれば、ここで数える（まだなら run が数える）
		end
	end)
	-- ONBOARD-HIT-001: はじめての人が最初の技を出したら、案内を消して、解析に 1 回だけ知らせる（カスタムイベント OnboardFirstAttack）。
	-- 中身（どの技か）は見ない。当たり・ゲージは今までどおり SmashCombatService が決める。モンコンを着けていない間の送信は数えない
	Remotes.CombatAttack.OnServerEvent:Connect(function(player)
		if player:GetAttribute("OnboardNew") ~= true then
			return
		end
		if player:GetAttribute("FightReady") ~= true and player:GetAttribute("StreetReady") ~= true and player:GetAttribute("GiantTry") ~= true then
			return
		end
		player:SetAttribute("OnboardNew", false)
		logGiant(player, "OnboardFirstAttack")
	end)
	TownSmashService.onBuildingDown(function(id, by, chained)
		if not chained and typeof(by) == "Instance" and trying[by] then -- SMASH-CHAIN-001: つながったビルでは変えない
			smashedBy[by] = id
			smashedN[by] = (smashedN[by] or 0) + 1
		end
	end)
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
		joinAt[player] = joinAt[player] or os.clock()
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
		reserved[player] = nil
		cancelled[player] = nil
		funnelDone[player] = nil
		firstChar[player] = nil
		joinAt[player] = nil
		readyAt[player] = nil
		touched[player] = nil
		auto[player] = nil
		asking[player] = nil
		trying[player] = nil
		smashedBy[player] = nil
		smashedN[player] = nil
		stay[player] = nil
		tryRing[player] = nil
	end)
end

return OnboardService
