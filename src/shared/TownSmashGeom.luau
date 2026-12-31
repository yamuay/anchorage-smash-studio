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

-- ax（TOWN-REALMAP-001・なくてよい）= 四角の横の向き（水平・単位）。地図どおりの街の建物は、街の軸に対してななめに立っている。
-- nil なら今までどおり、世界の X・Z にそろった四角
export type Box = { center: Vector3, hx: number, hz: number, top: number, ax: Vector3? }

-- 世界の差（水平）を、四角の横・奥の向きの長さにする
local function toBox(q: Box, dx: number, dz: number): (number, number)
	local ax = q.ax
	if ax == nil then
		return dx, dz
	end
	return dx * ax.X + dz * ax.Z, -dx * ax.Z + dz * ax.X
end

-- 四角の横・奥の長さを、世界の差（水平）にもどす
local function fromBox(q: Box, u: number, v: number): Vector3
	local ax = q.ax
	if ax == nil then
		return Vector3.new(u, 0, v)
	end
	return Vector3.new(u * ax.X - v * ax.Z, 0, u * ax.Z + v * ax.X)
end

-- pos から四角のはし（中にいる時は pos 自身）までの水平の差
function TownSmashGeom.toEdge(q: Box, pos: Vector3): Vector3
	local u, v = toBox(q, pos.X - q.center.X, pos.Z - q.center.Z)
	return fromBox(q, math.clamp(u, -q.hx, q.hx) - u, math.clamp(v, -q.hz, q.hz) - v)
end

-- 世界の差 (dx, dz) を、四角の横・奥の向きの長さにする（四角にそろえた計算に使う）
TownSmashGeom.toBox = toBox

-- pos が、pad だけ広げた四角の中か（水平だけ）
function TownSmashGeom.inside(q: Box, pos: Vector3, pad: number): boolean
	local u, v = toBox(q, pos.X - q.center.X, pos.Z - q.center.Z)
	return math.abs(u) < q.hx + pad and math.abs(v) < q.hz + pad
end

-- 四角を、水平の向き (x, z) に映した長さの半分
function TownSmashGeom.halfAlong(q: Box, x: number, z: number): number
	local u, v = toBox(q, x, z)
	return q.hx * math.abs(u) + q.hz * math.abs(v)
end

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
				local toWall = TownSmashGeom.toEdge(q, pos)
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
	if a.ax ~= nil or b.ax ~= nil then
		-- ななめの四角: 角から相手の四角までの、いちばん短い距離（重なっていれば 0）
		local dx, dz = b.center.X - a.center.X, b.center.Z - a.center.Z
		local apart = false
		for _, q in ipairs({ a, b }) do
			for _, axis in ipairs({ fromBox(q, 1, 0), fromBox(q, 0, 1) }) do
				if math.abs(dx * axis.X + dz * axis.Z) > TownSmashGeom.halfAlong(a, axis.X, axis.Z) + TownSmashGeom.halfAlong(b, axis.X, axis.Z) then
					apart = true
				end
			end
		end
		if not apart then
			return 0
		end
		local best = math.huge
		for i = 1, 2 do
			local p, q = if i == 1 then a else b, if i == 1 then b else a
			for su = -1, 1, 2 do
				for sv = -1, 1, 2 do
					best = math.min(best, TownSmashGeom.toEdge(q, p.center + fromBox(p, su * p.hx, sv * p.hz)).Magnitude)
				end
			end
		end
		return best
	end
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
		local s = math.abs(rel.X * side.X + rel.Z * side.Z) + TownSmashGeom.halfAlong(q, side.X, side.Z)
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
					local half = TownSmashGeom.halfAlong(q, side.X, side.Z)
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

-- ---- TOWN-REALMAP-001: ますの表 ---------------------------------------------------------------------------
-- 地図どおりの街は建物が約 35,500 けんあるので、毎回ぜんぶは見ない。建物を size studs のますに分けておき、
-- near で「pos から r の中にはしがかかるかもしれない建物」だけを取り出して、上の式に渡す（多めに返すことはあっても、足りないことはない）。
-- 返す順番は入れた順（重なった建物で距離が同じ時も、全部を見た時・サーバーとクライアントで、選ぶ建物が同じになる）
export type Grid<T> = { size: number, cells: { [number]: { T } }, order: { [any]: number }, count: number }

local function cellKey(ix: number, iz: number): number
	return ix * 65536 + iz
end

function TownSmashGeom.newGrid<T>(size: number): Grid<T>
	return { size = size, cells = {}, order = {}, count = 0 }
end

function TownSmashGeom.addToGrid<T>(grid: Grid<T>, item: T, boxes: { Box })
	if grid.order[item] == nil then
		grid.count += 1
		grid.order[item] = grid.count
	end
	local done: { [number]: boolean } = {} -- 四角がいくつもある建物を、同じますに 2 回入れない
	for _, q in ipairs(boxes) do
		local ex, ez = TownSmashGeom.halfAlong(q, 1, 0), TownSmashGeom.halfAlong(q, 0, 1)
		for ix = math.floor((q.center.X - ex) / grid.size), math.floor((q.center.X + ex) / grid.size) do
			for iz = math.floor((q.center.Z - ez) / grid.size), math.floor((q.center.Z + ez) / grid.size) do
				local k = cellKey(ix, iz)
				if not done[k] then
					done[k] = true
					local cell = grid.cells[k]
					if cell == nil then
						cell = {}
						grid.cells[k] = cell
					end
					table.insert(cell, item)
				end
			end
		end
	end
end

function TownSmashGeom.near<T>(grid: Grid<T>, pos: Vector3, r: number): { T }
	local out: { T } = {}
	local seen: { [any]: boolean } = {}
	for ix = math.floor((pos.X - r) / grid.size), math.floor((pos.X + r) / grid.size) do
		for iz = math.floor((pos.Z - r) / grid.size), math.floor((pos.Z + r) / grid.size) do
			local cell = grid.cells[cellKey(ix, iz)]
			if cell then
				for _, item in ipairs(cell) do
					if not seen[item] then
						seen[item] = true
						table.insert(out, item)
					end
				end
			end
		end
	end
	local order = grid.order
	table.sort(out, function(a, b)
		return order[a] < order[b]
	end)
	return out
end

return TownSmashGeom
