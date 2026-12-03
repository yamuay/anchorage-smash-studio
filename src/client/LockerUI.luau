-- ロッカールーム（FR-5.5）。タブで「たたかうそうび／にゅうじょうそうび」を切り替え、
-- 色のボタンを 1 回おせば着せ替え完了（タブ切替＋色で 2 タップ以内）。
-- GEAR-REAL-001: グローブ・トランクス・パープラチアットに「もよう」の行を足し、色も増やした（ボタンは折り返して並べる）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LoadoutTypes = require(Shared.LoadoutTypes)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)

local player = Players.LocalPlayer

local LockerUI = {}

local TABS = {
	{ group = "fight", label = "戦うそうび" },
}

local panel, list, tabButtons
local camFrame -- 下で決める（ロッカーのカメラ）
local TOUCH_MIN = 44 -- 指で押しやすい高さ（画面のピクセル）
local textK = 1 -- 文字の上限にかける倍率（refresh で作り直した色のボタンにもかける）
local closeButton
local currentGroup = "fight"
local camConnection
local modeConnection
local notifyFn = function() end

function LockerUI.setNotify(fn)
	notifyFn = fn
end

local function textColorFor(color)
	local lum = 0.3 * color.R + 0.59 * color.G + 0.11 * color.B
	return lum > 0.6 and UI.colors.ink or UI.colors.white
end

local function refresh()
	if not panel then
		return
	end
	for _, child in ipairs(list:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for _, tab in ipairs(TABS) do
		tabButtons[tab.group].BackgroundColor3 = (tab.group == currentGroup) and UI.colors.orange or Color3.fromRGB(150, 155, 175)
	end
	local profile = ClientState.profile
	if not profile then
		return
	end

	local order = 0
	for _, cat in ipairs(LoadoutTypes.CATEGORIES) do
		if cat.group == currentGroup then
			order += 1
			-- GEAR-REAL-001: 色ともようが増えたので、ボタンを折り返して並べる（行の高さは中身に合わせる。スマホでも横にはみ出さない）
			local row = UI.frame(list, UDim2.new(1, -8, 0, 0), nil, Color3.fromRGB(235, 238, 250), { radius = 12 })
			row.AutomaticSize = Enum.AutomaticSize.Y
			row.LayoutOrder = order
			UI.label(row, cat.label, UDim2.new(1, -16, 0, 34), UDim2.fromOffset(8, 4), { maxSize = 26 })
			local swatches = UI.frame(row, UDim2.new(1, -16, 0, 0), UDim2.fromOffset(8, 40), nil)
			swatches.AutomaticSize = Enum.AutomaticSize.Y
			local pad = Instance.new("UIPadding")
			pad.PaddingBottom = UDim.new(0, 8)
			pad.Parent = swatches
			local layout = Instance.new("UIGridLayout")
			layout.CellSize = UDim2.fromOffset(84, 80)
			layout.CellPadding = UDim2.fromOffset(8, 8)
			layout.SortOrder = Enum.SortOrder.LayoutOrder
			layout.Parent = swatches
			-- もようのボタンは、いまえらんでいる色の上にもようの名前を出す（どの色に付くかが分かる）
			local baseEntry = cat.pattern and LoadoutTypes.pick(profile.loadout, cat.pattern) or nil

			for _, entry in ipairs(cat.colors) do
				local unlocked = LoadoutTypes.isUnlocked(entry, profile.clears)
				local selected = profile.loadout[cat.id] == entry.id
				local label = entry.name
				if selected then
					label = "✓ " .. label
				elseif not unlocked then
					label = "ロック\n試合" .. entry.unlockClears .. "回\nで解放" -- GEAR-REAL-001: 解禁が 1・3・5 回になったので回数を出す
				end
				local face = baseEntry and baseEntry.color or entry.color
				local swatch = UI.button(
					swatches,
					label,
					UDim2.fromOffset(84, 80),
					nil,
					unlocked and face or Color3.fromRGB(120, 124, 140),
					function()
						if unlocked then
							Remotes.SetLoadout:FireServer(cat.id, entry.id)
						else
							notifyFn("試合を" .. entry.unlockClears .. "回終えると使えるよ")
						end
					end,
					{ color = unlocked and textColorFor(face) or UI.colors.white, maxSize = 22, radius = 10 }
				)
				if baseEntry and unlocked and entry.id ~= "plain" then
					-- もようの色を、ボタンの下に細い帯で見せる
					local strip = UI.frame(swatch, UDim2.new(1, -16, 0, 8), UDim2.new(0, 8, 1, -14), entry.color, { radius = 4 })
					strip.Active = false
				end
				local stroke = swatch:FindFirstChildOfClass("UIStroke")
				if stroke then
					stroke.Thickness = selected and 6 or 2
					stroke.Color = selected and UI.colors.ink or UI.colors.white
				end
			end
		end
	end
	UI.scaleText(list, textK) -- 作り直したボタンの文字も、板の倍率に合わせる
end

-- LOCKER-FIT-001（オーナー 2026-12-03「ロッカーのパネルを開くと大きすぎてプレイヤーが見えなくなりました。
--   着せ替えが分かるように画面サイズに合わせてパネルの大きさを変更してください。」）:
--   板の中身は 420 の幅で作り、UIScale で画面に合わせて大きさを変える（横幅の PANEL_FRACTION だけ。右によせる）。
--   のこりの左側にプレイヤーが入るように、カメラを横にずらす（camFrame）。
local BASE_W = 420 -- 中身を作った幅
local PANEL_FRACTION = 0.36 -- 画面の横幅のうち、板に使う割合
local PANEL_MIN_W, PANEL_MAX_W = 240, 560 -- 小さすぎて押せない・大きすぎて間のびしない
local MARGIN = 12
local panelScale
local panelW = BASE_W -- いま画面に出ている板の幅（カメラのずらしに使う）

local function fitPanel()
	if not panel then
		return
	end
	local camera = Workspace.CurrentCamera
	local view = camera and camera.ViewportSize or Vector2.new(800, 600)
	local w = math.clamp(math.floor(view.X * PANEL_FRACTION), PANEL_MIN_W, PANEL_MAX_W)
	w = math.min(w, view.X - MARGIN * 2) -- とても細い画面では、はみ出さない
	local k = w / BASE_W
	panelScale.Scale = k
	panelW = w
	-- UIScale は Size を k 倍して見せるので、たては「画面の高さ − すきま」を k で割った値にする
	panel.Size = UDim2.fromOffset(BASE_W, math.max(200, (view.Y - MARGIN * 2) / k))
	-- スマホで小さくしたときも「戦うそうび」「とじる」は指で押しやすい高さ（画面で 44 以上）にする
	local tabH = math.max(46, math.ceil(TOUCH_MIN / k))
	local closeH = math.max(52, math.ceil(TOUCH_MIN / k))
	for _, b in pairs(tabButtons) do
		b.Size = UDim2.new(b.Size.X.Scale, b.Size.X.Offset, 0, tabH)
	end
	local listTop = 46 + tabH + 6
	list.Position = UDim2.fromOffset(10, listTop)
	list.Size = UDim2.new(1, -20, 1, -(listTop + closeH + 14))
	closeButton.Size = UDim2.new(1, -20, 0, closeH)
	closeButton.Position = UDim2.new(0, 10, 1, -(closeH + 6))
	-- 大きい画面では文字も同じ割合で大きくする（UITextSizeConstraint は UIScale のあとで効くため）。小さい画面は今までどおり文字の大きさにまかせる
	textK = math.max(1, k)
	UI.scaleText(panel, textK)
end

local function build()
	panel = UI.frame(
		UI.gui,
		UDim2.fromOffset(BASE_W, 400),
		UDim2.new(1, -MARGIN, 0.5, 0),
		UI.colors.panel,
		{ anchor = Vector2.new(1, 0.5), radius = 16 }
	)
	panel.Visible = false
	UI.stroke(panel, UI.colors.orange, 4)
	panelScale = Instance.new("UIScale")
	panelScale.Parent = panel

	UI.label(panel, "ロッカールーム", UDim2.new(1, -20, 0, 36), UDim2.fromOffset(10, 6), { maxSize = 30 })

	tabButtons = {}
	for i, tab in ipairs(TABS) do
		tabButtons[tab.group] = UI.button(
			panel,
			tab.label,
			UDim2.new(1 / #TABS, -14, 0, 46),
			UDim2.new((i - 1) / #TABS, (i == 1) and 10 or 4, 0, 46),
			UI.colors.orange,
			function()
				currentGroup = tab.group
				refresh()
			end,
			{ maxSize = 24 }
		)
	end

	list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Size = UDim2.new(1, -20, 1, -160)
	list.Position = UDim2.fromOffset(10, 98)
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 8
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	closeButton = UI.button(
		panel,
		"とじる",
		UDim2.new(1, -20, 0, 52),
		UDim2.new(0, 10, 1, -58),
		UI.colors.green,
		function()
			LockerUI.close()
		end,
		{ maxSize = 30 }
	)

	ClientState.ProfileChanged:Connect(refresh)
	UI.onLayout(fitPanel) -- 部品がそろってから大きさを決める（画面の大きさが変わるたびにも）
end

-- 画面とカメラを片づける。モードが locker でなくなったとき（閉じた・別の体験が始まった）に必ず通る
local function cleanup()
	if camConnection then
		camConnection:Disconnect()
		camConnection = nil
	end
	if modeConnection then
		modeConnection:Disconnect()
		modeConnection = nil
	end
	do
		local camera = Workspace.CurrentCamera
		camera.CameraType = Enum.CameraType.Custom
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			camera.CameraSubject = hum
		end
	end
	if panel then
		panel.Visible = false
	end
end

-- 前からプレイヤーを見るカメラ。板のない左側のまん中にプレイヤーが来るように、カメラを右へずらす。
--   画面の横の位置 f（−1＝左はし・0＝まん中）にプレイヤーを出すには、カメラを tan(たての画角/2) × きょり × 横/たて × (−f) だけ右へ動かす。
-- LOCKER-FIT-002（オーナー 2026-12-03「まだスマホでロッカーのパネルを開くとプレイヤーが見えなくなります」）:
--   ジムは図面どおりの 1 倍なので、前 9 スタッドにカメラを置くと、かべ・ロッカー・リングのロープの向こうに入ることがある。
--   開いたときに、プレイヤーのまわりの向き（正面・ななめ・横・うしろ）から、さえぎる物がいちばん遠い向きをえらび、
--   毎フレーム、カメラとプレイヤー（とずらした先）の間に物があれば、その手前までカメラを寄せる。
local CAM_DIST = 9
local CAM_MIN_DIST = 4.5
local CAM_HEIGHT = 1.4
local CAM_ANGLES = { 0, 35, -35, 70, -70, 110, -110, 180 } -- 正面からの向き（度）。前のほうを先に見る
local camAngle = 0

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = false

-- from から to へ、見える物（ほぼ透明でない物）に当たるまでのきょり。当たらなければ nil
local function blockedAt(from, to)
	local dir = to - from
	local len = dir.Magnitude
	if len < 0.01 then
		return nil
	end
	local unit = dir / len
	local ignore = { player.Character }
	local start = from
	local walked = 0
	for _ = 1, 6 do
		rayParams.FilterDescendantsInstances = ignore
		local hit = Workspace:Raycast(start, unit * (len - walked), rayParams)
		if not hit then
			return nil
		end
		local part = hit.Instance
		if part:IsA("BasePart") and part.Transparency < 0.8 then
			return walked + (hit.Position - start).Magnitude
		end
		table.insert(ignore, part) -- すきとおった物（ガラスの当たりなど）はとばして、その先を見る
		walked += (hit.Position - start).Magnitude
		start = hit.Position
	end
	return nil
end

local function eyeDir(root, angle)
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, -1)
	end
	return (CFrame.Angles(0, math.rad(angle), 0) * flat.Unit).Unit
end

-- 開いたときに 1 回: さえぎる物がいちばん遠い向きをえらぶ（全部 9 スタッドあいていれば正面）
local function pickAngle(root)
	local target = root.Position + Vector3.new(0, 0.6, 0)
	local best, bestDist = 0, -1
	for _, a in ipairs(CAM_ANGLES) do
		local eye = root.Position + eyeDir(root, a) * CAM_DIST + Vector3.new(0, CAM_HEIGHT, 0)
		local d = blockedAt(target, eye) or CAM_DIST
		if d >= CAM_DIST - 0.01 then
			return a
		end
		if d > bestDist then
			best, bestDist = a, d
		end
	end
	return best
end

function camFrame(camera, root)
	local target = root.Position + Vector3.new(0, 0.6, 0)
	local dir = eyeDir(root, camAngle)
	local dist = CAM_DIST
	local function build(d)
		local eye = root.Position + dir * d + Vector3.new(0, CAM_HEIGHT * d / CAM_DIST, 0)
		local look = CFrame.lookAt(eye, target)
		local view = camera.ViewportSize
		if view.X <= 0 or view.Y <= 0 then
			return look, eye, target
		end
		local freeCenter = (view.X - panelW - MARGIN) / 2 -- 板のない所のまん中（画面の左から）
		local f = (freeCenter - view.X / 2) / (view.X / 2)
		local tanHalf = math.tan(math.rad(camera.FieldOfView) / 2)
		local shift = -f * tanHalf * (eye - target).Magnitude * (view.X / view.Y)
		local offset = look.RightVector * shift
		return CFrame.lookAt(eye + offset, target + offset), eye + offset, target + offset
	end
	local cf, eye, aim = build(dist)
	-- プレイヤーからカメラまで、と、ずらした先からカメラまでの両方を見て、物があれば手前へ寄せる
	local hit = blockedAt(target, eye)
	local hit2 = blockedAt(aim, eye)
	local near = math.min(hit or math.huge, hit2 or math.huge)
	if near < math.huge then
		dist = math.max(CAM_MIN_DIST, dist * math.max(0, near - 0.6) / (eye - target).Magnitude)
		cf = build(dist)
	end
	return cf
end

function LockerUI.open()
	if ClientState.mode ~= "lobby" then
		return
	end
	if player:GetAttribute("FightReady") == true or player:GetAttribute("StreetReady") == true then -- TOWN-002: 街のモンコンも
		notifyFn("モンコンを外してから、ロッカーを使おう") -- しあいの とちゅうで きせかえて うたれないように
		return
	end
	if not panel then
		build()
	end
	ClientState.setMode("locker")
	currentGroup = "fight"
	panel.Visible = true
	refresh()

	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		camAngle = root and pickAngle(root) or 0
	end
	camConnection = RunService.RenderStepped:Connect(function()
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root then
			camera.CFrame = camFrame(camera, root)
		end
	end)
	modeConnection = ClientState.ModeChanged:Connect(function(mode)
		if mode ~= "locker" then
			cleanup()
		end
	end)
end

function LockerUI.close()
	if ClientState.mode ~= "locker" then
		return
	end
	ClientState.setMode("lobby") -- cleanup は ModeChanged から呼ばれる
end

return LockerUI
