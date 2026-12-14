--!strict
-- TOWN-REAL1X-001: 街の大きさの倍率（サーバーとクライアントで同じ答え）。
-- Config.FUKUOKA_TOWN.REAL1X.ENABLED が true なら SCALE（13）、false なら 1（今までの 1/13 の街のまま）。
-- 街の座標（TownKit の K.w の数字）は今までどおり 1/13 の数字のまま持ち、世界の位置にするときだけ S をかける。
-- 中心は街の原点（ジムの扉の中心・高さ 0）。ジムは S をかけない
local Config = require(script.Parent.Config)

local TownScale = {}

local town = (Config :: any).FUKUOKA_TOWN
local R = town and town.REAL1X
TownScale.ENABLED = town ~= nil and town.ENABLED == true and R ~= nil and R.ENABLED == true
TownScale.S = if TownScale.ENABLED then (R.SCALE :: number) else 1
TownScale.TILE = (R and R.TILE or 150) :: number
-- TOWN-REAL1X-002: 1 倍と 13 倍の切りかえ・HP100 の戦いが動くか（実寸の街のときだけ）
TownScale.SIZE = if TownScale.ENABLED and R.SIZE and R.SIZE.ENABLED == true then R.SIZE else nil
TownScale.FIGHT = if TownScale.SIZE and R.FIGHT and R.FIGHT.ENABLED == true then R.FIGHT else nil

-- TOWN-SIZE-002: 乗り物を実物の大きさにする倍率（Config REAL1X.VEHICLE_FIT・実寸の街のときだけ。ほかは (1, 1, 1)）。
-- kind = "car" / "bus" / "train" / "shinkansen" / "plane"。X = はば・Y = 高さ・Z = 長さ（乗り物の向きで）。
-- サーバー（当たり）とクライアント（見た目・止まる判定）で同じ値を使う
function TownScale.vehicleFit(kind: string): Vector3
	local V = TownScale.ENABLED and R and R.VEHICLE_FIT
	local f = V and V.ENABLED == true and V[kind]
	if type(f) == "table" and #f == 3 then
		return Vector3.new(f[1], f[2], f[3])
	end
	return Vector3.one
end

-- TOWN-SIZE-002: 電車の表（Town13TrafficLayout の rails の 1 つ）の、1 両の長さ・はば・高さ・つなぎのすき間を倍率どおりにした写し
function TownScale.fitRail(rail: any): any
	local f = TownScale.vehicleFit(if rail.look == "shinkansen" then "shinkansen" else "train")
	if f == Vector3.one then
		return rail
	end
	local copy = table.clone(rail)
	copy.carLen = rail.carLen * f.Z
	copy.carW = rail.carW * f.X
	copy.carH = rail.carH * f.Y
	copy.gap = (rail.gap or 0) * f.Z
	return copy
end

-- 街の原点からの横の差（studs・1/13 の数字）→ 世界の差
function TownScale.len(v: number): number
	return v * TownScale.S
end

return TownScale
