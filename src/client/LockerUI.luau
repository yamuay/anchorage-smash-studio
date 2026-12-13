-- ロッカールーム（FR-5.5）。タブで「たたかうそうび／にゅうじょうそうび」を切り替え、
-- 色のボタンを 1 回おせば着せ替え完了（タブ切替＋色で 2 タップ以内）。
-- GEAR-REAL-001: グローブ・トランクス・パープラチアットに「もよう」の行を足し、色も増やした（ボタンは折り返して並べる）。
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LoadoutTypes = require(Shared.LoadoutTypes)
local Remotes = require(Shared.Remotes)
local Config = require(Shared.Config) -- ANCHOR-P-001
local AP = Config.ANCHOR_P

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)

local player = Players.LocalPlayer

local LockerUI = {}

local TABS = {
	{ group = "fight", label = "戦うそうび" },
}

local panel, list, tabButtons
local TOUCH_MIN = 44 -- 指で押しやすい高さ（画面のピクセル）
local textK = 1 -- 文字の上限にかける倍率（refresh で作り直した色のボタンにもかける）
local closeButton
local currentGroup = "fight"
local modeConnection
local fitPreview -- 下で決める（fitPanel から呼ぶ）
local stopPreview -- 下で決める（閉じたときに写しを消す。cleanup より下にあるので先に名前だけ）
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

	-- ANCHOR-P-001: 自分のアンカレP と来た日スタンプ（本人だけ・サーバーが送った数をそのまま出す）。
	-- ap が無い（Config.ANCHOR_P.ENABLED = false・保存できない回）ときは、この行も交換できる色も出さない
	local ap = typeof(profile.ap) == "table" and profile.ap or nil
	local balance = ap and typeof(ap.balance) == "number" and ap.balance or 0
	local owned = {}
	if ap and typeof(ap.owned) == "table" then
		for _, key in ipairs(ap.owned) do
			if typeof(key) == "string" then
				owned[key] = true
			end
		end
	end
	local order = 0
	if ap then
		local line = UI.label(
			list,
			string.format(AP.TEXT.locker, balance, typeof(ap.stamps) == "number" and ap.stamps or 0),
			UDim2.new(1, -8, 0, 34),
			nil,
			{ color = UI.colors.ink, maxSize = 24 }
		)
		line.LayoutOrder = 0
	end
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
				if entry.price ~= nil and not ap then
					continue -- ANCHOR-P-001: アンカレP が使えない回は、交換する色を出さない
				end
				local unlocked = LoadoutTypes.isUnlocked(entry, profile.clears, owned)
				local selected = profile.loadout[cat.id] == entry.id
				local label = entry.name
				if selected then
					label = "✓ " .. label
				elseif not unlocked and entry.price ~= nil then
					label = entry.name .. "\n" .. string.format(AP.TEXT.price, entry.price) -- ANCHOR-P-001: 交換できる色
				elseif not unlocked then
					label = string.format(LoadoutTypes.TEXT.locked, entry.unlockClears) -- GEAR-REAL-001: 解禁が 1・3・5 回になったので回数を出す
				end
				local forTrade = not unlocked and entry.price ~= nil
				local face = baseEntry and baseEntry.color or entry.color
				local swatch = UI.button(
					swatches,
					label,
					UDim2.fromOffset(84, 80),
					nil,
					(unlocked or forTrade) and face or Color3.fromRGB(120, 124, 140),
					function()
						if unlocked then
							Remotes.SetLoadout:FireServer(cat.id, entry.id)
						elseif forTrade then
							-- ANCHOR-P-001: 交換したい意図だけ送る（足りるか・持っているかはサーバーが保存の中で決める）。
							-- 足りないのが分かっているときは送らずに、あといくつかだけ出す（ロッカーの中だけ）
							if balance < entry.price then
								notifyFn(string.format(AP.TEXT.short, entry.price - balance))
							else
								Remotes.AnchorP:FireServer("buy", entry.key)
							end
						else
							notifyFn(string.format(LoadoutTypes.TEXT.locked_note, entry.unlockClears)) -- I18N-001: 訳せるように型の文にした（日本語の見た目は同じ）
						end
					end,
					{ color = (unlocked or forTrade) and textColorFor(face) or UI.colors.white, maxSize = 22, radius = 10 }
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
--   のこりの左側に、自分のキャラの写しを映す（LOCKER-FIT-002・ViewportFrame）。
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
	fitPreview() -- 写しの窓は、新しい板の幅で決め直す（別々につなぐと古い幅で決まり、板にかぶった。Studio で確認）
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
		-- PLAY-REVIEW-001: 段が 1 つだけのときは、押しても何も起きない大きなオレンジのボタンに見えた。見出しの帯にする（押せない）
		if #TABS == 1 then
			local b = tabButtons[tab.group]
			b.Active = false
			b.AutoButtonColor = false
		end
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
	if modeConnection then
		modeConnection:Disconnect()
		modeConnection = nil
	end
	stopPreview()
	-- ロッカーは世界のカメラを動かさないが、写真の台（PhotoSpot）で開いて台から離れたときは、写真のカメラ（Scriptable）が残る。
	-- PhotoSpot はロッカーへ移るときカメラを返さないので、閉じるときにふつうのカメラへ戻す（Codex PR #241 P2）
	do
		local camera = Workspace.CurrentCamera
		if camera and camera.CameraType == Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Custom
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				camera.CameraSubject = hum
			end
		end
	end
	if panel then
		panel.Visible = false
	end
end

-- LOCKER-FIT-002（オーナー 2026-12-03「まだスマホでロッカーのパネルを開くとプレイヤーが見えなくなります。プレビューしながら調整してください」）:
--   前は世界のカメラをプレイヤーの前へ動かしていたが、ジム（図面どおり 1 倍）ではリングのロープ・モンコン台・ロッカー、
--   街では建物の見た目のメッシュがカメラとの間に入り、かくれた。リングのロープや街のメッシュは CanQuery=false なので、光線でもよけられない。
--   そこで、世界のカメラは動かさず、板の左の空いた所に ViewportFrame を置き、自分のキャラの写しを正面から映す。
--   どこで開いても同じに見える。着せ替えたら写しを作り直す。下のほう（スティックの所）はあける。
local PREVIEW_BOTTOM = 0.2 -- 画面の下のこの割合はあける（左下のスティックにかぶらない）
local PREVIEW_FOV = 40
local PREVIEW_TOP = 54 -- 上のまん中のお知らせの帯（y 12〜46）にかぶらない
local PREVIEW_YAW = 20 -- 少しななめから見せる（度）
local preview, previewWorld, previewCam
local previewBox -- 写しの大きさ（center・size）
local placePreviewCam -- 下で決める
local previewConns = {}
local rebuildToken = 0

-- LOCKER-SPIN-001（オーナー 2026-12-04「ロッカールームではキャラクターを回転しながら360度確認できるようにして」）:
--   写しの窓をマウスでドラッグ／指でなぞると、写しがその場で回る（窓の横はば 1 つぶん動かすと 1 回転）。
--   はなすと少しだけ回りつづけて止まる。窓の下の左右のボタン（◀ ▶）でも 45 度ずつ回る（なぞるのに気づかない子のため）。
--   回すのは写しの中だけ。世界のカメラ・本物のキャラ・サーバーには何も送らない。
--   カメラではなく写しを回すので、光の当たり方は前から見たときと同じ（うしろを向けても暗くならない）。
local SPIN_PER_WIDTH = math.pi * 2 -- 窓の横はば 1 つぶんで 1 回転
local SPIN_STEP = math.rad(45) -- ボタン 1 回で回る角度
local SPIN_FRICTION = 4 -- はなしたあとの回転がへる速さ（大きいほど早く止まる）
local SPIN_MAX_VEL = math.pi * 3 -- はなしたあとの回転の速さの上限（1 秒に 1.5 回転）
local SPIN_BUTTON = 48 -- ◀ ▶ の大きさ（画面のピクセル。指で押しやすい 44 以上）
local spin = 0 -- いまの回転（ラジアン。開くたびに 0 = 正面）
local spinVel = 0 -- はなしたあとの回転の速さ（ラジアン／秒）
local spinTarget = nil -- ボタンで回すときの行き先
local dragInput = nil -- いまなぞっている入力（指は 1 本ずつ・マウスは MouseButton1）
local dragLastX = 0
local dragLastT = 0
local spinHint
local previewCopy -- 窓の中の写し
local copyPivot0 -- 回す前の写しの位置

local function clearConns()
	for _, c in ipairs(previewConns) do
		c:Disconnect()
	end
	table.clear(previewConns)
end

local function buildPreviewFrame()
	preview = Instance.new("ViewportFrame")
	preview.Name = "LockerPreview"
	-- 明るい不透明の背景（うしろの景色や本物のキャラが透けない・紺の服と見分けやすい。Studio でためして一番見やすかった）
	preview.BackgroundColor3 = Color3.fromRGB(226, 232, 246)
	preview.BackgroundTransparency = 0
	preview.BorderSizePixel = 0
	preview.Ambient = Color3.fromRGB(170, 170, 180)
	preview.LightColor = Color3.fromRGB(255, 250, 240)
	preview.LightDirection = Vector3.new(-0.4, -1, 0.6)
	preview.Visible = false
	preview.ZIndex = 0
	preview.Parent = UI.gui
	UI.round(preview, 16)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 200, 225))
	grad.Parent = preview
	previewWorld = Instance.new("WorldModel")
	previewWorld.Parent = preview
	previewCam = Instance.new("Camera")
	previewCam.FieldOfView = PREVIEW_FOV
	previewCam.Parent = preview
	preview.CurrentCamera = previewCam
	preview.Active = true -- 窓の上でなぞっても、世界のカメラが回らない・打撃のクリックにならない

	-- なぞり方の案内（回したら消える。開くたびにまた出す）
	spinHint = UI.label(
		preview,
		UserInputService.TouchEnabled and "指でなぞると回るよ" or "ドラッグで回るよ",
		UDim2.new(1, -(SPIN_BUTTON * 2 + 32), 0, 30),
		UDim2.new(0.5, 0, 1, -(8 + SPIN_BUTTON / 2)),
		{ anchor = Vector2.new(0.5, 0.5), maxSize = 22 }
	)
	spinHint.ZIndex = 2
	local function spinButton(text, dir, xScale, xOffset, anchorX)
		local b = UI.button(
			preview,
			text,
			UDim2.fromOffset(SPIN_BUTTON, SPIN_BUTTON),
			UDim2.new(xScale, xOffset, 1, -8),
			UI.colors.orange,
			function()
				spinVel = 0
				spinTarget = (spinTarget or spin) + dir * SPIN_STEP
				spinHint.Visible = false
			end,
			{ anchor = Vector2.new(anchorX, 1), maxSize = 26, radius = SPIN_BUTTON / 2 }
		)
		b.ZIndex = 2
		return b
	end
	-- ◀ を押すと左へ、▶ を押すと右へ回る（なぞる向きと同じ）
	spinButton("◀", -1, 0, 8, 0)
	spinButton("▶", 1, 1, -8, 1)

	preview.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if dragInput == nil and (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch) then
			dragInput = input
			dragLastX = input.Position.X
			dragLastT = os.clock()
			spinVel = 0
			spinTarget = nil
		end
	end)
end

local applySpin -- 下で決める

-- なぞった・ドラッグした分だけ回す（窓の外へ出ても、はなすまで回せる）
local function onSpinMove(input)
	if dragInput == nil then
		return
	end
	local same = input == dragInput
		or (
			dragInput.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement
		)
	if not same then
		return
	end
	local x = input.Position.X
	local dx = x - dragLastX
	if dx == 0 then
		return
	end
	local w = math.max(120, preview.AbsoluteSize.X)
	local d = dx / w * SPIN_PER_WIDTH
	local now = os.clock()
	local dt = math.max(1 / 240, now - dragLastT)
	spin += d
	spinVel = math.clamp(d / dt, -SPIN_MAX_VEL, SPIN_MAX_VEL)
	dragLastX = x
	dragLastT = now
	spinHint.Visible = false
	applySpin()
end

local function onSpinEnd(input)
	if dragInput == nil then
		return
	end
	local mouse = dragInput.UserInputType == Enum.UserInputType.MouseButton1
	if input == dragInput or (mouse and input.UserInputType == Enum.UserInputType.MouseButton1) then
		dragInput = nil
		if os.clock() - dragLastT > 0.1 then
			spinVel = 0 -- 止めてからはなしたときは、回りつづけない
		end
	end
end

-- 毎フレーム: ボタンで回すときはなめらかに行き先へ、はなしたあとは少しずつ止める
local function onSpinStep(dt)
	if dragInput then
		return
	end
	if spinTarget then
		local diff = spinTarget - spin
		if math.abs(diff) < 0.002 then
			spin = spinTarget
			spinTarget = nil
		else
			spin += diff * math.min(1, dt * 10)
		end
		applySpin()
	elseif spinVel ~= 0 then
		spin += spinVel * dt
		spinVel *= math.max(0, 1 - SPIN_FRICTION * dt)
		if math.abs(spinVel) < 0.05 then
			spinVel = 0
		end
		applySpin()
	end
end

function fitPreview()
	if not preview then
		return
	end
	local camera = Workspace.CurrentCamera
	local view = camera and camera.ViewportSize or Vector2.new(800, 600)
	local w = math.max(120, view.X - panelW - MARGIN * 3)
	-- 下: タッチの画面だけ、左下のスティックの所をあける。上: お知らせの帯（y 12〜46）の下から始める
	local bottom = UserInputService.TouchEnabled and PREVIEW_BOTTOM or 0
	local bottomY = view.Y * (1 - bottom) - MARGIN
	preview.Position = UDim2.fromOffset(MARGIN, PREVIEW_TOP)
	preview.Size = UDim2.fromOffset(w, math.max(120, bottomY - PREVIEW_TOP))
	previewCam.FieldOfView = PREVIEW_FOV
	placePreviewCam() -- 窓の形が変わったら、きょりも決め直す
end

-- 写しを「まっすぐ立った形」にもどす。写しは作った瞬間のアニメの形のまま止まるので、頭が横を向いた瞬間だと
--   髪で顔がかくれて後ろ姿のように見えた（Studio で確認）。HumanoidRootPart から関節をたどり、関節の決まった位置（アニメの動きを入れない）で並べ直す。
--   Motor6D・Weld: 子 = 親 * C0 * C1:Inverse()。AnimationConstraint・RigidConstraint: 子 = 親 * A0 * A1:Inverse()。
--   WeldConstraint: 動かす前の位置の関係をそのまま保つ。逆向きにたどるときは向きを入れかえる。
local function resetPose(copy, root)
	local orig = {}
	local edges = {} -- part -> { {other, fn(fromCf) -> otherCf} }
	local function add(a, b, ab, ba)
		if not (a and b and a:IsA("BasePart") and b:IsA("BasePart")) then
			return
		end
		edges[a] = edges[a] or {}
		edges[b] = edges[b] or {}
		table.insert(edges[a], { b, ab })
		table.insert(edges[b], { a, ba })
	end
	for _, d in ipairs(copy:GetDescendants()) do
		if d:IsA("BasePart") then
			orig[d] = d.CFrame
		end
	end
	for _, d in ipairs(copy:GetDescendants()) do
		if d:IsA("JointInstance") then
			local c0, c1 = d.C0, d.C1
			add(d.Part0, d.Part1, function(cf)
				return cf * c0 * c1:Inverse()
			end, function(cf)
				return cf * c1 * c0:Inverse()
			end)
		elseif d:IsA("AnimationConstraint") or d:IsA("RigidConstraint") then
			local a0, a1 = d.Attachment0, d.Attachment1
			if a0 and a1 then
				local c0, c1 = a0.CFrame, a1.CFrame
				add(a0.Parent, a1.Parent, function(cf)
					return cf * c0 * c1:Inverse()
				end, function(cf)
					return cf * c1 * c0:Inverse()
				end)
			end
		elseif d:IsA("WeldConstraint") then
			local p0, p1 = d.Part0, d.Part1
			if p0 and p1 and orig[p0] and orig[p1] then
				local rel = orig[p0]:Inverse() * orig[p1]
				add(p0, p1, function(cf)
					return cf * rel
				end, function(cf)
					return cf * rel:Inverse()
				end)
			end
		end
	end
	local seen = { [root] = true }
	local queue = { root }
	local head = 1
	while head <= #queue do
		local a = queue[head]
		head += 1
		for _, e in ipairs(edges[a] or {}) do
			local b = e[1]
			if not seen[b] then
				seen[b] = true
				b.CFrame = e[2](a.CFrame)
				table.insert(queue, b)
			end
		end
	end
end

-- 写しの全身が、窓のたて・よこの両方に入るきょりにカメラを置く（細い窓・たて向きの画面でも腕やグローブが切れない。Codex PR #241 P2）
function placePreviewCam()
	if not previewBox or not preview then
		return
	end
	local center, size = previewBox.center, previewBox.size
	local sz = preview.Size -- fitPreview がピクセルで決めた大きさ（AbsoluteSize は次のフレームまで古いことがある）
	local aspect = (sz.Y.Offset > 0 and sz.X.Offset > 0) and (sz.X.Offset / sz.Y.Offset) or 1
	local tanV = math.tan(math.rad(PREVIEW_FOV / 2))
	local tanH = tanV * aspect
	-- LOCKER-SPIN-001: 窓の下の ◀ ▶ と案内の帯（SPIN_BUTTON + 16）にキャラの足がかからないよう、
	--   キャラはその上の部分に入れる（帯の分だけ たての見える広さをへらし、カメラを下へずらす。Studio で案内が足に重なった）
	local h = math.max(1, sz.Y.Offset)
	local reserve = math.min(h * 0.4, SPIN_BUTTON + 16)
	local useV = (h - reserve) / h
	local halfV = size.Y / 2 + 0.5 -- +0.5 で大きく見せる（+0.35 だと頭が上に近すぎた）
	-- LOCKER-SPIN-001: どの向きに回しても横からはみ出さないよう、はばとおくゆきのななめの長さで決める
	local halfW = math.sqrt(size.X * size.X + size.Z * size.Z) / 2 + 0.5
	local dist = math.max(halfV / (tanV * useV), halfW / tanH)
	local drop = reserve / h * tanV * dist -- 帯の半分だけ、見る所を下げる（キャラが上の部分のまん中に来る）
	-- 写しは原点で -Z の向きを見ている。カメラはその前（-Z の側）から少しななめに置く
	local dir = CFrame.Angles(0, math.rad(PREVIEW_YAW), 0) * Vector3.new(0, 0, -1)
	local look = center - Vector3.new(0, drop, 0)
	previewCam.CFrame = CFrame.lookAt(look + dir * dist + Vector3.new(0, 0.6, 0), look)
end

-- 自分のキャラの写しを作って、正面（少しななめ）から全身が入るようにカメラを置く
local function rebuildPreview()
	if not preview then
		return
	end
	previewWorld:ClearAllChildren()
	previewCopy = nil
	local char = player.Character
	if not char then
		return
	end
	local was = char.Archivable
	char.Archivable = true
	local ok, copy = pcall(function()
		return char:Clone()
	end)
	char.Archivable = was
	if not ok or not copy then
		return
	end
	for _, d in ipairs(copy:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ForceField") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local hum = copy:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	local root = copy:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		pcall(resetPose, copy, root) -- うまくいかなくても、写しはそのまま出す
	end
	local base = root and root.CFrame or copy:GetPivot()
	-- 体の向きをそろえる（まっすぐ立った向き・原点）。写しの中だけで動かす
	local flat = Vector3.new(base.LookVector.X, 0, base.LookVector.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, -1)
	end
	local upright = CFrame.lookAt(base.Position, base.Position + flat.Unit)
	copy:PivotTo(upright:Inverse() * copy:GetPivot())
	copy.Parent = previewWorld
	local boxCf, size = copy:GetBoundingBox()
	previewBox = { center = boxCf.Position, size = size }
	previewCopy = copy
	copyPivot0 = copy:GetPivot()
	applySpin() -- 着せ替えで作り直しても、回した向きのまま
	placePreviewCam()
end

-- 写しを、体のまん中のたての線を軸に spin だけ回す
function applySpin()
	if not (previewCopy and previewBox and copyPivot0) then
		return
	end
	local c = previewBox.center
	local axis = Vector3.new(c.X, 0, c.Z)
	previewCopy:PivotTo(CFrame.new(axis) * CFrame.Angles(0, spin, 0) * CFrame.new(-axis) * copyPivot0)
end

-- 着せ替えのあとは、サーバーが体に部品を足す・外すので、少し待ってまとめて作り直す
local function scheduleRebuild()
	rebuildToken += 1
	local my = rebuildToken
	task.delay(0.25, function()
		if my == rebuildToken and preview and preview.Visible then
			rebuildPreview()
		end
	end)
end

local charConns = {} -- いまの体につないだ合図（リスポーンでつなぎ直す）
local function bindChar(char)
	for _, c in ipairs(charConns) do
		c:Disconnect()
	end
	table.clear(charConns)
	if char then
		table.insert(charConns, char.DescendantAdded:Connect(scheduleRebuild))
		table.insert(charConns, char.DescendantRemoving:Connect(scheduleRebuild))
	end
end

local function startPreview()
	if not preview then
		buildPreviewFrame() -- 画面の大きさが変わったときは fitPanel の最後から fitPreview を呼ぶ（新しい板の幅で決めるため）
	end
	fitPreview()
	preview.Visible = true
	-- 開くたびに正面から（回した向きは、閉じたら忘れる）
	spin, spinVel, spinTarget, dragInput = 0, 0, nil, nil
	spinHint.Visible = true -- 開くたびに案内を出す（回したら消える）
	rebuildPreview()
	clearConns()
	table.insert(previewConns, UserInputService.InputChanged:Connect(onSpinMove))
	table.insert(previewConns, UserInputService.InputEnded:Connect(onSpinEnd))
	table.insert(previewConns, RunService.RenderStepped:Connect(onSpinStep))
	-- 体の部品が足された／外されたら作り直す。リセットしてリスポーンしたら、新しい体につなぎ直す
	--   （前の体を見たままで、窓のキャラが新しくならなかった。Codex PR #241 P2）
	bindChar(player.Character)
	table.insert(previewConns, player.CharacterAdded:Connect(function(char)
		bindChar(char)
		scheduleRebuild()
	end))
	table.insert(previewConns, ClientState.ProfileChanged:Connect(scheduleRebuild))
end

function stopPreview()
	clearConns()
	bindChar(nil)
	rebuildToken += 1
	if preview then
		preview.Visible = false
		previewWorld:ClearAllChildren()
		previewBox = nil
	end
	previewCopy, copyPivot0, dragInput = nil, nil, nil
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

	startPreview() -- 世界のカメラは動かさない（板の左に自分の写しを映す）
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
