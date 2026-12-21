-- ONBOARD-GIANT-001: はじめての人の「どっちで遊ぶ？」（街で大きくなって ビルをドカーン！／ガネーシャと対戦）と、
-- 体験のあとの「次はどうする？」（ジムでガネーシャと対戦／このまま街を歩く）の 2 つのボタンの板・ねらうビルの光る輪（本人の画面だけ）。
-- 出す・消すはサーバーの知らせ（Remotes.Ui の "giantChoice" / "giantAfter" / "giantClose" / "giantTarget" / "giantTargetOff"）で決まる。
-- 送るのはボタンの 1 語（Remotes.OnboardChoice: "giant" | "ganesha" | "gym" | "walk"）だけ。運ぶ所・大きさ・終わりはサーバーが決める。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.UI)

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

-- ねらうビルの足もとの光る輪と、上の「▼」（本人の画面だけ・当たりなし）
local function clearTarget()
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
end

-- ONBOARD-SEE-001: はじめての体験の間、ねらうビルが 13 倍の自分の体のうしろにかくれないように、カメラを横へ回す。
-- 調べ（2026-12-21 Studio・PC と A06）: 運ばれた先ではカメラが輪のビルの真正面を向き、13 倍になると体がちょうどビルと ▼ をかくした
-- （1 こ目をこわせたのは体験を始めた人の 71%・パンチ 1 回でこわれるのに）。
-- カメラを、体のまわりで横（たての軸）にだけ回す。ビルが画面の横に来る角度（SEE.SIDE 度）まで、SEE.SECONDS 秒で。
-- 見た目だけ（本人のカメラ）。サーバーへは何も送らない。体験の間（属性 GiantTry）だけ・輪が近い（SEE.NEAR studs まで）時だけ
local SEE = G and G.SEE
local turnLeft, turnRate = 0, 0 -- これから回す残りの角度（ラジアン・符号つき）と 1 秒に回す角度

local function flat(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else nil
end

local function aimCamera(center: Vector3)
	if not (type(SEE) == "table" and SEE.ENABLED == true) or Players.LocalPlayer:GetAttribute("GiantTry") ~= true then
		return
	end
	local camera = Workspace.CurrentCamera
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not camera or camera.CameraType ~= Enum.CameraType.Custom or not root or not root:IsA("BasePart") then
		return
	end
	local to = center - root.Position
	local dir, look = flat(to), flat(camera.CFrame.LookVector)
	if not dir or not look or Vector3.new(to.X, 0, to.Z).Magnitude > SEE.NEAR then
		return -- 遠いビルは体にかくれない
	end
	-- angle = カメラをたての軸で この角度だけ回すと、ビルが真正面に来る（CFrame.Angles(0, angle, 0) と同じ向きの数え方）。
	-- もう横に見えている（SIDE − 10 度より外）なら回さない
	local angle = math.atan2(look:Cross(dir).Y, look:Dot(dir))
	local side = math.rad(SEE.SIDE)
	if math.abs(angle) >= side - math.rad(10) then
		return
	end
	-- 回したあとに残る角度を ±SIDE にする（今ずれている側へ。真正面なら正の側）＝回す角度は 今の角度 − 残す角度
	local want = if angle < 0 then -side else side
	turnLeft = angle - want
	turnRate = math.abs(turnLeft) / math.max(0.1, SEE.SECONDS)
end

local function stepCamera(dt: number)
	if turnLeft == 0 then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera or camera.CameraType ~= Enum.CameraType.Custom or Players.LocalPlayer:GetAttribute("GiantTry") ~= true then
		turnLeft = 0
		return
	end
	local step = math.min(math.abs(turnLeft), turnRate * dt) * (if turnLeft > 0 then 1 else -1)
	turnLeft -= step
	-- 体（カメラの注目点）のまわりで、たての軸だけ回す。ふつうのカメラは、次のコマも今の向きから続ける
	local focus = camera.Focus.Position
	camera.CFrame = CFrame.new(focus) * CFrame.Angles(0, step, 0) * CFrame.new(-focus) * camera.CFrame
end

function GiantTryUI.init()
	-- NEXT-RING-001（Codex P1）: 輪と ▼ は「はじめての体験」と「いつも次のビルに輪」（Config.NEXT_RING）の両方が使う。
	-- どちらかが ON なら輪を受け取る。問いの板（どっちで遊ぶ？）は、はじめての体験が ON のときだけ
	local tryOn = G ~= nil and G.ENABLED == true
	local ringOn = type(Config.NEXT_RING) == "table" and Config.NEXT_RING.ENABLED == true
	if not tryOn and not ringOn then
		return
	end
	Remotes.Ui.OnClientEvent:Connect(function(event, data)
		if event == "giantChoice" or event == "giantAfter" then
			if tryOn then
				show(event, type(data) == "table" and data.seconds or nil)
			end
		elseif event == "giantClose" then
			hide()
		elseif event == "giantTarget" then
			showTarget(data)
			if type(data) == "table" and typeof(data.center) == "Vector3" then
				aimCamera(data.center)
			end
		elseif event == "giantTargetOff" then
			clearTarget()
		end
	end)
	-- ONBOARD-SEE-001: カメラの係（RenderPriority.Camera）のあとで回す
	RunService:BindToRenderStep("GiantTrySee", Enum.RenderPriority.Camera.Value + 1, stepCamera)
	-- のこりの秒と、輪のゆっくりした明るさのゆれ
	RunService.Heartbeat:Connect(function()
		if ring then
			ring.Transparency = 0.35 + 0.25 * math.sin(os.clock() * 5)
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
