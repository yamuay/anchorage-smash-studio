-- P2-GOODPOINT-001: 試合のあとのコーチの「よかった1つ」の表（設計 docs/proposals/BATTLE_FUN_1to3_2026-12-03.md 2 章）。
-- サーバーは id だけを本人に送り、文はクライアントがここから出す（自由な文は送らない）。
-- 文は「起きた事実どおり」。勝ち負け・順位・人との比べ・数は入れない。「あきらめずに」は使わない（負けた直後に「かわいそう扱い」に聞こえるため）。
-- 上から順に、子どもが自分で話したくなる物を先に置いた（当てはまる物が いくつかあれば上の物）。
-- key: サーバーが試合のあいだに数えた印（SmashCombatService の markGood）。key が nil の行は、どれも当てはまらないときに入れかわりで使う。
-- 文は Claude の案で、オーナーとコーチの確定待ち。id は変えない（変えると、直前の 2 回を避ける覚えがずれるだけ・保存はしない）。
local GoodPointBook = {}

GoodPointBook.LIST = {
	{ id = "air", key = "air", text = "空中から当てたね！ かっこいい！", en = "You landed one from the air!" },
	{ id = "combo", key = "combo", text = "コンビがつながったね！", en = "Your combo connected!" },
	{ id = "comeback", key = "comeback", text = "もどって、また打てたね！", en = "You came back and hit again!" },
	{ id = "monthly", key = "monthly", text = "今月の技が当たったね！", en = "You landed this month's move!" },
	{ id = "guard", key = "guard", text = "ガードで止められたね！", en = "You blocked with your guard!" },
	{ id = "special", key = "special", text = "必殺技、出せたね！", en = "You used your special move!" },
	{ id = "both", key = "both", text = "パンチもキックも当たったね！", en = "Both punches and kicks landed!" },
	{ id = "stayed", key = "stayed", text = "最後までリングに立っていたね！", en = "You stayed in the ring to the end!" },
	{ id = "sweat", key = nil, text = "いいあせかいたね！ 水を飲んでもう1回！", en = "Nice workout! Drink some water and go again!" },
	{ id = "thanks", key = nil, text = "リングに来てくれてありがとう！", en = "Thanks for coming to the ring!" },
	{ id = "tryair", key = nil, text = "次は空中から打ってみよう！", en = "Next time, try hitting from the air!" },
}

GoodPointBook.BY_ID = {}
for _, row in ipairs(GoodPointBook.LIST) do
	GoodPointBook.BY_ID[row.id] = row
end

-- flags: { [key] = true }（サーバーが数えた印）。recent: { id, id }（さっきまでの 2 回）。戻り値: 行の id
-- 当てはまる行のうち、直前の 2 回に出していない上の物。全部出していたら、当てはまる中の上の物。
-- どれも当てはまらなければ key のない行を、直前に出していない物から上の順で。
function GoodPointBook.pick(flags, recent)
	flags = flags or {}
	recent = recent or {}
	local function wasRecent(id)
		for _, r in ipairs(recent) do
			if r == id then
				return true
			end
		end
		return false
	end
	local fits, spares = {}, {}
	for _, row in ipairs(GoodPointBook.LIST) do
		if row.key == nil then
			table.insert(spares, row.id)
		elseif flags[row.key] then
			table.insert(fits, row.id)
		end
	end
	local pool = #fits > 0 and fits or spares
	for _, id in ipairs(pool) do
		if not wasRecent(id) then
			return id
		end
	end
	return pool[1]
end

return GoodPointBook
