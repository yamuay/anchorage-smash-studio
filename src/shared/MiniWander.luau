--!strict
-- GODS-CROWD-002（オーナー 2026-12-24「小さい神々500体は止まっているので、大きい神々と同じように徘徊するようにして」）:
-- だれの仲間でもない小さい神さまの、今の場所。サーバー（TownMinisService・技が当たったか）とクライアント（client/TownMinis・見た目）が
-- 同じ式で同じ場所を出す（サーバーは 1 体ずつの場所を送らない＝500 体でも通信がふえない）。時刻は Workspace:GetServerTimeNow()。
-- 歩き方（大きな神さまの「歩いて、止まって、また歩く」と同じ形）: 家（spots[1]）で止まる → 歩き先（spots[2..]・サーバーが
-- 置く時に、立てる・空が見える・家との間にかべがない所だけえらんだ）へ歩く → そこで止まる → 家へ歩いてもどる。PERIOD 秒で 1 回。
-- 歩き先は、回ごとに番号（index）と回の数から決まる（乱数の表なし）。家と歩き先の間だけを歩くので、かべを通りぬけない
local MiniWander = {}

-- 1 回（PERIOD）の中の区切り（0〜1）: 家で止まる → 出る → 先で止まる → もどる → 家
local OUT0, OUT1, BACK0, BACK1 = 0.2, 0.45, 0.7, 0.95

local function ease(u: number): number
	return u * u * (3 - 2 * u)
end

-- spots: { 家, 歩き先… }・index: 1 体ごとの番号・t: サーバーの時刻・cfg: Config.GODS_CROWD.WANDER
-- かえり値: 今の場所（高さは家と歩き先の間をつなぐ）と、歩いている向き（止まっている間は nil）
function MiniWander.at(spots: { Vector3 }, index: number, t: number, cfg: any): (Vector3, Vector3?)
	local home = spots[1]
	local n = #spots
	if n < 2 or type(cfg) ~= "table" or cfg.ENABLED ~= true then
		return home, nil
	end
	local period = cfg.PERIOD
	local x = (t + (index * 0.618034) % 1 * period) / period
	local k = math.floor(x)
	local u = x - k
	local h = (index * 7919 + k * 104729) % 9973
	local wp = spots[2 + h % (n - 1)]
	if u < OUT0 or u >= BACK1 then
		return home, nil
	elseif u < OUT1 then
		return home:Lerp(wp, ease((u - OUT0) / (OUT1 - OUT0))), wp - home
	elseif u < BACK0 then
		return wp, nil
	end
	return wp:Lerp(home, ease((u - BACK0) / (BACK1 - BACK0))), home - wp
end

return MiniWander
