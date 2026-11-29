-- P2-JOB-001: ジョブをえらぶ画面（docs/phase2/JOB_CHANGE_DESIGN.md）。表示と意図（SetJob）だけ。
-- 右上の小さなボタンの列の 6 段目に「ジョブ」。モンコンを着けている間（ジム・街）・ロッカーの画面では出さない。
-- 4 まいのカード（名前・必殺技の名前・説明・色）。押すと「このジョブにしたい」を送るだけで、決めるのはサーバー（今のジョブは ProfileSync の job）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local JobBook = require(Shared.JobBook)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)

local J = Config.SMASH.JOB
local player = Players.LocalPlayer
local matchState = nil -- 最新の SmashState（試合のフェーズ・出ている人。サーバーの JobService と同じ条件で、ボタンを出さない）

local JobUI = {}

local openButton, panel
local cards = {} -- [job id] = { frame, stroke, tag }
local lastSend = -math.huge

-- 今のジョブ（サーバーが送った写し。まだ届いていなければ はじめのジョブ）
function JobUI.current()
	local profile = ClientState.profile
	return JobBook.clean(profile and profile.job)
end

local function refreshCards()
	local current = JobUI.current()
	for id, card in pairs(cards) do
		local on = id == current
		card.stroke.Color = on and UI.colors.gold or UI.colors.white
		card.stroke.Thickness = on and 5 or 2
		card.tag.Visible = on
	end
end

-- 試合・練習が動いているあいだと結果の画面のあいだに、出ている（観戦席もふくむ）か。決めるのはサーバー（ここは表示だけ）
local function inMatch()
	local st = matchState
	if typeof(st) ~= "table" or (st.phase ~= "running" and st.phase ~= "result") then
		return false
	end
	local id = tostring(player.UserId)
	return (typeof(st.participants) == "table" and st.participants[id] == true) or (typeof(st.eliminated) == "table" and st.eliminated[id] == true)
end

local function fighting()
	return player:GetAttribute("FightReady") == true or player:GetAttribute("StreetReady") == true or inMatch()
end

local function refreshVisible()
	local show = ClientState.mode == "lobby" and not fighting()
	openButton.Visible = show
	if not show then
		panel.Visible = false -- モンコンを着けたら閉じる
	end
end

local function build()
	openButton = UI.button(UI.gui, J.TEXT.job_button, UDim2.fromOffset(92, 36), UDim2.new(1, -10, 0, 64 + 5 * 42), UI.colors.red, function()
		panel.Visible = not panel.Visible
		refreshCards()
	end, { anchor = Vector2.new(1, 0), maxSize = 18 })
	openButton.BackgroundTransparency = 0.2
	openButton.Name = "JobButton"

	-- 画面の左に寄せる（技のパネルと同じ置き方。まん中と右は空ける）。幅 360・高さ 320 まで
	panel = UI.frame(UI.gui, UDim2.new(0.46, 0, 0.84, 0), UDim2.new(0, 10, 0.5, 0), UI.colors.panel, { anchor = Vector2.new(0, 0.5), radius = 16, transparency = 0.05 })
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(360, 320)
	limit.Parent = panel
	UI.stroke(panel, UI.colors.gold, 4)
	panel.Visible = false
	panel.Name = "JobPanel"
	UI.label(panel, J.TEXT.title, UDim2.new(1, -16, 0.1, 0), UDim2.new(0, 8, 0.015, 0), { maxSize = 22 })

	-- 2 列 × 2 段のカード
	for i, job in ipairs(JobBook.LIST) do
		local col, row = (i - 1) % 2, (i - 1) // 2
		local card = UI.button(panel, "", UDim2.new(0.46, 0, 0.33, 0), UDim2.new(0.03 + col * 0.49, 0, 0.13 + row * 0.355, 0), job.color, function()
			local now = os.clock()
			if now - lastSend < J.SET_INTERVAL then
				return
			end
			lastSend = now
			Remotes.SetJob:FireServer(job.id) -- 決めるのはサーバー（モンコン中は受け付けない）
		end, { maxSize = 14 })
		card.BackgroundTransparency = 0.1
		card.AutoButtonColor = true
		local stroke = card:FindFirstChildOfClass("UIStroke")
		-- 中の字（押せない・カードの上に重ねる）
		UI.label(card, job.name, UDim2.new(1, -8, 0.3, 0), UDim2.new(0, 4, 0.04, 0), { color = UI.colors.white, maxSize = 20 })
		UI.label(card, string.format(J.TEXT.special_label, job.special), UDim2.new(1, -8, 0.26, 0), UDim2.new(0, 4, 0.36, 0), { color = UI.colors.white, maxSize = 15 })
		-- 説明と、ゲージのため方（ジョブに合った技でたまる）
		local thai = (type(job.thai) == "string" and J.TEXT.thai) and ("\n" .. string.format(J.TEXT.thai, job.thai)) or "" -- P2-LORE-001
		UI.label(card, job.desc .. "\n" .. job.hint .. thai, UDim2.new(1, -8, 0.34, 0), UDim2.new(0, 4, 0.63, 0), { color = UI.colors.white, maxSize = 12 })
		local tag = UI.label(card, J.TEXT.current, UDim2.new(0.6, 0, 0, 18), UDim2.new(0.2, 0, 0, -10), { color = UI.colors.ink, maxSize = 14 })
		tag.BackgroundColor3 = UI.colors.gold
		tag.BackgroundTransparency = 0
		UI.round(tag, 9)
		tag.Visible = false
		cards[job.id] = { frame = card, stroke = stroke or UI.stroke(card, UI.colors.white, 2), tag = tag }
	end

	UI.button(panel, J.TEXT.close, UDim2.new(0.4, 0, 0.1, 0), UDim2.new(0.3, 0, 0.875, 0), UI.colors.dim, function()
		panel.Visible = false
	end, { maxSize = 20 })
end

function JobUI.init()
	if not J.ENABLED then
		return
	end
	build()
	refreshCards()
	refreshVisible()
	ClientState.ProfileChanged:Connect(refreshCards)
	ClientState.ModeChanged:Connect(refreshVisible)
	player:GetAttributeChangedSignal("FightReady"):Connect(refreshVisible)
	player:GetAttributeChangedSignal("StreetReady"):Connect(refreshVisible)
	Remotes.SmashState.OnClientEvent:Connect(function(st)
		if typeof(st) == "table" then
			matchState = st
			refreshVisible()
		end
	end)
end

return JobUI
