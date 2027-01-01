--!strict
-- RETAIN-RANK-001: ドカーン・ランクとミッションの数の決まり（サーバーとクライアントで同じ物を使う・保存も通信もしない計算だけ）。
-- 数字と文の表は Config.RANK。ここは「パワーの合計 → ランク」と「何番目のミッション → 中身」を出すだけ。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local R = Config.RANK

local RankBook = {}

export type Mission = { kind: string, need: number }

-- ランク r から r+1 までに要るパワー
function RankBook.need(r: number): number
	return R.BASE + R.STEP * (r - 1)
end

-- パワーの合計 → いまのランク・そのランクの中でたまった分・次までに要る分（さいこうのランクでは need = 0）
function RankBook.rankOf(xp: number): (number, number, number)
	local r = 1
	local left = math.max(0, math.floor(xp))
	while r < R.MAX do
		local n = RankBook.need(r)
		if left < n then
			return r, left, n
		end
		left -= n
		r += 1
	end
	return R.MAX, 0, 0
end

-- ランク r になるまでのパワーの合計
function RankBook.total(r: number): number
	local sum = 0
	for k = 1, math.min(r, R.MAX) - 1 do
		sum += RankBook.need(k)
	end
	return sum
end

-- i 番目（1 から）のミッション。CHAIN のあとは POOL を順にくり返し、まわるたびに数をふやす（くじではない）
function RankBook.mission(i: number): Mission
	local chain = R.CHAIN
	if i <= #chain then
		local m = chain[i]
		return { kind = m.kind, need = m.need }
	end
	local k = i - #chain - 1
	local pool = R.POOL
	local m = pool[(k % #pool) + 1]
	local lap = k // #pool
	local need = m.need
	if need > 1 then
		need = math.min(R.NEED_MAX, need * (1 + lap // 2))
	end
	return { kind = m.kind, need = need }
end

-- ランク r で手に入る物（無ければ nil）
local BY_RANK = {}
for _, row in ipairs(R.REWARDS) do
	BY_RANK[row.rank] = row
end
function RankBook.reward(r: number): any
	return BY_RANK[r]
end

-- ランク r までに手に入れた物のうち、その種類でいちばん新しい物（無ければ nil）
function RankBook.latest(r: number, kind: string): any
	local best = nil
	for _, row in ipairs(R.REWARDS) do
		if row.kind == kind and row.rank <= r and (best == nil or row.rank > best.rank) then
			best = row
		end
	end
	return best
end

-- ワープの門の表（ランク 1 から使える「ジムの前」を先頭に）
function RankBook.warps(): { any }
	local out = { { rank = 1, kind = "warp", id = "gym" } }
	-- TOWN-REALMAP-001: 地図どおりの街では、太宰府・モールと、大橋・荒江のジム（STORE-GYMS-001）は別エリア（歩いて行けない）なので、はじめから門で行ける
	-- サーバーが本当に作れたエリアだけ（属性 RealArea_<id>。街の形が無い place では、今までの表のまま・Codex A4 P2）
	for _, id in ipairs({ "dazaifu", "mall", "ohashi", "arae", "kasugaCity", "nakagawaCity", "itoshimaCity", "kasuyaDistrict" }) do
		if workspace:GetAttribute("RealArea_" .. id) == true then
			table.insert(out, { rank = 1, kind = "warp", id = id })
		end
	end
	for _, row in ipairs(R.REWARDS) do
		if row.kind == "warp" then
			table.insert(out, row)
		end
	end
	return out
end

function RankBook.warpById(id: string): any
	for _, row in ipairs(RankBook.warps()) do
		if row.id == id then
			return row
		end
	end
	return nil
end

-- 色（rainbow は時間で回す・t は秒）
function RankBook.color(row: any, t: number?): Color3
	if row.rainbow then
		return Color3.fromHSV(((t or 0) * 0.25) % 1, 0.7, 1)
	end
	local c = row.color or { 255, 255, 255 }
	return Color3.fromRGB(c[1], c[2], c[3])
end

return RankBook
