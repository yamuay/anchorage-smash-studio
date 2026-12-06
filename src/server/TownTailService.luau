-- TOWN-TAIL-001: 街のしっぽ取り（docs/proposals/NEXT_PHASE_KIDS_TRENDS_2026-12-05.md）。
-- 広場の台（TownTail）の「しっぽ取り」を押した子だけが入る。こしにしっぽ（布の帯）が付き、相手のうしろ半分から近づくと自動で取れる。
-- ・取られても REGROW 秒で生えかわる（退場なし）。取ったあと GRAB_COOLDOWN 秒は次を取れない。
-- ・取ったしっぽは、広場のかごにその回だけたまる（かごの上の数・入っている子の画面）。砂時計 DURATION 秒で「おしまい！」。
--   2 人以上の回は「みんなで ○本」だけ（1 人ずつの数は出さない）。1 人の回は自分の数。順位・名前・保存なし。
-- ・ねらいうちを防ぐ: 同じ相手から続けて取れない（SAME_TARGET_WAIT）・取った子のしっぽは少しのあいだ長くなって取られやすい・
--   生えかわってすぐは取られない。壁ごし・広さの外・水の中では取れない。コーチが取るのは「追う」番だけ。
-- ・1 人のときはコーチが空からとんで来て相手になる（追う／にげるを交代・子より少しおそい）。2 人目が入ったらコーチは帰る。
-- ・台から RADIUS の中だけ。モンコン（街・ジム）を着けた・街を出た・たおれた・外に OUT_LEAVE 秒 → ぬける。
-- クライアントから来るのは TownTail の "leave"・"again"・"sync" だけ（入るのは台の ProximityPrompt をサーバーが受ける）。
-- だれが入っているか・しっぽがあるか・取れたか（2 人の場所と向き）・数・砂時計はサーバーが決める。
-- 技は当たらない（モンコンを着けていない子は、もともと打てない・打たれない）。試合（§8-SMASH）には関係しない。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local PhysicsService = game:GetService("PhysicsService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)

local CoachDummy = require(script.Parent.CoachDummy)
local FukuokaTown = require(script.Parent.FukuokaTown)
local TownTail = require(script.Parent.TownTail)
local TownSparService = require(script.Parent.TownSparService)

local T = Config.TOWN_TAIL
local CO = T and T.COACH
local COACH_GROUP = "TownSparCoach" -- 街のスパーと同じ組（人の体とぶつからない）。組が無ければ Default のまま

local TownTailService = {}

-- 入っている子。[player] = { count, hasTail, regrowAt, grabReadyAt, safeUntil, outFor, warned, slot }
local members = {}
local memberCount = 0
local round = nil -- { endsAt, total, token, peak }（peak = この回に同時にいた子の一番多い数）
local lastResult = {} -- [player] = os.clock()（「もう一度」を押せるのは、結果が出てから AGAIN_WINDOW 秒）
local lastRequest = {}
local coach = nil -- { model, humanoid, root, hasTail, regrowAt, grabReadyAt, mode, modeUntil, holdUntil, stuckFor, lastPos, token }
local tokenSeq = 0
local center = nil :: Vector3?

local function notice(player, text)
	if typeof(player) == "Instance" and player.Parent then
		Remotes.Ui:FireClient(player, "notice", text)
	end
end

local function rootOf(player)
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function aliveRoot(player)
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return char:FindFirstChild("HumanoidRootPart")
end

local function hasMongkol(player)
	return player:GetAttribute("StreetReady") == true or player:GetAttribute("FightReady") == true
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

-- 足の高さ（体の中心ではなく）。コーチ（足が短い）と子では、同じ床に立っても体の中心の高さが約 2.2 ちがうので、
-- 高さの差は足どうしでくらべる（Studio 確認 2026-12-05: 中心でくらべると、子が少し高い所にいるだけで取れない・コーチがはねつづける）
local function footY(root)
	local humanoid = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	local hip = humanoid and humanoid.HipHeight or 0
	return root.Position.Y - root.Size.Y / 2 - hip
end

local function inZone(pos, margin)
	return center ~= nil and flat(pos - center).Magnitude <= T.RADIUS - (margin or 0)
end

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

-- ---- しっぽ（こしの後ろの布の帯・見た目だけ） ------------------------------------------------------------

local function removeTail(character)
	local old = character and character:FindFirstChild("TownTail")
	if old then
		old:Destroy()
	end
end

local function attachTail(character, color, long)
	if not character then
		return
	end
	removeTail(character)
	local hip = character:FindFirstChild("LowerTorso") or character:FindFirstChild("Torso") or character:FindFirstChild("HumanoidRootPart")
	if not hip then
		return
	end
	local model = Instance.new("Model")
	model.Name = "TownTail"
	local function piece(name, size, offset)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.Fabric
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.Massless = true
		p.CastShadow = false
		p.CFrame = hip.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hip
		weld.Part1 = p
		weld.Parent = p
		p.Parent = model
		return p
	end
	-- 結び目と、ななめ後ろへたれる帯。こしの部品の厚みに合わせて背中の外に付ける
	-- （Studio 確認 2026-12-05: コーチのこしは厚さ 2.3 あり、決まった 0.62 では帯が体の中にかくれて見えなかった）
	local back = (hip.Size.Z / 2) + 0.12
	piece("Knot", Vector3.new(0.5, 0.3, 0.3), CFrame.new(0, 0.1, back))
	if long then -- 取ったあとの長いしっぽ（取られやすい）
		piece("Ribbon", Vector3.new(0.5, 3.1, 0.1), CFrame.new(0, -1.3, back + 0.43) * CFrame.Angles(math.rad(-18), 0, 0))
	else
		piece("Ribbon", Vector3.new(0.42, 1.9, 0.1), CFrame.new(0, -0.75, back + 0.24) * CFrame.Angles(math.rad(-16), 0, 0))
	end
	model.Parent = character
end

-- 取った所・コーチが出る所の小さな紙ふぶき。サーバーは場所と色を近くの子へ知らせるだけで、粒はクライアント（TownTailUI）が
-- 「光の演出：ON」のときだけ作る（OFF の子には出さない・Codex #265 P2）。見た目だけで、決まりには関係しない
local BURST_NEAR = 160
local function burst(position, color)
	for _, player in ipairs(Players:GetPlayers()) do
		local hrp = rootOf(player)
		if hrp and (hrp.Position - position).Magnitude <= BURST_NEAR then
			Remotes.TownTail:FireClient(player, "burst", position, color)
		end
	end
end

-- ---- 知らせ ----------------------------------------------------------------------------------------------

local function sendState(player, done)
	if typeof(player) ~= "Instance" or not player.Parent then
		return
	end
	local m = members[player]
	local canAgain = lastResult[player] ~= nil and os.clock() - lastResult[player] <= T.AGAIN_WINDOW
	Remotes.TownTail:FireClient(player, "state", {
		playing = m ~= nil,
		left = (m and round) and math.max(0, math.ceil(round.endsAt - os.clock())) or nil,
		basket = (m and round) and round.total or nil, -- みんなのかご（その回）
		done = done, -- { basket, solo }（結果の板）
		canAgain = canAgain,
	})
end

-- かごの上の数（みんなに見える）と、入っている子の画面
local function showBasket()
	local label = TownTail.basketLabel
	local gui = label and label.Parent
	if label and gui and gui:IsA("BillboardGui") then
		gui.Enabled = round ~= nil
		label.Text = round and string.format(T.TEXT.basket, round.total) or ""
	end
end

local function sendAll()
	for player in pairs(members) do
		sendState(player)
	end
end

-- ---- コーチ（1 人のときの相手） --------------------------------------------------------------------------

local function say(model, text, seconds)
	local head = model and model:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("TailSay")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "TailSay"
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

local function puff(position)
	burst(position, Color3.fromRGB(255, 255, 255))
end

-- 子の前の、立てる場所（下へ光を当てて、地面か屋根の上）。台の広さの外・水の中はさける
local function spotNear(player, dist)
	local hrp = rootOf(player)
	if not hrp then
		return nil
	end
	local look = flat(hrp.CFrame.LookVector)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.zAxis
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { player.Character }
	if coach and coach.model then
		table.insert(ignore, coach.model)
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true -- 通りぬける飾り（看板の字・床のしるし）の上には立たない
	local side = Vector3.new(-look.Z, 0, look.X)
	local foot = footY(hrp)
	local function ok(hit, strict)
		if not (hit and hit.Position.Y <= hrp.Position.Y + 6 and inZone(hit.Position, 2) and not FukuokaTown.inWater(hit.Position + Vector3.new(0, 3, 0))) then
			return false
		end
		-- 1 回目は子と同じ高さの床だけ（高架や屋根の上の子の、下の地面に出ない・Studio 確認 2026-12-05）
		return not strict or math.abs(hit.Position.Y - foot) <= T.REACH_Y
	end
	for _, strict in ipairs({ true, false }) do
		for _, dir in ipairs({ look, side, -side, -look }) do
			for _, d in ipairs({ dist, dist * 0.5, 2.5 }) do
				local base = hrp.Position + dir * d
				local hit = Workspace:Raycast(base + Vector3.new(0, 12, 0), Vector3.new(0, -30, 0), params)
				if ok(hit, strict) then
					return hit.Position
				end
			end
		end
	end
	-- 立てる場所が広さの中にない（子が広さの外にいる など）。子の上に重ねて出さない（Studio 確認 2026-12-05: 外までついて来ていた）
	return nil
end

local function dismissCoach(wave)
	local c = coach
	if not c then
		return
	end
	coach = nil
	c.token = nil
	local model = c.model
	task.spawn(function()
		if model and model.Parent then
			if wave then
				say(model, T.TEXT.coach_bye, 1.2)
				task.wait(1)
			end
			if model.Parent then
				for _, d in ipairs(model:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Anchored = true
					end
				end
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
	end)
end

local function soloPlayer()
	if memberCount ~= 1 then
		return nil
	end
	return (next(members))
end

local function setCoachMode(c, mode, now)
	c.mode = mode
	c.modeUntil = now + (mode == "chase" and CO.CHASE_SECONDS or CO.FLEE_SECONDS)
	c.humanoid.WalkSpeed = mode == "chase" and CO.CHASE_SPEED or CO.FLEE_SPEED
	say(c.model, mode == "chase" and T.TEXT.coach_chase or T.TEXT.coach_flee, 1.4)
end

local function reappearCoach(c, player)
	local now = os.clock()
	if now - (c.reappearedAt or 0) < 2 then
		return -- 続けて出直さない（子が広さの外にいるあいだなど）
	end
	c.reappearedAt = now
	local spot = spotNear(player, CO.LAND_DIST)
	if not (spot and c.model.Parent) then
		return
	end
	puff(c.root.Position)
	c.root.AssemblyLinearVelocity = Vector3.zero
	c.model:PivotTo(CFrame.new(spot + Vector3.new(0, 3.2, 0)))
	puff(spot + Vector3.new(0, 2, 0))
	say(c.model, T.TEXT.coach_found, CO.HELLO)
	c.holdUntil = os.clock() + CO.HELLO
	c.stuckFor = 0
end

-- コーチの頭（0.2 秒ごと）: 追う＝子のうしろへ回りこむ・にげる＝子と反対へ走る。動けないときはジャンプ、だめなら出直す
local BRAIN_STEP = 0.2
local function coachBrain(c, token)
	while coach == c and c.token == token do
		task.wait(BRAIN_STEP)
		if coach ~= c or c.token ~= token then
			break
		end
		local player = soloPlayer()
		local hrp = player and aliveRoot(player)
		if not (hrp and c.model.Parent and c.humanoid.Health > 0) then
			continue
		end
		local now = os.clock()
		if now < (c.holdUntil or 0) then
			c.humanoid:MoveTo(c.root.Position)
			continue
		end
		if now >= c.modeUntil then
			setCoachMode(c, c.mode == "chase" and "flee" or "chase", now)
		end
		if not inZone(hrp.Position) then
			-- 子が広さの外にいるあいだは、ついて行かずに台のほうで待つ（子は「もどってね」のあと 5 秒でぬける）
			c.humanoid:MoveTo(center or c.root.Position)
			c.stuckFor = 0
			c.lastPos = c.root.Position
			continue
		end
		local toKid = flat(hrp.Position - c.root.Position)
		local dist = toKid.Magnitude
		local dy = footY(hrp) - footY(c.root)
		local goal
		if c.mode == "chase" then
			-- 子の背中の少し後ろをめざす（正面からは取れないので、回りこむ）
			local look = flat(hrp.CFrame.LookVector)
			look = look.Magnitude > 0.01 and look.Unit or -Vector3.zAxis
			local back = -look
			goal = hrp.Position + back * 2.2
			local m = members[player]
			if m and (not m.hasTail or now < (m.safeUntil or 0) or (c.lastVictim == m and now < (c.lastVictimUntil or 0))) then
				-- 今は取れない（生えかわり中・同じ相手は 6 秒待つ）。背中にはりつかず、少しはなれて追う（Studio 確認 2026-12-05: 真うしろで止まって待っていた）
				goal = hrp.Position + back * 7
			end
			-- 子の前がわの近くにいるときは、子の体をつきぬけずに横から回りこむ
			-- （Studio 確認 2026-12-05: まっすぐ背中へ向かうと子の体を通りぬけ、その瞬間に子がコーチのうしろになって、立っているだけで取れていた）
			local fromKid = flat(c.root.Position - hrp.Position)
			if dist < 10 and fromKid.Magnitude > 0.1 and look:Dot(fromKid.Unit) > -0.3 then
				local side = Vector3.new(-look.Z, 0, look.X)
				if side:Dot(fromKid) < 0 then
					side = -side
				end
				goal = hrp.Position + side * 3 + back * 3 -- ななめ後ろ（ここまで来ると、上の「背中の後ろ」へ切りかわる）
			end
		else
			local away = dist > 0.1 and -toKid.Unit or Vector3.xAxis
			goal = c.root.Position + away * 16
			-- 広さの外・水へはにげない（横へそれる）
			if not inZone(goal, 6) or FukuokaTown.inWater(goal) then
				local side = Vector3.new(-away.Z, 0, away.X)
				goal = c.root.Position + side * 16
				if not inZone(goal, 6) or FukuokaTown.inWater(goal) then
					goal = c.root.Position - side * 16
				end
				if not inZone(goal, 6) or FukuokaTown.inWater(goal) then
					goal = center or goal -- 行き場がないときは台のほうへ
				end
			end
		end
		c.humanoid:MoveTo(goal)
		-- 動けていないとき・子が少し上にいるときはジャンプ
		local moved = c.lastPos and flat(c.root.Position - c.lastPos).Magnitude or 99
		local wantMove = flat(goal - c.root.Position).Magnitude > 2.5
		if wantMove and (moved < 0.25 or (c.mode == "chase" and dy > 2.5 and dist < 14)) then
			c.humanoid.Jump = true
		end
		-- 出直す: 遠くへはなれた／追っているのに屋根の上などで近づけない／コーチが広さの外や水へ出た
		local unreachable = c.mode == "chase" and (math.abs(dy) > T.REACH_Y + 2 or (wantMove and moved < 0.25))
		if unreachable then
			c.stuckFor += BRAIN_STEP
		else
			c.stuckFor = 0
		end
		if dist > CO.REAPPEAR_DIST or c.stuckFor >= CO.STUCK_SECONDS or not inZone(c.root.Position) or FukuokaTown.inWater(c.root.Position) then
			reappearCoach(c, player)
		end
		c.lastPos = c.root.Position
	end
end

local function callCoach(player)
	if coach or not round then
		return
	end
	tokenSeq += 1
	local token = tokenSeq
	local c = { token = token, hasTail = false, regrowAt = 0, grabReadyAt = 0, stuckFor = 0, mode = "flee", modeUntil = 0, pending = true }
	coach = c
	local spot = spotNear(player, CO.LAND_DIST) or (center and center + Vector3.new(0, 0, 4)) or Vector3.zero -- 台の柱の上には下りない
	local _, model = CoachDummy.create(spot + Vector3.new(0, CO.DROP_HEIGHT, 0), Workspace) -- 読みこむあいだ待つことがある
	if coach ~= c or c.token ~= token or soloPlayer() ~= player then
		model:Destroy()
		if coach == c then
			coach = nil
		end
		return
	end
	model.Name = "TownTailCoach"
	local okGroup, registered = pcall(function()
		return PhysicsService:IsCollisionGroupRegistered(COACH_GROUP)
	end)
	if okGroup and registered then
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CollisionGroup = COACH_GROUP
			end
		end
	end
	c.model = model
	c.humanoid = model:FindFirstChildOfClass("Humanoid")
	c.root = model:FindFirstChild("HumanoidRootPart")
	c.pending = nil
	if not (c.humanoid and c.root) then
		model:Destroy()
		coach = nil
		return
	end
	-- 着地を待つ（最大 3 秒）
	local t0 = os.clock()
	while os.clock() - t0 < 3 and c.humanoid.FloorMaterial == Enum.Material.Air and coach == c do
		task.wait(0.1)
	end
	if coach ~= c or c.token ~= token then
		return
	end
	puff(c.root.Position - Vector3.new(0, 2.5, 0))
	say(model, T.TEXT.coach_hello, CO.HELLO)
	local now = os.clock()
	c.holdUntil = now + CO.HELLO
	c.hasTail = true
	c.grabReadyAt = now + T.START_SAFE
	attachTail(model, rgb(T.COACH_COLOR))
	-- 最初はにげる（子が先に「取った！」を味わえるように）
	c.mode = "flee"
	c.modeUntil = now + CO.HELLO + CO.FLEE_SECONDS
	c.humanoid.WalkSpeed = CO.FLEE_SPEED
	task.spawn(coachBrain, c, token)
end

-- 人数に合わせて、コーチを呼ぶ／帰す
local function balanceCoach()
	if not round then
		dismissCoach(false)
		return
	end
	local solo = soloPlayer()
	if solo and not coach then
		task.spawn(callCoach, solo)
	elseif not solo and coach then
		dismissCoach(true)
	end
end

-- ---- 入る・ぬける・回の始まりと終わり --------------------------------------------------------------------

local function freeSlot()
	local used = {}
	for _, m in pairs(members) do
		used[m.slot] = true
	end
	for i = 1, #T.COLORS do
		if not used[i] then
			return i
		end
	end
	return 1
end

local function remove(player, text, done)
	local m = members[player]
	if not m then
		return
	end
	members[player] = nil
	memberCount -= 1
	removeTail(player.Character)
	if player.Parent then
		player:SetAttribute("TailPlaying", nil)
		if text then
			notice(player, text)
		end
		sendState(player, done)
	end
end

local function endRound(showResult)
	local r = round
	if not r then
		return
	end
	round = nil
	showBasket()
	local now = os.clock()
	local list = {}
	for player in pairs(members) do
		table.insert(list, player)
	end
	for _, player in ipairs(list) do
		local m = members[player]
		local done = nil
		if showResult then
			done = { basket = r.total, solo = r.peak < 2 }
			lastResult[player] = now
		end
		remove(player, nil, done)
	end
	dismissCoach(showResult)
end

local function leave(player, text)
	if not members[player] then
		return
	end
	remove(player, text)
	if memberCount == 0 then
		endRound(false)
	else
		balanceCoach()
	end
end

local function startRound()
	tokenSeq += 1
	round = { endsAt = os.clock() + T.DURATION, total = 0, token = tokenSeq, peak = 0 }
	showBasket()
end

local function join(player, viaPrompt)
	if not (T and T.ENABLED) or members[player] then
		return
	end
	local hrp = aliveRoot(player)
	if not hrp or not Arena.inTown(hrp.Position) or not inZone(hrp.Position) then
		-- 「もう一度」を台から遠い所でおした子には、わけを知らせる（だまって何も起きないと、こわれたように見える・r369 の確認）
		if hrp and not viaPrompt and lastResult[player] and os.clock() - lastResult[player] <= T.AGAIN_WINDOW then
			notice(player, T.TEXT.back)
		end
		return
	end
	if hasMongkol(player) then
		notice(player, T.TEXT.mongkol)
		return
	end
	if TownSparService.isSparring(player) then
		notice(player, T.TEXT.busy)
		return
	end
	if player:GetAttribute("SignalPlaying") == true then -- TOWN-SIGNAL-001: タオルとどけとは同時にしない
		notice(player, T.TEXT.signal)
		return
	end
	if memberCount >= T.MAX_PLAYERS then
		notice(player, T.TEXT.full)
		return
	end
	if not viaPrompt then
		-- 「もう一度」: 結果が出てから AGAIN_WINDOW 秒のあいだだけ（台まで歩かなくてよい）
		if not lastResult[player] or os.clock() - lastResult[player] > T.AGAIN_WINDOW then
			return
		end
	end
	lastResult[player] = nil
	local first = round == nil
	if first then
		startRound()
	end
	local now = os.clock()
	local m = { count = 0, hasTail = true, regrowAt = 0, grabReadyAt = now + T.START_SAFE, safeUntil = now + T.START_SAFE, outFor = 0, warned = false, slot = freeSlot() }
	members[player] = m
	memberCount += 1
	round.peak = math.max(round.peak, memberCount)
	player:SetAttribute("TailPlaying", true) -- クライアントの画面（ずかん・ロッカーなどを同時に開かない）が見る
	attachTail(player.Character, rgb(T.COLORS[m.slot]))
	notice(player, first and T.TEXT.start or T.TEXT.join)
	sendState(player)
	balanceCoach()
end

-- ---- 取れたかの判定（サーバー・0.1 秒ごと） ---------------------------------------------------------------

-- 走っている全員（子とコーチ）を同じ形で見る
local function runners(now)
	local list = {}
	for player, m in pairs(members) do
		local hrp = aliveRoot(player)
		if hrp and not hasMongkol(player) and inZone(hrp.Position) then -- 広さの外・モンコンを着けた子は、取れない・取られない
			table.insert(list, { player = player, state = m, root = hrp, character = player.Character, color = rgb(T.COLORS[m.slot]) })
		end
	end
	local c = coach
	if c and c.root and c.model and c.model.Parent and not c.pending and soloPlayer() and inZone(c.root.Position) then
		table.insert(list, { state = c, root = c.root, character = c.model, color = rgb(T.COACH_COLOR), isCoach = true })
	end
	return list
end

-- 2 人の間に壁や床がないか（体の中心どうしを結ぶ線。走っている子とコーチの体は数えない）
local function clearBetween(a, b, list)
	local ignore = {}
	for _, r in ipairs(list) do
		table.insert(ignore, r.character)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	return Workspace:Raycast(a.root.Position, b.root.Position - a.root.Position, params) == nil
end

local function canTake(a, b, now, list)
	if a == b or not b.state.hasTail then
		return false
	end
	if now < (a.state.grabReadyAt or 0) or now < (b.state.safeUntil or 0) then
		return false
	end
	if a.isCoach and (a.state.mode ~= "chase" or now < (a.state.holdUntil or 0)) then
		return false -- コーチが取るのは「追う」番だけ
	end
	-- 同じ相手から続けては取れない（次の的が移るように）
	if a.state.lastVictim == b.state and now < (a.state.lastVictimUntil or 0) then
		return false
	end
	local d = a.root.Position - b.root.Position
	if math.abs(footY(a.root) - footY(b.root)) > T.REACH_Y then -- 足どうしの高さの差（コーチは足が短い）
		return false
	end
	local f = flat(d)
	local dist = f.Magnitude
	local reach = T.REACH + ((b.state.longUntil or 0) > now and T.LONG_BONUS or 0)
	if dist > reach or dist < 0.05 then
		return false
	end
	if FukuokaTown.inWater(a.root.Position) or FukuokaTown.inWater(b.root.Position) then
		return false
	end
	-- 取る子は、相手のほうへ動いていること（立っているだけ・はなれながらでは取れない）。
	-- place での確認 2026-12-06（r369）: コーチが回りこむあいだに、立っているだけの子がコーチの「うしろ半分」に入って 7〜18 本取れていた
	local v = flat(a.root.AssemblyLinearVelocity)
	if v.Magnitude < T.TAKE_MIN_SPEED or v.Unit:Dot(-f.Unit) < T.TAKE_TOWARD_DOT then
		return false
	end
	local look = flat(b.root.CFrame.LookVector)
	if look.Magnitude < 0.01 then
		return false
	end
	-- 取る子が、取られる子のうしろ半分にいる
	if look.Unit:Dot(f.Unit) > T.BEHIND_DOT then
		return false
	end
	return clearBetween(a, b, list)
end

local function take(a, b, now)
	b.state.hasTail = false
	b.state.regrowAt = now + T.REGROW
	a.state.grabReadyAt = now + T.GRAB_COOLDOWN
	removeTail(b.character)
	burst(b.root.Position - Vector3.new(0, 0.6, 0), b.color)
	a.state.lastVictim = b.state
	a.state.lastVictimUntil = now + T.SAME_TARGET_WAIT
	if a.player then
		a.state.count += 1
		if round then
			round.total += 1 -- かごにたまるのは、子が取った分だけ（コーチが取った分は数えない）
		end
		notice(a.player, T.TEXT.got)
		-- 取った子のしっぽは、少しのあいだ長くなる（取られやすい。強さは変わらない）
		a.state.longUntil = now + T.LONG_SECONDS
		if a.state.hasTail then
			attachTail(a.character, a.color, true)
			a.state.longShown = true
		end
		showBasket()
		sendAll()
	end
	if b.player then
		notice(b.player, T.TEXT.lost)
	end
	-- コーチは、取ったらにげる・取られたら追う（子に番が回る）
	local c = coach
	if c and c.humanoid then
		if a.isCoach then
			setCoachMode(c, "flee", now)
			-- 取った直後のコーチは少しのあいだ取られない（取ったすぐ横で背中を向けるので、0.1 秒で取り返されていた・Studio 確認 2026-12-05）
			c.safeUntil = now + T.SAFE_AFTER_REGROW
		elseif b.isCoach then
			c.mode = "chase"
			c.modeUntil = now + T.REGROW + CO.CHASE_SECONDS
			c.holdUntil = now + 0.8 -- 取られたら少し止まる（「やられた」の間）
			c.humanoid.WalkSpeed = CO.CHASE_SPEED
		end
	end
end

local TICK = 0.1
local function tick()
	local now = os.clock()
	if not round then
		return
	end
	-- 生えかわり
	for player, m in pairs(members) do
		if not m.hasTail and now >= m.regrowAt then
			m.hasTail = true
			m.safeUntil = now + T.SAFE_AFTER_REGROW
			m.longShown = (m.longUntil or 0) > now
			attachTail(player.Character, rgb(T.COLORS[m.slot]), m.longShown)
		elseif m.hasTail and m.longShown and now >= (m.longUntil or 0) then
			m.longShown = false
			attachTail(player.Character, rgb(T.COLORS[m.slot])) -- 長いしっぽを元の長さにもどす
		end
	end
	local c = coach
	if c and c.model and not c.pending and not c.hasTail and now >= c.regrowAt and c.grabReadyAt > 0 then
		c.hasTail = true
		c.safeUntil = now + T.SAFE_AFTER_REGROW
		attachTail(c.model, rgb(T.COACH_COLOR))
	end
	-- ぬける条件
	local gone = {}
	for player, m in pairs(members) do
		local hrp = aliveRoot(player)
		if player.Parent ~= Players or not hrp or not Arena.inTown(hrp.Position) then
			table.insert(gone, { player, nil })
		elseif hasMongkol(player) then
			table.insert(gone, { player, T.TEXT.left_game })
		elseif not inZone(hrp.Position) then
			m.outFor += TICK
			if not m.warned and m.outFor >= T.OUT_WARN then
				m.warned = true
				notice(player, T.TEXT.back)
			end
			if m.outFor >= T.OUT_LEAVE then
				table.insert(gone, { player, T.TEXT.left_game })
			end
		else
			m.outFor = 0
			m.warned = false
		end
	end
	for _, g in ipairs(gone) do
		leave(g[1], g[2])
	end
	if not round then
		return
	end
	-- 砂時計
	if now >= round.endsAt then
		endRound(true)
		return
	end
	-- 取れたか（1 回の見回りで、1 人が取れるのは 1 本・1 人が取られるのは 1 回）
	local list = runners(now)
	for i = #list, 2, -1 do -- 順番で得をしないように、まぜる
		local j = math.random(i)
		list[i], list[j] = list[j], list[i]
	end
	local took, lost = {}, {}
	for _, a in ipairs(list) do
		for _, b in ipairs(list) do
			if not took[a] and not lost[b] and not lost[a] and canTake(a, b, now, list) then
				took[a], lost[b] = true, true
				take(a, b, now)
			end
		end
	end
end

-- ---- 配線 ------------------------------------------------------------------------------------------------

local function onRequest(player, intent)
	local now = os.clock()
	if lastRequest[player] and now - lastRequest[player] < T.REQUEST_INTERVAL then
		return
	end
	lastRequest[player] = now
	if intent == "leave" then
		lastResult[player] = nil
		leave(player, T.TEXT.left_game)
		sendState(player)
	elseif intent == "again" then
		join(player, false)
		if not members[player] then
			sendState(player) -- 入れなかったときも今の状態を返す（結果の板と「もう一度」を出したままにできる）
		end
	elseif intent == "sync" then
		sendState(player)
	end
end

function TownTailService.isPlaying(player)
	return members[player] ~= nil
end

function TownTailService.init()
	if not (T and T.ENABLED and Config.FUKUOKA_TOWN.ENABLED) then
		return
	end
	local c = Workspace:GetAttribute("TailCenter")
	local prompt = TownTail.prompt
	if typeof(c) ~= "Vector3" or not prompt then
		return -- 街か台が無い place
	end
	center = c
	prompt.Triggered:Connect(function(player)
		local now = os.clock()
		if lastRequest[player] and now - lastRequest[player] < T.REQUEST_INTERVAL then
			return
		end
		lastRequest[player] = now
		join(player, true)
	end)
	Remotes.TownTail.OnServerEvent:Connect(function(player, intent)
		if typeof(intent) ~= "string" then
			return
		end
		onRequest(player, intent)
	end)
	local function watchPlayer(player)
		player.CharacterAdded:Connect(function()
			leave(player, nil) -- 出直したら、しっぽ遊びはぬける
		end)
	end
	for _, player in ipairs(Players:GetPlayers()) do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(player)
		leave(player, nil)
		lastResult[player], lastRequest[player] = nil, nil
	end)
	task.spawn(function()
		while true do
			task.wait(TICK)
			local ok, err = pcall(tick)
			if not ok then
				warn("[TownTailService] " .. tostring(err))
			end
		end
	end)
end

return TownTailService
