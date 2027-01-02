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
RealLinkMap.ORDER = { "arae", "ohashi", "itoshimaCity", "kasugaCity", "nakagawaCity", "kasuyaDistrict" }

function RealLinkMap.enabled(): boolean
	local t = Config.FUKUOKA_TOWN
	return t ~= nil and t.REALMAP ~= nil and t.REALMAP.CONNECTED == true
end

function RealLinkMap.has(id: string): boolean
	return RealLinkMap.enabled() and RealLinkMap.GEO[id] ~= nil
end

-- areas[id] = { x, z, hx, hz }。gates = 街の出口 { arae = x, ohashi = x, kasuyaDistrict = z }
function RealLinkMap.routes(areas: { [string]: any }, gates: { [string]: number }?): { any }
	local Z = Config.FUKUOKA_TOWN.REALMAP.SIZE
	local g = gates or {}
	local out = {}
	local function port(id: string, side: string): { x: number, z: number }
		local a = areas[id]
		if side == "N" then
			return { x = a.x, z = a.z - a.hz }
		elseif side == "S" then
			return { x = a.x, z = a.z + a.hz }
		elseif side == "W" then
			return { x = a.x - a.hx, z = a.z }
		end
		return { x = a.x + a.hx, z = a.z }
	end
	local function add(a: string, aside: string, b: string, bside: string, points: { { x: number, z: number } })
		local clean = {}
		for _, p in ipairs(points) do
			local last = clean[#clean]
			if not last or math.abs(last.x - p.x) > 0.01 or math.abs(last.z - p.z) > 0.01 then
				table.insert(clean, p)
			end
		end
		table.insert(out, { a = a, aside = aside, b = b, bside = bside, points = clean })
	end
	local function p(x: number, z: number)
		return { x = x, z = z }
	end

	for _, id in ipairs({ "arae", "ohashi" }) do
		if areas[id] then
			local q = port(id, "N")
			if areas[id].district then
				for _, gate in ipairs(areas[id].entries) do
					add("city", "S", id, "N", { p(gate.x, Z.z1), p(gate.x, q.z) })
					out[#out].entryY = gate.y
					out[#out].entryHalf = gate.half
				end
				continue
			end
			local gx = g[id] or q.x
			add("city", "S", id, "N", { p(gx, Z.z1), p(gx, Z.z1 + 500), p(q.x, Z.z1 + 500), q })
		end
	end
	local function ew(a: string, b: string)
		if areas[a] and areas[b] then
			local s, e = port(a, "E"), port(b, "W")
			local mid = (s.x + e.x) / 2
			add(a, "E", b, "W", { s, p(mid, s.z), p(mid, e.z), e })
		end
	end
	ew("itoshimaCity", "arae")
	ew("arae", "ohashi")
	ew("ohashi", "kasugaCity")
	if areas.ohashi and areas.nakagawaCity then
		local s, e = port("ohashi", "S"), port("nakagawaCity", "N")
		local mid = (s.z + e.z) / 2
		add("ohashi", "S", "nakagawaCity", "N", { s, p(s.x, mid), p(e.x, mid), e })
	end
	if areas.kasuyaDistrict then
		local e = port("kasuyaDistrict", "W")
		local gz = g.kasuyaDistrict or (Z.z0 + 1000)
		local ex = Z.x1 + 800
		add("city", "E", "kasuyaDistrict", "W", { p(Z.x1, gz), p(ex, gz), p(ex, e.z), e })
	end
	return out
end

-- 四角までの距離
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
