-- POWER BAG の画面（SandbagGame.cs パリティ）。バッグに近づくと UI が出て、パンチ／キックでためる。
-- 点・時間・クールダウンの真実はサーバー。ここは表示と入力だけ。ランキングは出さない（自分のスコアだけ）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local CombatMotionConfig = require(Shared.CombatMotionConfig)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)
local CombatMotion = require(script.Parent.CombatMotion)

local player = Players.LocalPlayer
local BAG = Config.BAG
local TOUCH = UserInputService.TouchEnabled

local BagUI = {}

local TECH = {
	punch = { label = "パンチ", color = UI.colors.red, points = BAG.PUNCH_POINTS },
	kick = { label = "キック", color = UI.colors.blue, points = BAG.KICK_POINTS },
}

local root, scoreLabel, timerLabel, instruction, punchButton, kickButton, floatLabel
local resultPanel, resultLines
local session = nil -- { endT } 進行中だけ
local score = 0
local lastPress = -math.huge
local floatToken = 0
local resultOpen = false

local function isNear()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return false
	end
	local d = hrp.Position - Config.WORLD.BAG_POS
	return Vector3.new(d.X, 0, d.Z).Magnitude <= BAG.PROXIMITY_STUDS -- 高さは見ない（水平距離）
end

local function showFloat(text, color)
	floatToken += 1
	local my = floatToken
	floatLabel.Text = text
	floatLabel.TextColor3 = color
	floatLabel.Visible = true
	task.delay(0.8, function()
		if floatToken == my then
			floatLabel.Visible = false
		end
	end)
end

local function press(technique)
	if resultOpen or not isNear() then
		return
	end
	if ClientState.mode ~= "lobby" and ClientState.mode ~= "bag" then
		return
	end
	local now = os.clock()
	if now - lastPress < BAG.COOLDOWN_SEC then
		return
	end
	lastPress = now
	CombatMotion.play(technique) -- 先に自分のキャラを動かす（サーバーの返事を待たない）。得点はサーバーが決める
	Remotes.BagHit:FireServer(technique, technique)
end

local function makeButton(technique, anchor, pos)
	local t = TECH[technique]
	return UI.button(
		root,
		t.label .. "（+" .. t.points .. "）",
		UDim2.fromOffset(200, 84),
		pos,
		t.color,
		function()
			press(technique)
		end,
		{ anchor = anchor, maxSize = 34 }
	)
end

local function build()
	root = UI.frame(UI.gui, UDim2.fromScale(1, 1), nil, nil)
	root.Visible = false

	local top = UI.frame(
		root,
		UDim2.fromOffset(560, 56),
		UDim2.new(0.5, 0, 0, 12),
		UI.colors.dim,
		{ anchor = Vector2.new(0.5, 0), radius = 12, transparency = 0.25 }
	)
	scoreLabel = UI.label(top, "", UDim2.new(0.6, 0, 1, 0), UDim2.new(), { color = UI.colors.white, maxSize = 30 })
	timerLabel = UI.label(top, "", UDim2.new(0.4, 0, 1, 0), UDim2.fromScale(0.6, 0), { color = UI.colors.gold, maxSize = 26 })

	instruction = UI.label(
		root,
		"サンドバッグを こうげきしよう！",
		UDim2.fromOffset(480, 44),
		UDim2.new(0.5, 0, 0, 78),
		{ anchor = Vector2.new(0.5, 0), color = UI.colors.gold, maxSize = 28 }
	)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Parent = instruction

	floatLabel = UI.label(
		root,
		"",
		UDim2.fromOffset(420, 70),
		UDim2.new(0.5, 0, 0.4, 0),
		{ anchor = Vector2.new(0.5, 0.5), maxSize = 52 }
	)
	floatLabel.Visible = false
	local fs = Instance.new("UIStroke")
	fs.Thickness = 3
	fs.Color = Color3.new(1, 1, 1)
	fs.Parent = floatLabel

	punchButton = makeButton("punch", Vector2.new(1, 1), UDim2.new(0.5, -8, 1, -20))
	kickButton = makeButton("kick", Vector2.new(0, 1), UDim2.new(0.5, 8, 1, -20))
	local showButtons = TOUCH or Config.INPUT.ALLOW_FALLBACK_STRIKE_BUTTONS -- スマホは画面のボタンがパッドの代わり
	punchButton.Visible, kickButton.Visible = showButtons, showButtons
	if UserInputService.KeyboardEnabled then
		punchButton.Text = "パンチ（Q）+" .. BAG.PUNCH_POINTS
		kickButton.Text = "キック（E）+" .. BAG.KICK_POINTS
	end

	-- 結果（もういちど／シャドーへ／ロビーへ は同じ大きさ・FR-2B.5）
	resultPanel = UI.frame(
		UI.gui,
		UDim2.fromOffset(560, 360),
		UDim2.fromScale(0.5, 0.5),
		UI.colors.panel,
		{ anchor = Vector2.new(0.5, 0.5), radius = 16 }
	)
	UI.stroke(resultPanel, UI.colors.gold, 5)
	resultPanel.Visible = false
	resultLines = {
		UI.label(resultPanel, "", UDim2.new(1, -20, 0, 50), UDim2.fromOffset(10, 10), { maxSize = 38 }),
		UI.label(resultPanel, "", UDim2.new(1, -20, 0, 70), UDim2.fromOffset(10, 62), { maxSize = 60, color = UI.colors.orange }),
		UI.label(resultPanel, "", UDim2.new(1, -20, 0, 38), UDim2.fromOffset(10, 136), { maxSize = 26 }),
		UI.label(resultPanel, "", UDim2.new(1, -20, 0, 50), UDim2.fromOffset(10, 176), { maxSize = 26, color = UI.colors.green }),
	}
	local function closeResult()
		resultOpen = false
		resultPanel.Visible = false
	end
	UI.button(resultPanel, "もういちど", UDim2.fromOffset(170, 70), UDim2.new(0, 14, 1, -88), UI.colors.orange, function()
		closeResult() -- バッグの前でそのまま、つぎのこうげきから 60 びょうが はじまる
	end, { maxSize = 28 })
	UI.button(resultPanel, "シャドーへ", UDim2.fromOffset(170, 70), UDim2.new(0.5, -85, 1, -88), UI.colors.green, function()
		closeResult()
		Remotes.RequestAction:FireServer("goShadow")
	end, { maxSize = 28 })
	UI.button(resultPanel, "ロビーへ", UDim2.fromOffset(170, 70), UDim2.new(1, -184, 1, -88), UI.colors.blue, function()
		closeResult()
		Remotes.RequestAction:FireServer("toLobby")
	end, { maxSize = 28 })

	-- 結果パネルを開いたまま別の体験（入場・シャドー・ロッカー）に入ったら、パネルを閉じる
	ClientState.ModeChanged:Connect(function(mode)
		if mode ~= "lobby" and mode ~= "bag" then
			closeResult()
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Q or input.KeyCode == CombatMotionConfig.KEYS.jab then
			press("punch")
		elseif input.KeyCode == Enum.KeyCode.E or input.KeyCode == CombatMotionConfig.KEYS.kick then
			press("kick")
		end
	end)
	CombatMotion.bindClick(function()
		press("punch") -- 左クリック
	end)

	RunService.RenderStepped:Connect(function()
		local mode = ClientState.mode
		local active = (mode == "lobby" or mode == "bag") and not resultOpen and (session ~= nil or isNear())
		root.Visible = active
		if not active then
			return
		end
		if TOUCH then
			-- スマホ・タブレット: 標準の移動スティック（左下）・ジャンプ（右下）と重ならないよう、
			-- 画面の中央寄り・やや下に、少し小さめに置く。下の HUD の列より上
			punchButton.Size = UDim2.fromOffset(140, 72)
			kickButton.Size = UDim2.fromOffset(140, 72)
			punchButton.AnchorPoint = Vector2.new(0.5, 0.5)
			kickButton.AnchorPoint = Vector2.new(0.5, 0.5)
			punchButton.Position = UDim2.new(0.5, -78, 0.66, 0)
			kickButton.Position = UDim2.new(0.5, 78, 0.66, 0)
		else
			-- PC: ロビーのボタンの上に出す。セッション中は下の列が消えるので、下へ寄せる
			local bottom = (mode == "bag") and -20 or -104
			punchButton.Position = UDim2.new(0.5, -8, 1, bottom)
			kickButton.Position = UDim2.new(0.5, 8, 1, bottom)
		end
		-- クールダウン中はボタンをうすくする（Cluster と同じ）
		local ready = (os.clock() - lastPress) >= BAG.COOLDOWN_SEC and isNear()
		punchButton.BackgroundTransparency = ready and 0 or 0.6
		kickButton.BackgroundTransparency = ready and 0 or 0.6
		scoreLabel.Text = "きょうのスコア: " .. score
		if session then
			local left = math.max(0, math.ceil(session.endT - Workspace:GetServerTimeNow()))
			timerLabel.Text = "のこり " .. left .. " びょう"
			instruction.Visible = false
		else
			timerLabel.Text = BAG.SESSION_SECONDS .. "びょう チャレンジ"
			instruction.Visible = true
		end
	end)
end

local handlers = {}

function handlers.session(data)
	session = { endT = data.endT }
	score = 0
	ClientState.setMode("bag")
end

function handlers.hit(data)
	local t = TECH[data.technique]
	if not t then
		return
	end
	score = data.score
	showFloat(t.label .. "！ +" .. data.points, t.color)
end

local function lines(...)
	local texts = { ... }
	for i = 1, #resultLines do
		resultLines[i].Text = texts[i] or ""
	end
end

handlers["end"] = function(data)
	session = nil
	score = data.score
	resultOpen = true
	root.Visible = false
	local third = data.newBest and "いまの ベスト こうしん！" or ("いまの ベスト： " .. data.best .. " てん")
	local fourth = ""
	if #data.unlocked > 0 then
		fourth = "あたらしい そうび： " .. table.concat(data.unlocked, "、")
	elseif not data.cleared then
		fourth = "あと " .. data.need .. " てんで クリア！"
	else
		fourth = "クリア！ すごい！"
	end
	lines("おつかれ！", tostring(data.score) .. " てん", third, fourth)
	resultPanel.Visible = true
	ClientState.setMode("lobby")
end

function handlers.closed()
	session = nil
	resultOpen = false
	if resultPanel then
		resultPanel.Visible = false
	end
	ClientState.setMode("lobby")
end

function BagUI.init()
	build()
	Remotes.BagEvent.OnClientEvent:Connect(function(event, data)
		local handler = handlers[event]
		if handler then
			handler(data or {})
		end
	end)
end

return BagUI
