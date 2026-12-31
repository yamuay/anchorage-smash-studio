-- TOWN-ROBOT-001: ショッピングモール（Town13Mall）の広場に立つ、オリジナルの大きなロボ「ナカマル」（Config.TOWN_ROBOT の説明を見る）。
-- Ryota 2026-12-09「…ガンダムも配置してください。ガンダムも1発攻撃したら動いてプレイヤーと対戦できるようにして」。
-- 実在のロボット作品は形・名前・色をまねると権利にふれる（Roblox の規約にも）ので、オリジナルのロボにした:
--   オレンジと濃い灰色の体・丸いヘルメットに横 1 本のミント色の目・頭の上に短いアンテナ 1 本・胸の丸いランプ・背中の箱。
-- ふだん: 台の上で北（南の道の側）を向いて止まっている（体は Anchored・名前札の下に「当てると動きだす！」）。
-- 街のモンコンの子が技を 1 発当てると（SmashCombatService の wandererStruck）: 目が光って「ピピッ…起動！」→ WAKE 秒あとから、その子と 1 対 1。
--   ・組は SmashCombatService.addTownGroup（子とロボだけが当たる・ほかの子の技は当たらない・神さまの総攻撃や街のスパーとは同時にしない）。
--   ・打つのは神さま・コーチと同じ SparCoach（合図の黄色いふちと「！」・すき・ガード）。1 発のダメージ・ふっとび・届く距離は §8-SMASH のまま。
--   ・強くふっとばした回数（街の戦いと同じ強さの決まり）: ロボ ROBOT_OUTS 回で子の勝ち・子 KID_OUTS 回でロボの勝ち・DURATION 秒で時間切れ。
--   ・おしまい: 勝ち負け・時間切れ・モンコンを外した・街を出た・たおれた・遠くへにげた・屋根の上・水に長くいた。
--   おしまいのあと: ひとこと → 白いけむりで台へもどり、北を向いて止まる（REST 秒）→ また当てられる。
-- 保存しない（アンカレP も入れない）。クライアントから来る新しい通信はない（技は今までの CombatAttack だけ）。だれと勝負するか・勝ち負けはサーバーが決める。
-- 見た目: Config.TOWN_ROBOT.MODEL（Blender で作ったロボの部品の Model・assets/blender/town13_robot_kit.py）があれば、その部品を体の箱に付ける。
--   無い・読みこめないときは、ここで箱と玉で作った同じ色の体のまま出す。体は人の大きさで作って、Model:ScaleTo(SCALE) で大きくする。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local PhysicsService = game:GetService("PhysicsService")
local InsertService = game:GetService("InsertService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local TownScale = require(Shared.TownScale) -- TOWN-REAL1X-001
local Remotes = require(Shared.Remotes)
local HeroLook = require(Shared.HeroLook) -- HERO-CHARS-001
local Arena = require(Shared.Arena)
local Town13Layout = require(Shared.Town13Layout)

local SmashCombatService = require(script.Parent.SmashCombatService)
local StreetFightService = require(script.Parent.StreetFightService)
local TownSparService = require(script.Parent.TownSparService)
local CoachDummy = require(script.Parent.CoachDummy)
local SparCoach = require(script.Parent.SparCoach)
local BodyMotion = require(script.Parent.BodyMotion)
local FukuokaTown = require(script.Parent.FukuokaTown)
local Town13Mall = require(script.Parent.Town13Mall)
local RealAreas = require(script.Parent.RealAreas) -- TOWN-REALMAP-001

local R = Config.TOWN_ROBOT
local SP = Config.SPAR
local C = Config.SMASH.COMBAT
local ST = Config.FUKUOKA_TOWN.STREET

local ROBOT_GROUP = "TownSparCoach" -- 神さま・街のスパーのコーチと同じ組（人の体とぶつからない）
local BODY_GROUP = "PlayerBodies"
local WALK_ANIM = "rbxassetid://507777826" -- Roblox の R15 の標準の歩く動き（神さまと同じ）

local TownRobotService = {}

-- ROBOT-GIANT-FIT-001: 実寸の街で 1 倍と 13 倍を切りかえられるときは、ロボを 13 倍の子と同じ大きさにして、13 倍の子とだけ勝負する。
-- BODY = 体の倍率（ScaleTo）。K = 1 倍の子に合わせて決めた距離・速さ（Config の CHASE_* / LEAP_* など）にかける倍率
local SIZE = TownScale.SIZE
local GIANT_ONLY = R ~= nil and R.FIT_GIANT == true and SIZE ~= nil
local BODY = if GIANT_ONLY then (SIZE.GIANT :: number) * (R.FIT_GIANT_HEIGHT or 1) else (R and R.SCALE or 2)
local K = if GIANT_ONLY then (SIZE.GIANT :: number) else 1
local GIANT_TELL_GAP = 8 -- 同じ子に続けて知らせない秒
local UI_K = BODY / 2 -- 名前札・ふきだし・光は、もとの 2 倍の体に合わせて決めた数なので、その比で大きくする

-- 子が 13 倍の体か（StreetFightService の giantOf と同じ見方）
local function isGiant(player): boolean
	local char = typeof(player) == "Instance" and player:IsA("Player") and player.Character
	return char ~= nil and char:GetScale() > 1.5
end

-- 体の足のうらの高さ（根の位置 − 腰の高さ − 根の半分）
local function footY(model: Model?): number?
	local root = model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	if not (root and humanoid) then
		return nil
	end
	return root.Position.Y - humanoid.HipHeight - root.Size.Y / 2
end

-- ---- 体（人の大きさ・足のうらが y = 0・前は -Z）-------------------------------------------------------------
local ORANGE = Color3.fromRGB(240, 130, 40)
local CHARCOAL = Color3.fromRGB(58, 62, 70)
local STEEL = Color3.fromRGB(150, 156, 164)
local MINT = Color3.fromRGB(110, 230, 205)
local CREAM = Color3.fromRGB(238, 234, 222)
local AMBER = Color3.fromRGB(255, 200, 90)
local EYE_IDLE = Color3.fromRGB(70, 120, 112) -- 止まっているときの目（暗いミント）

local ROOT_Y = 2.15 -- 根の箱のまん中（= Root の関節）
local ROOT_SIZE = Vector3.new(2, 2, 1)

-- R15 の部品: 名前 = { 大きさ, まん中, 色, 材質 }
local PARTS = {
	LowerTorso = { Vector3.new(1.5, 0.6, 0.9), Vector3.new(0, 2.25, 0), CHARCOAL },
	UpperTorso = { Vector3.new(2.0, 1.15, 1.15), Vector3.new(0, 3.05, 0), ORANGE },
	Head = { Vector3.new(0.95, 0.85, 0.95), Vector3.new(0, 4.05, 0), CHARCOAL },
	LeftUpperArm = { Vector3.new(0.55, 0.75, 0.55), Vector3.new(-1.3, 3.05, 0), CHARCOAL },
	LeftLowerArm = { Vector3.new(0.62, 0.72, 0.62), Vector3.new(-1.3, 2.32, 0), ORANGE },
	LeftHand = { Vector3.new(0.62, 0.5, 0.6), Vector3.new(-1.3, 1.72, 0), CHARCOAL },
	RightUpperArm = { Vector3.new(0.55, 0.75, 0.55), Vector3.new(1.3, 3.05, 0), CHARCOAL },
	RightLowerArm = { Vector3.new(0.62, 0.72, 0.62), Vector3.new(1.3, 2.32, 0), ORANGE },
	RightHand = { Vector3.new(0.62, 0.5, 0.6), Vector3.new(1.3, 1.72, 0), CHARCOAL },
	LeftUpperLeg = { Vector3.new(0.62, 0.85, 0.68), Vector3.new(-0.45, 1.55, 0), CHARCOAL },
	LeftLowerLeg = { Vector3.new(0.76, 0.8, 0.82), Vector3.new(-0.45, 0.73, 0), ORANGE },
	LeftFoot = { Vector3.new(0.8, 0.33, 1.15), Vector3.new(-0.45, 0.165, -0.12), CHARCOAL },
	RightUpperLeg = { Vector3.new(0.62, 0.85, 0.68), Vector3.new(0.45, 1.55, 0), CHARCOAL },
	RightLowerLeg = { Vector3.new(0.76, 0.8, 0.82), Vector3.new(0.45, 0.73, 0), ORANGE },
	RightFoot = { Vector3.new(0.8, 0.33, 1.15), Vector3.new(0.45, 0.165, -0.12), CHARCOAL },
}
-- ぶつかる部品（ほかは CanCollide を切る。コーチ・神さまと同じく、体のまん中と頭だけ）
local SOLID = { LowerTorso = true, UpperTorso = true, Head = true }

-- 関節: 名前 = { 親, 子, 位置 }（R15 の標準の名前なので、BodyMotion の技の動きがそのまま使える）
local JOINTS = {
	Root = { "HumanoidRootPart", "LowerTorso", Vector3.new(0, ROOT_Y, 0) },
	Waist = { "LowerTorso", "UpperTorso", Vector3.new(0, 2.5, 0) },
	Neck = { "UpperTorso", "Head", Vector3.new(0, 3.62, 0) },
	LeftShoulder = { "UpperTorso", "LeftUpperArm", Vector3.new(-1.05, 3.38, 0) },
	LeftElbow = { "LeftUpperArm", "LeftLowerArm", Vector3.new(-1.3, 2.68, 0) },
	LeftWrist = { "LeftLowerArm", "LeftHand", Vector3.new(-1.3, 1.96, 0) },
	RightShoulder = { "UpperTorso", "RightUpperArm", Vector3.new(1.05, 3.38, 0) },
	RightElbow = { "RightUpperArm", "RightLowerArm", Vector3.new(1.3, 2.68, 0) },
	RightWrist = { "RightLowerArm", "RightHand", Vector3.new(1.3, 1.96, 0) },
	LeftHip = { "LowerTorso", "LeftUpperLeg", Vector3.new(-0.45, 1.97, 0) },
	LeftKnee = { "LeftUpperLeg", "LeftLowerLeg", Vector3.new(-0.45, 1.12, 0) },
	LeftAnkle = { "LeftLowerLeg", "LeftFoot", Vector3.new(-0.45, 0.33, 0) },
	RightHip = { "LowerTorso", "RightUpperLeg", Vector3.new(0.45, 1.97, 0) },
	RightKnee = { "RightUpperLeg", "RightLowerLeg", Vector3.new(0.45, 1.12, 0) },
	RightAnkle = { "RightLowerLeg", "RightFoot", Vector3.new(0.45, 0.33, 0) },
}

-- 箱の体の飾り（Blender の部品が無いとき）: { 付ける部品, 形, 大きさ, まん中, 色, 名前?, 光る?, 回す向き? }
local BALL, BLOCK, CYL = Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder
local DECO = {
	-- 頭: 丸いヘルメット・横 1 本の目・耳のまる・短いアンテナ 1 本
	{ "Head", BALL, Vector3.new(1.08, 1.08, 1.08), Vector3.new(0, 4.16, 0.02), ORANGE },
	{ "Head", BLOCK, Vector3.new(0.86, 0.2, 0.14), Vector3.new(0, 4.08, -0.5), EYE_IDLE, "Eye", true },
	{ "Head", CYL, Vector3.new(0.16, 0.38, 0.38), Vector3.new(-0.55, 4.08, 0), CREAM },
	{ "Head", CYL, Vector3.new(0.16, 0.38, 0.38), Vector3.new(0.55, 4.08, 0), CREAM },
	{ "Head", BLOCK, Vector3.new(0.06, 0.42, 0.06), Vector3.new(0.22, 4.82, 0.05), STEEL },
	{ "Head", BALL, Vector3.new(0.14, 0.14, 0.14), Vector3.new(0.22, 5.05, 0.05), AMBER, "Tip", true },
	-- 胸と背中: 胸の板・丸いランプ・肩のまる・背中の箱と 2 本のつつ
	{ "UpperTorso", BLOCK, Vector3.new(1.7, 0.62, 0.16), Vector3.new(0, 3.22, -0.6), CREAM },
	{ "UpperTorso", CYL, Vector3.new(0.1, 0.42, 0.42), Vector3.new(0, 3.18, -0.7), EYE_IDLE, "Lamp", true, CFrame.Angles(0, math.pi / 2, 0) },
	{ "UpperTorso", BLOCK, Vector3.new(1.3, 0.9, 0.4), Vector3.new(0, 3.1, 0.76), CHARCOAL },
	{ "UpperTorso", CYL, Vector3.new(0.5, 0.2, 0.2), Vector3.new(-0.38, 2.75, 0.86), STEEL, nil, false, CFrame.Angles(0, 0, math.pi / 2) },
	{ "UpperTorso", CYL, Vector3.new(0.5, 0.2, 0.2), Vector3.new(0.38, 2.75, 0.86), STEEL, nil, false, CFrame.Angles(0, 0, math.pi / 2) },
	{ "LeftUpperArm", BALL, Vector3.new(0.86, 0.86, 0.86), Vector3.new(-1.32, 3.36, 0), ORANGE },
	{ "RightUpperArm", BALL, Vector3.new(0.86, 0.86, 0.86), Vector3.new(1.32, 3.36, 0), ORANGE },
	-- こしの帯・ひざの板・つま先
	{ "LowerTorso", BLOCK, Vector3.new(1.56, 0.16, 0.96), Vector3.new(0, 2.42, 0), ORANGE },
	{ "LeftLowerLeg", BLOCK, Vector3.new(0.5, 0.36, 0.12), Vector3.new(-0.45, 1.0, -0.44), CREAM },
	{ "RightLowerLeg", BLOCK, Vector3.new(0.5, 0.36, 0.12), Vector3.new(0.45, 1.0, -0.44), CREAM },
	{ "LeftFoot", BLOCK, Vector3.new(0.82, 0.2, 0.3), Vector3.new(-0.45, 0.12, -0.62), ORANGE },
	{ "RightFoot", BLOCK, Vector3.new(0.82, 0.2, 0.3), Vector3.new(0.45, 0.12, -0.62), ORANGE },
	-- うでのガード（前うでの外がわの板）
	{ "LeftLowerArm", BLOCK, Vector3.new(0.14, 0.6, 0.5), Vector3.new(-1.64, 2.34, 0), CREAM },
	{ "RightLowerArm", BLOCK, Vector3.new(0.14, 0.6, 0.5), Vector3.new(1.64, 2.34, 0), CREAM },
}

local function newPart(name: string, shape: Enum.PartType, size: Vector3, center: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = CFrame.new(center) -- 円柱は x の向き（横）。ほかの向きは DECO の 8 番目で回す
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Anchored = false
	return p
end

local function weld(main: BasePart, piece: BasePart)
	piece.Anchored = false
	piece.CanCollide, piece.CanTouch, piece.CanQuery = false, false, false
	piece.Massless = true
	piece.CastShadow = true
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = main, piece
	w.Parent = piece
	piece.Parent = main
end

-- Blender の部品（Config.TOWN_ROBOT.MODEL）を読む。部品の名前は「<R15 の部品の名前>__<色の名前>」（例 LeftLowerArm__orange）。
-- 基準点はロボの足もと（Blender の原点）で、人の大きさのまま。読めなければ nil（箱の飾りを使う）
local MESH_COLORS = { orange = ORANGE, charcoal = CHARCOAL, steel = STEEL, cream = CREAM, eye = EYE_IDLE, amber = AMBER, hero = Color3.new(1, 1, 1) } -- hero = 色も質感も画像（SurfaceAppearance）の部品（HERO-CHARS-001）
-- HERO-CHARS-001: 画像つきの見本（HeroLooks.Robot）の体 15・目 2・足もとの目印を写す。そろわなければ nil（前の部品 R.MODEL を使う）
local function cloneHeroLook(): Instance?
	local names = { "Head__eye", "UpperTorso__eye", "Origin_Marker_TownRobot" }
	for name in pairs(PARTS) do
		table.insert(names, name .. "__hero")
	end
	local copy, why = HeroLook.clone("Robot", names)
	if why then
		warn("[TownRobotService] HeroLooks.Robot を使わない（前の部品で出す）: " .. why)
	end
	return copy and copy.container
end
local meshTemplate = nil
local meshTried = false
local function loadMeshes()
	if meshTried then
		return meshTemplate
	end
	meshTried = true
	local hero = cloneHeroLook()
	if not (hero or R.MODEL) then
		return nil
	end
	local ok, container = pcall(function()
		return if hero then hero else InsertService:LoadAsset(R.MODEL)
	end)
	if not ok or not container then
		warn("[TownRobotService] ロボの部品を読みこめない（箱の体で出す）: " .. tostring(container))
		return nil
	end
	local marker = nil -- 足もとの目印（Origin_Marker_TownRobot）
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("BasePart") and string.find(d.Name, "^Origin_Marker") then
			marker = d
		end
	end
	if not marker then
		warn("[TownRobotService] ロボの部品に足もとの目印が無い（箱の体で出す）")
		container:Destroy()
		return nil
	end
	local list = {}
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("MeshPart") and d ~= marker then
			local owner, color = string.match(d.Name, "^(%w+)__(%w+)")
			if owner and PARTS[owner] and MESH_COLORS[color] then
				for _, ch in ipairs(d:GetChildren()) do
					if not (color == "hero" and ch:IsA("SurfaceAppearance")) then
						ch:Destroy()
					end
				end
				-- 取りこんだ FBX は上下の軸で 180 度回っている（assets/studio/build_town13.luau と同じ戻し方）。位置は足もとの目印から
				table.insert(list, { owner = owner, color = color, part = d, cf = CFrame.Angles(0, math.pi, 0) * (d.CFrame - marker.Position) })
			end
		end
	end
	if #list < 15 then
		warn("[TownRobotService] ロボの部品が足りない（箱の体で出す）: " .. #list)
		container:Destroy()
		return nil
	end
	meshTemplate = { list = list, container = container }
	return meshTemplate
end

local function buildModel(): Model
	local model = Instance.new("Model")
	model.Name = "TownRobot"
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = ROOT_SIZE
	root.Transparency = 1
	root.CanCollide = false
	root.CFrame = CFrame.new(0, ROOT_Y, 0)
	root.Parent = model
	model.PrimaryPart = root
	local byName = { HumanoidRootPart = root }
	local meshes = loadMeshes()
	for name, info in pairs(PARTS) do
		local p = newPart(name, BLOCK, info[1], info[2], info[3])
		p.CanCollide = SOLID[name] == true
		p.CanQuery, p.CanTouch = true, true
		p.CastShadow = true
		if meshes then
			p.Transparency = 1 -- 見た目は Blender の部品。箱は当たりと関節だけ
		end
		p.Parent = model
		byName[name] = p
	end
	for jointName, info in pairs(JOINTS) do
		local p0, p1 = byName[info[1]], byName[info[2]]
		local at = CFrame.new(info[3])
		local m = Instance.new("Motor6D")
		m.Name = jointName
		m.Part0, m.Part1 = p0, p1
		m.C0 = p0.CFrame:ToObjectSpace(at)
		m.C1 = p1.CFrame:ToObjectSpace(at)
		m.Parent = p1
	end
	if meshes then
		for _, e in ipairs(meshes.list) do
			local piece = e.part:Clone()
			piece.Name = if e.color == "eye" then "Eye" else e.owner .. "_" .. e.color
			piece.Color = MESH_COLORS[e.color]
			piece.Material = if e.color == "steel" then Enum.Material.Metal elseif e.color == "eye" then Enum.Material.Neon else Enum.Material.SmoothPlastic
			piece.TextureID = ""
			piece.CFrame = e.cf
			weld(byName[e.owner], piece)
		end
	else
		for _, d in ipairs(DECO) do
			local piece = newPart(d[6] or (d[1] .. "_Deco"), d[2], d[3], d[4], d[5])
			if d[7] then
				piece.Material = Enum.Material.Neon
			end
			if d[8] then
				piece.CFrame = CFrame.new(d[4]) * d[8]
			end
			weld(byName[d[1]], piece)
		end
	end
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.AutomaticScalingEnabled = false
	humanoid.HipHeight = ROOT_Y - ROOT_SIZE.Y / 2
	Instance.new("Animator").Parent = humanoid
	humanoid.Parent = model
	model:ScaleTo(BODY)
	humanoid.HipHeight = (ROOT_Y - ROOT_SIZE.Y / 2) * BODY -- ScaleTo のあとも、根の箱の下から足のうらまで
	return model
end

-- ---- 状態 -----------------------------------------------------------------------------------------------
-- robot = { fighter, model, home (足もとの世界の位置), state = "statue"|"wake"|"fight"|"rest", bout, leap（ROBOT-CHASE-001: とんでいるジャンプの印） }
-- bout = { kid, kidOuts, robotOuts, endsAt, farFor, stuckFor, awayFor, lostFor, kidFlewAt, flewAt, over, brain, paused,
--          chaseFor, leapAt, leaping }（chaseFor・leapAt・leaping は ROBOT-CHASE-001 の大ジャンプ）
local robot = nil
local rematchAt = {} -- [kid] = この時刻まで、また勝負を始めない
local toldGiantAt = {} -- ROBOT-GIANT-FIT-001: [kid] = 「大きくなると勝負できるよ」を前に知らせた時刻

local function notice(player, text)
	if typeof(player) == "Instance" and player.Parent then
		Remotes.Ui:FireClient(player, "notice", text)
	end
end

local function rootOf(player)
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function setGroup(model: Model, group: string)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end
end

local function puff(position: Vector3)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = CFrame.new(position)
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	e.Transparency = NumberSequence.new(0.2, 1)
	e.Size = NumberSequence.new(3 * UI_K, 8 * UI_K) -- ROBOT-GIANT-FIT-001: 体に合わせた大きさのけむり
	e.Lifetime = NumberRange.new(0.6, 1)
	e.Speed = NumberRange.new(4 * UI_K, 8 * UI_K)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = p
	p.Parent = Workspace
	e:Emit(30)
	task.delay(1.5, function()
		p:Destroy()
	end)
end

local function headOf(): BasePart?
	return robot and robot.model and robot.model:FindFirstChild("Head") :: BasePart?
end

local function say(text: string, seconds: number)
	local head = headOf()
	if not head then
		return
	end
	local old = head:FindFirstChild("RobotSay")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "RobotSay"
	gui.Adornee = head
	gui.Size = UDim2.fromOffset(180, 40)
	gui.StudsOffset = Vector3.new(0, 4.4 * UI_K, 0)
	gui.MaxDistance = 100 * UI_K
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

-- 名前札（CoachDummy が付ける）を大きい頭の上へ上げ、下に「当てると動きだす！」を足す
local function setHint(on: boolean)
	local head = headOf()
	local tag = head and head:FindFirstChild("CoachTag") :: BillboardGui?
	if not tag then
		return
	end
	local hint = tag:FindFirstChild("Hint") :: TextLabel?
	if not hint then
		tag.Size = UDim2.fromOffset(130, 52)
		tag.StudsOffset = Vector3.new(0, 3.4 * UI_K, 0)
		tag.MaxDistance = 80 * UI_K
		local label = tag:FindFirstChildOfClass("TextLabel")
		if label then
			label.Size = UDim2.fromScale(1, 0.62)
		end
		local h = Instance.new("TextLabel")
		h.Name = "Hint"
		h.Size = UDim2.fromScale(1, 0.38)
		h.Position = UDim2.fromScale(0, 0.62)
		h.BackgroundTransparency = 1
		h.Text = if GIANT_ONLY then R.TEXT.hint_giant else R.TEXT.hint
		h.TextColor3 = Color3.fromRGB(255, 255, 255)
		h.TextStrokeTransparency = 0.3
		h.Font = Enum.Font.SourceSansBold
		h.TextScaled = true
		h.Parent = tag
		hint = h
	end
	if hint then
		hint.Visible = on
	end
end

-- 目と胸のランプを光らせる・消す（見た目だけ）
local function setEyes(on: boolean)
	if not (robot and robot.model) then
		return
	end
	for _, d in ipairs(robot.model:GetDescendants()) do
		if d:IsA("BasePart") and (d.Name == "Eye" or d.Name == "Lamp") then
			d.Color = if on then MINT else EYE_IDLE
			local light = d:FindFirstChild("RobotGlow")
			if on and not light and d.Name == "Eye" then
				local l = Instance.new("PointLight")
				l.Name = "RobotGlow"
				l.Color = MINT
				l.Range = math.min(60, 10 * UI_K)
				l.Brightness = 2
				l.Parent = d
			elseif not on and light then
				light:Destroy()
			end
		end
	end
end

local function humanoidOf(): Humanoid?
	return robot and robot.model and robot.model:FindFirstChildOfClass("Humanoid")
end

local function rootPart(): BasePart?
	return robot and robot.model and robot.model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- 台の上の、北を向いた立ち方（根の箱の位置）
local function homeCFrame(): CFrame
	local p = robot.home + Vector3.new(0, ROOT_Y * BODY, 0)
	return CFrame.lookAt(p, p + Vector3.new(0, 0, 1)) -- 街の北（-z）= Roblox の +Z
end

-- 像にもどす（台の上で止まる・体を固定）
local function toStatue()
	local root = rootPart()
	local humanoid = humanoidOf()
	if not (root and humanoid) then
		return
	end
	SmashCombatService.stopFlight(robot.fighter) -- 飛んでいる途中の力・戻し処理を消してから固定する
	robot.leap = nil -- ROBOT-CHASE-001: 古いジャンプが、台の固定をとかないように
	SmashCombatService.setUntouchable(robot.fighter, false)
	root.AssemblyLinearVelocity = Vector3.zero
	humanoid.PlatformStand = false
	humanoid.WalkSpeed = 0
	robot.model:PivotTo(homeCFrame())
	root.Anchored = true
	robot.state = "statue"
	SmashCombatService.resetFighter(robot.fighter)
	SmashCombatService.setWanderer(robot.fighter, true)
	setEyes(false)
	setHint(true)
end

local walkTrack = nil
local function animateWalk()
	local root = rootPart()
	local humanoid = humanoidOf()
	if not (root and humanoid) then
		return
	end
	if not walkTrack then
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if not animator then
			return
		end
		local a = Instance.new("Animation")
		a.AnimationId = WALK_ANIM
		local ok, track = pcall(function()
			return animator:LoadAnimation(a)
		end)
		if not (ok and track) then
			return
		end
		track.Priority = Enum.AnimationPriority.Movement
		track.Looped = true
		walkTrack = track
	end
	local speed = flat(root.AssemblyLinearVelocity).Magnitude
	local moving = speed > 1.5 and not humanoid.PlatformStand and not root.Anchored and humanoid.FloorMaterial ~= Enum.Material.Air
	if moving and not walkTrack.IsPlaying then
		walkTrack:Play(0.2)
	elseif not moving and walkTrack.IsPlaying then
		walkTrack:Stop(0.2)
	end
	if moving then
		walkTrack:AdjustSpeed(math.clamp(speed / (16 * BODY / 2), 0.5, 1.4)) -- ROBOT-GIANT-FIT-001: 大きい体は 1 秒に進む体の数で
	end
end

-- 子のまわりの、立てる所（子の足もとと同じくらいの高さ・屋根や台の上でない・水でない）。なければ nil
-- lead: 探すまん中を子の位置からずらす分（ROBOT-CHASE-001: 走っている子の、ジャンプがおりるころの位置。省略は 0）
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function spotNear(kid: Player, dist: number, lead: Vector3?): Vector3?
	local hrp = rootOf(kid)
	if not hrp then
		return nil
	end
	local list = { robot.model }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = list
	local look = flat(hrp.CFrame.LookVector)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	local dirs = { look }
	local a0 = math.random() * math.pi * 2
	for i = 0, 7 do
		local a = a0 + i * math.pi / 4
		table.insert(dirs, Vector3.new(math.cos(a), 0, math.sin(a)))
	end
	-- ROBOT-GIANT-FIT-001: 子の足もとの高さから調べる（13 倍の子は根が足もとから約 39 studs 上なので、根から 3 引くのでは床にとどかない）。
	-- 調べる高さの幅は K 倍（1 倍の子のときは前と同じ: 足もとの 9 上から 14 下へ・足もととの差 2.5 まで）
	local foot = if GIANT_ONLY and kid.Character then footY(kid.Character) else nil
	foot = foot or (hrp.Position.Y - 3 * K) -- 1 倍の勝負（FIT_GIANT なし）は前と同じ見方（Codex A1 P2）
	for _, dir in ipairs(dirs) do
		local base = hrp.Position + (lead or Vector3.zero) + dir * dist
		local hit = Workspace:Raycast(Vector3.new(base.X, foot + 9 * K, base.Z), Vector3.new(0, -14 * K, 0), rayParams)
		if hit and math.abs(hit.Position.Y - foot) < 2.5 * K and hit.Position.Y <= FukuokaTown.landAt(hit.Position) + 1.5
			and not FukuokaTown.inWater(hit.Position + Vector3.new(0, 2, 0))
			and Arena.inTown(hit.Position) then
			return hit.Position
		end
	end
	return nil
end

local function popTo(spot: Vector3, kid: Player)
	local root = rootPart()
	local hrp = rootOf(kid)
	if not (root and hrp) then
		return
	end
	puff(root.Position)
	root.AssemblyLinearVelocity = Vector3.zero
	local y = spot.Y + ROOT_Y * BODY
	robot.model:PivotTo(CFrame.lookAt(Vector3.new(spot.X, y, spot.Z), Vector3.new(hrp.Position.X, y, hrp.Position.Z)))
	puff(spot + Vector3.new(0, 3, 0))
	robot.lastPos = nil
end

-- ROBOT-CHASE-001: 大ジャンプで子の近くへ（spot は spotNear の足もと）。体を固定して山なりに動かし、おりたら固定をとく。
-- とんでいる間（bout.leaping）は watch がはぐれ・にげたを数えず、brain は打たない。勝負が終わったら、その場で止める
-- 大ジャンプの固定をとく（leapTo の finish・endBout から。ジャンプ中でなければ何もしない）
local function releaseLeap()
	if not robot.leap then
		return
	end
	robot.leap = nil
	SmashCombatService.setUntouchable(robot.fighter, false)
	local root = rootPart()
	if root and root.Anchored then
		root.Anchored = false
		pcall(function()
			root:SetNetworkOwner(nil) -- 固定をとくと持ち主が自動にもどるので、サーバーにもどす（ふっとび・MoveTo が効くように）
		end)
	end
end

local function leapTo(bout, spot: Vector3, kid: Player)
	local root = rootPart()
	local humanoid = humanoidOf()
	-- 勝負の最中（目が光って打ち始めたあと）だけ。起動の演出中・休み・像のときはとばない（Codex A1 P1）
	if robot.bout ~= bout or bout.over or robot.state ~= "fight" or not (root and humanoid) or humanoid.PlatformStand or root.Anchored then
		return
	end
	bout.leaping = true
	if robot.brain then
		robot.brain.hold(R.LEAP_TIME + 0.8) -- おりてすぐは打たない（不意打ちにしない）
	end
	SmashCombatService.stopFlight(robot.fighter)
	SmashCombatService.setUntouchable(robot.fighter, true) -- 固定している間は、ふっとばせないので技も当てない（Codex A1 P1）
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
	-- このジャンプの印。endBout・toStatue が先に固定をといたら（robot.leap が変わったら）、古いジャンプは固定にさわらない（見直し 2 回目）
	local token = {}
	robot.leap = token
	-- おりた・やめた、どちらでも: このジャンプでかけた固定だけをとき、物理をサーバーにもどす（台にもどす固定は toStatue がする）
	local function finish()
		bout.leaping = false
		if robot.leap ~= token then
			return
		end
		releaseLeap()
	end
	local from = root.Position
	local to = Vector3.new(spot.X, spot.Y + ROOT_Y * BODY, spot.Z)
	local height = math.clamp(flat(to - from).Magnitude * 0.25, R.LEAP_HEIGHT * UI_K, R.LEAP_HEIGHT_MAX * UI_K) -- ROBOT-GIANT-FIT-001: 山の高さはロボの体に合わせる
	puff(from - Vector3.new(0, ROOT_Y * BODY - 1, 0))
	say(R.TEXT.chase_say, 1.2)
	local t0 = os.clock()
	while true do
		if robot.bout ~= bout or bout.over or not robot.model.Parent or robot.state ~= "fight" then
			finish() -- 勝負が終わった（「またね」のあと、けむりで台へもどる）。空中で止めたままにしない
			return
		end
		local a = math.min(1, (os.clock() - t0) / R.LEAP_TIME)
		local p = from:Lerp(to, a) + Vector3.new(0, 4 * height * a * (1 - a), 0)
		local hrp = rootOf(kid)
		local look = if hrp then hrp.Position else to
		local face = flat(look - p)
		robot.model:PivotTo(if face.Magnitude > 0.1 then CFrame.lookAt(p, p + face) else CFrame.new(p) * root.CFrame.Rotation)
		if a >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
	finish()
	puff(spot + Vector3.new(0, 1, 0))
	bout.lastPos = nil
	bout.lostFor = 0
end

-- 勝負のおしまい（outcome: "win" | "lose" | "time" | "off" | nil = 結果なしで「またね」）
local function endBout(bout, outcome: string?)
	if bout.over then
		return
	end
	bout.over = true
	releaseLeap() -- ROBOT-CHASE-001: とんでいる途中なら、ここで固定をとく（あとで再開した古いジャンプは、もう固定にさわらない）
	local kid = bout.kid
	SmashCombatService.clearTownPair(kid)
	SmashCombatService.setTownWaiting(robot.fighter, false)
	if kid.Parent then
		kid:SetAttribute("GodRaid", nil) -- 画面の「コーチをよぶ」をかくす印（神さまと同じ・保存しない）
	end
	if kid.Parent and StreetFightService.isActive(kid) then
		StreetFightService.resetOuts(kid) -- 街のモンコンは着けたまま。のこりは はじめから
		-- TOWN-REAL1X-002: 表示（のこり ●○ か、実寸の街の HP）は resetOuts が送る
	end
	rematchAt[kid] = os.clock() + R.REMATCH_WAIT
	local T = R.TEXT
	local line = if outcome == "win" then T.win_say elseif outcome == "lose" then T.lose_say elseif outcome == "time" then T.time_say else T.bye_say
	if outcome == "win" then
		notice(kid, T.win)
	elseif outcome == "lose" then
		notice(kid, string.format(T.lose, bout.robotOuts))
	elseif outcome == "time" then
		notice(kid, string.format(T.time, bout.robotOuts))
	elseif outcome ~= "off" then
		notice(kid, T.bye)
	end
	robot.bout = nil
	robot.brain = nil
	robot.state = "rest"
	SmashCombatService.resetFighter(robot.fighter)
	-- すぐに「歩いている代役」にもどす（組のないロボの、出しかけの技がだれにも当たらないように。休みのあいだは canChallenge が勝負にしない）
	SmashCombatService.setWanderer(robot.fighter, true)
	say(line, 2.5)
	local humanoid = humanoidOf()
	local root = rootPart()
	if humanoid and root then
		humanoid.WalkSpeed = 0
		humanoid:MoveTo(root.Position)
	end
	task.delay(0.6, function()
		if robot.state == "rest" and robot.model.Parent then
			BodyMotion.play(robot.model, "wai")
		end
	end)
	-- おじぎのあと、白いけむりで台へもどり、REST 秒たったら、また当てられる
	task.delay(2.8, function()
		if robot.state ~= "rest" then
			return
		end
		local r = rootPart()
		if r then
			puff(r.Position)
		end
		toStatue()
		robot.state = "rest" -- 休みのあいだは当たっても勝負にしない（canChallenge が見る）
		setHint(false)
		puff(robot.home + Vector3.new(0, 3, 0))
		task.delay(math.max(0, R.REST - 2.8), function()
			if robot.state == "rest" then
				robot.state = "statue"
				setHint(true)
			end
		end)
	end)
end

local function strongEnough(power: number): boolean
	return power >= C.KB.smashKick * C.KB_SCALE_TOWN * ST.LAUNCH_POWER_RATIO
end

local function onLaunch(victim, power)
	local bout = robot and robot.bout
	if not bout or bout.over or not strongEnough(power) then
		return
	end
	if victim == bout.kid then
		bout.kidOuts += 1
		SmashCombatService.setStreetStats(victim, nil, math.max(0, R.KID_OUTS - bout.kidOuts))
		if bout.kidOuts >= R.KID_OUTS then
			endBout(bout, "lose")
		elseif robot.brain then
			robot.brain.hold(R.BREATHER) -- 起き上がるまで打たない
		end
	elseif victim == robot.fighter then
		bout.robotOuts += 1
		if bout.robotOuts >= R.ROBOT_OUTS then
			endBout(bout, "win")
		else
			say(R.TEXT.out_say, 1.6)
			notice(bout.kid, string.format(R.TEXT.hit, R.ROBOT_OUTS - bout.robotOuts))
		end
	end
end

local function onHit(attacker, victim, gesture)
	local bout = robot and robot.bout
	if bout and not bout.over and victim == robot.fighter and attacker == bout.kid and robot.brain then
		robot.brain.noteHit(gesture)
	end
end

-- 勝負のあいだの見張り（0.5 秒ごと）
local STEP = 0.5
local function watch(bout)
	while not bout.over do
		task.wait(STEP)
		if bout.over then
			break
		end
		animateWalk()
		local kid = bout.kid
		local char = kid.Parent and kid.Character
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not (kid.Parent == Players and humanoid and humanoid.Health > 0 and hrp)
			or not StreetFightService.isActive(kid) or not Arena.inTown(hrp.Position) then
			endBout(bout, nil)
			break
		end
		-- ROBOT-GIANT-FIT-001: 13 倍の勝負なので、子が 1 倍にもどったら「またね」。水の中・時間切れの分かれ道より前に見る（Codex A1 P1）
		if GIANT_ONLY and not isGiant(kid) then
			endBout(bout, nil)
			break
		end
		local now = os.clock()
		-- 水の中: ロボは打たずに待ち、時間も止まる。AWAY_SECONDS 続いたら「またね」
		local away = FukuokaTown.inWater(hrp.Position)
		bout.paused = away
		if away then
			bout.endsAt += STEP
			bout.awayFor += STEP
			bout.chaseFor = 0 -- ROBOT-CHASE-001: 水から上がってすぐはとばない（遠いのが続けて LEAP_AFTER 秒になってから）
			if bout.awayFor >= R.AWAY_SECONDS then
				endBout(bout, nil)
				break
			end
			continue
		end
		if bout.awayFor > 0 then
			bout.kidFlewAt = now
		end
		bout.awayFor = 0
		if now >= bout.endsAt then
			endBout(bout, "time")
			break
		end
		local root = rootPart()
		local rhum = humanoidOf()
		if not (root and rhum) then
			endBout(bout, nil)
			break
		end
		local kidFlying = humanoid.PlatformStand
		if kidFlying then
			bout.kidFlewAt = now
		end
		local flying = rhum.PlatformStand
		if flying then
			bout.flewAt = now
		end
		local justFlew = now - (bout.kidFlewAt or -math.huge) < R.FLY_GRACE or now - (bout.flewAt or -math.huge) < R.FLY_GRACE
		local d = flat(root.Position - hrp.Position).Magnitude
		local dy = math.abs(root.Position.Y - hrp.Position.Y)
		if GIANT_ONLY then
			-- ROBOT-GIANT-FIT-001: 体の大きさがちがうと根の高さもちがうので、足もとの高さどうしで比べ、はばも K 倍にする
			local rf, kf = footY(robot.model), footY(char)
			if rf and kf then
				dy = math.abs(rf - kf) / K
			end
			-- 13 倍の勝負なので、子が 1 倍にもどったら（小さくなった・ひと休み）「またね」
		end
		if bout.leaping then
			continue -- ROBOT-CHASE-001: とんでいる間は、はぐれ・にげたを数えない
		end
		-- ROBOT-CHASE-001: 子が遠いまま（LEAP_AFTER 秒）なら、大ジャンプで子の近くへ（どこまでも追いかける）
		bout.chaseFor = if not flying and not kidFlying and d > R.LEAP_DIST * K then (bout.chaseFor or 0) + STEP else 0
		if robot.state == "fight" and bout.chaseFor >= R.LEAP_AFTER and now >= (bout.leapAt or 0) then
			-- 走っている子は、おりるころにいる所の近くへ（Codex A1 P1: 子は 0.9 秒で 70 studs ほど進む）。だめなら今いる所の近く
			local lead = flat(hrp.AssemblyLinearVelocity) * R.LEAP_TIME
			if lead.Magnitude > R.LEAP_LEAD_MAX * K then
				lead = lead.Unit * R.LEAP_LEAD_MAX * K
			end
			local spot = spotNear(kid, R.LEAP_NEAR * K, lead) or spotNear(kid, R.LEAP_NEAR * K)
			bout.leapAt = now + (if spot then R.LEAP_COOLDOWN else 1)
			if spot then
				bout.chaseFor = 0
				task.spawn(leapTo, bout, spot, kid)
				continue
			end
		end
		-- はぐれた（ふっとんで遠く・落ちた・水の中・前へ進めない）: けむりで子の近くへ出直す
		local moved = if bout.lastPos then (root.Position - bout.lastPos).Magnitude else 99 * K
		local stuck = not flying and not kidFlying and d > (C.REACH.jab + 1) * K and moved < 0.4 * K and dy <= C.VERTICAL + 2
		local lost = not flying and justFlew and (d > R.GIVE_UP_DIST * K or dy > C.VERTICAL + 2)
		if root.Position.Y < FukuokaTown.landAt(root.Position) - 30 or FukuokaTown.inWater(root.Position) then
			lost, bout.lostFor = true, R.STUCK_SECONDS
		end
		bout.lostFor = if stuck or lost then bout.lostFor + STEP else 0
		if bout.lostFor >= R.STUCK_SECONDS and not kidFlying and now >= (bout.retryAt or 0) then
			local spot = spotNear(kid, 6 * K)
			if spot then
				bout.lostFor = 0
				popTo(spot, kid)
				say(R.TEXT.challenge, 1.2)
				if robot.brain then
					robot.brain.hold(1.2) -- 不意打ちにしない
				end
			else
				bout.retryAt = now + 1.5
			end
		end
		bout.lastPos = root.Position
		-- 子がにげた（遠く・屋根の上）: RUN_SECONDS / STUCK_SECONDS×2 続いたら「またね」（ふっとばされてすぐは数えない）
		if not kidFlying and not justFlew and not flying then
			bout.farFor = if d > R.GIVE_UP_DIST * K then bout.farFor + STEP else 0
			bout.stuckFor = if dy > C.VERTICAL + 2 then bout.stuckFor + STEP else 0
			if bout.farFor >= R.RUN_SECONDS or bout.stuckFor >= R.STUCK_SECONDS * 2 then
				endBout(bout, nil)
				break
			end
		end
	end
end

-- この子が勝負を始められるか（技が当たる前に SmashCombatService が聞く）
local function canChallenge(attacker, fighter): boolean
	if not robot or fighter ~= robot.fighter or robot.state ~= "statue" then
		return false
	end
	if typeof(attacker) ~= "Instance" or not StreetFightService.isActive(attacker) or TownSparService.isSparring(attacker) then
		return false
	end
	if SmashCombatService.townPartner(attacker) ~= nil then
		return false -- 神さまとのけいこ・街のスパーの最中
	end
	local wait = rematchAt[attacker]
	if wait and wait > os.clock() then
		return false
	end
	local hrp = rootOf(attacker)
	if not (hrp ~= nil and Arena.inTown(hrp.Position)) then
		return false
	end
	if GIANT_ONLY and not isGiant(attacker) then
		-- ROBOT-GIANT-FIT-001: 13 倍の子とだけ勝負する。ロボのすぐそばで技を出した 1 倍の子にだけ、ときどき知らせる
		-- （この問いは技を出すたびに来るので、近さと間かくで しぼる）
		-- Codex A1 P2: この問いは届く距離・向きを調べる前に来るので、ロボの体のはしまで技がとどく近さで、ロボの方を向いている時だけ
		local root = rootPart()
		local now = os.clock()
		local toRobot = if root then flat(root.Position - hrp.Position) else Vector3.zero
		local look = flat(hrp.CFrame.LookVector)
		local edge = toRobot.Magnitude - SmashCombatService.wideExtra(robot.model, -toRobot)
		local facing = toRobot.Magnitude < 0.5 or (look.Magnitude > 0.01 and toRobot.Unit:Dot(look.Unit) >= C.CONE_DOT)
		-- Codex A2 P2: 上の階・屋根からは知らせない（足もとの高さの差が、当たる高さの差 C.VERTICAL より大きいとき）
		local rf, kf = footY(robot.model), if attacker.Character then footY(attacker.Character) else nil
		facing = facing and rf ~= nil and kf ~= nil and math.abs(rf - kf) <= C.VERTICAL
		if root and edge <= C.REACH.smashKick + 1 and facing and now - (toldGiantAt[attacker] or -math.huge) >= GIANT_TELL_GAP then
			toldGiantAt[attacker] = now
			notice(attacker, R.TEXT.need_giant)
		end
		return false
	end
	return true
end

-- 止まっているロボに技が当たった → 目が光って動きだし、その子と勝負（FIT_GIANT のときは 13 倍の子だけ・canChallenge が見る）
local function onStruck(attacker, fighter, _gesture)
	if not canChallenge(attacker, fighter) then
		return
	end
	if not SmashCombatService.addTownGroup(attacker, robot.fighter) then
		return
	end
	SmashCombatService.resetFighter(robot.fighter) -- ロボのゲージは 0 から
	local bout = {
		kid = attacker,
		kidOuts = 0,
		robotOuts = 0,
		endsAt = os.clock() + R.DURATION + R.WAKE,
		farFor = 0,
		stuckFor = 0,
		awayFor = 0,
		lostFor = 0,
	}
	robot.bout = bout
	robot.state = "wake"
	attacker:SetAttribute("GodRaid", true) -- 勝負のあいだは画面の「コーチをよぶ」をかくす（神さまと同じ印・保存しない）
	SmashCombatService.setWanderer(robot.fighter, false)
	setHint(false)
	setEyes(true)
	say(R.TEXT.wake_say, R.WAKE)
	SmashCombatService.setStreetStats(attacker, 0, R.KID_OUTS, R.KID_OUTS)
	notice(attacker, string.format(R.TEXT.start, R.ROBOT_OUTS))
	task.delay(4, function()
		if robot.bout == bout and not bout.over then
			notice(attacker, R.TEXT.stop_hint)
		end
	end)
	task.delay(R.WAKE, function()
		if robot.bout ~= bout or bout.over then
			return
		end
		local root = rootPart()
		local humanoid = humanoidOf()
		if not (root and humanoid) then
			endBout(bout, nil)
			return
		end
		SmashCombatService.stopFlight(robot.fighter) -- 固定をとく前に、残った FlyFloat の力などを消す（Codex P1）
		root.Anchored = false
		pcall(function()
			root:SetNetworkOwner(nil) -- 固定をとくと持ち主が自動にもどるので、物理をサーバーにもどす（ふっとび・MoveTo が効くように）
		end)
		humanoid.PlatformStand = false
		robot.state = "fight"
		say(R.TEXT.challenge, 1.2)
		robot.brain = SparCoach.start({
			coach = robot.fighter,
			level = R.LEVEL,
			pace = R.ATTACK_PACE,
			ready = 0.8,
			target = function()
				return bout.kid
			end,
			alive = function()
				return robot.bout == bout and robot.state == "fight" and not bout.over
			end,
			home = nil,
			canFight = function()
				return not bout.paused and not bout.over and not bout.leaping and StreetFightService.isActive(bout.kid)
			end,
			speedFor = function(dist)
				-- ROBOT-CHASE-001: はなれたら走って追う。ROBOT-GIANT-FIT-001: 13 倍の勝負は距離も速さも K 倍（近いときも表の速さの K 倍）
				if dist > R.CHASE_FROM * K then
					return R.CHASE_SPEED * K
				end
				local lv = SP.LEVEL and SP.LEVEL[R.LEVEL]
				return if K ~= 1 and lv and lv.speed then lv.speed * K else nil
			end,
			guardText = string.format(R.TEXT.guard_up, R.TEXT.name),
		})
	end)
	task.spawn(watch, bout)
end

local function spawnRobot(): boolean
	local spot = Town13Mall.ROBOT
	local ground = FukuokaTown.toWorld(spot.x, spot.z)
	if not ground then
		return false
	end
	ground += Town13Mall.offset() * TownScale.S -- MALL-MOVE-SE-001: モールといっしょに南へ（ROBOT は動かす前の数字）・TOWN-REAL1X-001: S 倍
	local ok, model = pcall(buildModel)
	if not ok then
		warn("[TownRobotService] ロボを作れない: " .. tostring(model))
		return false
	end
	robot = { home = RealAreas.robotSpot() or ground + Vector3.new(0, spot.y * TownScale.S, 0), state = "statue" }
	local fighter = CoachDummy.create(robot.home + Vector3.new(0, ROOT_Y * BODY, 0), Workspace, { model = model, tag = R.TEXT.tag })
	model.Name = "TownRobot_Nakamaru"
	fighter.Name = "nakamaru"
	setGroup(model, ROBOT_GROUP)
	robot.fighter, robot.model = fighter, model
	toStatue()
	return true
end

-- 確認用（Studio のコマンドから）: 今のロボの様子
function TownRobotService.debugState()
	local root = rootPart()
	return robot and {
		state = robot.state,
		pos = root and root.Position,
		kid = robot.bout and robot.bout.kid.Name,
		kidOuts = robot.bout and robot.bout.kidOuts,
		robotOuts = robot.bout and robot.bout.robotOuts,
	}
end

function TownRobotService.init()
	if not (R and R.ENABLED and Town13Layout.ENABLED and SP and SP.ENABLED and Config.FUKUOKA_TOWN.ENABLED and ST.ENABLED) then
		return
	end
	pcall(function()
		for _, g in ipairs({ ROBOT_GROUP, BODY_GROUP }) do
			if not PhysicsService:IsCollisionGroupRegistered(g) then
				PhysicsService:RegisterCollisionGroup(g)
			end
		end
		PhysicsService:CollisionGroupSetCollidable(ROBOT_GROUP, BODY_GROUP, false)
		PhysicsService:CollisionGroupSetCollidable(ROBOT_GROUP, ROBOT_GROUP, false)
	end)
	SmashCombatService.setTownHooks(onLaunch, onHit)
	SmashCombatService.setWandererHook(onStruck, canChallenge)
	if GIANT_ONLY then
		-- ROBOT-GIANT-FIT-001: ロボとの勝負の間は、子を 1 倍にもどさない（ほかの街の勝負は今までどおり 1 倍）
		StreetFightService.setKeepSizeInPair(function(player)
			local bout = robot and robot.bout
			return bout ~= nil and not bout.over and bout.kid == player
		end)
	end
	StreetFightService.onOff(function(player)
		local bout = robot and robot.bout
		if bout and bout.kid == player then
			endBout(bout, "off")
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local bout = robot and robot.bout
		if bout and bout.kid == player then
			endBout(bout, nil)
		end
		rematchAt[player] = nil
		toldGiantAt[player] = nil
	end)
	-- 街ができてから出す（神さまと同じ）
	task.spawn(function()
		local t0 = os.clock()
		while not FukuokaTown.toWorld(0, 0) and os.clock() - t0 < 60 do
			task.wait(1)
		end
		if FukuokaTown.isRealMap() and not RealAreas.robotSpot() then
			return -- TOWN-REALMAP-001: モールのエリアが無い時は、ロボを出さない
		end
		task.wait(3)
		spawnRobot()
	end)
end

return TownRobotService
