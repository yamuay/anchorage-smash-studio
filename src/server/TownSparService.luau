-- TOWN-SPAR-001: 福岡の街でコーチとスパー（オーナー 2026-12-03「コーチがスパーリング相手してくれるのは、街並みに出ても相手してもらえるようにして」・
-- 設計 版2 docs/proposals/BATTLE_FUN_1to3_2026-12-03.md 3-3。「全部OK、1→2→3の順に作る」で承認）。
-- 街のモンコンを着けている子が「コーチをよぶ」→ 強さをえらんで「よぶ」。コーチが空からとんできて、手をふって 1 秒待ってから始まる。
-- ・その子とコーチの 2 人だけが当たる（SmashCombatService.setTownPair）。コーチの体は人とぶつからない（当たりの組 TownSparCoach）。
-- ・コーチの動きはジムと同じ SparCoach（合図・すき・ガード）。1 発のダメージ・ふっとび・届く距離などは §8-SMASH の凍結値のまま。
-- ・リングアウトはないので、強くふっとばした回数（街の戦いと同じ強さの決まり）で決める。OUTS 回で勝ち／負け。砂時計 DURATION 秒（水・コートでは止まる）。
-- ・負けてもモンコンは外さない。クリアはジムと同じ記録（PlayerData.addSpar・どこでクリアしても同じ強さの ✓）。
-- ・コーチが帰る（結果なし）: 「おわる」・モンコンを外した・街を出た・たおれた／いなくなった・水やコートに AWAY_LEAVE 秒。
-- クライアントから来るのは TownSpar の "call"（強さの id）・"stop"・"again" だけ。だれと戦うか・場所・当たり・回数・勝ち負け・空きはサーバーが決める。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local PhysicsService = game:GetService("PhysicsService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)

local SmashCombatService = require(script.Parent.SmashCombatService)
local StreetFightService = require(script.Parent.StreetFightService)
local CoachDummy = require(script.Parent.CoachDummy)
local SparCoach = require(script.Parent.SparCoach)
local PlayerData = require(script.Parent.PlayerData)
local RankService = require(script.Parent.RankService) -- RETAIN-RANK-001（ドカーン・ランクのパワー）
local FukuokaTown = require(script.Parent.FukuokaTown)
local TownDistricts = require(script.Parent.TownDistricts)
local GoodPointBook = require(Shared.GoodPointBook) -- P2-GOODPOINT-001

local SP = Config.SPAR
local TS = SP and SP.TOWN
local C = Config.SMASH.COMBAT
local ST = Config.FUKUOKA_TOWN.STREET

local COACH_GROUP = "TownSparCoach"
local BODY_GROUP = "PlayerBodies"
-- TOWN-REAL1X-003（Codex PR #343 P2）: 実寸の街で、街を歩く体どうしがすりぬける組（SizeService.setWalker が入れる）。実寸の街でなければ nil
local SIZE = (require(Shared.TownScale) :: any).SIZE
local WALKER_GROUP = SIZE and SIZE.COLLISION_GROUP

local TownSparService = {}

local spars = {} -- [player] = { token, level, coach, model, brain, kidOuts, coachOuts, left, endsAt?, awayFor, warned, phase, district }
local lastLevel = {} -- [player] = 前にえらんだ強さ
local lastRequest = {} -- [player] = os.clock()
local recallAt = {} -- [player] = この時刻まではよび直せない
local reserved = 0 -- 来ている・来るとちゅう・帰るとちゅうのコーチの数
local tokenSeq = 0
local goodRecent = {} -- [player] = { id, id }（街のスパーの「よかった1つ」のさっきまでの 2 回・保存しない）

local function notice(player, text)
	if typeof(player) == "Instance" and player.Parent then
		Remotes.Ui:FireClient(player, "notice", text)
	end
end

local function rootOf(player)
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function inTown(player)
	local hrp = rootOf(player)
	return hrp ~= nil and Arena.inTown(hrp.Position)
end

-- 水の中。コーチは近くで待ち、砂時計も止まる
local function away(player)
	local hrp = rootOf(player)
	if not hrp then
		return true
	end
	return FukuokaTown.inWater(hrp.Position)
end

local function isLevel(id)
	return typeof(id) == "string" and SP.LEVEL[id] ~= nil and table.find(SP.LEVELS, id) ~= nil
end

local function sendState(player, done)
	if typeof(player) ~= "Instance" or not player.Parent then
		return
	end
	local s = spars[player]
	Remotes.TownSpar:FireClient(player, "state", {
		running = s ~= nil and s.phase == "fight",
		coming = s ~= nil and (s.phase == "arrive" or s.phase == "again"),
		paused = s ~= nil and s.paused == true,
		left = s and math.max(0, math.ceil(s.left)) or nil,
		kidLeft = s and (TS.OUTS - s.kidOuts) or nil,
		coachLeft = s and (TS.OUTS - s.coachOuts) or nil,
		level = s and s.level or lastLevel[player],
		cleared = PlayerData.spars(player),
		done = done, -- { outcome, text }（結果の板・本人だけ）
	})
end

-- 体の当たりの組（コーチの体は、だれの体ともぶつからない。地面・建物とはぶつかる）
local function setGroup(model, group)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end
end

local function puff(position)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = CFrame.new(position)
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	e.Transparency = NumberSequence.new(0.2, 1)
	e.Size = NumberSequence.new(2, 5)
	e.Lifetime = NumberRange.new(0.6, 1)
	e.Speed = NumberRange.new(3, 6)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = p
	p.Parent = Workspace
	e:Emit(24)
	task.delay(1.5, function()
		p:Destroy()
	end)
end

-- コーチの頭の上のふきだし（短い固定の言葉）
local function say(model, text, seconds)
	local head = model and model:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("SparSay")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "SparSay"
	gui.Adornee = head
	gui.Size = UDim2.fromOffset(150, 40)
	gui.StudsOffset = Vector3.new(0, 5.6, 0)
	gui.MaxDistance = 80
	gui.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	label.Text = text
	label.TextColor3 = Color3.fromRGB(30, 40, 70)
	label.Font = Enum.Font.SourceSansBold
	label.TextScaled = true
	label.Parent = gui
	Instance.new("UICorner", label).CornerRadius = UDim.new(0, 12)
	gui.Parent = head
	task.delay(seconds, function()
		if gui.Parent then
			gui:Destroy()
		end
	end)
end

-- 子の前の、立てる場所（下へ光を当てて、地面か屋根の上）
local function spotNear(player, dist)
	local hrp = rootOf(player)
	if not hrp then
		return nil
	end
	local look = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.zAxis
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { player.Character }
	local s = spars[player]
	if s and s.model then
		table.insert(ignore, s.model)
	end
	params.FilterDescendantsInstances = ignore
	for _, d in ipairs({ dist, dist * 0.5, 2.5 }) do
		local base = hrp.Position + look * d
		local hit = Workspace:Raycast(base + Vector3.new(0, 12, 0), Vector3.new(0, -30, 0), params)
		if hit and hit.Position.Y <= hrp.Position.Y + 6 then
			return hit.Position
		end
	end
	return hrp.Position
end

-- 1 つの片づけ。leave = true ならコーチは手をふって上へとんで消える（帰るとちゅうも空きを使う）
local function finish(player, reason, done)
	local s = spars[player]
	if not s then
		return
	end
	spars[player] = nil
	s.token = nil -- 古い頭・見張りを止める
	SmashCombatService.clearTownPair(player)
	if player.Parent and StreetFightService.isActive(player) then
		StreetFightService.resetOuts(player) -- 本当の回数も 0 に（表示だけ 3 にもどして、あと 1 回で外れることがないように）
		-- TOWN-REAL1X-002: 表示（のこり ●○ か、実寸の街の HP）は resetOuts が送る（前の説明: 街のモンコンは着けたまま。ゲージとのこりは、はじめから）
	end
	recallAt[player] = os.clock() + TS.RECALL_WAIT
	if reason == "bye" then
		notice(player, TS.TEXT.bye)
	end
	sendState(player, done)
	local coach, model = s.coach, s.model
	task.spawn(function()
		if model and model.Parent then
			say(model, TS.TEXT.bye, 1.2)
			task.wait(1)
			local root = model:FindFirstChild("HumanoidRootPart")
			if root and model.Parent then
				for _, d in ipairs(model:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Anchored = true
					end
				end
				-- 上へとんで消える（モデルごと動かす）
				local start = model:GetPivot()
				local t0 = os.clock()
				while model.Parent and os.clock() - t0 < 1.2 do
					local a = (os.clock() - t0) / 1.2
					model:PivotTo(start + Vector3.new(0, 40 * a * a, 0))
					task.wait()
				end
			end
			if model.Parent then
				model:Destroy()
			end
		end
		if coach then
			SmashCombatService.forget(coach)
		end
		-- 枠を返すのは、コーチの形ができていたときだけ（できる前に終わったときは、call() のたしかめが返す）
		if model then
			reserved = math.max(0, reserved - 1)
		end
	end)
end

local function outcomeText(s, outcome)
	if outcome == "win" then
		if s.district then
			return string.format(TS.TEXT.win_at, s.district)
		end
		return TS.TEXT.win
	end
	return SP.TEXT[outcome] or SP.TEXT.draw
end

local function decide(player, outcome)
	local s = spars[player]
	if not s or s.phase ~= "fight" then
		return
	end
	s.phase = "done"
	local hrp = rootOf(player)
	local district = hrp and TownDistricts.at(hrp.Position)
	s.district = district and district.name or nil
	local text = outcomeText(s, outcome)
	notice(player, text)
	if outcome == "win" then
		PlayerData.addSpar(player, s.level)
		RankService.event(player, "sparWin") -- RETAIN-RANK-001
	end
	-- P2-GOODPOINT-001: コーチの「よかった1つ」（このスパーで数えた事実の印から 1 つ・id だけ送る）
	local goodPoint = nil
	local GP = Config.GOODPOINT
	if GP and GP.ENABLED then
		local flags = SmashCombatService.townGood(player)
		flags.both = flags.punch == true and flags.kick == true
		local recent = goodRecent[player] or {}
		goodPoint = GoodPointBook.pick(flags, recent)
		table.insert(recent, 1, goodPoint)
		while #recent > 2 do
			table.remove(recent)
		end
		goodRecent[player] = recent
	end
	-- 結果の板（本人だけ）。コーチはその場に残り、「もういちど」か「おわる」を待つ（AWAY_LEAVE 秒で帰る）
	s.brainStop = true
	s.doneAt = os.clock()
	sendState(player, { outcome = outcome, text = text, goodPoint = goodPoint })
end

-- コーチが強くふっとばされた・子が強くふっとばされた（SmashCombatService から。組の 2 人だけ）
local function onLaunch(victim, power)
	if power < C.KB.smashKick * C.KB_SCALE_TOWN * ST.LAUNCH_POWER_RATIO then
		return
	end
	for player, s in pairs(spars) do
		if s.phase == "fight" then
			if victim == player then
				s.kidOuts += 1
				SmashCombatService.setStreetStats(player, nil, math.max(0, TS.OUTS - s.kidOuts))
				if s.kidOuts >= TS.OUTS then
					decide(player, "lose")
				else
					sendState(player)
				end
				return
			elseif victim == s.coach then
				s.coachOuts += 1
				if s.coachOuts >= TS.OUTS then
					decide(player, "win")
				else
					sendState(player)
				end
				return
			end
		end
	end
end

local function onHit(attacker, victim, gesture)
	local s = spars[attacker]
	if s and s.coach == victim and s.brain and s.phase == "fight" then
		s.brain.noteHit(gesture)
	end
end

-- コーチを子のそばに出し直す（白いけむり・手をふって 1 秒待つ＝不意打ちにしない）
local function reappear(player, s)
	local spot = spotNear(player, TS.LAND_DIST * 0.6)
	local model = s.model
	if not (spot and model and model.Parent) then
		return
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if root then
		puff(root.Position)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	model:PivotTo(CFrame.new(spot + Vector3.new(0, 3.2, 0)))
	puff(spot + Vector3.new(0, 2, 0))
	say(model, TS.TEXT.hello, TS.HELLO)
	if s.brain then
		s.brain.hold(TS.HELLO)
	end
	s.stuckFor = 0
end

-- コーチの頭（ジムと同じ SparCoach）を動かし始める
local function startFight(player, s, token)
	s.phase = "fight"
	s.left = TS.DURATION
	s.kidOuts, s.coachOuts = 0, 0
	s.warned = false
	s.brainStop = false
	SmashCombatService.setTownPair(player, s.coach)
	SmashCombatService.setStreetStats(player, 0, TS.OUTS, TS.OUTS)
	s.brain = SparCoach.start({
		coach = s.coach,
		level = s.level,
		ready = TS.HELLO,
		target = function()
			return player
		end,
		alive = function()
			return spars[player] == s and s.token == token and not s.brainStop
		end,
		home = nil,
		canFight = function()
			return not s.paused
		end,
	})
	say(s.model, TS.TEXT.hello, TS.HELLO)
	sendState(player)
end

-- 見張り（0.5 秒ごと）: 砂時計・水とコート・遠くへはなれた・動けない・帰る条件
local STEP = 0.5
local function watch(player, s, token)
	while spars[player] == s and s.token == token do
		task.wait(STEP)
		if spars[player] ~= s or s.token ~= token then
			break
		end
		-- 帰る条件（結果なし）
		if player.Parent ~= Players or not StreetFightService.isActive(player) or not inTown(player) then
			finish(player, "gone")
			break
		end
		local char = player.Character
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			finish(player, "gone")
			break
		end
		local model = s.model
		local croot = model and model:FindFirstChild("HumanoidRootPart")
		local chum = model and model:FindFirstChildOfClass("Humanoid")
		if not (croot and chum and model.Parent) then
			finish(player, "gone")
			break
		end
		local isAway = away(player)
		if isAway then
			s.awayFor += STEP
		else
			s.awayFor = 0
		end
		if s.awayFor >= TS.AWAY_LEAVE then
			finish(player, "bye")
			break
		end
		if s.phase == "done" then
			if s.doneAt and os.clock() - s.doneAt > TS.AWAY_LEAVE then
				finish(player, nil) -- 結果の板のまま待っても押されない
				break
			end
		elseif s.phase == "fight" then
			if isAway ~= (s.paused == true) then
				s.paused = isAway
				sendState(player)
			end
			if not isAway then
				s.left -= STEP
				if not s.warned and s.left <= TS.WARN_AT then
					s.warned = true
					notice(player, TS.TEXT.warn)
				end
				if s.left <= 0 then
					local outcome = s.coachOuts > s.kidOuts and "win" or (s.coachOuts < s.kidOuts and "lose" or "draw")
					decide(player, outcome)
					continue
				end
				-- 遠くへはなれた・動けない（ふっとんでいる最中は数えない）
				local hrp = rootOf(player)
				if hrp and not chum.PlatformStand then
					local d = Vector3.new(hrp.Position.X - croot.Position.X, 0, hrp.Position.Z - croot.Position.Z).Magnitude
					local moved = s.lastPos and (croot.Position - s.lastPos).Magnitude or 99
					local dy = math.abs(hrp.Position.Y - croot.Position.Y)
					if d > TS.REAPPEAR_DIST then
						reappear(player, s)
					elseif dy > C.VERTICAL then
						-- 屋根の上など、上下にはなれて技がとどかない（Codex #235 P2）。3 秒で出直す
						s.stuckFor += STEP
						if s.stuckFor >= TS.STUCK_SECONDS then
							reappear(player, s)
						end
					elseif d > C.REACH.jab + 2 and moved < 0.4 then
						s.stuckFor += STEP
						if s.stuckFor >= TS.STUCK_SECONDS then
							reappear(player, s)
						end
					else
						s.stuckFor = 0
					end
				end
			end
		end
		s.lastPos = croot.Position
	end
end

-- コーチをよぶ（空からとんでくる → 着地 → 手をふって開始）
local function call(player, level)
	if not (TS and TS.ENABLED and SP.ENABLED) then
		return
	end
	if spars[player] or not StreetFightService.isActive(player) or not inTown(player) or away(player) then
		return
	end
	if SmashCombatService.townPartner(player) ~= nil then
		return -- TOWN-GODS-001: 街の神さまと勝負しているあいだは、コーチをよばない（相手は 1 人だけ）
	end
	if (recallAt[player] or 0) > os.clock() then
		notice(player, TS.TEXT.wait)
		return
	end
	if reserved >= TS.MAX_COACHES then
		notice(player, TS.TEXT.busy)
		return
	end
	-- 枠を先に取る（コーチの形を読みこむあいだに、ほかの子が同時によんでも数をこえない）
	reserved += 1
	tokenSeq += 1
	local token = tokenSeq
	local s = { token = token, level = level, phase = "arrive", kidOuts = 0, coachOuts = 0, left = TS.DURATION, awayFor = 0, stuckFor = 0 }
	spars[player] = s
	lastLevel[player] = level
	sendState(player)
	local spot = spotNear(player, TS.LAND_DIST) or Vector3.zero
	local fighter, model = CoachDummy.create(spot + Vector3.new(0, TS.DROP_HEIGHT, 0), Workspace) -- 読みこむあいだ待つことがある
	-- 読みこんだあとに、もう一度たしかめる
	if spars[player] ~= s or s.token ~= token or not StreetFightService.isActive(player) or not inTown(player) or SmashCombatService.townPartner(player) ~= nil then
		model:Destroy()
		if spars[player] == s then
			spars[player] = nil
			sendState(player)
		end
		reserved = math.max(0, reserved - 1)
		return
	end
	model.Name = "TownSparCoach"
	setGroup(model, COACH_GROUP)
	s.coach, s.model = fighter, model
	SmashCombatService.resetFighter(fighter)
	task.spawn(watch, player, s, token)
	-- 着地を待つ（最大 3 秒）
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local t0 = os.clock()
	while os.clock() - t0 < 3 and humanoid and humanoid.FloorMaterial == Enum.Material.Air and spars[player] == s do
		task.wait(0.1)
	end
	if spars[player] ~= s or s.token ~= token then
		return
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if root then
		puff(root.Position - Vector3.new(0, 2.5, 0))
	end
	startFight(player, s, token)
end

local function again(player)
	local s = spars[player]
	if not s or s.phase ~= "done" then
		return
	end
	s.phase = "again"
	s.doneAt = nil
	tokenSeq += 1
	local token = tokenSeq
	s.token = token
	-- 新しい見張り（古い見張りは token が変わったので止まる）
	task.spawn(watch, player, s, token)
	sendState(player)
	task.delay(TS.AGAIN_DELAY, function()
		if spars[player] == s and s.token == token and s.phase == "again" then
			SmashCombatService.forget(s.coach)
			SmashCombatService.resetFighter(s.coach)
			startFight(player, s, token)
		end
	end)
end

local function onRequest(player, intent, level)
	-- CUT-TOWNSPAR-001: 街でガネーシャをよぶ機能は取りやめ（Config.SPAR.TOWN.ENABLED = false）。切ってあるあいだは、何が来ても何もしない
	if not (TS and TS.ENABLED and SP and SP.ENABLED) then
		return
	end
	local now = os.clock()
	if lastRequest[player] and now - lastRequest[player] < TS.REQUEST_INTERVAL then
		return
	end
	lastRequest[player] = now
	if intent == "call" then
		if isLevel(level) then
			call(player, level)
		end
	elseif intent == "stop" then
		finish(player, nil)
	elseif intent == "again" then
		again(player)
	elseif intent == "sync" then
		sendState(player)
	end
end

local function bodyGroup(char)
	setGroup(char, BODY_GROUP)
	char.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			-- TOWN-REAL1X-003（Codex PR #343 P2）: 街を歩いている体（HumanoidRootPart が TownWalkers）に、あとから足された部品
			-- （街で着けたモンコン・おそく読みこまれた髪など）は、PlayerBodies ではなく TownWalkers に入れる。
			-- PlayerBodies に入れると、次の見回り（StreetFightService）までの間、ほかの子の体とぶつかる
			local root = char:FindFirstChild("HumanoidRootPart")
			if WALKER_GROUP and root and root:IsA("BasePart") and root.CollisionGroup == WALKER_GROUP then
				d.CollisionGroup = WALKER_GROUP
			else
				d.CollisionGroup = BODY_GROUP
			end
		end
	end)
end

function TownSparService.isSparring(player)
	return spars[player] ~= nil
end

function TownSparService.init()
	-- CUT-TOWNSPAR-001（オーナー 2026-12-23「ガネーシャをよぶの機能はなくしてしまってよいです」）: 「よぶ」を切っても（TS.ENABLED = false）、
	-- 下の当たりの組（TownSparCoach・PlayerBodies）は作る。街の神さま・ナカマル・大はにわ・SizeService・TownSolidify が同じ組を使っていて、
	-- ここで作らないと、神さまの体が子の体とぶつかるようになる。よぶ・おわる・もう一度は onRequest と call() が止める
	if not (Config.FUKUOKA_TOWN.ENABLED and ST.ENABLED) then
		return
	end
	local ok, err = pcall(function()
		PhysicsService:RegisterCollisionGroup(COACH_GROUP)
		PhysicsService:RegisterCollisionGroup(BODY_GROUP)
		PhysicsService:CollisionGroupSetCollidable(COACH_GROUP, BODY_GROUP, false)
		PhysicsService:CollisionGroupSetCollidable(COACH_GROUP, COACH_GROUP, false)
	end)
	if not ok then
		warn("[TownSparService] 当たりの組を作れない: " .. tostring(err))
	end
	SmashCombatService.setTownHooks(onLaunch, onHit)
	Remotes.TownSpar.OnServerEvent:Connect(function(player, intent, level)
		if typeof(intent) ~= "string" then
			return
		end
		onRequest(player, intent, level)
	end)
	local function watchPlayer(player)
		if player.Character then
			bodyGroup(player.Character)
		end
		player.CharacterAdded:Connect(bodyGroup)
	end
	for _, player in ipairs(Players:GetPlayers()) do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(player)
		finish(player, "gone")
		lastLevel[player], lastRequest[player], recallAt[player], goodRecent[player] = nil, nil, nil, nil
	end)
end

return TownSparService
