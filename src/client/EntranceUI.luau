-- 入場シーンの画面・カメラ（FR-6）。演出だけで、勝敗・スコアはない。スキップはいつでもできる。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)

local player = Players.LocalPlayer

local EntranceUI = {}

local root, bars, titleLabel, subLabel, skipButton, emoteRow, finishPanel, gearChoices
local camMode = nil -- "intro" | "chase" | "hero"
local camConnection
local bloom
local token = 0

local function build()
	root = UI.frame(UI.gui, UDim2.fromScale(1, 1), nil, nil)
	root.Visible = false

	bars = {
		UI.frame(root, UDim2.new(1, 0, 0.09, 0), UDim2.new(), Color3.new(0, 0, 0)),
		UI.frame(root, UDim2.new(1, 0, 0.09, 0), UDim2.fromScale(0, 0.91), Color3.new(0, 0, 0)),
	}

	titleLabel = UI.label(
		root,
		"",
		UDim2.fromOffset(560, 70),
		UDim2.new(0.5, 0, 0.14, 0),
		{ anchor = Vector2.new(0.5, 0), color = UI.colors.white, maxSize = 48 }
	)
	subLabel = UI.label(
		root,
		"",
		UDim2.fromOffset(560, 44),
		UDim2.new(0.5, 0, 0.14, 74),
		{ anchor = Vector2.new(0.5, 0), color = UI.colors.gold, maxSize = 30 }
	)

	skipButton = UI.button(
		root,
		"スキップ",
		UDim2.fromOffset(150, 56),
		UDim2.new(1, -16, 0.91, -66),
		Color3.fromRGB(90, 95, 120),
		function()
			Remotes.SkipShow:FireServer()
		end,
		{ anchor = Vector2.new(1, 0), maxSize = 26 }
	)

	-- 定型エモート（自由チャットなし）
	emoteRow = UI.frame(root, UDim2.fromOffset(520, 76), UDim2.new(0.5, 0, 0.91, -92), nil, { anchor = Vector2.new(0.5, 0) })
	emoteRow.Visible = false
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 10)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = emoteRow
	for _, emote in ipairs(Config.EMOTES) do
		UI.button(emoteRow, emote.label, UDim2.fromOffset(160, 70), nil, UI.colors.orange, function()
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then
				pcall(function()
					hum:PlayEmote(emote.id)
				end)
			end
		end, { maxSize = 28 })
	end

	finishPanel = UI.frame(
		root,
		UDim2.fromOffset(540, 320),
		UDim2.fromScale(0.5, 0.5),
		UI.colors.panel,
		{ anchor = Vector2.new(0.5, 0.5), radius = 16 }
	)
	UI.stroke(finishPanel, UI.colors.gold, 5)
	finishPanel.Visible = false
	UI.label(finishPanel, "かっこよかった！", UDim2.new(1, -20, 0, 56), UDim2.fromOffset(10, 10), { maxSize = 40 })

	-- FR-5.10: 入場のあとの そうび を 1 タップで えらぶ（見た目だけ。はじめは せんとうそうび）
	UI.label(finishPanel, "このあとの そうび", UDim2.new(1, -20, 0, 28), UDim2.fromOffset(10, 70), { maxSize = 22 })
	gearChoices = {}
	local function chooseGear(keep)
		for key, button in pairs(gearChoices) do
			local selected = (key == "keep") == keep
			local stroke = button:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Thickness = selected and 8 or 2
				stroke.Color = selected and UI.colors.gold or UI.colors.white
			end
		end
		Remotes.RequestAction:FireServer(keep and "keepGear" or "fightGear")
	end
	gearChoices.fight = UI.button(
		finishPanel,
		"せんとうそうびに もどす",
		UDim2.fromOffset(250, 60),
		UDim2.fromOffset(14, 104),
		Color3.fromRGB(90, 95, 120),
		function()
			chooseGear(false)
		end,
		{ maxSize = 24 }
	)
	gearChoices.keep = UI.button(
		finishPanel,
		"にゅうじょうそうびの まま",
		UDim2.fromOffset(250, 60),
		UDim2.new(1, -264, 0, 104),
		Color3.fromRGB(150, 70, 110),
		function()
			chooseGear(true)
		end,
		{ maxSize = 24 }
	)
	EntranceUI.resetGearChoice = function()
		for key, button in pairs(gearChoices) do
			local stroke = button:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Thickness = (key == "fight") and 8 or 2
				stroke.Color = (key == "fight") and UI.colors.gold or UI.colors.white
			end
		end
	end
	EntranceUI.resetGearChoice()
	UI.label(finishPanel, "つぎは どうする？", UDim2.new(1, -20, 0, 28), UDim2.fromOffset(10, 176), { maxSize = 22 })
	UI.button(finishPanel, "シャドーへ", UDim2.fromOffset(160, 70), UDim2.new(0, 16, 1, -90), UI.colors.green, function()
		EntranceUI.restoreCamera()
		Remotes.RequestAction:FireServer("goShadow")
	end, { maxSize = 28 })
	UI.button(finishPanel, "パワーバッグへ", UDim2.fromOffset(160, 70), UDim2.new(0.5, -80, 1, -90), UI.colors.red, function()
		EntranceUI.restoreCamera()
		Remotes.RequestAction:FireServer("goBag")
	end, { maxSize = 26 })
	UI.button(finishPanel, "ロビーへ", UDim2.fromOffset(160, 70), UDim2.new(1, -176, 1, -90), UI.colors.blue, function()
		EntranceUI.restoreCamera()
		Remotes.RequestAction:FireServer("toLobby")
	end, { maxSize = 28 })
end

local function startCamera()
	if camConnection then
		return
	end
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camConnection = RunService.RenderStepped:Connect(function()
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp then
			return
		end
		local target
		if camMode == "hero" then
			target = CFrame.lookAt(Config.HERO_CAM.pos, Config.HERO_CAM.look)
		elseif camMode == "intro" then
			local eye = hrp.Position + hrp.CFrame.LookVector * 9 + Vector3.new(0, 2.2, 0)
			target = CFrame.lookAt(eye, hrp.Position + Vector3.new(0, 1.2, 0))
		else
			local eye = hrp.Position - hrp.CFrame.LookVector * 12 + Vector3.new(0, 4.5, 0)
			target = CFrame.lookAt(eye, hrp.Position + Vector3.new(0, 2.5, 0))
		end
		camera.CFrame = camera.CFrame:Lerp(target, 0.15)
	end)
end

-- 入場中は標準の操作スクリプトを止める（サーバーの MoveTo を上書きされないように）
local controlsDisabled = false
local function setControls(enabled)
	if enabled == not controlsDisabled then
		return
	end
	controlsDisabled = not enabled
	task.spawn(function()
		pcall(function()
			local module = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
			local controls = module:GetControls()
			if enabled then
				controls:Enable()
			else
				controls:Disable()
			end
		end)
	end)
end

-- 画面とカメラを片づける。モードが show でなくなったときにも必ず通る（何度呼んでもよい）
local function cleanup()
	token += 1
	camMode = nil
	if camConnection then
		camConnection:Disconnect()
		camConnection = nil
		local camera = Workspace.CurrentCamera
		camera.CameraType = Enum.CameraType.Custom
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			camera.CameraSubject = hum
		end
	end
	setControls(true)
	if bloom then
		bloom:Destroy()
		bloom = nil
	end
	if root then
		root.Visible = false
		finishPanel.Visible = false
	end
end

function EntranceUI.restoreCamera()
	cleanup()
	ClientState.setMode("lobby")
end

local function showBloom()
	if bloom then
		return
	end
	bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.5
	bloom.Size = 24
	bloom.Threshold = 1.2
	bloom.Parent = Lighting
end

local handlers = {}

function handlers.joined(data)
	if not root then
		build()
	end
	token += 1
	local my = token
	ClientState.setMode("show")
	root.Visible = true
	finishPanel.Visible = false
	emoteRow.Visible = false
	skipButton.Visible = true
	titleLabel.Text = "にゅうじょう じゅんびちゅう"
	camMode = "intro"
	startCamera()
	showBloom()
	setControls(false)
	local untilT = os.clock() + (data.seconds or 0)
	task.spawn(function()
		while token == my and camMode == "intro" do
			local left = math.max(0, math.ceil(untilT - os.clock()))
			subLabel.Text = "ともだちも いっしょに！ あと " .. left .. " びょう"
			task.wait(0.2)
		end
	end)
end

function handlers.walk()
	camMode = "chase"
	titleLabel.Text = Config.TITLE
	subLabel.Text = "スタジオに にゅうじょう！"
end

function handlers.emote(data)
	camMode = "chase"
	titleLabel.Text = "ポーズを えらぼう！"
	subLabel.Text = ""
	emoteRow.Visible = true
	local my = token
	task.delay(data.seconds or 8, function()
		if token == my and emoteRow then
			emoteRow.Visible = false
		end
	end)
end

function handlers.spot()
	emoteRow.Visible = false
	titleLabel.Text = "スポットライト！"
	subLabel.Text = ""
end

function handlers.hero()
	camMode = "hero"
	titleLabel.Text = "キメポーズ！"
	subLabel.Text = "しゃしんを とろう"
	skipButton.Visible = false
end

function handlers.finish()
	camMode = "hero"
	titleLabel.Text = ""
	subLabel.Text = ""
	EntranceUI.resetGearChoice() -- サーバーも終わりに戦闘装備へ戻している（既定）
	finishPanel.Visible = true
end

function handlers.skipped()
	EntranceUI.restoreCamera()
end

function EntranceUI.init()
	-- 別の体験（ミニゲームなど）が始まったら、入場の画面とカメラを片づける
	ClientState.ModeChanged:Connect(function(mode)
		if mode ~= "show" then
			cleanup()
		end
	end)
	Remotes.ShowEvent.OnClientEvent:Connect(function(event, data)
		local handler = handlers[event]
		if handler then
			handler(data or {})
		end
	end)
end

return EntranceUI
