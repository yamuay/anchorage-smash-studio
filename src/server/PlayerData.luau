-- 保存データ（FR-5.6）。保存するのは装備の選択・クリア回数・入場を見たか・じぶんのきろく（P2-RECORD-001）だけ。
-- P2-COMBO-001（2026-11-24）: 版を 3 にして、当てたことのあるコンビの印（combos）を足した（重ね方は landed と同じ「合わせた集合」）。
-- TOWN-004（2026-11-24）: 版を 4 にして、聞いたことのある街のかけ声の印（calls・[地区の id] = true）を足した（重ね方は同じ「合わせた集合」）。
-- P2-JOB-001（2026-11-26）: 版を 5 にして、えらんだジョブ（job・JobBook の id 1 つ）を足した（重ね方は装備と同じ「この回の選択」）。
-- P2-TRIAL-001（2026-11-28）: 版を 6 にして、できたチャレンジ戦の印（trials・[チャレンジの id] = true）を足した（重ね方は calls と同じ「合わせた集合」）。
-- P2-SPAR-001（2026-12-03）: 版を 7 にして、クリアしたスパーの強さの印（spars・[強さの id] = true）を足した（重ね方は trials と同じ「合わせた集合」）。
-- ANCHOR-P-001（2026-12-07）: 版を 8 にして、アンカレP の帳面（ap・形は AnchorPLedger）を足した。重ね方は「いまの表に、まだ保存していない P を
--   id つきで重ねる」（同じ id は 2 回足さない・UpdateAsync をやり直しても二重にならない）。交換も同じ書きこみの中で、足りるときだけ書く。
-- RETAIN-RANK-001（2026-12-14）: 版を 9 にして、ドカーン・ランク（rank = { xp, lm, m }）を足した。パワーは「まだ保存していない分」だけを
--   いまの表に足す（UpdateAsync をやり直しても、そのたびに新しい表に同じ差を足すだけ＝二重にならない）。来た名所の印は合わせた集合、
--   ミッションの進みは「できた数（done）」の多いほう（同じならこの回）。
-- 本名・学校・SNS ID などは扱わない。キーは Roblox の UserId のみ。
-- P2-RECORD-001（2026-11-23）: 項目を足しても消えない読み書きに作り直した。
--   ・保存は UpdateAsync で「いま保存されている表」に重ねる（知らない項目は残す・きろくは大きいほう・技の印は合わせた集合・
--     clears は大きいほう＝二重に足さない・装備はこの回の選択）。
--   ・1 人につき書き込みは 1 本ずつ。保存中に変わったぶんは、終わってからもう 1 回書く（古い保存の成功で、新しい変更の印を消さない）。
--   ・失敗は回数を決めてやり直す。退出時・サーバー終了時は、変わったことがある人だけ書く。
--   ・戻すとき: この版より前のコードは表ごと置きかえるので、前の版に戻して遊ぶと「じぶんのきろく」は消える（装備と clears は残る）。
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config) -- P2-TRIAL-001（チャレンジ戦の id の表）
local LoadoutTypes = require(Shared.LoadoutTypes)
local Remotes = require(Shared.Remotes)
local CombatMotionConfig = require(Shared.CombatMotionConfig)
local JobBook = require(Shared.JobBook) -- P2-JOB-001
local ComboBook = require(script.Parent.ComboBook) -- P2-COMBO-001（コンビの表。サーバーだけ）
local TownDistricts = require(script.Parent.TownDistricts) -- TOWN-004（地区とかけ声の表。サーバーだけ）
local AnchorPLedger = require(script.Parent.AnchorPLedger) -- ANCHOR-P-001（アンカレP の帳面。サーバーだけ）
local RankBook = require(Shared.RankBook) -- RETAIN-RANK-001

local PlayerData = {}

local STORE_NAME = "SmashStudioProfile_v1"
local AUTOSAVE_SECONDS = 20
local VERSION = 9 -- 9: rank（ドカーン・ランク・RETAIN-RANK-001）を足した。8: ap（アンカレP・ANCHOR-P-001）を足した。7: spars（クリアしたスパーの強さ・P2-SPAR-001）を足した。6: trials（できたチャレンジ戦の印・P2-TRIAL-001）を足した。5: job（えらんだジョブ・P2-JOB-001）を足した。2: best（じこベスト）・landed（当てたことのある技の印）を足した。3: combos（当てたことのあるコンビの印・P2-COMBO-001）を足した。4: calls（聞いたことのある街のかけ声の印・TOWN-004）を足した
local MAX_BEST = 999 -- きろくの上限（こわれた値・ありえない値を入れない）
local SAVE_ATTEMPTS = 2 -- ふだんの保存のやり直し回数
local LEAVE_ATTEMPTS = 3 -- 退出時・サーバー終了時
local MODES = { pvp = true, coach = true } -- きろくは対戦とコーチ練習で分ける

-- 「はじめて あたった」を 1 つだけ出すときの優先順（めずらしい技から）。一覧に無い技は後ろに足す
local FIRST_ORDER = { "highKick", "knee", "uppercut", "teep", "hook", "middleKick", "lowKick", "straight", "jab" }
do
	local seen = {}
	for _, id in ipairs(FIRST_ORDER) do
		seen[id] = true
	end
	for id in pairs(CombatMotionConfig.CLASS_OF) do
		if not seen[id] then
			table.insert(FIRST_ORDER, id)
		end
	end
end

-- 未公開の Place などで取れなくても、遊べるようにする（その回は保存しない）
local storeOk, store = pcall(function()
	return DataStoreService:GetDataStore(STORE_NAME)
end)
if not storeOk then
	warn("[PlayerData] DataStore を取得できません: " .. tostring(store))
	store = nil
end
local profiles = {} -- [player] = data
local canSave = {} -- 読み込みに失敗したときは上書きしない
local dirty = {}
local generation = {} -- [player] = 変更のたびに 1 増える番号（保存の成功が、そのあとの変更の印を消さないように）
local saving = {} -- [player] = true（書き込み中。1 人につき 1 本）
local saveAgain = {} -- [player] = true（書き込み中に保存を頼まれた。終わったらもう 1 回）
local leaving = {} -- [player] = true（退出した。書き込みが終わったら片づける）
local apPending = {} -- [player] = { { seq, id, kind, p, day } }（ANCHOR-P-001: まだ保存していない P。保存できたら、その分だけ外す）
local apSeq = {} -- [player] = 番号（pending に付ける通し番号）
local AP = Config.ANCHOR_P
-- RETAIN-RANK-001: [player] = { sid = この回の印, total = この回に足したパワーの合計, applied = 表に書けたと分かっている合計 }
-- 表には「印ごとに、どこまで足したか（a）」を残す。UpdateAsync が書けたのに失敗と返って、もう一度書いても二重に足さない（Codex P1）
local rankSession = {}
local rankSavedHook = nil -- RankService が入れる（保存のあと、本人の画面を送りなおす）
local RANK_LM_MAX = 300 -- 来た名所の印の数の上限（こわれた値で大きくしない）
local RANK_SESS_MAX = 16 -- 表に残す「回の印」の数（新しい順）。消えた印でも、写しの applied（書けたと分かっている分）より前は足さない

-- はじめての名所のパワー。この回では見せるだけで、表に足すのは保存の中（UpdateAsync）で、表にまだ無い名所のときだけ。
-- （入り直しが速くて前のサーバーの保存より先に読みこんでも、同じ名所のパワーは 1 回だけ。Codex P1）
local function lmXp()
	return (Config.RANK and Config.RANK.XP and Config.RANK.XP.landmark) or 0
end

-- ミッションができたときのパワー。名所と同じく、表に足すのは保存の中で、表でまだできていないミッション番号のときだけ
local function missionXp()
	return (Config.RANK and Config.RANK.XP and Config.RANK.XP.mission) or 0
end
local RANK_DONE_MAX = 400 -- cb より大きい「できた番号」の数の上限（こえたら cb を上げる＝できた側にまとめる。報酬は増えない向き）

local loadedEvent = Instance.new("BindableEvent")
PlayerData.Loaded = loadedEvent.Event

local function defaults()
	return {
		version = VERSION,
		loadout = LoadoutTypes.default(),
		clears = 0, -- 試合（コーチとの練習も）を終えた回数（装備の解禁に使う）
		introSeen = false,
		best = { pvp = 0, coach = 0 }, -- 1 試合でふっとばした数のじこベスト（対戦・コーチ練習）
		landed = {}, -- [技の id] = true（当てたことのある技。CombatMotionConfig.CLASS_OF の id だけ）
		combos = {}, -- [コンビの id] = true（当てたことのあるコンビ。ComboBook の id だけ。P2-COMBO-001）
		calls = {}, -- [地区の id] = true（聞いたことのある街のかけ声。TownDistricts の id だけ。TOWN-004）
		trials = {}, -- [チャレンジの id] = true（できたチャレンジ戦。Config.SMASH.TRIAL.LIST の id だけ。P2-TRIAL-001）
		spars = {}, -- [強さの id] = true（クリアしたスパーの強さ。Config.SPAR.LEVELS の id だけ。P2-SPAR-001）
		job = JobBook.DEFAULT, -- えらんだジョブ（JobBook の id だけ。P2-JOB-001）
		jobAt = 0, -- ジョブをえらんだ時刻（os.time・秒）。保存のとき、これより古い選択では上書きしない（Codex PR #81 P2）
		ap = AnchorPLedger.clean(nil), -- ANCHOR-P-001: 保存されているアンカレP の帳面（保存できた分だけ。まだの分は apPending）
		rank = nil, -- RETAIN-RANK-001: 下の cleanRank で入れる
	}
end

-- ===== RETAIN-RANK-001: ドカーン・ランクの保存の形 =====
-- { xp = 保存されているパワーの合計, lm = { [名所の id] = true }, m = { done = できた数, nextIdx = 次に出す番号, slots = { 番号 × SLOTS }, prog = { 数 × SLOTS } } }
local function rankSlots()
	return (Config.RANK and Config.RANK.SLOTS) or 3
end

local function freshMissions()
	local n = rankSlots()
	local slots, prog = {}, {}
	for i = 1, n do
		slots[i] = i
		prog[i] = 0
	end
	return { done = 0, nextIdx = n + 1, slots = slots, prog = prog, cb = 1, c = {} }
end

-- できたミッションの記録は「cb より小さい番号は全部できた」＋「cb 以上でできた番号の集合 c」（Codex P1: 数がふえても切り捨てない）。
-- 集合をきれいにし、cb から続けてできている番号を cb へまとめる。戻り値: c, cb
-- floor: いま枠にある番号のいちばん小さい物（まだのミッションを「できた」側にまとめないよう、cb はこれをこえない。
--        ただし数がとても多いとき〔RANK_DONE_HARD〕は、表を大きくしないため こえてもまとめる）
local RANK_DONE_HARD = 2000
local function normDone(v, cb, floor)
	cb = (type(cb) == "number" and cb == cb) and math.clamp(math.floor(cb), 1, 1e6) or 1
	local c, list = {}, {}
	if type(v) == "table" then
		for idx, on in pairs(v) do
			if type(idx) == "number" and idx == idx and on == true then
				idx = math.floor(idx)
				if idx >= cb and idx <= 1e6 and not c[idx] then
					c[idx] = true
					table.insert(list, idx)
				end
			end
		end
	end
	if #list > RANK_DONE_MAX then
		-- こわれた値など: 小さい番号から cb にまとめる（「できた」側にまとめるので、パワーが二重になることはない）
		table.sort(list)
		local newCb = list[#list - RANK_DONE_MAX + 1]
		if floor and #list <= RANK_DONE_HARD then
			newCb = math.min(newCb, floor)
		end
		for _, idx in ipairs(list) do
			if idx < newCb then
				c[idx] = nil
			end
		end
		cb = math.max(cb, newCb) -- cb は下げない（できた物を「まだ」にもどさない。Codex P1）
	end
	while c[cb] do
		c[cb] = nil
		cb += 1
	end
	return c, cb
end

local function isDone(m, idx)
	return idx < (m.cb or 1) or (m.c ~= nil and m.c[idx] == true)
end

local function cleanInt(v, lo, hi)
	if type(v) ~= "number" or v ~= v then
		return lo
	end
	return math.clamp(math.floor(v), lo, hi)
end

local function cleanMissions(v)
	local n = rankSlots()
	if type(v) ~= "table" or type(v.slots) ~= "table" or type(v.prog) ~= "table" then
		return freshMissions()
	end
	-- c: できたミッション番号（版 9 の途中で足した。無ければ空）。DataStore は数のキーの表を配列にすることがあるので、
	--    保存の形は番号の配列（cl）で、読むときに集合へもどす
	local cset, cb = nil, v.cb
	if type(v.cl) == "table" then
		cset = {}
		for _, idx in ipairs(v.cl) do
			if type(idx) == "number" then
				cset[idx] = true
			end
		end
	elseif type(v.c) == "table" then
		cset = v.c
	end
	local out = { done = cleanInt(v.done, 0, 1e6), nextIdx = cleanInt(v.nextIdx, n + 1, 1e6), slots = {}, prog = {}, cb = 1, c = {} }
	local used = {}
	for i = 1, n do
		local idx = cleanInt(v.slots[i], 0, 1e6)
		if idx < 1 or used[idx] then
			idx = out.nextIdx
			out.nextIdx += 1
		end
		used[idx] = true
		out.slots[i] = idx
		out.prog[i] = cleanInt(v.prog[i], 0, 1e6)
	end
	if cset == nil then
		-- 前の形（できた番号の記録が無い）: 1〜nextIdx−1 のうち、いまの枠にない番号はできた物とみなす（Codex P1: 前の回の完了がもどらない）
		local low = out.nextIdx
		for _, idx in ipairs(out.slots) do
			low = math.min(low, idx)
		end
		cset = {}
		local inSlot = {}
		for _, idx in ipairs(out.slots) do
			inSlot[idx] = true
		end
		for idx = low, out.nextIdx - 1 do
			if not inSlot[idx] then
				cset[idx] = true
			end
		end
		cb = low
	end
	local low = out.nextIdx
	for _, idx in ipairs(out.slots) do
		low = math.min(low, idx)
	end
	out.c, out.cb = normDone(cset, cb, low)
	-- 枠にできた番号が入っていたら（こわれた値）、まだの番号に置きかえる
	for i, idx in ipairs(out.slots) do
		if isDone(out, idx) then
			while isDone(out, out.nextIdx) do
				out.nextIdx += 1
			end
			out.slots[i] = out.nextIdx
			out.prog[i] = 0
			out.nextIdx += 1
		end
	end
	if out.nextIdx < out.cb then
		out.nextIdx = out.cb
	end
	return out
end

-- 回の印の表 { [sid] = { a = 足した合計, t = 書いた時刻 } } をきれいにして、新しい物から RANK_SESS_MAX 個だけ残す
local function cleanSess(v)
	local list = {}
	if type(v) == "table" then
		for sid, row in pairs(v) do
			if type(sid) == "string" and #sid <= 40 and type(row) == "table" then
				table.insert(list, { sid = sid, a = cleanInt(row.a, 0, 1e9), t = cleanInt(row.t, 0, 4e9) })
			end
		end
	end
	table.sort(list, function(x, y)
		return x.t > y.t
	end)
	local out = {}
	for i = 1, math.min(#list, RANK_SESS_MAX) do
		out[list[i].sid] = { a = list[i].a, t = list[i].t }
	end
	return out
end

local function cleanRank(v)
	local out = { xp = 0, lm = {}, m = nil, s = {} }
	if type(v) == "table" then
		out.xp = cleanInt(v.xp, 0, 1e9)
		out.s = cleanSess(v.s)
		if type(v.lm) == "table" then
			local count = 0
			for id, on in pairs(v.lm) do
				if type(id) == "string" and #id <= 40 and on == true and count < RANK_LM_MAX then
					out.lm[id] = true
					count += 1
				end
			end
		end
		out.m = cleanMissions(v.m)
	else
		out.m = freshMissions()
	end
	return out
end

local function copyMissions(m)
	return { done = m.done, nextIdx = m.nextIdx, slots = table.clone(m.slots), prog = table.clone(m.prog), cb = m.cb or 1, c = table.clone(m.c or {}) }
end

-- 表に書く形（c は番号の配列 cl にする）
local function missionsForStore(m)
	local cl = {}
	for idx in pairs(m.c or {}) do
		table.insert(cl, idx)
	end
	table.sort(cl)
	return { done = m.done, nextIdx = m.nextIdx, slots = table.clone(m.slots), prog = table.clone(m.prog), cb = m.cb or 1, cl = cl }
end

-- 2 つのミッションの進みを、できたミッション番号の集合で合わせる（Codex P1。どちらの回で できた物も消さない）。
-- 並び（slots）は mine（この回）を元にし、どちらかでできた番号は、まだできていない番号に置きかえる。進みは番号ごとに大きいほう
local function mergeMissions(mine, other)
	local c = table.clone(mine.c or {})
	for idx in pairs(other.c or {}) do
		c[idx] = true
	end
	local cb
	local low = math.max(mine.nextIdx, other.nextIdx)
	for _, idx in ipairs(mine.slots) do
		low = math.min(low, idx)
	end
	c, cb = normDone(c, math.max(mine.cb or 1, other.cb or 1), low)
	local all = { cb = cb, c = c }
	local prog = {}
	for i, idx in ipairs(other.slots) do
		prog[idx] = math.max(prog[idx] or 0, other.prog[i] or 0)
	end
	for i, idx in ipairs(mine.slots) do
		prog[idx] = math.max(prog[idx] or 0, mine.prog[i] or 0)
	end
	local nextIdx = math.max(mine.nextIdx, other.nextIdx)
	local used = {}
	local spare = {} -- 相手の並びにあって、まだできていない番号（使えるならこちらへ）
	for _, idx in ipairs(other.slots) do
		table.insert(spare, idx)
	end
	local out = { done = 0, nextIdx = math.max(nextIdx, cb), slots = {}, prog = {}, cb = cb, c = c }
	for i, idx in ipairs(mine.slots) do
		local pick = idx
		if isDone(all, pick) or used[pick] then
			pick = nil
			while #spare > 0 do
				local cand = table.remove(spare, 1)
				if not isDone(all, cand) and not used[cand] then
					pick = cand
					break
				end
			end
			if pick == nil then
				while isDone(all, out.nextIdx) or used[out.nextIdx] do
					out.nextIdx += 1
				end
				pick = out.nextIdx
				out.nextIdx += 1
			end
		end
		used[pick] = true
		out.slots[i] = pick
		out.prog[i] = prog[pick] or 0
	end
	-- できた数: 集合の数（印を足す前の古い表の数も下げない）
	local count = cb - 1
	for _ in pairs(c) do
		count += 1
	end
	out.done = math.max(count, mine.done, other.done)
	return out
end

-- この回の印（はじめて使うときに作る）
local function rankSess(player)
	local r = rankSession[player]
	if not r then
		-- lmNew: この回に はじめて来た名所で、まだ表に書けていない物（{ [id] = true }）と、その数
		r = { sid = string.sub(HttpService:GenerateGUID(false), 1, 18), total = 0, applied = 0, lmNew = {}, lmNewCount = 0, mNew = {}, mNewCount = 0 }
		rankSession[player] = r
	end
	return r
end

local function keyOf(player)
	return "u_" .. player.UserId
end

local function cleanCount(value)
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(math.floor(value), 0, MAX_BEST)
end

local function cleanBest(value)
	local out = { pvp = 0, coach = 0 }
	if type(value) == "table" then
		for mode in pairs(MODES) do
			out[mode] = cleanCount(value[mode])
		end
	end
	return out
end

local function cleanLanded(value)
	local out = {}
	if type(value) == "table" then
		for id in pairs(CombatMotionConfig.CLASS_OF) do
			if value[id] == true then
				out[id] = true
			end
		end
	end
	return out
end

-- P2-TRIAL-001: チャレンジ戦の id か（"none" は印にしない）
local function isTrial(id)
	local T = Config.SMASH.TRIAL
	return type(id) == "string" and id ~= "none" and T ~= nil and table.find(T.LIST, id) ~= nil
end

-- P2-SPAR-001: スパーの強さの id か
local function isSpar(id)
	local SP = Config.SPAR
	return type(id) == "string" and SP ~= nil and table.find(SP.LEVELS, id) ~= nil
end

local function cleanSpars(value)
	local out = {}
	if type(value) == "table" and Config.SPAR then
		for _, id in ipairs(Config.SPAR.LEVELS) do
			if value[id] == true then
				out[id] = true
			end
		end
	end
	return out
end

local function cleanTrials(value)
	local out = {}
	if type(value) == "table" then
		for _, id in ipairs(Config.SMASH.TRIAL.LIST) do
			if isTrial(id) and value[id] == true then
				out[id] = true
			end
		end
	end
	return out
end

-- P2-JOB-001: ジョブをえらんだ時刻（os.time の秒）。こわれた値は 0
local function cleanJobAt(value)
	if type(value) ~= "number" or value ~= value or value < 0 or value > 4e9 then
		return 0
	end
	return math.floor(value)
end

local function touch(player)
	generation[player] = (generation[player] or 0) + 1
	dirty[player] = true
end

-- 待っても直らない失敗（Studio の API Services が OFF・未公開の Place など）。リトライしない
local unavailable = (store == nil)
local warnedUnavailable = false
local function isPermanentFailure(err)
	local text = string.lower(tostring(err))
	return string.find(text, "studio access", 1, true) ~= nil
		or string.find(text, "studioaccesstoapis", 1, true) ~= nil
		or string.find(text, "publish", 1, true) ~= nil
		or string.find(text, "403", 1, true) ~= nil
end

local function load(player)
	local ok, data
	if unavailable then
		-- DataStore が使えないとわかっているときは、待たずにすぐ遊べる（保存はしない）
		ok, data = false, "DataStore が使えません"
	else
		for attempt = 1, 3 do
			ok, data = pcall(function()
				return store:GetAsync(keyOf(player))
			end)
			if ok then
				break
			end
			if isPermanentFailure(data) then
				unavailable = true
				break
			end
			if attempt < 3 then
				task.wait(1)
			end
		end
	end

	local profile = defaults()
	profile.rank = cleanRank(nil) -- RETAIN-RANK-001
	if ok then
		-- 古い版（version 1・項目なし）・こわれた値・この版より新しい版でも、知っている項目だけを確かめて読む。
		-- 知らない項目はここでは持たず、保存のときに「いまの表」に重ねて残す（merge）
		if type(data) == "table" then
			if type(data.clears) == "number" and data.clears == data.clears then
				profile.clears = math.max(0, math.floor(data.clears))
			end
			if type(data.introSeen) == "boolean" then
				profile.introSeen = data.introSeen
			end
			profile.ap = AnchorPLedger.clean(data.ap) -- ANCHOR-P-001（装備の前に読む: 交換した色を使えるかに使う）
			profile.loadout = LoadoutTypes.sanitize(data.loadout, profile.clears, profile.ap.owned)
			profile.best = cleanBest(data.best)
			profile.landed = cleanLanded(data.landed)
			profile.combos = ComboBook.clean(data.combos)
			profile.calls = TownDistricts.clean(data.calls)
			profile.trials = cleanTrials(data.trials) -- P2-TRIAL-001
			profile.spars = cleanSpars(data.spars) -- P2-SPAR-001
			profile.job = JobBook.clean(data.job) -- P2-JOB-001: 知らない値・こわれた値は はじめのジョブ
			profile.jobAt = cleanJobAt(data.jobAt)
			profile.rank = cleanRank(data.rank) -- RETAIN-RANK-001
		end
		canSave[player] = true
	else
		canSave[player] = false
		if not warnedUnavailable then
			warnedUnavailable = true -- 警告は 1 回だけ
			warn(
				"[PlayerData] 保存データを読めません。この回は保存しません（Studio なら Game Settings の Security で"
					.. " Enable Studio Access to API Services を確認）: "
					.. tostring(data)
			)
		end
	end
	return profile
end

function PlayerData.get(player)
	return profiles[player]
end

function PlayerData.snapshot(player)
	local p = profiles[player]
	if not p then
		return nil
	end
	local landed = {}
	for id in pairs(p.landed) do
		landed[id] = true
	end
	return {
		loadout = p.loadout,
		clears = p.clears,
		introSeen = p.introSeen,
		landed = landed, -- P2-WAZA-001: 当てたことのある技（見せる技パネルの目印に使う。本人にだけ送る）
		-- P2-COMBO-001: コンビノートの中身（当てたことのあるコンビだけ・名前と並び。本人にだけ送る。全部の数は送らない）
		combos = ComboBook.noteEntries(p.combos),
		-- TOWN-004: ノートの「街のかけ声」（聞いたことのあるかけ声だけ・地区の名前と文。本人にだけ送る。まだの地区は送らない）
		calls = TownDistricts.noteEntries(p.calls),
		job = p.job, -- P2-JOB-001: えらんでいるジョブ（本人にだけ送る）
		ap = PlayerData.apView(player), -- ANCHOR-P-001: 自分のアンカレP（本人にだけ送る。ほかの子の数は送らない）
	}
end

-- P2-WAZA-001: その技を当てたことがあるか（保存データが無い人は false）
function PlayerData.hasLanded(player, id)
	local p = profiles[player]
	return p ~= nil and p.landed[id] == true
end

-- P2-COMBO-001: そのコンビを当てたことがあるか（保存データが無い人は false）
function PlayerData.hasCombo(player, id)
	local p = profiles[player]
	return p ~= nil and p.combos[id] == true
end

-- P2-COMBO-001: 当てたことのあるコンビの数（サーバーの中だけで使う。クライアントへは送らない）
function PlayerData.comboCount(player)
	local p = profiles[player]
	local n = 0
	if p then
		for _ in pairs(p.combos) do
			n += 1
		end
	end
	return n
end

-- P2-COMBO-001: 当てたコンビをノートにのせる（呼ぶのは SmashCombatService。id はサーバーが決めたものだけ）。
-- 戻り値: はじめてのったら true。保存データを読めなかった回（保存できない回）はのせない＝「のったよ」と出さない。
-- ここでは DataStore に書かない。変更の印を付けるだけで、今ある保存の流れ（自動保存・退出時）に乗る
function PlayerData.addCombo(player, id)
	local p = profiles[player]
	if not p or not canSave[player] or unavailable or ComboBook.get(id) == nil or p.combos[id] == true then
		return false
	end
	p.combos[id] = true
	touch(player)
	PlayerData.sync(player) -- コンビノートを新しくする
	return true
end

-- TOWN-004: 聞いたことのある街のかけ声の数（サーバーの中だけで使う。クライアントへは送らない）
function PlayerData.callCount(player)
	local p = profiles[player]
	local n = 0
	if p then
		for _ in pairs(p.calls) do
			n += 1
		end
	end
	return n
end

-- TOWN-004: 聞いたかけ声をノートにのせる（呼ぶのは DistrictCallService。id はサーバーが位置から決めた地区だけ）。
-- 戻り値: はじめてのったら true。保存データを読めなかった回（保存できない回）はのせない＝「のったよ」と出さない。
-- ここでは DataStore に書かない。変更の印を付けるだけで、今ある保存の流れ（自動保存・退出時）に乗る
function PlayerData.addCall(player, id)
	local p = profiles[player]
	if not p or not canSave[player] or unavailable or TownDistricts.get(id) == nil or p.calls[id] == true then
		return false
	end
	p.calls[id] = true
	touch(player)
	PlayerData.sync(player) -- ノートを新しくする
	return true
end

-- P2-TRIAL-001: できたチャレンジ戦の印をつける（呼ぶのは SmashMatchService。id は表にあるものだけ）。
-- 戻り値: はじめてついたら true。保存データを読めなかった回はつけない。DataStore にはここで書かない（いまの保存の流れに乗る）
function PlayerData.addTrial(player, id)
	local p = profiles[player]
	if not p or not canSave[player] or unavailable or not isTrial(id) or p.trials[id] == true then
		return false
	end
	p.trials[id] = true
	touch(player)
	return true
end

-- P2-TRIAL-001: できたチャレンジ戦の印の写し（本人の練習の板に ✓ を出すため）。保存データが無い人は空
function PlayerData.trials(player)
	local p = profiles[player]
	local out = {}
	if p then
		for id in pairs(p.trials) do
			out[id] = true
		end
	end
	return out
end

-- P2-SPAR-001: クリアしたスパーの強さの印をつける（呼ぶのは SmashMatchService。id は Config.SPAR.LEVELS にあるものだけ）。
-- 戻り値: はじめてついたら true。保存データを読めなかった回はつけない
function PlayerData.addSpar(player, id)
	local p = profiles[player]
	if not p or not canSave[player] or unavailable or not isSpar(id) or p.spars[id] == true then
		return false
	end
	p.spars[id] = true
	touch(player)
	return true
end

-- P2-SPAR-001: クリアしたスパーの強さの写し（本人の練習の板に ✓ を出すため）
function PlayerData.spars(player)
	local p = profiles[player]
	local out = {}
	if p then
		for id in pairs(p.spars) do
			out[id] = true
		end
	end
	return out
end

function PlayerData.sync(player)
	local snap = PlayerData.snapshot(player)
	if snap then
		Remotes.ProfileSync:FireClient(player, snap)
	end
end

-- ONBOARD-30S-001: はじめての案内（自動の練習）をもう出したか。保存データが無い人・読めなかった人は nil
-- （読めなかったときの表は「はじめての人」と同じ形なので、前から遊んでいる人を自動で練習へ入れないよう nil にする・Codex P1）
function PlayerData.introSeen(player)
	local p = profiles[player]
	if not p or canSave[player] ~= true then
		return nil
	end
	-- 前から遊んでいる人の保存には、使われていなかった introSeen = false が入っている。試合を 1 回でも終えた人（clears）は
	-- 「はじめて」ではないとみなす（Codex P2）
	return p.introSeen == true or (p.clears or 0) > 0
end

-- ONBOARD-30S-001: はじめての案内を出した（次からは自動で始めない）。保存する
function PlayerData.setIntroSeen(player)
	local p = profiles[player]
	if not p or p.introSeen == true or canSave[player] ~= true then
		return
	end
	p.introSeen = true
	touch(player)
end

function PlayerData.markDirty(player)
	touch(player)
end

-- 試合を 1 回終えた。装備の解禁に使う回数を 1 増やして保存・同期する。戻り値: 新しい回数（保存データが無い人は nil）
function PlayerData.addClear(player)
	local p = profiles[player]
	if not p then
		return nil
	end
	p.clears += 1
	touch(player)
	PlayerData.sync(player)
	return p.clears
end

-- P2-RECORD-001: 試合の結果を「じぶんのきろく」に入れる（値はサーバーが数えたものだけ。呼ぶのは SmashMatchService）。
-- mode: "pvp"（対戦）| "coach"（コーチ練習）。ringouts: その試合でふっとばした数。landed: [技の id] = true（その試合で当てた技）。
-- 戻り値: { best = じこベストを更新したか, first = はじめて当てた技の id（1 つ・無ければ nil） }。保存データが無い人は nil
function PlayerData.recordResult(player, mode, ringouts, landed)
	local p = profiles[player]
	if not p then
		return nil
	end
	local out = { best = false, first = nil }
	local changed = false
	if MODES[mode] then
		local n = cleanCount(ringouts)
		if n > p.best[mode] then
			p.best[mode] = n
			out.best = true
			changed = true
		end
	end
	if type(landed) == "table" then
		for _, id in ipairs(FIRST_ORDER) do
			if landed[id] == true and CombatMotionConfig.CLASS_OF[id] ~= nil and not p.landed[id] then
				p.landed[id] = true
				out.first = out.first or id
				changed = true
			end
		end
	end
	if changed then
		touch(player)
		PlayerData.sync(player) -- P2-WAZA-001: 見せる技パネルの目印を新しくする
	end
	return out
end

-- BADGE-001: 9 つの技を全部当てたことがあるか（保存データが無い人は false）
function PlayerData.landedAll(player)
	local p = profiles[player]
	if not p then
		return false
	end
	for _, id in ipairs(FIRST_ORDER) do
		if p.landed[id] ~= true then
			return false
		end
	end
	return #FIRST_ORDER > 0
end

-- P2-JOB-001: えらんでいるジョブの id（プロフィールがまだ無い人は はじめのジョブ）
function PlayerData.getJob(player)
	local p = profiles[player]
	return p and p.job or JobBook.DEFAULT
end

-- P2-JOB-001: ジョブを変える（呼ぶのは JobService。モンコン中かどうかは呼ぶ側が確かめる）。表にある id だけ受け付ける
function PlayerData.setJob(player, jobId)
	local p = profiles[player]
	if not p or JobBook.get(jobId) == nil then
		return false
	end
	if p.job ~= jobId then
		p.job = jobId
		-- この回でえらび直したときだけ保存に書く（Codex 設計レビュー P1: 毎回書くと、古いサーバーの遅い保存が、
		-- ほかのサーバーで新しくえらんだジョブを消す）。番号は「えらび直した回数」（保存の写しの中で比べるだけ）
		p.jobPicked = (p.jobPicked or 0) + 1
		-- 時刻は前の選択より必ず新しくする（同じ秒に 2 回えらんでも、あとのほうが勝つ）
		p.jobAt = math.max(os.time(), (p.jobAt or 0) + 1)
		touch(player)
	end
	return true
end

-- 色の選択。許可リストにある解禁済みの色だけ受け付ける（クライアントを信じない）
function PlayerData.setPick(player, categoryId, colorId)
	local p = profiles[player]
	if not p or type(categoryId) ~= "string" or type(colorId) ~= "string" then
		return false
	end
	local entry = LoadoutTypes.getColor(categoryId, colorId)
	if not entry or not LoadoutTypes.isUnlocked(entry, p.clears, p.ap.owned) then
		return false
	end
	p.loadout[categoryId] = colorId
	touch(player)
	return true
end

-- 保存する瞬間の写し（書き込みを待つあいだに profile が変わっても、書く中身がぶれない）
local function copyForSave(p)
	local loadout = {}
	for k, v in pairs(p.loadout) do
		loadout[k] = v
	end
	local landed = {}
	for id in pairs(p.landed) do
		landed[id] = true
	end
	local combos = {}
	for id in pairs(p.combos) do
		combos[id] = true
	end
	local calls = {}
	for id in pairs(p.calls) do
		calls[id] = true
	end
	local trials = {}
	for id in pairs(p.trials) do
		trials[id] = true
	end
	local spars = {}
	for id in pairs(p.spars) do
		spars[id] = true
	end
	return {
		combos = combos,
		calls = calls,
		trials = trials, -- P2-TRIAL-001
		spars = spars, -- P2-SPAR-001
		clears = p.clears,
		introSeen = p.introSeen,
		loadout = loadout,
		best = { pvp = p.best.pvp, coach = p.best.coach },
		landed = landed,
		job = (p.jobPicked or 0) > 0 and p.job or nil, -- P2-JOB-001: この回でえらび直したときだけ（nil なら保存の表のまま）
		jobAt = p.jobAt,
		apPending = nil, -- ANCHOR-P-001: まだ保存していない P の写し（save が入れる。nil なら ap にさわらない）
		apSeq = 0, -- この写しに入れた pending のいちばん大きい番号
		buy = nil, -- 交換したい品の key（PlayerData.buy のときだけ）
		rank = { -- RETAIN-RANK-001: sid と total は save が入れる（この回の印と、この回に足した合計）
			sid = nil,
			total = 0,
			lm = table.clone(p.rank.lm),
			m = copyMissions(p.rank.m),
		},
	}
end

-- いま保存されている表（old）に、この回の写し（snap）を重ねる。UpdateAsync の中で呼ぶ（待たない・失敗しない）。
-- 知らない項目は old のまま残す。きろくは大きいほう・技の印は合わせた集合・clears は大きいほう・装備はこの回の選択
local function merge(old, snap)
	local out = {}
	if type(old) == "table" then
		for k, v in pairs(old) do
			out[k] = v
		end
	end
	local oldClears = (type(out.clears) == "number" and out.clears == out.clears) and math.max(0, math.floor(out.clears)) or 0
	out.clears = math.max(oldClears, snap.clears)
	out.introSeen = out.introSeen == true or snap.introSeen == true
	out.loadout = snap.loadout
	local best = cleanBest(out.best)
	out.best = { pvp = math.max(best.pvp, snap.best.pvp), coach = math.max(best.coach, snap.best.coach) }
	local landed = cleanLanded(out.landed)
	for id in pairs(snap.landed) do
		landed[id] = true
	end
	out.landed = landed
	-- P2-COMBO-001: コンビの印も「合わせた集合」（ほかのサーバーで当てた分を消さない）。
	-- この版の表に無い id も残す（表を直した後・新しい版が書いた印を、古いサーバーの保存で消さない）。読むときは表にある id だけ使う
	local combos = {}
	if type(out.combos) == "table" then
		for id, v in pairs(out.combos) do
			if type(id) == "string" and #id <= 40 and v == true then
				combos[id] = true
			end
		end
	end
	for id in pairs(snap.combos) do
		combos[id] = true
	end
	out.combos = combos
	-- TOWN-004: 街のかけ声の印も「合わせた集合」（同じ考え。この版の表に無い id も残す）
	local calls = {}
	if type(out.calls) == "table" then
		for id, v in pairs(out.calls) do
			if type(id) == "string" and #id <= 40 and v == true then
				calls[id] = true
			end
		end
	end
	for id in pairs(snap.calls) do
		calls[id] = true
	end
	out.calls = calls
	-- P2-TRIAL-001: チャレンジ戦の印も「合わせた集合」（同じ考え。この版の表に無い id も残す）
	local trials = {}
	if type(out.trials) == "table" then
		for id, v in pairs(out.trials) do
			if type(id) == "string" and #id <= 40 and v == true then
				trials[id] = true
			end
		end
	end
	for id in pairs(snap.trials) do
		trials[id] = true
	end
	out.trials = trials
	-- P2-SPAR-001: スパーの印も「合わせた集合」（同じ考え。この版の表に無い id も残す）
	local spars = {}
	if type(out.spars) == "table" then
		for id, v in pairs(out.spars) do
			if type(id) == "string" and #id <= 40 and v == true then
				spars[id] = true
			end
		end
	end
	for id in pairs(snap.spars or {}) do
		spars[id] = true
	end
	out.spars = spars
	-- P2-JOB-001: ジョブは、この回でえらび直したときだけ書く（えらび直していない回は、保存の表の値を残す）。
	-- 書くのは表にある id だけ（setJob で確かめ済み）
	-- 保存の表に、もっと新しい時刻の選択（ほかのサーバーで入り直してえらんだ物）があれば、古い選択では上書きしない
	-- （Codex PR #81 P2: 前のサーバーの遅い保存が、新しい選択を消さないように）
	if snap.job ~= nil and JobBook.get(snap.job) ~= nil and (snap.jobAt or 0) >= cleanJobAt(out.jobAt) then
		out.job = snap.job
		out.jobAt = snap.jobAt
	end
	-- ANCHOR-P-001: アンカレP。いまの表に、まだ保存していない P を id つきで重ね、交換はここで足りるときだけ書く（AnchorPLedger.apply）。
	-- apPending が nil の写し（古いテストなど）では ap にさわらない（知らない項目と同じく残す）
	local buyResult = nil
	if snap.apPending ~= nil then
		local ap
		ap, buyResult = AnchorPLedger.apply(AnchorPLedger.clean(out.ap), snap.apPending, AP, snap.buy, LoadoutTypes.priceOf)
		out.ap = ap
	end
	-- RETAIN-RANK-001: パワーは差だけを足す（いまの表＋この回のまだの分）。名所は合わせた集合。ミッションはできた数の多いほう
	if snap.rank ~= nil then
		local old = cleanRank(out.rank)
		local lm = old.lm
		local count = 0
		for _ in pairs(lm) do
			count += 1
		end
		-- はじめての名所のパワー: 表にまだ無い名所の数だけ（ほかの回が先に書いていたら 0。やり直しても 2 回目は 0）
		local lmGain = 0
		local lmNew = snap.rank.lmNew or {}
		for id in pairs(snap.rank.lm) do
			if not lm[id] and count < RANK_LM_MAX then
				lm[id] = true
				count += 1
				if lmNew[id] then
					lmGain += lmXp()
				end
			end
		end
		-- ミッション: できた番号の集合で合わせる（どちらでできた物も残す）。パワーは、この回でできて表でまだの番号だけ
		local sm, om = snap.rank.m, old.m
		for idx in pairs(snap.rank.mNew or {}) do
			if type(idx) == "number" and not isDone(om, idx) then
				lmGain += missionXp()
			end
		end
		local m = mergeMissions(sm, om)
		-- パワー: この回の印で、まだ足していない分だけ足す（同じ写しで 2 回呼ばれても 2 回目は 0）
		local sess = old.s
		local xp = old.xp
		local sid = snap.rank.sid
		if type(sid) == "string" then
			-- 表の印が消えていても（古い印を落とした・前の版が消した）、この回で書けたと分かっている分（applied）より前は足さない
			local prev = math.max(sess[sid] and sess[sid].a or 0, math.max(0, snap.rank.applied or 0))
			local total = math.max(0, snap.rank.total or 0)
			xp = math.min(1e9, xp + math.max(0, total - prev) + lmGain)
			sess[sid] = { a = math.max(prev, total), t = os.time() }
			sess = cleanSess(sess)
		else
			xp = math.min(1e9, xp + lmGain)
		end
		out.rank = { xp = xp, lm = lm, m = missionsForStore(m), s = sess }
	end
	local oldVersion = type(out.version) == "number" and out.version or 1
	out.version = math.max(oldVersion, VERSION) -- 新しい版が書いた番号を下げない
	return out, buyResult
end

local function forget(player)
	profiles[player] = nil
	canSave[player] = nil
	dirty[player] = nil
	generation[player] = nil
	saveAgain[player] = nil
	leaving[player] = nil
	apPending[player] = nil
	apSeq[player] = nil
	rankSession[player] = nil
end

-- 保存。戻り値: 書けたら true。書き込み中に呼ばれたら、終わったあとにもう 1 回書く予約だけして false を返す
-- ANCHOR-P-001: buyKey を渡すと、同じ書きこみの中で交換も決める（2 つ目の戻り値が AnchorPLedger.apply の結果。書けなかったら nil）
function PlayerData.save(player, attempts, buyKey)
	local p = profiles[player]
	if not p or not canSave[player] or unavailable or store == nil then
		return false
	end
	if saving[player] then
		saveAgain[player] = true
		return false
	end
	saving[player] = true
	attempts = attempts or SAVE_ATTEMPTS
	local key = keyOf(player)
	local wrote = false
	local bought = nil
	local leavePassDone = false -- 退出した人の「最後の 1 回」を済ませたか
	local again
	repeat
		saveAgain[player] = nil
		local startedAt = generation[player] or 0
		local snap = copyForSave(p)
		-- ANCHOR-P-001: まだ保存していない P の写し（id つき。やり直しても二重に足さない）と、交換したい品（最初の 1 回だけ）
		local pending = apPending[player] or {}
		snap.apPending = table.clone(pending)
		snap.apSeq = #pending > 0 and pending[#pending].seq or 0
		snap.buy = buyKey
		local rs = rankSess(player) -- RETAIN-RANK-001
		snap.rank.sid = rs.sid
		snap.rank.total = rs.total
		snap.rank.applied = rs.applied
		snap.rank.lmNew = table.clone(rs.lmNew)
		snap.rank.mNew = table.clone(rs.mNew)
		local ok, err
		local newValue
		local lastBuy
		for attempt = 1, attempts do
			ok, err = pcall(function()
				newValue = store:UpdateAsync(key, function(old)
					local out, r = merge(old, snap)
					lastBuy = r -- いちばん最後に呼ばれた回（＝書けた中身）の結果が残る
					return out
				end)
			end)
			if ok then
				break
			end
			if isPermanentFailure(err) then
				unavailable = true
				break
			end
			if attempt < attempts then
				task.wait(attempt) -- 1 秒、2 秒…と間をあける
			end
		end
		wrote = ok == true
		if ok then
			if (generation[player] or 0) == startedAt then
				dirty[player] = nil -- 書いているあいだに変わっていなければ、変更の印を消す
			end
			-- ANCHOR-P-001: 書けた表を「保存されている帳面」にし、書けた分の pending だけ外す（書いているあいだに増えた分は残す）
			if type(newValue) == "table" and profiles[player] == p then
				p.ap = AnchorPLedger.clean(newValue.ap)
				local rest = {}
				for _, item in ipairs(apPending[player] or {}) do
					if item.seq > snap.apSeq then
						table.insert(rest, item)
					end
				end
				apPending[player] = rest
				-- RETAIN-RANK-001: 書けた表のパワーを「保存されている分」にし、この回のどこまでが入ったかを覚える
				local saved = cleanRank(newValue.rank)
				local rs = rankSess(player)
				local row = saved.s[rs.sid]
				p.rank.xp = saved.xp
				rs.applied = math.min(rs.total, math.max(rs.applied, row and row.a or snap.rank.total))
				-- 書いた名所は もう表にある（パワーは表に入った・ほかの回が先なら 0）。表の名所をこの回にも足す
				for id in pairs(snap.rank.lmNew) do
					if rs.lmNew[id] then
						rs.lmNew[id] = nil
						rs.lmNewCount -= 1
					end
				end
				for id in pairs(saved.lm) do
					p.rank.lm[id] = true
					-- 書いているあいだに来た名所が、ほかの回で先に表に入っていた: パワーは入らないので見こみから外す（Codex P2）
					if rs.lmNew[id] then
						rs.lmNew[id] = nil
						rs.lmNewCount -= 1
					end
				end
				for idx in pairs(snap.rank.mNew) do
					if rs.mNew[idx] then
						rs.mNew[idx] = nil
						rs.mNewCount -= 1
					end
				end
				for idx in pairs(rs.mNew) do
					if isDone(saved.m, idx) then
						rs.mNew[idx] = nil -- 同じミッションがほかの回で先に表に入っていた（パワーは入らない）
						rs.mNewCount -= 1
					end
				end
				-- ミッション: 表（ほかの回でできた物もふくむ）をこの回に合わせる（この回の並びと、書いているあいだの進みはそのまま）
				local merged = mergeMissions(p.rank.m, saved.m)
				local pm = p.rank.m
				pm.done, pm.nextIdx, pm.c, pm.cb = merged.done, merged.nextIdx, merged.c, merged.cb
				for i = 1, #merged.slots do
					pm.slots[i] = merged.slots[i]
					pm.prog[i] = merged.prog[i]
				end
				if rankSavedHook then
					task.spawn(rankSavedHook, player) -- 本人の画面とオーラを、表に合わせて送りなおす
				end
			end
			if buyKey ~= nil then
				bought = lastBuy
				buyKey = nil -- 2 回目からは交換しない（もう決まった）
			end
		else
			warn("[PlayerData] 保存に失敗: " .. tostring(err))
		end
		-- もう 1 回書くか。書いているあいだに保存を頼まれたら、いまの書き込みが失敗していても書く
		-- （PR #16 の Codex の指摘: 自動保存が失敗で終わると、予約された退出時の保存が一度も試されずに片づけられていた）
		again = saveAgain[player] == true
		if leaving[player] then
			-- 退出した人: 予約があるか、いまの書き込みが失敗したなら、いちばん新しい写しを退出時の回数で 1 回だけ書いてから片づける
			again = (again or not ok) and not leavePassDone
			if again then
				attempts = LEAVE_ATTEMPTS
				leavePassDone = true
			end
		end
	until not again or unavailable
	saving[player] = nil
	if leaving[player] then
		forget(player)
	end
	return wrote, bought
end

-- ===== ANCHOR-P-001: アンカレP =====

local function apOn(player)
	return AP ~= nil and AP.ENABLED == true and profiles[player] ~= nil and canSave[player] == true and not unavailable and store ~= nil
end

-- 保存されている帳面に、まだ保存していない P を重ねた「いまの見こみ」（写し。もとの帳面は変えない）
function PlayerData.apProjected(player)
	local p = profiles[player]
	if not p then
		return nil
	end
	local ap = AnchorPLedger.apply(AnchorPLedger.copy(p.ap), apPending[player] or {}, AP or { DAILY_CAP = 0 })
	return ap
end

-- 本人の画面に送る形（のこり・スタンプの数・交換した品の key・きょうは満タンか）。使えないときは nil
function PlayerData.apView(player)
	if not apOn(player) then
		return nil
	end
	local ap = PlayerData.apProjected(player)
	local owned = {}
	for key in pairs(ap.owned) do
		table.insert(owned, key)
	end
	table.sort(owned)
	local today = AnchorPLedger.dayKey(os.time())
	return {
		balance = AnchorPLedger.balance(ap),
		stamps = AnchorPLedger.stamps(ap),
		owned = owned,
		full = ap.today.day == today and ap.today.got >= AP.DAILY_CAP,
	}
end

-- P を足す（呼ぶのはサーバーの出来事だけ）。kind: "once" | "visit" | "play"（AnchorPLedger.apply の説明）。
-- 保存できない回（Studio の API OFF・読みこみ失敗）は足さない。戻り値: 見こみで増えた P（上限で 0 のこともある）と、増えたあとの見こみ
function PlayerData.addAp(player, kind, id, amount, day)
	if not apOn(player) then
		return 0, nil
	end
	local before = PlayerData.apProjected(player)
	local seq = (apSeq[player] or 0) + 1
	apSeq[player] = seq
	local list = apPending[player]
	if not list then
		list = {}
		apPending[player] = list
	end
	table.insert(list, { seq = seq, id = id, kind = kind, p = amount, day = day })
	local after = PlayerData.apProjected(player)
	local gained = after.earned - before.earned
	if gained > 0 then
		touch(player)
		PlayerData.sync(player)
	end
	return gained, after, before
end

-- 交換。同じ書きこみの中で「足りる・まだ持っていない」を最新の保存で確かめる（AnchorPLedger.apply）。
-- 戻り値: "bought" | "owned" | "short" | "bad" | "fail"（保存できない・書けなかった）
function PlayerData.buy(player, key)
	if not apOn(player) or LoadoutTypes.priceOf(key) == nil then
		return apOn(player) and "bad" or "fail"
	end
	-- ほかの書きこみ中なら終わるまで待つ（1 人 1 本。最大 10 秒）
	local deadline = os.clock() + 10
	while saving[player] and os.clock() < deadline do
		task.wait(0.1)
	end
	if saving[player] or profiles[player] == nil or leaving[player] then
		return "fail"
	end
	local wrote, result = PlayerData.save(player, SAVE_ATTEMPTS, key)
	if not wrote or result == nil then
		return "fail"
	end
	PlayerData.sync(player)
	return result
end

-- ===== RETAIN-RANK-001: ドカーン・ランク =====

-- いまのパワーの見こみ（保存されている分＋まだの分）。プロフィールが無い人は nil
function PlayerData.rankXp(player)
	local p = profiles[player]
	if not p then
		return nil
	end
	local rs = rankSess(player)
	return p.rank.xp + (rs.total - rs.applied) + rs.lmNewCount * lmXp() + rs.mNewCount * missionXp()
end

-- パワーを足す（呼ぶのは RankService だけ・数はサーバーの表）。保存できない回も、その回の中では足す（保存はしない）。
-- 戻り値: 足す前と後の見こみ（プロフィールが無い人は nil）
function PlayerData.addXp(player, amount)
	local p = profiles[player]
	if not p or type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return nil, nil
	end
	local rs = rankSess(player)
	local before = p.rank.xp + (rs.total - rs.applied) + rs.lmNewCount * lmXp() + rs.mNewCount * missionXp()
	rs.total += math.floor(amount)
	touch(player)
	return before, before + math.floor(amount)
end

-- 来た名所の印（はじめてなら true）。id は RankService が表から決めた物だけ
function PlayerData.markLandmark(player, id)
	local p = profiles[player]
	if not p or type(id) ~= "string" or p.rank.lm[id] then
		return false
	end
	local count = 0
	for _ in pairs(p.rank.lm) do
		count += 1
	end
	if count >= RANK_LM_MAX then
		return false
	end
	p.rank.lm[id] = true
	local rs = rankSess(player)
	rs.lmNew[id] = true -- パワー（XP.landmark）はここで見こみに入り、表には保存の中で足す
	rs.lmNewCount += 1
	touch(player)
	return true
end

function PlayerData.landmarkCount(player)
	local p = profiles[player]
	local n = 0
	if p then
		for _ in pairs(p.rank.lm) do
			n += 1
		end
	end
	return n
end

-- 保存できたあとに呼ぶ係（RankService だけ）
function PlayerData.onRankSaved(fn)
	rankSavedHook = fn
end

-- ミッションができた（slot は 1〜SLOTS）。できた番号の印を付け、次のミッションにし、ミッションのパワーを見こみに入れる。
-- パワーは表に保存の中で足す（表でもうできている番号なら足さない＝入り直しの速いときも 2 回足さない）
function PlayerData.completeMission(player, slot)
	local p = profiles[player]
	if not p then
		return
	end
	local m = p.rank.m
	local idx = m.slots[slot]
	if not idx then
		return
	end
	m.c[idx] = true
	local low = m.nextIdx
	for i, v in ipairs(m.slots) do
		if i ~= slot then
			low = math.min(low, v)
		end
	end
	m.c, m.cb = normDone(m.c, m.cb, low)
	m.done += 1
	while isDone(m, m.nextIdx) do
		m.nextIdx += 1
	end
	m.slots[slot] = m.nextIdx
	m.prog[slot] = 0
	m.nextIdx += 1
	local rs = rankSess(player)
	if not rs.mNew[idx] then
		rs.mNew[idx] = true
		rs.mNewCount += 1
	end
	touch(player)
end

-- ミッションの進み（RankService が中を変え、変えたら PlayerData.markDirty を呼ぶ）。プロフィールが無い人は nil
function PlayerData.missions(player)
	local p = profiles[player]
	return p and p.rank.m or nil
end

local function onAdded(player)
	local profile = load(player)
	if player.Parent ~= Players then
		return
	end
	profiles[player] = profile
	PlayerData.sync(player)
	loadedEvent:Fire(player)
end

function PlayerData.init()
	Players.PlayerAdded:Connect(function(player)
		task.spawn(onAdded, player)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onAdded, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		leaving[player] = true
		if dirty[player] then
			PlayerData.save(player, LEAVE_ATTEMPTS) -- 書き込み中なら、その書き込みが終わったあとにもう 1 回書いて片づける
		end
		if not saving[player] then
			forget(player)
		end
	end)

	game:BindToClose(function()
		-- 変わったことがある人だけ、同時に書いて、終わるのを待つ
		local waiting = 0
		for _, player in ipairs(Players:GetPlayers()) do
			if dirty[player] then
				waiting += 1
				task.spawn(function()
					PlayerData.save(player, LEAVE_ATTEMPTS)
					waiting -= 1
				end)
			end
		end
		local deadline = os.clock() + 20
		while (waiting > 0 or next(saving) ~= nil) and os.clock() < deadline do
			task.wait(0.1)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			local pending = {}
			for player in pairs(dirty) do
				table.insert(pending, player) -- 保存中に dirty が変わっても壊れないよう、先に写す
			end
			for _, player in ipairs(pending) do
				if player.Parent == Players then
					PlayerData.save(player)
				end
			end
		end
	end)
end

-- 確認用（Studio の確認・テスト）
PlayerData._merge = merge
PlayerData._copyForSave = copyForSave

return PlayerData
