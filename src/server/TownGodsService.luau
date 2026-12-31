-- TOWN-GODS-001: 街を歩く神さま（Config.TOWN_GODS の説明を見る）。
-- 「アンカレッジの神々のキック」（オーナーの別のゲーム）の神さまが、1/13 の街の地区の中を歩く。
-- 街のモンコンの子が 1 体に技を当てると（SmashCombatService が wandererStruck で知らせる）、手のあいている神さまが全員、その子と勝負する（総攻撃）:
-- ・当てた神さまはすぐ。ほかは近い順に ARRIVE_GAP 秒ごとに 1 体ずつ。近い神さまは歩いて、遠い地区の神さまは白いけむりで子の近くに出る。
-- ・組は SmashCombatService.addTownGroup（子と組の神さまだけが当たる・ほかの子の技は当たらない）。打つのは子に近い ACTIVE 体だけ、ほかは輪で待つ。
-- ・打つのはジム・街のスパーと同じ SparCoach（合図の黄色いふちと「！」・すき・ガード）。1 発の強さは §8-SMASH のまま。
-- ・神さまは GOD_OUTS 回 強くふっとばされたら「まいった！」でぬける。全員ぬけたら子の勝ち。子が KID_OUTS 回ふっとばされたら神さまたちの勝ち。
--   DURATION 秒で「時間切れ」（勝った数を知らせる）。負けてもモンコンは外れない。保存するのはアンカレPだけ（倒すたびと、全員に勝ったボーナス・AnchorPService・ANCHOR-P-GODS-001）。
-- ・おしまい: 勝ち負け・時間切れ・子がモンコンを外した・街を出た・たおれた・はなれた・屋根の上・水へ入った。
--   神さまはおじぎ（ワイ）をして REST 秒休み、また歩きだす（ほかの地区から来た神さまは、白いけむりで自分の地区へ帰る）。
-- クライアントから来る新しい通信はない（技は今までの CombatAttack だけ）。だれと勝負するか・勝ち負けはサーバーが決める。
-- 神さまの物理はサーバーが持つ（CoachDummy が SetNetworkOwner(nil)）。体は人とぶつからない（当たりの組 TownSparCoach）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local PhysicsService = game:GetService("PhysicsService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local TownScale = require(Shared.TownScale) -- TOWN-REAL1X-001
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)

local SmashCombatService = require(script.Parent.SmashCombatService)
local StreetFightService = require(script.Parent.StreetFightService)
local TownSparService = require(script.Parent.TownSparService)
local CoachDummy = require(script.Parent.CoachDummy)
local CoachLook = require(script.Parent.CoachLook) -- TOWN-GODS-GIANT-001（大きな神さまの見た目の見本）
local TownGiantService = require(script.Parent.TownGiantService) -- TOWN-GODS-GIANT-001（大はにわと同じ決まりで動かす）
local SparCoach = require(script.Parent.SparCoach)
local BodyMotion = require(script.Parent.BodyMotion)
local FukuokaTown = require(script.Parent.FukuokaTown)
local RealCity = require(script.Parent.RealCity) -- TOWN-REALMAP-001
local Town13Play = require(script.Parent.Town13Play)
local AnchorPService = require(script.Parent.AnchorPService) -- ANCHOR-P-GODS-001（倒すたびと、全員に勝ったボーナスのアンカレP）
local RankService = require(script.Parent.RankService) -- RETAIN-RANK-001（ドカーン・ランクのパワー）
local Town13Map = require(Shared.Town13Map) -- TOWN-GODS-MORE-001: 動かした地区（百道・二見ヶ浦など）の陸
local LM100 = require(Shared.Town13LM100) :: any -- TOWN-GODS-MORE-001: 名所の場所（動かしたあとの座標）
local GodRoster = require(Shared.GodRoster) :: any -- GODS-UNIQUE-001: 1 柱 1 か所の名簿
local LandmarkBook = require(Shared.LandmarkBook) -- GODS-UNIQUE-001: 名簿の book（櫛田神社・住吉神社・筥崎宮など）の場所

local G = Config.TOWN_GODS
local G_AP_TEXT = Config.ANCHOR_P and Config.ANCHOR_P.TEXT or {} -- ANCHOR-P-GODS-001
local SP = Config.SPAR
local C = Config.SMASH.COMBAT
local ST = Config.FUKUOKA_TOWN.STREET

local GOD_GROUP = "TownSparCoach" -- 街のスパーのコーチと同じ組（人の体とぶつからない）
local BODY_GROUP = "PlayerBodies"

-- 関節の位置（足のうらが y=0・前は -Z・studs）。assets/meshes/gods/<id>_r15_skin.json の joints を Roblox の向き（x→-x, z→y, y→z）に直したもの
local JOINTS = {
	krishna = {
		Root = Vector3.new(0.000, 1.530, -0.231),
		Waist = Vector3.new(0.000, 2.042, -0.188),
		Neck = Vector3.new(0.000, 2.711, -0.131),
		LeftShoulder = Vector3.new(-0.480, 2.576, -0.135),
		LeftElbow = Vector3.new(-0.631, 2.165, -0.139),
		LeftWrist = Vector3.new(-0.827, 1.680, -0.139),
		RightShoulder = Vector3.new(0.481, 2.576, -0.127),
		RightElbow = Vector3.new(0.632, 2.165, -0.133),
		RightWrist = Vector3.new(0.828, 1.679, -0.133),
		LeftHip = Vector3.new(-0.377, 1.399, -0.185),
		LeftKnee = Vector3.new(-0.858, 0.716, -0.155),
		LeftAnkle = Vector3.new(-1.161, 0.315, -0.154),
		RightHip = Vector3.new(0.378, 1.399, -0.190),
		RightKnee = Vector3.new(0.859, 0.716, -0.159),
		RightAnkle = Vector3.new(1.162, 0.315, -0.150),
	},
	garuda = {
		Root = Vector3.new(-0.006, 1.770, 0.261),
		Waist = Vector3.new(-0.006, 2.253, 0.313),
		Neck = Vector3.new(-0.006, 2.883, 0.380),
		LeftShoulder = Vector3.new(-0.539, 2.449, 0.326),
		LeftElbow = Vector3.new(-1.149, 2.353, 0.280),
		LeftWrist = Vector3.new(-1.377, 1.789, 0.280),
		RightShoulder = Vector3.new(0.527, 2.449, 0.479),
		RightElbow = Vector3.new(1.178, 2.202, 0.267),
		RightWrist = Vector3.new(1.401, 1.648, 0.267),
		LeftHip = Vector3.new(-0.410, 1.647, 0.200),
		LeftKnee = Vector3.new(-0.441, 0.942, 0.205),
		LeftAnkle = Vector3.new(-0.457, 0.400, 0.226),
		RightHip = Vector3.new(0.399, 1.647, 0.200),
		RightKnee = Vector3.new(0.430, 0.942, 0.206),
		RightAnkle = Vector3.new(0.446, 0.400, 0.232),
	},
	susanoo = {
		Root = Vector3.new(0.005, 3.016, -0.522),
		Waist = Vector3.new(0.005, 3.766, -0.503),
		Neck = Vector3.new(0.005, 4.747, -0.478),
		LeftShoulder = Vector3.new(-0.599, 4.476, -0.477),
		LeftElbow = Vector3.new(-0.699, 4.016, -0.480),
		LeftWrist = Vector3.new(-0.913, 3.486, -0.480),
		RightShoulder = Vector3.new(0.610, 4.476, -0.478),
		RightElbow = Vector3.new(0.709, 4.016, -0.489),
		RightWrist = Vector3.new(0.923, 3.486, -0.489),
		LeftHip = Vector3.new(-0.321, 2.824, -0.504),
		LeftKnee = Vector3.new(-0.330, 1.406, -0.518),
		LeftAnkle = Vector3.new(-0.352, 0.325, -0.523),
		RightHip = Vector3.new(0.332, 2.824, -0.509),
		RightKnee = Vector3.new(0.341, 1.406, -0.515),
		RightAnkle = Vector3.new(0.362, 0.325, -0.525),
	},
	ganesha = {
		Root = Vector3.new(-0.008, 1.463, 0.301),
		Waist = Vector3.new(-0.008, 2.038, 0.331),
		Neck = Vector3.new(-0.008, 2.789, 0.369),
		LeftShoulder = Vector3.new(-0.823, 2.525, 0.377),
		LeftElbow = Vector3.new(-0.995, 1.921, 0.400),
		LeftWrist = Vector3.new(-1.215, 1.376, 0.400),
		RightShoulder = Vector3.new(0.806, 2.525, 0.361),
		RightElbow = Vector3.new(0.979, 1.921, 0.390),
		RightWrist = Vector3.new(1.199, 1.376, 0.390),
		LeftHip = Vector3.new(-0.519, 1.316, 0.288),
		LeftKnee = Vector3.new(-0.519, 0.769, 0.280),
		LeftAnkle = Vector3.new(-0.386, 0.280, 0.277),
		RightHip = Vector3.new(0.503, 1.316, 0.287),
		RightKnee = Vector3.new(0.503, 0.769, 0.277),
		RightAnkle = Vector3.new(0.370, 0.280, 0.275),
	},
	amaterasu = {
		Root = Vector3.new(-0.159, 2.859, -0.077),
		Waist = Vector3.new(-0.159, 3.186, -0.095),
		Neck = Vector3.new(-0.159, 3.614, -0.117),
		LeftShoulder = Vector3.new(-0.723, 3.437, -0.134),
		LeftElbow = Vector3.new(-0.660, 3.197, -0.162),
		LeftWrist = Vector3.new(-0.850, 2.727, -0.162),
		RightShoulder = Vector3.new(0.406, 3.437, -0.101),
		RightElbow = Vector3.new(0.343, 3.190, -0.150),
		RightWrist = Vector3.new(0.533, 2.720, -0.150),
		LeftHip = Vector3.new(-0.233, 2.775, -0.153),
		LeftKnee = Vector3.new(-0.233, 1.534, -0.205),
		LeftAnkle = Vector3.new(-0.298, 0.434, 0.648),
		RightHip = Vector3.new(-0.084, 2.775, -0.157),
		RightKnee = Vector3.new(-0.084, 1.534, -0.209),
		RightAnkle = Vector3.new(-0.019, 0.434, 0.439),
	},
	brahma = {
		Root = Vector3.new(-0.001, 2.260, 0.110),
		Waist = Vector3.new(-0.001, 2.752, 0.226),
		Neck = Vector3.new(-0.001, 3.394, 0.379),
		LeftShoulder = Vector3.new(-0.769, 3.188, 0.385),
		LeftElbow = Vector3.new(-0.777, 2.520, 0.436),
		LeftWrist = Vector3.new(-1.003, 1.962, 0.436),
		RightShoulder = Vector3.new(0.767, 3.188, 0.373),
		RightElbow = Vector3.new(0.775, 2.519, 0.433),
		RightWrist = Vector3.new(1.001, 1.961, 0.433),
		LeftHip = Vector3.new(-0.397, 2.134, 0.105),
		LeftKnee = Vector3.new(-0.397, 1.343, 0.090),
		LeftAnkle = Vector3.new(-0.312, 0.764, 0.258),
		RightHip = Vector3.new(0.395, 2.134, 0.029),
		RightKnee = Vector3.new(0.395, 1.343, -0.011),
		RightAnkle = Vector3.new(0.310, 0.764, 0.258),
	},
	kali = {
		Root = Vector3.new(0.006, 2.254, 0.017),
		Waist = Vector3.new(0.006, 2.668, 0.045),
		Neck = Vector3.new(0.006, 3.211, 0.081),
		LeftShoulder = Vector3.new(-0.899, 3.086, 0.082),
		LeftElbow = Vector3.new(-0.890, 2.999, 0.052),
		LeftWrist = Vector3.new(-1.038, 2.631, 0.052),
		RightShoulder = Vector3.new(0.912, 3.086, 0.081),
		RightElbow = Vector3.new(0.902, 2.998, 0.045),
		RightWrist = Vector3.new(1.051, 2.631, 0.045),
		LeftHip = Vector3.new(-0.350, 2.147, 0.014),
		LeftKnee = Vector3.new(-0.350, 1.184, 0.011),
		LeftAnkle = Vector3.new(-0.406, 0.241, -0.079),
		RightHip = Vector3.new(0.363, 2.147, 0.011),
		RightKnee = Vector3.new(0.363, 1.184, 0.008),
		RightAnkle = Vector3.new(0.419, 0.241, -0.080),
	},
	lakshmi = {
		Root = Vector3.new(-0.003, 1.846, -0.086),
		Waist = Vector3.new(-0.003, 2.353, -0.059),
		Neck = Vector3.new(-0.003, 3.015, -0.023),
		LeftShoulder = Vector3.new(-0.561, 2.937, -0.021),
		LeftElbow = Vector3.new(-0.722, 2.484, -0.027),
		LeftWrist = Vector3.new(-0.916, 2.004, -0.027),
		RightShoulder = Vector3.new(0.556, 2.937, -0.026),
		RightElbow = Vector3.new(0.717, 2.484, -0.030),
		RightWrist = Vector3.new(0.911, 2.004, -0.030),
		LeftHip = Vector3.new(-0.351, 1.716, -0.074),
		LeftKnee = Vector3.new(-0.923, 0.860, -0.069),
		LeftAnkle = Vector3.new(-1.357, 0.282, -0.042),
		RightHip = Vector3.new(0.346, 1.716, -0.082),
		RightKnee = Vector3.new(0.917, 0.860, -0.068),
		RightAnkle = Vector3.new(1.352, 0.282, -0.039),
	},
	shiva = {
		Root = Vector3.new(-0.015, 2.524, -0.110),
		Waist = Vector3.new(-0.015, 3.173, -0.079),
		Neck = Vector3.new(-0.015, 4.021, -0.038),
		LeftShoulder = Vector3.new(-0.659, 3.558, -0.025),
		LeftElbow = Vector3.new(-0.725, 3.175, 0.002),
		LeftWrist = Vector3.new(-0.965, 2.580, 0.002),
		RightShoulder = Vector3.new(0.630, 3.558, -0.051),
		RightElbow = Vector3.new(0.712, 3.141, -0.186),
		RightWrist = Vector3.new(0.941, 2.574, -0.186),
		LeftHip = Vector3.new(-0.378, 2.357, -0.145),
		LeftKnee = Vector3.new(-0.378, 1.213, -0.170),
		LeftAnkle = Vector3.new(-0.406, 0.268, -0.142),
		RightHip = Vector3.new(0.349, 2.357, -0.157),
		RightKnee = Vector3.new(0.349, 1.213, -0.186),
		RightAnkle = Vector3.new(0.377, 0.268, -0.137),
	},
	vishnu = {
		Root = Vector3.new(-0.004, 2.057, -0.220),
		Waist = Vector3.new(-0.004, 2.330, -0.169),
		Neck = Vector3.new(-0.004, 2.688, -0.102),
		LeftShoulder = Vector3.new(-0.596, 2.602, -0.092),
		LeftElbow = Vector3.new(-0.586, 2.364, -0.074),
		LeftWrist = Vector3.new(-0.758, 1.938, -0.074),
		RightShoulder = Vector3.new(0.587, 2.602, -0.112),
		RightElbow = Vector3.new(0.578, 2.365, -0.075),
		RightWrist = Vector3.new(0.750, 1.938, -0.075),
		LeftHip = Vector3.new(-0.354, 1.987, -0.217),
		LeftKnee = Vector3.new(-0.354, 1.054, -0.215),
		LeftAnkle = Vector3.new(-0.363, 0.192, -0.117),
		RightHip = Vector3.new(0.345, 1.987, -0.218),
		RightKnee = Vector3.new(0.345, 1.054, -0.216),
		RightAnkle = Vector3.new(0.354, 0.192, -0.120),
	},
}

-- GODS-UNIQUE-001: Blender で作った新しい神さまの体（src/shared/GodBodies.json・scripts/gen-god-bodies.py が作る）。
-- 名簿（GodRoster.json）の body = kit の神さまのうち、Roblox に上げた分だけ。関節は上と同じ Roblox の向き
local KIT_DEFS = {} -- [id] = { id, name, level, model, texture, kit = true }
do
	local bodies = (require(Shared.GodBodies) :: any).bodies or {}
	for _, row in ipairs((require(Shared.GodRoster) :: any).gods or {}) do
		local b = bodies[row.id]
		if row.body == "kit" and type(b) == "table" and type(b.joints) == "table" then
			local joints = {}
			for name, v in pairs(b.joints) do
				joints[name] = Vector3.new(v[1], v[2], v[3])
			end
			JOINTS[row.id] = joints
			KIT_DEFS[row.id] = { id = row.id, name = row.name, level = row.level, model = b.model, texture = b.texture, kit = true }
		end
	end
end

-- Roblox の R15 の歩く動き（だれでも使える、Roblox の標準のアニメーション）。歩いているあいだだけ流す
local WALK_ANIM = "rbxassetid://507777826"

local TownGodsService = {}

local gods = {} -- { { def, fighter, model, home, rect, state = "calm"|"called"|"fight"|"rest", raid, brain, waiting, ... } }
local byFighter = {} -- [fighter] = god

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
	local hit = Workspace:Raycast(world + Vector3.new(0, 120 * TownScale.S, 0), Vector3.new(0, -240 * TownScale.S, 0), rayParams) -- TOWN-REAL1X-001: S 倍のビルより上から
	if not hit then
		return nil
	end
	local pos = hit.Position
	if pos.Y > FukuokaTown.landAt(pos) + 1.5 or pos.Y < FukuokaTown.landAt(pos) - 4 then
		return nil -- 屋根・台の上、または低すぎる所
	end
	if FukuokaTown.inWater(pos + Vector3.new(0, 2, 0)) or not Arena.inTown(pos) then
		return nil
	end
	return pos
end

-- 地区の四角の中で、立てる所を探す（near があれば、その近くから）
-- TOWN-GODS-MORE-001: 名所のまわり（kind = "ring"）は、名所の外わくの外の輪（動かしたあとの座標・rawToWorld）の中で探す
local function pickRing(r, near, tries)
	for _ = 1, tries or 20 do
		local x, z
		if near then
			local nx, nz = FukuokaTown.toTownRaw(near)
			if not nx then
				return nil
			end
			local a = math.random() * math.pi * 2
			local d = math.min(G.WANDER_STEP, r.r) * (0.4 + 0.6 * math.random())
			x, z = nx + math.cos(a) * d, nz + math.sin(a) * d
			local ox, oz = x - r.cx, z - r.cz
			local m = math.sqrt(ox * ox + oz * oz)
			if m > r.r then -- 輪の外へ出るなら、輪のふちまで
				x, z = r.cx + ox / m * r.r, r.cz + oz / m * r.r
			end
		else
			local a = math.random() * math.pi * 2
			local d = r.r0 + (r.r - r.r0) * math.sqrt(math.random())
			x, z = r.cx + math.cos(a) * d, r.cz + math.sin(a) * d
		end
		local world = FukuokaTown.rawToWorld(x, z)
		local spot = world and standable(world)
		if spot then
			return spot
		end
	end
	return nil
end

-- TOWN-REALMAP-001: 別エリア（太宰府・島など）の四角（世界の座標）の中。ワープで着く所のそばには出さない
local AREA_EDGE, AREA_FRONT = 60, 150
local function pickArea(r, near, tries)
	for _ = 1, tries or 20 do
		local x = r.x0 + AREA_EDGE + math.random() * math.max(1, r.x1 - r.x0 - AREA_EDGE * 2)
		local z = r.z0 + AREA_EDGE + math.random() * math.max(1, r.z1 - r.z0 - AREA_EDGE * 2)
		if near then
			local a, d = math.random() * math.pi * 2, G.WANDER_STEP * TownScale.S * (0.4 + 0.6 * math.random())
			x = math.clamp(near.X + math.cos(a) * d, r.x0 + AREA_EDGE, r.x1 - AREA_EDGE)
			z = math.clamp(near.Z + math.sin(a) * d, r.z0 + AREA_EDGE, r.z1 - AREA_EDGE)
		end
		local spot = if (x - r.front.X) ^ 2 + (z - r.front.Z) ^ 2 > AREA_FRONT ^ 2 then standable(Vector3.new(x, FukuokaTown.landAt(Vector3.new(x, 0, z)), z)) else nil
		if spot then
			return spot
		end
	end
	return nil
end

local function pickSpot(god, near, tries)
	local r = god.rect
	if r.kind == "world" then
		return pickArea(r, near, tries)
	end
	if r.kind == "ring" then
		return pickRing(r, near, tries)
	end
	for _ = 1, tries or 20 do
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

-- TOWN-GODS-004: 体の大きさ（1 = もとの大きさ）
local function scaleOf(god)
	return god.scale or 1
end

-- TOWN-GODS-004: 体を s 倍にする（足のうらの高さは今のまま・まわりへのめりこみを少なく）。HipHeight もいっしょに直す
local function setScale(god, s)
	local model = god.model
	local root = model and model:FindFirstChild("HumanoidRootPart")
	local humanoid = humanoidOf(god)
	if not (root and humanoid and model.Parent) or math.abs(s - scaleOf(god)) < 1e-3 then
		return
	end
	god.baseHip = god.baseHip or (humanoid.HipHeight / scaleOf(god))
	local footY = root.Position.Y - (humanoid.HipHeight + root.Size.Y / 2)
	model:ScaleTo(s)
	humanoid.HipHeight = god.baseHip * s
	god.scale = s
	local want = footY + humanoid.HipHeight + root.Size.Y / 2
	model:PivotTo(model:GetPivot() + Vector3.new(0, want - root.Position.Y, 0))
end

-- TOWN-GODS-004: 上下の比べに使う「足もとから、ふつうの大きさの体の根までの高さ」に直した Y（大きい神さまでも子と比べられる）
local function levelY(god, root)
	local s = scaleOf(god)
	if s <= 1 then
		return root.Position.Y
	end
	local humanoid = humanoidOf(god)
	local h = (humanoid and humanoid.HipHeight or 2 * s) + root.Size.Y / 2
	return root.Position.Y - h * (1 - 1 / s)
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
		track:AdjustSpeed(math.clamp(speed / 14, 0.5, 1.6 * (G.MOVE_MULT or 1))) -- TOWN-GODS-003: 速く動くぶん、足も速く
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

-- 総攻撃（1 体をたたくと、ほかの神さまも集まってくる）。1 人の子に 1 つ。保存するのはアンカレPだけ（倒すたびと全員のボーナス）
-- raid = { kid, members = { god }, queue = { god }, beaten, kidOuts, endsAt, nextArrive, farFor, stuckFor, awayFor, paused, kidFlewAt }
local raids = {} -- [kid] = raid
local raidSeq = 0 -- 総攻撃の番号（このサーバーの中で 1 回ずつ・アンカレP の id に使う・ANCHOR-P-GODS-001）
local raidWait = {} -- [kid] = この時刻まで、新しい総攻撃を始めない（終わってすぐ、また全員が来ないように）

-- 名前札を出す・かくす（総攻撃で順番を待つ神さまはかくす＝スマホの画面で名前札が重ならない）
local function showTag(god, on)
	local head = god.model and god.model:FindFirstChild("Head")
	local tag = head and head:FindFirstChild("CoachTag")
	if tag and tag.Enabled ~= on then
		tag.Enabled = on
	end
end

local function restGod(god, line)
	showTag(god, true)
	setScale(god, 1) -- TOWN-GODS-004: 勝負が終わったら、もとの大きさへ
	god.hits = 0
	god.state = "rest"
	god.raid = nil
	god.brain = nil -- 子をつかんだままにしない（Codex #279 P2）
	god.waiting = nil
	-- forget は使わない（ふっとんでいる最中に呼ぶと、起き上がりの戻しが止まり、ねたままになる）。成績だけ はじめから
	SmashCombatService.resetFighter(god.fighter)
	SmashCombatService.setWanderer(god.fighter, true)
	if line then
		say(god.model, line, 2.5)
	end
	local humanoid = humanoidOf(god)
	if humanoid then
		humanoid.WalkSpeed = G.WALK_SPEED * (G.MOVE_MULT or 1)
		local root = god.model:FindFirstChild("HumanoidRootPart")
		if root then
			humanoid:MoveTo(root.Position)
		end
	end
	local key = {}
	god.restKey = key
	-- おじぎ（手を合わせる）をして休み、また歩きだす（遠くから来た神さまは、歩きだすときに白いけむりで自分の地区へ帰る＝wander）
	task.delay(0.6, function()
		if god.state == "rest" and god.restKey == key and god.model.Parent then
			BodyMotion.play(god.model, "wai")
		end
	end)
	task.delay(G.REST, function()
		if god.state == "rest" and god.restKey == key then
			god.state = "calm"
			god.nextWalk = 0
			setHint(god, true)
		end
	end)
end

local function remaining(raid)
	local n = #raid.queue
	for _, god in ipairs(raid.members) do
		if god.raid == raid and god.state == "fight" then
			n += 1
		end
	end
	return n
end

-- 総攻撃のおしまい（outcome: "win" = 全員に勝った・"lose" = 子が KID_OUTS 回ふっとばされた・"time" = 時間切れ・nil = 結果なしで「またね」）
local function endRaid(raid, outcome)
	if raid.over then
		return
	end
	raid.over = true
	local kid = raid.kid
	if raids[kid] == raid then
		raids[kid] = nil
		if kid.Parent then
			kid:SetAttribute("GodRaid", nil) -- E2E-FIX-001: 総攻撃の印（画面の「コーチをよぶ」をかくすだけ・保存しない）
		end
	end
	SmashCombatService.clearTownPair(kid)
	-- まだ来ていない神さまは、その場でまた歩きだす
	for _, god in ipairs(raid.queue) do
		if god.raid == raid and god.state == "called" then
			god.raid = nil
			god.state = "calm"
			god.nextWalk = 0
			setHint(god, true)
		end
	end
	raid.queue = {}
	local T = G.TEXT
	local line = if outcome == "win" then T.win_say elseif outcome == "lose" then T.lose_say elseif outcome == "time" then T.time_say else T.bye_say
	for _, god in ipairs(raid.members) do
		if god.raid == raid and god.state == "fight" then
			restGod(god, line)
		end
	end
	if kid.Parent and StreetFightService.isActive(kid) then
		StreetFightService.resetOuts(kid) -- 街のモンコンは着けたまま。のこりは はじめから
		-- TOWN-REAL1X-002: 表示（のこり ●○ か、実寸の街の HP）は resetOuts が送る
	end
	raidWait[kid] = os.clock() + G.REMATCH_WAIT
	if outcome == "win" then
		-- 来られなかった神さまがいたら「全員に勝った」とは言わない（Codex #281 P2）
		notice(kid, if raid.missed > 0 then string.format(T.win_some, raid.beaten) else T.win)
		-- ANCHOR-P-GODS-001: 全員に勝ったボーナス（来られなかった神さまがいない回だけ・AnchorPService が決める）。最後の 1 体の分（pendingP）と合わせて 1 回知らせる
		local bonus = 0
		if kid.Parent == Players then
			local ok, got = pcall(AnchorPService.godsAllClear, kid, raid.seq, raid.beaten, raid.missed)
			if ok then
				bonus = got
			else
				warn("[TownGodsService] アンカレPに失敗: " .. tostring(got))
			end
			if raid.missed == 0 then
				RankService.event(kid, "godsAll") -- RETAIN-RANK-001: 全員に勝った（来られなかった神さまがいない回だけ）
			end
		end
		local pend = raid.pendingP or 0
		if bonus > 0 then
			task.delay(3, notice, kid, string.format(G_AP_TEXT.gods, bonus + pend))
		elseif pend > 0 then
			task.delay(3, notice, kid, string.format(G_AP_TEXT.gods_end, pend))
		end
	elseif outcome == "off" then
		-- モンコンを外した: お知らせは「モンコンを外したよ」の 1 つだけ（上書きで消えないように・Codex #281 P3）
	elseif outcome == "lose" then
		notice(kid, string.format(T.lose, raid.beaten))
	elseif outcome == "time" then
		notice(kid, string.format(T.time, raid.beaten))
	else
		notice(kid, T.bye)
	end
end

-- 子のまわりの、立てる所（下へ光を当てて、子の足もとと同じくらいの高さ・水でない）。dist の輪の上を 8 方向さがす。なければ nil
local function spotNear(kid, dist)
	local hrp = rootOf(kid)
	if not hrp then
		return nil
	end
	refreshIgnore()
	local look = flat(hrp.CFrame.LookVector)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.zAxis
	local a0 = math.random() * math.pi * 2
	local dirs = { look }
	for i = 0, 7 do
		local a = a0 + i * math.pi / 4
		table.insert(dirs, Vector3.new(math.cos(a), 0, math.sin(a)))
	end
	for _, dir in ipairs(dirs) do
		local base = hrp.Position + dir * dist
		local hit = Workspace:Raycast(base + Vector3.new(0, 4, 0), Vector3.new(0, -12, 0), rayParams)
		-- 屋根・台・高架の上には出ない（standable と同じ高さの決まり）。子が屋根に上がったら、神さまは追いかけず、
		-- 屋根の数え方（STUCK_SECONDS×2）で「またね」になる（Codex #281 P2）
		if hit and math.abs(hit.Position.Y - (hrp.Position.Y - 3)) < 2.5 and hit.Position.Y <= FukuokaTown.landAt(hit.Position) + 1.5
			and not FukuokaTown.inWater(hit.Position + Vector3.new(0, 2, 0))
			and Arena.inTown(hit.Position) then
			return hit.Position
		end
	end
	return nil
end

-- 白いけむりで、子の近くの spot へ出る（向きは子のほう）
local function popTo(god, spot, kid)
	local root = god.model:FindFirstChild("HumanoidRootPart")
	local hrp = rootOf(kid)
	if not (root and hrp) then
		return
	end
	puff(root.Position)
	root.AssemblyLinearVelocity = Vector3.zero
	local up = 3.5 * scaleOf(god) -- TOWN-GODS-004: 大きい体は根も高い
	god.model:PivotTo(CFrame.lookAt(spot + Vector3.new(0, up, 0), Vector3.new(hrp.Position.X, spot.Y + up, hrp.Position.Z)))
	puff(spot + Vector3.new(0, 2, 0))
	god.lastPos = nil
end

-- 神さま 1 体を総攻撃に入れる（spot があれば、けむりでそこへ出る）。入れなければ false
local function joinRaid(raid, god, spot, first)
	if raid.over or not SmashCombatService.addTownGroup(raid.kid, god.fighter) then
		return false
	end
	god.state = "fight"
	god.raid = raid
	god.godOuts = 0
	god.hits = 0 -- TOWN-GODS-004: 当たった数
	god.popTries = 0
	god.waiting = not first -- 2 体目からは、まず輪に立つ（打つ順番は watchRaid が決める）
	god.blockedFor = 0
	god.lostFor = 0
	god.lastPos = nil
	god.target = nil
	setHint(god, false)
	SmashCombatService.resetFighter(god.fighter)
	if spot then
		popTo(god, spot, raid.kid)
	end
	say(god.model, if first then G.TEXT.challenge else G.TEXT.join_say, G.HELLO + 0.8)
	table.insert(raid.members, god)
	god.brain = SparCoach.start({
		coach = god.fighter,
		level = god.def.level,
		pace = G.ATTACK_PACE,
		speedMult = G.MOVE_MULT,
		baseSpeed = G.WALK_SPEED,
		ready = G.HELLO,
		target = function()
			return raid.kid
		end,
		alive = function()
			return god.raid == raid and god.state == "fight" and not raid.over
		end,
		home = nil,
		canFight = function()
			return not raid.paused and not raid.over and StreetFightService.isActive(raid.kid)
		end,
		guardText = string.format(G.TEXT.guard_up, god.def.name),
		waitDist = function()
			return if god.waiting then G.RING else nil
		end,
	})
	return true
end

local beatGod -- 下で決める（onLaunch と onHit から呼ぶ）

local function onLaunch(victim, power)
	if power < C.KB.smashKick * C.KB_SCALE_TOWN * ST.LAUNCH_POWER_RATIO then
		return
	end
	local raid = raids[victim]
	if raid and not raid.over then
		raid.kidOuts += 1
		SmashCombatService.setStreetStats(victim, nil, math.max(0, G.KID_OUTS - raid.kidOuts))
		if raid.kidOuts >= G.KID_OUTS then
			endRaid(raid, "lose")
			return
		end
		-- 起き上がるまで、全員が少し待つ（ふっとんだ所を何体もで打たない）
		for _, god in ipairs(raid.members) do
			if god.raid == raid and god.state == "fight" and god.brain then
				god.brain.hold(G.BREATHER)
			end
		end
		return
	end
	if G.HITS_TO_BEAT then
		return -- TOWN-GODS-004: 神さまは当たった数でぬける（onHit）。強くふっとばした数は数えない
	end
	local god = byFighter[victim]
	raid = god and god.raid
	if raid and not raid.over and god.state == "fight" then
		god.godOuts += 1
		if god.godOuts >= G.GOD_OUTS then
			beatGod(god, raid)
		end
	end
end

-- 神さまが 1 体ぬける（「いい技だ！」・アンカレP・全員ぬけたら子の勝ち）
function beatGod(god, raid)
	SmashCombatService.removeTownGroup(raid.kid, god.fighter)
	raid.beaten += 1
	-- ANCHOR-P-GODS-001: 倒すたびにアンカレP（その場で入る。負け・時間切れになっても、倒した分はそのまま）
	local gained = 0
	local last = remaining(raid) <= 1 -- この神さまがまだ数に入っているうちに、最後の 1 体かを見る（満タンのお知らせの順番・Codex #284 P2）
	local okP, got = pcall(AnchorPService.godBeaten, raid.kid, raid.seq, god.key, last) -- TOWN-GODS-MORE-001: 同じ神さまが何か所にもいるので、1 体ずつの名前（krishna_2 など）
	if okP then
		gained = got
	else
		warn("[TownGodsService] アンカレPに失敗: " .. tostring(got))
	end
	RankService.event(raid.kid, "god") -- RETAIN-RANK-001
	restGod(god, G.TEXT.out_say)
	local left = remaining(raid)
	if left <= 0 then
		raid.pendingP += gained -- 最後の 1 体の分は、「全員に勝った！」のあとのお知らせでいっしょに言う
		endRaid(raid, "win")
	elseif gained > 0 then
		notice(raid.kid, string.format(G.TEXT.out_p, god.def.name, left, gained))
	else
		notice(raid.kid, string.format(G.TEXT.out, god.def.name, left))
	end
end

-- TOWN-GODS-004: 子の技が神さまに 1 発当たった（総攻撃を始めた 1 発目もふくむ）。GROW_PER_HIT 倍ずつ大きくなり、HITS_TO_BEAT 発目でぬける
local function countHit(god)
	local raid = god.raid
	if not (G.HITS_TO_BEAT and raid and not raid.over and god.state == "fight") then
		return
	end
	god.hits = (god.hits or 0) + 1
	if god.hits >= G.HITS_TO_BEAT then
		beatGod(god, raid)
		return
	end
	setScale(god, (G.GROW_PER_HIT or 1) ^ god.hits)
	say(god.model, string.format(G.TEXT.grow_say, G.HITS_TO_BEAT - god.hits), 1.5)
end

local function onHit(attacker, victim, gesture)
	local god = byFighter[victim]
	if god and god.state == "fight" and god.raid and god.raid.kid == attacker and god.brain then
		god.brain.noteHit(gesture)
		countHit(god)
	end
end

-- 呼んだ神さまを呼ぶのをやめる（その場でまた歩きだす）
local function release(god)
	setScale(god, 1)
	god.hits = 0
	god.raid = nil
	god.state = "calm"
	god.nextWalk = 0
	setHint(god, true)
end

-- 次の神さまを呼ぶ（近い順・歩いて来るか、けむりで出る）。けむりで出る所がない神さまは列の後ろへ回し、
-- POP_TRIES 回だめなら呼ぶのをやめる（1 体がつかえて、後ろの神さまが来られなくならないように・Codex #281 P2）
local function callNext(raid)
	local hrp = rootOf(raid.kid)
	local tries = #raid.queue
	while tries > 0 and #raid.queue > 0 and hrp do
		tries -= 1
		local god = table.remove(raid.queue, 1)
		if god.raid == raid and god.state == "called" then
			local root = god.model and god.model:FindFirstChild("HumanoidRootPart")
			local spot = nil
			local ok = true
			if not root or flat(root.Position - hrp.Position).Magnitude > G.WALK_JOIN or math.abs(levelY(god, root) - hrp.Position.Y) > C.VERTICAL then
				spot = spotNear(raid.kid, G.ARRIVE_DIST)
				ok = spot ~= nil
			end
			if ok then
				god.state = "calm" -- joinRaid の前に戻す（入れなかったら歩きだす）
				god.raid = nil
				if joinRaid(raid, god, spot, false) then
					return
				end
				release(god)
			else
				god.popTries = (god.popTries or 0) + 1
				if god.popTries >= G.POP_TRIES then
					release(god)
					raid.missed += 1 -- 来られなかった（勝った数には入れない）
				else
					table.insert(raid.queue, god) -- 子のまわりに立てる所がない（せまい所）: 後ろへ回して、あとでもう一度
				end
			end
		end
	end
end

-- 総攻撃のあいだの見張り（0.5 秒ごと）: 時間・子がはなれた・神さまを呼ぶ・打つ順番・はぐれた神さま
local STEP = 0.5
local function watchRaid(raid)
	while not raid.over do
		task.wait(STEP)
		if raid.over then
			break
		end
		local kid = raid.kid
		local char = kid.Parent and kid.Character
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not (kid.Parent == Players and humanoid and humanoid.Health > 0 and hrp)
			or not StreetFightService.isActive(kid) or not Arena.inTown(hrp.Position) then
			endRaid(raid, nil)
			break
		end
		local now = os.clock()
		-- 水の中（ふっとばされて海・川へ落ちた）: 神さまは打たずに待ち、時間も止まる（街のスパーと同じ）。
		-- AWAY_SECONDS 続いたら「またね」でおしまい
		local away = FukuokaTown.inWater(hrp.Position)
		raid.paused = away
		if away then
			raid.endsAt += STEP
			raid.nextArrive += STEP
			raid.awayFor += STEP
			if raid.awayFor >= G.AWAY_SECONDS then
				endRaid(raid, nil)
				break
			end
			continue
		end
		if raid.awayFor > 0 then
			raid.kidFlewAt = now -- 水から上がった: 遠くにいる神さまは、けむりで子の近くへ出直す（FLY_GRACE と同じあつかい）
		end
		raid.awayFor = 0
		if now >= raid.endsAt then
			endRaid(raid, "time")
			break
		end
		-- TOWN-GODS-005: ふっとんで地図の下へ落ち、体の部品が消えた神さま（Humanoid だけ残る・wander が総攻撃のあとで作り直す）は、
		-- 地図の外へふっとばした＝その神さまに勝ったことにする。前は「戦っている」の数に残ったままで、
		-- wander は総攻撃が終わるのを待ち、総攻撃はその神さまを待つので、全員倒しても終わらなかった
		for _, god in ipairs(table.clone(raid.members)) do
			if raid.over then
				break
			end
			if god.raid == raid and god.state == "fight" and not (god.model and god.model.Parent and god.model:FindFirstChild("HumanoidRootPart")) then
				beatGod(god, raid)
			end
		end
		if raid.over then
			break
		end
		-- 打つ順番: 子に近い ACTIVE 体だけが打つ。ほかは輪で待つ
		-- d は体のはしから測る（TOWN-GODS-005: 大きくなった神さまは、横にふえた分を引く。ふつうの大きさは中心どうし）
		local live = {}
		for _, god in ipairs(raid.members) do
			local root = god.raid == raid and god.state == "fight" and god.model:FindFirstChild("HumanoidRootPart")
			if root then
				local wide = SmashCombatService.wideExtra(god.model, hrp.Position - root.Position)
				table.insert(live, { god = god, root = root, wide = wide, d = math.max(0, flat(root.Position - hrp.Position).Magnitude - wide) })
			end
		end
		table.sort(live, function(a, b)
			return a.d < b.d
		end)
		local nearest = math.huge
		local kidFlying = humanoid.PlatformStand
		if kidFlying then
			raid.kidFlewAt = now
		end
		-- 子がふっとばされてすぐ（FLY_GRACE 秒）は、遠くへとんだ子のところへ神さまが出直す。子が自分で走ってはなれたときは出直さない（にげられる）
		local kidJustFlew = now - (raid.kidFlewAt or -math.huge) < G.FLY_GRACE
		for i, e in ipairs(live) do
			local god, root = e.god, e.root
			local wasWaiting = god.waiting
			god.waiting = i > G.ACTIVE
			showTag(god, not god.waiting)
			SmashCombatService.setTownWaiting(god.fighter, god.waiting) -- 順番待ちの神さまの技は、出したあとでも当たらない（Codex #281 P2）
			if wasWaiting ~= god.waiting and god.brain then
				-- 順番が来ても、すぐには打たない。順番待ちに回ったら、合図の途中の技も取り消す（hold は合図・連打の続きを止める・Codex #281 P2）
				god.brain.hold(0.6)
			end
			local chum = humanoidOf(god)
			local flying = chum and chum.PlatformStand
			if flying then
				god.flewAt = now
			else
				nearest = math.min(nearest, e.d)
			end
			local justFlew = kidJustFlew or now - (god.flewAt or -math.huge) < G.FLY_GRACE
			-- はぐれた（ふっとんで遠く・落ちた・水の中・木などで前へ進めない）: けむりで子の近くへ出直す
			local moved = god.lastPos and (root.Position - god.lastPos).Magnitude or 99
			-- 前へ進めない（木・さく）: 上下にはなれている（子が屋根の上）ときは数えない（屋根へは出直さない・Codex #281 P2）
			local stuck = not flying and not kidFlying and not god.waiting and e.d > C.REACH.jab + 0.5 and moved < 0.4
				and math.abs(levelY(god, root) - hrp.Position.Y) <= C.VERTICAL
			local lost = not flying and justFlew and (e.d > G.GIVE_UP_DIST or math.abs(levelY(god, root) - hrp.Position.Y) > C.VERTICAL)
			if root.Position.Y < FukuokaTown.landAt(root.Position) - 30 or FukuokaTown.inWater(root.Position) then
				lost, god.lostFor = true, G.STUCK_SECONDS
			end
			if stuck or lost then
				god.lostFor = (god.lostFor or 0) + STEP
			else
				god.lostFor = 0
			end
			if god.lostFor >= G.STUCK_SECONDS and not humanoid.PlatformStand and now >= (god.retryAt or 0) then
				local spot = spotNear(kid, (if god.waiting then G.RING else 4) + e.wide)
				if spot then
					god.lostFor = 0
					popTo(god, spot, kid)
					say(god.model, G.TEXT.challenge, G.HELLO)
					if god.brain then
						god.brain.hold(G.HELLO) -- 手をふって少し待つ（不意打ちにしない）
					end
				else
					god.retryAt = now + 1.5 -- 立てる所がない: 1.5 秒あけてもう一度（水の中・落ちたときも。レイを毎回投げない・Codex #281 P3）
				end
			end
			god.lastPos = root.Position
		end
		-- 子がはなれた（全員から遠い・屋根の上など）: RUN_SECONDS / STUCK_SECONDS×2 続いたら「またね」でおしまい（ふっとばされてすぐは数えない）
		if #live == 0 then
			raid.farFor, raid.stuckFor = 0, 0 -- 戦っている神さまがいない（最後の 1 体に勝った）: にげる数え方は 0 から（次の神さまを止めない・Codex #281 P2）
		elseif not kidFlying and not kidJustFlew then
			local nearestRoot = live[1].root
			if nearest == math.huge then
				-- 全員ふっとんでいる最中: 数えない
			elseif nearest > G.GIVE_UP_DIST then
				raid.farFor += STEP
			else
				raid.farFor = 0
			end
			if math.abs(hrp.Position.Y - levelY(live[1].god, nearestRoot)) > C.VERTICAL then
				raid.stuckFor += STEP
			else
				raid.stuckFor = 0
			end
			if raid.farFor >= G.RUN_SECONDS or raid.stuckFor >= G.STUCK_SECONDS * 2 then
				endRaid(raid, nil)
				break
			end
		end
		-- 次の神さまを呼ぶ。子が走ってはなれているあいだは呼ばない（子の近くにけむりで出ると、にげられなくなる・Codex #281 P2）
		if #raid.queue > 0 and now >= raid.nextArrive and raid.farFor == 0 and raid.stuckFor == 0 then
			raid.nextArrive = now + G.ARRIVE_GAP
			callNext(raid)
			if remaining(raid) <= 0 then
				endRaid(raid, "win") -- 呼べなかった神さまをのぞいて、全員に勝っていた
				break
			end
		end
	end
end

-- この子が総攻撃を始められるか（技が当たる前に SmashCombatService が聞く。休み・呼ばれている・ほかの遊びの最中の神さまには当たらない）
local function canChallenge(attacker, fighter)
	local god = byFighter[fighter]
	if not god or god.state ~= "calm" then
		return false
	end
	if typeof(attacker) ~= "Instance" or not StreetFightService.isActive(attacker) or TownSparService.isSparring(attacker) then
		return false
	end
	if SmashCombatService.townPartner(attacker) ~= nil or raids[attacker] then
		return false
	end
	local wait = raidWait[attacker]
	if wait and wait > os.clock() then
		return false
	end
	local hrp = rootOf(attacker)
	return hrp ~= nil and Arena.inTown(hrp.Position)
end

-- 歩いている神さまに技が当たった（SmashCombatService から。当てたのは本物の子・神さまは組になっていない）→ 総攻撃が始まる
local function onStruck(attacker, fighter, _gesture)
	if not canChallenge(attacker, fighter) then
		return
	end
	local first = byFighter[fighter]
	local hrp = rootOf(attacker)
	raidSeq += 1
	local raid = {
		seq = raidSeq, -- ANCHOR-P-GODS-001: アンカレP の id
		kid = attacker,
		members = {},
		queue = {},
		beaten = 0,
		kidOuts = 0,
		pendingP = 0, -- ANCHOR-P-GODS-001: 入ったけれど、まだ知らせていない P（最後の 1 体の分）
		endsAt = os.clock() + G.DURATION,
		nextArrive = os.clock() + G.ARRIVE_GAP,
		farFor = 0,
		stuckFor = 0,
		awayFor = 0,
		missed = 0,
	}
	if not joinRaid(raid, first, nil, true) then
		return
	end
	raids[attacker] = raid
	countHit(first) -- TOWN-GODS-004: 始めた 1 発目も数える
	attacker:SetAttribute("GodRaid", true) -- E2E-FIX-001: 総攻撃のあいだは、画面の「コーチをよぶ」をかくす（サーバーはもともと、よばない）
	-- ほかの、手のあいている神さまを全員呼ぶ（子に近い順）。休み・ほかの子と勝負中の神さまは来ない
	local others = {}
	for _, god in ipairs(gods) do
		if god ~= first and god.state == "calm" then
			local root = god.model and god.model:FindFirstChild("HumanoidRootPart")
			table.insert(others, { god = god, d = (root and hrp) and flat(root.Position - hrp.Position).Magnitude or math.huge })
		end
	end
	table.sort(others, function(a, b)
		return a.d < b.d
	end)
	-- TOWN-GODS-MORE-001: 神さまがふえても、来るのは近い順に RAID_MAX 体まで（当てた神さまをふくむ・前と同じ 10 体の勝負）。ほかはそのまま歩く
	local cap = (G.RAID_MAX or math.huge) - 1
	for i, e in ipairs(others) do
		if i > cap then
			break
		end
		local god = e.god
		god.state = "called" -- その場で止まって待つ（ほかの子の技は当たらない）
		god.raid = raid
		god.popTries = 0
		god.target = nil
		setHint(god, false)
		local humanoid = humanoidOf(god)
		local root = god.model:FindFirstChild("HumanoidRootPart")
		if humanoid and root then
			humanoid:MoveTo(root.Position)
		end
		table.insert(raid.queue, god)
	end
	SmashCombatService.setStreetStats(attacker, 0, G.KID_OUTS, G.KID_OUTS)
	notice(attacker, string.format(G.TEXT.start, G.KID_OUTS))
	-- やめ方も知らせる（囲まれても、自分で終われる・Codex #281 P3）
	task.delay(G.STOP_HINT_DELAY, function()
		if raids[attacker] == raid and not raid.over then
			notice(attacker, G.TEXT.stop_hint)
		end
	end)
	task.spawn(watchRaid, raid)
end

local spawnGod -- E2E-FIX-001: 体が消えた神さまを wander が作り直すので、先に名前だけ

-- TOWN-GODS-MORE-001: WAKE_DIST（世界の studs）より近くに、街にいる人がいるか
local function anyoneNear(pos)
	local wake = G.WAKE_DIST
	if not wake then
		return true
	end
	for _, p in ipairs(Players:GetPlayers()) do
		local hrp = rootOf(p)
		if hrp and flat(hrp.Position - pos).Magnitude < wake then
			return true
		end
	end
	return false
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
		-- ふっとんで遠くへ・落ちた・水の中: 白いけむりで生まれた所へ。総攻撃の最中は watchRaid が子の近くへ出直させる。
		-- 休みのあいだは待つ（ほかの地区から来た神さまは、おじぎのあとで帰る）
		if god.state == "calm" or god.state == "called" then
			local far = flat(root.Position - god.home).Magnitude > (god.leash or G.HOME_LEASH) -- TOWN-GODS-MORE-001: ひもは歩く場所の大きさに合わせる（spawnGod）
			if far or root.Position.Y < FukuokaTown.landAt(root.Position) - 30 or FukuokaTown.inWater(root.Position) then
				sendHome(god)
				continue
			end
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
		if god.state ~= "fight" and root.Position.Y > FukuokaTown.landAt(root.Position) + 7 then
			god.highFor = (god.highFor or 0) + STEP
			if god.highFor > 6 then
				god.highFor = 0
				sendHome(god)
				continue
			end
		else
			god.highFor = 0
		end
		-- TOWN-GODS-MORE-001: 近くにだれもいない神さまは、その場で立って待つ（サーバーの仕事をへらす）。人が近づくとまた歩く
		if god.state == "calm" and not anyoneNear(root.Position) then
			if god.target then
				god.target = nil
				humanoid:MoveTo(root.Position)
			end
			god.lastWalkPos = root.Position
			continue
		end
		if god.state == "calm" then
			humanoid.WalkSpeed = G.WALK_SPEED * (G.MOVE_MULT or 1)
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
	-- E2E-FIX-001: ふっとんで地図の下へ落ちると、FallenPartsDestroyHeight で体の部品が消え、Humanoid だけが残る。
	-- 前はここで歩くのをやめたままになり、その神さまは（サーバーが終わるまで）街からいなくなった（Studio の 1 人 Play で
	-- クリシュナが総攻撃のあとに消えた）。総攻撃が終わるのを待ってから古い Model をかたづけ、生まれた地区に作り直す
	-- TOWN-GODS-005: 体がまるごと消えた（Model ごと親がなくなった）ときも作り直す（前は作り直さず、その神さまが街からいなくなった）
	if god.model and not god.replaced then
		god.replaced = true
		while god.raid and not god.raid.over do
			task.wait(1)
		end
		local i = table.find(gods, god)
		if i then
			table.remove(gods, i)
		end
		byFighter[god.fighter] = nil
		SmashCombatService.setWanderer(god.fighter, false)
		SmashCombatService.forget(god.fighter)
		god.model:Destroy() -- god.model は nil にしない（休みの task.delay が god.model.Parent を読む）
		task.wait(G.REST)
		spawnGod(god.spawn)
	end
end

-- TOWN-GODS-MORE-001: 神さまが歩く場所。district = 前からの 4 地区（Town13Play.DISTRICT_RECTS）・area = 動かした地区（Town13Map の key）の
-- いちばん広い陸・lm = 名所（Town13LM100.json の id）のまわりの輪
local LM_BY_ID = {}
for _, place in ipairs(LM100.landmarks or {}) do
	LM_BY_ID[place.id] = place
end
local BOOK_BY_ID = {}
for _, card in ipairs(LandmarkBook.LIST) do
	BOOK_BY_ID[card.id] = card
end
-- TOWN-REALMAP-001: 地図どおりの街で、太宰府や島の神さまは、その別エリアの中（PR 489 P2）。エリアが無い時は nil（今までの決まりで街の中に出す）
local function realAreaOf(spawn)
	if not FukuokaTown.isRealMap() then
		return nil
	end
	local id = spawn.lm or spawn.book
	local a = if id then RealCity.areaOfLandmark(id) elseif spawn.area == "dazaifu" or spawn.district == "d_dazaifu" then RealCity.area("dazaifu") else nil
	return a and { kind = "world", x0 = a.rect.x0, x1 = a.rect.x1, z0 = a.rect.z0, z1 = a.rect.z1, front = a.front }
end

-- 歩く場所の、端から端の長さ（世界の studs）
local function spanOf(rect): number
	if rect.kind == "ring" then
		return rect.r * 2 * TownScale.S
	end
	return math.sqrt((rect.x1 - rect.x0) ^ 2 + (rect.z1 - rect.z0) ^ 2) * (if rect.kind == "world" then 1 else TownScale.S)
end

local function areaOf(spawn)
	local real = realAreaOf(spawn)
	if real then
		return real
	end
	if spawn.book then
		-- GODS-UNIQUE-001: LandmarkBook の名所（at は動かす前の街の座標）→ 動かしたあとの座標の輪
		local card = BOOK_BY_ID[spawn.book]
		local p = card and card.at and card.at[1]
		if not p then
			return nil
		end
		local cx, cz = Town13Map.shift(p[1], p[2])
		local r0 = (card.r or 10) + 1
		local ring = (G.ROSTER and G.ROSTER.BOOK_RING) or G.LM_RING or 14
		return { kind = "ring", cx = cx, cz = cz, r0 = r0, r = r0 + ring }
	elseif spawn.lm then
		local place = LM_BY_ID[spawn.lm]
		if not place then
			return nil
		end
		local rr = place.rect
		local hx, hz = (rr[2] - rr[1]) / 2, (rr[4] - rr[3]) / 2
		local inner = math.sqrt(hx * hx + hz * hz) + 1 -- 名所の外わくの外から
		return { kind = "ring", cx = place.x, cz = place.z, r0 = inner, r = inner + (G.LM_RING or 14) }
	elseif spawn.area then
		for _, d in ipairs(Town13Map.DISTRICTS) do
			if d.key == spawn.area then
				local best, size = nil, 0
				for _, l in ipairs(d.land) do
					local a = (l[2] - l[1]) * (l[4] - l[3])
					if a > size then
						best, size = l, a
					end
				end
				return best and { x0 = best[1], x1 = best[2], z0 = best[3], z1 = best[4] }
			end
		end
		return nil
	end
	return Town13Play.DISTRICT_RECTS[spawn.district]
end

-- 出す神さまの表: 前からの GODS（1 体ずつ・地区）と、MORE（同じ神さまを名所や地区にも）。key は 1 体ずつの名前（20 字まで・保存しない）
local function spawnList()
	local byId, count, list = {}, {}, {}
	if G.ROSTER and G.ROSTER.ENABLED then
		-- GODS-UNIQUE-001: 名簿の 1 行 = 1 柱 = 1 か所。Model のない神さま（体がまだ上がっていない）は出さない。key は id（1 柱 1 か所なので _2 は付かない）
		for _, def in ipairs(G.GODS) do
			byId[def.id] = def
		end
		for id, def in pairs(KIT_DEFS) do
			byId[id] = byId[id] or def
		end
		local seen = {}
		for _, row in ipairs(GodRoster.gods or {}) do
			local def = byId[row.id]
			local at = row.spawn or {}
			if def and not seen[row.id] then
				seen[row.id] = true
				if row.level and row.level ~= def.level then
					def = table.clone(def) -- 強さは名簿の level（GODS の表は変えない）
					def.level = row.level
				end
				table.insert(list, {
					def = def,
					key = row.id,
					district = at.district,
					area = at.area,
					lm = at.lm,
					book = at.book,
				})
			end
		end
		return list
	end
	for _, def in ipairs(G.GODS) do
		byId[def.id] = def
		count[def.id] = 1
		table.insert(list, { def = def, district = def.district, key = def.id })
	end
	for _, m in ipairs(G.MORE or {}) do
		local def = byId[m.id]
		if def then
			count[m.id] += 1
			table.insert(list, { def = def, lm = m.lm, area = m.area, key = m.id .. "_" .. count[m.id] })
		else
			warn("[TownGodsService] MORE の神さまがいない: " .. tostring(m.id))
		end
	end
	return list
end

function spawnGod(spawn)
	local def = spawn.def
	local rect = areaOf(spawn)
	local joints = JOINTS[def.id]
	if not (rect and joints and SP.LEVEL[def.level]) then
		warn("[TownGodsService] 表が足りない: " .. tostring(spawn.key))
		return
	end
	local god = { def = def, spawn = spawn, key = spawn.key, rect = rect, state = "calm" }
	refreshIgnore()
	-- TOWN-GODS-MORE-001（Codex #352 P2）: 名所の輪は陸の外（海）が多い所がある（動物園など）。家は 120 回さがし、
	-- それでもなければ SPAWN_RETRY 秒あとにまたさがす（前は 20 回で見つからないと、サーバーが続くあいだその神さまは出なかった）
	local home = pickSpot(god, nil, 120)
	if not home then
		spawn.misses = (spawn.misses or 0) + 1
		if spawn.misses == 1 or spawn.misses % 10 == 0 then
			warn("[TownGodsService] 立てる所が見つからない（あとでまたさがす）: " .. spawn.key)
		end
		task.delay(G.SPAWN_RETRY or 10, spawnGod, spawn)
		return
	end
	spawn.misses = 0
	god.home = home
	-- TOWN-GODS-MORE-001: 家へのひも。実寸の街では歩く場所も S 倍なので S 倍（前は 1 歩ごとに家へもどされた）。
	-- 百道・二見ヶ浦など、歩く場所がそれより広いときは、その端から端（対角）＋ HOME_LEASH まで（ふつうに歩いて家へもどされない）
	god.leash = math.max(G.HOME_LEASH * TownScale.S, spanOf(rect) + G.HOME_LEASH)
	local fighter, model = CoachDummy.create(home + Vector3.new(0, 3.5, 0), Workspace, {
		look = { PARTS_MODEL = def.model, TEXTURE = def.texture, JOINTS = joints },
		tag = string.format(G.TEXT.tag, def.name),
	})
	model.Name = "TownGod_" .. spawn.key -- TOWN-GODS-MORE-001: 1 体ずつの名前（GodTags は TownGod_ で始まるかだけを見る）
	fighter.Name = spawn.key
	setGroup(model, GOD_GROUP)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = G.WALK_SPEED * (G.MOVE_MULT or 1)
	end
	god.fighter, god.model = fighter, model
	byFighter[fighter] = god
	table.insert(gods, god)
	SmashCombatService.resetFighter(fighter)
	SmashCombatService.setWanderer(fighter, true)
	setHint(god, true)
	task.spawn(wander, god)
end

-- ---- TOWN-GODS-GIANT-001: 大きな神さま --------------------------------------------------------------------
-- Ryota 2026-12-15「神々も大はにわと同じく巨大化させて、大きいときだけ襲ってくるようにして。」
-- 実寸の街（HP の戦い）で大はにわが動いているときは、神さま 30 体を 1 倍の人形（CoachDummy）でなく、TownGiantService の
-- 「住んでいる大きな体」として出す。歩く・ねらう（街のモンコンの 13 倍の子だけ）・合図・当たり・HP はぜんぶ TownGiantService（大はにわと同じ決まり）。
-- ここがするのは: 見た目の見本を ReplicatedStorage.TownGodLooks に置く・自分の場所（地区・名所のまわり）に出す・
-- 技が決まったときのアンカレPとランクのパワー（前の総攻撃と同じ数え方: 1 体ごとに GODS_P_EACH・1 日の上限あり）・RESPAWN 秒あとに出し直す。
-- 総攻撃（1 体に当てると全員でけいこ）と 1 倍の人形は、このときは作らない。新しい Remote なし
local GIANT = G.GIANT
local giantGods = {} -- [key] = res（今 出ている神さま）

local function giantOn(): boolean
	local T = Config.TOWN_GIANTS
	return GIANT ~= nil and GIANT.ENABLED == true and TownScale.FIGHT ~= nil and TownScale.FIGHT ~= false and T ~= nil and T.ENABLED == true
end

-- 見た目の見本（R15 の部品と関節だけ。Humanoid はぬく）。クライアント（client/TownGiants）が写して大きくする。
-- 読みこめない神さまは見本なし＝クライアントが土の人形の形で出す
local function makeGiantLooks()
	local store = Instance.new("Folder")
	store.Name = "TownGodLooks"
	store.Parent = ReplicatedStorage
	for _, def in ipairs(G.GODS) do
		task.spawn(function()
			local model = CoachLook.createLook({ PARTS_MODEL = def.model, TEXTURE = def.texture, JOINTS = JOINTS[def.id] })
			if not model then
				return
			end
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid:Destroy()
			end
			local count = 0
			for _, d in ipairs(model:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
					d.Massless = true
					count += 1
				end
			end
			model.Name = def.id
			model:SetAttribute("Parts", count) -- クライアントは、この数の部品がとどいてから写す
			model.Parent = store
		end)
	end
end

-- GODS-UNIQUE-001: Blender の体の見本は、近くに子がいる時だけ TownGodLooks に置く（116 柱を全部置くとスマホが重い）。
-- 一度作った見本は CoachLook がしまっておくので、置き直しは写すだけ。今の 10 体（小さい神さまも使う）はいつも置いたまま
local lazyLooks = {} -- [id] = { far = はなれてからの秒 }
local function putKitLook(def)
	local store = ReplicatedStorage:FindFirstChild("TownGodLooks")
	if not store or store:FindFirstChild(def.id) or lazyLooks[def.id] then
		return
	end
	lazyLooks[def.id] = { far = 0 }
	task.spawn(function()
		local model = CoachLook.createLook({ PARTS_MODEL = def.model, TEXTURE = def.texture, JOINTS = JOINTS[def.id] })
		if not model then
			lazyLooks[def.id] = nil
			return
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:Destroy()
		end
		local count = 0
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
				d.Massless = true
				count += 1
			end
		end
		model.Name = def.id
		model:SetAttribute("Parts", count)
		if lazyLooks[def.id] then
			model.Parent = store
		else
			model:Destroy()
		end
	end)
end

-- GODS-UNIQUE-002: 小さい神さま（TownMinisService）が、子のまわりにいる神さまの見本をたのむ。たのまれて 5 秒は置いておく
local wantedLooks = {} -- [id] = os.clock()
function TownGodsService.wantLooks(ids: { string })
	local t = os.clock()
	for _, id in ipairs(ids) do
		if typeof(id) == "string" and KIT_DEFS[id] then
			wantedLooks[id] = t
		end
	end
end

local function lazyLookLoop()
	local L = G.ROSTER and G.ROSTER.LAZY
	if not L then
		return
	end
	while true do
		task.wait(2)
		local near = {}
		for _, res in pairs(giantGods) do
			local def = res.spawn and res.spawn.def
			if def and def.kit and res.home then
				local reach = L.NEAR + (res.leash or 0) + 200 -- 神さまは家から leash まで歩くので、そのぶん広く
				for _, player in ipairs(Players:GetPlayers()) do
					local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
					if hrp and hrp:IsA("BasePart") and (hrp.Position - res.home).Magnitude < reach then
						near[def.id] = def
						break
					end
				end
			end
		end
		local tNow = os.clock()
		for id, t in pairs(wantedLooks) do
			if tNow - t < 5 then
				near[id] = near[id] or KIT_DEFS[id]
			else
				wantedLooks[id] = nil
			end
		end
		for id, def in pairs(near) do
			if lazyLooks[id] then
				lazyLooks[id].far = 0
			else
				putKitLook(def)
			end
		end
		local store = ReplicatedStorage:FindFirstChild("TownGodLooks")
		for id, info in pairs(lazyLooks) do
			if not near[id] then
				info.far += 2
				if info.far >= L.KEEP then
					lazyLooks[id] = nil
					local tpl = store and store:FindFirstChild(id)
					if tpl then
						tpl:Destroy() -- クライアントはもう写した体を持っているので、見本だけ消す
					end
				end
			end
		end
	end
end

local function giantSpot(god, height: number): Vector3?
	for _ = 1, GIANT.SPOT_TRIES do
		local spot = pickSpot(god, nil, 3)
		local ok = spot and TownGiantService.standable(spot, height)
		if ok then
			return ok
		end
	end
	return nil
end

local spawnGiantGod

local function giantDown(res, player, tell: boolean)
	local gained = 0
	local okP, got = pcall(AnchorPService.godBeaten, player, res.seq, res.key, false)
	if okP then
		gained = got or 0
	else
		warn("[TownGodsService] アンカレPに失敗: " .. tostring(got))
	end
	RankService.event(player, "god") -- RETAIN-RANK-001
	if tell then
		notice(player, if gained > 0 then string.format(GIANT.TEXT.out_p, res.def.name, gained) else string.format(GIANT.TEXT.out, res.def.name))
	end
end

local function giantGone(res)
	if giantGods[res.key] == res then
		giantGods[res.key] = nil
	end
	task.delay(GIANT.RESPAWN, spawnGiantGod, res.spawn)
end

function spawnGiantGod(spawn)
	local def = spawn.def
	local level = GIANT.LEVELS[def.level]
	local rect = areaOf(spawn)
	if not (rect and level) then
		warn("[TownGodsService] 表が足りない: " .. tostring(spawn.key))
		return
	end
	local god = { def = def, spawn = spawn, key = spawn.key, rect = rect }
	local res = nil
	if TownGiantService.active() then
		refreshIgnore()
		local home = giantSpot(god, Config.TOWN_GIANTS.BODY.HEIGHT * level.size)
		if home then
			local body = table.clone(level)
			body.name = def.name
			raidSeq += 1 -- アンカレP の id（この回のサーバーで 1 回ずつ。同じ神さまでも、出し直すたびに新しい番号）
			res = {
				key = spawn.key, look = def.id, def = body, spawn = spawn, seq = raidSeq,
				home = home, leash = math.max(G.HOME_LEASH * TownScale.S, spanOf(rect) + G.HOME_LEASH), wake = GIANT.WAKE,
				text = GIANT.TEXT, onDown = giantDown, onGone = giantGone,
				chase = GIANT.CHASE, -- GODS-CHASE-001: 追う速さ × 5 と、建物の上へジャンプして追う（nil なら前と同じ）
				fight = GIANT.FIGHT, -- GODS-FIGHT-001: パンチ・キックの見せ方と、お互い大きくふっとぶ（nil なら前と同じ）
			}
			if not TownGiantService.addResident(res) then
				res = nil
			end
		end
	end
	if not res then
		spawn.misses = (spawn.misses or 0) + 1
		if spawn.misses == 1 or spawn.misses % 10 == 0 then
			warn("[TownGodsService] 大きな神さまの立てる所が見つからない（あとでまたさがす）: " .. spawn.key)
		end
		task.delay(GIANT.RETRY, spawnGiantGod, spawn)
		return
	end
	spawn.misses = 0
	giantGods[spawn.key] = res
end

local function initGiant()
	makeGiantLooks()
	task.spawn(function()
		local t0 = os.clock()
		while not (FukuokaTown.toWorld(0, 0)) and os.clock() - t0 < 60 do
			task.wait(1)
		end
		task.wait(3)
		for _, spawn in ipairs(spawnList()) do
			spawnGiantGod(spawn)
			task.wait()
		end
	end)
	if G.ROSTER and G.ROSTER.ENABLED and next(KIT_DEFS) ~= nil then
		task.spawn(lazyLookLoop) -- GODS-UNIQUE-001
	end
end

-- 確認用（Studio のコマンドから）: 今の神さまの様子
function TownGodsService.debugState()
	local out = {}
	for key, res in pairs(giantGods) do
		table.insert(out, { id = key, state = "giant", pos = res.home, level = res.spawn.def.level })
	end
	for _, g in ipairs(gods) do
		local root = g.model and g.model:FindFirstChild("HumanoidRootPart")
		table.insert(out, { id = g.key, state = g.state, pos = root and root.Position, kid = g.raid and g.raid.kid.Name, waiting = g.waiting, godOuts = g.godOuts })
	end
	return out
end

function TownGodsService.init()
	if not (G and G.ENABLED and SP and SP.ENABLED and Config.FUKUOKA_TOWN.ENABLED and ST.ENABLED) then
		return
	end
	if giantOn() then
		initGiant() -- TOWN-GODS-GIANT-001: 大きな神さま（1 倍の人形と総攻撃は作らない）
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
	-- モンコンを外したら、すぐおしまい（0.5 秒の見張りを待たない）
	StreetFightService.onOff(function(player)
		local raid = raids[player]
		if raid then
			endRaid(raid, "off")
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local raid = raids[player]
		if raid then
			endRaid(raid, nil)
		end
		raidWait[player] = nil
	end)
	-- 街ができて、地面に光が当たるようになってから出す（読みこみで待つことがあるので、別の流れで）
	task.spawn(function()
		local t0 = os.clock()
		while not (FukuokaTown.toWorld(0, 0)) and os.clock() - t0 < 60 do
			task.wait(1)
		end
		task.wait(3)
		for _, spawn in ipairs(spawnList()) do
			spawnGod(spawn)
			task.wait() -- TOWN-GODS-MORE-001: 30 体を 1 コマで作らない
		end
	end)
end

return TownGodsService
