-- ミニゲーム（POWER BAG 型）の画面。タイミングゲージの表示と入力だけ。点・判定はサーバーが決める。
-- 色だけに頼らない: 判定には記号と文字、技には文字と色の両方を使う。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)

local BagUI = {}

local TECH = {
	punch = { label = "パンチ", color = UI.colors.red },
	kick = { label = "キック", color = UI.colors.blue },
}

local GRADE = {
	perfect = { text = "◎ パーフェクト！", color = UI.colors.gold },
	great = { text = "○ ナイス！", color = UI.colors.green },
	good = { text = "△ グッド！", color = Color3.fromRGB(120, 190, 255) },
	miss = { text = "× おしい！", color = Color3.fromRGB(200, 200, 210) },
}

local root, scoreLabel, timerLabel, comboLabel, targetLabel, popup, countdown, gauge, marker
local punchButton, kickButton, resultPanel, resultLines, resultButtons
local state = nil -- { t0, endT, period, target } 進行中だけ
local loopConnection
local lastPress = 0
local popupToken = 0

local function setTarget(target)
	state.target = target
	local t = TECH[target]
	targetLabel.Text = "▶ いまは「" .. t.label .. "」！"
	targetLabel.BackgroundColor3 = t.color
	for key, button in pairs({ punch = punchButton, kick = kickButton }) do
		local stroke = button:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Thickness = (key == target) and 8 or 2
			stroke.Color = (key == target) and UI.colors.gold or UI.colors.white
		end
	end
end

local function showPopup(text, color)
	popupToken += 1
	local my = popupToken
	popup.Text = text
	popup.TextColor3 = color
	popup.Visible = true
	task.delay(0.8, function()
		if popupToken == my then
			popup.Visible = false
		end
	end)
end

local function press(technique)
	if not state or Workspace:GetServerTimeNow() < state.t0 then
		return
	end
	if os.clock() - lastPress < Config.HIT_MIN_INTERVAL then
		return
	end
	lastPress = os.clock()
	Remotes.BagHit:FireServer(technique)
end

local function build()
	root = UI.frame(UI.gui, UDim2.fromScale(1, 1), nil, nil)
	root.Visible = false

	local top = UI.frame(
		root,
		UDim2.fromOffset(600, 56),
		UDim2.new(0.5, 0, 0, 12),
		UI.colors.dim,
		{ anchor = Vector2.new(0.5, 0), radius = 12, transparency = 0.25 }
	)
	scoreLabel = UI.label(top, "", UDim2.new(0.4, 0, 1, 0), UDim2.new(), { color = UI.colors.white, maxSize = 30 })
	timerLabel = UI.label(top, "", UDim2.new(0.3, 0, 1, 0), UDim2.fromScale(0.4, 0), { color = UI.colors.gold, maxSize = 30 })
	comboLabel = UI.label(top, "", UDim2.new(0.3, 0, 1, 0), UDim2.fromScale(0.7, 0), { color = UI.colors.white, maxSize = 30 })

	targetLabel = UI.label(
		root,
		"",
		UDim2.fromOffset(380, 48),
		UDim2.new(0.5, 0, 0, 76),
		{ anchor = Vector2.new(0.5, 0), color = UI.colors.white, maxSize = 30 }
	)
	targetLabel.BackgroundTransparency = 0
	UI.round(targetLabel, 12)

	popup = UI.label(
		root,
		"",
		UDim2.fromOffset(420, 60),
		UDim2.new(0.5, 0, 0.5, -20),
		{ anchor = Vector2.new(0.5, 0.5), maxSize = 44 }
	)
	popup.Visible = false
	local popupStroke = Instance.new("UIStroke")
	popupStroke.Thickness = 3
	popupStroke.Color = UI.colors.dim
	popupStroke.Parent = popup

	countdown = UI.label(
		root,
		"",
		UDim2.fromOffset(240, 140),
		UDim2.fromScale(0.5, 0.45),
		{ anchor = Vector2.new(0.5, 0.5), color = UI.colors.gold, maxSize = 120 }
	)
	local countStroke = Instance.new("UIStroke")
	countStroke.Thickness = 4
	countStroke.Color = UI.colors.dim
	countStroke.Parent = countdown

	-- ゲージ
	gauge = UI.frame(
		root,
		UDim2.fromOffset(560, 44),
		UDim2.new(0.5, 0, 1, -118),
		Color3.fromRGB(60, 65, 90),
		{ anchor = Vector2.new(0.5, 1), radius = 10 }
	)
	local zones = {
		{ width = Config.ZONES.good, color = Color3.fromRGB(120, 190, 255) },
		{ width = Config.ZONES.great, color = Color3.fromRGB(110, 230, 120) },
		{ width = Config.ZONES.perfect, color = Color3.fromRGB(255, 220, 60) },
	}
	for _, z in ipairs(zones) do
		UI.frame(
			gauge,
			UDim2.fromScale(z.width * 2, 1),
			UDim2.fromScale(0.5, 0.5),
			z.color,
			{ anchor = Vector2.new(0.5, 0.5) }
		)
	end
	UI.label(gauge, "★", UDim2.fromScale(0.2, 1), UDim2.fromScale(0.4, 0), { maxSize = 28 })
	marker = UI.frame(
		gauge,
		UDim2.new(0, 10, 1.5, 0),
		UDim2.fromScale(0, 0.5),
		UI.colors.white,
		{ anchor = Vector2.new(0.5, 0.5), radius = 4 }
	)
	UI.stroke(marker, UI.colors.dim, 2)

	punchButton = UI.button(
		root,
		"パンチ",
		UDim2.fromOffset(190, 84),
		UDim2.new(0.5, -8, 1, -20),
		TECH.punch.color,
		function()
			press("punch")
		end,
		{ anchor = Vector2.new(1, 1), maxSize = 36 }
	)
	kickButton = UI.button(
		root,
		"キック",
		UDim2.fromOffset(190, 84),
		UDim2.new(0.5, 8, 1, -20),
		TECH.kick.color,
		function()
			press("kick")
		end,
		{ anchor = Vector2.new(0, 1), maxSize = 36 }
	)
	if UserInputService.KeyboardEnabled then
		punchButton.Text = "パンチ（Q）"
		kickButton.Text = "キック（E）"
	end

	-- 結果（もういちど／ロビーへ／ロッカーへ は同じ大きさ・FR-2.5）
	resultPanel = UI.frame(
		root,
		UDim2.fromOffset(560, 380),
		UDim2.fromScale(0.5, 0.5),
		UI.colors.panel,
		{ anchor = Vector2.new(0.5, 0.5), radius = 16 }
	)
	UI.stroke(resultPanel, UI.colors.gold, 5)
	resultPanel.Visible = false
	resultLines = {
		UI.label(resultPanel, "", UDim2.new(1, -20, 0, 50), UDim2.fromOffset(10, 10), { maxSize = 38 }),
		UI.label(resultPanel, "", UDim2.new(1, -20, 0, 70), UDim2.fromOffset(10, 62), { maxSize = 60, color = UI.colors.orange }),
		UI.label(resultPanel, "", UDim2.new(1, -20, 0, 40), UDim2.fromOffset(10, 136), { maxSize = 28 }),
		UI.label(resultPanel, "", UDim2.new(1, -20, 0, 50), UDim2.fromOffset(10, 180), { maxSize = 26, color = UI.colors.green }),
	}
	resultButtons = {
		UI.button(resultPanel, "もういちど", UDim2.fromOffset(170, 70), UDim2.new(0, 14, 1, -90), UI.colors.orange, function()
			resultPanel.Visible = false
			Remotes.RequestAction:FireServer("retryBag")
		end, { maxSize = 28 }),
		UI.button(resultPanel, "ロビーへ", UDim2.fromOffset(170, 70), UDim2.new(0.5, -85, 1, -90), UI.colors.blue, function()
			Remotes.RequestAction:FireServer("toLobby")
		end, { maxSize = 28 }),
		UI.button(resultPanel, "ロッカーへ", UDim2.fromOffset(170, 70), UDim2.new(1, -184, 1, -90), UI.colors.green, function()
			Remotes.RequestAction:FireServer("toLobby")
			task.spawn(function()
				-- ロビーに戻ったのを待ってから、ロッカールームを開く
				local untilT = os.clock() + 3
				while ClientState.mode ~= "lobby" and os.clock() < untilT do
					task.wait(0.1)
				end
				if ClientState.mode == "lobby" and BagUI.onOpenLocker then
					BagUI.onOpenLocker()
				end
			end)
		end, { maxSize = 28 }),
	}

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or ClientState.mode ~= "bag" then
			return
		end
		if input.KeyCode == Enum.KeyCode.Q then
			press("punch")
		elseif input.KeyCode == Enum.KeyCode.E then
			press("kick")
		end
	end)
end

local function stopLoop()
	if loopConnection then
		loopConnection:Disconnect()
		loopConnection = nil
	end
end

local function startLoop()
	stopLoop()
	loopConnection = RunService.RenderStepped:Connect(function()
		if not state then
			return
		end
		local now = Workspace:GetServerTimeNow()
		if now < state.t0 then
			countdown.Text = tostring(math.max(1, math.ceil(state.t0 - now)))
			countdown.Visible = true
			timerLabel.Text = ""
			marker.Position = UDim2.fromScale(0.5, 0.5)
			return
		end
		if not state.started then
			state.started = true
			countdown.Text = "スタート！"
			countdown.Visible = true
			local my = state
			task.delay(0.6, function()
				if state == my then
					countdown.Visible = false
				end
			end)
		end
		local left = math.max(0, math.ceil(state.endT - now))
		timerLabel.Text = "のこり " .. left .. " びょう"
		marker.Position = UDim2.fromScale(Config.gaugePos(now - state.t0, state.period), 0.5)
	end)
end

local handlers = {}

function handlers.ready(data)
	if not root then
		build()
	end
	ClientState.setMode("bag")
	root.Visible = true
	resultPanel.Visible = false
	popup.Visible = false
	state = { t0 = data.t0, endT = data.endT, period = data.period, target = data.target }
	scoreLabel.Text = "とくてん 0"
	comboLabel.Text = ""
	timerLabel.Text = ""
	setTarget(data.target)
	countdown.Visible = true
	startLoop()
end

function handlers.result(data)
	if not state then
		return
	end
	local g = GRADE[data.grade] or GRADE.miss
	local text = g.text
	if data.points > 0 then
		text = text .. " +" .. data.points
	end
	showPopup(text, g.color)
	scoreLabel.Text = "とくてん " .. data.score
	comboLabel.Text = (data.combo >= 2) and ("コンボ " .. data.combo) or ""
	setTarget(data.target)
end

function handlers.wrong(data)
	if not state then
		return
	end
	showPopup("わざが ちがうよ！", Color3.fromRGB(255, 160, 80))
	setTarget(data.target)
end

local function lines(...)
	for i, text in ipairs({ ... }) do
		resultLines[i].Text = text
	end
	for i = select("#", ...) + 1, #resultLines do
		resultLines[i].Text = ""
	end
end

handlers["end"] = function(data)
	if not state then
		return
	end
	state = nil
	stopLoop()
	countdown.Visible = false
	popup.Visible = false
	timerLabel.Text = "おしまい！"
	local head = data.cleared and "クリア！ おめでとう！" or "おつかれさま！"
	local second = tostring(data.score) .. " てん"
	local third = data.newBest and "じこベスト こうしん！" or ("じこベスト " .. data.best .. " てん")
	local fourth = ""
	if #data.unlocked > 0 then
		fourth = "あたらしい そうび： " .. table.concat(data.unlocked, "、")
	elseif not data.cleared then
		fourth = "あと " .. data.need .. " てんで クリア！"
	end
	lines(head, second, third, fourth)
	resultPanel.Visible = true
end

function handlers.closed()
	state = nil
	stopLoop()
	if root then
		root.Visible = false
	end
	ClientState.setMode("lobby")
end

function BagUI.init()
	Remotes.BagEvent.OnClientEvent:Connect(function(event, data)
		local handler = handlers[event]
		if handler then
			handler(data or {})
		end
	end)
end

return BagUI
