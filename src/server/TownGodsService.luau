-- TOWN-GODS-001: 街を歩く神さま（Config.TOWN_GODS の説明を見る）。
-- 「アンカレッジの神々のキック」（オーナーの別のゲーム）の神さまが、1/13 の街の地区の中を歩く。
-- 街のモンコンの子が技を当てると（SmashCombatService が wandererStruck で知らせる）、その子だけを相手に勝負する:
-- ・勝負の組は街のスパーと同じ SmashCombatService.setTownPair（2 人だけが当たる・ほかの子の技は当たらない）。
-- ・打つのはジム・街のスパーと同じ SparCoach（合図の黄色いふちと「！」・すき・ガード）。1 発の強さは §8-SMASH のまま。
-- ・OUTS 回 強くふっとばした方の勝ち。DURATION 秒で回数を比べる。負けてもモンコンは外れない。何も保存しない。
-- ・おしまい: 勝ち負け・時間切れ・子がモンコンを外した・街を出た・たおれた・はなれた・近づけない・水やラリーのコートへ入った。
--   神さまはおじぎ（ワイ）をして REST 秒休み、また歩きだす。
-- クライアントから来る新しい通信はない（技は今までの CombatAttack だけ）。だれと勝負するか・勝ち負けはサーバーが決める。
-- 神さまの物理はサーバーが持つ（CoachDummy が SetNetworkOwner(nil)）。体は人とぶつからない（当たりの組 TownSparCoach）。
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
local TownSparService = require(script.Parent.TownSparService)
local CoachDummy = require(script.Parent.CoachDummy)
local SparCoach = require(script.Parent.SparCoach)
local BodyMotion = require(script.Parent.BodyMotion)
local FukuokaTown = require(script.Parent.FukuokaTown)
local Town13Play = require(script.Parent.Town13Play)

local G = Config.TOWN_GODS
local SP = Config.SPAR
local C = Config.SMASH.COMBAT
local ST = Config.FUKUOKA_TOWN.STREET

local GOD_GROUP = "TownSparCoach" -- 街のスパーのコーチと同じ組（人の体とぶつからない）
local BODY_GROUP = "PlayerBodies"

-- 関節の位置（足のうらが y=0・前は -Z・studs）。assets/meshes/gods/<id>_r15_skin.json の joints を Roblox の向き（x→-x, z→y, y→z）に直したもの
local JOINTS = {
	krishna = {
		Root = Vector3.new(0.002, 1.530, -0.232),
		Waist = Vector3.new(0.002, 2.041, -0.189),
		Neck = Vector3.new(0.002, 2.710, -0.132),
		LeftShoulder = Vector3.new(-0.478, 2.575, -0.136),
		LeftElbow = Vector3.new(-0.630, 2.164, -0.140),
		LeftWrist = Vector3.new(-0.826, 1.679, -0.140),
		RightShoulder = Vector3.new(0.482, 2.575, -0.128),
		RightElbow = Vector3.new(0.633, 2.164, -0.134),
		RightWrist = Vector3.new(0.829, 1.679, -0.134),
		LeftHip = Vector3.new(-0.376, 1.399, -0.186),
		LeftKnee = Vector3.new(-0.857, 0.716, -0.156),
		LeftAnkle = Vector3.new(-1.159, 0.315, -0.155),
		RightHip = Vector3.new(0.379, 1.399, -0.191),
		RightKnee = Vector3.new(0.860, 0.716, -0.160),
		RightAnkle = Vector3.new(1.163, 0.315, -0.150),
	},
	garuda = {
		Root = Vector3.new(-0.010, 1.764, 0.263),
		Waist = Vector3.new(-0.010, 2.247, 0.314),
		Neck = Vector3.new(-0.010, 2.879, 0.382),
		LeftShoulder = Vector3.new(-0.544, 2.444, 0.327),
		LeftElbow = Vector3.new(-1.156, 2.348, 0.282),
		LeftWrist = Vector3.new(-1.384, 1.783, 0.282),
		RightShoulder = Vector3.new(0.524, 2.444, 0.482),
		RightElbow = Vector3.new(1.175, 2.196, 0.268),
		RightWrist = Vector3.new(1.399, 1.641, 0.268),
		LeftHip = Vector3.new(-0.415, 1.641, 0.202),
		LeftKnee = Vector3.new(-0.446, 0.934, 0.207),
		LeftAnkle = Vector3.new(-0.462, 0.392, 0.227),
		RightHip = Vector3.new(0.395, 1.641, 0.202),
		RightKnee = Vector3.new(0.426, 0.934, 0.208),
		RightAnkle = Vector3.new(0.442, 0.392, 0.234),
	},
	susanoo = {
		Root = Vector3.new(0.184, 3.016, -0.298),
		Waist = Vector3.new(0.184, 3.766, -0.278),
		Neck = Vector3.new(0.184, 4.747, -0.253),
		LeftShoulder = Vector3.new(-0.420, 4.475, -0.252),
		LeftElbow = Vector3.new(-0.520, 4.016, -0.255),
		LeftWrist = Vector3.new(-0.734, 3.486, -0.255),
		RightShoulder = Vector3.new(0.789, 4.475, -0.254),
		RightElbow = Vector3.new(0.889, 4.015, -0.264),
		RightWrist = Vector3.new(1.103, 3.486, -0.264),
		LeftHip = Vector3.new(-0.142, 2.823, -0.279),
		LeftKnee = Vector3.new(-0.151, 1.405, -0.294),
		LeftAnkle = Vector3.new(-0.173, 0.324, -0.299),
		RightHip = Vector3.new(0.511, 2.823, -0.285),
		RightKnee = Vector3.new(0.520, 1.405, -0.290),
		RightAnkle = Vector3.new(0.542, 0.324, -0.300),
	},
}

-- Roblox の R15 の歩く動き（だれでも使える、Roblox の標準のアニメーション）。歩いているあいだだけ流す
local WALK_ANIM = "rbxassetid://507777826"

local TownGodsService = {}

local gods = {} -- { { def, fighter, model, home, rect, state = "calm"|"fight"|"rest", kid, token, ... } }
local byFighter = {} -- [fighter] = god
local rematchAt = {} -- [player] = { [god id] = この時刻まで勝負しない }
local tokenSeq = 0

local function notice(player, text)
	if typeof(player) == "Instance" and player.Parent then
		Remotes.Ui:FireClient(player, "notice", text)
	end
end

local function rootOf(player)
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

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

-- 頭の上のふきだし（短い固定の言葉）
local function say(model, text, seconds)
	local head = model and model:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("GodSay")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "GodSay"
	gui.Adornee = head
	gui.Size = UDim2.fromOffset(170, 40)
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

-- 名前札の下の「たたくと勝負！」（歩いているときだけ出す）
local function setHint(god, on)
	local head = god.model and god.model:FindFirstChild("Head")
	local tag = head and head:FindFirstChild("CoachTag")
	if not tag then
		return
	end
	local hint = tag:FindFirstChild("Hint")
	if not hint then
		tag.Size = UDim2.fromOffset(120, 52)
		tag.StudsOffset = Vector3.new(0, 3.2, 0) -- 神さまは頭（かんむり・はね）が大きいので、名前札を少し上へ
		local label = tag:FindFirstChildOfClass("TextLabel")
		if label then
			label.Size = UDim2.fromScale(1, 0.62)
		end
		hint = Instance.new("TextLabel")
		hint.Name = "Hint"
		hint.Size = UDim2.fromScale(1, 0.38)
		hint.Position = UDim2.fromScale(0, 0.62)
		hint.BackgroundTransparency = 1
		hint.Text = G.TEXT.hint
		hint.TextColor3 = Color3.fromRGB(255, 255, 255)
		hint.TextStrokeTransparency = 0.3
		hint.Font = Enum.Font.SourceSansBold
		hint.TextScaled = true
		hint.Parent = tag
	end
	hint.Visible = on
end

-- 街の座標（x, z）→ 世界の位置（高さは standable が下へ光を当てて決める）
local function groundAt(x, z)
	return FukuokaTown.toWorld(x, z)
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function refreshIgnore()
	local list = {}
	for _, g in ipairs(gods) do
		if g.model then
			table.insert(list, g.model)
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = list
end

-- 立てる所か（地面・道の上。屋根の上・水の中・街の外はだめ）
local function standable(world)
	local hit = Workspace:Raycast(world + Vector3.new(0, 120, 0), Vector3.new(0, -240, 0), rayParams)
	if not hit then
		return nil
	end
	local pos = hit.Position
	if pos.Y > FukuokaTown.LAND_TOP + 1.5 or pos.Y < FukuokaTown.LAND_TOP - 4 then
		return nil -- 屋根・台の上、または低すぎる所
	end
	if FukuokaTown.inWater(pos + Vector3.new(0, 2, 0)) or not Arena.inTown(pos) then
		return nil
	end
	if SmashCombatService.inRallyArea(pos) then
		return nil
	end
	return pos
end

-- 地区の四角の中で、立てる所を探す（near があれば、その近くから）
local function pickSpot(god, near)
	local r = god.rect
	for _ = 1, 20 do
		local x, z
		if near then
			local nx, nz = FukuokaTown.toTown(near)
			if not nx then
				return nil
			end
			local a = math.random() * math.pi * 2
			local d = G.WANDER_STEP * (0.4 + 0.6 * math.random())
			x = math.clamp(nx + math.cos(a) * d, r.x0 + 4, r.x1 - 4)
			z = math.clamp(nz + math.sin(a) * d, r.z0 + 4, r.z1 - 4)
		else
			x = r.x0 + 6 + math.random() * math.max(1, r.x1 - r.x0 - 12)
			z = r.z0 + 6 + math.random() * math.max(1, r.z1 - r.z0 - 12)
		end
		local world = groundAt(x, z)
		local spot = world and standable(world)
		if spot then
			return spot
		end
	end
	return nil
end

local function humanoidOf(god)
	return god.model and god.model:FindFirstChildOfClass("Humanoid")
end

local function walkTrack(god)
	if god.walk then
		return god.walk
	end
	local humanoid = humanoidOf(god)
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return nil
	end
	local a = Instance.new("Animation")
	a.AnimationId = WALK_ANIM
	local ok, track = pcall(function()
		return animator:LoadAnimation(a)
	end)
	if ok and track then
		track.Priority = Enum.AnimationPriority.Movement
		track.Looped = true
		god.walk = track
	end
	return god.walk
end

-- 歩く動き: 動いているあいだだけ流す（見た目だけ）
local function animateWalk(god)
	local root = god.model and god.model:FindFirstChild("HumanoidRootPart")
	local humanoid = humanoidOf(god)
	local track = walkTrack(god)
	if not (root and humanoid and track) then
		return
	end
	local speed = flat(root.AssemblyLinearVelocity).Magnitude
	local moving = speed > 1.5 and not humanoid.PlatformStand and humanoid.FloorMaterial ~= Enum.Material.Air
	if moving and not track.IsPlaying then
		track:Play(0.2)
	elseif not moving and track.IsPlaying then
		track:Stop(0.2)
	end
	if moving then
		track:AdjustSpeed(math.clamp(speed / 14, 0.5, 1.6))
	end
end

local function sendHome(god)
	local root = god.model and god.model:FindFirstChild("HumanoidRootPart")
	if root then
		puff(root.Position)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	god.model:PivotTo(CFrame.new(god.home + Vector3.new(0, 3.5, 0)))
	puff(god.home + Vector3.new(0, 2, 0))
	god.target = nil
end

-- 勝負のおしまい（outcome: "win" = 子の勝ち・"lose"・"draw"・nil = 結果なしで「またね」）
local function endFight(god, outcome)
	if god.state ~= "fight" then
		return
	end
	local kid = god.kid
	god.state = "rest"
	god.kid = nil
	god.token = nil -- 古い頭・見張りを止める
	god.brain = nil -- 子をつかんだままにしない（Codex #279 P2）
	SmashCombatService.clearTownPair(kid)
	-- forget は使わない（ふっとんでいる最中に呼ぶと、起き上がりの戻しが止まり、ねたままになる）。成績だけ はじめから
	SmashCombatService.resetFighter(god.fighter)
	SmashCombatService.setWanderer(god.fighter, true)
	if kid and kid.Parent and StreetFightService.isActive(kid) then
		StreetFightService.resetOuts(kid) -- 街のモンコンは着けたまま。のこりは はじめから
		SmashCombatService.setStreetStats(kid, 0, ST.OUTS)
	end
	if kid then
		rematchAt[kid] = rematchAt[kid] or {}
		rematchAt[kid][god.def.id] = os.clock() + G.REMATCH_WAIT
	end
	local T = G.TEXT
	local name = god.def.name
	if outcome == "win" then
		say(god.model, T.win_say, 2.5)
		notice(kid, string.format(T.win, name))
	elseif outcome == "lose" then
		say(god.model, T.lose_say, 2.5)
		notice(kid, string.format(T.lose, name))
	elseif outcome == "draw" then
		say(god.model, T.draw_say, 2.5)
		notice(kid, string.format(T.draw, name))
	else
		say(god.model, T.bye_say, 2)
		notice(kid, string.format(T.bye, name))
	end
	local humanoid = humanoidOf(god)
	if humanoid then
		humanoid.WalkSpeed = G.WALK_SPEED
		local root = god.model:FindFirstChild("HumanoidRootPart")
		if root then
			humanoid:MoveTo(root.Position)
		end
	end
	-- おじぎ（手を合わせる）をして休み、また歩きだす
	task.delay(0.6, function()
		if god.state == "rest" and god.model.Parent then
			BodyMotion.play(god.model, "wai")
		end
	end)
	task.delay(G.REST, function()
		if god.state == "rest" then
			god.state = "calm"
			god.nextWalk = 0
			setHint(god, true)
		end
	end)
end

local function onLaunch(victim, power)
	if power < C.KB.smashKick * C.KB_SCALE_TOWN * ST.LAUNCH_POWER_RATIO then
		return
	end
	for _, god in ipairs(gods) do
		if god.state == "fight" then
			if victim == god.kid then
				god.kidOuts += 1
				SmashCombatService.setStreetStats(victim, nil, math.max(0, G.OUTS - god.kidOuts))
				if god.kidOuts >= G.OUTS then
					endFight(god, "lose")
				end
				return
			elseif victim == god.fighter then
				god.godOuts += 1
				if god.godOuts >= G.OUTS then
					endFight(god, "win")
				end
				return
			end
		end
	end
end

local function onHit(attacker, victim, gesture)
	local god = byFighter[victim]
	if god and god.state == "fight" and god.kid == attacker and god.brain then
		god.brain.noteHit(gesture)
	end
end

-- 子の前の、立てる所（下へ光を当てて、子の足もとと同じくらいの高さ）。なければ nil
local function spotNear(kid)
	local hrp = rootOf(kid)
	if not hrp then
		return nil
	end
	refreshIgnore()
	local look = flat(hrp.CFrame.LookVector)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.zAxis
	for _, dir in ipairs({ look, -look, flat(hrp.CFrame.RightVector), -flat(hrp.CFrame.RightVector) }) do
		local base = hrp.Position + dir * 4
		local hit = Workspace:Raycast(base + Vector3.new(0, 4, 0), Vector3.new(0, -12, 0), rayParams)
		if hit and math.abs(hit.Position.Y - (hrp.Position.Y - 3)) < 2.5 and not FukuokaTown.inWater(hit.Position + Vector3.new(0, 2, 0)) then
			return hit.Position
		end
	end
	return nil
end

-- 勝負のあいだの見張り（0.5 秒ごと）
local STEP = 0.5
local function watchFight(god, token)
	while god.token == token and god.state == "fight" do
		task.wait(STEP)
		if god.token ~= token or god.state ~= "fight" then
			break
		end
		local kid = god.kid
		local char = kid and kid.Parent and kid.Character
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local croot = god.model:FindFirstChild("HumanoidRootPart")
		if not (kid and kid.Parent == Players and humanoid and humanoid.Health > 0 and hrp and croot)
			or not StreetFightService.isActive(kid) or not Arena.inTown(hrp.Position)
			or FukuokaTown.inWater(hrp.Position) or SmashCombatService.inRallyArea(hrp.Position) then
			endFight(god, nil)
			break
		end
		if os.clock() >= god.endsAt then
			endFight(god, if god.godOuts > god.kidOuts then "win" elseif god.godOuts < god.kidOuts then "lose" else "draw")
			break
		end
		local d = flat(hrp.Position - croot.Position).Magnitude
		local chum = humanoidOf(god)
		-- はなれた: ふっとんでいる最中（どちらか）は数えず、GIVE_UP_SECONDS 続いたらおしまい（強いハイキックで遠くへとんでも、すぐには終わらない）
		local flying = (chum and chum.PlatformStand) or humanoid.PlatformStand
		if d > G.GIVE_UP_DIST and not flying then
			god.farFor += STEP
			if god.farFor >= G.GIVE_UP_SECONDS then
				endFight(god, nil)
				break
			end
		else
			god.farFor = 0
		end
		if chum and not chum.PlatformStand and not humanoid.PlatformStand then
			local moved = god.lastPos and (croot.Position - god.lastPos).Magnitude or 99
			if math.abs(hrp.Position.Y - croot.Position.Y) > C.VERTICAL then
				-- 屋根の上など、上下にはなれて技がとどかない: STUCK_SECONDS で「またね」（屋根の上へは追いかけない）
				god.stuckFor += STEP
				if god.stuckFor >= G.STUCK_SECONDS then
					endFight(god, nil)
					break
				end
			elseif d > C.REACH.jab + 0.5 and moved < 0.4 then
				-- 木・さく・車などで前へ進めない: 白いけむりで子の前へ出直す（手をふって少し待つ＝不意打ちにしない）
				god.blockedFor = (god.blockedFor or 0) + STEP
				if god.blockedFor >= G.STUCK_SECONDS then
					god.blockedFor = 0
					local spot = spotNear(kid)
					if spot then
						puff(croot.Position)
						croot.AssemblyLinearVelocity = Vector3.zero
						god.model:PivotTo(CFrame.lookAt(spot + Vector3.new(0, 3.5, 0), Vector3.new(hrp.Position.X, spot.Y + 3.5, hrp.Position.Z)))
						puff(spot + Vector3.new(0, 2, 0))
						say(god.model, G.TEXT.challenge, G.HELLO)
						if god.brain then
							god.brain.hold(G.HELLO)
						end
					else
						endFight(god, nil)
						break
					end
				end
				god.stuckFor = 0
			else
				god.stuckFor = 0
				god.blockedFor = 0
			end
		end
		god.lastPos = croot.Position
	end
end

-- この子がこの神さまと勝負を始められるか（技が当たる前に SmashCombatService が聞く。休み・待ち・ほかの遊びの最中の神さまには当たらない）
local function canChallenge(attacker, fighter)
	local god = byFighter[fighter]
	if not god or god.state ~= "calm" then
		return false
	end
	if typeof(attacker) ~= "Instance" or not StreetFightService.isActive(attacker) or TownSparService.isSparring(attacker) then
		return false
	end
	if SmashCombatService.townPartner(attacker) ~= nil then
		return false
	end
	local wait = rematchAt[attacker] and rematchAt[attacker][god.def.id]
	if wait and wait > os.clock() then
		return false
	end
	local hrp = rootOf(attacker)
	return hrp ~= nil and Arena.inTown(hrp.Position)
end

-- 歩いている神さまに技が当たった（SmashCombatService から。当てたのは本物の子・神さまは組になっていない）
local function onStruck(attacker, fighter, _gesture)
	if not canChallenge(attacker, fighter) then
		return
	end
	local god = byFighter[fighter]
	tokenSeq += 1
	local token = tokenSeq
	god.state = "fight"
	god.kid = attacker
	god.token = token
	god.kidOuts, god.godOuts = 0, 0
	god.endsAt = os.clock() + G.DURATION
	god.stuckFor = 0
	god.blockedFor = 0
	god.farFor = 0
	god.lastPos = nil
	setHint(god, false)
	SmashCombatService.resetFighter(fighter)
	SmashCombatService.setTownPair(attacker, fighter)
	SmashCombatService.setStreetStats(attacker, 0, G.OUTS)
	say(god.model, G.TEXT.challenge, G.HELLO + 0.8)
	notice(attacker, string.format(G.TEXT.start, god.def.name, G.OUTS))
	god.brain = SparCoach.start({
		coach = fighter,
		level = god.def.level,
		ready = G.HELLO,
		target = function()
			return attacker
		end,
		alive = function()
			return god.token == token and god.state == "fight"
		end,
		home = nil,
		canFight = function()
			return true
		end,
		guardText = string.format(G.TEXT.guard_up, god.def.name),
	})
	task.spawn(watchFight, god, token)
end

-- 歩く（勝負していないとき）。1 つの神さまにつき 1 本
local function wander(god)
	while god.model and god.model.Parent do
		task.wait(STEP)
		animateWalk(god)
		local humanoid = humanoidOf(god)
		local root = god.model:FindFirstChild("HumanoidRootPart")
		if not (humanoid and root) then
			break
		end
		-- ふっとんで遠くへ・落ちた・水の中（勝負中もふくむ。勝負中なら勝負はおしまい）
		local far = flat(root.Position - god.home).Magnitude > G.HOME_LEASH + (if god.state == "fight" then G.GIVE_UP_DIST else 0)
		if far or root.Position.Y < FukuokaTown.LAND_TOP - 30 or (god.state ~= "fight" and FukuokaTown.inWater(root.Position)) then
			if god.state == "fight" then
				endFight(god, nil)
			end
			sendHome(god)
			continue
		end
		-- 念のため: 勝負していないのに長くねたまま（ふっとびの戻しが来なかった）なら起こす
		if god.state ~= "fight" and humanoid.PlatformStand then
			god.downFor = (god.downFor or 0) + STEP
			if god.downFor > 3 then
				humanoid.PlatformStand = false
				god.downFor = 0
			end
		else
			god.downFor = 0
		end
		-- 勝負のあとで屋根・台の上に残った（ふっとばされて上った）: しばらくしたら生まれた所へもどる（屋根の上は歩かない）
		if god.state ~= "fight" and root.Position.Y > FukuokaTown.LAND_TOP + 7 then
			god.highFor = (god.highFor or 0) + STEP
			if god.highFor > 6 then
				god.highFor = 0
				sendHome(god)
				continue
			end
		else
			god.highFor = 0
		end
		if god.state == "calm" then
			humanoid.WalkSpeed = G.WALK_SPEED
			local now = os.clock()
			if god.target then
				local d = flat(god.target - root.Position).Magnitude
				local moved = god.lastWalkPos and (root.Position - god.lastWalkPos).Magnitude or 99
				if d < 3 then
					god.target = nil
					god.nextWalk = now + G.WANDER_PAUSE[1] + math.random() * (G.WANDER_PAUSE[2] - G.WANDER_PAUSE[1])
				elseif moved < 0.3 then
					god.blockedFor = (god.blockedFor or 0) + STEP
					if god.blockedFor > 2 then -- 建物にぶつかった: ほかの所へ
						god.target = nil
						god.blockedFor = 0
						god.nextWalk = now + 0.5
					end
				else
					god.blockedFor = 0
					humanoid:MoveTo(god.target) -- MoveTo は 8 秒で切れるので、歩いているあいだは出し直す
				end
			elseif now >= (god.nextWalk or 0) then
				refreshIgnore()
				local spot = pickSpot(god, root.Position)
				if spot then
					god.target = spot
					god.blockedFor = 0
					humanoid:MoveTo(spot)
				else
					god.nextWalk = now + 2
				end
			end
			god.lastWalkPos = root.Position
		end
	end
end

local function spawnGod(def)
	local rect = Town13Play.DISTRICT_RECTS[def.district]
	local joints = JOINTS[def.id]
	if not (rect and joints and SP.LEVEL[def.level]) then
		warn("[TownGodsService] 表が足りない: " .. tostring(def.id))
		return
	end
	local god = { def = def, rect = rect, state = "calm" }
	refreshIgnore()
	local home = pickSpot(god, nil)
	if not home then
		warn("[TownGodsService] 立てる所が見つからない: " .. def.id)
		return
	end
	god.home = home
	local fighter, model = CoachDummy.create(home + Vector3.new(0, 3.5, 0), Workspace, {
		look = { PARTS_MODEL = def.model, TEXTURE = def.texture, JOINTS = joints },
		tag = string.format(G.TEXT.tag, def.name),
	})
	model.Name = "TownGod_" .. def.id
	fighter.Name = def.id
	setGroup(model, GOD_GROUP)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = G.WALK_SPEED
	end
	god.fighter, god.model = fighter, model
	byFighter[fighter] = god
	table.insert(gods, god)
	SmashCombatService.resetFighter(fighter)
	SmashCombatService.setWanderer(fighter, true)
	setHint(god, true)
	task.spawn(wander, god)
end

-- 確認用（Studio のコマンドから）: 今の神さまの様子
function TownGodsService.debugState()
	local out = {}
	for _, g in ipairs(gods) do
		local root = g.model and g.model:FindFirstChild("HumanoidRootPart")
		table.insert(out, { id = g.def.id, state = g.state, pos = root and root.Position, kid = g.kid and g.kid.Name, kidOuts = g.kidOuts, godOuts = g.godOuts })
	end
	return out
end

function TownGodsService.init()
	if not (G and G.ENABLED and SP and SP.ENABLED and Config.FUKUOKA_TOWN.ENABLED and ST.ENABLED) then
		return
	end
	for _, pair in ipairs({ { GOD_GROUP, BODY_GROUP }, { GOD_GROUP, GOD_GROUP } }) do
		pcall(function()
			if not PhysicsService:IsCollisionGroupRegistered(pair[1]) then
				PhysicsService:RegisterCollisionGroup(pair[1])
			end
			if not PhysicsService:IsCollisionGroupRegistered(pair[2]) then
				PhysicsService:RegisterCollisionGroup(pair[2])
			end
			PhysicsService:CollisionGroupSetCollidable(pair[1], pair[2], false)
		end)
	end
	SmashCombatService.setTownHooks(onLaunch, onHit)
	SmashCombatService.setWandererHook(onStruck, canChallenge)
	Players.PlayerRemoving:Connect(function(player)
		for _, god in ipairs(gods) do
			if god.kid == player then
				endFight(god, nil)
			end
		end
		rematchAt[player] = nil
	end)
	-- 街ができて、地面に光が当たるようになってから出す（読みこみで待つことがあるので、別の流れで）
	task.spawn(function()
		local t0 = os.clock()
		while not (FukuokaTown.toWorld(0, 0)) and os.clock() - t0 < 60 do
			task.wait(1)
		end
		task.wait(3)
		for _, def in ipairs(G.GODS) do
			spawnGod(def)
		end
	end)
end

return TownGodsService
