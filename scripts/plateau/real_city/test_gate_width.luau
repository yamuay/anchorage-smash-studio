-- Run from the repo root with Lune. No place, credentials or city data required.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local rb = require("@lune/roblox")
local V, CF = rb.Vector3, rb.CFrame

-- Exercise the production clearance and route functions on a small synthetic seam.
local function section(path, first, after)
	local code = fs.readFile("src/" .. path .. ".luau")
	local start = assert(code:find(first, 1, true))
	return code:sub(start, assert(code:find(after, start, true)) - 1)
end

local probe = section("server/RealConnected", "local function blockedApproach", "local function storeSource")
local clear = luau.load(probe .. "return clearWidth", {
	environment = {
		Vector3 = V, HW = 60,
		cityY = function(x)
			return if x == 40 then 3 else 0, x == -48
		end,
	},
})()
local function facade(x, z)
	return { x = x, half = 5, top = 25, bottom = 0, extent = V.new(4, 12.5, 3),
		cf = CF.new(x, 12.5, z) * CF.Angles(0, math.rad(36), 0) }
end

assert(clear({}, CF.identity, 0, 200, 0) == 60)
assert(clear({ facade(200, -9) }, CF.identity, 0, 200, 0) == 0)
assert(clear({ facade(200, -80) }, CF.identity, 0, 200, 0) == 60)
assert(clear({}, CF.identity, 0, 0, 0) == 36)
assert(clear({}, CF.identity, 0, -80, 0) == 28)
for _, side in { -1, 1 } do
	local half = clear({ facade(200 + side * 53, -12) }, CF.identity, 0, 200, 0)
	assert(half >= 12 and half < 53, "edge obstruction must shrink the opening")
end

local routeCode = section("shared/RealLinkMap", "function RealLinkMap.placeAdjacent", "function RealLinkMap.rectDistance")
local map = { HALF_WIDTH = 60, SEAM = 160, ORDER = { "itoshimaCity", "arae", "ohashi", "kasugaCity", "nakagawaCity", "kasuyaDistrict" } }
luau.load(routeCode, {
	environment = { RealLinkMap = map, Config = { FUKUOKA_TOWN = { REALMAP = { SIZE = { x0 = -14285, x1 = 14285, z1 = 100 } } } } },
})()
local entries = { { x = -100, y = 6, half = 60 }, { x = 110, y = 9, half = 20 } }
local routes = map.routes({ ohashi = { x = 0, z = 400, hz = 60, hx = 60, district = true, entries = entries } })
assert(#routes == 2)
for i, route in routes do
	assert(route.entryHalf == entries[i].half and route.entryY == entries[i].y)
	assert(route.points[1].x == entries[i].x and route.points[2].x == entries[i].x)
end
print("PASS: clear approach, rotated blockers, grade, water, independent widths and heights")

-- A malformed or incomplete PLATEAU pack must keep the pre-existing store layout.
local ready = luau.load(section("server/RealConnected", "local function districtReady", "local function districtChunks")
	.. "return canExpandStore", { environment = {} })()
local pack = rb.Instance.new("Folder")
local area = { info = {}, elevation = 0, grid = { packed = true } }
assert(not ready(area, nil) and not ready(area, pack))
local cell = rb.Instance.new("StringValue")
cell.Parent = pack
assert(not ready(area, pack))
cell:SetAttribute("Min", V.new(-1,0,-1))
cell:SetAttribute("Max", V.new(1,0,1))
assert(ready(area, pack))
cell:SetAttribute("Min", V.new(2,0,-1))
assert(not ready(area, pack))
cell:SetAttribute("Min", V.new(-1,0,-1))
local invalid = rb.Instance.new("Folder")
invalid.Parent = pack
assert(not ready(area, pack))
print("PASS: absent, empty, malformed, reversed-bounds and complete district packs")

-- The complete six-neighbourhood layout, both with the full two store
-- districts and with the original/fallback store packs.
for _, expanded in { false, true } do
	local areas = {}
	for _, id in ipairs(map.ORDER) do
		local half = if expanded and (id == "arae" or id == "ohashi") then 1000/0.28 else 250/0.28
		areas[id] = { hx = half, hz = half, x = 999999, z = -999999 }
	end
	map.placeAdjacent(areas)
	local previous = nil
	for _, id in ipairs(map.ORDER) do
		local a = areas[id]
		assert(math.abs(a.z-a.hz-100-map.SEAM) < 0.001)
		assert(a.x-a.hx > -14285 and a.x+a.hx < 14285)
		if previous then
			assert(math.abs(a.x-a.hx-(previous.x+previous.hx)-map.SEAM) < 0.001)
		end
		previous = a
		a.entries = { { x = a.x, y = 3, half = 60 } }
	end
	local all = map.routes(areas)
	local city, seams = 0, 0
	for _, route in all do
		assert(#route.points == 2)
		local a,b = table.unpack(route.points)
		local length = math.sqrt((b.x-a.x)^2+(b.z-a.z)^2)
		assert(math.abs(length-map.SEAM)<0.001)
		if route.a == "city" then
			city += 1
			assert(route.bside == "N")
		else
			seams += 1
			local left,right=areas[route.a],areas[route.b]
			assert(a.z >= math.max(left.z-left.hz,right.z-right.hz)+route.entryHalf)
			assert(a.z <= math.min(left.z+left.hz,right.z+right.hz)-route.entryHalf)
		end
	end
	assert(city==6 and seams==(if expanded then 7 else 5))
end
print("PASS: six compact neighbourhoods, adjacent boundaries, 160-stud straight streets, packed/fallback layouts")
