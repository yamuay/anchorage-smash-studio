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

-- 街の原点からの横の差（studs・1/13 の数字）→ 世界の差
function TownScale.len(v: number): number
	return v * TownScale.S
end

return TownScale
