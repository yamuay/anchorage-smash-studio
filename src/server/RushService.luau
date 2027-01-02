-- SMASH-RUSH-001（Ryota 2026-12-21「リーチ数が7になりましたが、まだまだ効果が薄いです。期限内にリーチ100を達成するPDCAを回してください」）:
-- 街で 13 倍の子が、はじめての体験のあとにビル・乗り物・大はにわをたおすと「ドカーン・ラッシュ」（Config.SMASH_RUSH.SECONDS 秒）が始まる。
-- 調べ（12/19・はじめての体験を始めた 93 人）: 1 こ目のビル 66 人・5 こ全部 39 人。どの行動をした人も 3 分まで残るのは 2 割前後で、
-- 体験を終えても残らない＝「ここまで」という区切りのある遊びが、体験のあとにない（仮説）。
-- そこで、点を数えて「○点！」で 1 回終わり、次のビルをこわすと もう 1 回、という短い回を足す。
-- 決まり:
--   ・点はサーバーが決めた出来事だけで足す（TownSmashService の建物・乗り物、TownGiantService の大はにわ）。クライアントからは何も受け取らない。
--   ・大はにわの点は、当てた子みんなに入る（TownGiantService の「たおした数」と同じ決まり＝力を合わせた子みんなの手がら）。ただし その時 13 倍で街にいる子だけ。
--   ・ごほうびなし・保存なし（ベストは その回の入室の間だけ）・強さや当たりは変えない・ランクのパワーも変えない。
--   ・時間で引きとめるごほうびではない（残り時間は 1 回の遊びの長さ。やめても何も失わない・文でも言わない）。
--   ・本人の画面だけ（Remotes.Ui の "rush" と、今あるお知らせ "notice"）。
--   ・ENABLED = false で前と同じ（何も数えない・何も出さない）
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)
local TownScale = require(Shared.TownScale) :: any

local StreetFightService = require(script.Parent.StreetFightService)
local TownSmashService = require(script.Parent.TownSmashService)
local GuideRingService = require(script.Parent.GuideRingService) -- RUSH-BLAST-001: 今の光る輪のビルをまきこまない
local TownGiantService = require(script.Parent.TownGiantService)
local PlayTrackService = require(script.Parent.PlayTrackService)
local SmashCombatService = require(script.Parent.SmashCombatService)

local R = Config.SMASH_RUSH

local RushService = {}

-- [player] = { endAt = 終わる時（nil = 回の外）, score, best, rounds = 始めた回の数, lastEnd = 前の回が終わった時 }
local state = {}
local tryEndAt: { [Player]: number } = {} -- はじめての体験（属性 GiantTry）が外れた時。ほめる文・土はにわの知らせを読む間は始めない（Codex P1）

local function enabled(): boolean
	return type(R) == "table" and R.ENABLED == true
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- 街のモンコンを着けて街にいて、13 倍で、街の 1 対 1 の間ではない（Codex P1/P2）。
-- strict = true: 点を足す・回を始める時。大きさが変わっている最中（属性 BodySizing）は 13 倍と見ない（1 倍から大きくなる途中で点を入れない）
-- strict = false: 回を続けてよいかを見る時。変わっている最中は切らない（ちらっと 1 倍に見えても回を切らない）
local function inPlay(player: Player, strict: boolean): boolean
	local root = rootOf(player)
	if root == nil or not StreetFightService.isActive(player) or not Arena.inTown(root.Position) then
		return false
	end
	if SmashCombatService.inTownPair(player) then
		return false
	end
	local sizing = player:GetAttribute("BodySizing") == true
	local scale = player:GetAttribute("BodyScale")
	if type(scale) == "number" and scale > 1 then
		return not (strict and sizing)
	end
	return sizing and not strict
end

-- PLAY-STEPS-003: 回を続けられなくなった理由（行動の記録だけに使う。回の終わり方・点は変えない）。
-- 任務書の順（full は呼ぶ側で先に見る）: 街の 1 対 1 → 体がない → モンコンを外した → 街の外 → 1 倍にもどった → どれでもない
local function whyOut(player: Player): string
	if SmashCombatService.inTownPair(player) then
		return "pair"
	end
	local root = rootOf(player)
	if root == nil then
		return "noBody"
	end
	if not StreetFightService.isActive(player) then
		return "unequip"
	end
	if not Arena.inTown(root.Position) then
		return "leaveTown"
	end
	local scale = player:GetAttribute("BodyScale")
	if not (type(scale) == "number" and scale > 1) then
		return "shrink"
	end
	return "other"
end

-- PLAY-STEPS-003: はじめてのラッシュ（その子の 1 回目）の最中なら、今そこで終わった時の理由。leaving = 出て行く時。
-- 出て行く時の「体がない」「どれでもない」は quit（出て行く途中で体が先に消えることがあるため）
local function firstWhy(player: Player, s, now: number, leaving: boolean): string?
	if not s or s.rounds ~= 1 or s.endAt == nil then
		return nil
	end
	if now >= s.endAt and inPlay(player, false) then
		return "full"
	end
	local w = whyOut(player)
	if leaving and (w == "noBody" or w == "other") then
		return "quit"
	end
	return w
end

-- RUSH-LINK-001: 取っておいた点（説明は下の bank）
local banked: { [Player]: number } = {}
-- RUSH-STAGE-001（Codex A1 P1）: 取っておいた点の中に、自分でこわしたビル・乗り物が入っているか（banked がある間だけ意味を持つ）。
-- RUN-10MIN-001（Codex A1 P2）: 値は、そのうち自分で直接こわしたビルの数（乗り物だけなら 0）。nil = 自分でした事なし
local bankAct: { [Player]: number } = {}
-- RUSH-STAGE-001（Codex A1 P1）: 次の回がひとりでに始まるのを待っている子（毎コマ、続けてよい様子かを見る）
local autoWait: { [Player]: boolean } = {}

-- 回を始めてよい: はじめての体験の間ではなく、体験が終わってから AFTER_TRY 秒たっている
local function canStart(player: Player, now: number): boolean
	if banked[player] ~= nil and not inPlay(player, false) then
		banked[player] = nil; bankAct[player] = nil -- 街の外・1 対 1・1 倍と分かった所では、いつも消す（お知らせの相手をえらぶ時も・Codex A3 P1）
	end
	if player:GetAttribute("GiantTry") ~= nil then
		return false
	end
	local t = tryEndAt[player]
	if t ~= nil and now - t < R.AFTER_TRY then
		return false
	end
	return inPlay(player, true)
end

-- NEXT-GOAL-001: 体験が終わってから、その子のはじめてのラッシュが終わるまで、属性 FirstGoal を立てる
-- （RankHud が左上のミッションの行をかくす＝目当てを「次の光るビル」1 つにする）。
-- 外す時: はじめての回が終わった・MAX 秒たった・GRACE 秒よりあとに 1 倍にもどった／街を出た／モンコンを外した・ぬけた
local N = Config.ONBOARD and Config.ONBOARD.GIANT and Config.ONBOARD.GIANT.NEXT_GOAL
local goalFrom: { [Player]: number } = {}
local function goalOn(): boolean
	return type(N) == "table" and N.ENABLED == true and type(N.MAX) == "number" and N.MAX > 0
end
local function goalClear(player: Player)
	if goalFrom[player] ~= nil then
		goalFrom[player] = nil
		if player.Parent == Players then
			player:SetAttribute("FirstGoal", nil)
		end
	end
end

-- RUSH-STAGE-001: ラッシュをステージの続き物にする（説明は Config.SMASH_RUSH.STAGE）
local S = if type(R) == "table" then R.STAGE else nil
local function stageOn(): boolean
	return type(S) == "table" and S.ENABLED == true and type(S.GAP) == "number" and S.GAP > 0
end

-- RUSH-KEEP-002: 1 回目のラッシュが始まった子に、属性 RushKeep を立てる（SizeService・SizeClient が「小さく」を止める）。
-- 始まった時から立てるので、体験のあと FirstGoal が 90 秒で外れても、1 回目のとちゅうでボタンは出ない（Codex A1 P1）。
-- 1 回目を時間いっぱいまで続けたら、そこから RUSH_KEEP_AFTER 秒を数え始める。とちゅうで切れたら外す
-- 外す時: 2 回目の回が終わった・RUSH_KEEP_AFTER 秒たった（2 回目の最中なら、その終わりまで待つ）・1 倍にもどった・モンコンを外した・ぬけた
-- RUSH-KEEP-003: スイッチ RUSH_KEEP_RUN が true なら、2 回目からも「回の間」と「次の回がひとりでに始まるのを待つ間」は立てたままにする。
-- 続かなくなった時（全ステージ クリア・自分で何もこわさなかった・予定が消えた）に外す
local keepFrom: { [Player]: number } = {}
local function keepRun(): boolean
	return TownScale.SIZE ~= nil and TownScale.SIZE.RUSH_KEEP_RUN == true and stageOn()
end
local function keepClear(player: Player)
	if keepFrom[player] ~= nil then
		keepFrom[player] = nil
		if player.Parent == Players then
			player:SetAttribute("RushKeep", nil)
		end
	end
end
local function keepStart(player: Player, timed: boolean)
	local sec = if TownScale.SIZE then TownScale.SIZE.RUSH_KEEP_AFTER else nil
	if type(sec) ~= "number" or sec <= 0 or player.Parent ~= Players or not inPlay(player, true) then
		keepClear(player) -- 数え始められない時は、立ったままにしない
		return
	end
	local from = os.clock()
	keepFrom[player] = from
	player:SetAttribute("RushKeep", true)
	if not timed then
		return
	end
	task.delay(sec, function()
		local s = state[player]
		if keepFrom[player] == from and not (s and (s.endAt ~= nil or (keepRun() and s.autoAt ~= nil))) then
			keepClear(player)
		end
	end)
end

-- RUSH-PEAK-001: 星（自分でこわしたビル・乗り物の数・上限 STARS）と「時間いっぱいで終わった」を、今の "rush" の知らせに付ける
local P = if type(R) == "table" then R.PEAK else nil
local function peakOn(): boolean
	return type(P) == "table" and P.ENABLED == true and type(P.STARS) == "number" and P.STARS >= 1
end

local function stageGoal(n: number): number
	local g = if type(S.GOALS) == "table" then S.GOALS[n] else nil
	if type(g) ~= "number" then
		g = S.GOAL
	end
	return if type(g) == "number" and g > 0 then g else 1 -- 0 点の回（何もしなかった）は、いつもクリアにしない
end
-- RUN-10MIN-001: ステージごとの目標・えらぶパワー・ボス（説明は Config.SMASH_RUSH.RUN）。STAGE が ON の時だけ
local RUN = if type(R) == "table" then R.RUN else nil
local function runOn(): boolean
	return stageOn() and type(RUN) == "table" and RUN.ENABLED == true and type(RUN.STAGES) == "table" and #RUN.STAGES > 0
end
local function stageCount(): number
	if runOn() then
		local n = 0
		for _, g in ipairs(RUN.STAGES) do
			if g.kind == "boss" and RUN.BOSS ~= true then
				break -- ボスを入れない間は、その手前まで
			end
			n += 1
		end
		return math.max(n, 1)
	end
	return if type(S.COUNT) == "number" then S.COUNT else 10
end
-- 今の回が動いている間だけのパワーの数（1 = 強く・2 = 広く・3 = つながる）
local function powerOf(player: Player?, index: number): number
	local s = if player then state[player] else nil
	if not runOn() or not s or s.endAt == nil or type(s.power) ~= "table" then
		return 0
	end
	-- Codex A1 P2: 見回り（0.5 秒）が回を終わらせる前でも、時間が来た・街を出た・1 対 1 が始まった所で効かなくなる
	if os.clock() >= s.endAt or not inPlay(player :: Player, true) then
		return 0
	end
	return s.power[index] or 0
end
-- パワーをえらんでいる間（答えか時間切れまで、次の回は始めない）
local function picking(s): boolean
	return s ~= nil and s.pickUntil ~= nil
end
local function takePower(s, index: number)
	s.pickUntil = nil
	s.power = s.power or { 0, 0, 0 }
	s.power[index] = math.min((s.power[index] or 0) + 1, #RUN.STAGES)
end
local function tell(player: Player, data)
	Remotes.Ui:FireClient(player, "rush", data)
end

-- RUSH-TEAM-001: 今ラッシュ中の子へ、札の中身を送る。2 人以上が同時にラッシュ中なら、みんなに「みんなで ○点」（合計）も付ける。
-- only = 点が入った本人（1 人だけの時は本人にだけ送る＝前と同じ）。nil = だれかの回が終わった時（残った子の札を直す）
local inviteAt: { [Player]: number } = {}
-- RUN-10MIN-001: 今の回の目標がたっせいできたかを見る。たっせいしたら 1 回だけ知らせる。
-- 目標が「点」の時は今の点、ほかは s.have（下の progress が数える）
local function checkGoal(player: Player, s, now: number)
	local g = s.goal
	if g == nil or s.met or s.endAt == nil then
		return
	end
	if g.kind == "score" then
		s.have = s.score
	end
	if s.have < g.need then
		return
	end
	s.met = true
	if g.kind == "boss" then
		s.endAt = math.min(s.endAt, now + RUN.BOSS_LEFT)
		Remotes.Ui:FireClient(player, "notice", R.TEXT.run_boss_down)
		return
	end
	-- RUN-STAGE2-002: たっせいしたら left 秒で回を終えて、クリアとパワーえらびへ進める（長くはしない・left がない目標は時間いっぱいまで）
	if type(g.left) == "number" and g.left > 0 then
		s.endAt = math.min(s.endAt, now + g.left)
	end
	if now - (s.startAt or now) >= 1 then -- 回を始めた 1 こでもうたっせい（ステージ 1）なら、「スタート！」の字を消さない
		Remotes.Ui:FireClient(player, "notice", R.TEXT.run_met)
	end
end
-- 目標の種類が合う時だけ数える（回が動いている間だけ。呼ぶ側が見る）
local function progress(s, kind: string)
	if s.goal ~= nil and s.goal.kind == kind and not s.met then
		s.have = math.min(s.have + 1, s.goal.need)
	end
end
local teamDirty = false -- ほかの子の札の「みんなで」を、次の見回りで直す
local function tellRunning(now: number, only: Player?)
	local mine = if only then state[only] else nil
	if only and mine then
		checkGoal(only, mine, now) -- RUN-10MIN-001: 札を送る前に見る（ボスをたおした時と、left のある目標をたっせいした時は、のこりの秒も変わる）
	end
	local list = {}
	local sum = 0
	for p, st in pairs(state) do
		if st.endAt ~= nil and now < st.endAt and p.Parent == Players then
			table.insert(list, p)
			sum += st.score
		end
	end
	local team = if R.TEAM == true and #list >= 2 then math.min(sum, R.SCORE_MAX) else nil
	for _, p in ipairs(list) do
		local st = state[p]
		-- 本人（点が入った子）にはすぐ送る。ほかの子には、見回り（CHECK 秒ごと・only = nil）で、合計が前に送った数と変わった時だけ送る
		-- （Codex P2: 点が入るたびに全員へ送らない・同じ札を送り直さない・上限に着いたあとは送らない）
		if p == only or (only == nil and st.teamSent ~= team) then
			st.teamSent = team
			-- RUSH-PEAK-001: stars は PEAK が ON の時だけ付ける（OFF なら札も音も前と同じ）
			local stars = if peakOn() then math.clamp(st.stars or 0, 0, P.STARS) else nil
			tell(p, { s = "run", left = math.max(0, st.endAt - now), score = st.score, best = st.best, team = team, round = st.rounds, stars = stars,
				stage = if stageOn() then st.stage else nil, -- RUSH-STAGE-001: 札の「ステージ○」
				-- Codex A3 P2: ひとりでに始まった回で、まだ自分でビル・乗り物をこわしていない間だけ false（本人の画面の矢印を光るビルのままにする）
				did = if stageOn() and st.did == false and st.rounds > 1 then false else nil,
				-- RUN-10MIN-001: 目標の種類・今の数・要る数（たっせいしたら付けない＝札は点にもどる）・ボスの部品の名前（矢印用）
				goal = if st.goal and not st.met then { kind = st.goal.kind, have = st.have, need = st.goal.need } else nil,
				boss = if st.met then nil else st.bossNode })
			if team ~= nil and not st.teamMarked then
				st.teamMarked = true
				PlayTrackService.mark(p, "rushTeam") -- 札に「みんなで」を付けて送った時（1 回の入室で 1 回だけ）
			end
		elseif st.teamSent ~= team then
			teamDirty = true
		end
	end
end

-- RUSH-LINK-001: 回を始められない間にこわした分の点。次の回の始めの点に足す（保存しない・画面にも出さない）
local L = if type(R) == "table" then R.LINK else nil
local function linkOn(): boolean
	return type(L) == "table" and L.ENABLED == true
end
local function bank(player: Player, points: number, own: boolean?, kind: string?)
	if not inPlay(player, false) then
		banked[player] = nil; bankAct[player] = nil -- 街の外・街の 1 対 1・1 倍と分かったら、その場で消す（Codex A2 P1）
		return
	end
	-- 点になるのは、ふつうの点と同じ「街で 13 倍」の時だけ。はじめての体験の間（GiantTry）は取っておかない
	if linkOn() and player:GetAttribute("GiantTry") == nil and inPlay(player, true) then
		banked[player] = math.min((banked[player] or 0) + points, R.SCORE_MAX)
		if own then
			bankAct[player] = (bankAct[player] or 0) + (if kind == "building" then 1 else 0)
		end
	end
end

-- RUSH-STAGE-001（Codex A1 P1）: ひとりでに始まる予定を消す（札の「ステージ○ まで ○秒」も消す）。
-- 見回り（0.5 秒）を待たずに、モンコンを外した・街の 1 対 1 が始まった・小さくなった・街を出た その場で呼ぶ
local function autoCancel(player: Player, quiet: boolean?)
	autoWait[player] = nil
	local s = state[player]
	if s ~= nil and picking(s) then
		-- RUN-10MIN-001: えらぶ板も消える（"off" で画面が消す）。クリアでもらった 1 つは、なくさずに「いつもの 1 つ」で渡す（Codex A2 P2）
		takePower(s, RUN.DEFAULT)
	end
	if s ~= nil and s.autoAt ~= nil then
		s.autoAt = nil
		if s.endAt == nil and s.rounds > 1 and keepRun() then
			keepClear(player) -- RUSH-KEEP-003: 続きの予定が消えたら、「小さく」をまた使えるようにする（1 回目のあとは、前と同じ 45 秒で外れる）
		end
		if not quiet and s.endAt == nil and player.Parent == Players then
			tell(player, { s = "off" })
		end
	end
end

-- full = 時間いっぱいまで続けた（行動の記録の rushDone は この時だけ。Codex P1）
local function finish(player: Player, s, show: boolean, full: boolean?)
	if s.rounds == 1 then
		PlayTrackService.rushEnd(player, if full then "full" else whyOut(player)) -- PLAY-STEPS-003: はじめての回の終わり方だけ
	end
	local score = s.score
	local before = s.best
	s.endAt = nil
	s.lastEnd = os.clock()
	if s.bossId ~= nil then
		s.bossId, s.bossNode = nil, nil
		pcall(TownGiantService.endRunBoss, player) -- RUN-10MIN-001: まだ立っているボスを消す（下の introBridge より先）
	end
	local firstFull = s.rounds == 1 and full == true
	-- RUSH-NEXT-001: 1 回目を時間いっぱいまで続けた回の終わり（下の end の知らせに付ける）。
	-- Codex A2 P2: 回のとちゅうでモンコンを外すなどして RushKeep が 1 度消えた回には付けない（着け直して時間切れまで行っても、案内は前と同じ）
	local nextMark = firstFull and keepFrom[player] ~= nil
	if firstFull then
		keepStart(player, true) -- RUSH-KEEP-002: ここから 45 秒を数える（属性は 1 回目が始まった時から立ったまま）
	elseif not (keepRun() and show) then
		keepClear(player) -- RUSH-KEEP-003: 次の回へ続くかもしれない時は、下の予定（autoAt）が決まってから見る
	end
	goalClear(player) -- NEXT-GOAL-001: はじめての回が終わったら、左上のミッションを出す
	if R.TEAM == true then
		teamDirty = true -- RUSH-TEAM-001: 残った子の「みんなで」を、次の見回りで直す（1 人になったら消える）
	end
	if not show then
		tell(player, { s = "off" })
		return
	end
	local newBest = before > 0 and score > before
	s.best = math.max(before, score)
	-- RUSH-PEAK-001: full は時間いっぱいまで続けた回だけ（本人の画面がゴングを鳴らす）。とちゅうで終わった回には付けない
	-- （Codex A1 P1: その回の間に 1 倍にもどり始めた回＝大きさが変わる最中は inPlay(false) が true のまま、にも付けない）
	-- （GitHub Codex P2: 小さくなり始めた時から＝BodySizing が立った時から止める。大きさが変わっている最中の終わりにも付けない）
	-- （Codex A3 P2: 終わりの時の BodySizing は見ない。時間が来たあとに小さくなり始めた回は、時間いっぱいのまま＝下の 2 つの見張りが endAt より前かを見る）
	local peakFull = peakOn() and full == true and s.shrunkRound ~= s.rounds
	-- RUSH-STAGE-001: 時間いっぱいまで続けて、点が入っていた回だけ。クリアなら番号を進める。どちらも GAP 秒あとに次の回がひとりでに始まる
	local stageText: string? = nil
	local nextIn: number? = nil
	local cleared = false
	local pick = nil -- RUN-10MIN-001: 次のステージまでに、パワーをえらぶ
	-- Codex A1 P1: 続くのは、この回に自分でビル・乗り物をこわした子だけ（前の回に当てた大はにわを ほかの子がたおした点だけでは続かない）
	if runOn() and full == true and s.met ~= true and s.did ~= true then
		s.fails = (s.fails or 0) + 1 -- 目標の相手に会えなかった回も数える（次にビルをこわして始めた時、やさしい目標になる）
	end
	-- RUN-10MIN-001: 神さま・ボスのステージは、技を当てていれば 0 点でも続く（s.did は自分の技だけで立つ）
	if stageOn() and full == true and (score > 0 or runOn()) and s.did == true and s.shrunkRound ~= s.rounds and inPlay(player, true) then
		local n = s.stage or 1
		local count = stageCount()
		local goOn = true
		if if runOn() then s.met == true else score >= stageGoal(n) then
			cleared = true
			s.fails = 0
			if n <= count then
				PlayTrackService.mark(player, "sg" .. tostring(n)) -- Config.PLAY_TRACK.ACTS にある番号だけ送られる
			end
			if n >= count then
				-- Codex A1 P2: 全ステージ クリアで、ひとりでに続くのは終わり（区切り）。次は、自分でビルをこわせばステージ 1 から
				s.stage = 1
				goOn = false
				s.power = nil -- RUN-10MIN-001: 次の冒険は 0 から
				if runOn() then
					-- 区切りのすぐあとに「ひと休み」で小さくならないように、ほかのステージのあとと同じに HP をもどし、PICK 秒は神さまが手を出さない（Studio 2026-12-30）
					pcall(StreetFightService.heal, player, nil)
					pcall(TownGiantService.introBridge, player, RUN.PICK)
				end
				stageText = string.format(if runOn() then R.TEXT.run_all else R.TEXT.stage_all, score)
			else
				s.stage = n + 1
				stageText = string.format(R.TEXT.stage_clear, n, score)
				pick = runOn()
			end
		else
			s.fails = (s.fails or 0) + 1
			stageText = string.format(R.TEXT.stage_retry, score, n)
		end
		-- Codex A1 P2: HP をもどせない子（たおれている・ひと休み中）には、次の回をひとりでに始めない
		if goOn and S.HEAL == true then
			local okCall, healed = pcall(StreetFightService.heal, player, nil)
			goOn = okCall and healed == true
		end
		if pick and not goOn then
			takePower(s, RUN.DEFAULT) -- 次がひとりでに始まらない時も、クリアでもらった 1 つはなくさない
		end
		if goOn then
			nextIn = if pick then RUN.PICK else S.GAP
			s.autoAt = os.clock() + nextIn
			s.pickUntil = if pick then s.autoAt else nil
			autoWait[player] = true
			if S.GUARD == true then
				pcall(TownGiantService.introBridge, player, nextIn) -- 次の回までの間、歩く神さまは手を出さない（この子から当てた神さまは別・大はにわのウェーブは止まらない）
			end
		end
	end
	if not firstFull and s.autoAt == nil then
		keepClear(player) -- RUSH-KEEP-003: 冒険がここで止まる（全ステージ クリア・何もこわさなかった・とちゅうで切れた）なら、すぐ外す
	end
	tell(player, { s = "end", score = score, best = s.best, hold = R.RESULT, full = if peakFull then true else nil,
		-- RUSH-NEXT-001（Codex A1 P2）: 1 回目を時間いっぱいまで続けた終わりだけの印（本人の画面の案内が「次の光るビル」のままにする合図。ほかの回の終わりには付けない）
		next = if nextMark then true else nil,
		-- RUSH-STAGE-001: 次に遊ぶステージの番号・それがひとりでに始まるまでの秒・今の回がクリアだったか（本人の画面の札と音）
		stage = if nextIn then s.stage else nil, nextIn = nextIn, clear = if cleared then true else nil,
		-- RUN-10MIN-001: えらぶ板（今のパワーの数と、次のステージの番号）
		pick = if pick and nextIn then { power = s.power or { 0, 0, 0 }, next = s.stage or 1 } else nil })
	Remotes.Ui:FireClient(player, "notice", stageText or string.format(if newBest then R.TEXT.new_best else R.TEXT.done, score))
	if full then
		PlayTrackService.mark(player, "rushDone")
	end
end

-- RUSH-GOD-001: 2 回目からの目当てを神さまにする・神さまをふっとばす・たおすと点が入る
local function godOn(): boolean
	return type(R.GOD) == "table" and R.GOD.ENABLED == true
end

-- ひとりでに始まった回で、はじめて自分の点が入った: ここで「もう 1 回始めた」の印を付ける（立っているだけでは付かない）
-- Codex A1 P1: 数えるのは、今の回に自分でこわしたビル・乗り物だけ（大はにわ・神さまの点は、前に当てた分でも入るので数えない）
local function acted(player: Player, s)
	s.did = true
	if s.auto then
		s.auto = false
		PlayTrackService.mark(player, "rushAgain")
	end
end

-- 回を始める（auto = ひとりでに始まった＝始めた出来事がない）
local function begin(player: Player, s, now: number, auto: boolean)
	-- RUSH-SHORT-001: その子の 1 回目（入室ごとの最初の 1 回。rounds がまだ 0・とちゅうで終わった回も 1 回と数える）だけ FIRST_SECONDS。数でない・0 以下・SECONDS 以上なら SECONDS のまま
	local first = if type(R.FIRST_SECONDS) == "number" then R.FIRST_SECONDS else nil -- 文字の "30" は数と見ない（Codex P2）
	local normal = if linkOn() and type(L.SECONDS) == "number" and L.SECONDS > 0 then L.SECONDS else R.SECONDS -- RUSH-LINK-001: 2 回目からの長さ
	-- 1 回目は今までどおり（FIRST_SECONDS が使えなければ R.SECONDS）。LINK.SECONDS は 2 回目から（Codex A1 P2）
	local length = if s.rounds > 0 then normal elseif first and first > 0 and first < R.SECONDS then first else R.SECONDS
	-- RUN-10MIN-001: この回の目標。えらばないまま時間が来ていたら、いつもの 1 つ（DEFAULT）
	s.goal, s.have, s.met, s.startAt = nil, 0, false, now
	s.bossId, s.bossNode = nil, nil
	if runOn() then
		if picking(s) then
			takePower(s, RUN.DEFAULT)
		end
		s.stage = math.clamp(s.stage or 1, 1, stageCount())
		local g = RUN.STAGES[s.stage]
		if (s.fails or 0) >= RUN.EASY_AFTER then
			g = RUN.EASY
		end
		if g.kind == "boss" then
			local ok, id, node = pcall(TownGiantService.runBoss, player, g.seconds)
			if ok and id ~= nil then
				s.bossId, s.bossNode = id, node
			else
				g = RUN.EASY -- 立てる所がない・街にもうボスが 2 体いる: 待たせずに、ビルの目標にする
			end
		end
		s.goal = g
		if s.rounds > 0 and type(g.seconds) == "number" and g.seconds > 0 then
			length = g.seconds -- 1 回目の長さは今までどおり
		end
	end
	s.endAt = now + length
	s.score = banked[player] or 0 -- RUSH-LINK-001: 待つ間にこわした分から始める（なければ 0）
	-- Codex A1 P1: 待つ間に自分でこわしたビル・乗り物の分が入っていれば、この回の「自分でした事」に数える
	local carried = if banked[player] ~= nil then bankAct[player] else nil -- 数 = 待つ間に直接こわしたビルの数（乗り物だけなら 0）
	banked[player] = nil; bankAct[player] = nil
	autoWait[player] = nil
	s.did = false
	s.rounds += 1
	s.teamSent = nil
	s.stars = 0 -- RUSH-PEAK-001: 回ごとに数え直す（待つ間にこわした分＝取っておいた点は、星に入れない）
	s.autoAt = nil -- RUSH-STAGE-001
	s.auto = auto
	if s.rounds == 1 then
		keepStart(player, false) -- RUSH-KEEP-002
		PlayTrackService.rushBegin(player) -- PLAY-STEPS-003: はじめてのラッシュの秒を数え始める
	elseif keepRun() and keepFrom[player] == nil then
		keepStart(player, false) -- RUSH-KEEP-003: とちゅうで 1 度外れた子も、次の回を始めたら また立てる
	end
	local staged = stageOn()
	if staged then
		s.stage = s.stage or 1
	end
	local goText = if s.goal and s.rounds > 1 then (if s.goal.kind == "god" or s.goal.kind == "boss"
			then string.format(R.TEXT["run_go_" .. s.goal.kind], s.stage)
			else string.format(R.TEXT["run_go_" .. s.goal.kind], s.stage, s.goal.need))
		elseif staged and s.rounds > 1 and type(R.TEXT.stage_go) == "string" then string.format(R.TEXT.stage_go, s.stage)
		elseif godOn() and s.rounds > 1 then R.TEXT.go_god
		else R.TEXT.go
	Remotes.Ui:FireClient(player, "notice", goText)
	if s.rounds == 1 then
		PlayTrackService.mark(player, "rushStart")
	elseif not auto then
		PlayTrackService.mark(player, "rushAgain")
	end
	if carried then
		for _ = 1, if s.goal then math.min(carried, s.goal.need) else 0 do
			progress(s, "building") -- RUN-10MIN-001
		end
		acted(player, s) -- 待つ間に自分でこわした分を持って始まった回（自分でこわして始めた回は、add が数える）
	end
	-- RUSH-TEAM-001: 街で 13 倍で、ラッシュの外にいる子に「いっしょに」のお知らせ（同じ子には TEAM_INVITE_GAP 秒に 1 回まで・名前は出さない）
	if R.TEAM == true then
		local gap = if type(R.TEAM_INVITE_GAP) == "number" then R.TEAM_INVITE_GAP else 45
		for _, other in ipairs(Players:GetPlayers()) do
			local os_ = state[other]
			-- Codex P1: 前の回が終わったばかりの子（結果の字を読む間＝HOLD と RESULT の長いほう）には出さない（始められないのに さそわない・結果の字を消さない）
			local quiet = math.max(R.HOLD, R.RESULT)
			local rested = os_ == nil or now - os_.lastEnd >= quiet
			if other ~= player and rested and not (os_ and os_.endAt ~= nil) and now - (inviteAt[other] or -math.huge) >= gap and canStart(other, now) then
				inviteAt[other] = now
				-- Codex P1: みんなで使う「お知らせ」の行には出さない（通報の受付の字などを消さない）。ラッシュの札の行に出す
				tell(other, { s = "invite", hold = R.TEAM_INVITE_SHOW })
			end
		end
	end
	if auto then
		tellRunning(now, player) -- 始めた出来事がないので、ここで札を出す
	end
end

-- 神さまの点は、2 回目からの回が続いている間だけ。回を始めない・次の回へ取っておかない（1 回目の目当ては光るビルだけ・Codex A1 P1）
local function addGod(player: Player, kind: string)
	local s = state[player]
	local now = os.clock()
	if not s or s.endAt == nil or now >= s.endAt or s.rounds < 2 or not inPlay(player, true) then
		return
	end
	s.score = math.min(s.score + (tonumber(R.POINTS[kind]) or 0), R.SCORE_MAX)
	if kind == "god_fly" then
		progress(s, "god") -- RUN-10MIN-001: 自分の技でふっとばした時だけ（たおれた知らせは、前に当てた分でも来るので数えない）
	end
	tellRunning(now, player)
end

local function add(player: Player?, kind: string)
	if not player or player.Parent ~= Players then
		return
	end
	local points = R.POINTS[kind]
	if type(points) ~= "number" then
		return
	end
	local own = kind == "building" or kind == "vehicle" -- 自分でこわした物（大はにわの点は、前に当てた分でも入る）
	local now = os.clock()
	local s = state[player]
	if not s then
		s = { endAt = nil, score = 0, best = 0, rounds = 0, lastEnd = -math.huge }
		state[player] = s
	end
	if s.endAt ~= nil and now >= s.endAt then
		-- 見回りより先に時間が来ていた: ここで終わり（この出来事は数えない。Codex P1）。時間いっぱいと数えるのは、今も続けてよい様子の時だけ
		finish(player, s, true, inPlay(player, false))
		bank(player, points, own, kind) -- RUSH-LINK-001: この出来事は、次の回の分に取っておく
		return
	end
	local started = false
	if s.endAt == nil then
		-- 回の外: 結果を読む間（HOLD 秒）は始めない。始めた出来事も 1 つ目として数える
		if now - s.lastEnd < R.HOLD or not canStart(player, now) or picking(s) then -- RUN-10MIN-001: えらんでいる間も取っておく
			bank(player, points, own, kind) -- RUSH-LINK-001: 捨てずに、次の回の分に取っておく
			return
		end
		if stageOn() then
			-- Codex A2 P1: 大はにわの点（前に当てた分を ほかの子がたおしても入る）では、回を始めない。取っておくだけ
			if not own then
				bank(player, points, false)
				return
			end
			-- 2 回目からの回は、HP を全部もどして始める。HP をもどせない子（たおれている・ひと休み中）は、
			-- ここでも始めない＝取っておく（次の回を待っている間なら、予定は期限で消える・Codex A2 P2）
			if S.HEAL == true and s.rounds > 0 then
				local okCall, healed = pcall(StreetFightService.heal, player, nil)
				if not (okCall and healed == true) then -- Codex A3 P2: 予定が消えたあとも同じ（1 回目の回だけは HP を見ない）
					bank(player, points, own, kind)
					return
				end
			end
		end
		begin(player, s, now, false)
		started = true
	elseif not inPlay(player, true) then
		return -- 大きさが変わっている最中・街の外・モンコンなし・1 倍・街の 1 対 1 の出来事は数えない（見回りが回を終わらせる）
	end
	s.score = math.min(s.score + points, R.SCORE_MAX)
	if own then
		if kind == "building" then
			progress(s, "building") -- RUN-10MIN-001
		end
		acted(player, s) -- RUSH-STAGE-001
	end
	-- RUSH-PEAK-001: 自分でこわしたビル・乗り物だけ星を 1 こ光らせる（大はにわ・まきこまれたビル＝ここへ来ない は数えない）。STARS こで止める
	if peakOn() and (kind == "building" or kind == "vehicle") then
		s.stars = math.min((s.stars or 0) + 1, P.STARS)
	end
	if not started and s.rounds == 1 then
		PlayTrackService.rushHit(player) -- PLAY-STEPS-003: 回を始めた 1 こ目のあとの破壊だけ数える
	end
	tellRunning(now, player)
end

-- RUSH-BLAST-001: 自分でこわしたビルが EVERY こになるごとに、まわりのビルも順番に吹っ飛ばす。点は、その回が続いている間だけ足す
local B = if type(R) == "table" then R.BLAST else nil
local function blastOn(): boolean
	return type(B) == "table" and B.ENABLED == true and type(B.EVERY) == "number" and B.EVERY >= 2
end
local function nearTry(at: Vector3): boolean
	for _, other in ipairs(Players:GetPlayers()) do
		if other:GetAttribute("GiantTry") ~= nil then
			local root = rootOf(other)
			local d = if root then root.Position - at else nil
			if d and Vector3.new(d.X, 0, d.Z).Magnitude < B.TRY_CLEAR then
				return true
			end
		end
	end
	return false
end
-- 今の光る輪のビル（もうこわれて輪が付けかわる前なら、次に輪が出る、いちばん近いビル）の id。
-- これは吹っ飛ばさない: 向かっているビルが急に消えたり、次の輪が遠くなったりしないように（Codex A2 P2・Studio 12/25）
local function ringId(player: Player): string?
	local root = rootOf(player)
	if not root then
		return nil
	end
	local now = GuideRingService.current(player)
	if now and TownSmashService.standingDist(now, root.Position) ~= nil then
		return now
	end
	local near = TownSmashService.nearestStanding(root.Position, GuideRingService.SEARCH_DIST)
	return if near then near.id else nil
end
-- id のビルのまわりに、輪のビルのほかに吹っ飛ばせるビルがあるか
local function canBlast(player: Player, id: string): boolean
	local ring = ringId(player)
	for _, nextId in ipairs(TownSmashService.around(id, B.RADIUS, 2, nearTry)) do
		if nextId ~= ring then
			return true
		end
	end
	return false
end
local blastBody
local function blast(player: Player, s, id: string)
	-- SMASH-CHAIN-001: 大ドカーンが動いている間は、この子のきっかけから つながるドカーンを始めない（TownSmashService.setChainGate）。
	-- task.spawn のすぐあと（待つ前）に立てるので、大ドカーンを起こしたビルからも つながらない
	s.blasting = (s.blasting or 0) + 1
	local ok, err = pcall(blastBody, player, s, id)
	s.blasting = math.max(0, (s.blasting or 1) - 1)
	if not ok then
		warn("[RushService] blast " .. tostring(err))
	end
end
blastBody = function(player: Player, s, id: string)
	local round = s.rounds
	-- RUN-10MIN-001: 「広く」1 つごとに WIDE こ多くまきこむ（WIDE_MAX まで）
	local most = B.MAX
	local wide = powerOf(player, 2)
	if wide > 0 then
		most = math.max(B.MAX, math.min(B.MAX + wide * RUN.WIDE, RUN.WIDE_MAX))
	end
	local function going(): boolean
		return state[player] == s and s.rounds == round and s.endAt ~= nil and os.clock() < s.endAt and inPlay(player, true)
	end
	task.wait(B.DELAY)
	if not going() then
		return
	end
	local hit = 0
	-- 輪のビルが外れる分、1 こ多くえらんでおく
	for _, nextId in ipairs(TownSmashService.around(id, B.RADIUS, most + 1, nearTry)) do
		if hit >= most then
			break
		end
		if hit > 0 then
			task.wait(B.GAP)
			if not going() then
				return
			end
		end
		-- 待っている間に輪が付けかわることがあるので、こわす直前に見る
		if nextId ~= ringId(player) and TownSmashService.blastOne(nextId, id, B.RESPAWN, nearTry) then
			hit += 1
			if hit == 1 then
				Remotes.Ui:FireClient(player, "notice", R.TEXT.blast)
			end
			s.score = math.min(s.score + R.POINTS.building, R.SCORE_MAX)
			progress(s, "sweep") -- RUN-10MIN-001
			if round == 1 then
				PlayTrackService.rushHit(player) -- PLAY-STEPS-003: まきこんだビルも、点を足した破壊として数える
			end
			tellRunning(os.clock(), player)
		end
	end
	if hit == 0 then
		s.blastOwed = round -- 待っている間に吹っ飛ばせるビルがなくなった（まれ）: だまって次のビルへ持ちこす
	end
end
-- 自分でこわしたビルを数える（add のあとに呼ぶ。回が続いている時だけ。回を始めたビルも 1 こ目に数える）
local function countBlast(player: Player?, id: string)
	local s = if player then state[player] else nil
	if not blastOn() or not player or not s or s.endAt == nil or not inPlay(player, true) then
		return
	end
	if s.blastRound ~= s.rounds then
		s.blastRound, s.blastCount, s.blastTold = s.rounds, 0, false
	end
	s.blastCount += 1
	local n = s.blastCount % B.EVERY
	local owed = s.blastOwed == s.rounds
	if n == 0 or owed then
		-- ここから数え直す（持ちこしのすぐあとに、もう 1 回起きたり知らせが重なったりしない・Codex A2 P2）
		s.blastCount = 0
		-- 起こせるかは、待つ前にここで決める（待ちの間に次のビルをこわしても、順番が入れかわらない・Codex A3 P2）
		if canBlast(player, id) then
			s.blastOwed = nil
			task.spawn(blast, player, s, id)
		else
			s.blastOwed = s.rounds -- 次に自分でこわしたビルへ持ちこす
			if s.blastTold then
				Remotes.Ui:FireClient(player, "notice", R.TEXT.blast_next) -- 知らせてあった時だけ、1 回だけ知らせ直す
			end
		end
		s.blastTold = false
	elseif n == B.EVERY - 1 and s.blastCount > 1 and canBlast(player, id) then
		-- まわりにビルが少ない所（港など）では知らせない（知らせたのに起きない、をへらす・Studio 12/25）
		s.blastTold = true
		Remotes.Ui:FireClient(player, "notice", R.TEXT.blast_next)
	end
end

-- RUSH-FIRST-START-001: その子がまだ 1 回もラッシュをしていない間だけ、始まりやすくする（下の addChain と step）。false で前と同じ
local FS = if type(R) == "table" then R.FIRST_START else nil
local function firstStart(s, key: string): boolean
	return type(FS) == "table" and FS.ENABLED == true and FS[key] == true and (s == nil or (s.rounds == 0 and s.endAt == nil))
end

-- SMASH-CHAIN-001: つながって吹っ飛んだビルの点。回が続いている時だけ 1 けん POINTS.building 点（回の外なら何もしない・取っておかない）
local function addChain(player: Player?)
	if not player or player.Parent ~= Players then
		return
	end
	local s = state[player]
	local now = os.clock()
	if firstStart(s, "CHAIN") then
		add(player, "building") -- RUSH-FIRST-START-001: 自分の技がきっかけなら、つながったビルでも はじめての回を始める（6 秒の待ちの間は取っておく）
		return
	end
	if not s or s.endAt == nil or now >= s.endAt or not inPlay(player, true) then
		return
	end
	s.score = math.min(s.score + R.POINTS.building, R.SCORE_MAX)
	progress(s, "sweep") -- RUN-10MIN-001
	if s.rounds == 1 then
		PlayTrackService.rushHit(player) -- PLAY-STEPS-003: つながって吹っ飛んだビルも、点を足した破壊として数える
	end
	tellRunning(now, player)
end

-- 秒が 0 になっても始められない時に待つ長さ（step と、待つ間の HP の守りが同じ期限を使う）
local function waitGrace(): number
	return if type(S.WAIT) == "number" and S.WAIT >= 1 then S.WAIT else 3 -- 1 未満・数でない時は 3（見回りより短いと 1 度も試せない）
end
local function step(player: Player, s, now: number)
	if s.endAt == nil then
		-- RUSH-STAGE-001: クリア・おしい のあと GAP 秒たったら、次の回をひとりでに始める。
		-- その間に 1 倍にもどった・街を出た・モンコンを外した・街の 1 対 1 が始まった子には始めない（予定も消す）
		if s.autoAt ~= nil then
			local grace = waitGrace()
			if not inPlay(player, false) then
				autoCancel(player) -- 札の「ステージ○ まで ○秒」を消す
			elseif now >= s.autoAt + grace then
				-- 大きさが変わっている最中などで始められないまま WAIT 秒: やめる（Codex A1 P1: 期限を先に見る。おくれた見回りで始めない）
				autoCancel(player) -- Codex A3 P3: やめた事を本人の画面へ知らせる（札を消す。次は自分でビルをこわせば始まる）
			elseif now >= s.autoAt and canStart(player, now) and inPlay(player, true) then
				-- Codex A1 P2: HP をもどせない子（たおれている・ひと休み中）は始めない（期限まで待つ）
				local ready = true
				if S.HEAL == true then
					local okCall, healed = pcall(StreetFightService.heal, player, nil)
					ready = okCall and healed == true
				end
				if ready then
					begin(player, s, now, true)
				end
			end
		elseif firstStart(s, "BANKED") and bankAct[player] ~= nil and canStart(player, now) and bankAct[player] ~= nil then
			-- RUSH-FIRST-START-001: 体験のあとの待ち（AFTER_TRY 秒）の間に自分でこわしていた子は、待ちが終わったら始める。
			-- もう 1 こ こわすのを待つと、その間に次の光るビルが 神さまや仲間に先にこわされて、始まらないことがあった。
			-- canStart は、街の外などと分かると取っておいた分を消すので、あとでもう 1 回見る
			begin(player, s, now, false)
			tellRunning(now, player)
		end
		return
	end
	if now >= s.endAt then
		finish(player, s, true, inPlay(player, false)) -- 時間の直前に街を出た・体が消えた回は、時間いっぱいと数えない（Codex P1）
	elseif not inPlay(player, false) then
		-- 街を出た・モンコンを外した・体がない・1 倍にもどった（ひと休み）・街の 1 対 1 が始まった: そこで終わり（点があれば結果を出す。Codex P2）
		finish(player, s, s.score > 0)
	end
end

-- NEXT-GOAL-001: OnboardService が、同じ体でやめずに体験を終えた子について呼ぶ。属性 FirstGoal を立てて時間を数え始める。
-- 立てるのは、ラッシュが動いていて、スイッチが入っていて、その子がまだ 1 回もラッシュをしていない時だけ（Codex A2 P2: 条件を 1 か所に）。
-- 返す値 = 立てたか（ほめる文をえらぶのに使う）
local inited = false
function RushService.beginFirstGoal(player: Player): boolean
	if not inited or not goalOn() or player.Parent ~= Players then
		return false
	end
	local s0 = state[player]
	if s0 ~= nil and s0.rounds > 0 then
		return false
	end
	-- Codex A3 P2: もう 1 倍にもどっている子（体験のとちゅうで小さくなって終わった）には始めない（1 倍では光る輪が出ない）
	if not inPlay(player, false) then
		return false
	end
	local from = os.clock()
	goalFrom[player] = from
	player:SetAttribute("FirstGoal", true)
	-- Codex A3 P2: MAX 秒ちょうどで外す（見回りの 0.5 秒を待たない）。同じ案内のままの時だけ
	task.delay(N.MAX, function()
		if goalFrom[player] == from then
			goalClear(player)
		end
	end)
	return true
end

function RushService.endFirstGoal(player: Player)
	goalClear(player)
end

function RushService.init()
	if not enabled() then
		return
	end
	inited = true
	-- RUSH-LAST-HP-001: ラッシュの回の間（始まってから時間が来るまで）は、大はにわ・神さまの技で HP が 0 にならない。
	-- 次のステージを待つ間は LAST_HP.WAIT の時だけ（RUN-WAIT-HP-001）。人どうしの戦い・そのほかの回の外は今までどおり。LAST_HP.ENABLED = false で前と同じ
	local L = R.LAST_HP
	if type(L) == "table" and L.ENABLED == true and type(L.FLOOR) == "number" and L.FLOOR > 0 then
		StreetFightService.setFoeFloor(function(player)
			local s = state[player]
			-- 回が動いている間（endAt がある間）。時間が来てから見回りが回を閉じるまでの短い間（CHECK 秒まで）もふくむ:
			-- そこでたおれると、ステージの間の HEAL ができず、続きが切れる（Codex A1 のメモ）。閉じたあとは STAGE の HEAL と GUARD
			if s and s.endAt ~= nil then
				return L.FLOOR
			end
			-- RUN-WAIT-HP-001: 次のステージがひとりでに始まるのを待つ間（パワーをえらぶ 10 秒もふくむ）も同じ。
			-- introBridge が止めるのは歩く神さまだけで、大はにわは板を読んでいる子も打つ。ここでたおれると、次のステージが始まらない
			if L.WAIT == true and s and s.autoAt ~= nil and os.clock() < s.autoAt + waitGrace() then -- 期限は見回りを待たずに見る（Codex A1 P2）
				return L.FLOOR
			end
			return nil
		end)
	end
	-- NEXT-GOAL-001（Codex A2 P2）: 街のモンコンを外した時は、見回りを待たずに外す（すぐ着け直しても残さない）。体験の直後の GRACE 秒は見ない
	StreetFightService.onOff(function(player)
		banked[player] = nil; bankAct[player] = nil -- RUSH-LINK-001
		autoCancel(player) -- RUSH-STAGE-001（Codex A1 P1）: すぐ着け直しても始めない
		keepClear(player) -- RUSH-KEEP-002
		local from = goalFrom[player]
		local grace = if type(N) == "table" and type(N.GRACE) == "number" then N.GRACE else 3
		if from ~= nil and os.clock() - from >= grace then
			goalClear(player)
		end
	end)
	-- RUSH-LINK-001（Codex A2 P1）: 街の 1 対 1 の組ができたら、すぐ消す（見回りの前に組がとけても残さない）
	SmashCombatService.onTownPair(function(player)
		banked[player] = nil; bankAct[player] = nil
		autoCancel(player) -- RUSH-STAGE-001（Codex A1 P1）
	end)
	TownSmashService.onBuildingDown(function(id, attacker, chained)
		if chained then
			addChain(attacker) -- SMASH-CHAIN-001: つながったビルは、回が続いている時だけ点を足す（大ドカーンの数に入れない。回を始めるのは、はじめての回だけ＝RUSH-FIRST-START-001）
			return
		end
		add(attacker, "building")
		countBlast(attacker, id) -- RUSH-BLAST-001（まきこまれたビルは attacker = nil なので数えない）
	end)
	-- SMASH-CHAIN-001: この子の大ドカーンが動いている間は、つながるドカーンを始めない・続けない
	TownSmashService.setChainGate(function(owner: Player?): boolean
		local st = if owner then state[owner] else nil
		return not (st and (st.blasting or 0) > 0)
	end)
	TownSmashService.onVehicleDown(function(attacker)
		add(attacker, "vehicle")
	end)
	TownGiantService.onGiantDown(function(player)
		add(player, "foe")
	end)
	if godOn() then
		TownGiantService.onGodBeat(addGod) -- RUSH-GOD-001
	end
	-- RUN-10MIN-001: パワー・ボス・えらぶ答え。スイッチが OFF なら、どれもつながない
	if runOn() then
		TownGiantService.setDamageOf(function(player: Player): number
			return 1 + powerOf(player, 1) * RUN.STRONG
		end)
		TownSmashService.setChainMax(function(player: Player, base: number): number
			return math.max(base, math.min(base + powerOf(player, 3) * RUN.CHAIN, RUN.CHAIN_MAX))
		end)
		-- 神さま・ボスのステージでは、自分の技が当たった時も「自分でした事」に数える（ふっとばせなかった回も、もう 1 回が続く）
		TownGiantService.onKidHit(function(player: Player)
			local s = state[player]
			if s and s.endAt ~= nil and os.clock() < s.endAt and not s.did and s.goal and (s.goal.kind == "god" or s.goal.kind == "boss") and inPlay(player, true) then
				acted(player, s)
				tellRunning(os.clock(), player)
			end
		end)
		TownGiantService.onRunBossDown(function(player: Player, id: number, hit: boolean)
			local s = state[player]
			local now = os.clock()
			if s and s.bossId == id and s.endAt ~= nil and now < s.endAt then
				if hit then
					progress(s, "boss")
				else
					-- Codex A1 P2: 自分が 1 回も当てないうちに、ほかの子がたおした: たっせいにせず、やさしい目標に変えて時間もわたす
					s.goal, s.have = RUN.EASY, 0
					s.bossId, s.bossNode = nil, nil
					s.endAt = math.max(s.endAt, now + RUN.EASY.seconds)
				end
				tellRunning(now, player)
			end
		end)
		Remotes.RushPick.OnServerEvent:Connect(function(player: Player, index: any)
			local s = state[player]
			if type(index) ~= "number" or (index ~= 1 and index ~= 2 and index ~= 3) or not picking(s) or s.endAt ~= nil or s.autoAt == nil then
				return
			end
			local now = os.clock()
			if now >= s.pickUntil or not inPlay(player, false) then
				return -- 時間切れ（いつもの 1 つになる）・街の外など
			end
			takePower(s, index)
			s.autoAt = math.min(s.autoAt, now + RUN.PICK_GO)
			tell(player, { s = "picked", stage = s.stage, nextIn = math.max(0, s.autoAt - now) })
		end)
	end
	-- RUSH-CLEAR-001: はじめてのラッシュ（その子の 1 回目）の最中の子がいる間、TownGiantService がウェーブ 1 を待たせる
	TownGiantService.setFirstRushProbe(function(): boolean
		local now = os.clock()
		for p, st in pairs(state) do
			if st.rounds == 1 and st.endAt ~= nil and now < st.endAt and p.Parent == Players then
				return true
			end
		end
		return false
	end)
	local function watch(player: Player)
		player:GetAttributeChangedSignal("GiantTry"):Connect(function()
			if player:GetAttribute("GiantTry") == nil then
				tryEndAt[player] = os.clock()
			end
		end)
		-- RUSH-PEAK-001（GitHub Codex P2）: 13 倍から小さくなり始めた時（BodySizing が立った・BodyScale はまだ 13）に、その回のゴングを止める。
		-- BodyScale が 1 になるのは 1 秒の縮みが終わったあとなので、それを待たない
		player:GetAttributeChangedSignal("BodySizing"):Connect(function()
			local scale = player:GetAttribute("BodyScale")
			local st = state[player]
			if player:GetAttribute("BodySizing") == true and type(scale) == "number" and scale > 1 and st ~= nil and st.endAt ~= nil and os.clock() < st.endAt then -- Codex A3 P2: 時間が来る前だけ
				st.shrunkRound = st.rounds
			end
		end)
		-- Codex A1 P2: 1 倍にもどった時は、見回りを待たずに外す（すぐまた大きくなっても残さない）。体験の直後の GRACE 秒は見ない
		player:GetAttributeChangedSignal("BodyScale"):Connect(function()
			local from = goalFrom[player]
			local scale = player:GetAttribute("BodyScale")
			if not (type(scale) == "number" and scale > 1) then
				banked[player] = nil; bankAct[player] = nil -- RUSH-LINK-001: 1 倍にもどったら、取っておいた分は消える
				autoCancel(player) -- RUSH-STAGE-001（Codex A1 P1）
				keepClear(player) -- RUSH-KEEP-002
				-- RUSH-PEAK-001（Codex A1 P1）: 回の間に 1 倍にもどり始めたら、その回は「時間いっぱい」のゴングを鳴らさない（点・秒・rushDone は前と同じ）
				local st = state[player]
				if st ~= nil and st.endAt ~= nil and os.clock() < st.endAt then -- Codex A2/A3 P2: 時間が来る前だけ
					st.shrunkRound = st.rounds
				end
			end
			local grace = if type(N) == "table" and type(N.GRACE) == "number" then N.GRACE else 3
			if from ~= nil and os.clock() - from >= grace and not (type(scale) == "number" and scale > 1) then
				goalClear(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in ipairs(Players:GetPlayers()) do
		watch(player)
	end
	-- PLAY-STEPS-003: PlayTrackService が出て行く時・閉じる時に、まだ終わっていない はじめてのラッシュの理由を聞く
	PlayTrackService.setRushProbe(function(player: Player, leaving: boolean): string?
		return firstWhy(player, state[player], os.clock(), leaving)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local was = state[player]
		-- PLAY-STEPS-003: ラッシュの最中に出て行った（PlayTrackService の出て行く処理と、どちらが先に動いてもよいように両方で見る）
		local why = firstWhy(player, was, os.clock(), true)
		if why then
			PlayTrackService.rushEnd(player, why)
		end
		if was ~= nil and was.bossId ~= nil then
			pcall(TownGiantService.endRunBoss, player) -- RUN-10MIN-001
		end
		state[player] = nil
		inviteAt[player] = nil
		if R.TEAM == true and was ~= nil and was.endAt ~= nil then -- ラッシュ中の子がぬけた時だけ（Codex P2）
			teamDirty = true -- RUSH-TEAM-001: ぬけた子の点を、次の見回りで合計から外す
		end
		tryEndAt[player] = nil
		goalFrom[player] = nil
		keepFrom[player] = nil
		banked[player] = nil; bankAct[player] = nil
		autoWait[player] = nil
	end)
	-- RUSH-LINK-001: 街を出た・1 倍にもどった・街の 1 対 1 が始まった子の、取っておいた分を消す。
	-- 見回り（0.5 秒）のすき間で残らないように毎コマ見る（表はふだん空で、入っているのは待つ数秒の子だけ・Codex A1 P1）
	if linkOn() or stageOn() then
		RunService.Heartbeat:Connect(function()
			for player in pairs(banked) do
				if player.Parent ~= Players or not inPlay(player, false) then
					banked[player] = nil; bankAct[player] = nil
				end
			end
			-- RUSH-STAGE-001（Codex A1 P1）: 次の回を待つ間に街を出た子なども、見回りを待たずに予定を消す（表はふだん空）
			for player in pairs(autoWait) do
				if player.Parent ~= Players then
					autoWait[player] = nil
				elseif not inPlay(player, false) then
					autoCancel(player)
				end
			end
		end)
	end
	task.spawn(function()
		while true do
			task.wait(R.CHECK)
			local now = os.clock()
			for player, s in pairs(state) do
				if player.Parent == Players then
					local ok, err = pcall(step, player, s, now)
					if not ok then
						warn("[RushService] " .. tostring(err))
					end
				end
			end
			-- NEXT-GOAL-001: かくしたままにしない（MAX 秒・1 倍にもどった・街を出た・モンコンを外した）。ラッシュの最中は、回の終わりで外す
			for player, from in pairs(goalFrom) do
				local s1 = state[player]
				local running = s1 ~= nil and s1.endAt ~= nil
				local grace = if type(N.GRACE) == "number" then N.GRACE else 3
				if player.Parent ~= Players then
					goalFrom[player] = nil
				elseif now - from >= N.MAX or (not running and now - from >= grace and not inPlay(player, false)) then -- Codex A1 P1: MAX は ラッシュの最中でも外す
					goalClear(player)
				end
			end
			if teamDirty then
				teamDirty = false
				local okTeam, errTeam = pcall(tellRunning, os.clock(), nil)
				if not okTeam then
					warn("[RushService] team " .. tostring(errTeam))
				end
			end
		end
	end)
end

return RushService
