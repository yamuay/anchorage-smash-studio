-- TOWN-GIANT-001: 街の「大はにわ」の見た目（Config.TOWN_GIANTS・サーバーは server/TownGiantService.luau）。
-- サーバーは Workspace.TownGiants の Configuration の属性（場所 P・速さ V・時刻 PT・向き Face・状態 State・HP・合図 Atk など）だけを書く。
-- ここは、その属性から自分の画面に体（当たりのない部品）・名前と HP の札・合図の赤い輪・たおれる動きを作る。
-- 街の乗り物（TownTraffic）と同じ考え: 物理を使わず、毎フレーム CFrame を置くだけなのでスマホでも軽い。サーバーへは何も送らない。
-- 当たったか・HP・勝ち負けはサーバーが決める（ここの見た目がずれても、決まりは変わらない）。
-- 見た目: 九州の古墳のはにわから作ったオリジナルの土の人形（丸いつつの体・丸い目と口）。ほかの作品の巨人はまねない。
-- TOWN-GODS-GIANT-001（Ryota 2026-12-15「神々も大はにわと同じく巨大化させて、大きいときだけ襲ってくるようにして。」）:
-- Kind = "god" の体は街の神さま。サーバー（TownGodsService）が ReplicatedStorage.TownGodLooks に置いた見本（R15 の部品と関節）を写して、
-- 大はにわと同じ高さ（BODY.HEIGHT × Size）に大きくする。根の部品だけを毎フレーム置き、首・かた・またの関節（C0）を回して、歩き・合図・よろけを見せる。
-- 見本がとどかないときは、土の人形の形で出す（名前の札は神さまの名前）。カメラから GOD_SHOW より遠い神さまの体はしまう（30 体ぶんをかかない）
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local CombatMotionConfig = require(Shared.CombatMotionConfig)
local HeroLook = require(Shared.HeroLook) -- HERO-CHARS-001
local SoundFx = require(script.Parent.SoundFx)

local G = Config.TOWN_GIANTS
local GF = Config.TOWN_GODS and Config.TOWN_GODS.GIANT and Config.TOWN_GODS.GIANT.FIGHT -- GODS-FIGHT-001
local GC = Config.TOWN_GODS and Config.TOWN_GODS.GIANT and Config.TOWN_GODS.GIANT.CHASE -- GODS-CHASE-001
-- GODS-FAST-001: 大きな神さまとの戦いを速くする数（切ってあれば nil = 前と同じ見た目）
local GFAST = if GF and GF.ENABLED and GF.FAST and GF.FAST.ENABLED then GF.FAST else nil
local CHASE_ON = GC ~= nil and GC.ENABLED == true
local SH = if type(Config.GODS_SHADOW) == "table" and Config.GODS_SHADOW.ENABLED == true then Config.GODS_SHADOW else nil -- GODS-SHADOW-001
local SHG = SH and SH.GIANT

local TownGiants = {}

local BLACK = Color3.fromRGB(34, 26, 22)
local RED = Color3.fromRGB(255, 70, 60)
local SHOW_DIST = 4500 -- カメラからこれより遠い大はにわは部品を動かさない（studs）
local SOUND_DIST = 900 -- 当たった音が聞こえる距離
local OCCLUDE_ALPHA = 0.7 -- カメラと自分のあいだの大はにわの、すけぐあい
local GOD_SHOW = 2600 -- カメラからこれより遠い神さまの体は、しまう（札が見える 2200 より少し遠く）
local GOD_WAIT = 15 -- 神さまの見本がとどくのを待つ秒（だめなら土の人形の形）
-- 見本がないときの神さまの色（白い土と金）と、合図の長さの予備
local GOD_FALLBACK = { name = "", size = 1, color = { 236, 222, 190 }, trim = { 204, 164, 84 }, punch = { 1 }, stomp = { 1.2 } }
-- 組 → 関節（Motor6D）の名前
local GOD_JOINTS = {
	head = "Neck", armL = "LeftShoulder", armR = "RightShoulder", legL = "LeftHip", legR = "RightHip",
	-- GODS-FIGHT-001: ひじ・ひざ・こし（パンチとキックの形）。見本にない関節は何もしない
	waist = "Waist", elbowL = "LeftElbow", elbowR = "RightElbow", kneeL = "LeftKnee", kneeR = "RightKnee",
	hip = "Root", footL = "LeftAnkle", footR = "RightAnkle", -- MOTION-BIO-001: 腰を回す・足のうらを平らに
}
local EXTRA_JOINTS = { "waist", "elbowL", "elbowR", "kneeL", "kneeR", "footL", "footR" }

-- ---- GODS-FIGHT-001: 神さまの技の形（ラジアン。x = 前へ上げる〔ひざは −で曲げる〕・y = こしをひねる〔+で左へ〕・z = 横へ開く〔右の手足は +〕）
-- c = かまえ（合図の間にここまで）・h = 打ちぬいた形。lunge = 打つときに前へ出る（体の高さの割合）・drop = 体を下げる（体の高さの割合）
-- 体（body）の x は +でのけぞる・−で前へ。z は +で左へかたむく
local V = Vector3.new
-- GODS-SHADOW-001: 技の形（MOVES）と形のまぜ方は client/GodShadow へ移した（小さい神さまのシャドー・スパーと使い回す）
local GodShadow = require(script.Parent.GodShadow)
local MotionClips = require(script.Parent.MotionClips) -- MOTION-BIO-001: プレイヤーと同じ動きのデータ
local MOVES = GodShadow.MOVES
local FADE = 0.14 -- MOTION-BIO-001: 形が切りかわる時（ふっとび → 着地 → ガードなど）のつなぎの秒
local SNAP, HOLD, BACK = 0.09, 0.35, 0.3 -- 打ちぬく秒・その形のまま・もどる秒（サーバーの recover 0.7 秒の中）
-- GODS-FAST-001: 大きな神さま（rig のある体）だけ、サーバーの recover が短い（GFAST.RECOVER）ので同じ割合でちぢめる（打ちぬきは少しだけ速く）。
-- 大はにわ・ウェーブは前のまま（Codex #458 A1 P2）
local FSNAP, FHOLD, FBACK = SNAP, HOLD, BACK
if GFAST then
	local k = math.clamp(GFAST.RECOVER / 0.7, 0.2, 1)
	FSNAP, FHOLD, FBACK = 0.09 * math.max(k, 0.7), 0.35 * k, 0.3 * k
end
local FLY_SHAKE = 0.12 -- GODS-FAST-001: ふっとびを受け取った時から、体が小さくふるえる秒（見た目だけ）
local FLINCH_SHOW = 0.16 -- GODS-FAST-001: 当たるたびの のけぞりを見せる秒（見た目だけ）
local ease = GodShadow.ease

local WATER_RING = Color3.fromRGB(150, 215, 240) -- GODS-WATER-001

local function angles(v: Vector3): CFrame
	return CFrame.Angles(v.X, v.Y, v.Z)
end

-- 見た目だけの衝げき（地面の輪が広がる・光の玉がはじける）。当たり・物理なし
local function shockRing(parent: Instance, center: Vector3, radius: number, color: Color3)
	local d = Instance.new("Part")
	d.Shape = Enum.PartType.Cylinder
	d.Material = Enum.Material.Neon
	d.Color = color
	d.Transparency = 0.25
	d.Anchored = true
	d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
	d.CastShadow = false
	d.Size = Vector3.new(0.8, radius * 0.6, radius * 0.6)
	d.CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.pi / 2)
	d.Parent = parent
	local tw = TweenService:Create(d, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.4, radius * 2.6, radius * 2.6), Transparency = 1 })
	tw:Play()
	task.delay(0.45, function()
		d:Destroy()
	end)
end

local function burstBall(parent: Instance, position: Vector3, size: number, color: Color3)
	local b = Instance.new("Part")
	b.Shape = Enum.PartType.Ball
	b.Material = Enum.Material.Neon
	b.Color = color
	b.Transparency = 0.2
	b.Anchored = true
	b.CanCollide, b.CanTouch, b.CanQuery = false, false, false
	b.CastShadow = false
	b.Size = Vector3.one * 6 * size
	b.CFrame = CFrame.new(position)
	b.Parent = parent
	local tw = TweenService:Create(b, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * 30 * size, Transparency = 1 })
	tw:Play()
	task.delay(0.3, function()
		b:Destroy()
	end)
end
local IMPACT = Color3.fromRGB(255, 236, 140)

local looksFolder: Folder? = nil
local looks = {} -- [node] = look

local function rgb(t): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

-- ---- 体を作る（size 1 = 高さ 70 studs・足もとが原点・前は -Z） ---------------------------------------------------
-- 組: body（体ごと）・head・armL・armR・legL・legR。それぞれの軸（studs）のまわりで回す
local PIVOTS = {
	body = Vector3.new(0, 0, 0),
	head = Vector3.new(0, 46, 0),
	armL = Vector3.new(-16.5, 41, 0),
	armR = Vector3.new(16.5, 41, 0),
	legL = Vector3.new(-7.5, 16, 0),
	legR = Vector3.new(7.5, 16, 0),
}
local UP = CFrame.Angles(0, 0, math.pi / 2) -- 円柱（x の向き）を立てる
local FRONT = CFrame.Angles(0, math.pi / 2, 0) -- 円柱を前後の向きに

-- { 組, 形, 大きさ, まん中（体の原点から）, 色の名前, 回し, 材質 }
local function partsFor(kind: string)
	local list = {
		{ "legL", "cyl", Vector3.new(16, 11, 11), Vector3.new(-7.5, 8, 0), "trim", UP },
		{ "legR", "cyl", Vector3.new(16, 11, 11), Vector3.new(7.5, 8, 0), "trim", UP },
		{ "body", "cyl", Vector3.new(7, 36, 36), Vector3.new(0, 18.5, 0), "main", UP }, -- すそ
		{ "body", "cyl", Vector3.new(26, 30, 30), Vector3.new(0, 33, 0), "main", UP }, -- どう
		{ "body", "cyl", Vector3.new(2.6, 32, 32), Vector3.new(0, 30, 0), "trim", UP }, -- おび
		{ "head", "cyl", Vector3.new(15, 22, 22), Vector3.new(0, 53.5, 0), "main", UP },
		{ "head", "ball", Vector3.new(22, 18, 22), Vector3.new(0, 61, 0), "main" },
		{ "head", "cyl", Vector3.new(1.2, 5, 5), Vector3.new(-4.6, 56, -10.6), "black", FRONT }, -- 目
		{ "head", "cyl", Vector3.new(1.2, 5, 5), Vector3.new(4.6, 56, -10.6), "black", FRONT },
		{ "head", "cyl", Vector3.new(1.2, 6.5, 6.5), Vector3.new(0, 49.6, -10.6), "black", FRONT }, -- 口
		{ "armL", "cyl", Vector3.new(20, 6.4, 6.4), Vector3.new(-18.5, 32, 0), "main", UP },
		{ "armL", "ball", Vector3.new(8, 8, 8), Vector3.new(-18.5, 21.5, 0), "trim" },
		{ "armR", "cyl", Vector3.new(20, 6.4, 6.4), Vector3.new(18.5, 32, 0), "main", UP },
		{ "armR", "ball", Vector3.new(8, 8, 8), Vector3.new(18.5, 21.5, 0), "trim" },
	}
	if kind == "stone" then
		-- 岩: かたの石と、頭のこけ
		table.insert(list, { "body", "block", Vector3.new(11, 7, 12), Vector3.new(-13, 45, 0), "trim" })
		table.insert(list, { "body", "block", Vector3.new(11, 7, 12), Vector3.new(13, 45, 0), "trim" })
		table.insert(list, { "head", "ball", Vector3.new(15, 5, 15), Vector3.new(0, 68, 0), "moss" })
	elseif kind == "thunder" then
		-- かみなり: 頭の光る 2 本のつの
		table.insert(list, { "head", "block", Vector3.new(2.4, 13, 2.4), Vector3.new(-6, 73, 0), "neon", CFrame.Angles(0, 0, math.rad(18)) })
		table.insert(list, { "head", "block", Vector3.new(2.4, 13, 2.4), Vector3.new(6, 73, 0), "neon", CFrame.Angles(0, 0, math.rad(-18)) })
		table.insert(list, { "body", "cyl", Vector3.new(1.4, 31, 31), Vector3.new(0, 38, 0), "neon", UP })
	elseif kind == "king" then
		-- 大王: かんむりと赤いおび
		table.insert(list, { "head", "cyl", Vector3.new(4, 20, 20), Vector3.new(0, 69, 0), "crown", UP })
		for i = 0, 4 do
			local a = i / 5 * 2 * math.pi
			table.insert(list, { "head", "block", Vector3.new(3, 7, 3), Vector3.new(math.sin(a) * 8.5, 73.5, math.cos(a) * 8.5), "crown" })
		end
		table.insert(list, { "body", "cyl", Vector3.new(4, 32.5, 32.5), Vector3.new(0, 24, 0), "trim", UP })
	end
	return list
end

-- ---- HERO-CHARS-001: 作りこんだ体の見本（ReplicatedStorage.HeroLooks.Haniwa_<種類>） -----------------------------------
-- 部品の名前と組（PIVOTS の名前）は下の表のとおり。足もと = Origin_Marker_Haniwa。見本の大きさは 1/14（size 1 = 高さ 70 studs）。
-- 表の部品が画像つきで全部そろわない時（HeroLook が確かめる）は nil（今までの円柱と玉の体で出す）
local HERO_SCALE = 14
local HERO_MARKER = "Origin_Marker_Haniwa"
local HERO_LOOK = { clay = "clay", first = "clay", stone = "stone", thunder = "thunder", runboss = "boss", king = "king" }
local HERO_BASE = { legL__hero = "legL", legR__hero = "legR", armL__hero = "armL", armR__hero = "armR", body__hero = "body", head__hero = "head" }
local HERO_EXTRA = {
	stone = { stoneBody__hero = "body", stoneHead__hero = "head" },
	thunder = { thunderBody__hero = "body" },
	king = { kingBody__hero = "body", kingHead__hero = "head" },
}
-- 写した部品を返す（親を付けかえて、そのまま使ってよい）
local function heroPartsFor(kind: string)
	local look = HERO_LOOK[kind]
	if not look then
		return nil
	end
	local groupOf, names = table.clone(HERO_BASE), { HERO_MARKER }
	for name, group in pairs(HERO_EXTRA[look] or {}) do
		groupOf[name] = group
	end
	for name in pairs(groupOf) do
		table.insert(names, name)
	end
	local copy = HeroLook.clone("Haniwa_" .. look, names)
	if not copy then
		return nil
	end
	local origin = copy.parts[HERO_MARKER].Position
	local list = {}
	for name, group in pairs(groupOf) do
		local part = copy.parts[name]
		part.Parent = nil
		-- 取りこんだ FBX は上下の軸で 180 度回っている（TownRobotService と同じ戻し方）
		table.insert(list, { part = part, group = group, cf = CFrame.Angles(0, math.pi, 0) * (part.CFrame - origin) })
	end
	copy.container:Destroy()
	return list
end

-- ---- 神さまの体（見本を写して大きくする） --------------------------------------------------------------------
local function godTemplate(node: Instance): Model?
	local store = ReplicatedStorage:FindFirstChild("TownGodLooks")
	local id = node:GetAttribute("Look")
	local tpl = if store and typeof(id) == "string" then store:FindFirstChild(id) else nil
	if not tpl or not tpl:IsA("Model") then
		return nil
	end
	-- サーバーが書いた数の部品が、ぜんぶとどいてから
	local want = tpl:GetAttribute("Parts")
	local n = 0
	for _, d in ipairs(tpl:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return if typeof(want) == "number" and n >= want then tpl else nil
end

local function buildRig(node: Instance, size: number)
	local tpl = godTemplate(node)
	if not tpl then
		return nil
	end
	local model = tpl:Clone()
	local root = model:FindFirstChild("HumanoidRootPart")
	local _, box = model:GetBoundingBox()
	if not (root and root:IsA("BasePart")) or box.Y < 0.5 then
		model:Destroy()
		return nil
	end
	model.Name = "GodBody"
	model.PrimaryPart = root
	model:ScaleTo(G.BODY.HEIGHT * size / box.Y)
	local cf, scaled = model:GetBoundingBox()
	local meshes, joints = {}, {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = d == root -- 根だけ止めて、ほかは関節でついてくる（物理は動かない）
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			d.Massless = true
			if d ~= root then
				table.insert(meshes, d)
			end
		elseif d:IsA("Motor6D") then
			joints[d.Name] = { motor = d, c0 = d.C0, last = CFrame.identity }
		end
	end
	local glow = Instance.new("Highlight")
	glow.FillColor = Color3.new(1, 1, 1)
	glow.FillTransparency = 0.35
	glow.OutlineTransparency = 1
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Enabled = false
	glow.Parent = model
	return {
		model = model, root = root, meshes = meshes, joints = joints, glow = glow,
		legScale = GodShadow.legScale(function(name)
			local j = joints[name]
			return j and j.motor
		end),
		-- 足のうら（体の原点）から根の部品のまん中まで
		offset = Vector3.new(0, root.Position.Y - (cf.Position.Y - scaled.Y / 2), 0),
		lastCF = nil, shown = true,
	}
end

local function turnJoint(rig, group: string, rot: CFrame)
	local j = rig.joints[GOD_JOINTS[group]]
	if j and j.last ~= rot then
		j.last = rot
		j.motor.C0 = j.c0 * rot
	end
end

-- GODS-TAG-001: 神さまの名札が見える遠さ（自分の体から・studs）。名簿（ROSTER）が OFF・数がない時は math.huge（前と同じ = カメラから 2200 まで）
local GOD_TAG_DIST = math.huge
do
	local r = Config.TOWN_GODS and Config.TOWN_GODS.ROSTER
	if r and r.ENABLED and type(r.TAG_DIST) == "number" then
		GOD_TAG_DIST = r.TAG_DIST
	end
end

local function build(node: Configuration)
	local kind = node:GetAttribute("Kind")
	local isGod = kind == "god"
	local def = if isGod then GOD_FALLBACK elseif typeof(kind) == "string" then G.KINDS[kind] else nil
	if not def or not looksFolder then
		return nil
	end
	local sizeAttr = node:GetAttribute("Size")
	local size = if typeof(sizeAttr) == "number" and sizeAttr > 0 then sizeAttr else def.size
	local label = node:GetAttribute("Label")
	local rig = if isGod then buildRig(node, size) else nil
	if isGod then
		kind = "clay" -- 見本がないときの形
	end
	local colors = {
		main = rgb(def.color), trim = rgb(def.trim), black = BLACK,
		moss = Color3.fromRGB(96, 132, 72), neon = Color3.fromRGB(255, 240, 120), crown = Color3.fromRGB(250, 208, 70),
	}
	local model = Instance.new("Model")
	model.Name = "GiantLook_" .. node.Name
	local parts, offsets, groups, baseColors = {}, {}, {}, {}
	local hero = if isGod then nil else heroPartsFor(kind)
	for _, h in ipairs(hero or {}) do
		local p = h.part
		local k = HERO_SCALE * size
		p.Size *= k
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		if p.Name == "thunderBody__hero" then
			p:ClearAllChildren() -- かみなりの胸の輪は、前と同じように光る
			p.Color, p.Material = colors.neon, Enum.Material.Neon
		end
		p.Parent = model
		table.insert(parts, p)
		table.insert(groups, h.group)
		table.insert(offsets, CFrame.new(h.cf.Position * k - PIVOTS[h.group] * size) * h.cf.Rotation)
		table.insert(baseColors, p.Color)
	end
	local glow = nil
	if hero then
		-- 画像の体は Color で白くできないので、当たった時の光は神さまと同じ Highlight
		glow = Instance.new("Highlight")
		glow.FillColor = Color3.new(1, 1, 1)
		glow.FillTransparency = 0.3
		glow.OutlineTransparency = 1
		glow.DepthMode = Enum.HighlightDepthMode.Occluded
		glow.Enabled = false
		glow.Adornee = model
		glow.Parent = model
	end
	for _, d in ipairs(if rig then {} else partsFor(kind)) do
		if hero and not (d[5] == "neon" and d[1] == "head") then
			continue -- 作りこんだ体のときは、かみなりのつのだけを足す
		end
		local p = Instance.new("Part")
		p.Shape = if d[2] == "cyl" then Enum.PartType.Cylinder elseif d[2] == "ball" then Enum.PartType.Ball else Enum.PartType.Block
		p.Size = d[3] * size
		p.Color = colors[d[5]]
		p.Material = if d[5] == "neon" then Enum.Material.Neon elseif d[5] == "crown" then Enum.Material.Metal elseif kind == "stone" then Enum.Material.Slate else Enum.Material.Sand
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.CastShadow = d[5] ~= "black"
		p.Parent = model
		table.insert(parts, p)
		table.insert(groups, d[1])
		-- 組の軸から見た場所
		table.insert(offsets, CFrame.new((d[4] - PIVOTS[d[1]]) * size) * (d[6] or CFrame.identity))
		table.insert(baseColors, p.Color)
	end
	-- 名前と HP の札（頭の上）
	local anchor = Instance.new("Part")
	anchor.Name = "TagAnchor"
	anchor.Size = Vector3.one
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanTouch, anchor.CanQuery = false, false, false
	anchor.Parent = model
	local gui = Instance.new("BillboardGui")
	gui.Name = "GiantTag"
	gui.Size = UDim2.fromOffset(150, 40)
	gui.StudsOffset = Vector3.new(0, 8 * size, 0)
	gui.MaxDistance = 2200
	gui.Enabled = false -- GODS-TAG-001: 場所が決まるまで出さない（まだ遠い神さまの札が、地図のまん中に積み重なっていた）。下の update が出す
	gui.LightInfluence = 0
	gui.Parent = anchor
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, 0, 0, 22)
	name.Font = Enum.Font.SourceSansBold
	name.TextScaled = true
	name.TextColor3 = Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0.3
	name.Text = if typeof(label) == "string" then label else def.name
	name.Parent = gui
	local back = Instance.new("Frame")
	back.Size = UDim2.new(1, -20, 0, 10)
	back.Position = UDim2.fromOffset(10, 26)
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	back.BorderSizePixel = 0
	back.Parent = gui
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(240, 90, 70)
	fill.BorderSizePixel = 0
	fill.Parent = back
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 5)
	corner.Parent = back
	corner:Clone().Parent = fill
	-- 合図の「！」
	local bang = Instance.new("BillboardGui")
	bang.Name = "GiantBang"
	bang.Size = UDim2.fromOffset(46, 46)
	bang.StudsOffset = Vector3.new(0, 20 * size, 0)
	bang.MaxDistance = 2200
	bang.LightInfluence = 0
	bang.Enabled = false
	bang.Parent = anchor
	local bangText = Instance.new("TextLabel")
	bangText.BackgroundTransparency = 1
	bangText.Size = UDim2.fromScale(1, 1)
	bangText.Font = Enum.Font.SourceSansBold
	bangText.TextScaled = true
	bangText.TextColor3 = Color3.fromRGB(255, 230, 60)
	bangText.TextStrokeTransparency = 0
	bangText.Text = "！"
	bangText:SetAttribute("NoTranslate", true)
	bangText.Parent = bang
	-- GODS-FIGHT-001: 合図の間、頭の上に技の名前（ジャブ・ハイキック など）。字は画面の言葉に訳される
	local moveTag = Instance.new("BillboardGui")
	moveTag.Name = "GiantMove"
	moveTag.Size = UDim2.fromOffset(220, 44)
	moveTag.StudsOffset = Vector3.new(0, 13 * size, 0)
	moveTag.MaxDistance = 2200
	moveTag.LightInfluence = 0
	moveTag.AlwaysOnTop = true
	moveTag.Enabled = false
	moveTag.Parent = anchor
	local moveText = Instance.new("TextLabel")
	moveText.BackgroundTransparency = 1
	moveText.Size = UDim2.fromScale(1, 1)
	moveText.Font = Enum.Font.SourceSansBold
	moveText.TextScaled = true
	moveText.TextColor3 = Color3.fromRGB(255, 230, 60)
	moveText.TextStrokeTransparency = 0
	moveText.Text = ""
	moveText.Parent = moveTag
	if isGod then
		-- Studio で、13 倍で戦う近さから見ると、技の名前が神さまの名前の札に重なって読めなかった。
		-- 名前の札と同じ所から、画面の上へ「！」→ 技の名前 → 神さまの名前の順にならべる（大はにわの札は前と同じ）
		moveTag.StudsOffset = gui.StudsOffset
		moveTag.SizeOffset = Vector2.new(0, 1.05)
		bang.StudsOffset = gui.StudsOffset
		bang.SizeOffset = Vector2.new(0, 2.1)
	end
	-- 合図の赤い輪（外の輪と、当たる時刻に向かって広がる中の丸）
	local function disc(transparency: number)
		local d = Instance.new("Part")
		d.Shape = Enum.PartType.Cylinder
		d.Material = Enum.Material.Neon
		d.Color = RED
		d.Transparency = transparency
		d.Anchored = true
		d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
		d.CastShadow = false
		d.Size = Vector3.new(0.6, 1, 1)
		d.Parent = nil
		return d
	end
	if rig then
		rig.model.Parent = model
	end
	model.Parent = looksFolder
	local look = {
		rig = rig,
		node = node, def = def, size = size, model = model, parts = parts, offsets = offsets, groups = groups, colors = baseColors, glow = glow,
		cfs = table.create(#parts), anchor = anchor, fill = fill, bang = bang, ring = disc(0.8), core = disc(0.55),
		moveTag = moveTag, moveText = moveText, fxST = node:GetAttribute("ST"), lastStruck = node:GetAttribute("StruckAt"), lastAtk = nil,
		pos = nil, face = nil, phase = 0, lastHitSeen = node:GetAttribute("HitAt"), flashUntil = 0, faded = false,
	}
	return look
end

local function destroy(look)
	if look.rig then
		look.rig.model:Destroy() -- しまってある（親なし）ときも消す
	end
	look.model:Destroy()
	look.ring:Destroy()
	look.core:Destroy()
end

-- ---- 毎フレーム --------------------------------------------------------------------------------------------
-- GODS-SHADOW-001: サーバーが決めたスパーの相手（2 体とも止まっていて、おたがいを相手にしている時だけ）
local function sparOf(node: Instance, now: number, pos: Vector3)
	local untilT, with, t0 = node:GetAttribute("SparUntil"), node:GetAttribute("SparWith"), node:GetAttribute("SparT")
	if typeof(untilT) ~= "number" or now >= untilT or typeof(with) ~= "string" or typeof(t0) ~= "number" then
		return nil
	end
	local other = node.Parent and node.Parent:FindFirstChild(with)
	if not other or other:GetAttribute("State") ~= "walk" or other:GetAttribute("SparWith") ~= node.Name then
		return nil
	end
	local ov = other:GetAttribute("V")
	if typeof(ov) == "Vector3" and ov.Magnitude > 3 then
		return nil
	end
	local look = looks[other]
	local op = if look and look.pos then look.pos else other:GetAttribute("P")
	if typeof(op) ~= "Vector3" or (op - pos).Magnitude > SHG.SHOW_DIST then
		return nil
	end
	local osize = other:GetAttribute("Size")
	return { pos = op, first = node:GetAttribute("SparA") == true, t0 = t0, pair = math.floor(t0 * 10) % 9973,
		size = if typeof(osize) == "number" then osize else 1 }
end

local function rotX(a: number): CFrame
	return CFrame.Angles(a, 0, 0)
end

-- GODS-FAST-001: ふっとびの「止まる」秒（ST からの秒）。サーバーの FlyStop（0 もふくむ数）があるときだけ（nil = 前の飛び方）。
-- 体の場所は、サーバーと同じ FlyStop・同じ式でかく（サーバーは同じ時刻でとちゅうのビルをこわすので、届くのがおそくても
-- 体がビルに着く時とこわれる時が合う。Codex #458 A3 P2: 遅れの分を止まりに足すと、体が着く前にビルがこわれた）。
-- 届くのがおそくて止まりが見えない分は、受け取った時から FLY_SHAKE 秒のふるえ（場所に足すだけの見た目）で見せる
local function flyStopOf(look, node: Instance, st: any, now: number, ft: number): number?
	local stop = node:GetAttribute("FlyStop")
	if typeof(stop) ~= "number" or typeof(st) ~= "number" or ft <= 0 then
		return nil
	end
	if look.flySeenST ~= st then
		look.flySeenST, look.flySeenAt = st, now
	end
	return math.clamp(stop, 0, ft * 0.5)
end

-- 合図の長さ（秒）。サーバーが書いた AtkT を先に（神さまは KINDS にない）
local function windupOf(look, atkKind): number
	local t = look.node:GetAttribute("AtkT")
	if typeof(t) == "number" and t > 0 then
		return t
	end
	return if atkKind == "stomp" then look.def.stomp[1] else look.def.punch[1]
end

local function update(look, dt: number, now: number, camPos: Vector3, focus: Vector3?)
	local node = look.node
	local p, v, pt = node:GetAttribute("P"), node:GetAttribute("V"), node:GetAttribute("PT")
	local face = node:GetAttribute("Face")
	if typeof(p) ~= "Vector3" or typeof(v) ~= "Vector3" or typeof(pt) ~= "number" or typeof(face) ~= "Vector3" then
		return
	end
	local size = look.size
	-- 場所: サーバーの場所から、速さで少し先を読む。見た目は、そこへなめらかに近づける
	-- TOWN-GIANT-002（Codex PR #377 P2）: サーバーは同じ速さで歩く間は 0.5 秒ごとに場所を送る。先読みはその間かくより長い 1.2 秒まで
	-- （前は 0.6 秒で止まり、送る間かくは 1 秒だったので、止まっては追いつく見え方になり、見えている体と当たりの場所がずれた）
	local want = p + v * math.clamp(now - pt, 0, 1.2)
	-- GODS-CHASE-001: 速く走る神さま（500 studs/秒ほど）は、近づける強さも上げる（前のままだと、見えている体が当たりの場所より 50 studs おくれる）
	look.pos = if look.pos and (look.pos - want).Magnitude < 400 then look.pos:Lerp(want, math.min(1, dt * (10 + (if CHASE_ON and look.rig then math.max(0, v.Magnitude - 200) / 15 else 0)))) else want
	look.face = if look.face then look.face:Lerp(face, math.min(1, dt * 6)) else face
	local state = node:GetAttribute("State")
	local st = node:GetAttribute("ST")
	local since = if typeof(st) == "number" then math.max(0, now - st) else 0
	local shake = Vector3.zero -- GODS-FAST-001: ふっとびを受け取った時のふるえ（かく姿勢にだけ足す）
	-- GODS-WATER-001: 水の中に着いた時に 1 回だけ、着いた所の水の面に水色の輪（次のジャンプがもう始まっていても、前の着いた所に出す）
	local splash = look.splash
	if splash and (state ~= "jump" or st ~= splash.st) then
		look.splash = nil
		shockRing(looksFolder :: Folder, splash.at + Vector3.new(0, 0.2, 0), G.BODY.RADIUS * size, WATER_RING)
	end
	-- GODS-FIGHT-001: ふっとんでいる神さまは、飛びはじめ（FlyFrom）から落ちる所（P）へ山なりに
	-- GODS-CHASE-001: 建物の上へ・下へジャンプする神さま（jump）も同じ山なり
	if state == "fly" or state == "jump" then
		local from, h, ft = node:GetAttribute("FlyFrom"), node:GetAttribute("FlyH"), node:GetAttribute("FlyT")
		if typeof(from) == "Vector3" and typeof(h) == "number" and typeof(ft) == "number" and ft > 0 then
			local u = math.clamp(since / ft, 0, 1)
			local arc = node:GetAttribute("FlyArc")
			if state == "jump" and arc ~= nil then
				-- GODS-WATER-001: 水を飛びこえるジャンプは山なり（サーバーの arcClear と同じ式）
				look.pos = from:Lerp(p, u) + Vector3.new(0, 4 * h * u * (1 - u), 0)
				look.splash = if arc == "wet" then { st = st, at = p } else nil
			elseif state == "jump" then
				-- サーバーが確かめた道すじ（TownGiantService.jumpClear）と同じ 3 本をなぞる: 低いほうの所でまっすぐ上（高いほう＋h まで）→ 横 → まっすぐ下
				-- （前は上と横へ同時に動いて、屋根のふちの中を通った。Codex #414 P1）
				local top = math.max(from.Y, p.Y) + h
				local a, b = Vector3.new(from.X, top, from.Z), Vector3.new(p.X, top, p.Z)
				local l1, l2, l3 = top - from.Y, (b - a).Magnitude, top - p.Y
				local go = ease(u) * (l1 + l2 + l3)
				if go <= l1 then
					look.pos = from:Lerp(a, go / math.max(l1, 0.01))
				elseif go <= l1 + l2 then
					look.pos = a:Lerp(b, (go - l1) / math.max(l2, 0.01))
				else
					look.pos = b:Lerp(p, (go - l1 - l2) / math.max(l3, 0.01))
				end
			else
				local stop = flyStopOf(look, node, st, now, ft)
				if stop then
					-- GODS-FAST-001: 当たった一しゅん止まって（少しふるえる）、ぐんと飛び出して終わりにゆるむ（サーバーの arcAt と同じ式）
					local w = math.clamp((since - stop) / math.max(ft - stop, 0.01), 0, 1)
					local e = 1 - (1 - w) * (1 - w)
					look.pos = from:Lerp(p, e) + Vector3.new(0, 4 * h * w * (1 - w), 0)
					-- 受け取った時から FLY_SHAKE 秒、左右に小さくふるえる（だんだん小さく）。かく姿勢にだけ足す
					-- （look.pos に足すと、着地後の場所のつなぎにずれが残る。Codex #458 A4 P3）
					local k = 1 - (now - (look.flySeenAt or now)) / FLY_SHAKE
					if k > 0 then
						shake = Vector3.new(-face.Z, 0, face.X) * (math.sin(now * 90) * 0.6 * look.size * k)
					end
				else
					look.pos = from:Lerp(p, u) + Vector3.new(0, 4 * h * u * (1 - u), 0)
				end
			end
			look.face = face
		end
	end
	local pos = look.pos :: Vector3
	local f = look.face :: Vector3
	if f.Magnitude < 0.01 then
		f = face
	end
	local camDist = (pos - camPos).Magnitude
	local rig = look.rig
	if rig then
		local show = camDist <= GOD_SHOW or state == "down"
		if show ~= rig.shown then
			rig.shown = show
			rig.model.Parent = if show then look.model else nil
		end
		if not show then
			if look.ring.Parent ~= nil then
				look.ring.Parent = nil
				look.core.Parent = nil
			end
			look.bang.Enabled = false
			look.moveTag.Enabled = false
			look.anchor.GiantTag.Enabled = false -- GODS-TAG-001: 体をしまっている間は、札もしまう
			return
		end
	end
	if camDist > SHOW_DIST and state ~= "down" then
		look.anchor.GiantTag.Enabled = false
		return
	end
	local speed = v.Magnitude
	local walking = state == "walk" and speed > 3
	if walking then
		look.phase += dt * (if CHASE_ON and look.rig then math.min(speed, 320) else speed) / (9 * size) -- GODS-CHASE-001: 速く走っても、足の動きが見える速さまで
	end
	local s = math.sin(look.phase)
	-- 組ごとの回し
	local bodyTilt, bob = CFrame.identity, 0
	local head, armL, armR, legL, legR = CFrame.identity, CFrame.identity, CFrame.identity, CFrame.identity, CFrame.identity
	local alpha = 0 -- 0 = ふつう・1 = 消えた
	local offset = shake
	if walking then
		legL, legR = rotX(s * 0.5), rotX(-s * 0.5)
		armL, armR = rotX(-s * 0.35), rotX(s * 0.35)
		bodyTilt = CFrame.Angles(0, 0, s * 0.05)
		bob = math.abs(math.cos(look.phase)) * 1.6 * size
	else
		local born = node:GetAttribute("Born")
		local idle = math.sin(now * 1.6 + (if typeof(born) == "number" then born % 6 else 0))
		armL, armR = rotX(idle * 0.06), rotX(-idle * 0.06)
		head = CFrame.Angles(0, idle * 0.12, 0)
	end
	local atkKind = node:GetAttribute("AtkKind")
	local move = node:GetAttribute("AtkMove")
	local mv = if GF and GF.ENABLED and typeof(move) == "string" then MOVES[move] else nil
	local pose = nil -- GODS-FIGHT-001: 神さまの技の形（このときは下の前の動きを使わない）
	local spin = CFrame.identity -- 体のまん中のまわりの回り（ふっとぶとき）
	if mv and state == "windup" then
		local atkAt = node:GetAttribute("AtkAt")
		local total = windupOf(look, atkKind)
		local u = if typeof(atkAt) == "number" then math.clamp(1 - (atkAt - now) / total, 0, 1) else 0
		pose = GodShadow.load(move, ease(math.min(1, u * 1.6)))
		-- 合図の後ろ半分で、左足 → 右足とふみこむ（打つ時は両足が付いている）
		pose.lunge = (mv.h.lunge or 0) * GodShadow.stepLegs(pose, math.clamp((u - 0.4) / 0.6, 0, 1), 0, mv.h.lunge or 0)
		-- かまえの終わりに少しふるえて「来るぞ」を見せる（胸だけ。足は付けたまま）
		if u > 0.7 then
			pose.waist += Vector3.new(0, 0, math.sin(now * 40) * 0.015)
		end
	elseif mv and state == "recover" then
		local snap, hold, back = if look.rig then FSNAP else SNAP, if look.rig then FHOLD else HOLD, if look.rig then FBACK else BACK
		pose = GodShadow.release(move, since, snap, hold, back)
		local w = math.clamp((since - hold) / back, 0, 1)
		pose.lunge = (mv.h.lunge or 0) * (1 - GodShadow.stepLegs(pose, w, 0, -(mv.h.lunge or 0))) -- もどる時も 1 歩ずつ
	elseif state == "fly" and look.rig then
		-- うしろへ 1 回転しながら飛ぶ（たおれる・こわれる見せ方はしない）。当たった所で体が折れ → 手足がおくれてつき → 丸まって回り → 足をのばして着地にそなえる
		local ft = node:GetAttribute("FlyT")
		local stop = (if typeof(ft) == "number" then flyStopOf(look, node, st, now, ft) else nil) or 0
		local u = if typeof(ft) == "number" and ft > stop then math.clamp((since - stop) / (ft - stop), 0, 1) else 1
		spin = rotX(2 * math.pi * ease(u))
		pose = MotionClips.sample("flyTuck", if since < stop then 0.05 * since / math.max(stop, 0.01) else 0.05 + 0.19 * math.min(1, u / 0.45))
		if u > 0.7 then
			pose = GodShadow.chain(pose, MotionClips.sample("land", 0), (u - 0.7) / 0.3)
		end
	elseif state == "jump" and look.rig then
		-- GODS-CHASE-001: ジャンプ: しゃがんでふみ切り → うでを上げ、ひざをかかえて飛ぶ → 足をのばして着地
		local ft = node:GetAttribute("FlyT")
		local u = if typeof(ft) == "number" and ft > 0 then math.clamp(since / ft, 0, 1) else 1
		local k = math.sin(u * math.pi) -- 空中のまん中で 1
		pose = { body = V(0.18 * k, 0, 0), head = V(-0.1 * k, 0, 0), waist = Vector3.zero, armL = V(2.4 * k, 0, -0.3 * k), armR = V(2.4 * k, 0, 0.3 * k),
			elbowL = V(0.3 * k, 0, 0), elbowR = V(0.3 * k, 0, 0), legL = V(1.0 * k, 0, 0), legR = V(0.5 * k, 0, 0), kneeL = V(-1.3 * k, 0, 0), kneeR = V(-0.8 * k, 0, 0), lunge = 0, drop = 0 }
	elseif state == "land" and look.rig then
		-- 着地: しゃがんでから、かまえて立つ
		local landT = if GFAST then GFAST.FLY.LAND elseif GF then GF.FLY.LAND else 0.5
		pose = MotionClips.sample("land", MotionClips.length("land") * math.clamp(since / landT, 0, 1))
	elseif state == "down" and look.rig then
		pose = MotionClips.sample("flyBack", since)
	end
	-- GODS-SHADOW-001: 歩き回る神さまは、ステップを踏みながらシャドー（歩く間はパンチ・止まるとキックも）。
	-- サーバーがスパーの相手（SparWith）を決めた 2 体は、向き合って打つ・受けるをかわる。見た目だけ（場所・当たりは変えない）
	local shadow = false
	if not pose and SHG and look.rig and state == "walk" and speed <= SHG.WALK_MAX then
		look.seed = look.seed or tonumber(string.match(node.Name, "%d+")) or 0
		local beat = SHG.BEAT * math.sqrt(size)
		local spar = if walking then nil else sparOf(node, now, pos)
		if spar then
			-- 拍は 2 体で同じ（2 体の大きさの平均から。大きさがちがっても打つ・受けるがずれない・Codex A1 P1）
			pose = GodShadow.spar(now, spar.t0, spar.first, spar.pair, SHG.BEAT * math.sqrt((size + spar.size) / 2), look.seed)
			local to = Vector3.new(spar.pos.X - pos.X, 0, spar.pos.Z - pos.Z)
			if to.Magnitude > 1 then
				f = to.Unit
			end
		else
			pose = GodShadow.shadow(look.seed, now, beat, walking, SH.REST)
			if walking then
				-- 足は歩きのまま（上の体だけで打つ）
				GodShadow.gait(pose, look.phase, 0.5, 0.6)
			end
		end
		shadow = true
	end
	-- MOTION-BIO-001: 当たるたびの のけぞり: 胸が先におされ、頭はおくれてついてくる（足は付けたまま・見た目だけ）
	local flinchAt = node:GetAttribute("FlinchAt")
	local flinch = if GFAST and typeof(flinchAt) == "number" and state == "walk" then (now - flinchAt) / FLINCH_SHOW else -1
	if pose and look.rig and flinch >= 0 and flinch < 1.4 then
		local chest, late = math.sin(math.min(flinch, 1) * math.pi), math.sin(math.clamp(flinch - 0.4, 0, 1) * math.pi)
		pose.waist += V(0.34 * chest, 0, 0)
		pose.head += V(0.3 * late - 0.15 * chest, 0, 0)
	end
	-- MOTION-BIO-001: 形が切りかわった時は、前の形から FADE 秒でつなぐ（腰・足が先、ひじがあと）。合図 → 打ちぬき は release がつなぐ
	if look.rig then
		if pose and look.poseState ~= state then
			look.fadeFrom = if state == "recover" then nil else look.lastPose
			look.fadeAt = now
		end
		look.poseState = state
		if pose and look.fadeFrom then
			local k = (now - look.fadeAt) / FADE
			if k < 1 then
				local side, fwd, hop = pose.side, pose.fwd, pose.hop
				pose = GodShadow.chain(look.fadeFrom, pose, k)
				pose.side, pose.fwd, pose.hop = side, fwd, hop
			else
				look.fadeFrom = nil
			end
		end
		look.lastPose = pose
	end
	if pose then
		bodyTilt = angles(pose.body)
		head, armL, armR, legL, legR = angles(pose.head), angles(pose.armL), angles(pose.armR), angles(pose.legL), angles(pose.legR)
		offset += f * (pose.lunge * G.BODY.HEIGHT * size)
		bob = -pose.drop * G.BODY.HEIGHT * size
		if shadow then
			local h = G.BODY.HEIGHT * size
			local side = Vector3.new(-f.Z, 0, f.X)
			offset += f * ((pose.fwd or 0) * h) + (if side.Magnitude > 0.01 then side.Unit * ((pose.side or 0) * h) else Vector3.zero)
			bob += (pose.hop or 0) * h + (if walking then math.abs(math.cos(look.phase)) * 1.6 * size else 0)
		end
	end
	-- 衝げき・音（見た目だけ）: 打ちぬいたとき・ふっとびはじめ
	if st ~= look.fxST then
		look.fxST = st
		local near = (pos - camPos).Magnitude <= SOUND_DIST
		if state == "recover" and mv and look.lastAtk then
			shockRing(looksFolder :: Folder, look.lastAtk, look.lastAtkR, IMPACT)
			if near then
				SoundFx.play("swing")
			end
		elseif state == "fly" then
			burstBall(looksFolder :: Folder, pos + Vector3.new(0, G.BODY.HEIGHT * size * 0.6, 0), size, Color3.new(1, 1, 1))
		end
	end
	local struck = node:GetAttribute("StruckAt")
	if struck ~= look.lastStruck then
		look.lastStruck = struck
		if mv and look.lastAtk then
			-- 神さまの技が子に当たった: 光がはじけて、重い音（大はにわは前と同じ）
			burstBall(looksFolder :: Folder, look.lastAtk + Vector3.new(0, G.BODY.HEIGHT * size * 0.4, 0), size, IMPACT)
			if (pos - camPos).Magnitude <= SOUND_DIST then
				SoundFx.play("hit_heavy")
			end
		end
	end
	local planted = nil -- MOTION-BIO-001: 大はにわ: 地面に付けておく足（"L"・"R"・"LR"）
	if state == "windup" and not pose then
		local atkAt = node:GetAttribute("AtkAt")
		local total = windupOf(look, atkKind)
		local u = if typeof(atkAt) == "number" then math.clamp(1 - (atkAt - now) / total, 0, 1) else 0
		if atkKind == "stomp" then
			legR = rotX(1.1 * u) -- 足を前へ高く上げる（左足に体重をのせる）
			bodyTilt = CFrame.Angles(0.14 * u, 0, 0.07 * u)
			armL, armR = rotX(0.6 * u), rotX(0.6 * u)
			planted = "L"
		else
			armR = rotX(2.6 * u) -- うでを前から頭の上へふりかぶる
			armL = rotX(0.7 * u) -- 反対のうでは前へ（ガード）
			bodyTilt = CFrame.Angles(0.1 * u, -0.25 * u, 0)
			planted = "LR"
		end
	elseif state == "recover" and not pose then
		-- 腰（体のひねり）が先に回り、うでは少しおくれてふりおろす。ふりぬいてから、うでと体をもどす
		if atkKind == "stomp" then
			local u = math.clamp(since / 0.18, 0, 1)
			local dip = math.sin(math.clamp(since / 0.45, 0, 1) * math.pi)
			legR = rotX(1.1 * (1 - u * u))
			bodyTilt = CFrame.Angles(0.14 * (1 - u) - 0.12 * dip, 0, 0.07 * (1 - u))
			armL, armR = rotX(0.6 * (1 - u) - 0.3 * dip), rotX(0.6 * (1 - u) - 0.3 * dip)
			planted = if u < 1 then "L" else "LR"
		else
			local turn, swing = ease(math.clamp(since / 0.14, 0, 1)), math.clamp((since - 0.04) / 0.16, 0, 1)
			local through, back = math.clamp((since - 0.2) / 0.12, 0, 1), ease(math.clamp((since - 0.34) / 0.32, 0, 1))
			armR = rotX((2.6 - 1.7 * swing * swing - 0.35 * through) * (1 - back))
			armL = rotX((0.7 - 0.9 * turn) * (1 - back))
			bodyTilt = CFrame.Angles((0.1 - 0.3 * turn) * (1 - back), (-0.25 + 0.6 * turn) * (1 - back), 0)
			planted = "LR"
		end
	elseif state == "stagger" then
		local w = math.sin(since * 9)
		bodyTilt = CFrame.Angles(0.12 + 0.05 * w, 0, 0.22 * w)
		armL, armR = rotX(2.6 + 0.4 * w), rotX(2.6 - 0.4 * w)
		head = CFrame.Angles(0, 0, 0.3 * w)
	elseif state == "down" then
		-- たおれる: 当てられた向きへ山なりに飛んで、回りながら光になって消える
		local dir = node:GetAttribute("DownDir")
		local u = math.clamp(since / G.FADE, 0, 1)
		if typeof(dir) == "Vector3" then
			offset = dir * (260 * size * u) + Vector3.new(0, 150 * size * 4 * u * (1 - u), 0)
		end
		if look.rig then
			-- 神さまは、たおれる・こわれる見せ方をしない: のけぞってふっとび、おわりに光の中へ帰る
			bodyTilt = rotX(-0.5 * math.sin(u * math.pi))
			alpha = math.clamp((u - 0.75) / 0.25, 0, 1)
		else
			bodyTilt = CFrame.Angles(-u * 5, 0, u * 2)
			armL, armR = rotX(2.6), rotX(2.6)
			alpha = math.clamp((u - 0.45) / 0.55, 0, 1)
		end
	elseif focus then
		-- カメラと自分の体のあいだに立つ・カメラが体の中に入ったときは、すける（Studio で、大はにわのせなかで自分が見えなかった）
		local radius = G.BODY.RADIUS * size
		local top = pos.Y + G.BODY.HEIGHT * size
		local flatCam = Vector3.new(camPos.X, 0, camPos.Z)
		local flatPos = Vector3.new(pos.X, 0, pos.Z)
		local toFocus = Vector3.new(focus.X, 0, focus.Z) - flatCam
		local len = toFocus.Magnitude
		local inside = (flatCam - flatPos).Magnitude < radius * 1.3 and camPos.Y < top
		local between = false
		if len > 1 then
			local along = (flatPos - flatCam):Dot(toFocus / len)
			if along > 0 and along < len then
				-- カメラから自分の体への線が、大はにわの体のつつ（半径・高さ）を通るか
				local side = ((flatPos - flatCam) - toFocus / len * along).Magnitude
				local lineY = camPos.Y + (focus.Y - camPos.Y) * (along / len)
				between = side < radius * 1.1 and lineY < top
			end
		end
		if inside or between then
			alpha = OCCLUDE_ALPHA
		end
	end
	-- 当たった一しゅんの白い光
	local hitAt = node:GetAttribute("HitAt")
	if hitAt ~= look.lastHitSeen then
		look.lastHitSeen = hitAt
		look.flashUntil = now + 0.12
		if (pos - camPos).Magnitude <= SOUND_DIST then
			SoundFx.play(if node:GetAttribute("HitHeavy") == true then "hit_heavy" else "hit_light")
		end
	end
	local flash = now < look.flashUntil
	if flash and state ~= "down" then
		bodyTilt *= rotX(0.06)
	end
	-- GODS-FAST-001: 当たるたびに、当てられた向きへ短くのけぞる（サーバーの FlinchAt。見た目だけ）
	if not (pose and look.rig) and flinch >= 0 and flinch < 1 then -- 形がない時（走って追う間・大はにわ）は、体ごと
		local k = math.sin(flinch * math.pi)
		bodyTilt *= rotX(-0.28 * k)
		head *= rotX(-0.25 * k)
	end
	local root = CFrame.lookAt(pos + offset + Vector3.new(0, bob, 0), pos + offset + Vector3.new(0, bob, 0) + f)
	if spin ~= CFrame.identity then
		local mid = CFrame.new(0, G.BODY.HEIGHT * size * 0.5, 0)
		root = root * mid * spin * mid:Inverse()
	end
	local stand = root -- 体をひねる前（大はにわの足は、ここから見た場所に付けておく）
	root *= bodyTilt
	if rig then
		local rootCF = root * CFrame.new(rig.offset)
		if rootCF ~= rig.lastCF then
			rig.lastCF = rootCF
			rig.root.CFrame = rootCF
		end
		turnJoint(rig, "head", head)
		turnJoint(rig, "armL", armL)
		turnJoint(rig, "armR", armR)
		turnJoint(rig, "legL", legL)
		turnJoint(rig, "legR", legR)
		local hipRot = if pose and pose.hip then angles(pose.hip) else CFrame.identity
		if pose and pose.hipPos and rig.legScale then
			hipRot += pose.hipPos * rig.legScale
		end
		turnJoint(rig, "hip", hipRot)
		for _, key in ipairs(EXTRA_JOINTS) do
			turnJoint(rig, key, if pose and pose[key] then angles(pose[key]) else CFrame.identity)
		end
		if alpha ~= look.alpha then
			for _, part in ipairs(rig.meshes) do
				part.Transparency = alpha
			end
		end
		if flash ~= look.flashing then
			rig.glow.Enabled = flash
		end
	end
	local groupCF = {
		body = root,
		head = root * CFrame.new(PIVOTS.head * size) * head,
		armL = root * CFrame.new(PIVOTS.armL * size) * armL,
		armR = root * CFrame.new(PIVOTS.armR * size) * armR,
		legL = root * CFrame.new(PIVOTS.legL * size) * legL,
		legR = root * CFrame.new(PIVOTS.legR * size) * legR,
	}
	-- 付けておく足は、体のひねりと反対に、つけ根から地面の同じ所へ向ける（すべらない）
	if planted and not rig then
		for _, foot in ipairs({ "L", "R" }) do
			if string.find(planted, foot, 1, true) then
				local pivot = PIVOTS["leg" .. foot] * size
				local top = root * pivot
				local up = top - stand * Vector3.new(pivot.X, 0, pivot.Z)
				if up.Magnitude > 0.01 then
					groupCF["leg" .. foot] = CFrame.fromMatrix(top, up.Unit:Cross(stand.ZVector).Unit, up.Unit)
				end
			end
		end
	end
	local cfs = look.cfs
	for i, part in ipairs(look.parts) do
		cfs[i] = groupCF[look.groups[i]] * look.offsets[i]
		if flash ~= look.flashing or alpha ~= look.alpha then
			part.Color = if flash then look.colors[i]:Lerp(Color3.new(1, 1, 1), 0.7) else look.colors[i]
			part.Transparency = alpha
		end
	end
	if look.glow and flash ~= look.flashing then
		look.glow.Enabled = flash
	end
	look.flashing, look.alpha = flash, alpha
	if #look.parts > 0 then
		Workspace:BulkMoveTo(look.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	look.anchor.CFrame = CFrame.new(pos + offset + Vector3.new(0, G.BODY.HEIGHT * size + bob, 0))
	-- 札と HP
	local hp, maxHp = node:GetAttribute("Hp"), node:GetAttribute("MaxHp")
	if typeof(hp) == "number" and typeof(maxHp) == "number" and maxHp > 0 then
		look.fill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
	end
	-- GODS-TAG-001: 神さまの名札は、自分の体から近い神さまだけ（カメラからではない = 遠くまで引いて見ても、近くの神さまの札は消えない）
	local tagNear = node:GetAttribute("Kind") ~= "god" or (pos - (focus or camPos)).Magnitude <= GOD_TAG_DIST
	look.anchor.GiantTag.Enabled = state ~= "down" and tagNear
	-- 合図の輪
	local atk = node:GetAttribute("Atk")
	local atkAt = node:GetAttribute("AtkAt")
	local showRing = state == "windup" and typeof(atk) == "Vector3" and typeof(atkAt) == "number"
	look.bang.Enabled = showRing
	-- GODS-FIGHT-001: 技の名前は合図の間と、打ちぬいた少しあと
	local showMove = mv ~= nil and (showRing or (state == "recover" and since < (if look.rig then FHOLD else HOLD)))
	look.moveTag.Enabled = showMove
	if showMove then
		local name = if move == "stomp" then GF.STOMP_LABEL else CombatMotionConfig.NAMES[move]
		if typeof(name) == "string" and look.moveName ~= name then
			look.moveName = name
			look.moveText.Text = name
		end
		look.moveText.TextColor3 = if state == "recover" then Color3.new(1, 1, 1) else Color3.fromRGB(255, 230, 60)
	end
	if showRing then
		look.lastAtk = Vector3.new(atk.X, p.Y + 1, atk.Z)
		look.lastAtkR = atk.Y
		local total = windupOf(look, atkKind)
		local u = math.clamp(1 - (atkAt - now) / total, 0, 1)
		local center = Vector3.new(atk.X, p.Y + 0.8, atk.Z)
		local r = atk.Y
		look.ring.Size = Vector3.new(0.6, 2 * r, 2 * r)
		look.ring.CFrame = CFrame.new(center) * UP
		look.core.Size = Vector3.new(0.7, 2 * r * u, 2 * r * u)
		look.core.CFrame = CFrame.new(center + Vector3.new(0, 0.1, 0)) * UP
		if look.ring.Parent == nil then
			look.ring.Parent = looksFolder
			look.core.Parent = looksFolder
		end
	elseif look.ring.Parent ~= nil then
		look.ring.Parent = nil
		look.core.Parent = nil
	end
end

-- GODS-UNIQUE-001: 神さまが多い（名簿 116 柱）ので、遠い神さまの体は作らない（近づいたら作り、はなれたら消す）。
-- 体をもたない間も、サーバーの神さま（node）はそのまま。消した体は TownGiants.posOf が nil を返す（前と同じ「まだ形がない」）
local LAZY = Config.TOWN_GODS and Config.TOWN_GODS.ROSTER and Config.TOWN_GODS.ROSTER.ENABLED and Config.TOWN_GODS.ROSTER.LAZY or nil
local sleeping = {} -- [node] = true（遠いので体を作っていない神さま）
local building = {} -- [node] = true（体を作っている途中）

-- Codex A1 P2: 見本が GOD_WAIT（15 秒）よりおそくとどくと、土の人形の形のままになっていた。
-- 見本がそろったら、その時の体（土の形）を消して作り直す。体が消えた・入れかわった時はやめる
local function swapWhenReady(node: Instance)
	local look = looks[node]
	if not look or look.rig or node:GetAttribute("Kind") ~= "god" then
		return
	end
	task.spawn(function()
		while node.Parent and looks[node] == look and godTemplate(node) == nil do
			task.wait(1)
		end
		if node.Parent and looks[node] == look then
			looks[node] = nil
			destroy(look)
			looks[node] = build(node :: Configuration)
		end
	end)
end

local function startBuild(node: Instance)
	building[node] = true
	task.spawn(function()
		local tries = 0
		while node.Parent and node:GetAttribute("Kind") == nil and tries < 50 do
			tries += 1
			task.wait(0.1)
		end
		-- 神さま: 見本（ReplicatedStorage.TownGodLooks）がとどくまで少し待つ
		local t0 = os.clock()
		while node.Parent and node:GetAttribute("Kind") == "god" and godTemplate(node) == nil and os.clock() - t0 < GOD_WAIT do
			task.wait(0.5)
		end
		building[node] = nil
		if node.Parent and not looks[node] and not sleeping[node] then
			looks[node] = build(node :: Configuration)
			swapWhenReady(node)
		end
	end)
end

local function add(node: Instance)
	if not node:IsA("Configuration") or looks[node] then
		return
	end
	if LAZY then
		sleeping[node] = true -- 近いかどうかは下の見回りで決める（大はにわも同じ。体は近い時だけ）
		return
	end
	-- 属性がそろうまで少し待つ（作られた直後は Kind がまだ来ていないことがある）
	task.spawn(function()
		local tries = 0
		while node.Parent and node:GetAttribute("Kind") == nil and tries < 50 do
			tries += 1
			task.wait(0.1)
		end
		-- 神さま: 見本（ReplicatedStorage.TownGodLooks）がとどくまで少し待つ
		local t0 = os.clock()
		while node.Parent and node:GetAttribute("Kind") == "god" and godTemplate(node) == nil and os.clock() - t0 < GOD_WAIT do
			task.wait(0.5)
		end
		if node.Parent and not looks[node] then
			looks[node] = build(node :: Configuration)
			swapWhenReady(node)
		end
	end)
end

local function remove(node: Instance)
	sleeping[node] = nil
	building[node] = nil
	local look = looks[node]
	if look then
		looks[node] = nil
		destroy(look)
	end
end

-- TOWN-REALMAP-001: 地図どおりの街（道が広く、遠くまで見える）では、神さまと大はにわの札が画面の上で重なって読めない。
-- 自分に近い順に見て、もう出した札に重なる札は、この回は出さない（近い相手の札はいつも読める）。今までの街では何もしない
local TAG_REST = 0.7 -- 一度かくした札は、この秒は出さない（ちらつかない）
local function declutter(cam: Camera, focus: Vector3, now: number)
	local shown = {}
	for _, look in pairs(looks) do
		local tag = look.anchor:FindFirstChild("GiantTag")
		if tag and tag:IsA("BillboardGui") and tag.Enabled then
			local at, on = cam:WorldToViewportPoint(look.anchor.Position + cam.CFrame:VectorToWorldSpace(tag.StudsOffset))
			if on then
				table.insert(shown, { look = look, tag = tag, x = at.X, y = at.Y, near = (look.anchor.Position - focus).Magnitude * (if look.tagHid then 1.25 else 1) })
			end
		end
	end
	table.sort(shown, function(p, q)
		return p.near < q.near
	end)
	local placed = {}
	for _, s in ipairs(shown) do
		local pad = if s.look.tagHid then 10 else 0 -- 一度かくした札は、少しはなれてから出す（さかい目でちらつかない）
		local w, h = s.tag.Size.X.Offset + pad, s.tag.Size.Y.Offset + pad
		local free = now >= (s.look.tagRest or 0)
		for _, p in ipairs(placed) do
			if math.abs(p.x - s.x) < w and math.abs(p.y - s.y) < h then
				free = false
				break
			end
		end
		if not free and not s.look.tagHid then
			s.look.tagRest = now + TAG_REST
		end
		s.look.tagHid = not free
		if free then
			table.insert(placed, s)
		else
			s.tag.Enabled = false
		end
	end
end

local function watch(folder: Instance)
	for _, node in ipairs(folder:GetChildren()) do
		add(node)
	end
	folder.ChildAdded:Connect(add)
	folder.ChildRemoved:Connect(remove)
end

-- FIRST-STEPS-001: 今見えている体の足もと（案内の ▼・矢印・線が、動く神さまについて行くため）。まだ形がない時は nil
function TownGiants.posOf(node: Instance?): Vector3?
	local look = if node then looks[node] else nil
	return if look then look.pos else nil
end

function TownGiants.init()
	if not (G and G.ENABLED) then
		return
	end
	looksFolder = Instance.new("Folder")
	looksFolder.Name = "TownGiantLooks"
	looksFolder.Parent = Workspace
	task.spawn(function()
		local folder = Workspace:WaitForChild("TownGiants", 60)
		if folder then
			watch(folder)
		end
	end)
	if LAZY then
		-- 0.5 秒ごとの見回り: カメラから NEAR より近い神さまの体を作り、FAR より遠い体（たおれている時と勝負中はのぞく）を消す
		task.spawn(function()
			while true do
				task.wait(0.5)
				local cam = Workspace.CurrentCamera
				local camPos = if cam then cam.CFrame.Position else nil
				if camPos then
					for node in pairs(sleeping) do
						local p = node:GetAttribute("P")
						if typeof(p) == "Vector3" and (p - camPos).Magnitude < LAZY.NEAR and not building[node] then
							sleeping[node] = nil
							startBuild(node)
						end
					end
					for node, look in pairs(looks) do
						local p = node:GetAttribute("P")
						local state = node:GetAttribute("State")
						if typeof(p) == "Vector3" and (p - camPos).Magnitude > LAZY.FAR and state ~= "down" and state ~= "fly" and not node:GetAttribute("Atk") then
							looks[node] = nil
							destroy(look)
							sleeping[node] = true
						end
					end
				end
			end
		end)
	end
	RunService:BindToRenderStep("TownGiants", Enum.RenderPriority.Camera.Value - 1, function(dt)
		if next(looks) == nil then
			return
		end
		local cam = Workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else Vector3.zero
		local now = Workspace:GetServerTimeNow()
		local char = Players.LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local focus = if hrp and hrp:IsA("BasePart") then hrp.Position else nil
		for _, look in pairs(looks) do
			update(look, dt, now, camPos, focus)
		end
		if cam and Workspace:GetAttribute("RealMapLive") == true then
			declutter(cam, focus or camPos, now)
		end
	end)
end

return TownGiants
