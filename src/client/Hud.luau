-- ロビーの操作（下のボタン・通知・20 秒チュートリアル・保護者の看板への案内）。
-- 「ロビーへ」はバッグ・シャドー・入場の最中にいつでも 1 タップで押せる（FR-1.4）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)
local LockerUI = require(script.Parent.LockerUI)
local EntranceUI = require(script.Parent.EntranceUI)

local player = Players.LocalPlayer

local Hud = {}

local bottomBar, lobbyButton, helpButton, reportButton, reportPanel, toast, banner, invite
local toastToken = 0
local tutorialToken = 0
local beam, beamAttachments
local tutorialShown = false

-- 旧ロビー（シャドー・バッグ・入場）があるか。サーバー（WorldBuilder）が Workspace の属性で教える。無いとき（false）は
-- そのボタン・20 秒チュートリアル・入場の案内を出さない。属性がまだ無い（nil）ときは旧ロビーがある扱い
local function legacyActive()
	return Workspace:GetAttribute("LegacyLobbyActive") ~= false
end

-- ジム（出現場所）から遠く離れているか（旧ロビーへ「シャドー」「パワーバッグ」で行ったとき）。サーバーが GymSpawn を教える
local function awayFromGym()
	local spawn = Workspace:GetAttribute("GymSpawn")
	if typeof(spawn) ~= "Vector3" then
		return false
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return false
	end
	local d = hrp.Position - spawn
	return Vector3.new(d.X, 0, d.Z).Magnitude > 80
end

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

-- きいろい ビームで、パワーバッグのコーナーを教える
local function showBeam()
	clearBeam()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local world = Workspace:WaitForChild("SmashWorld", 5)
	local corner = world and world:FindFirstChild("BagCorner")
	local pad = corner and corner:FindFirstChild("Pad")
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
	if Workspace:GetAttribute("SpawnInGym") == true then
		-- ジムに出現したとき（「あそびかた」ボタンからも呼ばれる）: 旧ロビーのバッグへ向かうビーム・入場の案内は出さず、ジム向けの短い案内だけ
		if Workspace:GetAttribute("GymPropsMissing") == true then
			Hud.notice("モンコンだいの そばの みどりの ボタンで モンコンを つけよう。")
		else
			Hud.notice("リングの そばの みどりの ボタンで モンコンを つけよう。サンドバッグは「たたく」で たたけるよ！")
		end
		return
	end
	tutorialToken += 1
	local my = tutorialToken
	invite.Visible = false
	banner.Visible = true
	showBeam()
	local steps = {
		{ 4, "ようこそ！ SMASH STUDIO へ" },
		{ 6, "まずは リングで シャドーボクシング、そして サンドバッグ！" },
		{ 10, "きいろい ビームを おいかけて パワーバッグへ いってみよう" },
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
	bottomBar = UI.frame(UI.gui, UDim2.fromOffset(520, 76), UDim2.new(0.5, 0, 1, -14), nil, { anchor = Vector2.new(0.5, 1) })
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 8)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Parent = bottomBar
	-- シャドー・パワーバッグは、その場所の前へ移る（近づくと「はじめる」や UI が出る）
	UI.button(bottomBar, "シャドー", UDim2.fromOffset(120, 68), nil, UI.colors.green, function()
		Remotes.RequestAction:FireServer("goShadow")
	end, { maxSize = 28 })
	UI.button(bottomBar, "パワーバッグ", UDim2.fromOffset(120, 68), nil, UI.colors.red, function()
		Remotes.RequestAction:FireServer("goBag")
	end, { maxSize = 26 })
	UI.button(bottomBar, "ロッカー", UDim2.fromOffset(120, 68), nil, UI.colors.blue, function()
		LockerUI.open()
	end, { maxSize = 28 })
	UI.button(bottomBar, "にゅうじょう", UDim2.fromOffset(120, 68), nil, UI.colors.gold, function()
		Remotes.RequestAction:FireServer("enterShow")
	end, { maxSize = 26, color = UI.colors.ink })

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
		UDim2.new(1, -14, 0.42, -28),
		Color3.fromRGB(90, 95, 120),
		function()
			Hud.tutorial()
		end,
		{ anchor = Vector2.new(1, 0), maxSize = 26 }
	)

	-- FR-4.3: Roblox 公式の通報（Report）案内（URL・メールなし）
	local reportUi = Config.REPORT_UI
	reportButton = UI.button(
		UI.gui,
		"とうほう",
		UDim2.fromOffset(130, 56),
		UDim2.new(1, -14, 0.58, -28),
		Color3.fromRGB(120, 70, 90),
		function()
			reportPanel.Visible = true
		end,
		{ anchor = Vector2.new(1, 0), maxSize = 26 }
	)
	reportPanel = UI.frame(
		UI.gui,
		UDim2.fromOffset(500, 300),
		UDim2.fromScale(0.5, 0.48),
		UI.colors.panel,
		{ anchor = Vector2.new(0.5, 0.5), radius = 16 }
	)
	UI.stroke(reportPanel, UI.colors.gold, 4)
	reportPanel.Visible = false
	UI.label(reportPanel, reportUi.title, UDim2.new(1, -20, 0, 44), UDim2.fromOffset(10, 10), { maxSize = 32 })
	UI.label(reportPanel, reportUi.sub, UDim2.new(1, -20, 0, 28), UDim2.fromOffset(10, 52), { maxSize = 22, color = UI.colors.white })
	local y = 88
	for _, line in ipairs(reportUi.steps) do
		UI.label(reportPanel, line, UDim2.new(1, -24, 0, 26), UDim2.fromOffset(12, y), { maxSize = 22, color = UI.colors.white })
		y += 28
	end
	UI.label(reportPanel, reportUi.note, UDim2.new(1, -20, 0, 24), UDim2.fromOffset(10, y + 4), { maxSize = 20, color = UI.colors.gold })
	UI.button(reportPanel, "とじる", UDim2.fromOffset(140, 52), UDim2.new(0.5, -70, 1, -66), UI.colors.blue, function()
		reportPanel.Visible = false
	end, { maxSize = 26 })

	toast = UI.label(
		UI.gui,
		"",
		UDim2.fromOffset(460, 50),
		UDim2.new(0.5, 0, 0, 132), -- バッグの上の帯（y=12〜122）と重ならない位置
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
	-- 旧ロビーが無いときは「ロッカー」だけ残す（着せ替えはワールドに依存しない）
	local legacy = legacyActive()
	for _, b in ipairs(bottomBar:GetChildren()) do
		if b:IsA("TextButton") and b.Text ~= "ロッカー" then
			b.Visible = legacy
		end
	end
	helpButton.Visible = (mode == "lobby")
	reportButton.Visible = (mode == "lobby")
	-- ロビー状態でも、ジムから遠く離れた旧ロビーにいるときは「ロビーへ」（＝ジムへ戻る）を出す。戻り方が分からなくならないように
	lobbyButton.Visible = (mode == "bag" or mode == "show" or mode == "shadow") or (mode == "lobby" and awayFromGym())
	if mode ~= "lobby" then
		reportPanel.Visible = false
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
	Workspace:GetAttributeChangedSignal("LegacyLobbyActive"):Connect(applyMode)
	applyMode()
	-- ジムから離れた・戻ったを 0.5 秒ごとに見る（「ロビーへ」の出し入れ）
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.5 then
			acc = 0
			applyMode()
		end
	end)

	-- 保存データが届いたら、初回だけ 20 秒チュートリアルを流す
	ClientState.ProfileChanged:Connect(function(profile)
		if not tutorialShown and profile and ClientState.mode == "lobby" then
			tutorialShown = true
			if Workspace:GetAttribute("SpawnInGym") == true then
				-- ジムに出現した（案内はサーバーの FightReadyService が送る）。旧ロビーのバッグへ向かうチュートリアル・入場の案内は出さない
				Hud.notice("おかえり！ リングで あそぼう")
			elseif not legacyActive() then
				-- 旧ロビーが無いので、バッグへ向かうチュートリアル・入場の案内は出さない
				Hud.notice("ジムへ ようこそ！ リングの ちかくで モンコンを つけてみよう")
			elseif profile.introSeen then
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
