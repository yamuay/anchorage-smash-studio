--!strict
-- TOWN-REALMAP-001: 地図どおりの街の、名所の場所。x = 東・y = 北（m・起点は長浜 北緯 33.5945 東経 130.3895）・r = 名所の中とみなす半径（m）。
-- hero = その名所の本体（Workspace.Fukuoka.Landmarks の部品の名前）。ある物は、地図の輪郭から出した正しい場所。
-- 無い物は地図からの読み取り（±100 m ほどの目安・Studio で見て直す）。
-- 名前と話の文は LandmarkBook・LandmarkBook100 の表（ここには書かない）。この街の範囲（百道〜博多駅）の外の名所は入れない
export type Place = { id: string, x: number, y: number, r: number, hero: string? }

local RealLandmarks = {}

-- 場所の一覧は、もとの地図のデータから作った物なので、コード（Git・公開する版）に入れない。place の ServerStorage.RealCity.Places（JSON）を
-- RealCity が始まる時に読んで load に渡す。サーバーだけが使う。街を出していない時は空
RealLandmarks.LIST = {} :: { Place }

-- 1 つでも形がおかしければ何も入れずに false
function RealLandmarks.load(rows: any): boolean
	if type(rows) ~= "table" or #rows == 0 then
		return false
	end
	local out: { Place } = {}
	for _, v in ipairs(rows) do
		if type(v) ~= "table" or type(v.id) ~= "string" or type(v.x) ~= "number" or type(v.y) ~= "number" or type(v.r) ~= "number" then
			return false
		end
		table.insert(out, { id = v.id, x = v.x, y = v.y, r = v.r, hero = if type(v.hero) == "string" then v.hero else nil })
	end
	RealLandmarks.LIST = out
	return true
end

-- (x, y)（m）にある名所。重なる時は、半径の小さい（細かい）ほう
function RealLandmarks.at(x: number, y: number): Place?
	local best: Place? = nil
	for _, q in ipairs(RealLandmarks.LIST) do
		if (q.x - x) ^ 2 + (q.y - y) ^ 2 <= q.r * q.r and (best == nil or q.r < (best :: Place).r) then
			best = q
		end
	end
	return best
end

function RealLandmarks.get(id: string): Place?
	for _, q in ipairs(RealLandmarks.LIST) do
		if q.id == id then
			return q
		end
	end
	return nil
end

return RealLandmarks
