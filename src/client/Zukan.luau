-- P2-ZUKAN-001: 福岡ずかん（オーナー 2026-12-03「おすすめの案で進めてください」・提案 proposals-2026-12-03 の⑤。最初は 1 か所・その回だけ）。
-- クライアントだけ。新しい通信・保存なし。
--   ランドマークのコーチの話の板（TOWN-010・LandmarkTalk）に、表 Config.ZUKAN.IDS の名所だけ「パシャ」ボタンを出す。
--   押すと板が白く光って「ずかんに 1 まい！」（「光の演出：OFF」では光らず字だけ）。その回の遊びのあいだだけ覚える（出たら消える・数・順位・ごほうびなし）。
--   ずかんの名所の話を 1 回でも見たら、右上の置き場（スマホは「メニュー」の中）に「ずかん」。開くと名所のカードがならぶ（まだの所は「？」の影）。
--   話を見たのに「パシャ」を押さなかった名所は、ずかんの中のカードの「パシャ」で取れる（話の板が時間で閉じても取りのがさない。Codex PR #247 P2）。
--   P2-ZUKAN-002（オーナー 2026-12-04「図鑑カードも広げて」）: 名所は LandmarkBook の 35 か所ぜんぶ（Config.ZUKAN.IDS）。
--   取ったカードを押すと大きく出て、表は名前と子ども向けのひとこと（ZukanCards.kid）。「うらを見る」で裏返ると、
--   大人向けの歴史（ZukanCards.hist）と「行き方」（ZukanCards.go）と、日本語でない人には短い英語（LandmarkBook の en）。
--   ZukanCards に文が無い名所は、表は名前だけ・裏は LandmarkBook の story（前と同じ）。
--   板は UIScale で画面に合わせる（短い辺 400 で 1 倍・大きい画面では大きく・小さい画面でははみ出さないように小さく）。
-- 開けるのは、ふつうの画面（ロッカーではない）で、モンコン（ジム・街）を着けていないときだけ。着けた・試合が始まった・ロッカーを開いたら閉じる。
-- 名所の話の板とは同時に開かない（ずかんを開くと話の板は閉じる）。行事の時期の別カード・取りのがし・期限は作らない。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local LandmarkBook = require(Shared.LandmarkBook)
local ZukanCards = require(Shared.ZukanCards)

local ClientState = require(script.Parent.ClientState)
local UI = require(script.Parent.UI)
local Intl = require(script.Parent.Intl)
local SideMenu = require(script.Parent.SideMenu)

local Z = Config.ZUKAN
local T = Z and Z.TEXT or {}
local player = Players.LocalPlayer

local Zukan = {}

local taken = {} -- [id] = true（この回の遊びのあいだだけ）
local seen = {} -- [id] = true（話を見た名所。この回の遊びのあいだだけ）
local seenCount = 0
local count = 0
local openButton = nil
local panel, grid, back, backTitle, backKid, backBody, backGo, backEn, flipBtn, toast
local panelScale
local shownCard = nil -- いま大きく出しているカード（LandmarkBook の Card）
local shownSide = "front" -- "front" = 表（ひとこと）・"back" = 裏（歴史と行き方）
local PANEL_W, PANEL_H = 340, 240
local CELL_W, CELL_H = 98, 60
local toastToken = 0
local onOpenHooks = {} -- ずかんを開くときに呼ぶ（名所の話の板を閉じる）

local function enabled()
	return Z ~= nil and Z.ENABLED == true
end

local function listed(id)
	for _, x in ipairs(Z.IDS) do
		if x == id then
			return true
		end
	end
	return false
end

local function fighting()
	return player:GetAttribute("FightReady") == true or player:GetAttribute("StreetReady") == true
end

local function refreshButton()
	if openButton then
		SideMenu.setWanted(openButton, (count > 0 or seenCount > 0) and ClientState.mode == "lobby" and not fighting())
	end
end

-- この名所で「パシャ」を出すか（表にあって、この回でまだ取っていない）
function Zukan.canTake(id)
	return enabled() and typeof(id) == "string" and listed(id) and not taken[id] and LandmarkBook.get(id) ~= nil
end

local function showToast()
	if not toast then
		toast = UI.label(UI.gui, "", UDim2.fromOffset(260, 44), UDim2.new(0.5, 0, 0, UI.bandY()), {
			anchor = Vector2.new(0.5, 0),
			color = Color3.fromRGB(255, 214, 90),
			maxSize = 30,
		})
		toast.Name = "ZukanToast"
		local stroke = Instance.new("UIStroke")
		stroke.Color = UI.colors.ink
		stroke.Thickness = 2
		stroke.Parent = toast
	end
	toast.Text = T.got
	UI.placeBanner(toast) -- HUD-CLEAR-001: 上の帯のすぐ下（前は画面の高さの 0.3）
	toast.Visible = true
	toastToken += 1
	local my = toastToken
	task.delay(1.5, function()
		if my == toastToken and toast then
			toast.Visible = false
		end
	end)
end

-- 名所の話の板が出た（LandmarkTalk から）。ずかんの名所なら覚えて、「ずかん」ボタンを出す
function Zukan.seen(id)
	if enabled() and typeof(id) == "string" and listed(id) and not seen[id] then
		seen[id] = true
		seenCount += 1
		refreshButton()
	end
end

local fillGrid -- 下で決める

-- 「パシャ」: 取って、板（flashTarget）を白く光らせる
function Zukan.take(id, flashTarget)
	if not Zukan.canTake(id) then
		return
	end
	taken[id] = true
	count += 1
	-- 「光の演出：OFF」（光に弱い子のための設定）では白い光は出さず、記録と字の合図だけ（Codex PR #247 P2）
	if ClientState.lightFx and typeof(flashTarget) == "Instance" and flashTarget:IsA("GuiObject") then
		local flash = Instance.new("Frame")
		flash.Name = "ZukanFlash"
		flash.BackgroundColor3 = Color3.new(1, 1, 1)
		flash.BackgroundTransparency = 0
		flash.BorderSizePixel = 0
		flash.Size = UDim2.fromScale(1, 1)
		flash.ZIndex = 50
		flash.Parent = flashTarget
		local tween = TweenService:Create(flash, TweenInfo.new(0.35), { BackgroundTransparency = 1 })
		tween.Completed:Connect(function()
			flash:Destroy()
		end)
		tween:Play()
	end
	showToast()
	refreshButton()
end

local function closePanel()
	if panel then
		panel.Visible = false
	end
	if back then
		back.Visible = false
	end
end

-- 取ったカードを大きく出す。side = "front"（表: 名前とひとこと）か "back"（裏: 歴史・行き方・英語）
local function showCard(card, side)
	shownCard = card
	shownSide = side
	local face = ZukanCards.get(card.id)
	backTitle.Text = card.name
	local front = side == "front"
	backKid.Visible = front
	backKid.Text = front and (face and face.kid or card.name) or ""
	backBody.Visible = not front
	backBody.Text = (face and face.hist) or card.story
	local hasGo = face ~= nil and type(face.go) == "string"
	backGo.Visible = not front and hasGo
	backGo.Text = hasGo and (T.go .. face.go) or ""
	local showEn = not front and Intl.on() and type(card.en) == "string"
	backEn.Text = showEn and card.en or ""
	backEn.Visible = showEn
	flipBtn.Text = front and T.flip or T.front
	back.Visible = true
end

-- 画面の大きさに合わせる（LandmarkTalk と同じ考え方。短い辺 400 の画面で 1 倍）
local function place()
	if not panelScale then
		return
	end
	local camera = workspace.CurrentCamera
	local view = camera and camera.ViewportSize or Vector2.new(800, 600)
	local k = math.clamp(math.min(view.X, view.Y) / 400, 1, 2.2)
	-- 画面からはみ出さない（細いスマホの横向き 568×320 など。上下左右に 12 ずつあける）
	k = math.min(k, (view.X - 24) / PANEL_W, (view.Y - 24) / PANEL_H)
	-- HUD-CLEAR-001: 画面の左がわに置き、横幅の 45% までにする（まん中の自分のキャラが見えるように。前は画面のまん中）
	--   横向きのスマホは 34% まで（45% だと板の右はしが自分のキャラの左かたにかかった。PR #255 の Studio 確認）
	local phone = UI.phone()
	k = math.min(k, view.X * (phone and 0.34 or 0.45) / PANEL_W)
	k = math.max(k, 0.7)
	panelScale.Scale = k
	panel.Position = UDim2.new(0, 12, 0.5, 0)
	UI.scaleText(panel, k)
end

local function build()
	panel = UI.frame(UI.gui, UDim2.fromOffset(PANEL_W, PANEL_H), UDim2.new(0, 12, 0.5, 0), Color3.fromRGB(255, 250, 240), {
		anchor = Vector2.new(0, 0.5),
		radius = 12,
		transparency = 0.05,
	})
	panel.Name = "Zukan"
	panel.Visible = false
	panel.ZIndex = 30
	local title = UI.label(panel, T.title, UDim2.new(1, -50, 0, 24), UDim2.new(0, 12, 0, 6), { color = Color3.fromRGB(200, 120, 20), maxSize = 20 })
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 31
	local close = UI.button(panel, T.close, UDim2.fromOffset(30, 26), UDim2.new(1, -36, 0, 6), UI.colors.blue, closePanel, { maxSize = 16, radius = 8 })
	close.ZIndex = 31
	grid = Instance.new("ScrollingFrame")
	grid.Name = "Cards"
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Position = UDim2.new(0, 10, 0, 38)
	grid.Size = UDim2.new(1, -20, 1, -46)
	grid.ScrollBarThickness = 4
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.CanvasSize = UDim2.new()
	grid.ZIndex = 31
	grid.Parent = panel
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(CELL_W, CELL_H)
	layout.CellPadding = UDim2.fromOffset(6, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	-- 大きく出したカード（表 = 名前とひとこと・裏 = 歴史と行き方）
	back = UI.frame(panel, UDim2.new(1, -20, 1, -46), UDim2.new(0, 10, 0, 38), Color3.fromRGB(255, 255, 255), { radius = 10 })
	back.Name = "Back"
	back.Visible = false
	back.ZIndex = 40
	backTitle = UI.label(back, "", UDim2.new(1, -80, 0, 22), UDim2.new(0, 10, 0, 6), { color = Color3.fromRGB(30, 40, 70), maxSize = 18 })
	backTitle.TextXAlignment = Enum.TextXAlignment.Left
	backTitle.ZIndex = 41
	local backBtn = UI.button(back, T.back, UDim2.fromOffset(60, 24), UDim2.new(1, -66, 0, 6), UI.colors.orange, function()
		back.Visible = false
		shownCard = nil
	end, { maxSize = 14, radius = 8 })
	backBtn.ZIndex = 41
	-- 表: 子ども向けのひとこと（大きな字でまん中）
	backKid = UI.label(back, "", UDim2.new(1, -30, 1, -76), UDim2.new(0, 15, 0, 34), { color = Color3.fromRGB(200, 120, 20), maxSize = 24 })
	backKid.ZIndex = 41
	-- 裏: 大人向けの歴史
	backBody = UI.label(back, "", UDim2.new(1, -20, 1, -96), UDim2.new(0, 10, 0, 32), { color = Color3.fromRGB(30, 40, 70), maxSize = 14 })
	backBody.TextXAlignment = Enum.TextXAlignment.Left
	backBody.TextYAlignment = Enum.TextYAlignment.Top
	backBody.ZIndex = 41
	-- 裏: 行き方
	backGo = UI.label(back, "", UDim2.new(1, -20, 0, 28), UDim2.new(0, 10, 1, -62), { color = Color3.fromRGB(40, 90, 170), maxSize = 12 })
	backGo.TextXAlignment = Enum.TextXAlignment.Left
	backGo.TextYAlignment = Enum.TextYAlignment.Top
	backGo.ZIndex = 41
	-- 裏: 短い英語（日本語でない人だけ）
	backEn = UI.label(back, "", UDim2.new(1, -120, 0, 24), UDim2.new(0, 10, 1, -30), { color = Color3.fromRGB(90, 100, 120), maxSize = 11 })
	backEn.TextXAlignment = Enum.TextXAlignment.Left
	backEn.TextYAlignment = Enum.TextYAlignment.Top
	backEn.ZIndex = 41
	flipBtn = UI.button(back, T.flip, UDim2.fromOffset(100, 26), UDim2.new(1, -106, 1, -32), Color3.fromRGB(200, 120, 20), function()
		if shownCard then
			showCard(shownCard, shownSide == "front" and "back" or "front")
		end
	end, { maxSize = 14, radius = 8 })
	flipBtn.ZIndex = 41
	panelScale = Instance.new("UIScale")
	panelScale.Parent = panel
	UI.onLayout(place)
end

function fillGrid()
	for _, child in ipairs(grid:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for i, id in ipairs(Z.IDS) do
		local card = LandmarkBook.get(id)
		if card then
			local have = taken[id] == true
			local canTake = not have and seen[id] == true -- 話は見たが、まだ「パシャ」していない
			local text = have and card.name or (canTake and (card.name .. "\n" .. T.pasha) or "？")
			local color = have and UI.colors.orange or (canTake and Color3.fromRGB(200, 120, 20) or Color3.fromRGB(150, 150, 160))
			local cell
			cell = UI.button(grid, text, UDim2.fromOffset(CELL_W, CELL_H), UDim2.new(), color, function()
				if taken[id] then
					showCard(card, "front")
				elseif seen[id] then
					Zukan.take(id, panel)
					fillGrid()
				end
			end, { maxSize = 16, radius = 10 })
			cell.LayoutOrder = i
			cell.ZIndex = 32
		end
	end
	place() -- 作り直したカードの字の大きさも画面に合わせる（UI.scaleText は元の値 × k なので何回呼んでもよい）
end

function Zukan.open()
	if not enabled() or ClientState.mode ~= "lobby" or fighting() then
		return
	end
	for _, fn in ipairs(onOpenHooks) do
		fn()
	end
	if not panel then
		build()
	end
	fillGrid()
	back.Visible = false
	shownCard = nil
	panel.Visible = true
	place()
end

-- 名所の話の板が、ずかんを開くときに閉じられるように
function Zukan.onOpen(fn)
	table.insert(onOpenHooks, fn)
end

function Zukan.isOpen()
	return panel ~= nil and panel.Visible
end

Zukan.close = closePanel

function Zukan.init()
	if not enabled() then
		return
	end
	openButton = SideMenu.add(T.button, 7, Color3.fromRGB(200, 120, 20), Zukan.open)
	SideMenu.setWanted(openButton, false)
	local function changed()
		if fighting() then
			closePanel()
		end
		refreshButton()
	end
	player:GetAttributeChangedSignal("FightReady"):Connect(changed)
	player:GetAttributeChangedSignal("StreetReady"):Connect(changed)
	ClientState.ModeChanged:Connect(function(mode)
		if mode ~= "lobby" then
			closePanel()
		end
		refreshButton()
	end)
	Remotes.Ui.OnClientEvent:Connect(function(event)
		if event == "lore_hide" then
			closePanel() -- サーバー: 試合（2 人以上）が始まった
		end
	end)
end

return Zukan
