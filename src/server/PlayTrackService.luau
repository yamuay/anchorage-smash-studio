-- PLAY-TRACK-001: どんな行動をした人が長く遊ぶかを、Roblox の解析で見る（運営用）。
-- オーナーの指示（2026-12-19「プレイヤーがどのような行動でプレイが続くのかトラッキングできるようにして、
-- 機能を追加したり改善することで1週間で達成するプランにして。」）。ON/OFF は Config.PLAY_TRACK.ENABLED。
-- 子どもの安全と規約のための決まり:
--   ・送り先は Roblox の解析（AnalyticsService のカスタムイベント）だけ。外のサービス・シートへは送らない。
--   ・イベントの中身は、決まった英字の印（していること・した事・時間の区切り・はじめての人か）と秒だけ。
--     名前・UserId・表示名・チャット・場所の細かい数字は、中身に入れない。
--   ・ただし LogCustomEvent は Player を受け取るので、Roblox の中ではその人のイベントとして記録される。
--     グラフや表は集計だが、Creator Hub の「イベントを表示」（このゲームの解析を見る権限があるアカウントだけが開ける画面）では、
--     1 件ずつ User ID つきで見える。前からある Onboard… や RankReached のイベントと同じ。
--     記録をほかの人に見せる道具は作らない・ジムの会員の記録と照らし合わせない（PLAY-LOG-001 と同じ決まり）。
--   ・クライアントから新しく受け取る物はない（Remote なし）。サーバーが決めた出来事と、サーバーが見た様子だけ。
--   ・ゲームの保存（DataStore）には書かない（イベントは Roblox が記録する）。画面の文もふえない。遊びの中身（強さ・当たり・ごほうび）は変えない。
--   ・Studio では送らない（Config.PLAY_TRACK.IN_STUDIO が false の間。Roblox も公開したサーバーの分しか受け取らない）。
-- イベント（どれもカスタムフィールド 3 つまで。組み合わせは 8,000 より ずっと少ない）:
--   PlayAt    … 入ってから MARKS の秒まで残った時に 1 回ずつ。 [Mark・そのとき していること State・New]
--   PlayDo    … その回ではじめて ある事をした時に 1 回。        [した事 Act・した時の区切り At・New]
--   PlayKept  … 印つきの MARKS まで残った時、それまでにした事ごとに 1 回。 [Act・Mark・When]
--               When = EARLY 秒（1 分）までにした事なら "early"、あとなら "late"
--   PlayLeave … 出て行く時に 1 回（値 = つないでいた秒）。      [長さの区切り Len・最後に見た していること Last・New]
-- 読み方（どれも「数（Count）」で・同じ日付の範囲で・分母が 0 でない時だけ）:
--   「1 分までに X をした回が 3 分まで残る割合」＝ PlayKept(Act=X, Mark=m03, When=early) ÷ PlayKept(Act=X, Mark=m01)。
--   これを全部の回の PlayAt(m03) ÷ PlayAt(m01) とくらべる（全部の回には X をした回も入っている）。
--   数えるのは「回」（同じ人が 2 回来たら 2）。日付の変わり目をまたいだ回は、2 つの日に分かれて数えられる。
--   これは様子のくらべで、X が理由とは言い切れない（直しは、公開の前と後でくらべて確かめる）。
--   日付の範囲のはしでは、分母（m01）が範囲の外・分子（m03）が中、ということがある（数が少ない日は 1 日だけで見ない）。
--   ログ「送らなかったイベント」が出た日と、その次の日の割合は使わない（ログは、ここで捨てた数とよび出しの失敗だけで、
--   5 分に 1 回まで。そのせいで止めた あとの区切りの数・サーバーが閉じる直前の分は入らない。Roblox にとどいたかも分からない）。
-- PLAY-STEPS-003（オーナー 2026-12-25）: Config.PLAY_LOG.STEPS_DETAIL の時だけ、行動の記録の 1 行（シート roblox_play_steps）に
--   様子が変わった秒のならび（CHECK 秒ごとに見て、変わった時だけ足す）・はじめてのラッシュの終わった理由（RushService が知らせる）・
--   ラッシュの破壊の累計・技とビルの回数（mark と同じ出来事で毎回数える）を足す。解析のイベント（PlayAt など）の数と中身は変えない
-- 気をつける所:
--   ・State と Last は CHECK 秒ごとに見た様子（古いことがある・体がない間は none）。長さは つないでいた時間（止まっている間もふくむ）。
--   ・New は「はじめの案内の対象か」を OnboardService が保存を読めた時の答え（introSeen が false・前に試合を終えた人は back）。
--     読むのがおそくて案内を出さなかった回でも、読めていれば new になる。
--     読めるまで・読めなかった回・案内が OFF の時は、その回ずっと unknown。前に来て案内を終えていない人も new。
--   ・した事の意味は Config.PLAY_TRACK.ACTS のコメント（grow は「おして受けつけた」・landmark はランクの準備ができた回だけ、など）。
--   ・PlayLeave は出て行く時に送るので、とどかないことがある（落ちた時・サーバーが急に閉じた時）。数の土台は PlayAt。
--   ・Roblox の上限（1 分に 120 + 20 × 人数・ほかのイベントと合わせて）をこえないように、この係は 1 分の数を自分でおさえる
--     （下の send。こえた分は捨てて、イベントごとの捨てた数だけをログに出す）。
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Arena = require(Shared.Arena)

local T = Config.PLAY_TRACK
local LOG = Config.PLAY_LOG

-- PLAY-STEPS-003: 行動の記録の 1 行に、様子のならび・ラッシュの終わり・破壊の数・回数を足すか（Config.PLAY_LOG.STEPS_DETAIL）。
-- false なら何も集めない・送る中身は前と同じ 6 項目
local function detailOn(): boolean
	return type(LOG) == "table" and LOG.STEPS == true and LOG.STEPS_DETAIL == true
end

local PlayTrackService = {}

local F1 = Enum.AnalyticsCustomFieldKeys.CustomField01.Name
local F2 = Enum.AnalyticsCustomFieldKeys.CustomField02.Name
local F3 = Enum.AnalyticsCustomFieldKeys.CustomField03.Name

-- [player] = { t0, did = { [act] = した時（入ってからの秒） }, list = { act… }, last = していること, mark = 次の MARKS の番号, new = bool? }
-- PLAY-STEPS-003（STEPS_DETAIL の時だけ）: d = {
--   flow = { { 様子, 秒 }… }（変わった時だけ・40 こまで）, flowLast, cut = 41 こ目が来て切ったか,
--   n = { [act] = 回数 }（STEPS_COUNT の物だけ）,
--   rushT0 = はじめてのラッシュが始まった時（os.clock）, hits = { 秒の区切りごとの破壊の数 }, first = 最初の破壊までの秒, why = 終わった理由 }
local sessions = {}
local rushProbe: ((Player, boolean) -> string?)? = nil -- RushService が入れる: はじめてのラッシュの最中なら、今やめた時の理由
local FightReadyService, SmashMatchService, TownSparService -- init で読む（たがいに読み合わないように）
local PlayLogService = require(script.Parent.PlayLogService) -- PLAY-STEPS-001（PlayLogService はほかの係を読まない）

local function enabled(): boolean
	if not (type(T) == "table" and T.ENABLED == true) then
		return false
	end
	return T.IN_STUDIO == true or not RunService:IsStudio()
end

-- 長さの区切り（秒 → 決まった英字）。LEN = { { 上限の秒, 名前 }… }。どれにも入らなければ LEN_OVER
local function lenOf(seconds: number): string
	for _, row in ipairs(T.LEN) do
		if seconds < row[1] then
			return row[2]
		end
	end
	return T.LEN_OVER
end

local function newOf(s): string
	return if s.new == true then "new" elseif s.new == false then "back" else "unknown"
end

-- 送る数をおさえる（Roblox の上限は、ほかのイベントと合わせて 1 分に 120 + 20 × 人数）。
-- 1 分の上限 cap = RATE_BASE + RATE_PER × 人数（今いる人数で見る）。入れ物は cap の半分、1 分で cap の半分がもどる
-- ＝ 人数が変わらない間は、どの 1 分を取っても cap をこえない（人数が急にへった時は、へる前の分まで出ることがある）。物差しになる PlayAt・PlayLeave は入れ物を全部使える。
-- PlayDo・PlayKept は RATE_RESERVE の割合を残して使う（こんだ時に物差しを先に守る）。戻り値: 送れたか
local tokens, tokenAt = math.huge, os.clock() -- はじめは いっぱい（send が入れ物の大きさに切る）
local lost = {} -- [イベントの名前] = 捨てた・送れなかった数
local lostAny, lastWarn = false, -math.huge

local function send(player, name: string, value: number, a: string, b: string, c: string): boolean
	local now = os.clock()
	local size = (T.RATE_BASE + T.RATE_PER * #Players:GetPlayers()) / 2
	tokens = math.min(size, tokens + (now - tokenAt) * size / 60)
	tokenAt = now
	local keep = if name == "PlayAt" or name == "PlayLeave" then 0 else size * T.RATE_RESERVE
	if tokens - 1 < keep then
		lost[name] = (lost[name] or 0) + 1
		lostAny = true
		return false
	end
	tokens -= 1
	local ok = pcall(function()
		AnalyticsService:LogCustomEvent(player, name, value, { [F1] = a, [F2] = b, [F3] = c })
	end)
	if not ok then
		lost[name] = (lost[name] or 0) + 1
		lostAny = true
	end
	return ok
end

-- 送らなかった数だけを、イベントごとに 5 分に 1 回までログに出す（名前・ID・エラーの文面は出さない）。
-- このログが出た日の割合は、かたよっているかもしれない
local function report()
	local now = os.clock()
	if lostAny and now - lastWarn >= 300 then
		lastWarn = now
		local parts = {}
		for name, n in pairs(lost) do
			table.insert(parts, name .. " " .. n)
		end
		table.sort(parts)
		warn("[PlayTrackService] 送らなかったイベント: " .. table.concat(parts, "・"))
		lost, lostAny = {}, false
	end
end

-- 今 していること（サーバーが見た様子だけ）。決まった英字のどれか
local function stateOf(player): string
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return "none" -- 体がない（出直しの間など）
	end
	if player:GetAttribute("GiantTry") ~= nil then
		return "try" -- はじめての体験（光る輪のビル）
	end
	if TownSparService and TownSparService.isSparring(player) then
		return "townSpar"
	end
	if player:GetAttribute("StreetReady") == true then
		return if char:GetScale() > 1.5 then "town13" else "town1" -- 街のモンコン（13 倍・1 倍）
	end
	if SmashMatchService and SmashMatchService.isInMatch(player) then
		return "match" -- ジムの対戦・コーチとの練習
	end
	if FightReadyService and FightReadyService.isReady(player) then
		return "ready" -- ジムのモンコンを着けて待っている
	end
	return if Arena.inTown(root.Position) then "townWalk" else "gym"
end

-- ほかの係が呼ぶ: その子が ある事をした（act は Config.PLAY_TRACK.ACTS にある英字だけ。その回で 1 回だけ数える）
-- NAV-STORY-001: した事を、印を付ける前に StoryService にも知らせる（毎回・この表にない英字もそのまま渡す。保存や解析には使わない）。
-- newHook は、はじめての人かどうかが分かった時（setNew）に 1 回
local actHook: ((Player, string, string?) -> ())? = nil
local newHook: ((Player, boolean) -> ())? = nil
function PlayTrackService.setActHook(f: (Player, string, string?) -> (), onNew: ((Player, boolean) -> ())?)
	actHook = f
	newHook = onNew
end

-- skipHook（NAV-STORY-001・Codex A1 P2）: true なら StoryService には知らせない（神さま全員に勝った時の「god」＝同じ勝ちを 2 回数えない）。
-- tag: その出来事の相手の名前（名所の id など。StoryService が「別の名所か」を見るだけで、保存や解析には使わない）
function PlayTrackService.mark(player, act: string, skipHook: boolean?, tag: string?)
	if actHook and skipHook ~= true and player.Parent == Players then
		actHook(player, act, tag)
	end
	local s = sessions[player]
	if not s or T.ACTS[act] ~= true or player.Parent ~= Players then
		return
	end
	-- PLAY-STEPS-003: 回数は、印を付けるのと同じ出来事で毎回 1 つ足す（初回の印 PlayDo は下で今までどおり 1 回だけ）
	if s.d and s.d.n[act] ~= nil then
		s.d.n[act] += 1
	end
	if s.did[act] ~= nil then
		return
	end
	local at = os.clock() - s.t0
	s.did[act] = at
	table.insert(s.list, act)
	send(player, "PlayDo", 1, act, lenOf(at), newOf(s))
end

-- はじめの案内の対象か（OnboardService が、保存データを読んだあとに知らせる）
function PlayTrackService.setNew(player, isNew: boolean)
	if newHook and player.Parent == Players then
		newHook(player, isNew) -- NAV-STORY-001: ミッションの案内は、はじめての人だけ
	end
	local s = sessions[player]
	if s and s.new == nil then
		s.new = isNew
	end
end

-- PLAY-STEPS-003: はじめてのラッシュ（RushService が呼ぶ。その子の 1 回目の回だけ）。点の計算・ラッシュの秒は RushService のまま
function PlayTrackService.rushBegin(player)
	local s = sessions[player]
	local d = s and s.d
	if d and d.rushT0 == nil then
		d.rushT0 = os.clock()
		d.hits = table.create(#LOG.STEPS_RUSH_AT, 0)
	end
end

-- はじめてのラッシュの最中に、サーバーが点を足した建物・乗り物・大はにわ 1 つ（回を始めた 1 こ目は入れない）
function PlayTrackService.rushHit(player)
	local s = sessions[player]
	local d = s and s.d
	if not d or d.rushT0 == nil or d.why ~= nil then
		return
	end
	local dt = os.clock() - d.rushT0
	-- Codex A2 P2: 区切りのいちばん後ろ（30 秒）より後の破壊は数えない（first もこの中だけ。受け口は first ≤ 30 で、first があれば 30 秒の累計 ≥ 1 を確かめる）
	if dt > LOG.STEPS_RUSH_AT[#LOG.STEPS_RUSH_AT] then
		return
	end
	if d.first == nil then
		d.first = dt
	end
	for i, at in ipairs(LOG.STEPS_RUSH_AT) do
		if dt <= at then
			d.hits[i] += 1
		end
	end
end

-- はじめてのラッシュが終わった理由（1 回だけ。先に入った物を使う）。決まった英字だけ（ほかは other）
function PlayTrackService.rushEnd(player, why: string)
	local s = sessions[player]
	local d = s and s.d
	if not d or d.rushT0 == nil or d.why ~= nil then
		return
	end
	d.why = if table.find(LOG.STEPS_RUSH_END, why) then why else "other"
end

-- RushService が入れる。leaving = true は、その子が出て行く時（体がない・どれでもない → quit）
function PlayTrackService.setRushProbe(f: (Player, boolean) -> string?)
	rushProbe = f
end

-- まだ終わりの理由がない、はじめてのラッシュをしめる（出て行く時・サーバーが閉じる時）
local function closeRush(player, s, leaving: boolean)
	local d = s.d
	if not d or d.rushT0 == nil or d.why ~= nil then
		return
	end
	local why = nil
	if rushProbe then
		local ok, w = pcall(rushProbe, player, leaving)
		why = if ok then w else nil
	end
	-- RushService の回がもう無い（先に片づいた）のに理由がない時: 出て行く時は quit、ほかは other
	d.why = if why ~= nil and table.find(LOG.STEPS_RUSH_END, why) then why elseif leaving then "quit" else "other"
end

-- 様子が変わった時だけ { 様子, 秒 } を足す（2 秒ごとの全部は送らない）。
-- Codex A1 P2: 上限（40）までは変わった事をそのまま全部のこす。41 こ目からは、39 こ目を「切った印 other（39 こ目の秒）」に、
-- 40 こ目を「いちばん新しい様子」にする（そのあとも 40 こ目だけ書きかえる）
local function addFlow(s, state: string, elapsed: number)
	local d = s.d
	if not d or d.flowLast == state then
		return
	end
	d.flowLast = state
	local sec = math.floor(elapsed)
	local max = LOG.STEPS_FLOW_MAX
	if #d.flow < max then
		table.insert(d.flow, { state, sec })
		return
	end
	if not d.cut then
		d.cut = true
		d.flow[max - 1] = { "other", d.flow[max - 1][2] }
	end
	d.flow[max] = { state, sec }
end

-- 送る形のもと（PlayLogService が文字と数を確かめて作り直す）
local function detailOf(s)
	local d = s.d
	if not d then
		return nil
	end
	return {
		flow = table.clone(d.flow),
		rushEnd = if d.rushT0 ~= nil then (d.why or "other") else nil,
		rushHits = if d.rushT0 ~= nil then d.hits else nil,
		rushFirst = d.first,
		counts = d.n,
	}
end

-- 入ってから elapsed 秒までに こえた MARKS を送る。した事は、その区切りの秒までにした物だけ（見るのがおくれても ずれない）。
-- ある区切りの PlayAt を送れなかった回は、あとの区切りを送らない。ある事の PlayKept を送れなかったら、その事のあとの区切りも送らない
-- （分母がぬけた回が、あとの分子にだけ入って割合が 100% をこえないように）
local function cross(player, s, elapsed: number)
	local row = T.MARKS[s.mark]
	while row and elapsed >= row[1] do
		if not s.cut then
			if not send(player, "PlayAt", 1, row[2], s.last, newOf(s)) then
				s.cut = true
			end
		end
		if row[3] == true and not s.cut then
			for _, act in ipairs(s.list) do
				local at = s.did[act]
				if at <= row[1] and not s.keptCut[act] then
					if not send(player, "PlayKept", 1, act, row[2], if at <= T.EARLY then "early" else "late") then
						s.keptCut[act] = true
					end
				end
			end
		end
		s.mark += 1
		row = T.MARKS[s.mark]
	end
end

-- PLAY-STEPS-001: この回の行動のまとめを、名前・ID なしで自分のシートにも 1 行（Config.PLAY_LOG.STEPS）。1 回の遊びで 1 回だけ。
-- Roblox の解析は半日おくれ・一部しか出ないことがあるため。解析のイベントの数の上限とは別
local function steps(s, elapsed: number)
	if s.stepsDone then
		return
	end
	s.stepsDone = true
	local ok, err = pcall(function()
		local detail = detailOf(s) -- PLAY-STEPS-003（STEPS_DETAIL が false なら nil＝前と同じ 6 項目）
		if detail then
			PlayLogService.addSteps(elapsed, newOf(s), s.last, s.list, s.did, detail)
		else
			PlayLogService.addSteps(elapsed, newOf(s), s.last, s.list, s.did)
		end
	end)
	if not ok then
		warn("[PlayTrackService] steps " .. tostring(err))
	end
end

local function leave(player)
	local s = sessions[player]
	sessions[player] = nil -- 先に外す（2 回送らない）
	if not s then
		return
	end
	local elapsed = os.clock() - s.t0
	cross(player, s, elapsed) -- 区切りをこえた直後（次に見る前）に出て行った分
	local seconds = math.clamp(math.floor(elapsed), 0, T.SECONDS_MAX)
	send(player, "PlayLeave", seconds, lenOf(seconds), s.last, newOf(s))
	closeRush(player, s, true) -- PLAY-STEPS-003: ラッシュの最中に出て行った
	steps(s, elapsed)
end

function PlayTrackService.init()
	if not enabled() then
		return
	end
	FightReadyService = require(script.Parent.FightReadyService)
	SmashMatchService = require(script.Parent.SmashMatchService)
	TownSparService = require(script.Parent.TownSparService)
	local function join(player)
		if not sessions[player] then
			sessions[player] = { t0 = os.clock(), did = {}, list = {}, last = "none", mark = 1, new = nil, cut = false, keptCut = {} }
			if detailOn() then
				local n = {}
				for _, act in ipairs(LOG.STEPS_COUNT) do
					n[act] = 0
				end
				sessions[player].d = { flow = {}, flowLast = nil, n = n }
			end
		end
	end
	Players.PlayerAdded:Connect(join)
	for _, player in ipairs(Players:GetPlayers()) do
		join(player)
	end
	Players.PlayerRemoving:Connect(leave)
	-- PLAY-STEPS-001: サーバーが閉じるとき、まだ残っている人の分も、最後の送りの前にしめる（leave は 1 人 1 回だけ動く）
	-- 解析のイベント（PlayLeave など）はここでは出さない（閉じるときのイベントの出方は前のまま）
	PlayLogService.onClose(function()
		for player, s in pairs(sessions) do
			closeRush(player, s, false) -- PLAY-STEPS-003: サーバーが閉じた（出て行ったのではない → other など）
			steps(s, os.clock() - s.t0)
		end
	end)
	-- 最初の技: サーバーが受けつけて出した技だけ（ことわった送信は数えない）
	require(script.Parent.SmashCombatService).onAttack(function(player)
		PlayTrackService.mark(player, "attack")
	end)
	-- 自分で「大きく」をおした（サーバーが受けつけた時だけ。はじめての体験でサーバーが大きくした分は入らない）
	require(script.Parent.SizeService).onAskedGrow(function(player)
		PlayTrackService.mark(player, "grow")
	end)
	task.spawn(function()
		while true do
			task.wait(T.CHECK)
			local now = os.clock()
			for player, s in pairs(sessions) do
				if player.Parent == Players then
					s.last = stateOf(player)
					addFlow(s, s.last, now - s.t0) -- PLAY-STEPS-003
					cross(player, s, now - s.t0)
				end
			end
			report()
		end
	end)
end

-- 確認用（Studio の確認・テスト。PLAY-STEPS-003）: 今の回の「足す 4 項目のもと」を見る。quit = true なら、ラッシュの最中に出て行った時の
-- 理由をここで決めてから見る（回は続けたまま・何も送らない）。2 つ目の戻り値は、その回の印（PlayDo）のならび。Studio では Config.PLAY_TRACK.IN_STUDIO = true の間だけ回がある
PlayTrackService._peek = function(player, quit: boolean?)
	local s = sessions[player]
	if not s then
		return nil
	end
	if quit then
		closeRush(player, s, true)
	end
	return detailOf(s), table.clone(s.list) -- 2 つ目: その回ではじめてした事（印）のならび
end

return PlayTrackService
