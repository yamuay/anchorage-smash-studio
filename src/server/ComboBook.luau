-- P2-COMBO-001: コンビの表（サーバーだけが読む。ServerScriptService の中なので、クライアントには配られない）。
-- 知られているコンビ（10 個）は CombatMotionConfig.COMBOS（押すと名前が出る）。ひみつのコンビはここだけにある
-- （押しても名前は出ない。当たったときに、はじめて名前が出る。ゲームの中にヒントは置かない）。
-- 判定: サーバーが受け付けた攻撃の技の id を来た順にならべ、その「おしり」が表のどれかに合えばコンビ（長いものから調べる）。
-- 途中の技は空ぶりでもよく、最後の技が当たればよい（オーナーの選択 2026-11-24・設計書 7 章の 4）。
-- ひみつのコンビの並びは Claude の案（本物のキックボクシングで使う並びだけ）。Ryota さんとジムのコーチが決めたら差しかえる（設計書 7 章の 5）。
-- 並びは、今のボタンの順番（パンチ: ジャブ → ストレート → フック → アッパー、キック: ロー → ミドル → 前げり、近いときはひざ、
-- スマッシュ: ハイキック）で出せるものだけにする。id は保存に使うので変えない。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatMotionConfig = require(Shared.CombatMotionConfig)

local ComboBook = {}

local SECRETS = {
	{ id = "s_oneTwoHookLow", seq = { "jab", "straight", "hook", "lowKick" }, name = "ワンツー・フック・ロー！" }, -- パンチ 3 回 → キック
	{ id = "s_oneTwoHookHigh", seq = { "jab", "straight", "hook", "highKick" }, name = "ワンツー・フック・ハイ！" }, -- パンチ 3 回 → スマッシュ
	{ id = "s_oneTwoHookKnee", seq = { "jab", "straight", "hook", "knee" }, name = "ワンツー・フック・ひざ！" }, -- パンチ 3 回 → 近くでキック
	{ id = "s_lowOneTwoMiddle", seq = { "lowKick", "jab", "straight", "middleKick" }, name = "ロー・ワンツー・ミドル！" }, -- キック → パンチ 2 回 → キック
	{ id = "s_jabLow", seq = { "jab", "lowKick" }, name = "ジャブ・ロー！" }, -- パンチ → キック
	{ id = "s_jabKnee", seq = { "jab", "knee" }, name = "ジャブ・ひざ！" }, -- パンチ → 近くでキック
}

-- コーチの号令（技ごとの短いことば）。号令は「ワン、ツー、ロー！」のように並びからつくる
local CALL_WORDS = {
	jab = "ワン",
	straight = "ツー",
	hook = "フック",
	uppercut = "アッパー",
	lowKick = "ロー",
	middleKick = "ミドル",
	teep = "前げり",
	knee = "ひざ",
	highKick = "ハイ",
}

local byId = {} -- [id] = { id, seq, name, secret, call }
local ordered = {} -- 長い順（同じ長さなら知られているコンビが先）

local function add(entry, secret)
	if typeof(entry.id) ~= "string" or byId[entry.id] or typeof(entry.name) ~= "string" or typeof(entry.seq) ~= "table" or #entry.seq < 2 then
		warn("[ComboBook] 使えないコンビの行: " .. tostring(entry.id))
		return
	end
	local words = {}
	for _, step in ipairs(entry.seq) do
		if CombatMotionConfig.CLASS_OF[step] == nil then
			warn("[ComboBook] コンビ " .. entry.id .. " に、攻撃でない技がある: " .. tostring(step))
			return
		end
		table.insert(words, CALL_WORDS[step] or CombatMotionConfig.NAMES[step] or step)
	end
	local item = {
		id = entry.id,
		seq = table.clone(entry.seq),
		name = entry.name,
		secret = secret,
		call = table.concat(words, "、") .. "！",
	}
	byId[item.id] = item
	table.insert(ordered, item)
end

for _, combo in ipairs(CombatMotionConfig.COMBOS) do
	add(combo, false)
end
for _, combo in ipairs(SECRETS) do
	add(combo, true)
end
do
	local index = {}
	for i, item in ipairs(ordered) do
		index[item] = i
	end
	table.sort(ordered, function(a, b)
		if #a.seq ~= #b.seq then
			return #a.seq > #b.seq
		end
		return index[a] < index[b]
	end)
end

-- 並び（古い順の技の id の配列）の「おしり」に合う、いちばん長いコンビ（無ければ nil）
function ComboBook.match(recent)
	if typeof(recent) ~= "table" then
		return nil
	end
	local n = #recent
	for _, item in ipairs(ordered) do
		local m = #item.seq
		if m <= n then
			local ok = true
			for i = 1, m do
				if recent[n - m + i] ~= item.seq[i] then
					ok = false
					break
				end
			end
			if ok then
				return item
			end
		end
	end
	return nil
end

function ComboBook.get(id)
	return typeof(id) == "string" and byId[id] or nil
end

function ComboBook.isValid(id)
	return typeof(id) == "string" and byId[id] ~= nil
end

-- 表の並び（長い順）の id。「はじめて当てたコンビ」を 1 つ選ぶときの優先順（ひみつ → 長いもの）に使う
function ComboBook.priority()
	local list = {}
	for _, item in ipairs(ordered) do
		if item.secret then
			table.insert(list, item.id)
		end
	end
	for _, item in ipairs(ordered) do
		if not item.secret then
			table.insert(list, item.id)
		end
	end
	return list
end

-- いちばん長いコンビの技の数（サーバーが覚える並びの長さ）
function ComboBook.maxLength()
	local m = 0
	for _, item in ipairs(ordered) do
		m = math.max(m, #item.seq)
	end
	return m
end

return ComboBook
