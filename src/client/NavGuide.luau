-- NAV-10MIN-001（オーナー 2026-12-23「プレイ時間が10分を超えるまで、次にやることと向かうところのナビゲーションが出るようにしてください」）:
-- 入ってから Config.NAV_GUIDE.SECONDS 秒（10 分）の間、上の細い帯に「次にやること」を 1 つだけ出し、向かう所があれば帯の下に矢印と きょりを出す。
-- 本人の画面だけの見た目。もう届いている様子（属性 StreetReady・BodyScale・BodySizing・BodyCoolEnd・FightReady、光る輪の場所、街の範囲）から
-- クライアントで決める。サーバーへは何も送らない・新しい Remote なし・保存なし・解析に送らない・ごほうびなし・時間で引きとめる文は出さない。
-- 出す文は 1 つだけ（NEXT-GOAL-001 の「目当ては 1 つ」と同じ考え）:
--   ジム・ホール                         → とびらから街へ（矢印 = 街がわの扉の前・サーバーが Workspace の属性 NavTownDoor に書く）
--   街・モンコンなし                     → 緑のボタンでモンコン
--   街・モンコンあり・1 倍・待ちの間     → あと○秒でまた大きくなれる
--   街・モンコンあり・1 倍               → 「大きく」で 13 倍
--   街・モンコンあり・13 倍              → 次の光るビル（矢印 = 光る輪のビル）
-- NAV-LIMIT-001（オーナー 2026-12-24）: 矢印（放物線・▼・小さい矢印ときょり）は、はじめの ARROW_SECONDS 秒（5 分）だけ。そのあとは文だけ
-- 帯そのもの（出す・かくす・ほかの文との順番）は SmashHud が決める。はじめての体験・試合・リングのそば・大はにわのウェーブの文が先。
-- Config.NAV_GUIDE.ENABLED = false で前と同じ
-- FIRST-STEPS-001（オーナー 2026-12-24「ログイン直後に、大きくなって神々と戦うまでを矢印でナビゲーションするようにしてください。」・Config.NAV_GUIDE.STEPS）:
-- 入ってから、はじめて神さまと戦うまでは、13 倍になったあとの目当てを神さま（Workspace.TownGiants の Kind = "god"）にする。
-- 押すボタンがある番（「たたかう！」「大きく」）は、そのボタンの上に赤い ▼。扉と神さまの上にも赤い ▼。はじめての体験の間は、輪のビルへ赤い矢印。
-- 今の様子は、この画面だけの属性 NavSteps（案内の間 true）・NavGoal（目当てが神さまの間 "god"）で、ほかの画面の部品に知らせる
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)
local TownScale = require(Shared.TownScale)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)
local NavTrail = require(script.Parent.NavTrail) -- NAV-ARC-001: 放物線にならぶ大きな矢印
local TownGiants = require(script.Parent.TownGiants) -- FIRST-STEPS-001: 見えている神さまの場所（posOf）

local N = Config.NAV_GUIDE
local player = Players.LocalPlayer

local NavGuide = {}

local startAt = os.clock()
local ringAt: Vector3? = nil -- 今の光る輪のビルの場所（サーバーの giantTarget）
local ringLost = -math.huge -- RUSH-FOCUS-001: 輪が消えた時（ビルをこわしてから次の輪が出るまでの間、文を神さまにもどさない）
local rushEnd: number? = nil -- RUSH-FOCUS-001: 自分のラッシュが終わる時（この画面の時計）。回の外は nil
local rushNext = false -- RUSH-NEXT-001: 1 回目を時間いっぱいまで続けた終わりの知らせ（next）を受けて、次の回・off がまだ来ていない
local rushRound = 1 -- RUSH-GOD-001: その回が、この入室の何回目か（サーバーの知らせ）
local rushNeed = false -- RUSH-STAGE-001（Codex A3 P2）: ひとりでに始まった回で、まだ自分でビル・乗り物をこわしていない（サーバーの did = false）
local rushGoal: string? = nil -- RUN-10MIN-001: 今の回の目標の種類（たっせいしたあと・RUN が OFF なら nil）
local rushStage = false -- RUN-10MIN-001: 今の回が「冒険」の回か（目標をたっせいしたあとも true）
local rushBoss: string? = nil -- RUN-10MIN-001: 自分のボスの部品の名前（Workspace.TownGiants の子）
local arrowHolder, arrowMark, arrowDist
local shown = false
local onChange: (() -> ())? = nil
local lastText: string? = nil
local lastSteps = false -- FIRST-STEPS-001: 前に見た stepping()
local expired = false -- 入ってから SECONDS 秒がすぎた（もう出さない）
local arrowsOver = false -- NAV-LIMIT-001: 入ってから ARROW_SECONDS 秒がすぎた（矢印だけ、もう出さない。文は残す）
local ringConn: RBXScriptConnection? = nil

local function enabled(): boolean
	return type(N) == "table" and N.ENABLED == true and type(N.SECONDS) == "number" and type(N.TEXT) == "table"
end

local function rootPos(): Vector3?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position
	end
	return nil
end

-- ---- FIRST-STEPS-001 ----
local ST = if type(N) == "table" and type(N.STEPS) == "table" and N.STEPS.ENABLED == true then N.STEPS else nil
local stepsDone = false
local god: Instance? = nil -- 今の目当ての神さま（Workspace.TownGiants の子）
local nearFor = 0 -- 神さまの近くにいた秒
local lastSeen: number? = nil -- 同じ神さまを、技がとどくくらい近くで前に見た時刻（はなれた・目当てが変わった・小さくなった時は nil にもどす）
local closeText = false -- 「たおそう」の文を出しているか（ふちで文がちらちら変わらないように、出す時と消す時のきょりを変える）
local onGod = false -- 今の目当ては神さまか
local wasRushing = false -- RUSH-FOCUS-001: 前に見た時、ラッシュの間だったか（ラッシュの間の秒を「神さまのそば」に足さない）
local beaten = false -- RUSH-FOCUS-001: ラッシュの間に、近くの神さまがたおれた（案内を終わらせるのは、ラッシュが終わってから）
local buttons: { [string]: GuiObject } = {} -- 押すボタン（"fight" = たたかう！・"size" = 大きく）
local point: string? = nil -- 今、赤い ▼ で指すボタン
local mark: Vector3? = nil -- 今、赤い ▼ を出す場所（世界）

-- 神さまと戦うまでの案内の間か（FIRST-STEPS-001 だけ。属性 NavSteps はこちら）
local function firstSteps(): boolean
	return ST ~= nil and enabled() and not stepsDone and not expired and not arrowsOver -- 「矢印の先の…」の文は、矢印がある間だけ
end

-- NAV-STORY-001: 今のミッション（サーバーの StoryService が本人の属性に書く）。ない・全部終えた・スイッチ OFF の時は nil
local STORY = if type(N) == "table" then (N :: any).STORY else nil
local function storyNow(): (number?, any)
	if type(STORY) ~= "table" or STORY.ENABLED ~= true or type(STORY.CHAPTERS) ~= "table" or not enabled() or expired or arrowsOver then
		return nil, nil
	end
	local i = player:GetAttribute("StoryAt")
	local row = if type(i) == "number" then STORY.CHAPTERS[i] else nil
	if type(row) ~= "table" then
		return nil, nil
	end
	return i, row
end

-- 入ってから、文を出す秒・矢印を出す秒。ミッションが残っている間は STORY.SECONDS まで（NAV-STORY-001）。終えたら今までの秒
local function limits(): (number, number?)
	local text, arrows = N.SECONDS, N.ARROW_SECONDS
	if type(STORY) == "table" and STORY.ENABLED == true and type(STORY.SECONDS) == "number" and type(STORY.CHAPTERS) == "table" then
		local i = player:GetAttribute("StoryAt")
		if type(i) == "number" and STORY.CHAPTERS[i] ~= nil then -- Codex A1 P1: ミッションのある子（はじめての人）だけ。属性は 5 分よりずっと前に届く
			text = math.max(text, STORY.SECONDS)
			if type(arrows) == "number" then
				arrows = math.max(arrows, STORY.SECONDS)
			end
		end
	end
	return text, arrows
end

-- SmashHud が聞く: 神さまと戦うまでの案内の間か（ミッションの案内はふくまない。ウェーブの残りの数をかくすのは、この間だけ・Codex A1 P2）
function NavGuide.firstStepping(): boolean
	return firstSteps()
end

-- 大きなパネルと ▼ で案内している間か（神さまと戦うまでの案内か、ミッションの案内）
function NavGuide.stepping(): boolean
	return firstSteps() or (storyNow()) ~= nil
end

function NavGuide.setButton(name: string, button: GuiObject)
	buttons[name] = button
end

local function flatDist(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function godPos(node: Instance?): Vector3?
	if node == nil or node.Parent == nil or node:GetAttribute("Kind") ~= "god" or node:GetAttribute("State") == "down" then
		return nil
	end
	local hp, p = node:GetAttribute("Hp"), node:GetAttribute("P")
	if type(hp) ~= "number" or hp <= 0 or typeof(p) ~= "Vector3" then
		return nil
	end
	return p
end

-- 目当ての神さま（いちばん近い。今の目当てより ずっと近い時だけ変える）
local function pickGod(pos: Vector3): Vector3?
	local folder = Workspace:FindFirstChild("TownGiants")
	if not folder then
		god = nil
		return nil
	end
	local current = godPos(god)
	local best, bestAt = god, current
	local bestDist = if current then flatDist(current, pos) * (ST :: any).KEEP else math.huge
	for _, node in ipairs(folder:GetChildren()) do
		local p = if node ~= god then godPos(node) else nil
		if p then
			local d = flatDist(p, pos)
			if d < bestDist then
				best, bestAt, bestDist = node, p, d
			end
		end
	end
	god = if bestAt then best else nil
	return bestAt
end

-- 神さまの足もとから、頭の上の ▼ までの高さ
local function godTop(node: Instance): number
	local size = node:GetAttribute("Size")
	return Config.TOWN_GIANTS.BODY.HEIGHT * (if type(size) == "number" then size else 1) + 25
end

-- 今の「次にやること」と、向かう所（なければ nil）と、着いたと見るきょり。出さない時は nil
local function current(): (string?, Vector3?, number?)
	point, mark = nil, nil
	local seen = lastSeen
	lastSeen, onGod = nil, false -- 神さまの近くにいる時だけ、下で入れ直す（Codex A1 P1: 間があいた分の時間を足さない）
	if expired or not enabled() then
		return nil, nil, nil
	end
	local steps = NavGuide.stepping()
	if ClientState.mode ~= "lobby" or player:GetAttribute("FightReady") == true then
		return nil, nil, nil
	end
	if player:GetAttribute("GiantTry") == true then
		-- はじめての体験の間: 帯の文は SmashHud が体験の文を出す。ここは輪のビルへの矢印のため
		if steps and ringAt ~= nil and player:GetAttribute("BodySizing") ~= true then
			return N.TEXT.smash, ringAt, N.NEAR
		end
		return nil, nil, nil
	end
	local pos = rootPos()
	if not pos then
		return nil, nil, nil
	end
	local T = N.TEXT
	if not Arena.inTown(pos) then
		local door = Workspace:GetAttribute("NavTownDoor")
		if typeof(door) ~= "Vector3" then
			return nil, nil, nil -- 街がない place・まだ場所が届いていない
		end
		-- Codex A1 P2: 扉は、通るまで矢印を出す（街に入ると次の案内に変わる）
		if steps then
			mark = door + Vector3.new(0, 7, 0)
		end
		return T.to_town, door, if type(N.NEAR_DOOR) == "number" then N.NEAR_DOOR else 6
	end
	if player:GetAttribute("StreetReady") ~= true then
		if steps then
			point = "fight"
			return T.fight_button, nil, nil
		end
		return T.mongkol, nil, nil
	end
	local scale = player:GetAttribute("BodyScale")
	local big = type(scale) == "number" and scale > 1
	if player:GetAttribute("BodySizing") == true then
		return nil, nil, nil -- 大きさが変わっている最中は出さない（ちらつかせない）
	end
	if big then
		-- RUSH-GOD-001: 2 回目からのラッシュは、神さまがいる間は目当てを神さまのままにする（1 回目は今までどおりビル）。
		-- はじめの案内（STEPS）が終わったあとも、矢印を出す 5 分の間は同じ（知らせは神さま・矢印はビル、にならないように・Studio 12/26）
		local GOD = Config.SMASH_RUSH.GOD
		local wantGod = ST ~= nil and not arrowsOver and rushEnd ~= nil and os.clock() < rushEnd and rushRound > 1
			and not rushNeed -- RUSH-STAGE-001: クリアに要るのはビル・乗り物。こわすまでは目当てを光るビルのままにする（神さまへ向けない）
			and type(GOD) == "table" and GOD.ENABLED == true
			and not rushStage -- RUN-10MIN-001: 冒険の回では、目標が神さまの時だけ（すぐ下で）神さまを指す
		-- RUSH-NEXT-001: 1 回目のラッシュを時間いっぱいまで続けたあと（属性 RushKeep・サーバーだけが立てる）、次の回が始まるまでは、
		-- 目当てを「次の光るビル」のままにする（ラッシュの札の「次のビルで もう1回」と同じ向き。神さまへは変えない・ビルの ▼ も消さない）
		local afterRush = (ST :: any) ~= nil and (ST :: any).RUSH_NEXT == true and ringAt ~= nil and rushEnd == nil and rushNext
			and player:GetAttribute("RushKeep") == true -- Codex A1 P2: 終わりの知らせの印と属性の両方がそろった時だけ
		-- NAV-STORY-001: ラッシュの間と、そのすぐあと（上の afterRush）のほかは、今のミッションが目当てを決める
		local storyAt, storyRow = storyNow()
		if storyAt ~= nil and not afterRush and not (rushEnd ~= nil and os.clock() < rushEnd) then
			if storyAt > 1 then
				stepsDone = true -- 1 つ目を終えたら、神さまと戦うまでの案内（NavSteps）は終わり。ここからはミッションの案内
			end
			wasRushing = false
			local raw = STORY.TEXT[storyRow.text]
			local have, need = player:GetAttribute("StoryHave"), player:GetAttribute("StoryNeed")
			local text = if type(raw) == "string"
				then string.format(raw, storyAt, if type(have) == "number" then have else 0, if type(need) == "number" then need else storyRow.need)
				else nil
			if text == nil then
				return nil, nil, nil
			end
			if storyRow.kind == "god" then
				local at = pickGod(pos)
				if at ~= nil and god ~= nil then
					local p = TownGiants.posOf(god) or at
					onGod = true
					mark = p + Vector3.new(0, godTop(god), 0)
					return text, p, if ST ~= nil then ST.ARROW_NEAR else 60
				end
				return text, nil, nil -- 神さまがまだいない時は、文だけ
			elseif storyRow.kind == "building" or storyRow.kind == "rushDone" or storyRow.kind == "rushAgain" then
				return text, ringAt, if type(N.NEAR) == "number" then N.NEAR else 30
			end
			return text, nil, nil -- 乗り物・名所は、文だけ（行き先は 1 つに決まらない）
		end
		-- RUN-10MIN-001: 冒険の回の目標が神さま・ボスの間は、それを指す（はじめの案内の間でも同じ）。ほかの目標は、下の「光るビル」
		if rushStage and rushEnd ~= nil and os.clock() < rushEnd and (rushGoal == "god" or rushGoal == "boss") then
			wasRushing = true
			local left = math.max(0, math.ceil(rushEnd - os.clock()))
			local near = if ST ~= nil then ST.ARROW_NEAR else 60
			if rushGoal == "boss" then
				local folder = Workspace:FindFirstChild("TownGiants")
				local node = if folder and rushBoss then folder:FindFirstChild(rushBoss) else nil
				local at = if node then TownGiants.posOf(node) or node:GetAttribute("P") else nil
				if node ~= nil and typeof(at) == "Vector3" then
					onGod, god = true, node -- 毎コマの見回り（下の Heartbeat）が、このボスの見えている体について行く
					mark = at + Vector3.new(0, godTop(node), 0)
					return string.format(T.rush_boss, left), at, near
				end
				return string.format(T.rush_boss, left), nil, nil
			end
			local at = if ST ~= nil then pickGod(pos) else nil
			if at ~= nil and god ~= nil then
				local p = TownGiants.posOf(god) or at
				onGod = true
				mark = p + Vector3.new(0, godTop(god), 0)
				return string.format(T.rush_god, left), p, near
			end
			return string.format(T.rush_god, left), nil, nil
		end
		if afterRush then
			wasRushing = true -- 神さまのそばにいた秒は、この間も数えない（ラッシュの間と同じ）
		elseif rushNeed and rushEnd ~= nil and os.clock() < rushEnd and type(T.rush_go) == "string" then
			-- RUSH-STAGE-001（Codex A4 P2）: ひとりでに始まった回で、まだ自分でビル・乗り物をこわしていない間は、はじめの案内（steps）の間でも
			-- 神さまを指さない。目当ては光るビル（輪が出ていない間は文だけ）。神さまのそばにいた秒も数えない（ラッシュの間と同じ）
			wasRushing = true
			return string.format(T.rush_go, math.max(0, math.ceil(rushEnd - os.clock()))), ringAt, if type(N.NEAR) == "number" then N.NEAR else 30
		elseif steps or wantGod then
			local before = god
			local at = pickGod(pos)
			-- RUSH-FOCUS-001: ラッシュの間は、目当てを「次の光るビル」1 つにする（神さまがすぐ近くに来ても・たおれても変えない。そばにいた秒も数えない）
			local left = if (ST :: any).RUSH_FIRST == true and rushEnd ~= nil then math.ceil(rushEnd - os.clock()) else 0
			local godRush = wantGod and at ~= nil -- RUSH-GOD-001
			local rushing = left > 0 and not godRush and (ringAt ~= nil or os.clock() - ringLost < 2)
			-- 神さまのそばの秒・たおれた印で案内を終わらせるのは、どちらのラッシュも終わってから（2 回目の間は、たおしたら次の神さまを指す・Codex A1 P1）
			local inRush = rushing or godRush
			local count = not inRush and not wasRushing
			wasRushing = inRush
			if before ~= nil and seen ~= nil and before.Parent ~= nil
				and (before:GetAttribute("State") == "down" or before:GetAttribute("Hp") == 0) then
				beaten = true -- 近くにいた神さまがたおれた: ここまでの案内は終わり
			end
			if beaten and not inRush then
				stepsDone = true
			elseif at ~= nil and god ~= nil then
				local p = TownGiants.posOf(god) or at
				local dist = flatDist(p, pos)
				-- Codex A1 P1: 時間を数えるのは、横も高さも技がとどくくらいの時だけ（屋上と地上では数えない）
				if dist < ST.FIGHT_NEAR and math.abs(p.Y - pos.Y) < ST.FIGHT_HIGH then
					local now = os.clock()
					if seen ~= nil and before == god and count then
						nearFor += math.min(now - seen, 1)
					end
					lastSeen = now
				end
				if not inRush and nearFor >= ST.FIGHT then
					stepsDone = true
				else
					closeText = dist < (if closeText then ST.FAR_GOD else ST.NEAR_GOD)
					if not rushing then
						onGod = true
						mark = p + Vector3.new(0, godTop(god), 0)
						local text = if godRush then string.format(T.rush_god, math.ceil((rushEnd :: number) - os.clock()))
							elseif closeText then T.god_hit
							else T.god_go
						return text, p, ST.ARROW_NEAR
					end
				end
			end
			if rushing then
				return string.format(T.rush_go, left), ringAt, if type(N.NEAR) == "number" then N.NEAR else 30
			end
			-- 神さまがまだいない時は、下のふつうの案内（次の光るビル）
			mark = nil
		end
		-- Codex A1 P2: 光る輪が出ていない時（輪が無効・近くにビルがない）は「次の光るビル」と言わない
		if ringAt == nil then
			return nil, nil, nil
		end
		return T.smash, ringAt, if type(N.NEAR) == "number" then N.NEAR else 30
	end
	-- Codex A1 P2: 今は大きくなれない時（大きさの切りかえがない・街の 1 対 1 などで止められている）は「大きく」と言わない
	local sizeOn = (TownScale :: any).SIZE ~= nil -- 「大きく」のボタンがある時だけ（SizeClient と同じ見方）
	if not sizeOn or player:GetAttribute("BodySizeLocked") == true then
		return nil, nil, nil
	end
	local coolEnd = player:GetAttribute("BodyCoolEnd")
	if type(coolEnd) == "number" then
		local left = math.ceil(coolEnd - Workspace:GetServerTimeNow())
		if left > 0 then
			return string.format(T.cool, left), nil, nil
		end
	end
	if steps then
		point = "size"
	end
	return T.grow, nil, nil
end

-- 今の様子を、この画面だけの属性に書く（ミッションの行・次のビルの ▼ をかくすため。サーバーへは届かない）
local function publish()
	local steps = if firstSteps() then true else nil
	local story = if (storyNow()) ~= nil then true else nil -- NAV-STORY-001: ミッションの案内の間（左上のミッションの行をかくす）
	if player:GetAttribute("NavStory") ~= story then
		player:SetAttribute("NavStory", story)
	end
	if player:GetAttribute("NavSteps") ~= steps then
		player:SetAttribute("NavSteps", steps)
	end
	local goal = if onGod then "god" else nil -- RUSH-GOD-001: はじめの案内のあとのラッシュでも、ビルの ▼ と 2 つにしない
	if player:GetAttribute("NavGoal") ~= goal then
		player:SetAttribute("NavGoal", goal)
	end
end

-- 矢印と赤い線を、いっしょに消す（Codex A2 P1: 線だけ古い場所に残さない）
local beamRef: Beam? = nil
local tip: TextLabel? = nil -- FIRST-STEPS-001: 押すボタンの上の赤い ▼
local pin: BasePart? = nil -- FIRST-STEPS-001: 扉・神さまの上の赤い ▼
local function hideAll()
	if arrowHolder then
		arrowHolder.Visible = false
	end
	if beamRef then
		beamRef.Enabled = false
	end
	NavTrail.hide()
end

-- 見直した結果（CHECK 秒ごと。Codex A1 P2: 毎コマは調べない）
local curText: string? = nil
local curTarget: Vector3? = nil
local curNear: number? = nil

-- SmashHud が、帯に出す文を聞く
function NavGuide.text(): string?
	return curText
end

-- SmashHud が、今この案内を帯に出しているか（出していなければ矢印もかくす）と、帯の板・矢印を下げる高さを知らせる
-- inside（NAV-ARC-001）: 大きなミッションのパネルの時は、矢印ときょりをパネルの中の右上に置く（パネルの下に物をふやさない）
local isInside = false
function NavGuide.setShown(on: boolean, pill: GuiObject?, extraY: number?, inside: boolean?)
	shown = on
	if arrowHolder then
		if pill and arrowHolder.Parent ~= pill then
			arrowHolder.Parent = pill
		end
		if (inside == true) ~= isInside then
			isInside = inside == true
			arrowHolder.AnchorPoint = Vector2.new(if isInside then 1 else 0.5, 0)
			arrowHolder.BackgroundTransparency = if isInside then 1 else 0.2
			arrowMark.Size = if isInside then UDim2.fromOffset(20, 20) else UDim2.fromOffset(28, 28)
			arrowMark.Position = if isInside then UDim2.fromOffset(0, 0) else UDim2.fromOffset(6, 2)
			arrowDist.Size = if isInside then UDim2.new(1, -24, 1, 0) else UDim2.new(1, -44, 1, -6)
			arrowDist.Position = if isInside then UDim2.fromOffset(24, 0) else UDim2.fromOffset(38, 3)
			arrowDist.TextColor3 = if isInside then UI.colors.white else UI.colors.ink
		end
		if isInside then
			arrowHolder.Size = UDim2.fromOffset(80, 20)
			arrowHolder.Position = UDim2.new(1, -8, 0, 4)
			if not on then
				hideAll()
			end
			return
		end
		local y = 4 + (extraY or 0)
		local h = if y <= 0 then 26 else 32 -- FIRST-STEPS-001: たて画面のスマホでは、下のアンカレP の札に重ならないように、つめて低くする
		if arrowHolder.Size.Y.Offset ~= h then
			arrowHolder.Size = UDim2.fromOffset(112, h)
		end
		if arrowHolder.Position.Y.Offset ~= y or arrowHolder.Position.X.Scale ~= 0.5 then
			arrowHolder.Position = UDim2.new(0.5, 0, 1, y)
		end
		if not on then
			hideAll() -- Codex A2 P1: 矢印といっしょに赤い線も消す
		end
	end
end

-- 文が変わった時（秒の数字が変わった時もふくむ）に呼ぶ先（SmashHud の帯の書き直し）
function NavGuide.onChange(fn: () -> ())
	onChange = fn
end

-- FIRST-STEPS-001: 赤い ▼（白いふち）。ゆっくり上下に動かすのは init の見回り
local function redMark(size: UDim2): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = "NavTip"
	l.BackgroundTransparency = 1
	l.Active = false
	l.Size = size
	l.Text = "▼"
	l.TextScaled = true
	l.Font = Enum.Font.SourceSansBold
	l.TextColor3 = Color3.fromRGB(235, 50, 50)
	l:SetAttribute("NoTranslate", true)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 3
	stroke.Parent = l
	NavTrail.addIcon(l, 180) -- NAV-ICON-001: 同じ形を下向きに
	return l
end

local function buildSteps()
	local tipPx = if type((ST :: any).TIP_PX) == "number" then (ST :: any).TIP_PX else 52
	local pinPx = if type((ST :: any).PIN_PX) == "number" then (ST :: any).PIN_PX else 90
	local t = redMark(UDim2.fromOffset(tipPx, tipPx))
	t.AnchorPoint = Vector2.new(0.5, 1)
	t.ZIndex = 30
	tip = t
	local p = Instance.new("Part")
	p.Name = "NavPin"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(pinPx, pinPx)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Parent = p
	redMark(UDim2.fromScale(1, 1)).Parent = bb
	pin = p
end

-- 世界の場所が、画面のふちより内がわに見えているか
-- slack: 1 より小さいほど、ふちに近くても「見えている」とみなす
local function onScreen(cam: Camera, at: Vector3, slack: number): boolean
	local v = cam:WorldToViewportPoint(at)
	local size = cam.ViewportSize
	local mx, my = math.max(size.X * 0.05, 50) * slack, math.max(size.Y * 0.05, 50) * slack -- ▼ の札（90×90）の半分より内がわ（Codex A2 P2）
	return v.Z > 0 and v.X > mx and v.X < size.X - mx and v.Y > my and v.Y < size.Y - my
end

-- 毎コマ: 見せる番の ▼ だけを出す
local function stepMarks()
	if not (tip and pin) then
		return
	end
	local bob = math.sin(os.clock() * 5) -- ゆっくり上下（点めつしない）
	local button: GuiObject? = nil
	if shown and curText ~= nil and point ~= nil then
		button = buttons[point]
		if button == nil and point == "size" then
			-- 「大きく」のボタン（SizeClient が作る。街の外では gui ごと消えている）
			local gui = player:FindFirstChildOfClass("PlayerGui")
			local sizeGui = gui and gui:FindFirstChild("TownSizeGui")
			local found = sizeGui and sizeGui:FindFirstChild("SizeButton")
			if found and found:IsA("GuiObject") then
				buttons.size = found
				button = found
			end
		end
	end
	if tip.Parent ~= button then
		tip.Parent = button
	end
	if button then
		tip.Position = UDim2.new(0.5, 0, 0, -16 + 6 * bob)
	end
	if shown and curText ~= nil and mark ~= nil then
		pin.CFrame = CFrame.new(mark + Vector3.new(0, bob * (if onGod then 6 else 0.6), 0))
		if pin.Parent ~= Workspace then
			pin.Parent = Workspace
		end
	elseif pin.Parent ~= nil then
		pin.Parent = nil
	end
end

function NavGuide.init()
	if not enabled() then
		return
	end
	if ST ~= nil then
		buildSteps()
		player:SetAttribute("NavSteps", true)
		task.delay(ST.SECONDS, function()
			stepsDone = true
		end)
	end
	arrowHolder = UI.frame(UI.gui, UDim2.fromOffset(112, 32), UDim2.new(0.5, 0, 1, 4), UI.colors.panel, { anchor = Vector2.new(0.5, 0), radius = 16, transparency = 0.2 })
	arrowHolder.Name = "NavArrow"
	arrowHolder.Active = false
	arrowHolder.Visible = false
	-- オーナー 2026-12-23「ナビゲーションの赤い矢印が出ると、次の行動につながりやすいです。」: 矢印は赤（色だけに頼らないよう、形ときょりの数字も出す）
	arrowMark = UI.label(arrowHolder, "▲", UDim2.fromOffset(28, 28), UDim2.fromOffset(6, 2), { color = UI.colors.red, maxSize = 28 })
	NavTrail.addIcon(arrowMark, 0) -- NAV-ICON-001
	arrowDist = UI.label(arrowHolder, "", UDim2.new(1, -44, 1, -6), UDim2.fromOffset(38, 3), { color = UI.colors.ink, maxSize = 18 })
	-- 足もとから向かう所へのびる赤い線（本人の画面だけ・当たりなし）
	local beam, a0, a1 = nil, nil, nil
	local arc = NavTrail.enabled() -- NAV-ARC-001: 放物線の矢印の時は、赤い線を出さない
	if N.BEAM == true and not arc then
		a0 = Instance.new("Attachment")
		a0.Name = "NavFrom"
		a0.Parent = Workspace.Terrain
		a1 = Instance.new("Attachment")
		a1.Name = "NavTo"
		a1.Parent = Workspace.Terrain
		beam = Instance.new("Beam")
		beam.Name = "NavBeam"
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Color = ColorSequence.new(Color3.fromRGB(235, 50, 50))
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0.6) })
		beam.FaceCamera = true
		beam.LightEmission = 0.4
		beam.Segments = 1
		beam.Enabled = false
		beam.Parent = Workspace.Terrain
	end
	beamRef = beam
	ringConn = Remotes.Ui.OnClientEvent:Connect(function(event, data)
		if event == "giantTarget" and type(data) == "table" and typeof(data.center) == "Vector3" then
			ringAt = data.center
		elseif event == "giantTargetOff" then
			ringAt = nil
			ringLost = os.clock()
		elseif event == "rush" and type(data) == "table" and data.s ~= "invite" and data.s ~= "picked" then
			-- RUSH-FOCUS-001: 残りの秒は RushHud と同じく、知らせが届いた時からこの画面で数える
			rushEnd = if data.s == "run" and type(data.left) == "number" then os.clock() + data.left else nil
			rushRound = if type(data.round) == "number" then data.round else 1
			rushNeed = data.s == "run" and data.did == false
			rushGoal = if data.s == "run" and type(data.goal) == "table" and type(data.goal.kind) == "string" then data.goal.kind else nil
			rushBoss = if data.s == "run" and type(data.boss) == "string" then data.boss else nil
			local RUN = Config.SMASH_RUSH.RUN
			rushStage = data.s == "run" and data.stage ~= nil and type(RUN) == "table" and RUN.ENABLED == true
			rushNext = data.s == "end" and data.next == true -- RUSH-NEXT-001: 次の run・off・ほかの終わりで消える
		end
	end)
	local hideArrow = hideAll
	local nextCheck = 0
	local lastMeters, lastWidth = -1, -1
	local arrivedAt: Vector3?, arrivedText: string? = nil, nil -- 着いた時の目当てと文（まだ着いていない時は nil）
	local arrivedGod: Instance? = nil -- 着いた相手の神さま（同じ文のまま別の神さまに変わったら見直す・Codex A3 P2）
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now >= nextCheck then
			nextCheck = now + (if type(N.CHECK) == "number" then N.CHECK else 0.25)
			local textLimit, arrowLimit = limits() -- NAV-STORY-001
			if now - startAt >= textLimit then
				-- 時間がすぎた: 案内を終わらせ、部品を消して、毎コマの見回りも止める（Codex A1 P2）
				expired = true
				curText, curTarget, curNear = nil, nil, nil
				hideArrow()
				publish()
				if tip then
					tip:Destroy()
					tip = nil
				end
				if pin then
					pin:Destroy()
					pin = nil
				end
				if conn then
					conn:Disconnect()
				end
				if ringConn then
					ringConn:Disconnect()
				end
				arrowHolder:Destroy()
				arrowHolder = nil
				beamRef = nil
				NavTrail.destroy()
				if beam then
					beam:Destroy()
					a0:Destroy()
					a1:Destroy()
				end
				lastText = nil
				if onChange then
					onChange()
				end
				return
			end
			if not arrowsOver and type(arrowLimit) == "number" and now - startAt >= arrowLimit then
				arrowsOver = true
				hideArrow()
				NavTrail.destroy()
			end
			curText, curTarget, curNear = current()
			publish()
			local steps = NavGuide.stepping()
			if curText ~= lastText or steps ~= lastSteps then -- 案内の間が終わった時も、帯の大きさを直してもらう
				lastText = curText
				lastSteps = steps
				if onChange then
					onChange()
				end
			end
		end
		if onGod and god ~= nil and curTarget ~= nil then
			-- Codex A1 P1: 目当てえらびは CHECK 秒ごとのまま、場所だけは見えている体に毎コマついて行く
			local p = TownGiants.posOf(god)
			if p then
				curTarget = p
				mark = p + Vector3.new(0, godTop(god), 0)
			end
		end
		stepMarks()
		if arrowsOver then
			return
		end
		-- ここから下は、矢印が見える間だけ
		if not (shown and curText ~= nil and curTarget ~= nil) then
			if arrowHolder.Visible or (beam and beam.Enabled) then -- 放物線の矢印は、いつも arrowHolder といっしょに出す
				hideArrow()
			end
			return
		end
		local pos = rootPos()
		local cam = Workspace.CurrentCamera
		if not (pos and cam) then
			hideArrow()
			return
		end
		local target = curTarget
		local flat = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
		-- Codex A1 P2: 場所の ▼ がある番は、▼ が画面に入っていない間は、近くでも矢印を残す（どちらを向けばよいか分かるように）
		-- NAV-ARC-001: 着いた後は、少しはなれる・ふちに寄るだけではもどさない（出たり消えたりさせない）。目当てが変わったら見直す
		if arrivedAt ~= nil and (arrivedText ~= curText or arrivedGod ~= (if onGod then god else nil) or (not onGod and arrivedAt ~= target)) then
			arrivedAt = nil
		end
		local stay = arc and arrivedAt ~= nil -- 赤い線にもどした時（ARC = false）は前と同じ
		local near = math.max(curNear or 30, 0.5) * (if stay then 1.15 else 1)
		if flat.Magnitude < near and (mark == nil or onScreen(cam, mark, if stay then 0.5 else 1) or flat.Magnitude < 0.5) then
			arrivedAt, arrivedText, arrivedGod = target, curText, if onGod then god else nil
			hideArrow() -- もう着いている
			return
		end
		arrivedAt = nil
		local v = cam.CFrame:VectorToObjectSpace(flat)
		arrowMark.Rotation = math.deg(math.atan2(v.X, -v.Z)) -- 上 = カメラの前
		local meters = math.floor(flat.Magnitude * (if type(N.METERS_PER_STUD) == "number" then N.METERS_PER_STUD else 0.28) + 0.5)
		if meters ~= lastMeters then
			lastMeters = meters
			arrowDist.Text = string.format(N.TEXT.dist, meters)
		end
		arrowHolder.Visible = true
		if arc then
			local scale = player:GetAttribute("BodyScale")
			local k = if type(scale) == "number" and scale > 1 then scale else 1
			-- 終わりの所: 神さまは体のまん中あたり、扉は ▼ の少し下、ビルは輪のまん中（自分の足もとより下にはしない）
			local to = target
			if mark ~= nil then
				to = Vector3.new(target.X, if onGod then target.Y + (mark.Y - target.Y) * 0.55 else mark.Y - 3, target.Z)
			else
				to = Vector3.new(target.X, math.max(target.Y, pos.Y - k), target.Z)
			end
			NavTrail.show(Vector3.new(pos.X, pos.Y - 2 * k, pos.Z), to, cam)
		end
		if beam and a0 and a1 then
			-- 足もと（体の大きさに合わせた高さ）から、向かう所の同じ高さへ。太さも体の大きさに合わせる
			local scale = player:GetAttribute("BodyScale")
			local k = if type(scale) == "number" and scale > 1 then scale else 1
			local y = pos.Y - 2.5 * k + 0.6 * k
			a0.WorldPosition = Vector3.new(pos.X, y, pos.Z) + flat.Unit * (3 * k)
			a1.WorldPosition = Vector3.new(target.X, y, target.Z)
			local w = (if type(N.BEAM_WIDTH) == "number" then N.BEAM_WIDTH else 0.8) * k
			if w ~= lastWidth then
				lastWidth = w
				beam.Width0 = w
				beam.Width1 = w
			end
			beam.Enabled = true
		end
	end)
end

return NavGuide
