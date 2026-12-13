-- P2-JOB-001: ジョブと必殺技の表（docs/phase2/JOB_CHANGE_DESIGN.md）。名前・技・色はすべて ANCHORAGE のオリジナル。
-- 必殺技は「今ある見た目の技（gesture）の並び」だけ。1 発ごとの強さは、その技の区分（CombatMotionConfig.CLASS_OF）の
-- 凍結値（Config.SMASH.COMBAT・§8-SMASH S8）のまま。新しいダメージ・ふっとび・届く距離・発生・間隔は持たない。
-- サーバーは id の許可リストと並びに使い、クライアントは名前・色・説明の表示に使う（ひみつの物は入れない）。
-- 名前と説明文は Claude の案（オーナーとコーチの確定待ち）。字は小 5 までの漢字ルール（scripts/check-kids-kanji.py）。
local CombatMotionConfig = require(script.Parent.CombatMotionConfig)

local JobBook = {}

JobBook.DEFAULT = "allround" -- はじめてのジョブ（今の遊び方にいちばん近い）
-- 必殺ゲージ: fills にある技（見た目の技の id）を当てたときだけ +1。fills が nil のジョブは、どの技でも +1。
-- charge 回で満タン（Grok の講評 2026-11-26「ジョブに合った技でためる」。ジョブのちがいを試合のあいだずっと感じられるように）

-- 画面に出す順
JobBook.LIST = {
	{
		id = "boxer",
		thai = "ムエマッ", -- P2-LORE-001: タイでの選手の型のよび方（設計 3 章 M12・言い方はコーチの確認待ち）
		name = "ボクサー",
		special = "ラッシュストーム",
		desc = "パンチの名人。速い連打で追いこむ",
		steps = { "jab", "straight", "hook", "uppercut" },
		fills = { jab = true, straight = true, hook = true, uppercut = true }, -- パンチでためる
		charge = 6,
		hint = "パンチを 6 回当てると必殺技", -- PLAY-REVIEW-001: 「ためる」だけでは何をためるか分からなかった（回数は charge と同じ）
		color = Color3.fromRGB(235, 70, 70),
	},
	{
		id = "kicker",
		thai = "ムエテー", -- P2-LORE-001: タイでの選手の型のよび方（設計 3 章 M12・言い方はコーチの確認待ち）
		name = "キッカー",
		special = "ロー・ハイ・ブレイク",
		desc = "キックの名人。最後の一げきで遠くへ",
		steps = { "lowKick", "highKick" },
		fills = { lowKick = true, middleKick = true, teep = true, highKick = true }, -- キックでためる（ひざは、ひざ名人）
		charge = 6,
		hint = "キックを 6 回当てると必殺技",
		color = Color3.fromRGB(60, 130, 240),
	},
	{
		id = "muaythai",
		thai = "ムエカオ", -- P2-LORE-001: タイでの選手の型のよび方（設計 3 章 M12・言い方はコーチの確認待ち）
		name = "ひざ名人",
		special = "ひざ三連打",
		desc = "近くで強い。ひざでおしこむ",
		steps = { "knee", "knee", "teep" },
		fills = { knee = true, teep = true }, -- ひざと前げりでためる
		charge = 6,
		hint = "ひざか前げりを 6 回当てると必殺技",
		color = Color3.fromRGB(255, 150, 40),
	},
	{
		id = "allround",
		thai = "ムエフィームー", -- P2-LORE-001: タイでの選手の型のよび方（設計 3 章 M12・言い方はコーチの確認待ち）
		name = "オールラウンダー",
		special = "ワンツー・ハイ",
		desc = "パンチもキックも。迷ったらこれ",
		steps = { "jab", "straight", "highKick" },
		fills = nil, -- どの技でもためられる。そのかわり 8 回
		charge = 8,
		hint = "どの技でも 8 回当てると必殺技",
		color = Color3.fromRGB(70, 190, 100),
	},
}

local byId = {}
for _, job in ipairs(JobBook.LIST) do
	-- 並びの技は、すべて今ある攻撃の技（区分を持つ）でなければならない（表のまちがいを起動時に見つける）
	for _, gesture in ipairs(job.steps) do
		assert(CombatMotionConfig.CLASS_OF[gesture] ~= nil, "JobBook: 知らない技 " .. tostring(gesture))
	end
	for gesture in pairs(job.fills or {}) do
		assert(CombatMotionConfig.CLASS_OF[gesture] ~= nil, "JobBook: 知らない技 " .. tostring(gesture))
	end
	assert(type(job.charge) == "number" and job.charge >= 1, "JobBook: charge がない " .. job.id)
	byId[job.id] = job
end
assert(byId[JobBook.DEFAULT] ~= nil, "JobBook: DEFAULT が表にない")

-- id からジョブ（無ければ nil）。クライアントから来た値もここで確かめる
function JobBook.get(id)
	if typeof(id) ~= "string" then
		return nil
	end
	return byId[id]
end

-- その技を当てたとき、このジョブの必殺ゲージがたまるか
function JobBook.fills(job, gesture)
	return job.fills == nil or job.fills[gesture] == true
end

-- 保存データなどから読んだ値を、表にある id にする（知らない値・こわれた値は DEFAULT）
function JobBook.clean(id)
	return JobBook.get(id) and id or JobBook.DEFAULT
end

return JobBook
