-- TOWN-SIGNAL-001: 「タオルとどけ」の台（広場のタオルのかご・看板・ProximityPrompt）・合図の台の矢印・屋根の旗 8 本。
-- コードの部品だけ（アップロードなし・ロゴや字の印なし）。座標は街の座標（TownKit）。FukuokaTown.build が、しっぽ取りの台のあとに呼ぶ。
-- 台のまん中（Roblox の位置）を Workspace の属性 SignalCenter に書く（TownSignalService が読む）。
-- 遊びの決まり（だれが入っているか・行き先・とどいたか・数・砂時計）は TownSignalService が持つ。ここは形だけ。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local S = Config.TOWN_SIGNAL

local TownSignal = {}

TownSignal.prompt = nil :: ProximityPrompt? -- TownSignalService が Triggered をつなぐ
TownSignal.countLabel = nil :: TextLabel? -- かごの上の「とどけた ○か所」（遊んでいないときはかくす）
TownSignal.arrow = nil :: Model? -- 合図の台の矢印（TownSignalService が行き先の旗の方へ回す）
TownSignal.arrowAt = nil :: Vector3? -- 矢印のまん中（Roblox の位置）
TownSignal.flags = {} -- { { base = Vector3（屋根の上・旗の根元）, cloth = Part, mark = BillboardGui, pole = Part, house = "h005" など（Config の FLAGS） } }

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function billboard(parent, w, h, up, text, maxDistance)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(w, h)
	gui.StudsOffset = Vector3.new(0, up, 0)
	gui.MaxDistance = maxDistance
	gui.Enabled = false
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(255, 250, 240)
	label.BackgroundTransparency = 0.05
	label.TextColor3 = Color3.fromRGB(30, 40, 70)
	label.Font = Enum.Font.SourceSansBold
	label.TextScaled = true
	label.Text = text
	label.Parent = gui
	Instance.new("UICorner", label).CornerRadius = UDim.new(0, 10)
	gui.Parent = parent
	return gui, label
end

function TownSignal.build(K, parent)
	TownSignal.prompt, TownSignal.countLabel, TownSignal.arrow, TownSignal.arrowAt = nil, nil, nil, nil
	TownSignal.flags = {}
	if not S or S.ENABLED ~= true then
		Workspace:SetAttribute("SignalCenter", nil)
		return nil
	end
	local keep = { keep = true } -- メッシュの街でも見える（この台はメッシュに入っていない）
	local deco = { keep = true, collide = false }
	local s = S.SPOT
	local wood = Color3.fromRGB(176, 128, 82)
	local towel = rgb(S.TOWEL_COLOR)
	local plain = rgb(S.FLAG_COLOR)

	-- 地面の丸いしるし・木の柱・タオルのかご（しっぽ取りの台と形は同じ・色とたたんだタオルで見分ける）
	K.cyl(parent, "Signal_Mark", s.x, s.z, 0.02, 0.08, 5, towel, deco)
	K.cyl(parent, "Signal_MarkInner", s.x, s.z, 0.02, 0.1, 4.4, Color3.fromRGB(250, 248, 240), deco)
	local post = K.cyl(parent, "Signal_Post", s.x, s.z, 0, 2.2, 0.7, wood, keep)
	K.cyl(parent, "Signal_Basket", s.x, s.z, 2.2, 3.1, 2.4, Color3.fromRGB(214, 176, 120), keep)
	K.cyl(parent, "Signal_BasketRim", s.x, s.z, 3.1, 3.25, 2.6, wood, deco)
	for i = 1, 3 do -- たたんだタオル（白と赤を重ねる）
		local y = 3.1 + (i - 1) * 0.22
		local t = K.box(parent, "Signal_Towel" .. i, s.x - 0.8, s.x + 0.8, y, y + 0.2, s.z - 0.5, s.z + 0.5, i == 2 and towel or Color3.fromRGB(250, 250, 250), deco)
		if t then
			t.Material = Enum.Material.Fabric
		end
	end
	K.signPost(parent, "Signal_Sign", s.x + 4.2, s.z + 1.5, 6, 1.6, 4.4, S.TEXT.sign, { fg = towel })
	if post then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "SignalPrompt"
		prompt.ActionText = S.TEXT.prompt_action
		prompt.ObjectText = S.TEXT.prompt_object
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = S.PROMPT_DISTANCE -- しっぽ取りの台（12）と重ならないように短く（Codex の確認 2026-12-06）
		prompt.RequiresLineOfSight = false
		prompt.Parent = post
		TownSignal.prompt = prompt
		local gui, label = billboard(post, 150, 36, 6, "", 90)
		gui.Name = "SignalCount"
		TownSignal.countLabel = label
	end

	-- 合図の台（低い丸い台）と、その上の矢印（行き先の旗の方をさす。回すのは TownSignalService）
	local a = S.ARROW
	K.cyl(parent, "Signal_Stage", a.x, a.z, 0, a.y, 7, wood, keep)
	local arrowAt = K.w(a.x, a.y + 0.12, a.z)
	local model = Instance.new("Model")
	model.Name = "Signal_Arrow"
	local function piece(name, size, offset)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.CastShadow = false
		p.Color = towel
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.CFrame = CFrame.new(arrowAt) * offset
		p.Parent = model
		return p
	end
	-- 前（−Z）をさす形: じくと、先の「く」の字 2 本
	local shaft = piece("Shaft", Vector3.new(0.9, 0.2, 3.6), CFrame.new(0, 0, 0.4))
	piece("HeadL", Vector3.new(0.9, 0.2, 2.2), CFrame.new(-0.7, 0, -1.9) * CFrame.Angles(0, math.rad(-40), 0))
	piece("HeadR", Vector3.new(0.9, 0.2, 2.2), CFrame.new(0.7, 0, -1.9) * CFrame.Angles(0, math.rad(40), 0))
	model.PrimaryPart = shaft
	model.WorldPivot = CFrame.new(arrowAt)
	model.Parent = parent
	TownSignal.arrow = model
	TownSignal.arrowAt = arrowAt

	-- 屋根の旗（家の屋根の表 Town13Town.json の x・z・top から決めた場所。柱は屋根から上へ）
	for i, f in ipairs(S.FLAGS) do
		local top = f.top
		local pole = K.cyl(parent, "Signal_Pole" .. i, f.x, f.z, top, top + S.POLE_HEIGHT, 0.25, Color3.fromRGB(240, 240, 235), deco)
		local cloth = K.box(parent, "Signal_Flag" .. i, f.x, f.x + 1.5, top + S.POLE_HEIGHT - 1.1, top + S.POLE_HEIGHT - 0.1, f.z - 0.05, f.z + 0.05, plain, deco)
		if pole and cloth then
			cloth.Material = Enum.Material.Fabric
			local mark = billboard(pole, 96, 40, S.POLE_HEIGHT / 2 + 1.6, S.TEXT.mark, 400)
			mark.Name = "SignalMark"
			mark.AlwaysOnTop = true -- 屋根や家のかげでも見える（スマホで行き先を見失わない・Grok の講評 2026-12-06）
			table.insert(TownSignal.flags, { base = K.w(f.x, top, f.z), cloth = cloth, mark = mark, pole = pole, house = f.house })
		end
	end

	local center = K.w(s.x, 0.1, s.z)
	Workspace:SetAttribute("SignalCenter", center)
	return center
end

return TownSignal
