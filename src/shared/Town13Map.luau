--!strict
-- TOWN-RELAYOUT: 前からある地区を、地図どおりの場所へ地区ごと動かす（docs/proposals/town_relayout/districts.py・PLAN.md）。
-- オーナー 2026-12-10「都市高速や既存の街並みの配置も見直してすべてのランドマークを再配置してください。」
--
-- 街の座標（x = 扉を出て右・z = 扉の前）は、どのモジュールも「動かす前」の数字のまま書く。Roblox の位置にするときに、
-- その点がどの地区（Town13Districts.json の part）にあるかを見て (dx, dz) を足す（TownKit の K.w・TrafficOrigin を使う所）。
--   点: Town13Map.shift(x, z)。地区のさかいをまたぐ線（道すじ・高架・電車）: Town13Map.shiftLine(点のならび) が、
--   さかいに点を足してから動かす（さかいの所は、海の上をまっすぐわたる区間になる）。
--   四角（地面・道の板）: Town13Map.split(x0, x1, z0, z1) が地区ごとに切る（TownKit の K.box が使う）。
-- 逆（Roblox の位置 → 動かす前の街の座標）: Town13Map.unshift(x, z)。地区の判定（TownDistricts）・名所の円などが使う。
-- ENABLED = false にすると、どこも動かさない（前の並び）。
local Town13Map = {}

local Layout = require(script.Parent.Town13Layout)
local Data = require(script.Parent.Town13Districts) :: any

Town13Map.ENABLED = Layout.ENABLED == true and Layout.RELAYOUT == true

type District = { key: string, name: string, dx: number, dz: number, part: { { number } }, body: { { number } }, land: { { number } } }
local DISTRICTS: { District } = Data.districts
Town13Map.DISTRICTS = DISTRICTS
-- 動かさない陸（動かす前＝動かしたあとの座標）。これと地区の land のほかの陸は作らない（海にする）
local KEEP: { { number } } = Data.keep
Town13Map.KEEP = KEEP

local function inside(r: { number }, x: number, z: number): boolean
	return x >= r[1] and x < r[2] and z >= r[3] and z < r[4]
end

-- 動かす前の点 (x, z) の地区（無ければ nil = ジム・広場・港など動かさない所）
function Town13Map.district(x: number, z: number): District?
	if not Town13Map.ENABLED then
		return nil
	end
	for _, d in ipairs(DISTRICTS) do
		for _, r in ipairs(d.part) do
			if inside(r, x, z) then
				return d
			end
		end
	end
	return nil
end

function Town13Map.offset(x: number, z: number): (number, number)
	local d = Town13Map.district(x, z)
	if d then
		return d.dx, d.dz
	end
	return 0, 0
end

-- 地区の key（"dazaifu" など）のずれ。街の基準点に作ってある地区まるごとのメッシュ（太宰府・春日）を置くときに使う
function Town13Map.offsetOf(key: string): (number, number)
	if not Town13Map.ENABLED then
		return 0, 0
	end
	for _, d in ipairs(DISTRICTS) do
		if d.key == key then
			return d.dx, d.dz
		end
	end
	return 0, 0
end

function Town13Map.shift(x: number, z: number): (number, number)
	local dx, dz = Town13Map.offset(x, z)
	return x + dx, z + dz
end

-- MALL-MOVE-SE-001: 動かしたあとの点 (x, z) が、南へ動かしたモールの区画（Town13Layout.LOTS.mall）の中か。
-- 区画の数字が春日神社の part（動かす前の数字）と重なるので、地区の判定（TownDistricts）はこれを先に見て、モールぜんぶを 1 つの地区にする
function Town13Map.inMall(x: number, z: number): boolean
	local mall = Layout.LOTS.mall
	if not (Town13Map.ENABLED and mall and Layout.MALL_MOVE) then
		return false
	end
	local r = mall.rect
	return x >= r.x0 and x <= r.x1 and z >= r.z0 and z <= r.z1
end

-- 動かしたあとの点 → 動かす前の点（どの地区の body にも入らなければ、part を見る。どれでもなければそのまま）
function Town13Map.unshift(x: number, z: number): (number, number)
	if not Town13Map.ENABLED then
		return x, z
	end
	for _, pass in ipairs({ "body", "part" }) do
		for _, d in ipairs(DISTRICTS) do
			local ux, uz = x - d.dx, z - d.dz
			for _, r in ipairs((d :: any)[pass]) do
				if inside(r, ux, uz) and Town13Map.district(ux, uz) == d then
					return ux, uz
				end
			end
		end
	end
	return x, z
end

-- 作る陸の四角（動かす前の座標・{ x0, x1, z0, z1 }）。ENABLED = false なら Town13Layout.LAND の 1 枚
function Town13Map.landRects(): { { number } }
	if not Town13Map.ENABLED then
		local L = Layout.LAND
		return { { L.x0, L.x1, L.z0, L.z1 } }
	end
	local out = {}
	for _, r in ipairs(KEEP) do
		table.insert(out, r)
	end
	for _, d in ipairs(DISTRICTS) do
		for _, r in ipairs(d.land) do
			table.insert(out, r)
		end
	end
	return out
end

-- 動かしたあとの点 (x, z) が、作った陸（landRects を動かした所）の上か。返り値 2 つめ以降 = 動かす前の点
function Town13Map.onLand(x: number, z: number): (boolean, number, number)
	if not Town13Map.ENABLED then
		local L = Layout.LAND
		return x >= L.x0 and x <= L.x1 and z >= L.z0 and z <= L.z1, x, z
	end
	for _, r in ipairs(KEEP) do
		if x >= r[1] and x <= r[2] and z >= r[3] and z <= r[4] then
			return true, x, z
		end
	end
	for _, d in ipairs(DISTRICTS) do
		local ux, uz = x - d.dx, z - d.dz
		for _, r in ipairs(d.land) do
			if ux >= r[1] and ux <= r[2] and uz >= r[3] and uz <= r[4] then
				return true, ux, uz
			end
		end
	end
	return false, x, z
end

-- さかいの線（どれかの part の辺）で、四角を地区ごとに切る。{ x0, x1, z0, z1 } のならび（動かす前の座標のまま）
local EDGE_X: { number } = {}
local EDGE_Z: { number } = {}
do
	local sx, sz = {}, {}
	for _, d in ipairs(DISTRICTS) do
		for _, r in ipairs(d.part) do
			sx[r[1]], sx[r[2]], sz[r[3]], sz[r[4]] = true, true, true, true
		end
	end
	for v in pairs(sx) do
		table.insert(EDGE_X, v)
	end
	for v in pairs(sz) do
		table.insert(EDGE_Z, v)
	end
	table.sort(EDGE_X)
	table.sort(EDGE_Z)
end

local function cuts(a: number, b: number, edges: { number }): { number }
	local out = { a }
	for _, e in ipairs(edges) do
		if e > a + 1e-6 and e < b - 1e-6 then
			table.insert(out, e)
		end
	end
	table.insert(out, b)
	return out
end

function Town13Map.split(x0: number, x1: number, z0: number, z1: number): { { number } }
	if not Town13Map.ENABLED then
		return { { x0, x1, z0, z1 } }
	end
	local xs, zs = cuts(math.min(x0, x1), math.max(x0, x1), EDGE_X), cuts(math.min(z0, z1), math.max(z0, z1), EDGE_Z)
	if #xs == 2 and #zs == 2 then
		return { { x0, x1, z0, z1 } }
	end
	-- 同じ地区のとなりのますは、横にまとめる（部品の数をへらす）
	local out = {}
	for j = 1, #zs - 1 do
		local runStart, runKey = nil, nil
		for i = 1, #xs - 1 do
			local cx, cz = (xs[i] + xs[i + 1]) / 2, (zs[j] + zs[j + 1]) / 2
			local d = Town13Map.district(cx, cz)
			local key = d and d.key or ""
			if runKey ~= key then
				if runStart then
					table.insert(out, { xs[runStart], xs[i], zs[j], zs[j + 1] })
				end
				runStart, runKey = i, key
			end
		end
		table.insert(out, { xs[runStart :: number], xs[#xs], zs[j], zs[j + 1] })
	end
	return out
end

-- 線（{ x, z } か { x, z, y } のならび）を動かす。地区がかわる区間は、さかいに 2 点（前の地区の側・次の地区の側）を足す。
-- 返す点は { 動かしたあとの x, z, (y) }。loop = true なら、終わりと始めの間も見る（最後に始めの点は足さない）
function Town13Map.shiftLine(points: { { number } }, loop: boolean?): { { number } }
	if not Town13Map.ENABLED then
		return points
	end
	local out = {}
	local n = #points
	local function push(p: { number }, x: number, z: number, d: District?)
		local q = { x + (d and d.dx or 0), z + (d and d.dz or 0) }
		if p[3] ~= nil then
			q[3] = p[3]
		end
		table.insert(out, q)
	end
	for i = 1, n do
		local a = points[i]
		local da = Town13Map.district(a[1], a[2])
		push(a, a[1], a[2], da)
		local b = points[i + 1] or (loop and points[1] or nil)
		if b then
			local db = Town13Map.district(b[1], b[2])
			if da ~= db then
				-- さかいの点: a から b へ 64 に分けて、地区がかわる最初の所（細かい折れ線は無いので、これで足りる）
				local prevT, prevD = 0, da
				for k = 1, 64 do
					local t = k / 64
					local x, z = a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
					local dk = Town13Map.district(x, z)
					if dk ~= prevD then
						local tm = (prevT + t) / 2
						local mx, mz = a[1] + (b[1] - a[1]) * tm, a[2] + (b[2] - a[2]) * tm
						local p = { mx, mz }
						if a[3] ~= nil and b[3] ~= nil then
							p[3] = a[3] + (b[3] - a[3]) * tm
						end
						push(p, mx, mz, prevD)
						push(p, mx, mz, dk)
						prevD = dk
					end
					prevT = t
				end
			end
		end
	end
	return out
end

return Town13Map
