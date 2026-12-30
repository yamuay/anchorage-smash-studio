--!strict
-- GODS-WATER-001: 神さまが川・池・海をジャンプで飛びこえる時の、着く所のえらび方（計算だけ。Workspace は読まない。
-- 水か・立てるか・道すじが空いているかは、使う側〔server/TownGiantService〕が関数でわたす。確かめは scripts/test-water-leap.luau）。
--   1. dir の向きへ STEP ごとに見て、水の向こうの、いちばん手前の岸（立てる所）をさがす。あれば、そこまで 1 回で飛ぶ。
--   2. 岸が MAX より遠い（池・海）・子が水の中にいる・岸がビルでふさがっている時は、水の中の、いちばん遠い所に着く（浅いので立てる）。
--      着いたらまた同じ決まりで飛ぶので、広い水も何回かで渡る。
--   3. 山なりの道すじに物があれば、低い山なり・手前の着く所・少し横の向き（TURNS）の順にためす。どれもだめなら nil。
local WaterLeap = {}

export type Settings = { MAX: number, MIN: number, STEP: number, ARC: number, ARC_LOW: number, ARC_HIGH: number, TURNS: { number } }
export type Query = {
	isWater: (Vector3) -> boolean, -- その平らな位置は水か（街の外は false）
	dry: (Vector3) -> Vector3?, -- 岸の上の立てる所（足もと）
	wet: (Vector3) -> Vector3?, -- 水の中の立てる所（足もと）
	free: (Vector3) -> boolean, -- ほかの神さまと重ならないか
	clear: (Vector3, Vector3, number) -> boolean, -- from から to へ、高さ h の山なりの道すじが空いているか
}
export type Leap = { to: Vector3, h: number, wet: boolean }

local function turned(dir: Vector3, deg: number): Vector3
	local a = math.rad(deg)
	local c, s = math.cos(a), math.sin(a)
	return Vector3.new(dir.X * c + dir.Z * s, 0, dir.Z * c - dir.X * s)
end

-- from から dir（平ら・長さ 1）へ、長くて far まで。水がすぐ先（SEE こまで）になければ nil
local SEE = 5
function WaterLeap.plan(from: Vector3, dir: Vector3, far: number, W: Settings, q: Query): Leap?
	local limit = math.min(far, W.MAX)
	for _, deg in ipairs(W.TURNS) do
		local d = turned(dir, deg)
		local saw = q.isWater(from)
		local cands: { Leap } = {}
		local wets: { Vector3 } = {}
		local n = math.floor(limit / W.STEP + 1e-6)
		for i = 1, n do
			local s = i * W.STEP
			local at = from + d * s
			if q.isWater(at) then
				saw = true
				if s >= W.MIN then
					local spot = q.wet(at)
					if spot and q.free(spot) then
						table.insert(wets, spot)
					end
				end
			elseif saw then
				local spot = if s >= W.MIN then q.dry(at) else nil
				if spot and q.free(spot) then
					table.insert(cands, { to = spot, h = 0, wet = false })
					break
				end
			elseif i >= SEE then
				break
			end
		end
		if saw then
			-- 岸がなければ（だめなら）、遠い水の所から 3 つ
			for k = #wets, math.max(1, #wets - 2), -1 do
				table.insert(cands, { to = wets[k], h = 0, wet = true })
			end
			for _, c in ipairs(cands) do
				local dist = Vector3.new(c.to.X - from.X, 0, c.to.Z - from.Z).Magnitude
				local h = math.clamp(dist * W.ARC, W.ARC_LOW, W.ARC_HIGH)
				if q.clear(from, c.to, h) then
					return { to = c.to, h = h, wet = c.wet }
				end
				if h > W.ARC_LOW and q.clear(from, c.to, W.ARC_LOW) then
					return { to = c.to, h = W.ARC_LOW, wet = c.wet }
				end
			end
		end
	end
	return nil
end

return WaterLeap
