-- P2-TRAIN-001: れんしゅうの設定の板（1 人でコーチと練習しているときだけ）。
-- サーバーの知らせ "train"（{ on, move, gauge }・本人にしか来ない）を SmashHud が受けて set を呼ぶ。
-- ボタンは「次の値へ」という意図（"move" / "gauge"）だけをサーバーへ送る。値はサーバーの表で決まる。
-- P2-TRIAL-001: チャレンジ。えらんでいる目標と、できた印（✓）はサーバーの知らせで来る。
-- BRUSH-COACH-001: 押すたびに中身が回るボタンをやめ、「スパー（3 つの強さ・押すとすぐ始まる）」「チャレンジ（4 つ・もう一度おすとやめる）」を
-- 全部ならべる（"sparGo" / "trialSet" と表の id を送る）。コーチの動き・ゲージ・とどく円は「こまかい設定」の中。1 人の練習が始まったら、スマホでも開いて出す。
-- 「とどく円」はクライアントだけ（自分の足もとに、技の区分ごとの当たる範囲の細い輪）。保存しない。点数・順位は出さない。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)

local TR = Config.SMASH.TRAIN
local TL = Config.SMASH.TRIAL -- P2-TRIAL-001
local TRIAL_ON = TL ~= nil and TL.ENABLED == true
local SP = Config.SPAR -- P2-SPAR-001
local SPAR_ON = SP ~= nil and SP.ENABLED == true
local REACH = Config.SMASH.COMBAT.REACH

local TrainUI = {}

local player = Players.LocalPlayer
local openButton = nil -- P2-MOBILE-001: スマホだけ。板を開く・閉じるボタン
local opened = false
local wasShown = false -- BRUSH-COACH-001: 板が出はじめた瞬間に、スマホでも開いた形で出すため
local relayout = nil
local panel, moveButton, gaugeButton, ringButton = nil, nil, nil, nil
local moreButton = nil -- BRUSH-COACH-001: 「こまかい設定」（コーチの動き・ゲージ・とどく円を出す・しまう）
local moreOpen = false
local sparLabel, trialLabel = nil, nil -- BRUSH-COACH-001: 段の名前
local sparButtons = {} -- BRUSH-COACH-001: [強さの id] = ボタン（押すと、その強さですぐ始まる）
local trialButtons = {} -- BRUSH-COACH-001: [チャレンジの id] = ボタン（えらんでいる物は金色・もう一度おすとやめる）
local sparRunningLabel = nil -- BRUSH-COACH-001: スパー中は、強さのボタンの代わりに「スパー中」
local state = { on = false, move = TR.MOVES[1], gauge = TR.GAUGES[1], trial = "none", done = {}, spar = "none", sparRunning = false, sparDone = {} }
local ringsOn = false
local rings = {} -- CylinderHandleAdornment（区分ごと）

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function clearRings()
	for _, r in ipairs(rings) do
		r:Destroy()
	end
	table.clear(rings)
end

-- 自分の足もとに輪を付ける（体についていく）。円の半径は、その区分の当たる距離（キャラの中心どうし・REACH）
local function buildRings()
	clearRings()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	local down = humanoid and (humanoid.HipHeight + root.Size.Y / 2) or 3
	for _, technique in ipairs({ "jab", "frontKick", "smashKick" }) do
		local radius = REACH[technique]
		local ring = Instance.new("CylinderHandleAdornment")
		ring.Name = "TrainRing_" .. technique
		ring.Adornee = root
		ring.Radius = radius
		ring.InnerRadius = math.max(0, radius - TR.RING.WIDTH)
		ring.Height = 0.06
		ring.CFrame = CFrame.new(0, -down + 0.08, 0) * CFrame.Angles(math.rad(90), 0, 0) -- 軸を上下に（床にそって平らに）
		ring.Color3 = rgb(TR.RING.COLORS[technique])
		ring.Transparency = TR.RING.TRANSPARENCY
		ring.AlwaysOnTop = false
		ring.ZIndex = 0
		ring.Parent = UI.gui -- 画面（自分だけ）に置く。ほかの子には見えない
		table.insert(rings, ring)
	end
end

local function refresh()
	if not panel then
		return
	end
	local show = TR.ENABLED and state.on and ClientState.mode == "lobby" and player:GetAttribute("FightReady") == true
	local phone = UI.phone()
	if not show then
		opened = false
	elseif not wasShown and not state.sparRunning then
		-- BRUSH-COACH-001: 1 人の練習が始まったら、スマホでも板を開いて出す（スパー・チャレンジがあることが見えるように）。
		-- スパーを始めた・チャレンジをえらんだら、スマホでは閉じる（戦う 2 人が見えるように）。
		-- スパーを始めると練習が出直し（板が一度消えてまた出る）になるが、そのときはスパー中なので開かない
		opened = true
	end
	wasShown = show
	openButton.Visible = show and phone
	openButton.Text = opened and Config.MOBILE.TEXT.train_close or Config.MOBILE.TEXT.train_open
	panel.Visible = show and (not phone or opened)
	moveButton.Text = TR.TEXT.move[state.move] or TR.TEXT.move.stand
	gaugeButton.Text = string.format(TR.TEXT.gauge, state.gauge)
	ringButton.Text = ringsOn and TR.TEXT.ring_on or TR.TEXT.ring_off
	moreButton.Text = moreOpen and TR.TEXT.more_close or TR.TEXT.more
	for id, b in pairs(sparButtons) do
		b.Text = (SP.TEXT.name[id] or id) .. (state.sparDone[id] and SP.TEXT.done_mark or "")
	end
	for id, b in pairs(trialButtons) do
		local picked = state.trial == id
		b.Text = (TL.TEXT.short[id] or id) .. (state.done[id] and TL.TEXT.done_mark or "")
		b.BackgroundColor3 = picked and UI.colors.gold or UI.colors.blue
		b.TextColor3 = picked and UI.colors.ink or UI.colors.white
	end
	if relayout then
		relayout()
	end
	if show and ringsOn then
		if #rings == 0 or not rings[1].Adornee or not rings[1].Adornee.Parent then
			buildRings()
		end
	else
		clearRings()
	end
end

-- BRUSH-COACH-001: スマホでは、えらんだら板を閉じる（戦う 2 人を見せる）
local function closeOnPhone()
	if UI.phone() then
		opened = false
		refresh()
	end
end

-- サーバーの知らせ "train"。data = { on = boolean, move = string?, gauge = number? }
function TrainUI.set(data)
	if typeof(data) ~= "table" then
		return
	end
	state.on = data.on == true
	if typeof(data.move) == "string" and TR.TEXT.move[data.move] then
		state.move = data.move
	end
	if typeof(data.gauge) == "number" and table.find(TR.GAUGES, data.gauge) then
		state.gauge = data.gauge
	end
	-- P2-TRIAL-001: えらんでいるチャレンジ（表にある id だけ）と、できた印（表にある id だけ）
	if TRIAL_ON and typeof(data.trial) == "string" and table.find(TL.LIST, data.trial) then
		state.trial = data.trial
	end
	-- P2-SPAR-001: えらんでいる強さ（表にある id だけ）・スパー中か・クリアした強さ
	if SPAR_ON then
		if typeof(data.spar) == "string" and (data.spar == "none" or SP.LEVEL[data.spar]) then
			state.spar = data.spar
		end
		state.sparRunning = data.sparRunning == true
		local sd = {}
		if typeof(data.sparDone) == "table" then
			for _, id in ipairs(SP.LEVELS) do
				if data.sparDone[id] == true then
					sd[id] = true
				end
			end
		end
		state.sparDone = sd
	end
	if TRIAL_ON and typeof(data.done) == "table" then
		local done = {}
		for _, id in ipairs(TL.LIST) do
			if data.done[id] == true then
				done[id] = true
			end
		end
		state.done = done
	end
	if not state.on then
		ringsOn = false -- 練習が終わったら輪も消す（次の練習は OFF から）
	end
	refresh()
end

function TrainUI.init()
	if not TR.ENABLED then
		return
	end
	panel = UI.frame(UI.gui, UDim2.fromOffset(250, 300), UDim2.new(1, -10, 0.42, 0), UI.colors.panel, { anchor = Vector2.new(1, 0.5), radius = 14, transparency = 0.1 })
	panel.Name = "TrainPanel"
	panel.Visible = false
	openButton = UI.button(UI.gui, "", UDim2.fromOffset(92, 36), UDim2.new(0, 10, 0, 106), UI.colors.ink, function()
		opened = not opened
		refresh()
	end, { maxSize = 18 }) -- 「やめる」のすぐ下
	openButton.BackgroundTransparency = 0.2
	openButton.Name = "TrainOpenButton"
	openButton.Visible = false
	local title = UI.label(panel, TR.TEXT.coach_title, UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 4), { maxSize = 18 })

	-- BRUSH-COACH-001: 段は上から「スパー（3 つの強さ）」「チャレンジ（4 つ）」「こまかい設定」。
	-- 押すたびに中身が回るボタンはやめ、えらべる物を全部ならべる。送るのは表の id だけ（値はサーバーの表で決まる）
	local rows = {} -- { label = TextLabel?, buttons = { TextButton }, kind = "spar" | "trial" | "more" | "detail" }
	if SPAR_ON then
		sparLabel = UI.label(panel, SP.TEXT.section, UDim2.fromOffset(10, 10), UDim2.new(), { maxSize = 15, color = UI.colors.red })
		sparRunningLabel = UI.label(panel, SP.TEXT.running, UDim2.fromOffset(10, 10), UDim2.new(), { maxSize = 20, color = UI.colors.red })
		local list = {}
		for _, id in ipairs(SP.LEVELS) do
			local b = UI.button(panel, "", UDim2.fromOffset(10, 10), UDim2.new(), UI.colors.red, function()
				if not state.sparRunning then
					Remotes.TrainSet:FireServer("sparGo", id)
					closeOnPhone()
				end
			end, { maxSize = 18 })
			b.Name = "Spar_" .. id
			sparButtons[id] = b
			table.insert(list, b)
		end
		table.insert(rows, { label = sparLabel, buttons = list, kind = "spar", long = SP.TEXT.section, short = SP.TEXT.section_short })
	end
	if TRIAL_ON then
		trialLabel = UI.label(panel, TL.TEXT.section, UDim2.fromOffset(10, 10), UDim2.new(), { maxSize = 15, color = UI.colors.blue })
		local list = {}
		for _, id in ipairs(TL.LIST) do
			if id ~= "none" then
				local b = UI.button(panel, "", UDim2.fromOffset(10, 10), UDim2.new(), UI.colors.blue, function()
					local pick = state.trial == id and "none" or id
					Remotes.TrainSet:FireServer("trialSet", pick)
					if pick ~= "none" then
						closeOnPhone()
					end
				end, { maxSize = 16 })
				b.Name = "Trial_" .. id
				trialButtons[id] = b
				table.insert(list, b)
			end
		end
		table.insert(rows, { label = trialLabel, buttons = list, kind = "trial", long = TL.TEXT.section, short = TL.TEXT.section_short })
	end
	moreButton = UI.button(panel, "", UDim2.fromOffset(10, 10), UDim2.new(), UI.colors.ink, function()
		moreOpen = not moreOpen
		refresh()
	end, { maxSize = 15 })
	moreButton.Name = "TrainMore"
	table.insert(rows, { buttons = { moreButton }, kind = "more" })
	moveButton = UI.button(panel, "", UDim2.fromOffset(10, 10), UDim2.new(), UI.colors.dim, function()
		Remotes.TrainSet:FireServer("move")
	end, { maxSize = 16 })
	gaugeButton = UI.button(panel, "", UDim2.fromOffset(10, 10), UDim2.new(), UI.colors.orange, function()
		Remotes.TrainSet:FireServer("gauge")
	end, { maxSize = 16 })
	ringButton = UI.button(panel, "", UDim2.fromOffset(10, 10), UDim2.new(), UI.colors.green, function()
		ringsOn = not ringsOn
		refresh()
	end, { maxSize = 16 })
	table.insert(rows, { buttons = { moveButton, gaugeButton, ringButton }, kind = "detail" })
	local note = UI.label(panel, TR.TEXT.ring_note, UDim2.fromOffset(10, 10), UDim2.new(), { maxSize = 13 })

	-- 画面の高さで置き方を変える（Codex PR #83 P2: 横向きのスマホ〔高さ 375px など〕で、右の板が必殺のボタンに重なる）。
	-- 高い画面: 右のまん中に縦の板（段ごとに、名前の行とボタンの行）。
	-- 低い画面: 上のまん中に、1 段を 1 行（左に段の名前・右にボタン）。右下の技・必殺・ガードのボタンと重ならない
	local function layout()
		local camera = Workspace.CurrentCamera
		local height = camera and camera.ViewportSize.Y or 600
		local _, wide = UI.phone()
		local short = height < TR.SHORT_SCREEN
		-- スパー中: スパーの段は「スパー中」の字だけ。チャレンジ・こまかい設定は出さない（スパーのあいだは使わない）
		local visible = {}
		for _, row in ipairs(rows) do
			local on = true
			if row.kind == "trial" or row.kind == "more" then
				on = not state.sparRunning
			elseif row.kind == "detail" then
				on = moreOpen and not state.sparRunning
			end
			if row.label then
				row.label.Visible = on
				row.label.Text = short and row.short or row.long -- 低い画面では段の名前を短く（左の細い場所に入るように）
			end
			for _, b in ipairs(row.buttons) do
				b.Visible = on and not (row.kind == "spar" and state.sparRunning)
			end
			if on then
				table.insert(visible, row)
			end
		end
		if sparRunningLabel then
			sparRunningLabel.Visible = state.sparRunning
		end
		local showNote = moreOpen and ringsOn and not state.sparRunning
		note.Visible = showNote
		local gap = 6
		if short then
			local h, labelW = 34, 92
			local avail = (camera and camera.ViewportSize.X or 800) - 20
			local maxN = 1
			for _, row in ipairs(visible) do
				maxN = math.max(maxN, #row.buttons)
			end
			local w = math.clamp(math.floor((avail - labelW - gap * (maxN + 2)) / maxN), 70, 104)
			local panelW = labelW + gap * (maxN + 2) + w * maxN
			local y = 4
			for _, row in ipairs(visible) do
				if row.label then
					row.label.Size = UDim2.fromOffset(labelW, h)
					row.label.Position = UDim2.fromOffset(gap, y)
				end
				if row.kind == "spar" and state.sparRunning then
					sparRunningLabel.Size = UDim2.fromOffset(panelW - labelW - gap * 3, h)
					sparRunningLabel.Position = UDim2.fromOffset(labelW + gap * 2, y)
				end
				local n = #row.buttons
				local bw = (row.kind == "more" or row.kind == "detail") and math.floor((panelW - gap * (n + 1)) / n) or w
				local x0 = (row.kind == "more" or row.kind == "detail") and gap or (labelW + gap * 2)
				for i, b in ipairs(row.buttons) do
					b.Size = UDim2.fromOffset(bw, h)
					b.Position = UDim2.fromOffset(x0 + (i - 1) * (bw + gap), y)
				end
				y += h + gap
			end
			if showNote then
				note.Size = UDim2.new(1, -12, 0, 20)
				note.Position = UDim2.fromOffset(6, y)
				y += 22
			end
			panel.AnchorPoint = Vector2.new(0.5, 0)
			panel.Position = UDim2.new(0.5, 0, 0, wide and 40 or 100)
			panel.Size = UDim2.fromOffset(panelW, y + 2)
			title.Visible = false -- 場所を取らないよう、題は出さない（段の名前で分かる）
		else
			local panelW, labelH, rowH = 250, 20, 38
			local inner = panelW - 16
			local y = 30
			for _, row in ipairs(visible) do
				if row.label then
					row.label.Size = UDim2.fromOffset(inner, labelH)
					row.label.Position = UDim2.fromOffset(8, y)
					y += labelH + 2
				end
				if row.kind == "spar" and state.sparRunning then
					sparRunningLabel.Size = UDim2.fromOffset(inner, rowH)
					sparRunningLabel.Position = UDim2.fromOffset(8, y)
					y += rowH + gap
				else
					-- 1 行に 3 つまで（チャレンジの 4 つは 2 つずつ 2 行）
					local n = #row.buttons
					local perRow = (n == 4) and 2 or math.min(n, 3)
					local bw = math.floor((inner - gap * (perRow - 1)) / perRow)
					if row.kind == "detail" then
						perRow, bw = 1, inner
					end
					for i, b in ipairs(row.buttons) do
						local r, c = (i - 1) // perRow, (i - 1) % perRow
						b.Size = UDim2.fromOffset(bw, rowH)
						b.Position = UDim2.fromOffset(8 + c * (bw + gap), y + r * (rowH + gap))
					end
					y += math.ceil(n / perRow) * (rowH + gap)
				end
			end
			if showNote then
				note.Size = UDim2.fromOffset(inner, 40)
				note.Position = UDim2.fromOffset(8, y)
				y += 42
			end
			panel.AnchorPoint = Vector2.new(1, 0.5)
			panel.Position = UDim2.new(1, -10, 0.42, 0)
			panel.Size = UDim2.fromOffset(panelW, y + 4)
			title.Visible = true
		end
	end
	relayout = layout
	UI.onLayout(refresh) -- 画面の大きさが変わったら、開くボタンの出し方も決め直す（refresh が layout を呼ぶ）

	ClientState.ModeChanged:Connect(refresh)
	player:GetAttributeChangedSignal("FightReady"):Connect(refresh)
	player.CharacterAdded:Connect(function()
		task.defer(refresh) -- 体が変わったら輪を付け直す
	end)
	refresh()
end

return TrainUI
