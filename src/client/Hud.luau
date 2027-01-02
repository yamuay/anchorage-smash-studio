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
local MonthlyMove = require(Shared.MonthlyMove) -- P2-MONTHLY-001
local SoundFx = require(script.Parent.SoundFx)
local Intl = require(script.Parent.Intl) -- INTL-001
local SideMenu = require(script.Parent.SideMenu) -- P2-MOBILE-001
local LangPicker = require(script.Parent.LangPicker) -- I18N-001
local Localizer = require(script.Parent.Localizer) -- I18N-001
local NavGuide = require(script.Parent.NavGuide) -- FIRST-STEPS-001

local Hud = {}

local bottomBar, helpButton, reportButton, reportPanel, helpPanel, toast
local showButton, showPanel -- P1-MOTION-003: 見せる技
local inviteButton -- FRIEND-001: 友だちをよぶ（Config.FRIENDS.ENABLED のときだけ作る）
local lastInvite = -math.huge
local inviteBusy = false -- 判定（CanSendGameInviteAsync は待つ）のあいだは次の押下を受け付けない
local notifyPanel -- P0-SAFETY-003: スタッフに知らせる（Config.REPORT_NOTIFY.ENABLED のときだけ作る）
local targetPanel -- REPORT-CARE-001: 「何のことか」をたずねる板（サーバーの "reportAsk" で出す）
local targetNote -- REPORT-CARE-001: 板の下の 1 行（守ったこと・答えなくてもとどくこと）
local askReason -- 今たずねている種類の id（nil = たずねていない）
local askToken = 0
local askOpenAt = 0 -- 板を出した時刻（os.clock）
local ASK_GUARD = 0.6 -- 秒。種類のボタンを 2 回おした子の 2 回目が、同じ場所の答えに当たらないように
local lastShow = 0
local showHint -- P2-WAZA-001: 技のひとこと
local showButtons = {} -- [技の id] = { button, name }（当てたことのある技に目印を付ける）
local notePage, noteList, noteEmpty, noteHint -- P2-COMBO-001: コンビノート（見せる技パネルの「コンビ」のページ）
local toastToken = 0
local tutorialShown = false

-- HUD-CLEAR-001: お知らせの帯の幅。左に板（コーチのひとこと・ランドマークの話など）が出ているときは、その板にかからない幅にちぢめる
local function fitToast()
	local view = UI.gui.AbsoluteSize
	local want = math.min(view.X * 0.62, 400)
	local mission = UI.gui:GetAttribute("MissionBottom")
	local panel = if type(mission) == "number" then UI.gui:FindFirstChild("SmashTimer") else nil
	if panel and panel:IsA("GuiObject") then
		-- NAV-ARC-001: 大きなミッションのパネルの間は、お知らせ（2.6 秒）をパネルの上にぴったり重ねて出す。
		-- 下に置くと、小さい画面でランクの札・ラッシュの札・「小さく」のボタンにかかるため（Codex A3 P1）
		toast.ZIndex = 4
		toast.BackgroundTransparency = 0
		toast.Size = panel.Size
		toast.Position = panel.Position
		return
	end
	toast.ZIndex = 1
	toast.BackgroundTransparency = 0.3
	local w = UI.widthBesideLeft(want, 1)
	local _, wide = UI.phone()
	local y = UI.noticeY() -- 横向きのスマホは 70（上の帯が 1 段少ない。P2-MOBILE-001）・ほか 100・たて持ちは左上の札の下
	local menuOpen = wide and SideMenu.isOpen()
	if menuOpen then
		-- 横向きでメニューを開いている間は、「通報」の左に 3 列 × 2 段のボタンがならぶ。その下の段に出す
		-- （Codex P2: ボタンが文にかぶった。まん中に置くときも右どなりに置くときも同じ高さ）
		y = SideMenu.TOP + SideMenu.HEIGHT * 2 + SideMenu.GAP + 4
	end
	if w < 160 then
		-- LM-TALK-CLEAR-001: 左の板（横向きのスマホの説明の板は画面のまん中まである）をよけると まん中に置けないときは、
		-- 板の右どなりから右上の「通報」（右から 102＋余白）の手前までに置く（前は 160 のまま まん中に置き、板の右はしに重なった）
		local left = UI.leftPanelRight() + 8
		local right = view.X - 112
		if menuOpen then
			right = view.X - 10 -- ボタンの段の下なので、右のはしまで使える
		end
		local room = right - left
		if room >= 120 then
			w = math.min(want, room)
			toast.Size = UDim2.fromOffset(math.floor(w), 34)
			toast.Position = UDim2.new(0, math.floor(left + w / 2), 0, y)
			return
		end
	end
	toast.Size = UDim2.fromOffset(math.max(160, math.floor(w)), 34)
	toast.Position = UDim2.new(0.5, 0, 0, y)
end

-- NAV-ARC-001: ログイン直後のジムの案内（「ようこそ」の 3 つ）が、「最初のミッション」の文を 5 秒ほどかくさないようにする。
-- 案内の間（属性 NavSteps）は、ミッションと別のことを言う 2 つは出さず、おうちの方へのお知らせの場所は、案内が終わってから 1 回出す
local welcomeLater = false
local targetShown = false
local function holdWelcome(text: string): boolean
	local lp = Players.LocalPlayer
	local panel = Config.NAV_GUIDE and Config.NAV_GUIDE.PANEL
	if not (type(panel) == "table" and panel.ENABLED == true) or lp:GetAttribute("NavSteps") ~= true then
		return false
	end
	local W = Config.SMASH.TEXT
	if text == Config.ONBOARD.GIANT.TEXT.target and type(UI.gui:GetAttribute("MissionBottom")) == "number" then
		-- 体験の間に何度も出るお知らせ。「パンチかキックで」を伝えるため 1 回は出し、あとはパネルの文をかくさない（Codex A6 P1）
		local again = targetShown
		targetShown = true
		return again
	elseif text == W.welcome1 or text == W.welcome1_noprops or text == W.welcome2 then
		return true
	elseif text ~= W.welcome3 then
		return false
	end
	if not welcomeLater then
		welcomeLater = true
		local conn: RBXScriptConnection
		conn = lp:GetAttributeChangedSignal("NavSteps"):Connect(function()
			if lp:GetAttribute("NavSteps") ~= true then
				conn:Disconnect()
				Hud.notice(text)
			end
		end)
	end
	return true
end

function Hud.notice(text)
	toastToken += 1
	local my = toastToken
	toast.Text = text
	fitToast()
	toast.Visible = true
	-- 出ているあいだに左の板が出る・消えることもあるので、0.25 秒ごとに幅を見直す（出ているのは 2.6 秒だけ）
	task.spawn(function()
		while toastToken == my and toast.Visible do
			task.wait(0.25)
			if toastToken == my and toast.Visible then
				fitToast()
			end
		end
	end)
	task.delay(2.6, function()
		if toastToken == my then
			toast.Visible = false
		end
	end)
end

-- REPORT-CARE-001: 「何のことか」の答えを送って、板をとじる（1 回だけ）
local function answerTarget(targetId)
	local reason = askReason
	askReason = nil
	targetPanel.Visible = false
	if reason ~= nil then
		Remotes.ReportNotify:FireServer(reason, targetId) -- 送るのは選択肢の id だけ
	end
end

-- REPORT-CARE-001: サーバーが知らせを受けつけて、たずねてきた。seconds 秒でサーバーが「答えなし」で送るので、板もとじる
local function askTarget(data)
	if not targetPanel or typeof(data) ~= "table" or typeof(data.reason) ~= "string" then
		return
	end
	if ClientState.mode ~= "lobby" then
		Remotes.ReportNotify:FireServer(data.reason, Config.REPORT_NOTIFY.ASK.SKIP) -- もう別の画面（ロッカーなど）。たずねずに送る
		local note = data.note
		if typeof(note) == "string" then
			-- 板を出さないので、守ったこと（モンコンが外れたわけ）は、「送ったよ」のあとにお知らせで伝える
			task.delay(5, function()
				if Players.LocalPlayer:GetAttribute("StreetReady") ~= true then
					Hud.notice(note)
				end
			end)
		end
		return
	end
	askReason = data.reason
	askOpenAt = os.clock()
	askToken += 1
	local my = askToken
	reportPanel.Visible = false
	notifyPanel.Visible = false
	helpPanel.Visible = false
	targetNote.Text = if typeof(data.note) == "string" then data.note else Config.REPORT_NOTIFY.ASK.note
	targetPanel.Visible = true
	task.delay(tonumber(data.seconds) or Config.REPORT_NOTIFY.ASK.SECONDS, function()
		if askToken == my and askReason ~= nil then
			askReason = nil
			targetPanel.Visible = false
		end
	end)
end

-- 「遊び方」: ジムでの遊び方の画面（閉じるボタンつき）
function Hud.tutorial()
	if helpPanel and askReason == nil then -- REPORT-CARE-001: たずねている板と重ねない
		helpPanel.Visible = true
		reportPanel.Visible = false
	end
end

local function build()
	-- 右上に小さなボタン。半透明で、画面のまん中と下は空ける（スマホで試合が見えるように）。
	-- 「通報」のほかは SideMenu に置く（スマホでは「メニュー」にまとまる・P2-MOBILE-001）。
	-- モンコンを着けている間は「通報」だけ残す（通報の案内はいつでも開ける・FR-4.3）
	-- FR-4.3: Roblox 公式の通報（Report）案内（URL・メールなし）。いちばん上＝いつも同じ場所
	local reportUi = Config.REPORT_UI
	reportButton = UI.button(UI.gui, "通報", UDim2.fromOffset(92, 36), UDim2.new(1, -10, 0, 64), Color3.fromRGB(120, 70, 90), function()
		if askReason ~= nil then
			return -- REPORT-CARE-001: たずねている板と重ねない
		end
		reportPanel.Visible = true
		helpPanel.Visible = false
		showPanel.Visible = false
	end, { anchor = Vector2.new(1, 0), maxSize = 18 })
	reportButton.BackgroundTransparency = 0.2
	reportButton.Name = "ReportButton"
	helpButton = SideMenu.add("遊び方", 2, Color3.fromRGB(90, 95, 120), function()
		-- E2E-FIX-003: もう一度おすと閉じる（「見せる技」と同じ。公開版の Player で、開いたまま閉じられなかった）
		if helpPanel.Visible then
			helpPanel.Visible = false
		else
			Hud.tutorial()
		end
		showPanel.Visible = false
	end)
	bottomBar = SideMenu.add("ロッカー", 3, UI.colors.blue, function()
		showPanel.Visible = false
		LockerUI.open()
	end)
	-- P1-MOTION-003: 見せる技（試合の外で、技の動きだけを見せる）
	local showUi = Config.SHOW_MOVES
	showButton = SideMenu.add(showUi.button, 4, UI.colors.orange, function()
		showPanel.Visible = not showPanel.Visible
		if notePage then
			notePage.Visible = false -- 開いたときは、いつも技のページから
		end
		reportPanel.Visible = false
		helpPanel.Visible = false
	end)
	-- FRIEND-001: 友だちをよぶ。Roblox 公式のさそう画面を開くだけ（相手えらびと送信は Roblox の画面の中。ここでは名前も相手も受け取らない）
	local friendsUi = Config.FRIENDS
	if friendsUi ~= nil and friendsUi.ENABLED == true then
		inviteButton = SideMenu.add(friendsUi.button, 5, UI.colors.green, function()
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
				if not (inviteButton and SideMenu.isWanted(inviteButton)) then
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
	UI.label(showPanel, showUi.title, UDim2.new(1, -16, 0.1, 0), UDim2.new(0, 8, 0.012, 0), { maxSize = 22 })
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
			-- INTL-001: 英語の人には、技の名前の下に英語をそえる（目印の★をつけなおしても残るように、名前の側に入れる）
			local label = Intl.withMove(entry.name, entry.id, "\n")
			showButtons[entry.id] = { button = nil, name = label }
			showButtons[entry.id].button = UI.button(showPanel, label, UDim2.new(0.31, 0, pitch * 0.88, 0), UDim2.new(0.02 + col * 0.325, 0, 0.2 + row * pitch, 0), entry.color, function()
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
	-- P2-COMBO-001: コンビノート。当てたことのあるコンビだけを出す（まだのコンビは、わくも「？」も出さない。数も出さない）。
	-- 中身はサーバーが本人にだけ送る一覧（ClientState.profile.combos）。ほかの子のノートを見る操作は無い
	local noteUi = showUi.NOTE
	local noteOn = noteUi ~= nil and Config.SMASH.COMBO.ENABLED == true
	UI.button(showPanel, showUi.close, UDim2.new(noteOn and 0.44 or 0.4, 0, 0.11, 0), UDim2.new(noteOn and 0.53 or 0.3, 0, 0.875, 0), UI.colors.dim, function()
		showPanel.Visible = false
	end, { maxSize = 22 })
	if noteOn then
		UI.button(showPanel, noteUi.button, UDim2.new(0.44, 0, 0.11, 0), UDim2.new(0.03, 0, 0.875, 0), UI.colors.orange, function()
			notePage.Visible = true
		end, { maxSize = 22 })
		-- 技のページの上に重ねる 1 まい（同じ大きさ・同じ色。下の技のボタンは押せなくなる）
		notePage = UI.frame(showPanel, UDim2.fromScale(1, 1), UDim2.new(), UI.colors.panel, { radius = 16 })
		notePage.Name = "ComboNote"
		notePage.Visible = false
		notePage.ZIndex = 2
		UI.label(notePage, noteUi.title, UDim2.new(1, -16, 0.1, 0), UDim2.new(0, 8, 0.012, 0), { maxSize = 22 }).ZIndex = 2
		noteHint = UI.label(notePage, noteUi.hint, UDim2.new(1, -16, 0.075, 0), UDim2.new(0, 8, 0.115, 0), { maxSize = 18, color = UI.colors.blue })
		noteHint.ZIndex = 2
		noteEmpty = UI.label(notePage, noteUi.empty, UDim2.new(1, -32, 0.3, 0), UDim2.new(0, 16, 0.35, 0), { maxSize = 22, color = UI.colors.ink })
		noteEmpty.ZIndex = 2
		noteList = Instance.new("ScrollingFrame")
		noteList.Name = "List"
		noteList.BackgroundTransparency = 1
		noteList.BorderSizePixel = 0
		noteList.Size = UDim2.new(1, -16, 0.655, 0)
		noteList.Position = UDim2.new(0, 8, 0.2, 0)
		noteList.CanvasSize = UDim2.new()
		noteList.AutomaticCanvasSize = Enum.AutomaticSize.Y
		noteList.ScrollingDirection = Enum.ScrollingDirection.Y
		noteList.ScrollBarThickness = 6
		noteList.ZIndex = 2
		noteList.Parent = notePage
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 8)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = noteList
		local pad = Instance.new("UIPadding") -- ボタンの白いふちが切れないように
		pad.PaddingTop = UDim.new(0, 4)
		pad.PaddingBottom = UDim.new(0, 4)
		pad.PaddingLeft = UDim.new(0, 4)
		pad.PaddingRight = UDim.new(0, 10)
		pad.Parent = noteList
		UI.button(notePage, noteUi.back, UDim2.new(0.44, 0, 0.11, 0), UDim2.new(0.03, 0, 0.875, 0), UI.colors.orange, function()
			notePage.Visible = false
		end, { maxSize = 22 }).ZIndex = 2
		UI.button(notePage, showUi.close, UDim2.new(0.44, 0, 0.11, 0), UDim2.new(0.53, 0, 0.875, 0), UI.colors.dim, function()
			showPanel.Visible = false
		end, { maxSize = 22 }).ZIndex = 2
	end

	reportPanel = UI.frame(
		UI.gui,
		UDim2.fromOffset(500, 300),
		UDim2.fromScale(0.5, 0.48),
		UI.colors.panel,
		{ anchor = Vector2.new(0.5, 0.5), radius = 16 }
	)
	UI.stroke(reportPanel, UI.colors.gold, 4)
	reportPanel.Name = "ReportPanel" -- RUSH-TEAM-001: ラッシュの「いっしょに」のお知らせが、通報の板を開いている間は出ないように名前を付ける（RushHud が見る）
	reportPanel.Visible = false
	reportPanel.ZIndex = 10 -- あとから作られる小さな帯（しっぽ取りの砂時計など）より手前に出す
	UI.label(reportPanel, reportUi.title, UDim2.new(1, -20, 0, 44), UDim2.fromOffset(10, 10), { maxSize = 32 })
	-- 字は濃い色（板はクリーム色なので、白い字は読めなかった・TOWN-TAIL-003 の Studio 確認 2026-12-06）
	UI.label(reportPanel, reportUi.sub, UDim2.new(1, -20, 0, 28), UDim2.fromOffset(10, 52), { maxSize = 22, color = UI.colors.ink })
	local y = 88
	for _, line in ipairs(reportUi.steps) do
		UI.label(reportPanel, line, UDim2.new(1, -24, 0, 26), UDim2.fromOffset(12, y), { maxSize = 22, color = UI.colors.ink })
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

	-- REPORT-CARE-001: 「何のことか」。種類を送ったあと、サーバーが受けつけた時だけ出す。答えは id だけ送る。
	-- とじる・時間切れでも、知らせは「答えなし」でとどく（「まちがえておした」だけ送らない）
	if notifyOn and notifyUi.ASK.ENABLED == true then
		local askUi = notifyUi.ASK
		targetPanel = UI.frame(UI.gui, UDim2.new(0.7, 0, 0.88, 0), UDim2.fromScale(0.5, 0.5), UI.colors.panel, { anchor = Vector2.new(0.5, 0.5), radius = 16 })
		local targetLimit = Instance.new("UISizeConstraint")
		targetLimit.MaxSize = Vector2.new(440, 320)
		targetLimit.Parent = targetPanel
		UI.stroke(targetPanel, UI.colors.gold, 4)
		targetPanel.Visible = false
		targetPanel.Name = "ReportTarget"
		targetPanel.ZIndex = 10 -- 通報の板と同じ（あとから作られる帯より手前）
		UI.label(targetPanel, askUi.title, UDim2.new(1, -20, 0.11, 0), UDim2.new(0, 10, 0.02, 0), { maxSize = 28 })
		UI.label(targetPanel, askUi.sub, UDim2.new(1, -20, 0.08, 0), UDim2.new(0, 10, 0.13, 0), { maxSize = 20, color = UI.colors.blue })
		for i, target in ipairs(askUi.TARGETS) do
			local color = if target.id == askUi.CANCEL then UI.colors.dim else UI.colors.blue
			UI.button(targetPanel, target.label, UDim2.new(0.9, 0, 0.115, 0), UDim2.new(0.05, 0, 0.22 + (i - 1) * 0.135, 0), color, function()
				if os.clock() - askOpenAt >= ASK_GUARD then
					answerTarget(target.id)
				end
			end, { maxSize = 22 })
		end
		targetNote = UI.label(targetPanel, askUi.note, UDim2.new(1, -20, 0.115, 0), UDim2.new(0, 10, 0.745, 0), { maxSize = 18, color = UI.colors.ink })
		UI.button(targetPanel, askUi.close, UDim2.new(0.4, 0, 0.11, 0), UDim2.new(0.3, 0, 0.87, 0), UI.colors.dim, function()
			answerTarget(askUi.SKIP)
		end, { maxSize = 22 })
	end

	-- 遊び方（Config.HELP_UI）
	local helpUi = Config.HELP_UI
	-- 画面の割合で組む（スマホの横向きでも各行が読める）。幅 680・高さ 360 まで
	helpPanel = UI.frame(
		UI.gui,
		UDim2.new(0.82, 0, 0.9, 0),
		UDim2.fromScale(0.5, 0.5),
		UI.colors.panel,
		{ anchor = Vector2.new(0.5, 0.5), radius = 16 }
	)
	local helpLimit = Instance.new("UISizeConstraint")
	helpLimit.MaxSize = Vector2.new(680, 360) -- PLAY-REVIEW-001: 行の字の大きさをそろえたので、横を 520 → 680 に広げて、そろえた字を小さくしすぎない（PC の窓だけ広がる）
	helpLimit.Parent = helpPanel
	UI.stroke(helpPanel, UI.colors.gold, 4)
	helpPanel.Visible = false
	-- あとから作られる小さな帯より手前に出す（r369 の確認: しっぽ取りの砂時計が「遊び方」の字に重なっていた）
	helpPanel.ZIndex = 10
	-- E2E-FIX-003: パソコンの小さな窓では、右上のボタンの列（右から 102）と重なっていた。
	-- パソコン・タブレットは、左右にボタンの列の幅だけあけて、まん中に置く（スマホはボタンが「メニュー」にまとまるので今までどおり）
	UI.onLayout(function()
		local phone = UI.phone()
		local side = phone and 0 or (SideMenu.RIGHT + SideMenu.WIDTH + SideMenu.GAP + 4)
		helpPanel.Size = phone and UDim2.new(0.82, 0, 0.9, 0) or UDim2.new(1, -2 * side, 0.9, 0)
	end)
	-- I18N-001: 題の右に言語えらびのボタン（題は左に寄せて 6 割の幅）
	UI.label(helpPanel, helpUi.title, UDim2.new(Localizer.enabled() and 0.6 or 0.85, -10, 0.09, 0), UDim2.new(0, 10, 0.015, 0), { maxSize = 30 })
	LangPicker.attach(helpPanel, UDim2.new(0.36, 0, 0.08, 0), UDim2.new(0.62, 0, 0.02, 0))
	-- TOWN-REALMAP-001: 地図どおりの街を出している時は、いちばん下に出典の 2 行を出す。その分、上の行とボタンを少しつめる（並べるのは下の arrange）
	local credits, helpButtons = {}, {}
	for i, text in ipairs(helpUi.credits) do
		local label = UI.label(helpPanel, text, UDim2.new(1, -24, 0.048, 0), UDim2.new(0, 12, 0.895 + (i - 1) * 0.048, 0), { maxSize = 14, color = UI.colors.ink })
		label.Visible = false -- 今までの街では出さない
		table.insert(credits, label)
	end
	local pitch = math.min(0.125, 0.63 / #helpUi.lines) -- 行が増えても、下の注意書き（0.745〜）に重ならない
	local helpLines = {}
	for i, line in ipairs(helpUi.lines) do
		table.insert(helpLines, UI.label(helpPanel, line, UDim2.new(1, -24, pitch, 0), UDim2.new(0, 12, 0.11 + (i - 1) * pitch, 0), { maxSize = 20, color = UI.colors.ink }))
	end
	UI.sameTextSize(helpLines, 20) -- PLAY-REVIEW-001: 長い行だけ字が小さくなり、行ごとに大きさがばらばらだった
	local helpNote = UI.label(helpPanel, helpUi.note, UDim2.new(1, -24, 0.09, 0), UDim2.new(0, 12, 0.745, 0), { maxSize = 20, color = UI.colors.blue })
	-- SOUND-001: 「音：ON／OFF」（音が入っているときだけ出す。この回の遊びのあいだだけ覚える）
	-- P2-FINISH-001: 「光の演出：ON／OFF」（同じ形・保存しない）。下の段にボタンを横にならべる（2 つか 3 つ）
	local soundOn = SoundFx.available()
	local lightOn = Config.SMASH.FINISH.ENABLED
	local easyOn = Config.SMASH.EASY.ENABLED -- P2-EASY-001
	local count = 1 + (soundOn and 1 or 0) + (lightOn and 1 or 0) + (easyOn and 1 or 0)
	local width = count == 4 and 0.22 or (count == 3 and 0.3 or 0.4)
	local lefts = count == 4 and { 0.02, 0.265, 0.51, 0.755 } or (count == 3 and { 0.03, 0.35, 0.67 } or (count == 2 and { 0.06, 0.54 } or { 0.3 }))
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
		table.insert(helpButtons, soundButton)
	end
	if lightOn then
		local lightText = Config.SMASH.FINISH.TEXT
		local lightButton
		lightButton = UI.button(helpPanel, lightText.light_on, UDim2.new(width, 0, 0.12, 0), nextPos(), UI.colors.green, function()
			ClientState.setLightFx(not ClientState.lightFx)
			lightButton.Text = ClientState.lightFx and lightText.light_on or lightText.light_off
			lightButton.BackgroundColor3 = ClientState.lightFx and UI.colors.green or UI.colors.dim
		end, { maxSize = 24 })
		table.insert(helpButtons, lightButton)
	end
	if easyOn then
		-- P2-EASY-001: 「かんたん：ON／OFF」（技のボタン 3 つ ⇔ れんぞくボタン 1 つ）
		local easyText = Config.SMASH.EASY.TEXT
		local easyButton
		easyButton = UI.button(helpPanel, easyText.toggle_off, UDim2.new(width, 0, 0.12, 0), nextPos(), UI.colors.dim, function()
			ClientState.setEasy(not ClientState.easy)
			easyButton.Text = ClientState.easy and easyText.toggle_on or easyText.toggle_off
			easyButton.BackgroundColor3 = ClientState.easy and UI.colors.green or UI.colors.dim
		end, { maxSize = 24 })
		table.insert(helpButtons, easyButton)
	end
	table.insert(helpButtons, UI.button(helpPanel, "とじる", UDim2.new(width, 0, 0.12, 0), nextPos(), UI.colors.blue, function()
		helpPanel.Visible = false
	end, { maxSize = 24 }))
	local function arrange()
		local live = workspace:GetAttribute("RealMapLive") == true
		local noteY = if live then 0.7 else 0.745
		local step = math.min(0.125, (noteY - 0.115) / #helpUi.lines)
		for _, label in ipairs(credits) do
			label.Visible = live
		end
		local towns = workspace:GetAttribute("RealLinkTowns") -- EXPAND-AREAS-003（RealConnected が書く）
		if type(towns) == "number" and towns > 0 then
			credits[2].Text = helpUi.credit_towns
		end
		for i, label in ipairs(helpLines) do
			label.Size = UDim2.new(1, -24, step, 0)
			label.Position = UDim2.new(0, 12, 0.11 + (i - 1) * step, 0)
		end
		helpNote.Size = UDim2.new(1, -24, if live then 0.07 else 0.09, 0)
		helpNote.Position = UDim2.new(0, 12, noteY, 0)
		for _, b in ipairs(helpButtons) do
			b.Size = UDim2.new(b.Size.X.Scale, b.Size.X.Offset, if live then 0.11 else 0.12, 0)
			b.Position = UDim2.new(b.Position.X.Scale, b.Position.X.Offset, if live then 0.778 else 0.855, 0)
		end
	end
	if workspace:GetAttribute("RealMapLive") == true then
		arrange()
	end
	workspace:GetAttributeChangedSignal("RealMapLive"):Connect(arrange) -- 街があとから出た時
	workspace:GetAttributeChangedSignal("RealLinkTowns"):Connect(arrange)

	toast = UI.label(
		UI.gui,
		"",
		UDim2.new(0.62, 0, 0, 34), -- 幅は画面の 62%（最大 400）。上の帯 3 段（y=8〜94）の下
		UDim2.new(0.5, 0, 0, 100),
		{ anchor = Vector2.new(0.5, 0), color = UI.colors.white, maxSize = 20 }
	)
	local toastLimit = Instance.new("UISizeConstraint")
	toastLimit.MaxSize = Vector2.new(460, 64) -- ふつうは 400×34（fitToast）。ミッションのパネルに重ねる時だけ大きい
	toastLimit.Parent = toast
	toast.BackgroundTransparency = 0.3
	toast.BackgroundColor3 = UI.colors.dim
	toast.Visible = false
	toast.Name = "Notice" -- HUD-CLEAR-001: 上の帯の下の大きな字（UI.placeBanner）が、この帯と重ならないように見つける
	UI.round(toast, 12)
	UI.onLayout(fitToast)
	UI.gui:GetAttributeChangedSignal("MissionBottom"):Connect(fitToast) -- NAV-ARC-001
	SideMenu.onChanged(fitToast) -- メニューを開いたり閉じたりしたら置き直す
	UI.onTalk(function() -- LM-TALK-CLEAR-001: 出ている間に説明の板が開いたり閉じたりしたら、置き直す
		task.defer(fitToast)
	end)
end

local function applyMode()
	local mode = ClientState.mode
	local lp = Players.LocalPlayer
	local fighting = lp:GetAttribute("FightReady") == true or lp:GetAttribute("StreetReady") == true -- モンコンを着けている間（街のモンコンも・TOWN-002）は、通報だけ残す
	SideMenu.setWanted(bottomBar, (mode == "lobby") and not fighting)
	SideMenu.setWanted(helpButton, (mode == "lobby") and not fighting)
	reportButton.Visible = (mode == "lobby")
	SideMenu.setWanted(showButton, (mode == "lobby") and not fighting)
	if inviteButton then
		SideMenu.setWanted(inviteButton, (mode == "lobby") and not fighting)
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
		if targetPanel and askReason ~= nil then
			answerTarget(Config.REPORT_NOTIFY.ASK.SKIP) -- REPORT-CARE-001: 画面が変わる時は、答えなしで送る
		end
	end
end

function Hud.init()
	build()
	LockerUI.setNotify(Hud.notice)
	ClientState.ModeChanged:Connect(applyMode)
	-- P2-WAZA-001: 当てたことのある技に目印（★）。目印だけで、使える技は変わらない
	-- P2-MONTHLY-001: 今月の技のボタンの前に小さく「今月」。今月の技はサーバーが決めた属性を読むだけ（自分の時計では決めない）
	local monthlyCfg = Config.MONTHLY_MOVE
	local function refreshMarks(profile)
		local landed = profile and typeof(profile.landed) == "table" and profile.landed or {}
		local mark = Config.SHOW_MOVES.mark or ""
		local monthly = MonthlyMove.published()
		local tag = monthlyCfg and monthlyCfg.tag or ""
		for id, item in pairs(showButtons) do
			if item.button then
				local text = landed[id] == true and (mark .. item.name) or item.name
				if monthly ~= nil and id == monthly and tag ~= "" then
					text = tag .. "・" .. text
				end
				item.button.Text = text
			end
		end
	end
	ClientState.ProfileChanged:Connect(refreshMarks)
	refreshMarks(ClientState.profile)
	-- P2-COMBO-001: コンビノートの中身を作り直す。サーバーが送った一覧（当てたことのあるコンビだけ）をそのまま並べる
	local function refreshNote(profile)
		if not noteList then
			return
		end
		for _, child in ipairs(noteList:GetChildren()) do
			if child:IsA("GuiButton") or child:GetAttribute("TownCall") == true then
				child:Destroy()
			end
		end
		local noteUi = Config.SHOW_MOVES.NOTE
		local list = profile and typeof(profile.combos) == "table" and profile.combos or {}
		local shown = 0
		for _, entry in ipairs(list) do
			if shown >= 40 then
				break
			end
			-- 形を確かめる（id と名前は短い文字列・並びは知っている技の id だけ）
			local okEntry = typeof(entry) == "table"
				and typeof(entry.id) == "string"
				and #entry.id <= 40
				and typeof(entry.name) == "string"
				and utf8.len(entry.name) ~= nil
				and utf8.len(entry.name) <= 40
				and typeof(entry.steps) == "table"
			local steps = {}
			if okEntry then
				for _, step in ipairs(entry.steps) do
					local stepName = typeof(step) == "string" and CombatMotionConfig.CLASS_OF[step] ~= nil and CombatMotionConfig.NAMES[step] or nil
					if not stepName or #steps >= 4 then
						okEntry = false
						break
					end
					table.insert(steps, stepName)
				end
			end
			if okEntry and #steps >= 2 then
				shown += 1
				local secret = entry.secret == true
				local title = secret and ("［" .. noteUi.secret .. "］" .. entry.name) or entry.name
				local id = entry.id
				local b = UI.button(noteList, title .. "\n" .. table.concat(steps, noteUi.step_join), UDim2.new(1, 0, 0, 50), nil, secret and Color3.fromRGB(150, 90, 200) or UI.colors.orange, function()
					local now = os.clock()
					if now - lastShow < Config.SHOW_MOVES.INTERVAL then
						return
					end
					lastShow = now
					Remotes.ShowMove:FireServer(id) -- 見せるかどうかはサーバーが決める（当てたことのあるコンビだけ・試合の外だけ・当たりなし）
				end, { maxSize = 18 })
				b.LayoutOrder = shown
				b.ZIndex = 2
			end
		end
		-- TOWN-004: コンビの下に「街のかけ声」。聞いたことのあるかけ声だけ（サーバーが本人にだけ送る一覧）。
		-- まだの地区は、わくも「？」も出さない。押せない（字だけ。どこでも出せる動きにしない）
		local callsCfg = Config.FUKUOKA_TOWN.CALLS
		local calls = callsCfg and callsCfg.ENABLED and profile and typeof(profile.calls) == "table" and profile.calls or {}
		local heard = 0
		for _, entry in ipairs(calls) do
			if heard >= 12 then
				break
			end
			-- 形を確かめる（地区の名前とかけ声は、短い文字列だけ）
			local okEntry = typeof(entry) == "table"
				and typeof(entry.name) == "string"
				and utf8.len(entry.name) ~= nil
				and utf8.len(entry.name) <= 20
				and typeof(entry.call) == "string"
				and entry.call ~= ""
				and utf8.len(entry.call) ~= nil
				and utf8.len(entry.call) <= 40
			if okEntry then
				if heard == 0 then
					local head = UI.label(noteList, callsCfg.TEXT.note_title, UDim2.new(1, 0, 0, 26), nil, { maxSize = 20, color = UI.colors.blue })
					head:SetAttribute("TownCall", true)
					head.LayoutOrder = 100
					head.ZIndex = 2
				end
				heard += 1
				local row = UI.label(noteList, entry.name .. "\n" .. entry.call, UDim2.new(1, 0, 0, 50), nil, { maxSize = 18, color = UI.colors.ink })
				row:SetAttribute("TownCall", true)
				row.BackgroundTransparency = 0
				row.BackgroundColor3 = Color3.fromRGB(255, 236, 200)
				UI.round(row, 14)
				row.LayoutOrder = 100 + heard
				row.ZIndex = 2
			end
		end
		noteEmpty.Visible = shown == 0 and heard == 0
		noteHint.Visible = shown > 0
	end
	ClientState.ProfileChanged:Connect(refreshNote)
	refreshNote(ClientState.profile)
	if monthlyCfg then
		ReplicatedStorage:GetAttributeChangedSignal(monthlyCfg.ATTRIBUTE or "MonthlyMove"):Connect(function()
			refreshMarks(ClientState.profile)
		end)
	end
	Players.LocalPlayer:GetAttributeChangedSignal("FightReady"):Connect(applyMode)
	Players.LocalPlayer:GetAttributeChangedSignal("StreetReady"):Connect(applyMode) -- TOWN-002
	applyMode()

	-- 保存データが届いたら、最初の 1 回だけ一言（案内の続きはサーバーの FightReadyService が送る）
	ClientState.ProfileChanged:Connect(function(profile)
		if not tutorialShown and profile and ClientState.mode == "lobby" then
			tutorialShown = true
			-- ONBOARD-30S-001: はじめての人（introSeen が false）には「おかえり」と言わない。
			-- もうモンコンを着けている（練習・試合へ向かっている）ときも出さない（Codex P3）
			local returning = profile.introSeen == true or (typeof(profile.clears) == "number" and profile.clears > 0)
			if returning and Players.LocalPlayer:GetAttribute("FightReady") ~= true then
				-- FIRST-STEPS-001: 赤い矢印の案内が出る時は、リングではなく矢印の方へさそう
				Hud.notice(if NavGuide.stepping() then Config.NAV_GUIDE.TEXT.back else "おかえり！ リングで遊ぼう")
			end
		end
	end)

	local clearPrefix = string.match(Config.SMASH.TEXT.challenge_clear, "^[^%%]*") or "" -- 「お題クリア！」の決まった書き出し
	Remotes.Ui.OnClientEvent:Connect(function(event, data)
		if event == "reportAsk" then
			askTarget(data) -- REPORT-CARE-001
		elseif event == "notice" and typeof(data) == "string" and holdWelcome(data) then
			return
		elseif event == "notice" and typeof(data) == "string" then
			Hud.notice(data)
			if clearPrefix ~= "" and string.find(data, clearPrefix, 1, true) == 1 then
				SoundFx.play("clear") -- SOUND-001: コーチのお題クリア
			end
		end
	end)
end

return Hud
