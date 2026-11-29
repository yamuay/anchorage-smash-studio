-- P1-MOTION-003 / P1-MOTION-004: 見せる技（試合の外で、技の動きだけを見せる）。当たり判定・ゲージ・ふっとび・サンドバッグには関係しない。
-- クライアントが送るのは技の id だけ。ここで「決まった一覧の技か」「連打していないか」「試合の外か」を確かめてから、
-- 全員に動きを知らせる（BodyMotion.play → Remotes.Motion。戦闘の Remote〔CombatAttack〕とは別の入口）。
-- 全員が最初から全部使える（解禁なし）。自由入力なし。試合中・観戦中・モンコンを着けている間は出せない。
-- P1-MOTION-004: 見せるだけの動き（れい・ガッツポーズ・はくしゅ）と、つづけて出す技（ワンツーなど。今ある動きの組み合わせ）を足した。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local CombatMotionConfig = require(Shared.CombatMotionConfig)

local FightReadyService = require(script.Parent.FightReadyService)
local SmashMatchService = require(script.Parent.SmashMatchService)
local BodyMotion = require(script.Parent.BodyMotion)
local ComboBook = require(script.Parent.ComboBook) -- P2-COMBO-001: コンビノートのコンビを見せる
local PlayerData = require(script.Parent.PlayerData)
local DistrictCallService = require(script.Parent.DistrictCallService) -- TOWN-004: 地区のかけ声

local C = Config.SHOW_MOVES

local ShowMoveService = {}

-- 許可リスト。1 つの動き: Config の一覧にあって、動きの名前としても正しいものだけ。値は「次を受け付けるまでの秒」
local singles = {}
for _, id in ipairs(C.ORDER) do
	if CombatMotionConfig.CLASS_OF[id] ~= nil then
		singles[id] = C.INTERVAL
	end
end
for _, id in ipairs(C.EXTRA or {}) do
	if CombatMotionConfig.SHOWS[id] == true then
		singles[id] = (C.EXTRA_LOCKS and C.EXTRA_LOCKS[id]) or C.EXTRA_LOCK -- P2-WAIKRU-001: 長い動きは長く
	end
end
-- つづけて出す技: steps がすべて 1 つの技（攻撃の区分があるもの）として正しいものだけ。{ steps, gaps（次の技までの秒）, total }
local sequences = {}
for _, seq in ipairs(C.SEQUENCES or {}) do
	local ok, gaps, total = #seq.steps > 0, {}, 0
	for i, id in ipairs(seq.steps) do
		local class = CombatMotionConfig.CLASS_OF[id]
		local gap = class and C.STEP_GAP[class]
		if not gap then
			ok = false
			break
		end
		gaps[i] = gap
		total += gap
	end
	if ok and singles[seq.id] == nil then
		sequences[seq.id] = { steps = seq.steps, gaps = gaps, total = total }
	end
end

-- P2-COMBO-001: コンビノートのコンビを「つづけて出す技」の形にする（当てたことのあるコンビだけ。だめなら nil）
local comboCache = {} -- [コンビの id] = { steps, gaps, total }
local function comboSequence(player, id)
	local combo = ComboBook.get(id)
	if not combo or not PlayerData.hasCombo(player, combo.id) then
		return nil
	end
	local cached = comboCache[combo.id]
	if cached then
		return cached
	end
	local gaps, total = {}, 0
	for i, step in ipairs(combo.seq) do
		local class = CombatMotionConfig.CLASS_OF[step]
		local gap = class and C.STEP_GAP[class]
		if not gap then
			return nil
		end
		gaps[i] = gap
		total += gap
	end
	cached = { steps = combo.seq, gaps = gaps, total = total }
	comboCache[combo.id] = cached
	return cached
end

local busyUntil = {} -- [player] = os.clock()（この時刻までは次を受け付けない）
local runToken = {} -- [player] = number（つづけて出す技の取り消し用）

-- 見せてよいか（試合の外・モンコンなし・キャラクターが元気）。だめなら理由の文言（無言で捨てるときは nil）
local function canShow(player)
	if player.Parent ~= Players then
		return false, nil
	end
	if FightReadyService.isReady(player) or player:GetAttribute("StreetReady") == true or SmashMatchService.isInMatch(player) then -- TOWN-002: 街のモンコンの間も見せない
		return false, Config.SMASH.TEXT.notice_busy
	end
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false, nil
	end
	return true, nil
end

local function onShowMove(player, id)
	if typeof(id) ~= "string" then
		return
	end
	local lock, sequence = singles[id], sequences[id]
	if not lock and not sequence then
		-- P2-COMBO-001: コンビノートのコンビ。本人が当てたことのあるコンビだけ見せられる（サーバーの保存データで確かめる。
		-- 当てていない id・知らない id は同じように無言で捨てる＝ひみつのコンビの id をさぐる手がかりにしない）
		sequence = comboSequence(player, id)
		if not sequence then
			return -- 一覧に無い id は捨てる
		end
	end
	local now = os.clock()
	if busyUntil[player] and now < busyUntil[player] then
		return -- 連打・動きのとちゅうは捨てる
	end
	local ok, reason = canShow(player)
	if not ok then
		busyUntil[player] = now + C.INTERVAL
		if reason then
			Remotes.Ui:FireClient(player, "notice", reason)
		end
		return
	end
	if lock then
		busyUntil[player] = now + lock
		BodyMotion.play(player.Character, id) -- 見た目だけ。全員の画面で、この人のキャラクターが動く
		-- TOWN-004: 街の地区の中で「その地区の技」なら、かけ声と光（1 つの技だけ。つづけて出す技・コンビノートのコンビでは出さない
		-- ＝ボタン 1 つでいくつもの地区の技がまとめて当たらないように）。地区はサーバーが位置から決める
		if CombatMotionConfig.CLASS_OF[id] ~= nil then
			DistrictCallService.onMove(player, id)
		end
		return
	end
	-- つづけて出す技: 1 つずつ間をあけて出す。とちゅうでモンコンを着けた・試合に入った・いなくなったら、そこでやめる
	busyUntil[player] = now + sequence.total
	local token = (runToken[player] or 0) + 1
	runToken[player] = token
	task.spawn(function()
		for i, step in ipairs(sequence.steps) do
			if runToken[player] ~= token or not canShow(player) then
				return
			end
			BodyMotion.play(player.Character, step)
			task.wait(sequence.gaps[i])
		end
	end)
end

function ShowMoveService.init()
	Remotes.ShowMove.OnServerEvent:Connect(onShowMove)
	Players.PlayerRemoving:Connect(function(player)
		busyUntil[player] = nil
		runToken[player] = nil
	end)
end

-- 確認用（Studio の確認・テスト）
ShowMoveService._onShowMove = onShowMove
ShowMoveService._singles = singles
ShowMoveService._sequences = sequences

return ShowMoveService
