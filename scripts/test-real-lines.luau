-- REAL-RAIL-HWY-001: src/shared/RealLines.luau と RealTraffic の電車の計算の確かめ（Roblox の外・Lune）。
-- 動かし方（repo の根元で）: lune run scripts/test-real-lines.luau
-- 本物の街の数字（PLATEAU）は Git に入れないので、建物・地面・車の道は作り物。線は本物（RealLinesData）
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local function module(name: string, env: any?): any
	return luau.load(fs.readFile("src/shared/" .. name .. ".luau"), { debugName = name, environment = env or {} })()
end
local L = module("RealLines")
local DATA = module("RealLinesData")

local function box(x, y, w, d, top, angle, bottom)
	local a = math.rad(angle or 0)
	return { x = x, y = y, hx = w / 2, hy = d / 2, c = math.cos(a), s = math.sin(a), y0 = bottom or 2, y1 = top }
end
local function straight(n)
	local p = {}
	for i = 0, n do
		p[i + 1] = { x = i * 20, y = 0 }
	end
	return p
end
local function count(list)
	local n = 0
	for _, v in list do
		n += if v then 1 else 0
	end
	return n
end
local flat = function()
	return 3, false
end
local done = 0
local function check(name: string, ok: any, detail: any?)
	assert(ok, "FAIL " .. name .. " " .. tostring(detail or ""))
	done += 1
end

-- ---- 切る ----
do
	local rect = { x0 = 30, x1 = 170, y0 = -50, y1 = 50 }
	local p = L.clip(straight(10), rect)
	check("clip のはし", math.abs(p[1].x - 30) < 0.01 and math.abs(p[#p].x - 170) < 0.01, p[1].x .. " " .. p[#p].x)
	check("clip の外だけ", #L.clip(straight(10), { x0 = 0, x1 = 9, y0 = 5, y1 = 9 }) == 0)
	local whole = L.clip(straight(10), { x0 = -1, x1 = 999, y0 = -1, y1 = 1 })
	check("clip で全部残る", #whole == 11)
end

-- ---- よける・駅ビル・上をこえる ----
do
	local way = L.WAYS.nishitetsu
	local p = straight(30)
	local hs = table.create(#p, 15)
	local index = L.index({ box(300, 6, 30, 10, 40) })
	check("そのままだと当たる", count(L.blocked(p, hs, way, index)) > 0)
	local q, blocked = L.snap(p, hs, way, index)
	check("よける", count(blocked) == 0)
	local off = 0
	for i, v in q do
		off = math.max(off, math.abs(v.y))
		check("急に曲がらない", i == 1 or math.abs(v.y - q[i - 1].y) <= 6.01)
	end
	check("ずれは reach まで", off > 1 and off <= way.reach + 0.01, off)
	local under = L.index({ box(300, 0, 30, 10, 12) })
	check("橋げたより低い建物はよけない", math.abs(L.snap(p, hs, way, under)[16].y) < 0.01)

	-- 駅ビル: 中を 3 点より長く通る大きい建物は、まっすぐ通す
	local big = box(300, 2, 160, 30, 60)
	local station = L.index({ big })
	local pass, n = L.stations(p, station)
	check("駅ビルが分かる", n == 1 and pass[big] == true)
	local small = L.index({ box(300, 0, 30, 30, 60) })
	check("小さい建物は駅ビルにしない", select(2, L.stations(p, small)) == 0)
	local w = table.clone(way)
	w.pass = pass
	local inside, left = L.snap(p, hs, w, station)
	check("駅ビルの中はまっすぐ", count(left) == 0 and math.abs(inside[16].y) < 0.01)
	local next_ = box(420, 2, 60, 30, 60)
	local pair = L.index({ big, next_ })
	check("つながる建物も通す", L.joined(p, hs, w, pair) == 1 and w.pass[next_] == true)

	-- 都市高速: 両がわがふさがった低い建物は、上をこえる。高い建物は、こえない
	local hwy = L.WAYS.expressway
	local low = L.index({ box(300, 0, 30, 300, 17) })
	local h = table.create(#p, 14)
	check("低い建物の上へ", L.climb(p, h, hwy, low) and count(L.blocked(p, h, hwy, low)) == 0)
	for i = 2, #h do
		check("坂は 4.5% まで", math.abs(h[i] - h[i - 1]) <= 0.9001, h[i] - h[i - 1])
	end
	local high = L.index({ box(300, 0, 30, 300, 60) })
	local h2 = table.create(#p, 14)
	check("高い建物はこえない", not L.climb(p, h2, hwy, high) and h2[16] == 14)
	check("かかったままなら知らせる", count(L.blocked(p, h2, hwy, high)) > 0)
end

-- ---- 柱 ----
do
	local way = L.WAYS.expressway
	local p = straight(30)
	local hs = table.create(#p, 14)
	local index = L.index({ box(300, 0, 14, 14, 9) })
	local function near(_, y) -- まん中に幅 6 m の車の道
		return math.abs(y)
	end
	local pillars, skipped = L.pillars(p, hs, 1, #p, way, index, near, flat)
	check("道の上では門の形", #pillars > 10 and skipped == 0)
	for _, q in pillars do
		check("道に立たない", #q.legs == 2)
		check("地面より下から橋げたの下まで", q.base == 2 and math.abs(q.top - (14 - way.deep)) < 1e-6)
	end
	local _, all = L.pillars(p, hs, 1, #p, way, index, function()
		return 0
	end, flat)
	check("立てられない所は数える", all > 10)
end

-- ---- 時刻表 ----
do
	local times, dt, period, n = L.timetable(2000, 120, { { s = 700, wait = 20 } }, 16, 75)
	check("本数と 1 周", n >= 2 and math.abs(period - n * 75) < 1e-6 and math.abs(#times * dt - period) < 1e-6)
	local stay = 0
	for i = 2, #times do
		check("うしろへ走らない", times[i] >= times[i - 1])
		check("速さは 16 m/秒まで", (times[i] - times[i - 1]) / 10 / dt <= 16.3, (times[i] - times[i - 1]) / 10 / dt)
		stay += if math.abs(times[i] - 7000) < 1 then dt else 0
	end
	check("駅で止まる", stay >= 19 and stay <= 23, stay)
	check("最後の車両まで線の先へ出る", times[1] == 0 and times[#times] >= 21200 - 1)
end

-- ---- RealTraffic の電車 ----
do
	local shared = { TownScale = {}, RealLines = L }
	local T = module("RealTraffic", {
		game = { GetService = function() return {} end },
		script = { Parent = shared },
		require = function(m) return m end,
	})
	local tr = { p = { 0, 10, 20, 30 }, dt = 1, period = 4, once = true }
	check("間はなめらか", T.front(tr, 1.5) == 15 and T.front(tr, 5.5) == 15)
	check("もどる一瞬は動かない", T.front(tr, 3.5) == 30)
	check("行き来する電車は前のまま", T.front({ p = { 0, 10, 20, 10 }, dt = 1, period = 4 }, 3.5) == 5)
	check("線の外の車両は出さない", not T.carShown(tr, 100, 5, 20) and T.carShown(tr, 100, 25, 20) and not T.carShown(tr, 100, 101, 20))
	check("下の道の人では止まらない", not T.sameLevel({ lift = true, high = true }, -2.8) and T.sameLevel({ lift = true }, 0.3))
	check("前の道の決まりは同じ", T.sameLevel({ high = true }, -3) and not T.sameLevel({ high = true }, 4) and T.sameLevel({}, -5))

	-- ---- 全部（本物の線 + 作り物の街） ----
	local boxes = {}
	for i = -20, 15 do
		for j = -9, 5 do
			table.insert(boxes, box(i * 210 + 40, j * 210 + 60, 40, 30, 8 + (i * 7 + j * 13) % 30, (i + j) * 17))
		end
	end
	local rect = { x0 = -4400, x1 = 3600, y0 = -2000, y1 = 1200 }
	local loop = { 0, 0, 300, 2000, 0, 300, 2000, 2000, 300 }
	local raw = { roads = { { id = "r", when = "always", speed = 1, vehicles = { "car" }, loop = loop } }, rails = { { tracks = {} } } }
	local function plan(rails, hasRail)
		return L.plan({
			rect = rect, data = DATA, rails = rails, roads = raw.roads, hasRail = hasRail, boxes = boxes, ground = flat,
			unit = 3.64, fit = { train = 0.69, shinkansen = 0.69 }, kmh = 16,
		})
	end
	local function verify(name, out)
		check(name .. ": 4 つの路線がある", #L.missing(out.layout) == 0, table.concat(L.missing(out.layout), ","))
		check(name .. ": 表の形", T.valid(T.merge(raw, out.layout)))
		local merged = T.merge(raw, out.layout)
		check(name .. ": 前の道の番号は変わらない", merged.roads[1] == raw.roads[1] and merged.roads[2].lift == true)
		for _, w in out.ways do
			check(name .. ": 高さの数", #w.hs == #w.p and #w.blocked == #w.p and w.nodes[1] == 1 and w.nodes[#w.nodes] == #w.p)
			for i, q in w.p do
				check(name .. ": 街の東西の中", q.x > rect.x0 - 70 and q.x < rect.x1 + 70)
				check(name .. ": 南へ出ない", q.y > rect.y0 - 20, w.id .. q.y)
				check(name .. ": 坂", i == 1 or math.abs(w.hs[i] - w.hs[i - 1]) <= 0.91)
			end
		end
	end
	verify("高架が無い街", plan({}, false))
	-- 組み立てた博多駅の高架（3 本）がある街
	local rails = {}
	for _, o in { -45, 0, 45 } do
		local pts = {}
		for y = 11800, -18600, -200 do
			table.insert(pts, 30000 + o)
			table.insert(pts, y)
		end
		table.insert(rails, { deckTop = 11, tracks = { { pts = pts } } })
	end
	local out = plan(rails, true)
	verify("高架がある街", out)
	check("高架を使う", out.report.jr.baked == true and out.report.jr_south ~= nil)
	-- 都市高速は、線路の上を 9.6 m より高くこえる
	local cross = 0
	for _, w in out.ways do
		if w.id == "expressway" then
			for i, q in w.p do
				if math.abs(q.x - 3000) < 12 and q.y < 1180 and q.y > -1860 then
					cross += 1
					check("線路をまたぐ高さ", w.hs[i] >= 20.5, w.hs[i])
				end
			end
		end
	end
	check("線路をまたぐ所がある", cross > 0)
	check("足りない路線が分かる", table.concat(L.missing({ rails = {}, roads = {} }), ",") == "nishitetsu,jr,shinkansen,expressway")
end

print("real-lines: PASS " .. done)
