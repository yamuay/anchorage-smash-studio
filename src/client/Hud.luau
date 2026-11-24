-- ジムの操作の画面まわり（下の「ロッカー」ボタン・お知らせ・遊び方・通報の案内）。
-- 旧ロビー・シャドー・パワーバッグ・入場は 2026-11-19 に撤去した（20 秒チュートリアル・ビーム・入場の招待・「ロビーへ」もなくなった）。
-- 対戦の画面は SmashHud・SmashResult・SmashCamera。
local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)
local LockerUI = require(script.Parent.LockerUI)
local CombatMotionConfig = require(Shared.CombatMotionConfig)
local SoundFx = require(script.Parent.SoundFx)

local Hud = {}

local bottomBar, helpButton, reportButton, reportPanel, helpPanel, toast
local showButton, showPanel -- P1-MOTION-003: 見せる技
local inviteButton -- FRIEND-001: 友だちをよぶ（Config.FRIENDS.ENABLED のときだけ作る）
local lastInvite = -math.huge
local inviteBusy = false -- 判定（CanSendGameInviteAsync は待つ）のあいだは次の押下を受け付けない
local notifyPanel -- P0-SAFETY-003: スタッフに知らせる（Config.REPORT_NOTIFY.ENABLED のときだけ作る）
local lastShow = 0
local showHint -- P2-WAZA-001: 技のひとこと
local showButtons = {} -- [技の id] = { button, name }（当てたことのある技に目印を付ける）
-- P2-COMBO-001: コンビノート（見せる技パネルの中の、もう 1 つのページ）
local showTitle, comboTab, comboPage, comboList, comboEmpty
local movePageItems = {} -- 技のページの部品（ページを切りかえるときに出し入れする）
local onComboPage = false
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

-- 「遊び方」: ジムでの遊び方の画面（閉じるボタンつき）
function Hud.tutorial()
	if helpPanel then
		helpPanel.Visible = true
		reportPanel.Visible = false
	end
end

local function build()
	-- 右上に小さなボタンを縦に 3 つ（ロッカー・遊び方・通報）。半透明で、画面のまん中と下は空ける（スマホで試合が見えるように）。
	-- モンコンを着けている間は「通報」だけ残す（通報の案内はいつでも開ける・FR-4.3）
	local function sideButton(text, row, color, onClick)
		local b = UI.button(UI.gui, text, UDim2.fromOffset(92, 36), UDim2.new(1, -10, 0, 64 + (row - 1) * 42), color, onClick, { anchor = Vector2.new(1, 0), maxSize = 18 })
		b.BackgroundTransparency = 0.2
		return b
	end
	-- FR-4.3: Roblox 公式の通報（Report）案内（URL・メールなし）。いちばん上＝いつも同じ場所
	local reportUi = Config.REPORT_UI
	reportButton = sideButton("通報", 1, Color3.fromRGB(120, 70, 90), function()
		reportPanel.Visible = true
		helpPanel.Visible = false
		showPanel.Visible = false
	end)
	helpButton = sideButton("遊び方", 2, Color3.fromRGB(90, 95, 120), function()
		Hud.tutorial()
		showPanel.Visible = false
	end)
	bottomBar = sideButton("ロッカー", 3, UI.colors.blue, function()
		showPanel.Visible = false
		LockerUI.open()
	end)
	-- P1-MOTION-003: 見せる技（試合の外で、技の動きだけを見せる）
	local showUi = Config.SHOW_MOVES
	showButton = sideButton(showUi.button, 4, UI.colors.orange, function()
		showPanel.Visible = not showPanel.Visible
		reportPanel.Visible = false
		helpPanel.Visible = false
	end)
	-- FRIEND-001: 友だちをよぶ。Roblox 公式のさそう画面を開くだけ（相手えらびと送信は Roblox の画面の中。ここでは名前も相手も受け取らない）
	local friendsUi = Config.FRIENDS
	if friendsUi ~= nil and friendsUi.ENABLED == true then
		inviteButton = sideButton(friendsUi.button, 5, UI.colors.green, function()
			local now = os.clock()
			if inviteBusy or now - lastInvite < friendsUi.INTERVAL then
				return
			end
			inviteBusy = true
			lastInvite = now
			showPanel.Visible = false
			task.spawn(function()
				local lp = Players.LocalPlayer
				local ok, can = pcall(function()
					return SocialService:CanSendGameInviteAsync(lp)
				end)
				-- 待っているあいだにモンコンを着けた・試合が始まったら、さそう画面は開かない（ボタンの表示は applyMode が決める）
				if not (inviteButton and inviteButton.Visible) then
					inviteBusy = false
					return
				end
				if ok and can == true then
					lastInvite = os.clock() -- 間隔は、実際に画面を開いた時から数える
					pcall(function()
						SocialService:PromptGameInvite(lp)
					end)
				else
					Hud.notice(friendsUi.cannot)
				end
				inviteBusy = false
			end)
		end)
	end
	-- 画面の左に寄せる（まん中と右は空けて、自分のキャラクターが見えるように）。幅 340・高さ 300 まで
	showPanel = UI.frame(UI.gui, UDim2.new(0.44, 0, 0.82, 0), UDim2.new(0, 10, 0.5, 0), UI.colors.panel, { anchor = Vector2.new(0, 0.5), radius = 16, transparency = 0.05 })
	local showLimit = Instance.new("UISizeConstraint")
	showLimit.MaxSize = Vector2.new(340, 300)
	showLimit.Parent = showPanel
	UI.stroke(showPanel, UI.colors.gold, 4)
	showPanel.Visible = false
	showPanel.Name = "ShowMoves"
	local comboUi = Config.COMBO_NOTE
	local comboOn = comboUi ~= nil and comboUi.ENABLED == true
	showTitle = UI.label(showPanel, showUi.title, UDim2.new(comboOn and 0.7 or 1, -16, 0.1, 0), UDim2.new(0, 8, 0.012, 0), { maxSize = 22 })
	-- P2-WAZA-001: 技のひとこと（押した技の、ゲームの中での見た目の説明を 1 行）
	showHint = UI.label(showPanel, showUi.hint_default or "", UDim2.new(1, -16, 0.075, 0), UDim2.new(0, 8, 0.115, 0), { maxSize = 18, color = UI.colors.blue })
	-- 3 列のボタン。上から: 1 つの技（青）→ つづけて出す技（オレンジ）→ 見せるだけの動き（みどり）。P1-MOTION-004 で 15 個
	local entries = {}
	for _, id in ipairs(showUi.ORDER) do
		table.insert(entries, { id = id, name = CombatMotionConfig.NAMES[id], color = UI.colors.blue })
	end
	for _, seq in ipairs(showUi.SEQUENCES or {}) do
		table.insert(entries, { id = seq.id, name = seq.name, color = UI.colors.orange })
	end
	for _, id in ipairs(showUi.EXTRA or {}) do
		table.insert(entries, { id = id, name = CombatMotionConfig.NAMES[id], color = UI.colors.green })
	end
	local rows = math.max(1, math.ceil(#entries / 3))
	local pitch = 0.665 / rows -- ボタンの段は 0.2〜0.865 に収める（上はひとこと・下は「とじる」）
	local shown = 0
	for _, entry in ipairs(entries) do
		if entry.name then
			local col, row = shown % 3, math.floor(shown / 3)
			shown += 1
			showButtons[entry.id] = { button = nil, name = entry.name }
			showButtons[entry.id].button = UI.button(showPanel, entry.name, UDim2.new(0.31, 0, pitch * 0.88, 0), UDim2.new(0.02 + col * 0.325, 0, 0.2 + row * pitch, 0), entry.color, function()
				showHint.Text = (showUi.HINTS and showUi.HINTS[entry.id]) or ""
				local now = os.clock()
				if now - lastShow < showUi.INTERVAL then
					return
				end
				lastShow = now
				Remotes.ShowMove:FireServer(entry.id) -- 動かすかどうかはサーバーが決めて、全員（自分も）に知らせる
			end, { maxSize = 20 })
		end
	end
	for _, item in pairs(showButtons) do
		table.insert(movePageItems, item.button)
	end
	UI.button(showPanel, showUi.close, UDim2.new(0.4, 0, 0.11, 0), UDim2.new(0.3, 0, 0.875, 0), UI.colors.dim, function()
		showPanel.Visible = false
	end, { maxSize = 22 })
	-- P2-COMBO-001: コンビノートのページ。当てたことのあるコンビだけを出す（まだのコンビの わく・「？」・全部の数は出さない）
	if comboOn then
		local function setPage(combo)
			onComboPage = combo
			for _, b in ipairs(movePageItems) do
				b.Visible = not combo
			end
			comboPage.Visible = combo
			comboTab.Text = combo and comboUi.tab_back or comboUi.tab
			showTitle.Text = combo and comboUi.title or showUi.title
			showHint.Text = combo and "" or (showUi.hint_default or "")
		end
		comboTab = UI.button(showPanel, comboUi.tab, UDim2.new(0.25, 0, 0.09, 0), UDim2.new(0.73, 0, 0.018, 0), UI.colors.orange, function()
			setPage(not onComboPage)
		end, { maxSize = 18 })
		comboPage = UI.frame(showPanel, UDim2.new(0.96, 0, 0.665, 0), UDim2.new(0.02, 0, 0.2, 0), nil)
		comboPage.Name = "ComboNote"
		comboPage.Visible = false
		comboList = Instance.new("ScrollingFrame")
		comboList.Size = UDim2.fromScale(1, 1)
		comboList.BackgroundTransparency = 1
		comboList.BorderSizePixel = 0
		comboList.ScrollBarThickness = 6
		comboList.CanvasSize = UDim2.new()
		comboList.AutomaticCanvasSize = Enum.AutomaticSize.Y
		comboList.ScrollingDirection = Enum.ScrollingDirection.Y
		comboList.Parent = comboPage
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.new(0.47, 0, 0, 36)
		grid.CellPadding = UDim2.new(0.02, 0, 0, 6)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = comboList
		comboEmpty = UI.label(comboPage, comboUi.empty, UDim2.new(1, -8, 0.3, 0), UDim2.new(0, 4, 0.3, 0), { maxSize = 20, color = UI.colors.ink })
		comboEmpty.Visible = true
	end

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
	local notifyUi = Config.REPORT_NOTIFY
	local notifyOn = notifyUi ~= nil and notifyUi.ENABLED == true
	UI.button(reportPanel, "とじる", UDim2.fromOffset(140, 52), UDim2.new(0.5, notifyOn and 20 or -70, 1, -66), UI.colors.blue, function()
		reportPanel.Visible = false
	end, { maxSize = 26 })
	-- P0-SAFETY-003: 「スタッフに知らせる」。決まった選択肢を 1 つ選ぶだけ（自由に書く欄はない・名前は送らない）。既定は OFF
	if notifyOn then
		UI.button(reportPanel, notifyUi.open_button, UDim2.fromOffset(190, 52), UDim2.new(0.5, -180, 1, -66), UI.colors.orange, function()
			reportPanel.Visible = false
			notifyPanel.Visible = true
		end, { maxSize = 22 })
		notifyPanel = UI.frame(UI.gui, UDim2.new(0.7, 0, 0.88, 0), UDim2.fromScale(0.5, 0.5), UI.colors.panel, { anchor = Vector2.new(0.5, 0.5), radius = 16 })
		local notifyLimit = Instance.new("UISizeConstraint")
		notifyLimit.MaxSize = Vector2.new(440, 320)
		notifyLimit.Parent = notifyPanel
		UI.stroke(notifyPanel, UI.colors.gold, 4)
		notifyPanel.Visible = false
		notifyPanel.Name = "ReportNotify"
		UI.label(notifyPanel, notifyUi.title, UDim2.new(1, -20, 0.11, 0), UDim2.new(0, 10, 0.02, 0), { maxSize = 28 })
		UI.label(notifyPanel, notifyUi.sub, UDim2.new(1, -20, 0.08, 0), UDim2.new(0, 10, 0.13, 0), { maxSize = 20, color = UI.colors.blue })
		for i, reason in ipairs(notifyUi.REASONS) do
			UI.button(notifyPanel, reason.label, UDim2.new(0.9, 0, 0.115, 0), UDim2.new(0.05, 0, 0.22 + (i - 1) * 0.135, 0), UI.colors.blue, function()
				notifyPanel.Visible = false
				Remotes.ReportNotify:FireServer(reason.id) -- 送るのは選択肢の id だけ。結果はサーバーのお知らせで分かる
			end, { maxSize = 22 })
		end
		UI.label(notifyPanel, notifyUi.note, UDim2.new(1, -20, 0.08, 0), UDim2.new(0, 10, 0.77, 0), { maxSize = 18, color = UI.colors.ink })
		UI.button(notifyPanel, notifyUi.close, UDim2.new(0.4, 0, 0.11, 0), UDim2.new(0.3, 0, 0.87, 0), UI.colors.dim, function()
			notifyPanel.Visible = false
		end, { maxSize = 22 })
	end

	-- 遊び方（Config.HELP_UI）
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
	local pitch = math.min(0.125, 0.63 / #helpUi.lines) -- 行が増えても、下の注意書き（0.745〜）に重ならない
	for i, line in ipairs(helpUi.lines) do
		UI.label(helpPanel, line, UDim2.new(1, -24, pitch, 0), UDim2.new(0, 12, 0.11 + (i - 1) * pitch, 0), { maxSize = 20, color = UI.colors.ink })
	end
	UI.label(helpPanel, helpUi.note, UDim2.new(1, -24, 0.09, 0), UDim2.new(0, 12, 0.745, 0), { maxSize = 20, color = UI.colors.blue })
	-- SOUND-001: 「音：ON／OFF」（音が入っているときだけ出す。この回の遊びのあいだだけ覚える）
	-- P2-FINISH-001: 「光の演出：ON／OFF」（同じ形・保存しない）。下の段にボタンを横にならべる（2 つか 3 つ）
	local soundOn = SoundFx.available()
	local lightOn = Config.SMASH.FINISH.ENABLED
	local count = 1 + (soundOn and 1 or 0) + (lightOn and 1 or 0)
	local width = count == 3 and 0.3 or 0.4
	local lefts = count == 3 and { 0.03, 0.35, 0.67 } or (count == 2 and { 0.06, 0.54 } or { 0.3 })
	local slot = 0
	local function nextPos()
		slot += 1
		return UDim2.new(lefts[slot], 0, 0.855, 0)
	end
	if soundOn then
		local soundText = Config.SOUND.TEXT
		local soundButton
		soundButton = UI.button(helpPanel, soundText.on, UDim2.new(width, 0, 0.12, 0), nextPos(), UI.colors.green, function()
			SoundFx.setEnabled(not SoundFx.isEnabled())
			soundButton.Text = SoundFx.isEnabled() and soundText.on or soundText.off
			soundButton.BackgroundColor3 = SoundFx.isEnabled() and UI.colors.green or UI.colors.dim
		end, { maxSize = 24 })
	end
	if lightOn then
		local lightText = Config.SMASH.FINISH.TEXT
		local lightButton
		lightButton = UI.button(helpPanel, lightText.light_on, UDim2.new(width, 0, 0.12, 0), nextPos(), UI.colors.green, function()
			ClientState.setLightFx(not ClientState.lightFx)
			lightButton.Text = ClientState.lightFx and lightText.light_on or lightText.light_off
			lightButton.BackgroundColor3 = ClientState.lightFx and UI.colors.green or UI.colors.dim
		end, { maxSize = 24 })
	end
	UI.button(helpPanel, "とじる", UDim2.new(width, 0, 0.12, 0), nextPos(), UI.colors.blue, function()
		helpPanel.Visible = false
	end, { maxSize = 24 })

	toast = UI.label(
		UI.gui,
		"",
		UDim2.new(0.62, 0, 0, 34), -- 幅は画面の 62%（最大 400）。上の帯 3 段（y=8〜94）の下
		UDim2.new(0.5, 0, 0, 100),
		{ anchor = Vector2.new(0.5, 0), color = UI.colors.white, maxSize = 20 }
	)
	local toastLimit = Instance.new("UISizeConstraint")
	toastLimit.MaxSize = Vector2.new(400, 34)
	toastLimit.Parent = toast
	toast.BackgroundTransparency = 0.3
	toast.BackgroundColor3 = UI.colors.dim
	toast.Visible = false
	UI.round(toast, 12)

end

local function applyMode()
	local mode = ClientState.mode
	local lp = Players.LocalPlayer
	local fighting = lp:GetAttribute("FightReady") == true or lp:GetAttribute("StreetReady") == true -- モンコンを着けている間（街のモンコンも・TOWN-002）は、通報だけ残す
	bottomBar.Visible = (mode == "lobby") and not fighting
	helpButton.Visible = (mode == "lobby") and not fighting
	reportButton.Visible = (mode == "lobby")
	showButton.Visible = (mode == "lobby") and not fighting
	if inviteButton then
		inviteButton.Visible = (mode == "lobby") and not fighting
	end
	if mode ~= "lobby" or fighting then
		showPanel.Visible = false -- モンコンを着けたら（試合に入ったら）閉じる
	end
	if mode ~= "lobby" then
		reportPanel.Visible = false
		helpPanel.Visible = false
		if notifyPanel then
			notifyPanel.Visible = false
		end
	end
end

function Hud.init()
	build()
	LockerUI.setNotify(Hud.notice)
	ClientState.ModeChanged:Connect(applyMode)
	-- P2-WAZA-001: 当てたことのある技に目印（★）。目印だけで、使える技は変わらない
	local function refreshMarks(profile)
		local landed = profile and typeof(profile.landed) == "table" and profile.landed or {}
		local mark = Config.SHOW_MOVES.mark or ""
		for id, item in pairs(showButtons) do
			if item.button then
				item.button.Text = landed[id] == true and (mark .. item.name) or item.name
			end
		end
	end
	ClientState.ProfileChanged:Connect(refreshMarks)
	refreshMarks(ClientState.profile)
	-- P2-COMBO-001: コンビノートの中身（サーバーが本人にだけ送る、当てたことのあるコンビの一覧）
	local function refreshCombos(profile)
		if not comboList then
			return
		end
		local comboUi = Config.COMBO_NOTE
		for _, child in ipairs(comboList:GetChildren()) do
			if child:IsA("GuiButton") then
				child:Destroy()
			end
		end
		local list = profile and typeof(profile.combos) == "table" and profile.combos or {}
		local count = 0
		for i, combo in ipairs(list) do
			if i > 40 then
				break
			end
			if typeof(combo) == "table" and typeof(combo.id) == "string" and typeof(combo.name) == "string" and typeof(combo.seq) == "table" then
				local names = {}
				for _, step in ipairs(combo.seq) do
					table.insert(names, CombatMotionConfig.NAMES[step] or "")
				end
				local steps = table.concat(names, comboUi.arrow)
				local label = (combo.secret == true and comboUi.secret_mark or "") .. combo.name
				local comboId = combo.id
				local b = UI.button(comboList, label, UDim2.new(), UDim2.new(), combo.secret == true and UI.colors.red or UI.colors.orange, function()
					showHint.Text = steps
					local now = os.clock()
					if now - lastShow < Config.SHOW_MOVES.INTERVAL then
						return
					end
					lastShow = now
					Remotes.ShowMove:FireServer("combo:" .. comboId) -- 見せるかどうかはサーバーが決める（当てたことのあるコンビだけ）
				end, { maxSize = 18 })
				b.LayoutOrder = i
				count += 1
			end
		end
		comboEmpty.Visible = count == 0
	end
	ClientState.ProfileChanged:Connect(refreshCombos)
	refreshCombos(ClientState.profile)
	Players.LocalPlayer:GetAttributeChangedSignal("FightReady"):Connect(applyMode)
	Players.LocalPlayer:GetAttributeChangedSignal("StreetReady"):Connect(applyMode) -- TOWN-002
	applyMode()

	-- 保存データが届いたら、最初の 1 回だけ一言（案内の続きはサーバーの FightReadyService が送る）
	ClientState.ProfileChanged:Connect(function(profile)
		if not tutorialShown and profile and ClientState.mode == "lobby" then
			tutorialShown = true
			Hud.notice("おかえり！ リングで遊ぼう")
		end
	end)

	local clearPrefix = string.match(Config.SMASH.TEXT.challenge_clear, "^[^%%]*") or "" -- 「お題クリア！」の決まった書き出し
	Remotes.Ui.OnClientEvent:Connect(function(event, data)
		if event == "notice" and typeof(data) == "string" then
			Hud.notice(data)
			if clearPrefix ~= "" and string.find(data, clearPrefix, 1, true) == 1 then
				SoundFx.play("clear") -- SOUND-001: コーチのお題クリア
			end
		end
	end)
end

return Hud
