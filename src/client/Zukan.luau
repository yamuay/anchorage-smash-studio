-- P2-ZUKAN-001: 福岡ずかん（オーナー 2026-12-03「おすすめの案で進めてください」・提案 proposals-2026-12-03 の⑤。最初は 1 か所・その回だけ）。
-- クライアントだけ。新しい通信・保存なし。
--   ランドマークのコーチの話の板（TOWN-010・LandmarkTalk）に、表 Config.ZUKAN.IDS の名所だけ「パシャ」ボタンを出す。
--   押すと板が白く光って「ずかんに 1 まい！」（「光の演出：OFF」では光らず字だけ）。その回の遊びのあいだだけ覚える（出たら消える・数・順位・ごほうびなし）。
--   ずかんの名所の話を 1 回でも見たら、右上の置き場（スマホは「メニュー」の中）に「ずかん」。開くと名所のカードがならぶ（まだの所は「？」の影）。
--   話を見たのに「パシャ」を押さなかった名所は、ずかんの中のカードの「パシャ」で取れる（話の板が時間で閉じても取りのがさない。Codex PR #247 P2）。
--   カードを押すと裏返って、名所の話（LandmarkBook の story・日本語でない人には短い英語）。表は名前だけ。
-- 開けるのは、ふつうの画面（ロッカーではない）で、モンコン（ジム・街）を着けていないときだけ。着けた・試合が始まった・ロッカーを開いたら閉じる。
-- 名所の話の板とは同時に開かない（ずかんを開くと話の板は閉じる）。行事の時期の別カード・取りのがし・期限は作らない。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local LandmarkBook = require(Shared.LandmarkBook)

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
local panel, grid, back, backTitle, backBody, backEn, toast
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
		toast = UI.label(UI.gui, "", UDim2.fromOffset(260, 44), UDim2.new(0.5, 0, 0.3, 0), {
			anchor = Vector2.new(0.5, 0.5),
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

local function showBack(card)
	backTitle.Text = card.name
	backBody.Text = card.story
	local showEn = Intl.on() and type(card.en) == "string"
	backEn.Text = showEn and card.en or ""
	backEn.Visible = showEn
	back.Visible = true
end

local function build()
	panel = UI.frame(UI.gui, UDim2.fromOffset(320, 210), UDim2.new(0.5, 0, 0.5, 0), Color3.fromRGB(255, 250, 240), {
		anchor = Vector2.new(0.5, 0.5),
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
	layout.CellSize = UDim2.fromOffset(92, 72)
	layout.CellPadding = UDim2.fromOffset(6, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	-- 裏（名所の話）
	back = UI.frame(panel, UDim2.new(1, -20, 1, -46), UDim2.new(0, 10, 0, 38), Color3.fromRGB(255, 255, 255), { radius = 10 })
	back.Name = "Back"
	back.Visible = false
	back.ZIndex = 40
	backTitle = UI.label(back, "", UDim2.new(1, -80, 0, 22), UDim2.new(0, 10, 0, 6), { color = Color3.fromRGB(30, 40, 70), maxSize = 18 })
	backTitle.TextXAlignment = Enum.TextXAlignment.Left
	backTitle.ZIndex = 41
	local backBtn = UI.button(back, T.back, UDim2.fromOffset(60, 24), UDim2.new(1, -66, 0, 6), UI.colors.orange, function()
		back.Visible = false
	end, { maxSize = 14, radius = 8 })
	backBtn.ZIndex = 41
	backBody = UI.label(back, "", UDim2.new(1, -20, 1, -54), UDim2.new(0, 10, 0, 32), { color = Color3.fromRGB(30, 40, 70), maxSize = 14 })
	backBody.TextXAlignment = Enum.TextXAlignment.Left
	backBody.TextYAlignment = Enum.TextYAlignment.Top
	backBody.ZIndex = 41
	backEn = UI.label(back, "", UDim2.new(1, -20, 0, 14), UDim2.new(0, 10, 1, -18), { color = Color3.fromRGB(90, 100, 120), maxSize = 11 })
	backEn.TextXAlignment = Enum.TextXAlignment.Left
	backEn.ZIndex = 41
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
			cell = UI.button(grid, text, UDim2.fromOffset(92, 72), UDim2.new(), color, function()
				if taken[id] then
					showBack(card)
				elseif seen[id] then
					Zukan.take(id, panel)
					fillGrid()
				end
			end, { maxSize = 16, radius = 10 })
			cell.LayoutOrder = i
			cell.ZIndex = 32
		end
	end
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
	panel.Visible = true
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
