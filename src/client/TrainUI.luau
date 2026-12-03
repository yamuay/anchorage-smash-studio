-- P2-TRAIN-001: れんしゅうの設定の板（1 人でコーチと練習しているときだけ）。
-- サーバーの知らせ "train"（{ on, move, gauge }・本人にしか来ない）を SmashHud が受けて set を呼ぶ。
-- ボタンは「次の値へ」という意図（"move" / "gauge"）だけをサーバーへ送る。値はサーバーの表で決まる。
-- P2-TRIAL-001: 「チャレンジ」のボタン（"trial" を送るだけ）。えらんでいる目標と、できた印（✓）はサーバーの知らせで来る。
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
local relayout = nil
local panel, moveButton, gaugeButton, ringButton, trialButton = nil, nil, nil, nil, nil
local sparButton, sparStartButton = nil, nil -- P2-SPAR-001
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
	-- P2-MOBILE-001: スマホでは板が戦う 2 人をかくすので、ふだんは閉じておき、左上のボタンで開く
	local phone = UI.phone()
	if not show then
		opened = false
	end
	openButton.Visible = show and phone
	openButton.Text = opened and Config.MOBILE.TEXT.train_close or Config.MOBILE.TEXT.train_open
	panel.Visible = show and (not phone or opened)
	if relayout then
		relayout()
	end
	moveButton.Text = TR.TEXT.move[state.move] or TR.TEXT.move.stand
	gaugeButton.Text = string.format(TR.TEXT.gauge, state.gauge)
	ringButton.Text = ringsOn and TR.TEXT.ring_on or TR.TEXT.ring_off
	if trialButton then
		local label = TL.TEXT.label[state.trial] or TL.TEXT.label.none
		trialButton.Text = label .. ((state.trial ~= "none" and state.done[state.trial]) and TL.TEXT.done_mark or "")
	end
	-- P2-SPAR-001: スパーの強さ（クリアした強さに ✓）と「はじめる」。スパー中は「スパー中」で、ほかの設定のボタンは出さない
	if sparButton then
		sparButton.Text = (SP.TEXT.level[state.spar] or SP.TEXT.level.none) .. ((state.spar ~= "none" and state.sparDone[state.spar]) and SP.TEXT.done_mark or "")
		sparStartButton.Text = state.sparRunning and SP.TEXT.running or SP.TEXT.start
		sparStartButton.AutoButtonColor = not state.sparRunning
		sparStartButton.BackgroundTransparency = (state.sparRunning or state.spar == "none") and 0.5 or 0
	end
	if show and ringsOn then
		if #rings == 0 or not rings[1].Adornee or not rings[1].Adornee.Parent then
			buildRings()
		end
	else
		clearRings()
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
	panel = UI.frame(UI.gui, UDim2.fromOffset(210, 214), UDim2.new(1, -10, 0.42, 0), UI.colors.panel, { anchor = Vector2.new(1, 0.5), radius = 14, transparency = 0.1 })
	panel.Name = "TrainPanel"
	panel.Visible = false
	openButton = UI.button(UI.gui, "", UDim2.fromOffset(92, 36), UDim2.new(0, 10, 0, 106), UI.colors.ink, function()
		opened = not opened
		refresh()
	end, { maxSize = 18 }) -- 「やめる」のすぐ下
	openButton.BackgroundTransparency = 0.2
	openButton.Name = "TrainOpenButton"
	openButton.Visible = false
	local title = UI.label(panel, TR.TEXT.title, UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 4), { maxSize = 18 })
	moveButton = UI.button(panel, "", UDim2.fromOffset(10, 10), UDim2.new(), UI.colors.blue, function()
		Remotes.TrainSet:FireServer("move")
	end, { maxSize = 18 })
	gaugeButton = UI.button(panel, "", UDim2.fromOffset(10, 10), UDim2.new(), UI.colors.orange, function()
		Remotes.TrainSet:FireServer("gauge")
	end, { maxSize = 18 })
	ringButton = UI.button(panel, "", UDim2.fromOffset(10, 10), UDim2.new(), UI.colors.green, function()
		ringsOn = not ringsOn
		refresh()
	end, { maxSize = 18 })
	local note = UI.label(panel, TR.TEXT.ring_note, UDim2.fromOffset(10, 10), UDim2.new(), { maxSize = 13 })
	local buttons = { moveButton, gaugeButton, ringButton }
	if TRIAL_ON then
		trialButton = UI.button(panel, "", UDim2.fromOffset(10, 10), UDim2.new(), UI.colors.gold, function()
			Remotes.TrainSet:FireServer("trial")
		end, { maxSize = 16, color = UI.colors.ink })
		table.insert(buttons, trialButton)
	end
	-- P2-SPAR-001: スパー（強さをえらぶ・はじめる）。意図だけを送る（強さの値はサーバーの表）
	if SPAR_ON then
		sparButton = UI.button(panel, "", UDim2.fromOffset(10, 10), UDim2.new(), UI.colors.red, function()
			Remotes.TrainSet:FireServer("spar")
		end, { maxSize = 16 })
		sparStartButton = UI.button(panel, "", UDim2.fromOffset(10, 10), UDim2.new(), UI.colors.ink, function()
			if not state.sparRunning and state.spar ~= "none" then
				Remotes.TrainSet:FireServer("sparStart")
			end
		end, { maxSize = 16 })
		table.insert(buttons, sparButton)
		table.insert(buttons, sparStartButton)
	end

	-- 画面の高さで置き方を変える（Codex PR #83 P2: 横向きのスマホ〔高さ 375px など〕で、右の板が必殺のボタンに重なる）。
	-- 高い画面: 右のまん中に縦の板（技のボタン・必殺のボタンより上で終わる）。
	-- 低い画面: 上のまん中（技の名前の帯の下）に横 1 列。右下の技・必殺・ガードのボタン、左下の移動、右上・左上のボタンと重ならない
	local function layout()
		-- P2-SPAR-001: スパー中は、コーチの動き・ゲージ・チャレンジのボタンを出さない（スパーのあいだは使わない）
		local all = buttons
		local list = {}
		for _, b in ipairs(all) do
			local hide = state.sparRunning and (b == moveButton or b == gaugeButton or b == trialButton)
			b.Visible = not hide
			if not hide then
				table.insert(list, b)
			end
		end
		local buttons = list
		local camera = Workspace.CurrentCamera
		local height = camera and camera.ViewportSize.Y or 600
		local phone, wide = UI.phone()
		note.Visible = not phone or ringsOn -- スマホでは、円の説明は円を出しているときだけ（板を低くする）
		if height < TR.SHORT_SCREEN then
			local w, h, gap = (#buttons > 5) and 92 or ((#buttons > 3) and 104 or 118), 36, 6
			-- P2-SPAR-001（Codex #234 P2）: 画面の横はばに入りきらないときは、ボタンを細くし、それでも入らなければ 2 段に折り返す
			local avail = (camera and camera.ViewportSize.X or 800) - 20
			local n = math.max(1, #buttons)
			if w * n + gap * (n + 1) > avail then
				w = math.max(76, math.floor((avail - gap * (n + 1)) / n))
			end
			local perRow = math.clamp(math.floor((avail - gap) / (w + gap)), 1, n)
			local rows = math.ceil(n / perRow)
			local cols = math.min(n, perRow)
			panel.AnchorPoint = Vector2.new(0.5, 0)
			panel.Position = UDim2.new(0.5, 0, 0, wide and 40 or 100)
			panel.Size = UDim2.fromOffset(w * cols + gap * (cols + 1), rows * (h + gap) - gap + (note.Visible and 30 or 8))
			title.Visible = false -- 場所を取らないよう、題は出さない（ボタンの字で分かる）
			for i, b in ipairs(buttons) do
				local r, c = (i - 1) // perRow, (i - 1) % perRow
				b.Size = UDim2.fromOffset(w, h)
				b.Position = UDim2.fromOffset(gap + c * (w + gap), 4 + r * (h + gap))
			end
			note.Size = UDim2.new(1, -12, 0, 20)
			note.Position = UDim2.fromOffset(6, rows * (h + gap) - gap + 7)
		else
			local rowH, gap = 40, 6
			panel.AnchorPoint = Vector2.new(1, 0.5)
			panel.Position = UDim2.new(1, -10, 0.42, 0)
			panel.Size = UDim2.fromOffset(210, 30 + (rowH + gap) * #buttons + 46)
			title.Visible = true
			local y = 30
			for _, b in ipairs(buttons) do
				b.Size = UDim2.new(1, -16, 0, rowH)
				b.Position = UDim2.fromOffset(8, y)
				y += rowH + gap
			end
			note.Size = UDim2.new(1, -16, 0, 40)
			note.Position = UDim2.fromOffset(8, y)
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
