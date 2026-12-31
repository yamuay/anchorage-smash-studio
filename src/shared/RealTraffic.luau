-- TOWN-REALMAP-001: 地図どおりの街の、車とバスの道すじ（サーバーとクライアントで同じ答え）。
-- RealTrafficLayout.json は、PLATEAU の車道から作った「街区のまわりを左がわ通行で回る」道すじ。数字は x（東）・y（北）が 0.1 m、高さが 0.01 m。
-- 街は扉の向きに合わせて回して置いてあるので、街の置き方（Workspace の属性 TrafficRoot）で回し、
-- 乗り物の計算に使う 1/13 の数字（街の基準点から東が +X・北が +Z）の形にして返す。
local Workspace = game:GetService("Workspace")

local TownScale = require(script.Parent.TownScale)

local RealTraffic = {}

RealTraffic.NAME = "RealTrafficLayout"

local M = 1 / 0.28 -- 1 m = 3.5714 studs
local EAST, NORTH = 400, 400 -- 地図の数字の 0 から、街の表の 0 まで（m）

-- 今の街が、地図どおりの街の道すじを使うか
function RealTraffic.active(): boolean
	return Workspace:GetAttribute("TrafficLayout") == RealTraffic.NAME and typeof(Workspace:GetAttribute("TrafficRoot")) == "CFrame"
end

-- 今までの表（Town13TrafficLayout）と同じ形にして返す。空港は無い（airport = nil）
function RealTraffic.read(): any
	local raw = require(script.Parent:WaitForChild(RealTraffic.NAME, 10)) :: any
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
		table.insert(out.roads, { id = road.id, when = road.when, speed = road.speed, vehicles = road.vehicles, loop = loop, ys = ys })
	end
	-- 電車: 高架の上の面 deckTop は標高（m）、線路の点は 0.1 m、時刻表 p（前のはしが線のはじめから進んだ長さ）も 0.1 m
	for _, rail in ipairs(raw.rails) do
		local p = {}
		for i, v in ipairs(rail.p) do
			p[i] = v / 10 * M / s
		end
		local tracks = {}
		for _, tr in ipairs(rail.tracks) do
			local pts = {}
			for i = 1, #tr.pts, 2 do
				local at = root:VectorToWorldSpace(Vector3.new((tr.pts[i] / 10 + EAST) * M, 0, -(tr.pts[i + 1] / 10 + NORTH) * M)) / s
				table.insert(pts, { at.X, -at.Z })
			end
			table.insert(tracks, { pts = pts, p = p, dt = rail.dt, period = rail.period, phase = tr.phase })
		end
		table.insert(out.rails, {
			id = rail.id, look = rail.look, deckTop = rail.deckTop * M / s, cars = rail.cars,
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
