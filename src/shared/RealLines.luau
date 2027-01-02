--!strict
-- REAL-RAIL-HWY-001: 地図どおりの街の、西鉄・JR・新幹線・都市高速（オーナー 2027-01-02「西鉄電車やJR、新幹線、都市高速が新しい街並みにないので、
-- 新しい町並みと同様に再現してください」）。
-- ここは計算だけ（Roblox の部品は作らない・サーバーの RealLinesBuild が呼ぶ）。数字は全部、地図の m（x = 東・y = 北・h = 標高）。
--   1. もとの線（RealLinesData = 国土数値情報。約 10〜25 m ずれる）を、街の建物の四角をよけるように横へ少しずらす（snap）
--   2. 高さ（都市高速は線路をまたぐ所で上がる）・柱の場所（車の道すじと建物をよける）・電車の時刻表・車の道すじを決める
--   3. クライアントとサーバーが同じ答えで動かすための表（layout）にする。RealTraffic.read がこれを読む
-- もう街に入っている博多駅の高架（Fukuoka.Rail）は、街の形に合わせて作った物なので、そのまま使い、電車の本数と見える遠さだけをふやす
local RealLines = {}

-- false にすると、線路も道も作らず、乗り物も前のまま（組み立てた博多駅の高架と 3 本の電車だけ）
RealLines.ENABLED = true
RealLines.NAME = "RealLinesLayout"
RealLines.IDS = { "nishitetsu", "jr", "shinkansen", "expressway" } -- 4 つとも無いといけない

export type Point = { x: number, y: number }
export type Box = { x: number, y: number, hx: number, hy: number, c: number, s: number, y0: number, y1: number } -- (c, s) = 横の向き

local STEP = 20 -- 点の間（m）
local HWY_LIFT = 8 -- 都市高速が低い建物の上をこえるために、道の面をここまで上げてよい（m）
-- half = 橋げたのはばの半分・reach = 横へずらしてよい長さ・deep = 道の面から橋げたの下まで・room = 乗り物の高さ
RealLines.WAYS = {
	nishitetsu = { half = 5.2, reach = 24, deep = 1.8, room = 5, span = 20, pillar = 1.6 },
	jr = { half = 5.2, reach = 20, deep = 1.8, room = 5, span = 20, pillar = 1.6 },
	shinkansen = { half = 5.8, reach = 20, deep = 1.8, room = 5, span = 20, pillar = 1.8 },
	rail3 = { half = 7.4, reach = 0, deep = 1.8, room = 5, span = 20, pillar = 2.4 }, -- 組み立てた高架の先のつぎ足し（線路 3 本）
	expressway = { half = 9.2, reach = 60, deep = 2.1, room = 4.5, span = 32, pillar = 2.4, over = HWY_LIFT },
}
RealLines.LANE = 6.5 -- 都市高速の車が走る所（まん中から左の車線のまん中まで）
local HWY_BASE = 14 -- 都市高速の道の面の標高
local HWY_CLEAR = 9 -- 地面から道の面まで、少なくとも
local HWY_OVER_RAIL = 9.6 -- 線路の面から、またぐ道の面まで（架線の柱 6.6 ＋ 橋げた 2.1 ＋ ゆとり）
local HWY_SLOPE = 0.045
local PORTAL = 24 -- 街のはしの、線のはしをかくす門の長さ（m）
local RAIL_BASE, RAIL_CLEAR = 11, 7 -- 組み立てた博多駅の高架と同じ標高 11 m・地面から 7 m

-- ---- 線 ----------------------------------------------------------------------------------------------------
function RealLines.unpack(flat: { number }): { Point }
	local out = {}
	for i = 1, #flat - 1, 2 do
		table.insert(out, { x = flat[i] / 10, y = flat[i + 1] / 10 })
	end
	return out
end

function RealLines.reverse(p: { Point }): { Point }
	local out = {}
	for i = #p, 1, -1 do
		table.insert(out, p[i])
	end
	return out
end

-- 点ごとの進む向き (tx, ty)。右 = (ty, −tx)
local function tangents(p: { Point }): { Point }
	local out = {}
	for i = 1, #p do
		local a, b = p[math.max(1, i - 1)], p[math.min(#p, i + 1)]
		local dx, dy = b.x - a.x, b.y - a.y
		local m = math.max(1e-6, math.sqrt(dx * dx + dy * dy))
		out[i] = { x = dx / m, y = dy / m }
	end
	return out
end

-- 右へ o m（点ごと、または全部同じ）ずらした線
function RealLines.offset(p: { Point }, o: number | { number }): { Point }
	local t = tangents(p)
	local out = {}
	for i, q in ipairs(p) do
		local v = if type(o) == "table" then o[i] else o
		out[i] = { x = q.x + t[i].y * v, y = q.y - t[i].x * v }
	end
	return out
end

function RealLines.lengths(p: { Point }): { number }
	local cum = { 0 }
	for i = 2, #p do
		cum[i] = cum[i - 1] + math.sqrt((p[i].x - p[i - 1].x) ^ 2 + (p[i].y - p[i - 1].y) ^ 2)
	end
	return cum
end

-- はじめから s m の所: 位置・何番目の間か・その中の割合
function RealLines.at(p: { Point }, cum: { number }, s: number): (Point, number, number)
	s = math.clamp(s, 0, cum[#cum])
	local lo, hi = 1, #cum
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if cum[mid] <= s then
			lo = mid
		else
			hi = mid
		end
	end
	local t = (s - cum[lo]) / math.max(1e-6, cum[hi] - cum[lo])
	return { x = p[lo].x + (p[hi].x - p[lo].x) * t, y = p[lo].y + (p[hi].y - p[lo].y) * t }, lo, t
end

-- (x, y) にいちばん近い所の、はじめからの長さと、そこまでの遠さ
function RealLines.nearest(p: { Point }, cum: { number }, x: number, y: number): (number, number)
	local best, at = math.huge, 0
	for i = 2, #p do
		local ax, ay = p[i - 1].x, p[i - 1].y
		local dx, dy = p[i].x - ax, p[i].y - ay
		local l2 = dx * dx + dy * dy
		local t = if l2 > 0 then math.clamp(((x - ax) * dx + (y - ay) * dy) / l2, 0, 1) else 0
		local d = math.sqrt((ax + dx * t - x) ^ 2 + (ay + dy * t - y) ^ 2)
		if d < best then
			best, at = d, cum[i - 1] + math.sqrt(l2) * t
		end
	end
	return at, best
end

-- 四角 rect = { x0, x1, y0, y1 } の中の、いちばん長いつづき（はしは、ちょうど四角の線の上で切る）
function RealLines.clip(p: { Point }, rect: any): { Point }
	local function inside(q: Point): boolean
		return q.x >= rect.x0 and q.x <= rect.x1 and q.y >= rect.y0 and q.y <= rect.y1
	end
	local function cut(a: Point, b: Point): Point -- a = 中・b = 外
		local lo, hi = 0, 1
		for _ = 1, 30 do
			local t = (lo + hi) / 2
			if inside({ x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t }) then
				lo = t
			else
				hi = t
			end
		end
		return { x = a.x + (b.x - a.x) * lo, y = a.y + (b.y - a.y) * lo }
	end
	local best: { Point }, now: { Point } = {}, {}
	local function close()
		if #now > #best then
			best = now
		end
		now = {}
	end
	for i, q in ipairs(p) do
		if inside(q) then
			if #now == 0 and i > 1 then
				local c = cut(q, p[i - 1])
				if (c.x - q.x) ^ 2 + (c.y - q.y) ^ 2 > 1 then -- 1 m より短いくぎりは作らない
					table.insert(now, c)
				end
			end
			table.insert(now, q)
		elseif #now > 0 then
			local a = now[#now]
			local c = cut(a, q)
			if (c.x - a.x) ^ 2 + (c.y - a.y) ^ 2 > 1 then
				table.insert(now, c)
			end
			close()
		end
	end
	close()
	return best
end

-- ---- 建物の四角 --------------------------------------------------------------------------------------------
local GRID = 60
local function key(i: number, j: number): number
	return i * 65536 + j
end

-- 四角を、ます（GRID m）ごとに分けておく
function RealLines.index(boxes: { Box }): { [number]: { Box } }
	local out: { [number]: { Box } } = {}
	for _, b in ipairs(boxes) do
		local r = math.sqrt(b.hx * b.hx + b.hy * b.hy)
		for i = math.floor((b.x - r) / GRID), math.floor((b.x + r) / GRID) do
			for j = math.floor((b.y - r) / GRID), math.floor((b.y + r) / GRID) do
				local k = key(i, j)
				local list = out[k]
				if list then
					table.insert(list, b)
				else
					out[k] = { b }
				end
			end
		end
	end
	return out
end

local function around(index: { [number]: { Box } }, x: number, y: number, r: number): { Box }
	local out, seen = {}, {}
	for i = math.floor((x - r) / GRID), math.floor((x + r) / GRID) do
		for j = math.floor((y - r) / GRID), math.floor((y + r) / GRID) do
			for _, b in ipairs(index[key(i, j)] or {}) do
				if not seen[b] then
					seen[b] = true
					table.insert(out, b)
				end
			end
		end
	end
	return out
end

-- 点 q（進む向き t）の前後 long m の帯の中で、四角 b がふさぐ横のはんい（右が +）。かからなければ nil
local function side(b: Box, q: Point, t: Point, long: number): (number?, number?)
	local px, py = {}, {}
	for i, w in ipairs({ { 1, 1 }, { 1, -1 }, { -1, -1 }, { -1, 1 } }) do
		local ux, uy = w[1] * b.hx, w[2] * b.hy
		local x, y = b.x + b.c * ux - b.s * uy - q.x, b.y + b.s * ux + b.c * uy - q.y
		px[i], py[i] = x * t.x + y * t.y, x * t.y - y * t.x -- 前・右
	end
	local lo, hi = math.huge, -math.huge
	local function take(v: number)
		lo, hi = math.min(lo, v), math.max(hi, v)
	end
	for i = 1, 4 do
		local j = i % 4 + 1
		if math.abs(px[i]) <= long then
			take(py[i])
		end
		for _, edge in ipairs({ -long, long }) do
			if (px[i] - edge) * (px[j] - edge) < 0 then
				take(py[i] + (py[j] - py[i]) * (edge - px[i]) / (px[j] - px[i]))
			end
		end
	end
	if lo > hi then
		return nil, nil
	end
	return lo, hi
end

-- 橋げた（道の面 h・はばの半分 half）が当たる建物か
-- way.pass = 中を通ってよい建物（駅ビル）
local function hits(b: Box, h: number, way: any): boolean
	if way.pass and way.pass[b] then
		return false
	end
	return b.y1 > h - way.deep and b.y0 < h + way.room
end

-- もとの線が中を 3 点（約 40 m）より長く通る建物 = 駅ビル（天神・薬院）。よけずに中を通す
function RealLines.stations(p: { Point }, index: { [number]: { Box } }): ({ [Box]: boolean }, number)
	local run: { [Box]: number }, pass: { [Box]: boolean } = {}, {}
	local n = 0
	for _, q in ipairs(p) do
		local now: { [Box]: number } = {}
		for _, b in ipairs(around(index, q.x, q.y, 1)) do
			local dx, dy = q.x - b.x, q.y - b.y
			if math.abs(dx * b.c + dy * b.s) <= b.hx and math.abs(dy * b.c - dx * b.s) <= b.hy then
				now[b] = (run[b] or 0) + 1
				if now[b] >= 3 and not pass[b] then
					pass[b] = true
					n += 1
				end
			end
		end
		run = now
	end
	return pass, n
end

-- 駅ビルにつながる大きな建物（駅ビルから 40 m の中・橋げたより 20 m より高い）で、ずらした線がまだかかる物も、駅ビルの続きとして中を通す
function RealLines.joined(p: { Point }, hs: { number }, way: any, index: { [number]: { Box } }): number
	local t = tangents(p)
	local n = 0
	for i, q in ipairs(p) do
		local near = false
		for _, b in ipairs(around(index, q.x, q.y, 40)) do
			near = near or way.pass[b] == true
		end
		if near then
			for _, b in ipairs(around(index, q.x, q.y, 30)) do
				if b.y1 > hs[i] + 20 and hits(b, hs[i], way) then
					local lo, hi = side(b, q, t[i], STEP / 2)
					if lo and hi and math.min(hi, way.half) - math.max(lo, -way.half) > 0.3 then
						way.pass[b] = true
						n += 1
					end
				end
			end
		end
	end
	return n
end

-- 建物をよけて、線を横へ少しずらす。戻り値: 新しい線・まだ建物にかかっている点の印
-- 点ごとに「右へ何 m」の候補を出し、ぶつかる長さ・ずれ・急な曲がりの合計がいちばん小さい組を選ぶ（動的計画法）
function RealLines.snap(p: { Point }, hs: { number }, way: any, index: { [number]: { Box } }, breathe: (() -> ())?): ({ Point }, { boolean })
	local t = tangents(p)
	local SIDE = 1.5
	local k = math.floor(way.reach / SIDE)
	local wide = way.half + 0.6
	local cost: { { number } }, from: { { number } } = {}, {}
	for i, q in ipairs(p) do
		if breathe then
			breathe()
		end
		local list = {}
		for _, b in ipairs(if k > 0 then around(index, q.x, q.y, way.reach + 25) else {}) do
			if hits(b, hs[i], way) then
				local lo, hi = side(b, q, t[i], STEP / 2 + 1)
				if lo and hi then
					-- way.over = 低い建物は、よけきれなければ上をこえてよい（climb）ので軽く、高い建物は重く
					table.insert(list, { lo, hi, if way.over and b.y1 + way.deep + 0.6 <= hs[i] + way.over then 0.06 else 1 })
				end
			end
		end
		local row, back = {}, {}
		for c = -k, k do
			local o = c * SIDE
			local v = 0.003 * o * o
			for _, r in ipairs(list) do
				local cut = math.min(r[2], o + wide) - math.max(r[1], o - wide)
				if cut > 0 then
					v += (60 + 12 * cut) * r[3]
				end
				local close = math.min(r[2], o + wide + 3) - math.max(r[1], o - wide - 3) -- かべから 3 m は、できればあける
				if close > 0 then
					v += 0.5 * close
				end
			end
			local best, bestC = if i == 1 then 0 else math.huge, c
			if i > 1 then
				for d = -2, 2 do
					local w = cost[i - 1][c + d + k + 1]
					if w and w + 1.2 * d * d < best then
						best, bestC = w + 1.2 * d * d, c + d
					end
				end
			end
			row[c + k + 1], back[c + k + 1] = v + best, bestC
		end
		cost[i], from[i] = row, back
	end
	local c, low = 0, math.huge
	for j, v in ipairs(cost[#p]) do
		if v < low then
			low, c = v, j - k - 1
		end
	end
	local o = {}
	for i = #p, 1, -1 do
		o[i] = c * SIDE
		c = from[i][c + k + 1]
	end
	for _ = 1, 3 do -- かくかくをとる
		local n = table.clone(o)
		for i = 2, #o - 1 do
			n[i] = (o[i - 1] + 2 * o[i] + o[i + 1]) / 4
		end
		o = n
	end
	local out = RealLines.offset(p, o)
	return out, RealLines.blocked(out, hs, way, index)
end

-- 点ごとに、橋げたが建物にかかっているか
function RealLines.blocked(p: { Point }, hs: { number }, way: any, index: { [number]: { Box } }): { boolean }
	local t = tangents(p)
	local out = {}
	for i, q in ipairs(p) do
		out[i] = false
		for _, b in ipairs(around(index, q.x, q.y, 30)) do
			if hits(b, hs[i], way) then
				local lo, hi = side(b, q, t[i], STEP / 2)
				if lo and hi and math.min(hi, way.half) - math.max(lo, -way.half) > 0.3 then
					out[i] = true
					break
				end
			end
		end
	end
	return out
end

-- ---- 高さ --------------------------------------------------------------------------------------------------
export type Ground = (number, number) -> (number?, boolean)

-- 線路の面の標高（1 本の線で 1 つ。電車の表が 1 つの高さしか持たないため）
function RealLines.railTop(p: { Point }, ground: Ground): number
	local top = 0
	for _, q in ipairs(p) do
		local g = ground(q.x, q.y)
		top = math.max(top, g or 0)
	end
	return math.clamp(top + RAIL_CLEAR, RAIL_BASE, 20)
end

-- 都市高速の道の面。over = { { p = 線, top = 線路の面, half } } をまたぐ
function RealLines.profile(p: { Point }, ground: Ground, over: { any }): { number }
	local h = {}
	local lines = {}
	for _, r in ipairs(over) do
		table.insert(lines, { p = r.p, cum = RealLines.lengths(r.p), top = r.top, half = r.half })
	end
	for i, q in ipairs(p) do
		local g = ground(q.x, q.y)
		h[i] = math.max(HWY_BASE, (g or 0) + HWY_CLEAR)
		for _, r in ipairs(lines) do
			local _, d = RealLines.nearest(r.p, r.cum, q.x, q.y)
			if d < r.half + RealLines.WAYS.expressway.half + STEP + 12 then -- 横へずれてもまたげるように広め
				h[i] = math.max(h[i], r.top + HWY_OVER_RAIL)
			end
		end
	end
	RealLines.ease(h)
	return h
end

-- 坂が HWY_SLOPE をこえないように、まわりを上げる
function RealLines.ease(h: { number })
	for i = 2, #h do
		h[i] = math.max(h[i], h[i - 1] - HWY_SLOPE * STEP)
	end
	for i = #h - 1, 1, -1 do
		h[i] = math.max(h[i], h[i + 1] - HWY_SLOPE * STEP)
	end
end

-- よけきれなかった低い建物の上をこえるように、道の面を上げる。1 つでも上げたら true
function RealLines.climb(p: { Point }, hs: { number }, way: any, index: { [number]: { Box } }): boolean
	local t = tangents(p)
	local up = false
	local want = table.clone(hs)
	for i, q in ipairs(p) do
		for _, b in ipairs(around(index, q.x, q.y, 30)) do
			local need = b.y1 + way.deep + 0.6
			if hits(b, hs[i], way) and need <= hs[i] + HWY_LIFT then
				local lo, hi = side(b, q, t[i], STEP)
				if lo and hi and math.min(hi, way.half) - math.max(lo, -way.half) > 0.3 and need > want[i] then
					want[i], up = need, true
				end
			end
		end
	end
	for i, v in ipairs(want) do
		hs[i] = v
	end
	RealLines.ease(hs)
	return up
end

-- ---- 部品のくぎり ------------------------------------------------------------------------------------------
-- まっすぐな所はまとめて 1 つの長い箱にする（部品の数をへらす）。戻り値 = 点の番号の列
function RealLines.nodes(p: { Point }, hs: { number }, i0: number, i1: number): { number }
	local out = { i0 }
	local a = i0
	while a < i1 do
		local b = a + 1
		while b < i1 and b - a < 5 do -- 100 m まで
			local n = b + 1
			local dx, dy, dh = p[n].x - p[a].x, p[n].y - p[a].y, hs[n] - hs[a]
			local m = math.sqrt(dx * dx + dy * dy)
			local ok = true
			for j = a + 1, n - 1 do
				local ex, ey = p[j].x - p[a].x, p[j].y - p[a].y
				local along = (ex * dx + ey * dy) / m
				if math.abs(ex * dy - ey * dx) / m > 0.2 or math.abs(hs[a] + dh * along / m - hs[j]) > 0.08 then
					ok = false
					break
				end
			end
			if not ok then
				break
			end
			b = n
		end
		table.insert(out, b)
		a = b
	end
	return out
end

-- 柱。roads = 車の道すじの線（{ { p, cum } }）。戻り値 = { { x, y, tx, ty, top = 橋げたの下, base, legs = { 横の位置 } } }
-- まん中に 1 本（T の形）→ だめなら前後に少しずらす → だめなら両わきに 2 本（門の形）→ だめなら立てない（skipped）
function RealLines.pillars(p: { Point }, hs: { number }, i0: number, i1: number, way: any, index: { [number]: { Box } }, near: (number, number) -> number, ground: Ground): ({ any }, number)
	local t = tangents(p)
	local cum = RealLines.lengths(p)
	local out, skipped = {}, 0
	local function free(x: number, y: number): boolean
		if near(x, y) < way.pillar / 2 + 1.6 then -- 車のはばの半分 ＋ ゆとり
			return false
		end
		for _, b in ipairs(around(index, x, y, 4)) do
			local dx, dy = x - b.x, y - b.y
			if not (way.pass and way.pass[b]) and math.abs(dx * b.c + dy * b.s) < b.hx + way.pillar / 2 + 0.6 and math.abs(dy * b.c - dx * b.s) < b.hy + way.pillar / 2 + 0.6 then
				return false
			end
		end
		return true
	end
	local s = cum[i0] + math.min(8, way.span / 2)
	while s < cum[i1] - 4 do
		local found = nil
		for _, legs in ipairs({ { 0 }, { -way.half - 1.2, way.half + 1.2 } }) do
			for _, d in ipairs({ 0, 4, -4, 8, -8 }) do
				local q, i, u = RealLines.at(p, cum, math.clamp(s + d, cum[i0] + 2, cum[i1] - 2))
				local tx, ty = t[i].x + (t[i + 1].x - t[i].x) * u, t[i].y + (t[i + 1].y - t[i].y) * u
				local ok = true
				for _, o in ipairs(legs) do
					ok = ok and free(q.x + ty * o, q.y - tx * o)
				end
				if ok then
					local base = math.huge
					for _, o in ipairs(legs) do
						local g, wet = ground(q.x + ty * o, q.y - tx * o)
						base = math.min(base, if g then g - (if wet then 5 else 1) else -4) -- 地図の外・水の中は、底まで
					end
					found = { x = q.x, y = q.y, tx = tx, ty = ty, top = hs[i] + (hs[i + 1] - hs[i]) * u - way.deep, base = base, legs = legs }
					break
				end
			end
			if found then
				break
			end
		end
		if found then
			table.insert(out, found)
		else
			skipped += 1
		end
		s += way.span
	end
	return out, skipped
end

-- ---- 時刻表 ------------------------------------------------------------------------------------------------
-- 1 方向に走りぬける電車の、前のはしの位置の表。len = 線の長さ・train = 電車の長さ・stops = { { s = 前のはしが止まる所, wait } }・v = 速さ・every = 何秒ごと
-- 戻り値: 表（0.1 m・dt 秒ごと）・dt・1 周の秒・電車の本数。最後の車両が線の先へ出てから、はじめにもどる（もどる一瞬は RealTraffic.front が止める）
function RealLines.timetable(len: number, train: number, stops: { any }, v: number, every: number): ({ number }, number, number, number)
	local acc = 0.8
	local legs = {} -- { 秒, 秒 → 位置 }
	local s0, v0 = 0, v
	local function go(s1: number, v1: number) -- s0 から s1 まで。はじめの速さ v0・終わりの速さ v1（どちらも 0 か v）
		local from = s0
		local ta, tb = (v - v0) / acc, (v - v1) / acc
		local da, db = (v + v0) / 2 * ta, (v + v1) / 2 * tb
		local cruise = math.max(0, (s1 - from - da - db) / v)
		local scale = (s1 - from) / (da + db + cruise * v) -- 短すぎる所は、同じ形のままちぢめる
		local start = v0
		table.insert(legs, { ta + cruise + tb, function(x: number): number
			local d
			if x < ta then
				d = start * x + acc * x * x / 2
			elseif x < ta + cruise then
				d = da + v * (x - ta)
			else
				local y = x - ta - cruise
				d = da + cruise * v + v * y - acc * y * y / 2
			end
			return from + d * scale
		end })
		s0, v0 = s1, v1
	end
	for _, stop in ipairs(stops) do
		go(stop.s, 0)
		local at = stop.s
		table.insert(legs, { stop.wait, function(_: number): number
			return at
		end })
	end
	go(len + train, v)
	local total = 0
	for _, l in ipairs(legs) do
		total += l[1]
	end
	local n = math.ceil(total / every)
	local period = n * every
	local count = math.round(period / 0.5)
	local dt = period / count
	local out = {}
	for i = 0, count - 1 do
		local x, at = i * dt, len + train
		for _, l in ipairs(legs) do
			if x < l[1] then
				at = l[2](x)
				break
			end
			x -= l[1]
		end
		out[i + 1] = math.round(at * 10)
	end
	return out, dt, period, n
end

-- ---- 全部 --------------------------------------------------------------------------------------------------
-- 電車の種類。形（look）は、もうある自分で作った車両（会社の名前・マーク・字は無い）。carLen などは Town13TrafficLayout と同じ数（1/13 の街の studs）
local TRAIN = {
	nishitetsu = { look = "omuta", cars = 6, carLen = 8, gap = 0.5, v = 16, every = 75 },
	jr = { look = "jr", cars = 6, carLen = 8, gap = 0.5, v = 20, every = 80 },
	shinkansen = { look = "shinkansen", cars = 8, carLen = 10, gap = 0.4, v = 28, every = 110 },
}
local HAKATA_Y = -560 -- 博多駅のホームのまん中（国土数値情報の駅の線）
local YAKUIN_Y = -1397 -- 西鉄の薬院駅

local function flat(p: { Point }): { number }
	local out = {}
	for _, q in ipairs(p) do
		table.insert(out, math.round(q.x * 10))
		table.insert(out, math.round(q.y * 10))
	end
	return out
end

-- 組み立てた高架の線路（Traffic の rails）から、東 → 西の順の 3 本の線。形がちがう時・街のはしからはしまで無い時は nil
function RealLines.baked(rails: any, y0: number, y1: number): ({ { Point } }?, number?)
	local lines, top = {}, nil
	for _, r in ipairs(rails) do
		for _, tr in ipairs(r.tracks) do
			table.insert(lines, RealLines.unpack(tr.pts))
			if top ~= nil and top ~= r.deckTop then
				return nil, nil
			end
			top = r.deckTop
		end
	end
	if #lines ~= 3 then
		return nil, nil
	end
	for i, p in ipairs(lines) do
		if #p ~= #lines[1] or #p < 20 then
			return nil, nil
		end
		if p[1].y < p[#p].y then
			lines[i] = RealLines.reverse(p) -- 北 → 南にそろえる
		end
		if lines[i][1].y < y1 - 250 or lines[i][#p].y > y0 + 250 then
			return nil, nil
		end
	end
	local mid = #lines[1] // 2
	table.sort(lines, function(a, b)
		return a[mid].x > b[mid].x
	end)
	return lines, top
end

-- env = {
--   rect = 街の四角 { x0, x1, y0, y1 }（m）, data = RealLinesData, rails = Traffic の rails, roads = Traffic の roads, hasRail = 組み立てた高架の形が街にあるか,
--   boxes = { Box }, ground = (x, y) → (高さ?, 水か), unit = 1/13 の街の 1 stud が何 m か,
--   fit = { train = 長さの倍率, shinkansen = 長さの倍率 }, kmh = 都市高速の速さ（m/秒）, breathe? }
-- 戻り値 = { ways = 作る高架, layout = 乗り物の表, report }
function RealLines.plan(env: any): any
	local index = RealLines.index(env.boxes)
	local ground: Ground = env.ground
	local breathe = env.breathe
	local ways: { any }, rails: { any }, report: { any } = {}, {}, {}

	-- 車の道すじ（柱を立てない所）。ますごとに線分を分けておく
	local segs: { [number]: { { number } } } = {}
	for _, road in ipairs(env.roads) do
		local v = road.loop
		local n = #v // 3
		for i = 0, n - 1 do
			local j = (i + 1) % n
			local a = { v[i * 3 + 1] / 10, v[i * 3 + 2] / 10, v[j * 3 + 1] / 10, v[j * 3 + 2] / 10 }
			for gx = math.floor((math.min(a[1], a[3]) - 5) / GRID), math.floor((math.max(a[1], a[3]) + 5) / GRID) do
				for gy = math.floor((math.min(a[2], a[4]) - 5) / GRID), math.floor((math.max(a[2], a[4]) + 5) / GRID) do
					local k = key(gx, gy)
					segs[k] = segs[k] or {}
					table.insert(segs[k], a)
				end
			end
		end
	end
	local function near(x: number, y: number): number
		local best = math.huge
		for _, a in ipairs(segs[key(math.floor(x / GRID), math.floor(y / GRID))] or {}) do
			local dx, dy = a[3] - a[1], a[4] - a[2]
			local l2 = dx * dx + dy * dy
			local t = if l2 > 0 then math.clamp(((x - a[1]) * dx + (y - a[2]) * dy) / l2, 0, 1) else 0
			best = math.min(best, math.sqrt((a[1] + dx * t - x) ^ 2 + (a[2] + dy * t - y) ^ 2))
		end
		return best
	end

	local rect = env.rect
	-- ends = { はじめ, おわり }: 街のはしで切った所に門を置くか
	local function addWay(id: string, kind: string, p: { Point }, hs: { number }, blocked: { boolean }, ends: { boolean }, pass: any?)
		local way = table.clone(RealLines.WAYS[kind])
		way.pass = pass
		local pillars, skipped = RealLines.pillars(p, hs, 1, #p, way, index, near, ground)
		local through = {}
		for i = 1, #p do
			if blocked[i] then
				table.insert(through, { math.round(p[i].x), math.round(p[i].y) })
			end
		end
		table.insert(ways, { id = id, kind = kind, way = way, p = p, hs = hs, nodes = RealLines.nodes(p, hs, 1, #p), pillars = pillars, blocked = blocked, ends = ends, portal = PORTAL })
		local cum = RealLines.lengths(p)
		report[id] = { meters = math.round(cum[#cum]), pillars = #pillars, noPillar = skipped, through = through }
	end
	local function level(p: { Point }, top: number): { number }
		return table.create(#p, top)
	end
	-- 電車。p = 走る向きの線・stop = ホームのまん中の y（無ければ止まらない）・show = 見せるはんい（m）
	local function addTrain(id: string, kind: string, p: { Point }, top: number, stops: { any })
		local T = TRAIN[kind]
		local cum = RealLines.lengths(p)
		local f = (if kind == "shinkansen" then env.fit.shinkansen else env.fit.train) * env.unit
		local train = (T.cars * T.carLen + (T.cars - 1) * T.gap) * f
		local list = {}
		for _, q in ipairs(stops) do
			local best, at = math.huge, 0
			for i, r in ipairs(p) do
				if math.abs(r.y - q.y) < best then
					best, at = math.abs(r.y - q.y), cum[i]
				end
			end
			table.insert(list, { s = at + (if q.whole then train else train / 2), wait = q.wait })
		end
		local times, dt, period, n = RealLines.timetable(cum[#cum], train, list, T.v, T.every)
		local phases = {}
		for i = 0, n - 1 do
			table.insert(phases, period * i / n)
		end
		table.insert(rails, {
			id = id, line = kind, look = T.look, deckTop = top, cars = T.cars, carLen = T.carLen, gap = T.gap, carW = 2.4, carH = 2.5,
			pts = flat(p), p = times, dt = dt, period = period, phases = phases,
		})
	end
	local over = {}

	-- 西鉄（天神 → 南）。天神と薬院の駅はビルの中なので、線はビルの中をまっすぐ通り、電車も中で止まる
	do
		local raw = RealLines.clip(RealLines.unpack(env.data.nishitetsu), rect)
		local top = RealLines.railTop(raw, ground)
		local hs = level(raw, top)
		local pass, stations = RealLines.stations(raw, index)
		local way = table.clone(RealLines.WAYS.nishitetsu)
		way.pass = pass
		local p, blocked = RealLines.snap(raw, hs, way, index, breathe)
		for _ = 1, 3 do
			local n = RealLines.joined(p, hs, way, index)
			if n == 0 then
				break
			end
			stations += n
			p, blocked = RealLines.snap(raw, hs, way, index, breathe)
		end
		addWay("nishitetsu", "nishitetsu", p, hs, blocked, { false, true }, pass)
		report.nishitetsu.stations = stations
		-- 左がわ通行: 南行きは東、北行きは西。天神では、電車がぜんぶビルの中に入った所（はしから電車の長さ）で止まる
		addTrain("nishitetsu_s", "nishitetsu", RealLines.offset(p, -2), top, { { y = p[1].y, wait = 20, whole = true }, { y = YAKUIN_Y, wait = 22 } })
		addTrain("nishitetsu_n", "nishitetsu", RealLines.reverse(RealLines.offset(p, 2)), top, { { y = YAKUIN_Y, wait = 22 } })
		table.insert(over, { p = p, top = top, half = 5.2 })
	end

	-- JR と新幹線。組み立てた高架があれば、その 3 本の線路（東 = 新幹線・まん中と西 = JR）を、街の壁の外までつぎ足して使う
	local baked, bakedTop = nil, nil
	if env.hasRail then
		baked, bakedTop = RealLines.baked(env.rails, rect.y0, rect.y1)
	end
	local jr = RealLines.unpack(env.data.jr) -- つぎ足しに使うので、切る前の線
	local shin = RealLines.unpack(env.data.shinkansen)
	if baked and bakedTop then
		local mid = baked[2]
		local cj = RealLines.lengths(jr)
		-- 地図の線（JR）の形を、高架のはしにつなげて外へのばす
		local function stretch(from: Point, south: boolean): { Point }
			local s = RealLines.nearest(jr, cj, from.x, from.y)
			local o = RealLines.at(jr, cj, s)
			local out = {}
			local d = if south then STEP else -STEP
			s += d
			while s >= 0 and s <= cj[#cj] do
				local q = RealLines.at(jr, cj, s)
				table.insert(out, { x = from.x + q.x - o.x, y = from.y + q.y - o.y })
				s += d
			end
			return out
		end
		local head, tail = RealLines.reverse(stretch(mid[1], false)), stretch(mid[#mid], true)
		local function addStub(id: string, p: { Point }, ends: { boolean })
			if #p >= 2 then
				local hs = level(p, bakedTop :: number)
				addWay(id, "rail3", p, hs, RealLines.blocked(p, hs, RealLines.WAYS.rail3, index), ends)
			end
		end
		local h2, t2 = table.clone(head), table.clone(tail)
		table.insert(h2, mid[1])
		table.insert(t2, 1, mid[#mid])
		-- 線路 3 本は左右に 4.5 m あるので、線のはしは街の四角の少し内がわで切る
		h2, t2 = RealLines.clip(h2, rect), RealLines.clip(t2, rect)
		addStub("jr_north", h2, { true, false })
		addStub("jr_south", t2, { false, true })
		if #h2 >= 2 then
			head = table.move(h2, 1, #h2 - 1, 1, {})
		end
		if #t2 >= 2 then
			tail = table.move(t2, 2, #t2, 1, {})
		end
		local all = {}
		for _, list in ipairs({ head, mid, tail }) do
			for _, q in ipairs(list) do
				table.insert(all, q)
			end
		end
		-- 右（南へ向かって西）が +。線路の間は、高架を作った時と同じ 4.5 m
		local len = RealLines.lengths(all)
		local L = len[#len]
		addTrain("shinkansen_s", "shinkansen", RealLines.offset(all, -4.5), bakedTop, { { y = HAKATA_Y, wait = 30 } })
		addTrain("jr_s", "jr", all, bakedTop, { { y = HAKATA_Y, wait = 30 } })
		addTrain("jr_n", "jr", RealLines.reverse(RealLines.offset(all, 4.5)), bakedTop, { { y = HAKATA_Y, wait = 30 } })
		table.insert(over, { p = all, top = bakedTop, half = 7.4 })
		report.jr = { baked = true, meters = math.round(L) }
		report.shinkansen = { baked = true, meters = math.round(L) }
	else
		for _, q in ipairs({ { "jr", jr, 2 }, { "shinkansen", shin, 2.2 } } :: { any }) do
			local id, raw, gap = q[1], RealLines.clip(q[2], rect), q[3]
			local top = RealLines.railTop(raw, ground)
			local hs = level(raw, top)
			local p, blocked = RealLines.snap(raw, hs, RealLines.WAYS[id], index, breathe)
			addWay(id, id, p, hs, blocked, { true, true })
			addTrain(id .. "_s", id, RealLines.offset(p, -gap), top, { { y = HAKATA_Y, wait = 30 } })
			addTrain(id .. "_n", id, RealLines.reverse(RealLines.offset(p, gap)), top, { { y = HAKATA_Y, wait = 30 } })
			table.insert(over, { p = p, top = top, half = RealLines.WAYS[id].half })
		end
	end

	-- 都市高速（西 → 千鳥橋 → 東）
	local roads = {}
	do
		-- 北は街の外（海と港の上）へ少し出てもどる道なので、東と西だけで切る
		local raw = RealLines.clip(RealLines.unpack(env.data.expressway), { x0 = rect.x0, x1 = rect.x1, y0 = rect.y0, y1 = math.huge })
		local way = RealLines.WAYS.expressway
		local hs = RealLines.profile(raw, ground, over)
		local p, blocked = RealLines.snap(raw, hs, way, index, breathe)
		for _ = 1, 3 do
			if not RealLines.climb(p, hs, way, index) then
				break
			end
			p, blocked = RealLines.snap(raw, hs, way, index, breathe)
		end
		blocked = RealLines.blocked(p, hs, way, index)
		addWay("expressway", "expressway", p, hs, blocked, { true, true })
		local loop = {}
		local function add(list: { Point }, back: boolean)
			for i, q in ipairs(list) do
				table.insert(loop, math.round(q.x * 10))
				table.insert(loop, math.round(q.y * 10))
				table.insert(loop, math.round(hs[if back then #hs + 1 - i else i] * 100))
			end
		end
		add(RealLines.offset(p, -RealLines.LANE), false) -- 行きは左（北）・帰りは右（南）
		add(RealLines.reverse(RealLines.offset(p, RealLines.LANE)), true)
		local length = 2 * #p * STEP
		local vehicles = {}
		for i = 1, math.round(length / 250) do
			vehicles[i] = if i % 9 == 0 then "bus" else "car"
		end
		table.insert(roads, { id = "expressway", when = "always", speed = env.kmh / env.unit, vehicles = vehicles, loop = loop, lift = true })
	end
	return { ways = ways, layout = { rails = rails, roads = roads }, report = report }
end

-- 4 つとも動く物があるか。足りない路線の一覧（空なら全部ある）
function RealLines.missing(layout: any): { string }
	local have: { [string]: boolean } = {}
	for _, r in ipairs(if type(layout) == "table" and type(layout.rails) == "table" then layout.rails else {}) do
		if #r.pts >= 40 and #r.phases > 0 and r.cars > 0 then
			have[r.line] = true
		end
	end
	for _, r in ipairs(if type(layout) == "table" and type(layout.roads) == "table" then layout.roads else {}) do
		if #r.loop >= 60 and #r.vehicles > 0 then
			have[r.id] = true
		end
	end
	local out = {}
	for _, id in ipairs(RealLines.IDS) do
		if not have[id] then
			table.insert(out, id)
		end
	end
	return out
end

return RealLines
