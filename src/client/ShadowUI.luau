-- SHADOW STUDIO の画面。リングの開始パッドに近づくと「はじめる」。ジャブ → キック → ガードを 1 回ずつ。
-- 失敗演出はない。違うボタンを押しても「こっちだよ」と教えるだけ。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local CombatMotionConfig = require(Shared.CombatMotionConfig)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)
local CombatMotion = require(script.Parent.CombatMotion)

local player = Players.LocalPlayer

local ShadowUI = {}

local TECH = {
	jab = { label = "ジャブ", hint = "まえに パンチ！", color = UI.colors.red },
	kick = { label = "キック", hint = "まえに キック！", color = UI.colors.blue },
	guard = { label = "ガード", hint = "うでを あげて まもる！", color = UI.colors.green },
}
local ORDER = { "jab", "kick", "guard" }

local startButton, root, stepLabel, titleLabel, subLabel, buttons, resultPanel, unlockedLabel
local expected = nil
local readyAt = 0
local active = false
local token = 0

-- 技を出す（ボタン・キー・クリックの共通の入口）。自分のキャラを先に動かし、サーバーへは技の名前だけ送る
function ShadowUI.strike(key)
	if not active or os.clock() < readyAt then
		return -- おてほんのあいだは何もしない（自分だけ動いてサーバーは無視、にならないように）
	end
	CombatMotion.play(key)
	Remotes.ShadowStep:FireServer(key, key)
end

local function nearPad()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return false
	end
	local ring = Config.WORLD.SHADOW_RING
	local flat = Vector3.new(hrp.Position.X - ring.X, 0, hrp.Position.Z - ring.Z)
	return flat.Magnitude <= Config.SHADOW.START_RANGE_STUDS
end

local function highlight(technique)
	for key, button in pairs(buttons) do
		local stroke = button:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Thickness = (key == technique) and 8 or 2
			stroke.Color = (key == technique) and UI.colors.gold or UI.colors.white
		end
	end
end

local function build()
	startButton = UI.button(
		UI.gui,
		"シャドーボクシング はじめる",
		UDim2.fromOffset(340, 72),
		UDim2.new(0.5, 0, 1, -104),
		UI.colors.green,
		function()
			Remotes.RequestAction:FireServer("startShadow")
		end,
		{ anchor = Vector2.new(0.5, 1), maxSize = 28 }
	)
	startButton.Visible = false

	root = UI.frame(UI.gui, UDim2.fromScale(1, 1), nil, nil)
	root.Visible = false

	local top = UI.frame(
		root,
		UDim2.fromOffset(520, 150),
		UDim2.new(0.5, 0, 0, 12),
		UI.colors.dim,
		{ anchor = Vector2.new(0.5, 0), radius = 14, transparency = 0.2 }
	)
	stepLabel = UI.label(top, "", UDim2.new(1, -20, 0, 34), UDim2.fromOffset(10, 6), { color = UI.colors.gold, maxSize = 26 })
	titleLabel = UI.label(top, "", UDim2.new(1, -20, 0, 60), UDim2.fromOffset(10, 40), { color = UI.colors.white, maxSize = 52 })
	subLabel = UI.label(top, "", UDim2.new(1, -20, 0, 36), UDim2.fromOffset(10, 104), { color = UI.colors.white, maxSize = 26 })

	buttons = {}
	local touch = UserInputService.TouchEnabled
	-- スマホ・タブレットは、標準の移動スティック・ジャンプと重ならないよう画面の中央寄りに小さめに置く
	local buttonSize = touch and UDim2.fromOffset(132, 72) or UDim2.fromOffset(190, 84)
	local row = UI.frame(
		root,
		touch and UDim2.fromOffset(420, 72) or UDim2.fromOffset(600, 84),
		touch and UDim2.fromScale(0.5, 0.66) or UDim2.new(0.5, 0, 1, -20),
		nil,
		{ anchor = touch and Vector2.new(0.5, 0.5) or Vector2.new(0.5, 1) }
	)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 10)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = row
	for _, key in ipairs(ORDER) do
		local t = TECH[key]
		-- キーボードがあるときはキー表示（Z・X・C）。左クリックはジャブ
		local keyHint = UserInputService.KeyboardEnabled and ("（" .. CombatMotionConfig.KEYS[key].Name .. "）") or ""
		buttons[key] = UI.button(row, t.label .. keyHint, buttonSize, nil, t.color, function()
			ShadowUI.strike(key)
		end, { maxSize = 34 })
	end
	row.Visible = touch or Config.INPUT.ALLOW_FALLBACK_STRIKE_BUTTONS -- スマホは画面のボタンがパッドの代わり

	resultPanel = UI.frame(
		UI.gui,
		UDim2.fromOffset(560, 250),
		UDim2.fromScale(0.5, 0.5),
		UI.colors.panel,
		{ anchor = Vector2.new(0.5, 0.5), radius = 16 }
	)
	UI.stroke(resultPanel, UI.colors.gold, 5)
	resultPanel.Visible = false
	UI.label(resultPanel, "かっこいい！", UDim2.new(1, -20, 0, 56), UDim2.fromOffset(10, 10), { maxSize = 44 })
	UI.label(resultPanel, "つぎは パワーバッグへ いこう！", UDim2.new(1, -20, 0, 40), UDim2.fromOffset(10, 70), { maxSize = 28 })
	unlockedLabel = UI.label(resultPanel, "", UDim2.new(1, -20, 0, 34), UDim2.fromOffset(10, 112), { maxSize = 22, color = UI.colors.green })
	UI.button(resultPanel, "パワーバッグへ", UDim2.fromOffset(170, 70), UDim2.new(0, 14, 1, -88), UI.colors.red, function()
		resultPanel.Visible = false
		Remotes.RequestAction:FireServer("goBag")
	end, { maxSize = 26 })
	UI.button(resultPanel, "もういちど", UDim2.fromOffset(170, 70), UDim2.new(0.5, -85, 1, -88), UI.colors.orange, function()
		resultPanel.Visible = false
		Remotes.RequestAction:FireServer("startShadow")
	end, { maxSize = 28 })
	UI.button(resultPanel, "ロビーへ", UDim2.fromOffset(170, 70), UDim2.new(1, -184, 1, -88), UI.colors.blue, function()
		resultPanel.Visible = false
		Remotes.RequestAction:FireServer("toLobby")
	end, { maxSize = 28 })

	-- 結果パネルを開いたまま別の体験（入場・バッグ・ロッカー）に入ったら、パネルを閉じる
	ClientState.ModeChanged:Connect(function(mode)
		if mode ~= "lobby" then
			resultPanel.Visible = false
		end
	end)

	RunService.RenderStepped:Connect(function()
		-- 開始パッドの近く（ロビーのとき）だけ「はじめる」を出す
		startButton.Visible = ClientState.mode == "lobby" and nearPad() and not resultPanel.Visible
		if active then
			local waiting = os.clock() < readyAt
			for _, button in pairs(buttons) do
				button.BackgroundTransparency = waiting and 0.6 or 0
			end
		end
	end)
end

local handlers = {}

function handlers.start()
	active = true
	resultPanel.Visible = false
	ClientState.setMode("shadow")
	root.Visible = true
	titleLabel.Text = "はじめるよ！"
	subLabel.Text = "おてほんを みてね"
	stepLabel.Text = ""
	highlight(nil)
end

function handlers.step(data)
	expected = data.technique
	readyAt = os.clock() + (data.readyIn or 0)
	local t = TECH[expected]
	stepLabel.Text = "ステップ " .. data.index .. " / " .. data.total
	titleLabel.Text = t.label .. "！"
	subLabel.Text = "おてほん： " .. t.hint
	highlight(nil)
	token += 1
	local my = token
	task.delay(data.readyIn or 0, function()
		if token == my and active then
			subLabel.Text = "おなじように「" .. t.label .. "」を おしてね"
			highlight(expected)
		end
	end)
end

function handlers.hint(data)
	local t = TECH[data.technique]
	if t then
		subLabel.Text = "こっちだよ！「" .. t.label .. "」"
		highlight(data.technique)
	end
end

function handlers.stepDone()
	titleLabel.Text = "いいね！"
	subLabel.Text = ""
	highlight(nil)
end

function handlers.complete(data)
	active = false
	root.Visible = false
	ClientState.setMode("lobby")
	unlockedLabel.Text = (#data.unlocked > 0) and ("あたらしい そうび： " .. table.concat(data.unlocked, "、")) or ""
	resultPanel.Visible = true
end

function handlers.closed()
	active = false
	if root then
		root.Visible = false
		resultPanel.Visible = false
	end
	ClientState.setMode("lobby")
end

function ShadowUI.init()
	build()
	-- キー（Z・X・C）と左クリックでも技を出せる（P1-MOTION-001）
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		for key, code in pairs(CombatMotionConfig.KEYS) do
			if input.KeyCode == code and TECH[key] then
				ShadowUI.strike(key)
			end
		end
	end)
	CombatMotion.bindClick(function()
		ShadowUI.strike("jab")
	end)
	Remotes.ShadowEvent.OnClientEvent:Connect(function(event, data)
		local handler = handlers[event]
		if handler then
			handler(data or {})
		end
	end)
end

return ShadowUI
