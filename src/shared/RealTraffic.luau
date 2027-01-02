-- TOWN-REALMAP-001: 地図どおりの街の、車とバスの道すじ（サーバーとクライアントで同じ答え）。
-- 道すじは、PLATEAU の車道から作った「街区のまわりを左がわ通行で回る」物。もとのデータから作ったので、コード（Git・公開する版）に入れない:
-- place の ServerStorage.RealCity.Traffic（JSON）を、街を出す時だけ RealCity が ReplicatedStorage.RealTrafficLayout に移す。
-- 数字は x（東）・y（北）が 0.1 m、高さが 0.01 m。
-- 街は扉の向きに合わせて回して置いてあるので、街の置き方（Workspace の属性 TrafficRoot）で回し、
-- 乗り物の計算に使う 1/13 の数字（街の基準点から東が +X・北が +Z）の形にして返す。
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local RealLines = require(script.Parent.RealLines) -- REAL-RAIL-HWY-001
local TownScale = require(script.Parent.TownScale)

local RealTraffic = {}

RealTraffic.NAME = "RealTrafficLayout"

local M = 1 / 0.28 -- 1 m = 3.5714 studs
local EAST, NORTH = 400, 400 -- 地図の数字の 0 から、街の表の 0 まで（m）

-- 今の街が、地図どおりの街の道すじを使うか
function RealTraffic.active(): boolean
	return Workspace:GetAttribute("TrafficLayout") == RealTraffic.NAME and typeof(Workspace:GetAttribute("TrafficRoot")) == "CFrame"
end

local function numbers(v: any, step: number, least: number): boolean
	if type(v) ~= "table" or #v < least or #v % step ~= 0 then
		return false
	end
	for _, n in ipairs(v) do
		if type(n) ~= "number" then
			return false
		end
	end
	return true
end

-- 表の形が正しいか。サーバーが街を出す前に見る（だめなら今までの街にする）
function RealTraffic.valid(raw: any): boolean
	if type(raw) ~= "table" or type(raw.roads) ~= "table" or type(raw.rails) ~= "table" or #raw.roads == 0 or #raw.rails == 0 then
		return false
	end
	for _, r in ipairs(raw.roads) do
		if type(r) ~= "table" or type(r.id) ~= "string" or type(r.speed) ~= "number" or r.speed <= 0 or type(r.vehicles) ~= "table" or #r.vehicles == 0 or not numbers(r.loop, 3, 9) then
			return false
		end
		for _, kind in ipairs(r.vehicles) do
			if kind ~= "car" and kind ~= "bus" then
				return false
			end
		end
	end
	for _, r in ipairs(raw.rails) do
		if type(r) ~= "table" or type(r.id) ~= "string" or type(r.look) ~= "string" or not numbers(r.p, 1, 2) or type(r.tracks) ~= "table" or #r.tracks == 0 or not (type(r.cars) == "number" and r.cars >= 1) then
			return false
		end
		for _, key in ipairs({ "deckTop", "cars", "carLen", "gap", "carW", "carH", "dt", "period" }) do -- 名前で 1 つずつ（配列にすると、欠けた所の後ろを見ない）
			if type(r[key]) ~= "number" then
				return false
			end
		end
		if math.min(r.carLen, r.carW, r.carH, r.dt, r.period) <= 0 then -- 0 で割らない
			return false
		end
		for _, t in ipairs(r.tracks) do
			if type(t) ~= "table" or type(t.phase) ~= "number" or not numbers(t.pts, 2, 4) then
				return false
			end
		end
	end
	return true
end

-- REAL-RAIL-HWY-001: 西鉄・JR・新幹線・都市高速の表（RealLines.plan の layout）を足す。電車は、前の 3 本（博多駅の高架だけ）と入れかえる。
-- 1 方向に走りぬける電車（once）なので、1 本の線に phases の数だけ電車がいる（電車 1 本 = tracks の 1 つ。番号はサーバーとクライアントで同じ）
function RealTraffic.merge(raw: any, lines: any): any
	local out = { roads = table.clone(raw.roads), rails = {} }
	for _, road in ipairs(lines.roads) do
		table.insert(out.roads, road)
	end
	for _, rail in ipairs(lines.rails) do
		local copy = table.clone(rail)
		copy.once = true
		copy.tracks = {}
		for _, phase in ipairs(rail.phases) do
			table.insert(copy.tracks, { pts = rail.pts, phase = phase })
		end
		table.insert(out.rails, copy)
	end
	return out
end

-- 電車の前のはしの位置（時刻表の t 秒の所）。1 方向に走りぬける電車が、はじめにもどる一瞬は動かさない（街をさかのぼって走らない）
function RealTraffic.front(track: any, t: number): number
	local p, dt = track.p, track.dt
	t %= track.period
	local k = math.floor(t / dt)
	local a, b = p[k % #p + 1], p[(k + 1) % #p + 1]
	if track.once and b < a then
		return a
	end
	return a + (b - a) * (t / dt - k)
end

-- その車両（前のはしが front）が、線の上に全部出ているか。線の外（街のはしの門の先・駅ビルの中）の車両は見せない・当てない
function RealTraffic.carShown(track: any, length: number, front: number, carLen: number): boolean
	return not track.once or (front - carLen >= 0 and front <= length)
end

-- 乗り物の前に立つ人の高さが合うか（y = 乗り物の下から見た高さ）。都市高速（high）は橋げたの上の人だけ。
-- 地図どおりの都市高速（lift）は下の道との差が小さいので、下の人で止まらないよう、橋げたより上の人だけを見る
function RealTraffic.sameLevel(road: any, y: number): boolean
	if road.lift then
		return y > -0.6 and y < 3.5
	end
	return math.abs(y) < (if road.high then 3.5 else 6)
end

-- 今までの表（Town13TrafficLayout）と同じ形にして返す。空港は無い（airport = nil）
function RealTraffic.read(): any
	local value = ReplicatedStorage:WaitForChild(RealTraffic.NAME) :: any -- サーバーは属性より先に置く。届くのが遅い子も、届いたら乗り物が出る
	local raw = HttpService:JSONDecode(value.Value) :: any
	if Workspace:GetAttribute("TrafficLines") == RealLines.NAME then
		local lines = ReplicatedStorage:WaitForChild(RealLines.NAME) :: any
		raw = RealTraffic.merge(raw, HttpService:JSONDecode(lines.Value))
	end
	local root = Workspace:GetAttribute("TrafficRoot") :: CFrame
	local s = TownScale.S
	local out = { roads = {}, rails = {} }
	for _, road in ipairs(raw.roads) do
		local loop, ys = {}, {}
		local v = road.loop
		for i = 1, #v, 3 do
			local at = root:VectorToWorldSpace(Vector3.new((v[i] / 10 + EAST) * M, 0, -(v[i + 1] / 10 + NORTH) * M)) / s
			table.insert(loop, { at.X, -at.Z })
			table.insert(ys, (v[i + 2] / 100 * M + 0.6) / s) -- 0.6 studs 上げる（道の面は点の間で少し高く、車輪がめりこむため）
		end
		table.insert(out.roads, { id = road.id, when = road.when, speed = road.speed, vehicles = road.vehicles, loop = loop, ys = ys, lift = road.lift })
	end
	-- 電車: 高架の上の面 deckTop は標高（m）、線路の点は 0.1 m、時刻表 p（前のはしが線のはじめから進んだ長さ）も 0.1 m
	for _, rail in ipairs(raw.rails) do
		local p = {}
		for i, v in ipairs(rail.p) do
			p[i] = v / 10 * M / s
		end
		local tracks = {}
		local seen: { [any]: any } = {} -- 同じ線を走る電車は、点の表も同じ物を使う
		for _, tr in ipairs(rail.tracks) do
			local pts = seen[tr.pts]
			if not pts then
				pts = {}
				for i = 1, #tr.pts, 2 do
					local at = root:VectorToWorldSpace(Vector3.new((tr.pts[i] / 10 + EAST) * M, 0, -(tr.pts[i + 1] / 10 + NORTH) * M)) / s
					table.insert(pts, { at.X, -at.Z })
				end
				seen[tr.pts] = pts
			end
			table.insert(tracks, { pts = pts, p = p, dt = rail.dt, period = rail.period, phase = tr.phase, once = rail.once })
		end
		table.insert(out.rails, {
			id = rail.id, once = rail.once, look = rail.look, deckTop = rail.deckTop * M / s, cars = rail.cars,
			carLen = rail.carLen, gap = rail.gap, carW = rail.carW, carH = rail.carH, tracks = tracks,
		})
	end
	return out
end

-- 道すじの入る四角（1/13 の数字）。遠い道の車を調べない・動かさないため
function RealTraffic.bounds(line: any): any
	local b = { x0 = math.huge, x1 = -math.huge, z0 = math.huge, z1 = -math.huge }
	for i, x in ipairs(line.xs) do
		local z = line.zs[i]
		b.x0, b.x1 = math.min(b.x0, x), math.max(b.x1, x)
		b.z0, b.z1 = math.min(b.z0, z), math.max(b.z1, z)
	end
	return b
end

function RealTraffic.near(b: any, pos: Vector3, margin: number): boolean
	return pos.X > b.x0 - margin and pos.X < b.x1 + margin and pos.Z > b.z0 - margin and pos.Z < b.z1 + margin
end

return RealTraffic
