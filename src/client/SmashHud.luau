-- P1-SMASH-001: リング近傍の HUD（モンコンの着け外し・Idle 表示）。表示と入力だけ。FightReady の真実はサーバー。
-- リングの近く（サーバーが教える中心と範囲）にいて、ロビーのときだけ出る。ボタンは意図（"toggle"）を送るだけ。
-- サーバーが SmashState を送らない（Config.WORLD_CLUSTER.ENABLED が false）間は、何も出ない。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local CombatMotionConfig = require(Shared.CombatMotionConfig)

local UI = require(script.Parent.UI)
local CombatMotion = require(script.Parent.CombatMotion)
local ClientState = require(script.Parent.ClientState)

local player = Players.LocalPlayer
local S = Config.SMASH

local SmashHud = {}

local state = nil -- 最新の SmashState（まだ届いていなければ nil）
local panel, idleLabel, countLabel, button
local fightPanel, gaugeLabel, stocksLabel -- P1-SMASH-002: たたかいのパネル（モンコン ON のときだけ）
local timerPill, timerLabel -- P1-SMASH-003: 試合の残り時間（試合中、ロビーにいる人みんなに）
local combat = { gauge = 0, stocks = Config.SMASH.COMBAT.STOCKS, maxStocks = Config.SMASH.COMBAT.STOCKS }
local lastPress = -math.huge
local lastAttackAt = -math.huge -- 最後に技を出した時刻（どの区分でも 1 つ。サーバーと同じ数え方: 最後の攻撃から COOLDOWN[区分] あける）
-- P1-MOTION-002: コンビネーション。chainStep[technique] = 次に出す順番、recent = つながっている技の並び（古い順）
local chainStep = {}
local recent = {}
local lastGestureAt = -math.huge
local moveLabel, moveToken = nil, 0 -- 技の名前・コンビネーションの名前を出すラベル
local accumulator = 0

local function isReady()
	return state ~= nil and state.ready ~= nil and state.ready[tostring(player.UserId)] == true
end

local function isNearRing()
	if not state or typeof(state.ringCenter) ~= "Vector3" or typeof(state.radius) ~= "number" then
		return false
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return false
	end
	local d = hrp.Position - state.ringCenter
	return Vector3.new(d.X, 0, d.Z).Magnitude <= state.radius -- 高さは見ない（水平距離）
end

-- 試合の残り時間。サーバーの時計（GetServerTimeNow）で数えるので、人によってずれない
local function timerText()
	if state ~= nil and state.phase == "running" and typeof(state.endsAt) == "number" then
		local left = math.max(0, math.ceil(state.endsAt - Workspace:GetServerTimeNow()))
		return string.format(S.TEXT.timer, left // 60, left % 60)
	end
	return nil
end

local function refreshCombat()
	if not fightPanel then
		return
	end
	local text = timerText()
	timerPill.Visible = text ~= nil and ClientState.mode == "lobby"
	if text then
		timerLabel.Text = text
	end
	fightPanel.Visible = state ~= nil and ClientState.mode == "lobby" and isReady()
	gaugeLabel.Text = string.format(S.TEXT.gauge, combat.gauge)
	stocksLabel.Text = S.TEXT.stocks .. " " .. string.rep("●", math.max(combat.stocks, 0)) .. string.rep("○", math.max(combat.maxStocks - combat.stocks, 0))
end

local function refresh()
	if not panel then
		return
	end
	refreshCombat()
	local show = state ~= nil and ClientState.mode == "lobby" and isNearRing()
	panel.Visible = show
	if not show then
		return
	end
	idleLabel.Text = timerText() or (typeof(state.idleText) == "string" and state.idleText or S.IDLE_TEXT)
	countLabel.Text = string.format(S.TEXT.count, typeof(state.readyCount) == "number" and state.readyCount or 0)
	if isReady() then
		button.Text = S.TEXT.ready_off
		button.BackgroundColor3 = UI.colors.red
	else
		button.Text = S.TEXT.ready_on
		button.BackgroundColor3 = UI.colors.green
	end
end

local function press()
	local now = os.clock()
	if now - lastPress < S.READY_TOGGLE_INTERVAL then
		return
	end
	lastPress = now
	Remotes.ToggleFightReady:FireServer("toggle")
end

-- すぐ近く（KNEE_RANGE 内）に、ほかのキャラ（プレイヤー・コーチ）がいるか。ひざ蹴りにするかどうか（見た目だけ）
local function someoneClose()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return false
	end
	local function near(model)
		local other = model and model:FindFirstChild("HumanoidRootPart")
		if not other or model == char then
			return false
		end
		local d = other.Position - hrp.Position
		return Vector3.new(d.X, 0, d.Z).Magnitude <= CombatMotionConfig.KNEE_RANGE
	end
	for _, other in ipairs(Players:GetPlayers()) do
		if near(other.Character) then
			return true
		end
	end
	return near(Workspace:FindFirstChild("CoachDummy"))
end

-- 技の名前（とコンビネーションの名前）を画面の上に少しだけ出す
local function showMove(gesture)
	if not moveLabel then
		return
	end
	local combo = CombatMotionConfig.comboName(recent)
	moveLabel.Text = combo or CombatMotionConfig.NAMES[gesture] or ""
	moveLabel.TextColor3 = combo and UI.colors.red or UI.colors.ink
	moveLabel.Parent.Visible = true
	moveToken += 1
	local token = moveToken
	task.delay(combo and 1.2 or 0.7, function()
		if token == moveToken and moveLabel then
			moveLabel.Parent.Visible = false
		end
	end)
end

-- ボタン（区分）から、出す技（見た目）を選ぶ。続けて押すと順番に。キックは相手がすぐ近くなら、ひざ蹴り
local function chooseGesture(technique, now)
	local chain = CombatMotionConfig.CHAIN[technique]
	if now - lastGestureAt > CombatMotionConfig.COMBO_WINDOW then
		table.clear(chainStep)
		table.clear(recent)
	end
	local step = chainStep[technique] or 1
	local gesture = chain[(step - 1) % #chain + 1]
	chainStep[technique] = step + 1
	if technique == "frontKick" and someoneClose() then
		gesture = "knee"
	end
	table.insert(recent, gesture)
	if #recent > 4 then
		table.remove(recent, 1)
	end
	lastGestureAt = now
	return gesture
end

-- 技を出す。送るのは区分（technique）と見た目の技（gesture）だけ（当たり・ゲージ・ふっとびはサーバーが決める）。
-- 連打はサーバーと同じ数え方（どの区分でも最後の攻撃から COOLDOWN[区分]）に 1 回だけ。受け付けられない入力で動きやコンビネーションが進まないように（Codex A1 #6）
local function attack(technique)
	local now = os.clock()
	local cooldown = S.COMBAT.COOLDOWN[technique] or 0.25
	if ClientState.mode ~= "lobby" or not isReady() or now - lastAttackAt < cooldown then
		return -- ロッカー・入場などの画面のときは出さない
	end
	lastAttackAt = now
	local gesture = chooseGesture(technique, now)
	CombatMotion.play(gesture) -- 先に自分のキャラを動かす（P1-MOTION-001）。当たり・ゲージはサーバーが決める
	showMove(gesture)
	Remotes.CombatAttack:FireServer(technique, gesture)
end

local KEYS = {
	[Enum.KeyCode.J] = "jab",
	[Enum.KeyCode.K] = "frontKick",
	[Enum.KeyCode.L] = "smashKick",
	[Enum.KeyCode.Z] = "jab", -- Z・X・C も同じ（docs/COMBAT_MOTION_PLAY.md の入力表）
	[Enum.KeyCode.X] = "frontKick",
	[Enum.KeyCode.C] = "smashKick",
}

local function buildTimerPill()
	-- 画面の上・中央（お知らせは y=132 より下。ロビーのときだけ出す）
	timerPill = UI.frame(UI.gui, UDim2.fromOffset(190, 44), UDim2.new(0.5, 0, 0, 14), UI.colors.panel, { anchor = Vector2.new(0.5, 0), radius = 22, transparency = 0.05 })
	UI.stroke(timerPill, UI.colors.gold, 3)
	timerPill.Visible = false
	timerPill.Name = "SmashTimer"
	timerLabel = UI.label(timerPill, "", UDim2.new(1, -16, 1, -8), UDim2.fromOffset(8, 4), { color = UI.colors.ink, maxSize = 28 })
end

-- P1-MOTION-002: 技の名前・コンビネーションの名前（タイマーの下・画面の中央。見た目だけ）
local function buildMoveLabel()
	local pill = UI.frame(UI.gui, UDim2.fromOffset(260, 40), UDim2.new(0.5, 0, 0, 64), UI.colors.panel, { anchor = Vector2.new(0.5, 0), radius = 20, transparency = 0.1 })
	pill.Name = "SmashMoveName"
	pill.Visible = false
	pill.Active = false -- 押せない（下のクリック＝ジャブを邪魔しない）
	moveLabel = UI.label(pill, "", UDim2.new(1, -16, 1, -6), UDim2.fromOffset(8, 3), { color = UI.colors.ink, maxSize = 26 })
end

local function buildFightPanel()
	-- 画面の右、「あそびかた」「とうほう」（幅 130・右端 14px）の左隣。右下のジャンプボタン・下のボタン列にも重ならない（高さは画面の割合）
	fightPanel = UI.frame(
		UI.gui,
		UDim2.new(0, 116, 0.6, 0), -- 0.6: 画面の高さ 338（スマホ横向き）でもジャブ・キックが 44px 以上
		UDim2.new(1, -158, 0.15, 0),
		UI.colors.panel,
		{ anchor = Vector2.new(1, 0), radius = 16, transparency = 0.05 }
	)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(124, 300)
	limit.Parent = fightPanel
	UI.stroke(fightPanel, UI.colors.gold, 3)
	fightPanel.Visible = false
	fightPanel.Name = "SmashFightPanel"
	gaugeLabel = UI.label(fightPanel, "", UDim2.new(1, -14, 0.11, 0), UDim2.new(0, 7, 0.02, 0), { color = UI.colors.red, maxSize = 24 })
	stocksLabel = UI.label(fightPanel, "", UDim2.new(1, -14, 0.09, 0), UDim2.new(0, 7, 0.13, 0), { color = UI.colors.blue, maxSize = 20 })
	local function btn(text, y, h, color, technique)
		UI.button(fightPanel, text, UDim2.new(1, -16, h, 0), UDim2.new(0, 8, y, 0), color, function()
			attack(technique)
		end, { maxSize = 24 })
	end
	-- キー表示（J・K・L）はキーボードがあるときだけ。スマホでは文字を大きく
	local function hint(key)
		return UserInputService.KeyboardEnabled and ("\n(" .. key .. ")") or ""
	end
	btn(S.TEXT.attack_jab .. hint("J"), 0.24, 0.22, UI.colors.green, "jab")
	btn(S.TEXT.attack_kick .. hint("K"), 0.48, 0.22, UI.colors.blue, "frontKick")
	btn(S.TEXT.attack_smash .. hint("L"), 0.72, 0.26, UI.colors.red, "smashKick")
end

function SmashHud.init()
	buildTimerPill()
	buildMoveLabel()
	buildFightPanel()
	-- パソコンのキー（J・K・L）。画面の入力欄を使っているときは無視
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local technique = KEYS[input.KeyCode]
		if technique then
			attack(technique)
		end
	end)
	CombatMotion.bindClick(function()
		attack("jab") -- 左クリックでジャブ（モンコンを着けているときだけ attack が通る）
	end)
	Remotes.CombatEvent.OnClientEvent:Connect(function(event, data)
		if event == "stats" and typeof(data) == "table" then
			combat.gauge = typeof(data.gauge) == "number" and data.gauge or 0
			combat.stocks = typeof(data.stocks) == "number" and data.stocks or combat.stocks
			combat.maxStocks = typeof(data.maxStocks) == "number" and data.maxStocks or combat.maxStocks
			refreshCombat()
		end
	end)

	-- 画面の左中央。上の「おしらせ」（中央上）・下のボタン列・右の「あそびかた」「とうほう」と重ならない。スマホでも押しやすい大きさ
	-- 幅は画面の 34%（最大 280・最小 210）、高さは画面の半分（最大 176・最小 150）。広い画面では従来どおり 280x176、小さいスマホでは縮めてリングを隠さない
	panel = UI.frame(
		UI.gui,
		UDim2.fromScale(0.34, 0.5),
		UDim2.new(0, 12, 0.5, 0),
		UI.colors.panel,
		{ anchor = Vector2.new(0, 0.5), radius = 16, transparency = 0.05 }
	)
	local panelLimit = Instance.new("UISizeConstraint")
	panelLimit.MinSize = Vector2.new(210, 150)
	panelLimit.MaxSize = Vector2.new(280, 176)
	panelLimit.Parent = panel
	UI.stroke(panel, UI.colors.gold, 3)
	panel.Visible = false
	panel.Name = "SmashHud"

	idleLabel = UI.label(
		panel,
		S.IDLE_TEXT,
		UDim2.new(1, -20, 0, 30),
		UDim2.fromOffset(10, 6),
		{ color = UI.colors.ink, maxSize = 24 }
	)
	countLabel = UI.label(
		panel,
		string.format(S.TEXT.count, 0),
		UDim2.new(1, -20, 0, 26),
		UDim2.fromOffset(10, 38),
		{ color = UI.colors.blue, maxSize = 22 }
	)
	button = UI.button(
		panel,
		S.TEXT.ready_on,
		UDim2.new(1, -24, 0, 92),
		UDim2.fromOffset(12, 70),
		UI.colors.green,
		press,
		{ maxSize = 26 }
	)

	Remotes.SmashState.OnClientEvent:Connect(function(newState)
		if typeof(newState) == "table" then
			state = newState
			refresh()
		end
	end)
	ClientState.ModeChanged:Connect(refresh)

	-- リングに近づいた・離れたを見る（0.2 秒ごと）
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator >= 0.2 then
			accumulator = 0
			refresh()
		end
	end)

	-- 今の状態をもらう。サーバーが無効（ENABLED=false）のときは返事が来ないので、数回で諦める
	task.spawn(function()
		for _ = 1, 4 do
			if state then
				return
			end
			Remotes.ToggleFightReady:FireServer("sync")
			task.wait(2)
		end
	end)
end

return SmashHud
