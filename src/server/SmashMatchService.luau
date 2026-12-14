-- P1-SMASH-003: 試合（サーバー権威）。FightReady が 2 人以上になった瞬間に 180 秒。早期終了なし。FFA 2〜4。
-- ただし、モンコンを着けている人が ABANDON_SECONDS のあいだ 1 人もいなければ、試合をやめて のこり時間を戻す（オーナーの指示 2026-11-23）。
-- ストック 0 の人は観戦席へ（操作できない・当たらない・モンコン OFF）。タイムアップで順位（リングアウト数が多い順・同点は受けたバンプが少ない順）。
-- 凍結: SPEC §8-SMASH S1〜S4・Vault 47。P1-SMASH-004: 1 人でモンコンを着けたら、少し待ってコーチダミーと練習（180 秒・S4）。結果は matchEnd（クライアントが称賛の画面）。
-- 観戦中の人は「攻撃・被弾なし」（モンコン OFF）で、歩く・席から離れることは止めない（子どもが 3 分間動けないのは退屈なため。SPEC S3 の「操作不可」は攻撃できないこと、と読んだ）。
-- 相手の名前は出さない（子ども向け）。FightReadyService・SmashCombatService とは、setStateProvider／setJoinGate／setHooks でつなぐ。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)

local FightReadyService = require(script.Parent.FightReadyService)
local BadgeAwards = require(script.Parent.BadgeAwards) -- BADGE-001
local SmashCombatService = require(script.Parent.SmashCombatService)
local PlayerData = require(script.Parent.PlayerData)
local ComboBook = require(script.Parent.ComboBook) -- P2-COMBO-001
local LoadoutTypes = require(Shared.LoadoutTypes)
local CoachDummy = require(script.Parent.CoachDummy)
local LoreService = require(script.Parent.LoreService) -- P2-LORE-001
local GoodPointBook = require(Shared.GoodPointBook) -- P2-GOODPOINT-001
local GP = Config.GOODPOINT
local goodRecent = setmetatable({}, { __mode = "k" }) -- [player] = { id, id }（さっきまでの 2 回・保存しない）
local BodyMotion = require(script.Parent.BodyMotion) -- P2-BOW-001: 始まりのグローブタッチと終わりの礼（見た目だけ）
local CombatMotionConfig = require(Shared.CombatMotionConfig)
local MonthlyMoveService = require(script.Parent.MonthlyMoveService) -- P2-MONTHLY-001
local AnchorPService = require(script.Parent.AnchorPService) -- ANCHOR-P-001
local RankService = require(script.Parent.RankService) -- RETAIN-RANK-001（ドカーン・ランクのパワー）

local M, T = Config.SMASH.MATCH, Config.SMASH.TEXT

local SmashMatchService = {}

local phase = "idle" -- "idle" | "running" | "result"
local endsAt = nil -- Workspace:GetServerTimeNow() の時刻（クライアントも同じ時計で残りを出せる）
local participants = {} -- [player] = true（この試合に出ている人）
-- ANCHOR-P-001: 試合の印の頭（サーバーごとにちがう）。Studio は JobId が空なので、Play を始め直すと試合の番号が 1 にもどり、
-- 同じ日の前の Play の印と同じになって 10P が入らなかった（Studio 確認で 2 回）→ JobId が空のときはサーバーごとの乱数
local SERVER_TAG = game.JobId ~= "" and string.sub(game.JobId, 1, 12) or ("s" .. os.time() .. "_" .. Random.new():NextInteger(0, 999999)) -- HttpService は使わない（SAFETY_MATRIX の外部通信）
local joinedAt = {} -- [player] = os.clock()（ANCHOR-P-001: その子がこの試合に入った時。とちゅう参加は入った時から数える）
local eliminated = {} -- [userId] = true（ストック 0・観戦中。退出して入り直しても、試合が終わるまで再参加できない）
local runToken = 0
local practiceToken = 0 -- 「1 人で待つ」あいだの取り消し用
local coach, coachRoot = nil, nil -- コーチダミー（練習のあいだだけ）
local practiceMode = false -- 今の試合が、コーチとの練習か
-- P2-TRAIN-001: れんしゅうの設定（練習のあいだだけ。保存しない）
local TR = Config.SMASH.TRAIN
local TL = Config.SMASH.TRIAL -- P2-TRIAL-001
local train = nil -- { player = Player, move = "stand" | "walk" | "jump", gauge = 0 | 50 | 100, trial = TL.LIST の id, used = { punch, kick }, cleared = { [id] = true } }
local lastTrainSet = {} -- [player] = os.clock()（連打の制限）
-- P2-CHEER-001: おうえん（部屋で 1 つの大きさ。だれのおうえんかは覚えない・送らない）
local CH = Config.SMASH.CHEER
local cheer = { level = 0, at = 0 }
local lastCheer = {} -- [player] = os.clock()（連打の制限）
local lastRingoutAt = -math.huge -- 試合のあいだの最後のリングアウト（直後はおうえんをふやさない）
-- P2-TOURNEY-001: 部屋の中のミニ大会（その場だけ・保存しない）
local TO = Config.SMASH.TOURNEY
local tourney = nil -- { round = 0.., wins = { [Player] = 1 位の回数 }, played = { [Player] = true } }
local tourneyToken = 0
local lastTourney = {} -- [player] = os.clock()（連打の制限）
-- P1-REMATCH-001: 結果の画面のあいだの「もういちど」。直前の試合に出ていた人（まだいる人・「さんぽ」を選んでいない人）の
-- 全員がモンコンを着けたら、RESULT_SECONDS を待たずに次へ進む。そろわなければ今までどおり RESULT_SECONDS 後。
local rematchRound = nil -- 結果を出している試合の番号（runToken）。結果の画面でないときは nil
local rematchEligible = {} -- [player] = true（直前の試合に出ていた人）
local rematchDeclined = {} -- [player] = true（「さんぽ」を選んだ人。数えない）
local resultAt = 0 -- 結果を出した時刻（os.clock）
-- P2-HILITE-001: この試合の、いちばん新しいリングアウト（サーバーが成立させたもの）。{ attacker, victim, gesture }
local finisher = nil
-- P2-WAZA-001: コーチのお題（1 人の練習のあいだに技を 1 つ）。{ player, gesture, done }。保存しない・できなくても何も起きない
local challenge = nil
local lastRematch = {} -- [player] = { again = os.clock(), leave = os.clock() }（連打の制限）
-- 「だれもモンコンを着けていない」待ちの番号。人間がモンコンを着けるたびに進む（古い待ちを無効にする）
local abandonToken = 0
local abandonPending = nil -- いま待っている番号（待っていなければ nil）
-- P2-SPAR-001: コーチとのスパー（1 人の練習の中だけ）。{ level, player, token = runToken, coachStocks, outcome, brain }
local SP = Config.SPAR
local SparCoach = require(script.Parent.SparCoach)
local spar = nil
local pendingSpar = nil -- { level, player }（「はじめる」を押した。次の _start(true) で使う）
local sparChoice = setmetatable({}, { __mode = "k" }) -- [player] = えらんだ強さ（この回の遊びのあいだ・保存しない）

local function count(set)
	local n = 0
	for _ in pairs(set) do
		n += 1
	end
	return n
end

local function notice(player, text)
	if typeof(player) == "Instance" then
		Remotes.Ui:FireClient(player, "notice", text)
	end
end

local function fire(player, event, data)
	if typeof(player) == "Instance" then
		Remotes.CombatEvent:FireClient(player, event, data)
	end
end

function SmashMatchService.phase()
	return phase
end

function SmashMatchService.participants()
	return participants
end

-- P1-MOTION-003: いま試合に出ているか（観戦席にいる人も含む）。見せる技は、試合の外の人だけ
-- P2-JOB-001: ジョブを変えられない人か。試合・練習が動いているあいだと結果の画面のあいだは、出ている人（モンコンが外れた人・
-- リングアウトした人・観戦席の人もふくむ）は変えられない（Codex PR #81 P2: 属性だけ見ると、外れた人・結果の画面の人が変えられた）
function SmashMatchService.blocksJobChange(player)
	if phase ~= "running" and phase ~= "result" then
		return false
	end
	return participants[player] == true or eliminated[player.UserId] == true
end

function SmashMatchService.isInMatch(player)
	return phase == "running" and (participants[player] == true or eliminated[player.UserId] == true)
end

-- P2-MONGKOL-001: 1 人の練習のコーチの人形（いなければ nil）。見た目（うでの輪）を付けるためだけ
-- ONBOARD-FIGHT-001: サーバーの中だけから、次に始まる 1 人の練習をスパーにする（OnboardService が使う。Remote からは呼ばない）。
-- level は Config.SPAR.LEVEL にある強さだけ。2 人目が来て対戦になったら、_start が捨てる
function SmashMatchService.queueSpar(player, level)
	if not (SP and SP.ENABLED) or typeof(player) ~= "Instance" or type(level) ~= "string" or not SP.LEVEL[level] then
		return false
	end
	pendingSpar = { level = level, player = player }
	return true
end

function SmashMatchService.coachCharacter()
	return type(coach) == "table" and coach.Character or nil
end

-- P2-LAST30-001: 試合に出ていて観戦席に行っていない子が 2 人以上いて、全員のストックが 1 か（ジムの 2 人以上の試合だけ）。
-- 一度なったら、その試合のあいだは true のまま（クライアントは試合の番号ごとに 1 回だけ字を出す）
local lastStandRound = nil
local function lastStand()
	if not (Config.SMASH.LAST30 and Config.SMASH.LAST30.ENABLED) or phase ~= "running" then
		return false
	end
	if lastStandRound == runToken then
		return true
	end
	-- P2-SPAR-001: スパーは、子とコーチのどちらも のこり 1 のとき（ふつうの 1 人の練習には出さない）
	if practiceMode then
		if spar and spar.token == runToken and spar.coachStocks == 1 and SmashCombatService.stats(spar.player).stocks == 1 then
			lastStandRound = runToken
			return true
		end
		return false
	end
	local alive = 0
	for player in pairs(participants) do
		if not CoachDummy.isCoach(player) and not eliminated[player.UserId] then
			if SmashCombatService.stats(player).stocks ~= 1 then
				return false
			end
			alive += 1
		end
	end
	if alive >= 2 then
		lastStandRound = runToken
		return true
	end
	return false
end

-- SmashState に足す項目
local function provide()
	return {
		phase = phase,
		round = runToken, -- P2-LAST30-001: 試合の番号（クライアントが 1 試合に 1 回だけ出すため）
		lastStand = lastStand(), -- P2-LAST30-001: 「さいごの勝負！」
		endsAt = endsAt,
		duration = M.DURATION,
		fighters = count(participants),
		participants = (function()
			local map = {}
			for player in pairs(participants) do
				map[tostring(player.UserId)] = true -- 俯瞰カメラ・結果の画面は、この試合に出ている人だけ
			end
			return map
		end)(),
		practice = practiceMode, -- P2-CHEER-001: 練習のあいだは「おうえん」ボタンを出さない
		spar = spar ~= nil or nil, -- P2-SPAR-001: 練習のうち、コーチとのスパー
		tourney = tourney and { round = tourney.round, rounds = TO.ROUNDS } or nil, -- P2-TOURNEY-001: 何試合目か（名前・勝ち数は送らない）
		eliminated = (function()
			local map = {}
			for userId in pairs(eliminated) do
				map[tostring(userId)] = true -- 観戦席にいる人（俯瞰カメラのまま見ていられる）
			end
			return map
		end)(),
	}
end

-- 順位。リングアウト数が多い順・同点は受けたバンプの合計が少ない順（凍結）。同じ成績は同じ順位
local function ranking()
	local list = {}
	for player in pairs(participants) do
		local s = SmashCombatService.stats(player)
		table.insert(list, { player = player, ringouts = s.ringouts, bumps = s.bumps })
	end
	table.sort(list, function(a, b)
		if a.ringouts ~= b.ringouts then
			return a.ringouts > b.ringouts
		end
		return a.bumps < b.bumps
	end)
	local prev
	for i, entry in ipairs(list) do
		if prev and prev.ringouts == entry.ringouts and prev.bumps == entry.bumps then
			entry.rank = prev.rank
		else
			entry.rank = i
		end
		prev = entry
	end
	return list
end

-- ここにいる人（コーチダミーを除く）でモンコンを着けている人
local function humansReady()
	local list = {}
	for _, player in ipairs(FightReadyService.readyPlayers()) do
		if not CoachDummy.isCoach(player) then
			table.insert(list, player)
		end
	end
	return list
end

-- コーチダミー（練習のあいだだけ）。常に FightReady・攻撃しない。立ち位置はマットの中心の少し東
local function coachSpot()
	local mat
	local world = Workspace:FindFirstChild("SmashWorld")
	for _, d in ipairs(world and world:GetDescendants() or {}) do
		if d:IsA("BasePart") and d:GetAttribute("FightFloor") == true then
			mat = d
			break
		end
	end
	if mat then
		return Vector3.new(mat.Position.X + M.COACH_SPOT_OFFSET, mat.Position.Y + mat.Size.Y / 2 + 3.2, mat.Position.Z)
	end
	return Arena.ringCenter() + Vector3.new(M.COACH_SPOT_OFFSET, 4, 0)
end

-- P2-TRAIN-001: れんしゅうの設定を本人に送る（on = false で板を消す）
local function sendTrain(player, on)
	if typeof(player) == "Instance" and player.Parent then
		if on and train then
			-- P2-TRIAL-001: えらんでいるチャレンジと、できた印（本人の保存の印だけ）も送る
			local trial = TL and TL.ENABLED and train.trial or nil
			local done = trial and PlayerData.trials(player) or nil
			-- P2-SPAR-001: えらんでいるスパーの強さ・スパー中か・クリアした強さ（本人の保存の印だけ）
			local sparOn = SP and SP.ENABLED
			Remotes.CombatEvent:FireClient(player, "train", {
				on = true,
				move = train.move,
				gauge = train.gauge,
				trial = trial,
				done = done,
				spar = sparOn and (sparChoice[player] or "none") or nil,
				sparRunning = sparOn and spar ~= nil and spar.player == player or nil,
				sparDone = sparOn and PlayerData.spars(player) or nil,
			})
		else
			Remotes.CombatEvent:FireClient(player, "train", { on = false })
		end
	end
end

local removingCoach = false -- コーチを片づけている最中（そのときの準備解除はリングアウトではない）
local function removeCoach()
	if train then
		sendTrain(train.player, false)
		train = nil
	end
	if coach then
		-- P2-SPAR-001（Codex #234 P1）: 片づけの準備解除をリングアウトと数えない（新しいスパーのコーチのストックを減らさない）
		removingCoach = true
		local ok, err = pcall(FightReadyService.setReady, coach, false)
		removingCoach = false
		if not ok then
			warn("[SmashMatchService] コーチの片づけ: " .. tostring(err))
		end
		if coach.Character then
			coach.Character:Destroy()
		end
		SmashCombatService.forget(coach) -- 使い捨ての代役が辞書に溜まらないように
		coach, coachRoot = nil, nil
	end
end

local function spawnCoach(token)
	removeCoach()
	local spot = coachSpot()
	local fighter, _, root = CoachDummy.create(spot, Workspace) -- モデルを取るあいだ待つことがある
	if token ~= runToken or phase ~= "running" or not practiceMode or #humansReady() == 0 then
		fighter.Character:Destroy() -- そのあいだに状況が変わった（2 人目が来た・練習が終わった）。出さない
		return
	end
	coach, coachRoot = fighter, root
	SmashCombatService.resetFighter(coach)
	FightReadyService.setReady(coach, true) -- 常時 FightReady（S4）
	-- P2-TRAIN-001: れんしゅうの設定（初めは今までどおり「立つ・ゲージ 0」）。1 人の練習の子にだけ板を出す
	local trainee = humansReady()[1]
	if TR.ENABLED and typeof(trainee) == "Instance" then
		train = { player = trainee, move = TR.MOVES[1], gauge = TR.GAUGES[1], trial = "none", used = {}, cleared = {} }
		sendTrain(trainee, true)
	end
	-- P2-SPAR-001: スパーなら、コーチの頭（SparCoach）を動かす。「よーい」の READY 秒のあいだは打たない
	if spar and spar.token == token then
		local mySpar = spar
		local myFighter = coach
		-- SPAR-LEVEL-002: リングのまん中と、コーチが入っていたい半径（ふつう・つよいの corner・edge 用）
		local ringCenter, ringRadius = nil, nil
		local world = Workspace:FindFirstChild("SmashWorld")
		for _, d in ipairs(world and world:GetDescendants() or {}) do
			if d:IsA("BasePart") and d:GetAttribute("FightFloor") == true then
				ringCenter = Vector3.new(d.Position.X, spot.Y, d.Position.Z)
				ringRadius = math.max(2, math.min(d.Size.X, d.Size.Z) / 2 - SP.RING_MARGIN)
				break
			end
		end
		mySpar.brain = SparCoach.start({
			coach = myFighter,
			level = mySpar.level,
			home = spot,
			center = ringCenter,
			radius = ringRadius,
			target = function()
				return mySpar.player
			end,
			alive = function()
				return spar == mySpar and coach == myFighter and phase == "running" and token == runToken
			end,
			canFight = function(p)
				-- RING-GAP-001: リングからおりた子（リングのわき・かべとのすき間）は打たない
				return typeof(p) == "Instance" and p.Parent ~= nil and p:GetAttribute("FightReady") == true and SmashCombatService.onRing(p)
			end,
		})
		task.delay(SP.READY, function()
			if spar == mySpar and token == runToken and phase == "running" then
				notice(mySpar.player, SP.TEXT.go)
			end
		end)
	end
	-- 立ち位置へ戻る・いちばん近い人のほうを向く（動かすのはふっとんでいないときだけ）
	local myCoach = coach
	local walkSign, walkAt, jumpAt = 1, 0, 0 -- P2-TRAIN-001: 歩く向き・向きを変えた時刻・とんだ時刻
	task.spawn(function()
		while coach == myCoach and phase == "running" do
			task.wait(M.COACH_CHECK_INTERVAL)
			local humanoid = myCoach.Character and myCoach.Character:FindFirstChildOfClass("Humanoid")
			local sparring = spar ~= nil and spar.token == token -- P2-SPAR-001: スパー中は SparCoach が動かす
			if humanoid and root.Parent and not humanoid.PlatformStand and not sparring then
				-- 先に向きを変えてから MoveTo を呼ぶ。MoveTo のあとに root.CFrame を書くと、移動が取り消される（2026-11-29 Play で確認）
				local nearest, best = nil, math.huge
				for _, p in ipairs(humansReady()) do
					local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
					if hrp then
						local d = (hrp.Position - root.Position).Magnitude
						if d < best then
							nearest, best = hrp, d
						end
					end
				end
				if nearest then
					local p = root.Position
					root.CFrame = CFrame.lookAt(p, Vector3.new(nearest.Position.X, p.Y, nearest.Position.Z))
				end
				-- P2-TRAIN-001: 歩くときは、立ち位置から北と南へ行き来する（リングの中だけ）。それ以外は立ち位置
				local target = spot
				local move = train and train.move or "stand"
				local now = os.clock()
				if move == "walk" then
					if now - walkAt >= TR.WALK_SECONDS then
						walkSign, walkAt = -walkSign, now
					end
					target = spot + Vector3.new(0, 0, TR.WALK_STEP * walkSign)
					humanoid:MoveTo(target)
				elseif (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(spot.X, 0, spot.Z)).Magnitude > 2.5 then
					humanoid:MoveTo(spot)
				end
				if move == "jump" and now - jumpAt >= TR.JUMP_SECONDS and humanoid.FloorMaterial ~= Enum.Material.Air then
					jumpAt = now
					humanoid.Jump = true
				end
			end
			if root.Parent and root.Position.Y < spot.Y - 25 then
				root.CFrame = CFrame.new(spot) -- 落ちたら戻す（速度も止める）
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
			end
		end
	end)
end

-- 1 人ぶんの結果（称賛の画面・お知らせ・解禁・モンコンを外す・観戦席から戻す）
-- P2-TOURNEY-001: ジムのリングの近くにいるか
local function nearRing(player, range)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local center = Arena.ringCenter()
	return hrp ~= nil and center ~= nil and (hrp.Position - center).Magnitude <= range
end

-- P2-TOURNEY-001: むねの前のメダル（見た目だけ・その場だけ。出直すと体ごと消える）
local function removeMedal(char)
	local old = char and char:FindFirstChild("TourneyMedal")
	if old then
		old:Destroy()
	end
end

local function giveMedal(player, gold)
	local char = player.Character
	if not char then
		return
	end
	removeMedal(char)
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not (torso and torso:IsA("BasePart")) then
		return
	end
	local c = gold and TO.MEDAL.GOLD or TO.MEDAL.BLUE
	local part = Instance.new("Part")
	part.Name = "TourneyMedal"
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(0.15, TO.MEDAL.SIZE, TO.MEDAL.SIZE)
	part.Material = Enum.Material.Metal
	part.Color = Color3.fromRGB(c[1], c[2], c[3])
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.CFrame = torso.CFrame * CFrame.new(0, 0.2, -(torso.Size.Z / 2 + 0.08)) * CFrame.Angles(0, math.rad(90), 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = torso
	weld.Part1 = part
	weld.Parent = part
	part.Parent = char
end

-- P2-TOURNEY-001: 大会を終える。1 試合でも終わっていれば、出た子全員にメダル（いちばん多く 1 位になった子は金・ほかは青）。
-- お知らせは結果の画面のお知らせと重ならないよう少しあとに。名前・順位・勝ち数は出さない
local function endTourney()
	local t = tourney
	if not t then
		return
	end
	tourney = nil
	tourneyToken += 1
	if t.round >= 1 then
		local best = 0
		for _, n in pairs(t.wins) do
			best = math.max(best, n)
		end
		for player in pairs(t.played) do
			if typeof(player) == "Instance" and player.Parent then
				local gold = best > 0 and (t.wins[player] or 0) == best
				giveMedal(player, gold)
				task.delay(2.5, notice, player, gold and TO.TEXT.champion or TO.TEXT.medal)
			end
		end
	end
	FightReadyService.refresh()
end

local function announceResult(entry, total, roundId, wasPractice, lastRingout, sparDone)
	local player = entry.player
	-- P2-RECORD-001: じぶんのきろく（本人にだけ送る。サーバーが数えた ふっとばした数・当てた技だけ）
	local record = nil
	if typeof(player) == "Instance" then
		local landed = SmashCombatService.stats(player).landed
		local result = PlayerData.recordResult(player, wasPractice and "coach" or "pvp", entry.ringouts, landed)
		if result then
			record = { best = result.best, first = result.first }
			-- P2-COMBO-001: この試合ではじめて当てたコンビ（1 つ目）の名前。サーバーが決めた名前だけを本人に送る（id・並びは送らない）
			local newCombo = ComboBook.get(SmashCombatService.stats(player).newCombo)
			if newCombo then
				record.combo = newCombo.name
			end
		end
	end
	-- P2-GOODPOINT-001: コーチの「よかった1つ」。サーバーが数えた事実の印から 1 つ選び、id だけを本人に送る
	local goodPoint = nil
	if GP and GP.ENABLED and typeof(player) == "Instance" then
		local s = SmashCombatService.stats(player)
		local flags = table.clone(s.gp or {})
		flags.both = flags.punch == true and flags.kick == true
		flags.stayed = (flags.hit == true or flags.special == true) and (s.stocks or 0) > 0 and not eliminated[player.UserId]
		local recent = goodRecent[player] or {}
		goodPoint = GoodPointBook.pick(flags, recent)
		table.insert(recent, 1, goodPoint)
		while #recent > 2 do
			table.remove(recent)
		end
		goodRecent[player] = recent
	end
	-- BRUSH-LORE-001: 「よかった1つ」が決まった文（当てはまる印なし）になった回だけ、その吹き出しを
	-- ムエタイの本当の話（LoreBook の "gym"）に入れかえる。コーチの吹き出しは 1 つのまま（FR-2C.29 の「ひとことを足さない」は守る）。
	-- 90 秒の間かく・この回でまだ出していない物を先に、は LoreService の決まりのまま。送るのは表の id だけ
	local loreId = nil
	local spareRow = goodPoint and GoodPointBook.BY_ID[goodPoint] or nil
	if spareRow and spareRow.key == nil and Config.LORE and Config.LORE.IN_GOODPOINT == true then
		local okL, card = pcall(LoreService.pick, player, "gym", true)
		if okL and card then
			loreId = card.id
		end
	end
	-- ANCHOR-P-001: アンカレP（試合を終えた 10P・はじめて当てた技）。勝ち負け・順位・ふっとばした数では変えない。
	-- 足すのはここ 1 か所だけ（対戦・コーチ練習・ミニ大会の各試合・ジムのスパーはみんなここを通る）。
	-- その子がこの試合に 30 秒以上いて、サーバーで確かめた当たりが 1 回以上あるときだけ（入力だけ・放置ではもらえない）
	local apGain = 0
	if typeof(player) == "Instance" then
		local s = SmashCombatService.stats(player)
		local hit = (type(s.landed) == "table" and next(s.landed) ~= nil) or (type(s.gp) == "table" and (s.gp.hit == true or s.gp.special == true))
		local seconds = joinedAt[player] and (os.clock() - joinedAt[player]) or 0
		local tag = SERVER_TAG .. ":" .. tostring(roundId)
		local okAp, gain = pcall(AnchorPService.matchFinished, player, tag, seconds, hit, s.landed)
		if okAp then
			apGain = gain
		else
			warn("[SmashMatchService] アンカレPに失敗: " .. tostring(gain))
		end
		-- RETAIN-RANK-001: ドカーン・ランクのパワー（アンカレP の試合の 10P と同じ条件: 30 秒以上いて、当たりが 1 回以上）
		if hit and seconds >= ((Config.ANCHOR_P and Config.ANCHOR_P.MATCH_MIN_SECONDS) or 30) then
			RankService.event(player, "match")
		end
	end
	fire(player, "matchEnd", {
		ap = apGain > 0 and apGain or nil, -- ANCHOR-P-001: この試合で増えたアンカレP（本人だけ・0 なら送らない）
		goodPoint = goodPoint, -- P2-GOODPOINT-001: GoodPointBook の id（文はクライアントが出す）
		lore = loreId, -- BRUSH-LORE-001: LoreBook の id（あるときは吹き出しの文をこちらに。文はクライアントが出す）
		rank = entry.rank,
		total = total,
		ringouts = entry.ringouts,
		bumps = entry.bumps,
		roundId = roundId,
		record = record,
		-- P2-HILITE-001: さいごのリングアウトの技（定型 1 行用）。名前・相手は送らない。ふっとばされた本人には送らない
		hilite = (lastRingout and player ~= lastRingout.victim)
				and { gesture = lastRingout.gesture, mine = player == lastRingout.attacker }
			or nil,
	})
	-- P2-SPAR-001: スパーなら、勝ち負けの 1 行（本人だけ）。クリアなら強さの ✓ と、次の強さのすすめ（本人の画面だけ）
	if sparDone and sparDone.player == player then
		notice(player, SP.TEXT[sparDone.outcome] or T.result_solo)
		if sparDone.outcome == "win" and typeof(player) == "Instance" then
			PlayerData.addSpar(player, sparDone.level)
			RankService.event(player, "sparWin") -- RETAIN-RANK-001
			local i = table.find(SP.LEVELS, sparDone.level)
			local nextLevel = i and SP.LEVELS[i + 1]
			if not i then
				nextLevel = SP.LEVELS[1] -- ONBOARD-FIGHT-001: はじめての 1 戦目（intro）に勝ったら、次は板のいちばん下の強さをすすめる
			end
			if nextLevel and not PlayerData.spars(player)[nextLevel] then
				task.delay(4.5, notice, player, string.format(SP.TEXT.next, SP.TEXT.name[nextLevel]))
			end
		end
	else
		notice(player, total <= 1 and T.result_solo or string.format(T.notice_rank, entry.rank))
	end
	-- 試合を終えると、ロッカーの色が解禁される（コーチとの練習も 1 回に数える）
	if typeof(player) == "Instance" then
		local clears = PlayerData.addClear(player)
		-- BADGE-001: 勝ち負けに関係しない記念のバッジ（番号が 0 のあいだは何もしない）
		BadgeAwards.award(player, "first_match")
		if PlayerData.landedAll(player) then
			BadgeAwards.award(player, "all_moves")
		end
		if PlayerData.comboCount(player) > 0 then
			BadgeAwards.award(player, "first_combo") -- P2-COMBO-001（任意）: コンビを 1 回当てた。番号が 0 のあいだは何もしない
		end
		if clears then
			local names = LoadoutTypes.newlyUnlocked(clears)
			if #names > 0 then
				-- GEAR-REAL-001: 一度に多く解禁されるときは、スマホの画面に収まるように 2 つと数だけ出す
				local text = #names > 3 and string.format(LoadoutTypes.TEXT.unlocked_more, names[1], names[2], #names) or table.concat(names, "・") -- I18N-001: 訳せるように型の文にした
				task.delay(2.5, notice, player, T.unlocked .. text)
			end
		end
	end
	FightReadyService.setReady(player, false) -- 試合が終わったらモンコンを外す
	-- 観戦席から出現場所へ戻す
	if eliminated[player.UserId] and player.Character then
		local sp = Arena.spawnPosition()
		if sp then
			player.Character:PivotTo(CFrame.new(sp + Vector3.new(math.random(0, 3), 4, math.random(-1, 2))))
		end
	end
end

-- 結果の画面を終えて、モンコンを着けている人たちで次へ。1 つの結果につき 1 回だけ動く（token と phase で見分ける）。
-- immediate: 全員が「もういちど」を選んだので早く進むとき。1 人なら待たずにコーチと練習
local function leaveResult(token, immediate)
	if token ~= runToken or phase ~= "result" then
		return
	end
	phase = "idle"
	endsAt = nil
	rematchRound, rematchEligible, rematchDeclined = nil, {}, {}
	for player in pairs(participants) do
		SmashCombatService.resetFighter(player) -- 観戦だった人の「のこり ○○○」を戻す
	end
	participants = {}
	joinedAt = {}
	FightReadyService.refresh()
	-- 結果のあいだに「もういちど」を押した人たちで、すぐ次の試合へ
	local ready = humansReady()
	if tourney and #ready < M.MIN_READY then
		endTourney() -- P2-TOURNEY-001: 次の対戦が始まらない（2 人そろわない）ので、ここまでで大会を終える
	end
	if #ready >= M.MIN_READY then
		SmashMatchService._start(false)
	elseif #ready == 1 then
		if immediate then
			SmashMatchService._start(true)
		else
			SmashMatchService._waitPractice()
		end
	end
end

-- 直前の試合に出ていて、まだここにいて、「さんぽ」を選んでいない人が、全員モンコンを着けたか。着けていたら次へ
local function checkRematch()
	if phase ~= "result" or rematchRound ~= runToken then
		return
	end
	local token = runToken
	local remain = M.REMATCH_MIN_SECONDS - (os.clock() - resultAt)
	if remain > 0 then
		task.delay(remain + 0.05, function()
			if token == runToken then
				checkRematch()
			end
		end)
		return
	end
	local waiting = 0
	for player in pairs(rematchEligible) do
		if player.Parent == nil then
			rematchEligible[player] = nil -- 出ていった人は数えない
		elseif not rematchDeclined[player] then
			if not FightReadyService.isReady(player) then
				return -- まだ選んでいない人がいる。RESULT_SECONDS 後の通常の流れに任せる
			end
			waiting += 1
		end
	end
	if waiting > 0 then
		leaveResult(token, true)
	end
end

-- P2-BOW-001: 試合の作法の動きを、出ている子（本物のプレイヤー）全員に出す。faceCenter なら先にリングの中心を向く。見た目だけ
local function ceremony(motion, faceCenter)
	local CE = Config.SMASH.CEREMONY
	if not CE.ENABLED or typeof(motion) ~= "string" then
		return
	end
	local center = faceCenter and Arena.ringCenter() or nil
	for player in pairs(participants) do
		-- 技を出した直後（当たりの判定を待っている）・必殺技の最中の子は、向きも動きも変えない（当たりは変えない＝FR-2C.13。Codex PR #84 P2）
		if typeof(player) == "Instance" and player.Parent and player.Character and not eliminated[player.UserId] and not SmashCombatService.isBusy(player, CE.BUSY_SECONDS) then
			if center then
				BodyMotion.faceToward(player.Character, center)
			end
			BodyMotion.play(player.Character, motion)
		end
	end
end

-- P2-CHEER-001: 今のおうえんの大きさ（時間でへる）
local function cheerLevel(now)
	return math.max(0, cheer.level - (now - cheer.at) / CH.DECAY_SECONDS)
end

local function sendCheer(level)
	Remotes.CombatEvent:FireAllClients("cheer", { level = level }) -- 大きさだけ（だれが押したかは送らない）
end

-- P2-CHEER-001: 試合の切れ目で、おうえんを 0 にする
local function resetCheer()
	if cheer.level > 0 then
		cheer.level, cheer.at = 0, os.clock()
		sendCheer(0)
	end
end

-- P2-CHEER-001: おうえんできる子か（試合が動いている・練習ではない・今は戦っていない・ジムのリングの近く）
local function canCheer(player)
	if not CH.ENABLED or phase ~= "running" or practiceMode then
		return false
	end
	if participants[player] and not eliminated[player.UserId] then
		return false -- 戦っている子は押せない（観戦席の子は押せる）
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local center = Arena.ringCenter()
	if not hrp or not center or (hrp.Position - center).Magnitude > CH.RANGE then
		return false
	end
	return true
end

local function finish(token)
	if token ~= runToken or phase ~= "running" then
		return
	end
	phase = "result"
	resetCheer() -- P2-CHEER-001
	local wasPractice = practiceMode
	-- P2-SPAR-001: スパーの結果（コーチを出しきった＝win・自分のストック 0＝lose・時間切れはのこりのストック比べ）。片づけの前に決める
	local sparDone = nil
	if spar and spar.token == token then
		sparDone = { level = spar.level, player = spar.player, outcome = spar.outcome }
		if not sparDone.outcome then
			local mine = typeof(spar.player) == "Instance" and SmashCombatService.stats(spar.player).stocks or 0
			sparDone.outcome = mine > spar.coachStocks and "win" or (mine < spar.coachStocks and "lose" or "draw")
		end
	end
	spar = nil
	local lastRingout = finisher
	finisher = nil
	challenge = nil
	practiceMode = false
	-- 例外が出ても phase が "result" のまま固まらないよう、1 人ずつ pcall する（このあとの「idle へ戻す」は必ず予約する）
	local okCoach, errCoach = pcall(removeCoach)
	if not okCoach then
		warn("[SmashMatchService] コーチの片づけに失敗: " .. tostring(errCoach))
	end
	-- P2-BOW-001: 終わったら全員で礼（練習でないときだけ。観戦席の子は出さない）。結果の画面と同時（待たせない）
	if not wasPractice then
		local okBow, errBow = pcall(ceremony, Config.SMASH.CEREMONY.END_MOTION, false)
		if not okBow then
			warn("[SmashMatchService] 終わりの礼に失敗: " .. tostring(errBow))
		end
	end
	local okRank, list = pcall(ranking)
	if not okRank then
		warn("[SmashMatchService] 順位の計算に失敗: " .. tostring(list))
		list = {}
	end
	local total = #list
	rematchRound, rematchEligible, rematchDeclined, resultAt = token, {}, {}, os.clock()
	for _, entry in ipairs(list) do
		if typeof(entry.player) == "Instance" then
			rematchEligible[entry.player] = true
		end
		local ok, err = pcall(announceResult, entry, total, token, wasPractice, lastRingout, sparDone)
		if not ok then
			warn("[SmashMatchService] 結果の出し方に失敗: " .. tostring(err))
		end
	end
	-- P2-TOURNEY-001: 大会の試合なら、1 位（同じ順位なら全員）を数える。最後の試合ならメダル、ちがえば次の試合の案内
	if tourney and not wasPractice and tourney.round >= 1 then
		for _, entry in ipairs(list) do
			if entry.rank == 1 and typeof(entry.player) == "Instance" then
				tourney.wins[entry.player] = (tourney.wins[entry.player] or 0) + 1
			end
		end
		if tourney.round >= TO.ROUNDS then
			local okT, errT = pcall(endTourney)
			if not okT then
				warn("[SmashMatchService] 大会の終わりに失敗: " .. tostring(errT))
				tourney = nil
			end
		else
			for _, entry in ipairs(list) do
				task.delay(2.5, notice, entry.player, TO.TEXT.next_round)
			end
		end
	end
	-- P2-LORE-001: 結果の画面に、コーチのひとことを 1 つ（出ていた本物のプレイヤーだけ・90 秒に 1 つまで）
	-- P2-GOODPOINT-001: 「よかった1つ」を出すときは、結果の画面のひとことは出さない（字が続きすぎないように。FR-2C.23 の変更・オーナー承認 2026-12-03）
	if Config.LORE and Config.LORE.ENABLED == true and not (GP and GP.ENABLED) then
		for _, entry in ipairs(list) do
			if typeof(entry.player) == "Instance" then
				task.delay(Config.LORE.RESULT_DELAY, LoreService.say, entry.player, "gym")
			end
		end
	end
	eliminated = {} -- 試合が終わったので、観戦だった人も「もういちど」を押せる
	FightReadyService.refresh()
	task.delay(M.RESULT_SECONDS, leaveResult, token, false)
end

-- 結果の画面の「もういちど」「さんぽ」（クライアントの意図）。着け外しそのものは FightReadyService.request が
-- 距離・人数を確かめて決める。ここは「だれを待つか」だけを覚える。試合の番号が合わない・出ていなかった人の入力は、
-- 待ちの数え方を変えない（着け外しだけは、ふだんのボタンと同じ扱いで受ける）
local function onRematch(player, roundId, choice)
	if typeof(roundId) ~= "number" or (choice ~= "again" and choice ~= "leave") then
		return
	end
	-- 連打の制限は「同じ選択」ごと。「もういちど」の直後の「さんぽ」は捨てない（押した順のとおり、あとの選択が残る）
	local now = os.clock()
	local last = lastRematch[player]
	if not last then
		last = {}
		lastRematch[player] = last
	end
	if last[choice] and now - last[choice] < M.REMATCH_INTERVAL then
		return
	end
	last[choice] = now
	local counted = phase == "result" and roundId == rematchRound and rematchEligible[player] == true
	if choice == "leave" then
		if counted then
			rematchDeclined[player] = true -- 先に覚える（待ちを数え直すとき、この人を数えない）
		end
		FightReadyService.request(player, false)
		checkRematch()
		return
	end
	if counted then
		rematchDeclined[player] = nil
	end
	if FightReadyService.request(player, true) and counted then
		checkRematch()
		local token = runToken
		task.delay(0.5, function()
			if token == runToken and phase == "result" and FightReadyService.isReady(player) then
				notice(player, T.rematch_wait) -- まだ そろっていない
			end
		end)
	end
end

local COACH_WAIT = 10 -- P2-MONTHLY-001: 最初のお題の前に、コーチが出るのを待つ長さ（秒）

-- P2-MONTHLY-001: コーチの頭の上に、決まった 1 行を少しのあいだ出す（練習は 1 人なので、見えるのはその子だけ）
local function coachSay(text, seconds)
	local model = type(coach) == "table" and coach.Character or nil
	local head = model and model:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("CoachSay")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "CoachSay"
	gui.Adornee = head
	gui.Size = UDim2.fromOffset(240, 46)
	gui.StudsOffset = Vector3.new(0, 4.2, 0)
	gui.MaxDistance = 60
	gui.Parent = head
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	label.BackgroundTransparency = 0.05
	label.Text = text
	label.TextColor3 = Color3.fromRGB(30, 40, 70)
	label.Font = Enum.Font.SourceSansBold
	label.TextScaled = true
	label.Parent = gui
	Instance.new("UICorner", label).CornerRadius = UDim.new(0, 12)
	task.delay(seconds or 5, function()
		if gui.Parent then
			gui:Destroy()
		end
	end)
end

-- P2-WAZA-001 / P2-MONTHLY-001: コーチのお題を 1 つ出す。monthlyFirst なら今月の技（無ければ今までどおり）
function SmashMatchService._issueChallenge(token, player, monthlyFirst)
	if token ~= runToken or phase ~= "running" or not practiceMode or typeof(player) ~= "Instance" then
		return
	end
	local monthly = MonthlyMoveService.current()
	local gesture, isMonthly = nil, false
	if monthlyFirst and monthly and CombatMotionConfig.CLASS_OF[monthly] ~= nil then
		gesture, isMonthly = monthly, true
	else
		local fresh, all = {}, {}
		for _, id in ipairs(Config.SHOW_MOVES.ORDER) do
			if CombatMotionConfig.CLASS_OF[id] ~= nil and id ~= monthly then
				table.insert(all, id)
				if not PlayerData.hasLanded(player, id) then
					table.insert(fresh, id)
				end
			end
		end
		local pool = #fresh > 0 and fresh or all
		if #pool == 0 then
			return
		end
		gesture = pool[math.random(1, #pool)]
	end
	challenge = { player = player, gesture = gesture, done = false, monthly = isMonthly, token = token }
	local name = CombatMotionConfig.NAMES[gesture] or gesture
	if isMonthly then
		-- BRUSH-TEXT-001（Ryota「…このゲームを批評してブラッシュアップしてください」の批評・問題 1）: 練習の始まりの字を 1 つにした。
		-- 前は「今月の技は ◯◯！」の帯・2.5 秒後のお題の帯・7 秒後のコーチのひとこと（大きな板と頭の上の「コーチの一言」）が重なり、
		-- スマホではコーチの体が字にかくれていた。今は、コーチの頭の上の 1 行（今月の技）と、画面の帯 1 つ（今月の技のお題）だけ。
		-- お題の判定・クリアのあとの次のお題・45 秒後の思い出させは今のまま（Codex BRUSH-DESIGN A1 P1）。
		-- コーチのひとこと（LORE）は練習の始まりには出さない（Config.LORE.PRACTICE）。街の地区・結果の画面の決まりは今のまま
		pcall(coachSay, string.format(Config.MONTHLY_MOVE.coach_line, name), 5)
		notice(player, string.format(T.challenge_monthly or T.challenge, name))
		if Config.LORE and Config.LORE.ENABLED == true and Config.LORE.PRACTICE == true then
			task.delay(Config.LORE.PRACTICE_DELAY, function()
				if token == runToken and phase == "running" and practiceMode and player.Parent then
					local card = LoreService.pick(player, "gym", true)
					if card then
						pcall(coachSay, Config.LORE.TEXT.title, Config.LORE.SECONDS) -- 長い文は画面の板に出す（頭の上の小さな札には見出しだけ）
						LoreService.send(player, card)
					end
				end
			end)
		end
	else
		notice(player, string.format(T.challenge, name))
	end
	local text = string.format(T.challenge, name)
	local issued = challenge
	task.delay(M.CHALLENGE_REMIND, function()
		if token == runToken and phase == "running" and challenge == issued and not issued.done then
			notice(player, text) -- もう 1 回だけ思い出させる
		end
	end)
end

function SmashMatchService._start(practice)
	runToken += 1
	practiceToken += 1
	local token = runToken
	phase = "running"
	practiceMode = practice == true
	endsAt = Workspace:GetServerTimeNow() + M.DURATION
	-- P2-SPAR-001: 「はじめる」を押した 1 人の練習ならスパー（2 人目が来て対戦になったら、スパーはやめ）
	local wantSpar = pendingSpar
	pendingSpar = nil
	spar = nil
	if practiceMode and wantSpar and SP and SP.ENABLED then
		local ready = humansReady()
		if #ready == 1 and ready[1] == wantSpar.player then
			-- ONBOARD-FIGHT-001: 強さごとにコーチのストックを変えられる（intro だけ 2）
			local stocks = tonumber(SP.LEVEL[wantSpar.level] and SP.LEVEL[wantSpar.level].coachStocks) or SP.COACH_STOCKS
			spar = { level = wantSpar.level, player = wantSpar.player, token = token, coachStocks = stocks }
			endsAt += SP.READY -- 「よーい」のぶん
		end
	end
	removeCoach() -- 練習から 2 人の試合へ切り替わるとき、コーチは去る（180 秒も全員の成績も、はじめから）
	participants, eliminated = {}, {}
	finisher = nil
	challenge = nil
	resetCheer() -- P2-CHEER-001: 新しい試合は 0 から
	lastRingoutAt = -math.huge
	-- P2-MONTHLY-001: 受け付けのときに今月の技を決め直す（試合の途中では変えない）
	local okMonthly, errMonthly = pcall(MonthlyMoveService.refresh)
	if not okMonthly then
		warn("[SmashMatchService] 今月の技を決められない: " .. tostring(errMonthly))
	end
	joinedAt = {}
	for _, player in ipairs(humansReady()) do
		participants[player] = true
		joinedAt[player] = os.clock() -- ANCHOR-P-001
		if not practice then
			Remotes.Ui:FireClient(player, "lore_hide") -- P2-LORE-001: 対戦が始まったら、出ているひとことの板を閉じる
		end
		SmashCombatService.resetFighter(player)
		-- 少し遅らせる（直後に FightReadyService が「モンコンを つけたよ」を出すので、上書きされないように）
		task.delay(0.5, notice, player, spar and SP.TEXT.ready or (practice and T.practice_start or T.match_start))
	end
	-- P2-TOURNEY-001: 大会のあいだの対戦は、1 試合ずつ数える（練習は数えない）
	if tourney and not practiceMode then
		tourney.round += 1
		for player in pairs(participants) do
			tourney.played[player] = true
		end
	end
	FightReadyService.refresh()
	-- P2-BOW-001: 対戦の始まりに、全員がリングの中心を向いてグローブタッチ（見た目だけ・技は止めない）
	if not practice then
		task.delay(Config.SMASH.CEREMONY.START_DELAY, function()
			if token == runToken and phase == "running" then
				ceremony(Config.SMASH.CEREMONY.START_MOTION, true)
			end
		end)
	end
	-- 時間の見張りを先に始める（コーチの用意で待っても、例外が出ても、試合は必ず終わる）
	task.spawn(function()
		while token == runToken and phase == "running" do
			task.wait(M.TICK)
			if token ~= runToken or phase ~= "running" or endsAt == nil then
				return -- 待っているあいだに練習がやめられた・次の試合が始まった
			end
			if Workspace:GetServerTimeNow() >= endsAt then
				finish(token)
				return
			end
		end
	end)
	if practice then
		-- P2-WAZA-001: 少しあとに、コーチがお題を 1 つ出す（P2-SPAR-001: スパーのときは出さない）。
		-- P2-MONTHLY-001: 最初のお題は今月の技（コーチが「今月の技は ◯◯！」と 1 回言う）。それをクリアしたら、
		-- 次は今までどおり「まだ当てたことのない技」から 1 つ（全部当てていたら、どれか 1 つ）。どれも、できなくても何も起きない
		task.delay(M.CHALLENGE_DELAY, function()
			if spar then
				return -- P2-SPAR-001
			end
			-- コーチのモデルを取るのに時間がかかったときは、コーチが出るまで待ってから言わせる（Codex PR #54 P2。
			-- 先にお題を出すと、コーチの頭が無くて「今月の技は ◯◯！」の 1 行が出ないまま終わる）。待つのは長くても COACH_WAIT 秒
			local waited = 0
			while not (type(coach) == "table" and coach.Character and coach.Character:FindFirstChild("Head")) and waited < COACH_WAIT do
				task.wait(0.25)
				waited += 0.25
				if token ~= runToken or phase ~= "running" or not practiceMode then
					return
				end
			end
			if token ~= runToken or phase ~= "running" or not practiceMode then
				return
			end
			local player = humansReady()[1] or next(participants)
			if typeof(player) ~= "Instance" then
				return
			end
			SmashMatchService._issueChallenge(token, player, true)
		end)
		task.spawn(function()
			local ok, err = pcall(spawnCoach, token)
			if not ok then
				warn("[SmashMatchService] コーチを出せない。練習をやめる: " .. tostring(err))
				SmashMatchService._cancelPractice(token)
			end
		end)
	end
end

-- 試合・練習を静かにやめて、はじめの状態へ戻す（結果の画面なし・のこり時間も消える）。
-- 人間のだれもモンコンを着けていない・最後の人が出ていった・コーチを出せなかったとき。成績は数えない（保存もしない）
local function cancelRunning(token)
	if token ~= runToken or phase ~= "running" then
		return
	end
	runToken += 1 -- 時間の見張りを止める
	practiceToken += 1
	spar = nil -- P2-SPAR-001
	removeCoach()
	for player in pairs(participants) do
		SmashCombatService.resetFighter(player) -- ストック・ゲージをはじめから
		-- 観戦席にいた人は出現場所へ戻す（結果の画面のあとと同じ）
		if typeof(player) == "Instance" and eliminated[player.UserId] and player.Character then
			local sp = Arena.spawnPosition()
			if sp then
				player.Character:PivotTo(CFrame.new(sp + Vector3.new(math.random(0, 3), 4, math.random(-1, 2))))
			end
		end
	end
	participants, eliminated = {}, {}
	finisher = nil
	challenge = nil
	practiceMode = false
	phase = "idle"
	endsAt = nil
	if tourney and tourney.round >= 1 then
		endTourney() -- P2-TOURNEY-001: 大会の試合がとちゅうでやめになった。ここまでで終える
	end
	FightReadyService.refresh()
end

-- 練習を静かにやめる（コーチを出せなかったとき）
function SmashMatchService._cancelPractice(token)
	if practiceMode then
		cancelRunning(token)
	end
end

-- 対戦で参加者が全員いなくなったら、静かに終わらせる（あとから来た人が、相手のいない 180 秒を待たされないように）。
-- 1 人でも残っていれば続ける（早期終了なし・S2）。モンコンを着けている人がいないときは checkAbandoned が見る
local function abortIfEmpty()
	if phase ~= "running" or practiceMode or next(participants) ~= nil then
		return
	end
	runToken += 1 -- 時間の見張りを止める
	eliminated = {}
	phase = "idle"
	endsAt = nil
	if tourney and tourney.round >= 1 then
		endTourney() -- P2-TOURNEY-001: 出ていた子が全員いなくなった
	end
	FightReadyService.refresh()
end

-- 試合・練習のあいだ、人間のだれもモンコンを着けていなければ、少し待って（リングアウトのあと付け直す人のため）
-- やめて、のこり時間をはじめへ戻す（オーナーの指示 2026-11-23。対戦も練習も同じ）
local function checkAbandoned()
	if phase ~= "running" or #humansReady() > 0 then
		return
	end
	if abandonPending == abandonToken then
		return -- もう待っている（退出などで何度呼ばれても、待ち時間は延びない）
	end
	local token, wait = runToken, abandonToken
	abandonPending = wait
	task.delay(M.ABANDON_SECONDS, function()
		if abandonPending == wait then
			abandonPending = nil
		end
		-- wait ~= abandonToken: 待っているあいだに だれかが着け直した。その待ちは捨てる
		-- （もう 1 回 全員が外したら、そこから ABANDON_SECONDS を数え直す）
		if token == runToken and wait == abandonToken and phase == "running" and #humansReady() == 0 then
			cancelRunning(token)
		end
	end)
end

-- 1 人でモンコンを着けている。PRACTICE_DELAY 秒のあいだだれも来なければ、コーチと練習（S4）
function SmashMatchService._waitPractice()
	practiceToken += 1
	local token = practiceToken
	task.delay(M.PRACTICE_DELAY, function()
		if token ~= practiceToken or phase ~= "idle" then
			return
		end
		local ready = humansReady()
		if #ready >= M.MIN_READY then
			SmashMatchService._start(false)
		elseif #ready == 1 then
			SmashMatchService._start(true)
		end
	end)
end

-- モンコンを「着ける」前の確認（FightReadyService が呼ぶ）
local function joinGate(player)
	if eliminated[player.UserId] then
		return false, T.eliminated_wait
	end
	if phase == "running" then
		if not participants[player] and count(participants) >= M.MAX_PLAYERS then
			return false, T.match_full
		end
	elseif #humansReady() >= M.MAX_PLAYERS then
		return false, T.match_full
	end
	return true -- 結果の画面のあいだも着けられる（「もういちど」）
end

local function onReadyChanged(player, isOn)
	if CoachDummy.isCoach(player) then
		-- コーチはリングアウトで外れる。常に FightReady なので、すぐ立ち直らせる
		if not isOn and coach == player and phase == "running" and not removingCoach then
			-- P2-SPAR-001: スパーではコーチのストックを減らす。0 ならクリアで終わる（立ち直らせない）
			if spar and spar.token == runToken then
				spar.coachStocks -= 1
				if spar.coachStocks <= 0 then
					spar.outcome = "win"
					task.defer(finish, runToken)
					return
				end
			end
			task.delay(Config.SMASH.COMBAT.RESPAWN_INVULN + 0.2, function()
				if coach == player and phase == "running" then
					SmashCombatService.resetFighter(player)
					if train then
						SmashCombatService.setCoachGauge(player, train.gauge) -- P2-TRAIN-001: えらんだゲージのまま立ち直る
					end
					FightReadyService.setReady(player, true)
				end
			end)
		end
		return
	end
	if not isOn then
		checkAbandoned()
		return
	end
	abandonToken += 1 -- 着けた人がいる。「だれも着けていない」待ちは取り消す
	if phase == "result" then
		-- ふだんのボタン・モンコン台で着けた人も「もういちど」と同じに数える
		if rematchEligible[player] then
			rematchDeclined[player] = nil
		end
		checkRematch()
	elseif phase == "idle" then
		local n = #humansReady()
		if n >= M.MIN_READY then
			SmashMatchService._start(false) -- 2 人になった瞬間に始まる（S1）
		elseif n == 1 then
			SmashMatchService._waitPractice()
		end
	elseif phase == "running" and not participants[player] then
		if practiceMode then
			-- 練習のとちゅうから人が来た。コーチは去り、全員で 180 秒をはじめから（2 人以上なら対戦、1 人ならその人の練習）
			SmashMatchService._start(#humansReady() == 1) -- 1 人なら練習・2 人以上なら対戦
		else
			participants[player] = true -- とちゅうから参加（ストック 3 ではじめる）
			joinedAt[player] = os.clock() -- ANCHOR-P-001: とちゅう参加は、ここから 30 秒
			Remotes.Ui:FireClient(player, "lore_hide") -- P2-LORE-001: 戦い始めたら、ひとことの板を閉じる
			if tourney and tourney.round >= 1 then
				tourney.played[player] = true -- P2-TOURNEY-001: とちゅうから出た子もメダルをもらえる
			end
			SmashCombatService.resetFighter(player)
			task.delay(0.5, notice, player, T.match_start)
			FightReadyService.refresh()
		end
	end
end

function SmashMatchService.init()
	if not Arena.planPrimary() and not Config.WORLD_CLUSTER.ENABLED then
		return
	end
	FightReadyService.setStateProvider(provide)
	FightReadyService.setJoinGate(joinGate)
	FightReadyService.onReadyChanged(onReadyChanged)
	SmashCombatService.setHooks({
		-- ストック 0: 観戦席へ（試合のあいだ。終わったら出現場所へ戻す）
		-- P2-HILITE-001: 試合のあいだのリングアウトだけ覚える（結果の画面のあいだの手合わせは数えない）
		onRingout = function(attacker, victim, gesture, special)
			lastRingoutAt = os.clock() -- P2-CHEER-001
			-- P2-TRIAL-001: 練習の子がコーチをリングアウトさせた。えらんでいるチャレンジの条件を見る（サーバーが覚えた当たりだけで決める）
			local tt = train
			if tt and TL and TL.ENABLED and practiceMode and phase == "running" and attacker == tt.player and CoachDummy.isCoach(victim) then
				local class = typeof(gesture) == "string" and CombatMotionConfig.CLASS_OF[gesture] or nil
				local ok = false
				if tt.trial == "kick" then
					ok = special == nil and class ~= nil and class ~= "jab" and not tt.used.punch and not tt.used.special
				elseif tt.trial == "punch" then
					ok = special == nil and class == "jab" and not tt.used.kick and not tt.used.special
				elseif tt.trial == "special" then
					ok = special ~= nil
				elseif tt.trial == "jump" then
					ok = tt.move == "jump"
				end
				tt.used = {}
				if ok and not tt.cleared[tt.trial] then
					tt.cleared[tt.trial] = true -- 1 回の練習で同じ「クリア」は 1 回だけ出す
					notice(attacker, TL.TEXT.clear)
					PlayerData.addTrial(attacker, tt.trial)
					sendTrain(attacker, true)
				end
			elseif tt and CoachDummy.isCoach(victim) then
				tt.used = {}
			end
			if phase == "running" and typeof(gesture) == "string" then
				finisher = { attacker = attacker, victim = victim, gesture = gesture }
			end
		end,
		-- SPAR-KEEP-001: スパーの子は、リングアウトしてもストックがあればモンコンを着けたまま（決まった文を返す。ほかは nil で今までどおり外す）
		keepReady = function(victim)
			if spar and spar.token == runToken and spar.player == victim and phase == "running" then
				return SP.TEXT.ringout_keep
			end
			return nil
		end,
		-- P2-SPAR-001: スパーで負けたときは観戦席の案内を出さない
		eliminatedText = function(victim)
			if spar and spar.player == victim and phase == "running" then
				return ""
			end
			return nil
		end,
		onEliminated = function(victim)
			-- P2-SPAR-001: スパーで自分のストックが 0 → 「おしい！」で結果へ（観戦席へは行かない）
			if spar and spar.player == victim and phase == "running" then
				spar.outcome = "lose"
				task.defer(finish, runToken)
				return nil
			end
			if phase ~= "running" or CoachDummy.isCoach(victim) then
				if CoachDummy.isCoach(victim) then
					SmashCombatService.resetFighter(victim) -- コーチは何度でも立ち直る（ストックはなくならない）
				elseif phase == "result" then
					-- 結果の画面のあいだ（「もういちど」を押した人どうし）は試合ではない。観戦席の案内を出さず、ストックを戻す
					-- （stats は生の表。SmashCombatService は、戻ったストックを見て通常のリングアウトのお知らせを出す）
					SmashCombatService.stats(victim).stocks = Config.SMASH.COMBAT.STOCKS
				end
				return nil
			end
			eliminated[victim.UserId] = true -- お知らせ（ぜんぶ ふっとんだ・かんせんせきで みていてね）は SmashCombatService が出す
			-- P2-CHEER-001: 観戦になったことを本人のクライアントへすぐ知らせる（おうえんボタンを出すため。SmashState を送り直す）
			task.defer(FightReadyService.refresh)
			local seat = Arena.spectatorPosition()
			if seat then
				return seat + Vector3.new(0, 4, 0)
			end
			return nil
		end,
	})
	Remotes.Rematch.OnServerEvent:Connect(onRematch)
	-- P2-CHEER-001: おうえん（値は受け取らない）。連打は INTERVAL 秒に 1 回。リングアウトの直後は、ふやさない
	Remotes.Cheer.OnServerEvent:Connect(function(player)
		local now = os.clock()
		if lastCheer[player] and now - lastCheer[player] < CH.INTERVAL then
			return
		end
		if not canCheer(player) then
			return
		end
		lastCheer[player] = now
		if now - lastRingoutAt < CH.QUIET_AFTER_RINGOUT then
			return
		end
		local level = math.min(CH.MAX, cheerLevel(now) + 1)
		cheer.level, cheer.at = level, now
		sendCheer(level)
	end)
	-- P2-TRAIN-001: れんしゅうの設定を 1 つ進める。練習の本人だけ・練習が動いているときだけ。値はサーバーの表で決める
	-- P2-TOURNEY-001: 「大会」ボタン。対戦が動いていないとき（待っている・結果の画面・1 人の練習）だけ。値は受けない
	Remotes.Tourney.OnServerEvent:Connect(function(player)
		if not TO.ENABLED then
			return
		end
		local now = os.clock()
		if lastTourney[player] and now - lastTourney[player] < TO.PRESS_INTERVAL then
			return
		end
		lastTourney[player] = now
		if tourney or not (phase == "idle" or phase == "result" or (phase == "running" and practiceMode)) then
			return
		end
		if #Players:GetPlayers() < TO.MIN_PLAYERS or not nearRing(player, TO.RANGE) then
			return
		end
		tourney = { round = 0, wins = {}, played = {} }
		tourneyToken += 1
		local tok = tourneyToken
		for _, p in ipairs(Players:GetPlayers()) do
			removeMedal(p.Character) -- 前の大会のメダルは外す
			if nearRing(p, TO.RANGE) then
				notice(p, string.format(TO.TEXT.start, TO.ROUNDS))
			end
		end
		FightReadyService.refresh()
		task.delay(TO.START_WAIT, function()
			if tok == tourneyToken and tourney and tourney.round == 0 then
				tourney = nil
				tourneyToken += 1
				for _, p in ipairs(Players:GetPlayers()) do
					if nearRing(p, TO.RANGE) then
						notice(p, TO.TEXT.canceled)
					end
				end
				FightReadyService.refresh()
			end
		end)
	end)

	-- BRUSH-COACH-001: 板のボタンを「回す」から「えらぶ」に変えた。"sparGo"（value = 強さの id）は、その強さですぐスパーを始める。
	-- "trialSet"（value = TL.LIST の id）は、そのチャレンジにする。value は表にある id だけ受ける（それ以外は何もしない）。
	-- 前の "spar" / "sparStart" / "trial"（回す）も、そのまま受ける（古いクライアントのため）
	Remotes.TrainSet.OnServerEvent:Connect(function(player, key, value)
		if
			not TR.ENABLED
			or (
				key ~= "move"
				and key ~= "gauge"
				and key ~= "trial"
				and key ~= "spar"
				and key ~= "sparStart"
				and key ~= "sparGo"
				and key ~= "trialSet"
			)
		then
			return
		end
		if key == "sparGo" and not (SP and SP.ENABLED and typeof(value) == "string" and SP.LEVEL[value] and table.find(SP.LEVELS, value)) then
			return
		end
		if key == "trialSet" and not (TL and TL.ENABLED and typeof(value) == "string" and table.find(TL.LIST, value)) then
			return
		end
		local t = train
		if not t or t.player ~= player or phase ~= "running" or not practiceMode or not coach then
			return
		end
		local now = os.clock()
		if lastTrainSet[player] and now - lastTrainSet[player] < TR.SET_INTERVAL then
			return
		end
		lastTrainSet[player] = now
		-- P2-SPAR-001: スパーの強さをえらぶ（なし → やさしい → ふつう → つよい）・はじめる。スパー中は、ほかの設定を受けない
		if key == "spar" or key == "sparStart" or key == "sparGo" then
			if not (SP and SP.ENABLED) or spar then
				return
			end
			if key == "sparGo" then
				sparChoice[player] = value -- 上で表にある強さだけにしぼった
				pendingSpar = { level = value, player = player }
				SmashMatchService._start(true) -- 「スパーを始める」と同じ道（180 秒も成績もはじめから）
				return
			end
			if key == "spar" then
				local list = { "none" }
				for _, id in ipairs(SP.LEVELS) do
					table.insert(list, id)
				end
				local current = sparChoice[player] or "none"
				sparChoice[player] = list[((table.find(list, current) or 0) % #list) + 1]
				sendTrain(player, true)
				return
			end
			local level = sparChoice[player]
			if level and level ~= "none" and SP.LEVEL[level] then
				pendingSpar = { level = level, player = player }
				SmashMatchService._start(true) -- 180 秒も成績もはじめから。コーチが出直してスパーになる
			end
			return
		end
		if spar then
			return
		end
		-- P2-TRIAL-001: チャレンジを 1 つ進める。「とぶコーチ」になったらコーチの動きもジャンプにする
		if key == "trial" or key == "trialSet" then
			if not (TL and TL.ENABLED) then
				return
			end
			local list = TL.LIST
			if key == "trialSet" then
				t.trial = value -- 上で TL.LIST にある id だけにしぼった
			else
				t.trial = list[((table.find(list, t.trial) or 0) % #list) + 1]
			end
			-- 当てた記録（used）は消さない。コーチがリングアウトするまで持つ（目標を一周させて、まざった技の記録を消せないように。Codex PR #91 P2）
			if t.trial == "jump" then
				t.move = "jump"
			end
			local goal = TL.TEXT.goal[t.trial]
			if goal then
				notice(player, goal)
			end
			sendTrain(player, true)
			return
		end
		local list = key == "move" and TR.MOVES or TR.GAUGES
		local current = key == "move" and t.move or t.gauge
		local nextValue = list[((table.find(list, current) or 0) % #list) + 1]
		if key == "move" then
			t.move = nextValue
		else
			t.gauge = nextValue
			SmashCombatService.setCoachGauge(coach, nextValue)
		end
		sendTrain(player, true)
	end)
	-- P2-WAZA-001: コーチのお題。練習のあいだに、お題の技をコーチに当てたら「クリア」と知らせる（1 回だけ）
	-- P2-COMBO-001: コンビを数えてよいか。試合・練習が動いていて、その子が出ている人のときだけ
	-- （結果の画面で「もういちど」をえらんだ子どうしの打ち合いは数えない。Codex PR #55 P2）
	SmashCombatService.canCountComboHook = function(attacker)
		return phase == "running" and participants[attacker] == true
	end
	-- P2-GOODPOINT-001: この試合の今月の技（試合の始まりに決めた値。「今月の技が当たった」の印に使う）
	SmashCombatService.monthlyMoveHook = function()
		return MonthlyMoveService.current()
	end
	-- P2-TRIAL-001: 練習の子がコーチに当てた技の区分を覚える（コーチがリングアウトするまで。「キックだけ」「パンチだけ」の判定）。
	-- 必殺技の発もふくめて数える（必殺技を 1 回でも当てたら「だけ」にはならない。Codex PR #91 P2）
	SmashCombatService.onAnyHitHook = function(attacker, victim, gesture, isSpecial)
		-- P2-SPAR-001: スパーの子がコーチに当てた技（同じ技 2 回でコーチがガード）
		local sp = spar
		if sp and sp.brain and attacker == sp.player and CoachDummy.isCoach(victim) and not isSpecial then
			sp.brain.noteHit(gesture)
		end
		local tt = train
		if tt and practiceMode and phase == "running" and attacker == tt.player and CoachDummy.isCoach(victim) then
			local class = CombatMotionConfig.CLASS_OF[gesture]
			if isSpecial then
				tt.used.special = true
			elseif class == "jab" then
				tt.used.punch = true
			elseif class then
				tt.used.kick = true
			end
		end
	end
	SmashCombatService.onHitHook = function(attacker, victim, gesture)
		local c = challenge
		if c and not c.done and phase == "running" and practiceMode and attacker == c.player and gesture == c.gesture and CoachDummy.isCoach(victim) then
			c.done = true
			notice(attacker, string.format(T.challenge_clear, CombatMotionConfig.NAMES[gesture] or gesture))
			-- P2-MONTHLY-001: 今月の技のお題をクリアしたら、少しあとに次のお題（まだ当てたことのない技）。ごほうびは無い
			if c.monthly then
				local token = c.token
				task.delay(M.CHALLENGE_DELAY, function()
					if challenge == c then
						SmashMatchService._issueChallenge(token, attacker, false)
					end
				end)
			end
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		joinedAt[player] = nil -- ANCHOR-P-001
		participants[player] = nil -- eliminated は userId のまま残す（入り直しても観戦。試合が終わると消える）
		rematchEligible[player], rematchDeclined[player], lastRematch[player] = nil, nil, nil
		lastTrainSet[player] = nil -- P2-TRAIN-001
		lastCheer[player] = nil -- P2-CHEER-001
		lastTourney[player] = nil -- P2-TOURNEY-001
		if tourney then
			tourney.played[player], tourney.wins[player] = nil, nil
		end
		task.defer(checkRematch) -- 残った人が全員「もういちど」なら、すぐ次へ
		abortIfEmpty()
		task.defer(FightReadyService.refresh)
		task.defer(checkAbandoned)
	end)
end

-- 確認用（Studio の確認・テスト）
SmashMatchService._joinGate = joinGate
SmashMatchService._eliminated = function() return eliminated end
SmashMatchService._onRematch = onRematch
SmashMatchService._rematchRound = function() return rematchRound end
SmashMatchService._checkAbandoned = checkAbandoned

return SmashMatchService
