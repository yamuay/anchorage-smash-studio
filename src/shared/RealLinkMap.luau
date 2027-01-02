-- EXPAND-AREAS-002: 地図どおりの街と、大橋・荒江・4 つの新しいエリアをつなぐ道。
-- 座標は RealCity と同じ表の座標（北が −Z・studs）。位置は駅・交差点・市や町の中心あたりの目安。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Config = require(script.Parent.Config)

local RealLinkMap = {}

local M = 1 / 0.28
RealLinkMap.M = M
RealLinkMap.RADIUS = 1000 * M -- 半径 1 km
RealLinkMap.UNLOAD = 1200 * M -- 少し離れてから外す（境目で出たり消えたりしない）
RealLinkMap.CHUNK = 750
RealLinkMap.SEAM = 160 -- 44.8 m, one short street between adjacent areas
RealLinkMap.HALF_WIDTH = 60 -- 道の陸のはばの半分

local LA0, LO0 = 33.5945, 130.3895
local E2 = 6.69437999014e-3
local A = 6378137.0
local sin0 = math.sin(math.rad(LA0))
local N = A / math.sqrt(1 - E2 * sin0 * sin0)
local MM = A * (1 - E2) / (1 - E2 * sin0 * sin0) ^ 1.5
local KX = math.rad(1) * N * math.cos(math.rad(LA0))
local KY = math.rad(1) * MM

function RealLinkMap.toTable(lat: number, lon: number): (number, number)
	return ((lon - LO0) * KX + 400) * M, -((lat - LA0) * KY + 400) * M
end

RealLinkMap.GEO = {
	ohashi = { lat = 33.5518, lon = 130.4064 }, -- 西鉄大橋駅
	arae = { lat = 33.5595, lon = 130.3514 }, -- 荒江の交差点のあたり
	kasugaCity = { lat = 33.5320, lon = 130.4708 },
	nakagawaCity = { lat = 33.4986, lon = 130.4183 },
	itoshimaCity = { lat = 33.5575, lon = 130.1994 }, -- 筑前前原駅のあたり
	kasuyaDistrict = { lat = 33.6117, lon = 130.4758 }, -- 粕屋町のあたり
}
RealLinkMap.ORDER = { "itoshimaCity", "arae", "ohashi", "kasugaCity", "nakagawaCity", "kasuyaDistrict" }

function RealLinkMap.enabled(): boolean
	local t = Config.FUKUOKA_TOWN
	return t ~= nil and t.REALMAP ~= nil and t.REALMAP.CONNECTED == true
end

function RealLinkMap.has(id: string): boolean
	return RealLinkMap.enabled() and RealLinkMap.GEO[id] ~= nil
end

-- areas[id] = { x, z, hx, hz }。gates = 街の出口 { arae = x, ohashi = x, kasuyaDistrict = z }
function RealLinkMap.placeAdjacent(areas: { [string]: any })
	local Z = Config.FUKUOKA_TOWN.REALMAP.SIZE
	local gap = RealLinkMap.SEAM
	local total, beforeOhashi, count = 0, 0, 0
	local seenOhashi = false
	for _, id in ipairs(RealLinkMap.ORDER) do
		local a = areas[id]
		if a then
			if id == "ohashi" then seenOhashi = true end
			if not seenOhashi then beforeOhashi += 2 * a.hx + gap end
			total += 2 * a.hx + gap
			count += 1
		end
	end
	if count == 0 then return end
	total -= gap
	-- Keep the two main stores as the centre of the row where possible.
	local left = if areas.arae and areas.ohashi then -beforeOhashi + gap / 2
		else (Z.x0 + Z.x1 - total) / 2
	local minLeft, maxLeft = Z.x0 + 200, Z.x1 - 200 - total
	if maxLeft >= minLeft then
		left = math.clamp(left, minLeft, maxLeft)
	else
		left = (Z.x0 + Z.x1 - total) / 2
	end
	for _, id in ipairs(RealLinkMap.ORDER) do
		local a = areas[id]
		if a then
			a.x, a.z = left + a.hx, Z.z1 + gap + a.hz
			a.entries = {}
			left += 2 * a.hx + gap
		end
	end
end

-- Route only over the short seams; geographic coordinates still identify
-- the source maps but never determine the distance between playable towns.
function RealLinkMap.routes(areas: { [string]: any }): { any }
	local Z = Config.FUKUOKA_TOWN.REALMAP.SIZE
	local out = {}
	local function add(a, aside, b, bside, x0, z0, x1, z1, half, y)
		table.insert(out, {
			a = a, aside = aside, b = b, bside = bside,
			points = { { x = x0, z = z0 }, { x = x1, z = z1 } },
			entryHalf = half, entryY = y,
		})
	end
	for _, id in ipairs(RealLinkMap.ORDER) do
		local a = areas[id]
		if a then
			for _, gate in ipairs(a.entries or {}) do
				add("city", "S", id, "N", gate.x, Z.z1, gate.x, a.z - a.hz, gate.half, gate.y)
			end
		end
	end
	for i = 1, #RealLinkMap.ORDER - 1 do
		local left, right = RealLinkMap.ORDER[i], RealLinkMap.ORDER[i + 1]
		local a, b = areas[left], areas[right]
		if a and b then
			local x0, x1 = a.x + a.hx, b.x - b.hx
			local z0, z1 = math.max(a.z-a.hz, b.z-b.hz), math.min(a.z+a.hz, b.z+b.hz)
			local span = z1 - z0
			if x1 > x0 and x1 - x0 <= RealLinkMap.SEAM + 0.01 and span >= 2 * RealLinkMap.HALF_WIDTH + 32 then
				local center = (z0 + z1) / 2
				local positions = if span >= 3600 then { center - span/4, center, center + span/4 } else { center }
				for _, z in ipairs(positions) do
					add(left, "E", right, "W", x0, z, x1, z, RealLinkMap.HALF_WIDTH, nil)
				end
			end
		end
	end
	return out
end

function RealLinkMap.rectDistance(x: number, z: number, x0: number, z0: number, x1: number, z1: number): number
	local dx = math.max(x0 - x, 0, x - x1)
	local dz = math.max(z0 - z, 0, z - z1)
	return math.sqrt(dx * dx + dz * dz)
end

local cachedValue: string? = nil
local cached: any = nil

function RealLinkMap.data(): any?
	local folder = ReplicatedStorage:FindFirstChild("RealLinkData")
	if not folder then
		return nil
	end
	local root = folder:GetAttribute("Root")
	local v = folder:FindFirstChild("Shapes")
	if typeof(root) ~= "CFrame" or not v or not v:IsA("StringValue") then
		return nil
	end
	if cached == nil or cachedValue ~= v.Value or cached.root ~= root then
		local ok, shapes = pcall(HttpService.JSONDecode, HttpService, v.Value)
		if not ok then
			return nil
		end
		cachedValue = v.Value
		cached = { root = root, shapes = shapes }
	end
	return cached
end

-- つないだエリアか道の上か（サーバーとクライアントの両方）
function RealLinkMap.contains(position: Vector3): boolean
	local d = RealLinkMap.data()
	if not d then
		return false
	end
	local q = d.root:PointToObjectSpace(position)
	local x, z = q.X, q.Z
	for _, a in ipairs(d.shapes.areas) do
		if math.abs(x - a[1]) <= a[3] and math.abs(z - a[2]) <= a[4] then
			return true
		end
	end
	for _, r in ipairs(d.shapes.roads) do
		local hw = r[5] or RealLinkMap.HALF_WIDTH
		if x >= math.min(r[1], r[3]) - hw and x <= math.max(r[1], r[3]) + hw
			and z >= math.min(r[2], r[4]) - hw and z <= math.max(r[2], r[4]) + hw then
			return true
		end
	end
	return false
end

return RealLinkMap
