--!strict
-- P2-COMBO-001: コンビの表（docs/phase2/PHASE2_DESIGN.md 4-2）。サーバーだけが持つ（ひみつのコンビの並びをクライアントに置かない）。
-- 「どのコンビか」はサーバーが決める。クライアントへは、当たったコンビの名前・号令と、本人が当てたことのあるコンビの一覧だけを送る。
-- 強さ（ダメージ・ふっとび）には関係しない（見た目と記録だけ。§8-SMASH の凍結値は変えない）。
--
-- ★ 中身は Claude の案で、確定待ち（設計書 7 章の 5: 並びと号令は Ryota さんとコーチが決める）。
--   ・ふつうのコンビ 10 個: 今ある CombatMotionConfig.COMBOS（押すと名前が出るもの）と同じ並び。
--   ・ひみつのコンビ 5 個（secret = true）: 押しても名前は出ない。当たったときに、はじめて名前が出る。
--     どれも今のボタンの順番（パンチ: ジャブ → ストレート → フック → アッパー／キック: ロー → ミドル → 前げり／ハイ）で出せる並び。
--   直すときは、この表だけを直す。id は保存データに残るので、公開したあとは id を変えない・使い回さない（並びや名前は変えてよい）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatMotionConfig = require(Shared.CombatMotionConfig)

export type Combo = {
	id: string,
	seq: { string }, -- 技の id（CombatMotionConfig.CLASS_OF にあるもの）。古い順
	name: string, -- 画面に出す名前
	call: string, -- コーチの号令（文字で出す）
	secret: boolean,
}

local ComboBook = {}

ComboBook.MAX_STEPS = 4 -- サーバーが覚える技の数（これより長い並びは作らない）

-- ノートに出す順（上から）。ふつうのコンビ → ひみつのコンビ
local LIST: { Combo } = {
	{ id = "c_oneTwo", seq = { "jab", "straight" }, name = "ワンツー", call = "ワン、ツー！", secret = false },
	{ id = "c_oneTwoHook", seq = { "jab", "straight", "hook" }, name = "ワンツー・フック", call = "ワン、ツー、フック！", secret = false },
	{ id = "c_oneTwoLow", seq = { "jab", "straight", "lowKick" }, name = "ワンツー・ロー", call = "ワン、ツー、ロー！", secret = false },
	{ id = "c_oneTwoHigh", seq = { "jab", "straight", "highKick" }, name = "ワンツー・ハイ", call = "ワン、ツー、ハイ！", secret = false },
	{ id = "c_oneTwoKnee", seq = { "jab", "straight", "knee" }, name = "ワンツー・ひざ", call = "ワン、ツー、ひざ！", secret = false },
	{ id = "c_full", seq = { "jab", "straight", "hook", "uppercut" }, name = "フルコンビネーション", call = "ワン、ツー、フック、アッパー！", secret = false },
	{ id = "c_kicks", seq = { "lowKick", "middleKick", "teep" }, name = "キックコンビネーション", call = "ロー、ミドル、前げり！", secret = false },
	{ id = "c_jabHigh", seq = { "jab", "highKick" }, name = "ジャブ・ハイ", call = "ジャブ、ハイ！", secret = false },
	{ id = "c_hookLow", seq = { "hook", "lowKick" }, name = "フック・ロー", call = "フック、ロー！", secret = false },
	{ id = "c_lowHigh", seq = { "lowKick", "highKick" }, name = "ロー・ハイ", call = "ロー、ハイ！", secret = false },
	-- ひみつのコンビ（案・確定待ち）。本物のキックボクシングで使う並びだけ
	{ id = "c_s_oneTwoHookLow", seq = { "jab", "straight", "hook", "lowKick" }, name = "ワンツー・フック・ロー", call = "ワン、ツー、フック、ロー！", secret = true },
	{ id = "c_s_lowOneTwo", seq = { "lowKick", "jab", "straight" }, name = "ロー・ワンツー", call = "ロー、ワン、ツー！", secret = true },
	{ id = "c_s_oneTwoLowHigh", seq = { "jab", "straight", "lowKick", "highKick" }, name = "ワンツー・ロー・ハイ", call = "ワン、ツー、ロー、ハイ！", secret = true },
	{ id = "c_s_lowMiddleHigh", seq = { "lowKick", "middleKick", "highKick" }, name = "ロー・ミドル・ハイ", call = "ロー、ミドル、ハイ！", secret = true },
	{ id = "c_s_oneTwoHookHigh", seq = { "jab", "straight", "hook", "highKick" }, name = "ワンツー・フック・ハイ", call = "ワン、ツー、フック、ハイ！", secret = true },
}

-- 正しい行だけを使う（id の重なり・知らない技・長すぎる並びは、表の書きまちがいとして外す）
local byId: { [string]: Combo } = {}
local ordered: { Combo } = {} -- ノートに出す順
for _, combo in ipairs(LIST) do
	local ok = byId[combo.id] == nil and #combo.seq >= 2 and #combo.seq <= ComboBook.MAX_STEPS
	for _, step in ipairs(combo.seq) do
		if CombatMotionConfig.CLASS_OF[step] == nil then
			ok = false
		end
	end
	if ok then
		byId[combo.id] = combo
		table.insert(ordered, combo)
	else
		warn("[ComboBook] 表の行を外した: " .. tostring(combo.id))
	end
end

-- 長い並びから調べる（同じ「おしり」なら、長いコンビを取る）
local longestFirst: { Combo } = table.clone(ordered)
table.sort(longestFirst, function(a, b)
	if #a.seq ~= #b.seq then
		return #a.seq > #b.seq
	end
	return a.id < b.id
end)

function ComboBook.get(id: any): Combo?
	if typeof(id) ~= "string" then
		return nil
	end
	return byId[id]
end

-- 技の並び（古い順）の「おしり」に合う、いちばん長いコンビ（無ければ nil）
function ComboBook.match(recent: { string }): Combo?
	local n = #recent
	for _, combo in ipairs(longestFirst) do
		local m = #combo.seq
		if m <= n then
			local ok = true
			for i = 1, m do
				if recent[n - m + i] ~= combo.seq[i] then
					ok = false
					break
				end
			end
			if ok then
				return combo
			end
		end
	end
	return nil
end

-- 保存データから読んだ印（[id] = true）のうち、表にある id だけを残す
function ComboBook.clean(value: any): { [string]: boolean }
	local out = {}
	if type(value) == "table" then
		for id in pairs(byId) do
			if value[id] == true then
				out[id] = true
			end
		end
	end
	return out
end

-- コンビノートに出す一覧（当てたことのあるコンビだけ・表の順）。本人にだけ送る。全部でいくつあるかは送らない
function ComboBook.noteEntries(found: { [string]: boolean }): { { id: string, name: string, steps: { string }, secret: boolean } }
	local out = {}
	for _, combo in ipairs(ordered) do
		if found[combo.id] == true then
			table.insert(out, { id = combo.id, name = combo.name, steps = table.clone(combo.seq), secret = combo.secret })
		end
	end
	return out
end

return ComboBook
