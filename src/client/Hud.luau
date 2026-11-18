-- ロビーの操作（下のボタン・通知・20 秒チュートリアル・保護者の看板への案内）。
-- 「ロビーへ」はミニゲーム中・入場中にいつでも 1 タップで押せる（FR-1.4）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)
local LockerUI = require(script.Parent.LockerUI)
local EntranceUI = require(script.Parent.EntranceUI)

local player = Players.LocalPlayer

local Hud = {}

local bottomBar, lobbyButton, helpButton, toast, banner, invite
local toastToken = 0
local tutorialToken = 0
local beam, beamAttachments
local tutorialShown = false

function Hud.notice(text)
	toastToken += 1
	local my = toastToken
	toast.Text = text
	toast.Visible = true
	task.delay(2.6, function()
		if toastToken == my then
			toast.Visible = false
		end
	end)
end

local function clearBeam()
	if beam then
		beam:Destroy()
		beam = nil
	end
	if beamAttachments then
		for _, a in ipairs(beamAttachments) do
			a:Destroy()
		end
		beamAttachments = nil
	end
end

-- きいろい ビームで、パワーバッグのゲートを教える
local function showBeam()
	clearBeam()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local world = Workspace:FindFirstChild("SmashWorld")
	local gates = world and world:FindFirstChild("Gates")
	local gate = gates and gates:FindFirstChild("Gate_bag")
	local pad = gate and gate:FindFirstChild("Pad")
	if not (hrp and pad) then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Parent = hrp
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, 3, 0)
	a1.Parent = pad
	beamAttachments = { a0, a1 }
	beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = 1.2
	beam.Width1 = 1.2
	beam.Color = ColorSequence.new(UI.colors.gold)
	beam.LightEmission = 1
	beam.FaceCamera = true
	beam.Transparency = NumberSequence.new(0.2)
	beam.Parent = hrp
end

local function showInvite()
	local profile = ClientState.profile
	if not profile or profile.introSeen or ClientState.mode ~= "lobby" then
		return
	end
	invite.Visible = true
end

-- スポーン後 20 秒で「何をする場所か」を伝える（FR-1.1）
function Hud.tutorial()
	tutorialToken += 1
	local my = tutorialToken
	invite.Visible = false
	banner.Visible = true
	showBeam()
	local steps = {
		{ 4, "ようこそ！ ANCHORAGE SMASH STUDIO へ" },
		{ 6, "したの ボタンで そうびを かえたり、にゅうじょう できるよ" },
		{ 10, "まずは パワーバッグ！ きいろい ビームを おいかけてね" },
	}
	task.spawn(function()
		for _, step in ipairs(steps) do
			if tutorialToken ~= my then
				return
			end
			banner.Text = step[2]
			task.wait(step[1])
		end
		if tutorialToken == my then
			banner.Visible = false
			clearBeam()
			showInvite()
		end
	end)
end

local function build()
	-- 下のボタン（ロビーのときだけ）
	bottomBar = UI.frame(UI.gui, UDim2.fromOffset(420, 76), UDim2.new(0.5, 0, 1, -14), nil, { anchor = Vector2.new(0.5, 1) })
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 10)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Parent = bottomBar
	UI.button(bottomBar, "ロッカー", UDim2.fromOffset(126, 68), nil, UI.colors.blue, function()
		LockerUI.open()
	end, { maxSize = 28 })
	UI.button(bottomBar, "にゅうじょう", UDim2.fromOffset(126, 68), nil, UI.colors.gold, function()
		Remotes.RequestAction:FireServer("enterShow")
	end, { maxSize = 28, color = UI.colors.ink })
	UI.button(bottomBar, "パワーバッグ", UDim2.fromOffset(126, 68), nil, UI.colors.red, function()
		Remotes.RequestAction:FireServer("startBag")
	end, { maxSize = 28 })

	-- ロビーへ（ミニゲーム中・入場中）
	lobbyButton = UI.button(
		UI.gui,
		"ロビーへ",
		UDim2.fromOffset(130, 56),
		UDim2.new(0, 14, 0.5, -28),
		UI.colors.blue,
		function()
			if ClientState.mode == "show" then
				EntranceUI.restoreCamera()
			end
			Remotes.RequestAction:FireServer("toLobby")
		end,
		{ maxSize = 28 }
	)
	lobbyButton.Visible = false

	-- あそびかた（ロビーのとき）
	helpButton = UI.button(
		UI.gui,
		"あそびかた",
		UDim2.fromOffset(130, 56),
		UDim2.new(1, -14, 0.5, -28),
		Color3.fromRGB(90, 95, 120),
		function()
			Hud.tutorial()
		end,
		{ anchor = Vector2.new(1, 0), maxSize = 26 }
	)

	toast = UI.label(
		UI.gui,
		"",
		UDim2.fromOffset(460, 50),
		UDim2.new(0.5, 0, 0, 80),
		{ anchor = Vector2.new(0.5, 0), color = UI.colors.white, maxSize = 28 }
	)
	toast.BackgroundTransparency = 0.15
	toast.BackgroundColor3 = UI.colors.dim
	toast.Visible = false
	UI.round(toast, 12)

	banner = UI.label(
		UI.gui,
		"",
		UDim2.fromOffset(640, 64),
		UDim2.new(0.5, 0, 0, 18),
		{ anchor = Vector2.new(0.5, 0), color = UI.colors.ink, maxSize = 30 }
	)
	banner.BackgroundTransparency = 0
	banner.BackgroundColor3 = UI.colors.gold
	banner.Visible = false
	UI.round(banner, 14)

	-- はじめての入場の案内（FR-6.7: 初回だけ 1 回）
	invite = UI.frame(
		UI.gui,
		UDim2.fromOffset(480, 210),
		UDim2.fromScale(0.5, 0.45),
		UI.colors.panel,
		{ anchor = Vector2.new(0.5, 0.5), radius = 16 }
	)
	UI.stroke(invite, UI.colors.gold, 5)
	invite.Visible = false
	UI.label(invite, "はじめての にゅうじょう！", UDim2.new(1, -20, 0, 56), UDim2.fromOffset(10, 12), { maxSize = 36 })
	UI.label(invite, "スタジオの ステージを あるいてみよう", UDim2.new(1, -20, 0, 36), UDim2.fromOffset(10, 70), { maxSize = 26 })
	UI.button(invite, "にゅうじょう", UDim2.fromOffset(200, 64), UDim2.new(0, 20, 1, -80), UI.colors.gold, function()
		invite.Visible = false
		Remotes.RequestAction:FireServer("enterShow")
	end, { maxSize = 28, color = UI.colors.ink })
	UI.button(invite, "あとで", UDim2.fromOffset(200, 64), UDim2.new(1, -220, 1, -80), Color3.fromRGB(90, 95, 120), function()
		invite.Visible = false
	end, { maxSize = 28 })
end

local function applyMode()
	local mode = ClientState.mode
	bottomBar.Visible = (mode == "lobby")
	helpButton.Visible = (mode == "lobby")
	lobbyButton.Visible = (mode == "bag" or mode == "show")
	if mode ~= "lobby" then
		invite.Visible = false
		clearBeam()
		banner.Visible = false
		tutorialToken += 1
	end
end

function Hud.init()
	build()
	LockerUI.setNotify(Hud.notice)
	ClientState.ModeChanged:Connect(applyMode)
	applyMode()

	-- 保存データが届いたら、初回だけ 20 秒チュートリアルを流す
	ClientState.ProfileChanged:Connect(function(profile)
		if not tutorialShown and profile and ClientState.mode == "lobby" then
			tutorialShown = true
			if profile.introSeen then
				Hud.notice("おかえり！ したの ボタンで あそんでね")
			else
				Hud.tutorial()
			end
		end
	end)

	Remotes.Ui.OnClientEvent:Connect(function(event, data)
		if event == "notice" and typeof(data) == "string" then
			Hud.notice(data)
		elseif event == "openLocker" then
			if ClientState.mode == "show" then
				EntranceUI.restoreCamera() -- 入場のあとの画面が残っていたら片づけてから開く
			end
			LockerUI.open()
		end
	end)
end

return Hud
