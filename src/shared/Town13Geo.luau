--!strict
-- TOWN-LM100 段階 1: 緯度経度 → 街の座標（docs/proposals/town_lm100/PLAN.md 2 章・project.py と同じ式）。
-- 起点 = 長浜のジム。扉の正面 = 北から PHI 度。x = 扉を出て右が＋・z = 扉の前が＋（Town13Layout と同じ）。
-- 距離: MODE "sqrt"（案A）= 1.5 km までは 1 km = 95 studs、その先は 142.5 + 160 × √(d − 1.5)。"linear"（案B）= どこでも 1 km = 95 studs。
-- オーナー 2026-12-09「おすすめがあるなら承認なしで進めて」で案A に決めた。
-- 段階 1b: MODE "compact"（案C）= 1.5 km までは同じ、その先は 142.5 + 60 × √(d − 1.5)（オーナー 2026-12-10「プレースが広すぎるので…全体的にコンパクトに」）。
-- このモジュールは計算だけ（Instance を作らない）。置き場所は scripts/gen-town13-lm100.py が project.py の同じ式で作る。
local Town13Geo = {}

Town13Geo.GYM = { lat = 33.5945, lon = 130.3895 }
Town13Geo.PHI = 150 -- 扉の正面の方角（度・北から時計まわり）
Town13Geo.MODE = "compact" :: "compact" | "sqrt" | "linear"
Town13Geo.NEAR_KM = 1.5
Town13Geo.NEAR_K = 95 -- studs / km（1.5 km まで）
Town13Geo.FAR_K = 160
Town13Geo.COMPACT_K = 60 -- 案C の遠い所（project.py の COMPACT_K と同じ）

-- 段階 1: 名所のまわりの陸と道・橋（src/shared/Town13Land.json）と、新しい名所の置き場所（src/shared/Town13LM100.json）を使うか。
-- false にすると、陸・見えない壁・水・新しい名所は前のまま（TOWN-LM100 を入れる前の街）にもどる
Town13Geo.ENABLED = true

-- ジムから見た東・北の距離（km）
function Town13Geo.eastNorth(lat: number, lon: number): (number, number)
	local g = Town13Geo.GYM
	local e = (lon - g.lon) * 111.32 * math.cos(math.rad(g.lat))
	local n = (lat - g.lat) * 110.57
	return e, n
end

-- 実際の距離（km）→ 街の中の半径（studs）
function Town13Geo.radius(km: number, mode: string?): number
	local m = mode or Town13Geo.MODE
	if m == "linear" or km <= Town13Geo.NEAR_KM then
		return Town13Geo.NEAR_K * km
	end
	local far = if m == "compact" then Town13Geo.COMPACT_K else Town13Geo.FAR_K
	return Town13Geo.NEAR_K * Town13Geo.NEAR_KM + far * math.sqrt(km - Town13Geo.NEAR_KM)
end

-- 緯度経度 → 街の座標 x, z と、実際の距離（km）・方角（度）
function Town13Geo.toTown(lat: number, lon: number, mode: string?): (number, number, number, number)
	local e, n = Town13Geo.eastNorth(lat, lon)
	local km = math.sqrt(e * e + n * n)
	local bearing = math.deg(math.atan2(e, n)) % 360
	local a = math.rad(bearing - Town13Geo.PHI)
	local r = Town13Geo.radius(km, mode)
	return r * math.sin(a), r * math.cos(a), km, bearing
end

return Town13Geo
