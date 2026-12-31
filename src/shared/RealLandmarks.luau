--!strict
-- TOWN-REALMAP-001: 地図どおりの街の、名所の場所。x = 東・y = 北（m・起点は長浜 北緯 33.5945 東経 130.3895）・r = 名所の中とみなす半径（m）。
-- hero = その名所の本体（Workspace.Fukuoka.Landmarks の部品の名前）。ある物は、地図の輪郭から出した正しい場所。
-- 無い物は地図からの読み取り（±100 m ほどの目安・Studio で見て直す）。
-- 名前と話の文は LandmarkBook・LandmarkBook100 の表（ここには書かない）。この街の範囲（百道〜博多駅）の外の名所は入れない
export type Place = { id: string, x: number, y: number, r: number, hero: string? }

local function p(id: string, x: number, y: number, r: number, hero: string?): Place
	return { id = id, x = x, y = y, r = r, hero = hero }
end

local RealLandmarks = {}

RealLandmarks.LIST = {
	-- 博多
	p("lm_station", 2852, -503, 150, "hero_station"),
	p("lm_canal", 2007, -548, 190, "hero_canal"),
	p("lm_yatai", 1484, -221, 70),
	p("lm_kushida", 1947, -166, 70),
	p("lm_sumiyoshi", 2225, -885, 90),
	p("lm_rakusui", 2230, -990, 50),
	p("lm_tochoji", 2281, 77, 60),
	p("lm_jotenji", 2430, -55, 60),
	p("lm_shofukuji", 2281, 330, 80),
	p("lm_machiya", 2010, -110, 45),
	p("lm_kawabata", 1688, 22, 80),
	p("lm_asiaart", 1513, 66, 75, "hero_asiaart"),
	p("lm_deaibashi", 1400, -200, 50),
	p("lm_sennenmon", 2346, -77, 40),
	p("lm_higashikoen", 2700, 1050, 130),
	-- 天神
	p("lm_redbrick", 1290, -120, 50),
	p("lm_tenjin", 862, -365, 90),
	p("lm_chikagai", 974, -553, 70),
	p("lm_kego", 868, -657, 60, "hero_kego"),
	p("lm_suikyo", 1130, -190, 45),
	p("lm_kihinkan", 1354, -265, 60),
	p("lm_stepgreen", 1206, -333, 85, "hero_stepgreen"),
	p("lm_cityhall", 1131, -483, 85, "hero_cityhall"),
	p("lm_shipgarden", 1267, -202, 45, "hero_shipgarden"),
	p("lm_nagahamayatai", -139, 111, 60),
	p("lm_fishmarket", -139, 387, 120),
	-- 港
	p("lm_porttower", 863, 1060, 60),
	p("lm_bayside", 930, 1000, 70),
	p("lm_kokusai", 1097, 959, 75, "hero_kokusai"),
	p("lm_sunpalace", 1180, 1037, 70, "hero_sunpalace"),
	-- 大濠・西新
	p("lm_castle", -556, -1106, 150),
	p("lm_ohori", -1205, -940, 280),
	p("lm_artmuseum", -974, -1272, 90),
	p("lm_korokan", -400, -960, 80),
	p("lm_heiwadai", -720, -900, 100),
	p("lm_gokoku", -881, -1330, 90),
	p("lm_science", -1066, -1603, 80),
	p("lm_zoo", 139, -1880, 120),
	p("lm_nishikoen", -1066, 400, 150),
	p("lm_tojinmachi", -1623, -608, 90),
	p("lm_torikai", -2100, -940, 60),
	p("lm_nishijin", -2735, -1300, 120),
	p("lm_genko", -2921, -1000, 80),
	p("lm_momiji", -3570, -1603, 80),
	-- 百道
	p("lm_tower", -3520, -135, 70, "hero_seatower"),
	p("lm_dome", -2542, 94, 150, "hero_dome"),
	p("lm_ezo", -2653, 104, 70, "hero_ezo"),
	p("lm_citymuseum", -3382, -527, 90, "hero_museum"),
	p("lm_sawaralib", -3014, -640, 80),
	p("lm_beach", -3385, 130, 150),
	p("lm_marizon", -3566, 128, 80, "hero_marizon"),
} :: { Place }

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
