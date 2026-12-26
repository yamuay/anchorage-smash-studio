--!strict
-- TOWN-SMASH-TIMING-001（Ryota 2026-12-14「建物がふっとぶタイミングが遅いので…当たった瞬間に吹っ飛んでいくように」）:
-- 技の前にある建物を 1 けん選ぶ式。サーバー（TownSmashService.findBuilding）と、クライアントの先読み（TownSmash.predict）で
-- 同じ式を使い、選ぶ建物がずれないようにする。決めるのはいつもサーバー（クライアントは見た目を先に出すだけ）。

local TownSmashGeom = {}

-- クライアントの先読みの決まり（Config.luau はほかの作業とぶつかりやすいので、ここに置く）
-- ENABLED = false で先読みしない（前と同じく、サーバーの知らせが来てから飛ぶ）
-- CONFIRM = 先読みで飛ばしたあと、この秒のうちにサーバーの「吹っ飛んだ」が来なければ、建物の見た目をもどす
-- HIT_FLASH_SKIP = 先読みで点滅させた建物は、この秒のうちに来たサーバーの「当たった」で、もう一度は点滅させない
TownSmashGeom.PREDICT = {
	ENABLED = true,
	CONFIRM = 1.5,
	HIT_FLASH_SKIP = 0.8,
}

export type Box = { center: Vector3, hx: number, hz: number, top: number }

-- list の中から、pos の目の前（look の向き）で reach の中にあるいちばん近い 1 けん。
-- boxesOf(item) = その建物の足もとの四角（まとめた建物は複数）・isDown(item) = こわれているか。
-- body = 体の大きさ（高さの帯を体に合わせる）・facingDot = 建物のほうを向いているか（壁のすぐそば 1.2 studs は向きを見ない）
function TownSmashGeom.pick<T>(
	list: { T },
	boxesOf: (T) -> { Box },
	isDown: (T) -> boolean,
	pos: Vector3,
	look: Vector3,
	reach: number,
	body: number,
	facingDot: number
): T?
	local best: T? = nil
	local bestDist = math.huge
	for _, item in ipairs(list) do
		if not isDown(item) then
			for _, q in ipairs(boxesOf(item)) do
				local rel = pos - q.center
				local cx = math.clamp(rel.X, -q.hx, q.hx)
				local cz = math.clamp(rel.Z, -q.hz, q.hz)
				local toWall = Vector3.new(cx - rel.X, 0, cz - rel.Z)
				local dist = toWall.Magnitude
				-- 上の限りは、屋根の上に立った子の体のまん中（屋根 + 約 3.66 × 体の大きさ）がとどく 4.5 × 体（TOWN-SMASH-ALL-004・
				-- Codex PR #382 P2: 柳橋の市場の屋根の上からなぐっても当たらなかった。前は 3 × 体で、屋根の上の子は 1 倍 80.4 > 79.7・13 倍 124.2 > 115.7 で外れた）
				if dist <= reach and dist < bestDist and pos.Y > q.center.Y - 3 * body and pos.Y < q.top + 4.5 * body then
					if dist < 1.2 or toWall.Unit:Dot(look) >= facingDot then
						best, bestDist = item, dist
					end
				end
			end
		end
	end
	return best
end

-- SMASH-CHAIN-001（オーナー 2026-12-23「つながるドカーン」）: 吹っ飛んだビル（または飛んでいる体）の、飛ぶ向きの前にある
-- いちばん近いこわれていないビルを 1 けん選ぶ。サーバー（TownSmashService）とクライアントの先読み（TownSmash.predictDown）で同じ式を使う。
-- from = 飛ぶ物の足もとの四角（体は { center = 位置, hx = 半径, hz = 半径 }）・fromCenter = そのまん中・dir = 飛ぶ向き（水平・単位）。
-- 選ぶ決まり: ① 前にある（まん中が dir の向きに 0 より先）② 飛ぶ物のはば＋左右 angle 度の中にかかる ③ はしからはしまでの距離が range 以内。
-- 返す値: 選んだ物と、はしからはしまでの距離（studs）。無ければ nil
local function gapXZ(a: Box, b: Box): number
	local dx = math.max(0, math.abs(a.center.X - b.center.X) - a.hx - b.hx)
	local dz = math.max(0, math.abs(a.center.Z - b.center.Z) - a.hz - b.hz)
	return math.sqrt(dx * dx + dz * dz)
end

function TownSmashGeom.chainNext<T>(
	list: { T },
	boxesOf: (T) -> { Box },
	isDown: (T) -> boolean,
	from: { Box },
	fromCenter: Vector3,
	dir: Vector3,
	range: number,
	angleDeg: number
): (T?, number)
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	if flatDir.Magnitude < 0.01 or #from == 0 then
		return nil, 0
	end
	flatDir = flatDir.Unit
	local side = Vector3.new(-flatDir.Z, 0, flatDir.X) -- 横の向き
	-- 飛ぶ物の横はばの半分（四角を横の向きに映した長さ）
	local width = 0
	for _, q in ipairs(from) do
		local rel = q.center - fromCenter
		local s = math.abs(rel.X * side.X + rel.Z * side.Z) + q.hx * math.abs(side.X) + q.hz * math.abs(side.Z)
		width = math.max(width, s)
	end
	local tanA = math.tan(math.rad(math.clamp(angleDeg, 0, 80)))
	local best: T? = nil
	local bestGap = math.huge
	for _, item in ipairs(list) do
		if not isDown(item) then
			for _, q in ipairs(boxesOf(item)) do
				local rel = q.center - fromCenter
				local along = rel.X * flatDir.X + rel.Z * flatDir.Z
				if along > 0 then
					local lateral = math.abs(rel.X * side.X + rel.Z * side.Z)
					local half = q.hx * math.abs(side.X) + q.hz * math.abs(side.Z)
					if lateral - half <= width + along * tanA then
						local gap = math.huge
						for _, f in ipairs(from) do
							gap = math.min(gap, gapXZ(f, q))
						end
						if gap <= range and gap < bestGap then
							best, bestGap = item, gap
						end
					end
				end
			end
		end
	end
	return best, if best then bestGap else 0
end

return TownSmashGeom
