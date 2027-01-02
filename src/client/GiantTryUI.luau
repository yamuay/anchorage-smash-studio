-- ONBOARD-GIANT-001: はじめての人の「どっちで遊ぶ？」（街で大きくなって ビルをドカーン！／ガネーシャと対戦）と、
-- 体験のあとの「次はどうする？」（ジムでガネーシャと対戦／このまま街を歩く）の 2 つのボタンの板・ねらうビルの光る輪（本人の画面だけ）。
-- 出す・消すはサーバーの知らせ（Remotes.Ui の "giantChoice" / "giantAfter" / "giantClose" / "giantTarget" / "giantTargetOff" / "giantFace"）で決まる。
-- 送るのはボタンの 1 語（Remotes.OnboardChoice: "giant" | "ganesha" | "gym" | "walk"）だけ。運ぶ所・大きさ・終わりはサーバーが決める。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.UI)
local TownSmash = require(script.Parent.TownSmash) -- ONBOARD-SEE-001: 輪のビルの部品（partsOf）

local G = Config.ONBOARD and Config.ONBOARD.GIANT
local T = G and G.TEXT

local GiantTryUI = {}

local panel, title, leftButton, rightButton, autoLabel, scaler = nil, nil, nil, nil, nil, nil
local kind = nil -- 今出している問い（"giantChoice" | "giantAfter"）
local closeAt = 0
local ring, beacon = nil, nil
local beaconAt = nil -- { x, z, top }
local shownLeft = nil -- 字を書きかえるのは、のこりの秒が変わったときだけ（訳の置きかえと毎コマ取り合わない）

local function hide()
	kind = nil
	if panel then
		panel.Visible = false
	end
end

local function send(choice)
	if not kind then
		return
	end
	Remotes.OnboardChoice:FireServer(choice)
	hide()
end

local function build()
	-- 画面のまん中の板（ボタン 2 つ）。スマホでは画面の横はばの 9 割まで大きくする
	panel = UI.frame(UI.gui, UDim2.fromOffset(520, 250), UDim2.fromScale(0.5, 0.5), UI.colors.panel, { anchor = Vector2.new(0.5, 0.5), radius = 18 })
	panel.Name = "GiantTryPanel"
	panel.Visible = false
	panel.ZIndex = 20
	UI.stroke(panel, UI.colors.gold, 4)
	scaler = Instance.new("UIScale")
	scaler.Parent = panel
	title = UI.label(panel, "", UDim2.new(1, -30, 0, 46), UDim2.fromOffset(15, 12), { maxSize = 34 })
	leftButton = UI.button(panel, "", UDim2.fromOffset(235, 130), UDim2.fromOffset(15, 66), UI.colors.orange, function()
		send(if kind == "giantChoice" then "giant" else "gym")
	end, { maxSize = 30 })
	rightButton = UI.button(panel, "", UDim2.fromOffset(235, 130), UDim2.fromOffset(270, 66), UI.colors.blue, function()
		send(if kind == "giantChoice" then "ganesha" else "walk")
	end, { maxSize = 30 })
	autoLabel = UI.label(panel, "", UDim2.new(1, -30, 0, 34), UDim2.fromOffset(15, 206), { maxSize = 22 })
	for _, inst in ipairs({ title, leftButton, rightButton, autoLabel }) do
		inst.ZIndex = 21
	end
	UI.onLayout(function()
		local camera = Workspace.CurrentCamera
		local view = camera and camera.ViewportSize or Vector2.new(800, 600)
		-- 板が画面に入るまで小さくする。スマホは上のはしの「やめる」「通報」「メニュー」に重ならないよう、横 6 割・たて 5 割半まで
		-- （2026-12-14 Studio の A06 横 705×338 で、9 割では右はしが重なった）。パソコンでは 1.15 倍まで
		-- ONBOARD-GIANT-004: スマホの街では、右の「小さく／大きく」（右はしから 112〜116 px）と「ガード」に「次はどうする？」がかかった
		-- （2026-12-14 Studio の A06 横）。スマホは右はしから RIGHT_KEEP px をあけ、残りの横はばのまん中に置く
		local phone = UI.phone()
		local k
		if phone then
			-- ONBOARD-GIANT-005: 右下の「パンチ」「たたかう！」「ガネーシャをよぶ」にもかかった（版 585・A06 で 14×29 px・iPhone 16 で 31×20 px）。
			-- 右は 170 px あけ、たては 4 割 8 分までにして、画面のたてのまん中に置く
			local RIGHT_KEEP, LEFT_KEEP = 170, 16
			local room = view.X - RIGHT_KEEP - LEFT_KEEP
			k = math.min(1, room * 0.9 / 520, view.Y * 0.48 / 250)
			panel.Position = UDim2.new(0, LEFT_KEEP + room / 2, 0.5, 0)
		else
			k = math.min(1.15, view.X * 0.9 / 520, view.Y * 0.7 / 250)
			panel.Position = UDim2.fromScale(0.5, 0.5)
		end
		scaler.Scale = k
		UI.scaleText(panel, k)
	end)
end

local function show(which, seconds)
	if not panel then
		build()
	end
	kind = which
	shownLeft = nil
	closeAt = os.clock() + (tonumber(seconds) or 10)
	if which == "giantChoice" then
		title.Text = T.title
		leftButton.Text = T.giant
		rightButton.Text = T.ganesha
	else
		title.Text = T.after_title
		leftButton.Text = T.to_gym
		rightButton.Text = T.walk
	end
	panel.Visible = true
end

-- ONBOARD-SEE-001: はじめての体験の輪のビルを、自分の体ごしにも見える光（Highlight・AlwaysOnTop）でつつむ。
-- 調べ（2026-12-21 Studio・PC と A06）: 運ばれた先ではカメラが輪のビルの真正面を向き、13 倍になると体がちょうどビルと ▼ をかくした
-- （1 こ目をこわせたのは体験を始めた人の 71%・パンチ 1 回でこわれるのに）。
-- はじめはカメラを回す形にしたが、タッチ（A06）ではふつうのカメラ係が向きをもどして回らなかった（PR #400 の 1 回目）。
-- そこで、カメラにはさわらず、ビルの方を体ごしに見えるようにする（PC・スマホで同じ）。
-- 見た目だけ（本人の画面）。サーバーが「体験の輪」と知らせた時（data.try）だけ。点滅はしない（光の演出の設定に関わらない、動かない光）
local SEE = G and G.SEE
local glow = {} -- 今の輪のビルに付けた Highlight
local glowId: string? = nil -- 光らせたいビルの id（部品がまだ届いていなければ、届くまでさがす）
local glowNext = 0
local glowTries = 0 -- 部品をさがし直した回数（GLOW_TRIES 回まで。街ぜんぶをさがすので、いつまでもくり返さない）
local GLOW_TRIES = 6
local hidMark: Highlight? = nil -- 光を出している間だけ、この画面でかくした自分の体のふちの印

-- 自分の体には、街のモンコンのふちの印（サーバーの StreetFightService が付ける Highlight "StreetReadyMark"）がある。
-- Highlight が付いた体は、うしろの AlwaysOnTop の光を通さない（2026-12-21 Studio: 印を切ると光が体ごしに見えた）。
-- 光を出している間だけ、この画面でだけ印を切る（ほかの子の画面・サーバーの印はそのまま）。光を消したらもどす
local function hideMark(on: boolean)
	if on then
		local char = Players.LocalPlayer.Character
		local mark = char and char:FindFirstChild("StreetReadyMark")
		if mark and mark:IsA("Highlight") and mark.Enabled then
			mark.Enabled = false
			hidMark = mark
		end
	elseif hidMark then
		if hidMark.Parent then
			hidMark.Enabled = true
		end
		hidMark = nil
	end
end

local function clearGlow()
	glowId = nil
	hideMark(false)
	for _, hl in ipairs(glow) do
		hl:Destroy()
	end
	table.clear(glow)
end

local function tryGlow()
	if glowId == nil or #glow > 0 then
		return
	end
	local parts = TownSmash.partsOf(glowId)
	for i, p in ipairs(parts) do
		if i > 4 then
			break -- 1 けんの部品は 1〜3 つ。4 つまで
		end
		local hl = Instance.new("Highlight")
		hl.Name = "GiantTryGlow"
		hl.FillColor = Color3.fromRGB(SEE.COLOR[1], SEE.COLOR[2], SEE.COLOR[3]) -- 水色（金色は自分の体のスカート・輪の色とまぎれた。2026-12-21 Studio）
		hl.FillTransparency = SEE.FILL
		hl.OutlineColor = Color3.fromRGB(255, 255, 255)
		hl.OutlineTransparency = 0
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop -- 自分の体のうしろでも見える
		hl.Adornee = p
		hl.Parent = Workspace
		table.insert(glow, hl)
	end
end

-- ねらうビルの足もとの光る輪と、上の「▼」（本人の画面だけ・当たりなし）
local function clearTarget()
	clearGlow()
	if ring then
		ring:Destroy()
		ring = nil
	end
	if beacon then
		beacon:Destroy()
		beacon = nil
	end
end

-- ▼はビルの屋上と、自分の頭の、高い方より上に出す（2026-12-14 Studio: 屋上 y 38 では 13 倍の体〔頭 y 70〕のうしろにかくれた）
local function placeBeacon()
	if not beacon or not beaconAt then
		return
	end
	local y = beaconAt.top + 12
	local char = Players.LocalPlayer.Character
	local head = char and char:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		y = math.max(y, head.Position.Y + head.Size.Y * 3)
	end
	if math.abs(beacon.Position.Y - y) > 0.5 then
		beacon.CFrame = CFrame.new(beaconAt.x, y, beaconAt.z)
	end
end

local function showBeacon()
	local bb = beacon and beacon:FindFirstChildOfClass("BillboardGui")
	if bb then
		bb.Enabled = Players.LocalPlayer:GetAttribute("NavGoal") ~= "god"
	end
end

local function showTarget(data)
	clearTarget()
	if type(data) ~= "table" or typeof(data.center) ~= "Vector3" or type(data.radius) ~= "number" or type(data.top) ~= "number" then
		return
	end
	local r = math.clamp(data.radius, 4, 400)
	ring = Instance.new("Part")
	ring.Name = "GiantTryRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = UI.colors.gold
	ring.Transparency = 0.35
	ring.Size = Vector3.new(1.2, r * 2, r * 2)
	ring.CFrame = CFrame.new(data.center + Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace
	beacon = Instance.new("Part")
	beacon.Name = "GiantTryBeacon"
	beacon.Anchored = true
	beacon.CanCollide = false
	beacon.CanQuery = false
	beacon.CanTouch = false
	beacon.Transparency = 1
	beacon.Size = Vector3.one
	-- ▼の高さは Heartbeat で毎コマ決める（placeBeacon）。知らせが届いたときは、まだ 1 倍のことがある（ONBOARD-GIANT-003）
	beaconAt = { x = data.center.X, z = data.center.Z, top = data.top }
	placeBeacon()
	beacon.Parent = Workspace
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(140, 140)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Parent = beacon
	local arrow = Instance.new("TextLabel")
	arrow.BackgroundTransparency = 1
	arrow.Size = UDim2.fromScale(1, 1)
	arrow.Text = "▼"
	arrow.TextScaled = true
	arrow.Font = Enum.Font.SourceSansBold
	arrow.TextColor3 = UI.colors.gold
	arrow.TextStrokeTransparency = 0
	arrow.Parent = bb
	showBeacon()
end

-- TRY-STAY-001: カメラを dir の方へ向ける。1 回だけだと、iPhone 16 横の始まりで向かないままだった（2027-01-02 の写しの Play・-0.19）。
-- そこで、向いた形が FACE_HOLD 秒つづくまで、毎コマたしかめて向け直す。ほかの画面がカメラを持っている間（Custom でない）は待つ。
-- 長くても FACE_SECONDS 秒でやめる。1 回向いたあとに本人が画面をなぞった・右ボタンで回した時も、すぐやめる（取り合わない）
local FACE_SECONDS, FACE_HOLD, FACE_NEAR = 3, 0.3, 0.95
local faceDir: Vector3? = nil
local faceUntil, faceOk, faceSet = 0, 0, false

local function stepFace(dt: number)
	local dir = faceDir
	if not dir then
		return
	end
	if os.clock() >= faceUntil then
		faceDir = nil
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera or camera.CameraType ~= Enum.CameraType.Custom then
		faceOk = 0
		return
	end
	local look = camera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude > 0.1 and flat.Unit:Dot(dir) >= FACE_NEAR then
		faceSet = true
		faceOk += dt
		if faceOk >= FACE_HOLD then
			faceDir = nil
		end
		return
	end
	faceOk = 0
	faceSet = true
	local from = camera.CFrame.Position
	camera.CFrame = CFrame.lookAt(from, from + dir - Vector3.yAxis * 0.15)
end

local function turnCamera(dir: Vector3)
	faceDir, faceUntil, faceOk, faceSet = dir, os.clock() + FACE_SECONDS, 0, false
	stepFace(0) -- 今までどおり、知らせが来たコマですぐ向ける
end

function GiantTryUI.init()
	-- NEXT-RING-001（Codex P1）: 輪と ▼ は「はじめての体験」と「いつも次のビルに輪」（Config.NEXT_RING）の両方が使う。
	-- どちらかが ON なら輪を受け取る。問いの板（どっちで遊ぶ？）は、はじめての体験が ON のときだけ
	local tryOn = G ~= nil and G.ENABLED == true
	local ringOn = type(Config.NEXT_RING) == "table" and Config.NEXT_RING.ENABLED == true
	if not tryOn and not ringOn then
		return
	end
	-- FIRST-STEPS-001: 目当てが神さまの間（この画面だけの属性 NavGoal）は、次のビルの ▼ を出さない（目当ての印は 1 つ。足もとの輪は残す）
	Players.LocalPlayer:GetAttributeChangedSignal("NavGoal"):Connect(showBeacon)
	Remotes.Ui.OnClientEvent:Connect(function(event, data)
		if event == "giantChoice" or event == "giantAfter" then
			if tryOn then
				show(event, type(data) == "table" and data.seconds or nil)
			end
		elseif event == "giantClose" then
			hide()
		elseif event == "giantTarget" then
			showTarget(data)
			-- ONBOARD-SEE-001: 体験の輪（サーバーが try = true と知らせた輪）だけ、体ごしに見える光を付ける
			if type(SEE) == "table" and SEE.ENABLED == true and ring and type(data) == "table" and data.try == true and typeof(data.id) == "string" then
				glowId = data.id
				glowNext = 0
				glowTries = 0
				tryGlow()
			end
		elseif event == "giantTargetOff" then
			faceDir = nil -- 体験が終わったら、カメラを向ける途中でもやめる
			clearTarget()
		elseif event == "giantFace" and type(data) == "table" and typeof(data.dir) == "Vector3" then
			-- TRY-STAY-001: 体験の始まりと、街の外からもどった時だけ、カメラを輪のビルの方へ向ける（向いたら終わり。あとは本人が自由に回せる）
			local flat = Vector3.new(data.dir.X, 0, data.dir.Z)
			if flat.Magnitude > 0.1 then
				turnCamera(flat.Unit)
			end
		end
	end)
	-- TRY-STAY-001: カメラの動き（Camera の優先）のあとにたしかめる
	RunService:BindToRenderStep("GiantTryFace", Enum.RenderPriority.Camera.Value + 2, stepFace)
	UserInputService.InputChanged:Connect(function(input, processed)
		if not faceDir or not faceSet or processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.Touch
			or (input.UserInputType == Enum.UserInputType.MouseMovement and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)) then
			faceDir = nil
		end
	end)
	-- のこりの秒と、輪のゆっくりした明るさのゆれ
	RunService.Heartbeat:Connect(function()
		if ring then
			ring.Transparency = 0.35 + 0.25 * math.sin(os.clock() * 5)
		end
		-- ONBOARD-SEE-001: ビルの部品がまだ届いていなかった時は、0.5 秒ごとにさがし直す
		if glowId ~= nil and #glow == 0 and glowTries < GLOW_TRIES and os.clock() >= glowNext then
			glowNext = os.clock() + 0.5
			glowTries += 1
			tryGlow()
		end
		-- 光を付けたビルが消えた（自分・ほかの子・大はにわがこわした）ら、光を消して印をもどす（次の輪が届けば、また付く。Codex P2）
		if #glow > 0 then
			local alive = false
			for _, hl in ipairs(glow) do
				local a = hl.Adornee
				if a and a.Parent then
					alive = true
					break
				end
			end
			if not alive then
				clearGlow()
			end
		end
		-- かくした印が今の体の物でなくなった（出直した・印が付け直された）ら、もどして覚え直す（Codex P2）
		if hidMark ~= nil and (hidMark.Parent == nil or hidMark.Parent ~= Players.LocalPlayer.Character) then
			hideMark(false)
		end
		-- 光が出ている間は、自分の体のふちの印をこの画面でだけ切る（あとから印が付いた時も）
		if #glow > 0 and hidMark == nil then
			hideMark(true)
		end
		placeBeacon()
		if kind and autoLabel then
			local left = math.max(0, math.ceil(closeAt - os.clock()))
			if left == shownLeft then
				return
			end
			shownLeft = left
			autoLabel.Text = string.format(if kind == "giantChoice" then T.auto else T.after_auto, left)
		end
	end)
end

return GiantTryUI
