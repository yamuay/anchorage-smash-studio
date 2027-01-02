-- SMASH-RUSH-001: 「ドカーン・ラッシュ」の残りの秒と点（本人の画面だけ・左上のランクの札のすぐ下の 1 行）。
-- 出す・消す・点はサーバーの知らせ（Remotes.Ui の "rush": { s = "run" | "end" | "invite" | "off", left, score, best, hold, team }）で決まる。
-- クライアントからは何も送らない。残りの秒は、知らせが届いた時からこの画面で数える（見た目だけ。終わりを決めるのはサーバー）
-- RUSH-PEAK-001: "run" に stars（サーバーが数えた、自分でこわしたビル・乗り物の数）が付いている間は、札の右に星を PEAK.STARS こ出して、その数だけ光らせる。
-- STARS こ目になった時だけ歓声（cheer）を 1 回。"end" に full が付いている時（時間いっぱいまで続けた回）だけゴング（bell）。点めつ・ゆれはなし
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.UI)
local SoundFx = require(script.Parent.SoundFx)

local R = Config.SMASH_RUSH
local T = R and R.TEXT
local P = R and R.PEAK -- RUSH-PEAK-001
local PEAK_ON = type(P) == "table" and P.ENABLED == true and type(P.STARS) == "number" and P.STARS >= 1
local STARS = if PEAK_ON then math.clamp(math.floor(P.STARS), 1, 5) else 0
-- RUSH-STAGE-001: 秒が 0 になっても始まらない時は「ステージ○ まで 0秒」のまま待つ（サーバーが始めれば "run"・やめれば "off" が来る・Codex A3 P3）。
-- どちらも届かなかった時だけ、この秒のあと「次のビルで もう1回」にもどす
local NEXT_WAIT = 4 -- サーバーの期限（STAGE.WAIT 3 秒＋見回り）より少し長く。結果の札が消える（RESULT 10 秒）より前
local STAR_W = if PEAK_ON and type(P.STAR_W) == "number" then P.STAR_W else 78
local STAR_OFF = Color3.fromRGB(190, 190, 200) -- まだ光っていない星

local RushHud = {}

local W, H = 250, 30
local root, label, scale = nil, nil, nil
local endAt = nil -- 回の間: 終わる時（この画面の時計）
local hideAt = nil -- 結果を出している間: 消す時
local score, best = 0, 0
local team = nil -- RUSH-TEAM-001: 2 人以上が同時にラッシュ中の間だけ、みんなの点の合計（サーバーの知らせ）
local W_TEAM = 340 -- 「みんなで ○点」も出す間の札のはば
local W_INVITE = 380 -- 「いっしょに」のお知らせを出す間の札のはば
local wantW = W -- 今ほしい札のはば（画面からはみ出す時は place がちぢめる）
local inviteOn = false -- 今、札に出ているのが「いっしょに」のお知らせ
local shownText = nil -- 字を書きかえるのは中身が変わったときだけ（訳の置きかえと毎コマ取り合わない）
-- RUSH-PEAK-001
local starBox = nil -- 札の右の星の入れ物
local starLabels = {}
local stars = nil -- 今の回の光っている星の数（nil = 星を出さない）
local cheered = false -- 今の回で歓声を鳴らしたか（同じ回で 2 回鳴らさない）
local cheerAt = -math.huge -- RUSH-STAGE-001: 星の歓声を鳴らした時（クリアの歓声を重ねないのは、そのすぐあとだけ）
-- RUSH-STAGE-001: サーバーの知らせに付いて来る（STAGE が OFF なら付いて来ない＝前と同じ札）
local stage = nil -- 回の間: 今のステージの番号
local goal = nil -- RUN-10MIN-001: 回の間: 今の目標 { kind, have, need }（たっせいしたあと・RUN が OFF なら nil ＝ 点の札）
local nextStage, nextAt = nil, nil -- 回のあと: 次に遊ぶステージの番号と、それがひとりでに始まる時（この画面の時計）

-- ランクの札（RankHud）が出ていれば そのすぐ下、なければ上の帯の下の左はし
local function place()
	if not root then
		return
	end
	local gui = UI.gui
	local rank = gui:FindFirstChild("RankHud")
	local x, y, k = 10, UI.bandY(), 1
	if rank and rank:IsA("GuiObject") and rank.Visible then
		x = rank.AbsolutePosition.X - gui.AbsolutePosition.X
		y = rank.AbsolutePosition.Y - gui.AbsolutePosition.Y + rank.AbsoluteSize.Y + 4
		local rs = rank:FindFirstChildOfClass("UIScale")
		k = rs and rs.Scale or 1
	else
		k = if UI.phone() then 0.8 else 1
	end
	-- 画面の右へはみ出さない（Codex P2: せまい窓でも札の全部が見える。字は札に合わせて小さくなる）
	local room = (gui.AbsoluteSize.X - x - 6) / math.max(k, 0.01)
	-- 1 人の札（はば W）は前のまま。広げる札（みんなで・お知らせ）だけ、画面のはばを上限にする（Codex P2）
	local width = if wantW > W then math.min(wantW, math.max(room, 60)) else W
	-- NAV-ARC-001: 大きなミッションのパネルと横に重なる時（たて画面のスマホ・せまい窓）は、その下に置く
	-- RUSH-PEAK-001（Codex A1 P2）: 星を出している間は、星の分だけ広がった札のはばで重なりを見る（星がない時は前と同じ W）
	local mission = gui:GetAttribute("MissionBottom")
	local panel = gui:FindFirstChild("SmashTimer")
	local checkW = if stars ~= nil then width else W
	if type(mission) == "number" and panel and panel:IsA("GuiObject") and x + checkW * k > panel.Position.X.Offset - panel.Size.X.Offset / 2 then
		y = math.max(y, mission)
	end
	root.Position = UDim2.fromOffset(x, y)
	scale.Scale = k
	if type(mission) == "number" and gui.AbsoluteSize.X <= gui.AbsoluteSize.Y then
		-- NAV-ARC-001: たて向きでパネルの下に置く間は、まん中の「大きく」のボタンの左まで（Codex A6 P1）
		width = math.min(width, math.max((gui.AbsoluteSize.X / 2 - 4 - x) / math.max(k, 0.01), 60))
	end
	root.Size = UDim2.fromOffset(width, H)
end

local function build()
	root = UI.frame(UI.gui, UDim2.fromOffset(W, H), UDim2.fromOffset(10, UI.bandY()), UI.colors.panel, { radius = 10, transparency = 0.1 })
	root.Name = "RushHud"
	root.Visible = false
	root.Active = false
	UI.stroke(root, UI.colors.orange, 2)
	scale = Instance.new("UIScale")
	scale.Parent = root
	label = UI.label(root, "", UDim2.new(1, -12, 1, -4), UDim2.fromOffset(6, 2), { color = UI.colors.ink, maxSize = 20 })
	if PEAK_ON then
		-- RUSH-PEAK-001: 札の右はしに星。字の行とは重ならない（星を出す間は字の行を STAR_W だけちぢめる）
		starBox = Instance.new("Frame")
		starBox.Name = "RushStars"
		starBox.BackgroundTransparency = 1
		starBox.AnchorPoint = Vector2.new(1, 0)
		starBox.Size = UDim2.new(0, STAR_W - 4, 1, -4)
		starBox.Position = UDim2.new(1, -4, 0, 2)
		starBox.Visible = false
		starBox.Parent = root
		for i = 1, STARS do
			local star = UI.label(starBox, "★", UDim2.new(1 / STARS, 0, 1, 0), UDim2.new((i - 1) / STARS, 0, 0, 0), { color = STAR_OFF, maxSize = 22 })
			star.Name = "Star" .. i
			starLabels[i] = star
		end
	end
	UI.onLayout(place)
	UI.gui:GetAttributeChangedSignal("MissionBottom"):Connect(place) -- NAV-ARC-001
end

local function setText(text: string)
	if text ~= shownText then
		shownText = text
		label.Text = text
	end
end

-- RUSH-PEAK-001: 星を出す・消す・光らせる（n = nil で消す）
local function setStars(n: number?)
	stars = n
	if not starBox then
		return
	end
	local on = n ~= nil
	starBox.Visible = on
	label.Size = if on then UDim2.new(1, -12 - STAR_W, 1, -4) else UDim2.new(1, -12, 1, -4)
	for i, star in ipairs(starLabels) do
		star.TextColor3 = if on and i <= (n :: number) then UI.colors.gold else STAR_OFF
	end
end

local function hide()
	endAt, hideAt = nil, nil
	stage, nextStage, nextAt, goal = nil, nil, nil, nil
	inviteOn = false
	setStars(nil)
	if root then
		root.Visible = false
	end
end

-- RUSH-TEAM-001: 「いっしょに」のお知らせを出してよい時。ランクの札が出ていて（＝そのすぐ下の決まった場所に置ける）、
-- ランクの板・通報の板・「スタッフに知らせる」の板を開いていない時だけ（Codex P1: ほかの画面と重ねない）
local INVITE_BLOCK = { "RankPanel", "ReportPanel", "ReportNotify", "ReportTarget" }
local function inviteOk(): boolean
	local rank = UI.gui:FindFirstChild("RankHud")
	if not (rank and rank:IsA("GuiObject") and rank.Visible) then
		return false
	end
	for _, name in ipairs(INVITE_BLOCK) do
		local p = UI.gui:FindFirstChild(name)
		if p and p:IsA("GuiObject") and p.Visible then
			return false
		end
	end
	return true
end

local function onRush(data)
	if type(data) ~= "table" then
		return
	end
	if data.s == "off" then
		hide()
		return
	end
	if data.s == "picked" then
		-- RUN-10MIN-001: パワーをえらんだので、次のステージまでの秒が短くなった。札はそのまま
		local seconds = tonumber(data.nextIn)
		if nextAt ~= nil and seconds then
			nextAt = os.clock() + math.clamp(seconds, 0, 30)
		end
		return
	end
	if not root then
		build()
	end
	score = math.max(0, math.floor(tonumber(data.score) or 0))
	best = math.max(0, math.floor(tonumber(data.best) or 0))
	local now = os.clock()
	if data.s == "run" or data.s == "end" then
		inviteOn = false
	end
	if data.s == "run" then
		local t = tonumber(data.team)
		team = if t and t > 0 and type(T.hud_team) == "string" then math.floor(t) else nil
		-- RUSH-PEAK-001: 回の外から "run" が来た＝新しい回。歓声をもう一度鳴らせるようにする
		if endAt == nil then
			cheered = false
		end
		local n = if PEAK_ON then tonumber(data.stars) else nil
		if n then
			n = math.clamp(math.floor(n), 0, STARS)
			if n >= STARS and not cheered then
				cheered = true
				cheerAt = now
				SoundFx.play("cheer") -- STARS こ目の時だけ 1 回（ゴングは鳴らさない・ラッシュは続く）
			end
		end
		setStars(n)
		wantW = (if team then W_TEAM else W) + (if n then STAR_W else 0)
		endAt = now + math.clamp(tonumber(data.left) or 0, 0, 600)
		hideAt = nil
		local sg = tonumber(data.stage)
		stage = if sg and sg >= 1 and type(T.stage_hud) == "string" then math.floor(sg) else nil
		nextStage, nextAt = nil, nil
		goal = nil
		if stage and type(data.goal) == "table" and type(data.goal.kind) == "string" and type(T["run_hud_" .. data.goal.kind]) == "string" then
			goal = { kind = data.goal.kind, have = math.floor(tonumber(data.goal.have) or 0), need = math.floor(tonumber(data.goal.need) or 1) }
		end
	elseif data.s == "end" then
		team = nil
		goal = nil
		wantW = W
		endAt = nil
		-- RUN-10MIN-001: えらぶ間（10 秒）も札を出しておく（次の "run" か "off" まで・NEXT_WAIT 秒の予備をふくむ）
		hideAt = now + math.clamp(math.max(tonumber(data.hold) or 8, (tonumber(data.nextIn) or 0) + NEXT_WAIT + 1), 1, 30)
		setStars(nil)
		-- RUSH-STAGE-001: 次のステージがひとりでに始まるまでは「ステージ○ まで ○秒」（秒は下の Heartbeat が書く）。そのあとは前と同じ行
		local sg, gapSeconds = tonumber(data.stage), tonumber(data.nextIn)
		stage = nil
		if sg and sg >= 1 and gapSeconds and gapSeconds > 0 and type(T.stage_next) == "string" then
			nextStage, nextAt = math.floor(sg), now + math.clamp(gapSeconds, 0, 30)
			setText(string.format(T.stage_next, nextStage, math.ceil(nextAt - now)))
			-- 次へ続く終わりは歓声（ゴングは「終わり」に聞こえるので鳴らさない）。クリアの時だけ・星の歓声のすぐあと（2 秒より前）は重ねない（Codex A1 P3）
			if data.clear == true and now - cheerAt >= 2 then -- Studio 12/29: 星の歓声が回のとちゅうで鳴った回でも、クリアは歓声で知らせる
				SoundFx.play("cheer")
			end
		else
			nextStage, nextAt = nil, nil
			setText(string.format(T.again, best))
			if PEAK_ON and data.full == true then
				SoundFx.play("bell") -- RUSH-PEAK-001: 時間いっぱいまで続けた回の終わりだけ（点はサーバーのお知らせ「ラッシュ終わり！ ○点」）
			end
		end
	elseif data.s == "invite" then
		-- RUSH-TEAM-001: ほかの子がラッシュを始めた（自分はラッシュの外）。回の間・結果を出している間は、そちらを先にする
		if endAt ~= nil or hideAt ~= nil or type(T.team_invite) ~= "string" then
			return
		end
		if not inviteOk() then
			return -- 見のがしても何も失わない
		end
		team = nil
		wantW = W_INVITE
		inviteOn = true
		setStars(nil)
		hideAt = now + math.clamp(tonumber(data.hold) or 6, 1, 30)
		setText(T.team_invite)
	else
		return
	end
	place()
	root.Visible = not UI.talkOpen() -- 横長の説明の板が出ている間は出さない（次の Heartbeat を待たずに同じ判定。Codex P3）
end

function RushHud.init()
	if not (type(R) == "table" and R.ENABLED == true) then
		return
	end
	Remotes.Ui.OnClientEvent:Connect(function(event, data)
		if event == "rush" then
			onRush(data)
		end
	end)
	RunService.Heartbeat:Connect(function()
		if not root or (endAt == nil and hideAt == nil) then
			return
		end
		-- お知らせを出している間に、名所の説明・通報の板などが開いたら、すぐ消す（Codex P1: 出ている間も毎コマ見る）
		if inviteOn and not inviteOk() then
			hide()
			return
		end
		-- ランクの板（RankPanel）を開いている間は、同じ左の列に重なるので かくす（Codex P2）
		local panel = UI.gui:FindFirstChild("RankPanel")
		local show = not (panel and panel:IsA("GuiObject") and panel.Visible)
		-- LM-TALK-CLEAR-001: 横向きのタッチ画面で名所・神々の説明の板（左上の横長）を読んでいる間も かくす
		-- （板の題と「次」に重なった）。とじたとき、まだ期限の中なら出し直す
		show = show and not UI.talkOpen()
		if root.Visible ~= show then
			root.Visible = show
			if show then
				place() -- 板を開いている間に結果が来た時も、とじたら ランクの札の下へ置き直す（Codex P2）
			end
		end
		local now = os.clock()
		if endAt then
			local left = math.max(0, math.ceil(endAt - now))
			-- Codex A3 P3: 2 人以上の時は、目標の進みと「みんなで ○点」を 3 秒ずつ かわるがわる出す
			local teamTurn = team ~= nil and type(T.stage_hud_team) == "string" and math.floor(now / 3) % 2 == 1
			if goal ~= nil and stage ~= nil and not teamTurn then
				-- RUN-10MIN-001: 目標をたっせいするまでは、点のかわりに目標の進み
				local text = T["run_hud_" .. goal.kind]
				setText(if goal.kind == "boss" then string.format(text, stage, left) else string.format(text, stage, goal.have, goal.need, left))
			elseif stage ~= nil then
				-- RUSH-STAGE-001
				setText(if team and type(T.stage_hud_team) == "string" then string.format(T.stage_hud_team, stage, left, score, team) else string.format(T.stage_hud, stage, left, score))
			else
				setText(if team then string.format(T.hud_team, left, score, team) else string.format(T.hud, left, score))
			end
			place()
		elseif hideAt and now >= hideAt then
			hide()
		elseif nextAt ~= nil then
			-- RUSH-STAGE-001: 次のステージまでの秒（0 になっても始まらなければ、前と同じ「次のビルで もう1回」にもどす）
			if now < nextAt + NEXT_WAIT then
				setText(string.format(T.stage_next, nextStage, math.max(0, math.ceil(nextAt - now))))
			elseif now >= nextAt + NEXT_WAIT then -- 「あと 1 秒」のまま止めない。あとからサーバーが始めたら "run" の札に変わる
				nextStage, nextAt = nil, nil
				setText(string.format(T.again, best))
			end
			if show then
				place()
			end
		elseif show then
			place() -- NEXT-GOAL-001（Codex A1 P2）: 結果・お知らせの間に ランクの札の高さが変わっても（ミッションの行がもどる）、下へ置き直す
		end
	end)
end

return RushHud
