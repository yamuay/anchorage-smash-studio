-- P1-SMASH-001: リング近傍の HUD（モンコンの着け外し・Idle 表示）。表示と入力だけ。FightReady の真実はサーバー。
-- リングの近く（サーバーが教える中心と範囲）にいて、ロビーのときだけ出る。ボタンは意図（"toggle"）を送るだけ。
-- サーバーが SmashState を送らない（Config.WORLD_CLUSTER.ENABLED が false）間は、何も出ない。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local CombatMotionConfig = require(Shared.CombatMotionConfig)
local Arena = require(Shared.Arena)
local JobBook = require(Shared.JobBook) -- P2-JOB-001

local UI = require(script.Parent.UI)
local DistrictMap = require(script.Parent.DistrictMap) -- TOWN-008
local CombatMotion = require(script.Parent.CombatMotion)
local ClientState = require(script.Parent.ClientState)
local SoundFx = require(script.Parent.SoundFx) -- SOUND-001
local LastThirty = require(script.Parent.LastThirty) -- P2-LAST30-001
local NavGuide = require(script.Parent.NavGuide) -- NAV-10MIN-001
local SideMenu = require(script.Parent.SideMenu) -- NAV-ARC-001: 開いたメニューをよける
local Intl = require(script.Parent.Intl) -- INTL-001
local FinishFlash = require(script.Parent.FinishFlash) -- P2-FINISH-001
local ComboCall = require(script.Parent.ComboCall) -- P2-COMBO-001
local DistrictCall = require(script.Parent.DistrictCall) -- TOWN-004
local HitFeel = require(script.Parent.HitFeel) -- P2-HITFEEL-001
local FallFx = require(script.Parent.FallFx) -- P2-FALL-001
local RingName = require(script.Parent.RingName) -- P2-RINGNAME-001
local TrainUI = require(script.Parent.TrainUI) -- P2-TRAIN-001
local GuardFx = require(script.Parent.GuardFx) -- P2-GUARD-001
local CheerUI = require(script.Parent.CheerUI) -- P2-CHEER-001
local TownSmash = require(script.Parent.TownSmash) -- TOWN-SMASH-TIMING-001: 街の建物の先読み

local player = Players.LocalPlayer
local S = Config.SMASH
local J = Config.SMASH.JOB -- P2-JOB-001
local G = Config.SMASH.GUARD -- P2-GUARD-001
local E = Config.SMASH.EASY -- P2-EASY-001

local SmashHud = {}

local state = nil -- 最新の SmashState（まだ届いていなければ nil）
local panel, countLabel, button
local fightPanel, statsPill, gaugeLabel, stocksLabel -- P1-SMASH-002: たたかいのパネル（モンコン ON のときだけ）
local timerPill, timerLabel, timerScale -- P1-SMASH-003: 試合の残り時間（試合中、ロビーにいる人みんなに）
local combat = { gauge = 0, stocks = Config.SMASH.COMBAT.STOCKS, maxStocks = Config.SMASH.COMBAT.STOCKS, hp = nil :: number? }
-- TOWN-REAL1X-002: 実寸の街の HP100 の戦い（無ければ nil = 今までどおり）
local HPF = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TownScale")) :: any).FIGHT
local SizeRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SizeRules")) -- TOWN-REAL1X-003

-- TOWN-REAL1X-002: 最後に当てた相手の頭の上に、HP の帯を FOE_SECONDS 秒（自分の画面だけ・名前は出さない）
local foeGui: BillboardGui? = nil
local foeToken = 0
local function showFoeHp(character: Instance, hp: number)
	if not character:IsA("Model") then
		return
	end
	local head = character:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	if not foeGui then
		local g = Instance.new("BillboardGui")
		g.Name = "TownFoeHp"
		g.Size = UDim2.fromOffset(90, 14)
		g.AlwaysOnTop = true
		local back = Instance.new("Frame")
		back.Name = "Back"
		back.Size = UDim2.fromScale(1, 1)
		back.BackgroundColor3 = Color3.fromRGB(40, 40, 48)
		back.BorderSizePixel = 0
		back.Parent = g
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.BorderSizePixel = 0
		fill.Parent = back
		g.Parent = player:WaitForChild("PlayerGui")
		foeGui = g
	end
	local g = foeGui :: BillboardGui
	local fill = g.Back.Fill :: Frame
	g.Adornee = head
	g.StudsOffsetWorldSpace = Vector3.new(0, head.Size.Y * 1.6, 0)
	fill.Size = UDim2.fromScale(math.clamp(hp / HPF.HP, 0, 1), 1)
	fill.BackgroundColor3 = if hp <= 30 then Color3.fromRGB(235, 80, 70) else Color3.fromRGB(90, 200, 110)
	g.Enabled = true
	foeToken += 1
	local token = foeToken
	task.delay(HPF.FOE_SECONDS, function()
		if foeToken == token and foeGui then
			foeGui.Enabled = false
		end
	end)
end
local lastPress = -math.huge
local lastTech = nil -- P2-RAPID-002: 最後に出した技の区分（サーバーと同じ SizeRules.orderGap に使う）
local lastExtra = 0 -- P2-RAPID-002: 最後に出した技の 13 倍の出始めのおそさ（秒）
-- 今の 13 倍の出始めのおそさ（サーバーの giantWindup と同じ: 街のモンコンで体が大きいときだけ）
local function myExtra()
	if HPF and player:GetAttribute("StreetReady") == true then
		return SizeRules.giantWindup(player.Character, HPF)
	end
	return 0
end
local lastAttackAt = -math.huge -- 最後に技を出した時刻（どの区分でも 1 つ。サーバーと同じ数え方: 最後の攻撃から COOLDOWN[区分] あける）
-- P1-MOTION-002: コンビネーション。chainStep[technique] = 次に出す順番、recent = つながっている技の並び（古い順）
local chainStep = {}
local recent = {}
local lastGestureAt = -math.huge
local moveLabel, moveToken = nil, 0 -- 技の名前・コンビネーションの名前を出すラベル
local accumulator = 0
-- P2-JOB-001: 必殺ゲージ（サーバーが本人にだけ送る値の写し）と、必殺技のボタン
local special = { charge = 0, max = JobBook.get(JobBook.DEFAULT).charge }
local specialButton, chargeLabel = nil, nil -- 満タンのときだけボタン。ためている間は点（●○）の帯（同じ場所・技のボタンの上）
local specialUntil = -math.huge -- 必殺技を出している最中（この時刻まで、手の技を出さない。サーバーも受け付けない）

-- TOWN-002: 街のモンコン（リングなしで戦う）。サーバーが属性 StreetReady を付ける
local function isStreet()
	return player:GetAttribute("StreetReady") == true
end

local function isReady()
	if isStreet() then
		return true
	end
	return state ~= nil and state.ready ~= nil and state.ready[tostring(player.UserId)] == true
end

-- TOWN-002: 街の中か（どこでもモンコンを着けられる）
local function inTown()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return hrp ~= nil and Arena.inTown(hrp.Position)
end

local function inHall()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return hrp ~= nil and Arena.inHall(hrp.Position)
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
		-- PLAY-REVIEW-001: スパーは「よーい」のぶんだけ終わりがのびるので、始めに「残り 3:02」と 3 分より多く出ていた。試合の長さで止める
		if typeof(state.duration) == "number" then
			left = math.min(left, math.ceil(state.duration))
		end
		return string.format(S.TEXT.timer, left // 60, left % 60)
	end
	return nil
end

-- モンコン台の吹き出し（サーバーが作った BillboardGui）。見つかったら覚えておく
local cachedHint = nil
local function standHint()
	if cachedHint and cachedHint.Parent then
		return cachedHint
	end
	local world = Workspace:FindFirstChild("SmashWorld")
	local found = world and world:FindFirstChild("MongkhonHint", true)
	cachedHint = (found and found:IsA("BillboardGui")) and found or nil
	return cachedHint
end

-- TOWN-GIANT-001: 街の大はにわのウェーブ（サーバーが Workspace の属性に書く）。出ていなければ nil
local function giantWaveText(): string?
	local GT = Config.TOWN_GIANTS
	local wave, left = Workspace:GetAttribute("GiantWave"), Workspace:GetAttribute("GiantLeft")
	if not (GT and GT.ENABLED) or typeof(wave) ~= "number" or wave <= 0 or typeof(left) ~= "number" then
		return nil
	end
	if Workspace:GetAttribute("GiantBreak") == true then
		return GT.TEXT.hud_break
	end
	return string.format(GT.TEXT.hud, wave, left)
end

local lastBandText: string? = nil -- NAV-10MIN-001: 上の帯に最後に書いた文（もとの日本語）
local guardHeld = false -- P2-GUARD-001: ガードのボタン・キーをおしているか（setGuard が送ったか）

-- NAV-10MIN-001: 自分が大はにわと打ち合っているか（サーバーが書く時刻 GiantFightUntil まで）
local function fightingGiantNow(): boolean
	local untilT = player:GetAttribute("GiantFightUntil")
	return type(untilT) == "number" and untilT > Workspace:GetServerTimeNow()
end

-- NAV-10MIN-001（Codex A7 P1）: 自分が今の試合に出ているか・観戦席にいるか
local function inMatch(): boolean
	if state == nil then
		return false
	end
	local id = tostring(player.UserId)
	return (typeof(state.participants) == "table" and state.participants[id] == true)
		or (typeof(state.eliminated) == "table" and state.eliminated[id] == true)
end

-- NAV-10MIN-001: 赤い矢印の置き場所（ふだんは上から 40）。HP の帯（横長でない画面の 40〜64）・技の名前（横長 38〜64・ほか 68〜94）が
-- 出ている間は、その下へ下げる（Codex A1 P1・A7 P2）
local navShown = false
local missionBig = false -- NAV-ARC-001: 今、帯を大きなミッションのパネルにしているか
local placePills: (() -> ())? = nil -- FIRST-STEPS-001: 上の帯の大きさと場所（buildTimerPill が入れる）
local function placeNav()
	local phone, wide = UI.phone()
	local y = 0
	if moveLabel ~= nil and moveLabel.Parent.Visible then
		y = if wide then 28 else 58
	elseif statsPill.Visible and not wide then
		y = 28
	elseif phone and not wide and NavGuide.stepping() then
		y = -4 -- FIRST-STEPS-001: 帯が高い間は、矢印をすぐ下につける（アンカレP の札は上から 67）
	end
	NavGuide.setShown(navShown, timerPill, y, missionBig)
end

-- NAV-ARC-001: ミッションが変わった時に、パネルをぽんと 1 回だけ大きくする
local popTween: Tween? = nil
local function popMission()
	timerScale.Scale = 0.94 -- 小さい方から元の大きさへ（画面の外やとなりのボタンへはみ出さない・Codex A2 P1）
	local tween = TweenService:Create(timerScale, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 })
	popTween = tween
	tween:Play()
end

local function refreshCombat()
	if not fightPanel then
		return
	end
	-- 上の細い帯: 試合中は残り時間。試合前は、リングの近くにいるときだけ Idle の文言（S6）
	local text = timerText()
	-- NAV-10MIN-001（Codex A6 P1）: 試合の状態は全員にとどく。街にいる子は試合に出ていないので、ジムのほかの子の試合の時計は出さない
	-- （前は、だれかがジムで試合や練習を始めると、街の子の「次にやること」と赤い矢印が最大 3 分消えた）
	-- Codex A7 P1: ホールを通る子も同じ。時計を出すのは、出ている子・観戦席の子・リングの近くで見ている子だけ
	-- Codex A8 P1: ホールは、とびらのすぐ外がリングから 20 studs の中に入るので、近さより先に見る
	local otherClock: string? = nil
	-- FIRST-STEPS-001: 神さまと戦うまでの案内の間は、リングのそば（出てすぐの場所）でも案内を先に出す
	-- （前は「まだ試合の前だよ」が先で、ログイン直後の子に矢印が出なかった）。試合に出ている子は今までどおり
	local hallNav = Config.NAV_GUIDE.ENABLED == true and NavGuide.text() ~= nil
		and (inHall() or (NavGuide.stepping() and not inTown() and not inMatch()))
	if text ~= nil and Config.NAV_GUIDE.ENABLED == true then
		if inTown() then
			text = nil
		elseif hallNav or (not inMatch() and not isNearRing()) then
			otherClock, text = text, nil -- 案内がない時（10 分をすぎたなど）は、今までどおり時計を出す
		end
	end
	local navText: string? = nil -- NAV-10MIN-001: 帯に出した「次にやること」（出していなければ nil）
	-- ONBOARD-FIRST10-002（Codex #386 P2）: はじめての体験の間は、ジムでほかの子が試合中でも、試合の残り時間より体験の案内を先に出す
	-- （体験はリングがふさがっていても始まるようになった。試合の状態は全員にとどくので、前は関係ない時計が出た）
	local trying = state ~= nil and inTown() and player:GetAttribute("GiantTry") == true and Config.ONBOARD.GIANT ~= nil
	if trying then
		text = Config.ONBOARD.GIANT.TEXT.target -- ONBOARD-GIANT-003: はじめての「ドカーン！」の間は、上の帯で何をするかを出しつづける
		-- ONBOARD-FIRST10-001: 何こ続けるかが決まっているとき（属性 GiantTryN・GiantTryTotal）は、何こ目かも出す
		local n, total = player:GetAttribute("GiantTryN"), player:GetAttribute("GiantTryTotal")
		if type(n) == "number" and type(total) == "number" and total > 1 then
			text = string.format(Config.ONBOARD.GIANT.TEXT.target_n, n, total)
		end
	elseif text == nil and state ~= nil and inTown() then
		-- NAV-10MIN-001: 入ってから 10 分の間は、「街では、リングなしで戦えるよ」の代わりに「次にやること」を 1 つ出す（ウェーブの文が先）
		-- Codex A1 P1: ウェーブの番号は 1 回始まるとサーバーにいる間ずっと残るので、ウェーブの文を先にすると案内が 1 回も出ない子が出る。
		-- 入ってから 10 分の間は「次にやること」を先にし、案内がない時（時間がすぎた・大きさが変わっている最中など）にウェーブの文を出す（Claude の読み）
		-- Codex A2 P1: 大はにわと戦っている最中（ウェーブの休みではない・敵が残っている）で、自分が 13 倍の時は、ウェーブの文（番号と残りの数）を先に出す。
		-- その間も、向かう所の赤い矢印は出したままにする（navText は残す）。それ以外（1 倍・モンコンなし・休みの間）は「次にやること」が先
		navText = NavGuide.text()
		local waveText = giantWaveText()
		local scaleNow = player:GetAttribute("BodyScale")
		local fightingWave = waveText ~= nil and Workspace:GetAttribute("GiantBreak") ~= true
			and (Workspace:GetAttribute("GiantLeft") or 0) > 0 and type(scaleNow) == "number" and scaleNow > 1
			and fightingGiantNow() -- Codex A3 P1: 自分が大はにわと打ち合っている間だけ（はなれた所の子には「次にやること」を出す）
		if fightingWave and not NavGuide.firstStepping() then -- FIRST-STEPS-001: 神さまへの案内の間は、文と矢印の行き先をそろえる
			text = waveText
		else
			text = navText or waveText or Config.FUKUOKA_TOWN.TEXT.street_idle
		end -- 街では試合のタイマーの代わりに、リングなしで戦えることを出す（TOWN-GIANT-001: 大はにわのウェーブの間は、その数）
	elseif text == nil and state ~= nil and isNearRing() and not hallNav then
		text = typeof(state.idleText) == "string" and state.idleText or S.IDLE_TEXT
	elseif text == nil and state ~= nil then
		navText = NavGuide.text() -- NAV-10MIN-001: ジム・ホールでリングからはなれている時（とびらから街へ）
		text = navText or otherClock
	end
	timerPill.Visible = text ~= nil and ClientState.mode == "lobby"
	-- Codex A1 P1: HP の帯（SmashStats）が帯の下に出ている時（横長でない画面）は、矢印をその下へ下げる
	-- FIRST-STEPS-001: はじめての体験の間は、帯の文はそのままで、輪のビルへの赤い矢印だけ足す
	navShown = (navText ~= nil or (trying and NavGuide.stepping() and NavGuide.text() ~= nil)) and timerPill.Visible
	if placePills then
		placePills()
	end
	placeNav()
	-- Codex A1 P2: 同じ文を書き直さない（Localizer が訳を書きもどす手間を出さない）
	if text and text ~= lastBandText then
		-- NAV-ARC-001: ミッションが変わったことが分かるように（「あと○秒」の数字だけが変わった時は動かさない）
		local fresh = lastBandText == nil or string.gsub(lastBandText, "%d+", "") ~= string.gsub(text, "%d+", "")
		lastBandText = text
		timerLabel.Text = text
		if missionBig and fresh then
			popMission()
		end
	end
	-- P2-LAST30-001: ラスト30秒のあいだは、時計を大きく赤く（出る子の試合だけ・LastThirty が決める）
	local hot = LastThirty.active()
	if hot or not missionBig then -- パネルの間は popMission が動かす
		if popTween then
			popTween:Cancel() -- 終わったパネルの動きが、時計の大きさを上書きしない（Codex A1 P2）
			popTween = nil
		end
		timerScale.Scale = hot and Config.SMASH.LAST30.TIMER_SCALE or 1
	end
	timerLabel.TextColor3 = hot and UI.colors.red or (missionBig and UI.colors.white or UI.colors.ink)
	-- モンコン台の吹き出しは、モンコンを着けている間・試合中は消す（リングの手前に重なって見えにくい）。自分の画面だけ
	local hint = standHint()
	if hint then
		hint.Enabled = not ((hallNav and NavGuide.stepping()) or isReady() or (state ~= nil and state.phase == "running"))
	end
	local fighting = state ~= nil and ClientState.mode == "lobby" and isReady()
	fightPanel.Visible = fighting
	if not fighting and guardHeld then
		guardHeld = false -- P2-GUARD-001: ボタンが消えた（モンコンを外した・ロッカーの画面など）。おしっぱなしに残さない
		Remotes.Guard:FireServer(false)
	end
	statsPill.Visible = fighting
	gaugeLabel.Text = string.format(S.TEXT.gauge, combat.gauge)
	-- TOWN-REAL1X-002: 実寸の街の街のモンコンは HP（「HP 80」と 5 こ の■□）。のこりの数（●○）は使わない
	if combat.hp and HPF then
		gaugeLabel.Text = string.format(HPF.TEXT.hp, math.ceil(combat.hp))
		gaugeLabel.TextColor3 = if combat.hp <= 30 then UI.colors.red else Color3.fromRGB(90, 200, 110)
	else
		gaugeLabel.TextColor3 = UI.colors.red
	end
	-- P2-JOB-001: 満タンのときだけ必殺技のボタンを出す（字でも「必殺 OK！」）。ためている間は、同じ場所に点（●○）だけ。
	-- 使えないボタンを置いておかない（Grok の講評: スマホで押しまちがいがふえる）
	if specialButton then
		local full = special.charge >= special.max
		specialButton.Visible = fighting and full
		chargeLabel.Parent.Visible = fighting and not full
		chargeLabel.Text = string.format(J.TEXT.charge, string.rep("●", special.charge) .. string.rep("○", math.max(special.max - special.charge, 0)))
	end
	stocksLabel.Text = string.rep("●", math.max(combat.stocks, 0)) .. string.rep("○", math.max(combat.maxStocks - combat.stocks, 0))
	if combat.hp and HPF then
		local n = math.clamp(math.ceil(combat.hp / HPF.HP * 5), 0, 5) -- 5 こ（1 こ = HP 20・●○ の場所に入る長さ）
		stocksLabel.Text = string.rep("■", n) .. string.rep("□", 5 - n)
	end
end

-- ONBOARD-30S-001: 1 人でモンコンを着けてから、コーチとの練習が始まるまでの「3・2・1」（見た目だけ。数はサーバーの PRACTICE_DELAY）。
-- 前は、着けたあとの 3 秒間に何も起きないように見えた。2 人目が着けた・試合が始まった・外した・街にいるときは消す
local countLabel321 = nil
local readySince = nil -- ジムのモンコンを着けた時刻（os.clock）
local function refreshCountdown()
	if not countLabel321 then
		return
	end
	local on = Config.ONBOARD ~= nil and Config.ONBOARD.COUNTDOWN == true
		and readySince ~= nil
		and not isStreet()
		and player:GetAttribute("FightReady") == true
		and state ~= nil and state.phase == "idle" and state.readyCount == 1
		and not inTown()
	local left = on and (S.MATCH.PRACTICE_DELAY - (os.clock() - readySince)) or 0
	if left > 0 then
		countLabel321.Text = tostring(math.ceil(left))
		countLabel321.Visible = true
	else
		countLabel321.Visible = false
	end
end

local function refresh()
	refreshCountdown()
	if not panel then
		return
	end
	refreshCombat()
	local town = inTown()
	-- ONBOARD-30S-001: 着けているあいだは、リングから少しはなれても「やめる」を出す（サーバーは 30 studs まで着けたまま・Codex P2）
	local show = state ~= nil and ClientState.mode == "lobby" and (isNearRing() or town or isReady())
	panel.Visible = show
	if not show then
		return
	end
	local ready = isReady()
	countLabel.Visible = not ready and not town -- 「ようい できた 人」はジムの試合の人数なので、街では出さない
	countLabel.Text = string.format(S.TEXT.count, typeof(state.readyCount) == "number" and state.readyCount or 0)
	-- 着ける前: 下の中央に緑のボタン。着けたあと: 左上の小さな「やめる」（試合の画面をふさがない）
	if ready then
		button.Text = S.TEXT.ready_off_short
		button.BackgroundColor3 = UI.colors.red
		panel.AnchorPoint = Vector2.new(0, 0)
		panel.Position = UDim2.new(0, 10, 0, 64)
		panel.Size = UDim2.fromOffset(92, 36)
	else
		button.Text = S.TEXT.ready_on_short
		button.BackgroundColor3 = UI.colors.green
		panel.AnchorPoint = Vector2.new(0.5, 1)
		panel.Position = UDim2.new(0.5, 0, 1, -14)
		panel.Size = UDim2.fromOffset(230, 70)
	end
end

local function press()
	local now = os.clock()
	if now - lastPress < S.READY_TOGGLE_INTERVAL then
		return
	end
	lastPress = now
	-- ONBOARD-30S-001: 見えているボタンのとおりに「着ける」「外す」をはっきり送る（サーバーが自動で着けた直後に押しても、
	-- 「たたかう！」が「やめる」にならない・Codex P2）
	Remotes.ToggleFightReady:FireServer(isReady() and "off" or "on")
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
	local name = CombatMotionConfig.NAMES[gesture]
	moveLabel.Text = combo or (name and Intl.withMove(name, gesture)) or "" -- INTL-001: 英語の人には技の英語をそえる
	moveLabel.TextColor3 = combo and UI.colors.red or UI.colors.ink
	moveLabel.Parent.Visible = true
	placeNav()
	moveToken += 1
	local token = moveToken
	task.delay(combo and 1.2 or 0.7, function()
		if token == moveToken and moveLabel then
			moveLabel.Parent.Visible = false
			placeNav()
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
-- TOWN-REAL1X-003（Codex PR #343 P2）: サーバーと同じ「次の技までの間」= COOLDOWN[区分] ＋ 13 倍の出始めのおそさ。
-- 13 倍の足しはサーバーと同じく、街のモンコン（属性 StreetReady）を着けているときだけ（SizeRules.giantWindup が今の体の大きさで決める）
local function attackGap(technique)
	-- P2-RAPID-001: 連発できる短い間（サーバーと同じ SizeRules.attackGap。街のモンコンは街の数字・ジムはジムの数字）
	local street = HPF ~= nil and player:GetAttribute("StreetReady") == true
	local gap = SizeRules.attackGap(technique, S.COMBAT.COOLDOWN[technique] or 0.25, player.Character, HPF, street, S.COMBAT.RAPID)
	-- P2-RAPID-002: 前の技の当たりを追いこさない間（サーバーと同じ式）
	local pad = (S.COMBAT.RAPID and S.COMBAT.RAPID.ORDER_PAD) or 0.03
	return math.max(gap, SizeRules.orderGap(lastTech, technique, S.COMBAT.WINDUP, pad, lastExtra, myExtra()))
end

-- FEEL-001: 先行入力。次の技を出せるまで残り Config.INPUT.BUFFER 秒以内に押した技は捨てずにおぼえ、出せるようになった瞬間に 1 回だけ出す。
-- おぼえるのは最後に押した 1 つだけ（連打で技がたまらない）。出す時にもう一度ふつうの決まり（画面・モンコン・必殺技の最中・間）を見るので、
-- サーバーが受け付けない技は送らない。サーバーの数え方・間（COOLDOWN）は変えない
local BUFFER = Config.INPUT.BUFFER or 0
-- おぼえた入力は、出せるようになってからこの秒だけ待って送る（通信のおくれが縮んでも、サーバーの間より早く届かないように・Codex A1 P1）
local BUFFER_PAD = Config.INPUT.BUFFER_PAD or 0.04
local buffered = nil -- { fn = 出す関数, arg = 区分, token = 番号 }
local bufferToken = 0

local function bufferPress(fn, arg, wait)
	buffered = nil -- 新しい入力が来たら、前におぼえた入力は捨てる（「最後の 1 つだけ」。早すぎて今度はおぼえない時も・Codex A2 P2）
	if not (BUFFER > 0) or wait > BUFFER or wait <= 0 then
		return
	end
	bufferToken += 1
	local token = bufferToken
	buffered = { fn = fn, arg = arg, token = token }
	task.delay(wait + BUFFER_PAD, function()
		local b = buffered
		if b and b.token == token then
			buffered = nil
			b.fn(b.arg, true) -- true = おぼえていた入力（もう一度はおぼえない）
		end
	end)
end

local function attack(technique, fromBuffer)
	local now = os.clock()
	local cooldown = attackGap(technique)
	if ClientState.mode ~= "lobby" or not isReady() or now < specialUntil then
		buffered = nil
		return -- ロッカー・入場などの画面のときは出さない
	end
	if now - lastAttackAt < cooldown then
		if not fromBuffer then
			bufferPress(attack, technique, cooldown - (now - lastAttackAt)) -- FEEL-001: 少しだけ早い入力はおぼえておく
		end
		return
	end
	buffered = nil
	lastAttackAt = now
	lastTech = technique
	lastExtra = myExtra()
	local gesture = chooseGesture(technique, now)
	CombatMotion.play(gesture) -- 先に自分のキャラを動かす（P1-MOTION-001）。当たり・ゲージはサーバーが決める
	showMove(gesture)
	Remotes.CombatAttack:FireServer(technique, gesture)
	TownSmash.predict(technique) -- 当たる瞬間に、自分の画面で先に建物を吹っ飛ばす（決めるのはサーバー）
end

-- P2-EASY-001: かんたん操作の「れんぞく」ボタン。押すたびに決まった並びの次の技（区分と見た目）を送る。
-- 間かくはふだんと同じ数え方（次に出す技の区分の COOLDOWN）。受け付けられないときは並びを進めない。
-- 3 つ目の値 true は「かんたん操作の技」という知らせ（サーバーはコンビに数えない。自分のごほうびを減らす向きだけなので信じてよい）
local easyStep, easyAt = 1, -math.huge
local function easyAttack(_, fromBuffer)
	if not E.ENABLED then
		return
	end
	local now = os.clock()
	if now - easyAt > E.WINDOW then
		easyStep = 1
	end
	local step = E.SEQ[easyStep]
	local technique, gesture = step[1], step[2]
	local cooldown = attackGap(technique)
	if ClientState.mode ~= "lobby" or not isReady() or now < specialUntil then
		buffered = nil
		return
	end
	if now - lastAttackAt < cooldown then
		if not fromBuffer then
			bufferPress(easyAttack, nil, cooldown - (now - lastAttackAt)) -- FEEL-001: 先行入力
		end
		return
	end
	buffered = nil
	lastAttackAt = now
	lastTech = technique
	lastExtra = myExtra()
	easyAt = now
	easyStep = easyStep % #E.SEQ + 1
	table.clear(recent) -- ふだんのボタンのコンビの名前を出さない（かんたん操作はコンビに数えない）
	CombatMotion.play(gesture)
	showMove(gesture)
	Remotes.CombatAttack:FireServer(technique, gesture, true)
	TownSmash.predict(technique) -- 当たる瞬間に、自分の画面で先に建物を吹っ飛ばす（決めるのはサーバー）
end

-- P2-JOB-001: 必殺技（ゲージが満タンのときだけ送る。どの技を出すかはサーバーがジョブの表で決める）
local function specialAttack()
	if not J.ENABLED or ClientState.mode ~= "lobby" or not isReady() or os.clock() < specialUntil then
		return
	end
	if special.charge < special.max then
		return -- ためている途中（うすいボタン）。押しても何もしない
	end
	Remotes.CombatAttack:FireServer("special")
end

-- P2-GUARD-001: ガードの意図を送る（おしている間 true・はなしたら false）。真実はサーバー。
-- おしたときは毎回送る（はじかれた直後などでサーバーが受けなかったら、おし直せばまた送れる）。はなしたときは、おしていたときだけ送る。
-- guardHeld は「指・キーがおしているか」だけ。サーバーがといた知らせ（属性）では変えない（Codex PR #85 P2: 知らせのおくれで、はなしたことが送られずガードが残る）
local function setGuard(on)
	if not G.ENABLED then
		return
	end
	if on then
		if ClientState.mode ~= "lobby" or not isReady() then
			return
		end
	elseif not guardHeld then
		return
	end
	guardHeld = on
	if on then
		buffered = nil -- FEEL-001（Codex A1 P1）: ガードしたら、おぼえていた技は出さない（あとで出るとサーバーがガードをとき、押したままでもガードが消える）
	end
	Remotes.Guard:FireServer(on)
end

-- FEEL-001: 技のボタンは押した瞬間に出す（指をはなすまで待たない。はなした時に出すと、スマホで 0.1〜0.2 秒おくれて感じる）。
-- 押したら一瞬へこんでもどる（押せたことが目で分かる）。Config.INPUT.PRESS_FIRE = false で前と同じ（はなした時に出す）
local PRESS_FIRE = Config.INPUT.PRESS_FIRE == true
local SQUASH = Config.INPUT.PRESS_SQUASH or 1

local function squash(button)
	if SQUASH >= 1 then
		return
	end
	local scale = button:FindFirstChild("PressScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Name = "PressScale"
		scale.Parent = button
	end
	scale.Scale = SQUASH
	TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local function onPress(button, fire)
	if PRESS_FIRE then
		-- FEEL-002（Codex A3 P2）: 押した瞬間はマウスの左ボタンとタッチだけで受ける（MouseButton1Down は入力の種類を見分けられず、
		-- ゲームパッドの長押しで下の Activated と 2 発になることがある）。ゲームパッドは下の Activated だけ
		button.InputBegan:Connect(function(input)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				squash(button)
				fire()
			end
		end)
		-- ゲームパッドでえらんだボタンの決定は、Activated で受ける（マウス・タッチは上で出したので二重にしない・Codex A2 P2）
		button.Activated:Connect(function(input)
			if input and input.UserInputType.Name:sub(1, 7) == "Gamepad" then
				squash(button)
				fire()
			end
		end)
	else
		button.Activated:Connect(function()
			squash(button)
			fire()
		end)
	end
end

local KEYS = {
	[Enum.KeyCode.J] = "jab",
	[Enum.KeyCode.K] = "frontKick",
	[Enum.KeyCode.L] = "smashKick",
	[Enum.KeyCode.Z] = "jab", -- Z・X・C も同じ（docs/COMBAT_MOTION_PLAY.md の入力表）
	[Enum.KeyCode.X] = "frontKick",
	[Enum.KeyCode.C] = "smashKick",
}

-- 画面の部品は小さく・半透明に（スマホでプレイヤーが見えることを優先。オーナーの指示 2026-11-23）。
-- 上の中央に細い帯を 3 段（残り時間／ふっとびと のこり／技の名前）、右下に丸い技のボタン 3 つ。画面のまん中は空ける
local function buildTimerPill()
	timerPill = UI.frame(UI.gui, UDim2.fromOffset(170, 28), UDim2.new(0.5, 0, 0, 8), UI.colors.panel, { anchor = Vector2.new(0.5, 0), radius = 14, transparency = 0.2 })
	timerPill.Active = false
	timerPill.Visible = false
	timerPill.Name = "SmashTimer"
	timerLabel = UI.label(timerPill, "", UDim2.new(1, -12, 1, -4), UDim2.fromOffset(6, 2), { color = UI.colors.ink, maxSize = 20 })
	timerScale = Instance.new("UIScale") -- P2-LAST30-001: ラスト30秒のあいだ、時計を少し大きく
	timerScale.Parent = timerPill

	-- ふっとび（ゲージ）と のこり（ストック）。モンコンを着けている間だけ
	statsPill = UI.frame(UI.gui, UDim2.fromOffset(170, 24), UDim2.new(0.5, 0, 0, 40), UI.colors.panel, { anchor = Vector2.new(0.5, 0), radius = 12, transparency = 0.2 })
	statsPill.Active = false
	statsPill.Visible = false
	statsPill.Name = "SmashStats"
	-- P2-MOBILE-001: 横向きのスマホは、残り時間とふっとびを横にならべて 1 段にする（下のリングが見えるように）。
	-- ふっとびが出ていないときは、残り時間をまん中に置く
	-- FIRST-STEPS-001: 神さまと戦うまでの案内を出している間は、帯と字を大きくする（ログイン直後に読めるように）
	local textLimit = timerLabel:FindFirstChildOfClass("UITextSizeConstraint")
	-- NAV-ARC-001（オーナー 2026-12-24「最初のミッションも分かりやすくパネルを目立たせてください。」）: 案内の間は、こい色の大きなパネルに
	-- 「ミッション」の札と白い大きな字で出す。矢印ときょりはパネルの右上（NavGuide.setShown の inside）
	local badge = UI.label(timerPill, "ミッション", UDim2.fromOffset(110, 20), UDim2.fromOffset(8, 4), { color = UI.colors.ink, maxSize = 16 })
	badge.Name = "MissionBadge"
	badge.BackgroundColor3 = UI.colors.gold
	badge.BackgroundTransparency = 0
	badge.Visible = false
	UI.round(badge, 8)
	local edge = UI.stroke(timerPill, UI.colors.gold, 3)
	edge.Enabled = false
	local corner = timerPill:FindFirstChildOfClass("UICorner")
	local panelOn = type(Config.NAV_GUIDE.PANEL) == "table" and Config.NAV_GUIDE.PANEL.ENABLED == true
	local function place()
		local phone, wide = UI.phone()
		local big = navShown and NavGuide.stepping()
		missionBig = big and panelOn
		badge.Visible = missionBig
		edge.Enabled = missionBig
		timerPill.BackgroundColor3 = if missionBig then UI.colors.dim else UI.colors.panel
		timerPill.BackgroundTransparency = if missionBig then 0.1 else 0.2
		if corner then
			corner.CornerRadius = UDim.new(0, if missionBig then 12 else 14)
		end
		timerLabel.Size = if missionBig then UDim2.new(1, -16, 1, -29) else UDim2.new(1, -12, 1, -4)
		timerLabel.Position = if missionBig then UDim2.fromOffset(8, 25) else UDim2.fromOffset(6, 2)
		statsPill.Size = UDim2.fromOffset(wide and 150 or 170, 24)
		if missionBig then
			local view = UI.gui.AbsoluteSize
			local tall = phone and view.X <= view.Y
			-- 横向きのスマホとせまい窓は、左上の Roblox のボタン（210 まで）をよけて置く。たて向きは、右上のボタンとランクの札の下に横いっぱい
			local slim = wide or (view.X > view.Y and view.X < 900)
			local menuOpen = false -- 右のたて 1 列のメニューをよけるか
			local width, height, x, y = math.min(460, view.X - 440), 64, view.X / 2, 8
			if slim then
				width, height = math.min(440, view.X - 222), 54
				x = math.max(x, 210 + width / 2)
			elseif tall or width < 260 then
				width, y = math.min(440, view.X - 16), 152
				if tall and view.Y < 740 then
					height, y = 54, 142 -- 背の低い画面: 下の段が「大きく」のボタンにかからないように、つめる
				end
				menuOpen = not phone or SideMenu.isOpen()
				if menuOpen then
					-- 開いたメニュー（パソコンの細い窓では、いつも出ている）をかくさない
					width = math.min(width, view.X - 16 - SideMenu.WIDTH - SideMenu.RIGHT)
					x = 8 + width / 2
				end
			end
			timerPill.Size = UDim2.fromOffset(width, height)
			timerPill.Position = UDim2.fromOffset(x, y)
			if textLimit then
				textLimit.MaxTextSize = if height < 64 then 26 else 34
			end
			-- HP の帯と技の名前は、パネルの下に横にならべる
			local row = y + height + 3
			local statsWidth, moveWidth = if wide then 150 else 170, 190
			local statsX, moveX = x - 93, x + 93
			if slim or tall or menuOpen then
				-- 横向き: 左の「やめる」（102 まで）と、右のアンカレP の札（右から 240）・「通報」の間に入れる（Codex A2 P1）。
				-- たて向き: 画面の内がわ。メニューを開いている間は、その左（Codex A5 P1）
				local left = if slim then 108 else 8
				local right = if slim then view.X - 246 elseif menuOpen then view.X - 8 - SideMenu.WIDTH - SideMenu.RIGHT else view.X - 8
				local room = math.max(right - left, 120)
				statsWidth = math.min(statsWidth, math.floor(room * 0.42))
				moveWidth = math.min(moveWidth, room - statsWidth - 5)
				local whole = statsWidth + 5 + moveWidth
				local from = math.max(math.min(x - whole / 2, right - whole), left)
				statsX = from + statsWidth / 2
				moveX = from + whole - moveWidth / 2
			end
			statsPill.Size = UDim2.fromOffset(statsWidth, 24)
			statsPill.Position = UDim2.fromOffset(statsX, row)
			if moveLabel then
				moveLabel.Parent.Size = UDim2.fromOffset(moveWidth, 26)
				moveLabel.Parent.Position = UDim2.fromOffset(moveX, row)
			end
			UI.gui:SetAttribute("MissionBottom", row + 28)
			return
		end
		UI.gui:SetAttribute("MissionBottom", nil)
		if moveLabel then
			moveLabel.Parent.Size = UDim2.fromOffset(190, 26)
			moveLabel.Parent.Position = UDim2.new(0.5, 0, 0, wide and 38 or 68) -- P2-MOBILE-001
		end
		local width = if big then (wide and 230 or 290) else (wide and 150 or 170)
		timerPill.Size = UDim2.fromOffset(width, (wide and 24 or 28) + (if big then 4 else 0))
		if textLimit then
			textLimit.MaxTextSize = if big then 26 else 20
		end
		timerPill.Position = UDim2.new(0.5, (wide and statsPill.Visible) and -(width / 2 + 3) or 0, 0, 8)
		statsPill.Position = wide and UDim2.new(0.5, 78, 0, 8) or UDim2.new(0.5, 0, 0, 40)
	end
	placePills = place
	UI.onLayout(place)
	SideMenu.onChanged(place)
	statsPill:GetPropertyChangedSignal("Visible"):Connect(place)
	gaugeLabel = UI.label(statsPill, "", UDim2.new(0.6, -8, 1, -4), UDim2.fromOffset(8, 2), { color = UI.colors.red, maxSize = 18 })
	stocksLabel = UI.label(statsPill, "", UDim2.new(0.4, -8, 1, -4), UDim2.new(0.6, 0, 0, 2), { color = UI.colors.blue, maxSize = 18 })
end

-- P1-MOTION-002: 技の名前・コンビネーションの名前（上の帯の下。出るのは一瞬・見た目だけ）
local function buildMoveLabel()
	local pill = UI.frame(UI.gui, UDim2.fromOffset(190, 26), UDim2.new(0.5, 0, 0, 68), UI.colors.panel, { anchor = Vector2.new(0.5, 0), radius = 13, transparency = 0.3 })
	pill.Name = "SmashMoveName"
	pill.Visible = false
	pill.Active = false -- 押せない（下のクリック＝ジャブを邪魔しない）
	moveLabel = UI.label(pill, "", UDim2.new(1, -12, 1, -4), UDim2.fromOffset(6, 2), { color = UI.colors.ink, maxSize = 20 })
	-- 場所は buildTimerPill の place が決める（NAV-ARC-001: ミッションのパネルの下に置くため）
	if placePills then
		placePills()
	end
end

local function buildFightPanel()
	-- 右下に丸いボタン 3 つ（横に並べる）。スマホはジャンプボタン（右下のすみ）の左。パソコンは右下のすみ。
	-- 押しやすさのため 1 つ 60px（44px 以上）。半透明で、うしろのリングが透けて見える
	local touch = UserInputService.TouchEnabled -- タッチの画面にはジャンプボタンが出る（キーボードつきのタブレットでも）
	local camera = Workspace.CurrentCamera
	local view = camera and camera.ViewportSize or Vector2.new(800, 400)
	local jumpSpace = touch and ((math.min(view.X, view.Y) <= 500) and 104 or 190) or 14 -- ジャンプボタンの幅（小さい画面 70px・大きい画面 120px）＋余白
	local size, gap = 60, 8
	fightPanel = UI.frame(UI.gui, UDim2.fromOffset(size * 3 + gap * 2, size), UDim2.new(1, -jumpSpace, 1, -18), nil, { anchor = Vector2.new(1, 1) })
	fightPanel.Visible = false
	fightPanel.Name = "SmashFightPanel"
	local attackButtons = {}
	local easyButton, guardButton, chargePill = nil, nil, nil
	local function btn(index, text, key, color, technique)
		local label = UserInputService.KeyboardEnabled and (text .. "\n" .. key) or text
		local b = UI.button(fightPanel, label, UDim2.fromOffset(size, size), UDim2.fromOffset((index - 1) * (size + gap), 0), color, nil, { maxSize = 16, radius = size // 2, silent = PRESS_FIRE })
		onPress(b, function()
			attack(technique)
		end)
		b.BackgroundTransparency = 0.25
		b.Name = "Attack_" .. technique -- ONBOARD-HIT-001: はじめの一発の案内（FirstHitGuide）が、このボタンをさがす
		table.insert(attackButtons, b)
	end
	btn(1, S.TEXT.attack_jab, "J", UI.colors.green, "jab")
	btn(2, S.TEXT.attack_kick, "K", UI.colors.blue, "frontKick")
	btn(3, S.TEXT.attack_smash_short, "L", UI.colors.red, "smashKick")
	if E.ENABLED then
		-- P2-EASY-001: かんたん操作のときは、3 つのボタンの場所に横長の「れんぞく」ボタン 1 つ（ボタンの数をふやさない）。キー（J・K・L）は今のまま
		easyButton = UI.button(fightPanel, E.TEXT.button, UDim2.fromOffset(size * 3 + gap * 2, size), UDim2.fromOffset(0, 0), UI.colors.orange, nil, { maxSize = 22, radius = size // 2, silent = PRESS_FIRE })
		onPress(easyButton, function()
			easyAttack()
		end)
		easyButton.BackgroundTransparency = 0.25
		easyButton.Name = "EasyButton"
		local function applyEasy()
			easyButton.Visible = ClientState.easy
			for _, b in ipairs(attackButtons) do
				b.Visible = not ClientState.easy
			end
		end
		ClientState.EasyChanged:Connect(applyEasy)
		applyEasy()
	end
	if G.ENABLED then
		-- P2-GUARD-001: 技のボタンの列の上の左（パンチの上）。おしている間だけガード（はなすととける）。
		-- 必殺の点の帯（列のすぐ上）とボタン（右はし）と重ならない高さ・場所
		local label = UserInputService.KeyboardEnabled and (G.TEXT.button .. "\nG") or G.TEXT.button
		guardButton = UI.button(fightPanel, label, UDim2.fromOffset(size, size), UDim2.fromOffset(0, -(24 + gap) - (size + gap)), UI.colors.ink, nil, { maxSize = 16, radius = size // 2 })
		guardButton.BackgroundTransparency = 0.25
		guardButton.Name = "GuardButton"
		guardButton.MouseButton1Down:Connect(function()
			setGuard(true)
		end)
		guardButton.MouseButton1Up:Connect(function()
			setGuard(false)
		end)
		guardButton.MouseLeave:Connect(function()
			setGuard(false) -- 指がボタンの外へずれたら、とく（おしっぱなしに残らない）
		end)
	end
	if J.ENABLED then
		-- P2-JOB-001: 技のボタンの列の上（右はし＝ハイの上）。満タンのときだけ大きな丸いボタン、ためている間は点の帯。
		-- 横の幅は今の 3 つのまま（4 つ横にならべると小さいスマホの幅 360px に入らない。Codex 設計レビュー P2）
		local big = 72
		local panelWidth = size * 3 + gap * 2
		local label = UserInputService.KeyboardEnabled and (J.TEXT.charge_full .. "\nV") or J.TEXT.charge_full
		specialButton = UI.button(fightPanel, label, UDim2.fromOffset(big, big), UDim2.fromOffset(panelWidth - big, -(big + gap)), UI.colors.gold, specialAttack, { maxSize = 16, radius = big // 2, color = UI.colors.ink })
		specialButton.BackgroundTransparency = 0.05
		specialButton.Name = "SpecialButton"
		specialButton.Visible = false
		chargePill = UI.frame(fightPanel, UDim2.fromOffset(panelWidth, 24), UDim2.fromOffset(0, -(24 + gap)), UI.colors.panel, { radius = 12, transparency = 0.25 })
		chargePill.Active = false -- 押せない（下の世界のクリック＝ジャブをじゃましない）
		chargePill.Name = "SpecialCharge"
		chargePill.Visible = false
		chargeLabel = UI.label(chargePill, "", UDim2.new(1, -12, 1, -4), UDim2.fromOffset(6, 2), { color = UI.colors.orange, maxSize = 16 })
	end

	-- P2-MOBILE-001: スマホでは、ジャンプボタン（右下・右から 25〜95px・下から 20〜90px）のまわりに集める。
	-- 下の段: パンチ・キック（ジャンプの左）。上の段: ガード・ハイ（ハイがジャンプの上）。その上に必殺。リングのまん中と右はしを空ける。
	-- パソコン・タブレットは、作ったときの場所にもどす
	local function corner(right, bottom)
		return UDim2.new(1, -right, 1, -bottom)
	end
	local places = {
		[attackButtons[1]] = corner(231, 85),
		[attackButtons[2]] = corner(163, 85),
		[attackButtons[3]] = corner(90, 158),
	}
	if easyButton then
		places[easyButton] = corner(231, 85)
	end
	if guardButton then
		places[guardButton] = corner(163, 158)
	end
	if specialButton then
		places[specialButton] = corner(96, 230)
		places[chargePill] = corner(163, 186) -- FIX-HUD-OVERLAP-001: この 163・186 は SizeClient の「大きく」のよけ方（PILL_LEFT・PILL_TOP）と同じ数。変える時は両方
	end
	local home = {}
	for inst in pairs(places) do
		home[inst] = { pos = inst.Position, size = inst.Size }
	end
	local homePos, homeSize = fightPanel.Position, fightPanel.Size
	UI.onLayout(function()
		local phone = UI.phone()
		fightPanel.Position = phone and UDim2.fromScale(1, 1) or homePos
		fightPanel.Size = phone and UDim2.fromOffset(240, 240) or homeSize
		for inst, place in pairs(places) do
			inst.Position = phone and place or home[inst].pos
			inst.Size = home[inst].size
		end
		if phone then
			if easyButton then
				easyButton.Size = UDim2.fromOffset(size * 2 + gap, size) -- 「れんぞく」は下の段の 2 つぶん
			end
			if specialButton then
				specialButton.Size = UDim2.fromOffset(64, 64)
				chargePill.Size = UDim2.fromOffset(133, 20)
			end
		end
	end)
end

-- SOUND-001: 試合に出ているあいだ（試合中で、モンコンを着けている）は試合の BGM、それ以外はジムと街の BGM
local function refreshMusic()
	local inMatch = state ~= nil and state.phase == "running" and player:GetAttribute("FightReady") == true
	SoundFx.setMusic(inMatch and "bgm_match" or "bgm_lobby")
end

function SmashHud.init()
	buildTimerPill()
	buildMoveLabel()
	buildFightPanel()
	NavGuide.onChange(refreshCombat) -- NAV-10MIN-001: 「次にやること」が変わったら、帯を書き直す
	player:GetAttributeChangedSignal("GiantFightUntil"):Connect(function()
		refreshCombat()
		local untilT = player:GetAttribute("GiantFightUntil")
		if type(untilT) == "number" then
			-- 打ち合いが終わる時刻に、帯を「次にやること」へもどす
			task.delay(math.clamp(untilT - Workspace:GetServerTimeNow(), 0, 30) + 0.1, refreshCombat)
		end
	end)
	-- パソコンのキー（J・K・L）。画面の入力欄を使っているときは無視
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local technique = KEYS[input.KeyCode]
		if input.KeyCode == Enum.KeyCode.G then
			setGuard(true) -- P2-GUARD-001
		elseif technique then
			attack(technique)
		elseif input.KeyCode == Enum.KeyCode.V then
			specialAttack() -- P2-JOB-001
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.G then
			setGuard(false) -- P2-GUARD-001: キーをはなしたら、とく（入力欄の上でも、はなしたことは送る）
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
			combat.hp = typeof(data.hp) == "number" and data.hp or nil -- TOWN-REAL1X-002
			refreshCombat()
		elseif event == "hit" and typeof(data) == "table" then
			SoundFx.hitByMe(data.technique == "smashKick") -- SOUND-001: 自分の技が当たった（相手ののけぞりの知らせと重なったら 1 回だけ）
			CombatMotion.hitStopSelf(data.technique == "smashKick") -- FEEL-001: ヒットストップ（自分の技の動きを一瞬止める・見た目だけ）
			if data.technique == "smashKick" and S.HITFEEL.SHAKE then
				HitFeel.shake(S.HITFEEL.SHAKE.DEALT_HEAVY) -- FEEL-002: 自分のハイが当たった時の小さなゆれ
			end
			if HPF and typeof(data.foe) == "Instance" and typeof(data.foeHp) == "number" then
				showFoeHp(data.foe, data.foeHp) -- TOWN-REAL1X-002: 相手の HP を相手の頭の上に 5 秒（自分の画面だけ）
			end
		elseif event == "hitFlash" then
			HitFeel.flash(data) -- P2-HITFEEL-001: だれかの技が当たった場所の光（場所・体・強い技かだけ）
			if typeof(data) == "table" then
				CombatMotion.hitStopBody(data.target, data.heavy == true) -- FEEL-001: 当てられた体の動きを一瞬止める（見た目だけ）
				local SH = S.HITFEEL.SHAKE
				if SH and data.target ~= nil and data.target == player.Character then
					HitFeel.shake(data.heavy == true and SH.TAKEN.heavy or SH.TAKEN.light) -- FEEL-002: 自分が当てられた時の小さなゆれ
				end
			end
		elseif event == "ringoutCredit" and typeof(data) == "table" then
			ComboCall.hide() -- P2-COMBO-001: 同じ場所に出るので、きめ技フラッシュを先に見せる
			FinishFlash.show(data.gesture, data.special) -- P2-FINISH-001: 自分がふっとばした（この知らせは、ふっとばした子にしか来ない）。必殺技の発なら名前を必殺技に（P2-JOB-001）
		elseif event == "combo" then
			ComboCall.show(data) -- P2-COMBO-001: 自分のコンビの最後の技が当たった（この知らせは、当てた子にしか来ない）
		elseif event == "comboLight" then
			ComboCall.light(data) -- P2-COMBO-001: だれかのコンビが当たった場所の短い光（場所と色だけ）
		elseif event == "districtCall" then
			DistrictCall.show(data) -- TOWN-004: 自分が「その地区の技」を出した（この知らせは、出した子にしか来ない）
		elseif event == "districtLight" then
			DistrictCall.light(data) -- TOWN-004: だれかのかけ声の場所に、地区ごとの光（場所と光の種類だけ）
		elseif event == "district" then
			DistrictMap.onDistrict(data) -- TOWN-008: 自分が今いる地区が変わった（id だけ。本人にしか来ない）。画面のふちの色
		elseif event == "ringoutPop" then
			FallFx.pop(data) -- P2-FALL-001: だれかがリングアウトした場所のけむり（場所だけ）
			RingName.show(data) -- P2-RINGNAME-001: その場所の上に、ふっとばした技の名前（だれかは来ない）
		elseif event == "train" then
			TrainUI.set(data) -- P2-TRAIN-001: れんしゅうの設定（1 人の練習の本人にしか来ない）
		elseif event == "cheer" then
			CheerUI.onCheer(data) -- P2-CHEER-001: リング全体のおうえんの大きさ（だれが押したかは来ない）
		elseif event == "guardBlock" then
			GuardFx.block(data) -- P2-GUARD-001: だれかのガードが技を止めた場所（場所・体・はじかれたかだけ）
		elseif event == "blocked" and typeof(data) == "table" then
			GuardFx.blockedByOther(data.broken == true) -- P2-GUARD-001: 自分の技がガードで止められた（本人にしか来ない）
		elseif event == "ringout" then
			SoundFx.play("ringout") -- SOUND-001: 自分がリングの外へ出た
		elseif event == "special" and typeof(data) == "table" then
			-- P2-JOB-001: 自分の必殺ゲージ（この知らせは本人にしか来ない）
			special.max = typeof(data.max) == "number" and math.clamp(math.floor(data.max), 1, 99) or special.max
			special.charge = typeof(data.charge) == "number" and math.clamp(math.floor(data.charge), 0, special.max) or 0
			refreshCombat()
		elseif event == "specialStart" and typeof(data) == "table" then
			-- P2-JOB-001: 自分の必殺技が出た。名前を大きく。出しているあいだは手の技を出さない（サーバーと同じ長さ）
			local job = JobBook.get(data.job)
			if job then
				-- サーバーと同じ数え方: 2 発目からは、その発の区分の COOLDOWN だけ前の発からあく
				local total = 0
				for i, gesture in ipairs(job.steps) do
					if i > 1 then
						total += S.COMBAT.COOLDOWN[CombatMotionConfig.CLASS_OF[gesture]] or 0
					end
				end
				specialUntil = os.clock() + total
				-- P2-RAPID-002: 必殺技の最後の発を「前の技」にする（サーバーも最後の発を前の技として数える）
				lastAttackAt = specialUntil
				lastTech = CombatMotionConfig.CLASS_OF[job.steps[#job.steps]]
				lastExtra = myExtra()
				FinishFlash.special(job.id)
			end
		elseif event == "specialLight" then
			FinishFlash.specialLight(data) -- P2-JOB-001: だれかの必殺技の光（位置と色だけ）
		end
	end)

	-- モンコンを着ける・外すボタン（リングの近くだけ）。着ける前は下の中央、着けたあとは左上に小さく（refresh が置き直す）
	panel = UI.frame(UI.gui, UDim2.fromOffset(230, 70), UDim2.new(0.5, 0, 1, -14), nil, { anchor = Vector2.new(0.5, 1) })
	panel.Visible = false
	panel.Name = "SmashHud"
	countLabel = UI.label(panel, string.format(S.TEXT.count, 0), UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 0), { color = UI.colors.white, maxSize = 18 })
	local countStroke = Instance.new("UIStroke") -- 白い文字に紺のふち（どんな背景でも読める）
	countStroke.Color = UI.colors.ink
	countStroke.Thickness = 2
	countStroke.Parent = countLabel
	button = UI.button(panel, S.TEXT.ready_on_short, UDim2.new(1, 0, 0, 46), UDim2.new(0, 0, 1, 0), UI.colors.green, press, { anchor = Vector2.new(0, 1), maxSize = 22 })
	NavGuide.setButton("fight", button) -- FIRST-STEPS-001
	button.BackgroundTransparency = 0.1
	local buttonLimit = Instance.new("UISizeConstraint") -- 小さくなったとき（やめる）は、枠いっぱい
	buttonLimit.MaxSize = Vector2.new(230, 46)
	buttonLimit.Parent = button

	Remotes.SmashState.OnClientEvent:Connect(function(newState)
		if typeof(newState) == "table" then
			-- SOUND-001: 試合が始まったらゴング（モンコンを着けている人にだけ）
			local wasRunning = state ~= nil and state.phase == "running"
			if newState.phase == "running" and not wasRunning and player:GetAttribute("FightReady") == true then
				SoundFx.play("bell")
			end
			-- ONBOARD-30S-001: 1 人で着けたまま「待ち」になったとき（結果の画面のあとなど）から「3・2・1」を数え直す（Codex P3）
			local wasSoloWait = state ~= nil and state.phase == "idle" and state.readyCount == 1
			local soloWait = newState.phase == "idle" and newState.readyCount == 1
			if soloWait and not wasSoloWait and player:GetAttribute("FightReady") == true then
				readySince = os.clock()
			end
			state = newState
			refreshMusic()
			refresh()
		end
	end)
	ClientState.ModeChanged:Connect(refresh)
	player:GetAttributeChangedSignal("FightReady"):Connect(refreshMusic) -- SOUND-001
	-- ONBOARD-30S-001: 「3・2・1」（上のまん中・お知らせの帯〔Hud の Notice・上から 100、横向きのスマホは 70・高さ 34〕のすぐ下。
	-- 帯と重ねない・戦う 2 人とリングをなるべくかくさない大きさ）
	countLabel321 = UI.label(UI.gui, "", UDim2.fromOffset(80, 56), UDim2.new(0.5, 0, 0, 140), { anchor = Vector2.new(0.5, 0), maxSize = 56, color = UI.colors.white })
	UI.onLayout(function()
		local _, wide = UI.phone()
		countLabel321.Position = UDim2.new(0.5, 0, 0, wide and 110 or 140)
	end)
	countLabel321.Name = "PracticeCountdown"
	countLabel321.Visible = false
	countLabel321:SetAttribute("NoTranslate", true) -- 数字だけ
	local countStroke321 = Instance.new("UIStroke")
	countStroke321.Color = UI.colors.ink
	countStroke321.Thickness = 3
	countStroke321.Parent = countLabel321
	player:GetAttributeChangedSignal("FightReady"):Connect(function()
		readySince = player:GetAttribute("FightReady") == true and os.clock() or nil
		refreshCountdown()
	end)
	if player:GetAttribute("FightReady") == true then
		readySince = os.clock()
	end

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
