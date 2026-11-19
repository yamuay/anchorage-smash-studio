-- ジムの操作の画面まわり（下の「ロッカー」ボタン・お知らせ・あそびかた・通報の案内）。
-- 旧ロビー・シャドー・パワーバッグ・入場は 2026-11-19 に撤去した（20 秒チュートリアル・ビーム・入場の招待・「ロビーへ」もなくなった）。
-- 対戦の画面は SmashHud・SmashResult・SmashCamera。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)
local LockerUI = require(script.Parent.LockerUI)

local Hud = {}

local bottomBar, helpButton, reportButton, reportPanel, helpPanel, toast
local toastToken = 0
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

-- 「あそびかた」: ジムでの遊び方の画面（閉じるボタンつき）
function Hud.tutorial()
	if helpPanel then
		helpPanel.Visible = true
		reportPanel.Visible = false
	end
end

local function build()
	-- 下のボタン（ロビーのときだけ）。着せ替えはロッカー
	bottomBar = UI.frame(UI.gui, UDim2.fromOffset(160, 76), UDim2.new(0.5, 0, 1, -14), nil, { anchor = Vector2.new(0.5, 1) })
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 8)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Parent = bottomBar
	UI.button(bottomBar, "ロッカー", UDim2.fromOffset(140, 68), nil, UI.colors.blue, function()
		LockerUI.open()
	end, { maxSize = 28 })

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
			helpPanel.Visible = false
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

	-- あそびかた（Config.HELP_UI）
	local helpUi = Config.HELP_UI
	-- 画面の割合で組む（スマホの横向きでも各行が読める）。幅 520・高さ 360 まで
	helpPanel = UI.frame(
		UI.gui,
		UDim2.new(0.82, 0, 0.9, 0),
		UDim2.fromScale(0.5, 0.5),
		UI.colors.panel,
		{ anchor = Vector2.new(0.5, 0.5), radius = 16 }
	)
	local helpLimit = Instance.new("UISizeConstraint")
	helpLimit.MaxSize = Vector2.new(520, 360)
	helpLimit.Parent = helpPanel
	UI.stroke(helpPanel, UI.colors.gold, 4)
	helpPanel.Visible = false
	UI.label(helpPanel, helpUi.title, UDim2.new(1, -20, 0.09, 0), UDim2.new(0, 10, 0.015, 0), { maxSize = 30 })
	for i, line in ipairs(helpUi.lines) do
		UI.label(helpPanel, line, UDim2.new(1, -24, 0.125, 0), UDim2.new(0, 12, 0.11 + (i - 1) * 0.125, 0), { maxSize = 20, color = UI.colors.ink })
	end
	UI.label(helpPanel, helpUi.note, UDim2.new(1, -24, 0.09, 0), UDim2.new(0, 12, 0.745, 0), { maxSize = 20, color = UI.colors.blue })
	UI.button(helpPanel, "とじる", UDim2.new(0.4, 0, 0.12, 0), UDim2.new(0.3, 0, 0.855, 0), UI.colors.blue, function()
		helpPanel.Visible = false
	end, { maxSize = 24 })

	toast = UI.label(
		UI.gui,
		"",
		UDim2.fromOffset(460, 50),
		UDim2.new(0.5, 0, 0, 132), -- 上中央のタイマー（y=14〜58）の下
		{ anchor = Vector2.new(0.5, 0), color = UI.colors.white, maxSize = 28 }
	)
	toast.BackgroundTransparency = 0.15
	toast.BackgroundColor3 = UI.colors.dim
	toast.Visible = false
	UI.round(toast, 12)

end

local function applyMode()
	local mode = ClientState.mode
	bottomBar.Visible = (mode == "lobby")
	helpButton.Visible = (mode == "lobby")
	reportButton.Visible = (mode == "lobby")
	if mode ~= "lobby" then
		reportPanel.Visible = false
		helpPanel.Visible = false
	end
end

function Hud.init()
	build()
	LockerUI.setNotify(Hud.notice)
	ClientState.ModeChanged:Connect(applyMode)
	applyMode()

	-- 保存データが届いたら、最初の 1 回だけ一言（案内の続きはサーバーの FightReadyService が送る）
	ClientState.ProfileChanged:Connect(function(profile)
		if not tutorialShown and profile and ClientState.mode == "lobby" then
			tutorialShown = true
			Hud.notice("おかえり！ リングで あそぼう")
		end
	end)

	Remotes.Ui.OnClientEvent:Connect(function(event, data)
		if event == "notice" and typeof(data) == "string" then
			Hud.notice(data)
		end
	end)
end

return Hud
