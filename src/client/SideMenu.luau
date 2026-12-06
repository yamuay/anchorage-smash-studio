-- P2-MOBILE-001: 右上の小さなボタン（遊び方・ロッカー・技・友だちをよぶ・ジョブ）の置き場。
-- パソコン・タブレット: 今までどおり、右上にたてにならべて、いつも出す。
-- スマホ: 「メニュー」ボタン 1 つにまとめる（押すと開く・どれかを押すと閉じる）。右下のジャンプと重ならず、景色が見える。
-- 「通報」はここに入れない（いつでも 1 回で押せる場所のまま・FR-4.3）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local UI = require(script.Parent.UI)

local SideMenu = {}

local WIDTH, HEIGHT, GAP, TOP, RIGHT = 92, 36, 6, 64, 10
local items = {} -- { button, row, wanted }（row は 2 から。1 は「通報」）
local menuButton = nil
local open = false
local listeners = {} -- ANCHOR-P-001: 置き方が変わったら知らせる（右上のアンカレP がスマホのメニューと重ならないように）

local function layout()
	local phone, wide = UI.phone()
	local any = false
	for _, item in ipairs(items) do
		any = any or item.wanted
	end
	if not phone or not any then
		open = false
	end
	menuButton.Visible = phone and any
	menuButton.Text = open and Config.MOBILE.TEXT.menu_close or Config.MOBILE.TEXT.menu
	for _, item in ipairs(items) do
		local col, row = 0, item.row - 1
		if wide then
			-- 横向きのスマホ: 「通報」「メニュー」の左に 3 列 × 2 段
			local slot = item.row - 2
			col, row = slot % 3 + 1, slot // 3
		elseif phone then
			row = item.row -- 細い画面: 「メニュー」の下にたてにならべる
		end
		item.button.Position = UDim2.new(1, -RIGHT - col * (WIDTH + GAP), 0, TOP + row * (HEIGHT + GAP))
		item.button.Visible = item.wanted and (not phone or open)
	end
	for _, fn in ipairs(listeners) do
		task.spawn(fn)
	end
end

-- ANCHOR-P-001: スマホでメニューを開いているか（開いた間は、右上のアンカレP をかくす）
function SideMenu.isOpen()
	return open
end

-- ANCHOR-P-001: 置き方が変わるたびに呼ぶ
function SideMenu.onChanged(fn)
	table.insert(listeners, fn)
end

-- ANCHOR-P-001: 右上の置き場の左はし（たて 1 列のとき）。アンカレP をこの左どなりに置く
SideMenu.WIDTH, SideMenu.GAP, SideMenu.TOP, SideMenu.RIGHT, SideMenu.HEIGHT = WIDTH, GAP, TOP, RIGHT, HEIGHT

local function makeButton(text, position, color, onClick)
	local button = UI.button(UI.gui, text, UDim2.fromOffset(WIDTH, HEIGHT), position, color, onClick, { anchor = Vector2.new(1, 0), maxSize = 18 })
	button.BackgroundTransparency = 0.2
	return button
end

-- ボタンを作って、置き場に入れる。row は、たてにならべるときの段（2〜6）
function SideMenu.add(text, row, color, onClick)
	if not menuButton then
		menuButton = makeButton(Config.MOBILE.TEXT.menu, UDim2.new(1, -RIGHT, 0, TOP + HEIGHT + GAP), UI.colors.ink, function()
			open = not open
			layout()
		end)
		menuButton.Name = "MenuButton"
		UI.onLayout(layout)
	end
	local button = makeButton(text, UDim2.new(), color, function()
		open = false
		layout()
		onClick()
	end)
	button.ZIndex = 5 -- スマホで開いたとき、お知らせの帯より手前
	table.insert(items, { button = button, row = row, wanted = true })
	layout()
	return button
end

local function find(button)
	for _, item in ipairs(items) do
		if item.button == button then
			return item
		end
	end
	return nil
end

-- 使える場面か（モンコンを着けている間などは false）。スマホでメニューを閉じても、この値は変わらない
function SideMenu.setWanted(button, wanted)
	local item = find(button)
	if item and item.wanted ~= wanted then
		item.wanted = wanted
		layout()
	end
end

function SideMenu.isWanted(button)
	local item = find(button)
	return item ~= nil and item.wanted
end

return SideMenu
