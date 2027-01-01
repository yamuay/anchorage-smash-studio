-- RETAIN-RANK-001: ドカーン・ランクとミッションの画面（本人だけ）。数を決めるのはサーバー（RankService）で、ここは見せるだけ。
-- ・左上（「やめる」の下・y = TOP）に、ランクの札・次のランクまでの細い帯・ミッション（パソコン 3 つ・スマホ 1 つ）。タップで板を開く。
--   左がわにほかの板（名所の話・結果・ずかん・練習の板など）が出ているあいだと、ジムのモンコン・試合のあいだは かくす（HUD-CLEAR-001）。
-- ・パワーが入ると、札の右に「+10」が上へうかんで消える（画面のまん中には出さない）。
-- ・ランクアップは上の帯の下（UI.placeBanner）に「ランクアップ！ ランク 5」と、手に入れた物の名前。ミッションができたら札が緑に光る。
-- ・板: ランク・帯・次のランクで手に入る物・ミッション 3 つ・ワープの門（手に入れた門と、次の 1 つだけ）。
-- ・オーラ（ほかの子の体のまわりのつぶ）は、「光の演出：OFF」のあいだ この画面では止める。にじ色は色を回す。
-- 送るのは Remotes.Rank の ("warp", 門の id) と ("sync") だけ。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local RankBook = require(Shared.RankBook)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)
local SoundFx = require(script.Parent.SoundFx)
local SideMenu = require(script.Parent.SideMenu)

local R = Config.RANK
local T = R and R.TEXT or {}

local RankHud = {}

local TOP = 108 -- 左の板と同じ高さから（上は Roblox のメニューと「やめる」）
local W = 236
local ROW = 30
-- FIX-HUD-OVERLAP-001: 「技」の板（ShowMoves）と「ジョブ」の板（JobPanel）も左がわに出る。ランクの札とミッションの行が
-- その板の題と 1 行目に重なっていたので、同じように かくす（パソコン・横向きのスマホ。確認 2026-12-29）
local LEFT_PANELS = { "LandmarkTalk", "LoreLine", "SmashResult", "TownSparResult", "Zukan", "TrainPanel", "ShowMoves", "JobPanel" }

local state = nil -- サーバーの "state"（xp・missions・landmarks）
local root, scale, pill, pillText, bar, barFill, missionRows, popHolder
local panel, panelScale, panelTitle, panelName, panelBar, panelFill, panelXp, panelNext, panelMissions, warpList
local panelClose, panelMissionsLabel, panelWarpsLabel, warpGrid
local banner, bannerTitle, bannerSub, bannerScale
local fade
local bannerKey = nil
local open = false

local function missionText(m)
	local fmt = T.mission[m.kind] or m.kind
	if string.find(fmt, "%%d") then
		return string.format(fmt, m.need)
	end
	return fmt
end

local function rewardName(kind, id)
	return T.names[kind .. "_" .. id] or ""
end

local function otherLeftPanel(): boolean
	for _, name in ipairs(LEFT_PANELS) do
		local p = UI.gui:FindFirstChild(name)
		if p and p:IsA("GuiObject") and p.Visible then
			return true
		end
	end
	return false
end

local function refresh()
	if not root then
		return
	end
	local lp = Players.LocalPlayer
	local phone = UI.phone()
	local gymFight = lp:GetAttribute("FightReady") == true
	local show = state ~= nil and ClientState.mode == "lobby" and not gymFight and not otherLeftPanel() and lp:GetAttribute("GiantTry") ~= true
	root.Visible = show and not open
	if panel then
		-- ほかの左の板（名所の話・結果など）が出たら閉じる（重ねない。Codex P2）
		panel.Visible = open and state ~= nil and ClientState.mode == "lobby" and not gymFight and not otherLeftPanel()
		if open and not panel.Visible then
			open = false
		end
	end
	if not state then
		return
	end
	local rank, into, need = RankBook.rankOf(state.xp)
	pillText.Text = if need > 0 then string.format(T.pill, rank) else string.format(T.max, rank)
	barFill.Size = UDim2.fromScale(if need > 0 then math.clamp(into / need, 0, 1) else 1, 1)
	-- NEXT-GOAL-001: 体験のあと、はじめてのラッシュが終わるまで（属性 FirstGoal）は、ミッションの行を出さない（目当ては「次の光るビル」1 つ）
	-- FIRST-STEPS-001: 神さまと戦うまでの案内の間（この画面だけの属性 NavSteps）も同じ。どちらが先に終わっても、両方終わるまで出さない（目当てを 1 つにするため）
	local shown = if lp:GetAttribute("FirstGoal") == true or lp:GetAttribute("NavSteps") == true or lp:GetAttribute("NavStory") == true then 0 else (phone and 1 or #state.missions)
	for i, row in ipairs(missionRows) do
		local m = state.missions[i]
		row.frame.Visible = m ~= nil and i <= shown
		if m then
			row.text.Text = missionText(m)
			row.count.Text = string.format("%d/%d", m.prog, m.need)
		end
	end
	root.Size = UDim2.fromOffset(W, ROW + 10 + shown * (ROW + 4))
	scale.Scale = phone and 0.8 or 1
	-- 板の中身
	if panel and panel.Visible then
		panelTitle.Text = if need > 0 then string.format(T.pill, rank) else string.format(T.max, rank)
		panelFill.Size = UDim2.fromScale(if need > 0 then math.clamp(into / need, 0, 1) else 1, 1)
		panelXp.Text = if need > 0 then string.format("%d / %d", into, need) else ""
		local title = RankBook.latest(rank, "title")
		panelName.Text = if title then rewardName("title", title.id) else ""
		local nextRow = nil
		for r = rank + 1, R.MAX do
			nextRow = RankBook.reward(r)
			if nextRow then
				break
			end
		end
		panelNext.Text = if nextRow then string.format(T.next_line, rewardName(nextRow.kind, nextRow.id), nextRow.rank) else ""
		for i, row in ipairs(panelMissions) do
			local m = state.missions[i]
			row.frame.Visible = m ~= nil
			if m then
				row.text.Text = missionText(m)
				row.hint.Text = T.hint[m.kind] or ""
				row.count.Text = string.format("%d/%d", m.prog, m.need)
			end
		end
		-- ワープの門: 手に入れた物と、次の 1 つ（ランクが足りない物はおせない）
		for _, c in ipairs(warpList:GetChildren()) do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local shownLocked = false
		local order = 0
		for _, row in ipairs(RankBook.warps()) do
			local unlocked = rank >= row.rank
			if unlocked or not shownLocked then
				order += 1
				local text = rewardName("warp", row.id)
				if not unlocked then
					shownLocked = true
					text = string.format(T.warp_locked, text, row.rank)
				end
				local b = UI.button(warpList, text, UDim2.new(0.5, -4, 0, 44), nil, if unlocked then UI.colors.blue else Color3.fromRGB(150, 150, 160), function()
					if unlocked then
						Remotes.Rank:FireServer("warp", row.id)
					end
				end, { maxSize = 20, radius = 10 })
				b.LayoutOrder = order
				b.AutoButtonColor = unlocked
			end
		end
		UI.scaleText(warpList, panelScale.Scale) -- 作り直した門の字も、ほかの字と同じ大きさの決まりに
	end
end

local function pop(text: string, color: Color3?)
	if not popHolder or not root.Visible then
		return
	end
	local l = UI.label(popHolder, text, UDim2.fromOffset(120, 26), UDim2.fromOffset(0, 0), { color = color or UI.colors.gold, maxSize = 24 })
	l.TextStrokeTransparency = 0.3
	l.TextXAlignment = Enum.TextXAlignment.Left
	TweenService:Create(l, TweenInfo.new(R.POP_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, -28), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(R.POP_SECONDS + 0.05, function()
		l:Destroy()
	end)
end

local function flashPill(color: Color3)
	if not pill then
		return
	end
	pill.BackgroundColor3 = color
	TweenService:Create(pill, TweenInfo.new(1.0), { BackgroundColor3 = UI.colors.panel }):Play()
	scale.Scale = (UI.phone() and 0.8 or 1) * 1.15
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = UI.phone() and 0.8 or 1 }):Play()
end

local function showBanner(rank: number, kind: string?, id: string?)
	local key = {}
	bannerKey = key
	bannerTitle.Text = string.format(T.rankup, rank)
	bannerSub.Text = if kind and id then rewardName(kind, id) else ""
	banner.Visible = true
	local k = UI.placeBanner(banner)
	bannerScale.Scale = k * 0.6
	TweenService:Create(bannerScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = k }):Play()
	SoundFx.play("fanfare")
	task.delay(R.BANNER_SECONDS, function()
		if bannerKey == key then
			banner.Visible = false
		end
	end)
end

-- 「光の演出：OFF」・にじ色のオーラ（ほかの子のも・この画面だけ）
local function auraStep()
	local t = os.clock()
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local att = hrp and hrp:FindFirstChild("RankAura")
		local em = att and att:FindFirstChild("Aura")
		if em and em:IsA("ParticleEmitter") then
			em.Enabled = ClientState.lightFx
			if att:GetAttribute("Rainbow") == true then
				em.Color = ColorSequence.new(Color3.fromHSV((t * 0.25) % 1, 0.7, 1))
			end
		end
	end
end

-- look = 着いた時にカメラが向く方（STORE-GYMS-001: 大橋・荒江はジムのビルの方。ほかの門は nil で、今の向きのまま）
local function warpFade(look: Vector3?)
	if not fade then
		return
	end
	fade.Visible = true
	fade.BackgroundTransparency = 1
	TweenService:Create(fade, TweenInfo.new(R.WARP_FADE), { BackgroundTransparency = 0 }):Play()
	task.delay(R.WARP_FADE + 0.15, function()
		local camera = workspace.CurrentCamera
		if look and camera then
			camera.CFrame = CFrame.lookAt(camera.CFrame.Position, camera.CFrame.Position + look - Vector3.yAxis * 0.15)
		end
		local tw = TweenService:Create(fade, TweenInfo.new(0.5), { BackgroundTransparency = 1 })
		tw:Play()
		tw.Completed:Wait()
		fade.Visible = false
	end)
end

local function build()
	-- 左上の札
	root = UI.frame(UI.gui, UDim2.fromOffset(W, ROW + 44), UDim2.fromOffset(10, TOP), nil)
	root.Name = "RankHud"
	scale = Instance.new("UIScale")
	scale.Parent = root
	pill = UI.frame(root, UDim2.new(1, 0, 0, ROW), UDim2.fromOffset(0, 0), UI.colors.panel, { radius = 10, transparency = 0.15 })
	UI.stroke(pill, UI.colors.gold, 2)
	pillText = UI.label(pill, "", UDim2.new(0.5, -6, 1, -4), UDim2.fromOffset(8, 2), { color = UI.colors.ink, maxSize = 20 })
	pillText.TextXAlignment = Enum.TextXAlignment.Left
	bar = UI.frame(pill, UDim2.new(0.5, -10, 0, 10), UDim2.new(0.5, 0, 0.5, -5), Color3.fromRGB(210, 210, 220), { radius = 5 })
	bar.Active = false
	barFill = UI.frame(bar, UDim2.fromScale(0, 1), nil, UI.colors.orange, { radius = 5 })
	barFill.Active = false
	popHolder = UI.frame(root, UDim2.fromOffset(120, 26), UDim2.new(1, 6, 0, 2), nil)
	missionRows = {}
	for i = 1, (R.SLOTS or 3) do
		local f = UI.frame(root, UDim2.new(1, 0, 0, ROW), UDim2.fromOffset(0, ROW + 6 + (i - 1) * (ROW + 4)), UI.colors.dim, { radius = 8, transparency = 0.35 })
		local text = UI.label(f, "", UDim2.new(1, -62, 1, -4), UDim2.fromOffset(8, 2), { color = UI.colors.white, maxSize = 17 })
		text.TextXAlignment = Enum.TextXAlignment.Left
		local count = UI.label(f, "", UDim2.new(0, 48, 1, -4), UDim2.new(1, -54, 0, 2), { color = UI.colors.gold, maxSize = 17 })
		count.TextXAlignment = Enum.TextXAlignment.Right
		missionRows[i] = { frame = f, text = text, count = count }
	end
	-- 札のどこを押しても板を開く（下の世界のクリック＝ジャブを通さない）
	local hit = Instance.new("TextButton")
	hit.Name = "Open"
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = 5
	hit.Parent = root
	hit.Activated:Connect(function()
		SoundFx.play("click")
		open = true
		Remotes.Rank:FireServer("sync")
		refresh()
	end)

	-- ランクの板（左がわ・LOCKER-FIT の大きさの決まり）
	local PW, PH = 320, 400
	panel = UI.frame(UI.gui, UDim2.fromOffset(PW, PH), UDim2.fromOffset(10, TOP), UI.colors.panel, { radius = 14, transparency = 0.05 })
	panel.Name = "RankPanel"
	panel.Visible = false
	UI.stroke(panel, UI.colors.gold, 3)
	panelScale = Instance.new("UIScale")
	panelScale.Parent = panel
	panelTitle = UI.label(panel, "", UDim2.new(1, -100, 0, 34), UDim2.fromOffset(12, 8), { color = UI.colors.ink, maxSize = 28 })
	panelTitle.TextXAlignment = Enum.TextXAlignment.Left
	panelClose = UI.button(panel, T.close, UDim2.fromOffset(90, 38), UDim2.new(1, -100, 0, 6), UI.colors.red, function()
		open = false
		refresh()
	end, { maxSize = 20, radius = 10 })
	panelBar = UI.frame(panel, UDim2.new(1, -24, 0, 12), UDim2.fromOffset(12, 48), Color3.fromRGB(210, 210, 220), { radius = 6 })
	panelFill = UI.frame(panelBar, UDim2.fromScale(0, 1), nil, UI.colors.orange, { radius = 6 })
	panelXp = UI.label(panel, "", UDim2.new(0.5, -12, 0, 18), UDim2.new(0.5, 0, 0, 62), { color = UI.colors.blue, maxSize = 16 })
	panelXp.TextXAlignment = Enum.TextXAlignment.Right
	panelName = UI.label(panel, "", UDim2.new(0.5, -12, 0, 18), UDim2.fromOffset(12, 62), { color = UI.colors.orange, maxSize = 16 }) -- 称号（本人だけ）
	panelName.TextXAlignment = Enum.TextXAlignment.Left
	panelNext = UI.label(panel, "", UDim2.new(1, -24, 0, 22), UDim2.fromOffset(12, 80), { color = UI.colors.ink, maxSize = 17 })
	panelNext.TextXAlignment = Enum.TextXAlignment.Left
	panelMissionsLabel = UI.label(panel, T.missions, UDim2.new(1, -24, 0, 22), UDim2.fromOffset(12, 106), { color = UI.colors.red, maxSize = 20 })
	panelMissionsLabel.TextXAlignment = Enum.TextXAlignment.Left
	panelMissions = {}
	for i = 1, (R.SLOTS or 3) do
		local y = 130 + (i - 1) * 48
		local f = UI.frame(panel, UDim2.new(1, -24, 0, 44), UDim2.fromOffset(12, y), UI.colors.dim, { radius = 8, transparency = 0.15 })
		local text = UI.label(f, "", UDim2.new(1, -64, 0, 24), UDim2.fromOffset(8, 2), { color = UI.colors.white, maxSize = 18 })
		text.TextXAlignment = Enum.TextXAlignment.Left
		local hint = UI.label(f, "", UDim2.new(1, -64, 0, 17), UDim2.fromOffset(8, 25), { color = Color3.fromRGB(200, 220, 255), maxSize = 16 })
		hint.TextXAlignment = Enum.TextXAlignment.Left
		local count = UI.label(f, "", UDim2.new(0, 50, 1, -4), UDim2.new(1, -56, 0, 2), { color = UI.colors.gold, maxSize = 20 })
		panelMissions[i] = { frame = f, text = text, hint = hint, count = count }
	end
	panelWarpsLabel = UI.label(panel, T.warps, UDim2.new(1, -24, 0, 22), UDim2.fromOffset(12, 278), { color = UI.colors.blue, maxSize = 20 })
	panelWarpsLabel.TextXAlignment = Enum.TextXAlignment.Left
	warpList = Instance.new("ScrollingFrame")
	warpList.Name = "Warps"
	warpList.BackgroundTransparency = 1
	warpList.BorderSizePixel = 0
	warpList.Size = UDim2.new(1, -24, 0, PH - 306)
	warpList.Position = UDim2.fromOffset(12, 302)
	warpList.ScrollBarThickness = 6
	warpList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	warpList.CanvasSize = UDim2.new()
	warpList.Parent = panel
	warpGrid = Instance.new("UIGridLayout")
	warpGrid.CellSize = UDim2.new(0.5, -4, 0, 44)
	warpGrid.CellPadding = UDim2.fromOffset(6, 6)
	warpGrid.SortOrder = Enum.SortOrder.LayoutOrder
	warpGrid.Parent = warpList
	-- 置き方: ふつうは たて 1 列（PW × PH）。高さの低い横持ちのスマホ（Galaxy A06 など）は、たてに入らないので
	-- 上に ランク・帯・次の物、その下を 左＝ミッション・右＝ワープ の 2 列にする（WW × WH）。字が小さくなりすぎない・下が画面の外に出ない
	local WW, WH = 600, 280
	-- FIX-HUD-OVERLAP-001: たて持ち（スマホ・タブレット）は、横いっぱいの 1 列（TW × TH）。
	--   前は PW × PH を 0.6 倍にちぢめていたので、板が 192×240・字が 10〜14 px・「とじる」が 54×22 で、読みにくく押しにくかった（確認 2026-12-29）。
	--   ・高さは前と同じ（画面の上の 45% まで。UI.leftColumnScale のたて持ちと同じ決まり・HUD-CLEAR-001: キャラをかくさない）。
	--     「ミッション」「ワープの門」の見出しをかくして行をつめ、はばを画面いっぱいに使うので、同じ高さでも字が大きくなる。
	--   ・「とじる」とワープの門は、横長のスマホと同じ大きい形。ワープの門は 1 段と、次の段の上のはし（下へ送れると分かるように）。
	--   ・スマホは「やめる」「通報」のすぐ下（TALL_TOP）から。横いっぱいの板は、開いている間「メニュー」のボタンを全部おおう
	--     （半分だけ重なる形にしない。「通報」は板の上に出たまま）。すきとおらない色にして、下の帯の字がすけて見えないようにする。
	--   ・右のたて 1 列のメニューが出ている間（スマホで「メニュー」を開いた・タブレット・細いパソコンの窓）は、その左までのはばにする
	local TW, TH = 444, 278
	local TALL_TOP, TALL_LIMIT = 104, 0.45
	local function layout()
		local camera = workspace.CurrentCamera
		local view = camera and camera.ViewportSize or Vector2.new(800, 600)
		local tall = view.X < view.Y
		local wide = not tall and (view.Y - TOP - 10) / PH < 0.85
		local bw, bh = if wide then WW elseif tall then TW else PW, if wide then WH elseif tall then TH else PH
		panel.Size = UDim2.fromOffset(bw, bh)
		local half = if wide then bw / 2 - 18 else bw - 24
		-- スマホの横長とたて持ちでは「とじる」とワープの門を大きく（指で押しやすく）
		local big = wide or tall
		panelTitle.Size = UDim2.new(1, if big then -136 else -112, 0, 34)
		panelClose.Size = if big then UDim2.fromOffset(120, 46) else UDim2.fromOffset(90, 38)
		panelClose.Position = if big then UDim2.new(1, -128, 0, 2) else UDim2.new(1, -100, 0, 6)
		panelMissionsLabel.Visible = not tall
		panelWarpsLabel.Visible = not tall
		panelMissionsLabel.Size = UDim2.fromOffset(half, 22)
		panelMissionsLabel.Position = UDim2.fromOffset(12, 106)
		-- たて持ちは、帯・称号と数・次の物の 3 段も少しつめる（ほかは作ったときの場所）
		panelBar.Size = UDim2.new(1, -24, 0, if tall then 10 else 12)
		panelBar.Position = UDim2.fromOffset(12, if tall then 46 else 48)
		panelName.Position = UDim2.fromOffset(12, if tall then 58 else 62)
		panelXp.Position = UDim2.new(0.5, 0, 0, if tall then 58 else 62)
		panelNext.Size = UDim2.new(1, -24, 0, if tall then 20 else 22)
		panelNext.Position = UDim2.fromOffset(12, if tall then 76 else 80)
		local rowTop, rowH, pitch = if tall then 98 else 130, if tall then 40 else 44, if tall then 41 else 48
		for i, row in ipairs(panelMissions) do
			row.frame.Size = UDim2.fromOffset(half, rowH)
			row.frame.Position = UDim2.fromOffset(12, rowTop + (i - 1) * pitch)
			row.text.Size = UDim2.new(1, -64, 0, if tall then 21 else 24)
			row.text.Position = UDim2.fromOffset(8, if tall then 1 else 2)
			row.hint.Position = UDim2.fromOffset(8, if tall then 22 else 25)
		end
		-- ワープの門の見出しの場所（たて持ちは見出しをかくして、行のすぐ下から門をならべる）
		local wx = if wide then bw / 2 + 6 else 12
		local wy = if wide then 106 elseif tall then rowTop + #panelMissions * pitch - 24 else 278
		panelWarpsLabel.Size = UDim2.fromOffset(half, 22)
		panelWarpsLabel.Position = UDim2.fromOffset(wx, wy)
		warpList.Size = UDim2.fromOffset(half, bh - wy - 28)
		warpList.Position = UDim2.fromOffset(wx, wy + 24)
		warpGrid.CellSize = UDim2.new(0.5, -4, 0, if wide then 58 else 44)
		local k, top
		if tall then
			local phone = UI.phone()
			top = if phone then TALL_TOP else TOP
			local room = view.X - 20
			if not phone or SideMenu.isOpen() then
				room = view.X - 10 - SideMenu.RIGHT - SideMenu.WIDTH - 8
			end
			k = math.clamp(math.min(room / bw, (view.Y * TALL_LIMIT - top) / bh), 0.6, 1.6)
		else
			top = TOP
			k = if wide
				then math.max(0.6, math.min((view.Y - TOP - 10) / bh, view.X * 0.62 / bw, 1.6))
				else UI.leftColumnScale(PW, PH, TOP, 0.42, 1.6)
		end
		-- それでも下が画面の外に出るときは、板を上へよせる（上の帯の下 58 より上には出さない）
		top = math.max(58, math.min(top, view.Y - 6 - bh * k))
		panelScale.Scale = k
		panel.Position = UDim2.fromOffset(10, top)
		panel.BackgroundTransparency = if tall then 0 else 0.05
		UI.scaleText(panel, k)
	end
	UI.onLayout(layout)
	SideMenu.onChanged(layout) -- たて持ち: スマホの「メニュー」を開いた・閉じたら、はばを決め直す

	-- ランクアップの帯（上の帯の下・まん中）
	banner = UI.frame(UI.gui, UDim2.fromOffset(360, 78), UDim2.new(0.5, 0, 0, 100), Color3.fromRGB(255, 236, 160), { anchor = Vector2.new(0.5, 0), radius = 16, transparency = 0.05 })
	banner.Name = "RankUpBanner"
	banner.Active = false
	banner.Visible = false
	UI.stroke(banner, UI.colors.orange, 3)
	bannerScale = Instance.new("UIScale")
	bannerScale.Parent = banner
	bannerTitle = UI.label(banner, "", UDim2.new(1, -16, 0, 40), UDim2.fromOffset(8, 4), { color = UI.colors.red, maxSize = 34 })
	bannerSub = UI.label(banner, "", UDim2.new(1, -16, 0, 28), UDim2.fromOffset(8, 44), { color = UI.colors.ink, maxSize = 22 })

	-- ワープの白
	fade = UI.frame(UI.gui, UDim2.fromScale(1, 1), nil, Color3.new(1, 1, 1), { transparency = 1 })
	fade.Name = "RankWarpFade"
	fade.Active = false
	fade.Visible = false
	fade.ZIndex = 50
end

local function onEvent(event, data)
	if typeof(data) ~= "table" then
		return
	end
	if event == "state" then
		if typeof(data.xp) == "number" and typeof(data.missions) == "table" then
			state = data
			refresh()
		end
	elseif event == "gain" then
		if typeof(data.amount) == "number" and data.amount > 0 then
			pop(string.format(T.gain, data.amount))
		end
	elseif event == "missionDone" then
		if typeof(data.xp) == "number" then
			flashPill(UI.colors.green)
			pop(string.format(T.mission_done, data.xp), UI.colors.green)
			SoundFx.play("clear")
		end
	elseif event == "rankup" then
		if typeof(data.rank) == "number" then
			flashPill(UI.colors.gold)
			showBanner(data.rank, typeof(data.kind) == "string" and data.kind or nil, typeof(data.id) == "string" and data.id or nil)
		end
	elseif event == "warpGo" then
		open = false
		refresh()
		warpFade(if typeof(data.look) == "Vector3" then data.look else nil)
	elseif event == "warpNo" then
		local why = data.why
		local text = if why == "wait" then T.warp_wait elseif why == "fight" then T.warp_fight elseif why == "locked" then nil else T.warp_busy
		if text then
			pop(text, UI.colors.red)
			if panel and panel.Visible then
				panelNext.Text = text
			end
		end
	end
end

function RankHud.init()
	if not (R and R.ENABLED == true) then
		return
	end
	build()
	Remotes.Rank.OnClientEvent:Connect(onEvent)
	ClientState.ModeChanged:Connect(refresh)
	local lp = Players.LocalPlayer
	for _, name in ipairs({ "FightReady", "StreetReady", "GiantTry", "FirstGoal", "NavSteps", "NavStory" }) do
		lp:GetAttributeChangedSignal(name):Connect(refresh)
	end
	for _, name in ipairs(LEFT_PANELS) do
		-- 左の板は、あとから作られる物もあるので、gui の子がふえたときにも見る
		local p = UI.gui:FindFirstChild(name)
		if p and p:IsA("GuiObject") then
			p:GetPropertyChangedSignal("Visible"):Connect(refresh)
		end
	end
	UI.gui.ChildAdded:Connect(function(c)
		if table.find(LEFT_PANELS, c.Name) and c:IsA("GuiObject") then
			c:GetPropertyChangedSignal("Visible"):Connect(refresh)
		end
	end)
	UI.onLayout(refresh)
	-- オーラの見た目（光 OFF・にじ色）は 0.2 秒ごと
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.2 then
			acc = 0
			auraStep()
		end
	end)
	-- はじめの写し（サーバーの "state" が画面より先に来ていたとき）
	task.delay(3, function()
		if state == nil then
			Remotes.Rank:FireServer("sync")
		end
	end)
end

return RankHud
