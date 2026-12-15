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
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local SoundFx = require(script.Parent.SoundFx)

local G = Config.TOWN_GIANTS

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
local GOD_JOINTS = { head = "Neck", armL = "LeftShoulder", armR = "RightShoulder", legL = "LeftHip", legR = "RightHip" }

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
	for _, d in ipairs(if rig then {} else partsFor(kind)) do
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
		node = node, def = def, size = size, model = model, parts = parts, offsets = offsets, groups = groups, colors = baseColors,
		cfs = table.create(#parts), anchor = anchor, fill = fill, bang = bang, ring = disc(0.8), core = disc(0.55),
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
local function rotX(a: number): CFrame
	return CFrame.Angles(a, 0, 0)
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
	local state = node:GetAttribute("State")
	local st = node:GetAttribute("ST")
	local since = if typeof(st) == "number" then math.max(0, now - st) else 0
	local size = look.size
	-- 場所: サーバーの場所から、速さで少し先を読む。見た目は、そこへなめらかに近づける
	-- TOWN-GIANT-002（Codex PR #377 P2）: サーバーは同じ速さで歩く間は 0.5 秒ごとに場所を送る。先読みはその間かくより長い 1.2 秒まで
	-- （前は 0.6 秒で止まり、送る間かくは 1 秒だったので、止まっては追いつく見え方になり、見えている体と当たりの場所がずれた）
	local want = p + v * math.clamp(now - pt, 0, 1.2)
	look.pos = if look.pos and (look.pos - want).Magnitude < 400 then look.pos:Lerp(want, math.min(1, dt * 10)) else want
	look.face = if look.face then look.face:Lerp(face, math.min(1, dt * 6)) else face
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
			return
		end
	end
	if camDist > SHOW_DIST and state ~= "down" then
		return
	end
	local speed = v.Magnitude
	local walking = state == "walk" and speed > 3
	if walking then
		look.phase += dt * speed / (9 * size)
	end
	local s = math.sin(look.phase)
	-- 組ごとの回し
	local bodyTilt, bob = CFrame.identity, 0
	local head, armL, armR, legL, legR = CFrame.identity, CFrame.identity, CFrame.identity, CFrame.identity, CFrame.identity
	local alpha = 0 -- 0 = ふつう・1 = 消えた
	local offset = Vector3.zero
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
	if state == "windup" then
		local atkAt = node:GetAttribute("AtkAt")
		local total = windupOf(look, atkKind)
		local u = if typeof(atkAt) == "number" then math.clamp(1 - (atkAt - now) / total, 0, 1) else 0
		if atkKind == "stomp" then
			legR = rotX(1.1 * u) -- 足を前へ高く上げる
			bodyTilt = rotX(0.14 * u)
			armL, armR = rotX(0.6 * u), rotX(0.6 * u)
		else
			armR = rotX(2.6 * u) -- うでを前から頭の上へふりかぶる
			bodyTilt = CFrame.Angles(0.1 * u, -0.25 * u, 0)
		end
	elseif state == "recover" then
		local u = math.clamp(since / 0.25, 0, 1)
		if atkKind == "stomp" then
			legR = rotX(1.1 * (1 - u))
			bodyTilt = rotX(0.14 * (1 - u) - 0.1 * math.sin(u * math.pi))
			bob = -2 * size * math.sin(u * math.pi)
		else
			armR = rotX(2.6 - 1.5 * u) -- 前へふりおろす
			bodyTilt = CFrame.Angles(-0.2 * math.sin(u * math.pi), 0.2 * u, 0)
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
			armL, armR = rotX(1.2), rotX(1.2)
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
	local root = CFrame.lookAt(pos + offset + Vector3.new(0, bob, 0), pos + offset + Vector3.new(0, bob, 0) + f) * bodyTilt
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
	local cfs = look.cfs
	for i, part in ipairs(look.parts) do
		cfs[i] = groupCF[look.groups[i]] * look.offsets[i]
		if flash ~= look.flashing or alpha ~= look.alpha then
			part.Color = if flash then look.colors[i]:Lerp(Color3.new(1, 1, 1), 0.7) else look.colors[i]
			part.Transparency = alpha
		end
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
	look.anchor.GiantTag.Enabled = state ~= "down"
	-- 合図の輪
	local atk = node:GetAttribute("Atk")
	local atkAt = node:GetAttribute("AtkAt")
	local showRing = state == "windup" and typeof(atk) == "Vector3" and typeof(atkAt) == "number"
	look.bang.Enabled = showRing
	if showRing then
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

local function add(node: Instance)
	if not node:IsA("Configuration") or looks[node] then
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
		end
	end)
end

local function remove(node: Instance)
	local look = looks[node]
	if look then
		looks[node] = nil
		destroy(look)
	end
end

local function watch(folder: Instance)
	for _, node in ipairs(folder:GetChildren()) do
		add(node)
	end
	folder.ChildAdded:Connect(add)
	folder.ChildRemoved:Connect(remove)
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
	end)
end

return TownGiants
